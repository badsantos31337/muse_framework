#!/usr/bin/env bash
# Tests of the commit gate, the way Claude Code runs it: takes the hook command
# from .claude/settings.json and feeds it the hook input on stdin. Runs in Git
# Bash on Windows as well.
#
#   bash tools/agents/tests/hooks_test.sh
set -u
mf=$(cd "$(dirname "$0")/../../.." && pwd)
tmp=$(mktemp -d)
trap 'rm -rf "${tmp:?}"' EXIT
fails=0

native() { if command -v cygpath >/dev/null 2>&1; then cygpath -w "$1"; else printf '%s' "$1"; fi; }
json_str() { printf '%s' "$1" | sed -e 's/\\/\\\\/g' -e 's/"/\\"/g'; }

# The command string of the only hook in settings.json, JSON-unescaped
hook=$(sed -n 's/^ *"command": "\(.*\)",$/\1/p' "$mf/.claude/settings.json" | sed -e 's/\\"/"/g' -e 's/\\\\/\\/g')
[ -n "$hook" ] || { echo "no hook command in settings.json"; exit 1; }

# run <cwd> <command>: prints stdout+stderr of the hook, returns its exit code;
# the output is also kept for check() to show
run() {
    printf '{"hook_event_name":"PreToolUse","tool_name":"Bash","cwd":"%s","tool_input":{"command":"%s"}}' \
        "$(json_str "$(native "$1")")" "$(json_str "$2")" \
        | CLAUDE_PROJECT_DIR=$(native "$mf") bash -c "$hook" > "$tmp/out" 2>&1
    local rc=$?
    cat "$tmp/out"
    return $rc
}
check() { if [ "$2" = "$3" ]; then echo "ok   $1"; else echo "FAIL $1: want [$3], got [$2]"; sed 's/^/     | /' "$tmp/out"; fails=$((fails + 1)); fi; }

BAD='int f( int a ){return a;}'
GOOD='int f(int a) { return a; }'

# A consumer: C++ in src/ is checked, the rest is not
new_repo() {
    rm -rf "${tmp:?}/app"; mkdir -p "$tmp/app/src/x" "$tmp/app/other"; cd "$tmp/app" || exit 1
    git init -q .; git config user.email t@example.com; git config user.name t; git config core.autocrlf false
    git commit -q --allow-empty -m init
}
first() { git show ":$1" | head -1 | tr -d '\r'; }

new_repo; echo "$BAD" > src/x/a.cpp; git add .
run "$PWD" "git commit -m x" > /dev/null; check "staged file is formatted and staged again" "$?/$(first src/x/a.cpp)" "0/$GOOD"

new_repo; echo "$BAD" > other/a.cpp; git add .
run "$PWD" "git commit -m x" > /dev/null; check "file outside src/ is left alone" "$(first other/a.cpp)" "$BAD"

new_repo; touch src/x/.untidy; echo "$BAD" > src/x/a.cpp; git add .
run "$PWD" "git commit -m x" > /dev/null; check ".untidy is respected" "$(first src/x/a.cpp)" "$BAD"

new_repo; echo "$BAD" > src/x/a.cpp; git add .; echo "// more" >> src/x/a.cpp
out=$(run "$PWD" "git commit -m x"); case $out in *'"deny"'*) r=deny ;; *) r=allow ;; esac
check "unformatted and partly staged: refused" "$r" "deny"

new_repo; echo "$BAD" > src/x/a.cpp
run "$PWD" "git commit -m x" > /dev/null; check "plain commit: untracked file is not touched" "$(cat src/x/a.cpp)" "$BAD"
run "$PWD" "git add -A && git commit -m x" > /dev/null; check "add && commit: new file is formatted" "$(head -1 src/x/a.cpp | tr -d '\r')" "$GOOD"

new_repo; echo "$BAD" > src/x/a.cpp; git add .
run "$tmp" "git -C app commit -m x" > /dev/null; check "git -C <dir> commit" "$(first src/x/a.cpp)" "$GOOD"

new_repo; echo "$BAD" > src/x/a.cpp; git add .
run "$PWD" "git log --grep=commit" > /dev/null; check "other git command: nothing happens" "$?/$(first src/x/a.cpp)" "0/$BAD"

new_repo; echo "$BAD" > "src/x/with space.cpp"; git add .
run "$PWD" "git commit -m x" > /dev/null; check "space in a file name" "$(first "src/x/with space.cpp")" "$GOOD"

[ "$fails" -eq 0 ] || { echo "$fails failed"; exit 1; }
