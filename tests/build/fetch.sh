#!/bin/bash
# How a build gets its files (openwrt/lib.sh; RFC 018 §1.9): each by SHA-256 from one place, a
# package from the input store and a build archive from OpenWrt, or both from the store that
# ENKRNETT_STORE names (ENK-BUILD-007, 008), with a cache that counts only when the hash matches and
# archives unpacked under their own hash; and openwrt/fetch-archives.sh, with the copies CI keeps of
# the build archives. No network: every address is answered by a stand-in for curl.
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
# curl copies from $T/served. Each transfer takes the first line of $T/how, and serves when there
# is none:
#   serve     what was asked for: the whole file, or with -r N- the part from byte N
#   cut       the same, broken off after half of it
#   503       an answer that is no file
#   gone      404
#   whole     the whole file, whatever was asked (cutwhole: broken off after half)
#   416       the range cannot be given
#   other     a part that begins somewhere else than asked
#   short     a part that ends before the file does, as a transfer that ended well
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
echo "\$from" >> "$T/from"
how=\$(head -1 "$T/how" 2>/dev/null); sed -i 1d "$T/how"
say() { printf 'HTTP/2 %s\\r\\n' "\$1" > "\$headers"; [ -z "\${2:-}" ] || printf 'content-range: bytes %s\\r\\n' "\$2" >> "\$headers"; }
file="$T/served/\${url##*/}"
if [ ! -f "\$file" ] || [ "\$how" = gone ]; then printf 'HTTP/2 302\\r\\nHTTP/2 404\\r\\n' > "\$headers"; exit 22; fi
size=\$(stat -c %s "\$file")
case "\$how" in
  503) say 503; exit 22 ;;
  416) say 416 "*/\$size"; exit 22 ;;
  whole | cutwhole) from=0 ;;
  other) say 206 "0-\$((size - 1))/\$size"; cp "\$file" "\$out"; exit 0 ;;
esac
if [ "\$from" -gt 0 ]; then say 206 "\$from-\$((size - 1))/\$size"; else say 200; fi
case "\$how" in
  cut | cutwhole) tail -c +\$((from + 1)) "\$file" | head -c \$(((size - from) / 2)) > "\$out"; exit 18 ;;
  short) say 206 "\$from-\$((from + 9))/\$size"; tail -c +\$((from + 1)) "\$file" | head -c 10 > "\$out" ;;
  *) tail -c +\$((from + 1)) "\$file" > "\$out" ;;
esac
EOF
printf '#!/bin/sh\nexit 0\n' > "$T/bin/sleep"
chmod +x "$T/bin/curl" "$T/bin/sleep"
address() { : > "$T/asked"; : > "$T/from"; empty_cache; rm -rf "$T/served"; mkdir -p "$T/served"; cp "$T/store"/* "$T/served/"; answers "$@"; }
answers() { : > "$T/how"; [ $# -eq 0 ] || printf '%s\n' "$@" > "$T/how"; }
net() { PATH="$T/bin:$PATH" ENKRNETT_STORE="https://store.invalid/r/" lib "$@"; }
asked() { wc -l < "$T/asked"; }
from() { paste -sd' ' "$T/from"; }

address
net store_file "$ONE" one.apk
expect "a file is asked of an address by its hash" test "$rc" -eq 0 -a "$(cat "$T/asked")" = "https://store.invalid/r/$ONE"
address 503 503
net store_file "$ONE" one.apk
expect "a transfer that fails is tried again" test "$rc" -eq 0 -a "$(asked)" -eq 3
address 503 503 503 503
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

# ----- a transfer that breaks off --------------------------------------------------------------
head -c 4096 /dev/urandom > "$T/big.apk"; BIG=$(sha_of "$T/big.apk"); cp "$T/big.apk" "$T/store/$BIG"
big="$ENKRNETT_CACHE_DIR/store/$BIG"
continued() { address "$@"; net store_file "$BIG" big.apk; }
whole() { [ "$rc" -eq 0 ] && cmp -s "$big" "$T/big.apk" && [ "$(ls -A "$ENKRNETT_CACHE_DIR/store")" = "$BIG" ]; }

continued cut
expect "a transfer broken off after half is continued" whole
expect "  and the first half is not asked for again" test "$(from)" = "0 2048"
expect "  with a line that names the file and what it has" says "big.apk: 2048 bytes so far, continuing"
continued cut cut cut cut cut
expect "an attempt that got further does not count" whole
expect "  however many there are" test "$(from)" = "0 2048 3072 3584 3840 3968"
continued cut whole
expect "a host that ignores the range still gives the right file" whole
continued cut 416
expect "one that cannot give the range is asked from the first byte" whole
expect "  and then from nowhere else" test "$(from)" = "0 2048 0"
continued cut other
expect "a part that does not continue the file is not added to it" whole
expect "  and the file is begun again" test "$(from)" = "0 2048 0"
continued cut short
expect "a part that ends before the file does is continued" whole
expect "  from its end" test "$(from)" = "0 2048 2058"
continued cut 503 503 503 503
expect "three attempts in a row without a byte end the call" test "$rc" -ne 0 -a "$(asked)" -eq 4
expect "  which names the file and the place" says "big.apk ($BIG): https://store.invalid/r does not give it"
expect "  and leaves nothing" test -z "$(ls -A "$ENKRNETT_CACHE_DIR/store")"
continued cut 503 503 cut 503 503
expect "a byte in between begins the count again" whole
continued cutwhole cutwhole cutwhole cutwhole cutwhole cutwhole
expect "a host that begins again and breaks off at the same place ends the call" test "$rc" -ne 0 -a "$(asked)" -eq 4
continued cut gone
expect "a continued transfer told that there is no such file ends at once" test "$rc" -ne 0 -a "$(asked)" -eq 2
expect "  and says it is not there" says "big.apk ($BIG) is not in https://store.invalid/r"
rm "$T/store/$BIG"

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
places; answers 503 503 503 503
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

# CI keeps each archive between runs under its hash, which it asks for.
places
command_ --hashes sdk t/a
expect "--hashes prints the lock's hash and nothing else" test "$rc" -eq 0 -a "$out" = "$SDK"
expect "  and fetches nothing" test "$(asked)" -eq 0 -a ! -e "$ENKRNETT_CACHE_DIR"
command_ --hashes image_builder t/a
expect "  and fails for an archive the lock does not name" test "$rc" -ne 0
command_ --hashes sdk
expect "  and wants a target" test "$rc" -eq 2
# What CI puts back is a file at store/<hash>, whatever its bytes have become.
places; mkdir -p "$ENKRNETT_CACHE_DIR/store"; cp "$T/sdk.tar.zst" "$ENKRNETT_CACHE_DIR/store/$SDK"
command_ sdk t/a
expect "a copy that was put back with the hash is used, and OpenWrt is not asked" test "$rc" -eq 0 -a "$(asked)" -eq 0
echo damaged >> "$ENKRNETT_CACHE_DIR/store/$SDK"
command_ sdk t/a
expect "a copy that was put back with other bytes is fetched again from OpenWrt" test "$rc" -eq 0 -a "$(cat "$T/asked")" = "$SDK_URL"
expect "  and has the hash then" test "$(sha_of "$ENKRNETT_CACHE_DIR/store/$SDK")" = "$SDK"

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
