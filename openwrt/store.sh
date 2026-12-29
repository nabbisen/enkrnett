#!/bin/bash
# The input store (RFC 018 §1.9): given a SHA-256, it returns the bytes that have it. A store is
# a directory or an https:// address; in both, the file with SHA-256 H is at <store>/H, H in
# lower case. "The lock" is every archive of openwrt/lock/inputs.json and every package of
# openwrt/lock/packages/*.json.
#
#   openwrt/store.sh add STORE-DIR FILE...   copies each file to STORE-DIR/<its SHA-256>. A file
#                                            already there with the same bytes is left alone; one
#                                            with other bytes is an error, and is not overwritten.
#   openwrt/store.sh check STORE             every file of the lock is there and has its hash.
#                                            Reports every failure. An address is always fetched
#                                            from; no local cache is read.
#   openwrt/store.sh index STORE-DIR         one line for every hash of the lock and every place
#                                            it was read from: hash, size, file name, place,
#                                            separated by tabs, sorted by hash and then place.
set -euo pipefail
. "$(dirname "${BASH_SOURCE[0]}")/lib.sh"

# A transfer that fails is tried this often in all. Bytes with a wrong hash are never fetched
# again: that is an answer, and a wrong one.
FETCH_ATTEMPTS=3

usage() { echo "usage: $0 add STORE-DIR FILE... | check STORE | index STORE-DIR" >&2; exit 2; }

# lock_entries -> "hash<TAB>file name<TAB>place it was read from", one line for every hash and
# place of the lock, sorted by hash and then place. A lock it cannot read is an error.
lock_entries() {
  python3 - "$ROOT" "$LOCK" <<'EOF'
import glob, json, os, re, sys

root, inputs_path = sys.argv[1:]

def load(path):
    with open(path, encoding="utf-8") as f:
        data = json.load(f)
    if data.get("format") != 1:
        sys.exit(f"store: {path}: lock format {data.get('format')!r} is not one this tool reads")
    return data

openwrt = load(inputs_path)["openwrt"]
downloads = openwrt["downloads"].rstrip("/")
entries = []
for target in openwrt["targets"].values():
    for kind in ("sdk", "image_builder"):
        entries.append((target[kind]["sha256"], target[kind]["url"]))
package_locks = sorted(glob.glob(os.path.join(glob.escape(root), "openwrt/lock/packages/*.json")))
if not package_locks:
    sys.exit("store: no package lock under openwrt/lock/packages/")
for path in package_locks:
    for package in load(path)["packages"]:
        entries.append((package["sha256"], f"{downloads}/{package['path']}"))

for sha, place in sorted(set(entries)):
    if not re.fullmatch(r"[0-9a-f]{64}", sha):
        sys.exit(f"store: not a SHA-256 in lower case: {sha!r} ({place})")
    print(sha, place.rsplit("/", 1)[-1], place, sep="\t")
EOF
}

# require_directory STORE-DIR
require_directory() {
  [ -d "$1" ] || { echo "store: no such directory: $1" >&2; exit 1; }
}

ADDING=""
cleanup() { [ -z "$ADDING" ] || rm -f "$ADDING"; }
trap cleanup EXIT

cmd_add() {
  local dir=$1 file sha dest there status=0
  shift
  mkdir -p "$dir"
  for file in "$@"; do
    if [ ! -f "$file" ]; then echo "add: not a file: $file" >&2; status=1; continue; fi
    # The copy is hashed, not the source: what is stored under a name is what was hashed for it.
    ADDING=$(mktemp "$dir/.add.XXXXXX")
    if ! cp -- "$file" "$ADDING" || ! sha=$(sha256sum < "$ADDING"); then
      echo "add: cannot copy: $file" >&2; rm -f "$ADDING"; status=1; continue
    fi
    sha=${sha%% *}
    dest="$dir/$sha"
    chmod 0644 "$ADDING"
    # -n never replaces what is there; -T never moves into a directory of that name.
    [ -e "$dest" ] || mv -nT -- "$ADDING" "$dest"
    if [ ! -e "$ADDING" ]; then
      echo "added    $sha  $(basename "$file")"
      continue
    fi
    rm -f "$ADDING"
    if [ -f "$dest" ] && there=$(sha256sum < "$dest") && [ "${there%% *}" = "$sha" ]; then
      echo "present  $sha  $(basename "$file")"
    else
      echo "add: the store is damaged: $dest does not hold the bytes its name says (left as it is)" >&2
      status=1
    fi
  done
  return $status
}

# remote_sha URL -> the SHA-256 of what the address returns; fails when no transfer succeeds.
remote_sha() {
  local url=$1 attempt got
  for ((attempt = 1; attempt <= FETCH_ATTEMPTS; attempt++)); do
    # A transfer that stands still is a failed one, not one to wait for.
    if got=$(curl -fsSL --proto '=https' --proto-redir '=https' --connect-timeout 30 \
      --speed-limit 1024 --speed-time 60 "$url" | sha256sum); then
      echo "${got%% *}"
      return 0
    fi
    [ "$attempt" -eq "$FETCH_ATTEMPTS" ] || sleep $((attempt * 2))
  done
  return 1
}

cmd_check() {
  local store=$1 list files sha names got failed=0 total=0 why
  case "$store" in
    https://*) store=${store%/} ;;
    *://*) echo "check: a store is a directory or an https:// address: $store" >&2; exit 2 ;;
    *) require_directory "$store" ;;
  esac
  list=$(lock_entries) || exit 1
  # One line for every hash, with every name the lock gives it.
  files=$(awk -F'\t' '
    $1 != h { if (h != "") print h "\t" n; h = $1; n = $2; next }
    index(", " n ", ", ", " $2 ", ") == 0 { n = n ", " $2 }
    END { if (h != "") print h "\t" n }' <<< "$list")
  while IFS=$'\t' read -r sha names; do
    total=$((total + 1))
    why=""
    case "$store" in
      https://*)
        if ! got=$(remote_sha "$store/$sha" < /dev/null); then why="not answered"
        elif [ "$got" != "$sha" ]; then why="wrong bytes"; fi ;;
      *)
        if [ ! -e "$store/$sha" ]; then why="missing"
        elif [ ! -f "$store/$sha" ] || ! got=$( { sha256sum < "$store/$sha"; } 2>/dev/null); then why="unreadable"
        elif [ "${got%% *}" != "$sha" ]; then why="wrong bytes"; fi ;;
    esac
    if [ -n "$why" ]; then
      printf '%-12s %s  %s\n' "$why" "$sha" "$names" >&2
      failed=$((failed + 1))
    fi
  done <<< "$files"
  if [ "$failed" -ne 0 ]; then
    echo "check: $failed of $total files of the lock failed in $store" >&2
    return 1
  fi
  echo "check: $total of $total files of the lock are in $store, each with its hash"
}

cmd_index() {
  local store=$1 list sha name place size lines="" status=0
  require_directory "$store"
  list=$(lock_entries) || exit 1
  while IFS=$'\t' read -r sha name place; do
    if [ -f "$store/$sha" ] && size=$(stat -L -c %s "$store/$sha"); then
      lines+="$sha"$'\t'"$size"$'\t'"$name"$'\t'"$place"$'\n'
    else
      echo "index: the store lacks $sha  $name" >&2
      status=1
    fi
  done <<< "$list"
  # All or nothing: half an index reads like a whole one.
  [ $status -eq 0 ] && printf '%s' "$lines"
  return $status
}

case "${1:-}" in
  add) [ $# -ge 3 ] || usage; shift; cmd_add "$@" ;;
  check) [ $# -eq 2 ] || usage; cmd_check "$2" ;;
  index) [ $# -eq 2 ] || usage; cmd_index "$2" ;;
  *) usage ;;
esac
