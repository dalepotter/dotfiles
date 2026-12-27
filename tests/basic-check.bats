#!/usr/bin/env bats
# Checks that basic-check.sh catches each kind of mistake

load test_helper

setup() {
    make_home
}

check() {
    run /repo/tests/basic-check.sh "$@"
}

@test "passes .bashrc" {
    check
    [ "$status" -eq 0 ]
    [[ "$output" == *"✓ Checks passed"* ]]
}

@test "fails on a syntax error, without loading the file" {
    check /repo/tests/fixtures/syntax-error.bash
    [ "$status" -eq 1 ]
    [[ "$output" == *"✗ Syntax error"* ]]
    [[ "$output" != *"Checking it loads"* ]]
}

@test "fails on a ShellCheck error, without loading the file" {
    check /repo/tests/fixtures/shellcheck-error.bash
    [ "$status" -eq 1 ]
    [[ "$output" == *"✗ ShellCheck found errors"* ]]
    [[ "$output" != *"Checking it loads"* ]]
}

@test "fails if the file doesn't load" {
    check /repo/tests/fixtures/load-failure.bash
    [ "$status" -eq 1 ]
    [[ "$output" == *"✗ Didn't load"* ]]
}

@test "fails if the end of .bashrc doesn't load" {
    local copy="$BATS_TEST_TMPDIR/copy"
    mkdir "$copy"
    cp -r /repo/.bashrc /repo/tests "$copy"
    echo "return 1" >> "$copy/.bashrc"
    run "$copy/tests/basic-check.sh"
    [ "$status" -eq 1 ]
    [[ "$output" == *"✗ Didn't load"* ]]
}

@test "passes a file with a spelling mistake" {
    check /repo/tests/fixtures/spelling-mistake.bash
    [ "$status" -eq 0 ]
    [[ "$output" == *"✓ Checks passed"* ]]
}

@test "passes .gitconfig" {
    check /repo/.gitconfig
    [ "$status" -eq 0 ]
    [[ "$output" == *"✓ Checks passed"* ]]
}

@test "fails on a git config syntax error" {
    check /repo/tests/fixtures/syntax-error.gitconfig
    [ "$status" -eq 1 ]
    [[ "$output" == *"✗ Syntax error"* ]]
}

@test "passes .inputrc" {
    check /repo/.inputrc
    [ "$status" -eq 0 ]
    [[ "$output" == *"✓ Checks passed"* ]]
}

@test "fails on an inputrc syntax error" {
    check /repo/tests/fixtures/syntax-error.inputrc
    [ "$status" -eq 1 ]
    [[ "$output" == *"✗ Syntax error"* ]]
}

@test "passes a text file" {
    check /repo/.common-commands.txt
    [ "$status" -eq 0 ]
    [[ "$output" == *"✓ Checks passed"* ]]
}

@test "refuses a file outside the repository" {
    echo 'echo "Loaded"' > "$HOME/other.bash"
    check "$HOME/other.bash"
    [ "$status" -eq 1 ]
    [[ "$output" == *"isn't in /repo"* ]]
}
