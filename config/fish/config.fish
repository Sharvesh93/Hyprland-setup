# Disable greeting
set -g fish_greeting

# Starship prompt  
# starship init fish | source

# Editor
set -gx EDITOR nvim
set -gx VISUAL nvim

# Zoxide
zoxide init fish | source

# FZF
fzf --fish | source

# Aliases
alias ls='eza --icons --group-directories-first'
alias ll='eza -lah --icons --group-directories-first'
alias la='eza -a --icons --group-directories-first'
alias lt='eza --tree --level=2 --icons'
alias l='eza -1 --icons'
alias update='sudo pacman -Syu'
alias remove='rm -rf'
alias di="docker images"
# Git shortcuts
alias gs='git status'
alias ga='git add'
alias gc='git commit'
alias gp='git push'
alias gl='git log --oneline --graph --decorate'

# Navigation
alias ..='cd ..'
alias ...='cd ../..'
alias c='clear'

# opencode
fish_add_path /home/ghostty/.opencode/bin
