#!/bin/bash
# Brings build archives of the lock, Image Builders or SDKs, into the cache, and does nothing else.
# CI runs it before it blocks OpenWrt's download host, so that everything after that step, every
# package among it, is read with that host out of reach (RFC 018 §1.9).
#
#   openwrt/fetch-archives.sh image_builder|sdk TARGET...   e.g. image_builder ramips/mt7621
#
# Each comes from where a build reads it, by its SHA-256 (openwrt/lib.sh): OpenWrt, or the store
# that ENKRNETT_STORE names.
set -euo pipefail
. "$(dirname "$0")/lib.sh"

usage() { echo "usage: $0 image_builder|sdk TARGET..." >&2; exit 2; }
[ $# -ge 2 ] || usage
case "$1" in image_builder | sdk) kind=$1 ;; *) usage ;; esac
shift
for target in "$@"; do
  file=$(archive_file "$target" "$kind")
  echo "$kind of $target: $file"
done
