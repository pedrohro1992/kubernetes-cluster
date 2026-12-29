#!/usr/bin/env bash
set -euo pipefail
repo=$(docker exec github-runner printenv RUNNER_REPOSITORY)
gh api -X POST "repos/$repo/actions/runners/remove-token" --jq .token |
  docker exec -i github-runner registration.sh remove
docker restart github-runner
