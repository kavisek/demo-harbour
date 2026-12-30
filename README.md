# Run Harbor on a Local kind Cluster

This guide shows you how to run [Harbor](https://goharbor.io/), an open source
container registry, on a local Kubernetes cluster. The cluster runs in Docker
with [kind](https://kind.sigs.k8s.io/), and
[Argo CD](https://argo-cd.readthedocs.io/) deploys Harbor to it.

## Before You Begin

Install the following tools, and make sure that Docker is running:

- Docker
- kind v0.32.0
- kubectl
- OpenSSL
- jq
- Python 3

## Start the Cluster

1. Start the cluster:

   ```sh
   make start
   ```

   The first run pulls several images and can take several minutes. When the
   command finishes, it lists each service and the port it's running on.

1. Open a service in your browser:

   | Service | URL | Username | Password |
   |---|---|---|---|
   | Argo CD | http://localhost:9001 | `argo` | `argo` |
   | Harbor | http://localhost:9002 | `admin` | `Harbor12345` |

To list the services and ports again, run `make ports`.

> **Caution:** These credentials are public defaults, and Argo CD allows
> anonymous admin access. The ports are only reachable from your computer. Don't
> use this configuration on a shared cluster.

If kind reports that a port is already allocated, another cluster or container is
using port 9001 or 9002. Stop it, and then run `make start` again.

## Build and Push Images to Harbor

The `images` directory contains the following sample images:

- `data-aggregation`: a script that creates random sales, totals them by region,
  and then exits.
- `hello-python`: a small HTTP server.
- `hello-web`: a static web page.

1. Build the images and push them to the `library` project:

   ```sh
   make docker_push
   ```

   This command signs Docker in to Harbor. It tags each image with the current
   Git commit, and adds `-dirty` if you have uncommitted changes. To use a
   different tag, run `make docker_push TAG=v1`.

1. View the images in Harbor:

   ```sh
   make docker_list
   ```

To add an image, create a directory in `images` that contains a `Dockerfile`.
The directory name becomes the image name.

## Run an Image on Your Mac

To pull the `data-aggregation` image from Harbor and run it, run the following
command. It prints the totals and exits:

```sh
make docker_run
```

To run a server image, set `PORT`. The server must listen on port 8080, and it
runs until you press Control+C:

```sh
make docker_run IMAGE=hello-web PORT=8081
```

You can set the following variables:

| Variable | Default | Description |
|---|---|---|
| `IMAGE` | `data-aggregation` | The image name in the `library` project |
| `TAG` | Most recently pushed | The image tag |
| `PORT` | None | The port on your Mac, for server images |

To run an image with Docker directly, use its full name. Replace `TAG` with a tag
that `make docker_list` shows:

```sh
docker run --rm localhost:9002/library/data-aggregation:TAG
```

## Run an Image in the Cluster

Pods use the same image names as Docker on your Mac. On each node, a proxy
forwards `localhost:9002` to Harbor. The `library` project is public, so pods
don't need credentials to pull from it.

These steps use the `hello-python` image with the tag `v1`.

1. Push the images with a fixed tag:

   ```sh
   make docker_push TAG=v1
   ```

1. Create a deployment and wait until it's ready:

   ```sh
   kubectl --context kind-demo-harbour create deployment hello-python \
     --image=localhost:9002/library/hello-python:v1
   kubectl --context kind-demo-harbour rollout status deployment hello-python
   ```

1. Forward a local port to the deployment. This command runs until you press
   Control+C:

   ```sh
   kubectl --context kind-demo-harbour port-forward deployment/hello-python 8082:8080
   ```

1. In a second terminal, send a request:

   ```sh
   curl http://localhost:8082
   ```

1. Delete the deployment:

   ```sh
   kubectl --context kind-demo-harbour delete deployment hello-python
   ```

> **Note:** If you push a change under a tag that a node has already pulled, the
> node keeps using its cached copy. Use a new tag for each change.

## Change or Add an Application

Each file in `argo/apps` is an Argo CD `Application`. To change Harbor, edit
`valuesObject` in `argo/apps/harbor.yaml`. To add a service, add a file to
`argo/apps`.

To apply your changes, run the following command:

```sh
make argo_deploy
```

To expose a new service on localhost, do the following:

1. Add a port mapping to `kind-config.yaml`. Use the next free host port, and set
   the NodePort to 30000 plus the last three digits of the host port. For
   example, host port 9003 maps to NodePort 30003.
1. Set the same `nodePort` on the service.
1. Recreate the cluster, because kind sets port mappings only at creation.

## Stop the Cluster

Delete the cluster:

```sh
make stop
```

> **Caution:** This command permanently deletes all data in the cluster,
> including the images that you pushed to Harbor.

## Contribute

See [CONTRIBUTING.md](CONTRIBUTING.md). To report a security problem, see
[SECURITY.md](SECURITY.md).

## License

This project is licensed under the [MIT License](LICENSE).
