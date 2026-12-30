#!/bin/bash
# openwrt/lock-source.sh and the document openwrt/source_document.py makes from its record
# (RFC 018 §1.9, The source; ENK-BUILD-012, 016). No network and no OpenWrt: a repository of two
# commits whose Makefile answers the few targets the tool asks for (one recipe's download leaves two
# further files beside its own source), a stand-in for curl that serves
# the records of a target from a folder, a stand-in for the Image Builder's apk that prints what a
# package file holds as its listing, and a lock of small files.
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
mkdir -p "$T/upstream/src" "$T/files" "$T/bin" "$T/web/targets/t/a" "$T/make"
# An archive of original source each: src/NAME.tar.*, holding NAME-1.0/.
for d in kernel-1.0 one-1.0 gcc-1.0 musl-1.0 grub-1.0 fortify-1.0 held-1.0 spare-1.0; do mkdir -p "$T/make/$d"; echo "$d" > "$T/make/$d/README"; done
# A real notice says "offer" and speaks of years: the rules about words are ours and not a notice's.
# And one ends its lines with CR LF, as Intel's does.
printf 'You may offer this on for years,\r\n' > "$T/make/one-1.0/LICENCE"
printf 'with this notice.\n' > "$T/make/one-1.0/NOTICE"
tar -C "$T/make" -cJf "$T/upstream/src/kernel.tar.xz" kernel-1.0
tar -C "$T/make" --zstd -cf "$T/upstream/src/one.tar.zst" one-1.0
tar -C "$T/make" -cJf "$T/upstream/src/gcc.tar.xz" gcc-1.0
tar -C "$T/make" -cJf "$T/upstream/src/musl.tar.xz" musl-1.0
# A source named after a commit: the file's name carries eight characters of its id.
GRUB_FILE='grub-1.0~abcdef01.tar.xz'
tar -C "$T/make" -cJf "$T/upstream/src/$GRUB_FILE" grub-1.0
tar -C "$T/make" -cJf "$T/upstream/src/fortify.tar.xz" fortify-1.0
tar -C "$T/make" -cJf "$T/upstream/src/held.tar.xz" held-1.0
tar -C "$T/make" -cJf "$T/upstream/src/spare.tar.xz" spare-1.0
HELD=$(sha_of "$T/upstream/src/held.tar.xz"); SPARE=$(sha_of "$T/upstream/src/spare.tar.xz")
KERNEL=$(sha_of "$T/upstream/src/kernel.tar.xz"); ONE_SRC=$(sha_of "$T/upstream/src/one.tar.zst")
GRUB=$(sha_of "$T/upstream/src/$GRUB_FILE")
# recipe DIR HASH-FILE [ARCHIVE]: a recipe's directory. Its download leaves src/ARCHIVE, whose
# SHA-256 it gives in HASH-FILE; a second call for it adds a further file. `source` is for the
# stand-in Makefile alone.
recipe() {
  mkdir -p "$T/upstream/$1" "$(dirname "$T/upstream/$2")"
  [ -f "$T/upstream/$1/Makefile" ] || echo "PKG_NAME:=${1##*/}" > "$T/upstream/$1/Makefile"
  [ $# -lt 3 ] || { printf 'PKG_HASH:=%s\n' "$(sha_of "$T/upstream/src/$3")" >> "$T/upstream/$2"; echo "$3" >> "$T/upstream/$1/source"; }
}
recipe package/libs/one package/libs/one/Makefile one.tar.zst
recipe package/libs/one package/libs/one/Makefile held.tar.xz
recipe package/libs/one package/libs/one/Makefile spare.tar.xz
recipe package/libs/toolchain package/libs/toolchain/Makefile
recipe package/system/base-files package/system/base-files/Makefile
recipe package/kernel/linux package/kernel/linux/Makefile
recipe package/boot/grub2 package/boot/grub2/Makefile "$GRUB_FILE"
recipe target/linux target/linux/generic/kernel-1.0 kernel.tar.xz
recipe toolchain/gcc/final toolchain/gcc/common.mk gcc.tar.xz
recipe toolchain/musl toolchain/musl/common.mk musl.tar.xz
recipe toolchain/fortify-headers toolchain/fortify-headers/Makefile fortify.tar.xz
# The targets of OpenWrt's build system that the tool calls. Each download is one recipe's.
printf '%s\n' \
  'defconfig: ; @if [ -e $(MARKS)/surplus ]; then echo CONFIG_PACKAGE_surplus=y >> .config; fi' \
  'prepare-tmpinfo: ; mkdir -p tmp && cp meta tmp/.packageinfo' \
  'tools/flock/compile tools/zstd/compile: ;' \
  '%/download: ; @if [ -e $(MARKS)/once ]; then rm $(MARKS)/once; exit 1; fi; if [ -e $(MARKS)/broken ] && [ $* = toolchain/musl ]; then exit 1; fi; if [ -f $*/source ]; then for f in $$(cat $*/source); do cp "src/$$f" dl/; done; fi' \
  '.PHONY: defconfig prepare-tmpinfo' \
  "MARKS := $T" > "$T/upstream/Makefile"
u() { git -C "$T/upstream" "$@"; }
u init -q -b openwrt-9.9
# What OpenWrt's metadata of each tree says of the recipes, as the stand-in Makefile gives it.
long=abcdef0123456789abcdef0123456789abcdef01
printf '%s\n' 'Source-Makefile: package/libs/one/Makefile' '' \
  'Package: libone' "Version: 1.0~$long-r1" 'ABI-Version: 2' 'Source: one.tar.zst' '' \
  'Package: onespare' "Version: 1.0~$long-r1" '' \
  'Package: onetool' "Version: 1.0~$long-r1" '' \
  'Package: onemore' "Version: 1.0~$long-r1" '' \
  'Source-Makefile: package/kernel/linux/Makefile' '' 'Package: kmod-x' 'Version: 1' '' \
  'Source-Makefile: package/boot/grub2/Makefile' '' 'Package: grub2' 'Version: 1' "Source: grub-1.0~$long.tar.xz" '' \
  'Source-Makefile: package/system/base-files/Makefile' '' 'Package: base-files' 'Version: 1' '' \
  'Package: libc' 'Version: 1' '' 'Package: surplus' 'Version: 1' > "$T/upstream/meta"
u add -A; u commit -qm release
RELEASE=$(u rev-parse HEAD)
echo bound > "$T/upstream/README"
u add -A; u commit -qm bound
BOUND=$(u rev-parse HEAD)
# A commit in which the recipe of one package gives no SHA-256 for its archive: the number stands
# elsewhere in the tree, which is not the recipe's word.
echo 'PKG_NAME:=one' > "$T/upstream/package/libs/one/Makefile"
printf 'PKG_HASH:=%s\n' "$ONE_SRC" >> "$T/upstream/target/linux/generic/kernel-1.0"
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
mkdir -p "$ROOT/openwrt/lock/packages" "$ROOT/openwrt/lock/notices" "$ROOT/openwrt/profiles/dev" "$ROOT/openwrt/profiles/other"
cp "$REPO"/openwrt/{lib.sh,store.sh,lock-source.sh,source_record.py,source_document.py,apk_record.py} "$ROOT/openwrt/"
echo '{"image_builder_profile": "devboard"}' > "$ROOT/openwrt/profiles/dev/profile.json"
echo '{"image_builder_profile": "otherboard"}' > "$ROOT/openwrt/profiles/other/profile.json"
# A package file of the test is its own listing: what the stand-in apk prints for it.
# pkg NAME [DIR [FILE]]: with DIR, the package installs that directory, and in it FILE.
pkg() {
  { printf 'info:\n  name: %s\npaths: # items\n  - acl:\n      mode: 0755\n' "$1"
    if [ $# -gt 1 ]; then printf '  - name: %s\n    acl:\n      mode: 0755\n' "$2"; fi
    if [ $# -gt 2 ]; then printf '    files: # 1 items\n      - name: %s\n        size: 1\n' "$3"; fi
  } > "$T/files/$1.apk"
}
# A file among the firmware files, a directory alone there, and one that is only named alike.
files() {
  pkg libone2 usr/lib libone.so
  pkg onetool lib/firmware/one one.bin
  pkg onemore lib/firmwares not-there.bin
  pkg kmod-x lib/firmware
}
files
echo sdk > "$T/files/sdk.tar.zst"; echo ib > "$T/files/ib.tar.zst"
# The Image Builder, unpacked under its hash, as lib.sh finds it: its apk and the packages inside it.
IB="$T/cache/ib/$(sha_of "$T/files/ib.tar.zst")/openwrt-imagebuilder-fake"
mkdir -p "$IB/staging_dir/host/bin" "$IB/packages"
printf '%s\n' '#!/bin/bash' '[ "$1" = adbdump ] && cat "$2"' > "$IB/staging_dir/host/bin/apk"
chmod +x "$IB/staging_dir/host/bin/apk"
for name in kernel base-files libc; do printf 'info:\n  name: %s\npaths: # 0 items\n' "$name" > "$IB/packages/$name.apk"; done
h() { sha_of "$T/files/$1"; }
STORE_ADDRESS=https://store.invalid/releases/download/9.9.9-1
NOTICES="$ROOT/openwrt/lock/notices"
lock() {
  cat > "$ROOT/openwrt/lock/inputs.json" <<EOF
{"format": 2, "openwrt": {"baseline": "9.9", "release": "9.9.9", "read_from": "$UP", "store": "$STORE_ADDRESS", "targets": {"t/a": {
  "sdk": {"url": "$UP/targets/t/a/sdk.tar.zst", "sha256": "$(h sdk.tar.zst)"},
  "image_builder": {"url": "$UP/targets/t/a/ib.tar.zst", "sha256": "$(h ib.tar.zst)"}}}}}
EOF
  local head='"format": 2, "target": "t/a", "read_on": "2000-01-02", "source": {"branch": "openwrt-9.9",
    "target_revision": "r1-'${RELEASE:0:10}'", "feed_revision_not_later_than": "'$BOUND'", "feeds": []}'
  local inside='{"name": "kernel", "version": "6.0-r1", "file": "kernel.apk", "origin": "feeds/base/kernel/linux", "license": "GPL-2.0-only"},
  {"name": "base-files", "version": "1", "file": "base-files.apk", "origin": "feeds/base/system/base-files", "license": "GPL-2.0"},
  {"name": "libc", "version": "1", "file": "libc.apk", "origin": "feeds/base/libs/toolchain", "license": "MIT"}'
  cat > "$ROOT/openwrt/lock/packages/dev.json" <<EOF
{$head, "profile": "dev", "from_image_builder": [$inside],
 "packages": [
  {"name": "libone2", "version": "1.0~abcdef01-r1", "read_from": "$UP/packages/x/base/libone2.apk", "sha256": "$(h libone2.apk)", "origin": "feeds/base/libs/one", "license": null},
  {"name": "onetool", "version": "1.0~abcdef01-r1", "read_from": "$UP/packages/x/base/onetool.apk", "sha256": "$(h onetool.apk)", "origin": "feeds/base/libs/one", "license": "MIT"},
  {"name": "kmod-x", "version": "1", "read_from": "$UP/targets/t/a/packages/kmod-x.apk", "sha256": "$(h kmod-x.apk)", "origin": "feeds/base/kernel/linux", "license": "GPL-2.0-only"}]}
EOF
  cat > "$ROOT/openwrt/lock/packages/other.json" <<EOF
{$head, "profile": "other", "from_image_builder": [], "packages": [
  {"name": "onemore", "version": "1.0~abcdef01-r1", "read_from": "$UP/packages/x/base/onemore.apk", "sha256": "$(h onemore.apk)", "origin": "feeds/base/libs/one", "license": "MIT"}]}
EOF
  # The further files of libs/one: one is for a locked package among others, one for none.
  printf '{"files": [{"recipe": "feeds/base/libs/one", "file": "held.tar.xz", "sha256": "%s", "for": ["onespare", "onetool"], "read_at": "r1"},
    {"recipe": "feeds/base/libs/one", "file": "spare.tar.xz", "sha256": "%s", "for": ["onespare"], "read_at": "r1"}]}' "$HELD" "$SPARE" \
    > "$ROOT/openwrt/lock/further-downloads.json"
  echo '{"profiles": {"dev": {"read_at": "r1", "parts": [{"recipe": "feeds/base/boot/grub2", "what": "boot images"}]}, "other": {"read_at": "r1", "parts": []}}}' \
    > "$ROOT/openwrt/lock/image-parts.json"
  rm -f "$NOTICES"/*
  cat "$T/make/one-1.0/LICENCE" "$T/make/one-1.0/NOTICE" > "$NOTICES/libone2.txt"
  cp "$T/make/one-1.0/NOTICE" "$NOTICES/onetool.txt"
  printf '{"packages": {"libone2": {"archive": "%s", "members": ["one-1.0/LICENCE", "one-1.0/NOTICE"], "read_on": "2000-01-03", "reason": "states-none"},
    "onetool": {"archive": "%s", "members": ["one-1.0/NOTICE"], "read_on": "2000-01-03", "reason": "firmware"}}}' \
    "$ONE_SRC" "$ONE_SRC" > "$ROOT/openwrt/lock/notices.json"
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
expect "it says what the lock names now" says "the lock names 16 public files"
expect "it names the packages that install firmware" says "1 packages install a file under /lib/firmware; each has its notice"
expect "it says what the configuration selected" says "t/a: 6 packages selected, the lock's and no other"
expect "two trees, the point release's first" test "$(record "' '.join(t['commit'] for t in r['trees'])")" = "$RELEASE $BOUND"
expect "three records of the target" test "$(record "len(r['targets']['t/a'])")" -eq 3
expect "each with where it was read from" test "$(record "r['targets']['t/a'][0]['read_from']")" = "$UP/targets/t/a/config.buildinfo"
got=$(record "' '.join(a['file'] + ':' + ','.join(f['tree'] + '=' + f['recipe'] for f in a['fetched_for']) for a in r['archives'])")
expect "every source archive, with the tree and the recipe that fetched it" test "$got" = \
  "fortify.tar.xz:$RELEASE=toolchain/fortify-headers gcc.tar.xz:$RELEASE=toolchain/gcc/final $GRUB_FILE:$RELEASE=feeds/base/boot/grub2 held.tar.xz:$BOUND=feeds/base/libs/one kernel.tar.xz:$RELEASE=target/linux musl.tar.xz:$RELEASE=toolchain/musl one.tar.zst:$BOUND=feeds/base/libs/one"
expect "every file it names is in the store" test -f "$T/store/$KERNEL" -a -f "$T/store/$ONE_SRC" -a -f "$T/store/$GRUB" -a -f "$T/store/$HELD"
expect "a further file for no locked package is not added to the store" test ! -e "$T/store/$SPARE"
expect "and the run says so" says "spare.tar.xz: for onespare, none of them locked: not held"
config() { cat "$T/cache/source/release/openwrt-$RELEASE/.config"; }
expect "the configuration selects a device for each profile of the lock" \
  test "$(config | grep -c '^CONFIG_TARGET_DEVICE_t_a_DEVICE_[a-z]*board=y')" -eq 2
expect "it selects a locked package by its configuration's name" test "$(config | grep -c '^CONFIG_PACKAGE_libone=y')" -eq 1
expect "it leaves every other out" test "$(config | grep -c '^# CONFIG_PACKAGE_surplus is not set')" -eq 1
expect "it is not OpenWrt's own configuration" test "$(config | grep -c '^CONFIG_TARGET_t=y')" -eq 1 -a "$(config | grep -c ALL)" -eq 0
expect "each recipe's download is made by itself" test "$(grep -c '^=== .*/download$' "$T/cache/source/log/release-t-a.log")" -eq 8
again=$(git -C "$T/upstream" -c tar.umask=0022 archive --format=tar --prefix="openwrt-$RELEASE/" "$RELEASE" | sha256sum)
expect "a tree made again has the same hash" test "${again%% *}" = "$(record "r['trees'][0]['sha256']")"
cp "$RECORD" "$T/first.json"
tool
expect "a second run writes the same file" cmp -s "$RECORD" "$T/first.json"
index=$("$ROOT/openwrt/store.sh" index "$T/store")
expect "the index names an archive with the tree and the recipe" grep -qF \
  "$ONE_SRC	$(stat -c %s "$T/upstream/src/one.tar.zst")	one.tar.zst	$BOUND feeds/base/libs/one" <<< "$index"

# The record's order is its own, not that of what the tool was handed.
printf 'cc\ta.tar\t1\n' > "$T/trees.tsv"
printf 't/b\tz\t2\tu\nt/a\tb\t3\tu\nt/a\ta\t4\tu\n' > "$T/records.tsv"
printf 'zz\t5\tcc=b\nmm\t6\tcc=b\naa\t7\tcc=b\n' > "$T/archives.tsv"
run python3 "$REPO/openwrt/source_record.py" write "$T/order.json" u "$T/trees.tsv" "$T/records.tsv" "$T/archives.tsv"
order=$(python3 -c "import json; r=json.load(open('$T/order.json')); print(*[a['file'] for a in r['archives']], *[t + ':' + f['file'] for t, v in r['targets'].items() for f in v])")
expect "the record is sorted by target and file name" test "$order" = "aa mm zz t/a:a t/a:b t/b:z"

# stops WHAT MESSAGE: the tool stops with the message and writes no record.
stops() {
  rm -f "$RECORD"
  tool
  expect "$1" test "$rc" -ne 0 -a ! -e "$RECORD"
  expect "  and says why" says "$2"
  files; lock
}
touch "$T/once"
tool
expect "a download that fails once is made again" test "$rc" -eq 0 -a ! -e "$T/once"
touch "$T/broken"
stops "a download that keeps failing stops the tool" "make failed"
rm "$T/broken"
touch "$T/surplus"
stops "a configuration that selects a package the lock does not name stops the tool" "more: surplus; missing: none"
rm "$T/surplus"
sed -i '/"onetool"/s/1.0~abcdef01-r1/2.0-r1/' "$ROOT/openwrt/lock/packages/dev.json"
stops "another version in the bound's tree stops the tool" "onetool"
sed -i "s/$BOUND/$UNNAMED/" "$ROOT"/openwrt/lock/packages/*.json
stops "an archive for which its recipe gives no SHA-256 stops the tool" "feeds/base/libs/one of $UNNAMED, gives no such SHA-256"
cp "$T/web/targets/t/a/version.buildinfo" "$T/version.aside"
echo r1-0123456789 > "$T/web/targets/t/a/version.buildinfo"
stops "a target's record of another revision stops the tool" "its version.buildinfo states r1-0123456789"
sed -i "s/r1-${RELEASE:0:10}/r1-0123456789/" "$ROOT"/openwrt/lock/packages/*.json
stops "a revision that abbreviates no commit stops the tool" "abbreviates 0 commits"
cp "$T/version.aside" "$T/web/targets/t/a/version.buildinfo"
sed -i 's/"dev": {[^]]*]}, //' "$ROOT/openwrt/lock/image-parts.json"
stops "a profile without an entry in image-parts.json stops the tool" "dev has no entry"
sed -i 's/notice\./notice!/' "$NOTICES/libone2.txt"
stops "a notice that differs by one byte stops the tool" "its notice is not byte for byte one-1.0/LICENCE, one-1.0/NOTICE"
rm "$NOTICES/libone2.txt"
stops "a package without a licence and without a notice stops the tool" "state no licence and have no notice: libone2"
expect "  before anything is fetched" test ! -e "$T/cache/source/release/openwrt-$RELEASE"
# Neither the file nor the entry of its notice: only the rule about firmware files is left to stop it.
rm "$NOTICES/onetool.txt"
python3 -c 'import json, sys; p = sys.argv[1]; d = json.load(open(p)); del d["packages"]["onetool"]; json.dump(d, open(p, "w"))' "$ROOT/openwrt/lock/notices.json"
stops "a package with a licence that installs a firmware file needs one" "install a file under /lib/firmware and have no notice: onetool."
# A further file of a recipe's download, against its record.
further() { python3 -c 'import json, sys; p = sys.argv[1]; d = json.load(open(p)); f = d["files"]; exec(sys.argv[2]); json.dump(d, open(p, "w"))' "$ROOT/openwrt/lock/further-downloads.json" "$1"; }
further 'del f[1]'
stops "a further download without its entry stops the tool" "spare.tar.xz ($SPARE): the download of feeds/base/libs/one"
rm -f "$RECORD"; further 'del f[1]'; tool
expect "  and names what is missing" says "further-downloads.json has no entry for it"
files; lock
further 'f[0]["sha256"] = "0" * 64'
stops "an entry of another hash is no entry" "held.tar.xz ($HELD): the download of"
further 'f.append(dict(f[1], file="gone.tar.xz"))'
stops "an entry whose file no download left stops the tool" "gone.tar.xz of feeds/base/libs/one: no download left this file"
further 'f[1]["for"] = ["onespare", "nothing"]'
stops "a name in it that is no package of the recipe stops the tool" "spare.tar.xz: nothing: no package of feeds/base/libs/one"
further 'del f[1]["for"]'
stops "an entry that says for nothing stops the tool" "an entry (spare.tar.xz) lacks for"
rm "$T/inputs-only/$(h onemore.apk)"
stops "a package file that is not in the store stops the tool" "onemore: its package file is not at"
"$REPO/openwrt/store.sh" add "$T/inputs-only" "$T/files/onemore.apk" > /dev/null

# ----- the document ----------------------------------------------------------------------------
tool
cp "$RECORD" "$T/record.json"
document() { run python3 "$REPO/openwrt/source_document.py" "$@"; }
# our_words: the document without the text of the printed notices, which are not ours.
our_words() {
  awk 'fence != "" { if ($0 == fence) fence = ""; next }
       /^## / { notices = ($0 == "## Packages passed on under a notice") }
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

mkdir -p "$ROOT/openwrt/lock/patches"
document store "$ROOT/openwrt/lock" 9.9.9-1
printf '%s\n' "$out" > "$T/store.md"
expect "the store's document is made" test "$rc" -eq 0
expect "it names its release" says 'This is release `9.9.9-1` of the Enkrnett input store.'
expect "it names both trees with their hashes" says "commit \`$BOUND\` | \`openwrt-$BOUND.tar\` | \`$(record "r['trees'][1]['sha256']")\`"
expect "it names the trees after what they are" says "| **The tree of OpenWrt 9.9.9:** OpenWrt's source tree at the revision of OpenWrt 9.9.9,"
expect "  the feed's as well" says "| **The tree of the feed:** OpenWrt's source tree at the revision that bounds the feed's packages, commit \`$BOUND\`"
expect "  and uses the names where it says how exact it is" says "\`. The tree of OpenWrt 9.9.9 is that revision."
expect "it says that it holds packages of the targets and of the feed" says "series, unchanged: packages of the targets of OpenWrt 9.9.9"
expect "  and that the two archives are not in it" says "Those archives are not in this release: Enkrnett does not pass them on."
expect "  and names no build archive as a file of it" silent_on "$(h sdk.tar.zst)"
expect "the kernel is what an image takes out of the Image Builder" says "| The kernel of the image | \`target/linux\` | The tree of OpenWrt 9.9.9, and the kernel's archive |"
expect "  and each package inside it" says '| The package `base-files` `1` | `feeds/base/system/base-files` | As for every package: the table above |'
expect "  and what image-parts.json records for a profile" says '| In an image of `dev`: boot images | `feeds/base/boot/grub2` |'
expect "the packages inside are said to be no files of the release" says "$(printf 'The packages `base-files`, `kernel` and `libc` are in this\ntable for their source.')"
# Not every recipe of a tree has its archive in the release: only what is said of the table's packages.
expect "it speaks of recipes for the packages of its table" says "Each tree holds the recipe of each package of the table below"
expect "  and of an archive only where a package is built from one" says "Where a package is built from an archive of original source"
expect "it says what the hardening headers are doing there" says "$(printf 'The headers of `toolchain/fortify-headers` are\ncompiled into programs that are built with them, and their archive is here too.')"
expect "no tree is called the first" silent_on 'first tree'
expect "  or the second" silent_on 'second tree'
expect "it names a target's records" says "OpenWrt's record of its build for t/a: the configuration"
expect "it says how exact it is" says "$(printf 'A recipe that was changed\nwithout a change of its version would not have been noticed.')"
expect "a package of the feed is a row" says '| onemore | `1.0~abcdef01-r1` | `feeds/base/libs/one` | MIT | The tree of the feed, or an earlier revision |'
expect "one of a target's directory is of the point release's tree" says '| kmod-x | `1` | `feeds/base/kernel/linux` | GPL-2.0-only | The tree of OpenWrt 9.9.9 |'
expect "a package without a licence says so" says '| libone2 | `1.0~abcdef01-r1` | `feeds/base/libs/one` | Not stated: see the notice below |'
expect "one with a licence and a notice points to it" says '| onetool | `1.0~abcdef01-r1` | `feeds/base/libs/one` | MIT; see also the notice below |'
expect "a notice is introduced by its reason" says "$(printf '### libone2\n\nThis package states no licence.\n')"
expect "  firmware beside a driver's licence" says "$(printf '### onetool\n\nThis package states the licence of its driver, MIT. The firmware in it has\nconditions of its own')"
expect "its notice is printed in full" says "$(printf 'You may offer this on for years,\nwith this notice.\n```')"
expect "  with the document's line endings" silent_on $'\r'
expect "  which the document says" says "$(printf 'named with it. Its line endings are written as those\nof this document.')"
expect "  while its file beside the lock stays the archive's" test "$(head -n 1 "$NOTICES/libone2.txt")" = $'You may offer this on for years,\r'
expect "with the archive it was read from" says "From \`one-1.0/LICENCE\` and \`one-1.0/NOTICE\` in \`one.tar.zst\` (SHA-256 \`$ONE_SRC\`):"
expect "it names where to tell of a fault" says "https://github.com/nabbisen/enkrnett/issues"
expect "it promises nothing, whatever a notice says" no_promise
expect "its addresses are whole" whole_addresses
expect "\"release\" alone is the store's release" one_release store

document release "$ROOT/openwrt/lock" 1.2.3 dev
expect "a release's document is made" test "$rc" -eq 0
expect "it names the store's release and its document's address" says "Release \`9.9.9-1\` of the Enkrnett input store. Its document names every file of the source, each under its SHA-256, beside the packages the images were built from: $STORE_ADDRESS/SOURCE.md |"
expect "it names the point release's tree with its file's address" says "commit \`$RELEASE\` | In that release of the store: $STORE_ADDRESS/$(record "r['trees'][0]['sha256']") |"
expect "  and the feed's" says "commit \`$BOUND\` | In that release of the store: $STORE_ADDRESS/$(record "r['trees'][1]['sha256']") |"
expect "it says in words where a file of the store is" says "has the address of the store's document above, with its SHA-256 in the place of \`SOURCE.md\`."
expect "  and never gives the address with a stroke alone" silent_on "$STORE_ADDRESS/ "
expect "it names the kernel" says "series: the kernel and packages of the targets of OpenWrt 9.9.9"
expect "it says where the two archives are not" says "are not in the store: Enkrnett does not pass them on."
expect "the sentence above the table is the store's alone" silent_on "table for their source"
expect "it lists the released images' packages" says '| onetool |'
expect "and no others" silent_on '| onemore |'
expect "it says that nothing of OpenWrt's is changed" says "Enkrnett changes none of OpenWrt's files."
expect "its comparison is the store release's" says 'When release `9.9.9-1` of the store was made'
expect "it has the parts on patches and on Enkrnett" says "- Source: \`https://github.com/nabbisen/enkrnett\`, tag \`1.2.3\`; licence Apache-2.0"
expect "it promises nothing either" no_promise
expect "its addresses are whole" whole_addresses
expect "\"release\" alone is Enkrnett's release" one_release release
common() { sed -n '/^## Every package$/,/^## /p' "$1" | grep '^|' | grep -v '^| onemore |'; }
printf '%s\n' "$out" > "$T/release.md"
expect "one function makes the table of both" test "$(common "$T/store.md")" = "$(common "$T/release.md")"

echo x > "$ROOT/openwrt/lock/patches/one.patch"
document release "$ROOT/openwrt/lock" 1.2.3 dev
expect "with a patch it says so and lists it" says "only by the patches listed under *Carried patches*."
expect "the patch by its name" says '- `lock/patches/one.patch`'
rm -r "$ROOT/openwrt/lock/patches"
document release "$ROOT/openwrt/lock" 1.2.3 dev
expect "a lock directory without patches/ is refused for a release" test "$rc" -ne 0
expect "  and says why" says "an assembled release has one"
mkdir "$ROOT/openwrt/lock/patches"

sed -i 's/"license": null/"license": "MIT"/' "$ROOT/openwrt/lock/packages/dev.json"
echo '{"packages": {}}' > "$ROOT/openwrt/lock/notices.json"
document store "$ROOT/openwrt/lock" 9.9.9-1
expect "with no notice the part says none" says "$(printf '## Packages passed on under a notice\n\nNone.')"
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
sed -i 's/"libone2": {[^}]*},//' "$ROOT/openwrt/lock/notices.json"
refused "without a notice no document is made" "the package libone2 states no licence and has no notice"
rm "$NOTICES/onetool.txt"
refused "a notice without its file refuses it" "the package onetool has a notice in notices.json and not its file"
sed -i 's/, "reason": "firmware"//' "$ROOT/openwrt/lock/notices.json"
refused "a notice without a reason refuses it" "the notice of onetool has no reason"
sed -i 's/"reason": "firmware"/"reason": "other"/' "$ROOT/openwrt/lock/notices.json"
refused "  or with a word that is none of the three" "has no reason, or one that is none of"
sed -i 's/"reason": "firmware"/"reason": "states-none"/' "$ROOT/openwrt/lock/notices.json"
refused "a reason that is not true of the package refuses it" "the lock says otherwise"
sed -i 's/"dev": {[^]]*]}, //' "$ROOT/openwrt/lock/image-parts.json"
refused "a profile without an entry in image-parts.json refuses it" "image-parts.json has no entry for dev"
sed -i 's/"fetched_for"/"was_for"/' "$RECORD"
refused "an archive that names no recipe refuses it" "names no recipe it was fetched for"
rm "$RECORD"
refused "without the record none is made" "source.json"
sed -i "s/$BOUND/$UNNAMED/" "$ROOT"/openwrt/lock/packages/*.json
refused "a tree the lock names and the record lacks refuses it" "lacks the tree"
sed -i 's/"license": "MIT"}/"licence": "MIT"}/' "$ROOT/openwrt/lock/packages/dev.json"
refused "a package lock without licences refuses it" "lacks read_on, or origin or license"

# Rule 8: the document is plain text, and the tool takes nothing out. The line is named, escaped.
printf 'one\rtwo\n' >> "$NOTICES/libone2.txt"
refused "a notice with a carriage return alone refuses it" "under '### libone2', would hold U+000D: 'one\\rtwo'"
printf 'clear \033[2J\n' >> "$NOTICES/libone2.txt"
refused "  or with an escape character" "would hold U+001B: 'clear \\x1b[2J'"
printf 'turned \342\200\256 round\n' >> "$NOTICES/libone2.txt"
refused "  or with a format character of Unicode" "would hold U+202E: 'turned \\u202e round'"
printf 'one\342\200\250line\n' >> "$NOTICES/libone2.txt"
refused "  or with a line separator" "would hold U+2028"
printf 'one\342\200\251paragraph\n' >> "$NOTICES/libone2.txt"
refused "  or with a paragraph separator" "would hold U+2029"
printf 'a\ttab\n' >> "$NOTICES/libone2.txt"
refused "  or with a tab" "would hold U+0009"
printf '\251 not UTF-8\n' >> "$NOTICES/libone2.txt"
refused "a notice that is not UTF-8 refuses it" "the notice of libone2 is not UTF-8"
sed -i 's/"license": "MIT"}/"license": "MIT\\u001b[8m"}/' "$ROOT/openwrt/lock/packages/dev.json"
refused "  and such a character from a lock, wherever it comes from" "would hold U+001B"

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
# As an assembled release has it: the carried patches beside the lock.
mkdir -p "$T/real/patches"
cp "$REPO"/openwrt/patches/*.patch "$T/real/patches/"
profiles=$(cd "$T/real/packages" && for f in *.json; do echo "${f%.json}"; done)
# Read from the file, byte for byte: nothing but line feeds among the control characters.
is_plain() { python3 -c 'import sys, unicodedata
text = open(sys.argv[1], "rb").read().decode("utf-8")
sys.exit(any(c != "\n" and unicodedata.category(c) in ("Cc", "Cf", "Zl", "Zp") for c in text))' "$1"; }
document store "$T/real" 9.9.9-1
expect "the store's document of this repository's lock is made" test "$rc" -eq 0
python3 "$REPO/openwrt/source_document.py" store "$T/real" 9.9.9-1 > "$T/real-store.md"
expect "  it is plain text, whatever its notices end their lines with" is_plain "$T/real-store.md"
expect "  with its real notices" says "offer to sell"
expect "  seven of them" test "$(grep -c '^### ' <<< "$out")" -eq 7
expect "  its words promise nothing" no_promise
expect "  its addresses are whole" whole_addresses
expect "  \"release\" alone is the store's release" one_release store
# shellcheck disable=SC2086  # one argument for each profile
document release "$T/real" 1.2.3 $profiles
expect "the release's document of this repository's lock is made" test "$rc" -eq 0
# shellcheck disable=SC2086
python3 "$REPO/openwrt/source_document.py" release "$T/real" 1.2.3 $profiles > "$T/real-release.md"
expect "  it is plain text" is_plain "$T/real-release.md"
expect "  and states the carried patch" says "only by the patches listed under *Carried patches*."
expect "  its words promise nothing" no_promise
expect "  its addresses are whole" whole_addresses
expect "  \"release\" alone is Enkrnett's release" one_release release

echo
if [ "$failures" -eq 0 ]; then echo "source: every check passed"; else echo "source: $failures checks FAILED"; exit 1; fi
