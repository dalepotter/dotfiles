#!/usr/bin/env bash
# Run a command in a throwaway container that can't see your home folder.
#
# Loading .bashrc runs every line in it, so without this, a mistake in a test could
# delete or change your real files.
#
#   tests/in-container.sh                   check the isolation, then stop
#   tests/in-container.sh COMMAND [ARG...]  check the isolation, then run COMMAND
#
# Inside, the home folder is empty and temporary, the system and this repository
# (at /repo) are read-only, and there's no network. If the container can't start,
# or isn't isolated, this stops. It never runs the command outside the container.
set -euo pipefail

die() {
    echo "in-container: $1" >&2
    exit 1
}

bwrap="$(command -v bwrap)" || die "Bubblewrap isn't installed. Try: sudo apt-get install bubblewrap"
repo="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd -P)"

# From the system's list of users, as $HOME may have been changed
real_home="$(getent passwd "$(id -u)" | cut -d: -f6)"
[ -d "$real_home" ] || die "can't find your home folder, so can't check that it's hidden"

if [ "$#" -eq 0 ]; then
    set -- echo "Isolated: home folder hidden, system and repository read-only, no network"
fi

# /bin, /lib and similar are links into /usr on current Ubuntu versions
system_folders=()
for folder in /bin /sbin /lib /lib32 /lib64 /libx32; do
    if [ -L "$folder" ]; then
        system_folders+=(--symlink "$(readlink "$folder")" "$folder")
    elif [ -d "$folder" ]; then
        system_folders+=(--ro-bind "$folder" "$folder")
    fi
done

# Bats may be installed in your home folder, so share only its own files
bats_files=()
if bats="$(command -v bats)"; then
    bats_root="$(dirname -- "$(dirname -- "$(readlink -f -- "$bats")")")"
    case "$bats_root" in
        /usr | /usr/*) ;;  # Already visible
        *)
            for part in bin/bats lib/bats-core libexec/bats-core; do
                bats_files+=(--ro-bind "$bats_root/$part" "/opt/bats/$part")
            done
            ;;
    esac
fi

# Runs inside the container, before the command
# shellcheck disable=SC2016
check_then_run='
stop() {
    echo "in-container: not isolated, so nothing was run: $1" >&2
    exit 1
}
[ -n "$REAL_HOME" ] || stop "home folder not given"
[ ! -e "$REAL_HOME" ] || stop "$REAL_HOME is visible"
[ ! -w /repo ] || stop "the repository is writable"
[ ! -w /usr ] || stop "the system is writable"
[ "$(wc -l < /proc/net/route)" -le 1 ] || stop "the network is available"
unset REAL_HOME
exec "$@"
'

# env -i keeps out variables from your shell, which may hold private values
exec env -i PATH=/usr/bin:/bin "$bwrap" \
    --unshare-all --die-with-parent --new-session \
    --ro-bind /usr /usr "${system_folders[@]}" \
    --ro-bind /etc/passwd /etc/passwd \
    --ro-bind-try /etc/alternatives /etc/alternatives \
    --proc /proc --dev /dev --tmpfs /tmp \
    --dir /run/dotfiles-container \
    --dir /home/tester --setenv HOME /home/tester \
    --setenv PATH /opt/bats/bin:/usr/local/bin:/usr/bin:/bin \
    --setenv TERM "${TERM:-dumb}" --setenv LANG C.UTF-8 \
    --setenv REAL_HOME "$real_home" \
    "${bats_files[@]}" --ro-bind "$repo" /repo --chdir /repo \
    /usr/bin/bash -c "$check_then_run" in-container "$@"
