#!/usr/bin/env bash
# Shared minimal terminal UI helpers using gum when available with pure Bash fallbacks.

set -Eeuo pipefail

ui_has_gum() {
    [[ "${MINIMAL_NO_GUM:-0}" != "1" ]] \
        && command -v gum >/dev/null 2>&1 \
        && [[ -t 0 && -t 1 ]]
}

ui_header() {
    local title="$1"
    local subtitle="${2:-}"

    if ui_has_gum; then
        printf '\n'
        if [[ -n "$subtitle" ]]; then
            gum style \
                --border rounded \
                --border-foreground 240 \
                --padding "0 2" \
                --margin "0 0" \
                "$(printf '%s\n%s' "$title" "$subtitle")"
        else
            gum style \
                --border rounded \
                --border-foreground 240 \
                --padding "0 2" \
                "$title"
        fi
    else
        printf '\n\033[1;37m%s\033[0m\n' "$title"
        if [[ -n "$subtitle" ]]; then
            printf '\033[0;90m%s\033[0m\n' "$subtitle"
        fi
        printf '\033[0;90m----------------------------------------\033[0m\n'
    fi
}

ui_section() {
    local label="$1"
    printf '\n\033[1;34m::\033[0m \033[1;37m%s\033[0m\n' "$label"
    if declare -F _write_log >/dev/null 2>&1; then
        _write_log "STAGE" "$label"
    fi
}

ui_step() {
    local idx="$1"
    local total="$2"
    local label="$3"
    printf '\n\033[1;34m[%s/%s]\033[0m \033[1;37m%s\033[0m\n' "$idx" "$total" "$label"
    if declare -F _write_log >/dev/null 2>&1; then
        _write_log "STEP" "[$idx/$total] $label"
    fi
}

# Prints selected 1-based index to stdout; returns non-zero on EOF/abort.
ui_menu() {
    local prompt="$1"
    shift
    local options=("$@")

    if ui_has_gum; then
        local selected=""
        printf '\033[1;37m%s\033[0m\n' "$prompt" >&2
        selected="$(printf '%s\n' "${options[@]}" | gum choose --cursor.foreground=12 --selected.foreground=15)" || return 1
        local i
        for i in "${!options[@]}"; do
            if [[ "${options[$i]}" == "$selected" ]]; then
                printf '%d\n' "$((i + 1))"
                return 0
            fi
        done
        return 1
    fi

    printf '\n\033[1;37m%s\033[0m\n' "$prompt" >&2
    local i
    for i in "${!options[@]}"; do
        printf '  \033[0;37m%d)\033[0m %s\n' "$((i + 1))" "${options[$i]}" >&2
    done

    local choice=""
    while true; do
        read -rp "Select [1-${#options[@]}]: " choice || return 1
        if [[ "$choice" =~ ^[0-9]+$ ]] && (( choice >= 1 && choice <= ${#options[@]} )); then
            printf '%d\n' "$choice"
            return 0
        fi
        printf '  \033[1;33m!\033[0m Enter a number between 1 and %d.\n' "${#options[@]}" >&2
    done
}

# Prints selected 1-based indices (one per line) to stdout.
ui_checklist() {
    local prompt="$1"
    shift
    local options=("$@")

    if ui_has_gum; then
        local chosen_raw=""
        printf '\033[1;37m%s\033[0m (Space to toggle, Enter to confirm)\n' "$prompt" >&2
        chosen_raw="$(printf '%s\n' "${options[@]}" | gum choose --no-limit --cursor.foreground=12 --selected.foreground=15)" || return 1
        local line i
        while IFS= read -r line; do
            [[ -n "$line" ]] || continue
            for i in "${!options[@]}"; do
                if [[ "${options[$i]}" == "$line" ]]; then
                    printf '%d\n' "$((i + 1))"
                    break
                fi
            done
        done <<< "$chosen_raw"
        return 0
    fi

    printf '\n\033[1;37m%s\033[0m\n' "$prompt" >&2
    local i
    for i in "${!options[@]}"; do
        printf '  \033[0;37m%d)\033[0m %s\n' "$((i + 1))" "${options[$i]}" >&2
    done

    local raw=""
    read -rp "Enter space-separated numbers (e.g. 1 3) or 'q' to cancel: " raw || return 1
    [[ "${raw,,}" == "q" ]] && return 1

    local tok
    for tok in $raw; do
        if [[ "$tok" =~ ^[0-9]+$ ]] && (( tok >= 1 && tok <= ${#options[@]} )); then
            printf '%d\n' "$tok"
        fi
    done
}

ui_confirm() {
    local prompt="$1"
    local default="${2:-n}"
    local non_interactive="${3:-false}"

    if [[ "$non_interactive" == true || ! -t 0 ]]; then
        [[ "${default,,}" == "y" ]]
        return
    fi

    if ui_has_gum; then
        if [[ "${default,,}" == "y" ]]; then
            gum confirm --default=true "$prompt"
        else
            gum confirm --default=false "$prompt"
        fi
        return $?
    fi

    confirm_prompt "$prompt" "$default" "$non_interactive"
}

ui_run() {
    local label="$1"
    shift
    if ui_has_gum && [[ "${MINIMAL_VERBOSE:-0}" != "1" ]]; then
        if gum spin --spinner line --title "$label" -- "$@"; then
            success "$label"
            return 0
        else
            return 1
        fi
    else
        info "$label..."
        if "$@"; then
            success "$label"
            return 0
        else
            return 1
        fi
    fi
}
