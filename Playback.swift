import Foundation
import IOKit.pwr_mgt

enum Playback {
    // Read active requests per owner. A machine-wide flag also counts utilities
    // which deliberately keep the display on all day, even without any media.
    static func isActive() -> Bool? {
        var result: Unmanaged<CFDictionary>?
        guard IOPMCopyAssertionsByProcess(&result) == kIOReturnSuccess,
              let owners = result?.takeRetainedValue() as NSDictionary? else { return nil }
        for case let requests as [[String: Any]] in owners.allValues {
            if requests.contains(where: keepsDisplayAwake) { return true }
        }
        return false
    }

    static func keepsDisplayAwake(_ request: [String: Any]) -> Bool {
        guard let type = request[kIOPMAssertionTypeKey] as? String,
              (request[kIOPMAssertionLevelKey] as? NSNumber)?.intValue != 0 else { return false }
        let reason = (request[kIOPMAssertionNameKey] as? String ?? "").lowercased()
        let owner = (request["Process Name"] as? String ?? "").lowercased()
        // Browsers can use the older NoDisplaySleepAssertion with "Video Wake Lock".
        // System-only sleep requests are common for music, downloads and Bluetooth.
        if type == kIOPMAssertPreventUserIdleSystemSleep {
            return reason.contains("video wake lock") || reason.contains("video playback")
                || reason.contains("playing video")
        }
        guard type == kIOPMAssertPreventUserIdleDisplaySleep ||
              type == kIOPMAssertionTypeNoDisplaySleep else { return false }
        if ["amphetamine", "caffeinate", "caffeine", "keepingyouawake", "powerd"].contains(owner)
            || reason.hasPrefix("amphetamine (") { return false }
        return true
    }
}

struct AutoStart {
    enum Overlay { case hidden, automatic, manual }
    enum Action { case wait, show, hide }
    private(set) var playing = false
    private var playbackEnded: TimeInterval?
    private var armed = true

    mutating func disarm() {
        armed = false
    }

    mutating func check(playback: Bool?, at now: TimeInterval, idle: TimeInterval,
                        delay: Int, overlay: Overlay) -> Action {
        // A failed query should not look like a player pausing. Keep the last
        // known state and retry before starting an automatic overlay.
        guard let playback else { return .wait }
        if playing && !playback { playbackEnded = now }
        playing = playback
        guard delay > 0 else { return .wait }
        if playing {
            armed = true
            return overlay == .automatic ? .hide : .wait
        }
        guard overlay == .hidden else { return .wait }
        let threshold = TimeInterval(delay)
        if idle < threshold {
            armed = true
            return .wait
        }
        if let playbackEnded, now - playbackEnded < threshold { return .wait }
        guard armed else { return .wait }
        armed = false
        return .show
    }
}
