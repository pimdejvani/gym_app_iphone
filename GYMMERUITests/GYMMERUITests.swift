import XCTest

final class GYMMERUITests: XCTestCase {
    override func setUpWithError() throws {
        continueAfterFailure = false
    }

    @MainActor
    func testAppLaunchesToWorkoutScreen() throws {
        let app = XCUIApplication()
        app.launch()

        XCTAssertTrue(app.otherElements["workout.screen"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.buttons["workout.start-empty"].exists)
        XCTAssertTrue(app.buttons["workout.new-routine"].exists)
        XCTAssertTrue(app.buttons["workout.manage-exercise-library"].exists)
    }

    @MainActor
    func testWorkoutScreenCanOpenWorkoutFlows() throws {
        let app = XCUIApplication()
        app.launch()

        app.buttons["workout.new-routine"].tap()
        XCTAssertTrue(app.otherElements["routine-builder.screen"].waitForExistence(timeout: 5))
        app.buttons["Close"].tap()

        app.buttons["workout.start-empty"].tap()
        XCTAssertTrue(app.otherElements["active-workout.screen"].waitForExistence(timeout: 5))
    }
}
