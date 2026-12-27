# shellcheck shell=bash

# Programs installed for this user only, such as Poetry. Before the check below,
# so that commands run over SSH can find them
case ":$PATH:" in
    *":$HOME/.local/bin:"*) ;;
    *) export PATH="$HOME/.local/bin:$PATH" ;;
esac

# Stop here unless this is a terminal. Desktop logins and commands run over SSH
# load this file too, and any output can break scp and sftp
case $- in
    *i*) ;;
    *) return ;;
esac

# History: ignore repeats and commands that start with a space, keep more, and add
# to the file rather than replacing what other terminals saved
HISTCONTROL=ignoreboth
HISTSIZE=10000
HISTFILESIZE=20000
shopt -s histappend

# Tab completion, such as for git branches
if [ -f /usr/share/bash-completion/bash_completion ]; then
    # shellcheck source=/dev/null
    . /usr/share/bash-completion/bash_completion
fi

# Set aliases, after removing any from an earlier load. Otherwise, after `reload`,
# show_alias could show a private alias from ~/.bashrc.local
unalias -a
alias reload='source ~/.bashrc'
alias e=echo
alias g=grep
alias grep='grep --color=auto'
alias ls='ls --color=auto'
alias ll='ls -alF'
alias la='ls -A'
alias ..='cd ..'
alias ...='cd ../..'
alias -- -='cd -'
alias cp='cp -i'  # Ask before overwriting a file
alias mv='mv -i'
alias trash='gio trash'  # Unlike rm, this can be undone
alias ports='ss -tulpn'  # Programs listening on each port
alias biggest='du -h --max-depth=1 | sort -rh | head -n 15'  # Largest folders here
alias path='tr ":" "\n" <<< "$PATH"'  # One folder on each line
alias open=xdg-open
alias pbcopy='xclip -selection clipboard'
alias pbpaste='xclip -selection clipboard -o'
alias strip='python3 -c "import sys; print(sys.stdin.read().strip())"'
alias lower='python3 -c "import sys; print(sys.stdin.read().strip().lower())"'
alias upper='python3 -c "import sys; print(sys.stdin.read().strip().upper())"'
alias title='python3 -c "import sys; print(sys.stdin.read().strip().title())"'
alias cap='python3 -c "import sys; print(sys.stdin.read().strip().capitalize())"'
alias hyphen='python3 -c "import sys; print(sys.stdin.read().strip().replace(\" \", \"-\"))"'
alias slug='hyphen | lower'
alias cc='show_blocks ~/.common-commands'  # Such as: cc, or cc docker

# Git
alias gst='git status'
alias gd='git diff'
alias gds='git diff --staged'
alias gl='git log --graph --oneline --decorate'
alias gp='git pull'
alias gb='git rev-parse --abbrev-ref HEAD | pbcopy'
alias gsh='git rev-parse --short HEAD | pbcopy'

# Go to the top folder of the current git project
root() {
    local folder
    folder="$(git rev-parse --show-toplevel)" && cd -- "$folder" || return
}

# Python setup
export PIP_REQUIRE_VIRTUALENV=true  # https://twitter.com/sadhlife/status/1503069514656755726
alias vc='python3 -m venv venv'
alias va='source venv/bin/activate'
alias vd='deactivate'
alias aw="echo 'aw = (lambda coro: __import__(\"asyncio\").get_event_loop().run_until_complete(coro)); __import__(\"nest_asyncio\").apply()' | pbcopy"

# Prompt: [error number] user@host:folder (git branch)$
# The number shows only if the last command failed
# shellcheck disable=SC2016
failed='\[\033[1;31m\]$(code=$?; [ "$code" -eq 0 ] || printf "[%s] " "$code")'
branch=""
if [ -f /usr/lib/git-core/git-sh-prompt ]; then
    # This file uses `test`. Without this, an alias with that name would run every
    # time the prompt is shown
    shopt -u expand_aliases
    # shellcheck source=/dev/null
    . /usr/lib/git-core/git-sh-prompt
    shopt -s expand_aliases
    # shellcheck disable=SC2016
    branch='\[\033[1;33m\]$(__git_ps1 " (%s)")'
fi
PS1="$failed"'\[\033[1;36m\]\u\[\033[1;31m\]@\[\033[1;32m\]\h:\[\033[1;35m\]\w'"$branch"'\[\033[1;31m\]\$\[\033[0m\] '
unset branch failed

# nvm (node version manager) setup - added when nvm was installed
# Below last known working version
export NVM_DIR="$HOME/.nvm"
# shellcheck source=/dev/null
[ -s "$NVM_DIR/nvm.sh" ] && \. "$NVM_DIR/nvm.sh"  # This loads nvm
# shellcheck source=/dev/null
[ -s "$NVM_DIR/bash_completion" ] && \. "$NVM_DIR/bash_completion"  # This loads nvm bash_completion

# Make a folder and go into it
mkcd() {
    mkdir -p -- "$1" && cd -- "$1" || return
}

# Show a notification when a command finishes, such as: sleep 60; alert
alert() {
    local status=$? icon=terminal text
    [ "$status" -eq 0 ] || icon=error
    text="$(history 1 | sed -e 's/^ *[0-9]* *//' -e 's/ *[;&|]* *alert *$//')"
    notify-send --urgency=low --icon="$icon" "${text:-Finished}"
}

# List these aliases and functions, or only those that mention some words, such as:
# help git. Also shows Bash's own help, such as: help read
help() {
    local found=no
    if awk '
        /^alias / {
            sub(/^alias (-- )?/, "")
            name = $0
            sub(/=.*/, "", name)
            value = substr($0, length(name) + 2)
            note = ""
            if (match(value, /  # /)) {
                note = substr(value, RSTART)
                value = substr(value, 1, RSTART - 1)
            }
            gsub(/^["\047]|["\047]$/, "", value)
            printf "%-12s %s%s\n", name, value, note
        }
        /^[a-z_]+\(\) \{/ {
            sub(/\(\).*/, "")
            printf "%-12s%s\n", $0, comment
        }
        # Remember the comment just above a function
        { comment = /^# / ? comment substr($0, 2) : "" }
    ' ~/.bashrc | grep --color=auto --ignore-case --fixed-strings -- "$*"; then
        found=yes
    fi
    if [ "$#" -eq 0 ]; then
        printf '\nFor the commands built into Bash, try: help read\n'
    elif builtin help -- "$*" > /dev/null 2>&1; then
        if [ "$found" = yes ]; then echo; fi
        builtin help -- "$*"
    elif [ "$found" = no ]; then
        echo "Nothing found for: $*" >&2
        return 1
    fi
}

# Show blocks of text, separated by blank lines, from NAME.txt and NAME.local. Given
# some words, show only the blocks that contain them
show_blocks() {
    local name="$1" file colour=0
    local -a files=()
    shift
    if [ -t 1 ]; then colour=1; fi
    for file in "$name.txt" "$name.local"; do
        if [ -f "$file" ]; then files+=("$file"); fi
    done
    if [ "${#files[@]}" -eq 0 ]; then
        echo "Not found: $name.txt" >&2
        return 1
    fi
    words="$*" colour="$colour" awk '
        BEGIN {
            RS = ""
            FS = "\n"
            words = tolower(ENVIRON["words"])
            if (ENVIRON["colour"]) {
                heading = "\033[1;36m"
                match_colour = "\033[1;31m"
                reset = "\033[0m"
            }
        }
        words == "" || index(tolower($0), words) {
            found = 1
            for (i = 1; i <= NF; i++) show($i, $i ~ /^#/ ? heading : "")
            print ""
        }
        END { exit !found }

        # Print a line in its own colour, with each match picked out
        function show(line, line_colour,    start) {
            printf "%s", line_colour
            while (words != "" && (start = index(tolower(line), words))) {
                printf "%s%s", substr(line, 1, start - 1), match_colour
                printf "%s%s%s", substr(line, start, length(words)), reset, line_colour
                line = substr(line, start + length(words))
            }
            print line reset
        }
    ' "${files[@]}" || {
        echo "Nothing found for: $*" >&2
        return 1
    }
}

# Count characters
count() {
    local text="$*"
    echo "${#text}"
}

# Join lines and wrap them (default 72 characters)
wrap() {
    tr '\n' ' ' | fmt -w "${1:-72}"
}

# Wait until a time, such as: 8:24, 23:00 or tomorrow 1:00
# Credit: https://superuser.com/a/483464
sleep_until() {
    local target seconds
    target="$(date -d "$*" +%s)" || return 1
    seconds=$(( target - $(date +%s) ))
    if [ "$seconds" -le 0 ]; then
        echo "That time has already passed" >&2
        return 1
    fi
    echo "Sleeping for $seconds seconds"
    sleep "$seconds"
}

# Show what an alias stands for before it runs, such as: → git status
show_alias() {
    local line word command
    line="$(HISTTIMEFORMAT="" history 1 | sed 's/^ *[0-9]*[* ]*//')"
    word="${line%%[ |;&]*}"
    if [ -z "$word" ]; then return; fi
    command="${shown_aliases[$word]:-}"
    # Nothing to show if it isn't an alias, or only adds options, as ls does
    if [ -n "$command" ] && [ "${command%% *}" != "$word" ]; then
        # The line break isn't last, as Bash would remove it
        printf '\033[2m→ %s\n\033[0m' "$command"
    fi
}
# Only the aliases above. Any in ~/.bashrc.local may contain a password
declare -A shown_aliases=()
for name in "${!BASH_ALIASES[@]}"; do
    shown_aliases[$name]="${BASH_ALIASES[$name]}"
done
unset name
# Bash shows PS0 after you press Enter. It goes to the terminal, so it's never part
# of what's piped or copied. To turn it off, add this to ~/.bashrc.local: PS0=""
# shellcheck disable=SC2016,SC2034
PS0='$(show_alias)'

# Private settings for this machine, never committed. Near the end, so that they
# can change anything above
if [ -f "$HOME/.bashrc.local" ]; then
    # shellcheck source=/dev/null
    . "$HOME/.bashrc.local"
fi


#########################
# EOF
#########################

# Confirm file has been processed
echo "$HOME/.bashrc loaded. Run \`help\` to list its aliases and functions."
