# Shared by the openwrt/ scripts and tests/vm: the lock, the input store, the pinned archives, the
# device profiles. Source it; it defines functions and the ROOT, LOCK, CACHE, FETCH_ATTEMPTS and
# CURL variables, nothing else.
#
#   ROOT   the repository
#   LOCK   openwrt/lock/inputs.json
#   CACHE  openwrt/.cache (ENKRNETT_CACHE_DIR overrides it):
#            store/<sha256>            a file as it came from the store
#            ib/<sha256>/, sdk/<sha256>/   the tree unpacked from the archive of that hash
#
# A file of a build is asked for by its SHA-256, and each has one place (RFC 018 §1.9;
# ENK-BUILD-007, 008):
#
#                              a package                        a build archive
#   ENKRNETT_STORE not set     the lock's store, openwrt.store  OpenWrt, at the entry's url
#   ENKRNETT_STORE set         that store                       that store
#
# A store is a directory or an https:// address. One named by ENKRNETT_STORE has to be a whole
# one, with the build archives; the project's public store holds none. A file, from its place or
# from the cache, is used only when its bytes have that hash.

ROOT=${ROOT:-$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)}
LOCK="$ROOT/openwrt/lock/inputs.json"
CACHE="${ENKRNETT_CACHE_DIR:-$ROOT/openwrt/.cache}"

# A transfer that fails is tried this often in all. Bytes with a wrong hash are never fetched
# again: that is an answer, and a wrong one.
FETCH_ATTEMPTS=3
# How anything is fetched from an address: https only, redirects too; a transfer that stands still is
# a failed one, not one to wait for.
CURL=(curl -fsSL --proto '=https' --proto-redir '=https' --connect-timeout 30 --speed-limit 1024 --speed-time 60)

# lock_value "['openwrt']['release']"
lock_value() { python3 -c "import json,sys; d=json.load(open(sys.argv[1])); print(eval('d'+sys.argv[2]))" "$LOCK" "$1"; }

# json_value FILE "['a']['b']"
json_value() { python3 -c "import json,sys; d=json.load(open(sys.argv[1])); print(eval('d'+sys.argv[2]))" "$1" "$2"; }

# json_list FILE "['a']['list']"  -> one item per line
json_list() { python3 -c "import json,sys; d=json.load(open(sys.argv[1])); [print(x) for x in eval('d'+sys.argv[2])]" "$1" "$2"; }

# says_absent HEADERS: the last answer in the file of headers says that there is no such file. An
# answer is not a transfer that failed: asking again would get it again.
says_absent() {
  local status
  # A header line ends with a carriage return.
  status=$(awk '{ sub(/\r$/, "") } /^HTTP\// { s = $2 } END { print s }' "$1" 2>/dev/null)
  [ "$status" = 404 ] || [ "$status" = 410 ]
}

# store_place -> the store a build reads
store_place() {
  local store=${ENKRNETT_STORE:-}
  [ -n "$store" ] || store=$(lock_value "['openwrt'].get('store') or ''") || return 1
  case "$store" in
    https://*) echo "${store%/}" ;;
    "") echo "store: the lock names no store (openwrt.store of inputs.json) and ENKRNETT_STORE is not set" >&2; return 1 ;;
    *://*) echo "store: a store is a directory or an https:// address: $store" >&2; return 1 ;;
    *) echo "$store" ;;
  esac
}

# has_sha FILE SHA256
has_sha() {
  local got
  [ -f "$1" ] && got=$( { sha256sum < "$1"; } 2>/dev/null) && [ "${got%% *}" = "$2" ]
}

# store_way -> which of the two ways a build reads its files, for its report. It names no place: a
# directory of this computer is nobody else's business.
store_way() {
  if [ -n "${ENKRNETT_STORE:-}" ]; then echo "every file from the store that ENKRNETT_STORE named"
  else echo "the packages from the lock's store, the build archives from OpenWrt"; fi
}

# store_lacks NAME SHA256 PLACE URL: says that the place has no such file. URL is set for a build
# archive.
store_lacks() {
  # Without ENKRNETT_STORE the place of a build archive is the file's own address, not a store.
  if [ -n "$4" ] && [ -z "${ENKRNETT_STORE:-}" ]; then echo "store: $1 ($2) is not at $3" >&2; return; fi
  echo "store: $1 ($2) is not in $3" >&2
  [ -z "$4" ] ||
    echo "store: a store named by ENKRNETT_STORE has to be a whole one, with the build archives; the project's public store is not" >&2
}

# store_file SHA256 NAME [URL] -> the path of a local file with that hash, from the one place the
# table above gives. NAME is for the messages. URL is where OpenWrt has a build archive; a package
# is asked for without one.
store_file() {
  local sha=$1 name=$2 url=${3:-} dest="$CACHE/store/$1" place from part attempt
  if has_sha "$dest" "$sha"; then echo "$dest"; return 0; fi
  if [ -n "$url" ] && [ -z "${ENKRNETT_STORE:-}" ]; then
    case "$url" in
      https://*) place=$url; from=$url ;;
      *) echo "store: $name: the lock's url is not an https:// address: $url" >&2; return 1 ;;
    esac
  else
    place=$(store_place) || return 1
    from="$place/$sha"
  fi
  mkdir -p "$CACHE/store" && part=$(mktemp "$CACHE/store/.part.XXXXXX") || return 1
  case "$from" in
    https://*)
      for ((attempt = 1; ; attempt++)); do
        "${CURL[@]}" -D "$part.headers" -o "$part" "$from" && break
        if says_absent "$part.headers"; then
          rm -f "$part" "$part.headers"; store_lacks "$name" "$sha" "$place" "$url"; return 1
        fi
        if [ "$attempt" -ge "$FETCH_ATTEMPTS" ]; then
          rm -f "$part" "$part.headers"; echo "store: $name ($sha): $place does not give it" >&2; return 1
        fi
        sleep $((attempt * 2))
      done
      rm -f "$part.headers" ;;
    *)
      if ! cp "$from" "$part" 2>/dev/null; then
        rm -f "$part"; store_lacks "$name" "$sha" "$place" "$url"; return 1
      fi ;;
  esac
  if ! has_sha "$part" "$sha"; then
    rm -f "$part"; echo "store: $name ($sha): $place has other bytes under that hash (ENK-BUILD-007)" >&2; return 1
  fi
  chmod 0644 "$part" && mv -f "$part" "$dest" && echo "$dest"
}

# archive_file TARGET image_builder|sdk -> the path of a local file that is that build archive of
# the lock
archive_file() {
  local target=$1 kind=$2 sha url
  sha=$(lock_value "['openwrt']['targets']['$target']['$kind']['sha256']") || return 1
  url=$(lock_value "['openwrt']['targets']['$target']['$kind']['url']") || return 1
  store_file "$sha" "${url##*/}" "$url"
}

# archive_tree TARGET image_builder|sdk -> the directory unpacked from that archive of the lock
# (fetched and unpacked on first use)
archive_tree() {
  local target=$1 kind=$2 sha url dir archive part found
  sha=$(lock_value "['openwrt']['targets']['$target']['$kind']['sha256']") || return 1
  url=$(lock_value "['openwrt']['targets']['$target']['$kind']['url']") || return 1
  case "$kind" in image_builder) dir="$CACHE/ib/$sha" ;; sdk) dir="$CACHE/sdk/$sha" ;; *) return 1 ;; esac
  if [ ! -d "$dir" ]; then
    archive=$(archive_file "$target" "$kind") || return 1
    echo "unpacking ${url##*/}" >&2
    mkdir -p "$(dirname "$dir")" && part=$(mktemp -d "$dir.part.XXXXXX") || return 1
    # The directory gets its name only when it is whole. The files are the builder's own, whoever
    # the archive names: a build as root, in a container, cannot give them to another user.
    tar -C "$part" --no-same-owner --zstd -xf "$archive" && chmod 0755 "$part" && mv -T "$part" "$dir" || { rm -rf "$part"; return 1; }
  fi
  found=$(ls -d "$dir"/*/ 2>/dev/null | head -1 || true)
  [ -n "$found" ] || { echo "store: ${url##*/} unpacks to no directory: $dir" >&2; return 1; }
  echo "${found%/}"
}

# image_builder TARGET -> the Image Builder directory for the target (e.g. ramips/mt7621)
image_builder() { archive_tree "$1" image_builder; }

# sdk TARGET -> the SDK directory for the target
sdk() { archive_tree "$1" sdk; }

# profile_file ID -> openwrt/profiles/ID/profile.json (fails when there is none)
profile_file() {
  local f="$ROOT/openwrt/profiles/$1/profile.json"
  [ -f "$f" ] || { echo "no device profile $1 (openwrt/profiles/)" >&2; return 1; }
  echo "$f"
}

# ib_packages_arg PROFILE_FILE -> the PACKAGES= value the profile asks for: "-removed ... added ..."
ib_packages_arg() {
  { json_list "$1" "['image']['packages_remove']" | sed 's/^/-/'; json_list "$1" "['image']['packages_add']"; } | tr '\n' ' '
}

# version_of_apk FILE -> the version in enkrnett-VERSION-rN.apk
version_of_apk() { basename "$1" | sed -n 's/^enkrnett-\(.*\)-r[0-9]*\.apk$/\1/p'; }
