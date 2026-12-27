#!/usr/bin/env bats
# Checks how .bashrc loads
#
# Commands are in single quotes, so that the shell being tested expands them
# shellcheck disable=SC2016

load test_helper

setup() {
    make_home
}

# Load .bashrc as a new terminal would, then run a command
in_terminal() {
    run bash --norc --noprofile -i -c ". /repo/.bashrc; $1"
}

@test "loads in a terminal" {
    in_terminal "true"
    [ "$status" -eq 0 ]
    [[ "$output" == *".bashrc loaded"* ]]
}

@test "prints nothing outside a terminal, but sets PATH" {
    run bash --norc --noprofile -c '. /repo/.bashrc; echo "$PATH"'
    [ "$status" -eq 0 ]
    [[ "$output" == "$HOME/.local/bin:"* ]]
    [[ "$output" != *"loaded"* ]]
}

@test "adds to PATH only once" {
    in_terminal '. /repo/.bashrc; echo "$PATH" | tr ":" "\n" | grep -c "/.local/bin$"'
    [ "${lines[-1]}" = 1 ]
}

@test "loads tab completion" {
    [ -f /usr/share/bash-completion/bash_completion ] || skip "not installed"
    in_terminal 'echo "version ${BASH_COMPLETION_VERSINFO[0]}"'
    [[ "${lines[-1]}" == "version "[0-9]* ]]
}
