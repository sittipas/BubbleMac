import AppKit
import QuartzCore

@main struct PopTest {
    @MainActor static func main() {
        let root = CALayer()
        root.bounds = CGRect(x: 0, y: 0, width: 1512, height: 982)
        let scene = Bubbles(root)
        let bubbles = scene.surfaces
        let first = bubbles[0].layer
        let pointer = first.position
        let animation = BubblePop(scene, from: pointer, reduceMotion: false)
        let n = bubbles.count
        precondition(n > 1 && animation.duration < 0.9)
        let ctx = CGContext(data: nil, width: 1200, height: 600, bitsPerComponent: 8, bytesPerRow: 0,
            space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
        let times = [0.0, 0.085, 0.14, 0.21, 0.29, 0.38, 0.48, animation.duration]
        for (i, t) in times.enumerated() {
            animation.draw(elapsed: t)
            if i == 1 {
                precondition(first.opacity < 1 && bubbles.contains(where: { $0.layer.opacity == 1 }))
            }
            if i == 3 { precondition(first.opacity == 0 && root.sublayers!.count > n) }
            ctx.saveGState()
            let tile = CGRect(x: (i%4)*300, y: (1-i/4)*300, width: 300, height: 300)
            ctx.clip(to: tile)
            ctx.setFillColor(CGColor(red: 0.045, green: 0.075, blue: 0.14, alpha: 1))
            ctx.fill(tile)
            ctx.translateBy(x: tile.midX - pointer.x, y: tile.midY - pointer.y)
            root.render(in: ctx)
            ctx.restoreGState()
        }
        precondition(bubbles.allSatisfy { $0.layer.opacity == 0 })
        precondition(root.sublayers!.count == n)
        if CommandLine.arguments.count == 2 {
            let png = NSBitmapImageRep(cgImage: ctx.makeImage()!).representation(using: .png, properties: [:])!
            try! png.write(to: URL(fileURLWithPath: CommandLine.arguments[1]))
        }

        let stillRoot = CALayer()
        stillRoot.bounds = root.bounds
        let still = Bubbles(stillRoot)
        let fade = BubblePop(still, from: .zero, reduceMotion: true)
        fade.draw(elapsed: fade.duration / 2)
        precondition(still.surfaces.allSatisfy { $0.layer.opacity == 0.5 && CATransform3DIsIdentity($0.layer.transform) })
        fade.draw(elapsed: fade.duration)
        precondition(still.surfaces.allSatisfy { $0.layer.opacity == 0 })
        print("Passed: \(n) bubbles, stagger, breakup, removal, reduced motion")
    }
}
