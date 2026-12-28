#!/bin/sh
# Repair GTK applications that need the container-compatible image-loader sandbox.
# Run as the desktop user after /home/ubuntu has been mounted.
set -eu

APP_HOME=${HOME:?HOME must be set}
LOCAL_DIR="${APP_HOME}/.local"
BIN_DIR="${LOCAL_DIR}/bin"
HELPER_DIR="${LOCAL_DIR}/lib/onboard-bwrap"
APP_DIR="${LOCAL_DIR}/share/applications"

mkdir -p "${BIN_DIR}" "${HELPER_DIR}" "${APP_DIR}"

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
export LOCPATH=/usr/share/locale-langpack:/usr/share/locale
export TEXTDOMAINDIR=/usr/share/locale-langpack
export PATH="${HELPER_DIR}:\${PATH}"
exec ${target} "\$@"
EOF
    elif [ "${name}" = onboard ]; then
        cat > "${BIN_DIR}/${name}" <<EOF
#!/bin/sh
set -eu
export PATH="${HELPER_DIR}:\${PATH}"
case " \$* " in *" --startup-delay "*|*" --startup-delay="*) ;; *) set -- --startup-delay 3.0 "\$@" ;; esac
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

for desktop_file in \
    org.remmina.Remmina.desktop \
    org.remmina.Remmina-file.desktop \
    remmina-gnome.desktop; do
    source="/usr/share/applications/${desktop_file}"
    target="${APP_DIR}/${desktop_file}"
    if [ -f "${source}" ]; then
        cp -f "${source}" "${target}"
        sed -i "s#^Exec=remmina#Exec=${BIN_DIR}/remmina#" "${target}"
    fi
done

if command -v update-desktop-database >/dev/null 2>&1; then
    update-desktop-database "${APP_DIR}" 2>/dev/null || true
fi

printf 'Desktop application repair completed for %s\n' "${APP_HOME}"
printf 'Remmina uses locale %s and the compatible bwrap wrapper\n' 'zh_CN.UTF-8'
