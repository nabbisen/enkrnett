#!/bin/bash
# openwrt/check-archives.sh, the weekly reading of OpenWrt's lists of hashes for the build archives of
# the lock, which CI otherwise takes from its own copies (RFC 018 §1.9; ENK-BUILD-008). No network:
# a stand-in for curl answers from a folder.
#
#   tests/build/archives.sh
set -euo pipefail
REPO=$(cd "$(dirname "$0")/../.." && pwd)
T=$(mktemp -d)
trap 'rm -rf "$T"' EXIT
export ROOT="$T/repo"
unset ENKRNETT_STORE ENKRNETT_CACHE_DIR
failures=0

expect() {
  local what=$1; shift
  if "$@"; then echo "ok    $what"; else echo "FAIL  $what (exit $rc)"; printf '%s\n' "$out" | sed 's/^/      /'; failures=$((failures + 1)); fi
}
says() { grep -qF -- "$1" <<< "$out"; }

mkdir -p "$ROOT/openwrt/lock" "$T/bin"
SDK=$(printf '1%.0s' {1..64}); IB=$(printf '2%.0s' {1..64}); OTHER=$(printf '3%.0s' {1..64})
UP=https://openwrt.invalid/releases/9/targets
lock() { # [URL of the SDK]
  cat > "$ROOT/openwrt/lock/inputs.json" <<X
{"format": 2, "openwrt": {"targets": {
  "t/a": {"image_builder": {"url": "$UP/t/a/ib-a.tar.zst", "sha256": "$IB"}},
  "t/b": {"sdk": {"url": "${1:-$UP/t/b/sdk-b.tar.zst}", "sha256": "$SDK"}}}}}
X
}
cat > "$T/bin/curl" <<X
#!/bin/bash
url=\${@: -1}; out=""; headers=""
while [ \$# -gt 0 ]; do
  [ "\$1" != -o ] || out=\$2
  [ "\$1" != -D ] || headers=\$2
  shift
done
echo "\$url" >> "$T/asked"
if [ -f "$T/down" ]; then printf 'HTTP/2 503\\r\\n' > "\$headers"; exit 22; fi
file="$T/served/\${url#$UP/}"
if [ ! -f "\$file" ]; then printf 'HTTP/2 404\\r\\n' > "\$headers"; exit 22; fi
printf 'HTTP/2 200\\r\\n' > "\$headers"
cp "\$file" "\$out"
X
printf '#!/bin/sh\nexit 0\n' > "$T/bin/sleep"
chmod +x "$T/bin/curl" "$T/bin/sleep"

# OpenWrt's lists, as it writes them: the hash, then " *" and the name.
lists() {
  rm -rf "$T/served" "$T/down"; : > "$T/asked"; lock; mkdir -p "$T/served/t/a" "$T/served/t/b"
  printf '%s *other-file\n%s *ib-a.tar.zst\n' "$OTHER" "$IB" > "$T/served/t/a/sha256sums"
  printf '%s *sdk-b.tar.zst\n' "$SDK" > "$T/served/t/b/sha256sums"
}
reading() { rc=0; out=$(PATH="$T/bin:$PATH" "$REPO/openwrt/check-archives.sh" "$@" 2>&1) || rc=$?; }

lists
reading
expect "lists that name each archive with the lock's hash pass" test "$rc" -eq 0
expect "  and each archive is named" test "$(grep -c '^ok    ' <<< "$out")" -eq 2
expect "  and nothing but the lists is asked for" test "$(paste -sd' ' "$T/asked")" = "$UP/t/a/sha256sums $UP/t/b/sha256sums"
lists; printf '%s  sdk-b.tar.zst\r\n' "$SDK" > "$T/served/t/b/sha256sums"
reading
expect "a list without the mark, with lines ending in CR, reads the same" test "$rc" -eq 0

lists; printf '%s *ib-a.tar.zst\n' "$OTHER" > "$T/served/t/a/sha256sums"
reading
expect "another hash fails" test "$rc" -eq 1
expect "  naming the archive and the hash the list has" says "FAIL  ib-a.tar.zst: the list at $UP/t/a/sha256sums names it with another hash than the lock's: $OTHER"
expect "  and the other archives are still read" says "ok    sdk-b.tar.zst"
lists; printf '%s *sdk-b.tar.zst.sig\n%s *old-sdk-b.tar.zst\n' "$SDK" "$SDK" > "$T/served/t/b/sha256sums"
reading
expect "a list without the name fails, whatever other names hold it" test "$rc" -eq 1
expect "  naming the archive" says "FAIL  sdk-b.tar.zst: the list at $UP/t/b/sha256sums does not name it"
lists; rm "$T/served/t/b/sha256sums"
reading
expect "no list fails" test "$rc" -eq 1
expect "  naming the archive" says "FAIL  sdk-b.tar.zst: there is no list at $UP/t/b/sha256sums"
lists; : > "$T/down"
reading
expect "a host that does not answer fails" test "$rc" -eq 1
expect "  naming every archive" test "$(grep -c '^FAIL  .*could not be read' <<< "$out")" -eq 2

lists; lock "http://openwrt.invalid/sdk-b.tar.zst"
reading
expect "a url that is not https is refused" test "$rc" -eq 1
expect "  and not asked" test "$(grep -c '^http:' "$T/asked")" -eq 0
lists; echo '{"format": 2, "openwrt": {"targets": {}}}' > "$ROOT/openwrt/lock/inputs.json"
reading
expect "a lock that names no build archive does not pass" test "$rc" -ne 0
reading all
expect "it takes no argument" test "$rc" -eq 2

echo
if [ "$failures" -eq 0 ]; then echo "archives: every check passed"; else echo "archives: $failures checks FAILED"; exit 1; fi
