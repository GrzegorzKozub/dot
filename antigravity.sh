#!/usr/bin/env bash
set -eo pipefail -ux

# packages

ln -sf "$XDG_CONFIG_HOME"/mise/conf.d/antigravity.env.toml \
  "$XDG_CONFIG_HOME"/mise/conf.d/antigravity."$HOST".local.toml

mise install
