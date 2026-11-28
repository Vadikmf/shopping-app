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

        // Тумблер веса: в дереве симулятора это элемент Switch с
        // id weightToggle на всю строку (фрейм {{16,315},{361,44}}).
        // Клавиатура ещё закрыта — тап по элементу переключает его.
        app.switches["weightToggle"].tap()
        if !app.textFields["weightField"].waitForExistence(timeout: 3) {
            let dump = XCTAttachment(string: app.debugDescription)
            dump.name = "hierarchy-at-weight"
            add(dump)
            // запасной вариант: тап по бегунку внутри строки
            app.switches["weightToggle"].switches.firstMatch.tap()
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
