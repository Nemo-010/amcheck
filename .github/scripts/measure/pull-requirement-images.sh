#!/usr/bin/env bash
# Pull the requirement images published by publish-req-images.yml and give them
# the local tags the measure scripts use by default.
# Usage: pull-requirement-images.sh
# Env: REQ_IMAGES      registry path prefix (default ghcr.io/kazam0180/amcheck-req)
#      REQ_IMAGES_TAG  tag to pull (default latest)
# The four images are base, xvfb, gl and evidence; each becomes
# amcheck-req-<name>:local.
set -euo pipefail

images=ghcr.io/kazam0180/amcheck-req
prefix=${REQ_IMAGES:-$images}
tag=${REQ_IMAGES_TAG:-latest}

for img in base xvfb gl evidence; do
  docker pull -q "$prefix-$img:$tag"
  docker tag "$prefix-$img:$tag" "amcheck-req-$img:local"
done
