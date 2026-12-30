# Local kind cluster that runs Harbor, deployed by Argo CD.
#
#   make start     # create the cluster, install Argo CD, deploy the apps, list ports
#   make stop      # delete the cluster and all data in it
#   make status    # nodes, pods, and Argo CD applications
#   make ports     # services and the localhost ports they are running on
#   make docker_build  # build the images in images/
#   make docker_push   # build the images and push them to Harbor
#   make docker_list   # images that are in Harbor
#   make docker_run    # run an image from Harbor: IMAGE=data-aggregation TAG=v1

CLUSTER := demo-harbour

.DEFAULT_GOAL := help
.PHONY: help start stop status ports

help:
	@sed -n 's/^#   //p' Makefile

# Sequential on purpose: each step needs the one before it.
start:
	@$(MAKE) --no-print-directory kind_create
	@$(MAKE) --no-print-directory argo_start
	@$(MAKE) --no-print-directory harbor_secrets
	@$(MAKE) --no-print-directory argo_deploy
	@$(MAKE) --no-print-directory harbor_proxy
	@$(MAKE) --no-print-directory ports

stop: kind_delete

status: kind_status argo_status

ports:
	@./scripts/ports.sh $(CLUSTER)

# --- kind cluster -------------------------------------------------------------

KCTX := kind-$(CLUSTER)

.PHONY: kind_create kind_delete kind_status kind_logs

# Creates the cluster only if it doesn't exist.
kind_create:
	@docker info >/dev/null 2>&1 || { echo "Docker isn't running. Start Docker and try again."; exit 1; }
	@kind get clusters 2>/dev/null | grep -qx $(CLUSTER) || kind create cluster --config kind-config.yaml --wait 120s

kind_delete:
	kind delete cluster --name $(CLUSTER)

kind_status:
	kubectl --context $(KCTX) get nodes
	kubectl --context $(KCTX) get pods -A

kind_logs:
	kind export logs ./kind-logs --name $(CLUSTER)

# --- Argo CD ------------------------------------------------------------------

# Argo CD is the only service installed directly. It deploys every Application in
# argo/apps.

ARGOCD_VERSION ?= v3.4.4
ARGOCD_INSTALL := https://raw.githubusercontent.com/argoproj/argo-cd/$(ARGOCD_VERSION)/manifests/install.yaml
ARGO_PASSWORD  ?= argo
ARGO           := kubectl --context $(KCTX) -n argocd
APP_TIMEOUT    ?= 900s

.PHONY: argo_start argo_deploy argo_status

argo_start:
	@kubectl --context $(KCTX) create namespace argocd --dry-run=client -o yaml | kubectl --context $(KCTX) apply --server-side -f -
	@# Server-side apply: the CRDs are too big for the client-side apply annotation.
	@$(ARGO) apply --server-side --force-conflicts -f $(ARGOCD_INSTALL) >/dev/null
	@$(ARGO) apply -f argo/argocd-server-nodeport.yaml
	@# Local use only: plain HTTP, anonymous admin, and an argo/argo admin account.
	@$(ARGO) patch configmap argocd-cmd-params-cm --type merge -p '{"data":{"server.insecure":"true"}}'
	@$(ARGO) patch configmap argocd-cm --type merge -p '{"data":{"accounts.argo":"apiKey,login","users.anonymous.enabled":"true"}}'
	@$(ARGO) patch configmap argocd-rbac-cm --type merge -p '{"data":{"policy.default":"role:admin","policy.csv":"g, argo, role:admin"}}'
	@HASH=$$(docker run --rm httpd:2.4-alpine htpasswd -bnBC 10 "" $(ARGO_PASSWORD) | tr -d ':\n\r'); \
	  test -n "$$HASH" || { echo "Couldn't hash the Argo CD password."; exit 1; }; \
	  $(ARGO) patch secret argocd-secret --type merge \
	    -p "{\"stringData\":{\"admin.password\":\"$$HASH\",\"accounts.argo.password\":\"$$HASH\"}}"
	@$(ARGO) rollout restart deploy argocd-server
	@$(ARGO) rollout status deploy argocd-server --timeout=300s
	@$(ARGO) rollout status deploy argocd-repo-server --timeout=300s
	@$(ARGO) rollout status statefulset argocd-application-controller --timeout=300s

# Applies every Application, then waits until each one is synced and healthy.
argo_deploy:
	@$(ARGO) apply -f argo/apps
	@echo "Waiting for the applications to sync. The first run pulls images and can take several minutes."
	@$(ARGO) wait -f argo/apps --for=jsonpath='{.status.sync.status}'=Synced --timeout=$(APP_TIMEOUT)
	@$(ARGO) wait -f argo/apps --for=jsonpath='{.status.health.status}'=Healthy --timeout=$(APP_TIMEOUT)

argo_status:
	$(ARGO) get applications

# --- Harbor -------------------------------------------------------------------

HARBOR_PASSWORD ?= Harbor12345
HARBOR          := kubectl --context $(KCTX) -n harbor

.PHONY: harbor_secrets harbor_proxy

# The Harbor chart generates new random secrets each time Argo CD renders it,
# which shows up as permanent drift. This target creates them once per cluster
# instead, and argo/apps/harbor.yaml refers to them by name.
harbor_secrets:
	@kubectl --context $(KCTX) create namespace harbor --dry-run=client -o yaml | kubectl --context $(KCTX) apply --server-side -f -
	@KCTX=$(KCTX) HARBOR_PASSWORD='$(HARBOR_PASSWORD)' ./scripts/harbor-secrets.sh

# Lets pods pull images with the same localhost:9002 names that Docker uses.
harbor_proxy:
	@$(HARBOR) apply -f argo/harbor-node-proxy.yaml
	@$(HARBOR) rollout status daemonset harbor-node-proxy --timeout=300s

# --- Sample images ------------------------------------------------------------

# Each folder in images/ that has a Dockerfile is built and pushed under the
# folder's name.

REGISTRY ?= localhost:9002
PROJECT  ?= library
IMAGES   ?= $(patsubst images/%/Dockerfile,%,$(wildcard images/*/Dockerfile))
# The commit that the images were built from, with -dirty for uncommitted changes.
TAG      ?= $(shell git describe --always --dirty --exclude '*')

# For docker_run. Set PORT only for a server, which must listen on port 8080.
IMAGE    ?= data-aggregation
PORT     ?=

.PHONY: docker_build docker_push docker_list docker_run

docker_build:
	@set -e; for image in $(IMAGES); do \
	  echo "Building $$image:$(TAG)"; \
	  docker build -t $(REGISTRY)/$(PROJECT)/$$image:$(TAG) images/$$image; \
	done

docker_push: docker_build
	@printf '%s' '$(HARBOR_PASSWORD)' | docker login $(REGISTRY) -u admin --password-stdin
	@set -e; for image in $(IMAGES); do \
	  docker push $(REGISTRY)/$(PROJECT)/$$image:$(TAG); \
	done
	@$(MAKE) --no-print-directory docker_list

docker_list:
	@HARBOR_PASSWORD='$(HARBOR_PASSWORD)' ./scripts/list-images.sh $(REGISTRY)

# Uses the most recently pushed tag unless you set TAG.
docker_run:
	@HARBOR_PASSWORD='$(HARBOR_PASSWORD)' python3 scripts/docker_run.py $(IMAGE) $(if $(PORT),--port $(PORT)) \
	  --registry $(REGISTRY) --project $(PROJECT) $(if $(filter file,$(origin TAG)),,--tag $(TAG))
