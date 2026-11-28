import StoreKit

/// StoreKit 2: разовая непотребляемая покупка «Покупки Pro».
/// Статус берётся только из проверенных entitlements (Transaction.currentEntitlements),
/// подписки на Transaction.updates ловят покупки с других устройств/релеев.
@MainActor
final class PurchaseManager: ObservableObject {
    static let proID = "com.example.shoppingapp.pro"

    @Published private(set) var product: Product?
    @Published private(set) var isPro = false
    @Published private(set) var busy = false
    /// последняя ошибка загрузки каталога (для диагностики в UI-тестах)
    @Published private(set) var lastLoadError: String?

    private var updatesTask: Task<Void, Never>?

    init() {
        updatesTask = Self.listenForUpdates(owner: self)
        Task {
            await load()
            await refreshEntitlements()
        }
    }

    deinit { updatesTask?.cancel() }

    func load() async {
        do {
            product = try await Product.products(for: [Self.proID]).first
            lastLoadError = nil
        } catch {
            lastLoadError = String(describing: error)
        }
    }

    func refreshEntitlements() async {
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
