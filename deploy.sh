#!/usr/bin/env bash
# Copy the files in this repository to where they're used.
#
#   ./deploy.sh           show what's different, and ask before replacing a file
#   ./deploy.sh --check   only show what's different
#
# Only replaces files from the main branch; --check works on any branch. Keeps a
# dated backup of each file it replaces, and never deletes anything.
set -euo pipefail

# Each file in this repository, and where it's used
files=(
    ".bashrc" "$HOME/.bashrc"
    ".gitconfig" "$HOME/.gitconfig"
    ".inputrc" "$HOME/.inputrc"
    ".common-commands.txt" "$HOME/.common-commands.txt"
)

die() {
    echo "deploy: $1" >&2
    exit 1
}

show_difference() {
    local source="$1" target="$2" current="$2" status=0
    if [ -L "$target" ]; then
        echo "$target is a link to $(readlink "$target"). An ordinary file would replace the link."
    fi
    if [ ! -e "$target" ]; then
        current=/dev/null
    fi
    echo "Changes to $target:"
    diff --unified --label "now" --label "after" "$current" "$source" || status=$?
    # 1 means that they differ. Anything higher is an error
    [ "$status" -le 1 ] || die "couldn't compare $target"
}

back_up() {
    local target="$1" backup
    backup="$target.backup-$(date +%Y%m%d-%H%M%S)"
    if [ -e "$backup" ] || [ -L "$backup" ]; then
        die "$backup already exists, so $target wasn't replaced"
    fi
    # Keeps the permissions, so that a private file has a private backup
    cp --preserve=mode,timestamps -- "$target" "$backup" || die "couldn't back up $target, so it wasn't replaced"
    echo "Backed up to $backup"
}

deploy_file() {
    local source="$repo/$1" target="$2" answer="" new

    if [ -f "$target" ] && [ ! -L "$target" ] && cmp --silent -- "$source" "$target"; then
        echo "✓ Up to date: $target"
        return
    fi

    show_difference "$source" "$target"
    if [ "$check_only" = yes ]; then
        return
    fi

    printf 'Replace %s? [y/N] ' "$target"
    read -r answer || true
    if [ "$answer" != y ] && [ "$answer" != Y ]; then
        echo "Skipped $target"
        return
    fi

    if [ -e "$target" ]; then
        back_up "$target"
    fi
    # Prepare the new file alongside, then swap it in, so that the file in use is
    # never half-written
    new="$(mktemp -- "$target.new-XXXXXX")"
    cp -- "$source" "$new" || die "couldn't write $new, so $target wasn't replaced"
    chmod 644 -- "$new"
    mv --no-target-directory -- "$new" "$target"
    echo "✓ Updated $target"
    updated=yes
}

check_only=no
updated=no
case "${1:-}" in
    "") ;;
    --check) check_only=yes ;;
    *) die "unknown option: $1. Use --check, or nothing" ;;
esac

[ -d "${HOME:-}" ] || die "can't find your home folder"
repo="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd -P)"

# Look for problems with every file before replacing any of them
for ((i = 0; i < ${#files[@]}; i += 2)); do
    [ -f "$repo/${files[i]}" ] || die "$repo/${files[i]} not found"
    [ ! -d "${files[i + 1]}" ] || die "${files[i + 1]} is a folder, so nothing was replaced"
done

if [ "$check_only" = no ]; then
    # Empty if this isn't a git repository, or no branch is checked out
    branch="$(git -C "$repo" branch --show-current 2> /dev/null || true)"
    if [ "$branch" != main ]; then
        die "on ${branch:-no branch}, not main, so nothing was replaced. --check works on any branch"
    fi

    echo "Running checks..."
    for ((i = 0; i < ${#files[@]}; i += 2)); do
        if ! output="$("$repo/tests/basic-check.sh" "$repo/${files[i]}" 2>&1)"; then
            printf '%s\n' "$output"
            die "the checks failed for ${files[i]}, so nothing was replaced"
        fi
    done
    echo "✓ Checks passed"

    if [ -n "$(git -C "$repo" status --porcelain --untracked-files=no 2> /dev/null || true)" ]; then
        echo "⚠ This repository has uncommitted changes"
    fi
fi

for ((i = 0; i < ${#files[@]}; i += 2)); do
    deploy_file "${files[i]}" "${files[i + 1]}"
done

if [ "$updated" = yes ]; then
    echo "Open a new terminal to check the changes, and keep this one open until you have"
fi
