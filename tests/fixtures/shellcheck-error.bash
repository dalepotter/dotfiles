# shellcheck shell=bash
# Compares $@ as text, so ShellCheck should report an error (SC2199)
if [[ $@ == x ]]; then
    echo "x"
fi
