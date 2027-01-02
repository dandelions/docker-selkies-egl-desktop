#!/bin/sh
# Start Onboard without registering its global XInput listener by default.
set -eu

if command -v gsettings >/dev/null 2>&1; then
    if [ "${SELKIES_ONBOARD_USE_XINPUT:-false}" != "true" ]; then
        gsettings set org.onboard.keyboard input-event-source GTK >/dev/null 2>&1 || true
    fi
    if [ "${SELKIES_ONBOARD_USE_XTEST:-false}" != "true" ]; then
        gsettings set org.onboard.keyboard key-synth AT-SPI >/dev/null 2>&1 || true
    fi
fi

input_source=unknown
key_synth=unknown
docking=unknown
force_to_top=unknown
if command -v gsettings >/dev/null 2>&1; then
    input_source=$(gsettings get org.onboard.keyboard input-event-source 2>/dev/null || printf unknown)
    key_synth=$(gsettings get org.onboard.keyboard key-synth 2>/dev/null || printf unknown)
    docking=$(gsettings get org.onboard.window docking-enabled 2>/dev/null || printf unknown)
    force_to_top=$(gsettings get org.onboard.window force-to-top 2>/dev/null || printf unknown)
fi
printf '[selkies-onboard] input-event-source=%s key-synth=%s docking-enabled=%s force-to-top=%s\n' \
    "${input_source}" "${key_synth}" "${docking}" "${force_to_top}" >&2

case " $* " in
    *" --quirks "*|*" --quirks="*) ;;
    *) set -- --quirks metacity "$@" ;;
esac

exec /usr/bin/onboard "$@"
