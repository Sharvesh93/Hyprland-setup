# ~/.config/fish/conf.d/aliases.fish — Minimal Linux and Git aliases

if not status is-interactive
    return
end

# Directory listing via eza (clean plain layout without icon font dependency)
if command -sq eza
    alias ls "eza --group-directories-first"
    alias ll "eza -lh --group-directories-first --git"
    alias la "eza -lah --group-directories-first --git"
    alias lt "eza --tree --level=2 --group-directories-first"
else
    alias ll "ls -lh --color=auto"
    alias la "ls -lah --color=auto"
end

# Quick navigation & safety
alias .. "cd .."
alias ... "cd ../.."
alias mkdir "mkdir -pv"
alias grep "grep --color=auto"
alias c "clear"
alias reload "source ~/.config/fish/config.fish"

# Concise Git workflow shortcuts
if command -sq git
    alias g "git"
    alias gs "git status -sb"
    alias ga "git add"
    alias gc "git commit"
    alias gco "git checkout"
    alias gsw "git switch"
    alias gd "git diff"
    alias gds "git diff --staged"
    alias gp "git push"
    alias gpl "git pull --rebase"
    alias gl "git log --oneline -n 20 --decorate"
end
