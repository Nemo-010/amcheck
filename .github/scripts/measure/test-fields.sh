#!/usr/bin/env bash
# Tests for the REQUIRES words (fields.sh). Pure logic, no docker.
# Exit 0 only when every case matches.
set -uo pipefail
here=$(cd "$(dirname "$0")" && pwd)
. "$here/fields.sh"
work=$(mktemp -d "${TMPDIR:-/tmp}/fields-test.XXXXXX") || exit 1
trap 'rm -rf "$work"' EXIT
fail=0
check() { if [ "$2" = "$3" ]; then echo "ok   $1"; else echo "FAIL $1: want [$2] got [$3]"; fail=1; fi; }

printf 'libnss3.so\n' > "$work/raw"
check "needs host libs: first missing entry, then Host_Libraries" \
  "nss3 asound2 Host_Libraries" \
  "$(requires_words "$work/raw" 'opengl=needs_libraries_from_host vulkan=needs_libraries_from_host opengl_missing=libasound.so.2 vulkan_missing=-')"
check "needs host libs, no missing name: marker only" \
  "nss3 Host_Libraries" \
  "$(requires_words "$work/raw" 'opengl=needs_libraries_from_host vulkan=needs_libraries_from_host opengl_missing=- vulkan_missing=-')"
check "vulkan stopped the app: its missing name is used" \
  "nss3 nosuchthing9 Host_Libraries" \
  "$(requires_words "$work/raw" 'opengl=no vulkan=needs_libraries_from_host opengl_missing=- vulkan_missing=libnosuchthing.so.9')"
check "OpenGL confirmed: no marker" \
  "OpenGL nss3" \
  "$(requires_words "$work/raw" 'opengl=yes vulkan=no opengl_missing=- vulkan_missing=-')"

[ "$fail" -eq 0 ] && echo "all field tests passed"
exit "$fail"
