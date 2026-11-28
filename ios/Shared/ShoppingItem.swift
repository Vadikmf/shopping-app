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

    /// Единицы счёта: количество задаётся целым степпером, а не дробным весом.
    var isCount: Bool { self == .piece || self == .pack }

    var localizedTitle: String { NSLocalizedString(rawValue, comment: "units") }
}

/// Категория позиции (для сортировки и будущей фильтрации).
/// rawValue — стабильный ключ для хранения; отображаемый текст — русская
/// строка-ключ в Localizable.xcstrings (перевод en там же).
enum ItemCategory: String, CaseIterable, Codable {
    case none      = "none"
    case grocery   = "grocery"
    case produce   = "produce"
    case dairy     = "dairy"
    case meat      = "meat"
    case bakery    = "bakery"
    case drinks    = "drinks"
    case household = "household"
    case other     = "other"

    var key: String {
        switch self {
        case .none:      return "Без категории"
        case .grocery:   return "Продукты"
        case .produce:   return "Фрукты и овощи"
        case .dairy:     return "Молочное"
        case .meat:      return "Мясо и рыба"
        case .bakery:    return "Хлеб и выпечка"
        case .drinks:    return "Напитки"
        case .household: return "Бытовое"
        case .other:     return "Другое"
        }
    }

    var localizedTitle: String { NSLocalizedString(key, comment: "categories") }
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

    /// ItemCategory.rawValue. "none" = не указана.
    var category: String = ItemCategory.none.rawValue

    var isPurchased: Bool
    var createdAt: Date
    var purchasedAt: Date?

    /// Время локального напоминания «купить». Nil = напоминания нет.
    var reminderAt: Date?

    init(
        name: String,
        weight: Double? = nil,
        unit: Unit? = nil,
        price: Double? = nil,
        category: String = ItemCategory.none.rawValue
    ) {
        self.id = UUID()
        self.name = name
        self.weight = weight
        self.unit = unit
        self.price = price
        self.category = category
        self.isPurchased = false
        self.createdAt = .now
        self.purchasedAt = nil
    }

    var categoryTitle: String {
        ItemCategory(rawValue: category)?.localizedTitle ?? ItemCategory.other.localizedTitle
    }

    /// Порядок категории для сортировки (по порядку ItemCategory.allCases).
    var categoryOrder: Int {
        guard let cat = ItemCategory(rawValue: category),
              let idx = ItemCategory.allCases.firstIndex(of: cat) else { return 99 }
        return idx
    }

    /// Подпись под названием: "1,2 кг · 2 шт". Пустая строка, если ничего не указано.
    var subtitle: String {
        if let weight, let unit {
            return Self.formatNumber(weight) + " " + unit.localizedTitle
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

/// Снимок удалённой позиции для восстановления через «Отменить».
struct DeletedSnapshot {
    let name: String
    let category: String
    let weight: Double?
    let unit: Unit?
    let price: Double?
    let isPurchased: Bool
    let createdAt: Date
    let purchasedAt: Date?
    let reminderAt: Date?

    static func from(_ item: ShoppingItem) -> DeletedSnapshot {
        DeletedSnapshot(
            name: item.name,
            category: item.category,
            weight: item.weight,
            unit: item.unit,
            price: item.price,
            isPurchased: item.isPurchased,
            createdAt: item.createdAt,
            purchasedAt: item.purchasedAt,
            reminderAt: item.reminderAt
        )
    }

    func restore() -> ShoppingItem {
        let item = ShoppingItem(
            name: name,
            weight: weight,
            unit: unit,
            price: price,
            category: category
        )
        item.isPurchased = isPurchased
        item.createdAt = createdAt
        item.purchasedAt = purchasedAt
        item.reminderAt = reminderAt
        return item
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
