import AVFoundation

/// Every note and noise is synthesised live, so the game ships no audio files.
final class Sound {
    enum Effect { case beep, go, gift, boost, charge, trick, land, draft, hit, lap, win, click, move, buy, star, deny }
    private enum Wave { case soft, bell, pluck, noise, kick }
    private struct Voice { var from: Float, to: Float, dur: Float, vol: Float, t: Float, wave: Wave, music = false, phase: Float = 0, lp: Float = 0 }
    private let av = AVAudioEngine(), reverb = AVAudioUnitReverb(), lock = NSLock()
    private var voices: [Voice] = [], speed: Float = -1, drifting = false, hum: Float = 0, humVol: Float = 0, humFreq: Float = 60, squeal: Float = 0, nlp: Float = 0, seed: UInt32 = 1
    private var musicVol: Float = 0.7, fxVol: Float = 0.9, duck: Float = 1
    // the tune
    private var step = 0, wait: Float = 0, tempo: Float = 100, key = 0, minor = false, racing = false, motif: [Int?] = [], answer: [Int?] = [], rng = SeededRNG(1)

    init() {
        reverb.loadFactoryPreset(.mediumHall); reverb.wetDryMix = 16
        let r = Float(av.outputNode.outputFormat(forBus: 0).sampleRate), sr = r > 0 ? r : 48000
        let node = AVAudioSourceNode(format: AVAudioFormat(standardFormatWithSampleRate: Double(sr), channels: 1)!) { [unowned self] _, _, n, list in
            let out = UnsafeMutableAudioBufferListPointer(list)[0].mData!.assumingMemoryBound(to: Float.self)
            lock.lock(); for i in 0..<Int(n) { out[i] = sample(1/sr) }; lock.unlock(); return noErr
        }
        av.attach(node); av.attach(reverb); av.connect(node, to: reverb, format: nil); av.connect(reverb, to: av.mainMixerNode, format: nil); compose(Theme.all[0])
        do { try av.start() } catch { NSLog("Sound unavailable: \(error)") }
    }
    func volumes(music: Double, effects: Double) { lock.lock(); musicVol = Float(music); fxVol = Float(effects); lock.unlock() }
    func engine(_ s: Float, drifting d: Bool) { lock.lock(); speed = s; drifting = d; lock.unlock() }
    func duck(_ on: Bool) { lock.lock(); duck = on ? 0.35 : 1; if on { speed = -1 }; lock.unlock() }
    func music(_ t: Theme, racing r: Bool) { lock.lock(); compose(t); racing = r; lock.unlock() }
    func hurry() { lock.lock(); tempo *= 1.1; lock.unlock() }

    /// Writes a fresh two-phrase melody for each world: same seed, same tune.
    private func compose(_ t: Theme) {
        rng = SeededRNG(UInt64(t.id*131 + 17)); tempo = t.tempo; key = t.key; minor = t.minor; step = 0; wait = 0
        func phrase() -> [Int?] { var d = [0,2,4].randomElement(using: &rng)!; return (0..<16).map { i in if i % 2 == 1 && Int.random(in: 0..<10, using: &rng) < 7 { return nil }; if i % 4 != 0 && Int.random(in: 0..<10, using: &rng) < 3 { return nil }; d = clamp(d + [-2,-1,-1,1,1,2].randomElement(using: &rng)!, -1, 7); return d } }
        motif = phrase(); answer = phrase(); answer[12] = 0; answer[13] = nil; answer[14] = nil; answer[15] = nil
    }
    private func hz(_ semis: Int) -> Float { 261.63*pow(2, Float(semis)/12) }
    private func degree(_ d: Int) -> Int { let s = minor ? [0,2,3,5,7,8,10] : [0,2,4,5,7,9,11], o = Int(floor(Double(d)/7)); return s[d - o*7] + o*12 + key }
    private func tick() {
        let bar = step/16, i = step % 16, chord = (minor ? [0,5,2,6] : [0,4,5,3])[bar % 4]
        func add(_ d: Int, _ dur: Float, _ vol: Float, _ w: Wave, oct: Int = 0) { let f = hz(degree(d) + oct*12); voices.append(Voice(from: f, to: f, dur: dur, vol: vol, t: 0, wave: w, music: true)) }
        if i == 0 { for c in [0,2,4] { add(chord + c, 2.6, 0.03, .soft, oct: -1) } }
        if i % 4 == 0 || i == 14 { add(chord, 0.38, 0.12, .pluck, oct: -2) }
        if i % 2 == 0 { add(chord + [0,2,4,7,4,2,4,2][i/2], 0.3, 0.026, .pluck) }
        if let d = (bar % 4 < 2 ? motif : answer)[i], racing || bar % 8 < 6 { add(d + (bar % 4 == 1 ? 1 : 0), 0.6, 0.06, .bell, oct: 1) }
        if racing {
            if i % 8 == 0 { voices.append(Voice(from: 130, to: 42, dur: 0.18, vol: 0.28, t: 0, wave: .kick, music: true)) }
            if i % 8 == 4 { voices.append(Voice(from: 0, to: 0, dur: 0.13, vol: 0.055, t: 0, wave: .noise, music: true)) }
            if i % 2 == 0 { voices.append(Voice(from: 1, to: 1, dur: 0.035, vol: 0.022, t: 0, wave: .noise, music: true)) }
        }
        step += 1
    }
    private func white() -> Float { seed = seed &* 1664525 &+ 1013904223; return Float(Int32(bitPattern: seed))/Float(Int32.max) }
    private func sample(_ dt: Float) -> Float {
        wait -= dt; if wait <= 0 { wait += 15/tempo; tick() }
        var m: Float = 0, x: Float = 0
        for i in voices.indices {
            voices[i].t += dt; let t = voices[i].t; if t < 0 { continue }
            let k: Float = min(1, t/voices[i].dur), q: Float = 1 - k, e: Float = q*q*min(1, t*260)
            voices[i].phase += mix(voices[i].from, voices[i].to, k)*dt; let p: Float = voices[i].phase*2*Float.pi; let s: Float
            switch voices[i].wave {
            case .soft: let h: Float = sin(p) + 0.3*sin(p*2.003); s = h*min(1, t*5)*q
            case .bell: let h1: Float = 0.35*sin(p*3.01)*q*q; let h2: Float = 0.12*sin(p*5.4)*pow(q, 6); s = (sin(p) + h1 + h2)*e
            case .pluck: let h1: Float = 0.45*sin(p*2)*q; let h2: Float = 0.25*sin(p*3)*q*q*q; s = (sin(p) + h1 + h2)*e
            case .kick: s = sin(p)*e
            case .noise: let w = white(); voices[i].lp += (w - voices[i].lp)*(voices[i].from > 0.5 ? 0.9 : 0.45); s = (w - voices[i].lp*(voices[i].from > 0.5 ? 1 : 0.2))*e
            }
            if voices[i].music { m += s*voices[i].vol } else { x += s*voices[i].vol }
        }
        voices.removeAll { $0.t >= $0.dur }
        humVol += ((speed < 0 ? 0 : 0.016) - humVol)*dt*6; humFreq += (54 + max(0, speed)*2.3 - humFreq)*dt*9; hum += humFreq*dt; hum -= floor(hum)
        squeal += ((drifting ? 0.035 : 0) - squeal)*dt*14; let n = white(); nlp += (n - nlp)*0.16
        let tri: Float = abs(hum*4 - 2) - 1, sub: Float = 0.5*sin(hum*4*Float.pi), road: Float = squeal + max(0, speed)*0.0006
        x += (tri + sub)*humVol + nlp*road
        return tanh((m*musicVol*duck + x*fxVol)*1.25)
    }
    private func push(_ v: [Voice]) { lock.lock(); voices += v; lock.unlock() }
    /// Coins climb the scale as a streak builds.
    func coin(_ streak: Int) { let n = [0,2,4,7,9,12,14,16,19,21,24][min(streak, 11) - 1] + 12; push([Voice(from: hz(n), to: hz(n), dur: 0.28, vol: 0.07, t: 0, wave: .bell), Voice(from: hz(n+7), to: hz(n+7), dur: 0.35, vol: 0.06, t: -0.05, wave: .bell)]) }
    func play(_ e: Effect) {
        func arp(_ n: [Int], _ gap: Float, _ d: Float, _ v: Float = 0.1) -> [Voice] { n.enumerated().map { Voice(from: hz($1), to: hz($1), dur: d, vol: v, t: -Float($0)*gap, wave: .bell) } }
        func sweep(_ a: Float, _ b: Float, _ d: Float, _ v: Float, _ w: Wave = .pluck) -> [Voice] { [Voice(from: a, to: b, dur: d, vol: v, t: 0, wave: w)] }
        switch e {
        case .beep: push(arp([12], 0, 0.35)); case .go: push(arp([24,19,16], 0, 0.8)); case .gift: push(arp([12,16,19,24], 0.045, 0.3)); case .charge: push(arp([19,26], 0.04, 0.2, 0.06)); case .draft: push(sweep(300, 620, 0.35, 0.05))
        case .boost: push(sweep(180, 920, 0.5, 0.09) + [Voice(from: 0, to: 0, dur: 0.5, vol: 0.09, t: 0, wave: .noise)]); case .trick: push(arp([16,21,28], 0.06, 0.25)); case .land: push(sweep(120, 45, 0.16, 0.25, .kick))
        case .hit: push(sweep(480, 80, 0.6, 0.16) + [Voice(from: 0, to: 0, dur: 0.25, vol: 0.12, t: 0, wave: .noise)]); case .lap: push(arp([12,19,24], 0.09, 0.45)); case .win: push(arp([12,16,19,24,19,24,28,31], 0.12, 0.7))
        case .click: push(arp([19], 0, 0.12, 0.06)); case .move: push(arp([14], 0, 0.07, 0.035)); case .buy: push(arp([12,19,24,31], 0.06, 0.5)); case .star: push(arp([24,31], 0.07, 0.6)); case .deny: push(sweep(200, 130, 0.2, 0.09))
        }
    }
}
