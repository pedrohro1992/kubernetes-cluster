#!/bin/bash
set -euo pipefail
umask 077
IFS= read -r ACTIONS_RUNNER_INPUT_TOKEN
export ACTIONS_RUNNER_INPUT_TOKEN
case "$1" in
  register)
    [[ ! -e /registration/ready ]] || { echo "Already registered" >&2; exit 1; }
    ./config.sh --unattended --disableupdate --url "https://github.com/$RUNNER_REPOSITORY" \
      --name "$HOMELAB_RUNNER_NAME" --labels "homelab,$HOMELAB_RUNNER_LOCATION" --work _work
    cp .runner .credentials* /registration/
    echo "$RUNNER_REPOSITORY" > /registration/ready
    ;;
  remove)
    ./config.sh remove --unattended
    rm -f /registration/ready /registration/.runner /registration/.credentials*
    ;;
  *) exit 2 ;;
esac
