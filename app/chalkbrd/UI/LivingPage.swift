import AppKit
import AVFoundation
import CoreGraphics
import Foundation
import ImageIO
import UniformTypeIdentifiers

/// A story as one file for any browser: the painted parts, how each of them moves, the voice, and a small player. As Flash did it, nothing is kept twice: however long
/// a page moves, its parts are there once.
@MainActor enum LivingPage {
    /// How often the place of a part is written down in a second; between two the player goes on evenly, unless the art moves in little jerks.
    static let steps = 15.0

    static func write(_ reels: [Reel], _ board: Board, _ order: MovieOrder, to url: URL, isLive: Bool, photo: @escaping (UUID) -> NSImage?, done: (Double) -> Void) async throws {
        var pages: [[String: Any]] = [], at = 0.0
        for (n, reel) in reels.enumerated() {
            var page = try await page(reel, board.style, order.size, isLive: isLive, photo: photo)
            (page["lasts"], page["at"]) = (rounded(reel.lasts + reel.rests, 100), rounded(at, 100))
            pages.append(page)
            at += reel.lasts + reel.rests
            done(Double(n + 1) / Double(reels.count + 1))
            await Task.yield()
            try Task.checkCancellation()
        }
        var story: [String: Any] = ["round": Alive.round, "sharp": board.style.moving.isSharp, "said": order.hasSubtitles, "pages": pages]
        if order.hasMusic {
            // One piece for the whole story. The player makes it softer while somebody speaks.
            let scenes = reels.map { (lasts: $0.lasts + $0.rests, mood: $0.page.mood) }, seed = board.id.uuidString, loud = Music.loud(below: reels.flatMap(\.voice).map(\.sound)), all = at
            let music = await Task.detached { Music.play(Music.compose(scenes, seed: seed), lasts: all, rate: Reel.rate, loud: loud) }.value
            if let packed = spoken(music, bits: 40_000) { story["music"] = "data:audio/mp4;base64," + packed.base64EncodedString() }
        }
        let data = try JSONSerialization.data(withJSONObject: story, options: [.withoutEscapingSlashes])
        let title = board.title.isEmpty ? "chalkbrd" : board.title, name = title.replacing("&", with: "&amp;").replacing("<", with: "&lt;").replacing("\"", with: "&quot;")
        // Nothing in a text may end the script it stands in.
        let html = Self.player.replacing("{{title}}", with: name).replacing("{{story}}", with: String(decoding: data, as: UTF8.self).replacing("</", with: "<\\/"))
        try Data(html.utf8).write(to: url)
        done(1)
    }

    static func page(_ reel: Reel, _ style: DrawingStyle, _ size: CGSize, isLive: Bool, photo: @escaping (UUID) -> NSImage?) async throws -> [String: Any] {
        if let card = reel.card { return try self.card(card, reel, style, size, photo) }
        guard let scene = await StageScene.make(reel.page, film: reel.page.film, isLive: isLive, style: style, width: size.width, scale: 1, always: true, photo: photo) else { try Task.checkCancellation(); throw Movie.Failure() }
        (scene.size, scene.filmAt, scene.isMovie, scene.speaking) = (size, reel.filmAt, true, { reel.speaking($0) })
        let (under, over) = Movie.layers(reel.page, style, size), pieces = scene.pieces, moving = style.moving
        // The film once, and after it one round of what goes on for ever.
        let rate = min(steps, moving.rate), ends = max(reel.voice.last.map { $0.at + Double($0.sound.count) / Reel.rate + 0.1 } ?? 0, reel.page.film.map { reel.filmAt + $0.lasts + 0.2 } ?? 1), first = Int((ends * rate).rounded(.up)), round = Int((Alive.round * rate).rounded())
        let isAlive = isLive && reel.page.isAlive, count = first + (isAlive ? round : 1)
        var tracks = pieces.map { _ in [[Double]]() }
        for i in 0..<count {
            for (k, p) in scene.places(at: Double(i) / rate).enumerated() { tracks[k].append(p) }
            if i % 60 == 0 { await Task.yield(); try Task.checkCancellation() }
        }
        var parts: [[String: Any]] = []
        for (k, p) in pieces.enumerated() {
            guard let picture = packed(p.image, isOpaque: false) else { throw Movie.Failure() }
            var part: [String: Any] = ["src": picture, "w": p.room.width, "h": p.room.height]
            // What never changes is written once: most of the page stands still.
            part["t"] = (0..<9).map { c -> Any in
                let v = tracks[k].map { rounded($0[c], c < 4 ? 10_000 : c < 6 ? 100 : 1000) }
                return v.allSatisfy { $0 == v[0] } ? v[0] as Any : v as Any
            }
            if p.alive != .still { part["live"] = ["is": p.alive.rawValue, "seed": rounded(p.seed, 10_000), "hung": p.isHung, "right": p.isRight, "left": p.isLeft, "box": [p.box.minX - p.room.minX, p.box.minY - p.room.minY, p.box.width, p.box.height].map { rounded($0, 100) }] as [String: Any] }
            if let f = p.frame { part["clip"] = [f.minX, f.minY, f.width, f.height].map { rounded($0 * Pad.wide, 100) } }
            parts.append(part)
        }
        var out: [String: Any] = ["parts": parts, "rate": rate, "first": first, "jerks": moving.rate < 20]
        if let under { out["under"] = packed(under, isOpaque: true) }
        if let over { out["over"] = packed(over, isOpaque: false) }
        let said = Subtitle.all(reel).map { [rounded($0.from, 100), rounded($0.to, 100), Subtitle.lines($0.text).joined(separator: "\n")] as [Any] }
        if !said.isEmpty { out["said"] = said }
        let sound = await Movie.sound([reel])
        if !sound.isEmpty, let voice = spoken(sound) { out["voice"] = "data:audio/mp4;base64," + voice.base64EncodedString() }
        return out
    }
    /// The title or the end: its picture, and each line of its words as a part that comes.
    private static func card(_ card: MovieCard, _ reel: Reel, _ style: DrawingStyle, _ size: CGSize, _ photo: @escaping (UUID) -> NSImage?) throws -> [String: Any] {
        guard let ground = card.ground(reel.page, style, size, photo: photo), let under = packed(ground, isOpaque: true) else { throw Movie.Failure() }
        let rate = min(steps, style.moving.rate), high = Pad.wide * Pad.height, count = Int(card.lasts * rate)
        let parts = card.lines(reel.page, style, size).enumerated().compactMap { i, line in packed(line, isOpaque: false).map { src -> [String: Any] in
            let seen = (0..<count).map { MovieCard.seen(i, at: Double($0) / rate, rate: rate) }
            func track(_ v: [Double]) -> [Double] { v.map { rounded($0, 1000) } }
            return ["src": src, "w": Pad.wide, "h": high, "t": [1, 0, 0, 1, 0, track(seen.map { MovieCard.below(style.moving.isSharp ? $0.rounded() : $0) * high }), track(style.moving.isSharp ? seen.map { $0.rounded() } : seen), 0, i] as [Any]]
        } }
        return ["under": under, "parts": parts, "rate": rate, "first": count, "jerks": rate < 20 && style.moving.rate < 20, "card": true]
    }
    private nonisolated static func rounded(_ v: Double, _ k: Double) -> Double { let r = (v * k).rounded() / k; return r == 0 ? 0 : r }

    /// The smaller one of two ways to keep a picture: small squares are smaller as they are, paint is not.
    static func packed(_ picture: CGImage, isOpaque: Bool) -> String? {
        // A picture that has no transparency, only room for it, would be written as if nothing of it were seen.
        let image = [.noneSkipLast, .noneSkipFirst].contains(picture.alphaInfo) ? { let c = CGContext(data: nil, width: picture.width, height: picture.height, bitsPerComponent: 8, bytesPerRow: 0, space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue); c?.draw(picture, in: CGRect(x: 0, y: 0, width: picture.width, height: picture.height)); return c?.makeImage() ?? picture }() : picture
        func data(_ type: String, _ quality: Double) -> Data? {
            let d = NSMutableData()
            guard let out = CGImageDestinationCreateWithData(d, type as CFString, 1, nil) else { return nil }
            CGImageDestinationAddImage(out, image, [kCGImageDestinationLossyCompressionQuality: quality] as CFDictionary)
            return CGImageDestinationFinalize(out) ? d as Data : nil
        }
        let all: [(String, Data?)] = [("image/avif", data("public.avif", 0.62)), ("image/png", data("public.png", 1))] + (isOpaque ? [("image/jpeg", data("public.jpeg", 0.8))] : [])
        return all.compactMap { t, d in d.map { (t, $0) } }.min { $0.1.count < $1.1.count }.map { "data:\($0.0);base64,\($0.1.base64EncodedString())" }
    }
    private static func spoken(_ samples: [Float], bits: Int = 48_000) -> Data? {
        let file = FileManager.default.temporaryDirectory.appending(path: "\(UUID().uuidString).m4a")
        defer { try? FileManager.default.removeItem(at: file) }
        guard let format = AVAudioFormat(standardFormatWithSampleRate: Reel.rate, channels: 1), let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: AVAudioFrameCount(samples.count)), let to = buffer.floatChannelData?[0] else { return nil }
        buffer.frameLength = AVAudioFrameCount(samples.count)
        for (i, v) in samples.enumerated() { to[i] = v }
        do {
            // The file is whole only once it is closed.
            let out = try AVAudioFile(forWriting: file, settings: [AVFormatIDKey: kAudioFormatMPEG4AAC, AVSampleRateKey: Reel.rate, AVNumberOfChannelsKey: 1, AVEncoderBitRateKey: bits])
            try out.write(from: buffer)
            out.close()
            return try Data(contentsOf: file)
        } catch { return nil }
    }

    /// Bends are worked out here as in `Alive.bend`, in strips: across for what is fixed below or above, upright for flags and water.
    static let player = #"""
    <!doctype html><html lang="en"><head><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1"><title>{{title}}</title>
    <style>html,body{margin:0;height:100%;background:#17181b;overflow:hidden;font:15px -apple-system,system-ui,sans-serif}canvas{position:absolute;inset:0;margin:auto;touch-action:manipulation}
    #go{position:absolute;inset:0;margin:auto;width:92px;height:92px;border:0;border-radius:50%;background:#000a;color:#fff;font-size:36px;padding-left:10px;cursor:pointer}
    .turn{position:absolute;top:0;bottom:0;width:64px;border:0;background:none;color:#fff;font-size:44px;opacity:0;transition:opacity .2s;cursor:pointer;text-shadow:0 1px 6px #000}body:hover .turn:not([disabled]){opacity:.75}.turn:focus-visible{opacity:1}#back{left:0}#on{right:0}
    #say{position:absolute;left:50%;transform:translateX(-50%);padding:.24em .6em;border-radius:.35em;background:#000a;color:#fff;font-weight:600;line-height:1.25;text-align:center;white-space:pre;pointer-events:none}
    #cc{position:absolute;right:14px;bottom:12px;padding:3px 7px;border:1.5px solid;border-radius:5px;background:#0008;color:#fff;font:700 12px -apple-system,system-ui,sans-serif;opacity:.4;cursor:pointer}#cc:hover,#cc:focus-visible,#cc[aria-pressed=true]{opacity:.9}#cc[aria-pressed=true]{background:#fff;color:#111}[hidden]{display:none!important}</style></head>
    <body><canvas id="c" role="img" aria-label="{{title}}"></canvas><button class="turn" id="back" aria-label="Page back">‹</button><button class="turn" id="on" aria-label="Next page">›</button><div id="say" hidden></div><button id="cc" aria-label="Subtitles" title="Subtitles">CC</button><button id="go" aria-label="Play">▶</button>
    <script id="story" type="application/json">{{story}}</script>
    <script>
    const S=JSON.parse(document.getElementById('story').textContent),W=600,H=375,c=document.getElementById('c'),x=c.getContext('2d'),$=i=>document.getElementById(i);
    let n=0,t0=0,isOn=false,voice=null,k=1,run=0,said=S.said,veil=null,soft=1,then=0;const M=S.music&&new Audio(S.music),V=document.createElement('canvas');const sin=Math.sin,abs=Math.abs;
    const image=s=>new Promise((y,no)=>{const i=new Image;i.onload=()=>y(i);i.onerror=no;i.src=s});
    async function load(p){if(p.ready)return p.ready;return p.ready=(async()=>{p.u=p.under&&await image(p.under);p.o=p.over&&await image(p.over);for(const q of p.parts){q.i=await image(q.src);q.shades={}}if(p.voice)p.a=new Audio(p.voice)})()}
    function fit(){const w=innerWidth,h=innerHeight,z=Math.min(w/W,h/H),d=devicePixelRatio||1;c.style.width=W*z+'px';c.style.height=H*z+'px';const a=Math.round(W*z*d),b=Math.round(H*z*d);if(c.width!=a||c.height!=b){c.width=a;c.height=b}k=c.width/W;const s=$('say').style;s.fontSize=H*z*.0453+'px';s.bottom=(h-H*z)/2+H*z*.035+'px'}
    function shade(q,v){const l=Math.round(v*16);if(!l)return q.i;if(q.shades[l])return q.shades[l];const m=document.createElement('canvas');m.width=q.i.width;m.height=q.i.height;const g=m.getContext('2d'),f=l/16,s=(a,b)=>Math.round(a+(b-a)*f);g.drawImage(q.i,0,0);g.globalCompositeOperation='multiply';g.fillStyle=`rgb(${s(255,46)},${s(255,58)},${s(255,118)})`;g.fillRect(0,0,m.width,m.height);g.globalCompositeOperation='destination-in';g.drawImage(q.i,0,0);return q.shades[l]=m}
    function bend(is,X,Y,t,L,j){const s=t+L.seed*7;if(is=='sway'){const g=.65+.35*sin(s*.25+1),f=Y*Y;return[(sin(s*1.25)*.032+sin(s*3+X*5)*.009)*f*g*j,-abs(sin(s*1.25))*.006*f*j]}
    if(is=='flutter'){const f=L.hung?1-Y:L.right?1-X:X,w=sin(s*5.25-f*6)*.08+sin(s*3-f*3.5)*.045;return L.hung?[w*f*j,abs(w)*f*.35*j]:[(L.right?1:-1)*abs(w)*f*.2*j,w*f*1.6*j]}
    if(is=='flow')return[sin(s+Y*9)*.006*j,sin(s*1.5+X*14+Y*5)*.012*j];if(is=='flicker'){const f=Y*Y;return[(sin(s*9+Y*5)*.05+sin(s*14.25)*.025)*f*j,(sin(s*11)*.06+sin(s*6.75)*.05)*f*j]}return[0,0]}
    // Strips of whole dots, each only moved along itself, so that none lies on another and no line is seen between them.
    function strips(i,q,t,j){if(!j)return x.drawImage(i,0,0,q.w,q.h);const L=q.live,b=L.box,up=L.is=='flow'||L.is=='flutter'&&!L.hung,w=q.w,h=q.h,I=i.width,J=i.height,r=I/w,P=Math.ceil(40*r),m=q.m||(q.m=document.createElement('canvas')),s=Math.max(1,Math.round((up?I:J)/300));
    m.width=I+(up?0:2*P);m.height=J+(up?2*P:0);const g=m.getContext('2d');g.imageSmoothingEnabled=!S.sharp;const C=v=>Math.min(1,Math.max(0,v));
    if(up)for(let a=0;a<I;a+=s){const z=Math.min(s,I-a),e=bend(L.is,C(((a+z/2)/r-b[0])/b[2]),.5,t,L,j);g.drawImage(i,a,0,z,J,a,P-e[1]*b[3]*r,z,J)}
    else for(let a=0;a<J;a+=s){const z=Math.min(s,J-a),e=bend(L.is,.5,C(1-((a+z/2)/r-b[1])/b[3]),t,L,j);g.drawImage(i,0,a,I,z,P+e[0]*b[2]*r,a,I,z)}
    if(L.is=='flicker'){const e=1+bend(L.is,.5,1,t,L,j)[1],o=b[1]+b[3];x.transform(1,0,0,e,0,o*(1-e))}
    x.drawImage(m,up?0:-P/r,up?-P/r:0,m.width/r,m.height/r)}
    function gust(i,q,t){const L=q.live,p=(t*8/S.round+L.seed)%1,g=.5+(L.left?-1:1)*(p*2.1-1.05),m=q.m||(q.m=document.createElement('canvas'));m.width=i.width;m.height=i.height;const y=m.getContext('2d');y.drawImage(i,0,0);y.globalCompositeOperation='destination-in';const r=y.createLinearGradient((g-.46)*m.width,0,(g+.46)*m.width,0);r.addColorStop(0,'#0000');r.addColorStop(.26,'#000');r.addColorStop(.74,'#000');r.addColorStop(1,'#0000');y.fillStyle=r;y.fillRect(0,0,m.width,m.height);x.drawImage(m,(L.left?-1:1)*(p-.5)*q.w*.12,-sin(t*2+L.seed*6)*2,q.w,q.h)}
    function fall(i,q,t){const L=q.live,b=L.box,h=b[3],z=Math.max(1,Math.round(.047/Math.max(.02,h/W)*S.round)),d=(t*z/S.round+L.seed)%1*h,a=sin(t+L.seed*5)*5;x.save();x.beginPath();x.rect(0,0,q.w,q.h);x.clip();x.drawImage(i,a,d,q.w,q.h);x.drawImage(i,a,d-h,q.w,q.h);x.restore()}
    function draw(p,t){x.setTransform(k,0,0,k,0,0);x.imageSmoothingEnabled=!S.sharp;x.imageSmoothingQuality='high';x.globalAlpha=1;p.u?x.drawImage(p.u,0,0,W,H):x.clearRect(0,0,W,H);
    let f=t*p.rate,N=p.first;const all=Math.round(S.round*p.rate),wrap=i=>i<N?i:N+(i-N)%all;const a=Math.floor(f),m=p.jerks?0:f-a;
    const v=(q,j)=>{const s=q.t[j];if(!Array.isArray(s))return s;const e=s.length-1,g=i=>s[Math.min(e,wrap(i))],y=g(a);return m&&j!=8?y+(g(a+1)-y)*m:y};
    const T=p.jerks?a/p.rate:t,soft=Math.min(1,T/.9);
    for(const q of p.parts.map(q=>[v(q,8),q]).sort((a,b)=>a[0]-b[0]).map(e=>e[1])){const l=v(q,6);if(l<.01)continue;if(q.clip){x.save();x.setTransform(k,0,0,k,0,0);x.beginPath();x.rect(...q.clip);x.clip()}x.globalAlpha=Math.min(1,l);x.setTransform(k*v(q,0),k*v(q,1),k*v(q,2),k*v(q,3),k*v(q,4),k*v(q,5));const i=shade(q,v(q,7)),is=q.live&&q.live.is;
    if(is=='gust')gust(i,q,T);else if(is=='fall')fall(i,q,T);else if(is)strips(i,q,T,soft);else x.drawImage(i,0,0,q.w,q.h);if(q.clip)x.restore()}
    x.setTransform(k,0,0,k,0,0);x.globalAlpha=1;if(p.o)x.drawImage(p.o,0,0,W,H)}
    // What is said, as text; and the music, a quarter as loud while somebody speaks.
    function tell(p,t){const all=p.said||[],s=said&&isOn&&all.find(s=>t>=s[0]&&t<s[1]),e=$('say');e.hidden=!s;if(s&&e.textContent!=s[2])e.textContent=s[2];if(M){const to=p.a&&all.some(s=>t>s[0]-.4&&t<s[1])?.25:1;const now=performance.now();soft+=(to-soft)*(1-Math.exp((then-now)/160));then=now;M.volume=soft}}
    function captions(on){said=on;$('cc').setAttribute('aria-pressed',on)}$('cc').hidden=!S.pages.some(p=>p.said);captions(said);$('cc').onclick=()=>captions(!said);
    async function show(i){if(i<0||i>=S.pages.length)return;const me=++run,isNew=i!=n;if(voice){voice.pause();voice=null}n=i;$('back').disabled=!n;$('on').disabled=n==S.pages.length-1;const p=S.pages[n];await load(p);if(me!=run)return;veil=isOn&&isNew&&V;if(veil){V.width=c.width;V.height=c.height;V.getContext('2d').drawImage(c,0,0)}fit();t0=performance.now();if(isOn&&M){if(Math.abs(M.currentTime-p.at)>1.5){M.currentTime=p.at;soft=0}if(!M.ended)M.play().catch(()=>{})}if(isOn&&p.a){voice=p.a;voice.currentTime=0;voice.play().catch(()=>{})}
    if(S.pages[n+1])load(S.pages[n+1]);let turned=false;const step=now=>{if(me!=run)return;const t=isOn?(now-t0)/1000:p.card?9:0;draw(p,t);if(veil){const f=Math.max(0,1-t/.45);if(f){x.setTransform(1,0,0,1,0,0);x.globalAlpha=f*f*(3-2*f);x.drawImage(V,0,0,c.width,c.height)}else veil=null}tell(p,t);if(isOn&&!turned&&t>p.lasts&&n<S.pages.length-1){turned=true;show(n+1);return}requestAnimationFrame(step)};requestAnimationFrame(step)}
    const play=()=>{isOn=true;$('go').hidden=true;show(n)};$('go').onclick=play;c.onclick=play;$('back').onclick=()=>show(n-1);$('on').onclick=()=>show(n+1);
    addEventListener('keydown',e=>{if(e.key=='ArrowRight')show(n+1);else if(e.key=='ArrowLeft')show(n-1);else if(e.key=='c')captions(!said);else if(e.key==' '){e.preventDefault();play()}});addEventListener('resize',fit);show(0);
    </script></body></html>
    """#
}
