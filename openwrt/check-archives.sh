#!/bin/bash
# Reads OpenWrt's list of hashes for every build archive of the lock, and fails unless the list names
# the file with the lock's hash (RFC 018 §1.9). CI keeps its own copy of each archive
# (ENK-BUILD-008), so a run no longer shows that OpenWrt still serves them; the workflow `archives`
# runs this once a week and shows it. It downloads no archive: each list is a file beside one.
#
#   openwrt/check-archives.sh
set -euo pipefail
. "$(dirname "$0")/lib.sh"

[ $# -eq 0 ] || { echo "usage: $0" >&2; exit 2; }
archives=$(python3 - "$LOCK" <<'PY'
import json, sys
for target, entry in json.load(open(sys.argv[1]))["openwrt"]["targets"].items():
    for kind in ("image_builder", "sdk"):
        if kind in entry:
            print(target, entry[kind]["sha256"], entry[kind]["url"])
PY
)
[ -n "$archives" ] || { echo "the lock names no build archive" >&2; exit 1; }

list=$(mktemp)
trap 'rm -f "$list"' EXIT
failed=0
fails() { echo "FAIL  $1"; failed=1; }
while read -r target sha url; do
  name=${url##*/}
  at=${url%/*}/sha256sums
  case "$url" in
    https://*) ;;
    *) fails "$name: the lock's url is not an https:// address: $url"; continue ;;
  esac
  rc=0; fetch_url "$at" "$list" "sha256sums of $target" || rc=$?
  if [ "$rc" -eq 3 ]; then fails "$name: there is no list at $at"; continue; fi
  if [ "$rc" -ne 0 ]; then fails "$name: the list at $at could not be read"; continue; fi
  # A line is the hash, then the name, which sha256sum marks with * when it read the file as bytes.
  listed=$(awk -v name="$name" '{ sub(/\r$/, "") } $2 == name || $2 == "*" name { print $1 }' "$list")
  if [ "$listed" = "$sha" ]; then echo "ok    $name: OpenWrt's list names it with the lock's hash"
  elif [ -z "$listed" ]; then fails "$name: the list at $at does not name it"
  else fails "$name: the list at $at names it with another hash than the lock's: $listed"; fi
done <<< "$archives"
exit "$failed"
