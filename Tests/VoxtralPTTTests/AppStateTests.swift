import XCTest
@testable import VoxtralPTTCore

// MARK: - AppState Enum Tests

final class AppStateTests: XCTestCase {

    func testEquality() {
        XCTAssertEqual(AppState.loading, AppState.loading)
        XCTAssertEqual(AppState.ready, AppState.ready)
        XCTAssertEqual(AppState.recording, AppState.recording)
        XCTAssertEqual(AppState.transcribing, AppState.transcribing)
    }

    func testInequality() {
        XCTAssertNotEqual(AppState.loading, AppState.ready)
        XCTAssertNotEqual(AppState.ready, AppState.recording)
        XCTAssertNotEqual(AppState.recording, AppState.transcribing)
        XCTAssertNotEqual(AppState.transcribing, AppState.loading)
    }
}

// MARK: - Backoff Tests

final class CrashRecoveryTests: XCTestCase {

    func testBackoffSequence() {
        // Attempts 1–5 should produce 1, 2, 4, 8, 16 seconds
        XCTAssertEqual(AppDelegate.backoffDelay(attempt: 1), 1.0)
        XCTAssertEqual(AppDelegate.backoffDelay(attempt: 2), 2.0)
        XCTAssertEqual(AppDelegate.backoffDelay(attempt: 3), 4.0)
        XCTAssertEqual(AppDelegate.backoffDelay(attempt: 4), 8.0)
        XCTAssertEqual(AppDelegate.backoffDelay(attempt: 5), 16.0)
    }

    func testBackoffCappedAt30() {
        XCTAssertEqual(AppDelegate.backoffDelay(attempt: 6),  30.0)
        XCTAssertEqual(AppDelegate.backoffDelay(attempt: 10), 30.0)
        XCTAssertEqual(AppDelegate.backoffDelay(attempt: 20), 30.0)
    }

    func testMaxRestartAttempts() {
        let delegate = AppDelegate()
        XCTAssertEqual(delegate.maxRestartAttempts, 5)
    }

    func testTranscriptionTimeoutConstant() {
        let delegate = AppDelegate()
        XCTAssertEqual(delegate.transcriptionTimeout, 30.0)
    }
}
