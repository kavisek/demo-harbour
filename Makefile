# Local kind cluster that runs Harbor, deployed by Argo CD.
#
#   make start     # create the cluster, install Argo CD, deploy the apps, list ports
#   make stop      # delete the cluster and all data in it
#   make status    # nodes, pods, and Argo CD applications
#   make ports     # services and the localhost ports they are running on

CLUSTER := demo-harbour

.DEFAULT_GOAL := help
.PHONY: help start stop status ports

help:
	@sed -n 's/^#   //p' Makefile

include Makefile.kind Makefile.argo Makefile.harbor

# Sequential on purpose: each step needs the one before it.
start:
	@$(MAKE) --no-print-directory kind_create
	@$(MAKE) --no-print-directory argo_start
	@$(MAKE) --no-print-directory harbor_secrets
	@$(MAKE) --no-print-directory argo_deploy
	@$(MAKE) --no-print-directory ports

stop: kind_delete

status: kind_status argo_status

ports:
	@./scripts/ports.sh $(CLUSTER)
