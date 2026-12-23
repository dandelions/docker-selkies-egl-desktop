# This Source Code Form is subject to the terms of the Mozilla Public
# License, v. 2.0. If a copy of the MPL was not distributed with this
# file, You can obtain one at https://mozilla.org/MPL/2.0/.

ARG BASE_IMAGE="ghcr.io/selkies-project/selkies-egl-desktop:26.04"
FROM ${BASE_IMAGE}

USER root
SHELL ["/bin/bash", "-o", "pipefail", "-c"]
ENV DEBIAN_FRONTEND=noninteractive

# Add the applications and Chinese locale to the released Selkies desktop.
# The upstream image already provides Chrome and the complete desktop session.
RUN install -d -m 0755 /etc/apt/keyrings && \
    curl --fail --location https://download.sublimetext.com/sublimehq-pub.gpg \
        -o /etc/apt/keyrings/sublimehq-pub.asc && \
    printf 'Types: deb\nURIs: https://download.sublimetext.com/\nSuites: apt/stable/\nSigned-By: /etc/apt/keyrings/sublimehq-pub.asc\n' \
        > /etc/apt/sources.list.d/sublime-text.sources && \
    apt-get update && \
    apt-get install -y --no-install-recommends \
        curl \
        jq \
        locales \
        fonts-noto-cjk \
        fcitx5 \
        fcitx5-chinese-addons \
        fcitx5-frontend-gtk3 \
        fcitx5-frontend-gtk4 \
        fcitx5-frontend-qt5 \
        fcitx5-frontend-qt6 \
        kde-config-fcitx5 \
        variety \
        flameshot \
        remmina \
        remmina-plugin-rdp \
        remmina-plugin-vnc \
        remmina-plugin-secret \
        sublime-text \
        onboard \
        adb \
        android-sdk-platform-tools-common \
        libfuse2 \
        libxcb-xinerama0 \
        libxcb-icccm4 \
        libxcb-image0 \
        libxcb-keysyms1 \
        libxcb-render-util0 \
        libxcb-shape0 \
        libxkbcommon-x11-0 && \
    locale-gen zh_CN.UTF-8 && \
    update-locale LANG=zh_CN.UTF-8 && \
    mkdir -p /opt/magpie /opt/scrcpy && \
    if [ "$(dpkg --print-architecture)" = "amd64" ]; then \
        SCRCPY_URL="$(curl --fail --location -H 'Accept: application/vnd.github+json' \
            https://api.github.com/repos/Genymobile/scrcpy/releases/latest | \
            jq -r '.assets[] | select(.name | test("scrcpy-linux-x86_64.*\\.tar\\.gz$")) | .browser_download_url' | head -n 1)" && \
        test -n "${SCRCPY_URL}" && \
        curl --fail --location "${SCRCPY_URL}" -o /tmp/scrcpy.tar.gz && \
        tar -xzf /tmp/scrcpy.tar.gz -C /opt/scrcpy --strip-components=1 && \
        ln -s /opt/scrcpy/scrcpy /usr/local/bin/scrcpy && \
        MAGPIE_URL="$(curl --fail --location -H 'Accept: application/vnd.github+json' \
            https://api.github.com/repos/yetone/magpie/releases/latest | \
            jq -r '.assets[] | select(.name == "magpie-linux-amd64") | .browser_download_url' | head -n 1)" && \
        test -n "${MAGPIE_URL}" && \
        curl --fail --location "${MAGPIE_URL}" -o /opt/magpie/magpie && \
        chmod 0755 /opt/magpie/magpie && \
        ln -s /opt/magpie/magpie /usr/local/bin/magpie && \
        LIVEAGENT_URL="$(curl --fail --location -H 'Accept: application/vnd.github+json' \
            https://api.github.com/repos/dandelions/LiveAgent/releases/latest | \
            jq -r '.assets[] | select(.name | endswith("Linux-x86_64.deb")) | .browser_download_url' | head -n 1)" && \
        test -n "${LIVEAGENT_URL}" && \
        curl --fail --location "${LIVEAGENT_URL}" -o /tmp/liveagent.deb && \
        OPENIDEA_URL="$(curl --fail --location -H 'Accept: application/vnd.github+json' \
            https://api.github.com/repos/l0ng-ai/openidea/releases/latest | \
            jq -r '.assets[] | select(.name | test("OpenIDEA_[0-9.]+_amd64\\.deb$")) | .browser_download_url' | head -n 1)" && \
        test -n "${OPENIDEA_URL}" && \
        curl --fail --location "${OPENIDEA_URL}" -o /tmp/openidea.deb && \
        LX_MUSIC_URL="$(curl --fail --location -H 'Accept: application/vnd.github+json' \
            https://api.github.com/repos/lyswhut/lx-music-desktop/releases/latest | \
            jq -r '.assets[] | select(.name | test("lx-music-desktop_[0-9.]+_amd64\\.deb$")) | .browser_download_url' | head -n 1)" && \
        test -n "${LX_MUSIC_URL}" && \
        curl --fail --location "${LX_MUSIC_URL}" -o /tmp/lx-music.deb && \
        OBSIDIAN_URL="$(curl --fail --location -H 'Accept: application/vnd.github+json' \
            https://api.github.com/repos/obsidianmd/obsidian-releases/releases/latest | \
            jq -r '.assets[] | select(.name | endswith("_amd64.deb")) | .browser_download_url' | head -n 1)" && \
        test -n "${OBSIDIAN_URL}" && \
        curl --fail --location "${OBSIDIAN_URL}" -o /tmp/obsidian.deb && \
        curl --fail --location \
            "https://global.synologydownload.com/download/Utility/SynologyDriveClient/4.0.3-17892/Ubuntu/Installer/synology-drive-client-17892.x86_64.deb" \
            -o /tmp/synology-drive.deb && \
        PDG2PDF_URL="$(curl --fail --location -H 'Accept: application/vnd.github+json' \
            https://api.github.com/repos/dandelions/pdg2pdf-linux/releases/latest | \
            jq -r '.assets[] | select(.name | test("pdg2pdf-linux_[0-9.]+_amd64\\.deb$")) | .browser_download_url' | head -n 1)" && \
        test -n "${PDG2PDF_URL}" && \
        curl --fail --location "${PDG2PDF_URL}" -o /tmp/pdg2pdf.deb && \
        apt-get install -y --no-install-recommends \
            /tmp/liveagent.deb \
            /tmp/openidea.deb \
            /tmp/lx-music.deb \
            /tmp/obsidian.deb \
            /tmp/synology-drive.deb \
            /tmp/pdg2pdf.deb; \
    fi && \
    rm -f /tmp/scrcpy.tar.gz /tmp/liveagent.deb /tmp/openidea.deb \
        /tmp/lx-music.deb /tmp/obsidian.deb /tmp/synology-drive.deb /tmp/pdg2pdf.deb && \
    apt-get clean && \
    rm -rf /var/lib/apt/lists/*

USER 1000
