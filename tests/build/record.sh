#!/bin/bash
# openwrt/apk_record.py: what a package states of itself, for the lock's record and the document
# that says where the source is (ENK-BUILD-012). No network, no OpenWrt: a stand-in for `apk adbdump` prints what the
# test gives it.
#
#   tests/build/record.sh
set -euo pipefail
REPO=$(cd "$(dirname "$0")/../.." && pwd)
T=$(mktemp -d)
trap 'rm -rf "$T"' EXIT
failures=0

run() { rc=0; out=$("$@" 2>&1) || rc=$?; }
expect() {
  local what=$1; shift
  if "$@"; then echo "ok    $what"; else echo "FAIL  $what (exit $rc)"; printf '%s\n' "$out" | sed 's/^/      /'; failures=$((failures + 1)); fi
}
says() { grep -qF -- "$1" <<< "$out"; }
read_record() { run python3 "$REPO/openwrt/apk_record.py" "$T/apk" "$T/$1"; }

printf '#!/bin/sh\n[ "$1" = adbdump ] && cat "$2"\n' > "$T/apk"
chmod +x "$T/apk"
# The shape apk-tools 3.0.5 prints; deeper lines and the paths after the block are not fields.
cat > "$T/whole" <<'X'
#%SCHEMA: 676B6370
# ADB block, size: 1, compat: 0, ver: 0
info:
  name: one
  version: 1.0~abc-r1
  description: a package
  license: GPL-2.0 MPL-2.0
  origin: feeds/base/libs/one
  depends: # 1 items
    - license: not-this
paths: # 1 items
  - name: not-this-either
X
read_record whole
expect "name, version, recipe directory and licence are read" says '"name": "one", "version": "1.0~abc-r1", "origin": "feeds/base/libs/one", "license": "GPL-2.0 MPL-2.0"'

grep -v '^  license:' "$T/whole" > "$T/unlicensed"
read_record unlicensed
expect "a package that states no licence has none" says '"license": null'

grep -v '^  origin:' "$T/whole" > "$T/homeless"
read_record homeless
expect "a package that states no recipe directory is an error" test "$rc" -ne 0
expect "and it is named" says "states no origin"

sed 's/^  license: .*/  license: |/' "$T/whole" > "$T/long"
read_record long
expect "a field over several lines is an error, not half a value" test "$rc" -ne 0

printf 'nothing\n' > "$T/empty"
read_record empty
expect "what is not a package is an error" test "$rc" -ne 0

echo
if [ "$failures" -eq 0 ]; then echo "record: every check passed"; else echo "record: $failures checks FAILED"; exit 1; fi
