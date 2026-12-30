# Run Harbor on a Local Kubernetes Cluster

## Purpose

This project runs [Harbor](https://goharbor.io/), an open source container
registry, on a Kubernetes cluster on your computer. The cluster runs in Docker
with [kind](https://kind.sigs.k8s.io/), and
[Argo CD](https://argo-cd.readthedocs.io/) deploys Harbor to it. Use it to build
images, push them to a private registry, and run them on your Mac or in the
cluster. It's for developers who want to try Harbor without a cloud account.

## QuickStart

Before you begin, install the following tools, and make sure that Docker is
running:

- Docker
- kind v0.32.0
- kubectl
- Git
- GNU Make
- curl
- OpenSSL
- jq
- Python 3

To start the cluster and push the sample images, do the following:

1. Clone the repository and go to its directory:

   ```sh
   git clone https://github.com/kavisek/demo-harbour.git
   cd demo-harbour
   ```

2. Start the cluster:

   ```sh
   make start
   ```

   The first run pulls several images and can take several minutes. When the
   command finishes, it lists each service, its URL, and whether it responds.

3. Build the sample images and push them to Harbor:

   ```sh
   make docker_push
   ```

   This command signs Docker in to Harbor, and then lists the images that Harbor
   contains.

4. Open a service in your browser:

   | Service | URL | Sign-in |
   |---|---|---|
   | Argo CD | [localhost:9001](http://localhost:9001) | `argo` / `argo` |
   | Harbor | [localhost:9002](http://localhost:9002) | `admin` / `Harbor12345` |

> **Warning:** These credentials are public defaults, and Argo CD allows
> anonymous admin access. The ports are reachable only from your computer. Don't
> use this configuration on a shared cluster.

The following image shows the sample images in the Harbor `library` project:

![Harbor library project that lists the data-aggregation, hello-web, and hello-python repositories](images/harbor-library.png)

## Use Cases

### Run an Image on Your Mac

Use this command to check that an image in Harbor works. It pulls the
`data-aggregation` image and runs it:

```sh
make docker_run
```

The script creates random sales, prints the totals for each region, and exits.

To run a server image, set `PORT`. The server must listen on port 8080 in the
container, and it runs until you press Control+C:

```sh
make docker_run IMAGE=hello-web PORT=8081
```

To run an image with Docker directly, use its full name:

```sh
docker run --rm localhost:9002/library/data-aggregation:TAG
```

Replace `TAG` with a tag that `make docker_list` shows, for example `v1`.

### Run an Image in the Cluster

Use these steps to run an image from Harbor as a Kubernetes deployment. The
`library` project is public, so pods don't need credentials to pull from it.

1. Push the images with the tag `v1`:

   ```sh
   make docker_push TAG=v1
   ```

2. Create a deployment:

   ```sh
   kubectl --context kind-demo-harbour create deployment hello-python \
     --image=localhost:9002/library/hello-python:v1
   ```

3. Wait until the deployment is ready:

   ```sh
   kubectl --context kind-demo-harbour rollout status deployment hello-python
   ```

4. Forward a local port to the deployment. This command runs until you press
   Control+C:

   ```sh
   kubectl --context kind-demo-harbour port-forward deployment/hello-python 8082:8080
   ```

5. In a second terminal, send a request:

   ```sh
   curl http://localhost:8082
   ```

   The output is the following:

   ```json
   {"message": "Hello from Harbor"}
   ```

6. To stop forwarding the port, press Control+C in the first terminal.

7. Delete the deployment:

   ```sh
   kubectl --context kind-demo-harbour delete deployment hello-python
   ```

### Add an Image

To push your own image, create a directory in `images` that contains a
`Dockerfile`, and then run `make docker_push`. The directory name becomes the
image name.

The `images` directory contains the following samples:

- `data-aggregation`: a script that creates random sales, totals them by region,
  and then exits.
- `hello-python`: a small HTTP server.
- `hello-web`: a web server with one static page.

### Change or Add a Service

Argo CD deploys each `Application` in `argo/apps`. To change Harbor, edit
`valuesObject` in `argo/apps/harbor.yaml`. To add a service, add a file to
`argo/apps`. Then apply your changes:

```sh
make argo_deploy
```

The command finishes when every application is synced and healthy.

To expose a new service on localhost, do the following:

1. Add a port mapping to `kind-config.yaml`. Use the next free host port, and set
   the NodePort to 30000 plus the last three digits of the host port. For
   example, host port 9003 maps to NodePort 30003.

2. Set the same `nodePort` on the service.

3. To recreate the cluster, run `make stop`, and then run `make start`. kind sets
   port mappings only when it creates a cluster.

> **Caution:** Recreating the cluster permanently deletes all data in it,
> including the images that you pushed to Harbor.

## Architecture

The following diagram shows how images reach Harbor, and how the cluster pulls
them. Notice that cluster nodes go through a proxy.

```mermaid
%%{init: {"flowchart": {"nodeSpacing": 40, "rankSpacing": 60}}}%%
flowchart LR
    docker([Docker on Mac]):::entry
    chart[Harbor Helm chart]:::external
    subgraph cluster [kind cluster]
        node[Cluster node]:::service
        proxy[Node proxy]:::service
        argocd[Argo CD]:::service
        harbor[Harbor]:::service
        storage[(Image storage)]:::data
    end
    chart -->|chart| argocd
    argocd -->|deploys| harbor
    docker -->|push and pull| harbor
    node -->|pulls| proxy
    proxy -->|forwards| harbor
    harbor -->|stores| storage

    classDef entry fill:#e8f0fe,stroke:#1a73e8,color:#174ea6,stroke-width:2px
    classDef service fill:#e6f4ea,stroke:#188038,color:#0d652d,stroke-width:2px
    classDef data fill:#fef7e0,stroke:#b06000,color:#6b3a00,stroke-width:2px
    classDef external fill:#f1f3f4,stroke:#5f6368,color:#202124,stroke-width:2px,stroke-dasharray:5 3
    style cluster fill:none,stroke:#80868b,stroke-dasharray:4 4
```

Docker on your Mac pushes and pulls images at `localhost:9002`. On a cluster node,
that address is the node itself, so a proxy on each node forwards it to Harbor.
As a result, the same image name works in both places. Argo CD reads the Harbor
Helm chart from the internet and deploys it, and Harbor stores the images on a
volume in the cluster.

## Commands

| Command | Description |
|---|---|
| `make start` | Creates the cluster, deploys the services, and lists their ports |
| `make stop` | Deletes the cluster and all data in it |
| `make status` | Shows the nodes, pods, and Argo CD applications |
| `make ports` | Lists the services, their URLs, and whether they respond |
| `make argo_deploy` | Applies the changes that you made in `argo/apps` |
| `make docker_build` | Builds the images in `images` |
| `make docker_push` | Builds the images and pushes them to Harbor |
| `make docker_list` | Lists the images in Harbor |
| `make docker_run` | Runs an image from Harbor |

## Configuration

To set a variable, add it to a command, for example `make docker_push TAG=v2`:

| Variable | Used by | Default | Description |
|---|---|---|---|
| `TAG` | `docker_build`, `docker_push` | Current Git commit | The image tag. The default ends in `-dirty` if you have uncommitted changes. |
| `TAG` | `docker_run` | Most recently pushed | The image tag to run |
| `IMAGES` | `docker_build`, `docker_push` | Every image in `images` | The images to build, separated by spaces |
| `IMAGE` | `docker_run` | `data-aggregation` | The image to run from the `library` project |
| `PORT` | `docker_run` | None | The port on your Mac that a server image uses |

## Development

To propose a change, see [Contribute to demo-harbour](CONTRIBUTING.md). To report
a security problem, see the [security policy](SECURITY.md).

## Clean Up

> **Caution:** This command permanently deletes the cluster and all data in it,
> including the images that you pushed to Harbor.

To delete the cluster, run the following command:

```sh
make stop
```

## Troubleshoot

| Symptom | Fix |
|---|---|
| `make start` reports that a port is already allocated | Another cluster or container is using port 9001 or 9002. Stop it, and then run `make start` again. |
| `make docker_run` reports that a port is already allocated | An earlier container is still running. Stop it, or set a different `PORT`. |
| A pod runs an old version of an image | The node uses its cached copy of the tag. Push each change with a new tag. |
| A pod can't pull an image from `localhost:9002` | To deploy the node proxy again, run `make harbor_proxy`. |

## License

This project is licensed under the [MIT License](LICENSE).

## References

- [Pulling and Pushing Images in the Docker Client](https://goharbor.io/docs/2.14.0/working-with-projects/working-with-images/pulling-pushing-images/): how to use Docker and Kubernetes with Harbor.
- [Deploying Harbor with Helm](https://goharbor.io/docs/main/install-config/harbor-ha-helm/): how to configure and install the Harbor Helm chart.
- [Local Registry](https://kind.sigs.k8s.io/docs/user/local-registry/): another way to use a local registry with kind.
- [Helm in Argo CD](https://argo-cd.readthedocs.io/en/stable/user-guide/helm/): how Argo CD deploys Helm charts, including charts that generate random data.
