#!/usr/bin/env bash
# Proves check.sh fails for each thing it claims to catch. Every case breaks a scratch copy of the
# files, with a scratch git index, so the checkout is never touched. The cases run side by side.
set -uo pipefail
cd "$(git rev-parse --show-toplevel)" || exit 1
repo=$PWD
scratch=$(mktemp -d)
trap 'rm -rf "$scratch"' EXIT
export GIT_DIR; GIT_DIR=$(git rev-parse --absolute-git-dir)
cases=0

# expect <words the output must hold, or OK> <name> <command that breaks the copy>
expect() {
	cases=$((cases + 1))
	run_case "$scratch/$(printf %02d "$cases")" "$@" &
}

run_case() {
	local dir=$1 want=$2 name=$3 break_it=$4 out code
	mkdir -p "$dir/tree/.claude"
	cp "$repo/CLAUDE.md" "$dir/tree/"
	cp -r "$repo/.claude/rules" "$dir/tree/.claude/"
	GIT_INDEX_FILE="$dir/index" git read-tree HEAD
	out=$(cd "$dir/tree" && export GIT_WORK_TREE="$dir/tree" GIT_INDEX_FILE="$dir/index" &&
		eval "$break_it" && bash "$repo/tools/claude-md/check.sh" 2>&1)
	code=$?
	if if [ "$want" = OK ]; then [ "$code" -eq 0 ]; else [ "$code" -ne 0 ] && grep -qF -- "$want" <<< "$out"; fi; then
		echo "pass: $name" > "$dir/result"
	else
		{ echo "BAD:  $name"; echo "$out" | sed 's/^/      /'; } > "$dir/result"
	fi
}

expect OK "the real files" true
expect "characters over" "CLAUDE.md over its limit" 'head -c 40000 /dev/zero | tr "\0" x >> CLAUDE.md'
expect OK "an accented character counts once, not per byte" 'c=$(LC_ALL=C.UTF-8 wc -m < CLAUDE.md); n=$((29990 - c)); for ((i = 0; i < n; i++)); do printf "\xc3\xa9"; done >> CLAUDE.md'
expect "over 15000" "a rule file over its limit" 'head -c 16000 /dev/zero | tr "\0" x >> .claude/rules/ai.md'
expect "no readable paths" "a rule file with no header" 'echo "# Always loaded" > .claude/rules/extra.md'
expect "no readable paths" "a rule file with an empty paths list" 'printf -- "---\npaths:\n---\n# x\n" > .claude/rules/extra.md'
expect "must start with" "a pattern that misses worktrees" 'sed -i "s#\"\*\*/Classes/ai/#\"Classes/ai/#" .claude/rules/ai.md'
expect "imports a file" "an @import" 'echo "See @docs/workflow.md" >> CLAUDE.md'
expect OK "an @ inside a code span" 'echo "Run \`gh issue edit 1 --add-assignee @me\`" >> CLAUDE.md'
expect ".claude/CLAUDE.md" "a second always-loaded file" 'echo x > .claude/CLAUDE.md'
expect "matches no file" "a folder that was renamed away" 'git rm -rq --cached Classes/jobs'
expect "no rule file covers Classes/economy" "a new folder nobody covers" 'git update-index --add --cacheinfo "100644,$(git rev-parse HEAD:CLAUDE.md),Classes/economy/Shop.gd"'
wait
cat "$scratch"/*/result
# A case that died before writing a result counts as a failure, not as silence.
[ "$(cat "$scratch"/*/result | grep -c '^pass: ')" -eq "$cases" ] || { echo "not every one of the $cases cases passed"; exit 1; }
