import AVFoundation

/// Every note and noise is synthesised live, so the game ships no audio files.
final class Sound {
    enum Effect { case beep, go, gift, boost, charge, trick, land, draft, hit, lap, win, click, buy, star, deny, splash, bump, unlock }
    private enum Wave { case soft, bell, pluck, noise, kick, pure, speech, whoosh }
    private enum Bus { case effects, music, world }
    private struct Voice { var from: Float, to: Float, dur: Float, vol: Float, t: Float, wave: Wave; var bus = Bus.effects, pan: Float = 0, bend: Float = 0, rough: Float = 0, tone = SIMD8<Float>.zero, phase: Float = 0, lp: Float = 0, bp: Float = 0 }
    /// What the player's kart is doing, sent every frame. A speed below zero means no engine.
    struct Drive { var speed: Float = -1, drift = 0, boost = false, air = false, rough = false, scrape: Float = 0, kart = 0 }

    private let av = AVAudioEngine(), reverb = AVAudioUnitReverb(), lock = NSLock()
    private var voices: [Voice] = [], seed: UInt32 = 1, sr: Float = 48000
    private var musicVol: Float = 0.7, fxVol: Float = 0.9, duck: Float = 1, muted = false, gain: Float = 1, hush: Float = 1
    // the kart
    private var car = Drive(), hum: Float = 0, humVol: Float = 0, humFreq: Float = 60, gear = 0, nlp: Float = 0, humLow: Float = 0, tire: Float = 0, tireLow: Float = 0, tireBand: Float = 0, tirePitch: Float = 900, sing: Float = 0, singPhase: Float = 0, rumble: Float = 0, rumbleLow: Float = 0, wind: Float = 0, windLow: Float = 0, rub: Float = 0
    // the world around it
    private var place = 0, nextPlace = 0, placeVol: Float = 0, near: Float = 0, nearNow: Float = 0, clock: Float = 0, nextCall: Float = 2, airL = SIMD2<Float>.zero, airR = SIMD2<Float>.zero, pad = SIMD4<Float>.zero, cricket = SIMD2<Float>.zero, wet: Float = 16
    private var lastWords: [Int: Float] = [:]
    // the tune
    private var step = 0, wait: Float = 0, tempo: Float = 100, key = 0, minor = false, racing = false, finale = false, building = false, motif: [Int?] = [], answer: [Int?] = [], rng = SeededRNG(1), chance = SeededRNG(7)

    private var live = false, started = false
    /// `offline` composes and mixes as usual but never opens the speakers, for tests. The saved levels come in here, so nothing is ever heard at the wrong volume.
    init(offline: Bool = false, music: Double = 0.7, effects: Double = 0.9, muted m: Bool = false) {
        musicVol = Float(music); fxVol = Float(effects); muted = m; gain = m ? 0 : 1
        reverb.loadFactoryPreset(.mediumHall); reverb.wetDryMix = wet
        let r = Float(av.outputNode.outputFormat(forBus: 0).sampleRate); sr = r > 0 && !offline ? r : 48000; let dt = 1/sr
        let node = AVAudioSourceNode(format: AVAudioFormat(standardFormatWithSampleRate: Double(sr), channels: 2)!) { [unowned self] _, _, n, list in
            let b = UnsafeMutableAudioBufferListPointer(list), l = b[0].mData!.assumingMemoryBound(to: Float.self), r = b[b.count > 1 ? 1 : 0].mData!.assumingMemoryBound(to: Float.self)
            lock.lock(); for i in 0..<Int(n) { let s = sample(dt); l[i] = s.x; r[i] = s.y }; lock.unlock(); return noErr
        }
        av.attach(node); av.attach(reverb); av.connect(node, to: reverb, format: nil); av.connect(reverb, to: av.mainMixerNode, format: nil); compose(Theme.all[0])
        live = !offline
    }
    /// The speakers open with the first song, once the world is built, so it starts on its first beat.
    private func open() { guard live, !started else { return }; started = true; do { try av.start() } catch { NSLog("Sound unavailable: \(error)") } }
    /// iPhone and iPad: while another app is playing music, the game's own tune stays quiet and only its sounds play.
    func hushMusic(_ on: Bool) { lock.lock(); hush = on ? 0 : 1; lock.unlock() }
    /// iPhone and iPad: the speakers close while the app is away and open again when it's back, or after a call or a change of headphones.
    func suspend() { guard started else { return }; av.pause() }
    func resume() { guard live, started, !av.isRunning else { return }; do { try av.start() } catch { NSLog("Sound didn't restart: \(error)") } }
    func volumes(music: Double, effects: Double) { lock.lock(); musicVol = Float(music); fxVol = Float(effects); lock.unlock() }
    /// Silences everything without touching the volumes. The quick fade avoids a click.
    func mute(_ on: Bool, fade: Bool = true) { lock.lock(); muted = on; if !fade { gain = on ? 0 : 1 }; lock.unlock() }
    /// Mixes the next few seconds and returns the loudest sample.
    func peak(_ seconds: Float) -> Float { render(seconds).reduce(0) { max($0, abs($1.x), abs($1.y)) } }
    func render(_ seconds: Float) -> [SIMD2<Float>] { lock.lock(); defer { lock.unlock() }; return (0..<Int(seconds*48000)).map { _ in sample(1/48000) } }
    /// `near` is how close the player is to the world's showpiece: the windmills, the whale, the cave.
    func engine(_ d: Drive, near n: Float = 0) {
        lock.lock(); car = d; near = n; lock.unlock()
        let want: Float = 16 + (nextPlace == 3 ? n*34 : 0); if abs(want - wet) > 1.5 { wet = want; reverb.wetDryMix = want } // the ice cave echoes
    }
    func duck(_ on: Bool) { lock.lock(); duck = on ? 0.35 : 1; if on { car = Drive() }; lock.unlock() }
    private var playing: (Int, Bool)?
    /// The world whose song is playing, for the self-test.
    var song: Int? { lock.lock(); defer { lock.unlock() }; return playing?.0 }
    /// Changes the song. Asking for the one already playing changes nothing, so the music never restarts or flips back and forth; `fresh` starts it again from the top, as each race does.
    func music(_ t: Theme, racing r: Bool, fresh: Bool = false) { lock.lock(); if fresh || playing ?? (-1, false) != (t.id, r) { playing = (t.id, r); compose(t); racing = r; nextPlace = t.id }; lock.unlock(); open() }
    /// The last lap: a rising build to the end of the bar, then up a tone with more going on.
    func hurry() { lock.lock(); if racing && !finale { building = true }; lock.unlock() }
    /// After the flag the drums drop away.
    func settle() { lock.lock(); racing = false; building = false; lock.unlock() }

    // MARK: Music

    /// Writes a fresh two-phrase melody for each world: same seed, same tune.
    private func compose(_ t: Theme) {
        rng = SeededRNG(UInt64(t.id*131 + 17)); tempo = t.tempo; key = t.key; minor = t.minor; step = 0; wait = 0; finale = false; building = false
        func phrase() -> [Int?] { var d = [0,2,4].randomElement(using: &rng)!; return (0..<16).map { i in if i % 2 == 1 && Int.random(in: 0..<10, using: &rng) < 7 { return nil }; if i % 4 != 0 && Int.random(in: 0..<10, using: &rng) < 3 { return nil }; d = clamp(d + [-2,-1,-1,1,1,2].randomElement(using: &rng)!, -1, 7); return d } }
        motif = phrase(); answer = phrase(); answer[12] = 0; answer[13] = nil; answer[14] = nil; answer[15] = nil
    }
    private func hz(_ semis: Int) -> Float { 261.63*pow(2, Float(semis)/12) }
    private func degree(_ d: Int) -> Int { let s = minor ? [0,2,3,5,7,8,10] : [0,2,4,5,7,9,11], o = Int(floor(Double(d)/7)); return s[d - o*7] + o*12 + key }
    private func tick() {
        if step % 16 == 0 && building { building = false; finale = true; key += 2; tempo *= 1.08; voices.append(Voice(from: 5200, to: 2600, dur: 1.6, vol: 0.05, t: 0, wave: .whoosh, bus: .music)) }
        let bar = step/16, i = step % 16, chord = (minor ? [0,5,2,6] : [0,4,5,3])[bar % 4]
        func add(_ d: Int, _ dur: Float, _ vol: Float, _ w: Wave, oct: Int = 0, pan: Float = 0) { let f = hz(degree(d) + oct*12); voices.append(Voice(from: f, to: f, dur: dur, vol: vol, t: 0, wave: w, bus: .music, pan: pan)) }
        func hit(_ from: Float, _ to: Float, _ dur: Float, _ vol: Float, _ w: Wave, pan: Float = 0) { voices.append(Voice(from: from, to: to, dur: dur, vol: vol, t: 0, wave: w, bus: .music, pan: pan)) }
        if i == 0 { for (k, c) in [0,2,4].enumerated() { add(chord + c, 2.6, 0.03, .soft, oct: -1, pan: Float(k - 1)*0.5) } }
        if i % 4 == 0 || i == 14 || (finale && i % 2 == 0) { add(chord, finale ? 0.28 : 0.38, 0.12, .pluck, oct: finale && i % 4 == 2 ? -1 : -2) }
        if i % 2 == 0 { add(chord + [0,2,4,7,4,2,4,2][i/2], 0.3, 0.026, .pluck, pan: i % 4 == 0 ? -0.45 : 0.45) }
        if let d = (bar % 4 < 2 ? motif : answer)[i], racing || bar % 8 < 6 { let n = d + (bar % 4 == 1 ? 1 : 0); add(n, 0.6, 0.06, .bell, oct: 1); if finale { add(n + 2, 0.5, 0.026, .bell, oct: 1, pan: 0.4); add(n, 0.4, 0.018, .pluck, oct: 2, pan: -0.4) } }
        if racing {
            if i % 8 == 0 || (finale && i % 4 == 0) { hit(130, 42, 0.18, finale && i % 8 != 0 ? 0.2 : 0.28, .kick) }
            if i % 8 == 4 { hit(0, 0, 0.13, 0.055, .noise) }
            if i % 2 == 0 || finale { hit(1, 1, 0.035, i % 2 == 0 ? 0.022 : 0.013, .noise, pan: 0.25) }
            if building { hit(0, 0, 0.09, 0.016 + 0.034*Float(i)/16, .noise); if i == 0 { hit(500, 5000, 16*15/tempo, 0.07, .whoosh) } } // a drum roll under a rising whoosh
        }
        step += 1
    }

    // MARK: Mixing

    private func white() -> Float { seed = seed &* 1664525 &+ 1013904223; return Float(Int32(bitPattern: seed))/Float(Int32.max) }
    private func sample(_ dt: Float) -> SIMD2<Float> {
        wait -= dt; if wait <= 0 { wait += 15/tempo; tick() }
        var m = SIMD2<Float>.zero, x = SIMD2<Float>.zero, around = SIMD2<Float>.zero
        for i in voices.indices {
            voices[i].t += dt; let t = voices[i].t; if t < 0 { continue }
            let k: Float = min(1, t/voices[i].dur), q: Float = 1 - k, e: Float = q*q*min(1, t*260)
            let f: Float = mix(voices[i].from, voices[i].to, k) + voices[i].bend*4*k*q
            voices[i].phase += f*dt; let p: Float = voices[i].phase*2*Float.pi; var s: Float
            switch voices[i].wave {
            case .soft: let h: Float = sin(p) + 0.3*sin(p*2.003); s = h*min(1, t*5)*q
            case .bell: let h1: Float = 0.35*sin(p*3.01)*q*q; let h2: Float = 0.12*sin(p*5.4)*pow(q, 6); s = (sin(p) + h1 + h2)*e
            case .pluck: let h1: Float = 0.45*sin(p*2)*q; let h2: Float = 0.25*sin(p*3)*q*q*q; s = (sin(p) + h1 + h2)*e
            case .kick: s = sin(p)*e
            case .noise: let w = white(); voices[i].lp += (w - voices[i].lp)*(voices[i].from > 0.5 ? 0.9 : 0.45); s = (w - voices[i].lp*(voices[i].from > 0.5 ? 1 : 0.2))*e
            case .pure: s = sin(p)*min(1, t*90)*min(1, (voices[i].dur - t)*60)
            case .speech: // a few harmonics shaped like a small mouth opening and closing
                let w = voices[i].tone, wob: Float = p + 0.25*sin(t*38); s = w[0]*sin(wob) + w[1]*sin(2*wob) + w[2]*sin(3*wob); s += w[3]*sin(4*wob) + w[4]*sin(5*wob) + w[5]*sin(6*wob)
                if voices[i].rough > 0 { s *= 0.55 + 0.45*sin(t*voices[i].rough*2*Float.pi) }; s *= min(1, t*45)*min(1, (voices[i].dur - t)*16)
            case .whoosh: let c: Float = min(0.9, 2*sin(Float.pi*min(0.16, f*dt))); voices[i].lp += c*voices[i].bp; let hi: Float = white() - voices[i].lp - 0.7*voices[i].bp; voices[i].bp += c*hi; s = voices[i].bp*sin(Float.pi*sqrt(k))
            }
            s *= voices[i].vol; let pan = voices[i].pan, y = SIMD2<Float>(s*(1 - max(0, pan)), s*(1 + min(0, pan)))
            switch voices[i].bus { case .music: m += y; case .effects: x += y; case .world: around += y }
        }
        voices.removeAll { $0.t >= $0.dur }
        x += kart(dt); around += surroundings(dt)*(placeVol*duck)
        gain += ((muted ? 0 : 1) - gain)*min(1, dt*45)
        let out = (m*(musicVol*duck*hush) + (x + around)*fxVol)*1.25; return SIMD2(tanh(out.x), tanh(out.y))*gain
    }
    /// Engine with gears, wind, tires and the road.
    private func kart(_ dt: Float) -> SIMD2<Float> {
        let v = max(0, car.speed), on = car.speed >= 0, shift: [Float] = [0, 11, 20, 29, 38, 90]
        if v > shift[gear + 1] { gear += 1 } else if gear > 0 && v < shift[gear] - 2 { gear -= 1 }
        let within: Float = min(1.25, (v - shift[gear])/(gear == 4 ? 18 : 10)), pitch: Float = [1, 1.16, 1.1, 1.06, 1.22, 0.86, 0.8, 0.94][car.kart]
        let want: Float = (50 + Float(gear)*9 + 44*max(0, within))*pitch*(car.air ? 1.16 : 1)*(car.boost ? 1.1 : 1)
        humVol += ((on ? 0.0085 + min(0.006, v*0.00016) : 0) - humVol)*dt*6; humFreq += (want - humFreq)*dt*10; hum += humFreq*dt*0.5; hum -= floor(hum)
        let p: Float = hum*4*Float.pi; var e: Float = sin(p) + 0.55*sin(2*p) + 0.34*sin(3*p + 0.6); e += 0.2*sin(4*p) + 0.14*sin(6*p + 1.1); e *= 1 + 0.22*sin(p*0.5) // every other beat is a little stronger
        humLow += (e - humLow)*(0.1 + 0.1*min(1, v/40)); let n = white(), n2 = white(); nlp += (n - nlp)*0.16
        // Tires: a filtered hiss that climbs as a drift charges, with a soft note under it
        let d = Float(car.drift); tire += ((d > 0 ? 0.05 : 0) - tire)*dt*14; tirePitch += (650 + d*230 + v*6 - tirePitch)*dt*6; let c: Float = 2*sin(Float.pi*tirePitch*dt); tireLow += c*tireBand; tireBand += c*(n - tireLow - 0.45*tireBand)
        sing += ((car.drift > 1 ? 0.0075 : 0) - sing)*dt*8; singPhase += (car.drift > 2 ? 784 : 587.3)*dt; singPhase -= floor(singPhase)
        rumble += ((car.rough && on ? min(1, v/16)*0.2 : 0) - rumble)*dt*12; rumbleLow += (n2 - rumbleLow)*0.018; rub += ((car.scrape > 0 ? 0.03 : 0) - rub)*dt*16
        wind += ((on ? max(0, v - 18)*0.0011 : 0) - wind)*dt*5; windLow += (n2 - windLow)*(car.boost ? 0.24 : 0.12)
        let mid: Float = humLow*humVol*1.7 + nlp*v*0.0005 + tireBand*tire + sin(singPhase*2*Float.pi)*sing*(0.75 + 0.25*sin(clock*44)) + rumbleLow*rumble + (n - nlp)*rub, air: Float = windLow*wind
        return SIMD2(mid + air, mid + air*0.6 + nlp*wind*0.4)
    }
    /// Birds, waves, crickets, wind, or a slow shimmer, depending on the world.
    private func surroundings(_ dt: Float) -> SIMD2<Float> {
        clock += dt; nearNow += (near - nearNow)*dt*2
        if place != nextPlace { placeVol -= dt*1.6; if placeVol <= 0 { placeVol = 0; place = nextPlace; nextCall = 0.8 } } else { placeVol = min(1, placeVol + dt*0.7) }
        nextCall -= dt; if nextCall <= 0 { nextCall = call() }
        let a = white(), b = white(); func sway(_ period: Float, _ o: Float = 0) -> Float { 0.5 + 0.5*sin(clock*2*Float.pi/period + o) }
        switch place {
        case 0: // a light breeze, and the windmill sails going round
            airL.x += (a - airL.x)*0.05; airR.x += (b - airR.x)*0.05; let w: Float = 0.04*(0.4 + 0.6*sway(9)), s: Float = nearNow*0.16*pow(sway(1.15), 3); airL.y += (a - airL.y)*0.02; return SIMD2(airL.x*w + airL.y*s, airR.x*w + airL.y*s)
        case 1: // two sets of waves, out of step
            airL.x += (a - airL.x)*0.07; airR.x += (b - airR.x)*0.07; let u: Float = pow(sway(7.3), 3), v: Float = pow(sway(10.7, 2), 3), k: Float = 0.085*(1 + nearNow*0.5); return SIMD2(airL.x*(0.15 + u + 0.4*v), airR.x*(0.15 + v + 0.4*u))*k
        case 2: // two crickets, one on each side
            airL.x += (a - airL.x)*0.03; airR.x += (b - airR.x)*0.03; cricket.x += 4150*dt; cricket.x -= floor(cricket.x); cricket.y += 4560*dt; cricket.y -= floor(cricket.y)
            func trill(_ every: Float, _ o: Float) -> Float { let t = (clock + o).truncatingRemainder(dividingBy: every); return t < 0.16 ? pow(max(0, sin(t*Float.pi*2*19)), 2) : 0 }; let l: Float = sin(cricket.x*2*Float.pi)*trill(0.82, 0)*0.013, r: Float = sin(cricket.y*2*Float.pi)*trill(1.07, 0.4)*0.01, w: Float = 0.04*sway(11)
            return SIMD2(l + r*0.25 + airL.x*w, r + l*0.25 + airR.x*w)
        case 3: // wind that rises and falls, quieter inside the cave
            func band(_ s: inout SIMD2<Float>, _ n: Float, _ f: Float) -> Float { let c: Float = 2*sin(Float.pi*f*dt); s.x += c*s.y; s.y += c*(n - s.x - 0.35*s.y); return s.y }
            let g: Float = 0.085*(0.35 + 0.65*sway(8.5)*sway(13, 1))*(1 - 0.75*nearNow); return SIMD2(band(&airL, a, 330 + 240*sway(8.5)), band(&airR, b, 390 + 260*sway(11, 2)))*g
        default: // a slow chord
            let f = SIMD4<Float>(146.8, 220.4, 293.2, 440.9); pad += f*dt; pad -= pad.rounded(.down); let g: Float = 0.0095*(1 + nearNow*0.9), two = 2*Float.pi; return SIMD2(sin(pad.x*two)*sway(9) + sin(pad.z*two)*sway(7, 2)*0.7, sin(pad.y*two)*sway(11, 1) + sin(pad.w*two)*sway(6, 3)*0.45)*g
        }
    }
    /// One call from something living nearby. Returns the wait before the next.
    private func call() -> Float {
        func r(_ a: Float, _ b: Float) -> Float { .random(in: a...b, using: &chance) }; let pan = r(-0.8, 0.8), far = r(0.45, 1)
        func note(_ a: Float, _ b: Float, _ d: Float, _ v: Float, at t: Float, _ w: Wave = .pure, bend: Float = 0) { voices.append(Voice(from: a, to: b, dur: d, vol: v*far, t: -t, wave: w, bus: .world, pan: pan, bend: bend)) }
        switch place {
        case 0: let f = r(2300, 3300), n = Int(r(2, 6)), up: Float = r(0, 1) < 0.5 ? 1.22 : 0.84; for k in 0..<n { note(f*(k % 2 == 0 ? 1 : 1.12), f*up, 0.075, 0.032, at: Float(k)*0.105) }; return r(1.4, 4.5)
        case 1: let f = r(900, 1150); for k in 0..<Int(r(2, 4.9)) { note(f, f*0.72, 0.26, 0.024, at: Float(k)*0.34, .pure, bend: f*0.16) }; return r(5, 11)
        case 2: for k in 0..<Int(r(2, 4.9)) { let f = hz([24,26,29,31,33].randomElement(using: &chance)!); note(f, f, 1.8, 0.024, at: Float(k)*r(0.16, 0.4), .bell) }; return r(4, 9)*(1 - nearNow*0.6)
        case 3: return 6
        default: let f = hz([31,33,36,38,43].randomElement(using: &chance)!); note(f, f, 2.2, 0.016, at: 0, .bell); note(f*1.5, f*1.5, 1.8, 0.01, at: 0.22, .bell); return r(2.5, 6)
        }
    }

    // MARK: Effects

    private func push(_ v: [Voice]) { lock.lock(); voices += v; lock.unlock() }
    /// Coins climb the scale as a streak builds.
    func coin(_ streak: Int) {
        let n = [0,2,4,7,9,12,14,16,19,21,24][min(streak, 11) - 1] + 12, side: Float = streak % 2 == 0 ? 0.3 : -0.3
        push([Voice(from: hz(n), to: hz(n), dur: 0.28, vol: 0.065, t: 0, wave: .bell), Voice(from: hz(n+7), to: hz(n+7), dur: 0.42, vol: 0.055, t: -0.05, wave: .bell, pan: side), Voice(from: hz(n+19), to: hz(n+19), dur: 0.5, vol: 0.014, t: -0.05, wave: .pure, pan: -side), Voice(from: 1, to: 1, dur: 0.03, vol: 0.03, t: 0, wave: .noise)])
    }
    /// A short sound from a racer. Each has its own, and nobody speaks twice within a second and a half.
    func voice(_ r: Racer, happy: Bool, volume: Float = 1, pan: Float = 0) {
        lock.lock(); defer { lock.unlock() }; if let t = lastWords[r.id], clock - t < 1.5 { return }; lastWords[r.id] = clock
        func say(_ a: Float, _ b: Float, _ d: Float, bend: Float = 0, at t: Float = 0, rough: Float = 0, mouth: (Float, Float)) {
            let mid = (a + b)/2 + bend*0.6; var w = SIMD8<Float>.zero; for h in 1...6 { let f = mid*Float(h), x = (f - mouth.0)/(mouth.0*0.4), y = (f - mouth.1)/(mouth.1*0.28); w[h-1] = exp(-x*x) + 0.5*exp(-y*y) + 0.16/Float(h) }; w /= max(0.5, w.sum())
            voices.append(Voice(from: a, to: b, dur: d, vol: 0.13*volume, t: -t, wave: .speech, pan: pan, bend: bend, rough: rough, tone: w)) }
        switch r.species {
        case .kitty: let m: (Float, Float) = (1050, 2400); happy ? say(580, 740, 0.28, bend: 210, mouth: m) : say(490, 320, 0.36, bend: 60, mouth: m)
        case .purin: let m: (Float, Float) = (520, 1150); if happy { say(240, 290, 0.14, mouth: m); say(290, 355, 0.2, at: 0.17, mouth: m) } else { say(220, 145, 0.38, rough: 18, mouth: m) }
        case .melody: let m: (Float, Float) = (1350, 2950); if happy { for k in 0..<3 { say(880 + Float(k)*110, 1100 + Float(k)*120, 0.085, at: Float(k)*0.1, mouth: m) } } else { for k in 0..<2 { say(760, 560, 0.15, at: Float(k)*0.18, mouth: m) } }
        case .keroppi: let m: (Float, Float) = (640, 1320); if happy { say(215, 265, 0.13, rough: 42, mouth: m); say(265, 345, 0.17, at: 0.17, rough: 48, mouth: m) } else { say(170, 120, 0.36, rough: 30, mouth: m) }
        case .kuromi: let m: (Float, Float) = (1220, 2650); if happy { say(660, 960, 0.1, mouth: m); say(720, 1100, 0.13, at: 0.14, mouth: m) } else { say(640, 380, 0.32, bend: 50, mouth: m) }
        case .sam: let m: (Float, Float) = (760, 1700); happy ? say(330, 415, 0.26, bend: 60, rough: 34, mouth: m) : say(310, 205, 0.38, rough: 26, mouth: m)
        }
    }
    /// `vol` and `pan` place a sound out in the world: quieter, and to one side.
    func play(_ e: Effect, vol: Float = 1, pan: Float = 0) {
        func push(_ v: [Voice]) { self.push(v.map { var x = $0; x.vol *= vol; x.pan = max(-1, min(1, x.pan + pan)); return x }) }
        func arp(_ n: [Int], _ gap: Float, _ d: Float, _ v: Float = 0.1) -> [Voice] { n.enumerated().map { Voice(from: hz($1), to: hz($1), dur: d, vol: v, t: -Float($0)*gap, wave: .bell) } }
        func sweep(_ a: Float, _ b: Float, _ d: Float, _ v: Float, _ w: Wave = .pluck) -> [Voice] { [Voice(from: a, to: b, dur: d, vol: v, t: 0, wave: w)] }
        switch e {
        case .beep: push(arp([12], 0, 0.35)); case .go: push(arp([24,19,16], 0, 0.8)); case .gift: push(arp([12,16,19,24], 0.045, 0.3)); case .charge: push(arp([19,26], 0.04, 0.2, 0.06)); case .draft: push(sweep(300, 620, 0.35, 0.04) + sweep(500, 1500, 0.5, 0.09, .whoosh))
        case .boost: push(sweep(180, 920, 0.5, 0.075) + sweep(320, 2600, 0.75, 0.2, .whoosh) + sweep(90, 45, 0.22, 0.14, .kick)); case .trick: push(arp([16,21,28], 0.06, 0.25) + sweep(700, 2400, 0.3, 0.08, .whoosh)); case .land: push(sweep(120, 45, 0.16, 0.25, .kick) + sweep(900, 250, 0.22, 0.12, .whoosh))
        case .hit: push(sweep(480, 80, 0.6, 0.16) + [Voice(from: 0, to: 0, dur: 0.25, vol: 0.12, t: 0, wave: .noise)]); case .lap: push(arp([12,19,24], 0.09, 0.45)); case .win: push(arp([12,16,19,24,19,24,28,31], 0.12, 0.7))
        case .click: push(arp([19], 0, 0.12, 0.06)); case .buy: push(arp([12,19,24,31], 0.06, 0.5)); case .star: push(arp([24,31], 0.07, 0.6)); case .deny: push(sweep(200, 130, 0.2, 0.09))
        case .splash: push(sweep(2600, 500, 0.42, 0.2, .whoosh) + [Voice(from: 900, to: 1500, dur: 0.07, vol: 0.03, t: -0.12, wave: .pure, pan: 0.3), Voice(from: 1100, to: 1900, dur: 0.06, vol: 0.025, t: -0.2, wave: .pure, pan: -0.3)])
        case .bump: push(sweep(170, 70, 0.12, 0.2, .kick) + sweep(420, 260, 0.09, 0.05))
        case .unlock: push(arp([0,7,12,16,19,24], 0.085, 1.1, 0.075) + [12,16,19,24].map { Voice(from: hz($0), to: hz($0), dur: 2.2, vol: 0.035, t: -0.55, wave: .soft) } + sweep(600, 5200, 0.6, 0.1, .whoosh))
        }
    }
}
