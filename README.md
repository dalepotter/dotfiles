# Dotfiles

Dotfiles and configurations for my Linux (Ubuntu) development environment.

## Contents

- `.bashrc` - Main bash configuration with aliases, functions, and environment setup

### Private Settings

`.bashrc` loads `~/.bashrc.local`, if it exists. Use it for anything private, or
only needed on one machine. Never commit it: this repository is public.

```bash
touch ~/.bashrc.local
chmod 600 ~/.bashrc.local
```

## Installation

```bash
# Backup your existing bashrc
cp ~/.bashrc ~/.bashrc.backup

# Create symlink
ln -sf ~/.dotfiles/.bashrc ~/.bashrc

# Reload your configuration
source ~/.bashrc
```

## Updating

```bash
cd ~/.dotfiles
git pull
source ~/.bashrc
```

## Uninstalling

```bash
# Remove symlinks
rm ~/.bashrc

# Restore backup
cp ~/.bashrc.backup-YYYYMMDD-HHMMSS ~/.bashrc
```

## Testing

Basic validation checks are available to ensure the configuration is valid and loads correctly.

### Installing Test Dependencies

Bubblewrap is required, as it runs the test container. The others are optional:

```bash
# Install Bubblewrap for the test container
sudo apt-get install bubblewrap

# Install ShellCheck for static analysis
sudo apt-get install shellcheck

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
./tests/in-container.sh bash -c "source ./.bashrc"
```

The first two only read the file. The third runs it, so it uses a container:
never test it by loading it directly, as a mistake could change your real files.

### The Test Container

`tests/in-container.sh` runs a command with an empty, temporary home folder. The
system and this repository are read-only, and there's no network. If it can't
start the container, it stops without running the command.

```bash
# Check that it's isolated
./tests/in-container.sh

# Try .bashrc in a throwaway shell. Type `exit` to leave
./tests/in-container.sh bash --rcfile .bashrc -i
```

### Automated Test Script

Run all basic checks at once:

```bash
./tests/basic-check.sh
```

This script performs:
- Bash syntax validation
- ShellCheck static analysis
- Runtime loading test, in the test container
- Spell checking (if codespell is installed)
