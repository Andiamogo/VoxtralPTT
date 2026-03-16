import XCTest
@testable import VoxtralPTTCore

final class TextCorrectorTests: XCTestCase {

    // MARK: Fillers

    func testRemovesEnglishFillers() {
        XCTAssertEqual(TextCorrector.correct("um hello uh world"), "Hello world")
    }

    func testRemovesFrenchFillers() {
        XCTAssertEqual(TextCorrector.correct("euh je veux euhm un café"), "Je veux un café")
    }

    func testRemovesHm() {
        XCTAssertEqual(TextCorrector.correct("hm okay hmm yeah"), "Okay yeah")
    }

    // MARK: Repetitions

    func testRemovesImmediateRepetition() {
        XCTAssertEqual(TextCorrector.correct("je je vais partir"), "Je vais partir")
    }

    func testRemovesTripleRepetition() {
        XCTAssertEqual(TextCorrector.correct("the the the cat sat"), "The cat sat")
    }

    func testKeepsNonAdjacentRepetitions() {
        let text = "I want what I want"
        XCTAssertEqual(TextCorrector.correct(text), "I want what I want")
    }

    // MARK: Capitalization

    func testCapitalizesFirstLetter() {
        XCTAssertEqual(TextCorrector.correct("hello world"), "Hello world")
    }

    func testCapitalizesAfterPeriod() {
        XCTAssertEqual(TextCorrector.correct("hello. world"), "Hello. World")
    }

    func testCapitalizesAfterExclamation() {
        XCTAssertEqual(TextCorrector.correct("stop! go"), "Stop! Go")
    }

    func testCapitalizesAfterQuestion() {
        XCTAssertEqual(TextCorrector.correct("really? yes"), "Really? Yes")
    }

    // MARK: Edge cases

    func testEmptyString() {
        XCTAssertEqual(TextCorrector.correct(""), "")
    }

    func testAlreadyClean() {
        let text = "Hello, this is already clean."
        XCTAssertEqual(TextCorrector.correct(text), text)
    }

    func testTrimsWhitespace() {
        XCTAssertEqual(TextCorrector.correct("  hello  "), "Hello")
    }
}
