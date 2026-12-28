// MIT License
// Copyright (c) 2021-2026 LinearMouse

import CoreGraphics
@testable import GestureKit
import XCTest

final class DockSwipeSessionTests: XCTestCase {
    func testHorizontalProgressAndReleaseVelocity() {
        var packets: [DockSwipePacket] = []
        let session = DockSwipeSession(vertical: false, width: 737, height: 500, spaces: 3) { packets.append($0) }
        session.move(delta: 0, at: 0)
        session.move(delta: -10, at: 0.01)
        session.move(delta: -160, at: 0.02)
        session.finish(at: 0.03, cancelled: false)
        session.finish(at: 0.04, cancelled: false)
        session.move(delta: 100, at: 0.05)

        XCTAssertEqual(packets.map(\.phase), [.began, .changed, .ended])
        XCTAssertTrue(packets.allSatisfy { $0.axis == .horizontal })
        XCTAssertEqual(packets[0].progress, -0.01875, accuracy: 1e-10)
        XCTAssertEqual(packets[1].progress, -0.61875, accuracy: 1e-10)
        XCTAssertEqual(packets[2].progress, -0.61875, accuracy: 1e-10)
        XCTAssertEqual(packets[2].velocity, 60, accuracy: 1e-10)
    }

    func testVerticalDirectionsAndScreenHeight() {
        for (delta, expected) in [(-125.0, 0.25), (125.0, -0.25)] {
            var packets: [DockSwipePacket] = []
            let session = DockSwipeSession(vertical: true, width: 737, height: 500, spaces: 3) { packets.append($0) }
            session.move(delta: delta, at: 1)
            session.finish(at: 1.01, cancelled: false)

            XCTAssertEqual(packets.map(\.phase), [.began, .ended])
            XCTAssertTrue(packets.allSatisfy { $0.axis == .vertical })
            XCTAssertEqual(packets[0].progress, expected, accuracy: 1e-10)
            XCTAssertEqual(packets[1].velocity, -expected * 100, accuracy: 1e-10)
        }
    }

    func testReverseAndExplicitCancellation() {
        for vertical in [false, true] {
            for explicit in [false, true] {
                var packets: [DockSwipePacket] = []
                let session = DockSwipeSession(vertical: vertical, width: 737, height: 500, spaces: 3) { packets.append($0) }
                session.move(delta: -250, at: 1)
                if !explicit { session.move(delta: 100, at: 1.01) }
                session.finish(at: 1.02, cancelled: explicit)

                XCTAssertEqual(packets.last?.phase, .cancelled)
                XCTAssertEqual(packets.last?.velocity, 0)
            }
        }
    }

    func testClampIdleReleaseAndNearOriginCancellation() {
        var packets: [DockSwipePacket] = []
        let session = DockSwipeSession(vertical: false, width: 737, height: 500, spaces: 1) { packets.append($0) }
        session.move(delta: 1000, at: 1)
        session.move(delta: 1000, at: 1.01)
        session.finish(at: 1.1, cancelled: false)
        XCTAssertEqual(packets.map(\.phase), [.began, .ended])
        XCTAssertEqual(packets[0].progress, 1)
        XCTAssertEqual(packets[1].velocity, 0)

        packets.removeAll()
        let small = DockSwipeSession(vertical: true, width: 737, height: 500, spaces: 0) { packets.append($0) }
        small.move(delta: 0.5, at: 2)
        small.finish(at: 2.01, cancelled: false)
        XCTAssertEqual(packets.last?.phase, .cancelled)
        XCTAssertEqual(packets.last?.velocity, 0)

        packets.removeAll()
        let unused = DockSwipeSession(vertical: true, width: 737, height: 500, spaces: 0) { packets.append($0) }
        unused.finish(at: 3, cancelled: true)
        unused.move(delta: -20, at: 3.01)
        XCTAssertTrue(packets.isEmpty)
    }

    func testRealHIDReadbackOnMacOS27() throws {
        guard #available(macOS 27, *) else { throw XCTSkip("Dock HID encoding requires macOS 27") }
        XCTAssertTrue(DockSwipeSession.isSupported)
        for axis in DockSwipePacket.Axis.allCases {
            for phase in DockSwipePacket.Phase.allCases {
                for progress in [-0.75, 0.5] {
                    let velocity = phase == .ended || phase == .cancelled ? -1.25 : 0
                    let packet = DockSwipePacket(axis: axis, phase: phase, progress: progress, velocity: velocity)
                    let event = try XCTUnwrap(packet.encode())
                    let decoded = try XCTUnwrap(DockSwipePacket(event: event))
                    XCTAssertEqual(event.type.rawValue, 30)
                    XCTAssertEqual(decoded.axis, axis)
                    XCTAssertEqual(decoded.phase, phase)
                    XCTAssertEqual(decoded.progress, progress, accuracy: 0.00002)
                    XCTAssertEqual(decoded.velocity, velocity, accuracy: 0.00002)
                }
            }
        }
    }

    func testPublicSessionCanBeCreatedOnEventQueueWithoutPosting() {
        let completed = expectation(description: "Session created on event queue")
        DispatchQueue.global().async {
            XCTAssertEqual(DockSwipeSession(vertical: true, location: .zero, post: { _ in XCTFail() }) != nil,
                           DockSwipeSession.isSupported)
            completed.fulfill()
        }
        wait(for: [completed], timeout: 2)
    }
}
