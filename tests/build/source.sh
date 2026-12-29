#!/bin/bash
# openwrt/lock-source.sh and the document openwrt/source_document.py makes from its record
# (RFC 018 §1.9, The source; ENK-BUILD-012, 016). No network and no OpenWrt: a repository of two
# commits whose Makefile answers the few targets the tool asks for, a stand-in for curl that serves
# the records of a target from a folder, and a lock of small files.
#
#   tests/build/source.sh
set -euo pipefail
REPO=$(cd "$(dirname "$0")/../.." && pwd)
T=$(mktemp -d)
trap 'rm -rf "$T"' EXIT
export ROOT="$T/repo"
unset ENKRNETT_CACHE_DIR
export GIT_CONFIG_NOSYSTEM=1 GIT_CONFIG_GLOBAL=/dev/null
export GIT_AUTHOR_NAME=test GIT_AUTHOR_EMAIL=test@upstream.invalid GIT_COMMITTER_NAME=test GIT_COMMITTER_EMAIL=test@upstream.invalid
failures=0

run() { rc=0; out=$("$@" 2>&1) || rc=$?; }
expect() {
  local what=$1; shift
  if "$@"; then echo "ok    $what"; else echo "FAIL  $what (exit $rc)"; printf '%s\n' "$out" | sed 's/^/      /'; failures=$((failures + 1)); fi
}
# The whole text, several lines included (grep would take each line as a pattern of its own).
says() { [[ "$out" == *"$1"* ]]; }
silent_on() { ! says "$1"; }
sha_of() { local s; s=$(sha256sum < "$1"); echo "${s%% *}"; }

# ----- the stand-in for OpenWrt's repository ---------------------------------------------------
mkdir -p "$T/upstream/src" "$T/files" "$T/bin" "$T/web/targets/t/a" "$T/make/kernel-1.0" "$T/make/one-1.0"
printf 'a kernel\n' > "$T/make/kernel-1.0/README"
# A real notice says "offer" and speaks of years: the rules about words are ours and not a notice's.
printf 'You may offer this on for years,\n' > "$T/make/one-1.0/LICENCE"
printf 'with this notice.\n' > "$T/make/one-1.0/NOTICE"
tar -C "$T/make" -cJf "$T/upstream/src/kernel.tar.xz" kernel-1.0
tar -C "$T/make" -cJf "$T/upstream/src/one.tar.xz" one-1.0
KERNEL=$(sha_of "$T/upstream/src/kernel.tar.xz"); ONE_SRC=$(sha_of "$T/upstream/src/one.tar.xz")
# The targets of OpenWrt's build system that the tool calls.
printf '%s\n' 'defconfig: ;' \
  'prepare-tmpinfo: ; mkdir -p tmp && cp meta tmp/.packageinfo' \
  'download: ; $(MAKE) tools/download; $(MAKE) toolchain/download; $(MAKE) package/download; $(MAKE) target/download' \
  'tools/download: ; test ! -e $(MARKS)/broken && mkdir -p dl && cp src/kernel.tar.xz dl/' \
  'toolchain/download package/download: ; if [ -e $(MARKS)/once ]; then rm $(MARKS)/once; exit 1; fi' \
  'target/download: ;' \
  'tools/flock/compile tools/zstd/compile: ;' \
  'package/%/download: ; mkdir -p dl && cp src/$(notdir $*).tar.xz dl/' \
  '.PHONY: defconfig prepare-tmpinfo download tools/download toolchain/download package/download target/download' \
  "MARKS := $T" > "$T/upstream/Makefile"
u() { git -C "$T/upstream" "$@"; }
u init -q -b openwrt-9.9
printf 'LINUX_KERNEL_HASH := %s\n' "$KERNEL" > "$T/upstream/hashes.mk"
u add -A; u commit -qm release
RELEASE=$(u rev-parse HEAD)
long=abcdef0123456789abcdef0123456789abcdef01
printf '%s\n' 'Source-Makefile: package/libs/one/Makefile' '' \
  'Package: libone' "Version: 1.0~$long-r1" 'ABI-Version: 2' '' \
  'Package: onetool' "Version: 1.0~$long-r1" '' \
  'Package: onemore' "Version: 1.0~$long-r1" > "$T/upstream/meta"
printf 'PKG_HASH:=%s\n' "$ONE_SRC" > "$T/upstream/hashes.mk"
u add -A; u commit -qm bound
BOUND=$(u rev-parse HEAD)
# A commit whose recipes name no archive.
printf 'nothing\n' > "$T/upstream/hashes.mk"
u add -A; u commit -qm unnamed
UNNAMED=$(u rev-parse HEAD)

UP=https://upstream.invalid/releases/9.9.9
printf 'r1-%s\n' "${RELEASE:0:10}" > "$T/web/targets/t/a/version.buildinfo"
printf 'CONFIG_TARGET_t=y\n' > "$T/web/targets/t/a/config.buildinfo"
printf 'src-git other\n' > "$T/web/targets/t/a/feeds.buildinfo"
cat > "$T/bin/curl" <<EOF
#!/bin/bash
# The records of a target, from a folder: curl ... -o FILE URL
while [ \$# -gt 1 ]; do [ "\$1" != -o ] || out=\$2; shift; done
cp "$T/web/\${1#$UP/}" "\$out"
EOF
chmod +x "$T/bin/curl"

# ----- the lock --------------------------------------------------------------------------------
mkdir -p "$ROOT/openwrt/lock/packages" "$ROOT/openwrt/lock/notices"
cp "$REPO"/openwrt/{lib.sh,store.sh,lock-source.sh,source_record.py,source_document.py} "$ROOT/openwrt/"
for name in sdk.tar.zst ib.tar.zst libone2.apk onetool.apk onemore.apk kmod-x.apk; do echo "$name" > "$T/files/$name"; done
h() { sha_of "$T/files/$1"; }
STORE_ADDRESS=https://store.invalid/releases/download/9.9.9-1
lock() {
  cat > "$ROOT/openwrt/lock/inputs.json" <<EOF
{"format": 1, "openwrt": {"baseline": "9.9", "release": "9.9.9", "downloads": "$UP", "store": "$STORE_ADDRESS", "targets": {"t/a": {
  "sdk": {"url": "$UP/targets/t/a/sdk.tar.zst", "sha256": "$(h sdk.tar.zst)"},
  "image_builder": {"url": "$UP/targets/t/a/ib.tar.zst", "sha256": "$(h ib.tar.zst)"}}}}}
EOF
  local head='"format": 1, "target": "t/a", "read_on": "2000-01-02", "source": {"branch": "openwrt-9.9",
    "target_revision": "r1-'${RELEASE:0:10}'", "feed_revision_not_later_than": "'$BOUND'", "feeds": []}'
  cat > "$ROOT/openwrt/lock/packages/dev.json" <<EOF
{$head, "from_image_builder": [{"name": "kernel", "version": "6.0-r1", "file": "kernel.apk", "origin": "feeds/base/kernel/linux", "license": "GPL-2.0-only"}],
 "packages": [
  {"name": "libone2", "version": "1.0~abcdef01-r1", "path": "packages/x/base/libone2.apk", "sha256": "$(h libone2.apk)", "origin": "feeds/base/libs/one", "license": null},
  {"name": "onetool", "version": "1.0~abcdef01-r1", "path": "packages/x/base/onetool.apk", "sha256": "$(h onetool.apk)", "origin": "feeds/base/libs/one", "license": "MIT"},
  {"name": "kmod-x", "version": "1", "path": "targets/t/a/packages/kmod-x.apk", "sha256": "$(h kmod-x.apk)", "origin": "feeds/base/kernel/linux", "license": "GPL-2.0-only"}]}
EOF
  cat > "$ROOT/openwrt/lock/packages/other.json" <<EOF
{$head, "from_image_builder": [], "packages": [
  {"name": "onemore", "version": "1.0~abcdef01-r1", "path": "packages/x/base/onemore.apk", "sha256": "$(h onemore.apk)", "origin": "feeds/base/libs/one", "license": "MIT"}]}
EOF
  cat "$T/make/one-1.0/LICENCE" "$T/make/one-1.0/NOTICE" > "$ROOT/openwrt/lock/notices/libone2.txt"
  printf '{"packages": {"libone2": {"archive": "%s", "members": ["one-1.0/LICENCE", "one-1.0/NOTICE"], "read_on": "2000-01-03"}}}' \
    "$ONE_SRC" > "$ROOT/openwrt/lock/notices.json"
}
lock
"$REPO/openwrt/store.sh" add "$T/inputs-only" "$T"/files/* > /dev/null

# ----- the tool --------------------------------------------------------------------------------
RECORD="$ROOT/openwrt/lock/source.json"
tool() {
  rm -rf "$T/store"; cp -r "$T/inputs-only" "$T/store"
  run env PATH="$T/bin:$PATH" ENKRNETT_OPENWRT_REPOSITORY="$T/upstream" ENKRNETT_CACHE_DIR="$T/cache" \
    "$ROOT/openwrt/lock-source.sh" "$T/store"
}
record() { python3 -c "import json,sys; r=json.load(open('$RECORD')); print($1)"; }

tool
expect "the tool writes the record" test "$rc" -eq 0 -a -s "$RECORD"
expect "it says what the lock names now" says "the lock names 13 files"
expect "two trees, the point release's first" test "$(record "' '.join(t['commit'] for t in r['trees'])")" = "$RELEASE $BOUND"
expect "three records of the target" test "$(record "len(r['targets']['t/a'])")" -eq 3
expect "each with where it was read from" test "$(record "r['targets']['t/a'][0]['read_from']")" = "$UP/targets/t/a/config.buildinfo"
expect "every source archive, with the tree that names it" \
  test "$(record "' '.join(a['file'] + ':' + ','.join(a['trees']) for a in r['archives'])")" = "kernel.tar.xz:$RELEASE one.tar.xz:$BOUND"
expect "every file it names is in the store" test -f "$T/store/$KERNEL" -a -f "$T/store/$ONE_SRC"
again=$(git -C "$T/upstream" -c tar.umask=0022 archive --format=tar --prefix="openwrt-$RELEASE/" "$RELEASE" | sha256sum)
expect "a tree made again has the same hash" test "${again%% *}" = "$(record "r['trees'][0]['sha256']")"
cp "$RECORD" "$T/first.json"
tool
expect "a second run writes the same file" cmp -s "$RECORD" "$T/first.json"

# The record's order is its own, not that of what the tool was handed.
printf 'cc\ta.tar\t1\n' > "$T/trees.tsv"
printf 't/b\tz\t2\tu\nt/a\tb\t3\tu\nt/a\ta\t4\tu\n' > "$T/records.tsv"
printf 'zz\t5\tcc\nmm\t6\tcc\naa\t7\tcc\n' > "$T/archives.tsv"
run python3 "$REPO/openwrt/source_record.py" write "$T/order.json" u "$T/trees.tsv" "$T/records.tsv" "$T/archives.tsv"
order=$(python3 -c "import json; r=json.load(open('$T/order.json')); print(*[a['file'] for a in r['archives']], *[t + ':' + f['file'] for t, v in r['targets'].items() for f in v])")
expect "the record is sorted by target and file name" test "$order" = "aa mm zz t/a:a t/a:b t/b:z"

# stops WHAT MESSAGE: the tool stops with the message and writes no record.
stops() {
  rm -f "$RECORD"
  tool
  expect "$1" test "$rc" -ne 0 -a ! -e "$RECORD"
  expect "  and says why" says "$2"
  lock
}
touch "$T/once"
tool
expect "a download that fails once is made again" test "$rc" -eq 0 -a ! -e "$T/once"
# The first of OpenWrt's four download steps: `make download`, there as here, passes over its failure.
touch "$T/broken"
stops "a download that keeps failing stops the tool" "make failed"
rm "$T/broken"
sed -i '/"onetool"/s/1.0~abcdef01-r1/2.0-r1/' "$ROOT/openwrt/lock/packages/dev.json"
stops "another version in the bound's tree stops the tool" "onetool"
sed -i "s/$BOUND/$UNNAMED/" "$ROOT"/openwrt/lock/packages/*.json
stops "an archive that no recipe names stops the tool" "no recipe of the tree names the SHA-256"
cp "$T/web/targets/t/a/version.buildinfo" "$T/version.aside"
echo r1-0123456789 > "$T/web/targets/t/a/version.buildinfo"
stops "a target's record of another revision stops the tool" "its version.buildinfo states r1-0123456789"
sed -i "s/r1-${RELEASE:0:10}/r1-0123456789/" "$ROOT"/openwrt/lock/packages/*.json
stops "a revision that abbreviates no commit stops the tool" "abbreviates 0 commits"
cp "$T/version.aside" "$T/web/targets/t/a/version.buildinfo"
sed -i 's/notice\./notice!/' "$ROOT/openwrt/lock/notices/libone2.txt"
stops "a notice that differs by one byte stops the tool" "its notice is not byte for byte one-1.0/LICENCE, one-1.0/NOTICE"
rm "$ROOT/openwrt/lock/notices/libone2.txt"
stops "a package without a licence and without a notice stops the tool" "state no licence and have no notice"
expect "  before anything is fetched" test ! -e "$T/cache/source/release/openwrt-$RELEASE"

# ----- the document ----------------------------------------------------------------------------
tool
cp "$RECORD" "$T/record.json"
document() { run python3 "$REPO/openwrt/source_document.py" "$@"; }
# our_words: the document without the text of the printed notices, which are not ours.
our_words() {
  awk 'fence != "" { if ($0 == fence) fence = ""; next }
       /^## / { notices = ($0 == "## Packages that state no licence") }
       notices && /^```+$/ { fence = $0; next }
       { print }' <<< "$out"
}
# Rule 3: nothing of a written offer in our words. `LICENSES/` by itself is the sentence about an
# SDK's directory; a notice's file, whose path runs through a directory of that name, is not it.
no_promise() { ! grep -qiE '\boffer|on request|years?\b|physical|medium|shipping|shipment|`LICENSES/`' <<< "$(our_words)"; }
# Rule 4, as far as it can be told without a network: the store's address is never written alone,
# and no address of a host we name lacks its scheme.
whole_addresses() {
  local words
  words=$(our_words)
  words=${words//"$STORE_ADDRESS/"/}
  [[ "$words" != *"$STORE_ADDRESS"* ]] && ! grep -qE 'github\.com|openwrt\.org' <<< "$(sed -E 's#https://[^ )`|]+##g' <<< "$words")"
}
# one_release store|release: rule 7. "Release" by itself is the document's own release, and every
# other is called by its name. After the ways these documents may speak of a release, none is left.
one_release() {
  local words
  words=$(our_words | sed -E 's#https://[^ )`|]+##g' | tr '\n' ' ')
  words=$(sed -E 's/this release//gI; s/that release of the store//gI; s/release `[^`]*` of (the store|the Enkrnett input store)//gI' <<< "$words")
  [ "$1" != store ] || words=$(sed -E "s/the release([^a-z'])/\1/gI" <<< "$words")
  ! grep -qiE '\brelease\b' <<< "$words"
}

document store "$ROOT/openwrt/lock" 9.9.9-1
printf '%s\n' "$out" > "$T/store.md"
expect "the store's document is made" test "$rc" -eq 0
expect "it names its release" says 'This is release `9.9.9-1` of the Enkrnett input store.'
expect "it names both trees with their hashes" says "commit \`$BOUND\` | \`openwrt-$BOUND.tar\` | \`$(record "r['trees'][1]['sha256']")\`"
expect "it names the trees after what they are" says "| **The tree of OpenWrt 9.9.9:** OpenWrt's source tree at the revision of OpenWrt 9.9.9,"
expect "  the feed's as well" says "| **The tree of the feed:** OpenWrt's source tree at the revision that bounds the feed's packages, commit \`$BOUND\`"
expect "  and uses the names where it says how exact it is" says "\`. The tree of OpenWrt 9.9.9 is that revision."
expect "  and for the Image Builders" says "is the tree of OpenWrt 9.9.9, and the archives that OpenWrt's build fetches"
# Not every recipe of a tree has its archive in the release: only what is said of the table's packages.
expect "it speaks of recipes for the packages of its table" says "Each tree holds the recipe of each package of the table below"
expect "  and of an archive only where a package is built from one" says "Where a package is built from an archive of original source"
expect "no tree is called the first" silent_on 'first tree'
expect "  or the second" silent_on 'second tree'
expect "it names a target's records" says "OpenWrt's record of its build for t/a: the configuration"
expect "it says how exact it is" says "$(printf 'A recipe that was changed\nwithout a change of its version would not have been noticed.')"
expect "a package of the feed is a row" says '| onetool | `1.0~abcdef01-r1` | `feeds/base/libs/one` | MIT | The tree of the feed, or an earlier revision |'
expect "one of a target's directory is of the point release's tree" says '| kmod-x | `1` | `feeds/base/kernel/linux` | GPL-2.0-only | The tree of OpenWrt 9.9.9 |'
expect "a package without a licence says so" says '| libone2 | `1.0~abcdef01-r1` | `feeds/base/libs/one` | Not stated: see below |'
expect "its notice is printed in full" says "$(printf 'You may offer this on for years,\nwith this notice.\n```')"
expect "with the archive it was read from" says "From \`one-1.0/LICENCE\` and \`one-1.0/NOTICE\` in \`one.tar.xz\` (SHA-256 \`$ONE_SRC\`):"
expect "it names every archive of the lock" says "| \`sdk.tar.zst\` | \`$(h sdk.tar.zst)\` | SDK, t/a |"
expect "it names where to tell of a fault" says "https://github.com/nabbisen/enkrnett/issues"
expect "it promises nothing, whatever a notice says" no_promise
expect "its addresses are whole" whole_addresses
expect "\"release\" alone is the store's release" one_release store

document release "$ROOT/openwrt/lock" 1.2.3 dev
expect "a release's document is made" test "$rc" -eq 0
expect "it names the store's release and its document's address" says "Release \`9.9.9-1\` of the Enkrnett input store. Its document names every file of the source, each under its SHA-256, beside the files the images were built from: $STORE_ADDRESS/SOURCE.md |"
expect "it names the point release's tree with its file's address" says "commit \`$RELEASE\` | In that release of the store: $STORE_ADDRESS/$(record "r['trees'][0]['sha256']") |"
expect "  and the feed's" says "commit \`$BOUND\` | In that release of the store: $STORE_ADDRESS/$(record "r['trees'][1]['sha256']") |"
expect "it says where a file of the store is" says "A file of the store is at $STORE_ADDRESS/ followed by its SHA-256"
expect "it lists the released images' packages" says '| onetool |'
expect "and no others" silent_on '| onemore |'
expect "it says that nothing of OpenWrt's is changed" says "Enkrnett changes none of OpenWrt's files."
expect "its comparison is the store release's" says 'When release `9.9.9-1` of the store was made'
expect "it has the parts on patches and on Enkrnett" says "- Source: \`https://github.com/nabbisen/enkrnett\`, tag \`1.2.3\`; licence Apache-2.0"
expect "it promises nothing either" no_promise
expect "its addresses are whole" whole_addresses
expect "\"release\" alone is Enkrnett's release" one_release release
common() { sed -n '/^## Every package$/,/^## /p' "$1" | grep -v '^| onemore |' | sed '$d'; }
printf '%s\n' "$out" > "$T/release.md"
expect "one function makes the table of both" test "$(common "$T/store.md")" = "$(common "$T/release.md")"

mkdir -p "$ROOT/openwrt/lock/patches"; echo x > "$ROOT/openwrt/lock/patches/one.patch"
document release "$ROOT/openwrt/lock" 1.2.3 dev
expect "with a patch it says so and lists it" says "only by the patches listed under *Carried patches*."
expect "the patch by its name" says '- `lock/patches/one.patch`'
rm -r "$ROOT/openwrt/lock/patches"

sed -i 's/"license": null/"license": "MIT"/' "$ROOT/openwrt/lock/packages/dev.json"
document store "$ROOT/openwrt/lock" 9.9.9-1
expect "with every licence stated the part says none" says "$(printf '## Packages that state no licence\n\nNone.')"
lock

# refused WHAT MESSAGE: neither document is made.
refused() {
  document store "$ROOT/openwrt/lock" 9.9.9-1
  expect "$1" test "$rc" -ne 0
  expect "  and says why" says "$2"
  document release "$ROOT/openwrt/lock" 1.2.3 dev
  expect "  and the release's is refused too" test "$rc" -ne 0
  lock; cp "$T/record.json" "$RECORD"
}
rm "$ROOT/openwrt/lock/notices/libone2.txt"
refused "without a notice no document is made" "the package libone2 states no licence and has no notice"
rm "$RECORD"
refused "without the record none is made" "source.json"
sed -i "s/$BOUND/$UNNAMED/" "$ROOT"/openwrt/lock/packages/*.json
refused "a tree the lock names and the record lacks refuses it" "lacks the tree"
sed -i 's/"license": "MIT"}/"licence": "MIT"}/' "$ROOT/openwrt/lock/packages/dev.json"
refused "a package lock without licences refuses it" "lacks read_on, or origin or license"

sed -i "s|\"store\": \"$STORE_ADDRESS\", ||" "$ROOT/openwrt/lock/inputs.json"
document release "$ROOT/openwrt/lock" 1.2.3 dev
expect "a release's document of a lock that names no store is refused" test "$rc" -ne 0
expect "  and says why" says "names no store"

# ----- the documents of this repository's lock -------------------------------------------------
# The fixtures have no notice with the words of a real one. Every package lock goes into both
# documents: only the test VM's holds packages that state no licence.
cp -r "$REPO/openwrt/lock" "$T/real"
python3 - "$T/real/inputs.json" "$STORE_ADDRESS" <<'EOF'
import json, sys
path, address = sys.argv[1:]
inputs = json.load(open(path))
inputs["openwrt"]["store"] = address
json.dump(inputs, open(path, "w"))
EOF
profiles=$(cd "$T/real/packages" && for f in *.json; do echo "${f%.json}"; done)
document store "$T/real" 9.9.9-1
expect "the store's document of this repository's lock is made" test "$rc" -eq 0
expect "  with its real notices" says "offer to sell"
expect "  its words promise nothing" no_promise
expect "  its addresses are whole" whole_addresses
expect "  \"release\" alone is the store's release" one_release store
# shellcheck disable=SC2086  # one argument for each profile
document release "$T/real" 1.2.3 $profiles
expect "the release's document of this repository's lock is made" test "$rc" -eq 0
expect "  its words promise nothing" no_promise
expect "  its addresses are whole" whole_addresses
expect "  \"release\" alone is Enkrnett's release" one_release release

echo
if [ "$failures" -eq 0 ]; then echo "source: every check passed"; else echo "source: $failures checks FAILED"; exit 1; fi
