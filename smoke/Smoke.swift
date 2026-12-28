// What an App Store reviewer does, on the real app and the real server, signed in to the made-up review shop.
import UIKit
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

    /// A choice in the attach menu: a menu item to iOS 26, a button to iOS 27.
    func tile(_ words: String) -> XCUIElement {
        web.descendants(matching: .any).matching(NSPredicate(format: "label == %@", words)).firstMatch
    }

    /// A place in the bar (its label may carry a count: "Inbox 2").
    func tab(_ words: String) -> XCUIElement {
        let named = NSPredicate(format: "label == %@ OR label ENDSWITH %@ OR label BEGINSWITH %@", words, " " + words, words + " ")
        for kind in [XCUIElement.ElementType.button, .link, .tab, .any] {
            let one = web.descendants(matching: kind).matching(named).firstMatch
            if one.exists { return one }
        }
        return web.descendants(matching: .any).matching(named).firstMatch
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

    /// Signs in as a fast typist would, or goes on where the app is signed in already.
    func signIn() {
        let env = ProcessInfo.processInfo.environment
        app.launch()
        XCTAssertTrue(web.waitForExistence(timeout: 60), "no web view")
        let inbox = named("Practice customer")
        let login = web.textFields.firstMatch
        for _ in 0..<45 { if login.exists || inbox.exists { break }; sleep(2) }
        if !inbox.exists {
            XCTAssertTrue(login.exists, "no sign-in")
            sleep(2)
            shot("0-sign-in")
            let words = web.staticTexts.allElementsBoundByIndex.prefix(40).map(\.label).joined(separator: " | ")
            print("SMOKE sign-in says: \(words)")
            for bad in ["Google account", "Continue with Google", "Create account", "Start free", "₹"] where words.contains(bad) {
                XCTFail("the iPhone sign-in shows: \(bad)")
            }
            let privacy = web.links.matching(NSPredicate(format: "label == 'Privacy'")).firstMatch
            if privacy.exists { privacy.tap(); outside("0-privacy") } else { XCTFail("no privacy link on the sign-in page") }
            let email = env["REVIEW_EMAIL"] ?? "", secret = env["REVIEW_PASSWORD"] ?? ""
            focus(login, "the email box"); keyboardReady()
            type(email, into: login) { ($0.value as? String ?? "") == email }
            let password = web.secureTextFields.firstMatch
            focus(password, "the password box"); sleep(1)
            type(secret, into: password) { ($0.value as? String ?? "").count == secret.count }
            password.typeText("\n")
            if !inbox.waitForExistence(timeout: 25) { press(button("Sign in"), "sign-in button", wait: 3) }
        }
        XCTAssertTrue(inbox.waitForExistence(timeout: 90), "no inbox after signing in")
        allow()
        sleep(3)
    }

    /// Types and looks: the simulator drops a letter now and then when the keyboard has just come up; typed again then.
    func type(_ words: String, into box: XCUIElement, _ whole: (XCUIElement) -> Bool) {
        for n in 1...3 {
            box.typeText(words); usleep(600_000)
            if whole(box) { if n > 1 { print("SMOKE typed whole on try \(n)") }; return }
            print("SMOKE letters were lost, typed again")
            box.typeText(String(repeating: XCUIKeyboardKey.delete.rawValue, count: words.count + 3)); usleep(400_000)
        }
    }

    /// The app has the whole screen: on iOS 26.0 to 26.3 a strip as high as the clock's and the home bar's lay empty under everything (29 Dec 2026).
    func reachesTheBottom(_ place: String) {
        let screen = app.frame, page = web.frame
        print("SMOKE \(place): iOS \(UIDevice.current.systemVersion), screen \(Int(screen.width))x\(Int(screen.height)), page \(Int(page.minY)) to \(Int(page.maxY))")
        if screen.width < 700 {
            let bar = tab("Settings"); let left = Int(screen.maxY - bar.frame.maxY); print("SMOKE \(place): the bar's last item ends \(left) points above the edge")
            XCTAssertLessThan(left, 60, "an empty strip under the app")
        }
    }

    /// Every photo on the screen loaded: a grey box with "Image could not load" is what a reviewer would see first.
    func photosLoad(_ place: String) {
        for text in ["Image could not load", "Photo unavailable", "Image unavailable", "Loading photo"] where named(text).exists {
            shot("photo-missing-\(place)")
            XCTFail("\(place): \(text)")
        }
        print("SMOKE photos in \(place): \(web.images.count) pictures")
    }

    /// The keyboard's own welcome page ("Type English and Hindi") covers the first letters typed under it.
    func keyboardReady() {
        for where_ in [app, XCUIApplication(bundleIdentifier: "com.apple.springboard")] where where_.buttons["Continue"].waitForExistence(timeout: 2) { where_.buttons["Continue"].tap(); sleep(1) }
    }

    func testAReviewersWalk() throws {
        continueAfterFailure = true
        signIn()
        shot("1-inbox")
        reachesTheBottom("Inbox")

        if press(named("Priya Sharma"), "Priya's chat") { sleep(7); photosLoad("the order chat"); shot("4-order-chat") }
        if app.frame.width < 700 { press(button("Back to chats"), "back") }
        sleep(2)
        if press(named("Practice customer"), "the practice chat") {
            sleep(3)
            let write = web.textViews.firstMatch.exists ? web.textViews.firstMatch : web.textFields.matching(NSPredicate(format: "label CONTAINS[c] 'customer' OR placeholderValue CONTAINS[c] 'customer'")).firstMatch
            if press(write, "the customer's box") {
                keyboardReady()
                write.typeText("Do you have blue sarees?")
                sleep(1)
                let typed = write.value as? String ?? ""
                print("SMOKE chat box holds: \(typed)")
                XCTAssertEqual(typed, "Do you have blue sarees?", "the chat box lost letters")
                press(button("Send as the customer"), "send", wait: 5)
                sleep(16)
                shot("2-ai-answers")
                XCTAssertTrue(named("AI assistant").exists || named("₹").exists, "the AI didn't answer in 16 s")
                photosLoad("the AI's answer")
            }
        }
        if app.frame.width < 700 { press(button("Back to chats"), "back") }
        sleep(1)
        if press(button("Products"), "Products") { sleep(8); photosLoad("Products"); shot("3-products") }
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

    /// What else a curious reviewer tries: typing fast, a photo full screen, a product, the AI's page, the account page, the iPad on its side.
    func testBTheRest() throws {
        continueAfterFailure = true
        signIn()
        if press(named("Practice customer"), "the practice chat") {
            sleep(3)
            press(named("Reply as the shop"), "reply as the shop", wait: 6)
            sleep(1)
            let write = web.textViews.firstMatch.exists ? web.textViews.firstMatch : web.textFields.firstMatch
            if press(write, "the message box") {
                keyboardReady()
                sleep(1); shot("b0-keyboard-up")
                for line in ["The quick brown fox jumps over the lazy dog 0123456789", "Yes, we have it. Rs 1,499. Delivery to Jaipur takes 3 days!", "aaaa bbbb cccc dddd eeee ffff gggg hhhh"] {
                    write.typeText(line)
                    // Late is not lost: a busy simulator shows the last letters some seconds after they were typed.
                    var got = "", waited = 0.0
                    repeat { usleep(700_000); waited += 0.7; got = write.value as? String ?? "" } while got != line && waited < 12
                    print("SMOKE fast typing: \(got == line ? "whole after \(waited) s" : "\(got.count) of \(line.count): \(got)")")
                    XCTAssertEqual(got, line, "the message box lost letters")
                    write.typeText(String(repeating: XCUIKeyboardKey.delete.rawValue, count: line.count + 4))
                    usleep(500_000)
                }
            }
            shot("b1-reply-box")
            // The box being typed in sits right above the keyboard, and the chat's name is still at the top.
            let keys = app.keyboards.firstMatch
            if keys.exists { let gap = keys.frame.minY - write.frame.maxY; print("SMOKE box to keyboard: \(Int(gap)) points, box at \(Int(write.frame.minY))"); XCTAssertTrue(gap > -4 && gap < 190, "the message box isn't above the keyboard") }
        }
        if app.frame.width < 700 { press(button("Back to chats"), "back") }
        if press(named("Priya Sharma"), "Priya's chat") {
            sleep(6)
            let box = web.textViews.firstMatch.exists ? web.textViews.firstMatch : web.textFields.firstMatch
            if box.exists, !app.keyboards.firstMatch.exists { let left = Int(app.frame.maxY - box.frame.maxY); print("SMOKE chat: the message box ends \(left) points above the edge"); XCTAssertLessThan(left, 75, "an empty strip under the chat") }
            if press(button("Open photo"), "the photo", wait: 8) { sleep(4); shot("b2-photo-open"); press(button("Close"), "close the photo", wait: 5) }
            sleep(1)
        }
        if app.frame.width < 700 { press(button("Back to chats"), "back") }
        if press(button("Products"), "Products") {
            sleep(3)
            if press(button("Stock"), "Stock") { sleep(4); photosLoad("Stock"); shot("b3-stock") }
            if press(button("Teal silk kurti"), "a product") {
                sleep(5); photosLoad("a product"); shot("b4-product")
                XCTAssertTrue(named("Add to catalog").exists, "the product's page didn't open")
            }
        }
        let back = button("Back"); if back.waitForExistence(timeout: 3) { back.tap(); sleep(1) }
        if press(tab("Studio"), "Studio") { sleep(3); if press(button("AI agents"), "AI agents") { sleep(3); shot("b5-ai-agents") } }
        if press(tab("Settings"), "Settings") {
            sleep(3)
            web.swipeUp(); sleep(1)
            let account = web.buttons.matching(NSPredicate(format: "label CONTAINS 'appreview@'")).firstMatch
            if press(account, "Account") { sleep(3); shot("b6-account"); XCTAssertTrue(named("Delete my account").waitForExistence(timeout: 8), "no way to delete the account"); shot("b6-delete") }
        }
        if app.frame.width >= 700 {
            XCUIDevice.shared.orientation = .landscapeLeft
            sleep(3)
            press(tab("Inbox"), "Inbox")
            sleep(3)
            shot("b7-sideways")
            XCUIDevice.shared.orientation = .portrait
        }
        XCTAssertEqual(app.state, .runningForeground, "the app isn't running any more")
    }

    /// A photo from the phone's own library goes into a chat (on 28 Dec 2026 the picker opened on no phone at all).
    func testCAPhotoGoesOut() throws {
        continueAfterFailure = true
        signIn()
        guard press(named("Practice customer"), "the practice chat") else { return }
        sleep(3)
        press(named("Write as the customer"), "write as the customer", wait: 6)
        sleep(1)
        if press(button("Send a photo as the customer"), "the photo button") { pick("c0"); sleep(8); shot("c2-sent"); fine("the customer's photo") }
        // The same from the shop's side: through the attach menu, the tray and the send queue.
        press(named("Reply as the shop"), "reply as the shop", wait: 6)
        sleep(1)
        if press(button("Attach"), "Attach", wait: 6), press(tile("Gallery"), "Gallery", wait: 6) {
            pick("c3"); sleep(4)
            shot("c4-tray")
            press(web.buttons.matching(NSPredicate(format: "label == 'Send' OR label BEGINSWITH 'Send '")).firstMatch, "send the photo", wait: 8)
            sleep(10)
            shot("c5-sent-by-the-shop")
            fine("the shop's photo")
        }
        XCTAssertEqual(app.state, .runningForeground, "the app isn't running any more")
    }

    /// What the web view alone doesn't give an iPhone app: the microphone, where the phone is, Copy, keeping a photo and a
    /// document, a page outside. (28 Dec 2026: links out of the app did nothing, and "Save" said saved and kept nothing.)
    func testDThePhonesOwnThings() throws {
        continueAfterFailure = true
        signIn()
        guard press(named("Practice customer"), "the practice chat") else { return }
        sleep(3)
        // Copy: a message, then paste it into the message box.
        press(named("Reply as the shop"), "reply as the shop", wait: 6)
        sleep(1)
        let bubble = web.staticTexts.matching(NSPredicate(format: "label == 'What time do you close today?'")).firstMatch
        if bubble.waitForExistence(timeout: 5) {
            bubble.press(forDuration: 1.2)
            sleep(1); shot("d0-message-menu")
            let copy = web.descendants(matching: .any).matching(NSPredicate(format: "label == 'Copy'")).firstMatch
            if press(copy, "Copy", wait: 6) {
                sleep(1)
                let write = web.textViews.firstMatch.exists ? web.textViews.firstMatch : web.textFields.firstMatch
                focus(write, "the message box"); keyboardReady()
                write.press(forDuration: 1.2)
                let paste = app.menuItems["Paste"].exists ? app.menuItems["Paste"] : app.buttons["Paste"]
                if paste.waitForExistence(timeout: 5) { paste.tap(); sleep(1) }
                let got = write.value as? String ?? ""
                print("SMOKE pasted: \(got)"); shot("d0-pasted")
                XCTAssertTrue(got.contains("What time do you close today?"), "Copy didn't put the message on the clipboard")
                write.typeText(String(repeating: XCUIKeyboardKey.delete.rawValue, count: got.count + 2))
            }
        } else { print("SMOKE no message to copy") }
        if press(button("Record a voice note"), "the microphone", wait: 6) {
            sleep(1); shot("d1-microphone"); allow(); sleep(4)
            let send = button("Send voice note")
            if send.exists { send.tap(); sleep(8); shot("d1-voice-note") } else { shot("d1-voice-note"); XCTFail("no voice note was recorded") }
            XCTAssertFalse(named("too short").exists, "nine seconds were too short")
            print("SMOKE voice note: \(named("No sound came").exists ? "no sound in this simulator" : "sent")")
        }
        if press(button("Attach"), "Attach", wait: 6), press(tile("Location"), "Location", wait: 6) {
            sleep(1)
            if press(button("current location"), "my current location", wait: 6) {
                let board = XCUIApplication(bundleIdentifier: "com.apple.springboard")
                for word in ["Allow While Using App", "Allow Once"] where board.buttons[word].waitForExistence(timeout: 4) { shot("d2-location-asked"); board.buttons[word].tap(); break }
                let send = button("Send location")
                if !send.waitForExistence(timeout: 20) { XCTFail("the phone's place wasn't found") }
                for asker in [app, board] where asker.staticTexts.matching(NSPredicate(format: "label CONTAINS 'index.html'")).firstMatch.exists { XCTFail("the page asked for the location by itself") }
                shot("d2-location")
            }
            // "Close" is the dimmed page behind the sheet: tapped above the sheet, not in the middle, which the sheet covers.
            let beside = button("Close")
            if beside.exists { beside.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.14)).tap() }
            for _ in 0..<6 where button("Send location").exists || button("current location").exists { sleep(1) }
            XCTAssertFalse(button("Send location").exists || button("current location").exists, "the location sheet doesn't close")
        }
        if app.frame.width < 700, button("Back to chats").exists { button("Back to chats").tap() }
        // Keep and share a photo.
        if press(named("Priya Sharma"), "Priya's chat") {
            sleep(6)
            if press(button("Open photo"), "the photo", wait: 8) {
                sleep(3)
                for (word, name) in [("Save photo to phone", "d3-save-photo"), ("Share photo", "d4-share-photo")] where press(button(word), word, wait: 6) { shareSheet(name) }
                press(button("Close"), "close the photo", wait: 5)
            }
            sleep(1)
        }
        if app.frame.width < 700, button("Back to chats").exists { button("Back to chats").tap() }
        // Help: a person on WhatsApp, outside the app.
        if press(tab("Settings"), "Settings") {
            sleep(2)
            let help = button("Help")
            for _ in 0..<4 where !(help.exists && help.isHittable) { web.swipeUp(); sleep(1) }
            if press(help, "Help", wait: 5), press(named("Chat on WhatsApp"), "Chat on WhatsApp", wait: 6) { outside("d5-whatsapp") }
        }
        XCTAssertEqual(app.state, .runningForeground, "the app isn't running any more")
    }

    /// The system's share sheet is up: a picture of it, then closed.
    func shareSheet(_ name: String) {
        let sheet = app.otherElements["ActivityListView"], save = app.descendants(matching: .any).matching(NSPredicate(format: "label IN {'Save Image', 'Save to Files', 'Copy'}")).firstMatch
        let up = sheet.waitForExistence(timeout: 12) || save.waitForExistence(timeout: 4)
        sleep(2); shot(name)
        XCTAssertTrue(up, "\(name): no share sheet opened")
        guard up else { return }
        // Its X, or the dimmed page above it. Not higher up: beside the camera iOS keeps a tap to itself, the sheet stayed
        // open, and the next tap in the app only closed it ("no share sheet opened", 29 Dec 2026).
        let open = { sheet.exists || save.exists }
        for close in [app.buttons["header.closeButton"], app.navigationBars.buttons["Close"], app.buttons["Close"]] where close.exists && close.isHittable { close.tap(); break }
        var taps = 0
        while true {
            for _ in 0..<4 where open() { sleep(1) }
            if !open() || taps == 3 { break }
            app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: [0.2, 0.15, 0.25][taps])).tap(); taps += 1
        }
        print("SMOKE \(name): closed after \(taps) taps beside it")
        if open() { shot("\(name)-still-open") }
        XCTAssertFalse(open(), "\(name): the share sheet doesn't close")
    }

    /// A page opened outside the app (Safari); back in the app afterwards.
    func outside(_ name: String) {
        let safari = XCUIApplication(bundleIdentifier: "com.apple.mobilesafari")
        let opened = safari.wait(for: .runningForeground, timeout: 60)
        sleep(3); shot(name)
        XCTAssertTrue(opened, "\(name): nothing opened outside the app")
        app.activate(); _ = app.wait(for: .runningForeground, timeout: 20); sleep(3)
    }

    /// iOS asks where from (the library, the camera or Files), and its library takes its time.
    func pick(_ name: String) {
        let library = app.descendants(matching: .any).matching(NSPredicate(format: "label BEGINSWITH[c] 'Photo Library'")).firstMatch
        guard library.waitForExistence(timeout: 10) else { shot("no-picker-\(name)"); XCTFail("no picker opened"); return }
        library.tap()
        // A picture of the library's grid. By its words alone the iPad's side bar came first (a symbol called "photo.on.rectangle").
        let photo = app.images.matching(NSPredicate(format: "identifier == 'PXGGridLayout-Info' OR label BEGINSWITH 'Photo, '")).firstMatch
        guard photo.waitForExistence(timeout: 40) else { shot("no-photos-\(name)"); XCTFail("the library showed no photo"); return }
        for _ in 0..<15 where !photo.isHittable { sleep(1) }
        sleep(2); shot("\(name)-library")
        if photo.isHittable { photo.tap() } else { photo.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)).tap() }
        sleep(2)
        for word in ["Add", "Choose", "Done"] where app.buttons[word].exists && app.buttons[word].isHittable { app.buttons[word].tap(); break }
        let open = app.descendants(matching: .any).matching(NSPredicate(format: "label CONTAINS[c] 'Private Access to Photos'")).firstMatch
        for _ in 0..<15 where open.exists { sleep(1) }
        XCTAssertFalse(open.exists, "the library stayed open")
    }

    func fine(_ what: String) {
        for bad in ["could not be read", "be read from the phone", "Check delivery", "Not sent", "try again"] where named(bad).exists { XCTFail("\(what): \(bad)") }
    }
}
