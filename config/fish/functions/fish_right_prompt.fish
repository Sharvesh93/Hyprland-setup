function fish_right_prompt
    if git rev-parse --is-inside-work-tree >/dev/null 2>&1
        set_color brmagenta
        printf 'git:'

        set_color brgreen
        fish_git_prompt
    end

    set_color normal
end
