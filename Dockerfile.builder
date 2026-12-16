FROM ubuntu:24.04

ARG BUILDER_UID=1001
ARG BUILDER_GID=1001
ENV DEBIAN_FRONTEND=noninteractive

RUN apt-get update && apt-get install -y --no-install-recommends \
    build-essential bzip2 ca-certificates ccache clang llvm lld curl file flex bison \
    g++ gawk gettext git gosu libelf-dev libncurses-dev libssl-dev openssl \
    patch python3 python3-setuptools rsync swig time unzip wget xz-utils \
    zlib1g-dev zstd \
    && if [ "$(dpkg --print-architecture)" = "amd64" ]; then \
         apt-get install -y --no-install-recommends gcc-multilib g++-multilib; \
       fi \
    && rm -rf /var/lib/apt/lists/*

# OpenWrt forbids running make as root; create an unprivileged build user matching host UID/GID when possible.
RUN if ! getent group "$BUILDER_GID" >/dev/null 2>&1; then \
      groupadd -g "$BUILDER_GID" builder; \
    fi \
    && BUILDER_GRP="$(getent group "$BUILDER_GID" | cut -d: -f1)" \
    && if getent passwd "$BUILDER_UID" >/dev/null 2>&1; then \
         EXISTING_USER="$(getent passwd "$BUILDER_UID" | cut -d: -f1)"; \
         usermod -l builder -d /home/builder -m -s /bin/bash "$EXISTING_USER" || true; \
       else \
         useradd -m -u "$BUILDER_UID" -g "$BUILDER_GRP" -s /bin/bash builder; \
       fi \
    && mkdir -p /work /out /ccache \
    && chown -R builder:"$BUILDER_GRP" /work /out /ccache

RUN printf '%s\n' \
    '#!/bin/sh' \
    'set -eu' \
    'chown builder /work /ccache 2>/dev/null || true' \
    'if [ -f /run/secrets/private-key.pem ]; then' \
    '  umask 077' \
    '  cp -f /run/secrets/private-key.pem /tmp/.ark-sign.pem' \
    '  chown builder /tmp/.ark-sign.pem' \
    '  chmod 600 /tmp/.ark-sign.pem' \
    '  export ARK_SIGN_PRIV_KEY=/tmp/.ark-sign.pem' \
    'fi' \
    'umask 022' \
    'exec gosu builder "$@"' \
    > /usr/local/bin/ark-entrypoint.sh \
    && chmod 0755 /usr/local/bin/ark-entrypoint.sh

WORKDIR /work
ENV CCACHE_DIR=/ccache
ENV FORCE_UNSAFE_CONFIGURE=0
ENTRYPOINT ["/usr/local/bin/ark-entrypoint.sh"]
