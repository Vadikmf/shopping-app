import StoreKit

/// StoreKit 2: разовая непотребляемая покупка «Покупки Pro».
/// Статус берётся только из проверенных entitlements (Transaction.currentEntitlements),
/// подписки на Transaction.updates ловят покупки с других устройств/релеев.
@MainActor
final class PurchaseManager: ObservableObject {
    static let proID = "com.example.shoppingapp.pro"

    /// Детерминированный тест-режим: локальная цена и «покупка» без StoreKit.
    /// Нужен потому, что xcodebuild test (CLI) не доставляет StoreKit Test
    /// конфиг в симулятор — синхронизация только через Xcode IDE (FB22237318).
    static let mockArg = "-MockStoreKit"
    static let resetMockArg = "-ResetProMock"
    private static let mockProKey = "proMockPurchased"
    static let mockPrice = "199 ₽"

    let mockMode = CommandLine.arguments.contains(mockArg)

    @Published private(set) var product: Product?
    /// отображаемая цена для UI (реальный StoreKit или mock)
    @Published private(set) var priceText: String?
    @Published private(set) var isPro = false
    @Published private(set) var busy = false
    /// последняя ошибка загрузки каталога (для диагностики в UI-тестах)
    @Published private(set) var lastLoadError: String?

    private var updatesTask: Task<Void, Never>?

    init() {
        if CommandLine.arguments.contains(Self.resetMockArg) {
            UserDefaults.standard.removeObject(forKey: Self.mockProKey)
        }
        updatesTask = Self.listenForUpdates(owner: self)
        Task {
            await load()
            await refreshEntitlements()
        }
    }

    deinit { updatesTask?.cancel() }

    func load() async {
        if mockMode {
            priceText = Self.mockPrice
            return
        }
        do {
            product = try await Product.products(for: [Self.proID]).first
            priceText = product?.displayPrice
            lastLoadError = nil
        } catch {
            lastLoadError = String(describing: error)
        }
    }

    func refreshEntitlements() async {
        if mockMode {
            isPro = UserDefaults.standard.bool(forKey: Self.mockProKey)
            return
        }
        var pro = false
        for await verification in Transaction.currentEntitlements {
            if case .verified(let transaction) = verification,
               transaction.productID == Self.proID {
                pro = true
            }
        }
        isPro = pro
    }

    /// true — покупка совершена и подтверждена подписью Apple.
    func purchase() async -> Bool {
        if mockMode {
            UserDefaults.standard.set(true, forKey: Self.mockProKey)
            isPro = true
            return true
        }
        guard let product, !busy else { return false }
        busy = true
        defer { busy = false }
        do {
            switch try await product.purchase() {
            case .success(let verification):
                guard case .verified(let transaction) = verification else {
                    return false
                }
                await transaction.finish()
                await refreshEntitlements()
                return true
            case .userCancelled, .pending:
                return false
            @unknown default:
                return false
            }
        } catch {
            return false
        }
    }

    func restore() async {
        busy = true
        defer { busy = false }
        try? await AppStore.sync()
        await refreshEntitlements()
    }

    private static func listenForUpdates(owner: PurchaseManager) -> Task<Void, Never> {
        Task { [weak owner] in
            for await verification in Transaction.updates {
                if case .verified(let transaction) = verification,
                   transaction.productID == proID {
                    await transaction.finish()
                    await owner?.refreshEntitlements()
                }
            }
        }
    }
}
