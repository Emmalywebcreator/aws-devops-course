#!/usr/bin/env bash
# Module 0.3 debugging lab — checks your work. Usage: bash check.sh [folder]   (default ~/p0-git-debug)
# It looks for: the fresh clone of the remote, the commit that introduced the secret, and the four remedy
# steps in your answer.md, in the right order.
# Note: this is a keyword check only. It cannot tell "revoke the key" from "do not revoke the key";
# compare your answer with the model answer in solutions/debugging-lab.md as well.
set -uo pipefail

TARGET="${1:-$HOME/p0-git-debug}"
ANSWER="$TARGET/answer.md"
pass=0; fail=0
ok()  { echo "PASS  $*"; pass=$((pass+1)); }
bad() { echo "FAIL  $*"; fail=$((fail+1)); }

[ -d "$TARGET/work/.git" ] || { echo "No practice repo at $TARGET/work — run break.sh first."; exit 2; }
[ -f "$ANSWER" ] || { echo "Write your answer to $ANSWER first."; exit 2; }

CULPRIT="$(git -C "$TARGET/work" log --all --diff-filter=A --format=%h -- .env | tail -1)"

# task 2: a fresh clone of the remote exists and can still read the secret
if [ -n "$CULPRIT" ] && git -C "$TARGET/fresh" show "$CULPRIT:.env" >/dev/null 2>&1; then
  ok "fresh clone at $TARGET/fresh can read .env from history"
else
  bad "no fresh clone at $TARGET/fresh that can read .env (git clone $TARGET/remote.git $TARGET/fresh)"
fi

if grep -qi "$CULPRIT" "$ANSWER"; then ok "names the commit that introduced .env ($CULPRIT)"; else bad "does not name the commit that introduced .env (find it with: git log --all --diff-filter=A -- .env)"; fi

grep -Eqi 'revoke|rotate|deactivate|invalidate' "$ANSWER" && ok "says to revoke/rotate the key" || bad "does not say to revoke/rotate the key"
grep -qi 'filter-repo' "$ANSWER" && ok "names the history-rewrite tool (git filter-repo)" || bad "does not name git filter-repo"
grep -Eqi 'force[- ]push|push --force|push -f' "$ANSWER" && ok "mentions force-pushing the rewritten history" || bad "does not mention force-pushing"
grep -Eqi 're-?clone|fresh clone|everyone|collaborator' "$ANSWER" && ok "says collaborators must re-clone" || bad "does not say collaborators must re-clone"
grep -Eqi 'gitignore|secret scanning|pre-commit|push protection' "$ANSWER" && ok "says how to prevent a repeat" || bad "does not say how to prevent a repeat"

# order: the first revoke/rotate word must come before the first filter-repo, anywhere in the file
# (character position in the whole answer, so a one-line answer is judged correctly too)
TEXT="$(tr '\n' ' ' < "$ANSWER" | tr '[:upper:]' '[:lower:]')"
pos() { local before="${TEXT%%"$1"*}"; [ "$before" = "$TEXT" ] && echo -1 || echo "${#before}"; }
r=-1
for w in revoke rotate deactivate invalidate; do
  p="$(pos "$w")"; if [ "$p" -ge 0 ] && { [ "$r" -lt 0 ] || [ "$p" -lt "$r" ]; }; then r="$p"; fi
done
f="$(pos filter-repo)"
if [ "$r" -ge 0 ] && [ "$f" -ge 0 ] && [ "$r" -lt "$f" ]; then ok "revoke/rotate comes BEFORE rewriting history"; else bad "revoke/rotate must come before rewriting history"; fi

echo; echo "$pass passed, $fail failed"
[ "$fail" -eq 0 ]
