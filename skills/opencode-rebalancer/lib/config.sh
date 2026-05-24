#!/usr/bin/env bash
# Usage: source "$(dirname "$0")/../lib/config.sh"

_CONFIG_HOME="${XDG_CONFIG_HOME:-}"
if [ -z "$_CONFIG_HOME" ] || [ ! -d "$_CONFIG_HOME" ]; then
  _CONFIG_HOME="$HOME/.config"
fi

_DATA_HOME="${XDG_DATA_HOME:-}"
if [ -z "$_DATA_HOME" ] || [ ! -d "$_DATA_HOME" ]; then
  _DATA_HOME="$HOME/.local/share"
fi

REBALANCER_DIR="$_CONFIG_HOME/opencode/rebalancer"
REBALANCER_ARCHIVE="$REBALANCER_DIR/archive"
REBALANCER_PLANS="$REBALANCER_DIR/plans.json"
REBALANCER_CHANGELOG="$REBALANCER_DIR/changelog.md"
OPENAGENT_CONFIG="$_CONFIG_HOME/opencode/oh-my-openagent.json"
OPENCODE_DB="$_DATA_HOME/opencode/opencode.db"

unset _CONFIG_HOME _DATA_HOME
