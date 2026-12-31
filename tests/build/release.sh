#!/bin/bash
# openwrt/release-assemble.sh and the check of the store before it (ENK-BUILD-015): nothing is
# assembled unless the store a build would read gives what it has to (the public files at the lock's
# address; every file from a store that ENKRNETT_STORE names, and from the offline place), and the
# build report says which places were asked. And the record of the release directory, which is all CI
# keeps of a build (ENK-BUILD-017): no file that SHA256SUMS lists. No network: a lock of a few small
# files, and a stand-in for curl where the store is an address.
#
#   tests/build/release.sh
set -euo pipefail
REPO=$(cd "$(dirname "$0")/../.." && pwd)
T=$(mktemp -d)
trap 'rm -rf "$T"' EXIT
unset ROOT ENKRNETT_CACHE_DIR ENKRNETT_STORE
failures=0

run() { rc=0; out=$("$@" 2>&1) || rc=$?; }
expect() {
  local what=$1; shift
  if "$@"; then echo "ok    $what"; else echo "FAIL  $what (exit $rc)"; printf '%s\n' "$out" | sed 's/^/      /'; failures=$((failures + 1)); fi
}
says() { [[ "$out" == *"$1"* ]]; }
sha_of() { local s; s=$(sha256sum < "$1"); echo "${s%% *}"; }

# ----- a tree of one profile, at version 9.9.9 --------------------------------------------------
R="$T/repo"
STORE_ADDRESS=https://store.invalid/releases/download/9.9.9-1
UP=https://upstream.invalid/releases/9.9.9
mkdir -p "$R/openwrt/lock/packages" "$R/openwrt/lock/notices" "$R/openwrt/package/enkrnett" "$R/openwrt/out/images" \
  "$R/ui" "$R/tests/browser" "$T/files" "$T/bin"
cp "$REPO"/openwrt/{lib.sh,store.sh,release-assemble.sh,source_document.py} "$R/openwrt/"
printf 'version = "9.9.9"\n' > "$R/Cargo.toml"
printf 'PKG_VERSION:=9.9.9\n' > "$R/openwrt/package/enkrnett/Makefile"
echo '{"version": "9.9.9"}' > "$R/ui/package.json"; echo '{"version": "9.9.9"}' > "$R/tests/browser/package.json"
echo lock > "$R/Cargo.lock"; echo '{}' > "$R/ui/package-lock.json"
echo apk > "$R/openwrt/out/enkrnett-9.9.9-r1.apk"; mkdir -p "$R/openwrt/patches"
mkdir -p "$R/openwrt/profiles/p"; echo '{"target": "t/a", "package_arch": "x"}' > "$R/openwrt/profiles/p/profile.json"
printf 'img' > "$R/openwrt/out/images/enkrnett-9.9.9-9.9-p-sysupgrade.bin"
echo '{"profile": "p", "built_twice_identical": true, "images": [{"file": "enkrnett-9.9.9-9.9-p-sysupgrade.bin", "size": 3, "sha256": "0"}]}' \
  > "$R/openwrt/out/images/enkrnett-9.9.9-9.9-p.build.json"

# Three files of the build and one of the source: the lock names each by its hash.
printf 'an SDK\n' > "$T/files/sdk"; printf 'an Image Builder\n' > "$T/files/ib"; printf 'a package\n' > "$T/files/one"
printf 'a source\n' > "$T/files/source"
SDK=$(sha_of "$T/files/sdk"); IB=$(sha_of "$T/files/ib"); ONE=$(sha_of "$T/files/one"); SOURCE=$(sha_of "$T/files/source")
inputs() { # [store address]
  cat > "$R/openwrt/lock/inputs.json" <<X
{"format": 2, "openwrt": {"baseline": "9.9", "release": "9.9.9", ${1:+\"store\": \"$1\",} "targets": {"t/a": {
  "sdk": {"url": "$UP/targets/t/a/sdk.tar.zst", "sha256": "$SDK"},
  "image_builder": {"url": "$UP/targets/t/a/ib.tar.zst", "sha256": "$IB"}}}}}
X
}
inputs "$STORE_ADDRESS"
cat > "$R/openwrt/lock/packages/p.json" <<X
{"format": 2, "profile": "p", "read_on": "2000-01-02", "source": {"branch": "openwrt-9.9", "target_revision": "r1-aaaa",
  "feed_revision_not_later_than": "bbbb", "feeds": []},
 "from_image_builder": [{"name": "kernel", "version": "6.0-r1", "file": "kernel.apk", "origin": "feeds/base/kernel/linux", "license": "GPL-2.0-only"}],
 "packages": [{"name": "one", "version": "1.0", "read_from": "$UP/packages/x/base/one.apk", "sha256": "$ONE", "origin": "feeds/base/libs/one", "license": null}]}
X
cat > "$R/openwrt/lock/source.json" <<X
{"format": 1, "repository": "https://upstream.invalid/openwrt.git",
 "trees": [{"commit": "aaaa", "file": "openwrt-aaaa.tar", "sha256": "$SOURCE"}, {"commit": "bbbb", "file": "openwrt-bbbb.tar", "sha256": "$SOURCE"}],
 "targets": {"t/a": [{"file": "config.buildinfo", "sha256": "$SOURCE", "read_from": "$UP/targets/t/a/config.buildinfo"},
   {"file": "feeds.buildinfo", "sha256": "$SOURCE", "read_from": "$UP/targets/t/a/feeds.buildinfo"},
   {"file": "version.buildinfo", "sha256": "$SOURCE", "read_from": "$UP/targets/t/a/version.buildinfo"}]},
 "archives": [{"file": "one.tar.xz", "sha256": "$SOURCE", "fetched_for": [{"tree": "bbbb", "recipe": "feeds/base/libs/one"}]}]}
X
echo "the notice of one" > "$R/openwrt/lock/notices/one.txt"
printf '{"packages": {"one": {"archive": "%s", "members": ["one/LICENCE"], "read_on": "2000-01-03", "reason": "states-none"}}}' "$SOURCE" > "$R/openwrt/lock/notices.json"
echo '{"profiles": {"p": {"read_at": "r1", "parts": []}}}' > "$R/openwrt/lock/image-parts.json"
echo '{"files": []}' > "$R/openwrt/lock/further-downloads.json"

"$R/openwrt/store.sh" add "$T/store" "$T"/files/* > /dev/null
cat > "$T/bin/curl" <<X
#!/bin/bash
url=\${@: -1}; headers=""
while [ \$# -gt 1 ]; do [ "\$1" != -D ] || headers=\$2; shift; done
name=\${url#$STORE_ADDRESS/}
if [ "\$name" = "\$url" ] || [ ! -f "$T/served/\$name" ]; then
  [ -z "\$headers" ] || printf 'HTTP/2 404\\r\\n' > "\$headers"
  echo "stand-in: not there: \$url" >&2; exit 22
fi
cat "$T/served/\$name"
X
printf '#!/bin/sh\nexit 0\n' > "$T/bin/sleep"
chmod +x "$T/bin/curl" "$T/bin/sleep"

OUT="$T/release"
assemble() { rm -rf "$OUT"; run env PATH="$T/bin:$PATH" "$R/openwrt/release-assemble.sh" 9.9.9 --out "$OUT" "$@"; }
report() { tr '\n' ' ' < "$OUT/build-report.md"; }
reports() { [[ "$(report)" == *"$1"* ]]; }
nothing() { test ! -e "$OUT"; }

# ----- what is assembled, and what its report says ----------------------------------------------
# The public store holds what is passed on: the package and the source, not the SDK nor the Image
# Builder.
mkdir -p "$T/public"; cp "$T/store/$ONE" "$T/store/$SOURCE" "$T/public/"
cp -r "$T/store" "$T/whole"
serve() { rm -rf "$T/served"; cp -r "$T/$1" "$T/served"; }

serve public
assemble
expect "with the public files at the lock's address the release is assembled" test "$rc" -eq 0 -a -f "$OUT/SHA256SUMS" -a -f "$OUT/source.md"
expect "  its lock carries the record of further downloads" cmp -s "$R/openwrt/lock/further-downloads.json" "$OUT/lock/further-downloads.json"
expect "which asks for the public files alone" says "2 of 2 public files of the lock"
expect "the report names the address" reports "from the input store, $STORE_ADDRESS"
expect "and says the offline place was not checked" reports "the offline place was not checked."

cp -r "$T/whole" "$T/offline"
assemble --offline-store "$T/offline"
expect "the offline place is checked for every file" test "$rc" -eq 0
expect "the build archives included" says "4 of 4 files of the lock, the build archives included,"
expect "and the report says that both answered" reports "from the offline place: both answered."
expect "the offline place's path is not in the report" test "$(grep -c "$T" "$OUT/build-report.md")" -eq 0

export ENKRNETT_STORE="$T/whole"
assemble
expect "a store that ENKRNETT_STORE names is checked for every file" test "$rc" -eq 0 -a "$(grep -c '4 of 4 files of the lock' <<< "$out")" -eq 1
expect "and named as that, without its path" reports "from a store that ENKRNETT_STORE named;"
expect "which is not in the report" test "$(grep -c "$T" "$OUT/build-report.md")" -eq 0
export ENKRNETT_STORE="$T/public"
assemble
expect "a named store without the build archives stops the assembly" test "$rc" -ne 0 -a ! -e "$OUT"
expect "and names one" says "missing      $SDK"
unset ENKRNETT_STORE

# ----- where nothing is assembled ---------------------------------------------------------------
serve public; rm "$T/served/$SOURCE"
assemble
expect "a source file the store lacks stops the assembly" test "$rc" -ne 0
expect "which names it" says "missing      $SOURCE"
expect "and nothing is assembled" nothing
serve public

rm "$T/offline/$IB"
assemble --offline-store "$T/offline"
expect "a file the offline place lacks stops it, an Image Builder too" test "$rc" -ne 0
expect "which says so" says "the offline place does not hold every file of the lock"
expect "and nothing is assembled" nothing

assemble --offline-store "$T/no-such"
expect "an offline place that is no directory stops it" test "$rc" -ne 0 -a ! -e "$OUT"
assemble --offline-store "$STORE_ADDRESS"
expect "an address is no offline place" test "$rc" -ne 0 -a ! -e "$OUT"

inputs ""
assemble
expect "a lock with no store, and none given, stops it" test "$rc" -ne 0 -a ! -e "$OUT"
expect "and says what is missing" says "the lock names no store"

# ----- the record of the build ------------------------------------------------------------------
# A second image, of a kind and a name that no ending rule would expect, and a manifest.
inputs "$STORE_ADDRESS"
serve public
ODD='odd \ image (2).itb'
printf 'an image of another kind\n' > "$R/openwrt/out/images/$ODD"
printf 'base-files 1\n' > "$R/openwrt/out/images/enkrnett-9.9.9-9.9-p.manifest"
echo 'a carried patch' > "$R/openwrt/patches/one.patch"
python3 - "$R/openwrt/out/images/enkrnett-9.9.9-9.9-p.build.json" "$ODD" <<'EOF'
import json, sys
d = json.load(open(sys.argv[1]))
d["images"].append({"file": sys.argv[2], "size": 25, "sha256": "0"})
json.dump(d, open(sys.argv[1], "w"))
EOF
RECORD="$T/record"
record() { rm -rf "$RECORD"; assemble --record "$RECORD"; }
record
expect "the record is written beside the release directory" test "$rc" -eq 0 -a -d "$RECORD"
expect "  an image of any kind and name is listed in SHA256SUMS" test "$(grep -c 'image (2).itb$' "$OUT/SHA256SUMS")" -eq 1
expect "  with its hash in SHA512SUMS too" test "$(grep -c 'image (2).itb$' "$OUT/SHA512SUMS")" -eq 1
there() { local f; for f; do [ -s "$RECORD/$f" ] || return 1; done; }
expect "it holds the sums, the manifest, the reports and the document about the source" \
  there SHA256SUMS SHA512SUMS enkrnett-9.9.9-9.9-p.manifest enkrnett-9.9.9-9.9-p.build.json build-report.md source.md
expect "  and lock/ as the release has it" diff -r "$OUT/lock" "$RECORD/lock"
listed_in_record() {
  local f h n=0
  while IFS= read -r -d '' f; do
    h=$(sha_of "$f")
    if grep -q "$h" "$OUT/SHA256SUMS"; then n=$((n + 1)); fi
  done < <(find "$RECORD" -type f -print0)
  echo "$n"
}
expect "  and no file that SHA256SUMS lists" test "$(listed_in_record)" -eq 0
expect "  no image" test -z "$(find "$RECORD" -name '*.bin' -o -name '*.itb')"
expect "  and no package" test -z "$(find "$RECORD" -name '*.apk')"
expect "everything else of the release directory is in it" \
  test "$(find "$OUT" -type f | wc -l)" -eq $(($(find "$RECORD" -type f | wc -l) + $(wc -l < "$OUT/SHA256SUMS")))
expect "which lists the two images and the package" test "$(wc -l < "$OUT/SHA256SUMS")" -eq 3

assemble --record "$RECORD"
expect "a record is not written over another" test "$rc" -ne 0 -a ! -e "$OUT"
expect "  and says why" says "not a new or empty directory"
assemble --record "$OUT/record"
expect "nor into the release directory" test "$rc" -ne 0 -a ! -e "$OUT"

echo
if [ "$failures" -eq 0 ]; then echo "release: every check passed"; else echo "release: $failures checks FAILED"; exit 1; fi
