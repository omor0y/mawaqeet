import XCTest

final class Pictures: XCTestCase {
    private let home = XCUIApplication(bundleIdentifier: "com.apple.springboard")
    override func setUp() { continueAfterFailure = true }
    private func shot(_ n: String) { let a = XCTAttachment(screenshot: XCUIScreen.main.screenshot()); a.name = n; a.lifetime = .keepAlways; add(a) }
    private func start(_ more: [String], _ system: String = "en") -> XCUIApplication { let a = XCUIApplication(); a.launchArguments = ["-AppleLanguages", "(\(system))", "-AppleLocale", system == "ar" ? "ar_SA" : "en_US"] + more; a.launch(); return a }

    /// A new phone in Arabic: the phone's own question comes at once, then the alerts are set, and one of them rings.
    func test1First() {
        let a = start([], "ar")
        let yes = home.alerts.buttons.element(boundBy: 1); XCTAssertTrue(yes.waitForExistence(timeout: 20), "the question about notifications"); shot("first_question"); yes.tap(); sleep(1); shot("first_page")
        let go = a.buttons["ابدأ"]; for _ in 0..<4 where !go.isHittable { a.swipeUp() }; go.tap(); sleep(2); shot("first_today")
        a.tabBars.buttons["التنبيهات"].tap(); sleep(1); shot("first_alerts")
        let ready = a.staticTexts.containing(NSPredicate(format: "label BEGINSWITH 'التنبيهات جاهزة إلى'")).firstMatch; for _ in 0..<8 where !ready.exists || !ready.isHittable { a.swipeUp() }; XCTAssertTrue(ready.exists, "alerts are set"); shot("first_ready")
        let attempt = a.buttons["جرّب التنبيه كامل"]; for _ in 0..<5 where !attempt.isHittable { a.swipeDown() }; attempt.tap()
        let banner = home.otherElements["NotificationShortLookView"].firstMatch; let came = banner.waitForExistence(timeout: 14); shot("first_banner"); XCTAssertTrue(came, "the alert came")
    }
    func test2Pages() {
        for (n, more, system) in [("ar", ["-lang", "0"], "ar"), ("en", ["-lang", "1", "-hue", "155"], "en"), ("ur", ["-lang", "2", "-style", "1", "-hue", "255"], "en"), ("hi", ["-lang", "3", "-style", "2", "-hue", "25"], "en"), ("fil", ["-lang", "4", "-hue", "-1"], "en")] {
            for tab in 0..<3 {
                let a = start(["-demo", "-tab", "\(tab)"] + more, system); sleep(2); shot("\(n)_\(tab)_a"); a.swipeUp(); sleep(1); shot("\(n)_\(tab)_b"); a.swipeUp(); sleep(1); shot("\(n)_\(tab)_c")
            }
        }
    }
}
