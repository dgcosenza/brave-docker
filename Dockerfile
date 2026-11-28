# syntax=docker/dockerfile:1.7

ARG DEBIAN_BASE=debian:13.8-slim@sha256:8aa5a7bf5a1955bddbe7d74fcdd0b91ab30e74362a8b73af672b0481b35b44a0
ARG BRAVE_VERSION=1.100.59
ARG NOVNC_VERSION=1.7.0
ARG NOVNC_SHA256=b1003a11b6e6e8d8f7f5e5586daae7f8ca651d8aee0aa155ff9ac841c48f52c6

FROM ${DEBIAN_BASE} AS runtime
SHELL ["/bin/bash", "-o", "pipefail", "-c"]

ARG TARGETARCH
ARG BRAVE_VERSION
ARG NOVNC_VERSION
ARG NOVNC_SHA256


ARG BUILD_DATE=unknown
ARG IMAGE_REVISION=""
ARG IMAGE_SOURCE="https://github.com/dgcosenza/brave-docker"
ARG DEBIAN_FRONTEND=noninteractive

LABEL org.opencontainers.image.title="Brave Browser Web Desktop (Debian 13)" \
      org.opencontainers.image.description="Hardened multi-arch Debian 13 (trixie-slim) web-accessible Brave Browser desktop using TigerVNC, noVNC, and HTTPS NGINX proxy, maintained by Daniel G. Cosenza from FNX Labs." \
      org.opencontainers.image.url="https://hub.docker.com/r/dgcosenza/brave" \
      org.opencontainers.image.source="${IMAGE_SOURCE}" \
      org.opencontainers.image.documentation="${IMAGE_SOURCE}#readme" \
      org.opencontainers.image.version="${BRAVE_VERSION}" \
      org.opencontainers.image.revision="${IMAGE_REVISION}" \
      org.opencontainers.image.created="${BUILD_DATE}" \
      org.opencontainers.image.licenses="MPL-2.0 AND MIT" \
      org.opencontainers.image.vendor="Daniel G. Cosenza from FNX Labs" \
      org.opencontainers.image.authors="Daniel G. Cosenza from FNX Labs" \
      io.github.dgcosenza.brave.upstream_version="${BRAVE_VERSION}"

RUN set -eux; \
    apt-get update; \
    apt-get -y upgrade; \
    apt-get install -y --no-install-recommends \
      apache2-utils ca-certificates curl dbus-x11 fonts-noto-color-emoji \
      fonts-noto-core libegl1 libgl1-mesa-dri mesa-va-drivers \
      nginx-light openbox openssl passwd procps tigervnc-standalone-server \
      tini tzdata util-linux websockify xclip xdg-utils; \
    curl -fsSLo /tmp/novnc.tar.gz \
      "https://github.com/novnc/noVNC/archive/refs/tags/v${NOVNC_VERSION}.tar.gz"; \
    echo "${NOVNC_SHA256}  /tmp/novnc.tar.gz" | sha256sum -c -; \
    mkdir -p /tmp/novnc-src /usr/share/novnc; \
    tar -xzf /tmp/novnc.tar.gz --strip-components=1 -C /tmp/novnc-src; \
    cp -a /tmp/novnc-src/app /tmp/novnc-src/core /tmp/novnc-src/vendor \
      /tmp/novnc-src/vnc.html /tmp/novnc-src/vnc_lite.html /tmp/novnc-src/LICENSE.txt \
      /usr/share/novnc/; \
    rm -rf /tmp/novnc.tar.gz /tmp/novnc-src; \
    apt-get install -y --no-install-recommends \
      libasound2t64 libatk1.0-0t64 libatk-bridge2.0-0t64 libcups2t64 libdrm2 \
      libgbm1 libgtk-3-0t64 libnspr4 libnss3 libxcomposite1 libxdamage1 \
      libxfixes3 libxkbcommon0 libxrandr2 libxshmfence1 unzip; \
    BRAVE_ZIP="brave-browser-${BRAVE_VERSION}-linux-${TARGETARCH}.zip"; \
    curl -fsSLo /tmp/brave.zip "https://github.com/brave/brave-browser/releases/download/v${BRAVE_VERSION}/${BRAVE_ZIP}"; \
    curl -fsSLo /tmp/brave.zip.sha256 "https://github.com/brave/brave-browser/releases/download/v${BRAVE_VERSION}/${BRAVE_ZIP}.sha256"; \
    EXPECTED_SHA="$(awk '{print $1}' /tmp/brave.zip.sha256)"; \
    echo "${EXPECTED_SHA}  /tmp/brave.zip" | sha256sum -c -; \
    mkdir -p /opt/brave; \
    unzip -q /tmp/brave.zip -d /opt/brave; \
    rm -f /tmp/brave.zip /tmp/brave.zip.sha256; \
    ln -sf /opt/brave/brave-browser /usr/local/bin/brave-browser; \
    ln -sf /opt/brave/brave /usr/local/bin/brave; \
    groupadd --gid 1000 abc; \
    useradd --uid 1000 --gid 1000 --create-home --home-dir /config \
      --shell /bin/bash --comment 'Brave Browser desktop user' abc; \
    mkdir -p /defaults /config  /run/firefox-web /var/log/nginx /var/lib/nginx; \
    chown -R abc:abc /config  /run/firefox-web /var/log/nginx /var/lib/nginx; \
    apt-get clean; \
    rm -rf /var/lib/apt/lists/* /tmp/* /var/tmp/*

COPY defaults/ /defaults/
COPY --chmod=0755 scripts/docker-entrypoint.sh /usr/local/bin/docker-entrypoint.sh

ENV PUID=1000 \
    PGID=1000 \
    TZ=Etc/UTC \
    HOME=/config \
    DISPLAY=:1 \
    TITLE="Brave Browser" \
    SCREEN_WIDTH=1440 \
    SCREEN_HEIGHT=900 \
    SCREEN_DEPTH=24 \
    PATH="/usr/local/sbin:/usr/local/bin:/usr/sbin:/usr/bin:/sbin:/bin:/usr/games"

EXPOSE 3000 3001
VOLUME ["/config"]

HEALTHCHECK --interval=30s --timeout=10s --start-period=60s --retries=3 \
    CMD ["sh", "-c", "curl -sk -o /dev/null -w '%{http_code}' --max-time 5 https://127.0.0.1:3001/ | grep -qE '^(200|301|302|401)$'"]

ENTRYPOINT ["/usr/bin/tini", "--", "/usr/local/bin/docker-entrypoint.sh"]
