import WebKit

/// The end of a call that the voice is heard through. Apart from `LiveVoice`, so that the rest can be tested without a network or sound.
protocol VoicePeer: AnyObject {
    var onEvent: (VoicePeerEvent) -> Void { get set }
    /// This end's half of the call.
    func offer() async throws -> String
    func accept(_ answer: String) async throws
    /// Lets the sound through, or stops it at once. Shut at first.
    func open()
    func shut()
    /// For how many seconds nothing has been said, whether or not the sound is let through. Looks back about half a second.
    func quiet() async -> Double
    func close()
}
enum VoicePeerEvent: Equatable { case connected, lost }

/// A page that nobody sees: WebKit is the only part of macOS that can take such a call. It sends silence and never touches the microphone.
final class VoicePage: NSObject, VoicePeer, WKNavigationDelegate, WKUIDelegate, WKScriptMessageHandler {
    var onEvent: (VoicePeerEvent) -> Void = { _ in }
    private let web: WKWebView
    /// WebKit gives a page that it takes for invisible only a third of the time that sound needs, and after 30 seconds a sixth. Without a window
    /// there is no sound at all. So this is one point in the corner of the screen, in front of everything and all but transparent.
    private let window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 1, height: 1), styleMask: .borderless, backing: .buffered, defer: false)
    private let volume: Double
    /// Gets the sound instead of the loudspeaker, at the sample rate of `FastVoice`.
    private let recorder: (([Float]) -> Void)?
    /// Gets a copy of what is let through to the loudspeaker, at the same rate.
    private let keeper: (([Float]) -> Void)?
    private var loading: CheckedContinuation<Void, any Error>?
    private var isClosed = false
    /// The same for this app's own timers.
    private let activity = ProcessInfo.processInfo.beginActivity(options: .userInitiatedAllowingIdleSystemSleep, reason: "Speaking")

    /// `volume` 0 plays everything without a sound, for trying it out.
    init(volume: Double = 1, recorder: (([Float]) -> Void)? = nil, keeper: (([Float]) -> Void)? = nil) {
        (self.volume, self.recorder, self.keeper) = (volume, recorder, keeper)
        let c = WKWebViewConfiguration()
        c.websiteDataStore = .nonPersistent()
        c.mediaTypesRequiringUserActionForPlayback = []
        c.preferences.javaScriptCanOpenWindowsAutomatically = false
        c.preferences.inactiveSchedulingPolicy = .none
        web = WKWebView(frame: NSRect(x: 0, y: 0, width: 1, height: 1), configuration: c)
        super.init()
        c.userContentController.add(Weak(self), name: "voice")
        web.navigationDelegate = self
        web.uiDelegate = self
        window.isReleasedWhenClosed = false
        window.alphaValue = 0.01
        window.level = .statusBar
        window.ignoresMouseEvents = true
        window.canHide = false
        window.isExcludedFromWindowsMenu = true
        window.collectionBehavior = [.canJoinAllSpaces, .stationary, .ignoresCycle, .fullScreenAuxiliary]
        window.setAccessibilityElement(false)
        window.contentView = web
        // Not a public switch. Without it, only something that covers the corner, such as a screen saver, could slow the sound down.
        if web.responds(to: NSSelectorFromString("_setWindowOcclusionDetectionEnabled:")) { web.setValue(false, forKey: "windowOcclusionDetectionEnabled") }
        window.orderFrontRegardless()
    }

    func offer() async throws -> String {
        try await withCheckedThrowingContinuation {
            loading = $0
            web.loadHTMLString(Self.page, baseURL: nil)
        }
        guard !isClosed, let sdp = try await web.callAsyncJavaScript("return await offer(volume, rate, keeps)", arguments: ["volume": volume, "rate": recorder == nil && keeper == nil ? 0 : FastVoice.sampleRate, "keeps": recorder == nil && keeper != nil], contentWorld: .page) as? String else { throw CancellationError() }
        return sdp
    }
    func accept(_ answer: String) async throws {
        _ = try await web.callAsyncJavaScript("await pc.setRemoteDescription({ type: 'answer', sdp }); return null", arguments: ["sdp": answer], contentWorld: .page)
    }
    func open() { run("open()") }
    func shut() { run("shut()") }
    /// Asked from here, because timers in a page that is not visible run once a second.
    func quiet() async -> Double { (try? await web.callAsyncJavaScript("return quiet()", contentWorld: .page) as? Double) ?? 0 }
    func close() {
        guard !isClosed else { return }
        isClosed = true
        settle(.failure(CancellationError()))
        // An empty page ends the call and the sound at once, even if the old one no longer answers.
        run("finish()")
        web.loadHTMLString("", baseURL: nil)
        window.orderOut(nil)
        ProcessInfo.processInfo.endActivity(activity)
    }
    private func run(_ script: String) { web.evaluateJavaScript(script + "; null") }
    private func settle(_ result: Result<Void, any Error>) {
        loading?.resume(with: result)
        loading = nil
    }

    func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) { settle(.success(())) }
    func webView(_ webView: WKWebView, didFail navigation: WKNavigation!, withError error: any Error) { settle(.failure(error)) }
    func webViewWebContentProcessDidTerminate(_ webView: WKWebView) {
        settle(.failure(CancellationError()))
        if !isClosed { onEvent(.lost) }
    }
    func webView(_ webView: WKWebView, decidePolicyFor action: WKNavigationAction) async -> WKNavigationActionPolicy { action.request.url?.absoluteString == "about:blank" ? .allow : .cancel }
    func webView(_ webView: WKWebView, createWebViewWith configuration: WKWebViewConfiguration, for action: WKNavigationAction, windowFeatures: WKWindowFeatures) -> WKWebView? { nil }
    /// Nothing here asks for it. If anything ever did, the answer is no, without a question to the user.
    func webView(_ webView: WKWebView, decideMediaCapturePermissionsFor origin: WKSecurityOrigin, initiatedBy frame: WKFrameInfo, type: WKMediaCaptureType) async -> WKPermissionDecision { .deny }

    func userContentController(_ controller: WKUserContentController, didReceive message: WKScriptMessage) {
        guard !isClosed else { return }
        if let text = (message.body as? [String: String])?["sound"], let data = Data(base64Encoded: text) {
            let samples = data.withUnsafeBytes { $0.bindMemory(to: Int16.self).map { Float(Int16(littleEndian: $0)) / 32768 } }
            if let recorder { recorder(samples) } else { keeper?(samples) }
            return
        }
        switch message.body as? String {
        case "connected": onEvent(.connected)
        case "lost": onEvent(.lost)
        default: break
        }
    }
    /// The web view keeps its handlers, which would keep the page, which keeps the web view.
    private final class Weak: NSObject, WKScriptMessageHandler {
        weak var page: VoicePage?
        init(_ page: VoicePage) { self.page = page }
        func userContentController(_ controller: WKUserContentController, didReceive message: WKScriptMessage) { page?.userContentController(controller, didReceive: message) }
    }

    private static let page = """
        <!doctype html><meta charset="utf-8"><meta http-equiv="Content-Security-Policy" content="default-src 'none'; script-src 'unsafe-inline'"><script>
        for (const k of ['mediaDevices', 'getUserMedia', 'webkitGetUserMedia']) try { Object.defineProperty(navigator, k, { value: undefined }) } catch {}
        const post = (m) => webkit.messageHandlers.voice.postMessage(m);
        var pc, ac, gate, tap, rec, isOpen = false;
        async function offer(volume, rate, keeps) {
          ac = rate ? new AudioContext({ sampleRate: rate }) : new AudioContext();
          ac.resume();
          // Without a track from this end the other never speaks, so it gets one that is always silent.
          const out = ac.createMediaStreamDestination(), source = ac.createConstantSource(), none = ac.createGain();
          none.gain.value = 0;
          source.connect(none).connect(out);
          source.start();
          pc = new RTCPeerConnection();
          pc.addTrack(out.stream.getAudioTracks()[0], out.stream);
          pc.createDataChannel('oai-events');
          pc.onconnectionstatechange = () => { const s = pc.connectionState; if (s === 'connected') post('connected'); if (s === 'failed' || s === 'closed') post('lost') };
          pc.ontrack = (e) => {
            const voice = ac.createMediaStreamSource(new MediaStream([e.track])), master = ac.createGain();
            gate = ac.createGain();
            gate.gain.value = 0;
            master.gain.value = volume;
            tap = ac.createAnalyser();
            tap.fftSize = 32768;
            voice.connect(tap);
            voice.connect(gate).connect(master);
            if (!rate) { master.connect(ac.destination); return }
            // Heard, and a copy kept of what was let through, whatever the volume.
            if (keeps) master.connect(ac.destination);
            // It has no sound of its own, but works only as long as it leads somewhere.
            rec = ac.createScriptProcessor(1024, 1, 1);
            rec.onaudioprocess = (e) => {
              if (!isOpen) return;
              const from = e.inputBuffer.getChannelData(0), to = new Int16Array(from.length);
              for (let i = 0; i < from.length; i++) to[i] = Math.max(-1, Math.min(1, from[i])) * 32767;
              post({ sound: btoa(String.fromCharCode(...new Uint8Array(to.buffer))) });
            };
            (keeps ? gate : master).connect(rec).connect(ac.destination);
          };
          await pc.setLocalDescription(await pc.createOffer());
          if (pc.iceGatheringState !== 'complete') await new Promise((done) => { pc.onicegatheringstatechange = () => pc.iceGatheringState === 'complete' && done(); setTimeout(done, 2500) });
          return pc.localDescription.sdp;
        }
        // A few thousandths of a second instead of a step, which would be heard as a click.
        const set = (volume) => gate?.gain.setTargetAtTime(volume, ac.currentTime, 0.004);
        function open() { isOpen = true; set(1) }
        function shut() { isOpen = false; set(0) }
        const samples = new Float32Array(32768), block = 480;
        function quiet() {
          if (!tap) return 0;
          tap.getFloatTimeDomainData(samples);
          let end = samples.length;
          for (; end >= block; end -= block) {
            let sum = 0;
            for (let i = end - block; i < end; i++) sum += samples[i] * samples[i];
            if (sum > block * 0.004 ** 2) break;
          }
          return (samples.length - end) / ac.sampleRate;
        }
        function finish() { pc?.close(); ac?.close() }
        </script>
        """
}
