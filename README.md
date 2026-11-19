# Spirula Studio GUI in your browser (NVIDIA / Ubuntu / Docker)

This is an **experimental, untested-on-your-hardware** image that copies the
prebuilt Spirula Vulkan executable out of `dakord/spirula-studio:latest` and
runs it within the Selkies GLX Desktop image.

It is separate from your existing Spirula CLI container. It does not copy
oblaQ's custom COLMAP binary or the original image's SSH setup. Spirula's
native Vulkan tools and the GUI are included in the Spirula binary; FFmpeg is
installed for input video processing.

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
container's datasets live. Set a strong `GUI_PASSWORD`. Then:

```bash
docker compose build
docker compose up -d
docker compose logs -f spirula-gui
```

The first start can take longer while Selkies fetches matching NVIDIA Xorg
modules. Container build also needs to pull the CLI image and Selkies image.

## Connect securely

From your laptop, connect through SSH:

```bash
ssh -L 8080:localhost:8080 user@your-ubuntu-server
```

Browse to **https://localhost:8080**. HTTPS uses a self-signed certificate by
default, so there will be a trust warning. Log in as `ubuntu` with the
`GUI_PASSWORD` value from `.env`. Double-click **Spirula Studio**, or open a
terminal in the remote desktop and run:

```bash
spirula
```

Open a dataset under `/workspace` and use the **Batch** screen to create a
visual queue.

Keep port 8080 bound to 127.0.0.1 as in the supplied Compose file. Do not
publish this GUI directly to the public internet; use SSH forwarding or a
proper HTTPS-authenticated reverse proxy with access controls.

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
