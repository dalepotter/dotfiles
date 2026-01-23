# Dotfiles

Dotfiles and configurations for my Linux (Ubuntu) development environment.

## Contents

- `.bashrc` - Main bash configuration with aliases, functions, and environment setup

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

For full test coverage, install the optional dependencies:

```bash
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

# 3. Runtime test
bash -c "source .bashrc"
```

### Automated Test Script

Run all basic checks at once:

```bash
./tests/basic-check.sh
```

This script performs:
- Bash syntax validation
- ShellCheck static analysis
- Runtime loading test
- Spell checking (if codespell is installed)
