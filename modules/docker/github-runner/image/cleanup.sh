#!/bin/bash
set -euo pipefail
# Only remove the current repository's checkout, never the shared state.
repo=${GITHUB_REPOSITORY##*/}
[[ "$repo" =~ ^[a-zA-Z0-9_-]+$ ]]
rm -rf -- "/home/runner/_work/$repo/$repo"
