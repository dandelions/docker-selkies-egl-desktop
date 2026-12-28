#!/bin/bash
# Restart only Selkies when a video stop does not recover in time.
set -u

entrypoint=/etc/selkies-entrypoint.sh
stop_timeout=${SELKIES_VIDEO_STOP_TIMEOUT:-15}
fifo=/run/selkies-watchdog.fifo

rm -f "${fifo}"
mkfifo "${fifo}"
cleanup() {
    rm -f "${fifo}"
}
trap cleanup EXIT TERM INT

"${entrypoint}" >"${fifo}" 2>&1 &
selkies_pid=$!
stop_at=0
exec 3<"${fifo}"

while kill -0 "${selkies_pid}" 2>/dev/null; do
    if IFS= read -r -t 1 -u 3 line; then
        printf '%s\n' "${line}"
        now=$(date +%s)
        case "${line}" in
            *'Received STOP_VIDEO for '*|*'Stopping stream.'*)
                if [ "${stop_at}" -eq 0 ]; then
                    stop_at="${now}"
                    printf '[selkies-watchdog] video stop detected; waiting %ss for recovery\n' "${stop_timeout}" >&2
                    /usr/local/bin/selkies-input-diagnostics >&2 || true
                fi
                ;;
            *'EventToCore: Not implemented yet'*|*'GetCursorImage'*|*'Backpressure TRIGGERED'*)
                /usr/local/bin/selkies-input-diagnostics >&2 || true
                ;;
            *'Received START_VIDEO for '*|*'Starting its stream.'*)
                stop_at=0
                ;;
        esac
    fi

    if [ "${stop_at}" -ne 0 ]; then
        now=$(date +%s)
        if [ $((now - stop_at)) -ge "${stop_timeout}" ]; then
            printf '[selkies-watchdog] video did not recover after %ss; restarting Selkies\n' "${stop_timeout}" >&2
            kill -TERM "${selkies_pid}" 2>/dev/null || true
            for _ in 1 2 3 4 5; do
                kill -0 "${selkies_pid}" 2>/dev/null || break
                sleep 1
            done
            kill -KILL "${selkies_pid}" 2>/dev/null || true
            stop_at=0
        fi
    fi
done
exec 3<&-
wait "${selkies_pid}" 2>/dev/null || true
exit 1
