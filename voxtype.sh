#!/usr/bin/env bash
set -eo pipefail -ux

# packages

cargo install eitype # https://github.com/Adam-D-Lewis/eitype

# links

stow --dir="${BASH_SOURCE%/*}" --target="$XDG_CONFIG_HOME" --stow \
  voxtype
