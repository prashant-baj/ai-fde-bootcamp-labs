#!/usr/bin/env bash
# Replaced by azure-up.sh, which creates everything at the start of every session.
echo "setup-search.sh is replaced by azure-up.sh. Running that instead."
exec "$(dirname "$0")/azure-up.sh" "$@"
