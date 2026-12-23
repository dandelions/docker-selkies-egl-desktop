# This Source Code Form is subject to the terms of the Mozilla Public
# License, v. 2.0. If a copy of the MPL was not distributed with this
# file, You can obtain one at https://mozilla.org/MPL/2.0/.

ARG BASE_IMAGE="ghcr.io/selkies-project/selkies-egl-desktop:26.04"
FROM ${BASE_IMAGE}

USER root
SHELL ["/bin/bash", "-o", "pipefail", "-c"]
ENV DEBIAN_FRONTEND=noninteractive \
    PATH=/home/ubuntu/.local/bin:${PATH} \
    APPIMAGE_EXTRACT_AND_RUN=1

RUN rm -f /usr/bin/sudo && \
    apt-get update && \
    apt-get install --reinstall -y sudo && \
    chmod 4755 /usr/bin/sudo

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
        desktop-file-utils \
        git \
        gh \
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
        bubblewrap \
        libfuse2 \
        libayatana-appindicator3-1 \
        at-spi2-core \
        gir1.2-atspi-2.0 \
        libatk-adaptor \
        gsettings-desktop-schemas \
        glycin-loaders \
        libgdk-pixbuf2.0-bin \
        librsvg2-common \
        python3-pyatspi \
        libglib2.0-0 \
        libgtk-3-0 \
        libgtk2.0-0 \
        libnotify4 \
        libnss3 \
        libuuid1 \
        libwebkit2gtk-4.1-0 \
        libxss1 \
        libxtst6 \
        python3 \
        python3-cairo \
        python3-dbus \
        python3-gi \
        python3-gi-cairo \
        gir1.2-gtk-3.0 \
        djvulibre-bin \
        xdg-utils \
        libatspi2.0-0 \
        libcanberra0 \
        libhunspell-1.7-0 \
        libsecret-1-0 \
        libxi6 \
        libxkbfile1 \
        libxcb-xinerama0 \
        libxcb-icccm4 \
        libxcb-image0 \
        libxcb-keysyms1 \
        libxcb-render-util0 \
        libxcb-shape0 \
        libxkbcommon-x11-0 && \
    locale-gen zh_CN.UTF-8 && \
    update-locale LANG=zh_CN.UTF-8 && \
    install -d -m 0755 -o 1000 -g 1000 /home/ubuntu/.local/bin /home/ubuntu/.local/opt && \
    printf '%s\\n' '#!/bin/sh' \
        'set -eu' \
        'helper_dir="$HOME/.local/lib/onboard-bwrap"' \
        'export PATH="$helper_dir:$PATH"' \
        'exec /usr/bin/onboard "$@"' \
        > /home/ubuntu/.local/bin/onboard && \
    printf '%s\\n' '#!/bin/sh' \
        'set -eu' \
        'helper_dir="$HOME/.local/lib/onboard-bwrap"' \
        'export PATH="$helper_dir:$PATH"' \
        'exec /usr/bin/onboard-settings "$@"' \
        > /home/ubuntu/.local/bin/onboard-settings && \
    install -d -m 0755 -o 1000 -g 1000 /home/ubuntu/.local/lib/onboard-bwrap && \
    printf '%s\\n' '#!/bin/sh' \
        'set -eu' \
        'while [ "$#" -gt 0 ]; do' \
        '    if [ "$1" = "--seccomp" ]; then' \
        '        shift 2' \
        '        exec "$@"' \
        '    fi' \
        '    shift' \
        'done' \
        'exit 127' \
        > /home/ubuntu/.local/lib/onboard-bwrap/bwrap && \
    chmod 0755 /home/ubuntu/.local/bin/onboard /home/ubuntu/.local/bin/onboard-settings \
        /home/ubuntu/.local/lib/onboard-bwrap/bwrap && \
    install -d -m 0755 /usr/lib/variety && \
    dpkg-divert --package variety --add --rename \
        --divert /usr/lib/variety/variety-system /usr/bin/variety && \
    printf '%s\\n' '#!/bin/sh' \
        'set -eu' \
        'helper_dir="$HOME/.local/lib/onboard-bwrap"' \
        'export PATH="$helper_dir:$PATH"' \
        'exec /usr/lib/variety/variety-system "$@"' \
        > /usr/bin/variety && \
    chmod 0755 /usr/bin/variety && \
    if [ "$(dpkg --print-architecture)" = "amd64" ]; then \
        SCRCPY_URL="$(curl --fail --location -H 'Accept: application/vnd.github+json' \
            https://api.github.com/repos/Genymobile/scrcpy/releases/latest | \
            jq -r '.assets[] | select(.name | test("scrcpy-linux-x86_64.*\\.tar\\.gz$")) | .browser_download_url' | head -n 1)" && \
        test -n "${SCRCPY_URL}" && \
        curl --fail --location "${SCRCPY_URL}" -o /tmp/scrcpy.tar.gz && \
        install -d -m 0755 -o 1000 -g 1000 /home/ubuntu/.local/opt/scrcpy && \
        tar -xzf /tmp/scrcpy.tar.gz -C /home/ubuntu/.local/opt/scrcpy --strip-components=1 && \
        ln -s /home/ubuntu/.local/opt/scrcpy/scrcpy /home/ubuntu/.local/bin/scrcpy && \
        MAGPIE_URL="$(curl --fail --location -H 'Accept: application/vnd.github+json' \
            https://api.github.com/repos/yetone/magpie/releases/latest | \
            jq -r '.assets[] | select(.name == "magpie-linux-amd64") | .browser_download_url' | head -n 1)" && \
        test -n "${MAGPIE_URL}" && \
        curl --fail --location "${MAGPIE_URL}" -o /home/ubuntu/.local/bin/magpie && \
        chmod 0755 /home/ubuntu/.local/bin/magpie && \
        LIVEAGENT_URL="$(curl --fail --location -H 'Accept: application/vnd.github+json' \
            https://api.github.com/repos/Stack-Cairn/LiveAgent/releases/latest | \
            jq -r '.assets[] | select(.name | endswith("Linux-x86_64.AppImage")) | .browser_download_url' | head -n 1)" && \
        test -n "${LIVEAGENT_URL}" && \
        curl --fail --location "${LIVEAGENT_URL}" -o /tmp/liveagent.AppImage && \
        chmod 0755 /tmp/liveagent.AppImage && \
        (cd /tmp && ./liveagent.AppImage --appimage-extract >/dev/null) && \
        install -m 0755 -o 1000 -g 1000 /tmp/liveagent.AppImage /home/ubuntu/.local/bin/liveagent && \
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
        install -d -m 0755 -o 1000 -g 1000 \
            /home/ubuntu/.local/opt/openidea \
            /home/ubuntu/.local/opt/lx-music \
            /home/ubuntu/.local/opt/obsidian \
            /home/ubuntu/.local/opt/synology-drive \
            /home/ubuntu/.local/opt/pdg2pdf \
            /home/ubuntu/.local/share/applications \
            /home/ubuntu/.local/share/icons/hicolor/256x256/apps \
            /home/ubuntu/.local/share/icons/hicolor/512x512/apps && \
        install -m 0644 -o 1000 -g 1000 \
            /tmp/squashfs-root/usr/share/icons/hicolor/512x512/apps/liveagent.png \
            /home/ubuntu/.local/share/icons/hicolor/512x512/apps/liveagent.png && \
        sed 's#^Exec=.*#Exec=/home/ubuntu/.local/bin/liveagent#' \
            /tmp/squashfs-root/usr/share/applications/LiveAgent.desktop \
            > /home/ubuntu/.local/share/applications/LiveAgent.desktop && \
        chown 1000:1000 /home/ubuntu/.local/share/applications/LiveAgent.desktop && \
        dpkg-deb -x /tmp/openidea.deb /home/ubuntu/.local/opt/openidea && \
        dpkg-deb -x /tmp/lx-music.deb /home/ubuntu/.local/opt/lx-music && \
        dpkg-deb -x /tmp/obsidian.deb /home/ubuntu/.local/opt/obsidian && \
        dpkg-deb -x /tmp/synology-drive.deb /home/ubuntu/.local/opt/synology-drive && \
        install -m 0644 -o 1000 -g 1000 \
            /home/ubuntu/.local/opt/synology-drive/opt/Synology/SynologyDrive/package/cloudstation/images/app_icon/Drive_512.png \
            /home/ubuntu/.local/share/icons/hicolor/512x512/apps/synology-drive.png && \
        install -m 0644 -o 1000 -g 1000 \
            /home/ubuntu/.local/opt/synology-drive/opt/Synology/SynologyDrive/package/cloudstation/images/app_icon/Drive_256.png \
            /home/ubuntu/.local/share/icons/hicolor/256x256/apps/synology-drive.png && \
        dpkg-deb -x /tmp/pdg2pdf.deb /home/ubuntu/.local/opt/pdg2pdf && \
        printf '%s\\n' '#!/bin/sh' \
            'exec "$HOME/.local/opt/openidea/usr/bin/openidea" "$@"' \
            > /home/ubuntu/.local/bin/openidea && \
        printf '%s\\n' '#!/bin/sh' \
            'app_dir="$HOME/.local/opt/lx-music/opt/lx-music-desktop"' \
            'cd "$app_dir"' \
            'exec "$app_dir/lx-music-desktop" --no-sandbox "$@"' \
            > /home/ubuntu/.local/bin/lx-music && \
        printf '%s\\n' '#!/bin/sh' \
            'exec "$HOME/.local/opt/obsidian/opt/Obsidian/obsidian" --no-sandbox "$@"' \
            > /home/ubuntu/.local/bin/obsidian && \
        printf '%s\\n' '#!/bin/sh' \
            'set -eu' \
            'app_dir="$HOME/.local/opt/synology-drive/opt/Synology/SynologyDrive"' \
            'export LD_LIBRARY_PATH="$app_dir/lib${LD_LIBRARY_PATH:+:$LD_LIBRARY_PATH}"' \
            'cd "$app_dir"' \
            'exec "$app_dir/bin/launcher" "$@"' \
            > /home/ubuntu/.local/bin/synology-drive && \
        printf '%s\\n' '#!/bin/sh' \
            'set -eu' \
            'app_dir="$HOME/.local/opt/pdg2pdf/usr/lib/pdg2pdf"' \
            'python_version="$(python3 -c '\''import sys; print(f"{sys.version_info.major}{sys.version_info.minor}")'\'')"' \
            'vendor="$app_dir/vendor/py${python_version}"' \
            'if [ ! -d "$vendor" ]; then' \
            '    echo "pdg2pdf: no bundled dependencies for Python $(python3 -V 2>&1)" >&2' \
            '    exit 1' \
            'fi' \
            'export PYTHONPATH="$vendor:$app_dir${PYTHONPATH:+:$PYTHONPATH}"' \
            'exec python3 -m pdg2pdf.cli --gui "$@"' \
            > /home/ubuntu/.local/bin/pdg2pdf-gui && \
        printf '%s\\n' '#!/bin/sh' \
            'set -eu' \
            'app_dir="$HOME/.local/opt/pdg2pdf/usr/lib/pdg2pdf"' \
            'python_version="$(python3 -c '\''import sys; print(f"{sys.version_info.major}{sys.version_info.minor}")'\'')"' \
            'vendor="$app_dir/vendor/py${python_version}"' \
            'if [ ! -d "$vendor" ]; then' \
            '    echo "pdg2pdf: no bundled dependencies for Python $(python3 -V 2>&1)" >&2' \
            '    exit 1' \
            'fi' \
            'export PYTHONPATH="$vendor:$app_dir${PYTHONPATH:+:$PYTHONPATH}"' \
            'exec python3 -m pdg2pdf.cli "$@"' \
            > /home/ubuntu/.local/bin/pdg2pdf && \
        printf '%s\\n' \
            '[Desktop Entry]' \
            'Name=OpenIDEA' \
            'Exec=/home/ubuntu/.local/bin/openidea %U' \
            'Terminal=false' \
            'Type=Application' \
            'Categories=Development;' \
            > /home/ubuntu/.local/share/applications/openidea.desktop && \
        printf '%s\\n' \
            '[Desktop Entry]' \
            'Name=LX Music' \
            'Exec=/home/ubuntu/.local/bin/lx-music %U' \
            'Terminal=false' \
            'Type=Application' \
            'Categories=AudioVideo;Audio;' \
            > /home/ubuntu/.local/share/applications/lx-music.desktop && \
        printf '%s\\n' \
            '[Desktop Entry]' \
            'Name=Obsidian' \
            'Exec=/home/ubuntu/.local/bin/obsidian %U' \
            'Terminal=false' \
            'Type=Application' \
            'StartupWMClass=md.obsidian.Obsidian' \
            'Categories=Office;' \
            > /home/ubuntu/.local/share/applications/obsidian.desktop && \
        printf '%s\\n' \
            '[Desktop Entry]' \
            'Name=Synology Drive Client' \
            'Exec=/home/ubuntu/.local/bin/synology-drive start' \
            'Icon=synology-drive' \
            'Terminal=false' \
            'Type=Application' \
            'Categories=Network;FileTransfer;' \
            > /home/ubuntu/.local/share/applications/synology-drive-client.desktop && \
        printf '%s\\n' \
            '[Desktop Entry]' \
            'Name=pdg2pdf' \
            'Exec=/home/ubuntu/.local/bin/pdg2pdf-gui %F' \
            'Terminal=false' \
            'Type=Application' \
            'Categories=Graphics;Utility;' \
            > /home/ubuntu/.local/share/applications/pdg2pdf.desktop && \
        update-desktop-database /home/ubuntu/.local/share/applications && \
        chmod 0755 /home/ubuntu/.local/bin/openidea /home/ubuntu/.local/bin/lx-music \
            /home/ubuntu/.local/bin/obsidian /home/ubuntu/.local/bin/synology-drive \
            /home/ubuntu/.local/bin/pdg2pdf-gui; \
    fi && \
    chown -R 1000:1000 /home/ubuntu/.local && \
    rm -f /tmp/scrcpy.tar.gz /tmp/liveagent.AppImage /tmp/openidea.deb \
        /tmp/lx-music.deb /tmp/obsidian.deb /tmp/synology-drive.deb \
        /tmp/pdg2pdf.deb && \
    rm -rf /tmp/squashfs-root && \
    apt-get clean && \
    rm -rf /var/lib/apt/lists/*

USER 1000
