#!/usr/bin/env bash
# Lists every image in every Harbor project, with its tags, size, and push time.
set -euo pipefail

registry=$1
row='%-36s %-20s %-10s %s\n'

api() {
  curl -fsS --max-time 10 -u "admin:${HARBOR_PASSWORD}" "http://${registry}/api/v2.0/$1" ||
    { echo "Couldn't reach Harbor at http://${registry}. Run 'make start' first." >&2; return 1; }
}

repositories=$(api 'repositories?page_size=100' | jq -r '.[].name')
if [ -z "$repositories" ]; then
  echo "Harbor has no images. To add the sample images, run 'make images_push'."
  exit 0
fi

echo
printf "$row" IMAGE TAG SIZE PUSHED
while read -r repository; do
  project=${repository%%/*}
  # Harbor expects slashes inside a repository name to be encoded twice.
  name=$(jq -rn --arg n "${repository#*/}" '$n | @uri | @uri')
  artifacts=$(api "projects/${project}/repositories/${name}/artifacts?page_size=100&with_tag=true" |
    jq -r '.[] | . as $a | ((.tags // []) | map(.name) | if . == [] then ["<untagged>"] else . end)[]
      | [., "\($a.size / 1048576 * 10 | round / 10)MB", $a.push_time[:19] + "Z"] | @tsv')
  while IFS=$'\t' read -r tag size pushed; do
    [ -n "$tag" ] && printf "$row" "${registry}/${repository}" "$tag" "$size" "$pushed"
  done <<<"$artifacts"
done <<<"$repositories"
echo
