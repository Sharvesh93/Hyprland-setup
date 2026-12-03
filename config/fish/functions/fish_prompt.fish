function fish_prompt
    set -l last_status $status

    # Line 1: directory  git-branch[*]  [exit]
    set_color --bold d8dde6
    printf '%s' (prompt_pwd --full-length-dirs=2)
    set_color normal

    set -l git_lines (command git status --porcelain=v2 --branch 2>/dev/null)
    if test $status -eq 0 -a (count $git_lines) -ge 2
        set -l branch (string replace -- '# branch.head ' '' $git_lines[2])
        if test "$branch" = "(detached)"
            set branch (string sub -l 7 -- (string replace -- '# branch.oid ' '' $git_lines[1]))
        end
        if test -n "$branch"
            printf '  '
            set_color 8899b3
            printf '%s' "$branch"
            if string match -qv '#*' -- $git_lines
                set_color c8a368
                printf '*'
            end
            set_color normal
        end
    end

    if test $last_status -ne 0
        printf '  '
        set_color d46b73
        printf '[%d]' $last_status
        set_color normal
    end

    # Line 2: clean command input indicator
    printf '\n'
    if test $last_status -ne 0
        set_color --bold d46b73
    else
        set_color --bold 8fa9cc
    end
    printf '❯ '
    set_color normal
end
