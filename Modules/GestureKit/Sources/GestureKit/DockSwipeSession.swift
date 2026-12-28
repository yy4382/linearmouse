// MIT License
// Copyright (c) 2021-2026 LinearMouse

import CoreGraphics
import Foundation
import GestureKitHID

struct DockSwipePacket {
    enum Axis: UInt32, CaseIterable {
        case horizontal = 1, vertical = 2
    }

    enum Phase: UInt32, CaseIterable {
        case began = 1, changed = 2, ended = 4, cancelled = 8
    }

    let axis: Axis
    let phase: Phase
    let progress: Double
    let velocity: Double

    func encode() -> CGEvent? {
        guard let event = GKDCreateDockSwipe(axis.rawValue, phase.rawValue, progress, velocity),
              let decoded = Self(event: event), decoded.axis == axis, decoded.phase == phase,
              abs(decoded.progress - progress) < 0.00002,
              abs(decoded.velocity - velocity) < 0.00002 else { return nil }
        return event
    }

    init(axis: Axis, phase: Phase, progress: Double, velocity: Double) {
        self.axis = axis
        self.phase = phase
        self.progress = progress
        self.velocity = velocity
    }

    init?(event: CGEvent) {
        var axis: UInt32 = 0, phase: UInt32 = 0
        var progress = 0.0, velocity = 0.0
        guard GKDInspectDockSwipe(event, &axis, &phase, &progress, &velocity),
              let axis = Axis(rawValue: axis), let phase = Phase(rawValue: phase) else { return nil }
        self.init(axis: axis, phase: phase, progress: progress, velocity: velocity)
    }
}

/// A Dock swipe owned and used by one event-producing thread.
public final class DockSwipeSession {
    public static let isSupported: Bool = {
        guard #available(macOS 27, *) else { return false }
        return DockSwipePacket.Axis.allCases.allSatisfy { axis in
            DockSwipePacket.Phase.allCases.allSatisfy { phase in
                let velocity = phase == .ended || phase == .cancelled ? -0.25 : 0
                return DockSwipePacket(axis: axis, phase: phase, progress: 0.125, velocity: velocity)
                    .encode() != nil
            }
        }
    }()

    private struct Sample {
        let distance: Double
        let last: Double
        let time: TimeInterval
    }

    private enum State {
        case ready
        case dragging(Sample)
        case finished
    }

    private let axis: DockSwipePacket.Axis
    private let length: Double
    private let span: Double
    private let send: (DockSwipePacket) -> Void
    private var state = State.ready

    /// Returns nil when this system cannot encode and read back Dock swipe events.
    public convenience init?(vertical: Bool, location: CGPoint, post: @escaping (CGEvent) -> Void) {
        guard Self.isSupported else { return nil }
        var display = CGMainDisplayID()
        var count: UInt32 = 0
        var locatedDisplay: CGDirectDisplayID = 0
        if CGGetDisplaysWithPoint(location, 1, &locatedDisplay, &count) == .success, count > 0 {
            display = locatedDisplay
        }
        let bounds = CGDisplayBounds(display)
        self.init(vertical: vertical, width: bounds.width > 0 ? bounds.width : 1440,
                  height: bounds.height > 0 ? bounds.height : 900, spaces: Int(GKDManagedSpaceCount())) {
            if let event = $0.encode() { post(event) }
        }
    }

    init(vertical: Bool, width: Double, height: Double, spaces: Int, send: @escaping (DockSwipePacket) -> Void) {
        axis = vertical ? .vertical : .horizontal
        length = vertical ? height : width + 63
        span = !vertical && spaces > 1 ? Double(spaces) / Double(spaces - 1) : 1
        self.send = send
    }

    /// Supplies raw displacement on the selected axis. Negative vertical displacement moves upward.
    public func move(delta: Double, at time: TimeInterval) {
        guard delta.isFinite, time.isFinite else { return }
        let previous: Double
        let phase: DockSwipePacket.Phase
        switch state {
        case .ready:
            previous = 0
            phase = .began
        case let .dragging(sample):
            previous = sample.distance
            phase = .changed
        case .finished:
            return
        }
        let gain = phase == .began ? 1.0 : 2.0
        let step = (axis == .vertical ? -delta : delta) * gain
        let distance = min(length, max(-length, previous + step))
        guard previous != distance else { return }
        state = .dragging(Sample(distance: distance, last: distance - previous, time: time))
        send(DockSwipePacket(axis: axis, phase: phase, progress: distance * span / length, velocity: 0))
    }

    /// Finishes once. Reversing the last movement cancels the swipe, as does an explicit cancellation.
    public func finish(at time: TimeInterval, cancelled: Bool) {
        guard case let .dragging(sample) = state else {
            state = .finished
            return
        }
        state = .finished
        let cancel = cancelled || abs(sample.distance) < 2 || sample.distance * sample.last < 0
        let velocity = cancel || time - sample.time > 0.09 ? 0 : -sample.last * 100 * span / length
        send(DockSwipePacket(axis: axis, phase: cancel ? .cancelled : .ended,
                             progress: sample.distance * span / length, velocity: velocity))
    }
}
