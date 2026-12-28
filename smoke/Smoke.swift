// What an App Store reviewer does, on the real app and the real server, signed in to the made-up review shop.
import XCTest

final class Smoke: XCTestCase {
    let app = XCUIApplication()
    var web: XCUIElement { app.webViews.firstMatch }

    func shot(_ name: String) {
        let a = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        a.name = name
        a.lifetime = .keepAlways
        add(a)
    }

    /// The system's own questions (notifications): allowed, as a person would.
    func allow() {
        let board = XCUIApplication(bundleIdentifier: "com.apple.springboard")
        for word in ["Allow", "OK"] {
            let b = board.buttons[word]
            if b.waitForExistence(timeout: 2) { b.tap() }
        }
    }

    func named(_ words: String) -> XCUIElement {
        web.descendants(matching: .any).matching(NSPredicate(format: "label CONTAINS[c] %@", words)).firstMatch
    }

    func button(_ words: String) -> XCUIElement {
        web.buttons.matching(NSPredicate(format: "label CONTAINS[c] %@", words)).firstMatch
    }

    @discardableResult
    func press(_ what: XCUIElement, _ name: String, wait: TimeInterval = 20) -> Bool {
        guard what.waitForExistence(timeout: wait) else {
            print("SMOKE missing: \(name)")
            shot("missing-\(name)")
            XCTFail("missing: \(name)")
            return false
        }
        if what.isHittable { what.tap() } else { what.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)).tap() }
        return true
    }

    /// A tap that lands while the page still settles doesn't always bring the cursor: tapped again, as a person would.
    func focus(_ box: XCUIElement, _ name: String) {
        for n in 1...4 {
            box.tap()
            if (box.value(forKey: "hasKeyboardFocus") as? Bool) ?? false || app.keyboards.firstMatch.waitForExistence(timeout: 3) {
                sleep(1)
                if n > 1 { print("SMOKE \(name) took \(n) taps") }
                return
            }
        }
        print("SMOKE no cursor in \(name)"); shot("no-cursor-\(name)")
    }

    func testAReviewersWalk() throws {
        continueAfterFailure = true
        let env = ProcessInfo.processInfo.environment
        app.launch()
        XCTAssertTrue(web.waitForExistence(timeout: 60), "no web view")
        let login = web.textFields.firstMatch
        XCTAssertTrue(login.waitForExistence(timeout: 90), "no sign-in")
        sleep(2)
        shot("0-sign-in")
        let words = web.staticTexts.allElementsBoundByIndex.prefix(40).map(\.label).joined(separator: " | ")
        print("SMOKE sign-in says: \(words)")
        for bad in ["Google account", "Continue with Google", "Create account", "Start free", "₹"] where words.contains(bad) {
            XCTFail("the iPhone sign-in shows: \(bad)")
        }
        focus(login, "the email box")
        login.typeText(env["REVIEW_EMAIL"] ?? "")
        let password = web.secureTextFields.firstMatch
        focus(password, "the password box")
        password.typeText((env["REVIEW_PASSWORD"] ?? "") + "\n")
        let left = (login.exists ? login.value as? String : nil) ?? "-"
        print("SMOKE typed: email \(left == env["REVIEW_EMAIL"] ? "whole" : left == "-" ? "gone (signed in)" : "\(left.count) letters"), password \((password.exists ? password.value as? String : nil)?.count ?? -1) of \((env["REVIEW_PASSWORD"] ?? "").count)")
        let inbox = named("Practice customer")
        if !inbox.waitForExistence(timeout: 25) { press(button("Sign in"), "sign-in button", wait: 3) }
        XCTAssertTrue(inbox.waitForExistence(timeout: 90), "no inbox after signing in")
        allow()
        sleep(5)
        shot("1-inbox")

        if press(named("Priya Sharma"), "Priya's chat") { sleep(4); shot("4-order-chat") }
        if app.frame.width < 700 { press(button("Back to chats"), "back") }
        sleep(2)
        if press(named("Practice customer"), "the practice chat") {
            sleep(3)
            let write = web.textViews.firstMatch.exists ? web.textViews.firstMatch : web.textFields.matching(NSPredicate(format: "label CONTAINS[c] 'customer' OR placeholderValue CONTAINS[c] 'customer'")).firstMatch
            if press(write, "the customer's box") {
                write.typeText("Do you have blue sarees?")
                sleep(1)
                press(button("Send as the customer"), "send", wait: 5)
                sleep(16)
                shot("2-ai-answers")
                XCTAssertTrue(named("AI assistant").exists || named("₹").exists, "the AI didn't answer in 16 s")
            }
        }
        if app.frame.width < 700 { press(button("Back to chats"), "back") }
        sleep(1)
        if press(button("Products"), "Products") { sleep(6); shot("3-products") }
        if press(button("Studio"), "Studio") { sleep(4); shot("5-studio") }
        if press(button("Settings"), "Settings") {
            sleep(3)
            shot("6-settings")
            let all = web.staticTexts.allElementsBoundByIndex.map(\.label).joined(separator: " | ")
            print("SMOKE settings says: \(all.prefix(1500))")
            for bad in ["Plan & billing", "Upgrade", "Pay "] where all.contains(bad) { XCTFail("settings on iPhone shows: \(bad)") }
        }
        XCTAssertEqual(app.state, .runningForeground, "the app isn't running any more")
    }
}
