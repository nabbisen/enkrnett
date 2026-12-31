#!/bin/bash
# Brings build archives of the lock, Image Builders or SDKs, into the cache, and does nothing else.
# CI runs it before it blocks OpenWrt's download host, so that everything after that step, every
# package among it, is read with that host out of reach (RFC 018 §1.9).
#
#   openwrt/fetch-archives.sh image_builder|sdk TARGET...   e.g. image_builder ramips/mt7621
#   openwrt/fetch-archives.sh --hashes image_builder|sdk TARGET...
#
# Each comes from where a build reads it, by its SHA-256 (openwrt/lib.sh): OpenWrt, or the store
# that ENKRNETT_STORE names. A copy that is in the cache already is used when it has that hash.
#
# --hashes fetches nothing: it prints the SHA-256 the lock gives each archive, one to a line, in the
# order of the targets. CI keeps each archive between runs under its hash (ENK-BUILD-008).
set -euo pipefail
. "$(dirname "$0")/lib.sh"

usage() { echo "usage: $0 [--hashes] image_builder|sdk TARGET..." >&2; exit 2; }
hashes=""
if [ "${1:-}" = --hashes ]; then hashes=1; shift; fi
[ $# -ge 2 ] || usage
case "$1" in image_builder | sdk) kind=$1 ;; *) usage ;; esac
shift
for target in "$@"; do
  if [ -n "$hashes" ]; then
    sha=$(lock_value "['openwrt']['targets']['$target']['$kind']['sha256']")
    [[ "$sha" =~ ^[0-9a-f]{64}$ ]] || { echo "the lock's sha256 of the $kind of $target is no SHA-256: $sha" >&2; exit 1; }
    echo "$sha"
  else
    file=$(archive_file "$target" "$kind")
    echo "$kind of $target: $file"
  fi
done
