# API keys live in ~/.config/arr/keys.env, outside this repo:
#   RADARR_API_KEY=...
#   SONARR_API_KEY=...
_arr_clear() {
  local url=$1 name=$2
  local RADARR_API_KEY SONARR_API_KEY
  source "$HOME/.config/arr/keys.env" || return 1
  curl -fsS -o /dev/null -X POST "$url/api/v3/command" -H "X-Api-Key: ${(P)name}" \
    -H "Content-Type: application/json" -d '{"name":"ClearLog"}'
}

alias radarr-clear='_arr_clear http://192.168.69.50:7878 RADARR_API_KEY'
alias sonarr-clear='_arr_clear http://192.168.69.50:8989 SONARR_API_KEY'
alias arr-clear='radarr-clear && sonarr-clear && echo "Cleared"'
