#!/bin/bash
set -euo pipefail
umask 077
echo "Waiting for registration with $RUNNER_REPOSITORY"
until [[ -f /registration/ready ]]; do sleep 2; done
[[ $(cat /registration/ready) == "$RUNNER_REPOSITORY" ]] || exit 1
cp /registration/.runner /registration/.credentials* .
./env.sh
exec ./bin/Runner.Listener run
