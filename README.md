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

## Push an Image to Harbor

1. Sign in to the registry:

   ```sh
   docker login localhost:9002 -u admin
   ```

1. Tag and push an image to the default `library` project:

   ```sh
   docker pull alpine:3.22
   docker tag alpine:3.22 localhost:9002/library/alpine:3.22
   docker push localhost:9002/library/alpine:3.22
   ```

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
