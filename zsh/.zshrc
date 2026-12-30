# My own tools and Neovim
export PATH="$HOME/.local/bin:/opt/nvim-linux-x86_64/bin:$PATH"
export EDITOR=nvim

# Enable Powerlevel10k instant prompt. Should stay close to the top of ~/.zshrc.
# Initialization code that may require console input (password prompts, [y/n]
# confirmations, etc.) must go above this block; everything else may go below.
if [[ -r "${XDG_CACHE_HOME:-$HOME/.cache}/p10k-instant-prompt-${(%):-%n}.zsh" ]]; then
  source "${XDG_CACHE_HOME:-$HOME/.cache}/p10k-instant-prompt-${(%):-%n}.zsh"
fi

# History
HISTFILE=~/.zsh_history
HISTSIZE=10000
SAVEHIST=10000
setopt share_history hist_ignore_dups

# Zinit plugin manager
ZINIT_HOME="${XDG_DATA_HOME:-$HOME/.local/share}/zinit/zinit.git"
[ ! -d "$ZINIT_HOME" ] && mkdir -p "$(dirname "$ZINIT_HOME")"
[ ! -d "$ZINIT_HOME/.git" ] && git clone https://github.com/zdharma-continuum/zinit.git "$ZINIT_HOME"
source "$ZINIT_HOME/zinit.zsh"

# Prompt
if [[ -f ~/.config/dotfiles/use-starship ]]; then
	  eval "$(starship init zsh)"
  else
	    zinit ice depth=1; zinit light romkatv/powerlevel10k
	      [[ ! -f ~/.p10k.zsh ]] || source ~/.p10k.zsh
fi


# Four plugins
zinit light zsh-users/zsh-syntax-highlighting
zinit light zsh-users/zsh-completions
zinit light zsh-users/zsh-autosuggestions
zinit light Aloxaf/fzf-tab

autoload -Uz compinit && compinit
zinit cdreplay -q


# Five small tools
source /usr/share/doc/fzf/examples/key-bindings.zsh
eval "$(zoxide init zsh)"
alias bat=batcat
alias fd=fdfind

