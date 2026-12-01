#!/usr/bin/env bash
set -eo pipefail -ux

if [[ ${1:-} == 'mise' ]]; then

  # aube (npm package manager used by mise by default)

  rm -rf "$XDG_CACHE_HOME"/aube/
  rm -rf "$XDG_DATA_HOME"/aube/

  # dotnet

  rm -rf "$XDG_CACHE_HOME"/{csdevkit,dotnet,Microsoft,Microsoft\ DevDiv}/
  rm -rf "$XDG_DATA_HOME"/{dotnet,Microsoft,NuGet}/

  # node

  rm -rf "$XDG_CACHE_HOME"/npm/

  # go

  rm -rf "$XDG_CACHE_HOME"/{go,goimports,gopls}/
  rm -rf "$XDG_CONFIG_HOME"/go/
  go clean -modcache && rm -rf "$XDG_DATA_HOME"/go/

  # mise

  rm -rf "$XDG_CACHE_HOME"/mise/
  rm -rf "$XDG_DATA_HOME"/mise/
  rm -rf "$XDG_STATE_HOME"/mise/

  mise install

  # if command -v claude > /dev/null 2>&1; then
  #   mise install \
  #     npm:bash-language-server@latest \
  #     npm:typescript-language-server@latest
  # fi

fi

if [[ ${1:-} == 'nvim' ]]; then

  rm -rf "$XDG_CACHE_HOME"/{luarocks,nvim,tree-sitter}/
  rm -f "$XDG_CONFIG_HOME"/nvim/lazy-lock.json
  rm -rf "$XDG_DATA_HOME"/nvim/
  rm -rf "$XDG_STATE_HOME"/nvim/

  nvim \
    -c 'lua vim.opt.messagesopt = "wait:100,history:500"' \
    -c 'autocmd User MasonToolsUpdateCompleted quitall' \
    -c 'autocmd User VeryLazy MasonToolsUpdate'

fi

if [[ ${1:-} == 'python' ]]; then

  rm -rf "$XDG_CACHE_HOME"/{pip,uv}/
  rm -rf "$XDG_DATA_HOME"/uv/

  for FILE in ~/.local/bin/*; do
    [[ -L "$FILE" ]] &&
      { ! [[ -e "$FILE" ]] || [[ "$(readlink -f "$FILE")" == "$XDG_DATA_HOME/uv/tools"* ]]; } &&
      rm "$FILE"
  done

  for TOOL in lastversion linecast; do uv tool install $TOOL; done

  uv tool install git+https://github.com/GrzegorzKozub/tiddl
  uv tool install --with yt-dlp-ejs 'yt-dlp[secretstorage]'

  if [[ $HOST == 'worker' ]]; then
    for TOOL in awscli-local cfn-lint; do uv tool install $TOOL; done
  fi

  if command -v claude > /dev/null 2>&1; then
    uv tool install basedpyright
  fi

fi

if [[ ${1:-} == 'rust' ]]; then

  rm -rf "$XDG_DATA_HOME"/{cargo,rustup}/

  curl --proto '=https' --tlsv1.3 -sSf https://sh.rustup.rs | sh -s -- --no-modify-path -y
  cargo install cargo-update

  if command -v claude > /dev/null 2>&1; then
    rustup component add rust-analyzer
  fi

fi

if [[ ${1:-} == 'vscode' ]]; then

  pushd ~/code/dot/vscode/user-data && git clean -dfx && popd

  rm -rf "$XDG_CACHE_HOME"/{copilot,Microsoft}/
  rm -rf "$XDG_CONFIG_HOME"/copilot/
  rm -rf "$XDG_CONFIG_HOME"/vscode/{cli,extensions,shared-data}/
  rm -f "$XDG_CONFIG_HOME"/vscode/argv.json

  set +e

  for EXTENSION in \
    Catppuccin.catppuccin-vsc-icons \
    charliermarsh.ruff \
    dbaeumer.vscode-eslint \
    detachhead.basedpyright \
    editorconfig.editorconfig \
    esbenp.prettier-vscode \
    github.copilot-chat \
    golang.go \
    grzegorzkozub.gruvbox-material-flat \
    miguelsolorio.symbols \
    ms-azuretools.vscode-containers \
    ms-python.debugpy \
    ms-python.python \
    ms-vscode-remote.remote-containers \
    rust-lang.rust-analyzer \
    streetsidesoftware.code-spell-checker \
    sumneko.lua \
    tamasfe.even-better-toml; do
    code --install-extension $EXTENSION --force
  done

  for EXTENSION in \
    ms-python.vscode-pylance \
    ms-python.vscode-python-envs; do
    code --uninstall-extension $EXTENSION --force
  done

  if [[ $HOST == 'worker' ]]; then

    # aws

    for EXTENSION in \
      kddejong.vscode-cfn-lint \
      redhat.vscode-yaml; do
      code --install-extension $EXTENSION --force
    done

    # work

    code --install-extension cucumberopen.cucumber-official --force

  fi

  set -e

fi

if [[ ${1:-} == 'zed' ]]; then

  rm -rf "$XDG_CACHE_HOME"/zed/
  rm -rf "$XDG_DATA_HOME"/zed/

fi

if [[ ${1:-} == 'zi' ]]; then

  rm -rf "$XDG_CACHE_HOME"/{f-sy-h,zsh,zi,p10k-"$USER"}
  rm -f "$XDG_CACHE_HOME"/p10k-*
  rm -rf "$XDG_DATA_HOME"/zi/

  mkdir -p "$XDG_CACHE_HOME"/zsh
  mkdir -p "$XDG_DATA_HOME"/zi

  git clone https://github.com/z-shell/zi.git "$XDG_DATA_HOME"/zi/bin

  script -c "env ZI_BOOTSTRAP=1 zsh -i" /dev/null

fi
