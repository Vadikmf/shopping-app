import XCTest
import StoreKitTest

/// Прогон сценария по реальному приложению в симуляторе со скриншотами
/// каждого экрана. Скриншоты загружаются как артефакт сборки.
/// Язык запуска задаётся явно (ru), поэтому селекторы и данные русские;
/// в конце — тёмная тема и перезапуск в английской локали.
final class ShoppingAppUITests: XCTestCase {

    private var app: XCUIApplication!
    private var sk: SKTestSession?

    override func setUpWithError() throws {
        continueAfterFailure = true
        // StoreKit-тест-сессия создаётся ДО запуска приложения: приложение
        // подключается к тест-серверу StoreKit в момент старта (паттерн Apple
        // для UI-тестов). Иначе Product.products() видит пустой каталог.
        sk = try? SKTestSession(configurationFileNamed: "Store")
        sk?.disableDialogs = true
        app = XCUIApplication()
        app.launchArguments += ["-AppleLanguages", "(ru)", "-AppleLocale", "ru_RU"]
        app.launch()
    }

    /// Скриншот как XCTAttachment. `lifetime = .keepAlways` — сохранять
    /// вложение и при успехе теста (по умолчанию успешный тест их удаляет).
    private func shot(_ name: String) {
        let attachment = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }

    private func dump(_ name: String) {
        let d = XCTAttachment(string: app.debugDescription)
        d.name = name
        d.lifetime = .keepAlways
        add(d)
    }

    private func tap(_ element: XCUIElement, _ label: String) {
        guard element.waitForExistence(timeout: 5) else {
            dump("hierarchy-missing-\(label)")
            XCTFail("element not found: \(label)")
            return
        }
        let e = element.firstMatch
        // Низ длинной формы: элемент может «стать hittable» прямо над самой
        // кромкой окна (в зоне Home Indicator) — тап туда система глотает.
        // Докручиваем, пока нижний край элемента не поднимется на 50 pt от низа.
        var scrolled = 0
        while e.exists && e.frame.maxY > app.frame.maxY - 40 && scrolled < 3 {
            app.swipeUp()
            scrolled += 1
        }
        e.tap()
    }

    /// Тумблер веса: тап по широкому Switch иногда не срабатывает
    /// (синтезированное событие не доходит до Toggle). Пробуем внутренний
    /// «knob» Switch, затем широкий элемент, с повторами; успех = weightField появился.
    private func ensureWeightVisible() {
        if app.textFields["weightField"].waitForExistence(timeout: 3) { return }
        let wide = app.switches["weightToggle"]
        guard wide.waitForExistence(timeout: 5) else {
            dump("hierarchy-no-toggle")
            XCTFail("weightToggle missing")
            return
        }
        let inner = wide.switches.firstMatch
        let order: [XCUIElement] = inner.exists
            ? [inner, inner, wide, wide]
            : [wide, wide, wide]
        for t in order {
            t.tap()
            if app.textFields["weightField"].waitForExistence(timeout: 3) { return }
        }
        dump("hierarchy-toggle-stuck")
        XCTFail("weight toggle did not turn on")
    }

    /// Включает тумблер «Напомнить» и ждёт появления строки «Время»;
    /// по пути закрывает системный запрос «Разрешить уведомления».
    private func ensureReminderOn() {
        if app.staticTexts["Время"].waitForExistence(timeout: 3) { return }
        let wide = app.switches["reminderToggle"]
        guard wide.waitForExistence(timeout: 5) else {
            dump("hierarchy-no-reminder-toggle")
            XCTFail("reminderToggle missing")
            return
        }
        let inner = wide.switches.firstMatch
        let order: [XCUIElement] = inner.exists
            ? [inner, inner, wide, wide]
            : [wide, wide, wide]
        for t in order {
            t.tap()
            let springboard = XCUIApplication(bundleIdentifier: "com.apple.springboard")
            let allow = springboard.buttons["Разрешить"].exists
                ? springboard.buttons["Разрешить"]
                : springboard.buttons["Allow"]
            if allow.waitForExistence(timeout: 2) { allow.tap() }
            if app.staticTexts["Время"].waitForExistence(timeout: 3) { return }
        }
        dump("hierarchy-reminder-stuck")
        XCTFail("reminder toggle did not turn on")
    }

    /// Toolbar-элементы (sortMenu) иногда падают на «scroll to visible» —
    /// жмём по координатам центра элемента, минуя AX-скролл.
    private func tapAt(_ element: XCUIElement, _ label: String) {
        let e = element.firstMatch
        guard e.waitForExistence(timeout: 5) else {
            dump("hierarchy-missing-\(label)")
            XCTFail("element not found: \(label)")
            return
        }
        let f = e.frame
        guard f.width > 0, f.height > 0 else {
            dump("hierarchy-bad-frame-\(label)")
            XCTFail("zero frame: \(label)")
            return
        }
        // Окно клавиатуры — тоже окно; брать наибольшее по площади.
        let frames = app.windows.allElementsBoundByIndex.map(\.frame)
        let wf = frames.filter { $0.width > 200 && $0.height > 400 }.first
            ?? CGRect(x: 0, y: 0, width: 393, height: 852)
        let W = wf.width
        let H = wf.height
        app.coordinate(withNormalizedOffset: CGVector(dx: f.midX / W, dy: f.midY / H)).tap()
    }

    /// Popup-кнопка Picker'а: её label = «<заголовок>, <значение>».
    private func pickerButton(startingWith title: String) -> XCUIElement {
        app.buttons.matching(NSPredicate(format: "label BEGINSWITH[c] %@", title)).firstMatch
    }

    private func pickerItem(_ text: String) -> XCUIElement {
        let st = app.staticTexts[text]
        return st.exists ? st : app.buttons[text]
    }

    /// Пункты контекстного Menu в toolbar — это Buttons без identifier,
    /// ищутся строго по label.
    private func buttonByLabel(_ label: String) -> XCUIElement {
        app.buttons.matching(NSPredicate(format: "label == %@", label)).firstMatch
    }

    func testShoppingFlow() throws {
        XCTAssertTrue(app.navigationBars["Купить"].waitForExistence(timeout: 15))
        shot("01-empty-list")

        // ── добавление: Молоко с весом и ценой
        tap(app.buttons["add"], "add")
        XCTAssertTrue(app.textFields["nameField"].waitForExistence(timeout: 5))
        shot("02-add-form")

        // Тумблер веса: с повторами — тап по широкому Switch бывает капризен.
        ensureWeightVisible()
        tap(app.textFields["weightField"], "weightField")
        app.textFields["weightField"].typeText("1")
        tap(app.textFields["nameField"], "nameField")
        app.textFields["nameField"].typeText("Молоко")
        tap(app.textFields["priceField"], "priceField")
        app.textFields["priceField"].typeText("89")
        shot("03-add-filled")
        tap(app.buttons["save"], "save")

        // ── добавление: Хлеб только с ценой (вес не указан)
        tap(app.buttons["add"], "add")
        XCTAssertTrue(app.textFields["nameField"].waitForExistence(timeout: 5))
        tap(app.textFields["nameField"], "nameField")
        app.textFields["nameField"].typeText("Хлеб")
        tap(app.textFields["priceField"], "priceField")
        app.textFields["priceField"].typeText("55")
        tap(app.buttons["save"], "save")

        XCTAssertTrue(app.staticTexts["Молоко"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts["Хлеб"].exists)
        shot("04-two-items")

        // ── повтор «Молоко» = +1, а не дубликат: было 1 кг → стало 2 кг
        tap(app.buttons["add"], "add")
        XCTAssertTrue(app.textFields["nameField"].waitForExistence(timeout: 5))
        tap(app.textFields["nameField"], "nameField")
        app.textFields["nameField"].typeText("Молоко")
        tap(app.buttons["save"], "save")
        XCTAssertTrue(app.staticTexts["2 кг"].waitForExistence(timeout: 5),
                      "dedup +1 failed")
        shot("05-dedup-plus-one")

        // ── единица «шт»: количество степпером «− N +» вместо поля веса
        tap(app.buttons["add"], "add")
        XCTAssertTrue(app.textFields["nameField"].waitForExistence(timeout: 5))
        ensureWeightVisible()
        tap(pickerButton(startingWith: "Единица"), "unit-picker")
        tap(pickerItem("шт"), "menu-шт")
        XCTAssertTrue(app.staticTexts["qtyValue"].waitForExistence(timeout: 5),
                      "stepper row not shown")
        XCTAssertEqual(app.staticTexts["qtyValue"].label, "1")
        shot("06-stepper-count")
        tap(app.buttons["qtyPlus"], "qtyPlus")
        tap(app.buttons["qtyPlus"], "qtyPlus")
        XCTAssertEqual(app.staticTexts["qtyValue"].label, "3", "qtyPlus taps failed")
        tap(app.buttons["qtyMinus"], "qtyMinus")
        XCTAssertEqual(app.staticTexts["qtyValue"].label, "2", "qtyMinus tap failed")
        tap(app.textFields["nameField"], "nameField")
        app.textFields["nameField"].typeText("Яйца")
        tap(app.buttons["save"], "save")
        XCTAssertTrue(app.staticTexts["Яйца"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts["2 шт"].waitForExistence(timeout: 5),
                      "stepper qty not saved")
        shot("07-three-items")

        // ── сортировка по цене, затем по названию
        tapAt(app.buttons["sortMenu"], "sortMenu")
        let byPrice = buttonByLabel("По цене")
        if !byPrice.waitForExistence(timeout: 3) { dump("hierarchy-sortmenu") }
        byPrice.tap()
        shot("08-sort-price")
        sleep(1)
        tapAt(app.buttons["sortMenu"], "sortMenu")
        tap(buttonByLabel("По названию"), "sort-name")
        shot("09-sort-name")

        // ── поиск: остаётся только «Хлеб»
        let search = app.searchFields.firstMatch
        XCTAssertTrue(search.waitForExistence(timeout: 5), "search field missing")
        search.tap()
        search.typeText("Хлеб")
        XCTAssertTrue(app.staticTexts["Хлеб"].waitForExistence(timeout: 5))
        XCTAssertFalse(app.staticTexts["Молоко"].exists, "search filter failed")
        shot("10-search")
        // очистка поиска (кнопка «Clear text» внутри поля)
        let clearBtn = app.searchFields.firstMatch.buttons.firstMatch
        if clearBtn.waitForExistence(timeout: 3) { clearBtn.tap() }
        // закрыть поиск: «Отменить» снимает фокус, убирает клавиатуру и
        // возвращает toolbar-кнопки «+» и сортировку (пока поиск в фокусе
        // их нет в иерархии)
        let cancelSearch = app.buttons["Отменить"]
        if cancelSearch.waitForExistence(timeout: 3) { cancelSearch.tap() }
        sleep(1)
        XCTAssertTrue(app.staticTexts["Молоко"].waitForExistence(timeout: 5),
                      "search clear failed")

        // ── вернуть сортировку по дате и отметить Молоко купленным
        tapAt(app.buttons["sortMenu"], "sortMenu")
        tap(buttonByLabel("По дате добавления"), "sort-date")
        tap(app.buttons["toggle"], "toggle-Молоко")
        XCTAssertFalse(app.staticTexts["Молоко"].waitForExistence(timeout: 3))
        shot("11-buy-tab")

        // ── вкладка «Куплено»
        tapAt(app.tabBars.buttons["Куплено"], "tab-Куплено")
        XCTAssertTrue(app.staticTexts["Молоко"].waitForExistence(timeout: 5))
        shot("12-bought-tab")

        // ── удаление с подтверждением: «Удалить позицию» → сниackbar «Отменить»
        tap(app.staticTexts["Молоко"], "row-Молоко")
        XCTAssertTrue(app.buttons["deleteButton"].waitForExistence(timeout: 5))
        shot("13-edit")
        tap(app.buttons["deleteButton"], "deleteButton")
        XCTAssertTrue(app.staticTexts["Позиция удалена"].waitForExistence(timeout: 5),
                      "undo snackbar missing")
        XCTAssertFalse(app.staticTexts["Молоко"].exists, "item not removed")
        shot("14-undo-snackbar")
        tap(app.buttons["undoButton"], "undoButton")
        XCTAssertTrue(app.staticTexts["Молоко"].waitForExistence(timeout: 5),
                      "undo did not restore Молоко")
        shot("15-restored")

        // ── напоминание: в форме — тумблер «Напомнить» + дата (скриншот)
        tapAt(app.tabBars.buttons["Купить"], "tab-Купить")
        XCTAssertTrue(app.staticTexts["Яйца"].waitForExistence(timeout: 5),
                      "Яйца missing before reminder")
        tap(app.staticTexts["Яйца"], "row-Яйца")
        ensureReminderOn()
        XCTAssertTrue(app.switches["geoToggle"].waitForExistence(timeout: 5),
                      "geoToggle missing")
        shot("16-reminder")
        tap(app.buttons["save"], "save-reminder")
        XCTAssertTrue(app.staticTexts["Яйца"].waitForExistence(timeout: 5),
                      "Яйца missing after reminder save")
        sleep(1)

        // ── Live Activity «Покупки: N из M» (динамический островок)
        tapAt(app.buttons["liveAct"], "liveAct")
        sleep(2)
        shot("17-live-activity")

        // ── Pro paywall (StoreKit Testing). Тест-сессия создана в setUp ДО
        // запуска приложения — приложение подключено к тест-серверу StoreKit.
        tapAt(app.buttons["proButton"], "proButton")
        let paywallBuy = app.buttons["paywallBuy"]
        XCTAssertTrue(paywallBuy.waitForExistence(timeout: 8), "paywallBuy missing")
        XCTAssertTrue(app.buttons["paywallRestore"].exists, "paywallRestore missing")
        let buyLabel = paywallBuy.label
        let errEl = app.staticTexts["paywallErr"]
        let errTxt = errEl.waitForExistence(timeout: 3) ? errEl.label : "no-err-label"
        let dbg = XCTAttachment(string: "sk_created=\(sk != nil) buy_label='\(buyLabel)' app_err='\(errTxt)'")
        dbg.name = "paywall-debug"
        dbg.lifetime = .keepAlways
        add(dbg)
        XCTAssertFalse(buyLabel.contains("Оформить"),
                       "no price on buy button — StoreKit config missing (label='\(buyLabel)')")
        shot("18-paywall")
        tapAt(paywallBuy, "paywallBuy")
        XCTAssertTrue(app.staticTexts["proActive"].waitForExistence(timeout: 20),
                      "proActive missing after purchase tap")
        shot("19-paywall-pro")
        tap(app.navigationBars.buttons["Готово"], "paywall-done")
        sleep(1)

        // ── тёмная тема: перезапуск с явным interface style —
        // XCUIDevice.appearance после системных алертов ненадёжен
        app.terminate()
        app.launchArguments = ["-AppleLanguages", "(ru)", "-AppleLocale", "ru_RU",
                               "-ForceDark"]
        app.launch()
        XCTAssertTrue(app.navigationBars["Купить"].waitForExistence(timeout: 15),
                      "dark relaunch did not show Купить")
        sleep(1)
        shot("20-dark-buy")
        tapAt(app.tabBars.buttons["Куплено"], "tab-Куплено")
        sleep(1)
        shot("21-dark-bought")

        // ── английская локаль (перезапуск приложения)
        app.terminate()
        app.launchArguments = ["-AppleLanguages", "(en)", "-AppleLocale", "en_US"]
        app.launch()
        XCTAssertTrue(app.navigationBars["Buy"].waitForExistence(timeout: 15),
                      "EN localization failed")
        shot("22-en-buy")
        tap(app.tabBars.buttons["Bought"], "tab-Bought")
        XCTAssertTrue(app.staticTexts["Молоко"].waitForExistence(timeout: 5),
                      "data must survive relaunch")
        shot("23-en-bought")
    }

    /// Штатное добавление позиции через форму (вес/единицы/цена — необязательны).
    private func addItem(name: String, weight: String? = nil,
                         price: String? = nil, qty: Int? = nil) {
        tap(app.buttons["add"], "add")
        XCTAssertTrue(app.textFields["nameField"].waitForExistence(timeout: 5),
                      "add form for \(name)")
        if weight != nil || qty != nil { ensureWeightVisible() }
        if let weight {
            tap(app.textFields["weightField"], "weightField")
            app.textFields["weightField"].typeText(weight)
        }
        if let qty, qty > 1 {
            tap(pickerButton(startingWith: "Единица"), "unit-picker")
            tap(pickerItem("шт"), "menu-шт")
            for _ in 1..<qty { tap(app.buttons["qtyPlus"], "qtyPlus") }
        }
        tap(app.textFields["nameField"], "nameField")
        app.textFields["nameField"].typeText(name)
        if let price {
            tap(app.textFields["priceField"], "priceField")
            app.textFields["priceField"].typeText(price)
        }
        tap(app.buttons["save"], "save")
        XCTAssertTrue(app.staticTexts[name].waitForExistence(timeout: 5),
                      "add \(name) failed")
    }

    // MARK: — Store-кадры (отдельный прогон на iPhone 16 Pro Max,
    // маркетинговые подложки собирает scripts/make_store_screenshots.py)

    func testStoreScreenshots() throws {
        continueAfterFailure = true
        // чистый стор и «витринный» список для красивых кадров
        app.terminate()
        app.launchArguments = ["-AppleLanguages", "(ru)", "-AppleLocale", "ru_RU",
                               "-ResetStore"]
        app.launch()
        XCTAssertTrue(app.navigationBars["Купить"].waitForExistence(timeout: 15),
                      "store test: no Купить after ResetStore")

        addItem(name: "Молоко", weight: "1", price: "89")
        addItem(name: "Хлеб", price: "35")
        addItem(name: "Кофе", price: "549")
        addItem(name: "Сыр", weight: "0.4", price: "249")
        addItem(name: "Бананы", weight: "1", price: "129")
        addItem(name: "Яйца", qty: 2)
        sleep(1)
        shot("st-01-list")

        // поиск
        let search = app.searchFields.firstMatch
        XCTAssertTrue(search.waitForExistence(timeout: 5), "search missing")
        search.tap()
        search.typeText("Мол")
        XCTAssertTrue(app.staticTexts["Молоко"].waitForExistence(timeout: 5))
        shot("st-02-search")
        let clearBtn = app.searchFields.firstMatch.buttons.firstMatch
        if clearBtn.waitForExistence(timeout: 3) { clearBtn.tap() }
        let cancelSearch = app.buttons["Отменить"]
        if cancelSearch.waitForExistence(timeout: 3) { cancelSearch.tap() }
        sleep(1)

        // заполненная форма добавления
        tap(app.buttons["add"], "add")
        XCTAssertTrue(app.textFields["nameField"].waitForExistence(timeout: 5),
                      "add form (store)")
        ensureWeightVisible()
        tap(app.textFields["weightField"], "weightField")
        app.textFields["weightField"].typeText("0.3")
        tap(app.textFields["nameField"], "nameField")
        app.textFields["nameField"].typeText("Творог")
        tap(app.textFields["priceField"], "priceField")
        app.textFields["priceField"].typeText("139")
        shot("st-03-add")
        tap(app.buttons["save"], "save")
        XCTAssertTrue(app.staticTexts["Творог"].waitForExistence(timeout: 5))

        // напоминание в форме редактирования
        tap(app.staticTexts["Молоко"], "row-Молоко")
        ensureReminderOn()
        XCTAssertTrue(app.switches["geoToggle"].waitForExistence(timeout: 5),
                      "geoToggle missing")
        shot("st-04-reminder")
        tap(app.buttons["save"], "save-reminder")
        XCTAssertTrue(app.staticTexts["Молоко"].waitForExistence(timeout: 5))

        // отметить Молоко купленным (через поиск — чтобы тумблер был единственный)
        let search2 = app.searchFields.firstMatch
        if search2.waitForExistence(timeout: 5) {
            search2.tap()
            search2.typeText("Молоко")
            XCTAssertTrue(app.staticTexts["Молоко"].waitForExistence(timeout: 5))
            tap(app.buttons["toggle"], "toggle-Молоко")
            XCTAssertFalse(app.staticTexts["Молоко"].waitForExistence(timeout: 3))
            let cancel2 = app.buttons["Отменить"]
            if cancel2.waitForExistence(timeout: 3) { cancel2.tap() }
            sleep(1)
        }
        tapAt(app.tabBars.buttons["Куплено"], "tab-Куплено")
        XCTAssertTrue(app.staticTexts["Молоко"].waitForExistence(timeout: 5),
                      "Молоко not in Куплено")
        shot("st-05-bought")

        // тёмная тема
        app.terminate()
        app.launchArguments = ["-AppleLanguages", "(ru)", "-AppleLocale", "ru_RU",
                               "-ForceDark"]
        app.launch()
        XCTAssertTrue(app.navigationBars["Купить"].waitForExistence(timeout: 15),
                      "dark store test: no Купить")
        sleep(1)
        shot("st-06-dark-list")
        tapAt(app.tabBars.buttons["Куплено"], "tab-Куплено")
        sleep(1)
        shot("st-07-dark-bought")
    }
}
