function fish_prompt
    set_color brcyan
    printf '%s' (prompt_pwd)

    set_color brblack
    printf ' │ '

    set_color brmagenta
    printf '➜ '

    set_color normal
end
