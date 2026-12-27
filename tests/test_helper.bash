# shellcheck shell=bash
# Loaded by each .bats file. Stops the tests from running outside the container,
# where they could change your real files.
if [ ! -d /run/dotfiles-container ]; then
    echo "These tests only run in the container: ./tests/in-container.sh bats tests/" >&2
    exit 1
fi

# Each test gets its own empty home folder. Bats cleans it up
make_home() {
    export HOME="$BATS_TEST_TMPDIR/home"
    mkdir "$HOME"
}
