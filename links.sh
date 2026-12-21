#!/usr/bin/env bash
set -eo pipefail -ux

DIR=$(dirname "$(realpath "$0")")

# ~

# stow --dir="${BASH_SOURCE%/*}" --target="$HOME" --stow \
#   zprofile

# config

stow --dir="${BASH_SOURCE%/*}" --target="$XDG_CONFIG_HOME" --stow \
  bat \
  bottom \
  btop \
  cava \
  f-sy-h \
  fastfetch \
  git \
  ghostty \
  imv \
  keepass \
  kitty \
  linecast \
  mise \
  mpv \
  npm \
  nvim \
  rclone \
  ripgrep \
  silicon \
  tensaku \
  tiddl \
  tmux \
  wget \
  worktrunk \
  yamllint \
  yay \
  yazi \
  yt-dlp \
  zed \
  zsh

  # bun iex satty starship

stow --dir="${BASH_SOURCE%/*}" --target="$XDG_CONFIG_HOME" --no-folding --stow \
  obsidian \
  tidal-hifi

# environment

mkdir -p "$XDG_CONFIG_HOME"/environment.d
ln -sf "$DIR"/environment/environment.d/10-common.conf "$XDG_CONFIG_HOME"/environment.d/10-common.conf

if [[ $HOST == 'drifter' ]]; then
  ln -sf "$DIR"/environment/environment.d/20-intel.conf "$XDG_CONFIG_HOME"/environment.d/20-intel.conf
fi

if [[ $HOST =~ ^(player|worker)$ ]]; then
  ln -sf "$DIR"/environment/environment.d/20-nvidia.conf "$XDG_CONFIG_HOME"/environment.d/20-nvidia.conf
fi

if [[ $HOST == 'sacrifice' ]]; then
  ln -sf "$DIR"/environment/environment.d/20-amd.conf "$XDG_CONFIG_HOME"/environment.d/20-amd.conf
fi

# flags

ln -sf "$DIR"/flags/brave-origin-flags.conf "$XDG_CONFIG_HOME"/brave-origin-flags.conf # or brave-flags.conf
# ln -sf "$DIR"/flags/code-flags.conf "$XDG_CONFIG_HOME"/code-flags.conf

# ghostty

if [[ -f "$DIR"/ghostty/ghostty/$HOST.ghostty ]]; then
  ln -sf "$HOST".ghostty "$DIR"/ghostty/ghostty/host.ghostty
fi

# vscode

mkdir -p "$XDG_CONFIG_HOME"/vscode
stow --dir="${BASH_SOURCE%/*}" --target="$XDG_CONFIG_HOME"/vscode --no-folding --stow \
  vscode
