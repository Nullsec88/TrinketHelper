#!/usr/bin/env bash
# Copies the newest Classic-DB onto our branch classic-db. Run from the repo folder. Changes nothing unless the new one checks out.
set -euo pipefail
FROM=${CLASSIC_DB:-https://github.com/cmangos/classic-db.git}
here=$PWD; work=$(mktemp -d); trap 'rm -rf "$work"' EXIT
new=$(git ls-remote "$FROM" HEAD | cut -f1)
[ -n "$new" ] || { echo "Theirs has no content. Our copy is untouched."; exit 1; }
old=''
if git fetch -q --depth 1 origin classic-db 2>/dev/null; then old=$(git show FETCH_HEAD:VERSION | head -1); fi
if [ "$new" = "$old" ] && [ -z "${AGAIN:-}" ]; then echo "Already up to date: $new"; exit 0; fi
git clone -q --depth 1 "$FROM" "$work/theirs"
new=$(git -C "$work/theirs" rev-parse HEAD); when=$(git -C "$work/theirs" log -1 --format=%cs)
rm -rf "$work/theirs/.git"
for f in LICENSE.md COPYRIGHT.md README.md; do [ -s "$work/theirs/$f" ] || { echo "Missing $f. Our copy is untouched."; exit 1; }; done
mkdir "$work/ours"; mv "$work/theirs" "$work/ours/classic-db"
python3 tools/enemies/extract.py "$work/ours/classic-db" "$work/ours/enemies.csv"
n=$(($(wc -l < "$work/ours/enemies.csv") - 1))
[ "$n" -ge 500 ] || { echo "Only $n enemies came out, so something is wrong with theirs. Our copy is untouched."; exit 1; }
printf '%s\n%s\n' "$new" "$when" > "$work/ours/VERSION"
cp tools/enemies/BRANCH.md "$work/ours/README.md"
cd "$work/ours"
git init -q -b classic-db; git config core.autocrlf false; git add -A -f
git -c user.name=Nullsec88 -c user.email=139564008+Nullsec88@users.noreply.github.com commit -q -m "Classic-DB as of $when (${new:0:7})"
cd "$here"
git fetch -q "$work/ours" classic-db:refs/mirror/new
if [ -n "$old" ]; then git fetch -q --depth 1 origin classic-db:refs/mirror/old; git push -q -f origin refs/mirror/old:refs/heads/classic-db-previous; fi
git push -q -f origin refs/mirror/new:refs/heads/classic-db
echo "Copied ${new:0:7} from $when: $n dungeon enemies."
