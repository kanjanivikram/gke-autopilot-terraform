#!/usr/bin/env bash
# Every image in workloads/ is pinned by digest. This checks that each one
# exists, and that the production overlay uses the linux/amd64 part of the same
# vLLM image. Needs docker buildx and jq, and doesn't download the images.
set -euo pipefail
cd "$(dirname "$0")/.."

images="$(grep -rhoE 'image: +[^ ]+' workloads | sed -E 's/image: +//' | sort -u)"
while read -r image; do
  [[ "$image" =~ @sha256:[0-9a-f]{64}$ ]] || { echo "NOT PINNED  $image"; exit 1; }
  docker buildx imagetools inspect "$image" > /dev/null
  echo "EXISTS  $image"
done <<< "$images"

vllm="$(grep 'vllm/vllm-openai' <<< "$images")"
amd64="$(docker buildx imagetools inspect --raw "$vllm" | jq -r '[.manifests[] | select(.platform.os == "linux" and .platform.architecture == "amd64") | .digest][0]')"
grep -q "digest: $amd64" workloads/overlays/production/kustomization.yaml || { echo "The production overlay should use $amd64"; exit 1; }
echo "MATCH   production overlay uses $amd64"
