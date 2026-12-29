# XLibre XTEST input patch

`xlibre-xtest-input-queue.patch` changes only `Xext/xtest/xtest.c`. It routes
synthetic XTEST events through the normal MI event queue so the slave event is
copied to the master device and the core pointer sprite is updated. It does not
change Xvfb startup options, RandR limits, screen-size handling, glamor, or the
input scheduler.

## Required validation

Apply the patch to the exact XLibre source revision used by the build and build
Xvfb. Before deploying it, run both checks below against that built Xvfb:

1. Input regression: `xdotool mousemove 300 300; xdotool click 1` must update the
   core pointer location, and `xev -root` must receive `MotionNotify`,
   `ButtonPress`, and `ButtonRelease`.
2. Display regression: `xrandr --query` must retain the pre-patch maximum screen
   dimensions and include the requested desktop mode (for example 1904x816).
   Selkies must capture the requested width rather than remaining at 1280 pixels.

The patch is a candidate until both checks pass on the built Xvfb. Do not enable
`-dumbSched` as a workaround; it changes the X server scheduling behavior and
caused unacceptable desktop latency in this deployment.
