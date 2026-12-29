#!/bin/bash
# The source of what the input store holds (RFC 018 §1.9, The source; ENK-BUILD-016): OpenWrt's
# source tree at the two revisions the package locks name, OpenWrt's record of each target's build,
# and every source archive that OpenWrt's own `make download` fetches. A person runs it, after the
# relock; no build and no workflow does. With the relock it is all that reads OpenWrt.
#
#   openwrt/lock-source.sh STORE-DIR
#
# Adds every file to STORE-DIR and writes openwrt/lock/source.json. A second run over the same lock
# writes the same file. It stops, writing no record, when a locked package of the feed has another
# version in its tree, when an archive's SHA-256 is named by no recipe, when a target's record names
# another revision than the lock, when a notice is missing or is not its archive's text, or when the
# files would not fit one release of the store.
#
# It works in openwrt/.cache/source. The repository it fetches into is kept there; the trees and
# the downloads are made anew in every run, so that every archive is fetched, and checked against
# its recipe, by the run that records it. OpenWrt's build needs what its prerequisite check asks
# for; it compiles a few programs of the host here (`flock`, `zstd` and what those need), nothing
# for a target.
#
#   ENKRNETT_OPENWRT_REPOSITORY   another address of OpenWrt's repository; the record names it
set -euo pipefail
. "$(dirname "${BASH_SOURCE[0]}")/lib.sh"

[ $# -eq 1 ] || { echo "usage: $0 STORE-DIR" >&2; exit 2; }
STORE=$1
REPOSITORY=${ENKRNETT_OPENWRT_REPOSITORY:-https://git.openwrt.org/openwrt/openwrt.git}
LOCK_DIR="$ROOT/openwrt/lock"
WORK="$CACHE/source"
record() { python3 "$ROOT/openwrt/source_record.py" "$@"; }
stop() { echo "source: $1" >&2; exit 1; }
# No configuration of this computer's git may change what is fetched or how a tree is written.
export GIT_CONFIG_NOSYSTEM=1 GIT_CONFIG_GLOBAL=/dev/null

mkdir -p "$STORE"
STORE=$(cd "$STORE" && pwd)
rm -rf "$WORK/release" "$WORK/bound" "$WORK/records" "$WORK/home" "$WORK/trees" "$WORK/log"
mkdir -p "$WORK/release" "$WORK/bound" "$WORK/records" "$WORK/home" "$WORK/trees" "$WORK/log"

# ----- what the lock says -----------------------------------------------------------------------
facts=$(record facts "$LOCK_DIR")
fact() { awk -F'\t' -v k="$1" '$1 == k { print $2 }' <<< "$facts"; }
BRANCH=$(fact branch)
TARGET_REVISION=$(fact target_revision)
BOUND=$(fact feed_revision_not_later_than)
DOWNLOADS=$(lock_value "['openwrt']['downloads']")
targets=$(record targets "$LOCK_DIR")
record noticed "$LOCK_DIR"

# ----- the targets' records ---------------------------------------------------------------------
echo "## OpenWrt's record of each target's build"
: > "$WORK/records.tsv"
for target in $targets; do
  dir="$WORK/records/$(target_dir "$target")"
  mkdir -p "$dir"
  for name in config.buildinfo feeds.buildinfo version.buildinfo; do
    url="$DOWNLOADS/targets/$target/$name"
    curl -fsS --proto '=https' --connect-timeout 30 -o "$dir/$name" "$url" < /dev/null || stop "cannot read $url"
    sha=$(sha256sum < "$dir/$name")
    printf '%s\t%s\t%s\t%s\n' "$target" "$name" "${sha%% *}" "$url" >> "$WORK/records.tsv"
  done
  stated=$(cat "$dir/version.buildinfo")
  [ "$stated" = "$TARGET_REVISION" ] || stop "$target: its version.buildinfo states $stated, the lock $TARGET_REVISION"
  echo "  $target: $stated"
done

# ----- the two trees ----------------------------------------------------------------------------
echo "## OpenWrt's source trees"
GIT="$WORK/openwrt.git"
[ -d "$GIT" ] || git init -q --bare "$GIT"
git -C "$GIT" fetch -q "$REPOSITORY" "+refs/heads/$BRANCH:refs/heads/$BRANCH" || stop "cannot fetch $BRANCH of $REPOSITORY"
# r33051-f5dae5ece4 ends in the short form of the commit that built the point release.
short=${TARGET_REVISION#*-}
matches=""
for object in $(git -C "$GIT" rev-parse --disambiguate="$short"); do
  [ "$(git -C "$GIT" cat-file -t "$object")" != commit ] ||
    { ! git -C "$GIT" merge-base --is-ancestor "$object" "refs/heads/$BRANCH" || matches+="$object "; }
done
[ "$(wc -w <<< "$matches")" -eq 1 ] || stop "$TARGET_REVISION: $short abbreviates $(wc -w <<< "$matches") commits of $BRANCH, not one"
RELEASE_COMMIT=${matches% }
git -C "$GIT" merge-base --is-ancestor "$BOUND" "refs/heads/$BRANCH" || stop "the bound $BOUND is no commit of $BRANCH"

# tree COMMIT DIR: writes the tree's archive, the same bytes twice, and unpacks it under DIR.
tree() {
  local commit=$1 dir=$2 file="openwrt-$1.tar" sha again
  for again in "$WORK/trees/$file" "$WORK/trees/$file.again"; do
    git -C "$GIT" -c tar.umask=0022 archive --format=tar --prefix="openwrt-$commit/" "$commit" > "$again"
  done
  cmp -s "$WORK/trees/$file" "$WORK/trees/$file.again" || stop "$file: a second making gave other bytes"
  rm "$WORK/trees/$file.again"
  sha=$(sha256sum < "$WORK/trees/$file")
  printf '%s\t%s\t%s\n' "$commit" "$file" "${sha%% *}" >> "$WORK/trees.tsv"
  tar -xf "$WORK/trees/$file" -C "$dir" --no-same-owner
  # "A recipe names this SHA-256", as this tool and its record say it, means that the number stands
  # somewhere in the tree. Every such number of the tree is listed.
  # git grep ends with 1 when it finds nothing: then the list is empty, and every archive unnamed.
  { git -C "$GIT" grep -hoIE '[0-9a-f]{64}' "$commit" || [ $? -eq 1 ]; } | LC_ALL=C sort -u > "$WORK/named-$commit"
  echo "  $file  ${sha%% *}"
}
: > "$WORK/trees.tsv"
tree "$RELEASE_COMMIT" "$WORK/release"
[ "$BOUND" = "$RELEASE_COMMIT" ] || tree "$BOUND" "$WORK/bound"
[ "$BOUND" != "$RELEASE_COMMIT" ] || tar -xf "$WORK/trees/openwrt-$BOUND.tar" -C "$WORK/bound" --no-same-owner
RELEASE_TREE="$WORK/release/openwrt-$RELEASE_COMMIT"
BOUND_TREE="$WORK/bound/openwrt-$BOUND"

# ----- OpenWrt's build system -------------------------------------------------------------------
# openwrt_make TREE ARG...: with nothing of this user's environment.
openwrt_make() {
  local tree=$1
  shift
  env -i HOME="$WORK/home" PATH=/usr/local/bin:/usr/bin:/bin LANG=C.UTF-8 TERM=dumb GIT_CONFIG_NOSYSTEM=1 \
    make -C "$tree" "$@" < /dev/null
}
# run LOG TREE ARG...
run() {
  local log="$WORK/log/$1"
  shift
  openwrt_make "$@" >> "$log" 2>&1 || { tail -n 30 "$log" >&2; stop "make failed; the whole output is in $log"; }
}
# configure TREE TARGET: OpenWrt's own configuration of its build for the target. Packages of
# other feeds than base fall away: those feeds are not there.
configure() {
  cp "$WORK/records/$(target_dir "$2")/config.buildinfo" "$1/.config"
  run "$(basename "$(dirname "$1")")-$(target_dir "$2").log" "$1" defconfig
}
# download LOG TREE TARGET: makes a download target, three times before it gives up: a mirror that
# fails for a moment does not end a run of hours, and what has arrived is kept.
download() {
  local attempt
  for attempt in 1 2; do
    ! openwrt_make "$2" "$3" -j8 V=s >> "$WORK/log/$1" 2>&1 || return 0
  done
  run "$1" "$2" "$3" -j8 V=s
}

# The versions first: they cost a scan, the downloads an hour.
echo "## the feed's packages against the recipes of $BOUND"
run bound-metadata.log "$BOUND_TREE" prepare-tmpinfo
record versions "$LOCK_DIR" "$BOUND_TREE/tmp/.packageinfo" > "$WORK/versions.tsv" || { grep -w NO "$WORK/versions.tsv" >&2; exit 1; }
echo "  $(wc -l < "$WORK/versions.tsv") packages, each with the locked version"

echo "## the source archives of the point release"
for target in $targets; do
  configure "$RELEASE_TREE" "$target"
  log="release-$(target_dir "$target").log"
  download "$log" "$RELEASE_TREE" download
  # `make download` ends with the status of the last of its four steps alone, so a fetch that failed
  # in another goes unseen. Each step again, by itself: it fetches only what is still missing.
  for step in tools toolchain package target; do
    download "$log" "$RELEASE_TREE" "$step/download"
  done
  echo "  $target: $(find "$RELEASE_TREE/dl" -mindepth 1 | wc -l) files so far"
done

echo "## the source archives of the feed's packages"
mkdir -p "$BOUND_TREE/dl"
for target in $targets; do
  recipes=$(record recipes "$LOCK_DIR" "$target")
  [ -n "$recipes" ] || continue
  configure "$BOUND_TREE" "$target"
  run "bound-$(target_dir "$target").log" "$BOUND_TREE" tools/flock/compile tools/zstd/compile -j8
  for recipe in $recipes; do
    download "bound-$(target_dir "$target").log" "$BOUND_TREE" "package/$recipe/download"
  done
  echo "  $target: $(find "$BOUND_TREE/dl" -mindepth 1 | wc -l) files so far"
done

# ----- the record -------------------------------------------------------------------------------
record archives "$RELEASE_COMMIT" "$WORK/named-$RELEASE_COMMIT" "$RELEASE_TREE/dl" \
  "$BOUND" "$WORK/named-$BOUND" "$BOUND_TREE/dl" > "$WORK/archives.tsv"
record notices "$LOCK_DIR" "$RELEASE_TREE/dl" "$BOUND_TREE/dl"

echo "## into the store"
files=("$WORK"/trees/*)
while IFS=$'\t' read -r target name _ _; do files+=("$WORK/records/$(target_dir "$target")/$name"); done < "$WORK/records.tsv"
files+=("$RELEASE_TREE"/dl/* "$BOUND_TREE"/dl/*)
"$ROOT/openwrt/store.sh" add "$STORE" "${files[@]}" > "$WORK/log/add.log"
record write "$LOCK_DIR/source.json" "$REPOSITORY" "$WORK/trees.tsv" "$WORK/records.tsv" "$WORK/archives.tsv"
"$ROOT/openwrt/store.sh" check "$STORE" || stop "the store does not pass the check"
# The limits of one release of the store's first public place; `publish` refuses at them.
"$ROOT/openwrt/store.sh" index "$STORE" | awk -F'\t' '
  !seen[$1]++ { files++; bytes += $2; if ($2 > largest) { largest = $2; name = $3 } }
  END {
    printf "source: openwrt/lock/source.json written; the lock names %d files, %.0f bytes, the largest %.0f bytes (%s)\n", files, bytes, largest, name
    if (files > 998 || largest >= 2147483648) {
      print "source: they do not fit one release (998 files, each under 2 GiB): stop and report"
      exit 1
    }
  }'
