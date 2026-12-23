#!/bin/bash
# shellcheck disable=SC2154  # most fields are assigned by eval of jq @sh output
# Line 1:  vim mode │ Model │ dir   branch  +N -N
# Line 2:  ▕████░░░░▏ tokens (%) │ cache │ elapsed │ 5h usage @reset │ 7d usage @reset

set -f  # disable globbing

input=$(cat)

if [ -z "$input" ]; then
    printf "Claude"
    exit 0
fi

# ANSI colors matching starship theme
blue='\033[1;34m'
purple='\033[35m'
orange='\033[38;2;255;170;51m'
red_orange='\033[38;2;255;130;40m'
green='\033[32m'
red='\033[38;2;255;85;85m'
yellow='\033[38;2;230;200;0m'
white='\033[1;37m'
pink='\033[38;2;255;182;193m'
silver='\033[38;2;192;192;192m'
dim='\033[2m'
reset='\033[0m'

# Format token counts (e.g., 50k / 200k)
format_tokens() {
    local num=$1
    if [ "$num" -ge 1000000 ]; then
        awk "BEGIN {printf \"%.1fm\", $num / 1000000}"
    elif [ "$num" -ge 1000 ]; then
        awk "BEGIN {printf \"%.0fk\", $num / 1000}"
    else
        printf "%d" "$num"
    fi
}

# Return color escape based on usage percentage
usage_color() {
    local pct=$1
    if [ "$pct" -ge 90 ]; then echo "$red"
    elif [ "$pct" -ge 70 ]; then echo "$orange"
    elif [ "$pct" -ge 50 ]; then echo "$yellow"
    else echo "$green"
    fi
}

# Progress bar: ██░░░ (5 segments)
progress_bar() {
    local pct=$1
    local width=5
    local filled=$(( (pct * width + 99) / 100 ))
    [ "$filled" -gt "$width" ] && filled=$width
    local empty=$(( width - filled ))
    local color
    color=$(usage_color "$pct")
    local bar="${color}"
    for ((i=0; i<filled; i++)); do bar+="█"; done
    bar+="${reset}${dim}"
    for ((i=0; i<empty; i++)); do bar+="░"; done
    bar+="${reset}"
    echo "$bar"
}

# ===== Extract data from JSON =====
# One jq call: every spawn costs a few ms on each render
eval "$(jq -r '@sh "
    model_name=\(.model.display_name // "Claude" | tostring | sub(" \\([^)]*\\)"; ""))
    size=\(.context_window.context_window_size // 200000)
    input_tokens=\(.context_window.current_usage.input_tokens // 0)
    cache_create=\(.context_window.current_usage.cache_creation_input_tokens // 0)
    cache_read=\(.context_window.current_usage.cache_read_input_tokens // 0)
    duration_ms=\(.cost.total_duration_ms // 0)
    cwd=\(.cwd // "")
    vim_mode=\(.vim.mode // "")
    compact_pct=\(.context_window.used_percentage // "" | if type == "number" then floor else . end)
    five_hour_pct=\(.rate_limits.five_hour.used_percentage // "")
    five_hour_reset_epoch=\(.rate_limits.five_hour.resets_at // "")
    seven_day_pct=\(.rate_limits.seven_day.used_percentage // "")
    seven_day_reset_epoch=\(.rate_limits.seven_day.resets_at // "")"' <<<"$input")"
[ "$size" -eq 0 ] 2>/dev/null && size=200000

current=$(( input_tokens + cache_create + cache_read ))

used_tokens=$(format_tokens "$current")
total_tokens=$(format_tokens "$size")

# Percent of the auto-compact window (2.1.336+), so 100% means compaction is due
if [ -n "$compact_pct" ]; then
    pct_used=$compact_pct
elif [ "$size" -gt 0 ]; then
    pct_used=$(( current * 100 / size ))
else
    pct_used=0
fi

# Session elapsed time
if [ "$duration_ms" -gt 0 ] 2>/dev/null; then
    total_secs=$(( duration_ms / 1000 ))
    hours=$(( total_secs / 3600 ))
    mins=$(( (total_secs % 3600) / 60 ))
    secs=$(( total_secs % 60 ))
    if [ "$hours" -gt 0 ]; then
        elapsed=$(printf "%dh%02dm" "$hours" "$mins")
    elif [ "$mins" -gt 0 ]; then
        elapsed=$(printf "%dm%02ds" "$mins" "$secs")
    else
        elapsed=$(printf "%ds" "$secs")
    fi
else
    elapsed=""
fi

# Truncate string to max length with ellipsis
truncate() {
    local str="$1" max="$2"
    if [ "${#str}" -gt "$max" ]; then
        printf "%s…" "${str:0:$((max-1))}"
    else
        printf "%s" "$str"
    fi
}

# Git part of line 1: @branch, file counts, line counts
git_segment() {
    local dir="$1" segment="" branch status stat mod_count add_count del_count file_parts=""
    branch=$(git -C "$dir" rev-parse --abbrev-ref HEAD 2>/dev/null)
    [ -z "$branch" ] && return
    segment="${dim}@${reset}${purple}$(truncate "$branch" 50)${reset}"
    status=$(git -C "$dir" status --porcelain 2>/dev/null)
    stat=$({ git -C "$dir" diff HEAD --numstat 2>/dev/null || git -C "$dir" diff --cached --numstat 2>/dev/null; } | awk '{a+=$1; d+=$2} END {if (a+d>0) printf "+%d -%d", a, d}')
    if [ -n "$stat" ] || [ -n "$status" ]; then
        read -r mod_count add_count del_count <<<"$(awk '
            { i = substr($0, 1, 1); w = substr($0, 2, 1) }
            i == "A" || i == "R" || i == "?" { a++; next }
            i == "D" || w == "D" { d++; next }
            i == "M" || w == "M" { m++ }
            END { printf "%d %d %d", m, a, d }' <<<"$status")"
        [ "$mod_count" -gt 0 ] && file_parts+="${yellow}M${mod_count}${reset}"
        [ "$add_count" -gt 0 ] && file_parts+="${file_parts:+ }${green}A${add_count}${reset}"
        [ "$del_count" -gt 0 ] && file_parts+="${file_parts:+ }${red}D${del_count}${reset}"
        [ -n "$file_parts" ] && segment+="${sep}${file_parts}"
        [ -n "$stat" ] && segment+=" ${dim}(${reset}${green}${stat%% *}${reset} ${red}${stat##* }${reset}${dim})${reset}"
    fi
    printf "%s" "$segment"
}

# One refresh per folder at a time; the kernel drops the lock when the process ends
refresh_git_cache() {
    local dir="$1" cache="$2"
    export GIT_OPTIONAL_LOCKS=0  # never block the user's own git commands
    exec 9>"${cache}.lock"
    /usr/bin/lockf -s -t 0 9 || return
    git_segment "$dir" >"${cache}.tmp" && /bin/mv -f "${cache}.tmp" "$cache"
}

# ===== Build two-line output =====
out=""
sep="${dim}｜${reset}"

# Line 1: vim mode │ Model │ dir@branch (diff)
# Mode colors from lualine's horizon theme (nvim)
case "$vim_mode" in
    INSERT) mode_bg='48;2;37;178;188' ;;
    VISUAL*) mode_bg='48;2;240;147;131' ;;
    *) mode_bg='48;2;233;86;120' ;;
esac
[ -n "$vim_mode" ] && out+="\033[1;38;2;28;30;38;${mode_bg}m ${vim_mode} ${reset} "
out+="${red_orange}${model_name}${reset}"
if [ -n "$cwd" ]; then
    display_dir=$(truncate "${cwd##*/}" 30)
    out+="${sep}${blue}${display_dir}${reset}"

    # Git runs in the background: print the last result now, refresh it for the next render
    git_cache_dir="${XDG_CACHE_HOME:-$HOME/.cache}/claude-statusline"
    git_cache="${git_cache_dir}/${cwd//\//%}"
    [ -d "$git_cache_dir" ] || mkdir -p "$git_cache_dir"
    [ -f "$git_cache" ] && out+=$(<"$git_cache")
    set -m  # own process group, so the refresh survives if this render is cancelled
    refresh_git_cache "$cwd" "$git_cache" </dev/null >/dev/null 2>&1 &
    set +m
fi

# Line 2: ███░░ tokens (%) │ cache │ elapsed │ 5h │ 7d
out+="\n"
token_bar=$(progress_bar "$pct_used")
token_color=$(usage_color "$pct_used")
out+="${token_bar} ${orange}${used_tokens}/${total_tokens}${reset} ${token_color}${pct_used}%${reset}"

if [ "$current" -gt 0 ]; then
    cache_hit_pct=$(( cache_read * 100 / current ))
else
    cache_hit_pct=0
fi
if [ "$current" -lt 10000 ]; then
    cache_hit_color="$dim"
else
    cache_hit_color=$(usage_color $((100 - cache_hit_pct)))
fi
out+="${sep}${white}⟳${reset}  ${cache_hit_color}${cache_hit_pct}%${reset}"
[ -n "$elapsed" ] && out+="${sep}${pink}${elapsed}${reset}"

# ===== Usage limits =====
# rate_limits comes from Claude Code (Pro/Max, after the first API response).
# Each window can be absent on its own; show '-' for a missing one.
read -r five_hour_pct seven_day_pct <<<"$(awk -v a="$five_hour_pct" -v b="$seven_day_pct" \
    'BEGIN { printf "%s %s", (a == "" ? "-" : sprintf("%.0f", a)), (b == "" ? "-" : sprintf("%.0f", b)) }')"

# Usage: usage_segment <label> <pct|-> <reset epoch> <date format>
usage_segment() {
    local label=$1 pct=$2 epoch=$3 fmt=$4
    if [ "$pct" = "-" ]; then
        out+="${sep}${silver}${label}${reset} ${dim}-${reset}"
        return
    fi
    out+="${sep}${silver}${label}${reset} $(usage_color "$pct")${pct}%${reset}"
    local at=""
    [ -n "$epoch" ] && at=$(date -j -r "${epoch%%.*}" +"$fmt" 2>/dev/null)
    [ -n "$at" ] && out+=" ${dim}@${at}${reset}"
}

usage_segment 5h "$five_hour_pct" "$five_hour_reset_epoch" "%H:%M"
usage_segment 7d "$seven_day_pct" "$seven_day_reset_epoch" "%m/%d %H:%M"

# Output two lines
printf "%b" "$out"

exit 0
