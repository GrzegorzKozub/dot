#!/usr/bin/env bash
set -eo pipefail -ux

# packages

ln -sf "$XDG_CONFIG_HOME"/mise/conf.d/claude.env.toml \
  "$XDG_CONFIG_HOME"/mise/conf.d/claude."$HOST".local.toml

command -v dotnet > /dev/null 2>&1 &&
  ln -sf "$XDG_CONFIG_HOME"/mise/conf.d/csharp-ls.env.toml \
    "$XDG_CONFIG_HOME"/mise/conf.d/csharp-ls."$HOST".local.toml

mise install

uv tool install basedpyright
rustup component add rust-analyzer
# command -v dotnet > /dev/null 2>&1 && dotnet tool install --global csharp-ls

# env

export CLAUDE_CONFIG_DIR=$XDG_CONFIG_HOME/claude

# links (keep existing config)

CONFIG=/run/media/$USER/data/.config

mkdir -p "$CONFIG"/claude
ln -sfn "$CONFIG"/claude "$XDG_CONFIG_HOME"/claude

FILES=(keybindings.json settings.json statusline.sh)
[[ $HOST == 'worker' ]] && FILES+=(settings-work.json worktree.sh)

for FILE in "${FILES[@]}"; do

  ln -sf "$(dirname "$(realpath "$0")")"/claude/claude/"$FILE" \
    "$XDG_CONFIG_HOME"/claude/"$FILE"

done

mkdir -p "$XDG_CONFIG_HOME"/claude/themes
ln -sf "$(dirname "$(realpath "$0")")"/claude/claude/themes/gruvbox-material-dark.json \
  "$XDG_CONFIG_HOME"/claude/themes/gruvbox-material-dark.json

# --chrome & /chrome

if [[ $HOST == 'worker' ]]; then

  MANIFEST=com.anthropic.claude_code_browser_extension.json

  mkdir -p "$XDG_CONFIG_HOME"/BraveSoftware/Brave-Origin/NativeMessagingHosts
  ln -sf "$(dirname "$(realpath "$0")")"/claude/claude/"$MANIFEST" \
    "$XDG_CONFIG_HOME"/BraveSoftware/Brave-Origin/NativeMessagingHosts/"$MANIFEST"

fi

# mcp

# shellcheck disable=SC2016
# if ! claude mcp get github &> /dev/null; then
#   claude mcp add-json --scope user github '{
#     "type": "http",
#     "url": "https://api.githubcopilot.com/mcp",
#     "headers": {
#       "Authorization": "Bearer ${GITHUB_TOKEN}"
#     }
#   }'
# fi

# skills

if [[ $HOST == 'worker' ]]; then

  npx --yes skills add mattpocock/skills \
    --agent claude-code --copy --global --yes \
    --skill \
      code-review \
      codebase-design \
      grill-me \
      grilling \
      handoff \
      improve-codebase-architecture \
      tdd \
      to-spec \
      to-tickets

else

  npx --yes skills add mattpocock/skills \
    --agent claude-code --copy --global --yes \
    --skill \
      grill-me \
      grilling \
      handoff

fi

rm -rf "$XDG_STATE_HOME"/skills/

# rules

if [[ $HOST == 'worker' ]]; then

  mkdir -p "$XDG_CONFIG_HOME"/claude/rules

  ln -sf "$(dirname "$(realpath "$0")")"/claude/claude/rules/git.md \
    "$XDG_CONFIG_HOME"/claude/rules/git.md

  for FILE in guidelines sandbox subagents worktrees; do

    gh api repos/efficy-sa/apsis-shared-ai/contents/claude-code/rules/"$FILE".md \
      --jq '.content' | base64 -d > "$XDG_CONFIG_HOME"/claude/rules/"$FILE".md

  done

fi
