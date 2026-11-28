import Foundation
import SwiftData

/// Единицы измерения для веса / количества.
enum Unit: String, CaseIterable, Codable {
    case gram    = "г"
    case kilogram = "кг"
    case ml      = "мл"
    case liter   = "л"
    case piece   = "шт"
    case pack    = "упак"
}

/// Одна позиция списка покупок.
/// name — обязательно; weight/unit и price — по желанию.
@Model
final class ShoppingItem {
    var id: UUID
    var name: String

    /// Числовой вес или количество (например 1.2 для «1,2 кг»). Nil = не указан.
    var weight: Double?
    var unit: Unit?

    /// Предполагаемая цена. Nil = не указана.
    var price: Double?

    var isPurchased: Bool
    var createdAt: Date
    var purchasedAt: Date?

    init(
        name: String,
        weight: Double? = nil,
        unit: Unit? = nil,
        price: Double? = nil
    ) {
        self.id = UUID()
        self.name = name
        self.weight = weight
        self.unit = unit
        self.price = price
        self.isPurchased = false
        self.createdAt = .now
        self.purchasedAt = nil
    }

    /// Подпись под названием: "1,2 кг · 2 шт". Пустая строка, если ничего не указано.
    var subtitle: String {
        if let weight, let unit {
            return Self.formatNumber(weight) + " " + unit.rawValue
        }
        return ""
    }

    /// Цена в валюте устройства: "89,00 ₽". Nil, если цена не задана.
    var priceText: String? {
        price?.currencyText
    }

    static func formatNumber(_ v: Double) -> String {
        v == v.rounded()
            ? String(Int(v))
            : String(format: "%.2f", v).replacingOccurrences(of: ".", with: ",")
    }
}

extension Double {
    var currencyText: String? {
        let f = NumberFormatter()
        f.numberStyle = .currency
        f.currencyCode = Locale.current.currency?.identifier
        return f.string(from: self as NSNumber)
    }
}
