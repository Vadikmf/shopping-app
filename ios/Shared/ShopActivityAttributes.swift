import Foundation
import ActivityKit

/// Live Activity «Покупки: 5 из 12 куплено» — динамический островок
/// и экран блокировки. Атрибуты общие: компилируются и в приложение,
/// и в виджет-расширение.
struct ShopActivityAttributes: ActivityAttributes {
    public struct ContentState: Codable, Hashable {
        var bought: Int
        var total: Int
    }
    var title: String
}
