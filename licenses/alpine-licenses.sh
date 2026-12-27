#!/bin/sh
# Copies the license texts of all installed Alpine packages, which do not contain the texts themselves.
# Usage: alpine-licenses.sh <directory with SPDX texts> <target directory>
set -eu

texts="$1"
target="$2"
mkdir -p "$target"

for db in /lib/apk/db/installed /usr/lib/apk/db/installed; do
  if [ -f "$db" ]; then
    sed -n 's/^L://p' "$db"
  fi
done | tr -s ' ()' '\n' | sort -u | while read -r id; do
  if [ -n "$id" ] && [ -f "$texts/$id.txt" ]; then
    cp "$texts/$id.txt" "$target/$id.txt"
  fi
done

# The GPL applies to BusyBox, which is part of every Alpine image
test -s "$target/GPL-2.0-only.txt"
