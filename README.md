# Dotfiles

Dotfiles and configurations for my Linux (Ubuntu) development environment.

## Contents

- `.bashrc` - Main bash configuration with aliases, functions, and environment setup.
  `help` lists its aliases and functions, and `help git` only those that mention git
- `.gitconfig` - Shared git settings and aliases
- `.common-commands.txt` - Commands worth remembering. `cc` shows them all, and
  `cc docker` shows only those that mention Docker
- `.inputrc` - Keyboard settings, such as searching history with the up arrow
- `deploy.sh` - Copies the files to where they're used

### Private Settings

`.bashrc` loads `~/.bashrc.local`, if it exists. Use it for anything private, or
only needed on one machine. Never commit it: this repository is public.

```bash
touch ~/.bashrc.local
chmod 600 ~/.bashrc.local
```

`.gitconfig` loads `~/.gitconfig.local` in the same way. Create it before you
deploy, as git needs your name and email:

```bash
git config --file ~/.gitconfig.local user.name "Your Name"
git config --file ~/.gitconfig.local user.email "you@example.com"
```

`git config --global` and `gh auth login` write to `~/.gitconfig`, so move what they
add to `~/.gitconfig.local`.

Aliases show the command they stand for when you use them, except for any in
`~/.bashrc.local`. To turn this off, add `PS0=""` to that file.

Private commands can go in `~/.common-commands.local`, which `cc` also searches.

## Installation

`deploy.sh` copies the files in this repository to where they're used:

```bash
sudo apt-get install bubblewrap shellcheck

git clone https://github.com/dalepotter/dotfiles.git
cd dotfiles
./deploy.sh
```

It runs the checks, shows what would change, and asks before replacing each file.
It keeps a dated backup, such as `~/.bashrc.backup-20260101-120000`, and never
deletes anything.

Then open a new terminal, and keep the old one open until you've checked it.

## Updating

```bash
git pull
./deploy.sh --check   # only shows what's different
./deploy.sh
```

Changes in this folder have no effect until you run `./deploy.sh`. It only runs from
the `main` branch, but `--check` works on any branch.

If it would remove lines that you don't recognise, another program may have added
them. Answer no, and move them to `~/.bashrc.local` or `~/.gitconfig.local`.

To add a file, put it in this repository and add it to the list at the top of
`deploy.sh`.

## Undoing

Copy a backup back into place:

```bash
ls ~/.bashrc.backup-*
cp ~/.bashrc.backup-YYYYMMDD-HHMMSS ~/.bashrc
```

## Testing

Basic validation checks are available to ensure the configuration is valid and loads correctly.

### Installing Test Dependencies

Bubblewrap and ShellCheck are required. BATS runs the
other tests, and codespell is optional:

```bash
# Install Bubblewrap for the test container
sudo apt-get install bubblewrap

# Install ShellCheck for static analysis
sudo apt-get install shellcheck

# Install BATS 1.4 or later (from Ubuntu 24.04 onwards, or see
# https://github.com/bats-core/bats-core)
sudo apt-get install bats

# Install codespell for spell checking
pipx install codespell
```

### Quick Validation

Run the essential checks manually:

```bash
# 1. Syntax check
bash -n .bashrc

# 2. Static analysis (requires shellcheck)
shellcheck .bashrc

# 3. Runtime test, in a container
./tests/in-container.sh bash -i -c "source ./.bashrc"
```

The first two only read the file. The third runs it, so always use the container.

### The Test Container

`tests/in-container.sh` runs a command with an empty, temporary home folder. The
system and this repository are read-only, and there's no network. If it can't
start the container, it stops without running the command.

**Why it matters:** loading `.bashrc` isn't like opening a document. It runs every
line, with access to all of your files, so a mistake in a test can delete or change
them. For example, a command that deletes everything in `$FOLDER/` starts from the
top of the disk if `FOLDER` is empty. In the container, the same mistake finds only
an empty, temporary folder.

Other checks aren't enough on their own:

- ShellCheck can miss a mistake, or only warn about it
- With `HOME` set to a temporary folder, your real files can still be reached by
  their full path

```bash
# Check that it's isolated
./tests/in-container.sh

# Try .bashrc in a throwaway shell. Type `exit` to leave
./tests/in-container.sh bash --rcfile .bashrc -i
```

### Automated Test Script

Run all basic checks at once, on `.bashrc` or another file in this repository:

```bash
./tests/basic-check.sh
./tests/basic-check.sh tests/fixtures/load-failure.bash
```

| Check | If it finds a problem |
|---|---|
| Bash, git config or inputrc syntax | Fails |
| ShellCheck errors | Fails |
| A delete command whose path could be empty (SC2115) | Fails |
| Other ShellCheck warnings | Shows them |
| Loading, in the test container | Fails |
| Spelling, if codespell is installed | Shows it |

Each file in `tests/fixtures/` has one harmless mistake, to test these checks.
Don't put mistakes in `.bashrc` itself, or use destructive commands to cause one.

### BATS Tests

These test the scripts, and how `.bashrc` loads. They only run in the test container:

```bash
./tests/in-container.sh bats tests/
```
