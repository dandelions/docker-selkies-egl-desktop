#!/bin/bash
# Collect diagnostics without treating client-requested pauses as failures.
set -u

monitor_logs() {
    local diagnostics=$1 line last_snapshot=-30

    while IFS= read -r line || [[ -n ${line} ]]; do
        printf '%s\n' "${line}"
        case "${line}" in
            ERROR:ws:*'Failed to start capture for '*|WARN:ws:'Capture for '*' has delivered no frame in '*|\
            *'EventToCore: Not implemented yet'*|*'GetCursorImage'*|*'Backpressure TRIGGERED'*)
                if (( SECONDS - last_snapshot >= 30 )); then
                    last_snapshot=${SECONDS}
                    printf '[selkies-watchdog] collecting diagnostics for: %s\n' "${line}" >&2
                    timeout --kill-after=1s 3s "${diagnostics}" </dev/null >&2 &
                fi
                ;;
        esac
    done
    wait
}

# Keep Selkies as the process directly supervised by s6.
exec "${1:-/etc/selkies-entrypoint.sh}" > >(monitor_logs "${2:-/usr/local/bin/selkies-input-diagnostics}") 2>&1
