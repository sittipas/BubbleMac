import Foundation
import IOKit.pwr_mgt

@main struct PlaybackTest {
    static func main() {
        func match(_ type: String, _ name: String, _ owner: String, level: Int = 255) -> Bool {
            Playback.keepsDisplayAwake([kIOPMAssertionTypeKey: type, kIOPMAssertionNameKey: name,
                                        kIOPMAssertionLevelKey: level, "Process Name": owner])
        }
        let display = "PreventUserIdleDisplaySleep"
        precondition(match("NoDisplaySleepAssertion", "Video Wake Lock", "ChatGPT"))
        precondition(match(display, "Video Wake Lock", "Google Chrome"))
        precondition(match(display, "Playing media", "VLC"))
        precondition(!match(display, "Video Wake Lock", "Google Chrome", level: 0))
        precondition(!match(display, "Amphetamine (Single-Use - Display)", "Amphetamine"))
        precondition(!match(display, "caffeinate command-line tool", "caffeinate"))
        precondition(!match("InternalPreventDisplaySleep", "com.apple.powermanagement.delayDisplayOff", "powerd"))
        precondition(!match("PreventUserIdleSystemSleep", "Audio playback", "coreaudiod"))
        precondition(match("PreventUserIdleSystemSleep", "Video playback", "Player"))

        var timer = AutoStart()
        func step(_ now: Double, _ playing: Bool?, idle: Double = 900, delay: Int = 120,
                  overlay: AutoStart.Overlay = .hidden) -> AutoStart.Action {
            timer.check(playback: playing, at: now, idle: idle, delay: delay, overlay: overlay)
        }
        precondition(step(0, false, idle: 119) == .wait)
        precondition(step(1, true, idle: 120) == .wait)
        precondition(step(600, true) == .wait)
        precondition(step(605, nil) == .wait && timer.playing)
        precondition(step(610, false) == .wait)
        precondition(step(729.99, false) == .wait)
        precondition(step(730, false) == .show)
        precondition(step(731, false, overlay: .automatic) == .wait)
        precondition(step(732, true, overlay: .automatic) == .hide)
        precondition(step(733, true, overlay: .manual) == .wait)
        precondition(step(734, false) == .wait)
        precondition(step(750, true) == .wait)
        precondition(step(780, false) == .wait)
        precondition(step(854, false) == .wait)
        precondition(step(900, false, idle: 15) == .wait)
        precondition(step(1005, false, idle: 120) == .show)
        precondition(step(1006, false) == .wait)
        precondition(step(1007, false, idle: 0) == .wait)
        precondition(step(2000, false, delay: 0) == .wait)
        precondition(step(2001, false, delay: 30) == .show)
        print("Passed: display assertions, video start/pause/restart, 120s reset, input, manual mode")
        if CommandLine.arguments.contains("--live") {
            print("Current playback:", Playback.isActive() as Any)
        }
    }
}
