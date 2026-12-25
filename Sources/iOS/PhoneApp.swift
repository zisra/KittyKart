#if os(iOS)
import UIKit
import SceneKit
import SwiftUI
import AVFoundation
import GameController

/// iPhone and iPad. The same game as the Mac: one SceneKit view for the world, the SwiftUI interface over it, and the touch controls on top.
final class PhoneAppDelegate: UIResponder, UIApplicationDelegate {
    func application(_ application: UIApplication, didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]? = nil) -> Bool {
        PhoneAppDelegate.sound(); return true
    }
    /// A game's sound: it follows the silent switch, and plays alongside the player's own music rather than stopping it.
    static func sound() { try? AVAudioSession.sharedInstance().setCategory(.ambient, mode: .default); try? AVAudioSession.sharedInstance().setActive(true) }
    func application(_ application: UIApplication, configurationForConnecting s: UISceneSession, options: UIScene.ConnectionOptions) -> UISceneConfiguration {
        let c = UISceneConfiguration(name: "Kitty Kart", sessionRole: s.role); c.delegateClass = PhoneSceneDelegate.self; return c
    }
}

final class PhoneSceneDelegate: UIResponder, UIWindowSceneDelegate {
    var window: UIWindow?
    private var screen: PlayController? { window?.rootViewController as? PlayController }
    func scene(_ scene: UIScene, willConnectTo session: UISceneSession, options: UIScene.ConnectionOptions) {
        guard let s = scene as? UIWindowScene else { return }
        s.sizeRestrictions?.minimumSize = CGSize(width: 800, height: 480)   // a resizable iPad window never gets smaller than a phone's screen
        let w = UIWindow(windowScene: s); w.rootViewController = PlayController(); w.makeKeyAndVisible(); window = w
    }
    // A call, Control Centre or the app switcher pauses the race at once. Leaving the app also stops drawing and closes the speakers.
    func sceneWillResignActive(_ scene: UIScene) { screen?.away(true) }
    func sceneDidBecomeActive(_ scene: UIScene) { screen?.away(false) }
    func sceneDidEnterBackground(_ scene: UIScene) { screen?.background(true) }
    func sceneWillEnterForeground(_ scene: UIScene) { screen?.background(false) }
}

/// The game screen.
final class PlayController: UIViewController {
    let model: AppModel
    let pad: Pad   // the tests feed it a virtual controller's buttons
    private let scn = SCNView(frame: .zero, options: nil), pads = TouchPad(), haptics = Haptics(), tilt = TiltSteer()
    private var host: UIHostingController<PhoneRoot>!
    private let keys = KeyboardInput()

    init() {
        let tour = CommandLine.arguments.contains("--tour")
        if tour { let d = FileManager.default.temporaryDirectory.appendingPathComponent("tour"); try? FileManager.default.removeItem(at: d); try? FileManager.default.createDirectory(at: d, withIntermediateDirectories: true); Save.testFolder = d } // a tour never touches real progress
        let save = tour ? PhoneTour.save() : Save.load()
        model = AppModel(save: save, sound: Sound(music: save.music, effects: save.effects, muted: save.muted ?? false), persist: true)
        pad = Pad(model, live: true)
        haptics.attach(model)   // before anything is drawn: the game calls these from its own thread
        super.init(nibName: nil, bundle: nil)
        tilt.model = model; haptics.enabled = model.touchPrefs.vibration
        tilt.clockwise = { [weak self] in self?.view.window?.windowScene?.effectiveGeometry.interfaceOrientation == .landscapeLeft ? -1 : 1 }
        model.onTouchPrefs = { [weak self] in guard let self else { return }; haptics.enabled = model.touchPrefs.vibration; view.setNeedsLayout() }
    }
    required init?(coder: NSCoder) { fatalError() }

    override func loadView() {
        let v = UIView(); v.backgroundColor = .black; view = v
        scn.scene = model.game.scene; scn.pointOfView = model.game.rig.camera; scn.delegate = model.game; scn.backgroundColor = .black
        scn.antialiasingMode = Quality.antialiasing; scn.rendersContinuously = true; scn.isPlaying = true; model.view = scn; Post.attach(scn)
        scn.autoresizingMask = [.flexibleWidth, .flexibleHeight]; v.addSubview(scn)
        host = UIHostingController(rootView: PhoneRoot(app: model)); host.view.backgroundColor = .clear; host.safeAreaRegions = []
        addChild(host); host.view.autoresizingMask = [.flexibleWidth, .flexibleHeight]; v.addSubview(host.view); host.didMove(toParent: self)
        pads.model = model; pads.haptics = haptics; pads.autoresizingMask = [.flexibleWidth, .flexibleHeight]; v.addSubview(pads)
        // Any touch hands the game back to the thumbs: the touch controls and touch hints return, even while a controller is connected.
        v.addGestureRecognizer(TouchSpy { [weak self] in guard let m = self?.model else { return }; if m.padActive { m.padActive = false }; if m.keyboardActive { m.keyboardActive = false } })
    }

    override func viewDidLoad() {
        super.viewDidLoad(); Measure.on = CommandLine.arguments.contains("--audit") // before the interface is made
        model.stillHeld = { [weak self] in (self?.pad.stillHeld ?? []).union(self?.pads.stillHeld ?? []).union(self?.keys.stillHeld ?? []) }
        keys.model = model
        let n = NotificationCenter.default
        let m = model; func motion() { m.calm = UIAccessibility.isReduceMotionEnabled }; motion()
        // Whether a keyboard is attached, so the Controls screen offers its keys only then
        func keyboard() { m.keyboardAttached = GCKeyboard.coalesced != nil }; keyboard()
        for name in [Notification.Name.GCKeyboardDidConnect, .GCKeyboardDidDisconnect] { n.addObserver(forName: name, object: nil, queue: .main) { _ in keyboard() } }
        n.addObserver(forName: UIAccessibility.reduceMotionStatusDidChangeNotification, object: nil, queue: .main) { _ in motion() }
        // Heat and Low Power Mode: drop to 60 frames a second until it passes, rather than let the phone throttle the game.
        for name in [ProcessInfo.thermalStateDidChangeNotification, Notification.Name.NSProcessInfoPowerStateDidChange] { n.addObserver(forName: name, object: nil, queue: .main) { [weak self] _ in self?.frameRate() } }
        n.addObserver(forName: AVAudioSession.interruptionNotification, object: nil, queue: .main) { e in
            guard let raw = e.userInfo?[AVAudioSessionInterruptionTypeKey] as? UInt, let t = AVAudioSession.InterruptionType(rawValue: raw) else { return }
            if t == .began { m.setPaused(true) } else { try? AVAudioSession.sharedInstance().setActive(true); m.sound?.resume() } }
        n.addObserver(forName: .AVAudioEngineConfigurationChange, object: nil, queue: .main) { [weak self] _ in self?.model.sound?.resume() }
        n.addObserver(forName: AVAudioSession.silenceSecondaryAudioHintNotification, object: nil, queue: .main) { [weak self] _ in self?.hush() }; hush()
        frameRate()
        follow()
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.9) { [weak self] in withAnimation(.easeOut(duration: 0.8)) { self?.model.curtain = false } }
        if CommandLine.arguments.contains("--tour") { let a = CommandLine.arguments; a.contains("--pads") ? PhoneTour.pads(self) : a.contains("--options") ? PhoneTour.options(self) : a.contains("--hud") ? PhoneTour.hud(self) : a.contains("--audit") ? PhoneTour.audit(self) : a.contains("--tank") ? PhoneTour.tank(self) : PhoneTour.run(self) }
    }

    private func hush() { model.sound?.hushMusic(AVAudioSession.sharedInstance().secondaryAudioShouldBeSilencedHint) }

    /// As many frames as the screen shows, up to 120; 60 when the phone is hot or in Low Power Mode, which is how a player asks to save battery.
    func frameRate() {
        let hot = ProcessInfo.processInfo.thermalState.rawValue >= ProcessInfo.ThermalState.serious.rawValue, low = ProcessInfo.processInfo.isLowPowerModeEnabled
        scn.preferredFramesPerSecond = !hot && !low ? min(120, view.window?.windowScene?.screen.maximumFramesPerSecond ?? 60) : 60
    }

    /// Watches the model for what UIKit needs to know: the touch controls, the home indicator, the screen staying awake.
    private func follow() {
        withObservationTracking {
            let racing = model.screen == .race && !model.paused && model.outcome == nil
            pads.live = racing && !model.curtain && model.touchActive
            tilt.live = pads.live && model.touchPrefs.tilt   // reading save.touch here also redoes this when the setting changes
            UIApplication.shared.isIdleTimerDisabled = model.screen == .race
            if racing != edgesDeferred { edgesDeferred = racing; setNeedsUpdateOfScreenEdgesDeferringSystemGestures() }
        } onChange: { DispatchQueue.main.async { [weak self] in self?.frameRate(); self?.follow() } }
    }
    private var edgesDeferred = false

    override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        let size = view.bounds.size, i = view.safeAreaInsets, (s, compact) = WindowFit.of(size, phone: traitCollection.userInterfaceIdiom == .phone)
        let phone = traitCollection.userInterfaceIdiom == .phone || min(size.width, size.height) < 500   // touch controls sized for a phone
        model.uiScale = s; model.compact = compact
        model.edges = EdgeInsets(top: i.top/s, leading: i.left/s, bottom: i.bottom/s, trailing: i.right/s)
        let l = TouchLayout.make(size: size, insets: (i.top, i.left, i.bottom, i.right), phone: phone, prefs: model.touchPrefs)
        if model.touch.layout != l { model.touch.layout = l }; if model.touch.scale != s { model.touch.scale = s }
        pads.layout = l
    }

    // Held sideways, as a racing game is. The bars and the home indicator stay out of the way.
    override var supportedInterfaceOrientations: UIInterfaceOrientationMask { .landscape }
    override var prefersStatusBarHidden: Bool { true }
    override var prefersHomeIndicatorAutoHidden: Bool { true }
    /// During a race a swipe from an edge has to be made twice, so a thumb sliding off the screen doesn't leave the game.
    override var preferredScreenEdgesDeferringSystemGestures: UIRectEdge { edgesDeferred ? .all : [] }

    func away(_ on: Bool) {
        if on { model.setPaused(true); pads.reset() }
    }
    func background(_ on: Bool) {
        scn.isPlaying = !on; scn.rendersContinuously = !on
        if on { model.sound?.suspend() } else { try? AVAudioSession.sharedInstance().setActive(true); model.sound?.resume(); hush(); frameRate() }
    }

    // MARK: A keyboard on an iPad
    override var canBecomeFirstResponder: Bool { true }
    override func viewDidAppear(_ animated: Bool) { super.viewDidAppear(animated); becomeFirstResponder(); frameRate() } // the screen's top rate is known once the view is in a window
    override func pressesBegan(_ presses: Set<UIPress>, with event: UIPressesEvent?) { if !keys.handle(presses, down: true) { super.pressesBegan(presses, with: event) } }
    override func pressesEnded(_ presses: Set<UIPress>, with event: UIPressesEvent?) { if !keys.handle(presses, down: false) { super.pressesEnded(presses, with: event) } }
    override func pressesCancelled(_ presses: Set<UIPress>, with event: UIPressesEvent?) { if !keys.handle(presses, down: false) { super.pressesCancelled(presses, with: event) } }
    override var keyCommands: [UIKeyCommand]? {
        [UIKeyCommand(title: "Settings", action: #selector(settings), input: ",", modifierFlags: .command), UIKeyCommand(title: "Restart", action: #selector(restart), input: "r", modifierFlags: .command)]
    }
    @objc private func settings() { model.openSettings() }
    @objc private func restart() { let m = model; guard (m.screen == .race && m.outcome == nil) || m.screen == .results, !m.settings, !m.controls else { return }; m.screen == .results ? m.startEvent() : m.restart() }
}

/// The interface, drawn at the size it was designed for and scaled to the screen.
struct PhoneRoot: View { let app: AppModel
    var body: some View {
        let s = max(0.1, app.uiScale)   // read here, not in the reader, so a change is seen
        GeometryReader { g in
            RootView().environment(app).frame(width: g.size.width/s, height: g.size.height/s).scaleEffect(s, anchor: .topLeading).frame(width: g.size.width, height: g.size.height, alignment: .topLeading)
        }.ignoresSafeArea().persistentSystemOverlays(.hidden)
    }
}

/// The world's drawing quality. Multisampling is cheap on Apple's GPUs; the oldest supported ones use 2x.
/// Sees every touch without taking it from anything, so the game knows the thumbs are back.
final class TouchSpy: UIGestureRecognizer {
    private let seen: () -> Void
    init(_ seen: @escaping () -> Void) { self.seen = seen; super.init(target: nil, action: nil); cancelsTouchesInView = false; delaysTouchesBegan = false; delaysTouchesEnded = false }
    override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent) { if touches.contains(where: { $0.type == .direct }) { seen() }; state = .failed }
    override func canPrevent(_ other: UIGestureRecognizer) -> Bool { false }
}

enum Quality {
    /// 4x on A15 and later; 2x on older chips, where it costs much less. A GPU without 2x (the Simulator's) gets 4x.
    static var antialiasing: SCNAntialiasingMode { guard let g = MTLCreateSystemDefaultDevice() else { return .none }
        return g.supportsFamily(.apple8) || !g.supportsTextureSampleCount(2) ? .multisampling4X : .multisampling2X }
}

/// Keys on an iPad's keyboard, turned into the Mac's key codes so the game, the keyboard screen and the hints all work the same.
final class KeyboardInput {
    weak var model: AppModel?
    private var down: Set<UInt16> = [], repeating: (UInt16, Int)?
    /// USB keyboard usages to the Mac's virtual key codes.
    static let codes: [UIKeyboardHIDUsage: UInt16] = [.keyboardUpArrow: 126, .keyboardDownArrow: 125, .keyboardLeftArrow: 123, .keyboardRightArrow: 124, .keyboardW: 13, .keyboardA: 0, .keyboardS: 1, .keyboardD: 2, .keyboardSpacebar: 49, .keyboardReturnOrEnter: 36, .keypadEnter: 76, .keyboardEscape: 53, .keyboardR: 15, .keyboardM: 46, .keyboardLeftShift: 56, .keyboardRightShift: 60, .keyboard1: 18, .keyboard2: 19, .keyboard3: 20, .keyboard4: 21, .keyboardF: 3, .keyboardH: 4, .keyboardQ: 12, .keyboardE: 14, .keyboardC: 8]
    static let keys: [UInt16: Key] = [126: .up, 13: .up, 125: .down, 1: .down, 123: .left, 0: .left, 124: .right, 2: .right, 49: .boost, 36: .confirm, 76: .confirm, 53: .back, 15: .restart, 46: .mute, 12: .prev, 14: .next, 8: .look]
    static let driving: [UInt16: Key] = { var d = keys.filter { [.up, .down, .left, .right, .boost, .look].contains($0.value) }; d[56] = .drift; d[60] = .drift; return d }()
    var stillHeld: Set<Key> { Set(down.compactMap { KeyboardInput.driving[$0] }) }

    /// Returns true when the game used every press.
    func handle(_ presses: Set<UIPress>, down isDown: Bool) -> Bool {
        guard let m = model, !m.typing else { return false }
        var used = true
        for p in presses {
            guard let k = p.key, let c = KeyboardInput.codes[k.keyCode] else { used = false; continue }
            if k.modifierFlags.contains(.command) { used = false; continue }
            if isDown { down.insert(c) } else { down.remove(c) }
            if isDown { m.keyboardActive = true; if m.padActive { m.padActive = false } }
            if m.controls { m.pressed = down } else if !m.pressed.isEmpty { m.pressed = [] }
            if c == 56 || c == 60 { _ = m.key(.drift, down: isDown); continue }
            if m.sandbox, isDown, let i = [18, 19, 20, 21].firstIndex(of: c) { m.sandboxRun { $0.open(Gift.allCases[i], $0.player) }; continue }
            guard let key = KeyboardInput.keys[c] else { continue }
            _ = m.key(key, down: isDown)
            // Held arrows keep moving through menus, as on the Mac. The model decides how fast.
            if isDown, [Key.up, .down, .left, .right].contains(key) { let n = (repeating?.1 ?? 0) + 1; repeating = (c, n); again(c, n, after: 0.4) } else if !isDown, repeating?.0 == c { repeating = nil }
        }
        return used
    }
    private func again(_ c: UInt16, _ n: Int, after t: Double) {
        DispatchQueue.main.asyncAfter(deadline: .now() + t) { [weak self] in guard let self, let m = self.model, self.repeating?.0 == c, self.repeating?.1 == n, self.down.contains(c), let k = KeyboardInput.keys[c] else { return }; m.keyRepeat(k); self.again(c, n, after: 0.05) }
    }
}
#endif
