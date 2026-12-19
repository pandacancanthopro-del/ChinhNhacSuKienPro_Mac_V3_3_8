const fs=require('fs'),vm=require('vm'),assert=require('assert'),path=require('path');
const src=fs.readFileSync(path.join(__dirname,'../Sources/TVPlayback.swift'),'utf8');
const session='DEMO-GENERATION';
const js=src.match(/<script>([\s\S]*?)<\/script>/)[1]
 .replaceAll('\\(captionsEnabled ? "true":"false")','false')
 .replaceAll('\\(captionsEnabled ? 1:0)','0')
 .replaceAll('\\(id.uuidString)',session)
 .replaceAll('\\(video)','exampleID01');
const actions=[],messages=[];let opts,tick,activeCaption=false,now=1000,actualVolume=70,actualMuted=false;
class Player{
 constructor(_,o){opts=o;}
 setVolume(v){actualVolume=v;actions.push(['volume',v]);}
 getVolume(){return actualVolume;}
 isMuted(){return actualMuted;}
 mute(){actualMuted=true;actions.push(['mute']);}
 unMute(){actualMuted=false;actions.push(['unmute']);}
 playVideo(){actions.push(['play']);}
 pauseVideo(){actions.push(['pause']);}
 stopVideo(){actions.push(['stop']);}
 seekTo(t){actions.push(['seek',t]);}
 getCurrentTime(){return 30;}
 getDuration(){return 120;}
 getOptions(){return activeCaption?['captions']:[];}
 loadModule(){activeCaption=true;actions.push(['captionsOn']);opts.events.onApiChange();}
 unloadModule(){activeCaption=false;actions.push(['captionsOff']);opts.events.onApiChange();}
}
const ctx=vm.createContext({window:{webkit:{messageHandlers:{player:{postMessage:m=>messages.push(m)}}}},YT:{Player},Date:{now:()=>now},setInterval:fn=>{tick=fn}});
vm.runInContext(js,ctx);vm.runInContext('onYouTubeIframeAPIReady()',ctx);
assert.equal(opts.playerVars.autoplay,0);
opts.events.onReady();assert.deepEqual(messages,[session+'|ready|']);assert.equal(actions.length,0);
vm.runInContext("begin(0,30,'play',false)",ctx);
assert.deepEqual(actions,[['volume',0],['mute'],['captionsOff'],['seek',30],['play']]);
opts.events.onStateChange({data:3});opts.events.onStateChange({data:1});tick();opts.events.onStateChange({data:2});
assert(messages.includes(session+'|buffering|'));assert(messages.includes(session+'|playing|'));assert(messages.includes(session+'|paused|'));
assert(messages.includes(session+'|progress|30,120'));
actions.length=0;vm.runInContext("begin(25,0,'pause',true)",ctx);
assert.deepEqual(actions,[['volume',25],['unmute'],['captionsOn'],['pause']]);
// Changing CC must not reload the player, seek, play, pause or alter audio.
actions.length=0;vm.runInContext('captions(false)',ctx);assert.deepEqual(actions,[['captionsOff']]);
actions.length=0;activeCaption=true;now+=800;opts.events.onApiChange();assert.deepEqual(actions,[['captionsOff']]);
actions.length=0;now+=800;tick();assert.deepEqual(actions,[],'inactive module should not be unloaded again');
vm.runInContext('captions(true)',ctx);assert.deepEqual(actions,[['captionsOn']]);
actions.length=0;now+=800;tick();opts.events.onApiChange();assert.deepEqual(actions,[],'caption preference enabled must prevent auto-unload');
// FX audits read first; no writes if the gain and mute are already correct.
actions.length=0;now+=1000;vm.runInContext('auditVolume(true)',ctx);
assert.deepEqual(actions,[]);assert(messages.some(m=>m.includes('target=25% matched')));
actualVolume=12;vm.runInContext('auditVolume(false)',ctx);
assert.deepEqual(actions,[['volume',25],['unmute']]);assert.equal(actualVolume,25);
actions.length=0;now+=1000;actualMuted=true;vm.runInContext('auditVolume(false)',ctx);
assert.deepEqual(actions,[['volume',25],['unmute']]);
vm.runInContext('vol(64)',ctx);actions.length=0;actualVolume=30;vm.runInContext('auditVolume(false)',ctx);
assert.deepEqual(actions,[],'settle delay must not fight intentional fader changes');
now+=1000;vm.runInContext('auditVolume(false)',ctx);
assert.deepEqual(actions,[['volume',64],['unmute']],'repair to newest value, not a pre-FX snapshot');
vm.runInContext('vol(0)',ctx);actions.length=0;now+=1000;actualVolume=10;actualMuted=false;vm.runInContext('auditVolume(false)',ctx);
assert.deepEqual(actions,[['volume',0],['mute']],'explicit mute and fade-out must remain silent');
opts.events.onError({data:150});assert(messages.includes(session+'|error|150'));
opts.events.onStateChange({data:0});assert(messages.includes(session+'|ended|'));
console.log('PASS: player awaits native readiness, applies mute/volume before play, resumes position, and tags state/progress/error events; caption switches, and read-before-write audio audit preserving the latest volume/mute.');
