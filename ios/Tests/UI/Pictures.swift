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
        a.buttons["الرياض"].tap(); sleep(1); shot("first_placed"); next.tap(); sleep(1); shot("first_which"); let change = a.buttons.matching(NSPredicate(format: "label BEGINSWITH 'غيّر الصوت: '")); find(change.element(boundBy: 2), a).tap(); sleep(1); shot("first_sounds"); find(a.buttons["سهيل"], a).tap(); sleep(2); shot("first_sounds_chosen"); XCTAssertTrue(a.buttons["استمع: سهيل"].exists || a.buttons["وقّف: سهيل"].exists, "the choice shows at once"); find(a.buttons.matching(NSPredicate(format: "label BEGINSWITH 'تم: '")).firstMatch, a, down: true).tap(); sleep(1); next.tap(); sleep(1); shot("first_look"); next.tap(); sleep(1); shot("first_features"); a.buttons["أضف ودجت"].tap(); sleep(2); shot("first_adding"); let shut = find(a.buttons["إغلاق"], a); sleep(2); shut.tap(); XCTAssertTrue(shut.waitForNonExistence(timeout: 8), "the page closes at the first press"); sleep(1); shot("first_closed"); a.buttons["ابدأ"].tap(); if !a.tabBars.firstMatch.waitForExistence(timeout: 12) { shot("first_still"); XCTFail("start did nothing at the first press"); a.buttons["ابدأ"].tap(); sleep(3) }; shot("first_today")
        a.tabBars.buttons["التنبيهات"].tap(); sleep(1)
        let ready = a.staticTexts.containing(NSPredicate(format: "label BEGINSWITH 'التنبيهات جاهزة إلى'")).firstMatch; for _ in 0..<8 where !ready.exists || !ready.isHittable { a.swipeUp() }; XCTAssertTrue(ready.exists, "alerts are set"); shot("first_ready")
        find(a.buttons["جرّب التنبيه كامل"], a, down: true).tap(); XCUIDevice.shared.press(.home)
        let word = home.descendants(matching: .any).matching(NSPredicate(format: "label CONTAINS 'وقت صلاة'")).firstMatch; var came = false
        for i in 0..<8 { sleep(1); shot("first_banner_\(i)"); came = came || word.exists }; XCTAssertTrue(came, "the alert came")
        home.coordinate(withNormalizedOffset: CGVector(dx: 0.3, dy: 0.0)).press(forDuration: 0.1, thenDragTo: home.coordinate(withNormalizedOffset: CGVector(dx: 0.3, dy: 0.7))); sleep(2); shot("first_center")
        XCUIDevice.shared.press(.home); sleep(1); a.activate(); sleep(2)
        // The adhan as an alarm
        find(a.descendants(matching: .any).matching(NSPredicate(format: "label BEGINSWITH 'الأذان مثل المنبّه' AND value != nil")).firstMatch, a).tap(); sleep(2); shot("alarm_question")
        let allow = home.alerts.buttons.element(boundBy: 1); if allow.waitForExistence(timeout: 5) { allow.tap() }; sleep(2); shot("alarm_on"); let isha = a.buttons["الأذان مثل المنبّه: العشاء"]; XCTAssertTrue(isha.exists, "the prayers can be chosen"); if isha.exists { XCTAssertFalse(isha.isSelected); find(isha, a).tap(); sleep(1); XCTAssertTrue(isha.isSelected); shot("alarm_chosen") }
        find(a.buttons.matching(NSPredicate(format: "label BEGINSWITH 'الصوت'")).firstMatch, a, down: true).tap(); sleep(1); shot("sounds"); find(a.buttons["نغمة الآيفون الأساسية"], a).tap(); sleep(3)   // the phone's own sound: a simulator's Home Screen falls over when an alarm plays a sound of the app
        find(a.buttons["جرّب التنبيه كامل"], a).tap(); XCUIDevice.shared.press(.home)
        for i in 0..<14 { sleep(2); shot("alarm_rings_\(i)") }   // pictures only: to ask the Home Screen for its buttons during an alarm may bring it down
        // Nothing changes at a new opening: no alarm is set again
        for _ in 0..<3 { a.activate(); sleep(3); XCUIDevice.shared.press(.home); sleep(1) }
    }
    func test4More() { for (n, more) in [("news", ["-news", "1", "-lang", "0"]), ("off1", ["-off", "1", "-lang", "1"]), ("off2", ["-off", "2", "-lang", "0"]), ("step1", ["-first", "1", "-lang", "1"]), ("step2", ["-first", "2", "-lang", "3"]), ("step3", ["-first", "3", "-lang", "0"]), ("step4_en", ["-first", "4", "-lang", "1"]), ("step4_ur", ["-first", "4", "-lang", "2"]), ("step4_hi", ["-first", "4", "-lang", "3"]), ("step4_fil", ["-first", "4", "-lang", "4"]), ("adding_ar", ["-adding", "1", "-lang", "0"]), ("dhikr", ["-dhikr", "-1", "-lang", "0"]), ("dhikr_after", ["-dhikr", "2", "-lang", "0"]), ("dhikr_ill", ["-dhikr", "16", "-lang", "2", "-style", "0"]), ("dhikr_en", ["-dhikr", "-1", "-lang", "1", "-black", "1"]), ("qibla", ["-qibla", "200", "-lang", "0"]), ("qibla_there", ["-qibla", "253", "-lang", "0", "-style", "0"]), ("qibla_near", ["-qibla", "10", "-city", "4", "-lang", "0"]), ("qibla_fil", ["-qibla", "120", "-lang", "4"]), ("palms", ["-orn", "6", "-lang", "0"]), ("sadu", ["-orn", "8", "-lang", "0", "-hue", "52", "-k", "0.42"]), ("adding_en", ["-adding", "1", "-lang", "1", "-orn", "4"])] { _ = start(["-demo"] + more); sleep(3); shot(n) } }
    /// The adhkar count, stay counted, and the pages lead back and on.
    func test5Dhikr() {
        let a = start(["-demo", "-lang", "1"]); sleep(2); shot("doors"); let door = { (n: String) in a.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", n)).firstMatch }
        XCTAssertTrue(door("Adhkar after prayer").exists); find(door("All adhkar"), a).tap(); sleep(2); shot("dhikr_all"); door("Morning adhkar").tap(); sleep(2); shot("dhikr_open")
        let ring = a.buttons["Count"].firstMatch, page = { (n: Int, of: Int) in a.staticTexts["\(n) of \(of)"].waitForExistence(timeout: 15) }
        let says = { (v: String) -> Bool in for _ in 0..<30 { if ring.value as? String == v { return true }; usleep(400_000) }; return false }
        let press = { a.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.45)).tap() }   // on the words
        XCTAssertTrue(says("0 of 3")); press(); shot("dhikr_flash"); XCTAssertTrue(says("1 of 3"), "a press on the words counts"); a.swipeUp(); sleep(2); shot("dhikr_low"); press(); XCTAssertTrue(says("2 of 3"), "and after scrolling"); shot("dhikr_two"); ring.tap(); XCTAssertTrue(page(2, 10), "the number itself counts, and the next page comes by itself")
        a.swipeRight(); XCTAssertTrue(page(1, 10), "a sweep leads back"); sleep(1); shot("dhikr_done"); XCTAssertTrue(says("Said in full"))
        a.buttons["Repeat"].firstMatch.tap(); XCTAssertTrue(says("0 of 3"), "it can be said again"); XCTAssertTrue(a.staticTexts["Not finished"].firstMatch.exists); sleep(1); shot("dhikr_red")
        ring.tap(); XCTAssertTrue(says("1 of 3")); a.buttons["Next"].firstMatch.tap(); XCTAssertTrue(page(2, 10)); a.buttons["Previous"].firstMatch.tap(); XCTAssertTrue(page(1, 10)); XCTAssertTrue(says("Said in full"), "Next counts it as finished"); a.swipeLeft(); XCTAssertTrue(page(2, 10), "a sweep leads on"); sleep(1); shot("dhikr_next")
        a.buttons["Larger text"].tap(); a.buttons["Larger text"].tap(); sleep(1); shot("dhikr_large"); a.buttons["Smaller text"].tap(); a.buttons["Smaller text"].tap()
        a.buttons["Listen"].firstMatch.tap(); XCTAssertTrue(a.buttons["Stop"].firstMatch.waitForExistence(timeout: 5), "the recording plays"); shot("dhikr_hear"); a.buttons["Stop"].firstMatch.tap(); sleep(1); XCTAssertFalse(a.buttons["Stop"].firstMatch.exists, "and stops")
        for n in 3...6 { a.swipeLeft(velocity: .fast); XCTAssertTrue(page(n, 10), "a quick sweep is one page: \(n)") }; sleep(1); shot("dhikr_quick"); XCTAssertTrue(says("0 of 1")); XCTAssertFalse(a.staticTexts["Said in full"].firstMatch.exists, "the number and the page say the same"); a.buttons["From the start"].firstMatch.tap(); shot("dhikr_sure"); a.buttons["Sure? Tap again"].firstMatch.tap(); XCTAssertTrue(page(1, 10)); XCTAssertTrue(says("0 of 3"), "the list begins again")
        a.buttons["Back"].firstMatch.tap(); sleep(1); find(door("Wudu"), a).tap(); sleep(1); XCTAssertTrue(says("0 of 1")); shot("dhikr_one"); ring.tap(); XCTAssertTrue(a.buttons["Start again"].firstMatch.waitForExistence(timeout: 6), "the end of the list"); sleep(1); shot("dhikr_end"); a.buttons["All adhkar"].firstMatch.tap(); sleep(1); for _ in 0..<8 where !a.buttons["Back"].firstMatch.isHittable { a.swipeDown(velocity: .slow) }; sleep(1)
        a.buttons["Back"].firstMatch.tap(); sleep(2); shot("doors_after"); find(door("Qibla"), a).tap(); sleep(2); shot("qibla_open"); a.buttons["Back"].firstMatch.tap(); sleep(2)
        a.tabBars.buttons["Alerts"].tap(); sleep(1); find(door("Fasting and Friday"), a).tap(); sleep(1); a.swipeUp(); sleep(1); shot("days")
        let b = start(["-demo", "-lang", "0", "-dhikr", "2"]); XCTAssertTrue(b.staticTexts["1 من 11"].waitForExistence(timeout: 10)); b.swipeRight(); XCTAssertTrue(b.staticTexts["2 من 11"].waitForExistence(timeout: 6), "in Arabic the next page comes from the left"); sleep(1); shot("dhikr_ar"); XCTAssertEqual(b.buttons["عدّ"].firstMatch.value as? String, "0 من 1"); XCTAssertFalse(b.staticTexts["قلته كامل"].firstMatch.exists)
        b.buttons["السابق"].firstMatch.tap(); XCTAssertTrue(b.staticTexts["1 من 11"].waitForExistence(timeout: 6)); sleep(1); shot("dhikr_ar_done")
        // The sun: a large difference is asked about first, and the correction can be taken back
        let q = start(["-demo", "-lang", "1", "-qibla", "200"]); sleep(2); let turn = q.staticTexts.matching(NSPredicate(format: "label BEGINSWITH 'Turn '")).firstMatch, was = turn.label
        find(q.buttons["My phone points at the sun"], q).tap(); sleep(1); shot("sun_doubt"); find(q.buttons["Yes, correct it"], q).tap(); sleep(1); let undo = find(q.buttons["Undo the sun correction"], q, down: true); shot("sun_done"); sleep(1); var presses = 0; while undo.exists && presses < 3 { undo.tap(); presses += 1; sleep(2) }; print("PRESSES undo \(presses)"); shot("sun_undone"); XCTAssertEqual(turn.label, was, "back to the compass"); XCTAssertFalse(undo.exists)
    }
    /// The icon changes, on the Home Screen too, and changes back.
    func test6Icon() {
        let a = start(["-demo", "-lang", "1", "-tab", "2"]); sleep(2); find(a.buttons.matching(NSPredicate(format: "label BEGINSWITH 'App icon'")).firstMatch, a).tap(); sleep(1); let one = find(a.buttons["Icon 10"], a); sleep(1); shot("icons")
        for (n, b) in [("icon_10", one), ("icon_own", a.buttons["Icon 17"])] {
            find(b, a, down: n == "icon_own").tap(); sleep(2); shot(n + "_said")
            XCTAssertFalse(a.staticTexts["Your store does not allow the icon to change"].exists); let ok = home.alerts.buttons.firstMatch; if ok.waitForExistence(timeout: 6) { ok.tap() } else if a.alerts.buttons.firstMatch.exists { a.alerts.buttons.firstMatch.tap() }; sleep(2); XCTAssertTrue(b.isSelected, "the icon is chosen"); shot(n)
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
    /// Light, dark, and with the phone: from one to the other and back, on the pages and on the sheets over them.
    func test7Look() {
        XCUIDevice.shared.appearance = .light
        let a = start(["-demo", "-tab", "2", "-lang", "0", "-orn", "3"], "ar"); sleep(2); shot("look_dark"); a.buttons["نهاري"].tap(); sleep(1); shot("look_day"); XCTAssertTrue(a.buttons["نهاري"].isSelected); XCTAssertFalse(a.buttons["ليلي"].isSelected)
        XCUIDevice.shared.appearance = .dark; sleep(2); shot("look_day_phone_dark"); a.buttons["حسب الجوال"].tap(); sleep(2); shot("look_auto_dark"); XCUIDevice.shared.appearance = .light; sleep(2); print("PRESSES appearance", XCUIDevice.shared.appearance.rawValue); shot("look_auto_light"); XCUIDevice.shared.press(.home); sleep(2); shot("look_home"); a.activate(); sleep(2); shot("look_auto_light2"); a.buttons["ليلي"].tap(); sleep(1); a.buttons["حسب الجوال"].tap(); sleep(1); shot("look_auto_again")
        _ = start(["-demo", "-mode", "0", "-lang", "0"], "ar"); sleep(2); shot("look_auto_new")
        for (n, more) in [("today", ["-lang", "0", "-orn", "3"]), ("alerts", ["-tab", "1", "-lang", "0"]), ("dhikr", ["-dhikr", "2", "-lang", "0"]), ("list", ["-dhikr", "-1", "-lang", "0"]), ("qibla", ["-qibla", "100", "-lang", "0"]), ("near", ["-qibla", "\(Self.kaaba)", "-lang", "1"]), ("adding", ["-adding", "1", "-lang", "0"]), ("color", ["-style", "2", "-hue", "150", "-k", "1", "-lang", "1", "-orn", "2"]), ("color2", ["-style", "2", "-tab", "2", "-hue", "52", "-k", "1", "-lang", "1", "-orn", "7"]), ("news", ["-news", "1", "-lang", "0"]), ("step1", ["-first", "1", "-lang", "1"]), ("step3", ["-first", "3", "-lang", "0"]), ("step4", ["-first", "4", "-lang", "0"])] {
            let b = start(["-demo", "-mode", "1"] + more, more.contains("0") ? "ar" : "en"); sleep(2); shot("day_" + n); b.swipeUp(); sleep(1); shot("day_" + n + "_b")
        }
        let c = start(["-demo", "-mode", "1", "-dhikr", "2", "-lang", "0"], "ar"); XCTAssertTrue(c.buttons["التالي"].firstMatch.waitForExistence(timeout: 8)); let ring = c.buttons["عدّ"].firstMatch; ring.tap(); ring.tap(); c.swipeRight(); sleep(1); shot("day_count"); c.buttons["السابق"].firstMatch.tap(); sleep(1); shot("day_red")
    }
    private static let kaaba = "254"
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
