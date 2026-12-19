#!/bin/bash
# PreSkillShellCommand guard: skill files can change on every `git pull` of a
# skills repo, and their inline shell runs before any permission check.
# Block the few command shapes that write to remotes, clusters or secrets, or
# pipe a download into a shell. Exit 2 = blocked; the skill still loads.
set -euo pipefail

input=$(cat)
cmd=$(jq -r '.tool_input.command // ""' <<<"$input")
skill=$(jq -r '.command_name // "?"' <<<"$input")

patterns=(
  '(curl|wget)[^|]*\|[[:space:]]*(ba|z)?sh'
  'base64[[:space:]]+(-d|--decode)[^|]*\|[[:space:]]*(ba|z)?sh'
  'git[[:space:]]+([^|;&]*[[:space:]])?push'
  'kubectl[[:space:]]+([^|;&]*[[:space:]])?(apply|delete|patch|edit|scale|replace|drain|cordon)'
  'sops[[:space:]]+([^|;&]*[[:space:]])?(-d|--decrypt)'
  'security[[:space:]]+find-(generic|internet)-password'
  'rm[[:space:]]+-[a-zA-Z]*r[a-zA-Z]*f?[[:space:]]+(/|~|\$HOME)([[:space:]]|$)'
)

for p in "${patterns[@]}"; do
  if grep -Eq -- "$p" <<<"$cmd"; then
    echo "skill-shell-guard: blocked inline shell in skill '$skill' (matches: $p). Run it yourself if it is intended." >&2
    exit 2
  fi
done
exit 0
