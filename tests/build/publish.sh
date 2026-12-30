#!/bin/bash
# openwrt/store.sh publish, with a lock of small files (ENK-BUILD-007): the public files, the index
# and the document that says where their source is (RFC 018 §1.9; ENK-BUILD-012, 016; the
# document's own tests are in source.sh). No network: a stand-in for gh keeps a repository's
# releases in a folder.
#
#   tests/build/publish.sh
set -euo pipefail
REPO=$(cd "$(dirname "$0")/../.." && pwd)
T=$(mktemp -d)
trap 'rm -rf "$T"' EXIT
export ROOT="$T/repo"
unset ENKRNETT_CACHE_DIR
failures=0

run() { rc=0; out=$("$@" 2>&1) || rc=$?; }
expect() {
  local what=$1; shift
  if "$@"; then echo "ok    $what"; else echo "FAIL  $what (exit $rc)"; printf '%s\n' "$out" | sed 's/^/      /'; failures=$((failures + 1)); fi
}
says() { grep -qF -- "$1" <<< "$out"; }
sha_of() { local s; s=$(sha256sum < "$1"); echo "${s%% *}"; }

# ----- the lock and its files ------------------------------------------------------------------
mkdir -p "$ROOT/openwrt/lock/packages" "$T/files" "$T/bin"
cp "$REPO/openwrt/source_document.py" "$ROOT/openwrt/"
printf 'an SDK\n' > "$T/files/sdk.tar.zst"
printf 'an Image Builder\n' > "$T/files/ib.tar.zst"
printf 'a package\n' > "$T/files/one.apk"
printf 'a tree\n' > "$T/files/openwrt-aaaa.tar"
printf 'another tree\n' > "$T/files/openwrt-bbbb.tar"
SDK=$(sha_of "$T/files/sdk.tar.zst"); IB=$(sha_of "$T/files/ib.tar.zst"); ONE=$(sha_of "$T/files/one.apk")
TA=$(sha_of "$T/files/openwrt-aaaa.tar"); TB=$(sha_of "$T/files/openwrt-bbbb.tar")
UP=https://upstream.invalid/releases/9.9.9
cat > "$ROOT/openwrt/lock/inputs.json" <<EOF
{"format": 2, "openwrt": {"baseline": "9.9", "release": "9.9.9", "store": "https://store.invalid/of-the-lock", "targets": {"t/a": {
  "sdk": {"url": "$UP/targets/t/a/sdk.tar.zst", "sha256": "$SDK"},
  "image_builder": {"url": "$UP/targets/t/a/ib.tar.zst", "sha256": "$IB"}}}}}
EOF
cat > "$ROOT/openwrt/lock/packages/first.json" <<EOF
{"format": 2, "profile": "dev", "read_on": "2000-01-02", "source": {"branch": "openwrt-9.9", "target_revision": "r1-aaaa",
  "feed_revision_not_later_than": "bbbb", "feeds": []},
 "from_image_builder": [{"name": "kernel", "version": "6.0-r1", "file": "kernel.apk", "origin": "feeds/base/kernel/linux", "license": "GPL-2.0-only"}],
 "packages": [{"name": "one", "version": "1.0~1", "read_from": "$UP/packages/x/base/one.apk", "sha256": "$ONE", "origin": "feeds/base/libs/one", "license": null}]}
EOF
# The record of the source files, and the notice of the package that states no licence. The public
# files are three: the package and the two trees; the records and the archive are the package's
# bytes again.
record() {
  cat > "$ROOT/openwrt/lock/source.json" <<EOF
{"format": 1, "repository": "https://upstream.invalid/openwrt.git",
 "trees": [{"commit": "aaaa", "file": "openwrt-aaaa.tar", "sha256": "$TA"}, {"commit": "bbbb", "file": "openwrt-bbbb.tar", "sha256": "$TB"}],
 "targets": {"t/a": [{"file": "config.buildinfo", "sha256": "$ONE", "read_from": "$UP/targets/t/a/config.buildinfo"},
   {"file": "feeds.buildinfo", "sha256": "$ONE", "read_from": "$UP/targets/t/a/feeds.buildinfo"},
   {"file": "version.buildinfo", "sha256": "$ONE", "read_from": "$UP/targets/t/a/version.buildinfo"}]},
 "archives": [{"file": "one.tar.xz", "sha256": "$ONE", "fetched_for": [{"tree": "bbbb", "recipe": "feeds/base/libs/one"}]}]}
EOF
}
record
mkdir -p "$ROOT/openwrt/lock/notices"
echo "the notice of one" > "$ROOT/openwrt/lock/notices/one.txt"
printf '{"packages": {"one": {"archive": "%s", "members": ["one/LICENCE"], "read_on": "2000-01-03", "reason": "states-none"}}}' "$ONE" > "$ROOT/openwrt/lock/notices.json"
echo '{"profiles": {"dev": {"read_at": "r1", "parts": []}}}' > "$ROOT/openwrt/lock/image-parts.json"
mkdir -p "$T/store"
"$REPO/openwrt/store.sh" add "$T/store" "$T"/files/* > /dev/null

# ----- the stand-in for gh ---------------------------------------------------------------------
cat > "$T/bin/gh" <<'EOF'
#!/usr/bin/env python3
# Enough of `gh` for openwrt/store.sh publish: one repository, kept in $GH/state.json.
# It answers a request that creates or removes something as `gh api -i` does: status line, headers
# and body, and its own word on stderr. $GH/fail-upload: "NAME STATUS TIMES", that upload fails so
# often, with that HTTP status or with "none" for no answer, and leaves an unfinished asset.
# $GH/refuse-download, $GH/refuse-publish: a 403 there. $GH/times: when each such request came.
# $GH/fail-publish: "STATUS DONE", the publication is answered with that status or with "none",
# and is done when DONE is "yes"; $GH/unreadable-after-publish: the release cannot be read after it.
# $GH/fail-after-uploads: that many uploads succeed, the next is refused. $GH/damage: the name of
# an upload whose bytes are stored wrong. $GH/lose: the name of an upload that is not stored.
# $GH/fail-listing: the list of releases cannot be read. The list is behind, as the host's is:
# $GH/lag: so many reads of the list do not show a release created after it was written; a
# release's "hidden" in the state: the same for one that is there; "listed_as_draft": the list
# calls it a draft whatever it is.
import json, os, shutil, sys, time
GH = os.environ["GH"]
args = sys.argv[1:]
with open(f"{GH}/log", "a") as f:
    f.write(" ".join(a.replace("\n", " ") for a in args) + "\n")
headers = args[-1:] == ["-i"]
if headers:
    del args[-1]
    with open(f"{GH}/times", "a") as f:
        f.write(f"{time.time()}\n")
def answer(status, body="", extra=()):
    assert headers, args
    sys.stdout.write("".join(f"{line}\r\n" for line in (f"HTTP/2.0 {status} x", "Content-Type: application/json", *extra, "")) + body)
def fail(status, message, extra=()):
    answer(status, json.dumps({"message": message}), extra)
    sys.stderr.write(f"gh: {message} (HTTP {status})\n")
    sys.exit(1)
state = json.load(open(f"{GH}/state.json")) if os.path.exists(f"{GH}/state.json") else {"tags": [], "releases": [], "next": 1}
def save():
    json.dump(state, open(f"{GH}/state.json", "w"))
def new_id():
    state["next"] += 1
    return state["next"]
def number(name):
    return int(open(f"{GH}/{name}").read()) if os.path.exists(f"{GH}/{name}") else 0
def pages(items):  # one array for each item, as gh does for one for each page
    print("".join(json.dumps([i]) for i in items) or "[]")
def release(rid):
    return next(r for r in state["releases"] if r["id"] == int(rid))
def asset(aid):
    return next((r, a) for r in state["releases"] for a in r["assets"] if a["id"] == int(aid))

if args[:2] == ["api", "--paginate"]:
    path = args[2].split("?")[0].split("/")[3:]
    if path[:3] == ["git", "matching-refs", "tags"]:
        pages([{"ref": "refs/tags/" + t} for t in state["tags"] if t.startswith(path[3])])
    elif path == ["releases"]:
        if os.path.exists(f"{GH}/fail-listing"):
            sys.exit("stand-in: HTTP 502")
        shown = []
        for r in state["releases"]:
            if r.get("hidden", 0) > 0:
                r["hidden"] -= 1
                continue
            shown.append(dict(r, draft=True) if r.get("listed_as_draft") else r)
        save()
        pages(shown)
    elif path[0] == "releases" and path[2:] == ["assets"]:
        pages(release(path[1])["assets"])
    else:
        sys.exit("stand-in: unknown query " + args[2])
elif args[:2] == ["api", "-H"]:
    if os.path.exists(f"{GH}/refuse-download"):
        sys.exit("gh: You have exceeded a secondary rate limit (HTTP 403)")
    sys.stdout.buffer.write(open(f"{GH}/blob-{args[3].rsplit('/', 1)[1]}", "rb").read())
elif args[0] == "api" and args[1].startswith("repos/") and args[2:] == ["--jq", ".draft"]:
    if os.path.exists(f"{GH}/unreadable-after-publish") and "--method PATCH" in open(f"{GH}/log").read():
        sys.exit("gh: Server Error (HTTP 502)")
    print("true" if release(args[1].rsplit("/", 1)[1])["draft"] else "false")
elif args[:3] == ["api", "--method", "DELETE"]:
    r, a = asset(args[3].rsplit("/", 1)[1])
    r["assets"].remove(a)
    save()
    answer(204)
elif args[:3] == ["api", "--method", "PATCH"]:
    r = release(args[3].rsplit("/", 1)[1])
    assert args[4:] == ["-F", "draft=false", "-f", "make_latest=false"], args
    if os.path.exists(f"{GH}/refuse-publish"):
        fail(403, "You have exceeded a secondary rate limit")
    order = f"{GH}/fail-publish"
    if os.path.exists(order):
        status, done = open(order).read().split()
        if done == "yes":
            r["draft"] = False
            state["tags"].append(r["tag_name"])
            save()
        if status == "none":
            sys.exit("error connecting to api.github.com")
        fail(int(status), "Server Error")
    r["draft"] = False
    state["tags"].append(r["tag_name"])
    save()
    answer(200, "{}")
elif args[:3] == ["api", "--method", "POST"] and args[3].startswith("repos/"):
    fields = dict(a.split("=", 1) for a in args[4:] if "=" in a)
    assert fields["draft"] == "true" and fields["make_latest"] == "false", args
    rid = new_id()
    state["releases"].append({"id": rid, "tag_name": fields["tag_name"], "draft": True, "assets": [], "hidden": number("lag")})
    save()
    answer(201, json.dumps({"id": rid}))
elif args[:3] == ["api", "--method", "POST"]:
    url, name = args[3].split("?name=")
    assert url.startswith("https://uploads.github.com/repos/owner/store/releases/") and url.endswith("/assets"), args
    r = release(url.split("/")[-2])
    source = args[args.index("--input") + 1]
    limit = f"{GH}/fail-after-uploads"
    if os.path.exists(limit):
        left = int(open(limit).read())
        if left == 0:
            fail(403, "You have exceeded a secondary rate limit", ["Retry-After: 60"])
        open(limit, "w").write(str(left - 1))
    if any(a["name"] == name for a in r["assets"]):
        fail(422, "Validation Failed: already_exists")
    aid = new_id()
    order = f"{GH}/fail-upload"
    if os.path.exists(order):
        failing, status, times = open(order).read().split()
        if failing == name and int(times) > 0:
            open(order, "w").write(f"{failing} {status} {int(times) - 1}")
            r["assets"].append({"id": aid, "name": name, "state": "starter"})
            save()
            if status == "none":
                sys.exit("error connecting to uploads.github.com")
            fail(int(status), "Error updating policy")
    if os.path.exists(f"{GH}/lose") and open(f"{GH}/lose").read() == name:
        answer(201, "{}")  # reported as uploaded, and not there
        sys.exit(0)
    shutil.copy(source, f"{GH}/blob-{aid}")
    if os.path.exists(f"{GH}/damage") and open(f"{GH}/damage").read() == name:
        open(f"{GH}/blob-{aid}", "a").write("x")
    r["assets"].append({"id": aid, "name": name, "state": "uploaded"})
    save()
    answer(201, "{}")
else:
    sys.exit("stand-in: unknown command " + " ".join(args))
EOF
# sleep records what it was asked for and returns at once; with REAL_SLEEP set it also sleeps.
printf '#!/bin/sh\necho "sleep $*" >> "$GH/log"\n[ -z "${REAL_SLEEP:-}" ] || exec /bin/sleep "$@"\n' > "$T/bin/sleep"
chmod +x "$T/bin/gh" "$T/bin/sleep"
export GH="$T/gh"

empty_repository() { rm -rf "$GH"; mkdir -p "$GH"; : > "$GH/log"; }
# Without the pace, which has its own checks below.
publish() { : > "$GH/log"; run env PATH="$T/bin:$PATH" ENKRNETT_PUBLISH_PACE=0 "$REPO/openwrt/store.sh" publish "$T/store" owner/store 9.9.9-1 "$@"; }
changes() { grep -c '^api --method' "$GH/log" || true; }
uploads() { sed -n 's/^api --method POST https:\/\/uploads[^?]*?name=\([^ ]*\) .*/\1/p' "$GH/log" | tr '\n' ' '; }
# of STATEMENT: a value out of the stand-in's one release
of() { python3 -c "import json,sys; r=json.load(open('$GH/state.json'))['releases'][0]; print($1)"; }
asset_id() { of "next(a['id'] for a in r['assets'] if a['name']=='$1')"; }
set_state() { python3 -c "
import json; p='$GH/state.json'; s=json.load(open(p))
$1
json.dump(s, open(p,'w'))"; }
first=$(printf '%s\n' "$TA" "$TB" "$ONE" | LC_ALL=C sort | tr '\n' ' ')

# ----- a whole run -----------------------------------------------------------------------------
empty_repository
publish
expect "a whole run succeeds" test "$rc" -eq 0
expect "it prints the address for the lock" says "https://github.com/owner/store/releases/download/9.9.9-1"
expect "the files go first, then the index, then the document" test "$(uploads)" = "${first}INDEX.tsv SOURCE.md "
expect "the release is published" test "$(of "r['draft']")" = False
expect "it holds five assets" test "$(of "len(r['assets'])")" -eq 5
expect "  none of them a build archive of the lock" test "$(of "sum(a['name'] in ('$SDK', '$IB') for a in r['assets'])")" -eq 0
expect "every asset is read back before the release is published" test "$(sed -n '/--method PATCH/q; /^api -H/p' "$GH/log" | wc -l)" -eq 5
expect "the document beside the files is that of the release" grep -qF 'This is release `9.9.9-1` of the Enkrnett input store.' "$GH/blob-$(asset_id SOURCE.md)"

publish
expect "a second run is refused" test "$rc" -ne 0
expect "and says why" says "published release"
expect "and changes nothing" test "$(changes)" -eq 0
publish --resume
expect "--resume does not touch a published release" test "$rc" -ne 0 -a "$(changes)" -eq 0

# ----- what else is refused --------------------------------------------------------------------
empty_repository
printf '{"tags": ["9.9.9-1"], "releases": [], "next": 1}' > "$GH/state.json"
publish
expect "a tag of that name is refused" test "$rc" -ne 0 -a "$(changes)" -eq 0

empty_repository
printf '{"tags": [], "releases": [{"id": 2, "tag_name": "9.9.9-1", "draft": true, "assets": []}], "next": 2}' > "$GH/state.json"
publish
expect "a draft of that name is refused without --resume" test "$rc" -ne 0 -a "$(changes)" -eq 0

empty_repository
publish --resume
expect "--resume without a draft is refused" test "$rc" -ne 0 -a "$(changes)" -eq 0

empty_repository
two='[{"id": 2, "tag_name": "9.9.9-1", "draft": true, "assets": []}, {"id": 3, "tag_name": "9.9.9-1", "draft": true, "assets": []}]'
printf '{"tags": [], "releases": %s, "next": 3}' "$two" > "$GH/state.json"
publish --resume
expect "two drafts of one name are for a person to sort out" test "$rc" -ne 0 -a "$(changes)" -eq 0

empty_repository
run env PATH="$T/bin:$PATH" "$REPO/openwrt/store.sh" publish "$T/store" owner/store 'a b'
expect "what is no tag name is refused" test "$rc" -eq 2 -a ! -s "$GH/log"
run env PATH="$T/bin:$PATH" "$REPO/openwrt/store.sh" publish "$T/store" store 9.9.9-1
expect "what is no OWNER/NAME is refused" test "$rc" -eq 2 -a ! -s "$GH/log"

empty_repository
touch "$GH/fail-listing"
publish
expect "releases that cannot be read are not taken for none" test "$rc" -ne 0 -a "$(changes)" -eq 0

empty_repository
# Changed bytes: only the check sees them; the index would list the file as it is.
cp "$T/store/$ONE" "$T/one.aside"
echo damaged >> "$T/store/$ONE"
publish
expect "a store directory that fails the check is not published" test "$rc" -ne 0 -a ! -s "$GH/log"
mv "$T/one.aside" "$T/store/$ONE"

# ----- the list of releases is behind ----------------------------------------------------------
empty_repository
echo 3 > "$GH/lag"
publish
expect "a draft the list shows late is found" test "$rc" -eq 0 -a "$(of "r['draft']")" = False

empty_repository
printf '{"tags": [], "releases": [{"id": 2, "tag_name": "9.9.9-1", "draft": true, "assets": [], "hidden": 1}], "next": 2}' > "$GH/state.json"
publish
expect "an earlier draft not yet listed when the run began stops it" test "$rc" -ne 0
expect "the run says that there are two" says "more than one release 9.9.9-1"
expect "nothing is uploaded or published" test -z "$(uploads)" -a "$(grep -c -- '--method PATCH' "$GH/log")" -eq 0

# The list is read at the start of a run, after the creation, and before the publication.
empty_repository
printf '{"tags": [], "releases": [{"id": 2, "tag_name": "9.9.9-1", "draft": true, "assets": [], "hidden": 2}], "next": 2}' > "$GH/state.json"
publish
expect "another draft that is listed only after the uploads stops the publication" test "$rc" -ne 0 -a "$(grep -c -- '--method PATCH' "$GH/log")" -eq 0

empty_repository
echo 1000 > "$GH/lag"
publish
expect "a draft the list never shows stops the run" test "$rc" -ne 0 -a -z "$(uploads)"
expect "and says that --resume goes on" says "--resume"

empty_repository
printf '{"tags": [], "releases": [{"id": 2, "tag_name": "9.9.9-1", "draft": false, "assets": [], "listed_as_draft": true}], "next": 2}' > "$GH/state.json"
publish --resume
expect "a published release the list still calls a draft is not touched" test "$rc" -ne 0 -a "$(changes)" -eq 0

# ----- stopped and continued -------------------------------------------------------------------
empty_repository
echo 2 > "$GH/fail-after-uploads"
publish
expect "a refusal of the host stops the run" test "$rc" -ne 0
expect "it says that --resume goes on" says "--resume"
expect "nothing is published" test "$(of "r['draft']")" = True
rm "$GH/fail-after-uploads"
publish --resume
expect "--resume goes on to the end" test "$rc" -eq 0 -a "$(of "r['draft']")" = False
expect "it uploads only what was not there, and the two files" test "$(uploads)" = "$(printf '%s' "$first" | cut -d' ' -f3) INDEX.tsv SOURCE.md "

# A draft with one asset incomplete, one of other bytes, and the two named files of an earlier run.
draft_of_a_run() {
  empty_repository
  echo 4 > "$GH/fail-after-uploads"
  publish
  rm "$GH/fail-after-uploads"
}
draft_of_a_run
set_state "[a for a in s['releases'][0]['assets'] if a['name']=='$TA'][0]['state']='starter'"
echo damaged >> "$GH/blob-$(asset_id "$TB")"
publish --resume
expect "--resume repairs a draft" test "$rc" -eq 0 -a "$(of "r['draft']")" = False
expect "it removes the incomplete asset and the wrong one, and remakes the index" test "$(grep -c -- '--method DELETE' "$GH/log")" -eq 3
expect "and uploads them again" test "$(uploads | wc -w)" -eq 4

draft_of_a_run
set_state "s['releases'][0]['assets'].append({'id': 99, 'name': 'something-else', 'state': 'uploaded'})"
publish --resume
expect "an asset nobody knows stops the run" test "$rc" -ne 0
expect "it is named" says "something-else"
expect "and nothing is removed or published" test "$(changes)" -eq 0

empty_repository
printf '%s' "$ONE" > "$GH/damage"
publish
expect "wrong bytes in the draft are not published" test "$rc" -ne 0 -a "$(of "r['draft']")" = True
expect "the run names them" says "wrong bytes in the draft: $ONE"
expect "no publication was asked for" test "$(grep -c -- '--method PATCH' "$GH/log")" -eq 0

empty_repository
printf '%s' "$TB" > "$GH/lose"
publish
expect "a draft that lacks a file after the uploads is not published" test "$rc" -ne 0 -a "$(grep -c -- '--method PATCH' "$GH/log")" -eq 0
expect "the run says so" says "does not hold exactly the files"

# ----- a fault of the host or the connection is tried again -------------------------------------
tries() { grep -c "^api --method POST https://uploads[^?]*?name=$1 " "$GH/log" || true; }
removals() { grep -c -- '^api --method DELETE' "$GH/log" || true; }
for status in 502 500 none; do
  empty_repository
  echo "$TB $status 1" > "$GH/fail-upload"
  publish
  expect "an upload answered with $status once is made again, and the publication ends" test "$rc" -eq 0 -a "$(of "r['draft']")" = False
  expect "  that file twice, the others once" test "$(tries "$TB")" -eq 2 -a "$(uploads | wc -w)" -eq 6
  expect "  after what the first try left is removed" test "$(removals)" -eq 1 -a "$(of "len(r['assets'])")" -eq 5
  expect "  and after a wait" grep -qx 'sleep 10' "$GH/log"
done
empty_repository
echo "$TB 502 2" > "$GH/fail-upload"
publish
expect "an upload that fails twice is made a third time" test "$rc" -eq 0 -a "$(tries "$TB")" -eq 3
expect "  the wait growing" test "$(grep -E '^sleep (10|20)$' "$GH/log" | tr '\n' ' ')" = "sleep 10 sleep 20 "

empty_repository
echo "$TB 502 9" > "$GH/fail-upload"
publish
expect "an upload that fails three times stops the run" test "$rc" -ne 0 -a "$(tries "$TB")" -eq 3
expect "  what was left removed before the second and the third try" test "$(removals)" -eq 2
expect "  nothing is published" test "$(of "r['draft']")" = True -a "$(grep -c -- '--method PATCH' "$GH/log")" -eq 0
expect "  the run says what the host said" says "Error updating policy (HTTP 502)"
expect "  and that --resume goes on" says "--resume"

# ----- a refusal is never asked again -----------------------------------------------------------
# last_request NAME: after the upload of NAME the run sends and asks nothing.
last_request() { [ "$(sed -n "/?name=$1 /,\$p" "$GH/log" | grep -c '^api ')" -eq 1 ]; }
for status in 422 403 429; do
  empty_repository
  echo "$TB $status 9" > "$GH/fail-upload"
  publish
  expect "an upload answered with $status stops the run" test "$rc" -ne 0 -a "$(of "r['draft']")" = True
  expect "  sent once, and nothing after it" last_request "$TB"
  expect "  nothing is removed" test "$(removals)" -eq 0
  expect "  the run says what the host said" says "(HTTP $status)"
  expect "  and that --resume goes on" says "--resume"
done
empty_repository
echo 2 > "$GH/fail-after-uploads"
publish
expect "it says how long to wait when the host says so" says "the host says to wait 60 seconds"

empty_repository
touch "$GH/refuse-publish"
publish
expect "a refused publication stops the run" test "$rc" -ne 0 -a "$(grep -c -- '--method PATCH' "$GH/log")" -eq 1
expect "  with what the host said" says "secondary rate limit"

empty_repository
touch "$GH/refuse-download"
publish
expect "a refused download is not asked again" test "$rc" -ne 0 -a "$(grep -c '^api -H' "$GH/log")" -eq 1
expect "  and nothing is published" test "$(grep -c -- '--method PATCH' "$GH/log")" -eq 0

# ----- the pace ----------------------------------------------------------------------------------
# With the pace as it is, sleep standing still: before each request that creates or removes
# something, the rest of 8 seconds since the last one, the run's start the first time.
empty_repository
run env PATH="$T/bin:$PATH" "$REPO/openwrt/store.sh" publish "$T/store" owner/store 9.9.9-1
requests=$(grep -c '^api --method' "$GH/log")
waits=$(awk '/^api --method/ { if (last ~ /^sleep (7\.[0-9]+|8\.000000)$/) n++ } { last = $0 } END { print n + 0 }' "$GH/log")
expect "each of the seven requests that create something waits its turn" test "$rc" -eq 0 -a "$requests" -eq 7 -a "$waits" -eq 7
# And kept in time, with a pace of a second: from one such request to the next, a second or more.
empty_repository
run env PATH="$T/bin:$PATH" ENKRNETT_PUBLISH_PACE=1 REAL_SLEEP=1 "$REPO/openwrt/store.sh" publish "$T/store" owner/store 9.9.9-1
expect "the requests are that far apart" python3 -c "
import sys
t = [float(x) for x in open('$GH/times').read().split()]
# The stand-in notes the time when it has started, which is not exactly when the request left.
sys.exit(0 if len(t) == 7 and min(b - a for a, b in zip(t, t[1:])) > 0.9 else 1)"

# ----- the request that publishes fails by a fault -----------------------------------------------
# $GH/fail-publish: "STATUS DONE": the answer is that status, or none; DONE says whether the host
# published all the same.
for status in 502 none; do
  empty_repository
  echo "$status yes" > "$GH/fail-publish"
  publish
  expect "publication answered with $status and done: the run ends well" test "$rc" -eq 0 -a "$(of "r['draft']")" = False
  expect "  it says that the release is published" says "and the release is published"
  expect "  and gives the address" says "https://github.com/owner/store/releases/download/9.9.9-1"
  expect "  the publication was asked for once" test "$(grep -c -- '--method PATCH' "$GH/log")" -eq 1
  empty_repository
  echo "$status no" > "$GH/fail-publish"
  publish
  expect "publication answered with $status and not done: the run fails" test "$rc" -ne 0 -a "$(of "r['draft']")" = True
  expect "  and says that --resume goes on" says "--resume"
done
empty_repository
echo "502 yes" > "$GH/fail-publish"
touch "$GH/unreadable-after-publish"
publish
expect "a release that cannot be read then is not called unpublished" test "$rc" -ne 0
expect "  the run says that it does not know" says "whether 9.9.9-1 is published is not known"
expect "  and nowhere that nothing is published" test "$(grep -ci 'nothing is published' <<< "$out")" -eq 0

# ----- what is refused before anything is created ----------------------------------------------
# A build archive among the files to send: a source file of the record with an SDK's bytes.
cp "$ROOT/openwrt/lock/source.json" "$T/source.aside"
python3 - "$ROOT/openwrt/lock/source.json" "$SDK" <<'EOF'
import json, sys
path, sha = sys.argv[1:]
record = json.load(open(path))
record["archives"].append({"file": "sdk.tar.zst", "sha256": sha, "fetched_for": [{"tree": "bbbb", "recipe": "feeds/base/libs/one"}]})
json.dump(record, open(path, "w"))
EOF
empty_repository
publish
expect "a build archive is not sent: the run stops before anything is created" test "$rc" -ne 0 -a ! -s "$GH/log"
expect "  and names it" says "is a build archive of the lock, which is not passed on"
cp "$T/source.aside" "$ROOT/openwrt/lock/source.json"

empty_repository
rm "$ROOT/openwrt/lock/notices/one.txt"
publish
expect "without a notice nothing is published" test "$rc" -ne 0 -a ! -s "$GH/log"
expect "and the package is named" says "the package one has a notice in notices.json and not its file"
echo "the notice of one" > "$ROOT/openwrt/lock/notices/one.txt"

# One release takes 998 files beside the index and the document. 999: the three, and 996 more
# source archives.
cp -r "$T/store" "$T/store.aside"
python3 - "$ROOT/openwrt/lock/source.json" "$T/store" <<'EOF'
import hashlib, json, sys
path, store = sys.argv[1:]
record = json.load(open(path))
for n in range(996):
    data = f"source {n}\n".encode()
    sha = hashlib.sha256(data).hexdigest()
    open(f"{store}/{sha}", "wb").write(data)
    record["archives"].append({"file": f"{n}.tar.xz", "sha256": sha, "fetched_for": [{"tree": "bbbb", "recipe": "feeds/base/libs/one"}]})
json.dump(record, open(path, "w"))
EOF
empty_repository
publish
expect "more than 998 files are refused before anything is created" test "$rc" -ne 0 -a ! -s "$GH/log"
expect "the run says which limit" says "999 public files and one release takes 998"
rm -rf "$T/store"; mv "$T/store.aside" "$T/store"
record

# 2 GiB of zeros, sparse: it takes no room.
truncate -s 2147483648 "$T/large"
LARGE=$(sha_of "$T/large")
mv "$T/large" "$T/store/$LARGE"
python3 - "$ROOT/openwrt/lock/source.json" "$LARGE" <<'EOF'
import json, sys
path, sha = sys.argv[1:]
record = json.load(open(path))
record["archives"].append({"file": "large.tar.xz", "sha256": sha, "fetched_for": [{"tree": "bbbb", "recipe": "feeds/base/libs/one"}]})
json.dump(record, open(path, "w"))
EOF
empty_repository
publish
expect "a file of 2 GiB is refused before anything is created" test "$rc" -ne 0 -a ! -s "$GH/log"
expect "the run says which limit and which file" says "a file of 2 GiB or more does not fit a release: large.tar.xz"
rm "$T/store/$LARGE"
record

echo
if [ "$failures" -eq 0 ]; then echo "publish: every check passed"; else echo "publish: $failures checks FAILED"; exit 1; fi
