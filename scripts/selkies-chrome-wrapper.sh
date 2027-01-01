#!/bin/sh
# Keep Chrome from attaching to the desktop Fcitx XIM server.
set -eu

export XMODIFIERS='@im=none'
export GTK_IM_MODULE=xim
export QT_IM_MODULE=xim

exec /usr/bin/google-chrome-stable "$@"
