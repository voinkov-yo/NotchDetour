import Foundation
import CoreGraphics

// Quartz points. Same controller for the real and simulated displays.
struct Pointer {
    var deadline = -Double.infinity
    private var last: CGPoint?
    private var lift: CGFloat = 0
    private var lastTime = -Double.infinity
    private var lastRequest: CGPoint?
    private var burstStart = -Double.infinity
    private var burst = 0

    mutating func start(_ now: Double, trial: Bool) {
        self = Pointer()
        deadline = trial ? now + 15 : .infinity
    }

    mutating func sample(_ p: CGPoint, at now: Double, cut: CGRect?,
                         cancel: Bool = false, dragging: Bool = false) -> CGPoint? {
        guard !cancel, now < deadline, let cut, p.x.isFinite, p.y.isFinite else {
            self = Pointer()
            return nil
        }
        // Never repeat a warp at a stationary position, even if the OS ignored it.
        if dragging || p.y < cut.minY || p.y > cut.maxY + 45 ||
            p.x < cut.minX - 80 || p.x > cut.maxX + 80 {
            last = nil; lift = 0; lastRequest = nil
            return nil
        }
        if p == last || p == lastRequest { return nil }
        if now - lastTime > 0.25 || abs(p.x - (last?.x ?? p.x)) > 75 {
            lift = 0
        }
        lastTime = now
        let dx = max(0, cut.minX - p.x, p.x - cut.maxX)
        let t = min(1, max(0, (42 - dx) / 34))
        let floorY = cut.minY + (cut.height + 2) * t * t * (3 - 2*t)
        // Downward movement always escapes. Never pull the pointer back up
        // when the user explicitly moves away from the top edge.
        if let last, p.y > last.y + 0.5 { lift = 0 }
        let natural = max(cut.minY, p.y - lift)
        let target = CGPoint(x:p.x, y:max(natural, floorY))
        last = p
        lastRequest = nil
        guard abs(target.y - p.y) >= 0.5 else {return nil}
        if now - burstStart >= 1 {burstStart = now; burst = 0}
        burst += 1
        if burst > 100 {self = Pointer(); return nil}
        lift = target.y - natural
        lastRequest = p
        last = target
        return target
    }
}
