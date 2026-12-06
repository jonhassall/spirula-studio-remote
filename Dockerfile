# syntax=docker/dockerfile:1
# Pin to the latest official Spirula Studio Linux Vulkan release.
FROM debian:bookworm-slim AS spirula-source
ARG SPIRULA_VERSION=2026.11.27
ARG SPIRULA_SHA256=83c15a7e660f583a017f7203f1ae9a1368130f0b807c3764db0bcb7afe74e348
RUN apt-get update \
 && apt-get install --no-install-recommends -y ca-certificates curl unzip \
 && rm -rf /var/lib/apt/lists/* \
 && curl -fsSL "https://github.com/harry7557558/spirula-studio/releases/download/v${SPIRULA_VERSION}/spirula-${SPIRULA_VERSION}-ubuntu-vulkan-x86_64.zip" -o /tmp/spirula.zip \
 && echo "${SPIRULA_SHA256}  /tmp/spirula.zip" | sha256sum -c - \
 && mkdir -p /opt/spirula \
 && unzip -q /tmp/spirula.zip -d /opt/spirula \
 && chmod +x /opt/spirula/spirula \
 && printf 'v%s\n' "${SPIRULA_VERSION}" > /opt/spirula/VERSION \
 && rm /tmp/spirula.zip

FROM node:22-bookworm-slim AS node-source
FROM nvidia/cuda:12.8.1-devel-ubuntu24.04 AS cuda-source
FROM python:3.12-slim-bookworm AS splat-repair-build
COPY --from=node-source /usr/local/ /usr/local/
RUN apt-get update && apt-get install --no-install-recommends -y git ca-certificates \
      libnss3 libnspr4 libatk1.0-0 libatk-bridge2.0-0 libatspi2.0-0 \
      libcups2 libdrm2 libxkbcommon0 libxcomposite1 libxdamage1 \
      libxfixes3 libxrandr2 libgbm1 libasound2 libgtk-3-0 \
 && rm -rf /var/lib/apt/lists/* \
 && git clone --depth 1 https://github.com/NicolasDrum/splat-repair.git /opt/splat-repair \
 && python3.12 -m venv /opt/splat-repair/core/.venv \
 && /opt/splat-repair/core/.venv/bin/pip install --no-cache-dir -r /opt/splat-repair/core/requirements.txt \
 && /opt/splat-repair/core/.venv/bin/pip install --no-cache-dir torch==2.9.1 torchvision==0.24.1 --index-url https://download.pytorch.org/whl/cu128 \
 && /opt/splat-repair/core/.venv/bin/pip install --no-cache-dir ninja packaging jaxtyping rich typing_extensions gsplat==1.5.3 pillow opencv-python-headless fire \
 && /opt/splat-repair/core/.venv/bin/pip install --no-cache-dir --no-deps simple-lama-inpainting==0.1.2 \
 && /opt/splat-repair/core/.venv/bin/python -c 'import torch, gsplat, simple_lama_inpainting; assert torch.version.cuda == "12.8"' \
 && cd /opt/splat-repair/app \
 && npm ci \
 && npx electron --no-sandbox --version \
 && npm run build

# NVIDIA OpenGL + Vulkan desktop with browser streaming.
FROM ghcr.io/selkies-project/selkies-glx-desktop:26.04

ARG RCLONE_UI_VERSION=3.7.7
ARG RCLONE_UI_SHA256=11b26fdcc456586e02eaa8ba1c0f2d448b9fffc4ed0c7bbc9b43e6c8cd580f27

USER 0
SHELL ["/bin/sh", "-c"]

COPY --from=spirula-source /opt/spirula /opt/spirula
COPY --from=splat-repair-build /usr/local/ /usr/local/
COPY --from=splat-repair-build /opt/splat-repair /opt/splat-repair
COPY --from=cuda-source /usr/local/cuda-12.8 /usr/local/cuda-12.8

# Runtime libraries for the prebuilt Vulkan GUI, and FFmpeg for video input.
RUN apt-get update \
 && apt-get install --no-install-recommends -y \
      libvulkan1 libopengl0 libgl1 libglx0 libegl1 libgomp1 ffmpeg \
      libnss3 libnspr4 libatk1.0-0 libatk-bridge2.0-0 libatspi2.0-0 \
      libcups2 libdrm2 libxkbcommon0 libxcomposite1 libxdamage1 \
      libxfixes3 libxrandr2 libgbm1 libasound2t64 libgtk-3-0 \
      gcc-13 g++-13 curl \
 && rm -rf /var/lib/apt/lists/* \
 && mkdir -p /opt/rclone-ui \
 && curl -fsSL "https://github.com/rclone/rclone-ui/releases/download/v${RCLONE_UI_VERSION}/Rclone.UI_amd64.AppImage" -o /tmp/rclone-ui.AppImage \
 && echo "${RCLONE_UI_SHA256}  /tmp/rclone-ui.AppImage" | sha256sum -c - \
 && chmod +x /tmp/rclone-ui.AppImage \
 && cd /opt/rclone-ui \
 && /tmp/rclone-ui.AppImage --appimage-extract \
 && mv squashfs-root app \
 && chmod -R a+rX /opt/rclone-ui/app \
 && rm /tmp/rclone-ui.AppImage \
 && cd / \
 && ln -s /opt/spirula/spirula /usr/local/bin/spirula \
 && ldd /opt/spirula/spirula > /tmp/spirula-ldd.txt \
 && cat /tmp/spirula-ldd.txt \
 && ! grep -q 'not found' /tmp/spirula-ldd.txt \
 && mkdir -p /home/ubuntu/Desktop \
 && printf '%s\n' \
      '[Desktop Entry]' \
      'Type=Application' \
      'Name=Spirula Studio' \
      'Comment=3D Gaussian Splatting GUI' \
      'Exec=/usr/local/bin/spirula' \
      'Terminal=false' \
      'Categories=Graphics;' \
      > /usr/share/applications/spirula-studio.desktop \
 && printf '%s\n' \
      '#!/bin/sh' \
      'cd /opt/splat-repair/app || exit 1' \
      'exec ./node_modules/.bin/electron . --no-sandbox "$@"' \
      > /usr/local/bin/splat-repair \
 && printf '%s\n' \
      '[Desktop Entry]' \
      'Type=Application' \
      'Name=Splat Repair' \
      'Comment=Gaussian splat editor' \
      'Exec=/usr/local/bin/splat-repair' \
      'Terminal=false' \
      'Categories=Graphics;' \
      > /usr/share/applications/splat-repair.desktop \
 && printf '%s\n' \
      '#!/bin/sh' \
      'umask 077' \
      'exec /opt/rclone-ui/app/AppRun "$@"' \
      > /usr/local/bin/rclone-ui \
 && printf '%s\n' \
      '[Desktop Entry]' \
      'Type=Application' \
      'Name=Rclone UI' \
      'Comment=Manage cloud storage remotes and transfers' \
      'Exec=/usr/local/bin/rclone-ui' \
      'Terminal=false' \
      'Categories=Network;FileTransfer;' \
      > /usr/share/applications/rclone-ui.desktop \
 && cp /usr/share/applications/spirula-studio.desktop /home/ubuntu/Desktop/Spirula-Studio.desktop \
 && cp /usr/share/applications/splat-repair.desktop /home/ubuntu/Desktop/Splat-Repair.desktop \
 && cp /usr/share/applications/rclone-ui.desktop /home/ubuntu/Desktop/Rclone-UI.desktop \
 && mkdir -p /etc/xdg/autostart \
 && printf '%s\n' \
      '[Desktop Entry]' \
      'Type=Application' \
      'Name=Install desktop shortcuts' \
      'Exec=/usr/local/bin/install-splat-repair-shortcut' \
      'Terminal=false' \
      'NoDisplay=true' \
      > /etc/xdg/autostart/splat-repair-shortcut.desktop \
 && chmod +x /usr/local/bin/splat-repair /usr/local/bin/rclone-ui /home/ubuntu/Desktop/*.desktop \
 && chown -R 1000:1000 /home/ubuntu/Desktop

RUN cat > /usr/local/bin/install-splat-repair-shortcut <<'EOF'
#!/bin/sh
set -eu

target=/home/ubuntu/Documents/documents_mapped
shortcut="$HOME/Desktop/documents_mapped"
places="$HOME/.local/share/user-places.xbel"
href=file:///home/ubuntu/Documents/documents_mapped

mkdir -p "$HOME/Desktop" "$HOME/.local/share"
app_config_dir="$HOME/.local/share/com.rclone.ui"
rclone_config_dir="$app_config_dir/configs/default"
mkdir -p "$rclone_config_dir"
chmod 700 "$app_config_dir" "$app_config_dir/configs" "$rclone_config_dir"
if [ -f "$rclone_config_dir/rclone.conf" ]; then
    chmod 600 "$rclone_config_dir/rclone.conf"
fi
cp /usr/share/applications/spirula-studio.desktop "$HOME/Desktop/Spirula-Studio.desktop"
cp /usr/share/applications/splat-repair.desktop "$HOME/Desktop/Splat-Repair.desktop"
cp /usr/share/applications/rclone-ui.desktop "$HOME/Desktop/Rclone-UI.desktop"
chmod +x "$HOME/Desktop/Spirula-Studio.desktop" "$HOME/Desktop/Splat-Repair.desktop" "$HOME/Desktop/Rclone-UI.desktop"

if [ -L "$shortcut" ]; then
    if [ "$(readlink "$shortcut")" != "$target" ]; then
        ln -sfn "$target" "$shortcut"
    fi
elif [ ! -e "$shortcut" ]; then
    ln -s "$target" "$shortcut"
fi

if [ ! -f "$places" ]; then
    cat > "$places" <<'XBEL'
<?xml version="1.0" encoding="UTF-8"?>
<xbel version="1.0">
  <bookmark href="file:///home/ubuntu/Documents/documents_mapped"><title>documents_mapped</title></bookmark>
</xbel>
XBEL
elif ! grep -Fq "$href" "$places" && grep -q '</xbel>' "$places"; then
    sed -i '\|</xbel>|i\  <bookmark href="file:///home/ubuntu/Documents/documents_mapped"><title>documents_mapped</title></bookmark>' "$places"
fi
EOF
RUN chmod +x /usr/local/bin/install-splat-repair-shortcut

# Electron may install its binary on first launch if the build-stage binary
# was not included by the upstream package. Let the desktop user populate only
# Electron's own distribution directory under the otherwise root-owned app.
RUN chown -R 1000:1000 /opt/splat-repair/app/node_modules/electron

ENV NVIDIA_DRIVER_CAPABILITIES=all \
    CUDA_HOME=/usr/local/cuda-12.8 \
    CC=gcc-13 \
    CXX=g++-13 \
    PATH=/usr/local/cuda-12.8/bin:$PATH

# IMPORTANT: Keep the base image's Selkies startup / services.
USER 1000
