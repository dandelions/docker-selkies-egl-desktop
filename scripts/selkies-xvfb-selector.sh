#!/bin/bash
# Select the official Xvfb by default; opt into the patched XLibre build.
set -eu

if [ "${SELKIES_USE_XLIBRE_XTEST_FIX:-false}" = "true" ] || \
   [ "${SELKIES_USE_XLIBRE_XTEST_FIX:-false}" = "1" ]; then
    export LD_LIBRARY_PATH="/opt/selkies-xlibre/lib${LD_LIBRARY_PATH:+:${LD_LIBRARY_PATH}}"
    exec /opt/selkies-xlibre/bin/Xvfb "$@"
fi

exec /usr/bin/Xvfb "$@"
