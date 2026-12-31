#!/bin/bash

set -euo pipefail

if [[ $EUID -ne 0 ]]; then
    echo "$0 is not running as root. Try using sudo."
    exit 2
fi

log() {
    echo "INFO: $1"
}

warn () {
    echo "WARNING: $1"
}

fail () {
    echo "ERROR: $1"
}

cd "$(dirname "$0")"

TAILSCALE_BIN="./tailscale_arm64"
LOCAL_VER=$(strings "$TAILSCALE_BIN/tailscale" | grep -oE "tailscale\.com[[:space:]]*v[0-9]{1,}\.[0-9]{1,}\.[0-9]{1,}" | head -n 1 | sed 's/.*v//')
BASE_URL="https://pkgs.tailscale.com/stable"
DEST="./tailscale_bin_latest.tar.gz"
log "Attempting to fetch latest tailscale binaries..."
LATEST=$(curl -fsSL --connect-timeout 5 "${BASE_URL}/?v=latest" | grep -oE 'tailscale_[0-9.]+_arm64\.tgz' | head -n 1 || true)
LATEST_VER=""
if [ -n "$LATEST" ]; then
    LATEST_VER=$(echo "$LATEST" | cut -d "_" -f 2)
else
    warn "Could not reach tailscale package server"
fi

if [[ "$LOCAL_VER" == "$LATEST_VER" ]]; then
    log "Bundled tailscale version already latest, skipping download"
elif [ -n "$LATEST" ] && curl -fsSL --connect-timeout 5 "${BASE_URL}/${LATEST}" -o "$DEST"; then
    log "Downloaded latest tailscale version: $LATEST"
    mkdir -p ./extracted
    tar xzf "$DEST" -C "./extracted"
    EXTRACTED_DIR=$(find ./extracted -mindepth 1 -maxdepth 1 -type d | head -n 1)
    if [ -n "$EXTRACTED_DIR" ]; then
        rsync -a --delete "${EXTRACTED_DIR}/" "${TAILSCALE_BIN}/"
        log "Updated $TAILSCALE_BIN with $LATEST"
    else
        warn "Extraction failed to produce a directory, falling back to stored $LOCAL_VER"
    fi
else
    warn "Could not download from tailscale package server, falling back to stored $LOCAL_VER"
fi

install -d -m 0700 /data/tailscale/service
install -D -m 0644 ${TAILSCALE_BIN}/systemd/tailscaled.defaults /data/tailscale/service/defaults/tailscaled
install -m 0755 ${TAILSCALE_BIN}/tailscaled /data/tailscale/service/tailscaled
install -m 0755 ${TAILSCALE_BIN}/tailscale /data/tailscale/tailscale

if [ -d "/data/.ext-bin" ]; then
    log "Creating symlink for tailscale on system PATH"
    ln -sf /data/tailscale/tailscale /data/.ext-bin
else
    warn ".ext-bin does not exist, cannot create tailscale symlink on PATH"
    warn "You will need to call tailscale by absolute path, /data/tailscale/tailscale"
fi

cat > /data/etc/systemd/system/tailscaled.service << 'EOF'
[Unit]
Description=Tailscale node agent
Documentation=https://tailscale.com/docs/
Wants=network-pre.target
After=network-pre.target NetworkManager.service systemd-resolved.service data.mount
RequiresMountsFor=/data

[Service]
EnvironmentFile=/data/tailscale/service/defaults/tailscaled
ExecStart=/data/tailscale/service/tailscaled --statedir=/data/tailscale/service --socket=/run/tailscale/tailscaled.sock --port=${PORT} $FLAGS
ExecStopPost=/data/tailscale/service/tailscaled --cleanup

Restart=on-failure

RuntimeDirectory=tailscale
RuntimeDirectoryMode=0755
Type=notify

[Install]
WantedBy=multi-user.target
EOF
chmod 0644 /data/etc/systemd/system/tailscaled.service
systemctl restart aethero-systemd-extend
systemctl restart tailscaled.service
