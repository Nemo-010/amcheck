#!/usr/bin/env bash
# Turn one app's measurements into site fields. Sourced, not run.
#
#   size_field <sizes-line>
#     "<app> dload=N install=X|- ..." -> "N" or "N X" (SIZE value, bytes).
#     Prints nothing when dload is 0 (no download was logged).
#
#   requires_words <raw-sonames-file> <probe-line>
#     Prints the REQUIRES words, space separated, features first:
#       OpenGL   when the probe says opengl=yes
#       Vulkan   when the probe says vulkan=yes
#       then one entry per remaining soname (soname-name.sh rule).
#     A soname the probe already covers is dropped: libGL/libEGL/libGLX/
#     libGLESv2 when opengl=yes, libvulkan.so.* when vulkan=yes.
#     Prints nothing when the list is empty.

_field_value() {  # _field_value <key> <record>
  local rec=$2 kv
  for kv in $rec; do
    case "$kv" in "$1="*) printf '%s\n' "${kv#"$1="}"; return 0 ;; esac
  done
  return 1
}

size_field() {
  local rec=$1 dload install
  dload=$(_field_value dload "$rec") || return 1
  install=$(_field_value install "$rec") || install="-"
  if [ "$dload" = 0 ] || [ -z "$dload" ]; then return 0; fi
  if [ "$install" = "-" ] || [ -z "$install" ]; then
    printf '%s\n' "$dload"
  else
    printf '%s %s\n' "$dload" "$install"
  fi
}

requires_words() {  # requires_words <raw-file> <probe-line>
  local raw=$1 probe=$2 here
  here=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
  local gl vk words="" s entry
  gl=$(_field_value opengl "$probe" || echo unknown)
  vk=$(_field_value vulkan "$probe" || echo unknown)
  [ "$gl" = yes ] && words="OpenGL"
  [ "$vk" = yes ] && words="${words:+$words }Vulkan"
  [ -f "$raw" ] || { printf '%s\n' "$words"; return 0; }
  while IFS= read -r s; do
    [ -n "$s" ] || continue
    if [ "$gl" = yes ] && printf '%s\n' "$s" | grep -qE '^libGL\.so\.|^libEGL\.so|^libGLX|^libGLESv2\.so'; then continue; fi
    if [ "$vk" = yes ] && printf '%s\n' "$s" | grep -qE '^libvulkan\.so\.'; then continue; fi
    entry=$(bash "$here/soname-name.sh" "$s")
    words="${words:+$words }$entry"
  done < "$raw"
  printf '%s\n' "$words"
}
