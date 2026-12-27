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

@test "shows the git branch in the prompt" {
    [ -f /usr/lib/git-core/git-sh-prompt ] || skip "not installed"
    git init --quiet "$HOME/project"
    git -C "$HOME/project" symbolic-ref HEAD refs/heads/example
    in_terminal 'cd "$HOME/project"; echo "${PS1@P}"'
    [[ "${lines[-1]}" == *"(example)"* ]]
    in_terminal 'cd "$HOME"; echo "${PS1@P}"'
    [[ "${lines[-1]}" != *"("* ]]
}

@test "an alias called test doesn't change the prompt" {
    echo "alias test='echo ALIAS-RAN'" > "$HOME/.bashrc.local"
    in_terminal '. /repo/.bashrc; echo "found: $(declare -f | grep -c ALIAS-RAN)"'
    [ "${lines[-1]}" = "found: 0" ]
}

@test "mkcd makes a folder and goes into it, and .. goes back" {
    in_terminal $'\nmkcd "$HOME/a b/c"\npwd\n..\npwd'
    [ "${lines[-2]}" = "$HOME/a b/c" ]
    [ "${lines[-1]}" = "$HOME/a b" ]
}

@test "cp and mv ask before overwriting" {
    echo "new" > "$HOME/new"
    echo "old" > "$HOME/old"
    in_terminal $'\necho n | cp "$HOME/new" "$HOME/old"\necho n | mv "$HOME/new" "$HOME/old"'
    [ "$(cat "$HOME/old")" = "old" ]
    [ "$(cat "$HOME/new")" = "new" ]
}

@test "alert shows whether the last command worked" {
    in_terminal 'notify-send() { echo "$*"; }; false; alert; true; alert'
    [[ "${lines[-2]}" == *"--icon=error"* ]]
    [[ "${lines[-1]}" == *"--icon=terminal"* ]]
}

@test "shows a failed command's number in the prompt" {
    in_terminal '(exit 3); echo "${PS1@P}"; true; echo "${PS1@P}"'
    [[ "${lines[-2]}" == *"[3] "* ]]
    [[ "${lines[-1]}" != *"[3] "* ]]
    [[ "${lines[-1]}" != *"[0] "* ]]
}

@test "the up arrow searches history" {
    INPUTRC=/repo/.inputrc run bash --norc --noprofile -c "bind -q history-search-backward"
    [[ "$output" == *'"\e[A"'* ]]
}
