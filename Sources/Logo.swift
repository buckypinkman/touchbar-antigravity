import Cocoa
import QuartzCore

// The Antigravity logo as a character. Its outline is traced from Antigravity's own app icon and
// filled the same way: a blue body that lightens towards the feet, under a cap that sweeps from
// green through yellow and orange to red and purple. Everything is drawn procedurally every frame
// from the current mood and the time since it started, so the logo can hover, fly, tap a foot,
// flip and fall over.

enum Mood: String { case idle, working, waiting, done, stopped }

struct Scene {
    var mood: Mood
    var t: Double          // seconds since this mood started
    var title: String
    var subtitle: String
}

// MARK: - Helpers

private func rgb(_ v: UInt32, _ a: CGFloat = 1) -> CGColor {
    CGColor(srgbRed: CGFloat((v >> 16) & 0xFF) / 255, green: CGFloat((v >> 8) & 0xFF) / 255,
            blue: CGFloat(v & 0xFF) / 255, alpha: a)
}
private func clamp01(_ x: Double) -> Double { min(1, max(0, x)) }
private func seg(_ t: Double, _ a: Double, _ b: Double) -> Double { clamp01((t - a) / (b - a)) }
private func easeOut(_ x: Double) -> Double { 1 - (1 - x) * (1 - x) }
private func easeIn(_ x: Double) -> Double { x * x }
private func easeInOut(_ x: Double) -> Double { x < 0.5 ? 2 * x * x : 1 - pow(-2 * x + 2, 2) / 2 }
private func rad(_ deg: CGFloat) -> CGFloat { deg * .pi / 180 }
private func fmod(_ a: Double, _ b: Double) -> Double { let r = a.truncatingRemainder(dividingBy: b); return r < 0 ? r + b : r }
private func smoothstep(_ x: CGFloat) -> CGFloat { let k = min(1, max(0, x)); return k * k * (3 - 2 * k) }
private func wave(_ t: Double, _ period: Double, _ phase: Double = 0) -> CGFloat { CGFloat(sin(t * 2 * .pi / period + phase)) }

/// Tiny deterministic RNG so particles look random but stay stable frame to frame.
private struct LCG {
    var s: UInt64
    init(_ seed: Int) { s = UInt64(truncatingIfNeeded: seed &* 2654435761 &+ 1013904223) | 1 }
    mutating func next() -> Double {
        s = s &* 6364136223846793005 &+ 1442695040888963407
        return Double((s >> 33) & 0xFFFFFF) / Double(0xFFFFFF)
    }
}

/// Smooth flicker in 0...1, changing about `rate` times a second.
private func flicker(_ t: Double, rate: Double, seed: Int = 0) -> CGFloat {
    let f = t * rate, i = Int(floor(f)), k = f - floor(f)
    var a = LCG(i &* 31 &+ seed), b = LCG((i + 1) &* 31 &+ seed)
    let x = a.next(), y = b.next()
    return CGFloat(x + (y - x) * (k * k * (3 - 2 * k)))
}

private enum Palette {
    static let blue = rgb(0x4285F4), red = rgb(0xEA4335), yellow = rgb(0xFBBC04), green = rgb(0x34A853)
    static let google = [blue, red, yellow, green]
    static let sky = rgb(0x8AB4F8)
    static let dust = rgb(0xD5D9DF)
}

// MARK: - The logo

private enum Logo {
    /// Outline traced from Antigravity's app icon: x centred, y up from the feet, in units of the
    /// logo's height (it is about 1.08 wide). It starts at the tip of the left foot and runs over the
    /// top, down the right leg and back up under the arch.
    static let outline: [CGPoint] = ([
        (-0.537, 0.018), (-0.531, 0.055), (-0.506, 0.087), (-0.479, 0.116), (-0.455, 0.149), (-0.433, 0.182),
        (-0.414, 0.217), (-0.396, 0.253), (-0.380, 0.290), (-0.366, 0.327), (-0.353, 0.365), (-0.340, 0.404),
        (-0.328, 0.442), (-0.317, 0.480), (-0.306, 0.519), (-0.296, 0.557), (-0.285, 0.596), (-0.273, 0.634),
        (-0.262, 0.673), (-0.250, 0.711), (-0.238, 0.749), (-0.224, 0.787), (-0.208, 0.824), (-0.191, 0.860),
        (-0.170, 0.895), (-0.146, 0.927), (-0.118, 0.955), (-0.085, 0.978), (-0.048, 0.992), (-0.008, 0.998),
        (0.032, 0.996), (0.071, 0.985), (0.106, 0.967), (0.137, 0.941), (0.163, 0.911), (0.185, 0.877),
        (0.204, 0.842), (0.220, 0.805), (0.235, 0.768), (0.248, 0.730), (0.260, 0.692), (0.272, 0.653),
        (0.282, 0.615), (0.293, 0.576), (0.304, 0.537), (0.314, 0.499), (0.326, 0.460), (0.338, 0.422),
        (0.349, 0.384), (0.363, 0.346), (0.377, 0.308), (0.391, 0.271), (0.408, 0.235), (0.427, 0.199),
        (0.448, 0.165), (0.471, 0.132), (0.496, 0.101), (0.524, 0.072), (0.540, 0.036), (0.520, 0.005),
        (0.480, 0.006), (0.444, 0.021), (0.412, 0.045), (0.381, 0.071), (0.353, 0.100), (0.327, 0.130),
        (0.303, 0.163), (0.281, 0.196), (0.259, 0.230), (0.239, 0.264), (0.219, 0.299), (0.198, 0.333),
        (0.175, 0.366), (0.150, 0.397), (0.120, 0.424), (0.086, 0.445), (0.048, 0.458), (0.009, 0.463),
        (-0.031, 0.461), (-0.070, 0.450), (-0.106, 0.432), (-0.137, 0.407), (-0.163, 0.377), (-0.187, 0.345),
        (-0.208, 0.310), (-0.228, 0.276), (-0.249, 0.241), (-0.270, 0.207), (-0.291, 0.173), (-0.315, 0.141),
        (-0.340, 0.110), (-0.368, 0.081), (-0.397, 0.054), (-0.429, 0.029), (-0.464, 0.009), (-0.503, 0.000),
    ] as [(CGFloat, CGFloat)]).map { CGPoint(x: $0.0, y: $0.1) }

    static let width: CGFloat = 1.08
    static let hollowTop: CGFloat = 0.46       // the inside of the arch
    static let middle = CGPoint(x: 0, y: 0.55) // the cap swirls around this

    /// The colour cap: soft spots of colour over the blue body (x, y, radius, colour, alpha), drawn in
    /// order. The last one brings the blue back into the middle of the arch.
    static let cap: [(CGFloat, CGFloat, CGFloat, UInt32, CGFloat)] = [
        (-0.31, 0.50, 0.22, 0x36A3C9, 0.85),   // teal
        (-0.26, 0.70, 0.30, 0x5DBE6A, 1),      // green
        (-0.12, 0.91, 0.27, 0xD9C22E, 1),      // yellow
        (0.03, 0.99, 0.24, 0xF5952E, 1),       // orange
        (0.18, 0.87, 0.28, 0xF04E3E, 1),       // red
        (0.30, 0.62, 0.21, 0x9B7FD0, 0.65),    // purple
        (0.02, 0.40, 0.26, 0x3A8BFB, 1),       // blue core
    ]
    static let capGradients: [CGGradient] = cap.map {
        CGGradient(colorsSpace: CGColorSpace(name: CGColorSpace.sRGB),
                   colors: [rgb($0.3, $0.4), rgb($0.3, $0.4 * 0.85), rgb($0.3, 0)] as CFArray, locations: [0, 0.4, 1])!
    }
    static let body = CGGradient(colorsSpace: CGColorSpace(name: CGColorSpace.sRGB),
                                 colors: [rgb(0x5AA6F7), rgb(0x3A8BFB), rgb(0x3486FD)] as CFArray, locations: [0, 0.25, 1])!
}

/// How the logo is posed in one frame. Lengths in points unless noted; "logo units" are fractions of its height.
struct LogoPose {
    var x: CGFloat = 0                 // offset from the logo's home position
    var lift: CGFloat = 0              // height of the feet above the ground
    var rot: CGFloat = 0               // degrees, clockwise, about the middle of the logo
    var sx: CGFloat = 1, sy: CGFloat = 1   // squash and stretch, about the feet
    var lean: CGFloat = 0              // shear: the top moves right by lean × height
    var legL = CGVector.zero, legR = CGVector.zero   // foot offsets, logo units (y up)
    var jelly: CGFloat = 0, jellyPhase: CGFloat = 0  // wobble along the body, logo units
    var scale: CGFloat = 1             // overall size (smaller = further away)
    var swirl: CGFloat = 0             // turn of the colour cap, radians
    var dim: CGFloat = 0               // 0...1: drains the colour (when it has fallen over)
    var rest = false                   // put the lowest point on the ground, whatever the rotation
}

/// Where the character lives in the bar.
private struct Stage {
    let rect: CGRect       // clip rect
    let ground: CGFloat    // y of the ground (the view is flipped: down is +)
    let home: CGFloat      // x of the logo's centre at rest
    let span: CGFloat      // how far it may wander to the right of home
    let size: CGFloat      // logo height in points
    var compact: Bool { span == 0 }
}

// MARK: - Choreography

// Ready: an antigravity hover over a light pad. Every 16 s it glides across its stage, turns a slow
// somersault in mid-air, and glides back.
private let idleLoop = 16.0

private func idlePose(_ t: Double, _ st: Stage) -> LogoPose {
    var p = LogoPose()
    p.lift = 4.5 + 1.5 * wave(t, 2.6)
    p.rot = 2.5 * wave(t, 5.2)
    p.sy = 1 + 0.015 * wave(t, 2.6, 1)
    p.sx = 2 - p.sy
    p.swirl = 0.12 * wave(t, 7)
    let u = fmod(t, idleLoop)
    if !st.compact {
        var pos = 0.0
        if u >= 4 && u < 6 {
            let k = seg(u, 4, 6)
            pos = easeInOut(k)
            p.rot += 10 * CGFloat(sin(.pi * k)); p.lean = 0.05 * CGFloat(sin(.pi * k))
        } else if u >= 6 && u < 11.5 {
            pos = 1
        } else if u >= 11.5 && u < 13.5 {
            let k = seg(u, 11.5, 13.5)
            pos = 1 - easeInOut(k)
            p.rot -= 10 * CGFloat(sin(.pi * k)); p.lean = -0.05 * CGFloat(sin(.pi * k))
        }
        p.x = st.span * CGFloat(pos)
    }
    if u >= 8.2 && u < 10.6 {   // the somersault: float up, roll over, drift back down
        let k = seg(u, 8.2, 10.6)
        p.lift += 5 * CGFloat(sin(.pi * k))
        p.rot += 360 * CGFloat(easeInOut(seg(u, 8.5, 10.3)))
        p.scale = 1 - 0.14 * CGFloat(sin(.pi * k))
        p.legL = CGVector(dx: 0.05, dy: 0.06 * CGFloat(sin(.pi * k)))   // tuck the feet in
        p.legR = CGVector(dx: -0.05, dy: 0.06 * CGFloat(sin(.pi * k)))
    }
    return p
}

// Building: liftoff. It hovers high on a rocket flame, shaking with thrust, while the cap swirls.
private func workingPose(_ t: Double, _ st: Stage) -> LogoPose {
    var p = LogoPose()
    p.x = st.span / 2 + 0.3 * CGFloat(sin(t * 83))
    p.lift = 7 + 0.8 * wave(t, 1.3) + 0.25 * CGFloat(sin(t * 71))
    p.rot = 3 * wave(t, 1.9)
    p.sy = 1.03 + 0.015 * CGFloat(sin(t * 29))
    p.sx = 0.98
    p.swirl = 0.5 * wave(t, 2.4)
    p.legL = CGVector(dx: 0, dy: 0.03 * CGFloat(sin(t * 40)))       // feet flutter in the exhaust
    p.legR = CGVector(dx: 0, dy: 0.03 * CGFloat(sin(t * 40 + .pi)))
    return p
}

// Needs you: gravity is back. It stands on the ground tapping a foot (tap, tap, tap... pause) and
// pings for attention.
private let tapCycle = 1.6
private let tapStarts = [0.0, 0.22, 0.44]

private func waitingPose(_ t: Double, _ st: Stage) -> LogoPose {
    var p = LogoPose()
    p.lean = -0.04                     // weight on the left foot
    p.swirl = 0.15 * wave(t, tapCycle)
    let u = fmod(t, tapCycle)
    p.sy = 1 + 0.012 * wave(t, tapCycle, 2)
    for s in tapStarts where u >= s && u < s + 0.22 {
        let v = (u - s) / 0.2
        var up = 0.0
        if v < 0.5 { up = easeOut(v / 0.5) } else if v < 0.7 { up = 1 - easeIn((v - 0.5) / 0.2) }
        p.legR = CGVector(dx: 0.06 * CGFloat(up), dy: 0.22 * CGFloat(up))
        p.lean = -0.04 - 0.05 * CGFloat(up)
        p.rot = -3 * CGFloat(up)
        if v >= 0.7 {                  // the stamp: a little squash through the body
            let d = CGFloat(1 - seg(v, 0.7, 1.1))
            p.sy = 1 - 0.035 * d; p.sx = 1 + 0.02 * d
        }
    }
    return p
}

/// Times (since the tap cycle started) when the foot hits the ground.
private func tapImpacts() -> [Double] { tapStarts.map { $0 + 0.14 } }

// Done: crouch, launch, backflip, land with a wobble, two happy hops, fireworks. Then it floats
// proudly, glowing, with sparkles twinkling around it.
private let celebrateDuration = 3.0

private func donePose(_ t: Double, _ st: Stage) -> LogoPose {
    var p = LogoPose()
    p.x = st.span / 2
    if t < 0.25 {                                         // crouch
        let k = CGFloat(easeOut(seg(t, 0, 0.25)))
        p.sy = 1 - 0.22 * k; p.sx = 1 + 0.14 * k
    } else if t < 1.2 {                                   // launch and backflip
        let a = seg(t, 0.25, 1.2)
        p.lift = 10 * CGFloat(4 * a * (1 - a))
        let stretch = CGFloat(1 - seg(t, 0.25, 0.55))
        p.sy = 1 + 0.18 * stretch; p.sx = 1 - 0.1 * stretch
        p.rot = -360 * CGFloat(easeInOut(seg(t, 0.35, 1.1)))
        p.scale = 1 - 0.26 * CGFloat(sin(.pi * a))
        let tuck = 0.08 * CGFloat(sin(.pi * a))
        p.legL = CGVector(dx: tuck * 0.6, dy: tuck); p.legR = CGVector(dx: -tuck * 0.6, dy: tuck)
    } else if t < 1.6 {                                   // land: squash, then jelly
        let k = seg(t, 1.2, 1.6)
        let d = CGFloat(exp(-6 * k) * cos(10 * k))
        p.sy = 1 - 0.18 * d; p.sx = 1 + 0.12 * d
        p.jelly = 0.05 * CGFloat(exp(-4 * k)); p.jellyPhase = CGFloat(22 * k)
    } else if t < 2.4 {                                   // two happy hops, leaning left then right
        let n = Int((t - 1.6) / 0.4), k = fmod(t - 1.6, 0.4) / 0.4
        let side: CGFloat = n % 2 == 0 ? 1 : -1
        p.lift = 3.5 * CGFloat(sin(.pi * k))
        p.lean = 0.06 * side * CGFloat(sin(.pi * k))
        p.rot = 6 * side * CGFloat(sin(.pi * k))
        if k > 0.85 { let d = CGFloat(seg(k, 0.85, 1)); p.sy = 1 - 0.06 * d; p.sx = 1 + 0.04 * d }
    } else if t < celebrateDuration {                     // rise into the hover
        p.lift = 4 * CGFloat(easeInOut(seg(t, 2.4, celebrateDuration)))
    } else {                                              // proud float
        let u = t - celebrateDuration
        p.lift = 4 + 1.4 * wave(u, 2.4)
        p.rot = 3 * wave(u, 4.8)
        p.swirl = 0.35 * wave(u, 3.2)
    }
    return p
}

/// Fireworks: (time, x offset from the logo, y from the top of the bar).
private func fireworks(_ st: Stage) -> [(Double, CGFloat, CGFloat)] {
    st.compact ? [(0.8, 0, 7), (1.9, 0, 9)] : [(0.8, 0, 7), (1.75, -17, 9), (2.15, 18, 6), (2.6, -4, 5)]
}

// Stopped: gravity wins. It topples over and lies on its side, drained of colour and seeing stars.
// Every few seconds it tries to get up, sputters, and flops back down.
private let fallen: CGFloat = -100
private let struggleStart = 1.6, struggleCycle = 3.4

private func stoppedPose(_ t: Double, _ st: Stage) -> LogoPose {
    var p = LogoPose()
    p.rest = true
    p.x = st.compact ? 0 : 7
    p.dim = CGFloat(0.65 * seg(t, 0.2, 0.8))
    if t < 0.55 {
        p.rot = fallen * CGFloat(easeIn(seg(t, 0, 0.55)))
    } else if t < struggleStart {
        let k = t - 0.55
        p.rot = fallen + 10 * CGFloat(exp(-k * 7) * cos(k * 18))
    } else {
        let u = fmod(t - struggleStart, struggleCycle)
        p.rot = fallen
        if u < 0.5 {                                     // gathering strength: a shiver
            p.rot += 2.5 * CGFloat(sin(u * 55))
        } else if u < 0.95 {                             // heave up
            let k = seg(u, 0.5, 0.95)
            p.rot = fallen + 38 * CGFloat(easeOut(k)) + 2 * CGFloat(sin(u * 70))
            p.lift = 1.5 * CGFloat(k)
        } else if u < 1.1 {                              // wobbling at the top
            p.rot = fallen + 38 + 3 * CGFloat(sin(u * 80)); p.lift = 1.5
        } else if u < 1.35 {                             // flop
            let k = seg(u, 1.1, 1.35)
            p.rot = fallen + 38 * CGFloat(1 - easeIn(k)); p.lift = 1.5 * CGFloat(1 - k)
        } else {                                         // settle
            let k = u - 1.35
            p.rot = fallen + 6 * CGFloat(exp(-k * 8) * cos(k * 20))
        }
    }
    return p
}

// MARK: - Renderer

enum Renderer {
    /// Draws the scene into `bounds` of a flipped view.
    static func draw(_ c: CGContext, bounds: CGRect, scene: Scene, compact: Bool) {
        let st = compact
            ? Stage(rect: bounds, ground: bounds.maxY - 2.5, home: bounds.midX, span: 0, size: min(14.5, bounds.height * 0.5))
            : Stage(rect: CGRect(x: bounds.minX, y: bounds.minY, width: 76, height: bounds.height),
                    ground: bounds.maxY - 2.5, home: bounds.minX + 18, span: 38, size: 17)
        if !compact { drawText(scene, x: bounds.minX + 80, maxX: bounds.maxX - 6, bounds: bounds) }
        c.saveGState()
        c.clip(to: st.rect)
        drawStage(c, scene, st)
        c.restoreGState()
    }

    /// The logo standing still, for the menu bar icon.
    static func drawIcon(_ c: CGContext, in r: CGRect) {
        let st = Stage(rect: r, ground: r.maxY - 1.5, home: r.midX, span: 0, size: r.height - 3)
        drawLogo(c, LogoPose(), st)
    }

    private static func drawStage(_ c: CGContext, _ sc: Scene, _ st: Stage) {
        let t = sc.t
        switch sc.mood {
        case .idle:
            let p = idlePose(t, st)
            drawPad(c, p, st, strength: 1)
            drawMotes(c, t, p, st)
            drawLogo(c, p, st)

        case .working:
            let p = workingPose(t, st)
            drawStreaks(c, t, st)
            drawThrustGlow(c, t, p, st)
            drawExhaust(c, t, p, st)
            drawLogo(c, p, st, behind: { c in drawFlame(c, t) })

        case .waiting:
            let p = waitingPose(t, st)
            drawPing(c, t, p, st)
            drawLogo(c, p, st)
            drawTapDust(c, t, p, st)
            drawQuestion(c, t, p, st)

        case .done:
            let p = donePose(t, st)
            drawFireworks(c, t, p, st)
            if t >= celebrateDuration { drawHalo(c, t, p, st) }
            if t >= 2.4 { drawPad(c, p, st, strength: CGFloat(seg(t, 2.4, celebrateDuration))) }
            if t >= 1.2 && t < 1.6 { drawPuff(c, at: anchor(p, st, CGPoint(x: -0.45, y: 0)), age: t - 1.2, life: 0.4) }
            if t >= 1.2 && t < 1.6 { drawPuff(c, at: anchor(p, st, CGPoint(x: 0.45, y: 0)), age: t - 1.2, life: 0.4) }
            drawLogo(c, p, st)
            if t >= celebrateDuration { drawSparkles(c, t - celebrateDuration, p, st) }

        case .stopped:
            let p = stoppedPose(t, st)
            drawLogo(c, p, st)
            drawStruggle(c, t, p, st)
            drawDizzy(c, t, p, st)
        }
    }

    // MARK: Logo

    /// Logo units to the bar, for this pose.
    private static func placement(_ p: LogoPose, _ st: Stage) -> CGAffineTransform {
        let h = st.size * p.scale
        let pivot = 0.5 * p.sy * h
        var t = CGAffineTransform(translationX: st.home + p.x, y: st.ground - p.lift)
        t = t.translatedBy(x: 0, y: -pivot).rotated(by: rad(p.rot)).translatedBy(x: 0, y: pivot)
        t = t.scaledBy(x: h, y: -h)
        if p.rest {   // shift down until the lowest point touches the ground
            var tt = t
            if let b = shape(p).copy(using: &tt)?.boundingBoxOfPath {
                t = t.concatenating(CGAffineTransform(translationX: 0, y: st.ground - p.lift - b.maxY))
            }
        }
        return t
    }

    /// A point on the logo (logo units) in bar coordinates.
    private static func anchor(_ p: LogoPose, _ st: Stage, _ q: CGPoint) -> CGPoint {
        CGPoint(x: q.x * p.sx, y: q.y * p.sy).applying(placement(p, st))
    }

    /// The outline with the pose's bends applied (legs, jelly, lean, squash), in logo units.
    private static func shape(_ p: LogoPose) -> CGPath {
        let path = CGMutablePath()
        for (i, q) in Logo.outline.enumerated() {
            var x = q.x, y = q.y
            let w = smoothstep(1 - y / 0.5)                // only the legs bend
            let leg = x < 0 ? p.legL : p.legR
            x += leg.dx * w; y += leg.dy * w
            x += p.jelly * CGFloat(sin(p.jellyPhase + y * 5)) * y
            x += p.lean * y
            let pt = CGPoint(x: x * p.sx, y: y * p.sy)
            if i == 0 { path.move(to: pt) } else { path.addLine(to: pt) }
        }
        path.closeSubpath()
        return path
    }

    private static func drawLogo(_ c: CGContext, _ p: LogoPose, _ st: Stage, behind: ((CGContext) -> Void)? = nil) {
        c.saveGState()
        c.concatenate(placement(p, st))
        if let behind { c.saveGState(); behind(c); c.restoreGState() }
        c.addPath(shape(p))
        c.clip()
        c.drawLinearGradient(Logo.body, start: CGPoint(x: 0, y: 0), end: CGPoint(x: 0, y: p.sy),
                             options: [.drawsBeforeStartLocation, .drawsAfterEndLocation])
        let (sn, cs) = (sin(p.swirl), cos(p.swirl))
        for (i, spot) in Logo.cap.enumerated() {
            let dx = spot.0 - Logo.middle.x, dy = spot.1 - Logo.middle.y
            let ctr = CGPoint(x: (Logo.middle.x + dx * cs - dy * sn) * p.sx, y: (Logo.middle.y + dx * sn + dy * cs) * p.sy)
            c.drawRadialGradient(Logo.capGradients[i], startCenter: ctr, startRadius: 0, endCenter: ctr, endRadius: spot.2, options: [])
        }
        if p.dim > 0 {   // drain the colour, then darken a touch
            let all = CGRect(x: -2, y: -2, width: 4, height: 4)
            c.setBlendMode(.saturation)
            c.setFillColor(CGColor(gray: 0.5, alpha: p.dim))
            c.fill(all)
            c.setBlendMode(.normal)
            c.setFillColor(CGColor(gray: 0, alpha: 0.3 * p.dim))
            c.fill(all)
        }
        c.restoreGState()
    }

    // MARK: Ready

    /// The light pad under a hovering logo: wider and brighter the closer it is.
    private static func drawPad(_ c: CGContext, _ p: LogoPose, _ st: Stage, strength: CGFloat) {
        let near = 1 - min(p.lift, 14) / 20
        let cx = st.home + p.x
        let rx = st.size * Logo.width * 0.55 * near * p.scale
        drawGlow(c, center: CGPoint(x: cx, y: st.ground + 0.5), rx: rx, ry: 2, color: Palette.sky, alpha: 0.55 * near * strength)
    }

    /// Motes that fall upwards in the antigravity field under the logo.
    private static func drawMotes(_ c: CGContext, _ t: Double, _ p: LogoPose, _ st: Stage) {
        let cx = st.home + p.x
        for i in 0..<7 {
            var r = LCG(i * 7 + 3)
            let period = 1.8 + r.next() * 1.2
            let shifted = t + r.next() * period
            let phase = fmod(shifted, period) / period
            let n = Int(shifted / period)
            var rr = LCG(i * 977 + n)
            let x = cx + CGFloat(rr.next() - 0.5) * st.size * 0.9 + CGFloat(sin(phase * 6 + Double(i))) * 1.2
            let y = st.ground - CGFloat(phase) * (st.size * 0.95)
            let a = CGFloat(sin(.pi * phase)) * 0.75
            c.setFillColor(i % 3 == 0 ? CGColor(gray: 1, alpha: a) : Palette.sky.copy(alpha: a)!)
            c.fill(CGRect(x: x, y: y, width: 1.1, height: 1.1))
        }
    }

    // MARK: Building

    /// Star streaks rushing down past the rocket, so it reads as climbing.
    private static func drawStreaks(_ c: CGContext, _ t: Double, _ st: Stage) {
        let r = st.rect
        for i in 0..<(st.compact ? 6 : 10) {
            var g = LCG(i * 13 + 5)
            let x = r.minX + 2 + CGFloat(g.next()) * (r.width - 4)
            let speed = 38 + g.next() * 34
            let len = CGFloat(3 + g.next() * 5)
            let y = r.minY + CGFloat(fmod(t * speed + g.next() * 60, Double(r.height + len))) - len
            c.setFillColor(CGColor(gray: 1, alpha: CGFloat(0.12 + g.next() * 0.2)))
            c.fill(CGRect(x: x, y: y, width: 0.8, height: len))
        }
    }

    /// The rocket flame, in logo units, coming out from under the arch.
    private static func drawFlame(_ c: CGContext, _ t: Double) {
        let n = flicker(t, rate: 22)
        let len = 0.72 + 0.18 * n
        let top: CGFloat = Logo.hollowTop - 0.04
        let layers: [(CGFloat, CGFloat, CGColor)] = [
            (0.30, 1.0, rgb(0xEA4335, 0.9)), (0.22, 0.8, rgb(0xFF8A3D)), (0.15, 0.58, Palette.yellow), (0.07, 0.32, rgb(0xFFF6D6)),
        ]
        for (k, (w, f, col)) in layers.enumerated() {
            let hw = w / 2, l = len * f
            let tipX = 0.035 * CGFloat(sin(t * 47 + Double(k) * 1.3))
            let path = CGMutablePath()
            path.move(to: CGPoint(x: -hw, y: top))
            path.addCurve(to: CGPoint(x: tipX, y: top - l), control1: CGPoint(x: -hw, y: top - l * 0.45),
                          control2: CGPoint(x: tipX - hw * 0.35, y: top - l * 0.8))
            path.addCurve(to: CGPoint(x: hw, y: top), control1: CGPoint(x: tipX + hw * 0.35, y: top - l * 0.8),
                          control2: CGPoint(x: hw, y: top - l * 0.45))
            path.addQuadCurve(to: CGPoint(x: -hw, y: top), control: CGPoint(x: 0, y: top + hw * 0.9))
            c.addPath(path)
            c.setFillColor(col)
            c.fillPath()
        }
    }

    private static func drawThrustGlow(_ c: CGContext, _ t: Double, _ p: LogoPose, _ st: Stage) {
        let x = anchor(p, st, CGPoint(x: 0, y: 0)).x
        let n = flicker(t, rate: 18, seed: 9)
        drawGlow(c, center: CGPoint(x: x, y: st.ground), rx: 11, ry: 3, color: rgb(0xFF8A3D), alpha: 0.35 + 0.2 * n)
    }

    /// Exhaust in the four Google colours, spraying down and spreading along the ground.
    private static func drawExhaust(_ c: CGContext, _ t: Double, _ p: LogoPose, _ st: Stage) {
        let nozzle = anchor(p, st, CGPoint(x: 0, y: -0.15))
        let life = 0.55, count = 16
        for i in 0..<count {
            let shifted = t + Double(i) * life / Double(count)
            let age = fmod(shifted, life), f = age / life
            var g = LCG(i * 131 + Int(shifted / life) * 7919)
            let vx = (g.next() - 0.5) * 34, vy = 26 + g.next() * 22
            var x = nozzle.x + CGFloat(vx * age), y = nozzle.y + CGFloat(vy * age)
            if y > st.ground - 0.8 {   // hit the ground: skid sideways
                x += CGFloat(vx >= 0 ? 1 : -1) * (y - st.ground) * 1.2
                y = st.ground - 0.8
            }
            let s = CGFloat(1.6 - 0.8 * f)
            c.setFillColor(Palette.google[i % 4].copy(alpha: CGFloat(1 - f))!)
            c.fill(CGRect(x: x - s / 2, y: y - s / 2, width: s, height: s))
        }
    }

    // MARK: Needs you

    /// A ring pinging out from the tip, a different Google colour each time.
    private static func drawPing(_ c: CGContext, _ t: Double, _ p: LogoPose, _ st: Stage) {
        let u = fmod(t, tapCycle), n = Int(t / tapCycle)
        guard u < 1.0 else { return }
        let tip = anchor(p, st, CGPoint(x: 0, y: 0.95))
        for (j, delay) in [0.0, 0.18].enumerated() {
            let kk = CGFloat(easeOut(seg(u, delay, 1.0)))
            guard kk > 0 else { continue }
            let r = 2 + kk * (st.compact ? 11 : 15)
            c.setStrokeColor(Palette.google[(n + j) % 4].copy(alpha: (1 - kk) * 0.9)!)
            c.setLineWidth(1.2 - 0.5 * kk)
            c.strokeEllipse(in: CGRect(x: tip.x - r, y: tip.y - r, width: r * 2, height: r * 2))
        }
    }

    private static func drawTapDust(_ c: CGContext, _ t: Double, _ p: LogoPose, _ st: Stage) {
        let u = fmod(t, tapCycle)
        let foot = CGPoint(x: st.home + p.x + st.size * 0.5, y: st.ground)
        for hit in tapImpacts() where u >= hit && u < hit + 0.3 {
            drawPuff(c, at: foot, age: u - hit, life: 0.3)
        }
    }

    /// Pixel "?" in Google yellow, synced to the taps: it pops up and tips over, wobbles, and drops.
    private static let questionGlyph = [".###.", "#...#", "....#", "..##.", "..#..", ".....", "..#.."]

    private static func drawQuestion(_ c: CGContext, _ t: Double, _ p: LogoPose, _ st: Stage) {
        let u = fmod(t, tapCycle)
        var hop = 0.0, tilt = 0.0
        if u < 0.16 { hop = sin(u / 0.16 * .pi / 2) }
        else if u < 0.55 { hop = 1; tilt = 12 * sin((u - 0.16) / 0.39 * 2 * .pi) }
        else if u < 0.7 { hop = 1 - easeIn(seg(u, 0.55, 0.7)) * 1.25 }
        else if u < 0.86 { hop = -0.25 + 0.25 * easeOut(seg(u, 0.7, 0.86)) }
        let px: CGFloat = st.compact ? 1.2 : 1.35
        let w = px * 5, h = px * 7
        let tip = anchor(p, st, CGPoint(x: 0.3, y: 1))
        let origin = CGPoint(x: tip.x + 3, y: tip.y - 2 - CGFloat(hop) * 2.5)
        c.saveGState()
        c.translateBy(x: origin.x + w / 2, y: origin.y + h)
        c.rotate(by: rad(CGFloat(tilt)))
        c.translateBy(x: -w / 2, y: -h)
        var rects: [CGRect] = []
        for (r, row) in questionGlyph.enumerated() {
            for (col, ch) in row.enumerated() where ch == "#" {
                rects.append(CGRect(x: CGFloat(col) * px, y: CGFloat(r) * px, width: px, height: px))
            }
        }
        c.setFillColor(Palette.yellow)
        c.beginPath(); c.addRects(rects); c.fillPath()
        c.restoreGState()
    }

    // MARK: Done

    /// Bursts of sparks in the four Google colours that arc and fall.
    private static func drawFireworks(_ c: CGContext, _ t: Double, _ p: LogoPose, _ st: Stage) {
        let life = 0.95
        for (b, (start, dx, y)) in fireworks(st).enumerated() {
            let age = t - start
            guard age >= 0, age < life else { continue }
            let centre = CGPoint(x: st.home + st.span / 2 + dx, y: st.rect.minY + y)
            if age < 0.08 {   // the flash
                let r: CGFloat = 2.5 * CGFloat(1 - age / 0.08) + 1
                c.setFillColor(CGColor(gray: 1, alpha: 0.9))
                c.fillEllipse(in: CGRect(x: centre.x - r, y: centre.y - r, width: r * 2, height: r * 2))
            }
            let sparks = st.compact ? 10 : 14
            var g = LCG(b * 101 + 17)
            for i in 0..<sparks {
                let ang = 2 * .pi * Double(i) / Double(sparks) + g.next() * 0.3
                let v = (st.compact ? 16 : 22) + g.next() * 8
                func pos(_ a: Double) -> CGPoint {
                    let a = max(0, a)
                    return CGPoint(x: centre.x + CGFloat(cos(ang) * v * a), y: centre.y + CGFloat(sin(ang) * v * a + 26 * a * a))
                }
                let a0 = pos(age - 0.07), a1 = pos(age)
                c.setStrokeColor(Palette.google[(i + b) % 4].copy(alpha: CGFloat(1 - age / life))!)
                c.setLineWidth(1)
                c.setLineCap(.round)
                c.move(to: a0); c.addLine(to: a1); c.strokePath()
            }
        }
    }

    private static func drawHalo(_ c: CGContext, _ t: Double, _ p: LogoPose, _ st: Stage) {
        let ctr = anchor(p, st, CGPoint(x: 0, y: 0.5))
        let pulse = 0.85 + 0.15 * wave(t, 1.6)
        drawGlow(c, center: ctr, rx: st.size * 0.85 * pulse, ry: st.size * 0.75 * pulse, color: Palette.blue, alpha: 0.32)
    }

    /// Four-point sparkles twinkling around the logo while it floats proudly.
    private static func drawSparkles(_ c: CGContext, _ t: Double, _ p: LogoPose, _ st: Stage) {
        let ctr = anchor(p, st, CGPoint(x: 0, y: 0.5))
        let cycle = 1.5
        for i in 0..<5 {
            let shifted = t + Double(i) * cycle / 5
            let v = fmod(shifted, cycle) / cycle
            var g = LCG(i * 53 + Int(shifted / cycle) * 211)
            let ang = g.next() * 2 * .pi
            let dist = st.size * CGFloat(0.62 + g.next() * 0.3)
            let at = CGPoint(x: ctr.x + CGFloat(cos(ang)) * dist * (st.compact ? 1 : 1.25), y: ctr.y + CGFloat(sin(ang)) * dist * 0.7)
            drawStar(c, at: at, size: 2.4 * CGFloat(sin(.pi * v)), color: Palette.google[i % 4])
        }
    }

    // MARK: Stopped

    private static func drawDizzy(_ c: CGContext, _ t: Double, _ p: LogoPose, _ st: Stage) {
        let appear = CGFloat(seg(t, 0.7, 1.1))
        guard appear > 0 else { return }
        let head = anchor(p, st, CGPoint(x: 0, y: 0.9))
        let centre = CGPoint(x: head.x, y: min(head.y, st.ground - 9) - 4)
        for i in 0..<3 {
            let a = t * 3.6 + Double(i) * 2 * .pi / 3
            let depth = CGFloat(0.75 + 0.25 * sin(a))
            let at = CGPoint(x: centre.x + CGFloat(cos(a)) * 5, y: centre.y + CGFloat(sin(a)) * 1.6)
            drawStar(c, at: at, size: 1.7 * depth * appear, color: i == 1 ? CGColor(gray: 1, alpha: 0.9) : Palette.yellow)
        }
    }

    /// Sparks while it heaves itself up, and a puff when it flops back down.
    private static func drawStruggle(_ c: CGContext, _ t: Double, _ p: LogoPose, _ st: Stage) {
        if t >= 0.55 && t < 0.9 { drawPuff(c, at: anchor(p, st, CGPoint(x: 0, y: 0.6)).with(y: st.ground), age: t - 0.55, life: 0.35) }
        guard t >= struggleStart else { return }
        let u = fmod(t - struggleStart, struggleCycle)
        if u >= 0.5 && u < 1.1 {
            let feet = anchor(p, st, CGPoint(x: 0, y: 0.05))
            for i in 0..<5 {
                let f = fmod(u * 6 + Double(i) * 0.2, 1)
                var g = LCG(i * 37 + Int(u * 6))
                let at = CGPoint(x: feet.x + CGFloat((g.next() - 0.3) * 12 * f), y: feet.y - CGFloat(g.next() * 7 * f) + CGFloat(6 * f * f))
                c.setFillColor((i % 2 == 0 ? Palette.yellow : Palette.red).copy(alpha: CGFloat(1 - f))!)
                c.fill(CGRect(x: at.x, y: at.y, width: 1.2, height: 1.2))
            }
        }
        if u >= 1.35 && u < 1.7 {
            drawPuff(c, at: anchor(p, st, CGPoint(x: 0, y: 0.6)).with(y: st.ground), age: u - 1.35, life: 0.35)
        }
    }

    // MARK: Shared effects

    private static func drawGlow(_ c: CGContext, center: CGPoint, rx: CGFloat, ry: CGFloat, color: CGColor, alpha: CGFloat) {
        guard rx > 0, ry > 0, alpha > 0 else { return }
        let g = CGGradient(colorsSpace: CGColorSpace(name: CGColorSpace.sRGB),
                           colors: [color.copy(alpha: alpha)!, color.copy(alpha: 0)!] as CFArray, locations: [0, 1])!
        c.saveGState()
        c.translateBy(x: center.x, y: center.y)
        c.scaleBy(x: rx, y: ry)
        c.drawRadialGradient(g, startCenter: .zero, startRadius: 0, endCenter: .zero, endRadius: 1, options: [])
        c.restoreGState()
    }

    /// A little cloud of dust.
    private static func drawPuff(_ c: CGContext, at p: CGPoint, age: Double, life: Double) {
        let f = CGFloat(clamp01(age / life))
        for (dx, dy) in [(-2.5, 0.0), (0.0, -1.2), (2.5, 0.0)] as [(CGFloat, CGFloat)] {
            let r = 0.7 + 1.8 * f
            let at = CGPoint(x: p.x + dx * (0.6 + f), y: p.y - 1 + dy - 1.5 * f)
            c.setFillColor(Palette.dust.copy(alpha: 0.5 * (1 - f))!)
            c.fillEllipse(in: CGRect(x: at.x - r, y: at.y - r, width: r * 2, height: r * 2))
        }
    }

    private static func drawStar(_ c: CGContext, at p: CGPoint, size s: CGFloat, color: CGColor) {
        guard s > 0.1 else { return }
        let path = CGMutablePath()
        let pin = s * 0.28
        path.move(to: CGPoint(x: p.x, y: p.y - s))
        path.addQuadCurve(to: CGPoint(x: p.x + s, y: p.y), control: CGPoint(x: p.x + pin, y: p.y - pin))
        path.addQuadCurve(to: CGPoint(x: p.x, y: p.y + s), control: CGPoint(x: p.x + pin, y: p.y + pin))
        path.addQuadCurve(to: CGPoint(x: p.x - s, y: p.y), control: CGPoint(x: p.x - pin, y: p.y + pin))
        path.addQuadCurve(to: CGPoint(x: p.x, y: p.y - s), control: CGPoint(x: p.x - pin, y: p.y - pin))
        c.addPath(path)
        c.setFillColor(color)
        c.fillPath()
    }

    // MARK: Text

    static var workingTitleWidth: CGFloat = 82

    private static func drawText(_ sc: Scene, x: CGFloat, maxX: CGFloat, bounds: CGRect) {
        let title = NSAttributedString(string: sc.title, attributes: [
            .font: NSFont.systemFont(ofSize: 14, weight: .semibold),
            .foregroundColor: NSColor.white,
        ])
        let para = NSMutableParagraphStyle()
        para.lineBreakMode = .byTruncatingTail
        let sub = NSAttributedString(string: sc.subtitle, attributes: [
            .paragraphStyle: para,
            .font: NSFont.systemFont(ofSize: 12, weight: .regular),
            .foregroundColor: NSColor(white: 1, alpha: 0.6),
        ])
        let th = title.size().height
        let y = bounds.midY - th / 2
        title.draw(at: NSPoint(x: x, y: y))
        // While working, the subtitle sits after a fixed column (wide enough for the longest
        // spinner verb plus "..."), so it doesn't jump as the words and dots change.
        let titleCol = sc.mood == .working ? workingTitleWidth : title.size().width
        let subX = x + titleCol + 10
        sub.draw(with: NSRect(x: subX, y: y + (th - sub.size().height) / 2 + 0.5, width: max(0, maxX - subX), height: sub.size().height),
                 options: [.usesLineFragmentOrigin, .truncatesLastVisibleLine])
    }
}

private extension CGPoint {
    func with(y: CGFloat) -> CGPoint { CGPoint(x: x, y: y) }
}
