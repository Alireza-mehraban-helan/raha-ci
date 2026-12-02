import XCTest

/// اسکرین‌شات‌های اپ روی شبیه‌ساز با دادهٔ نمونه (`-shot <mode>`، بدونِ شبکه)، تمِ روشن و تیره.
final class ScreenshotTests: XCTestCase {
    private var dir: String { ProcessInfo.processInfo.environment["SHOT_DIR"] ?? "/tmp/kholase-shots" }

    override func setUp() {
        continueAfterFailure = true
        try? FileManager.default.createDirectory(atPath: dir, withIntermediateDirectories: true)
    }

    private func capture(_ mode: String, _ name: String, dark: Bool = false) {
        let app = XCUIApplication()
        app.launchArguments = ["-shot", mode] + (dark ? ["-dark"] : [])
        app.launch()
        _ = app.staticTexts.firstMatch.waitForExistence(timeout: 30)
        sleep(3)
        let s = XCUIScreen.main.screenshot()
        let att = XCTAttachment(screenshot: s)
        att.name = name
        att.lifetime = .keepAlways
        add(att)
        try? s.pngRepresentation.write(to: URL(fileURLWithPath: "\(dir)/\(name).png"))
        app.terminate()
    }

    func testStoreScreens() {
        capture("home", "01-home")
        capture("summary", "02-summary")
        capture("ask", "03-ask")
        capture("cards", "04-cards")
        capture("quiz", "05-quiz")
        capture("outline", "06-outline")
        capture("sources", "07-sources")
        capture("wallet", "08-wallet")
        capture("summary", "09-summary-dark", dark: true)
    }
}
