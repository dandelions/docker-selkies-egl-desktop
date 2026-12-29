#!/bin/sh
# Repair GTK applications that need the container-compatible image-loader sandbox.
# Run as the desktop user after /home/ubuntu has been mounted.
set -eu

APP_HOME=${HOME:?HOME must be set}
LOCAL_DIR="${APP_HOME}/.local"
BIN_DIR="${LOCAL_DIR}/bin"
HELPER_DIR="${LOCAL_DIR}/lib/onboard-bwrap"
APP_DIR="${LOCAL_DIR}/share/applications"
ICON_DIR="${LOCAL_DIR}/share/icons/hicolor/256x256/apps"

mkdir -p "${BIN_DIR}" "${HELPER_DIR}" "${APP_DIR}" "${ICON_DIR}"

if [ -f /usr/share/locale-langpack/zh_CN/LC_MESSAGES/remmina.mo ]; then
    if [ "$(id -u)" = 0 ]; then
        mkdir -p /usr/share/locale/zh_CN/LC_MESSAGES
        cp -f /usr/share/locale-langpack/zh_CN/LC_MESSAGES/remmina.mo \
            /usr/share/locale/zh_CN/LC_MESSAGES/remmina.mo
    else
        printf '%s\n' 'Cannot copy the system Remmina translation without root; use the image copy.' >&2
    fi
fi

cat > "${HELPER_DIR}/bwrap" <<'EOF'
#!/bin/sh
set -eu
while [ "$#" -gt 0 ]; do
    if [ "$1" = "--seccomp" ]; then
        shift 2
        exec "$@"
    fi
    shift
done
exit 127
EOF
chmod 0755 "${HELPER_DIR}/bwrap"
ln -sfn ../lib/onboard-bwrap/bwrap "${BIN_DIR}/bwrap"

write_wrapper() {
    name=$1
    target=$2
    locale_mode=${3:-false}
    if [ "${locale_mode}" = true ]; then
        cat > "${BIN_DIR}/${name}" <<EOF
#!/bin/sh
set -eu
export LANG=zh_CN.UTF-8
export LANGUAGE=zh_CN:zh
export LC_ALL=zh_CN.UTF-8
export LC_MESSAGES=zh_CN.UTF-8
export TEXTDOMAINDIR=/usr/share/locale-langpack
export PATH="${HELPER_DIR}:\${PATH}"
dpi="\$(xrdb -query 2>/dev/null | sed -n '\''s/^Xft.dpi:[[:space:]]*//p'\'' | head -n 1)"
if [ -n "\${dpi}" ]; then
    scale=\$(( (dpi + 48) / 96 ))
    [ "\${scale}" -lt 1 ] && scale=1
    export GDK_SCALE="\${scale}"
fi
exec ${target} "\$@"
EOF
    elif [ "${name}" = onboard ]; then
        cat > "${BIN_DIR}/${name}" <<EOF
#!/bin/sh
set -eu
export PATH="${HELPER_DIR}:\${PATH}"
case " \$* " in *" --quirks "*|*" --quirks="*) ;; *) set -- --quirks metacity "\$@" ;; esac
exec ${target} "\$@"
EOF
    else
        cat > "${BIN_DIR}/${name}" <<EOF
#!/bin/sh
set -eu
export PATH="${HELPER_DIR}:\${PATH}"
exec ${target} "\$@"
EOF
    fi
    chmod 0755 "${BIN_DIR}/${name}"
}

write_wrapper onboard /usr/bin/onboard
write_wrapper onboard-settings /usr/bin/onboard-settings
write_wrapper variety /usr/bin/variety
write_wrapper remmina /usr/bin/remmina true
write_wrapper remmina-file-wrapper /usr/bin/remmina true
write_wrapper remmina-gnome /usr/bin/remmina true

for desktop_file in \
    org.remmina.Remmina.desktop \
    org.remmina.Remmina-file.desktop \
    remmina-gnome.desktop; do
    source="/usr/share/applications/${desktop_file}"
    target="${APP_DIR}/${desktop_file}"
    if [ -f "${source}" ]; then
        cp -f "${source}" "${target}"
        sed -i \
            -e "s#^Exec=remmina-file-wrapper#Exec=${BIN_DIR}/remmina-file-wrapper#" \
            -e "s#^Exec=remmina-gnome#Exec=${BIN_DIR}/remmina-gnome#" \
            -e "s#^Exec=remmina\\([[:space:]]\\|$\\)#Exec=${BIN_DIR}/remmina\\1#" \
            -e "s#^Exec=/usr/bin/remmina#Exec=${BIN_DIR}/remmina#" \
            "${target}"
    fi
done

install_appimage_icons() {
    for desktop_file in "${APP_DIR}"/*.desktop; do
        [ -f "${desktop_file}" ] || continue
        icon_name=$(sed -n 's/^Icon=//p' "${desktop_file}" | head -n 1)
        [ -n "${icon_name}" ] || icon_name=$(basename "${desktop_file}" .desktop)
        case "${icon_name}" in
            /*)
                if [ -f "${icon_name}" ]; then
                    cp -f "${icon_name}" "${ICON_DIR}/${icon_name##*/}"
                fi
                continue
                ;;
        esac
        if find "${ICON_DIR}" -maxdepth 1 -type f -iname "${icon_name}.*" -print -quit 2>/dev/null | grep -q .; then
            continue
        fi
        exec_line=$(sed -n 's/^Exec=//p' "${desktop_file}" | head -n 1)
        appimage=$(printf '%s\n' "${exec_line}" | sed -n 's#^\([^ ]*\.AppImage\).*#\1#p')
        [ -n "${appimage}" ] && [ -f "${appimage}" ] || continue
        app_dir=$(dirname "${appimage}")
        icon_file=$(find "${app_dir}/squashfs-root" "${HOME}/squashfs-root" "${app_dir}" \
            -maxdepth 5 -type f \( -iname "${icon_name}.png" -o -iname "${icon_name}.svg" -o -iname "*.png" -o -iname "*.svg" \) \
            2>/dev/null | head -n 1)
        [ -n "${icon_file}" ] || continue
        extension=${icon_file##*.}
        target="${ICON_DIR}/${icon_name}.${extension}"
        cp -f "${icon_file}" "${target}"
        if ! grep -q '^Icon=' "${desktop_file}"; then
            sed -i "/^Exec=/a Icon=${icon_name}" "${desktop_file}"
        fi
    done
}

install_appimage_icons
if command -v update-desktop-database >/dev/null 2>&1; then
    update-desktop-database "${APP_DIR}" 2>/dev/null || true
fi
if command -v gtk-update-icon-cache >/dev/null 2>&1; then
    gtk-update-icon-cache -f -t "${LOCAL_DIR}/share/icons/hicolor" 2>/dev/null || true
fi

printf 'Desktop application repair completed for %s\n' "${APP_HOME}"
printf 'Remmina uses locale %s and the compatible bwrap wrapper\n' 'zh_CN.UTF-8'
