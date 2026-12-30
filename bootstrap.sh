#!/usr/bin/env bash
# bootstrap.sh: rebuild my whole dev setup on a fresh Ubuntu (or Debian) machine.
# Usage:  ~/dotfiles/bootstrap.sh
# Read a script before you run it!
set -euo pipefail

DOTFILES="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
BACKUP="$HOME/.dotfiles-backup/$(date +%Y%m%d-%H%M%S)"
BIN="$HOME/.local/bin"
SUDO=""; [ "$(id -u)" -ne 0 ] && SUDO="sudo"
ME="${USER:-$(id -un)}"

say()  { printf '\n\033[1;32m==> %s\033[0m\n' "$*"; }
warn() { printf '\033[1;33m!!  %s\033[0m\n' "$*"; }

# 1. Which distro are we on?
. /etc/os-release
case "$ID" in
  ubuntu|debian) say "Found $PRETTY_NAME" ;;
  *) echo "Sorry, this script supports Ubuntu and Debian only (found: $ID)."; exit 1 ;;
esac

# 2. Back up old configs, so nothing you had is lost
say "Backing up old configs to $BACKUP"
for f in .zshrc .p10k.zsh .tmux.conf .config/nvim .config/ghostty; do
  if [ -e "$HOME/$f" ] && [ ! -L "$HOME/$f" ]; then
    mkdir -p "$BACKUP/$(dirname "$f")"
    mv "$HOME/$f" "$BACKUP/$f"
    echo "   saved $f"
  fi
done

# 3. Install the tools with apt
say "Installing packages with apt"
PKGS="zsh git curl ca-certificates unzip make gcc ripgrep fd-find fzf zoxide bat tmux xclip nodejs npm openssh-client"
if [ -f /run/.containerenv ]; then
  $SUDO rm -f /etc/dpkg/dpkg.cfg.d/excludes   # container images skip /usr/share/doc, fzf needs it
else
  PKGS="$PKGS podman"                         # no Podman inside a container
fi
$SUDO apt-get update -qq
$SUDO env DEBIAN_FRONTEND=noninteractive apt-get install -y -qq $PKGS

# 4. Tools that are too old (or missing) in apt: Neovim, tree-sitter, LazyGit, gh, Ghostty
mkdir -p "$BIN"
if [ ! -x /opt/nvim-linux-x86_64/bin/nvim ]; then
  say "Installing the latest Neovim into /opt"
  curl -fsSL https://github.com/neovim/neovim/releases/latest/download/nvim-linux-x86_64.tar.gz -o /tmp/nvim.tar.gz
  $SUDO tar -C /opt -xzf /tmp/nvim.tar.gz
fi
if ! command -v tree-sitter >/dev/null; then
  say "Installing the tree-sitter CLI"
  curl -fsSL https://github.com/tree-sitter/tree-sitter/releases/latest/download/tree-sitter-linux-x64.gz | gunzip > "$BIN/tree-sitter"
  chmod +x "$BIN/tree-sitter"
fi
if ! command -v lazygit >/dev/null; then
  say "Installing LazyGit"
  base=https://github.com/jesseduffield/lazygit/releases/latest/download
  archive=$(curl -fsSL "$base/checksums.txt" | grep -o 'lazygit_[^ ]*_linux_x86_64\.tar\.gz')
  curl -fsSL "$base/$archive" | tar -xz -C "$BIN" lazygit
fi

if ! command -v gh >/dev/null; then
  say "Installing GitHub CLI from GitHub's own apt repo"
  if curl -fsSL https://cli.github.com/packages/githubcli-archive-keyring.gpg -o /tmp/gh.gpg; then
    $SUDO install -D -m 644 /tmp/gh.gpg /etc/apt/keyrings/githubcli-archive-keyring.gpg
    echo "deb [arch=$(dpkg --print-architecture) signed-by=/etc/apt/keyrings/githubcli-archive-keyring.gpg] https://cli.github.com/packages stable main" \
      | $SUDO tee /etc/apt/sources.list.d/github-cli.list >/dev/null
    $SUDO apt-get update -qq && $SUDO apt-get install -y -qq gh || warn "Could not install gh"
  else
    warn "Could not reach cli.github.com, install gh later"
  fi
fi
if command -v snap >/dev/null && [ ! -f /run/.containerenv ] && ! command -v ghostty >/dev/null; then
  say "Installing Ghostty"
  $SUDO snap install ghostty --classic || warn "Could not install Ghostty"
fi

# 5. Link every config into place
say "Linking configs"
mkdir -p "$HOME/.config"
ln -sfn "$DOTFILES/zsh/.zshrc"      "$HOME/.zshrc"
ln -sfn "$DOTFILES/zsh/.p10k.zsh"   "$HOME/.p10k.zsh"
ln -sfn "$DOTFILES/tmux/.tmux.conf" "$HOME/.tmux.conf"
ln -sfn "$DOTFILES/nvim"            "$HOME/.config/nvim"
ln -sfn "$DOTFILES/ghostty"         "$HOME/.config/ghostty"

# 6. Which prompt?
echo
read -rp "Prompt: [1] Powerlevel10k  [2] Starship  (default 1): " choice
mkdir -p "$HOME/.config/dotfiles"
if [ "${choice:-1}" = "2" ]; then
  touch "$HOME/.config/dotfiles/use-starship"
  if ! command -v starship >/dev/null; then
    curl -fsSL https://github.com/starship/starship/releases/latest/download/starship-x86_64-unknown-linux-musl.tar.gz | tar -xz -C "$BIN"
  fi
else
  rm -f "$HOME/.config/dotfiles/use-starship"
fi

# 7. Git name and email (asked here, never stored in the repo)
if [ -z "$(git config --global user.name || true)" ]; then
  read -rp "Your name for Git commits: " gname
  read -rp "Your email for Git commits: " gemail
  git config --global user.name "$gname"
  git config --global user.email "$gemail"
fi
git config --global init.defaultBranch main
if [ -f "$HOME/.ssh/id_ed25519.pub" ]; then
  git config --global gpg.format ssh
  git config --global user.signingkey "$HOME/.ssh/id_ed25519.pub"
  git config --global commit.gpgsign true
fi

# 8. Install zsh and Neovim plugins now, not on first start
say "Installing zsh plugins"
zsh -i -c 'exit' </dev/null >/dev/null 2>&1 || warn "zsh plugins will finish on first start"
say "Installing Neovim plugins (this takes a minute)"
/opt/nvim-linux-x86_64/bin/nvim --headless "+lua vim.pack.update(nil, { force = true })" +qa >/dev/null 2>&1 \
  || warn "Neovim plugins will finish on first start"

# 9. Make zsh the login shell
if [ "$(getent passwd "$ME" | cut -d: -f7)" != "$(command -v zsh)" ]; then
  say "Making zsh your shell"
  $SUDO chsh -s "$(command -v zsh)" "$ME" || warn "Run: chsh -s $(command -v zsh)"
fi

say "All done! Open a new terminal (or log out and back in)."
