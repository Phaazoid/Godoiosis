#!/usr/bin/env bash
# Keeps CLAUDE.md small. It loads in full in every session, and it grew back after two hand cuts
# (38 KB -> 461 KB, then 81 KB -> 94 KB) because nothing measured it. .github/workflows/claude-md.yml
# runs this on every PR; run it by hand with: bash tools/claude-md/check.sh
#
# RAISING EITHER LIMIT IS THE DEV'S DECISION, never a way to get a PR through.
ROOT_LIMIT=30000   # characters in CLAUDE.md
RULE_LIMIT=15000   # characters in one .claude/rules/ file

set -uo pipefail
export LC_ALL=C.UTF-8   # wc -m counts characters, not bytes
cd "$(git rev-parse --show-toplevel)" || exit 1

problems=0
fail() { echo "FAIL: $*"; problems=$((problems + 1)); }

chars=$(wc -m < CLAUDE.md)
echo "CLAUDE.md: $chars of $ROOT_LIMIT characters"
if [ "$chars" -gt "$ROOT_LIMIT" ]; then
	fail "CLAUDE.md is $((chars - ROOT_LIMIT)) characters over. A rule about one area goes in .claude/rules/<area>.md, its story in docs/architecture/. If every session really needs the new rule, move something else out."
fi

# Two ways to load text at every start without it counting above.
[ -e .claude/CLAUDE.md ] && fail ".claude/CLAUDE.md loads in every session beside CLAUDE.md, uncounted. Keep the one file."
imports=$(awk '/^[[:space:]]*```/ { fence = !fence; next } !fence' CLAUDE.md | sed -E 's/`[^`]*`//g' |
	grep -oE '(^|[[:space:](])@[A-Za-z0-9_.~/-]+' || true)
[ -n "$imports" ] && fail "CLAUDE.md imports a file with @, which loads in every session, uncounted:$(echo "$imports" | tr '\n' ' '). Link to it instead."

# The patterns in a rule file's header. Prints nothing when the header is missing or in another shape.
patterns_of() {
	awk 'NR == 1 { if ($0 != "---") exit; next }
		$0 == "---" { exit }
		$0 == "paths:" { on = 1; next }
		on && /^  - ".*"$/ { sub(/^  - "/, ""); sub(/"$/, ""); print; next }
		{ exit }' "$1"
}

covered=""
while IFS= read -r file; do
	chars=$(wc -m < "$file")
	[ "$chars" -gt "$RULE_LIMIT" ] && fail "$file is $chars characters, over $RULE_LIMIT. Move detail to docs/architecture/, or split the area."
	patterns=$(patterns_of "$file")
	if [ -z "$patterns" ]; then
		fail "$file has no readable paths, so it loads in every session. Copy the header of another rule file."
		continue
	fi
	while IFS= read -r pattern; do
		covered+="$pattern"$'\n'
		# Without the leading **/ a file in an agent worktree never matches.
		[[ "$pattern" == '**/'* ]] || fail "$file: \"$pattern\" must start with **/"
		[ -n "$(git ls-files -- ":(glob)$pattern" | head -n 1)" ] ||
			fail "$file: \"$pattern\" matches no file, so it loads nothing. Was the folder renamed?"
	done <<< "$patterns"
done < <(find .claude/rules -name '*.md' | sort)

while IFS= read -r folder; do
	grep -qxF "**/$folder/**" <<< "$covered" || fail "no rule file covers $folder/. Add \"**/$folder/**\" to the area it belongs to."
done < <(git ls-files 'Classes/*/*' | cut -d/ -f1,2 | sort -u)

if [ "$problems" -gt 0 ]; then
	echo "$problems problem(s). How the files work: CLAUDE.md -> How this file works."
	exit 1
fi
echo "OK: $(find .claude/rules -name '*.md' | wc -l) rule files, every Classes/ folder covered."
