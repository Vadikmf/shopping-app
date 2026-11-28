import XCTest

/// Прогон сценария по реальному приложению в симуляторе со скриншотами
/// каждого экрана. Скриншоты пишутся в SHOT_DIR (задаётся в CI),
/// и загружаются как артефакт сборки.
final class ShoppingAppUITests: XCTestCase {

    private var app: XCUIApplication!

    override func setUpWithError() throws {
        continueAfterFailure = true
        app = XCUIApplication()
        app.launch()
    }

    /// Скриншот как XCTAttachment. При провале теста вложение сохраняется
    /// автоматически (default lifespan) и затем извлекается из .xcresult
    /// через `xcrun xcresulttool export attachments`.
    private func shot(_ name: String) {
        let attachment = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        attachment.name = name
        add(attachment)
    }

    func testShoppingFlow() throws {
        XCTAssertTrue(app.navigationBars["Покупки"].waitForExistence(timeout: 15))
        shot("01-empty-list")

        // ── добавление: Молоко с весом и ценой
        app.buttons["add"].tap()
        XCTAssertTrue(app.textFields["nameField"].waitForExistence(timeout: 5))
        shot("02-add-form")

        // Переключаем тумблер веса тремя стратегиями: тап по подписи,
        // тап по switch напрямую, тап по ячейке. Первая показавшаяся
        // weightField побеждает.
        app.staticTexts["Указать вес / количество"].tap()
        if !app.textFields["weightField"].waitForExistence(timeout: 3),
           app.switches.firstMatch.waitForExistence(timeout: 3) {
            app.switches.firstMatch.tap()
        }
        if !app.textFields["weightField"].waitForExistence(timeout: 3) {
            app.cells.matching(identifier: "weightToggle").firstMatch.tap()
        }
        XCTAssertTrue(app.textFields["weightField"].waitForExistence(timeout: 5))
        app.textFields["weightField"].tap()
        app.textFields["weightField"].typeText("1")
        app.textFields["nameField"].tap()
        app.textFields["nameField"].typeText("Milk")
        app.textFields["priceField"].tap()
        app.textFields["priceField"].typeText("89")
        shot("03-add-filled")
        app.buttons["save"].tap()

        // ── добавление: Bread только с ценой (вес не указан)
        app.buttons["add"].tap()
        app.textFields["nameField"].tap()
        app.textFields["nameField"].typeText("Bread")
        app.textFields["priceField"].tap()
        app.textFields["priceField"].typeText("55")
        app.buttons["save"].tap()

        XCTAssertTrue(app.staticTexts["Milk"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts["Bread"].exists)
        shot("04-two-items")

        // ── отметка «куплено»: первый элемент переезжает во второй список
        app.buttons["toggle"].firstMatch.tap()
        shot("05-bought")

        // ── экран редактирования по тапу на строку
        app.staticTexts["Bread"].tap()
        XCTAssertTrue(app.buttons["save"].waitForExistence(timeout: 5))
        shot("06-edit")
        app.buttons["save"].tap()
        shot("07-final")
    }
}
