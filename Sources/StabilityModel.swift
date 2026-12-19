import Foundation

// UUID survives renames and reordering; older V2.x/V3.x JSON remains readable.
struct Song: Codable, Equatable {
    var id:UUID
    var title:String
    var url:String
    init(id:UUID=UUID(),title:String,url:String) {self.id=id;self.title=title;self.url=url}
    enum CodingKeys:String,CodingKey {case id,title,url}
    init(from decoder:Decoder) throws {
        let c=try decoder.container(keyedBy:CodingKeys.self)
        id=(try? c.decode(UUID.self,forKey:.id)) ?? UUID()
        title=try c.decode(String.self,forKey:.title)
        url=try c.decode(String.self,forKey:.url)
    }
}
enum StagePlaybackState:String,Codable {
    case idle, loading, buffering, playing, paused, stopped, ended, failed
    var label:String {
        switch self {
        case .idle:return "Chưa phát"
        case .loading:return "Đang tải"
        case .buffering:return "Đang chờ dữ liệu"
        case .playing:return "Đang phát"
        case .paused:return "Tạm dừng"
        case .stopped:return "Đã dừng"
        case .ended:return "Đã hết bài"
        case .failed:return "Lỗi phát"
        }
    }
}
struct PlaybackAttempt {
    let generation:UUID
    let queueID:UUID?
    private(set) var confirmed=false
    private(set) var finished=false
    init(generation:UUID,queueID:UUID?) {self.generation=generation;self.queueID=queueID}
    mutating func confirm(_ incoming:UUID)->UUID? {
        guard incoming==generation,!confirmed else{return nil}
        confirmed=true;return queueID
    }
    mutating func finish(_ incoming:UUID)->Bool {
        guard incoming==generation,!finished else{return false}
        finished=true;return true
    }
    func canRemoveOnEnd(keep:Bool)->Bool {finished && confirmed && !keep && queueID != nil}
}
// Queue cursor is separate from the stored playlist. A retained song must not
// cause auto-next to loop back to row zero. A removed anchor keeps its successor.
struct QueueCursor {
    private(set) var anchor:UUID?
    private var boundary=0
    mutating func select(_ id:UUID?,in queue:[Song]) {
        anchor=id
        boundary=id.flatMap{key in queue.firstIndex(where:{$0.id==key})}.map{$0+1} ?? 0
    }
    mutating func reconcile(_ old:[Song],_ new:[Song]) {
        guard let id=anchor else {boundary=0;return}
        if let current=new.firstIndex(where:{$0.id==id}) {boundary=current+1;return}
        let split=old.firstIndex(where:{$0.id==id}).map{$0+1} ?? min(boundary,old.count)
        let later=Set(old.dropFirst(split).map{$0.id})
        if let successor=new.firstIndex(where:{later.contains($0.id)}) {boundary=successor;return}
        let earlier=Set(old.prefix(split).map{$0.id})
        boundary=new.lastIndex(where:{earlier.contains($0.id)}).map{$0+1} ?? 0
    }
    func start(in queue:[Song])->Int {
        if let id=anchor,let i=queue.firstIndex(where:{$0.id==id}) {return i+1}
        return min(max(0,boundary),queue.count)
    }
}
// A click on Thu gọn must not bounce open under the same pointer; leave the
// bottom activation region once before a hover can reveal it again.
struct DockHoverState {
    private(set) var armed=false
    private(set) var temporary=false
    mutating func didCollapse(pointerNear:Bool) {armed = !pointerNear;temporary=false}
    mutating func shouldReveal(pointerNear:Bool)->Bool {
        if !pointerNear {armed=true;return false}
        guard armed else{return false}
        armed=false;temporary=true;return true
    }
    mutating func pinOpen(){temporary=false}
    static func isNear(x:Double,y:Double,width:Double,height:Double,below:Double=0)->Bool {
        width>0 && height>0 && x>=0 && x<=width && y >= -max(0,below) && y<=min(72,height)
    }
}
struct StageAudio {
    var master:Double=0.7
    var fadeGain:Double=1
    var duckGain:Double=1
    var muted=false
    static func unit(_ n:Double)->Double {n.isFinite ? max(0,min(1,n)) : 0}
    var effective:Double {muted ? 0 : Self.unit(master)*Self.unit(fadeGain)*Self.unit(duckGain)}
    var duckTarget:Double {master>0 ? min(1,0.15/master) : 1}
}
// Independent FX channel: only the operator's FX slider controls gain.
enum FXMixPolicy {
    static func gain(level:Double)->Double { StageAudio.unit(level) }
}
// Single screen or the screen shared with the operator gets the dock.
// Primary is the fallback only when the operator window has no screen.
enum StageDisplayMode {
    static func showsControls(count:Int,target:String,primary:String?,operatorScreen:String?)->Bool {
        if count<=1 {return true}
        guard let active=operatorScreen ?? primary else{return false}
        return target==active
    }
    static func dockHeight(collapsed:Bool)->Double {collapsed ? 40:200}
    static func reservedHeight(total:Double,requested:Double)->Double {max(0,min(total,requested))}
}
struct StageSession:Codable {
    var schema=1
    var savedAt:Date=Date()
    var queue:[Song]
    var quickSlots:[Song?]
    var current:Song?
    var position:Double
    var music:Double
    var effects:Double
    var muted:Bool
    var hidden:[String]
    var customEffects:[String:String]
    // Optional for backward-compatible imports of older StageSession JSON.
    var keepCompletedQueue:Bool?=nil
    var completedQueueIDs:[UUID]?=nil
}
enum StabilitySelfTest {
    static func run()->Bool {
        let data=Data("[{\"title\":\"A\",\"url\":\"https://youtu.be/dQw4w9WgXcQ\"}]".utf8)
        guard let old=try? JSONDecoder().decode([Song].self,from:data),let first=old.first else{return false}
        let generation=UUID();var a=PlaybackAttempt(generation:generation,queueID:first.id)
        guard a.confirm(UUID())==nil,!a.confirmed,a.confirm(generation)==first.id,a.confirm(generation)==nil else{return false}
        guard let encoded=try? JSONEncoder().encode(old),let read=try? JSONDecoder().decode([Song].self,from:encoded),read==old else{return false}
        var sound=StageAudio(master:0.4,fadeGain:1,duckGain:1,muted:true)
        guard sound.effective==0 else{return false}
        sound.muted=false;sound.fadeGain=0;guard sound.effective==0 else{return false}
        sound.fadeGain=1;guard abs(sound.effective-0.4)<0.00001 else{return false}
        sound.duckGain=sound.duckTarget;guard abs(sound.effective-0.15)<0.00001 else{return false}
        // Music, mute, MC and Fade never enter the FX gain calculation.
        for master in [0.0,0.5,0.7,0.9,1.0] {
            var music=StageAudio(master:master)
            for level in [0.0,0.25,0.5,1.0] {
                guard FXMixPolicy.gain(level:level)==level, music.effective==master else{return false}
                music.muted=true
                guard FXMixPolicy.gain(level:level)==level, music.effective==0 else{return false}
                music.muted=false
            }
        }
        guard FXMixPolicy.gain(level:2)==1, FXMixPolicy.gain(level:-1)==0 else{return false}
        guard StageDisplayMode.showsControls(count:1,target:"a",primary:"a",operatorScreen:"a"),
              StageDisplayMode.showsControls(count:2,target:"a",primary:"a",operatorScreen:"a"),
              StageDisplayMode.showsControls(count:2,target:"b",primary:"a",operatorScreen:"b"),
              !StageDisplayMode.showsControls(count:2,target:"b",primary:"a",operatorScreen:"a"),
              !StageDisplayMode.showsControls(count:2,target:"a",primary:"a",operatorScreen:"b"),
              StageDisplayMode.showsControls(count:2,target:"a",primary:"a",operatorScreen:nil),
              StageDisplayMode.dockHeight(collapsed:false)==200,
              StageDisplayMode.dockHeight(collapsed:true)==40,
              StageDisplayMode.reservedHeight(total:80,requested:200)==80,
              StageDisplayMode.reservedHeight(total:768,requested:0)==0 else{return false}
        let b=Song(title:"B",url:"https://youtu.be/abcdefghijk"),c=Song(title:"C",url:"https://youtu.be/lmnopqrstuv")
        var cursor=QueueCursor()
        let playlist=[first,b,c]
        cursor.select(first.id,in:playlist)
        guard cursor.start(in:playlist)==1 else{return false}
        // Keep mode: start B next, not A. Remove mode: B shifts to row zero.
        cursor.reconcile(playlist,[b,c]);guard cursor.start(in:[b,c])==0 else{return false}
        cursor.select(b.id,in:[b,c]);cursor.reconcile([b,c],[c]);guard cursor.start(in:[c])==0 else{return false}
        cursor.select(c.id,in:[c]);guard cursor.start(in:[c])==1 else{return false}
        cursor.reconcile([c],[]);cursor.reconcile([],[b]);guard cursor.start(in:[b])==0 else{return false}
        cursor.select(b.id,in:playlist);guard cursor.start(in:playlist)==2 else{return false}
        cursor.reconcile(playlist,[b,first,c]);guard cursor.start(in:[b,first,c])==1 else{return false}
        cursor.select(nil,in:playlist);guard cursor.start(in:playlist)==0 else{return false}
        var attempt=PlaybackAttempt(generation:generation,queueID:first.id)
        guard !attempt.finish(UUID()),attempt.confirm(generation)==first.id,attempt.finish(generation),
              !attempt.finish(generation),!attempt.canRemoveOnEnd(keep:true),attempt.canRemoveOnEnd(keep:false) else{return false}
        var unplayed=PlaybackAttempt(generation:generation,queueID:first.id)
        guard unplayed.finish(generation),!unplayed.canRemoveOnEnd(keep:false) else{return false}
        var hover=DockHoverState();hover.didCollapse(pointerNear:true)
        guard !hover.shouldReveal(pointerNear:true),!hover.shouldReveal(pointerNear:false),
              hover.shouldReveal(pointerNear:true),hover.temporary else{return false}
        hover.pinOpen();guard !hover.temporary else{return false}
        hover.didCollapse(pointerNear:false);guard hover.shouldReveal(pointerNear:true),
              DockHoverState.isNear(x:300,y:64,width:900,height:700),
              DockHoverState.isNear(x:300,y:-40,width:900,height:700,below:50),
              !DockHoverState.isNear(x:300,y:-60,width:900,height:700,below:50),
              !DockHoverState.isNear(x:300,y:90,width:900,height:700),
              !DockHoverState.isNear(x:901,y:5,width:900,height:700) else{return false}
        let snapshot=StageSession(queue:old,quickSlots:[first,nil],current:first,position:25,music:0.4,effects:0.6,muted:true,hidden:["fx"],customEffects:[:])
        guard let blob=try? JSONEncoder().encode(snapshot),
              let restored=try? JSONDecoder().decode(StageSession.self,from:blob),
              restored.schema==1,restored.queue==old,restored.quickSlots==snapshot.quickSlots,
              restored.current==first,restored.position==25,restored.muted,
              restored.hidden==["fx"],restored.keepCompletedQueue==nil,restored.completedQueueIDs==nil else{return false}
        var newSnapshot=snapshot
        newSnapshot.keepCompletedQueue=false;newSnapshot.completedQueueIDs=[first.id]
        guard let newBlob=try? JSONEncoder().encode(newSnapshot),
              let newRead=try? JSONDecoder().decode(StageSession.self,from:newBlob),
              newRead.keepCompletedQueue==false,newRead.completedQueueIDs==[first.id] else{return false}
        return true
    }
}
