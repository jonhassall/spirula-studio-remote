# New VM setup

Run this on a fresh Ubuntu VM from an account with `sudo` access. Docker,
NVIDIA drivers, and NVIDIA Container Toolkit should already be installed and
configured. This updates Ubuntu packages, creates `dockeruser`, clones this
public repository, configures the GUI login, builds the image, and starts it.

```bash
sudo apt-get update
sudo apt-get upgrade -y
sudo apt-get install -y git
sudo apt-get install -y btop nvtop vnstat atop

sudo useradd --create-home --shell /bin/bash --groups docker dockeruser
if mountpoint -q /ephemeral; then
  sudo install -d -o dockeruser -g dockeruser -m 2770 /ephemeral/documents_mapped
fi

sudo -u dockeruser -H bash <<'SETUP'
set -e
git clone https://github.com/jonhassall/spirula-studio-remote.git "$HOME/spirula-studio-remote"
DATA_DIR="$HOME/documents_mapped"
if mountpoint -q /ephemeral; then
  DATA_DIR=/ephemeral/documents_mapped
fi
mkdir -p "$DATA_DIR"
chmod 2770 "$DATA_DIR"
cd "$HOME/spirula-studio-remote"

DATA_GID="$(stat -c '%g' "$DATA_DIR")"
RENDER_GID="$(getent group render | cut -d: -f3)"
RENDER_GID="${RENDER_GID:-992}"
cat > .env <<EOF
GUI_USERNAME=spirula
GUI_PASSWORD=potato123
GUI_PUBLIC_PORT=127.0.0.1:8080
SPIRULA_DATA_DIR=$DATA_DIR
SPIRULA_DATA_GID=$DATA_GID
RENDER_GID=$RENDER_GID
VIDEO_PORT=DFP
EOF

docker compose build --pull
docker compose up -d
docker compose ps
SETUP
```

`GUI_PUBLIC_PORT` defaults to `127.0.0.1:8080`, keeping the GUI on the VM's
localhost at port 8080. From your own computer, open an SSH tunnel (replace
`VM_USER` and `VM_HOST` with your VM SSH login):

```bash
ssh -L 8080:localhost:8080 VM_USER@VM_HOST
```

Then browse to **https://localhost:8080** and sign in with username `spirula`
and password `potato123`. The browser will show a warning because the GUI uses
a self-signed HTTPS certificate. Put datasets in
`/home/dockeruser/documents_mapped`; that directory is mounted in the desktop at
`/home/ubuntu/Documents/documents_mapped` and is linked from the desktop and
Dolphin Places. The host directory is group-writable with its setgid bit set,
and the desktop user joins the group configured by `SPIRULA_DATA_GID`. The
container also repairs ownership and permissions on `/home/ubuntu/Documents`
at every start, including when it reuses a persistent home volume, so the
desktop user can create files there as well as inside `documents_mapped`. For
other host directories, ensure that group has write and execute permission and
that files the desktop must edit are group-writable. When `/ephemeral` is
mounted, the setup uses `/ephemeral/documents_mapped` directly so datasets use
that disk; otherwise it uses `/home/dockeruser/documents_mapped`. If changing
`SPIRULA_DATA_DIR` on an existing install, set it to the canonical directory
path and recreate the GUI container so Docker attaches the new location. A
symlink changed after container creation leaves the existing bind mount on its
old directory.
