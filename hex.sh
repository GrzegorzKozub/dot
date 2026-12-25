#!/usr/bin/env bash
set -eo pipefail -ux

# links

DATA=/run/media/$USER/data/.data

mkdir -p "$DATA"/hex/models "$XDG_DATA_HOME"/hex
[[ -e $XDG_DATA_HOME/hex/models ]] && rm -rf "$XDG_DATA_HOME"/hex/models
ln -s "$DATA"/hex/models "$XDG_DATA_HOME"/hex/models

stow --dir="${BASH_SOURCE%/*}" --target="$XDG_DATA_HOME" --stow \
  hex
