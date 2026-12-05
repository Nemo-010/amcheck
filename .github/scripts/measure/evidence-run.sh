#!/usr/bin/env bash
# Runs evidence.sh in the base container (binutils is installed there, not on the host).
# Usage: evidence-run.sh <root> <app> <out-file>
set -uo pipefail
here=$(cd "$(dirname "$0")" && pwd)
[ "$#" -eq 3 ] || { echo "usage: evidence-run.sh <root> <app> <out-file>" >&2; exit 2; }
root=$(cd "$1" && pwd); app=$2; out=$3
base=${REQ_BASE:-amcheck-req-base:local}
docker run --rm --network none -v "$root":/t:ro -v "$here":/scripts:ro "$base" bash -c \
  'apt-get update -qq >/dev/null 2>&1; apt-get install -y -qq binutils >/dev/null 2>&1; bash /scripts/evidence.sh /t "$0"' "$app" > "$out" 2> "$out.err"
rc=$?
[ "$rc" -eq 0 ] || { echo "evidence-run: failed for $app (rc $rc)" >&2; exit 1; }
