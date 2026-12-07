#!/bin/sh
set -eu

# A persistent home volume can retain a root-owned Documents directory from
# the base image. Repair only this directory; the datasets bind mount keeps
# its host-managed ownership and permissions.
documents=/home/ubuntu/Documents
sudo-root mkdir -p "$documents"
sudo-root chown 1000:1000 "$documents"
sudo-root chmod 2770 "$documents"

exec /etc/container-entrypoint.sh "$@"
