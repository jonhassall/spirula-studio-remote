# Spirula Studio GUI in your browser (NVIDIA / Ubuntu / Docker)

This is an **experimental, untested-on-your-hardware** image that downloads a
version-pinned Spirula Studio Linux Vulkan release from
[the official GitHub releases](https://github.com/harry7557558/spirula-studio/releases)
and runs it within the Selkies GLX Desktop image. The release archive SHA-256
is checked during the build.

It is separate from your existing Spirula CLI container. It does not copy
oblaQ's custom COLMAP binary or the original image's SSH setup. Spirula's
native Vulkan tools and the GUI are included in the Spirula binary; FFmpeg is
installed for input video processing.

The image also includes [Splat Repair](https://github.com/NicolasDrum/splat-repair),
an editor for repairing Gaussian splats. The image includes its Deep Fill
dependencies and CUDA toolkit. Upstream does not currently test Linux, so
operation in this desktop is experimental.

The desktop also includes the official [Rclone UI](https://github.com/rclone/rclone-ui)
for managing cloud remotes and transfers. It is pinned to v3.7.7 and its
official Linux package SHA-256 is checked during the build; apt installs the
package's declared runtime dependencies.

## Requirements

- Ubuntu NVIDIA host with recent NVIDIA graphics-capable driver.
- NVIDIA Container Toolkit configured for Docker (Selkies requires v1.20.1+).
- NVIDIA graphics/Vulkan access, not just `nvidia-smi` compute support.
- GPU not already owned by another X server. If you are running CLI training
  on the same GPU, VRAM may be insufficient to run the GUI concurrently.
- If you're using a cloud provider, it must expose NVIDIA graphics/display
  driver capabilities. Some headless compute instances cannot run GPU Xorg.

## Setup on the Docker host

```bash
cp .env.example .env
nano .env
```

Set `SPIRULA_DATA_DIR` to an **absolute host path** where the current Docker
container's datasets live. Set a strong `GUI_PASSWORD` and, if desired, change
`GUI_USERNAME` (defaults to `spirula`). To expose the GUI publicly, uncomment
`GUI_PUBLIC_PORT=6767`; this binds host port 6767 on all network interfaces to
the GUI's container port 8080. Leave it commented for localhost-only access.
The Compose file defaults `RENDER_GID` to `992`; if `getent group render` on
the Docker host reports a different numeric ID, set `RENDER_GID` in `.env` to
that ID so the desktop can access the GPU render device.
Set `SPIRULA_DATA_GID` to the numeric group ID that owns `SPIRULA_DATA_DIR`
(`stat -c %g /path/to/your/data` on the host). This lets the Ubuntu desktop
user write to the mounted `Documents/documents_mapped` directory without
changing its owner. The host directory's group must have write and execute
permission, and files you need to edit must be group-writable. The mounted
folder is also linked from the desktop and Dolphin Places when the desktop
session starts.
Then:

```bash
docker compose build --pull
docker compose up -d
docker compose logs -f spirula-gui
```

The first start can take longer while Selkies fetches matching NVIDIA Xorg
modules. Container build also needs to pull the CLI image and Selkies image.

## Connect securely

By default, connect from your laptop through SSH:

```bash
ssh -L 8080:localhost:8080 user@your-ubuntu-server
```

Browse to **https://localhost:8080**. HTTPS uses a self-signed certificate by
default, so there will be a trust warning. Log in with `GUI_USERNAME` (default
`spirula`) and the `GUI_PASSWORD` value from `.env`. Double-click **Spirula Studio**, or open a
terminal in the remote desktop and run:

```bash
spirula
```

Open a dataset under `~/Documents/documents_mapped` and use the **Batch** screen
to create a visual queue.

To edit a splat, double-click **Splat Repair** on the desktop or run
`splat-repair` in a terminal. Open and save files under
`~/Documents/documents_mapped` to use the mounted dataset directory. The editor
requires working WebGPU support in the remote desktop. Electron runs with its
Chromium sandbox disabled in this container. The shortcuts are added at desktop
login, including when an existing home volume is reused. If needed, run
`install-splat-repair-shortcut` in the remote desktop terminal to add them
immediately.

To manage cloud storage, open **Rclone UI** from the desktop or application
menu. Its Rclone configuration is stored in
`~/.local/share/com.rclone.ui/configs/default/rclone.conf` in the persistent
`spirula_gui_home` volume, so configured remotes remain available after
rebuilding or recreating the container. The app launcher uses a restrictive
file creation mask, the configuration directories are mode 700, and an
existing `rclone.conf` is set to mode 600 by the login shortcut installer. The
app runs as the desktop user and can browse the existing
`~/Documents/documents_mapped` directory for local transfer operations.

Deep Fill requires a compatible NVIDIA GPU and driver. On first use gsplat
compiles its CUDA extension, and the inpainting model may need to download
weights; allow extra time and network access. The image and build are much
larger because they include PyTorch and the CUDA toolkit.

The optional `GUI_PUBLIC_PORT` setting publishes the GUI on all host network
interfaces. Only enable it when the host firewall and network access controls
are configured appropriately; otherwise use SSH forwarding or a
HTTPS-authenticated reverse proxy.

## Diagnostics

```bash
docker compose exec spirula-gui nvidia-smi
docker compose exec spirula-gui vulkaninfo --summary
docker compose exec spirula-gui glxinfo -B
docker compose exec spirula-gui spirula --help
```

If `glxinfo` is not installed, the optional diagnostic package is `mesa-utils`.
If the GUI refuses to open, inspect `docker compose logs spirula-gui` and
try `VIDEO_PORT=none` in `.env` for headless datacenter GPUs, then recreate:

```bash
docker compose up -d --force-recreate
```

If this still fails, check that the host driver includes graphics libraries
(not just the NVIDIA headless compute components). This setup has not been
verified with your specific GPU model and cloud-provider configuration.

## Relevant upstream docs

- Spirula: https://github.com/harry7557558/spirula-studio
- Existing image: https://github.com/ftalijic/SpirulaStudio
- Selkies GLX: https://github.com/selkies-project/docker-selkies-glx-desktop
- Splat Repair: https://github.com/NicolasDrum/splat-repair

## Update Spirula Studio and keep your files

The Dockerfile pins Spirula Studio to v2026.11.27 and verifies its official
Linux Vulkan archive checksum. This avoids relying on the older
`dakord/spirula-studio:latest` image. To update later, change `SPIRULA_VERSION`
and `SPIRULA_SHA256` in the Dockerfile to the new release and its matching
archive checksum, then rebuild and recreate the GUI container:

```bash
docker compose build --pull spirula-gui
docker compose up -d --force-recreate --no-deps spirula-gui
```

Rclone UI is pinned separately with `RCLONE_UI_VERSION` and
`RCLONE_UI_SHA256` in the Dockerfile. Update both together to use another
official release.

These commands keep the `spirula_gui_home` volume and the host directory
mounted at `~/Documents/documents_mapped`. They do not remove either volume or
its files. The desktop shortcuts are refreshed at login, including when the
existing home volume is reused.
