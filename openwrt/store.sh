#!/bin/bash
# The input store (RFC 018 §1.9): given a SHA-256, it returns the bytes that have it. A store is
# a directory or an https:// address; in both, the file with SHA-256 H is at <store>/H, H in
# lower case. The files of a lock are of two kinds (RFC 018 §1.9). The public files, which the
# project passes on: every package of openwrt/lock/packages/*.json and every source file that
# openwrt/lock/source.json names (ENK-BUILD-016; openwrt/lock-source.sh writes it). The build
# archives, which a build only uses: the Image Builders and SDKs of openwrt/lock/inputs.json. A
# whole store holds both.
#
#   openwrt/store.sh add STORE-DIR FILE...   copies each file to STORE-DIR/<its SHA-256>. A file
#                                            already there with the same bytes is left alone; one
#                                            with other bytes is an error, and is not overwritten.
#   openwrt/store.sh check STORE             every public file of the lock is there and has its
#                                            hash. Reports every failure. An address is always
#                                            fetched from; no local cache is read.
#   openwrt/store.sh check --whole STORE     the same, and the build archives as well.
#   openwrt/store.sh index STORE-DIR         one line for every hash of a public file and every
#                                            place it was read from: hash, size, file name, place,
#                                            separated by tabs, sorted by hash and then place.
#                                            The place of a source tree is OpenWrt's repository
#                                            and the commit; of a source archive, the commit and the
#                                            recipe that fetched it, one line for each.
#                                            The index is plain text: a file name or a place with
#                                            a control or format character stops every command.
#   openwrt/store.sh publish STORE-DIR REPOSITORY TAG [--resume]
#                                            puts the public files into release TAG of a GitHub
#                                            repository (OWNER/NAME), with gh: a draft first, every
#                                            asset named by its hash, then INDEX.tsv and
#                                            SOURCE.md; published, not as latest, only after
#                                            every asset of the draft was downloaded and checked.
#                                            A published release is never touched. --resume goes on
#                                            in a draft of that name that an earlier run left.
#                                            Refuses, before anything is created, a build archive
#                                            among the files, more than 998 files or a file of
#                                            2 GiB or more: what one release of the host takes. It
#                                            is slow on purpose, 8 seconds from one upload to the
#                                            next. An upload that fails by a fault of the host or
#                                            the connection is tried three times; after a refusal
#                                            nothing is sent again.
set -euo pipefail
. "$(dirname "${BASH_SOURCE[0]}")/lib.sh"

usage() { echo "usage: $0 add STORE-DIR FILE... | check [--whole] STORE | index STORE-DIR | publish STORE-DIR REPOSITORY TAG [--resume]" >&2; exit 2; }

# lock_entries public|build|whole -> "hash<TAB>file name<TAB>place it was read from", one line for
# every hash and place, sorted by hash and then place. `public` is what the project passes on: the
# packages and the source files; `build` the archives a build only uses, the Image Builders and
# SDKs; `whole` both (RFC 018 §1.9, D-27). A lock it cannot read is an error.
lock_entries() {
  python3 - "$ROOT" "$LOCK" "$1" <<'EOF'
import glob, json, os, re, sys, unicodedata

root, inputs_path, which = sys.argv[1:]

def load(path, form=2):
    with open(path, encoding="utf-8") as f:
        data = json.load(f)
    if data.get("format") != form:
        sys.exit(f"store: {path}: lock format {data.get('format')!r} is not one this tool reads")
    return data

entries = []
record_path = os.path.join(root, "openwrt/lock/source.json")
if not os.path.exists(record_path):
    sys.exit(f"store: no {record_path}: the lock's source files are not recorded (openwrt/lock-source.sh)")
record = load(record_path, 1)
for tree in record["trees"]:
    entries.append((tree["sha256"], f"{record['repository']} {tree['commit']}", tree["file"]))
for files in record["targets"].values():
    for file in files:
        entries.append((file["sha256"], file["read_from"], file["file"]))
for archive in record["archives"]:
    for one in archive["fetched_for"]:
        entries.append((archive["sha256"], f"{one['tree']} {one['recipe']}", archive["file"]))
build = []
for target in load(inputs_path)["openwrt"]["targets"].values():
    for kind in ("sdk", "image_builder"):
        if kind in target:
            url = target[kind]["url"]
            build.append((target[kind]["sha256"], url, url.rsplit("/", 1)[-1]))
package_locks = sorted(glob.glob(os.path.join(glob.escape(root), "openwrt/lock/packages/*.json")))
if not package_locks:
    sys.exit("store: no package lock under openwrt/lock/packages/")
for path in package_locks:
    for package in load(path)["packages"]:
        place = package["read_from"]
        entries.append((package["sha256"], place, place.rsplit("/", 1)[-1]))

entries = {"public": entries, "build": build, "whole": entries + build}[which]
# The index and the messages are plain text, a field of them between two tabs or line ends: no
# file name or place holds a control or format character of Unicode, or a line separator. Looked
# at here, where each field is still one.
for sha, place, name in entries:
    for field in (name, place):
        found = next((c for c in field if unicodedata.category(c) in ("Cc", "Cf", "Zl", "Zp")), None)
        if found:
            sys.exit(f"store: a file name or a place of the lock holds U+{ord(found):04X}: {ascii(field)}")
for sha, place, name in sorted(set(entries)):
    if not re.fullmatch(r"[0-9a-f]{64}", sha):
        sys.exit(f"store: not a SHA-256 in lower case: {sha!r} ({place})")
    print(sha, name, place, sep="\t")
EOF
}

# one_per_hash < lock_entries -> "hash<TAB>names", one line for every hash
one_per_hash() {
  awk -F'\t' '
    $1 != h { if (h != "") print h "\t" n; h = $1; n = $2; next }
    index(", " n ", ", ", " $2 ", ") == 0 { n = n ", " $2 }
    END { if (h != "") print h "\t" n }'
}

# require_directory STORE-DIR
require_directory() {
  [ -d "$1" ] || { echo "store: no such directory: $1" >&2; exit 1; }
}

ADDING=""
WORK=""
CHECKING=""
cleanup() {
  [ -z "$ADDING" ] || rm -f "$ADDING"
  [ -z "$CHECKING" ] || rm -f "$CHECKING"
  [ -z "$WORK" ] || rm -rf "$WORK"
}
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

# remote_sha URL HEADERS -> the SHA-256 of what the address returns. Fails with 3 when the store
# answers that it has no such file, and with 1 when no transfer succeeds.
remote_sha() {
  local url=$1 headers=$2 attempt got
  for ((attempt = 1; attempt <= FETCH_ATTEMPTS; attempt++)); do
    : > "$headers"
    if got=$("${CURL[@]}" -D "$headers" "$url" | sha256sum); then
      echo "${got%% *}"
      return 0
    fi
    if says_absent "$headers"; then return 3; fi
    [ "$attempt" -eq "$FETCH_ATTEMPTS" ] || sleep $((attempt * 2))
  done
  return 1
}

cmd_check() {
  local store=$1 which=${2:-public} list files sha names got failed=0 total=0 why of="public files of the lock" headers="" status
  [ "$which" = public ] || of="files of the lock, the build archives included,"
  case "$store" in
    https://*) store=${store%/} ;;
    *://*) echo "check: a store is a directory or an https:// address: $store" >&2; exit 2 ;;
    *) require_directory "$store" ;;
  esac
  list=$(lock_entries "$which") || exit 1
  # One line for every hash, with every name the lock gives it.
  files=$(one_per_hash <<< "$list")
  case "$store" in https://*) headers=$(mktemp); CHECKING=$headers ;; esac
  while IFS=$'\t' read -r sha names; do
    total=$((total + 1))
    why=""
    case "$store" in
      https://*)
        status=0
        got=$(remote_sha "$store/$sha" "$headers" < /dev/null) || status=$?
        if [ "$status" -eq 3 ]; then why="missing"
        elif [ "$status" -ne 0 ]; then why="not answered"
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
    echo "check: $failed of $total $of failed in $store" >&2
    return 1
  fi
  echo "check: $total of $total $of are in $store, each with its hash"
}

cmd_index() {
  local store=$1 list sha name place size lines="" status=0
  require_directory "$store"
  list=$(lock_entries public) || exit 1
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

# ----- publish ---------------------------------------------------------------------------------

# At least this many seconds from the start of one request that creates or removes something to
# the start of the next. The host documents, "in general", 80 requests that create content a minute
# and 500 an hour, counted for the account; it does not say whether the upload of an asset is one,
# and nothing tells how many are left. So an upload is taken as one: at 8 seconds, at most 450 an
# hour, in one run or over several.
PACE=${ENKRNETT_PUBLISH_PACE:-8}

# An upload that fails by a fault of the host or the connection is tried this often in all.
UPLOAD_ATTEMPTS=3

# What one release of the host takes: 1000 assets, two of them INDEX.tsv and SOURCE.md, and each
# under 2 GiB.
RELEASE_FILES=998
RELEASE_FILE_BYTES=2147483648

# The host's list of releases is seconds behind: a draft just created may not be in it yet, and
# neither may one that another run has just created. A release read by its id is current. So the
# id of a new draft comes from its creation, and the list is read, this often at most and a second
# apart, until it shows that draft.
LIST_READS=30

# releases_of -> "id<TAB>true|false (draft)" for every release named $TAG, drafts included.
releases_of() {
  gh api --paginate "repos/$REPOSITORY/releases?per_page=100" | json_pages "
if item['tag_name'] == sys.argv[1]: print(item['id'], 'true' if item['draft'] else 'false', sep='\t')" "$TAG"
}

# pace: returns when PACE seconds have passed since the start of the last request that created or
# removed something, and takes now for the start of the next. LAST_SENT is in microseconds; a run
# begins with its own start in it, so that the pace also holds from one run to the next.
pace() {
  local left=$((LAST_SENT + PACE * 1000000 - ${EPOCHREALTIME//[!0-9]/}))
  [ "$left" -le 0 ] || sleep "$((left / 1000000)).$(printf '%06d' $((left % 1000000)))"
  LAST_SENT=${EPOCHREALTIME//[!0-9]/}
}

# send ARG...: one request that creates or removes something, at its pace. $WORK/answer gets the
# host's status line, headers and body, $WORK/error what gh says; STATUS is the HTTP status, empty
# when no answer came. Not for a subshell: the pace is kept in a variable.
send() {
  local rc=0
  pace
  gh api "$@" -i > "$WORK/answer" 2> "$WORK/error" < /dev/null || rc=$?
  STATUS=$(sed -n '1s|^HTTP/[0-9.]* \([0-9][0-9][0-9]\).*|\1|p' "$WORK/answer")
  return "$rc"
}

# answer_header NAME -> the number in that header of the last answer, if it has one
answer_header() { sed -n '1,/^\r\{0,1\}$/s/^'"$1"': *\([0-9][0-9]*\).*/\1/Ip' "$WORK/answer" | sed -n 1p; }

# said: what the host said to the last request that failed, and how long to wait when it says so.
said() {
  local wait reset
  cat "$WORK/error"
  sed '1,/^\r\{0,1\}$/d' "$WORK/answer" | head -c 1000 || true
  echo
  wait=$(answer_header retry-after)
  [ -z "$wait" ] || echo "publish: the host says to wait $wait seconds"
  reset=$(answer_header x-ratelimit-reset)
  if [ "$(answer_header x-ratelimit-remaining)" = 0 ] && [ -n "$reset" ]; then
    echo "publish: the host says that its limit is reset at $(date -u -d "@$reset" +%FT%TZ)"
  fi
}

# create_draft: a new draft named $TAG, its id in DRAFT_ID.
create_draft() {
  send --method POST "repos/$REPOSITORY/releases" -f "tag_name=$TAG" -f "name=$TAG" \
    -f "body=Input store of Enkrnett: the packages of a lock and their source, each file named by its SHA-256. INDEX.tsv lists them; SOURCE.md says where each part of the source is." \
    -F draft=true -f make_latest=false \
    || { said >&2; echo "publish: the draft could not be created; nothing is published" >&2; exit 1; }
  DRAFT_ID=$(sed '1,/^\r\{0,1\}$/d' "$WORK/answer" | python3 -I -c 'import json, sys; print(json.load(sys.stdin)["id"])') \
    || stop_publishing "the host's answer to the new draft cannot be read"
}

# require_only_release ID: returns once the list shows release ID, and only if no other release
# is named $TAG then. An older one is listed by the time this one is.
require_only_release() {
  local id=$1 read found
  for ((read = 1; read <= LIST_READS; read++)); do
    found=$(releases_of) || stop_publishing "cannot read the releases"
    if grep -q "^$id"$'\t' <<< "$found"; then
      [ "$(grep -c . <<< "$found")" -eq 1 ] && return 0
      echo "publish: $REPOSITORY has more than one release $TAG; $id is the one of this run. Nothing is published, a person has to look" >&2
      exit 1
    fi
    [ "$read" -eq "$LIST_READS" ] || sleep 1
  done
  stop_publishing "the host does not list the draft $id"
}

# assets_of RELEASE-ID -> "asset id<TAB>state<TAB>name"
assets_of() {
  gh api --paginate "repos/$REPOSITORY/releases/$1/assets?per_page=100" | json_pages "
print(item['id'], item['state'], item['name'], sep='\t')"
}

# json_pages BODY [ARG...]: the Python statement BODY run for every `item` of the JSON arrays on
# stdin (gh prints one array for each page); the ARGs are its sys.argv[1:].
json_pages() {
  python3 -c '
import json, sys
body, sys.argv = sys.argv[1], sys.argv[1:]
text, decoder, at = sys.stdin.read(), json.JSONDecoder(), 0
while at < len(text):
    if text[at].isspace():
        at += 1
        continue
    page, at = decoder.raw_decode(text, at)
    for item in page:
        exec(body)
' "$@"
}

# asset_sha ASSET-ID -> the SHA-256 of the asset's bytes as the host returns them
asset_sha() {
  local attempt got
  for ((attempt = 1; attempt <= FETCH_ATTEMPTS; attempt++)); do
    if got=$(gh api -H "Accept: application/octet-stream" "repos/$REPOSITORY/releases/assets/$1" 2> "$WORK/error" | sha256sum); then
      echo "${got%% *}"
      return 0
    fi
    cat "$WORK/error" >&2
    # A refusal is not asked again, here as at an upload.
    ! grep -q 'HTTP 4[0-9][0-9]' "$WORK/error" || return 1
    [ "$attempt" -eq "$FETCH_ATTEMPTS" ] || sleep $((attempt * 2))
  done
  return 1
}

# stop_publishing MESSAGE: the draft stays as it is.
stop_publishing() {
  echo "publish: $1" >&2
  echo "publish: the draft $TAG is left as it is; nothing is published. Run again with --resume to go on." >&2
  exit 1
}

# publication_failed RELEASE-ID ADDRESS: the request that publishes was not answered with success.
# The host may have done it all the same, so the release is read before anything is said of it.
# Returns when it is published; ends the run otherwise.
publication_failed() {
  local draft
  said >&2
  if ! draft=$(gh api "repos/$REPOSITORY/releases/$1" --jq .draft 2> "$WORK/error" < /dev/null); then
    cat "$WORK/error" >&2
    echo "publish: the request that publishes failed, and the release cannot be read: whether $TAG is published is not known." >&2
    echo "publish: look at the releases of $REPOSITORY. Published, its address is $2; a draft, --resume goes on." >&2
    exit 1
  fi
  [ "$draft" != false ] || { echo "publish: the request that publishes was answered with a failure, and the release is published" >&2; return 0; }
  stop_publishing "the release could not be published"
}

# remove ASSET-ID
remove() { send --method DELETE "repos/$REPOSITORY/releases/assets/$1" || { said >&2; return 1; }; }

# remove_asset NAME: removes whatever the draft holds under NAME, in whatever state.
remove_asset() {
  local assets asset state name
  assets=$(assets_of "$RELEASE") || stop_publishing "cannot read the assets of the draft"
  while IFS=$'\t' read -r asset state name; do
    [ "$name" = "$1" ] || continue
    echo "removing from the draft, to be uploaded again: $name ($state)"
    remove "$asset" || stop_publishing "cannot remove $name"
  done <<< "$assets"
}

# upload FILE: an asset of release $RELEASE, named as the file is. By the release's id: an upload
# by tag name would look the release up, and could find another one.
# A fault of the host or the connection (an answer of the 500s, or none) is tried again, after what
# the try left is removed. A refusal (the 400s) ends the run at once: the host's documentation says
# that a client which goes on asking while it is limited may be banned.
upload() {
  local name try
  name=$(basename "$1")
  echo "uploading $name"
  for ((try = 1; try <= UPLOAD_ATTEMPTS; try++)); do
    ! send --method POST "https://uploads.github.com/repos/$REPOSITORY/releases/$RELEASE/assets?name=$name" \
      -H "Content-Type: application/octet-stream" --input "$1" || return 0
    said >&2
    [[ "$STATUS" != 4?? ]] || stop_publishing "the host refused the upload of $name"
    if [ "$try" -lt "$UPLOAD_ATTEMPTS" ]; then
      echo "publish: the upload of $name failed; trying again" >&2
      sleep $((try * 10))
      remove_asset "$name"
    fi
  done
  stop_publishing "the upload of $name failed $UPLOAD_ATTEMPTS times"
}

cmd_publish() {
  local dir=$1 resume=$4 address list files archives count large refs found id draft assets asset state name sha names got unknown kept=" "
  REPOSITORY=$2
  TAG=$3
  [[ "$REPOSITORY" =~ ^[A-Za-z0-9_.-]+/[A-Za-z0-9_.-]+$ ]] || { echo "publish: a repository is OWNER/NAME: $REPOSITORY" >&2; exit 2; }
  [[ "$TAG" =~ ^[A-Za-z0-9][A-Za-z0-9_.-]*$ ]] || { echo "publish: not a tag name: $TAG" >&2; exit 2; }
  address="https://github.com/$REPOSITORY/releases/download/$TAG"
  LAST_SENT=${EPOCHREALTIME//[!0-9]/}

  # What is to be published is complete and right before anything is created.
  require_directory "$dir"
  cmd_check "$dir" || { echo "publish: the store directory does not pass the check; nothing done" >&2; exit 1; }
  list=$(lock_entries public) || exit 1
  files=$(one_per_hash <<< "$list")
  # An Image Builder or an SDK is never sent: the project uses them and does not pass them on.
  archives=$(lock_entries build) || exit 1
  while IFS=$'\t' read -r sha names; do
    ! grep -q "^$sha"$'\t' <<< "$archives" || { echo "publish: $sha ($names) is a build archive of the lock, which is not passed on; nothing done" >&2; exit 1; }
  done <<< "$files"
  count=$(grep -c . <<< "$files")
  [ "$count" -le "$RELEASE_FILES" ] || { echo "publish: the lock names $count public files and one release takes $RELEASE_FILES beside INDEX.tsv and SOURCE.md; nothing done" >&2; exit 1; }
  WORK=$(mktemp -d)
  cmd_index "$dir" > "$WORK/INDEX.tsv"
  large=$(awk -F'\t' -v limit="$RELEASE_FILE_BYTES" '$2 >= limit { print $3 }' "$WORK/INDEX.tsv" | LC_ALL=C sort -u)
  [ -z "$large" ] || { echo "publish: a file of 2 GiB or more does not fit a release: $large; nothing done" >&2; exit 1; }
  python3 "$ROOT/openwrt/source_document.py" store "$ROOT/openwrt/lock" "$TAG" > "$WORK/SOURCE.md" \
    || { echo "publish: SOURCE.md cannot be made; nothing done" >&2; exit 1; }

  # A query that fails must not read as "there is none".
  found=$(releases_of) || { echo "publish: cannot read the releases of $REPOSITORY; nothing done" >&2; exit 1; }
  if grep -q $'\tfalse$' <<< "$found"; then
    echo "publish: $REPOSITORY has a published release $TAG; it is not touched" >&2
    exit 1
  fi
  refs=$(gh api --paginate "repos/$REPOSITORY/git/matching-refs/tags/$TAG" | json_pages "print(item['ref'])") \
    || { echo "publish: cannot read the tags of $REPOSITORY; nothing done" >&2; exit 1; }
  if grep -qxF "refs/tags/$TAG" <<< "$refs"; then
    echo "publish: $REPOSITORY has a tag $TAG; nothing done" >&2
    exit 1
  fi
  if [ -n "$found" ] && [ "$resume" != --resume ]; then
    echo "publish: $REPOSITORY has a draft $TAG; --resume goes on in it; nothing done" >&2
    exit 1
  fi
  if [ -z "$found" ]; then
    [ "$resume" != --resume ] || { echo "publish: there is no draft $TAG to go on in; nothing done" >&2; exit 1; }
    create_draft
    id=$DRAFT_ID
    require_only_release "$id"
  else
    [ "$(grep -c . <<< "$found")" -eq 1 ] || { echo "publish: not exactly one draft $TAG in $REPOSITORY; a person has to look" >&2; exit 1; }
    IFS=$'\t' read -r id draft <<< "$found"
  fi
  # The list is behind: the release itself says whether it is still a draft.
  draft=$(gh api "repos/$REPOSITORY/releases/$id" --jq .draft) || stop_publishing "cannot read the release"
  [ "$draft" = true ] || { echo "publish: release $TAG is not a draft; it is not touched" >&2; exit 1; }
  RELEASE=$id

  # What the draft holds already. An asset nobody knows stops the run before anything is removed.
  assets=$(assets_of "$id") || stop_publishing "cannot read the assets of the draft"
  unknown=""
  while IFS=$'\t' read -r asset state name; do
    [ -n "$asset" ] || continue
    case "$name" in
      INDEX.tsv | SOURCE.md) ;;
      *) grep -q "^$name"$'\t' <<< "$files" && [[ "$name" =~ ^[0-9a-f]{64}$ ]] || unknown+=" $name" ;;
    esac
  done <<< "$assets"
  [ -z "$unknown" ] || { echo "publish: the draft holds what is no file of the lock:$unknown; nothing done, a person has to look" >&2; exit 1; }
  while IFS=$'\t' read -r asset state name; do
    [ -n "$asset" ] || continue
    if [[ "$name" =~ ^[0-9a-f]{64}$ ]] && [ "$state" = uploaded ]; then
      got=$(asset_sha "$asset" < /dev/null) || stop_publishing "cannot download $name from the draft"
      if [ "$got" = "$name" ]; then
        kept+="$name "
        continue
      fi
    fi
    echo "removing from the draft, to be uploaded again: $name ($state)"
    remove "$asset" || stop_publishing "cannot remove $name"
  done <<< "$assets"

  while IFS=$'\t' read -r sha names; do
    [[ "$kept" == *" $sha "* ]] || upload "$dir/$sha" < /dev/null
  done <<< "$files"
  upload "$WORK/INDEX.tsv"
  upload "$WORK/SOURCE.md"

  echo "checking every asset of the draft"
  assets=$(assets_of "$id") || stop_publishing "cannot read the assets of the draft"
  local expected present
  expected=$({ cut -f1 <<< "$files"; printf 'INDEX.tsv\nSOURCE.md\n'; } | LC_ALL=C sort)
  present=$(cut -f3 <<< "$assets" | LC_ALL=C sort)
  [ "$expected" = "$present" ] || stop_publishing "the draft does not hold exactly the files of the lock and the two named files"
  while IFS=$'\t' read -r asset state name; do
    case "$name" in
      INDEX.tsv | SOURCE.md) sha=$(sha256sum < "$WORK/$name"); sha=${sha%% *} ;;
      *) sha=$name ;;
    esac
    [ "$state" = uploaded ] || stop_publishing "$name is not complete ($state)"
    got=$(asset_sha "$asset" < /dev/null) || stop_publishing "cannot download $name from the draft"
    [ "$got" = "$sha" ] || stop_publishing "wrong bytes in the draft: $name"
  done <<< "$assets"

  require_only_release "$id"
  send --method PATCH "repos/$REPOSITORY/releases/$id" -F draft=false -f make_latest=false \
    || publication_failed "$id" "$address"
  echo "published: $count public files of the lock, INDEX.tsv and SOURCE.md"
  echo "address for the lock: $address"
}

case "${1:-}" in
  add) [ $# -ge 3 ] || usage; shift; cmd_add "$@" ;;
  check)
    if [ $# -eq 3 ] && [ "$2" = --whole ]; then cmd_check "$3" whole
    elif [ $# -eq 2 ]; then cmd_check "$2"
    else usage
    fi ;;
  index) [ $# -eq 2 ] || usage; cmd_index "$2" ;;
  publish)
    { [ $# -eq 4 ] || { [ $# -eq 5 ] && [ "$5" = --resume ]; }; } || usage
    cmd_publish "$2" "$3" "$4" "${5:-}" ;;
  *) usage ;;
esac
