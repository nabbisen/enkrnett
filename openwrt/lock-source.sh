#!/bin/bash
# The source of what the project passes on (RFC 018 §1.9; ENK-BUILD-016): OpenWrt's source tree
# at the two revisions the package locks name, OpenWrt's record of each target's build, and the
# source archives that OpenWrt's own download of one recipe leaves, for every recipe of a locked
# package, of the kernel, of the parts of the toolchain whose code ends in a program, and of what an
# image takes out of the Image Builder (openwrt/lock/image-parts.json). A file that a package's
# recipe leaves beside its stated source is held only when openwrt/lock/further-downloads.json says
# it is for a locked package. A person runs it, after the relock; no build and
# no workflow does. With the relock it is all that reads OpenWrt.
#
#   openwrt/lock-source.sh STORE-DIR
#
# STORE-DIR holds the lock's packages: what each installs is read from it. The tool adds every
# source file to it and writes openwrt/lock/source.json. A second run over the same lock writes the
# same file. It stops, writing no record, when a locked package of the feed has another version in
# its tree, when the configuration selects other packages than the lock's, when a recipe gives no
# SHA-256 for an archive its download left, when a recipe's download leaves a further file that
# further-downloads.json does not name (or that file has gone stale), when a target's record names
# another revision than the lock, when a notice is missing or is not its archive's text, or when the files would not fit one
# release of the store.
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
# target_dir ramips/mt7621 -> ramips-mt7621
target_dir() { echo "${1//\//-}"; }
# No configuration of this computer's git may change what is fetched or how a tree is written.
export GIT_CONFIG_NOSYSTEM=1 GIT_CONFIG_GLOBAL=/dev/null

mkdir -p "$STORE"
STORE=$(cd "$STORE" && pwd)
rm -rf "$WORK/release" "$WORK/bound" "$WORK/records" "$WORK/home" "$WORK/trees" "$WORK/log" "$WORK/files"
mkdir -p "$WORK/release" "$WORK/bound" "$WORK/records" "$WORK/home" "$WORK/trees" "$WORK/log"

# ----- what the lock says -----------------------------------------------------------------------
facts=$(record facts "$LOCK_DIR")
fact() { awk -F'\t' -v k="$1" '$1 == k { print $2 }' <<< "$facts"; }
BRANCH=$(fact branch)
TARGET_REVISION=$(fact target_revision)
BOUND=$(fact feed_revision_not_later_than)
DOWNLOADS=$(lock_value "['openwrt']['read_from']")
targets=$(record targets "$LOCK_DIR")

# ----- the notices that are needed --------------------------------------------------------------
# A package needs one when it states no licence, or installs a file under /lib/firmware: the second
# is read from each package file's own list, with the apk of the pinned Image Builder. Neither is a
# judgment, and both are asked before the long part.
echo "## the packages that need a notice"
: > "$WORK/firmware.tsv"
for target in $targets; do
  ib=$(image_builder "$target") || stop "the Image Builder of $target cannot be had"
  record firmware "$LOCK_DIR" "$STORE" "$target" "$ib/staging_dir/host/bin/apk" "$ib/packages" >> "$WORK/firmware.tsv"
done
record noticed "$LOCK_DIR" "$WORK/firmware.tsv"
echo "  $(cut -f1 "$WORK/firmware.tsv" | sort -u | wc -l) packages install a file under /lib/firmware; each has its notice"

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
# download LOG TREE TARGET: makes a download target, three times before it gives up: a mirror that
# fails for a moment does not end a run of hours.
download() {
  local attempt
  for attempt in 1 2; do
    ! openwrt_make "$2" "$3" -j8 V=s >> "$WORK/log/$1" 2>&1 || return 0
  done
  run "$1" "$2" "$3" -j8 V=s
}
# configure LOG TREE TARGET: the tool's own configuration, completed by OpenWrt: the target, the
# lock's profiles of it, the packages the lock names for them and no other. Not OpenWrt's
# config.buildinfo, which selects every package there is: under it a recipe fetches archives for
# packages the lock does not hold.
configure() {
  local info="$2/tmp/.packageinfo"
  record config "$LOCK_DIR" "$ROOT/openwrt/profiles" "$3" "$info" > "$2/.config"
  run "$1" "$2" defconfig
  record selected "$LOCK_DIR" "$3" "$info" "$2/.config" || exit 1
}

# The versions first: they cost a scan, the downloads much more.
echo "## the feed's packages against the recipes of $BOUND"
run bound-metadata.log "$BOUND_TREE" prepare-tmpinfo
record versions "$LOCK_DIR" "$BOUND_TREE/tmp/.packageinfo" > "$WORK/versions.tsv" || { grep -w NO "$WORK/versions.tsv" >&2; exit 1; }
echo "  $(wc -l < "$WORK/versions.tsv") packages, each with the locked version"
run release-metadata.log "$RELEASE_TREE" prepare-tmpinfo

# Every recipe by itself, into an empty download directory: what it leaves there is its source.
echo "## the source archives, one recipe at a time"
: > "$WORK/fetched.tsv"
mkdir -p "$WORK/files"
for of in release feed; do
  case $of in
    release) tree=$RELEASE_TREE commit=$RELEASE_COMMIT ;;
    feed) tree=$BOUND_TREE commit=$BOUND ;;
  esac
  for target in $targets; do
    recipes=$(record recipes "$LOCK_DIR" "$target" "$of")
    [ -n "$recipes" ] || continue
    log="$of-$(target_dir "$target").log"
    configure "$log" "$tree" "$target"
    # What a download packs a checkout of a repository with, built for the host.
    run "$log" "$tree" tools/flock/compile tools/zstd/compile -j8
    while IFS=$'\t' read -r path recipe; do
      rm -rf "$tree/dl"
      mkdir "$tree/dl"
      echo "=== $path/download" >> "$WORK/log/$log"
      download "$log" "$tree" "$path/download"
      # The compiler's recipes share the files of the directory above them.
      where=$path
      [[ "$path" != toolchain/gcc/* ]] || where=toolchain/gcc
      for file in "$tree"/dl/*; do
        [ -e "$file" ] || continue
        [ -f "$file" ] && [ ! -L "$file" ] || stop "$recipe: its download left ${file##*/}, which is not a file"
        sha=$(sha256sum < "$file")
        sha=${sha%% *}
        git -C "$GIT" grep -qIF "$sha" "$commit" -- "$where" ||
          stop "${file##*/} ($sha): the recipe it was fetched for, $recipe of $commit, gives no such SHA-256"
        printf '%s\t%s\t%s\t%s\n' "$commit" "$recipe" "${file##*/}" "$sha" >> "$WORK/fetched.tsv"
        mkdir -p "$WORK/files/$sha"
        mv -f "$file" "$WORK/files/$sha/"
      done
    done <<< "$recipes"
    echo "    $(cut -f4 "$WORK/fetched.tsv" | sort -u | wc -l) archives so far"
  done
done

# ----- the record -------------------------------------------------------------------------------
# What a package's recipe left beside its stated source is held only for a locked package.
record further "$LOCK_DIR" "$WORK/fetched.tsv" "$WORK/held.tsv" \
  "$RELEASE_COMMIT=$RELEASE_TREE/tmp/.packageinfo" "$BOUND=$BOUND_TREE/tmp/.packageinfo"
for dir in "$WORK"/files/*; do
  grep -q "$(printf '\t')${dir##*/}\$" "$WORK/held.tsv" || rm -rf "$dir"
done
record archives "$WORK/held.tsv" "$RELEASE_COMMIT" "$BOUND" > "$WORK/archives.tsv"
record notices "$LOCK_DIR" "$WORK"/files/*

echo "## into the store"
files=("$WORK"/trees/*)
while IFS=$'\t' read -r target name _ _; do files+=("$WORK/records/$(target_dir "$target")/$name"); done < "$WORK/records.tsv"
files+=("$WORK"/files/*/*)
"$ROOT/openwrt/store.sh" add "$STORE" "${files[@]}" > "$WORK/log/add.log"
record write "$LOCK_DIR/source.json" "$REPOSITORY" "$WORK/trees.tsv" "$WORK/records.tsv" "$WORK/archives.tsv"
"$ROOT/openwrt/store.sh" check "$STORE" || stop "the store does not pass the check"
# The limits of one release of the store's first public place; `publish` refuses at them.
"$ROOT/openwrt/store.sh" index "$STORE" | awk -F'\t' '
  !seen[$1]++ { files++; bytes += $2; if ($2 > largest) { largest = $2; name = $3 } }
  END {
    printf "source: openwrt/lock/source.json written; the lock names %d public files, %.0f bytes, the largest %.0f bytes (%s)\n", files, bytes, largest, name
    if (files > 998 || largest >= 2147483648) {
      print "source: they do not fit one release (998 files, each under 2 GiB): stop and report"
      exit 1
    }
  }'
