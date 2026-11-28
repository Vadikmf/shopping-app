import Foundation
import SwiftData
import WidgetKit

/// Снимок списка для виджета: виджет — отдельный процесс, он читает этот
/// JSON из App Group контейнера; приложение пишет его при каждом изменении.
struct WidgetSnapshot: Codable {
    var toBuyNames: [String]
    var remaining: Int
    var bought: Int
    var updatedAt: Date
}

enum AppGroup {
    static let identifier = "group.com.example.shoppingapp"
}

enum SnapshotStore {
    private static var fileURL: URL? {
        FileManager.default
            .containerURL(forSecurityApplicationGroupIdentifier: AppGroup.identifier)?
            .appendingPathComponent("snapshot.json")
    }

    static func write(_ snapshot: WidgetSnapshot) {
        guard let url = fileURL,
              let data = try? JSONEncoder().encode(snapshot) else { return }
        try? data.write(to: url, options: .atomic)
    }

    static func read() -> WidgetSnapshot? {
        guard let url = fileURL,
              let data = try? Data(contentsOf: url) else { return nil }
        return try? JSONDecoder().decode(WidgetSnapshot.self, from: data)
    }
}

/// Единая точка «данные изменились»: обновляет снимок для виджета,
/// перезагружает его таймлайн.
enum ListSync {
    static func sync(context: ModelContext) {
        let all = (try? context.fetch(FetchDescriptor<ShoppingItem>())) ?? []
        let toBuy = all.filter { !$0.isPurchased }
            .sorted { $0.createdAt < $1.createdAt }
        let snapshot = WidgetSnapshot(
            toBuyNames: toBuy.map(\.name),
            remaining: toBuy.count,
            bought: all.filter { $0.isPurchased }.count,
            updatedAt: .now
        )
        SnapshotStore.write(snapshot)
        WidgetCenter.shared.reloadAllTimelines()
    }
}
