from pathlib import Path

path = Path("web/selkies-web-core/selkies-ws-core.ts")
source = path.read_text()

marker = "function resumeCarriedPipelines(): void {"
helper = r'''/**
 * Send a video stop only for an intentional pause or a hidden page. A visible
 * controller that has not explicitly disabled video must remain streaming;
 * this also logs the source so a browser state transition can be diagnosed.
 */
function sendVideoStop(reason: string): boolean {
  const userStopped = pipelinesToggledByUser.has('video');
  console.warn(`[video] STOP_VIDEO request reason=${reason} hidden=${document.hidden} active=${isVideoPipelineActive} shared=${isSharedMode} user=${userStopped}`);
  if (!websocket || websocket.readyState !== WebSocket.OPEN) return false;
  if (!document.hidden && !isSharedMode && !userStopped && isVideoPipelineActive) {
    console.warn(`[video] STOP_VIDEO blocked while the controller page is visible (reason=${reason}).`);
    return false;
  }
  try {
    websocket.send('STOP_VIDEO');
    return true;
  } catch (error) {
    console.warn(`[video] STOP_VIDEO send failed (reason=${reason}).`, error);
    return false;
  }
}

'''
if 'function sendVideoStop(reason: string): boolean' not in source:
    if marker not in source:
        raise SystemExit('resumeCarriedPipelines marker not found')
    source = source.replace(marker, helper + marker, 1)

replacements = [
    (
        "if (carried.toggled.has('video') && !carried.video && websocket && websocket.readyState === WebSocket.OPEN) {\n    websocket.send('STOP_VIDEO');",
        "if (carried.toggled.has('video') && !carried.video && document.hidden && websocket && websocket.readyState === WebSocket.OPEN) {\n    sendVideoStop('carried user video pause');",
    ),
    (
        "if (untouched('video') && !startsOn('video_on_start', true) && isVideoPipelineActive) {",
        "if (untouched('video') && !startsOn('video_on_start', true) && document.hidden && isVideoPipelineActive) {",
    ),
    (
        "websocket.send('STOP_VIDEO');\n    isVideoPipelineActive = false;",
        "sendVideoStop('tab hidden');\n    isVideoPipelineActive = false;",
    ),
    (
        "try { websocket.send('STOP_VIDEO'); } catch (_) {}\n          clearVideoCanvasVisually();",
        "sendVideoStop('shared tab hidden');\n          clearVideoCanvasVisually();",
    ),
    (
        "websocket.send('STOP_VIDEO');\n                     setTimeout((): void => {",
        "sendVideoStop('shared initial state');\n                     setTimeout((): void => {",
    ),
    (
        "                 websocket.send('STOP_VIDEO');\n                 setTimeout((): void => {",
        "                 if (document.hidden) websocket.send('STOP_VIDEO');\n                 setTimeout((): void => {",
    ),
]
for old, new in replacements:
    if old in source:
        source = source.replace(old, new, 1)

path.write_text(source)
