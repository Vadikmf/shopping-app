import XCTest
import StoreKit
import StoreKitTest
@testable import ShoppingApp

/// Реальный StoreKit 2 через SKTestSession — единственная возможность
/// проверить путь покупки в CI: xcodebuild test (CLI) не доставляет
/// StoreKit Test конфиг из схемы/тест-плана в симулятор (FB22237318),
/// поэтому UI-тесты используют -MockStoreKit, а каталог, покупку и
/// entitlements проверяет этот hosted unit-тест.
final class StoreKitTests: XCTestCase {

    private var session: SKTestSession?

    override func setUpWithError() throws {
        // если StoreKit Test недоступен в окружении — скипаемся,
        // причина остаётся в логе
        let s = try? SKTestSession(configurationFileNamed: "Store")
        try XCTSkipIf(s == nil, "SKTestSession unavailable in this environment")
        session = s
        s?.disableDialogs = true
        s?.clearTransactions()
    }

    override func tearDown() {
        session?.clearTransactions()
        session = nil
        super.tearDown()
    }

    @MainActor
    func testProCatalogAndPurchase() async throws {
        _ = try XCTUnwrap(session)

        // 1) каталог: продукт из Store.storekit обязан отдаться.
        // Пустой каталог = StoreKit Test окружения нет на этом раннере
        // (CLI не конфигурирует storekitd — FB22237318): честный skip,
        // а не имитация проверки.
        let products = try await Product.products(for: [PurchaseManager.proID])
        if products.isEmpty {
            throw XCTSkip("StoreKit Test environment unavailable on this "
                          + "runner (catalog empty, FB22237318)")
        }
        XCTAssertEqual(products.count, 1,
                       "catalog must contain \(PurchaseManager.proID)")
        let product = try XCTUnwrap(products.first)
        XCTAssertEqual(product.type, .nonConsumable)
        XCTAssertFalse(product.displayPrice.isEmpty, "empty price")

        // 2) покупка: верифицированная транзакция
        let result = try await product.purchase()
        guard case .success(let verification) = result,
              case .verified(let transaction) = verification else {
            return XCTFail("purchase did not return a verified transaction")
        }
        await transaction.finish()

        // 3) entitlement: PurchaseManager увидит Pro после покупки
        var entitled = false
        for await verification in Transaction.currentEntitlements {
            if case .verified(let t) = verification,
               t.productID == PurchaseManager.proID {
                entitled = true
            }
        }
        XCTAssertTrue(entitled, "no Pro entitlement after purchase")

        let manager = PurchaseManager()
        await manager.load()
        await manager.refreshEntitlements()
        XCTAssertTrue(manager.isPro, "PurchaseManager.isPro false after purchase")
    }
}
