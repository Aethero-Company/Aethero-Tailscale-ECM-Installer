# Tailscale installer for ECM-OS

Builds a single `.run` file that installs [Tailscale](https://tailscale.com) on an ECM running ECM-OS. The ECM-OS rootfs is read-only, so everything is installed under `/data`.

The Tailscale ARM64 binaries are bundled in the `.run`, so the ECM doesn't need internet access to install. It does need it to sign in.

## Build

On a Linux host with internet access, `curl` and `strings` (from `binutils`):

```sh
./make_installer.sh
```

This downloads the latest stable Tailscale ARM64 release and creates `tailscale-ecm-install.run`. The binaries are kept in `tailscale_arm64/`, so later builds only download when there is a new release.

## Install

The ECM needs an ECM-OS image that includes the `aethero-systemd-extend` service.

1. Copy the installer to the ECM:

   ```sh
   scp tailscale-ecm-install.run <user>@<ecm-ip>:/data/
   ```

2. On the ECM, run it as root:

   ```sh
   sudo bash /data/tailscale-ecm-install.run
   ```

3. Sign in, then open the link it prints:

   ```sh
   sudo /data/tailscale/tailscale up
   ```

4. Check that it's connected:

   ```sh
   systemctl status tailscaled
   sudo /data/tailscale/tailscale status
   ```

If the ECM is online, the installer checks for a newer stable release and installs that instead of the bundled one. Otherwise it installs the bundled version.

## Upgrade

Build a new `.run` and install it the same way. The ECM stays signed in. Tailscale restarts during the upgrade, so an SSH session over Tailscale will drop briefly.

Upgrading resets `/data/tailscale/service/defaults/tailscaled`. If you changed it, back it up first.

## Uninstall

```sh
sudo bash /data/tailscale-ecm-install.run uninstall
```

This stops Tailscale and deletes `/data/tailscale`, including the ECM's Tailscale login. Don't run it over a Tailscale connection. Remove the device from the Tailscale admin console separately.

## Commands

| Command | Action |
|---|---|
| `tailscale-ecm-install.run` | Install or upgrade |
| `tailscale-ecm-install.run version` | Print the bundled Tailscale version |
| `tailscale-ecm-install.run uninstall` | Remove Tailscale from the ECM |

All of them need root.

## Configuration

To change the UDP port (default `41641`) or pass extra `tailscaled` flags, edit `PORT` or `FLAGS` in `/data/tailscale/service/defaults/tailscaled`, then restart:

```sh
sudo systemctl restart tailscaled
```

## Installed files

| Path on the ECM | Contents |
|---|---|
| `/data/tailscale/tailscale` | CLI |
| `/data/tailscale/service/tailscaled` | Daemon |
| `/data/tailscale/service/defaults/tailscaled` | Port and extra flags |
| `/data/tailscale/service/` | Login and other daemon state |
| `/data/etc/systemd/system/tailscaled.service` | systemd unit |

## Troubleshooting

View the daemon logs:

```sh
journalctl -u tailscaled -b
```

If the logs show `read-only file system` errors for `/etc/resolv.conf`, turn off Tailscale DNS:

```sh
sudo /data/tailscale/tailscale set --accept-dns=false
```
