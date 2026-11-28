import SwiftUI
import WidgetKit
import ActivityKit

// MARK: — Виджет «Осталось купить»

struct CountEntry: TimelineEntry {
    let date: Date
    let snapshot: WidgetSnapshot?
}

struct CountProvider: TimelineProvider {
    func placeholder(in context: Context) -> CountEntry {
        CountEntry(date: .now,
                   snapshot: WidgetSnapshot(toBuyNames: ["Молоко", "Хлеб"],
                                           remaining: 2, bought: 1,
                                           updatedAt: .now))
    }

    func getSnapshot(in context: Context,
                     completion: @escaping (CountEntry) -> Void) {
        completion(CountEntry(date: .now, snapshot: SnapshotStore.read()))
    }

    func getTimeline(in context: Context,
                     completion: @escaping (Timeline<CountEntry>) -> Void) {
        let entry = CountEntry(date: .now, snapshot: SnapshotStore.read())
        completion(Timeline(entries: [entry],
                            policy: .after(.now.addingTimeInterval(3600))))
    }
}

struct ShoppingWidgetView: View {
    @Environment(\.widgetFamily) private var family
    let entry: CountEntry

    private var remaining: Int { entry.snapshot?.remaining ?? 0 }
    private var bought: Int { entry.snapshot?.bought ?? 0 }
    private var names: [String] { entry.snapshot?.toBuyNames ?? [] }

    var body: some View {
        Group {
            switch family {
            case .systemMedium:
                VStack(alignment: .leading, spacing: 4) {
                    Text("Осталось купить: \(remaining)").font(.headline)
                    ForEach(Array(names.prefix(5)), id: \.self) { name in
                        Text(name).font(.caption).lineLimit(1)
                    }
                    if bought > 0 {
                        Text("Куплено: \(bought)")
                            .font(.caption2).foregroundStyle(.secondary)
                    }
                    Spacer(minLength: 0)
                }
            case .accessoryRectangular:
                VStack(alignment: .leading, spacing: 2) {
                    Text("Покупки").font(.caption2).foregroundStyle(.secondary)
                    Text("\(remaining)").font(.title.bold())
                }
            default: // systemSmall
                VStack(alignment: .leading, spacing: 2) {
                    Text("\(remaining)")
                        .font(.system(size: 36, weight: .bold))
                    Text("Осталось купить")
                        .font(.caption).foregroundStyle(.secondary)
                }
            }
        }
        .containerBackground(.fill.tertiary, for: .widget)
    }
}

struct ShoppingListWidget: Widget {
    let kind = "ShoppingList"
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: kind, provider: CountProvider()) { entry in
            ShoppingWidgetView(entry: entry)
        }
        .configurationDisplayName("Список покупок")
        .description("Сколько позиций осталось купить")
        .supportedFamilies([.systemSmall, .systemMedium, .accessoryRectangular])
    }
}

// MARK: — Live Activity «Покупки: 5 из 12»

struct ShopLiveActivity: Widget {
    var body: some WidgetConfiguration {
        ActivityConfiguration(for: ShopActivityAttributes.self) { context in
            VStack(spacing: 8) {
                HStack {
                    Image(systemName: "cart")
                    Text("Покупки: \(context.state.bought) из \(context.state.total)")
                        .font(.headline)
                    Spacer()
                    Text("\(context.state.bought)/\(context.state.total)")
                        .monospacedDigit()
                }
                ProgressView(value: Double(context.state.bought),
                             total: Double(max(context.state.total, 1)))
            }
            .padding()
        } dynamicIsland: { context in
            DynamicIsland {
                DynamicIslandExpandedRegion(.center) {
                    Text("Покупки: \(context.state.bought) из \(context.state.total)")
                        .font(.headline)
                }
            } compactLeading: {
                Image(systemName: "cart")
            } compactTrailing: {
                Text("\(context.state.bought)/\(context.state.total)")
            } minimal: {
                Image(systemName: "cart")
            }
        }
    }
}

// MARK: — Точка входа расширения

@main
struct ShoppingWidgetBundle: WidgetBundle {
    var body: some Widget {
        ShoppingListWidget()
        ShopLiveActivity()
    }
}
