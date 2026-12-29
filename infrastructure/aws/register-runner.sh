#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
repo=pedrohro1992/homelab-deployments
[[ $(gh api "repos/$repo" --jq .private) == true ]]
[[ $(bash lab.sh ssh 'docker exec github-runner printenv RUNNER_REPOSITORY') == "$repo" ]]
gh api -X POST "repos/$repo/actions/runners/registration-token" --jq .token |
  bash lab.sh ssh 'docker exec -i github-runner registration.sh register'
