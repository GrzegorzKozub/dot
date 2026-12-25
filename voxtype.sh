#!/usr/bin/env bash
set -eo pipefail -ux

# packages

cargo install eitype # https://github.com/Adam-D-Lewis/eitype

# links

stow --dir="${BASH_SOURCE%/*}" --target="$XDG_CONFIG_HOME" --stow \
  voxtype

DATA=/run/media/$USER/data/.data

mkdir -p "$DATA"/voxtype/models "$XDG_DATA_HOME"/voxtype
[[ -e $XDG_DATA_HOME/voxtype/models ]] && rm -rf "$XDG_DATA_HOME"/voxtype/models
ln -s "$DATA"/voxtype/models "$XDG_DATA_HOME"/voxtype/models
