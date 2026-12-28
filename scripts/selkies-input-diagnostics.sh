#!/bin/bash
# Record X11 input state without injecting or modifying any events.
set -u

export DISPLAY="${DISPLAY:-:20}"
now=$(date --iso-8601=seconds 2>/dev/null || date)
printf '[selkies-input] timestamp=%s display=%s\n' "${now}" "${DISPLAY}"

if command -v xdpyinfo >/dev/null 2>&1; then
    xdpyinfo 2>/dev/null | sed -n -E 's/^vendor string:|^vendor release number:|^    XInputExtension$|^    XTEST$/[selkies-input] &/p' || true
fi

if command -v xinput >/dev/null 2>&1; then
    xtest_id=$(xinput list 2>/dev/null | sed -n 's/.*Virtual core XTEST pointer.*id=\([0-9][0-9]*\).*/\1/p' | head -n 1)
    core_id=$(xinput list 2>/dev/null | sed -n 's/.*Virtual core pointer[[:space:]].*id=\([0-9][0-9]*\).*/\1/p' | head -n 1)
    printf '[selkies-input] devices core_pointer=%s xtest_pointer=%s\n' "${core_id:-unknown}" "${xtest_id:-unknown}"
    for device_id in "${xtest_id:-}" "${core_id:-}"; do
        [ -n "${device_id}" ] || continue
        printf '[selkies-input] xinput_state device=%s\n' "${device_id}"
        xinput query-state "${device_id}" 2>&1 | sed 's/^/[selkies-input] /' || true
    done
fi

if command -v xdotool >/dev/null 2>&1; then
    printf '[selkies-input] core_location '
    xdotool getmouselocation 2>&1 | sed 's/^/[selkies-input] /' || true
fi

if command -v xprop >/dev/null 2>&1; then
    xprop -root _NET_ACTIVE_WINDOW 2>&1 | sed 's/^/[selkies-input] /' || true
fi

ps -o pid,etimes,args -C Xvfb -C kwin_x11 -C plasmashell -C selkies 2>/dev/null | sed 's/^/[selkies-input] /' || true
