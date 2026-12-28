import ScreenSaver

@objc(BubbleMacSaverView)
final class BubbleMacSaverView: ScreenSaverView {
    private var bubbles: Bubbles?
    override init?(frame: NSRect, isPreview: Bool) {
        super.init(frame: frame, isPreview: isPreview)
        wantsLayer = true
        layer?.backgroundColor = NSColor(srgbRed:0.025,green:0.055,blue:0.12,alpha:1).cgColor
        animationTimeInterval = 1/60
    }
    required init?(coder: NSCoder) { super.init(coder: coder) }
    override func animateOneFrame() {
        if bubbles == nil, let layer { bubbles = Bubbles(layer) }
        bubbles?.tick()
    }
}
