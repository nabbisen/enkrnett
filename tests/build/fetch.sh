#!/bin/bash
# How a build gets its files (openwrt/lib.sh; RFC 018 §1.9): each by SHA-256 from one place, a
# package from the input store and a build archive from OpenWrt, or both from the store that
# ENKRNETT_STORE names (ENK-BUILD-007, 008), with a cache that counts only when the hash matches and
# archives unpacked under their own hash; and openwrt/fetch-archives.sh. No network: every address
# is answered by a stand-in for curl.
#
#   tests/build/fetch.sh
set -euo pipefail
REPO=$(cd "$(dirname "$0")/../.." && pwd)
T=$(mktemp -d)
trap 'rm -rf "$T"' EXIT
export ROOT="$T/repo"
export ENKRNETT_CACHE_DIR="$T/cache"
unset ENKRNETT_STORE
failures=0

# run CMD... -> $out (stdout and stderr) and $rc, of the functions of lib.sh in a shell of their own
lib() { rc=0; out=$(bash -c 'set -euo pipefail; . "$1/openwrt/lib.sh"; shift; "$@"' lib "$REPO" "$@" 2>&1) || rc=$?; }
expect() {
  local what=$1; shift
  if "$@"; then echo "ok    $what"; else echo "FAIL  $what (exit $rc)"; printf '%s\n' "$out" | sed 's/^/      /'; failures=$((failures + 1)); fi
}
says() { grep -qF -- "$1" <<< "$out"; }
sha_of() { local s; s=$(sha256sum < "$1"); echo "${s%% *}"; }

# ----- a store of two archives and a package ---------------------------------------------------
mkdir -p "$ROOT/openwrt/lock" "$T/store" "$T/tree/openwrt-sdk-9" "$T/other/openwrt-sdk-8" "$T/bin"
echo from-the-lock > "$T/tree/openwrt-sdk-9/which"
echo another > "$T/other/openwrt-sdk-8/which"
tar -C "$T/tree" --zstd -cf "$T/sdk.tar.zst" openwrt-sdk-9
tar -C "$T/other" --zstd -cf "$T/old.tar.zst" openwrt-sdk-8
printf 'a package\n' > "$T/one.apk"
SDK=$(sha_of "$T/sdk.tar.zst"); OLD=$(sha_of "$T/old.tar.zst"); ONE=$(sha_of "$T/one.apk")
cp "$T/sdk.tar.zst" "$T/store/$SDK"; cp "$T/one.apk" "$T/store/$ONE"
SDK_URL=https://openwrt.invalid/releases/9/sdk.tar.zst
lock() { # [STORE [URL]]
  cat > "$ROOT/openwrt/lock/inputs.json" <<EOF
{"format": 2, "openwrt": {${1:+\"store\": \"$1\", }"targets": {"t/a": {"sdk": {"url": "${2:-$SDK_URL}", "sha256": "$SDK"}}}}}
EOF
}
empty_cache() { rm -rf "$ENKRNETT_CACHE_DIR"; }
cached="$ENKRNETT_CACHE_DIR/store/$ONE"

# ----- which store -----------------------------------------------------------------------------
lock
lib store_file "$ONE" one.apk
expect "without a store, nothing is fetched from anywhere" test "$rc" -ne 0 -a ! -e "$cached"
expect "and it says what to set" says "ENKRNETT_STORE"

lock "$T/store"
lib store_file "$ONE" one.apk
expect "a file comes from the lock's store" test "$rc" -eq 0 -a "$out" = "$cached"
expect "with the bytes of its hash" cmp -s "$cached" "$T/one.apk"
expect "nothing else is left in the cache" test "$(ls -A "$ENKRNETT_CACHE_DIR/store")" = "$ONE"

empty_cache; mkdir -p "$T/empty"
ENKRNETT_STORE="$T/empty" lib store_file "$ONE" one.apk
expect "ENKRNETT_STORE is asked instead of the lock's store" test "$rc" -ne 0
expect "a missing file is named, with its hash" says "one.apk ($ONE) is not in $T/empty"
ENKRNETT_STORE="http://store.invalid" lib store_file "$ONE" one.apk
expect "an address that is not https is refused" test "$rc" -ne 0
expect "as no kind of store" says "a store is a directory or an https:// address"

# ----- bytes and cache -------------------------------------------------------------------------
empty_cache; mkdir -p "$T/damaged"; printf 'other bytes\n' > "$T/damaged/$ONE"
ENKRNETT_STORE="$T/damaged" lib store_file "$ONE" one.apk
expect "other bytes under the hash are refused" test "$rc" -ne 0
expect "and named" says "other bytes under that hash"
expect "and not kept" test -z "$(ls -A "$ENKRNETT_CACHE_DIR/store")"

lib store_file "$ONE" one.apk
ENKRNETT_STORE="$T/empty" lib store_file "$ONE" one.apk
expect "a cached file with the hash is used" test "$rc" -eq 0
echo damaged >> "$cached"
lib store_file "$ONE" one.apk
expect "a cached file with other bytes is fetched again" test "$rc" -eq 0 -a "$(sha_of "$cached")" = "$ONE"
echo damaged >> "$cached"
ENKRNETT_STORE="$T/empty" lib store_file "$ONE" one.apk
expect "and is never used" test "$rc" -ne 0

# ----- an address ------------------------------------------------------------------------------
# curl copies from $T/store; $T/fail holds how many transfers fail first.
cat > "$T/bin/curl" <<EOF
#!/bin/bash
url=\${@: -1}; out=""; headers=""
while [ \$# -gt 0 ]; do
  [ "\$1" != -o ] || out=\$2
  [ "\$1" != -D ] || headers=\$2
  shift
done
echo "\$url" >> "$T/asked"
left=\$(cat "$T/fail" 2>/dev/null || echo 0)
if [ "\$left" -gt 0 ]; then echo \$((left - 1)) > "$T/fail"; printf 'HTTP/2 503\\r\\n' > "\$headers"; exit 22; fi
[ -f "$T/served/\${url##*/}" ] || { printf 'HTTP/2 302\\r\\nHTTP/2 404\\r\\n' > "\$headers"; exit 22; }
cp "$T/served/\${url##*/}" "\$out"
EOF
printf '#!/bin/sh\nexit 0\n' > "$T/bin/sleep"
chmod +x "$T/bin/curl" "$T/bin/sleep"
address() { : > "$T/asked"; empty_cache; rm -rf "$T/served"; mkdir -p "$T/served"; cp "$T/store"/* "$T/served/"; echo "${1:-0}" > "$T/fail"; }
net() { PATH="$T/bin:$PATH" ENKRNETT_STORE="https://store.invalid/r/" lib "$@"; }
asked() { wc -l < "$T/asked"; }

address
net store_file "$ONE" one.apk
expect "a file is asked of an address by its hash" test "$rc" -eq 0 -a "$(cat "$T/asked")" = "https://store.invalid/r/$ONE"
address 2
net store_file "$ONE" one.apk
expect "a transfer that fails is tried again" test "$rc" -eq 0 -a "$(asked)" -eq 3
address 9
net store_file "$ONE" one.apk
expect "a transfer that keeps failing fails the build" test "$rc" -ne 0 -a "$(asked)" -eq 3
expect "and names the file" says "one.apk ($ONE)"
address; echo wrong > "$T/served/$ONE"
net store_file "$ONE" one.apk
expect "a wrong hash is not tried again" test "$rc" -ne 0 -a "$(asked)" -eq 1
address; rm "$T/served/$ONE"
net store_file "$ONE" one.apk
expect "a file the address has not is not asked for again" test "$rc" -ne 0 -a "$(asked)" -eq 1
expect "and is named as not there" says "one.apk ($ONE) is not in https://store.invalid/r"
expect "nothing is left of the attempt" test -z "$(ls -A "$T/cache/store" 2>/dev/null)"

# ----- the two places --------------------------------------------------------------------------
# The lock's store has the package, OpenWrt has the build archive, and neither has the other.
get() { PATH="$T/bin:$PATH" lib "$@"; }
places() { address; rm "$T/served/$SDK"; cp "$T/sdk.tar.zst" "$T/served/sdk.tar.zst"; lock "https://store.invalid/of-the-lock"; }

places
get archive_file t/a sdk
expect "a build archive is read from OpenWrt, at its url" test "$rc" -eq 0 -a "$(cat "$T/asked")" = "$SDK_URL"
expect "and kept under its hash" cmp -s "$ENKRNETT_CACHE_DIR/store/$SDK" "$T/sdk.tar.zst"
places
get store_file "$ONE" one.apk
expect "a package is read from the lock's store" test "$rc" -eq 0 -a "$(cat "$T/asked")" = "https://store.invalid/of-the-lock/$ONE"

places; rm "$T/served/sdk.tar.zst"; cp "$T/sdk.tar.zst" "$T/served/$SDK"
get archive_file t/a sdk
expect "a build archive OpenWrt does not give is asked of no other place" test "$rc" -ne 0 -a "$(grep -cvFx -- "$SDK_URL" "$T/asked")" -eq 0
expect "and is named with its place" says "sdk.tar.zst ($SDK) is not at $SDK_URL"
expect "with nothing said of a store" test "${out/ENKRNETT_STORE/}" = "$out"
places; echo 9 > "$T/fail"
get archive_file t/a sdk
expect "a build archive that is not answered stops the build the same way" test "$rc" -ne 0 -a "$(asked)" -eq 3
expect "and says so" says "sdk.tar.zst ($SDK): $SDK_URL does not give it"

places; mkdir -p "$T/whole"; cp "$T/store"/* "$T/whole/"
ENKRNETT_STORE="$T/whole" get archive_file t/a sdk
expect "with ENKRNETT_STORE a build archive comes from that store" test "$rc" -eq 0 -a "$(asked)" -eq 0
places
ENKRNETT_STORE="https://store.invalid/r" get archive_file t/a sdk
expect "an address too, and OpenWrt is not asked" test "$(cat "$T/asked" | sort -u)" = "https://store.invalid/r/$SDK"

places; rm "$T/whole/$SDK"
ENKRNETT_STORE="$T/whole" get archive_file t/a sdk
expect "a named store without the build archive stops the build" test "$rc" -ne 0 -a "$(asked)" -eq 0
expect "naming the file, its hash and the place" says "sdk.tar.zst ($SDK) is not in $T/whole"
expect "and saying that a named store has to be whole" says "has to be a whole one"
ENKRNETT_STORE="$T/empty" get store_file "$ONE" one.apk
expect "of a package it does not say that" test "$rc" -ne 0 -a "${out/whole/}" = "$out"

places; lock "$T/store" "http://openwrt.invalid/sdk.tar.zst"
get archive_file t/a sdk
expect "a url that is not https is refused" test "$rc" -ne 0 -a "$(asked)" -eq 0

lib store_way
expect "a report says that each came from its own place" says "the packages from the lock's store, the build archives from OpenWrt"
ENKRNETT_STORE="$T/whole" lib store_way
expect "or that all came from the store that was named" says "every file from the store that ENKRNETT_STORE named"
expect "without the directory's name" test "${out/$T/}" = "$out"

# ----- the command CI runs before its block ----------------------------------------------------
command_() { rc=0; out=$(PATH="$T/bin:$PATH" "$REPO/openwrt/fetch-archives.sh" "$@" 2>&1) || rc=$?; }
places
command_ sdk t/a
expect "fetch-archives brings the archive into the cache" test "$rc" -eq 0 -a -f "$ENKRNETT_CACHE_DIR/store/$SDK"
expect "and does nothing else" test "$(ls -A "$ENKRNETT_CACHE_DIR")" = store
command_ sdk
expect "without a target it says how it is used" test "$rc" -eq 2
command_ packages t/a
expect "and takes no other kind" test "$rc" -eq 2
command_ image_builder t/a
expect "an archive the lock does not name fails" test "$rc" -ne 0

# ----- archives --------------------------------------------------------------------------------
empty_cache; lock "$T/store"
export ENKRNETT_STORE="$T/store"
# A tree of another archive is in the cache, where an earlier build left it.
mkdir -p "$ENKRNETT_CACHE_DIR/sdk/$OLD"; cp -r "$T/other/openwrt-sdk-8" "$ENKRNETT_CACHE_DIR/sdk/$OLD/"
lib sdk t/a
tree=$(tail -1 <<< "$out")
expect "an archive is unpacked under its hash" test "$rc" -eq 0 -a "$tree" = "$ENKRNETT_CACHE_DIR/sdk/$SDK/openwrt-sdk-9"
expect "the tree of another archive is not picked up" test "$(cat "$tree/which")" = from-the-lock
ENKRNETT_STORE="$T/empty" lib sdk t/a
expect "an unpacked archive is used again without the store" test "$rc" -eq 0 -a "$out" = "$tree"

empty_cache
printf 'not an archive\n' > "$T/broken"; BROKEN=$(sha_of "$T/broken"); cp "$T/broken" "$T/store/$BROKEN"
SDK_GOOD=$SDK; SDK=$BROKEN; lock "$T/store"; SDK=$SDK_GOOD
lib sdk t/a
expect "an archive that does not unpack fails the build" test "$rc" -ne 0
expect "and leaves no tree that a later build would take" test -z "$(ls -A "$ENKRNETT_CACHE_DIR/sdk")"

echo
if [ "$failures" -eq 0 ]; then echo "fetch: every check passed"; else echo "fetch: $failures checks FAILED"; exit 1; fi
