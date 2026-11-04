#!/usr/bin/env bash

input=$(cat)

IFS=$'\x1f' read -r model cwd project cost added removed duration pct size effort rl_pct rl_reset < <(
  jq -r '[
    .model.display_name // "?",
    .workspace.current_dir // .cwd // "",
    .workspace.project_dir // "",
    (.cost.total_cost_usd // 0),
    (.cost.total_lines_added // 0),
    (.cost.total_lines_removed // 0),
    (.cost.total_duration_ms // 0),
    (.context_window.used_percentage // ""),
    (.context_window.context_window_size // ""),
    (.effort.level // .effort // ""),
    (.rate_limits.five_hour.used_percentage // ""),
    (.rate_limits.five_hour.resets_at // "")
  ] | map(tostring) | join("\u001f")' <<<"$input"
)

reset=$'\e[0m'; bold=$'\e[1m'; dim=$'\e[2m'; ital=$'\e[3m'
red=$'\e[31m'; green=$'\e[32m'; yellow=$'\e[33m'; blue=$'\e[34m'; magenta=$'\e[35m'; cyan=$'\e[36m'; white=$'\e[37m'
sep=" ${red}│${reset} "

if [[ -z "$effort" ]]; then
  effort=$(jq -r '.effortLevel // empty' "$HOME/.claude/settings.json" 2>/dev/null)
fi

dir_part=""
if branch=$(git -C "$cwd" --no-optional-locks symbolic-ref --short -q HEAD 2>/dev/null || git -C "$cwd" --no-optional-locks rev-parse --short HEAD 2>/dev/null); then
  dirty=""
  [[ -n $(git -C "$cwd" --no-optional-locks status --porcelain -uno 2>/dev/null | head -1) ]] && dirty=" ${yellow}●${reset}"
  dir_part="${ital}${cyan}${branch}${reset}${dirty}"
fi

model_part="${magenta}${model}${reset}"
[[ -n "$effort" ]] && model_part+=" ${dim}${effort}${reset}"

bar() {
  local p=$1 c=$2 width=5 filled i out=""
  filled=$(( (p * width + 50) / 100 )); (( filled > width )) && filled=$width
  for ((i = 0; i < width; i++)); do
    (( i < filled )) && out+="━" || out+="${dim}━${reset}${c}"
  done
  printf '%s' "$out"
}

level_color() {
  if (( $1 >= 80 )); then printf '%s' "$red"; elif (( $1 >= 50 )); then printf '%s' "$yellow"; else printf '%s' "$2"; fi
}

usage_part=""
if [[ -n "$rl_pct" ]]; then
  p=$(printf '%.0f' "$rl_pct")
  c=$(level_color "$p" "$green")
  left=""
  if [[ -n "$rl_reset" ]]; then
    r=${rl_reset%.*}
    (( r > 100000000000 )) && r=$(( r / 1000 ))
    secs=$(( r - $(date +%s) ))
    if (( secs > 0 )); then
      if (( secs >= 3600 )); then left="$((secs / 3600))h$(( (secs % 3600) / 60 ))m"; else left="$((secs / 60))m"; fi
      left=" ${dim}${left}${reset}"
    fi
  fi
  usage_part="${bold}${c}5h $(bar "$p" "$c") ${p}%${reset}${left}"
fi

ctx_part=""
if [[ -n "$pct" ]]; then
  p=${pct%.*}
  c=$(level_color "$p" "$cyan")
  label=""
  if [[ -n "$size" ]] && (( size >= 1000000 )); then label="${dim}/1M${reset}"; fi
  ctx_part="${dim}ctx${reset} ${c}${p}%${reset}${label}"
fi

cost_part=$(printf "${yellow}\$%.2f${reset}" "$cost")

secs=$(( duration / 1000 ))
if (( secs >= 3600 )); then t="$((secs / 3600))h$(( (secs % 3600) / 60 ))m"
elif (( secs >= 60 )); then t="$((secs / 60))m"
else t="${secs}s"; fi
time_part="${dim}${t}${reset}"

diff_part=""
(( added + removed > 0 )) && diff_part="${green}+${added}${reset} ${red}-${removed}${reset}"

out="$model_part"
[[ -n "$dir_part" ]] && out="$dir_part${sep}$out"
[[ -n "$usage_part" ]] && out+="${sep}$usage_part"
[[ -n "$ctx_part" ]] && out+="${sep}$ctx_part"
out+="${sep}$cost_part ${time_part}"
[[ -n "$diff_part" ]] && out+="${sep}$diff_part"

printf '%s\n' "$out"
