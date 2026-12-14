#!/usr/bin/env bash
# Puts the working tree into the game as a test build - only when it is clean: no merge in progress,
# no conflict markers, every Lua file compiles, the tests pass.
# Copies what a release holds: the .toc, its Lua files, Bindings.xml, media/ and LICENSE.
# The game's AddOns folder: WOW_ADDONS=/path/to/_forever_/Interface/AddOns tools/deploy.sh
# (by default the one in the Battle.net Wine prefix under ~/Games/battlenet).
set -euo pipefail
REPO="$(cd "$(dirname "$0")/.." && pwd)"
ADDONS="${WOW_ADDONS:-$HOME/Games/battlenet/drive_c/Program Files (x86)/World of Warcraft/_forever_/Interface/AddOns}"
DEST="$ADDONS/ForeverChatBar"
cd "$REPO"

if [ -f .git/MERGE_HEAD ] || [ -n "$(git diff --name-only --diff-filter=U)" ]; then
    echo "refused: a merge is not finished" >&2; exit 1
fi
if grep -rlE '^(<<<<<<<|>>>>>>>) ' --include='*.lua' --include='*.toc' --include='*.xml' . >/dev/null 2>&1; then
    echo "refused: conflict markers in:" >&2
    grep -rlE '^(<<<<<<<|>>>>>>>) ' --include='*.lua' --include='*.toc' --include='*.xml' . >&2; exit 1
fi
# the game runs Lua 5.1: check with its compiler when installed (a newer luac accepts other syntax)
LUAC=$(command -v luac5.1 || command -v luac)
bad=0
while IFS= read -r f; do "$LUAC" -p "$f" || bad=1; done < <(find . -name '*.lua' -not -path './.git/*')
[ "$bad" = 0 ] || { echo "refused: Lua syntax errors" >&2; exit 1; }
lua5.1 tests/run.lua >/dev/null || { echo "refused: tests fail (lua5.1 tests/run.lua)" >&2; exit 1; }

files=(ForeverChatBar.toc Bindings.xml LICENSE)
while IFS= read -r line; do
    line="${line%$'\r'}"
    [[ -z "$line" || "$line" == "##"* ]] && continue
    files+=("$line")
done < ForeverChatBar.toc

mkdir -p "$DEST"
rsync -a --delete --delete-excluded \
    $(printf -- "--include=%s " "${files[@]}") --include='media/' --include='media/*.tga' --exclude='*' \
    ./ "$DEST/"
echo "deployed $(git rev-parse --abbrev-ref HEAD 2>/dev/null) ($(git log --oneline -1 2>/dev/null || echo 'no commit yet'))"
ls -R "$DEST"
