#!/bin/bash
# openwrt/store.sh, the input store (RFC 018 §1.9), against a lock of three small files: a file
# of a store is judged by the lock's SHA-256 (ENK-BUILD-007). No network: the address of a
# published store is answered by a stand-in for curl.
#
#   tests/build/store.sh
set -euo pipefail
REPO=$(cd "$(dirname "$0")/../.." && pwd)
T=$(mktemp -d)
trap 'rm -rf "$T"' EXIT
export ROOT="$T/repo"
unset ENKRNETT_CACHE_DIR
failures=0

store() { "$REPO/openwrt/store.sh" "$@"; }
# run CMD... -> $out (stdout and stderr) and $rc, without ending the test
run() { rc=0; out=$("$@" 2>&1) || rc=$?; }
# expect DESCRIPTION TEST... -> counts a failure and shows what the last command printed
expect() {
  local what=$1; shift
  if "$@"; then echo "ok    $what"; else echo "FAIL  $what (exit $rc)"; printf '%s\n' "$out" | sed 's/^/      /'; failures=$((failures + 1)); fi
}
says() { grep -qF -- "$1" <<< "$out"; }
silent_on() { ! says "$1"; }
sha_of() { local s; s=$(sha256sum < "$1"); echo "${s%% *}"; }

# The files and the lock. The package stands at two paths, and two locks name the first of them.
mkdir -p "$ROOT/openwrt/lock/packages" "$T/files"
printf 'an SDK\n' > "$T/files/sdk.tar.zst"
printf 'an Image Builder\n' > "$T/files/ib.tar.zst"
printf 'a package\n' > "$T/files/one.apk"
SDK=$(sha_of "$T/files/sdk.tar.zst"); IB=$(sha_of "$T/files/ib.tar.zst"); ONE=$(sha_of "$T/files/one.apk")
UP=https://upstream.invalid/releases/0
cat > "$ROOT/openwrt/lock/inputs.json" <<EOF
{"format": 1, "openwrt": {"downloads": "$UP", "targets": {"t/a": {
  "sdk": {"url": "$UP/targets/t/a/sdk.tar.zst", "sha256": "$SDK"},
  "image_builder": {"url": "$UP/targets/t/a/ib.tar.zst", "sha256": "$IB"}}}}}
EOF
cat > "$ROOT/openwrt/lock/packages/first.json" <<EOF
{"format": 1, "packages": [{"path": "packages/x/base/one.apk", "sha256": "$ONE"}]}
EOF
cat > "$ROOT/openwrt/lock/packages/second.json" <<EOF
{"format": 1, "packages": [{"path": "packages/x/base/one.apk", "sha256": "$ONE"},
  {"path": "packages/y/base/one.apk", "sha256": "$ONE"}]}
EOF

# The record of the lock's source files (ENK-BUILD-016): empty here, filled further down.
no_source() { echo '{"format": 1, "repository": "https://upstream.invalid/openwrt.git", "trees": [], "targets": {}, "archives": []}' > "$ROOT/openwrt/lock/source.json"; }
no_source

fresh() { rm -rf "$T/store"; store add "$T/store" "$T"/files/* > /dev/null; }

# ----- add -------------------------------------------------------------------------------------
run store add "$T/store" "$T"/files/*
expect "add stores each file under its SHA-256" test "$rc" -eq 0 -a -f "$T/store/$SDK" -a -f "$T/store/$IB" -a -f "$T/store/$ONE"
expect "add leaves nothing else behind" test "$(ls -A "$T/store" | wc -l)" -eq 3

before=$(stat -c '%i %Y' "$T/store/$ONE")
run store add "$T/store" "$T/files/one.apk"
expect "add leaves a file with the same bytes alone" test "$rc" -eq 0 -a "$(stat -c '%i %Y' "$T/store/$ONE")" = "$before"

printf 'other bytes\n' > "$T/store/$ONE"
run store add "$T/store" "$T/files/one.apk"
expect "add refuses a name that holds other bytes" test "$rc" -ne 0
expect "add names the damaged file" says "$T/store/$ONE"
expect "add leaves the damaged file as it was" test "$(cat "$T/store/$ONE")" = "other bytes"
expect "add leaves no part of a refused file" test "$(ls -A "$T/store" | wc -l)" -eq 3

# ----- check, a directory ----------------------------------------------------------------------
fresh
run store check "$T/store"
expect "check passes on a complete store" test "$rc" -eq 0
expect "check counts hashes, not places" says "3 of 3 files"

rm "$T/store/$SDK"
run store check "$T/store"
expect "check fails when a file is missing" test "$rc" -ne 0
expect "check names the missing hash and file" says "missing      $SDK  sdk.tar.zst"

fresh; printf 'a packagf\n' > "$T/store/$ONE"
run store check "$T/store"
expect "check fails when a byte is changed" test "$rc" -ne 0
expect "check names the changed file" says "wrong bytes  $ONE  one.apk"

fresh; rm "$T/store/$SDK"; printf 'x' >> "$T/store/$IB"
run store check "$T/store"
expect "check reports the first of two failures" says "missing      $SDK"
expect "check reports the second of two failures" says "wrong bytes  $IB"
expect "check counts both" says "2 of 3 files"

fresh; rm "$T/store/$IB"; mkdir "$T/store/$IB"
run store check "$T/store"
expect "check does not pass a file it cannot read" test "$rc" -ne 0
expect "check says it cannot read it" says "unreadable   $IB"

run store check "$T/no-such-store"
expect "check fails on a directory that is not there" test "$rc" -ne 0

# ----- index -----------------------------------------------------------------------------------
fresh
line() { printf '%s\t%s\t%s\t%s\n' "$1" "$(stat -c %s "$T/store/$1")" "$2" "$3"; }
expected=$({ line "$SDK" sdk.tar.zst "$UP/targets/t/a/sdk.tar.zst"
             line "$IB" ib.tar.zst "$UP/targets/t/a/ib.tar.zst"
             line "$ONE" one.apk "$UP/packages/x/base/one.apk"
             line "$ONE" one.apk "$UP/packages/y/base/one.apk"; } | LC_ALL=C sort -t "$(printf '\t')" -k1,1 -k4,4)
run store index "$T/store"
expect "index has one line for every hash and place" test "$rc" -eq 0 -a "$out" = "$expected"
first=$out
run store index "$T/store"
expect "index gives the same bytes twice" test "$out" = "$first"
expect "index names no path of this host" silent_on "$T"

rm "$T/store/$IB"
run store index "$T/store"
expect "index fails on a hash the store lacks" test "$rc" -ne 0
expect "index names it" says "lacks $IB  ib.tar.zst"
expect "index prints no part of an index then" silent_on "$SDK"

# ----- check, an address -----------------------------------------------------------------------
# The stand-in serves $SERVED. A file .fail-<hash> there holds how many transfers of that hash
# break off, after half the bytes.
mkdir -p "$T/bin"
cat > "$T/bin/curl" <<'EOF'
#!/bin/bash
url=${!#}
echo "$url" >> "$FETCHED"
name=${url#https://store.invalid/release/}
[ "$name" != "$url" ] || { echo "stand-in: not the store: $url" >&2; exit 6; }
[ -f "$SERVED/$name" ] || { echo "stand-in: 404 $url" >&2; exit 22; }
if [ -f "$SERVED/.fail-$name" ] && [ "$(grep -cFx -- "$url" "$FETCHED")" -le "$(cat "$SERVED/.fail-$name")" ]; then
  head -c 3 "$SERVED/$name"; echo "stand-in: transfer broke off" >&2; exit 18
fi
cat "$SERVED/$name"
EOF
printf '#!/bin/sh\nexit 0\n' > "$T/bin/sleep"
chmod +x "$T/bin/curl" "$T/bin/sleep"
export SERVED="$T/served" FETCHED="$T/fetched"
address() { : > "$FETCHED"; PATH="$T/bin:$PATH" store check https://store.invalid/release; }
serve() { rm -rf "$SERVED"; cp -r "$T/store" "$SERVED"; }
fetches() { grep -cF -- "$1" "$FETCHED" || true; }

fresh; serve
run address
expect "check passes on an address that serves every file" test "$rc" -eq 0
expect "check fetches every file of an address" test "$(sort -u "$FETCHED" | wc -l)" -eq 3

echo 2 > "$SERVED/.fail-$SDK"
run address
expect "a transfer that fails is tried again" test "$rc" -eq 0 -a "$(fetches "$SDK")" -eq 3

echo 9 > "$SERVED/.fail-$SDK"
run address
expect "a transfer that keeps failing fails the check" test "$rc" -ne 0 -a "$(fetches "$SDK")" -eq 3
expect "check says the store did not answer" says "not answered $SDK  sdk.tar.zst"

serve; printf 'x' >> "$SERVED/$IB"
run address
expect "wrong bytes from an address fail the check" test "$rc" -ne 0
expect "check names them" says "wrong bytes  $IB  ib.tar.zst"
expect "a wrong hash is not tried again" test "$(fetches "$IB")" -eq 1

serve; rm "$SERVED/$ONE"
mkdir -p "$T/cache/store"; cp "$T/store/$ONE" "$T/cache/store/$ONE"
run env ENKRNETT_CACHE_DIR="$T/cache" PATH="$T/bin:$PATH" "$REPO/openwrt/store.sh" check https://store.invalid/release
expect "check takes nothing from a local cache" test "$rc" -ne 0
expect "check names what the address lacks" says "not answered $ONE"

run store check http://store.invalid/release
expect "an address that is not https is refused" test "$rc" -eq 2

# ----- a lock that cannot be read --------------------------------------------------------------
fresh
cp "$ROOT/openwrt/lock/inputs.json" "$T/inputs.json"
printf '{' > "$ROOT/openwrt/lock/inputs.json"
run store check "$T/store"
expect "check does not pass on a lock it cannot read" test "$rc" -ne 0
sed 's/"format": 1/"format": 99/' "$T/inputs.json" > "$ROOT/openwrt/lock/inputs.json"
run store check "$T/store"
expect "check does not pass on a lock of an unknown format" test "$rc" -ne 0
cp "$T/inputs.json" "$ROOT/openwrt/lock/inputs.json"
cp -r "$ROOT/openwrt/lock/packages" "$T/packages.aside"
rm "$ROOT"/openwrt/lock/packages/*.json
run store check "$T/store"
expect "check does not pass without package locks" test "$rc" -ne 0

# ----- the source files (ENK-BUILD-016) --------------------------------------------------------
cp "$T"/packages.aside/*.json "$ROOT/openwrt/lock/packages/"
fresh
printf 'a tree\n' > "$T/openwrt-aaaa.tar"; printf 'a configuration\n' > "$T/config.buildinfo"; printf 'a source\n' > "$T/one.tar.xz"
TREE=$(sha_of "$T/openwrt-aaaa.tar"); CONFIG=$(sha_of "$T/config.buildinfo"); SOURCE=$(sha_of "$T/one.tar.xz")
cat > "$ROOT/openwrt/lock/source.json" <<EOF
{"format": 1, "repository": "https://upstream.invalid/openwrt.git",
 "trees": [{"commit": "aaaa", "file": "openwrt-aaaa.tar", "sha256": "$TREE"}],
 "targets": {"t/a": [{"file": "config.buildinfo", "sha256": "$CONFIG", "read_from": "$UP/targets/t/a/config.buildinfo"}]},
 "archives": [{"file": "one.tar.xz", "sha256": "$SOURCE", "trees": ["aaaa", "bbbb"]}]}
EOF
run store check "$T/store"
expect "check fails on a missing source file as on a missing input" test "$rc" -ne 0
expect "check names a missing source archive" says "missing      $SOURCE  one.tar.xz"
expect "check names a missing tree" says "missing      $TREE  openwrt-aaaa.tar"
expect "check names a missing record" says "missing      $CONFIG  config.buildinfo"
expect "check counts inputs and source together" says "3 of 6 files"
store add "$T/store" "$T/openwrt-aaaa.tar" "$T/config.buildinfo" "$T/one.tar.xz" > /dev/null
run store check "$T/store"
expect "check passes when the source files are there" test "$rc" -eq 0
run store index "$T/store"
expect "index gives a tree its repository and commit" says "$(printf '%s\t7\topenwrt-aaaa.tar\thttps://upstream.invalid/openwrt.git aaaa' "$TREE")"
expect "index gives a record its address" says "$(printf 'config.buildinfo\t%s' "$UP/targets/t/a/config.buildinfo")"
expect "index has a line for each tree that names an archive" test "$(grep -c "^$SOURCE" <<< "$out")" -eq 2
rm "$ROOT/openwrt/lock/source.json"
run store check "$T/store"
expect "a lock without a record of its source is not checked as if it had none" test "$rc" -ne 0
expect "and the run says which tool writes it" says "openwrt/lock-source.sh"
no_source

echo
if [ "$failures" -eq 0 ]; then echo "store: every check passed"; else echo "store: $failures checks FAILED"; exit 1; fi
