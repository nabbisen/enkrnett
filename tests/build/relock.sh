#!/bin/bash
# openwrt/lock-packages.sh, the relock (RFC 018 §1.9; ENK-BUILD-007): what it records of each
# package, what it puts into the store directory, and where it stops. No network and no OpenWrt:
# an Image Builder of three files, a feed answered by a stand-in for curl, a repository of one
# commit.
#
#   tests/build/relock.sh
set -euo pipefail
REPO=$(cd "$(dirname "$0")/../.." && pwd)
T=$(mktemp -d)
trap 'rm -rf "$T"' EXIT
export ROOT="$T/repo"
unset ENKRNETT_CACHE_DIR
# The repository made here takes nothing from the caller's git settings, signing included.
export GIT_CONFIG_NOSYSTEM=1 GIT_CONFIG_GLOBAL=/dev/null
failures=0

# run CMD... -> $out (stdout and stderr) and $rc, without ending the test
run() { rc=0; out=$("$@" 2>&1) || rc=$?; }
expect() {
  local what=$1; shift
  if "$@"; then echo "ok    $what"; else echo "FAIL  $what (exit $rc)"; printf '%s\n' "$out" | sed 's/^/      /'; failures=$((failures + 1)); fi
}
says() { [[ "$out" == *"$1"* ]]; }
sha_of() { local s; s=$(sha256sum < "$1"); echo "${s%% *}"; }

UP=https://up.invalid/releases/9.9.9
FEED="$T/served/packages/x/base"; OWN="$T/served/targets/t/a/packages"

# package FILE NAME VERSION ORIGIN [LICENCE] -> a file the stand-in apk reads; it installs nothing
package() {
  { printf 'info:\n  name: %s\n  version: %s\n  origin: %s\n' "$2" "$3" "$4"
    [ -z "${5:-}" ] || printf '  license: %s\n' "$5"
    printf 'paths: # items\n  - acl:\n      mode: 0755\n'; } > "$1"
}
# installs FILE DIRECTORY [NAME] -> the package of FILE installs the directory, and NAME in it
installs() {
  printf '  - name: %s\n    acl:\n      mode: 0755\n' "$2" >> "$1"
  [ $# -lt 3 ] || printf '    files: # 1 items\n      - name: %s\n        size: 1\n' "$3" >> "$1"
}

# ----- the Image Builder ------------------------------------------------------------------------
IB="$T/ib/openwrt-imagebuilder-test"
mkdir -p "$IB/packages" "$IB/staging_dir/host/bin" "$T/store"
printf 'manifest:\n\t@cat "$(TEST_MANIFEST)"\n' > "$IB/Makefile"
printf '%s\n' "$UP/targets/t/a/packages/packages.adb" "$UP/packages/x/base/packages.adb" > "$IB/repositories"
printf '#!/bin/sh\n[ "$1" = adbdump ] && cat "$2"\n' > "$IB/staging_dir/host/bin/apk"
chmod +x "$IB/staging_dir/host/bin/apk"
package "$IB/packages/base-files-10~abc.apk" base-files '10~abc' feeds/base/base-files GPL-2.0
package "$IB/packages/kernel-6.1-r1.apk" kernel 6.1-r1 feeds/base/kernel/linux GPL-2.0-only
package "$IB/packages/libc-1.2-r5.apk" libc 1.2-r5 feeds/base/libs/toolchain GPL-3.0
tar -C "$T/ib" --zstd -cf "$T/ib.tar.zst" openwrt-imagebuilder-test
cp "$T/ib.tar.zst" "$T/store/$(sha_of "$T/ib.tar.zst")"
export ENKRNETT_STORE="$T/store"

# ----- the lock, the profile, the feeds ---------------------------------------------------------
mkdir -p "$ROOT/openwrt/lock/packages" "$ROOT/openwrt/profiles/p" "$FEED" "$OWN" "$T/bin"
cat > "$ROOT/openwrt/lock/inputs.json" <<EOF
{"format": 2, "openwrt": {"baseline": "9.9", "release": "9.9.9", "read_from": "$UP", "targets": {"t/a": {
  "image_builder": {"url": "$UP/targets/t/a/ib.tar.zst", "sha256": "$(sha_of "$T/ib.tar.zst")"}}}}}
EOF
echo '{"target": "t/a", "image_builder_profile": "p", "package_arch": "x", "image": {"packages_remove": ["ppp"], "packages_add": ["enkrnett"]}}' \
  > "$ROOT/openwrt/profiles/p/profile.json"
echo apk > "$T/enkrnett-9.9.9-r1.apk"
echo 'r100-0123456789' > "$T/served/targets/t/a/version.buildinfo"

feeds() { # the two feeds as served: index.json and the files
  package "$FEED/one-1.0-r1.apk" one 1.0-r1 feeds/base/utils/one MIT
  package "$FEED/libtwo7-2.0-r1.apk" libtwo7 2.0-r1 feeds/base/libs/two LGPL-2.1
  package "$OWN/drv-3-r1.apk" drv 3-r1 feeds/base/kernel/drv GPL-2.0
  echo '{"packages": {"one": "1.0-r1", "libtwo": "2.0-r1"}}' > "$FEED/index.json"
  echo '{"packages": {"drv": "3-r1"}}' > "$OWN/index.json"
  printf '%s\n' 'base-files - 10~abc' 'drv - 3-r1' 'enkrnett - 9.9.9-r1' 'kernel - 6.1-r1' 'libc - 1.2-r5' \
    'libtwo7 - 2.0-r1' 'one - 1.0-r1' > "$T/manifest"
}
feeds
export TEST_MANIFEST="$T/manifest"

cat > "$T/bin/curl" <<EOF
#!/bin/bash
url=\${@: -1}; out=""; headers=""; from=0
while [ \$# -gt 0 ]; do
  [ "\$1" != -o ] || out=\$2
  [ "\$1" != -D ] || headers=\$2
  if [ "\$1" = -r ]; then from=\${2%-}; fi
  shift
done
echo "\$url" >> "$T/asked"
echo "\$from \${url##*/}" >> "$T/from"
name=\${url#$UP/}
[ "\$name" != "\$url" ] && [ -f "$T/served/\$name" ] || { printf 'HTTP/2 404\\r\\n' > "\$headers"; echo "stand-in: 404 \$url" >&2; exit 22; }
file="$T/served/\$name"; size=\$(stat -c %s "\$file")
if [ "\$from" -gt 0 ]; then printf 'HTTP/2 206\\r\\ncontent-range: bytes %s-%s/%s\\r\\n' "\$from" \$((size - 1)) "\$size" > "\$headers"
else printf 'HTTP/2 200\\r\\n' > "\$headers"; fi
# $T/cut names a file whose next transfer breaks off after half.
if [ "\${url##*/}" = "\$(cat "$T/cut" 2>/dev/null)" ]; then
  rm "$T/cut"; tail -c +\$((from + 1)) "\$file" | head -c \$(((size - from) / 2)) > "\$out"; exit 18
fi
tail -c +\$((from + 1)) "\$file" > "\$out"
EOF
printf '#!/bin/sh\nexit 0\n' > "$T/bin/sleep"
chmod +x "$T/bin/curl" "$T/bin/sleep"

git init -q -b openwrt-9.9 "$T/upstream"
git -C "$T/upstream" -c user.name=t -c user.email=t@example.invalid commit -q --allow-empty -m one
export ENKRNETT_OPENWRT_REPOSITORY="$T/upstream"
HEAD_COMMIT=$(git -C "$T/upstream" rev-parse HEAD)

LOCKFILE="$ROOT/openwrt/lock/packages/p.json"
relock() { : > "$T/asked"; run env PATH="$T/bin:$PATH" "$REPO/openwrt/lock-packages.sh" p --apk "$T/enkrnett-9.9.9-r1.apk"; }
# q EXPRESSION -> evaluated on the written lock, d
q() { python3 -c 'import json,sys; d=json.load(open(sys.argv[1])); p={e["name"]: e for e in d["packages"]}; o={e["name"]: e for e in d["from_image_builder"]}; print(eval(sys.argv[2]))' "$LOCKFILE" "$1"; }

# ----- a relock that passes ---------------------------------------------------------------------
today=$(date -u +%F)
relock
expect "a relock passes" test "$rc" -eq 0
expect "the lock is of format 2" test "$(q 'd["format"]')" = 2
expect "the day of the run is recorded" test "$(q 'd["read_on"]')" = "$today"
expect "the record names the branch, the release's revision and the branch's head" \
  test "$(q '" ".join([d["source"]["branch"], d["source"]["target_revision"], d["source"]["feed_revision_not_later_than"], str(d["source"]["feeds"])])')" \
  = "openwrt-9.9 r100-0123456789 $HEAD_COMMIT []"
expect "every resolved package is locked, a library under the name its file has" test "$(q '" ".join(p)')" = "drv libtwo7 one"
expect "each with the address it was read from" test "$(q 'p["libtwo7"]["read_from"]')" = "$UP/packages/x/base/libtwo7-2.0-r1.apk"
expect "each with the hash of what was fetched" test "$(q 'p["drv"]["sha256"]')" = "$(sha_of "$OWN/drv-3-r1.apk")"
expect "each with its recipe directory and licence" test "$(q 'p["one"]["origin"] + " " + p["one"]["license"]')" = "feeds/base/utils/one MIT"
expect "the Image Builder's own three are listed apart, with theirs" \
  test "$(q '" ".join(o) + " " + o["libc"]["license"] + " " + o["kernel"]["file"]')" = "base-files kernel libc GPL-3.0 kernel-6.1-r1.apk"
expect "the project's own package is not locked" test "$(q '"enkrnett" in p or "enkrnett" in o')" = False
expect "every fetched file is in the store directory under its hash" \
  test "$(sha_of "$ROOT/openwrt/.cache/store/$(q 'p["one"]["sha256"]')")" = "$(q 'p["one"]["sha256"]')"
expect "nothing of the run's work is left" test -z "$(ls -d "$ROOT"/openwrt/.cache/relock.* 2>/dev/null)"
cp "$LOCKFILE" "$T/first.json"

# ----- nothing is taken from an earlier run (step 4, row 1) -------------------------------------
# What an image build leaves in the unpacked archive is not the archive's own.
cp "$FEED/one-1.0-r1.apk" "$ROOT"/openwrt/.cache/ib/*/openwrt-imagebuilder-test/packages/
relock
expect "a package an image build left behind is not taken for the archive's own" test "$rc" -eq 0 -a "$(q '" ".join(o)')" = "base-files kernel libc"

package "$FEED/one-1.0-r1.apk" one 1.0-r1 feeds/base/utils/one "MIT BSD-2-Clause"
relock
expect "a file the feed changed under the same name is fetched again" \
  test "$rc" -eq 0 -a "$(q 'p["one"]["sha256"]')" = "$(sha_of "$FEED/one-1.0-r1.apk")"
expect "every package is asked of the feed in every run" test "$(grep -c '\.apk$' "$T/asked")" -eq 3
feeds
echo one-1.0-r1.apk > "$T/cut"; : > "$T/from"
relock
expect "a transfer of the relock that breaks off is continued" \
  test "$rc" -eq 0 -a "$(q 'p["one"]["sha256"]')" = "$(sha_of "$FEED/one-1.0-r1.apk")" -a "$(grep -c '^0 one-1\.0-r1\.apk$' "$T/from")" -eq 1 -a "$(grep -c '^[1-9][0-9]* one-1\.0-r1\.apk$' "$T/from")" -eq 1
expect "with a line that says so" says "fetch: one-1.0-r1.apk: "

# ----- where it stops, writing no lock ----------------------------------------------------------
unchanged() { cmp -s "$LOCKFILE" "$T/first.json"; }
refused() { # description, message
  relock
  expect "$1" test "$rc" -ne 0
  expect "and says so" says "$2"
  expect "and writes no lock" unchanged
  feeds
}
cp "$T/first.json" "$LOCKFILE"

package "$FEED/one-1.0-r1.apk" one 1.0-r1 feeds/packages/utils/one MIT
refused "a package of another feed stops the relock" "one is of another feed (recipe feeds/packages/utils/one)"

package "$OWN/drv-3-r1.apk" drv 3-r1 feeds/base/kernel/drv
refused "a package with no licence and no notice stops it" "drv states no licence and has no notice"

package "$OWN/drv-3-r1.apk" drv 3-r1 feeds/base/kernel/drv
mkdir -p "$ROOT/openwrt/lock/notices"
echo '{"packages": {"drv": {}}}' > "$ROOT/openwrt/lock/notices.json"
refused "a notice named without its text is no notice" "drv states no licence"

package "$OWN/drv-3-r1.apk" drv 3-r1 feeds/base/kernel/drv
echo 'the conditions' > "$ROOT/openwrt/lock/notices/drv.txt"
relock
expect "with its notice the package is locked, its licence unstated" test "$rc" -eq 0 -a "$(q 'p["drv"]["license"]')" = None
feeds; cp "$T/first.json" "$LOCKFILE"
rm -r "$ROOT/openwrt/lock/notices" "$ROOT/openwrt/lock/notices.json"

installs "$OWN/drv-3-r1.apk" lib/firmware/drv drv.bin
refused "a package that installs a firmware file and has no notice stops it" "drv installs a file under /lib/firmware and has no notice"

package "$OWN/drv-3-r1.apk" drv 3-r1 feeds/base/kernel/drv
installs "$OWN/drv-3-r1.apk" lib/firmware drv.bin
refused "one that states no licence besides is named with both" "drv states no licence and installs a file under /lib/firmware and has no notice"

installs "$OWN/drv-3-r1.apk" lib/firmware
relock
expect "a directory alone among the firmware files asks for none" test "$rc" -eq 0
feeds; cp "$T/first.json" "$LOCKFILE"

installs "$OWN/drv-3-r1.apk" lib/firmware drv.bin
mkdir -p "$ROOT/openwrt/lock/notices"
echo 'the conditions' > "$ROOT/openwrt/lock/notices/drv.txt"
echo '{"packages": {"drv": {}}}' > "$ROOT/openwrt/lock/notices.json"
relock
expect "with its notice a package that installs firmware is locked" test "$rc" -eq 0 -a "$(q '"drv" in p')" = True
feeds; cp "$T/first.json" "$LOCKFILE"

package "$FEED/one-1.0-r1.apk" one 1.0-r2 feeds/base/utils/one MIT
refused "a file that states another version than the feed lists stops it" "one 1.0-r1: the file says one 1.0-r2"

# A printed field that holds an unusual character: a person reads it before it is locked.
printf 'ba\033d - 1-r1\n' >> "$T/manifest"
refused "a name with an escape character stops it" "'ba\\x1bd': its name holds a character outside the usual ones: 'ba\\x1bd'"
printf 'ta\tb - 1-r1\n' >> "$T/manifest"
refused "  or with a tab" "'ta\\tb': its name holds"
echo 'bad - 1(0)-r1' >> "$T/manifest"
refused "a version with such a character stops it" "'bad': its version holds a character outside the usual ones: '1(0)-r1'"
package "$OWN/drv-3-r1.apk" drv 3-r1 'feeds/base/kernel/d$rv' GPL-2.0
refused "a recipe directory with such a character stops it" "'drv': its recipe directory holds a character outside the usual ones: 'feeds/base/kernel/d\$rv'"
package "$OWN/drv-3-r1.apk" drv 3-r1 feeds/base/kernel/drv "GPL-2.0 (see COPYING)"
refused "a licence with such a character stops it" "'drv': its licence holds a character outside the usual ones: 'GPL-2.0 (see COPYING)'"
package "$OWN/drv-3-r1.apk" drv 3-r1 feeds/base/kernel/drv "MIT$(printf '\303\251')"
refused "  a letter that is not of ASCII as well" "'drv': its licence holds"
printf 'two words - 1-r1\n' >> "$T/manifest"
refused "  and a space anywhere but in a licence" "'two words': its name holds"

echo 'gone - 1-r1' >> "$T/manifest"
refused "a resolved package that no feed lists stops it" "not found in any feed: gone 1-r1"

rm "$FEED/libtwo7-2.0-r1.apk"
refused "a file the feed does not give stops it" "cannot fetch $UP/packages/x/base/libtwo7-2.0-r1.apk"

export ENKRNETT_OPENWRT_REPOSITORY="$T/nothing"
refused "a repository that cannot be read stops it" "cannot read the head of openwrt-9.9"

echo
if [ "$failures" -eq 0 ]; then echo "relock: every check passed"; else echo "relock: $failures checks FAILED"; exit 1; fi
