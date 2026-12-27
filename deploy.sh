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
deploy_files() {
    deploy_file ".bashrc" "$HOME/.bashrc"
}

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
        die "$backup already exists, so nothing was replaced"
    fi
    # Keeps the permissions, so that a private file has a private backup
    cp --preserve=mode,timestamps -- "$target" "$backup" || die "couldn't back up $target, so nothing was replaced"
    echo "Backed up to $backup"
}

deploy_file() {
    local source="$repo/$1" target="$2" answer="" new
    [ -f "$source" ] || die "$source not found"
    [ ! -d "$target" ] || die "$target is a folder"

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
    echo "✓ Updated $target. Open a new terminal to use it, and keep this one open until you've checked it"
}

check_only=no
case "${1:-}" in
    "") ;;
    --check) check_only=yes ;;
    *) die "unknown option: $1. Use --check, or nothing" ;;
esac

[ -d "${HOME:-}" ] || die "can't find your home folder"
repo="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd -P)"

if [ "$check_only" = no ]; then
    # Empty if this isn't a git repository, or no branch is checked out
    branch="$(git -C "$repo" branch --show-current 2> /dev/null || true)"
    if [ "$branch" != main ]; then
        die "on ${branch:-no branch}, not main, so nothing was replaced. --check works on any branch"
    fi

    echo "Running checks..."
    if ! output="$("$repo/tests/basic-check.sh" 2>&1)"; then
        printf '%s\n' "$output"
        die "the checks failed, so nothing was replaced"
    fi
    echo "✓ Checks passed"

    if [ -n "$(git -C "$repo" status --porcelain --untracked-files=no 2> /dev/null || true)" ]; then
        echo "⚠ This repository has uncommitted changes"
    fi
fi

deploy_files
