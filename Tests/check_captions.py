"""Static native wiring and real embedded preview script simulation."""
from pathlib import Path
import subprocess,plistlib,re
root=Path(__file__).resolve().parents[1]
swift={p.stem:p.read_text() for p in (root/'Sources').glob('*.swift')}
main=swift['main']
assert 'checkboxWithTitle:"Ẩn phụ đề tự động"' in main
assert 'r6.addArrangedSubview(captionsCheck)' in main
assert 'registerLayout("button.captions"' in main
assert 'var hideAutoCaptions=true' in main
assert 'd.object(forKey:"ytms.v334.hideAutoCaptions") as? Bool ?? true' in swift['StageSupport']
handler=main.split('func setHideAutoCaptions(',1)[1].split('@objc func toggleCaptions()',1)[0]
assert 'UserDefaults.standard.set(hide,forKey:"ytms.v334.hideAutoCaptions")' in handler
assert 'tv?.setCaptions(!hide)' in handler and 'previewCaptions(' in handler and 'refreshDockPlayback()' in handler
assert not re.search(r'\.play\(|\.seek\(|\.setVolume\(|\.loadHTMLString\(',handler)
assert main.count('t.setCaptions(!hideAutoCaptions)')==2
assert 'setHideAutoCaptions(!hideAutoCaptions)' in swift['StageUI']
assert 'caption' in swift['SingleScreenDock'] and 'header.addArrangedSubview(captionsButton)' in swift['SingleScreenDock']
assert 'captionsButton.state=c.hideAutoCaptions ? .on:.off' in swift['SingleScreenDock']
assert 'case "captionHide":' in swift['RemoteController']
assert '"hideAutoCaptions":hideAutoCaptions' in swift['RemoteController']
assert 'forMediaCharacteristic:.legible' in swift['TVPlayback'] and 'item.select(nil,in:group)' in swift['TVPlayback']
workflow=(root/'.github/workflows/build-macos-pkg.yml').read_bytes()
assert workflow==(root/'WORKFLOW_COPY_3_3_8.txt').read_bytes()
assert b'Tests/check_captions.py' in workflow
with (root/'Info.plist').open('rb') as f:info=plistlib.load(f)
assert info['CFBundleShortVersionString']=='3.3.8' and info['CFBundleVersion']=='14'
subprocess.run(['node',str(root/'Tests/preview_captions_test.cjs')],check=True)
print('PASS: caption checkbox, saved choice, LED/preview/dock/phone synchronization, independent audio, workflow.')
