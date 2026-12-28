import AppKit
import QuartzCore

// Precompute the thin film and reflections once. Only layer positions change per frame.
private func film(_ phase: Double) -> CGImage {
    let n = 384
    let ctx = CGContext(data: nil, width: n, height: n, bitsPerComponent: 8,
        bytesPerRow: n*4, space: CGColorSpaceCreateDeviceRGB(),
        bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
    let pixels = ctx.data!.assumingMemoryBound(to: UInt8.self)
    func glow(_ x: Double) -> Double { exp(-x*x) }
    for j in 0..<n {
        for i in 0..<n {
            let x = (Double(i)+0.5)/192-1, y = (Double(j)+0.5)/192-1
            let r = hypot(x,y)
            if r >= 1 { continue }
            let angle = atan2(y,x)
            let hue = phase + 2.4*x - 2*y + 1.6*sin(3*y+x) + 7*r*r*r*r
            let edge = glow((r-0.975)/0.023)
            let rim = glow((r-0.989)/0.006)
            let band = glow((r-0.89)/0.11)
            let highlight = glow((angle+2.13)/0.49)*glow((r-0.78)/0.058)
            let dot = glow((x+0.32)/0.052)*glow((y+0.63)/0.065)
            let bounce = glow((angle-1.09)/0.64)*glow((r-0.885)/0.033)
            let light = min(1, highlight*0.94 + dot + bounce*0.72 + rim*0.79)
            let alpha = min(1,(1-r)*192)*min(1,0.052+0.18*r*r+0.24*band+0.5*edge+light)
            let k = (j*n+i)*4
            for c in 0..<3 {
                let tint = 0.59 + 0.41*cos(hue-Double(c)*2.0944)
                let rgb = tint*(1-0.56*glow((r-0.959)/0.012))*(1-light)+light
                pixels[k+c] = UInt8(255*alpha*rgb)
            }
            pixels[k+3] = UInt8(255*alpha)
        }
    }
    return ctx.makeImage()!
}

@MainActor final class Bubbles {
    private static let images = (0..<8).map { film(Double($0)*0.7854) }
    private final class Ball {
        let layer = CALayer()
        var x: Double, y: Double, vx: Double, vy: Double
        let radius: Double
        init(_ x: Double, _ y: Double, _ radius: Double, _ speed: Double) {
            self.x = x
            self.y = y
            self.radius = radius
            let angle = Double.random(in: 0...6.283)
            vx = cos(angle)*speed
            vy = sin(angle)*speed
        }
    }
    private var balls = [Ball]()
    // Snapshot the movement so each bubble keeps drifting until its turn to pop.
    var surfaces: [(layer: CALayer, velocity: CGVector)] {
        balls.map { ($0.layer, CGVector(dx: $0.vx, dy: $0.vy)) }
    }
    private var last = CACurrentMediaTime()
    private var size = CGSize.zero
    private let root: CALayer
    init(_ root: CALayer) {
        self.root = root
        tick()
    }

    private func populate(_ s: CGSize) {
        balls.forEach { $0.layer.removeFromSuperlayer() }
        balls.removeAll()
        size = s
        let scale = min(s.width,s.height)
        guard scale > 1 else { return }
        let count = min(32,Int(12*max(s.width,s.height)/scale))
        for i in 0..<count {
            let r = scale*Double.random(in: 0.052...0.088)
            for _ in 0..<80 {
                let x = Double.random(in: r...s.width-r)
                let y = Double.random(in: r...s.height-r)
                if balls.contains(where: { hypot(x-$0.x,y-$0.y) < r+$0.radius }) { continue }
                let b = Ball(x,y,r,scale*Double.random(in: 0.047...0.116))
                b.layer.contents = Self.images[i % Self.images.count]
                b.layer.bounds = CGRect(x: 0,y: 0,width: 2*r,height: 2*r)
                root.addSublayer(b.layer)
                balls.append(b)
                break
            }
        }
    }

    func tick() {
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        defer { CATransaction.commit() }
        if root.bounds.size != size { populate(root.bounds.size) }
        let now = CACurrentMediaTime()
        let dt = min(0.04,now-last)
        last = now
        for b in balls {
            b.x += dt*b.vx
            b.y += dt*b.vy
        }
        for (i,b) in balls.enumerated() {
            for a in balls.prefix(i) {
                let dx = b.x-a.x, dy = b.y-a.y
                let d = max(0.000001,hypot(dx,dy))
                let overlap = a.radius+b.radius-d
                guard overlap > 0 else { continue }
                let nx = dx/d, ny = dy/d
                let impulse = min(0,(b.vx-a.vx)*nx+(b.vy-a.vy)*ny)
                b.x += nx*overlap/2
                b.y += ny*overlap/2
                a.x -= nx*overlap/2
                a.y -= ny*overlap/2
                b.vx -= impulse*nx
                b.vy -= impulse*ny
                a.vx += impulse*nx
                a.vy += impulse*ny
            }
        }
        for b in balls {
            let r = b.radius
            if b.x < r { b.x = r; b.vx = abs(b.vx) }
            if b.y < r { b.y = r; b.vy = abs(b.vy) }
            if b.x > size.width-r { b.x = size.width-r; b.vx = -abs(b.vx) }
            if b.y > size.height-r { b.y = size.height-r; b.vy = -abs(b.vy) }
            b.layer.position = CGPoint(x:b.x,y:b.y)
        }
    }
}
