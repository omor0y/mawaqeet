import XCTest

final class Pictures: XCTestCase {
    private let home = XCUIApplication(bundleIdentifier: "com.apple.springboard")
    override func setUp() { continueAfterFailure = true }
    private func shot(_ n: String) { let a = XCTAttachment(screenshot: XCUIScreen.main.screenshot()); a.name = n; a.lifetime = .keepAlways; add(a) }
    private func tree(_ n: String) { let a = XCTAttachment(string: home.debugDescription); a.name = "tree_" + n; a.lifetime = .keepAlways; add(a) }
    private func start(_ more: [String], _ system: String = "en") -> XCUIApplication { let a = XCUIApplication(); a.launchArguments = ["-AppleLanguages", "(\(system))", "-AppleLocale", system == "ar" ? "ar_SA" : "en_US"] + more; a.launch(); return a }

    /// A new phone in Arabic: the phone's own question comes at once, then the alerts are set, and one of them rings.
    func test1First() {
        let a = start([], "ar")
        let yes = home.alerts.buttons.element(boundBy: 1); XCTAssertTrue(yes.waitForExistence(timeout: 20), "the question about notifications"); shot("first_question"); yes.tap(); sleep(1); shot("first_page")
        let next = a.buttons["التالي"]; next.tap(); sleep(1); shot("first_place"); next.tap(); sleep(1); XCTAssertTrue(a.buttons["حوطة بني تميم"].exists, "no way on without a city")
        a.buttons["الرياض"].tap(); sleep(1); shot("first_placed"); next.tap(); sleep(1); shot("first_which"); next.tap(); sleep(1); shot("first_look"); next.tap(); sleep(1); shot("first_features"); a.buttons["أضف ودجت"].tap(); sleep(2); shot("first_adding"); let shut = find(a.buttons["إغلاق"], a); sleep(2); shut.tap(); XCTAssertTrue(shut.waitForNonExistence(timeout: 8), "the page closes at the first press"); sleep(1); shot("first_closed"); a.buttons["ابدأ"].tap(); if !a.tabBars.firstMatch.waitForExistence(timeout: 12) { shot("first_still"); XCTFail("start did nothing at the first press"); a.buttons["ابدأ"].tap(); sleep(3) }; shot("first_today")
        a.tabBars.buttons["التنبيهات"].tap(); sleep(1)
        let ready = a.staticTexts.containing(NSPredicate(format: "label BEGINSWITH 'التنبيهات جاهزة إلى'")).firstMatch; for _ in 0..<8 where !ready.exists || !ready.isHittable { a.swipeUp() }; XCTAssertTrue(ready.exists, "alerts are set"); shot("first_ready")
        find(a.buttons["جرّب التنبيه كامل"], a, down: true).tap(); XCUIDevice.shared.press(.home)
        let word = home.descendants(matching: .any).matching(NSPredicate(format: "label CONTAINS 'وقت صلاة'")).firstMatch; var came = false
        for i in 0..<8 { sleep(1); shot("first_banner_\(i)"); came = came || word.exists }; XCTAssertTrue(came, "the alert came")
        home.coordinate(withNormalizedOffset: CGVector(dx: 0.3, dy: 0.0)).press(forDuration: 0.1, thenDragTo: home.coordinate(withNormalizedOffset: CGVector(dx: 0.3, dy: 0.7))); sleep(2); shot("first_center")
        XCUIDevice.shared.press(.home); sleep(1); a.activate(); sleep(2)
        // The adhan as an alarm
        find(a.descendants(matching: .any).matching(NSPredicate(format: "label BEGINSWITH 'الأذان مثل المنبّه' AND value != nil")).firstMatch, a).tap(); sleep(2); shot("alarm_question")
        let allow = home.alerts.buttons.element(boundBy: 1); if allow.waitForExistence(timeout: 5) { allow.tap() }; sleep(2); shot("alarm_on")
        find(a.buttons.matching(NSPredicate(format: "label BEGINSWITH 'الصوت'")).firstMatch, a, down: true).tap(); sleep(1); shot("sounds"); find(a.buttons["نغمة الآيفون"], a).tap(); sleep(3)   // the phone's own sound: a simulator's Home Screen falls over when an alarm plays a sound of the app
        find(a.buttons["جرّب التنبيه كامل"], a).tap(); XCUIDevice.shared.press(.home)
        for i in 0..<14 { sleep(2); shot("alarm_rings_\(i)") }   // pictures only: to ask the Home Screen for its buttons during an alarm may bring it down
        // Nothing changes at a new opening: no alarm is set again
        for _ in 0..<3 { a.activate(); sleep(3); XCUIDevice.shared.press(.home); sleep(1) }
    }
    func test4More() { for (n, more) in [("news", ["-news", "1", "-lang", "0"]), ("off1", ["-off", "1", "-lang", "1"]), ("off2", ["-off", "2", "-lang", "0"]), ("step1", ["-first", "1", "-lang", "1"]), ("step2", ["-first", "2", "-lang", "3"]), ("step3", ["-first", "3", "-lang", "0"]), ("step4_en", ["-first", "4", "-lang", "1"]), ("step4_ur", ["-first", "4", "-lang", "2"]), ("step4_hi", ["-first", "4", "-lang", "3"]), ("step4_fil", ["-first", "4", "-lang", "4"]), ("adding_ar", ["-adding", "1", "-lang", "0"]), ("dhikr", ["-dhikr", "-1", "-lang", "0"]), ("dhikr_after", ["-dhikr", "2", "-lang", "0"]), ("dhikr_ill", ["-dhikr", "16", "-lang", "2", "-style", "0"]), ("dhikr_en", ["-dhikr", "-1", "-lang", "1", "-black", "1"]), ("qibla", ["-qibla", "200", "-lang", "0"]), ("qibla_there", ["-qibla", "253", "-lang", "0", "-style", "0"]), ("qibla_near", ["-qibla", "10", "-city", "4", "-lang", "0"]), ("qibla_fil", ["-qibla", "120", "-lang", "4"]), ("palms", ["-orn", "6", "-lang", "0"]), ("sadu", ["-orn", "8", "-lang", "0", "-hue", "52", "-k", "0.42"]), ("adding_en", ["-adding", "1", "-lang", "1", "-orn", "4"])] { _ = start(["-demo"] + more); sleep(3); shot(n) } }
    /// The adhkar count, stay counted, and the pages lead back.
    func test5Dhikr() {
        let a = start(["-demo", "-lang", "1"]); sleep(2); shot("doors"); find(a.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Morning adhkar'")).firstMatch, a).tap(); sleep(2); shot("dhikr_open")
        let left = { (v: String) in a.buttons.matching(NSPredicate(format: "value == %@", v)).firstMatch }
        XCTAssertTrue(left("3 left").waitForExistence(timeout: 8))
        let press = { a.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.6)).tap() }   // on the words, wherever the button ends
        press(); XCTAssertTrue(left("2 left").waitForExistence(timeout: 6), "the first press counts"); shot("dhikr_one"); a.swipeUp(); sleep(2); shot("dhikr_low"); press(); XCTAssertTrue(left("1 left").waitForExistence(timeout: 6), "and the second, after scrolling"); shot("dhikr_two"); press(); XCTAssertTrue(a.staticTexts["2 of 10"].waitForExistence(timeout: 6), "the next page comes by itself")
        a.swipeRight(); XCTAssertTrue(a.staticTexts["1 of 10"].waitForExistence(timeout: 6), "a sweep leads back"); sleep(1); shot("dhikr_done"); XCTAssertTrue(left("Said in full").exists)
        find(a.buttons["Repeat"].firstMatch, a).tap(); sleep(1); XCTAssertTrue(left("3 left").exists, "it can be said again"); a.swipeLeft(); XCTAssertTrue(a.staticTexts["2 of 10"].waitForExistence(timeout: 6), "a sweep leads on"); sleep(1); shot("dhikr_next")
        let top = { for _ in 0..<8 where !a.buttons["Back"].firstMatch.isHittable { a.swipeDown(velocity: .slow) }; sleep(1) }   // no sweep at the top: it would close the sheet
        a.buttons["Larger text"].tap(); a.buttons["Larger text"].tap(); sleep(1); shot("dhikr_large"); a.buttons["Smaller text"].tap(); a.buttons["Smaller text"].tap()
        let hear = find(a.buttons["Listen"].firstMatch, a); sleep(2); hear.tap(); XCTAssertTrue(a.buttons["Stop"].firstMatch.waitForExistence(timeout: 5), "the recording plays"); shot("dhikr_hear"); a.buttons["Stop"].firstMatch.tap(); sleep(1); XCTAssertFalse(a.buttons["Stop"].firstMatch.exists, "and stops"); top()
        a.buttons["Back"].firstMatch.tap(); sleep(1); shot("dhikr_all"); let list = a.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Home'")).firstMatch; find(list, a).tap(); sleep(1); shot("dhikr_home"); a.buttons["Back"].firstMatch.tap(); sleep(1); a.buttons["Back"].firstMatch.tap(); sleep(2)
        find(a.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Qibla'")).firstMatch, a).tap(); sleep(2); shot("qibla_open"); a.buttons["Back"].firstMatch.tap(); sleep(2); shot("doors_after")
        a.tabBars.buttons["Alerts"].tap(); sleep(1); find(a.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Fasting and Friday'")).firstMatch, a).tap(); sleep(1); a.swipeUp(); sleep(1); shot("days")
        let b = start(["-demo", "-lang", "0", "-dhikr", "2"]); XCTAssertTrue(b.staticTexts["1 من 11  ·  باقي 3"].waitForExistence(timeout: 10)); b.swipeRight(); XCTAssertTrue(b.staticTexts["2 من 11"].waitForExistence(timeout: 6), "in Arabic the next page comes from the left"); sleep(1); shot("dhikr_ar")
    }
    /// The icon changes, on the Home Screen too, and changes back.
    func test6Icon() {
        let a = start(["-demo", "-lang", "1", "-tab", "2"]); sleep(2); find(a.buttons.matching(NSPredicate(format: "label BEGINSWITH 'App icon'")).firstMatch, a).tap(); sleep(1); let one = find(a.buttons["Icon 10"], a); sleep(1); shot("icons")
        for (n, b) in [("icon_10", one), ("icon_own", a.buttons["Icon 17"])] {
            find(b, a, down: n == "icon_own").tap(); sleep(2); shot(n + "_said")
            let ok = home.alerts.buttons.firstMatch; if ok.waitForExistence(timeout: 6) { ok.tap() } else if a.alerts.buttons.firstMatch.exists { a.alerts.buttons.firstMatch.tap() }; sleep(2); XCTAssertTrue(b.isSelected, "the icon is chosen"); shot(n)
            XCUIDevice.shared.press(.home); sleep(2); shot(n + "_home"); a.activate(); sleep(2)
        }
    }
    private func find(_ e: XCUIElement, _ a: XCUIApplication, down: Bool = false) -> XCUIElement {
        // Room for the bar at the foot, where there is one. (Else a button at the end of a sheet never counts as found, the page is pushed back, and the press falls on a page that still moves.)
        let bar = a.tabBars.firstMatch, low: CGFloat = bar.exists && bar.isHittable ? 100 : 24
        for i in 0..<14 where !e.exists || !e.isHittable || e.frame.maxY > a.frame.maxY - low || e.frame.minY < 90 { (i < 7) == down ? a.swipeDown(velocity: .slow) : a.swipeUp(velocity: .slow) }
        return e
    }
    /// The real widget on the Home Screen, added as a person does.
    func test3Widget() {
        _ = start(["-demo", "-lang", "1", "-city", "4", "-hue", "168", "-k", "0.9", "-orn", "4"]); sleep(12)   // the gallery knows only widgets of apps that were opened
        XCUIDevice.shared.press(.home); sleep(1); XCUIDevice.shared.press(.home); sleep(1)
        home.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.72)).press(forDuration: 2.5); sleep(1); shot("widget_1")
        let edit = home.buttons["Edit"]; if edit.waitForExistence(timeout: 5) { edit.tap(); sleep(1) }
        let add = home.buttons["Add Widget"]; if add.waitForExistence(timeout: 5) { add.tap(); sleep(3) }; shot("widget_2")
        let look = home.searchFields.firstMatch, apps = home.descendants(matching: .any).matching(NSPredicate(format: "label BEGINSWITH 'Awan'"))
        if look.waitForExistence(timeout: 8) { look.tap(); for _ in 0..<6 { look.typeText("Awan"); sleep(5); if !home.staticTexts.matching(NSPredicate(format: "label BEGINSWITH 'No Results'")).firstMatch.exists { break }; look.buttons.firstMatch.tap(); sleep(8) }; shot("widget_3") }
        tree("widget_3"); for i in 0..<apps.count where apps.element(boundBy: i).isHittable { apps.element(boundBy: i).tap(); break }; sleep(3); shot("widget_4"); tree("widget_4")
        for i in 0..<14 { sleep(7); shot("gallery_\(i)"); if home.staticTexts["Tasbih"].exists && home.staticTexts["Tasbih"].isHittable { break }; home.swipeLeft() }; shot("widget_5")
        let put = home.buttons.matching(NSPredicate(format: "label CONTAINS 'Add Widget'")).firstMatch; if put.waitForExistence(timeout: 5) { put.tap(); sleep(3) }
        let done = home.buttons["Done"]; if done.waitForExistence(timeout: 5) { done.tap(); sleep(3) }; shot("widget_6"); tree("widget_6")
        // It counts, and starts again only at the second press
        let zero = home.buttons["Reset the count"]; guard zero.waitForExistence(timeout: 5) else { return XCTFail("the widget is there") }
        let z = zero.frame, press = { (x: CGFloat, y: CGFloat) in self.home.coordinate(withNormalizedOffset: .zero).withOffset(CGVector(dx: x, dy: y)).tap() }
        let count = { (n: Int) in self.home.buttons["Tasbih, \(n)"].waitForExistence(timeout: 6) }
        for _ in 0..<5 { press(z.minX - 40, z.minY - 40); usleep(700_000) }; sleep(2); shot("tasbih_5"); XCTAssertTrue(count(5), "five presses are five")
        press(z.midX, z.midY); sleep(2); shot("tasbih_sure"); sleep(5); shot("tasbih_kept"); XCTAssertTrue(count(5), "one press on the small button keeps the count")
        press(z.midX, z.midY); usleep(1_200_000); press(z.midX, z.midY); sleep(2); shot("tasbih_zero"); XCTAssertTrue(count(0), "two presses start again")
    }
    func test2Pages() {
        // The folds, opened
        let f = start(["-demo", "-tab", "1", "-lang", "0", "-orn", "4"], "ar"); sleep(2); for (n, w) in [("each", "كل صلاة لحالها"), ("sound", "الصوت")] { let b = f.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", w)).firstMatch; find(b, f).tap(); sleep(1); shot("fold_" + n) }
        f.buttons["الإقامة"].firstMatch.tap(); sleep(1); f.swipeDown(); shot("late"); let g = start(["-demo", "-tab", "2", "-lang", "0", "-orn", "7"], "ar"); sleep(2); find(g.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", "لون من اختيارك")).firstMatch, g).tap(); sleep(1); shot("fold_color")
        for (n, more, system) in [("ar", ["-lang", "0"], "ar"), ("en", ["-lang", "1", "-hue", "150", "-k", "1", "-orn", "3"], "en"), ("ur", ["-lang", "2", "-black", "1", "-hue", "90", "-k", "1", "-orn", "5"], "en"), ("hi", ["-lang", "3", "-style", "2", "-hue", "26", "-k", "1", "-orn", "8"], "en"), ("fil", ["-lang", "4", "-style", "2", "-black", "1", "-hue", "300", "-k", "1", "-orn", "6"], "en"), ("arsys", ["-lang", "1", "-k", "0", "-orn", "0"], "ar")] {
            for tab in 0..<3 where tab < 1 || !["fil", "arsys"].contains(n) {
                let a = start(["-demo", "-tab", "\(tab)"] + more, system); sleep(2); shot("\(n)_\(tab)_a"); a.swipeUp(); sleep(1); shot("\(n)_\(tab)_b"); a.swipeUp(); sleep(1); shot("\(n)_\(tab)_c")
            }
        }
    }
}
