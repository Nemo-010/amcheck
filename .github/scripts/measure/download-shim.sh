#!/usr/bin/env bash
# Pass-through wrapper for wget and curl, installed under a directory that
# comes first on PATH while sizes are measured. Name the link after the tool
# (wget or curl); the wrapper runs the real binary from /usr/bin.
#
# After each call it records every regular file the call wrote in the
# current directory and newer than the call's start, as
#   <bytes><TAB><path><TAB><tool>
# appended to $MEASURE_DLOG. Files written elsewhere (-O into another
# directory) are not recorded; AM install scripts write into their tmp dir.
set -uo pipefail

tool=$(basename "$0")
real="/usr/bin/$tool"
if [ ! -x "$real" ]; then
  echo "download-shim: $real not found" >&2
  exit 127
fi

marker=$(mktemp "${RUNNER_TEMP:-/tmp}/dl-marker.XXXXXX") || exit 1
touch "$marker"
"$real" "$@"
rc=$?

if [ -n "${MEASURE_DLOG:-}" ]; then
  find . -maxdepth 1 -type f -newer "$marker" -print0 |
    while IFS= read -r -d '' f; do
      printf '%s\t%s\t%s\n' "$(stat -c %s -- "$f")" "$f" "$tool" >> "$MEASURE_DLOG"
    done
fi
rm -f "$marker"
exit "$rc"
