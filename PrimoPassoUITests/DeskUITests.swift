import XCTest

@MainActor
final class DeskUITests: XCTestCase {
    private let app = XCUIApplication()

    override func setUp() {
        continueAfterFailure = false
    }

    private func start(_ args: [String] = []) {
        app.launchArguments = ["-temporaryJourney"] + args
        app.launch()
    }

    private func tap(_ name: String, file: StaticString = #filePath, line: UInt = #line) {
        let button = app.buttons[name].firstMatch
        XCTAssertTrue(button.exists || button.waitForExistence(timeout: 5), "Missing \(name)", file: file, line: line)
        button.tap()
    }

    private func capture(_ name: String) {
        let attachment = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }

    func testLargeTextAndLandscape() {
        start(["-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityXXXL"])
        tap("Check together")
        XCTAssertTrue(app.buttons["student.Postal receipt"].waitForExistence(timeout: 5))
        capture("Bigger")
        tap("One-sided board")
        tap("student.Postal receipt")
        tap("Review privately")
        XCTAssertTrue(app.buttons["Save question in Help"].waitForExistence(timeout: 3))
        app.terminate()
        start()
        XCUIDevice.shared.orientation = .landscapeLeft
        defer { XCUIDevice.shared.orientation = .portrait }
        XCTAssertTrue(app.buttons["Check together"].waitForExistence(timeout: 5))
        capture("CoverWide")
        tap("Check together")
        XCTAssertTrue(app.buttons["staff.Permit card"].waitForExistence(timeout: 5))
        capture("Landscape")
        tap("student.Permit card")
        tap("staff.Permit card")
        XCTAssertTrue(app.buttons["student.Original"].waitForExistence(timeout: 5))
    }

    func testAcrossTheDesk() {
        start()
        tap("Check together")
        XCTAssertTrue(app.buttons["staff.Postal receipt"].waitForExistence(timeout: 5))
        capture("Across the desk")
        tap("staff.Postal receipt")
        XCTAssertFalse(app.buttons["Review privately"].exists)
        tap("student.Permit card")
        tap("Review privately")
        XCTAssertTrue(app.staticTexts["Different papers"].waitForExistence(timeout: 3))
        XCTAssertFalse(app.buttons["Save what to bring"].exists)
        tap("Save question in Help")
        XCTAssertTrue(app.buttons["Saved in Help"].waitForExistence(timeout: 3))
        tap("Back to the board")
        tap("student.Postal receipt")
        tap("staff.Both")
        tap("student.Copy")
        XCTAssertTrue(app.buttons["Review privately"].waitForExistence(timeout: 3))
        capture("Original or copy")
        tap("Review privately")
        XCTAssertFalse(app.buttons["Save what to bring"].exists)
        tap("Back to the board")
        tap("student.Both")
        tap("Review privately")
        tap("Save what to bring")
        XCTAssertTrue(app.buttons["Saved in Today"].waitForExistence(timeout: 3))
        capture("Private review")
        tap("Close board")
        tap("My journey")
        XCTAssertTrue(app.staticTexts["Today"].waitForExistence(timeout: 4))
        capture("Notes")
        tap("Visit notes")
        XCTAssertTrue(app.staticTexts.matching(NSPredicate(format: "label CONTAINS %@", "Postal receipt · original and copy")).firstMatch.waitForExistence(timeout: 4))
    }

    func testOneSidedBoard() {
        start()
        tap("Check together")
        tap("One-sided board")
        tap("student.Other")
        tap("Review privately")
        XCTAssertFalse(app.buttons["Save what to bring"].exists)
        tap("Save question in Help")
        XCTAssertTrue(app.buttons["Saved in Help"].waitForExistence(timeout: 3))
        tap("Add a follow-up")
        tap("When?")
        tap("Save question in Help")
        XCTAssertTrue(app.buttons["Saved in Help"].waitForExistence(timeout: 3))
        tap("Start a new check")
        XCTAssertTrue(app.buttons["student.Passport"].waitForExistence(timeout: 3))
        XCTAssertFalse(app.buttons["Review privately"].exists)
        tap("Close board")
        tap("My journey")
        tap("Help")
        let followUp = "Could you write down the name of the document? Could you write down the date and time?"
        XCTAssertTrue(app.staticTexts[followUp].waitForExistence(timeout: 4))
    }

    func testClassmateAtLargestTextSize() {
        start(["-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityXXXL"])
        XCTAssertTrue(app.buttons["Try Sam’s story, 3 minutes"].waitForExistence(timeout: 5))
        capture("Large Cover")
        tap("Try Sam’s story, 3 minutes")
        tap("Ask Giulia")
        tap("Give me a line to try")
        let example = app.staticTexts.matching(NSPredicate(format: "label CONTAINS %@", "which document you mean")).firstMatch
        XCTAssertTrue(example.waitForExistence(timeout: 4))
        capture("Large Buddy")
        tap("Back to Sam")
        XCTAssertTrue(app.buttons["Permit kit"].waitForExistence(timeout: 3))
    }

    func testClassmateRespondsToTheStory() {
        start()
        tap("Try Sam’s story, 3 minutes")
        tap("Permit card")
        tap("Ask Giulia")
        tap("Give me a line to try")
        let waiting = app.staticTexts.matching(NSPredicate(format: "label CONTAINS %@", "while I wait for my permit")).firstMatch
        XCTAssertTrue(waiting.waitForExistence(timeout: 4))
        capture("Classmate")
        tap("Back to Sam")
        XCTAssertTrue(app.buttons["Permit card"].isSelected)
        tap("Postal receipt")
        tap("Open Sam’s folder")
        tap("Left at home")
        tap("Ask Giulia")
        tap("Give me a line to try")
        let away = app.staticTexts.matching(NSPredicate(format: "label CONTAINS %@", "my receipt is at home")).firstMatch
        XCTAssertTrue(away.waitForExistence(timeout: 4))
        tap("Back to Sam")
        XCTAssertTrue(app.buttons["Left at home"].isSelected)
        tap("Close the story")
        tap("My journey")
        XCTAssertTrue(app.staticTexts["Today"].waitForExistence(timeout: 4))
        XCTAssertFalse(app.buttons["Visit notes"].exists)
    }

    func testOfflineChatAndPrivateSave() {
        start(["-guideOnly"])
        tap("Ask Giulia")
        XCTAssertTrue(app.buttons["I lost my postal receipt"].waitForExistence(timeout: 4))
        capture("Chat welcome")
        tap("I lost my postal receipt")
        XCTAssertTrue(app.staticTexts["Missing postal receipt"].waitForExistence(timeout: 3))
        capture("Chat reply")
        tap("It’s at home")
        let line = "My receipt is at home. Can you tell me what to do next?"
        XCTAssertTrue(app.staticTexts[line].waitForExistence(timeout: 4))
        capture("Chat followup")
        let saves = app.buttons.matching(NSPredicate(format: "label == %@", "Save line in Help"))
        XCTAssertEqual(saves.count, 2)
        saves.element(boundBy: 1).tap()
        XCTAssertTrue(app.buttons["Saved in Help"].waitForExistence(timeout: 3))
        tap("Clear chat")
        XCTAssertFalse(app.staticTexts[line].exists)
        tap("Close chat")
        tap("My journey")
        tap("Help")
        XCTAssertTrue(app.staticTexts[line].waitForExistence(timeout: 4))
        tap("Ask Giulia")
        XCTAssertTrue(app.buttons["I lost my postal receipt"].waitForExistence(timeout: 4))
        XCTAssertFalse(app.staticTexts["Missing postal receipt"].exists)
    }

    func testLargestChatSizeAndSources() {
        start(["-guideOnly", "-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityXXXL"])
        tap("Ask Giulia")
        tap("How do I ask for a tax code?")
        XCTAssertTrue(app.staticTexts["Tax code"].waitForExistence(timeout: 4))
        capture("Chat large")
        tap("Guide sources")
        let detail = app.staticTexts.matching(NSPredicate(format: "label CONTAINS %@", "Background for this topic")).firstMatch
        XCTAssertTrue(detail.waitForExistence(timeout: 4))
        tap("Close chat")
    }

    func testTypeAtHome() {
        start(["-guideOnly"])
        tap("Ask Giulia")
        let input = app.textFields["GiuliaComposer"].firstMatch
        XCTAssertTrue(input.waitForExistence(timeout: 4))
        input.tap()
        input.typeText("Could we talk about my passport?")
        tap("Send question")
        XCTAssertTrue(app.staticTexts["Passport"].waitForExistence(timeout: 4))
    }

    func testTypedPracticeChatCannotSave() {
        start(["-guideOnly"])
        tap("Try Sam’s story, 3 minutes")
        tap("Ask Giulia")
        tap("Ask your own question")
        let input = app.textFields["GiuliaComposer"].firstMatch
        XCTAssertTrue(input.waitForExistence(timeout: 4))
        input.tap()
        input.typeText("I left my receipt at home")
        capture("Typed message")
        tap("Send question")
        XCTAssertTrue(app.staticTexts["Receipt at home"].waitForExistence(timeout: 4))
        XCTAssertFalse(app.buttons["Save line in Help"].exists)
        tap("Close chat")
        tap("Back to Sam")
        tap("Close the story")
        tap("My journey")
        XCTAssertTrue(app.staticTexts["Today"].waitForExistence(timeout: 4))
        XCTAssertFalse(app.buttons["Visit notes"].exists)
    }

    func testStoryAlone() {
        start()
        tap("Try Sam’s story, 3 minutes")
        tap("Postal receipt")
        tap("Open Sam’s folder")
        tap("Left at home")
        XCTAssertTrue(app.buttons["Try the conversation"].waitForExistence(timeout: 4))
        capture("Receipt")
        tap("Try the conversation")
        tap("I have submitted an application.")
        tap("Next line")
        tap("No, I did not bring it today.")
        tap("Next line")
        tap("Compare with a buddy")
        tap("student.Both")
        capture("Practice")
        tap("Sam’s next move")
        tap("Save for Sam")
        tap("Start my journey")
        XCTAssertTrue(app.staticTexts["Today"].waitForExistence(timeout: 4))
        XCTAssertFalse(app.buttons["Visit notes"].exists)
    }
}
