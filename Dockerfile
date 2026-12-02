ARG BASE_IMAGE_TAG=trixie

FROM buildpack-deps:${BASE_IMAGE_TAG}

ARG TARGETARCH
ARG BASE_IMAGE_TAG
ARG NODE_VERSION=24
# renovate: datasource=github-releases depName=mikefarah/yq
ARG YQ_VERSION=v4.54.3
# renovate: datasource=gitea-releases depName=gitea/tea extractVersion=^v(?<version>.+)$
ARG TEA_VERSION=0.16.0
# renovate: datasource=gitea-releases depName=gitea/cli extractVersion=^v(?<version>.+)$
ARG GT_VERSION=2.1.0
ARG ARCH_SUFFIX=${TARGETARCH/amd64/}

ENV DEBIAN_FRONTEND=noninteractive \
    ImageOS=debian${BASE_IMAGE_TAG%%.*}${ARCH_SUFFIX:+-${ARCH_SUFFIX}} \
    IMAGE_OS=debian${BASE_IMAGE_TAG%%.*}${ARCH_SUFFIX:+-${ARCH_SUFFIX}} \
    LSB_RELEASE=${BASE_IMAGE_TAG} \
    AGENT_TOOLSDIRECTORY=/opt/hostedtoolcache \
    RUNNER_TOOL_CACHE=/opt/hostedtoolcache \
    DEPLOYMENT_BASEPATH=/opt/runner \
    USER=root \
    RUNNER_USER=root \
    PIPX_HOME=/opt/pipx \
    PIPX_BIN_DIR=/opt/pipx_bin \
    PATH=/opt/pipx_bin:${PATH}

SHELL ["/bin/bash", "-e", "-o", "pipefail", "-c"]

# Common runner tools, and git, git-lfs and docker from upstream repos, removed again so apt-get update stays fast
RUN echo 'Acquire::Retries "3";' > /etc/apt/apt.conf.d/80-retries \
    && apt-get update \
    && apt-get install -y --no-install-recommends \
    acl \
    apt-transport-https \
    aria2 \
    bind9-dnsutils \
    brotli \
    ca-certificates \
    curl \
    gawk \
    gnupg-agent \
    iproute2 \
    iputils-ping \
    jq \
    less \
    libyaml-0-2 \
    lsb-release \
    lz4 \
    net-tools \
    netcat-openbsd \
    p7zip-full \
    parallel \
    patchelf \
    pigz \
    pipx \
    pkg-config \
    python-is-python3 \
    python3-dev \
    python3-pip \
    python3-venv \
    rsync \
    shellcheck \
    software-properties-common \
    sqlite3 \
    ssh \
    sshpass \
    sudo \
    time \
    tree \
    unzip \
    wget \
    xz-utils \
    zip \
    zstd \
    && . /etc/os-release \
    && add-apt-repository -y -n ppa:git-core/ppa \
    && install -m 0755 -d /etc/apt/keyrings \
    && curl -fsSL https://packagecloud.io/github/git-lfs/gpgkey -o /etc/apt/keyrings/git-lfs.asc \
    && echo "deb [signed-by=/etc/apt/keyrings/git-lfs.asc] https://packagecloud.io/github/git-lfs/debian/ ${VERSION_CODENAME} main" > /etc/apt/sources.list.d/git-lfs.list \
    && curl -fsSL https://download.docker.com/linux/debian/gpg -o /etc/apt/keyrings/docker.asc \
    && echo "deb [arch=${TARGETARCH} signed-by=/etc/apt/keyrings/docker.asc] https://download.docker.com/linux/debian ${VERSION_CODENAME} stable" > /etc/apt/sources.list.d/docker.list \
    && apt-get update \
    && apt-get upgrade -y \
    && apt-get install -y --no-install-recommends \
    containerd.io \
    docker-buildx-plugin \
    docker-ce \
    docker-ce-cli \
    docker-compose-plugin \
    git \
    git-lfs \
    && rm -rf /var/lib/apt/lists/* /etc/apt/sources.list.d/{git-core-*,git-lfs.list,docker.list} /etc/apt/trusted.gpg.d/git-core-* \
    /etc/apt/keyrings/{git-lfs,docker}.asc \
    && git config --system --add safe.directory '*' \
    && { [[ "${BASE_IMAGE_TAG}" == 22.04 ]] || printf '[global]\nbreak-system-packages = true\n' > /etc/pip.conf; } \
    && pipx install yamllint \
    && chmod -R 777 /opt/pipx /opt/pipx_bin \
    && rm -rf ~/.cache

# Node lives in the tool cache for setup-node, hard linked into /usr/local so a shared tool cache volume can't hide it
RUN case "${TARGETARCH}" in \
    amd64) node_arch=x64 ;; \
    arm64) node_arch=arm64 ;; \
    *) echo "unsupported architecture: ${TARGETARCH}" >&2; exit 1 ;; \
    esac \
    && cd /tmp \
    && base_url="https://nodejs.org/dist/latest-v${NODE_VERSION}.x" \
    && curl -fsSLO "${base_url}/SHASUMS256.txt" \
    && tarball="$(grep -oE "node-v[0-9.]+-linux-${node_arch}\.tar\.xz$" SHASUMS256.txt)" \
    && curl -fsSLO "${base_url}/${tarball}" \
    && grep " ${tarball}\$" SHASUMS256.txt | sha256sum -c - \
    && node_version="${tarball#node-v}" \
    && node_version="${node_version%%-*}" \
    && node_dir="/opt/hostedtoolcache/node/${node_version}/${node_arch}" \
    && mkdir -p "${node_dir}" \
    && tar -xJf "${tarball}" -C "${node_dir}" --strip-components=1 --no-same-owner \
    && touch "${node_dir}.complete" \
    && chmod 777 /opt/hostedtoolcache /opt/hostedtoolcache/node \
    && cp -al "${node_dir}/bin" "${node_dir}/include" "${node_dir}/lib" "${node_dir}/share" /usr/local/ \
    && rm "${tarball}" SHASUMS256.txt \
    && node --version

RUN npm install -g yarn \
    && rm -rf ~/.npm \
    && yarn --version

RUN cd /tmp \
    && base_url="https://github.com/mikefarah/yq/releases/download/${YQ_VERSION}" \
    && curl -fsSLO "${base_url}/yq_linux_${TARGETARCH}" \
    && curl -fsSL "${base_url}/checksums-bsd" | grep "^SHA256 (yq_linux_${TARGETARCH})" | sha256sum -c - \
    && install -m 0755 "yq_linux_${TARGETARCH}" /usr/bin/yq \
    && rm "yq_linux_${TARGETARCH}" \
    && yq --version

RUN cd /tmp \
    && base_url="https://dl.gitea.com/tea/${TEA_VERSION}" \
    && binary="tea-${TEA_VERSION}-linux-${TARGETARCH}" \
    && curl -fsSLO "${base_url}/${binary}" \
    && curl -fsSL "${base_url}/${binary}.sha256" | sha256sum -c - \
    && install -m 0755 "${binary}" /usr/local/bin/tea \
    && rm "${binary}" \
    && tea --version

RUN cd /tmp \
    && base_url="https://gitea.com/gitea/cli/releases/download/v${GT_VERSION}" \
    && binary="gitea-cli-${GT_VERSION}-linux-${TARGETARCH}" \
    && curl -fsSLO "${base_url}/${binary}" \
    && curl -fsSL "${base_url}/checksums.txt" | grep -E "  ${binary}$" | sha256sum -c - \
    && install -m 0755 "${binary}" /usr/local/bin/gt \
    && rm "${binary}" \
    && gt --version

RUN mkdir -m 0777 -p /github \
    && mkdir -m 0700 -p ~/.ssh \
    && ssh-keyscan -t rsa,ecdsa,ed25519 github.com ssh.dev.azure.com >> /etc/ssh/ssh_known_hosts

ARG IMAGE_CREATED
ARG IMAGE_VERSION
ARG IMAGE_REVISION

ENV ImageVersion=${IMAGE_VERSION}

LABEL org.opencontainers.image.created="${IMAGE_CREATED}" \
    org.opencontainers.image.authors="Jon Davies" \
    org.opencontainers.image.url="https://github.com/jon-hedgerows/runner-images" \
    org.opencontainers.image.documentation="https://github.com/jon-hedgerows/runner-images/blob/main/README.md" \
    org.opencontainers.image.source="https://github.com/jon-hedgerows/runner-images" \
    org.opencontainers.image.version="${IMAGE_VERSION}" \
    org.opencontainers.image.revision="${IMAGE_REVISION}" \
    org.opencontainers.image.vendor="Jon Davies" \
    org.opencontainers.image.licenses="MIT" \
    org.opencontainers.image.title="Unofficial Gitea Actions runner image" \
    org.opencontainers.image.description="Unofficial docker images used by Gitea runner to run workflows."
