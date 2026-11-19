# syntax=docker/dockerfile:1
# Reuse the pinned Spirula Vulkan executable from the user's current image.
FROM dakord/spirula-studio:latest AS spirula-source

# NVIDIA OpenGL + Vulkan desktop with browser streaming.
FROM ghcr.io/selkies-project/selkies-glx-desktop:26.04

USER 0
SHELL ["/bin/sh", "-c"]

COPY --from=spirula-source /opt/spirula /opt/spirula

# Runtime libraries for the prebuilt Vulkan GUI, and FFmpeg for video input.
RUN apt-get update \
 && apt-get install --no-install-recommends -y \
      libvulkan1 libopengl0 libgl1 libglx0 libegl1 libgomp1 ffmpeg \
 && rm -rf /var/lib/apt/lists/* \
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
      > /home/ubuntu/Desktop/Spirula-Studio.desktop \
 && chmod +x /home/ubuntu/Desktop/Spirula-Studio.desktop \
 && chown -R 1000:1000 /home/ubuntu/Desktop

ENV NVIDIA_DRIVER_CAPABILITIES=all

# IMPORTANT: Keep the base image's Selkies startup / services.
USER 1000
