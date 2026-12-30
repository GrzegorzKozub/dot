#!/usr/bin/env bash
set -eo pipefail -u
export LC_NUMERIC=C

mapfile -t FIELDS < <(jq -r '
  (.context_window.current_usage // {}) as $u
  | (
      .workspace.current_dir // "",
      ((.model.display_name // "") | gsub(" ?\\([^)]*\\)"; "") | ascii_downcase),
      (.context_window.used_percentage // ""),
      (.context_window.context_window_size // ""),
      ((($u.input_tokens // 0) + ($u.cache_creation_input_tokens // 0) + ($u.cache_read_input_tokens // 0)) | if . > 0 then . else "" end),
      .effort.level // "",
      .vim.mode // "",
      .session_id // "default",
      .agent.name // "",
      .workspace.git_worktree // "",
      (.rate_limits.five_hour.used_percentage // ""),
      (.rate_limits.seven_day.used_percentage // ""),
      (.rate_limits.five_hour.resets_at // ""),
      (.rate_limits.seven_day.resets_at // ""),
      (.rate_limits.spend_limit.used_percentage // ""),
      (.rate_limits.spend_limit.resets_at // ""),
      (.rate_limits.spend_limit.used_usd // ""),
      (.rate_limits.spend_limit.limit_usd // ""),
      (.rate_limits.spend_limit.period // "")
    )')
DIR=${FIELDS[0]}
MODEL=${FIELDS[1]}
USED=${FIELDS[2]}
CUR_IN=${FIELDS[4]}
EFFORT=${FIELDS[5]}
VIM_MODE=${FIELDS[6]}
SESSION_ID=${FIELDS[7]}
AGENT=${FIELDS[8]}
WORKTREE=${FIELDS[9]}
# shellcheck disable=SC2034 # read via indirect expansion in the limits loop
LIMIT_5H=${FIELDS[10]}
# shellcheck disable=SC2034
LIMIT_7D=${FIELDS[11]}
# shellcheck disable=SC2034
RESET_5H=${FIELDS[12]}
# shellcheck disable=SC2034
RESET_7D=${FIELDS[13]}
SPEND_PCT=${FIELDS[14]}
SPEND_RESET=${FIELDS[15]}
SPEND_USD=${FIELDS[16]}
SPEND_MAX=${FIELDS[17]}
SPEND_PERIOD=${FIELDS[18]}

CACHE_FILE="${TMPDIR:-/tmp}/statusline-git-cache-$SESSION_ID"
CACHE_MAX_AGE=5
COMPACT_HINT_TOKENS=${STATUSLINE_COMPACT_HINT_TOKENS:-250000}
[[ $COMPACT_HINT_TOKENS =~ ^[0-9]+$ ]] || COMPACT_HINT_TOKENS=250000

CTX_ICONS=('󰪞' '󰪟' '󰪠' '󰪡' '󰪢' '󰪣' '󰪤' '󰪥')

cache_is_stale() {
  [[ ! -f $CACHE_FILE ]] && return 0
  local mtime
  mtime=$(stat -c %Y "$CACHE_FILE" 2> /dev/null || stat -f %m "$CACHE_FILE" 2> /dev/null || echo 0)
  ((EPOCHSECONDS - mtime > CACHE_MAX_AGE))
}

fmt_tokens() {
  # shellcheck disable=SC2034
  local -n OUT=$1
  local n=$2
  if ((n >= 1000000)); then
    printf -v OUT '%dM' $(((n + 500000) / 1000000))
  elif ((n >= 1000)); then
    printf -v OUT '%dĸ' $(((n + 500) / 1000))
  else
    printf -v OUT '%d' "$n"
  fi
}

fmt_remaining() {
  # shellcheck disable=SC2034
  local -n OUT=$1
  local at=$2 secs d h m
  [[ $at =~ ^[0-9]+$ ]] || at=$(date -d "$at" +%s 2> /dev/null) || { OUT=""; return; }
  secs=$((at - EPOCHSECONDS))
  ((secs < 0)) && secs=0
  d=$((secs / 86400))
  h=$((secs % 86400 / 3600))
  m=$((secs % 3600 / 60))
  if ((d > 0)); then
    printf -v OUT '%dd %dh' "$d" "$h"
  elif ((h > 0)); then
    printf -v OUT '%dh %dm' "$h" "$m"
  else
    printf -v OUT '%dm' "$m"
  fi
}

SPEND_CACHE="${TMPDIR:-/tmp}/statusline-spend-cache.json"
SPEND_MAX_AGE=${STATUSLINE_SPEND_MAX_AGE:-900}
[[ $SPEND_MAX_AGE =~ ^[0-9]+$ ]] || SPEND_MAX_AGE=900

oauth_token() {
  local creds="${CLAUDE_CONFIG_DIR:-$HOME/.claude}/.credentials.json"
  if [[ -r $creds ]]; then
    jq -r '.claudeAiOauth.accessToken // empty' "$creds"
  elif command -v security > /dev/null; then
    security find-generic-password -s 'Claude Code-credentials' -w | jq -r '.claudeAiOauth.accessToken // empty'
  fi
}

# Claude Code doesn't pass a usage-based plan's monthly spend limit to the
# status line (anthropics/claude-code#96543), so read it from the undocumented
# /api/oauth/usage endpoint with Claude Code's own OAuth token. Caches {} when
# the account has no spend limit, so Pro/Max users don't refetch every time.
refresh_spend() {
  local lock="$SPEND_CACHE.lock" token tmp
  mkdir -p "${SPEND_CACHE%/*}"
  [[ -d $lock ]] && (($(date +%s) - $(stat -c %Y "$lock" 2> /dev/null || stat -f %m "$lock") > 60)) && rmdir "$lock"
  mkdir "$lock" 2> /dev/null || return 0
  tmp="$SPEND_CACHE.$$"
  token=$(oauth_token 2> /dev/null) || token=""
  if [[ -n $token ]] && curl -sf --max-time 10 https://api.anthropic.com/api/oauth/usage \
    -H "Authorization: Bearer $token" -H 'anthropic-beta: oauth-2025-04-20' \
    | jq -c '
        (.extra_usage // {}) as $e | (.spend // {}) as $s
        | if $e.is_enabled and $e.monthly_limit then
            (pow(10; $e.decimal_places // 2)) as $d
            | {used: ($e.used_credits / $d), limit: ($e.monthly_limit / $d), pct: $e.utilization}
          elif $s.enabled and $s.limit then
            {used: ($s.used.amount_minor / pow(10; $s.used.exponent)),
             limit: ($s.limit.amount_minor / pow(10; $s.limit.exponent)), pct: $s.percent}
          else {} end' > "$tmp"; then
    mv "$tmp" "$SPEND_CACHE"
  else
    # back off for SPEND_MAX_AGE instead of retrying on every render
    rm -f "$tmp"
    if [[ -f $SPEND_CACHE ]]; then touch "$SPEND_CACHE"; else echo '{}' > "$SPEND_CACHE"; fi
  fi
  rmdir "$lock"
}

ctx_icon() {
  local -n OUT=$1
  local pct=${2%.*}
  local idx=$((pct * 8 / 100))
  ((idx > 7)) && idx=7
  ((idx < 0)) && idx=0
  # shellcheck disable=SC2034
  OUT="${CTX_ICONS[idx]}"
}

git_state() {
  local git_dir=$1 dir="" name="" step="" total="" head="" todo
  STATE="" STATE_BRANCH=""
  if [[ -d $git_dir/rebase-merge ]]; then
    name=rebase dir=$git_dir/rebase-merge step=msgnum total=end
  elif [[ -d $git_dir/rebase-apply ]]; then
    name=rebase dir=$git_dir/rebase-apply step=next total=last
    if [[ -f $dir/applying ]]; then name=am; fi
  elif [[ -f $git_dir/MERGE_HEAD ]]; then name=merge
  elif [[ -f $git_dir/CHERRY_PICK_HEAD ]]; then name=cherry-pick
  elif [[ -f $git_dir/REVERT_HEAD ]]; then name=revert
  elif [[ -s $git_dir/sequencer/todo ]]; then
    read -r todo _ < "$git_dir/sequencer/todo" || :
    if [[ $todo == revert ]]; then name=revert; else name=cherry-pick; fi
  elif [[ -f $git_dir/BISECT_LOG ]]; then name=bisect
  fi
  STATE=$name
  if [[ -n $dir ]]; then
    step=$(cat "$dir/$step" 2> /dev/null || :)
    total=$(cat "$dir/$total" 2> /dev/null || :)
    head=$(cat "$dir/head-name" 2> /dev/null || :)
    if [[ -n $step && -n $total ]]; then STATE+=" $step󰿟$total"; fi
    if [[ $head == refs/heads/* ]]; then STATE_BRANCH=${head#refs/heads/}; fi
  fi
}

if cache_is_stale; then
  BRANCH=$(git -C "$DIR" symbolic-ref --short HEAD 2> /dev/null || :)
  TAG=$(git -C "$DIR" describe --exact-match --tags HEAD 2> /dev/null || :)
  STATE="" STATE_BRANCH="" HASH=0 STASHES=0
  GIT_DIR_PATH=$(git -C "$DIR" rev-parse --absolute-git-dir 2> /dev/null || :)
  if [[ -n $GIT_DIR_PATH ]]; then git_state "$GIT_DIR_PATH"; fi
  if [[ -z $BRANCH && -n $STATE_BRANCH ]]; then
    BRANCH=$STATE_BRANCH TAG=""
  elif [[ -z $BRANCH && -n $TAG ]]; then
    BRANCH=$TAG
  elif [[ -z $BRANCH ]]; then
    BRANCH=$(git -C "$DIR" rev-parse --short HEAD 2> /dev/null || :)
    HASH=1
  fi
  BEHIND=0 AHEAD=0 CONFLICTED=0 STAGED=0 UNSTAGED=0 UNTRACKED=0
  if [[ -n $BRANCH ]]; then
    read -r BEHIND AHEAD < <(git -C "$DIR" rev-list --left-right --count '@{u}...HEAD' 2> /dev/null || echo "0 0")
    STASHES=$(git -C "$DIR" rev-list --walk-reflogs --count refs/stash -- 2> /dev/null || echo 0)
    read -r CONFLICTED STAGED UNSTAGED UNTRACKED < <(git -C "$DIR" status --porcelain 2> /dev/null | awk '
      BEGIN { c=0; s=0; u=0; t=0 }
      {
        x=substr($0,1,1); y=substr($0,2,1);
        if (x=="?" && y=="?") { t++; next }
        if (x=="U" || y=="U" || (x=="A" && y=="A") || (x=="D" && y=="D")) { c++; next }
        if (x!=" " && x!="?") s++;
        if (y!=" " && y!="?") u++;
      }
      END { print c, s, u, t }')
  fi
  printf '%s|%s|%s|%s|%s|%s|%s|%s|%s|%s|%s\n' \
    "$BRANCH" "$TAG" "$BEHIND" "$AHEAD" \
    "$CONFLICTED" "$STAGED" "$UNSTAGED" "$UNTRACKED" \
    "$STATE" "$HASH" "$STASHES" > "$CACHE_FILE"
fi

IFS='|' read -r BRANCH TAG BEHIND AHEAD CONFLICTED STAGED UNSTAGED UNTRACKED STATE HASH STASHES < "$CACHE_FILE"

((${#WORKTREE} > 16)) && WORKTREE="${WORKTREE:0:15}…"
((${#BRANCH} > 16)) && BRANCH="${BRANCH:0:15}…"
((${#TAG} > 16)) && TAG="${TAG:0:15}…"

PARTS=()

if [[ -n $VIM_MODE ]]; then
  MODE_LETTER=${VIM_MODE:0:1}
  MODE_LETTER=${MODE_LETTER,,}
  # cap fg uses '38;5;N' (not 37): Claude Code 2.1.300+ draws a plain 37 foreground too dark, so light gray pill caps mismatched their 47 bodies
  case $VIM_MODE in
    INSERT)  FG=34; BG=44 ;;
    VISUAL*) FG=32; BG=42 ;;
    *)       FG='38;5;7'; BG=47 ;;
  esac
  printf -v P '\e[%sm\xee\x82\xb6\e[%s;30m%s\e[0;%sm\xee\x82\xb4\e[0m' "$FG" "$BG" "$MODE_LETTER" "$FG"
  PARTS+=("$P")
fi

CWD="${DIR/#$HOME/\~}"
((${#CWD} > 32)) && CWD="${CWD##*/}"
printf -v P '\e[36m%s\e[0m' "$CWD"
PARTS+=("$P")

if [[ -n $WORKTREE ]]; then
  printf -v P '\e[94m%s\e[0m' "$WORKTREE"
  PARTS+=("$P")
fi

if [[ -n $BRANCH ]]; then
  GIT_STR=""
  # the worktree segment already shows the branch when the names match
  if [[ -n $WORKTREE && $BRANCH == "$WORKTREE" ]]; then
    [[ -n $TAG && $BRANCH != "$TAG" ]] && printf -v GIT_STR '\e[35m%s\e[0m' "$TAG"
  elif [[ -n $TAG && $BRANCH == "$TAG" ]]; then
    printf -v GIT_STR '\e[35m%s\e[0m' "$BRANCH"
  elif [[ -n $TAG ]]; then
    printf -v GIT_STR '\e[34m%s\e[0m \e[35m%s\e[0m' "$BRANCH" "$TAG"
  elif ((HASH)); then
    printf -v GIT_STR '\e[33m%s\e[0m' "$BRANCH"
  else
    printf -v GIT_STR '\e[34m%s\e[0m' "$BRANCH"
  fi
  if [[ -n $STATE ]]; then printf -v P '\e[33m%s\e[0m' "$STATE"; GIT_STR+="${GIT_STR:+ }$P"; fi
  if ((BEHIND > 0)); then printf -v P '\e[33m󰁅%d\e[0m' "$BEHIND"; GIT_STR+="${GIT_STR:+ }$P"; fi
  if ((AHEAD > 0)); then printf -v P '\e[32m󰁝%d\e[0m' "$AHEAD"; GIT_STR+="${GIT_STR:+ }$P"; fi
  if ((STASHES > 0)); then printf -v P '\e[35m󰁍%d\e[0m' "$STASHES"; GIT_STR+="${GIT_STR:+ }$P"; fi
  if ((CONFLICTED > 0)); then printf -v P '\e[31m×%d\e[0m' "$CONFLICTED"; GIT_STR+="${GIT_STR:+ }$P"; fi
  if ((STAGED > 0)); then printf -v P '\e[32m󰄬%d\e[0m' "$STAGED"; GIT_STR+="${GIT_STR:+ }$P"; fi
  if ((UNSTAGED > 0)); then printf -v P '\e[33m󰜥%d\e[0m' "$UNSTAGED"; GIT_STR+="${GIT_STR:+ }$P"; fi
  if ((UNTRACKED > 0)); then printf -v P '\e[31m󰐕%d\e[0m' "$UNTRACKED"; GIT_STR+="${GIT_STR:+ }$P"; fi
  [[ -n $GIT_STR ]] && PARTS+=("$GIT_STR")
fi

if [[ -n $MODEL ]]; then
  # background by cost tier: haiku < sonnet < opus < fable
  case $MODEL in
    *haiku*)  MODEL_FG=32; MODEL_BG=42 ;;
    *opus*)   MODEL_FG=33; MODEL_BG=43 ;;
    *fable*)  MODEL_FG=31; MODEL_BG=41 ;;
    *)        MODEL_FG='38;5;7'; MODEL_BG=47 ;; # see vim-mode pill note on cap fg
  esac
  printf -v P '\e[%sm\xee\x82\xb6\e[%s;30m󰚩 %s\e[0;%sm\xee\x82\xb4\e[0m' \
    "$MODEL_FG" "$MODEL_BG" "$MODEL" "$MODEL_FG"
  PARTS+=("$P")
fi

if [[ -n $EFFORT ]]; then
  # background by token-use tier: low < medium < high < xhigh < max
  case $EFFORT in
    low)    EFFORT_STR=lo;  EFFORT_FG=32; EFFORT_BG=42 ;;
    medium) EFFORT_STR=med; EFFORT_FG='38;5;7'; EFFORT_BG=47 ;; # see vim-mode pill note on cap fg
    high)   EFFORT_STR=hi;  EFFORT_FG=33; EFFORT_BG=43 ;;
    xhigh)  EFFORT_STR=xhi; EFFORT_FG=31; EFFORT_BG=41 ;;
    max)    EFFORT_STR=max; EFFORT_FG=91; EFFORT_BG=101 ;;
    *)      EFFORT_STR=$EFFORT; EFFORT_FG='38;5;7'; EFFORT_BG=47 ;;
  esac
  printf -v P '\e[%sm\xee\x82\xb6\e[%s;30m󰈸 %s\e[0;%sm\xee\x82\xb4\e[0m' \
    "$EFFORT_FG" "$EFFORT_BG" "$EFFORT_STR" "$EFFORT_FG"
  PARTS+=("$P")
fi

if [[ -n $USED ]]; then
  printf -v USED_INT '%.0f' "$USED"
  ctx_icon CTX_GLYPH "$USED"
  if ((USED_INT >= 90)); then
    CTX_FG=31; CTX_BG=41
  elif ((USED_INT >= 80)); then
    CTX_FG=33; CTX_BG=43
  else
    CTX_FG=90; CTX_BG=100
  fi
  if [[ -n $CUR_IN ]]; then
    fmt_tokens CUR_IN_STR "$CUR_IN"
    # used_percentage is relative to the auto-compact window, which the payload
    # doesn't report, so back it out of tokens / percentage. The percentage is a
    # whole number (rounded or floored), so the window lies anywhere in
    # [t*100/(p+1), t*100/(p-0.5)]; pick the roundest number in that range
    # (multiple of 1M, then 500k, 100k, 50k, 10k). Below 5% the range is too wide.
    WIN_STR=
    if ((USED_INT >= 5)); then
      WIN=$(awk -v t="$CUR_IN" -v p="$USED" 'BEGIN {
        lo = t * 100 / (p + 1); hi = t * 100 / (p - 0.5)
        split("1000000 500000 100000 50000 10000", steps, " ")
        for (i = 1; i <= 5; i++) {
          c = int((lo + steps[i] - 1) / steps[i]) * steps[i]
          if (c <= hi) { printf "%d", c; exit }
        }
        printf "%d", int(t * 100 / p / 10000 + 0.5) * 10000
      }')
      ((WIN > 0)) && fmt_tokens WIN_STR "$WIN"
    fi
    # 32k of 400k reads as 32/400k: drop the numerator's unit when it matches
    # (whole-suffix match, as ĸ is multibyte and ? would split it in a C locale)
    for UNIT in ĸ M; do
      if [[ $CUR_IN_STR == *"$UNIT" && $WIN_STR == *"$UNIT" ]]; then CUR_IN_STR=${CUR_IN_STR%"$UNIT"}; fi
    done
    printf -v P '\e[%sm\xee\x82\xb6\e[%s;30m%s %s󱉸 %s%s\e[0;%sm\xee\x82\xb4\e[0m' \
      "$CTX_FG" "$CTX_BG" "$CTX_GLYPH" "$USED_INT" "$CUR_IN_STR" "${WIN_STR:+󰿟$WIN_STR}" "$CTX_FG"
  else
    printf -v P '\e[%sm\xee\x82\xb6\e[%s;30m%s %s󱉸\e[0;%sm\xee\x82\xb4\e[0m' \
      "$CTX_FG" "$CTX_BG" "$CTX_GLYPH" "$USED_INT" "$CTX_FG"
  fi
  PARTS+=("$P")
  if [[ -n $CUR_IN ]] && ((CUR_IN > COMPACT_HINT_TOKENS)); then
    printf -v P '\e[35m\xee\x82\xb6\e[45;30m󰡍\e[0;35m\xee\x82\xb4\e[0m'
    PARTS+=("$P")
  fi
fi

if [[ -n $AGENT ]]; then
  printf -v P '\e[35m󰊠 %s\e[0m' "$AGENT"
  PARTS+=("$P")
fi

# Usage limits (/usage): 5-hour and 7-day windows
LIMITS=()
for W in '󰅐:LIMIT_5H:RESET_5H' '󰃮:LIMIT_7D:RESET_7D'; do
  IFS=: read -r ICON VAR RESET_VAR <<< "$W"
  PCT=${!VAR}
  [[ -z $PCT ]] && continue
  printf -v PCT '%.0f' "$PCT"
  if ((PCT >= 90)); then C=31; elif ((PCT >= 80)); then C=33; else C=90; fi
  printf -v P "\\e[%sm${ICON} %s󱉸" "$C" "$PCT"
  if ((PCT >= 80)) && [[ -n ${!RESET_VAR} ]]; then
    fmt_remaining LEFT "${!RESET_VAR}"
    [[ -n $LEFT ]] && P+=" $LEFT"
  fi
  P+=$'\e[0m'
  LIMITS+=("$P")
done

# Monthly spend limit: from the status line JSON when Claude Code sends it,
# otherwise, with STATUSLINE_SPEND_API=1, from the usage API via a cache that
# refreshes in the background so rendering never waits
if [[ -z $SPEND_PCT && ${STATUSLINE_SPEND_API:-} == 1 ]]; then
  SPEND_AGE=$SPEND_MAX_AGE
  [[ -f $SPEND_CACHE ]] && SPEND_AGE=$((EPOCHSECONDS - $(stat -c %Y "$SPEND_CACHE" 2> /dev/null || stat -f %m "$SPEND_CACHE")))
  if ((SPEND_AGE >= SPEND_MAX_AGE)); then
    (refresh_spend) > /dev/null 2>&1 < /dev/null &
  fi
  if [[ -f $SPEND_CACHE ]]; then
    { read -r SPEND_PCT; read -r SPEND_USD; read -r SPEND_MAX; } < <(jq -r '.pct // "", .used // "", .limit // ""' "$SPEND_CACHE" 2> /dev/null) || :
    # limit within $5 of a whole thousand (e.g. 1003.50, 1997): show it as
    # 1k, 2k, ...
    if [[ $SPEND_MAX =~ ^[0-9]+(\.[0-9]+)?$ ]]; then
      printf -v M '%.0f' "$SPEND_MAX"
      K=$(((M + 500) / 1000)) D=$((M - K * 1000))
      ((K > 0 && D >= -5 && D <= 5)) && SPEND_MAX_LABEL=${K}ĸ
    fi
    # monthly period: resets on the 1st of next month
    SPEND_PERIOD=monthly
    [[ -n $SPEND_PCT ]] && SPEND_RESET=$(date -d "$(date +%Y-%m-01) +1 month" +%s 2> /dev/null \
      || date -v1d -v+1m -v0H -v0M -v0S +%s 2> /dev/null || :)
  fi
fi
if [[ -n $SPEND_PCT ]]; then
  printf -v PCT '%.0f' "$SPEND_PCT"
  # Colour by pace: how many points the share spent is ahead of the share of
  # the period that has passed. A fixed lead rather than a ratio, so a few heavy
  # days early in the month don't turn it red: amber at more than 10 points
  # ahead, red at more than 25 (48% spent on the 10th, 30% through, is amber).
  C=90
  if [[ $SPEND_RESET =~ ^[0-9]+$ ]]; then
    case ${SPEND_PERIOD:-monthly} in
      daily)  START=$((SPEND_RESET - 86400)) ;;
      weekly) START=$((SPEND_RESET - 604800)) ;;
      *)      START=$(date -d "$(date -d "@$SPEND_RESET" '+%F %T') 1 month ago" +%s 2> /dev/null || date -r "$SPEND_RESET" -v-1m +%s 2> /dev/null || :) ;;
    esac
    if [[ -n $START ]] && ((SPEND_RESET > START)); then
      ELAPSED=$(((EPOCHSECONDS - START) * 100 / (SPEND_RESET - START)))
      AHEAD=$((PCT - ELAPSED))
      if ((AHEAD > 25)); then C=31; elif ((AHEAD > 10)); then C=33; fi
    fi
  fi
  ((PCT >= 90)) && C=31
  if [[ -n $SPEND_USD && -n $SPEND_MAX ]]; then
    printf -v M '%.0f' "$SPEND_MAX"
    printf -v P '\e[%sm %.0f󰿟%s' "$C" "$SPEND_USD" "${SPEND_MAX_LABEL:-$M}"
  else
    printf -v P '\e[%sm %s󱉸' "$C" "$PCT"
  fi
  P+=$'\e[0m'
  LIMITS+=("$P")
fi

if ((${#LIMITS[@]})); then
  printf -v P '%s ' "${LIMITS[@]}"
  PARTS+=("${P% }")
fi

OUTPUT=${PARTS[0]}
for PART in "${PARTS[@]:1}"; do
  OUTPUT+=" $PART"
done

printf '%s' "$OUTPUT"
