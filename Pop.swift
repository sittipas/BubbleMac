import AppKit
import QuartzCore

// Timings are in seconds. All displays share the same start time.
@MainActor final class BubblePop {
    private let bursts: [Burst]
    private let reduceMotion: Bool
    let duration: Double

    init(_ scene: Bubbles, from pointer: CGPoint, reduceMotion: Bool) {
        self.reduceMotion = reduceMotion
        let surfaces = scene.surfaces
        let distances = surfaces.map {
            hypot($0.layer.position.x - pointer.x, $0.layer.position.y - pointer.y)
        }
        let nearest = distances.min() ?? 0
        let span = max(1, (distances.max() ?? 0) - nearest)
        bursts = zip(surfaces, distances).map { surface, distance in
            let delay = reduceMotion ? 0 : 0.18 * (distance - nearest) / span
            return Burst(surface.layer, velocity: surface.velocity, delay: delay)
        }
        duration = reduceMotion ? 0.18 : (bursts.map(\.delay).max() ?? 0) + Burst.rupture + Burst.lifetime
    }

    func draw(elapsed: Double) {
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        defer { CATransaction.commit() }
        for burst in bursts {
            if reduceMotion {
                burst.film.opacity = Float(1 - smooth(elapsed / duration))
            } else {
                burst.draw(elapsed - burst.delay)
            }
        }
    }
}

private func smooth(_ t: Double) -> Double {
    let x = min(1, max(0, t))
    return x * x * (3 - 2 * x)
}

@MainActor private final class Burst {
    let film: CALayer
    let delay: Double
    private let velocity: CGVector
    private let center: CGPoint
    private let radius: Double
    private let spray = CALayer()
    private var fragments = [Fragment]()
    static let rupture = 0.055
    static let lifetime = 0.60

    init(_ film: CALayer, velocity: CGVector, delay: Double) {
        self.film = film
        self.velocity = velocity
        self.delay = delay
        center = film.position
        radius = film.bounds.width / 2
    }

    func draw(_ t: Double) {
        let age = t - Self.rupture
        let drift = t + delay
        let position = CGPoint(x: center.x + velocity.dx * drift, y: center.y + velocity.dy * drift)
        film.position = position
        guard t >= 0 else { return }

        // Brief surface tension, then the transparent film gives way to its rim.
        let scale = 1 - 0.045 * smooth(t / Self.rupture) + 0.20 * smooth(age / 0.10)
        film.transform = CATransform3DMakeScale(scale, scale, 1)
        film.opacity = Float(1 - smooth(age / 0.095))
        guard age >= 0 else { return }
        if age >= Self.lifetime - 0.000001 {
            spray.removeFromSuperlayer()
            return
        }
        if fragments.isEmpty { splitRim() }
        spray.position = position
        for fragment in fragments { fragment.draw(age: age, radius: radius) }
    }

    private func splitRim() {
        // Local (0,0) is the bubble's centre. The container doesn't clip its children.
        film.superlayer?.addSublayer(spray)
        let rotation = Double.random(in: 0..<(2 * .pi))
        let count = 21
        for i in 0..<count {
            let angle = rotation + (Double(i) + .random(in: -0.28...0.28)) * 2 * .pi / Double(count)
            let color = Int.random(in: 0..<Self.tints.count)
            let diameter = min(13, max(3, radius * .random(in: 0.065...0.18)))
            let speed = Double.random(in: 0.42...1.18)
            let life = Double.random(in: 0.38...Self.lifetime)
            addDrop(color, diameter, angle, speed, life)
            if i.isMultiple(of: 2) {
                addDrop(color, diameter * 0.46, angle + 0.075, speed * 0.56, life * 0.82)
            }

            // Short, disconnected crescents of film recoil and thin out ahead of the mist.
            if i.isMultiple(of: 3) {
                let arc = CAShapeLayer()
                let path = CGMutablePath()
                let half = Double.random(in: 0.13...0.32)
                path.addArc(center: .zero, radius: radius, startAngle: angle - half,
                            endAngle: angle + half, clockwise: false)
                arc.path = path
                arc.fillColor = nil
                arc.strokeColor = Self.tints[color].cgColor
                arc.lineCap = .round
                arc.lineWidth = min(3.5, radius * 0.043)
                arc.contentsScale = 2
                spray.addSublayer(arc)
                fragments.append(Fragment(layer: arc, angle: angle, speed: .random(in: 0.18...0.38),
                                          life: .random(in: 0.13...0.23)))
            }
        }
    }

    private func addDrop(_ color: Int, _ diameter: Double, _ angle: Double, _ speed: Double, _ life: Double) {
        let drop = CALayer()
        drop.bounds = CGRect(x: 0, y: 0, width: diameter, height: diameter)
        drop.contents = Self.drops[color]
        spray.addSublayer(drop)
        fragments.append(Fragment(layer: drop, angle: angle, speed: speed, life: life))
    }

    private static let tints = [0.49, 0.56, 0.65, 0.75, 0.89, 0.04, 0.12, 0.40].map {
        NSColor(hue: $0, saturation: 0.56, brightness: 1, alpha: 1)
    }

    // Share small, glossy droplet textures across every bubble and every pop.
    private static let drops: [CGImage] = tints.map { tint in
        let space = CGColorSpaceCreateDeviceRGB()
        let ctx = CGContext(data: nil, width: 48, height: 48, bitsPerComponent: 8,
                            bytesPerRow: 0, space: space,
                            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
        ctx.addEllipse(in: CGRect(x: 1, y: 1, width: 46, height: 46))
        ctx.clip()
        let colors = [NSColor.white, tint, tint.withAlphaComponent(0.64),
                      tint.blended(withFraction: 0.32, of: .black)!, tint]
        let gradient = CGGradient(colorsSpace: space, colors: colors.map(\.cgColor) as CFArray,
                                  locations: [0, 0.31, 0.67, 0.91, 1])!
        ctx.drawRadialGradient(gradient, startCenter: CGPoint(x: 16, y: 33), startRadius: 0,
                               endCenter: CGPoint(x: 24, y: 24), endRadius: 23, options: [])
        ctx.setFillColor(NSColor.white.cgColor)
        ctx.fillEllipse(in: CGRect(x: 10, y: 28, width: 11, height: 11))
        return ctx.makeImage()!
    }
}

private struct Fragment {
    let layer: CALayer
    let angle, speed, life: Double

    func draw(age: Double, radius: Double) {
        let progress = min(1, age / life)
        let fade = smooth((progress - 0.30) / 0.70)
        layer.opacity = Float(smooth(age / 0.035) * (1 - fade))
        guard progress < 1 else { return }
        // Air drag slows the burst. Gravity curves the drops down as they disappear.
        let expansion = 0.96 + speed * (1 - exp(-5.5 * age))
        if let rim = layer as? CAShapeLayer {
            rim.transform = CATransform3DMakeScale(expansion, expansion, 1)
            rim.strokeStart = 0.5 * progress
            rim.strokeEnd = 1 - 0.5 * progress
        } else {
            let distance = radius * expansion
            layer.position = CGPoint(x: cos(angle) * distance,
                                     y: sin(angle) * distance - 1.75 * radius * age * age)
            let scale = (0.48 + 0.52 * smooth(age / 0.075)) * (1 - 0.77 * fade)
            layer.transform = CATransform3DMakeScale(scale, scale, 1)
        }
    }
}
