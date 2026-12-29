#!/usr/bin/env bash
set -euo pipefail
cat >/etc/systemd/system/homelab-stop.service <<'EOF'
[Service]
Type=oneshot
ExecStart=/usr/bin/systemctl --no-block poweroff
EOF
cat >/etc/systemd/system/homelab-stop.timer <<'EOF'
[Timer]
OnBootSec=2h
OnCalendar=*-*-* 01:00:00 America/Sao_Paulo
AccuracySec=1s
[Install]
WantedBy=timers.target
EOF
systemctl daemon-reload
systemctl enable --now homelab-stop.timer
