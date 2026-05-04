import XCTest
@testable import FaceyourselfCore

final class OverlayTextTests: XCTestCase {
    func testOverlayTimeFormatterUsesFixedAirportStyleUnits() {
        let formatter = OverlayTimeFormatter()

        XCTAssertEqual(formatter.string(fromElapsedSeconds: 0), "00 HOURS 00 MINS 00 SECS")
        XCTAssertEqual(formatter.string(fromElapsedSeconds: 243), "00 HOURS 04 MINS 03 SECS")
        XCTAssertEqual(formatter.string(fromElapsedSeconds: 3_661), "01 HOURS 01 MINS 01 SECS")
        XCTAssertEqual(formatter.string(fromElapsedSeconds: -20), "00 HOURS 00 MINS 00 SECS")
    }

    func testNudgeDeckAvoidsImmediateRepeatsAcrossRefills() {
        var deck = NudgeDeck(messages: ["ONE", "TWO"], randomIndex: { _ in 0 })

        let first = deck.next()
        let second = deck.next()
        let third = deck.next()

        XCTAssertNotEqual(first, second)
        XCTAssertNotEqual(second, third)
    }

    func testNudgeDeckFallsBackToDefaultMessagesWhenInputIsEmpty() {
        var deck = NudgeDeck(messages: [" ", ""], randomIndex: { _ in 0 })

        XCTAssertFalse(deck.next().isEmpty)
    }

    func testScrambleModelReturnsFinalTargetAtFullProgress() {
        let model = AirportScrambleModel()

        let text = model.displayText(
            previous: "OLD TEXT",
            target: "NEW TEXT",
            progress: 1,
            randomCharacter: { _ in "#" }
        )

        XCTAssertEqual(text, "NEW TEXT")
    }

    func testScrambleModelKeepsSpacesAndPunctuationStable() {
        let model = AirportScrambleModel()

        let text = model.displayText(
            previous: "AA AA!",
            target: "BB BB!",
            progress: 0,
            randomCharacter: { _ in "#" }
        )

        XCTAssertEqual(text, "## ##!")
    }

    func testScrambleModelRevealsTargetProgressively() {
        let model = AirportScrambleModel()

        let text = model.displayText(
            previous: "AAAA",
            target: "BBBB",
            progress: 0.5,
            randomCharacter: { _ in "#" }
        )

        XCTAssertEqual(text, "BB##")
    }
}
