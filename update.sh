#!/usr/bin/env bash
set -eo pipefail -ux

# update self

pushd "${BASH_SOURCE%/*}" && git pull && popd
[[ ${PULLED:-} ]] || PULLED=1 exec "$BASH" "$0" "$@"
unset PULLED
"${BASH_SOURCE%/*}"/repos.sh

# zi

"${BASH_SOURCE%/*}"/zi.zsh

# tmux

for PLUGIN in "$XDG_DATA_HOME"/tmux/plugins/*; do
  "$XDG_DATA_HOME"/tmux/plugins/tpm/scripts/update_plugin.sh \
    --shell-echo "$(echo "$PLUGIN" | sed 's/^.*\///')"
done

# yazi

ya pkg upgrade

# links

"${BASH_SOURCE%/*}"/links.sh

# shared

# "${BASH_SOURCE%/*}"/shared.sh

# brave

"${BASH_SOURCE%/*}"/brave/install.sh

# mise

mise upgrade

# python

uv tool upgrade --all
uv cache prune
pip cache purge

# rust

rustup update
cargo install-update --all

# neovim

nvim --headless -c 'Lazy! sync' -c 'quitall'
nvim --headless -c 'TSUpdate' -c 'quitall'
nvim --headless \
  -c 'autocmd User MasonToolsUpdateCompleted quitall' \
  -c 'MasonToolsUpdate'

# vscode

code --update-extensions

set +e

for EXTENSION in \
  ms-python.vscode-pylance \
  ms-python.vscode-python-envs; do
  code --uninstall-extension $EXTENSION --force
done

set -e
