#!/usr/bin/env python3
"""Pull an image from Harbor and run it."""

import argparse
import base64
import json
import os
import sys
import urllib.error
import urllib.request


def latest_tag(registry, project, image):
    """Return the most recently pushed tag of an image."""
    url = (
        f"http://{registry}/api/v2.0/projects/{project}/repositories/{image}"
        "/artifacts?with_tag=true&page_size=100"
    )
    password = os.environ.get("HARBOR_PASSWORD", "Harbor12345")
    token = base64.b64encode(f"admin:{password}".encode()).decode()
    request = urllib.request.Request(url, headers={"Authorization": f"Basic {token}"})
    try:
        with urllib.request.urlopen(request, timeout=10) as response:
            artifacts = json.load(response)
    except urllib.error.HTTPError as error:
        sys.exit(f"Couldn't find {project}/{image} in Harbor (HTTP {error.code}). Run 'make docker_list'.")
    except OSError:
        sys.exit(f"Couldn't reach Harbor at http://{registry}. Run 'make start' first.")

    tags = [tag for artifact in artifacts for tag in artifact["tags"] or []]
    if not tags:
        sys.exit(f"{project}/{image} has no tags in Harbor.")
    return max(tags, key=lambda tag: tag["push_time"])["name"]


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("image", nargs="?", default="data-aggregation")
    parser.add_argument("--tag", help="default: the most recently pushed tag")
    parser.add_argument("--port", type=int, help="for a server: port on this computer to publish port 8080 on")
    parser.add_argument("--registry", default="localhost:9002")
    parser.add_argument("--project", default="library")
    args = parser.parse_args()

    tag = args.tag or latest_tag(args.registry, args.project, args.image)
    ref = f"{args.registry}/{args.project}/{args.image}:{tag}"
    command = ["docker", "run", "--rm", "--init", "--pull", "always"]
    if args.port:
        command += ["-p", f"127.0.0.1:{args.port}:8080"]
        print(f"Running {ref} at http://localhost:{args.port}. Press Control+C to stop.", flush=True)
    else:
        print(f"Running {ref}", flush=True)
    command.append(ref)
    # Replace this process with Docker, so that Control+C goes to the container.
    os.execvp(command[0], command)


if __name__ == "__main__":
    main()
