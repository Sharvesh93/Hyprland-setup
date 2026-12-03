# ~/.config/fish/config.fish — Minimal Arch developer shell

set -g fish_greeting

# Local user executables
fish_add_path -gP $HOME/.local/bin

# Core developer environment
set -gx EDITOR nvim
set -gx VISUAL nvim
set -gx PAGER less
set -gx LESS "-R -F -X"

if command -sq fd
    set -gx FZF_DEFAULT_COMMAND "fd --type f --hidden --follow --exclude .git"
    set -gx FZF_CTRL_T_COMMAND "$FZF_DEFAULT_COMMAND"
end

set -gx FZF_DEFAULT_OPTS "--height=45% --layout=reverse --border=rounded --info=inline-right --color=bg:#0e0f13,bg+:#181a21,fg:#d8dce4,fg+:#ffffff,hl:#9fc4ff,hl+:#9fc4ff,border:#242730,pointer:#9fc4ff,marker:#59c793,prompt:#9fc4ff,info:#5b6270"

if status is-interactive
    # Smart directory jumping and fuzzy search keybindings
    if command -sq zoxide
        zoxide init fish | source
    end

    if command -sq fzf
        fzf --fish | source
    end

    # Matte-black restrained syntax palette
    set -g fish_color_normal "#e2e5ec"
    set -g fish_color_command "#a9c7ff"
    set -g fish_color_keyword "#8f98ab"
    set -g fish_color_param "#d5dae4"
    set -g fish_color_option "#9fc4ff"
    set -g fish_color_quote "#a8c7a7"
    set -g fish_color_redirection "#8994a8"
    set -g fish_color_end "#7e8699"
    set -g fish_color_error --bold "#ef6b73"
    set -g fish_color_comment "#5b6270"
    set -g fish_color_operator "#8994a8"
    set -g fish_color_escape "#9fc4ff"
    set -g fish_color_autosuggestion "#545b68"
    set -g fish_color_valid_path --underline "#c4cddb"
    set -g fish_color_selection --background="#1c212b"
end
