#!/usr/bin/env bash
# Lists every NodePort service in the cluster with the localhost port that kind
# maps to it, and whether that port answers HTTP requests.
set -euo pipefail

cluster=$1
row='%-24s %-12s %-24s %s\n'

mappings=$(docker port "${cluster}-control-plane")
services=$(kubectl --context "kind-${cluster}" get svc -A -o go-template='{{range .items}}{{$m := .metadata}}{{range .spec.ports}}{{if .nodePort}}{{$m.namespace}} {{$m.name}} {{.nodePort}}{{"\n"}}{{end}}{{end}}{{end}}')

echo
printf "$row" SERVICE NAMESPACE URL STATUS
while read -r namespace name node_port; do
  [ -n "$name" ] || continue
  host_port=$(awk -v p="${node_port}/tcp" '$1 == p {sub(/.*:/, "", $3); print $3}' <<<"$mappings")
  if [ -z "$host_port" ]; then
    printf "$row" "$name" "$namespace" "-" "not mapped to localhost"
    continue
  fi
  url="http://localhost:${host_port}"
  if curl -fsS -o /dev/null --max-time 5 "$url" 2>/dev/null; then status=active; else status="not responding"; fi
  printf "$row" "$name" "$namespace" "$url" "$status"
done <<<"$services"
echo
