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

@test "cc shows only the blocks that match, from both files" {
    printf "%s\n" "# Undo" "git reset HEAD~1" "" "# List" "docker ps" > "$HOME/.common-commands.txt"
    printf "%s\n" "# Private" "Git push" > "$HOME/.common-commands.local"
    in_terminal $'\ncc git'
    [[ "$output" == *$'# Undo\ngit reset HEAD~1'* ]]
    [[ "$output" == *$'# Private\nGit push'* ]]
    [[ "$output" != *"docker"* ]]
}

@test "cc says so if nothing matches, or there's no file" {
    in_terminal $'\ncc git'
    [ "$status" -eq 1 ]
    [[ "$output" == *"Not found"* ]]
    echo "docker ps" > "$HOME/.common-commands.txt"
    in_terminal $'\ncc git'
    [ "$status" -eq 1 ]
    [[ "$output" == *"Nothing found for: git"* ]]
}

@test "cc uses colour only in a terminal" {
    printf "%s\n" "# Undo" "git reset HEAD~1" > "$HOME/.common-commands.txt"
    in_terminal $'\ncc git | cat'
    [[ "$output" != *$'\033[1;31mgit'* ]]
    run script --quiet --command "bash --norc -i -c '. /repo/.bashrc; show_blocks ~/.common-commands git'" /dev/null
    [[ "$output" == *$'\033[1;31mgit'* ]]
}

@test "root goes to the top of a git project, and fails outside one" {
    git init --quiet "$HOME/a project"
    mkdir -p "$HOME/a project/one/two"
    in_terminal 'cd "$HOME/a project/one/two"; root; pwd'
    [ "${lines[-1]}" = "$HOME/a project" ]
    in_terminal 'cd "$HOME"; root; echo "$? $PWD"'
    [ "${lines[-1]}" = "128 $HOME" ]
}

# Type commands into a terminal that has loaded .bashrc
type_commands() {
    run bash --norc --noprofile -i <<< ". /repo/.bashrc"$'\n'"$1"
}

@test "shows what an alias stands for, but not in its output" {
    type_commands $'e hello > "$HOME/output"'
    [[ "$output" == *$'→ echo\n'* ]]
    [ "$(cat "$HOME/output")" = "hello" ]
}

@test "doesn't show aliases that only add options" {
    type_commands "ls"
    [[ "$output" != *"→"* ]]
}

@test "never shows a private alias, even after a reload" {
    echo "alias private='echo PASSWORD > /dev/null'" > "$HOME/.bashrc.local"
    type_commands $'private\n. /repo/.bashrc\nprivate\ne finished'
    [[ "$output" == *"→ echo"* ]]
    [[ "$output" != *"PASSWORD"* ]]
}

@test "help shows only the aliases and functions that match" {
    cp /repo/.bashrc "$HOME/.bashrc"
    echo "alias private='git PASSWORD'" > "$HOME/.bashrc.local"
    in_terminal "help git"
    [ "$status" -eq 0 ]
    [[ "$output" == *"gst          git status"* ]]
    [[ "$output" == *"root         Go to the top folder"* ]]
    [[ "$output" != *"wrap"* ]]
    [[ "$output" != *"PASSWORD"* ]]
}

@test "help still shows Bash's own help, and says if nothing matches" {
    cp /repo/.bashrc "$HOME/.bashrc"
    in_terminal "help pushd"
    [ "$status" -eq 0 ]
    [[ "$output" == *"pushd: pushd"* ]]
    in_terminal "help zzz"
    [ "$status" -eq 1 ]
    [[ "$output" == *"Nothing found for: zzz"* ]]
}
