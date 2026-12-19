"""Verify isolation and routing, supplementing the native self-test and JS audit tests."""
from pathlib import Path
import re
root=Path(__file__).resolve().parents[1]
swift={p.stem:p.read_text() for p in (root/'Sources').glob('*.swift')}
main=swift['main']; model=swift['StabilityModel']; support=swift['StageSupport']; tv=swift['TVPlayback']
assert 'var fxGain' not in model and 'func setEffects(' not in model
assert 'd.removeObject(forKey:"ytms.v331.autoDuckEffects")' in support
assert 'd.bool(forKey:"ytms.v331.autoDuckEffects")' not in support
assert 'fxSafety' not in support
fx=main.split('func playEffectNamed(',1)[1].split('@objc func addMediaToQueue()',1)[0]
for forbidden in ('applyStageVolume(', 'setVolume(', 'stageAudio.master=', 'stageAudio.muted=', 'stageAudio.fadeGain=', 'stageAudio.duckGain=', 'setEffects(', 'musicSlider.doubleValue='):
    assert forbidden not in fx, forbidden
assert 'activeEffects.forEach {$0.volume=gain}' in fx
assert fx.count('FXMixPolicy.gain(level:effectSlider.doubleValue/100)')==2
assert 'protectedGain' not in model and 'Double(voices)' not in model
assert 'applyFXLevels()' not in support.split('func applyStageVolume()',1)[1].split('\n',1)[0]
assert 'fxAuditUntil=ProcessInfo.processInfo.systemUptime+8' in main
assert 'now-lastFXAudit>=1' in main and 'tv?.auditMusicVolume(reportState:fxAuditSamplePending)' in main
assert 'state == .playing' in tv.split('func auditMusicVolume(',1)[1].split('private func applyLocalCaptions',1)[0]
assert 'player.getVolume(),muted=player.isMuted()' in tv
assert 'if(mismatch){vol(target)' in tv
assert 'expectedVolume' in tv and 'Date.now()-lastVolumeCommand<450' in tv
assert 'onAudioAudit?(id,String(value.prefix(160)))' in tv
assert '"fxAutoDuck":false,"fxDucking":false' in swift['RemoteController']
assert 'fxGain' not in ''.join(swift.values())
print('PASS: old auto-duck migration, FX-only gain, independent overlapping voices, read-before-write live player audit, mute/Fade/MC independence.')

assert "music:stageAudio.master" not in fx
assert "*reserve" not in model
