#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
export AWS_REGION=us-east-1
id=$(terraform -chdir=homelab output -raw instance_id)
[[ $id =~ ^i-[0-9a-f]+$ ]] || {
  echo "No lab instance ID. Complete the compute apply first." >&2
  exit 1
}
state() {
  aws ec2 describe-instances --instance-ids "$id" --query 'Reservations[0].Instances[0].State.Name' --output text
}
if [[ ${1:-} == ssh || ${1:-} == configure || ${1:-} == sync || ${1:-} == tunnel || ${1:-} == health ]]; then
  umask 077
  hosts="$HOME/.config/homelab/aws/$id.hosts"
  if [[ ! -s $hosts ]]; then
    mkdir -p "$(dirname "$hosts")"
    key=$(aws ec2 get-console-output --instance-id "$id" --latest --query Output --output text |
      awk '/^ssh-ed25519 / {key=$2} END {print key}')
    [[ $key =~ ^[A-Za-z0-9+/]+={0,2}$ ]] || {
      echo "SSH host key not available in EC2 console output." >&2
      exit 1
    }
    printf '10.0.201.10 ssh-ed25519 %s\n' "$key" >"$hosts"
  fi
  ssh_opts=(-o "UserKnownHostsFile=$hosts" -o StrictHostKeyChecking=yes -o IdentitiesOnly=yes -o ConnectTimeout=10)
fi
case "${1:-}" in
  start)
    case $(state) in
      stopped)
        # EC2 can report stopped while the Spot request is still marked-for-stop.
        for attempt in {1..21}; do
          if result=$(aws ec2 start-instances --instance-ids "$id" 2>&1); then
            echo "$result"
            break
          fi
          if [[ $result != *IncorrectSpotRequestState* || $attempt == 21 ]]; then
            echo "$result" >&2
            exit 1
          fi
          echo "Waiting for the persistent Spot request to finish stopping..." >&2
          sleep 15
        done
        ;;
      running|pending) ;;
      *) echo "Wait for the instance to stop before starting." >&2; exit 1 ;;
    esac
    aws ec2 wait instance-status-ok --instance-ids "$id"
    echo "EC2 checks passed. Connect WireGuard and run make aws-unseal, then make aws-health."
    ;;
  stop)
    case $(state) in
      stopped) echo "Already stopped."; exit ;;
      stopping) ;;
      running)
        busy=$(gh api repos/pedrohro1992/homelab-deployments/actions/runners \
          --jq '.runners[] | select(.name=="homelab-aws-01") | .busy')
        if [[ $busy == true ]]; then
          echo "The deployment runner is busy. Retry after the job finishes." >&2
          exit 1
        fi
        aws ec2 stop-instances --instance-ids "$id"
        ;;
      *) echo "Unexpected instance state." >&2; exit 1 ;;
    esac
    aws ec2 wait instance-stopped --instance-ids "$id"
    echo "Lab stopped. The VPN remains online."
    ;;
  cost)
    aws budgets describe-budget --account-id "$(aws sts get-caller-identity --query Account --output text)" \
      --budget-name homelab-account-monthly --query 'Budget.{Limit:BudgetLimit,Spend:CalculatedSpend}'
    read -r az type < <(aws ec2 describe-instances --instance-ids "$id" \
      --query 'Reservations[0].Instances[0].[Placement.AvailabilityZone,InstanceType]' --output text)
    aws ec2 describe-spot-price-history --instance-types "$type" --availability-zone "$az" \
      --product-descriptions 'Linux/UNIX' --start-time "$(date -u +%FT%TZ)" \
      --query 'SpotPriceHistory[0].{SpotUSDPerHour:SpotPrice,Zone:AvailabilityZone,Type:InstanceType}'
    echo "Budget data can lag. Storage and VPN costs continue while stopped."
    ;;
  snapshot|snapshots)
    volume=$(terraform -chdir=homelab output -raw data_volume)
    [[ $volume =~ ^vol-[0-9a-f]+$ ]]
    if [[ $1 == snapshot ]]; then
      [[ $(state) == stopped ]] || { echo "Run make aws-stop before a manual snapshot." >&2; exit 1; }
      [[ $(aws ec2 describe-volumes --volume-ids "$volume" --query 'Volumes[0].Attachments[0].InstanceId' --output text) == "$id" ]]
      aws ec2 create-snapshot --volume-id "$volume" --description "Homelab offline checkpoint" \
        --tag-specifications 'ResourceType=snapshot,Tags=[{Key=Project,Value=homelab},{Key=BackupSet,Value=homelab-manual}]' \
        --query '[SnapshotId,State,Encrypted]'
    else
      aws dlm get-lifecycle-policy --policy-id "$(terraform -chdir=homelab output -raw snapshot_policy_id)" \
        --query 'Policy.{State:State,Message:StatusMessage}'
      aws ec2 describe-snapshots --owner-ids self --filters "Name=volume-id,Values=$volume" \
        --query 'Snapshots[].[SnapshotId,State,Encrypted,StartTime,Tags[?Key==`BackupSet`].Value|[0]]' --output table
    fi
    ;;
  health)
    ssh "${ssh_opts[@]}" -i ~/.ssh/homelab-aws ubuntu@10.0.201.10 'bash -se' <<'REMOTE'
for path in /data /var/lib/docker /var/lib/containerd; do mountpoint -q "$path"; done
systemctl is-active --quiet homelab-stop.timer
systemctl is-active --quiet homelab-services.service
systemctl list-timers homelab-stop.timer
for name in vault pdns-server-mysql pdns-server pdns-admin github-runner; do
  health=$(docker inspect -f '{{.State.Health.Status}}' "$name")
  echo "$name: $health"
  [[ $health == healthy ]]
done
curl -fsS --cacert ~/.config/homelab/vault-tls/ca.pem https://127.0.0.1:8200/v1/sys/health >/dev/null ||
  { echo "Check Vault TLS and unseal status." >&2; exit 1; }
curl -fsS http://127.0.0.1:9191/login >/dev/null
expected=$(docker inspect -f '{{(index .NetworkSettings.Networks "kind").IPAddress}}' vault)
for protocol in +tcp +notcp; do
  answer=$(dig "$protocol" +short +time=3 +tries=1 @127.0.0.1 -p 1053 vault.cacetinho.internal.infra A)
  [[ -n $expected && $answer == "$expected" ]] || { echo "Unexpected Vault DNS response." >&2; exit 1; }
done
REMOTE
    [[ $(gh api repos/pedrohro1992/homelab-deployments/actions/runners \
      --jq '.runners[] | select(.name=="homelab-aws-01") | .status') == online ]]
    echo "Storage, timers, services, DNS and GitHub connectivity verified."
    ;;
  status) aws ec2 describe-instances --instance-ids "$id" --query 'Reservations[].Instances[].[State.Name,PrivateIpAddress,InstanceType]' ;;
  ssh) shift; exec ssh "${ssh_opts[@]}" -i ~/.ssh/homelab-aws ubuntu@10.0.201.10 "$@" ;;
  tunnel)
    exec ssh "${ssh_opts[@]}" -i ~/.ssh/homelab-aws -N -o ExitOnForwardFailure=yes \
      -L 127.0.0.1:18200:127.0.0.1:8200 -L 127.0.0.1:19191:127.0.0.1:9191 ubuntu@10.0.201.10
    ;;
  sync)
    cd ../..
    git ls-files -co --exclude-standard -z -- infrastructure/docker infrastructure/shared-services modules/docker modules/shared-services |
      rsync -az --from0 --files-from=- -e "ssh ${ssh_opts[*]} -i $HOME/.ssh/homelab-aws" ./ ubuntu@10.0.201.10:/data/homelab/source/
    ;;
  configure)
    ansible-playbook --ssh-common-args="${ssh_opts[*]}" -i '10.0.201.10,' -u ubuntu --private-key ~/.ssh/homelab-aws \
      -e "volume_id=$(terraform -chdir=homelab output -raw data_volume)" ../../ansible/homelab.yml
    ;;
  *) echo "Usage: $0 start|stop|status|health|ssh|configure|sync|tunnel|cost|snapshot|snapshots" >&2; exit 2 ;;
esac
