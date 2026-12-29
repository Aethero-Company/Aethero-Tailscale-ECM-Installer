#!/bin/bash

set -euo pipefail

log() {
    echo "INFO: $1"
}

warn () {
    echo "WARNING: $1"
}

fail () {
    echo "ERROR: $1"
    exit 1
}

cd "$(dirname "$0")"

rm -f "./tailscale-ecm-install.run"

BASE_URL="https://pkgs.tailscale.com/stable"
TAILSCALE_BIN="./tailscale_arm64"
log "Fetching latest tailscale ARM64 version..."
LATEST=$(curl -fsSL --connect-timeout 5 "${BASE_URL}/?v=latest" | grep -oE 'tailscale_[0-9.]+_arm64\.tgz' | head -n 1)
LATEST_VER=$(echo "$LATEST" | cut -d "_" -f 2)
log "Latest is $LATEST"
DOWNLOAD="false"
if [[ ! -d "$TAILSCALE_BIN" || -z "$(ls -A -- "$TAILSCALE_BIN")" ]]; then
    log "No existing local copy of tailscale ARM64 binaries, will download $LATEST"
    DOWNLOAD="true"
else
    LOCAL_VER=$(strings "$TAILSCALE_BIN/tailscale" | grep -oE "tailscale\.com[[:space:]]*v[0-9]{1,}\.[0-9]{1,}\.[0-9]{1,}" | head -n 1 | sed 's/.*v//')
    if [[ "$LOCAL_VER" == "$LATEST_VER" ]]; then
        log "Cached tailscale verison already latest, skipping download"
    else
        DOWNLOAD="true"
    fi
fi

DEST="./tailscale_bin_latest.tar.gz"
PAYLOAD="./tailscale-ecm-install.tar.gz"

cleanup() {
    log "Cleaning up temporary files"
    rm -rf ./extracted "$DEST" "$PAYLOAD"
}
trap cleanup EXIT

if [[ "$DOWNLOAD" == "true" ]] ; then
    log "Downloading $LATEST..."
    curl -fsSL --connect-timeout 5 "${BASE_URL}/${LATEST}" -o "$DEST"
    mkdir -p ./extracted
    log "Extracting tailscale tarball..."
    tar xzf "$DEST" -C "./extracted"
    EXTRACTED_DIR=$(find ./extracted -mindepth 1 -maxdepth 1 -type d | head -n 1)
    if [ -n "$EXTRACTED_DIR" ]; then
        log "Updating $TAILSCALE_BIN to $LATEST_VER"
        rm -rf "$TAILSCALE_BIN"
        mv "$EXTRACTED_DIR" "$TAILSCALE_BIN"
    else
        fail "Extraction failed to produce a directory!"
    fi
fi

log "Creating self-extracting installer..."
tar czf "$PAYLOAD" tailscale_arm64/ tailscale-ecm-install.sh
cat header.sh "$PAYLOAD" > tailscale-ecm-install.run
chmod +x tailscale-ecm-install.run
log "Created tailscale-ecm-install.run with tailscale $LATEST_VER"