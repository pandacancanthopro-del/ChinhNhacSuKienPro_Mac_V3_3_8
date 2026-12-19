"""Static regressions for end-only deletion, queue cursor and hover reveal.
The pure Swift self-test in StabilityModel also runs in the native GitHub workflow.
"""
from pathlib import Path
import plistlib
root=Path(__file__).resolve().parents[1]
main=(root/'Sources/main.swift').read_text()
model=(root/'Sources/StabilityModel.swift').read_text()
support=(root/'Sources/StageSupport.swift').read_text()
dock=(root/'Sources/SingleScreenDock.swift').read_text()
ui=(root/'Sources/StageUI.swift').read_text()
remote=(root/'Sources/RemoteController.swift').read_text()
web=(root/'Resources/Remote.html').read_text()
# No queue deletion at the beginning of playback.
handler=main.split('func handleStagePlayback(',1)[1].split('@objc func openTV()',1)[0]
started=handler.split('if state == .playing {',1)[1].split('} else if state == .failed {',1)[0]
ended=handler.split('} else if state == .ended {',1)[1]
assert 'queue.remove' not in started
assert 'queue.remove(at:index)' in ended and 'attempt.canRemoveOnEnd(keep:keepCompletedQueue)' in ended
assert 'finished && confirmed && !keep && queueID != nil' in model
assert 'attempt.finish(id)' in handler and 'id==currentPlaybackID' in handler
assert 'queueCursor.reconcile(queueRevisionContents,queue)' in main
assert 'let start=queueCursor.start(in:queue)' in main and 'nextQueueIndex()' in ui
assert 'checkboxWithTitle:"Giữ bài đã phát"' in main
assert 'object(forKey:"ytms.v333.keepCompletedQueue") as? Bool ?? true' in support
assert 'd.set(completedQueueIDs.map' in main and 'stringArray(forKey:"ytms.v333.completedQueueIDs")' in main
assert 'keepCompletedQueue:Bool?=nil' in model
assert 'case "keepQueue":' in remote and 'id="keepQueue"' in web
assert '"completed":completedQueueIDs.contains(song.id)' in remote
# Timer still runs when collapsed, auto-hide checkbox is not required for reveal.
timer=dock.split('func startAutoCollapse()',1)[1].split('func stopAutoCollapse()',1)[0]
assert 'guard autoCollapse' not in timer and 'timeInterval:0.20' in timer
assert 'if collapsed {' in dock and 'hoverState.shouldReveal' in dock and 'collapse(false,fromHover:true)' in dock
assert 'hoverState.didCollapse(pointerNear:' in dock and 'armed = !pointerNear' in model
assert 'w.convertPoint(fromScreen:NSEvent.mouseLocation)' in dock
assert 'bottomInset' in dock and 'pointerNearEdge(mouse)' in dock
assert 'progress.trackingMouse' in dock and 'trackingMenu' in dock and 'NSEvent.pressedMouseButtons' in dock
assert 'temporary ? 3:6' in dock
assert 'stopAutoCollapse()' in dock and 'dock?.stopAutoCollapse()' in dock
with (root/'Info.plist').open('rb') as f: info=plistlib.load(f)
assert info['CFBundleShortVersionString']=='3.3.8' and info['CFBundleVersion']=='14'
assert info['CFBundleIdentifier']=='vn.vitinhtrinhnuisap.youtubemultiscreen'
assert info['LSMinimumSystemVersion']=='11.0'
print('PASS: end-only queue deletion, persisted choice/marks, cursor, hover reveal, unchanged bundle identity.')
