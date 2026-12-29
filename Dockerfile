# This Source Code Form is subject to the terms of the Mozilla Public
# License, v. 2.0. If a copy of the MPL was not distributed with this
# file, You can obtain one at https://mozilla.org/MPL/2.0/.

ARG BASE_IMAGE="ghcr.io/selkies-project/selkies-egl-desktop:26.04"
ARG XLIBRE_COMMIT="b52cf1ad81a886fbab0e25dd1f2241ede8710334"

FROM ${BASE_IMAGE} AS xlibre-build
ARG XLIBRE_COMMIT
USER root
SHELL ["/bin/bash", "-o", "pipefail", "-c"]

RUN apt-get update && \
    apt-get install -y --no-install-recommends \
        autoconf \
        automake \
        bison \
        flex \
        g++ \
        gcc \
        git \
        libaudit-dev \
        libbsd-dev \
        libdrm-dev \
        libepoxy-dev \
        libfontenc-dev \
        libfontconfig1-dev \
        libfreetype-dev \
        libgbm-dev \
        libglvnd-dev \
        libpciaccess-dev \
        libpixman-1-dev \
        libselinux1-dev \
        libsystemd-dev \
        libunwind-dev \
        libx11-dev \
        libxau-dev \
        libxcomposite-dev \
        libxcvt-dev \
        libxdamage-dev \
        libxdmcp-dev \
        libxext-dev \
        libxfixes-dev \
        libxfont-dev \
        libxkbfile-dev \
        libxkbcommon-dev \
        libxrandr-dev \
        libxrender-dev \
        libxres-dev \
        libxshmfence-dev \
        libxtst-dev \
        meson \
        ninja-build \
        pkg-config \
        python3 \
        x11proto-dev \
        xutils-dev \
        zlib1g-dev && \
    rm -rf /var/lib/apt/lists/*

RUN git clone https://github.com/X11Libre/xserver.git /tmp/xlibre && \
    cd /tmp/xlibre && \
    git checkout --detach "${XLIBRE_COMMIT}"

COPY patches/xlibre/xlibre-xtest-input-queue.patch /tmp/xlibre-xtest-input-queue.patch
RUN cd /tmp/xlibre && \
    git apply /tmp/xlibre-xtest-input-queue.patch && \
    meson setup build \
        --prefix=/opt/selkies-xlibre \
        --buildtype=release \
        --wrap-mode=nodownload \
        -Dxorg=false \
        -Dxvfb=true \
        -Dxephyr=false \
        -Dxnest=false \
        -Dglamor=true \
        -Dtests=false \
        -Ddocs=false \
        -Ddevel-docs=false && \
    ninja -C build && \
    DESTDIR=/tmp/xlibre-install ninja -C build install

FROM ${BASE_IMAGE}
ARG APP_PAYLOAD_VERSION="local"

USER root
SHELL ["/bin/bash", "-o", "pipefail", "-c"]
COPY --from=xlibre-build /tmp/xlibre-install/opt/selkies-xlibre /opt/selkies-xlibre
ENV DEBIAN_FRONTEND=noninteractive \
    PATH=/home/ubuntu/.local/bin:/opt/selkies-user-local/bin:${PATH} \
    APPIMAGE_EXTRACT_AND_RUN=1

COPY --chown=1000:1000 services/ /etc/service/
RUN test -x /opt/selkies-xlibre/bin/Xvfb && \
    grep -q '^/usr/bin/Xvfb ' /etc/service/xvfb/run && \
    sed -i 's#^/usr/bin/Xvfb #/opt/selkies-xlibre/bin/Xvfb #' /etc/service/xvfb/run
COPY --chmod=755 scripts/fix-desktop-apps.sh /usr/local/bin/selkies-fix-desktop-apps
COPY --chmod=755 scripts/selkies-watchdog.sh /usr/local/bin/selkies-watchdog
COPY --chmod=755 scripts/selkies-input-diagnostics.sh /usr/local/bin/selkies-input-diagnostics
ENV SELKIES_USER_APPS_VERSION="${APP_PAYLOAD_VERSION}"
RUN chmod 0755 /etc/service/dbus-session/run /etc/service/plasma/run /etc/service/selkies/run && \
    printf '%s\n' '#!/bin/bash' \
        'set -eu' \
        'source_dir=/opt/selkies-user-local' \
        'target_dir="${HOME}/.local"' \
        'version_file="${target_dir}/.selkies-user-apps-version"' \
        'source_version="${SELKIES_USER_APPS_VERSION:-local}"' \
        'lock_dir=/tmp/selkies-user-apps-sync.lock' \
        'while ! mkdir "${lock_dir}" 2>/dev/null; do sleep 0.1; done' \
        'trap '\''rmdir "${lock_dir}" 2>/dev/null || true'\'' EXIT' \
        'mkdir -p "${target_dir}"' \
        'test -w "${target_dir}"' \
        'if [ -r "${version_file}" ] && [ "$(cat "${version_file}")" = "${source_version}" ]; then exit 0; fi' \
        'cp -a "${source_dir}/." "${target_dir}/"' \
        'printf "%s\\n" "${source_version}" > "${version_file}"' \
        'update-desktop-database "${target_dir}/share/applications" 2>/dev/null || true' \
        > /usr/local/bin/selkies-sync-user-apps && \
    printf '%s\n' "${APP_PAYLOAD_VERSION}" > /etc/selkies-user-apps-version && \
    chmod 0755 /usr/local/bin/selkies-sync-user-apps

RUN rm -f /usr/bin/sudo && \
    apt-get update && \
    apt-get install --reinstall -y sudo && \
    chmod 4755 /usr/bin/sudo

# Disable KDE Wallet by default without deleting any existing wallet data.
RUN install -d -m 0755 /etc/xdg && \
    printf '[Wallet]\nEnabled=false\n' > /etc/xdg/kwalletrc

# Add the applications and Chinese locale to the released Selkies desktop.
# The upstream image already provides Chrome and the complete desktop session.
RUN set -eux && \
    install -d -m 0755 /etc/apt/keyrings && \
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
        language-pack-zh-hans \
        language-pack-gnome-zh-hans \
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
    install -d -m 0755 /usr/share/locale/zh_CN/LC_MESSAGES && \
    if [ -f /usr/share/locale-langpack/zh_CN/LC_MESSAGES/remmina.mo ]; then \
        cp -f /usr/share/locale-langpack/zh_CN/LC_MESSAGES/remmina.mo \
            /usr/share/locale/zh_CN/LC_MESSAGES/remmina.mo; \
    fi && \
    install -d -m 0755 -o 1000 -g 1000 /opt/selkies-user-local/bin /opt/selkies-user-local/opt && \
    printf '%s\n' '#!/bin/sh' \
        'set -eu' \
        'helper_dir="$HOME/.local/lib/onboard-bwrap"' \
        'export PATH="$helper_dir:$PATH"' \
        'case " $* " in *" --quirks "*|*" --quirks="*) ;; *) set -- --quirks metacity "$@" ;; esac' \
        'exec /usr/bin/onboard "$@"' \
        > /opt/selkies-user-local/bin/onboard && \
    printf '%s\n' '#!/bin/sh' \
        'set -eu' \
        'helper_dir="$HOME/.local/lib/onboard-bwrap"' \
        'export PATH="$helper_dir:$PATH"' \
        'exec /usr/bin/onboard-settings "$@"' \
        > /opt/selkies-user-local/bin/onboard-settings && \
    printf '%s\n' '#!/bin/sh' \
        'set -eu' \
        'helper_dir="$HOME/.local/lib/onboard-bwrap"' \
        'export PATH="$helper_dir:$PATH"' \
        'exec /usr/bin/variety "$@"' \
        > /opt/selkies-user-local/bin/variety && \
    printf '%s\n' '#!/bin/sh' \
        'set -eu' \
        'helper_dir="$HOME/.local/lib/onboard-bwrap"' \
        'export LANG=zh_CN.UTF-8' \
        'export LANGUAGE=zh_CN:zh' \
        'export LC_ALL=zh_CN.UTF-8' \
        'export LC_MESSAGES=zh_CN.UTF-8' \
        'export TEXTDOMAINDIR=/usr/share/locale-langpack' \
        'export PATH="$helper_dir:$PATH"' \
        'dpi="$(xrdb -query 2>/dev/null | sed -n '\''s/^Xft.dpi:[[:space:]]*//p'\'' | head -n 1)"' \
        'if [ -n "$dpi" ]; then' \
        '    scale=$(( (dpi + 48) / 96 ))' \
        '    [ "$scale" -lt 1 ] && scale=1' \
        '    export GDK_SCALE="$scale"' \
        'fi' \
        'exec /usr/bin/remmina "$@"' \
        > /opt/selkies-user-local/bin/remmina && \
    for remmina_command in remmina-file-wrapper remmina-gnome; do \
        printf '%s\\n' '#!/bin/sh' \
            'set -eu' \
            'export LANG=zh_CN.UTF-8' \
            'export LANGUAGE=zh_CN:zh' \
            'export LC_ALL=zh_CN.UTF-8' \
            'export LC_MESSAGES=zh_CN.UTF-8' \
            'export TEXTDOMAINDIR=/usr/share/locale-langpack' \
            'dpi="$(xrdb -query 2>/dev/null | sed -n '\''s/^Xft.dpi:[[:space:]]*//p'\'' | head -n 1)"' \
            'if [ -n "$dpi" ]; then' \
            '    scale=$(( (dpi + 48) / 96 ))' \
            '    [ "$scale" -lt 1 ] && scale=1' \
            '    export GDK_SCALE="$scale"' \
            'fi' \
            'exec /usr/bin/remmina "$@"' \
            > "/opt/selkies-user-local/bin/${remmina_command}"; \
    done && \
    install -d -m 0755 -o 1000 -g 1000 /opt/selkies-user-local/lib/onboard-bwrap && \
    printf '%s\n' '#!/bin/sh' \
        'set -eu' \
        'while [ "$#" -gt 0 ]; do' \
        '    if [ "$1" = "--seccomp" ]; then' \
        '        shift 2' \
        '        exec "$@"' \
        '    fi' \
        '    shift' \
        'done' \
        'exit 127' \
        > /opt/selkies-user-local/lib/onboard-bwrap/bwrap && \
    chmod 0755 /opt/selkies-user-local/bin/onboard /opt/selkies-user-local/bin/onboard-settings \
        /opt/selkies-user-local/bin/variety /opt/selkies-user-local/bin/remmina \
        /opt/selkies-user-local/bin/remmina-file-wrapper /opt/selkies-user-local/bin/remmina-gnome \
        /opt/selkies-user-local/lib/onboard-bwrap/bwrap && \
    ln -s ../lib/onboard-bwrap/bwrap /opt/selkies-user-local/bin/bwrap && \
install -d -m 0755 /opt/selkies-user-local/share/applications && \
cp -a /usr/share/applications/org.remmina.Remmina*.desktop /usr/share/applications/remmina-gnome.desktop \
    /opt/selkies-user-local/share/applications/ && \
for desktop_file in \
    /opt/selkies-user-local/share/applications/org.remmina.Remmina.desktop \
    /opt/selkies-user-local/share/applications/org.remmina.Remmina-file.desktop \
    /opt/selkies-user-local/share/applications/remmina-gnome.desktop; do \
    if [ -f "${desktop_file}" ]; then \
        sed -i \
            -e 's#^Exec=remmina-file-wrapper#Exec=/home/ubuntu/.local/bin/remmina-file-wrapper#' \
            -e 's#^Exec=remmina-gnome#Exec=/home/ubuntu/.local/bin/remmina-gnome#' \
            -e 's#^Exec=remmina\([[:space:]]\|$\)#Exec=/home/ubuntu/.local/bin/remmina\\1#' \
            -e 's#^Exec=/usr/bin/remmina#Exec=/home/ubuntu/.local/bin/remmina#' \
            "${desktop_file}"; \
    fi; \
done

RUN set -eux && \
    curl() { command curl --fail --location --retry 8 --retry-all-errors --retry-delay 5 "$@"; } && \
    github_api() { curl -H 'Accept: application/vnd.github+json' "$@"; } && \
    if [ "$(dpkg --print-architecture)" = "amd64" ]; then \
        SCRCPY_URL="$(github_api \
            https://api.github.com/repos/Genymobile/scrcpy/releases/latest | \
            jq -r '.assets[] | select(.name | test("scrcpy-linux-x86_64.*\\.tar\\.gz$")) | .browser_download_url' | head -n 1)" && \
        test -n "${SCRCPY_URL}" && \
        curl --fail --location "${SCRCPY_URL}" -o /tmp/scrcpy.tar.gz && \
        install -d -m 0755 -o 1000 -g 1000 /opt/selkies-user-local/opt/scrcpy && \
        tar -xzf /tmp/scrcpy.tar.gz -C /opt/selkies-user-local/opt/scrcpy --strip-components=1 && \
        ln -s /opt/selkies-user-local/opt/scrcpy/scrcpy /opt/selkies-user-local/bin/scrcpy && \
        MAGPIE_URL="$(github_api \
            https://api.github.com/repos/yetone/magpie/releases/latest | \
            jq -r '.assets[] | select(.name == "magpie-linux-amd64") | .browser_download_url' | head -n 1)" && \
        test -n "${MAGPIE_URL}" && \
        curl --fail --location "${MAGPIE_URL}" -o /opt/selkies-user-local/bin/magpie && \
        chmod 0755 /opt/selkies-user-local/bin/magpie && \
        LIVEAGENT_URL="$(github_api \
            https://api.github.com/repos/Stack-Cairn/LiveAgent/releases/latest | \
            jq -r '.assets[] | select(.name | endswith("Linux-x86_64.AppImage")) | .browser_download_url' | head -n 1)" && \
        test -n "${LIVEAGENT_URL}" && \
        curl --fail --location "${LIVEAGENT_URL}" -o /tmp/liveagent.AppImage && \
        chmod 0755 /tmp/liveagent.AppImage && \
        (cd /tmp && ./liveagent.AppImage --appimage-extract >/dev/null) && \
        install -m 0755 -o 1000 -g 1000 /tmp/liveagent.AppImage /opt/selkies-user-local/bin/liveagent && \
        OPENIDEA_URL="$(github_api \
            https://api.github.com/repos/l0ng-ai/openidea/releases/latest | \
            jq -r '.assets[] | select(.name | test("OpenIDEA_[0-9.]+_amd64\\.deb$")) | .browser_download_url' | head -n 1)" && \
        test -n "${OPENIDEA_URL}" && \
        curl --fail --location "${OPENIDEA_URL}" -o /tmp/openidea.deb && \
        LX_MUSIC_URL="$(github_api \
            https://api.github.com/repos/lyswhut/lx-music-desktop/releases/latest | \
            jq -r '.assets[] | select(.name | test("lx-music-desktop_[0-9.]+_amd64\\.deb$")) | .browser_download_url' | head -n 1)" && \
        test -n "${LX_MUSIC_URL}" && \
        curl --fail --location "${LX_MUSIC_URL}" -o /tmp/lx-music.deb && \
        OBSIDIAN_URL="$(github_api \
            https://api.github.com/repos/obsidianmd/obsidian-releases/releases/latest | \
            jq -r '.assets[] | select(.name | endswith("_amd64.deb")) | .browser_download_url' | head -n 1)" && \
        test -n "${OBSIDIAN_URL}" && \
        curl --fail --location "${OBSIDIAN_URL}" -o /tmp/obsidian.deb && \
        curl --fail --location \
            "https://global.synologydownload.com/download/Utility/SynologyDriveClient/4.0.3-17892/Ubuntu/Installer/synology-drive-client-17892.x86_64.deb" \
            -o /tmp/synology-drive.deb && \
        PDG2PDF_URL="$(github_api \
            https://api.github.com/repos/dandelions/pdg2pdf-linux/releases/latest | \
            jq -r '.assets[] | select(.name | test("pdg2pdf-linux_[0-9.]+_amd64\\.deb$")) | .browser_download_url' | head -n 1)" && \
        test -n "${PDG2PDF_URL}" && \
        curl --fail --location "${PDG2PDF_URL}" -o /tmp/pdg2pdf.deb && \
        install -d -m 0755 -o 1000 -g 1000 \
            /opt/selkies-user-local/opt/openidea \
            /opt/selkies-user-local/opt/lx-music \
            /opt/selkies-user-local/opt/obsidian \
            /opt/selkies-user-local/opt/synology-drive \
            /opt/selkies-user-local/opt/pdg2pdf \
            /opt/selkies-user-local/share/applications \
            /opt/selkies-user-local/share/icons/hicolor/256x256/apps \
            /opt/selkies-user-local/share/icons/hicolor/512x512/apps \
            /opt/selkies-user-local/share/icons/hicolor/scalable/apps && \
        install -m 0644 -o 1000 -g 1000 \
            /tmp/squashfs-root/usr/share/icons/hicolor/512x512/apps/liveagent.png \
            /opt/selkies-user-local/share/icons/hicolor/512x512/apps/liveagent.png && \
        sed 's#^Exec=.*#Exec=/home/ubuntu/.local/bin/liveagent#' \
            /tmp/squashfs-root/usr/share/applications/LiveAgent.desktop \
            > /opt/selkies-user-local/share/applications/LiveAgent.desktop && \
        chown 1000:1000 /opt/selkies-user-local/share/applications/LiveAgent.desktop && \
        dpkg-deb -x /tmp/openidea.deb /opt/selkies-user-local/opt/openidea && \
        dpkg-deb -x /tmp/lx-music.deb /opt/selkies-user-local/opt/lx-music && \
        dpkg-deb -x /tmp/obsidian.deb /opt/selkies-user-local/opt/obsidian && \
        dpkg-deb -x /tmp/synology-drive.deb /opt/selkies-user-local/opt/synology-drive && \
        install -m 0644 -o 1000 -g 1000 \
            /opt/selkies-user-local/opt/openidea/usr/share/icons/hicolor/256x256@2/apps/openidea.png \
            /opt/selkies-user-local/share/icons/hicolor/256x256/apps/openidea.png && \
        install -m 0644 -o 1000 -g 1000 \
            /opt/selkies-user-local/opt/lx-music/usr/share/icons/hicolor/512x512/apps/lx-music-desktop.png \
            /opt/selkies-user-local/share/icons/hicolor/512x512/apps/lx-music.png && \
        install -m 0644 -o 1000 -g 1000 \
            /opt/selkies-user-local/opt/obsidian/usr/share/icons/hicolor/512x512/apps/obsidian.png \
            /opt/selkies-user-local/share/icons/hicolor/512x512/apps/obsidian.png && \

        install -m 0644 -o 1000 -g 1000 \
            /opt/selkies-user-local/opt/synology-drive/opt/Synology/SynologyDrive/package/cloudstation/images/app_icon/Drive_512.png \
            /opt/selkies-user-local/share/icons/hicolor/512x512/apps/synology-drive.png && \
        install -m 0644 -o 1000 -g 1000 \
            /opt/selkies-user-local/opt/synology-drive/opt/Synology/SynologyDrive/package/cloudstation/images/app_icon/Drive_256.png \
            /opt/selkies-user-local/share/icons/hicolor/256x256/apps/synology-drive.png && \
        dpkg-deb -x /tmp/pdg2pdf.deb /opt/selkies-user-local/opt/pdg2pdf && \
        install -m 0644 -o 1000 -g 1000 \
            /opt/selkies-user-local/opt/pdg2pdf/usr/share/icons/hicolor/512x512/apps/pdg2pdf-linux.png \
            /opt/selkies-user-local/share/icons/hicolor/512x512/apps/pdg2pdf-linux.png && \
        install -m 0644 -o 1000 -g 1000 \
            /opt/selkies-user-local/opt/pdg2pdf/usr/share/icons/hicolor/scalable/apps/pdg2pdf-linux.svg \
            /opt/selkies-user-local/share/icons/hicolor/scalable/apps/pdg2pdf-linux.svg && \
        install -m 0644 -o 1000 -g 1000 \
            /usr/lib/python3/dist-packages/variety/data/icons/scalable/apps/variety.svg \
            /opt/selkies-user-local/share/icons/hicolor/scalable/apps/variety.svg && \
        printf '%s\n' '#!/bin/sh' \
            'exec "/opt/selkies-user-local/opt/openidea/usr/bin/openidea" "$@"' \
            > /opt/selkies-user-local/bin/openidea && \
        printf '%s\n' '#!/bin/sh' \
            'app_dir="/opt/selkies-user-local/opt/lx-music/opt/lx-music-desktop"' \
            'cd "$app_dir"' \
            'case " $* " in *" --disable-gpu "*) ;; *) set -- --disable-gpu "$@" ;; esac' \
            'exec "$app_dir/lx-music-desktop" --no-sandbox "$@"' \
            > /opt/selkies-user-local/bin/lx-music && \
        printf '%s\n' '#!/bin/sh' \
            'exec "/opt/selkies-user-local/opt/obsidian/opt/Obsidian/obsidian" --no-sandbox "$@"' \
            > /opt/selkies-user-local/bin/obsidian && \
        printf '%s\n' '#!/bin/sh' \
            'set -eu' \
            'app_dir="/opt/selkies-user-local/opt/synology-drive/opt/Synology/SynologyDrive"' \
            'export LD_LIBRARY_PATH="$app_dir/lib${LD_LIBRARY_PATH:+:$LD_LIBRARY_PATH}"' \
            'cd "$app_dir"' \
            'exec "$app_dir/bin/launcher" "$@"' \
            > /opt/selkies-user-local/bin/synology-drive && \
        printf '%s\n' \
            '[Desktop Entry]' \
            'Name=Variety' \
            'Comment=Variety Wallpaper Changer' \
            'Exec=/home/ubuntu/.local/bin/variety %U' \
            'Icon=variety' \
            'Terminal=false' \
            'Type=Application' \
            'Categories=Graphics;Utility;' \
            > /opt/selkies-user-local/share/applications/variety.desktop && \
        printf '%s\n' '#!/bin/sh' \
            'set -eu' \
            'app_dir="/opt/selkies-user-local/opt/pdg2pdf/usr/lib/pdg2pdf"' \
            'python_version="$(python3 -c '\''import sys; print(f"{sys.version_info.major}{sys.version_info.minor}")'\'')"' \
            'vendor="$app_dir/vendor/py${python_version}"' \
            'if [ ! -d "$vendor" ]; then' \
            '    echo "pdg2pdf: no bundled dependencies for Python $(python3 -V 2>&1)" >&2' \
            '    exit 1' \
            'fi' \
            'export PYTHONPATH="$vendor:$app_dir${PYTHONPATH:+:$PYTHONPATH}"' \
            'exec python3 -m pdg2pdf.cli --gui "$@"' \
            > /opt/selkies-user-local/bin/pdg2pdf-gui && \
        printf '%s\n' '#!/bin/sh' \
            'set -eu' \
            'app_dir="/opt/selkies-user-local/opt/pdg2pdf/usr/lib/pdg2pdf"' \
            'python_version="$(python3 -c '\''import sys; print(f"{sys.version_info.major}{sys.version_info.minor}")'\'')"' \
            'vendor="$app_dir/vendor/py${python_version}"' \
            'if [ ! -d "$vendor" ]; then' \
            '    echo "pdg2pdf: no bundled dependencies for Python $(python3 -V 2>&1)" >&2' \
            '    exit 1' \
            'fi' \
            'export PYTHONPATH="$vendor:$app_dir${PYTHONPATH:+:$PYTHONPATH}"' \
            'exec python3 -m pdg2pdf.cli "$@"' \
            > /opt/selkies-user-local/bin/pdg2pdf && \
        printf '%s\n' \
            '[Desktop Entry]' \
            'Name=OpenIDEA' \
            'Exec=/home/ubuntu/.local/bin/openidea %U' \
            'Icon=openidea' \
            'Terminal=false' \
            'Type=Application' \
            'Categories=Development;' \
            > /opt/selkies-user-local/share/applications/openidea.desktop && \
        printf '%s\n' \
            '[Desktop Entry]' \
            'Name=LX Music' \
            'Exec=/home/ubuntu/.local/bin/lx-music --disable-gpu %U' \
            'Icon=lx-music' \
            'Terminal=false' \
            'Type=Application' \
            'Categories=AudioVideo;Audio;' \
            > /opt/selkies-user-local/share/applications/lx-music.desktop && \
        printf '%s\n' \
            '[Desktop Entry]' \
            'Name=Obsidian' \
            'Exec=/home/ubuntu/.local/bin/obsidian %U' \
            'Icon=obsidian' \
            'Terminal=false' \
            'Type=Application' \
            'StartupWMClass=md.obsidian.Obsidian' \
            'Categories=Office;' \
            > /opt/selkies-user-local/share/applications/obsidian.desktop && \
        printf '%s\n' \
            '[Desktop Entry]' \
            'Name=Synology Drive Client' \
            'Exec=/home/ubuntu/.local/bin/synology-drive start' \
            'Icon=synology-drive' \
            'Terminal=false' \
            'Type=Application' \
            'Categories=Network;FileTransfer;' \
            > /opt/selkies-user-local/share/applications/synology-drive-client.desktop && \
        printf '%s\n' \
            '[Desktop Entry]' \
            'Name=pdg2pdf' \
            'Exec=/home/ubuntu/.local/bin/pdg2pdf-gui %F' \
            'Icon=pdg2pdf-linux' \
            'Terminal=false' \
            'Type=Application' \
            'Categories=Graphics;Utility;' \
            > /opt/selkies-user-local/share/applications/pdg2pdf.desktop && \
        update-desktop-database /opt/selkies-user-local/share/applications && \
        chmod 0755 /opt/selkies-user-local/bin/openidea /opt/selkies-user-local/bin/lx-music \
            /opt/selkies-user-local/bin/obsidian /opt/selkies-user-local/bin/synology-drive \
            /opt/selkies-user-local/bin/pdg2pdf-gui; \
    fi && \
    chown -R 1000:1000 /opt/selkies-user-local && \
    rm -f /tmp/scrcpy.tar.gz /tmp/liveagent.AppImage /tmp/openidea.deb \
        /tmp/lx-music.deb /tmp/obsidian.deb /tmp/synology-drive.deb \
        /tmp/pdg2pdf.deb && \
    rm -rf /tmp/squashfs-root && \
    apt-get clean && \
    rm -rf /var/lib/apt/lists/*

USER 1000
