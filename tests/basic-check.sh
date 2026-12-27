#!/usr/bin/env bash
# Check .bashrc, or another Bash, git config, inputrc or text file in this
# repository.
#
#   tests/basic-check.sh          check .bashrc
#   tests/basic-check.sh FILE     check FILE
#
# Fails if the file has a syntax error, a ShellCheck error or a delete command
# whose path could be empty, or if it doesn't load. Other ShellCheck warnings and
# spelling mistakes are only shown. Stops at the first failure, so a file with a
# known problem is never loaded.
#
# A file whose name ends in gitconfig or inputrc only has its syntax checked. A
# .txt file only has its spelling checked.
set -euo pipefail

fail() {
    echo "✗ $1" >&2
    exit 1
}

repo="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd -P)"
file="$(realpath -- "${1:-$repo/.bashrc}")"
[ -f "$file" ] || fail "File not found: $file"
case "$file" in
    "$repo"/*) file="./${file#"$repo"/}" ;;
    *) fail "$file isn't in $repo, which is all the test container can see" ;;
esac
cd "$repo"

if [[ "$file" == *gitconfig ]]; then
    echo "Checking git config syntax..."
    git config --file "$file" --list > /dev/null || fail "Syntax error"
    echo "✓ Checks passed"
    exit 0
fi

if [[ "$file" == *inputrc ]]; then
    echo "Checking inputrc syntax..."
    # Bash names the file in a message for each mistake, but doesn't fail. It says
    # nothing about a key set to something that doesn't exist
    # shellcheck disable=SC2016
    output="$(bash --norc --noprofile -c 'bind -f "$1"' check "$file" 2>&1 || true)"
    if grep --fixed-strings -- "$file" <<< "$output"; then
        fail "Syntax error"
    fi
    echo "✓ Checks passed"
    exit 0
fi

check_spelling() {
    if ! command -v codespell > /dev/null; then
        echo "⚠ codespell isn't installed, so skipped"
    elif codespell "$file"; then
        echo "✓ No mistakes found"
    else
        echo "⚠ Possible mistakes (shown above)"
    fi
}

if [[ "$file" == *.txt ]]; then
    echo "Checking spelling..."
    check_spelling
    echo "✓ Checks passed"
    exit 0
fi

echo "1. Checking syntax..."
bash -n "$file" || fail "Syntax error"
echo "✓ Syntax valid"

echo ""
echo "2. Running ShellCheck..."
command -v shellcheck > /dev/null || fail "ShellCheck isn't installed. Try: sudo apt-get install shellcheck"
shellcheck "$file" || true  # Show everything, then decide what counts as a failure
shellcheck --severity=error "$file" > /dev/null || fail "ShellCheck found errors"
# Only a warning to ShellCheck, but it can delete far more than intended
shellcheck --include=SC2115 "$file" > /dev/null || fail "A delete command's path could be empty (SC2115)"
echo "✓ No errors (any warnings are shown above)"

echo ""
echo "3. Checking it loads..."
# As a terminal would (-i), as .bashrc stops early otherwise
# shellcheck disable=SC2016
load=(bash --norc --noprofile -i -c '. "$1"' load "$file")
# Loading a file runs it, so only do that in the container. This folder exists
# only there, and a container can't start another one
if [ ! -d /run/dotfiles-container ]; then
    load=(./tests/in-container.sh "${load[@]}")
fi
if ! output="$("${load[@]}" 2>&1)"; then
    printf '%s\n' "$output"
    fail "Didn't load"
fi
echo "✓ Loads"

echo ""
echo "4. Checking spelling..."
check_spelling

echo ""
echo "✓ Checks passed"
