#!/usr/bin/env bash
# Measure one installed app and write its size record.
# Usage: measure-app.sh <opt-root> <install-dir-name> <app> <dlog> <out-file>
#   opt-root          directory holding installed apps (/opt in CI)
#   install-dir-name  the app's directory under opt-root
#   app               the app name the sweep uses
#   dlog              download log written by download-shim.sh
#   out-file          where the record goes
# Record: "<app> dload=<bytes> install=<bytes|-> appimage=<yes|no> main=<bytes|->"
#   dload    largest file any logged download wrote, 0 when none was logged
#   install  apparent size of the whole app directory, GNU du -sb
#   install is "-" for AppImages (install would equal dload)
#   main     byte size of the main executable, for the AppImage check
set -euo pipefail

if [ "$#" -ne 5 ]; then
  echo "usage: measure-app.sh <opt-root> <install-dir-name> <app> <dlog> <out-file>" >&2
  exit 2
fi
root=$1 dir=$2 app=$3 dlog=$4 out=$5
appdir="$root/$dir"
[ -d "$appdir" ] || { echo "measure-app: no directory $appdir" >&2; exit 1; }

# dload: the largest logged download, 0 if none
dload=0
if [ -s "$dlog" ]; then
  dload=$(awk -F'\t' 'BEGIN{m=0} $1+0>m {m=$1+0} END{print m}' "$dlog")
fi

# AppImage: ELF magic at offset 0 and "AI\x02" at offset 8
main="$appdir/$dir"
appimage=no
main_bytes=-
if [ -f "$main" ]; then
  main_bytes=$(stat -c %s -- "$main")
  elf=$(head -c 4 "$main" | od -An -tx1 | tr -d ' \n')
  ai=$(dd if="$main" bs=1 skip=8 count=3 2>/dev/null | od -An -tx1 | tr -d ' \n')
  if [ "$elf" = 7f454c46 ] && [ "$ai" = 414902 ]; then
    appimage=yes
  fi
else
  main_bytes=-
fi

install=$(du -sb -- "$appdir" | cut -f1)
if [ "$appimage" = yes ]; then
  install_field=-
else
  install_field=$install
fi

printf '%s dload=%s install=%s appimage=%s main=%s\n' \
  "$app" "$dload" "$install_field" "$appimage" "$main_bytes" > "$out"
cat "$out"
