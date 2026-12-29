#!/usr/bin/env bash
set -euo pipefail
repo=$(docker exec github-runner printenv RUNNER_REPOSITORY)
[[ $(gh api "repos/$repo" --jq .private) == true ]] || {
  echo "Only private repositories may register this runner." >&2
  exit 1
}
if [[ ${1:-} == --prompt ]]; then
  read -rsp 'Registration token: ' token
  printf '%s\n' "$token"
else
  gh api -X POST "repos/$repo/actions/runners/registration-token" --jq .token
fi | docker exec -i github-runner registration.sh register
