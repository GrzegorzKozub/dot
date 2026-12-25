#!/usr/bin/env bash
set -eo pipefail -ux

# links

DATA=/run/media/$USER/data/.data

mkdir -p "$DATA"/lmstudio
[[ -e $XDG_DATA_HOME/lmstudio ]] && rm -rf "$XDG_DATA_HOME"/lmstudio
ln -s "$DATA"/lmstudio "$XDG_DATA_HOME"/lmstudio

stow --dir="${BASH_SOURCE%/*}" --target="$HOME" --stow \
  lmstudio
