#!/bin/bash

if [[ $EUID -ne 0 ]]; then
    echo "$0 is not running as root. Try using sudo."
    exit 2
fi

TMPDIR=$(mktemp -d)
ARCHIVE_LINE=$(awk '/^__ARCHIVE_BELOW__/ {print NR + 1; exit 0; }' "$0")

tail -n+"$ARCHIVE_LINE" "$0" | tar -xz -C "$TMPDIR"

RC=0
if [[ "$1" == "version" ]]; then
    echo $(strings "$TMPDIR/tailscale_arm64/tailscale" | grep -oE "tailscale\.com[[:space:]]*v[0-9]{1,}\.[0-9]{1,}\.[0-9]{1,}" | head -n 1 | sed 's/.*v//')
elif [[ "$1" == "uninstall" ]]; then
    echo "Uninstalling tailscale from ECM"
    systemctl stop tailscaled.service
    rm /data/etc/systemd/system/tailscaled.service
    rm -rf /data/tailscale
    systemctl restart aethero-systemd-extend
elif [[ -n "$1" ]]; then
    echo "Usage: $0 [version|uninstall]"
    RC=2
else
    bash "$TMPDIR/tailscale-ecm-install.sh" || RC=$?
fi
rm -rf "$TMPDIR"
exit "$RC"

__ARCHIVE_BELOW__
