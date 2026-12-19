const fs=require('fs'),vm=require('vm'),assert=require('assert'),path=require('path');
const src=fs.readFileSync(path.join(__dirname,'../Sources/main.swift'),'utf8').split('func updatePreview(_ song:Song)')[1].split('func updateProgress(')[0];
const js=src.match(/<script>([\s\S]*?)<\/script>/)[1]
 .replaceAll('\\(hideAutoCaptions ? "false":"true")','false')
 .replaceAll('\\(hideAutoCaptions ? 0:1)','0')
 .replaceAll('\\(id)','testVideoID');
const actions=[];let opts,player,activeCaption=true,now=1000;
class Player{
 constructor(_,o){opts=o;player=this;}
 mute(){actions.push('mute');}
 playVideo(){actions.push('play');}
 pauseVideo(){actions.push('pause');}
 seekTo(){actions.push('seek');}
 getCurrentTime(){return 30;}
 getPlayerState(){return 1;}
 getOptions(){return activeCaption?['captions']:[];}
 loadModule(){activeCaption=true;actions.push('show');opts.events.onApiChange();}
 unloadModule(){activeCaption=false;actions.push('hide');opts.events.onApiChange();}
}
const ctx=vm.createContext({YT:{Player},Date:{now:()=>now}});
vm.runInContext(js,ctx);vm.runInContext('onYouTubeIframeAPIReady()',ctx);
assert.equal(opts.playerVars.cc_load_policy,0);
opts.events.onReady({target:player});assert.deepEqual(actions,['mute','hide','play']);
actions.length=0;
vm.runInContext('previewCaptions(true)',ctx);assert.deepEqual(actions,['show']);
actions.length=0;now+=1000;vm.runInContext('sync(30,true,true)',ctx);assert.deepEqual(actions,[]);
vm.runInContext('sync(30,true,false)',ctx);assert.deepEqual(actions,['hide'],'sync recovers preference change during new page load');
actions.length=0;activeCaption=true;now+=1000;opts.events.onApiChange();assert.deepEqual(actions,['hide']);
actions.length=0;now+=1000;vm.runInContext('sync(30,true,false)',ctx);assert.deepEqual(actions,[]);
console.log('PASS: muted preview applies saved caption setting, live toggle and late module suppression without reloading or changing playback.');
