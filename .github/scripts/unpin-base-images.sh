#!/usr/bin/env bash
# Removes the pinned digests of the official base images from the Dockerfiles in the working
# directory, so the images are tested and built with the latest version of the tag.
# The Dockerfiles in the repository keep the digests of upstream, to prevent merge conflicts.
#
# PostgreSQL is not pinned in its Dockerfile. Martin is not changed, it is updated manually.
set -euo pipefail

images='nginx|python|debian|node'

mapfile -t dockerfiles < <(git ls-files | grep -E '(^|/|\.)Dockerfile$')
sed -E -i "s/^(FROM ($images):[^@[:space:]]+)@sha256:[0-9a-f]{64}/\1/" "${dockerfiles[@]}"

if grep -HnE "^FROM ($images):[^[:space:]]*@" "${dockerfiles[@]}"; then
  echo "Base images are still pinned" >&2
  exit 1
fi

grep -HE "^FROM ($images):" "${dockerfiles[@]}"
