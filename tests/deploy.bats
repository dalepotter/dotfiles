#!/usr/bin/env bats
# Checks that deploy.sh copies files safely

load test_helper

# deploy.sh only runs from main, and /repo may be on another branch, so each test
# uses its own copy
setup() {
    make_home
    repo="$BATS_TEST_TMPDIR/repo"
    git init --quiet "$repo"
    cp -r /repo/.bashrc /repo/.gitconfig /repo/.inputrc /repo/.common-commands.txt /repo/deploy.sh /repo/tests "$repo"
    use_branch main
}

use_branch() {
    git -C "$repo" symbolic-ref HEAD "refs/heads/$1"
}

backups() {
    find "$HOME" -maxdepth 1 -name '*.backup-*'
}

@test "copies every file into an empty home folder" {
    run "$repo/deploy.sh" < <(yes)
    [ "$status" -eq 0 ]
    cmp /repo/.bashrc "$HOME/.bashrc"
    cmp /repo/.gitconfig "$HOME/.gitconfig"
    cmp /repo/.inputrc "$HOME/.inputrc"
    cmp /repo/.common-commands.txt "$HOME/.common-commands.txt"
    [ -z "$(backups)" ]
}

@test "changes nothing the second time" {
    "$repo/deploy.sh" < <(yes)
    run "$repo/deploy.sh" < <(yes)
    [ "$status" -eq 0 ]
    [[ "$output" == *"✓ Up to date"* ]]
    [ -z "$(backups)" ]
}

@test "backs up the file it replaces, and keeps it private" {
    echo "# Old" > "$HOME/.bashrc"
    chmod 600 "$HOME/.bashrc"
    run "$repo/deploy.sh" < <(yes)
    [ "$status" -eq 0 ]
    cmp /repo/.bashrc "$HOME/.bashrc"
    [ "$(backups | wc -l)" -eq 1 ]
    [ "$(cat "$(backups)")" = "# Old" ]
    [ "$(stat --format=%a "$(backups)")" = 600 ]
}

@test "leaves only the new files and a backup" {
    echo "# Old" > "$HOME/.bashrc"
    "$repo/deploy.sh" < <(yes)
    [ "$(find "$HOME" -mindepth 1 | wc -l)" -eq 5 ]
}

@test "changes nothing if the answer is no" {
    echo "# Old" > "$HOME/.bashrc"
    run "$repo/deploy.sh" <<< "n"
    [ "$status" -eq 0 ]
    [ "$(cat "$HOME/.bashrc")" = "# Old" ]
    [ -z "$(backups)" ]
}

@test "changes nothing if there's no answer" {
    echo "# Old" > "$HOME/.bashrc"
    run "$repo/deploy.sh" < /dev/null
    [ "$status" -eq 0 ]
    [ "$(cat "$HOME/.bashrc")" = "# Old" ]
    [ -z "$(backups)" ]
}

@test "--check shows the difference and changes nothing" {
    echo "# Old" > "$HOME/.bashrc"
    run "$repo/deploy.sh" --check < <(yes)
    [ "$status" -eq 0 ]
    [[ "$output" == *"-# Old"* ]]
    [[ "$output" != *"[y/N]"* ]]
    [ "$(cat "$HOME/.bashrc")" = "# Old" ]
    [ -z "$(backups)" ]
}

@test "replaces a link without changing the file it points to" {
    echo "# Linked" > "$HOME/linked-file"
    ln -s "$HOME/linked-file" "$HOME/.bashrc"
    run "$repo/deploy.sh" < <(yes)
    [ "$status" -eq 0 ]
    [ ! -L "$HOME/.bashrc" ]
    cmp /repo/.bashrc "$HOME/.bashrc"
    [ "$(cat "$HOME/linked-file")" = "# Linked" ]
}

@test "replaces only the files with a yes" {
    echo "# Old" > "$HOME/.bashrc"
    echo "# Old" > "$HOME/.gitconfig"
    run "$repo/deploy.sh" <<< $'n\ny'
    [ "$status" -eq 0 ]
    [ "$(cat "$HOME/.bashrc")" = "# Old" ]
    cmp /repo/.gitconfig "$HOME/.gitconfig"
}

@test "replaces nothing if there's a problem with a later file" {
    echo "# Old" > "$HOME/.bashrc"
    cp /repo/tests/fixtures/syntax-error.gitconfig "$repo/.gitconfig"
    run "$repo/deploy.sh" < <(yes)
    [ "$status" -eq 1 ]
    [[ "$output" == *"the checks failed for .gitconfig"* ]]
    [ "$(cat "$HOME/.bashrc")" = "# Old" ]
    [ -z "$(backups)" ]
}

@test "git reads private settings after deploying" {
    "$repo/deploy.sh" < <(yes)
    git config --file "$HOME/.gitconfig.local" user.name "Private Name"
    [ "$(git -C "$HOME" config user.name)" = "Private Name" ]
    [ "$(git -C "$HOME" config init.defaultBranch)" = main ]
}

@test "stops if there's a folder in the way" {
    mkdir "$HOME/.bashrc"
    run "$repo/deploy.sh" < <(yes)
    [ "$status" -eq 1 ]
    [[ "$output" == *"is a folder"* ]]
    [ -d "$HOME/.bashrc" ]
}

@test "stops if the checks fail" {
    cp /repo/tests/fixtures/load-failure.bash "$repo/.bashrc"
    echo "# Old" > "$HOME/.bashrc"
    run "$repo/deploy.sh" < <(yes)
    [ "$status" -eq 1 ]
    [[ "$output" == *"the checks failed"* ]]
    [ "$(cat "$HOME/.bashrc")" = "# Old" ]
    [ -z "$(backups)" ]
}

@test "refuses an unknown option" {
    run "$repo/deploy.sh" --unknown
    [ "$status" -eq 1 ]
    [[ "$output" == *"unknown option"* ]]
}

@test "stops on a branch other than main" {
    use_branch other
    echo "# Old" > "$HOME/.bashrc"
    run "$repo/deploy.sh" < <(yes)
    [ "$status" -eq 1 ]
    [[ "$output" == *"on other, not main"* ]]
    [ "$(cat "$HOME/.bashrc")" = "# Old" ]
    [ -z "$(backups)" ]
}

@test "--check works on a branch other than main" {
    use_branch other
    echo "# Old" > "$HOME/.bashrc"
    run "$repo/deploy.sh" --check
    [ "$status" -eq 0 ]
    [[ "$output" == *"-# Old"* ]]
    [ "$(cat "$HOME/.bashrc")" = "# Old" ]
}

@test "stops outside a git repository" {
    mkdir "$BATS_TEST_TMPDIR/download"
    cp -r /repo/.bashrc /repo/.gitconfig /repo/.inputrc /repo/.common-commands.txt /repo/deploy.sh /repo/tests "$BATS_TEST_TMPDIR/download"
    run "$BATS_TEST_TMPDIR/download/deploy.sh" < <(yes)
    [ "$status" -eq 1 ]
    [[ "$output" == *"on no branch, not main"* ]]
    [ ! -e "$HOME/.bashrc" ]
}
