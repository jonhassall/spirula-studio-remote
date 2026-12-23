# Spirula Studio GUI in your browser (NVIDIA / Ubuntu / Docker)

This is an **experimental, untested-on-your-hardware** image that downloads the
latest Spirula Studio Linux Vulkan release from
[the official GitHub releases](https://github.com/harry7557558/spirula-studio/releases)
and runs it within the Selkies GLX Desktop image. The build checks the release
archive against the SHA-256 digest published by GitHub.

It is separate from your existing Spirula CLI container. It does not copy
oblaQ's custom COLMAP binary or the original image's SSH setup. Spirula's
native Vulkan tools and the GUI are included in the Spirula binary; FFmpeg is
installed for input video processing.

The image also includes [Splat Repair](https://github.com/NicolasDrum/splat-repair),
an editor for repairing Gaussian splats. The image includes its Deep Fill
dependencies and CUDA toolkit. Upstream does not currently test Linux, so
operation in this desktop is experimental.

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
session starts. At container startup, the image also makes sure
`/home/ubuntu/Documents` itself is owned by the desktop user and writable.
This is reapplied when an existing `spirula_gui_home` volume is reused.
Set `SPIRULA_DATA_DIR` to the canonical host directory (for example,
`/ephemeral/documents_mapped` when `/ephemeral` is mounted). If you change this
path, recreate the GUI container for Docker to attach the new bind mount;
changing a symlink alone does not retarget an existing container.
Then:

```bash
docker compose build --progress=plain --pull --no-cache spirula-gui && \
  docker compose up -d && \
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
docker compose exec spirula-gui cat /opt/spirula/VERSION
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

Each uncached image build fetches the latest official Spirula Studio release
and verifies its Linux Vulkan archive using the SHA-256 digest published by
GitHub. To update Spirula later, rebuild without cache and recreate the GUI
container:

```bash
docker compose build --progress=plain --pull --no-cache spirula-gui && \
  docker compose up -d --force-recreate --no-deps spirula-gui
```

The build output prints the selected Spirula release. The `&&` keeps the
running container unchanged if the build fails. Confirm the installed release
with `docker compose exec spirula-gui cat /opt/spirula/VERSION`. These commands
keep the `spirula_gui_home` volume and the host directory mounted at
`~/Documents/documents_mapped`; they do not remove either volume or its files.
The desktop shortcuts are refreshed at login, including when the existing home
volume is reused.
