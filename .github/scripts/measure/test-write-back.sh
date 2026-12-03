#!/usr/bin/env bash
# Tests for Phase 3 (write-back.sh). Needs docker with the site tool image.
# Builds a fixture site from real app files, runs write-back on a fixture
# results directory, and checks each app file. Exit 0 only when all pass.
set -uo pipefail

here=$(cd "$(dirname "$0")" && pwd)
. "$here/fields.sh"
image=${SITE_TOOL_IMAGE:-registry.gitlab.com/kazam0180/pla-site-tool@sha256:68d5c14834ad12b106267109fc2c12ad9fccf4ce69444b2a4a238f6c13906f0d}
work=$(mktemp -d "${RUNNER_TEMP:-${TMPDIR:-/tmp}}/wb-test.XXXXXX") || exit 1
cleanup() {
  docker run --rm -v "$work":/w --entrypoint sh "$image" -c 'rm -rf /w/* /w/.[!.]* 2>/dev/null' >/dev/null 2>&1 || true
  rm -rf "$work" 2>/dev/null || true
}
trap cleanup EXIT
fail=0
check() {  # check <name> <want> <got>
  if [ "$2" = "$3" ]; then echo "ok   $1"; else echo "FAIL $1"; echo "     want: [$2]"; echo "     got:  [$3]"; fail=1; fi
}

# fixture site: a real app file (007) and a real archive app file (zk), copied under other names
site="$work/site"; mkdir -p "$site/apps"
src=$(cd "$here/../../.." && pwd)/../work/pla/apps
[ -d "$src" ] || src=/workspace/work/pla/apps
cp "$src/007-nightfire-remastered" "$site/apps/007-nightfire-remastered"
cp "$src/007-nightfire-remastered" "$site/apps/glapp"
cp "$src/zk" "$site/apps/zk"
cp "$src/0ad" "$site/apps/bad-dload"
cp "$src/007-nightfire-remastered" "$site/apps/unmeasured"
for f in 007-nightfire-remastered glapp zk bad-dload unmeasured; do cp "$site/apps/$f" "$work/before-$f"; done

res="$work/results"; mkdir -p "$res"
cat > "$res/sizes" <<'L'
007-nightfire-remastered dload=130520867 install=- appimage=yes ai_file=007-nightfire-remastered.real ai_bytes=130520867
glapp dload=130520867 install=- appimage=yes ai_file=glapp.real ai_bytes=130520867
zk dload=11082007 install=19434125 appimage=no ai_file=- ai_bytes=-
bad-dload dload=abc install=- appimage=no ai_file=- ai_bytes=-
L
cat > "$res/requires-raw" <<'L'
007-nightfire-remastered libGL.so.1 libasound.so.2
glapp libGL.so.1 libnss3.so
zk 
bad-dload libz.so.1
L
# FIXTURE values, not measurements: the real probe for 007 gives needs_libraries_from_host.
cat > "$res/probes" <<'L'
007-nightfire-remastered opengl=yes vulkan=no
glapp opengl=needs_libraries_from_host vulkan=needs_libraries_from_host
L

SITE_TOOL_IMAGE="$image" bash "$here/write-back.sh" "$site" "$res" > "$work/run.txt" 2>&1
echo "write-back exit $?"

# 1. OpenGL confirmed: SIZE and the REQUIRES words, GL soname dropped
check "007: SIZE and OpenGL, libGL soname dropped" \
  "# SIZE: 130520867|# REQUIRES: OpenGL asound2" \
  "$(grep -E '^# (SIZE|REQUIRES):' "$site/apps/007-nightfire-remastered" | paste -sd'|' -)"

# 2. probe could not launch: the GL soname stays as GL1, and nss3 is named nss3
check "glapp: GL soname kept (probe not confirmed)" \
  "# SIZE: 130520867|# REQUIRES: GL1 nss3" \
  "$(grep -E '^# (SIZE|REQUIRES):' "$site/apps/glapp" | paste -sd'|' -)"

# 3. archive app, measured and nothing needed: SIZE with install, REQUIRES removed
check "zk: SIZE with install, no REQUIRES line" \
  "# SIZE: 11082007 19434125" \
  "$(grep -E '^# (SIZE|REQUIRES):' "$site/apps/zk" | paste -sd'|' -)"

# 4. a bad size is rejected by the round trip and the file is restored
check "bad-dload: restored byte for byte" "same" "$(cmp -s "$work/before-bad-dload" "$site/apps/bad-dload" && echo same || echo changed)"
check "bad-dload: listed as rejected" "1" "$(grep -c '^bad-dload rejected' "$res/write-back.txt")"

# 5. an app with no measurement is not touched
check "unmeasured: not in the manifest, unchanged" "same" "$(cmp -s "$work/before-unmeasured" "$site/apps/unmeasured" && echo same || echo changed)"

# 6. the manifest is written and sorted
check "manifest has one line for each measured app" "4" "$(grep -c . "$res/write-back.txt")"

# 7. every written file still passes the site's validator on its own
for f in 007-nightfire-remastered glapp zk; do
  check "validate-apps passes: $f" "ok" "$(docker run --rm -v "$site":/site -w /site --entrypoint sh "$image" -c "pla-site-tool -i apps/$f validate-apps >/dev/null 2>&1 && echo ok || echo fail")"
done

# planted defect: a SIZE value with an extra token must be refused by the
# round trip. Writes it into a copy and checks that validate-apps rejects it.
cp "$src/zk" "$work/plant-zk"
bash "$here/write-app-fields.sh" "$work/plant-zk" --size "1 2 3"
check "planted: extra-token SIZE fails validate-apps" "fail" "$(docker run --rm -v "$work":/w -w /w --entrypoint sh "$image" -c 'pla-site-tool -i plant-zk validate-apps >/dev/null 2>&1 && echo ok || echo fail')"

[ "$fail" -eq 0 ] && echo "all write-back tests passed"
exit "$fail"
