// MIT License
// Copyright (c) 2021-2026 LinearMouse

import KeyKit
@testable import LinearMouse
import SwiftUI
import XCTest

final class ButtonMappingActionBindingTests: XCTestCase {
    func testNativeSwipeFillsUnassignedDirectionsAndPreservesExistingActions() throws {
        typealias Mapping = Scheme.Buttons.Mapping
        let native = Mapping.Action.arg0(.nativeSwipe)
        let trigger = Scheme.Trigger(input: .button(.mouse(3)))
        var mapping = Mapping(
            trigger: trigger,
            outcomes: .init(shortPress: .arg0(.auto), swipe: .init(left: .arg0(.missionControlSpaceLeft)))
        )
        XCTAssertEqual(mapping.fillingNativeSwipeDirections(), mapping)
        mapping.mergeOutcomes(from: .init(trigger: trigger, outcomes: .init(swipe: .init(up: native))))
        XCTAssertEqual(mapping.fillingNativeSwipeDirections(comparedTo: mapping), mapping)
        let saved = mapping.fillingNativeSwipeDirections()
        XCTAssertEqual(saved.outcomes?.shortPress, .arg0(.auto))
        XCTAssertEqual(saved.outcomes?.swipe, .init(
            up: native, down: native, left: .arg0(.missionControlSpaceLeft), right: native
        ))
        let config = Configuration(schemes: [
            Scheme(if: [.init(app: "example.target")], buttons: .init(mappings: [saved]))
        ])
        let restored = try JSONDecoder().decode(Configuration.self, from: config.dump())
        XCTAssertEqual(restored.matchScheme(withDevice: nil, withApp: "example.target").buttons.mappings, [saved])
        XCTAssertNil(restored.matchScheme(withDevice: nil, withApp: "example.other").buttons.mappings)
    }

    func testKindBindingReadsExistingActionKind() {
        let binding = makeActionBinding(.arg1(.mouseWheelScrollLeft(.pixel(12))))

        XCTAssertEqual(binding.kind.wrappedValue, .mouseWheelScrollLeft)
    }

    func testKindBindingWritesDefaultPayloadForScrollableAction() {
        var action: Scheme.Buttons.Mapping.Action = .arg0(.auto)
        let binding = makeActionBinding(action) { action = $0 }

        binding.kind.wrappedValue = .mouseWheelScrollUp

        XCTAssertEqual(action, .arg1(.mouseWheelScrollUp(.line(3))))
    }

    func testRunCommandBindingUpdatesCommand() {
        var action: Scheme.Buttons.Mapping.Action = .arg1(.run("open"))
        let binding = makeActionBinding(action) { action = $0 }

        binding.runCommand.wrappedValue = "say hi"

        XCTAssertEqual(action, .arg1(.run("say hi")))
    }

    func testScrollDistanceBindingUpdatesCurrentScrollAction() {
        var action: Scheme.Buttons.Mapping.Action = .arg1(.mouseWheelScrollDown(.line(3)))
        let binding = makeActionBinding(action) { action = $0 }

        binding.scrollDistance.wrappedValue = .pixel(24)

        XCTAssertEqual(action, .arg1(.mouseWheelScrollDown(.pixel(24))))
    }

    func testKeyPressKeysBindingUpdatesKeys() {
        var action: Scheme.Buttons.Mapping.Action = .arg1(.keyPress([]))
        let binding = makeActionBinding(action) { action = $0 }

        binding.keyPressKeys.wrappedValue = [.command, .a]

        XCTAssertEqual(action, .arg1(.keyPress([.command, .a])))
    }

    private func makeActionBinding(
        _ action: Scheme.Buttons.Mapping.Action,
        setter: @escaping (Scheme.Buttons.Mapping.Action) -> Void = { _ in }
    ) -> Binding<Scheme.Buttons.Mapping.Action> {
        Binding(
            get: { action },
            set: setter
        )
    }
}
