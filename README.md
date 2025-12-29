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
