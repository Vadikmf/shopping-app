import SwiftUI
import SwiftData

struct ContentView: View {
    @Environment(\.modelContext) private var context

    // Блок 1 — что нужно купить.
    @Query(
        filter: #Predicate<ShoppingItem> { !$0.isPurchased },
        sort: [SortDescriptor(\.createdAt)]
    )
    private var toBuy: [ShoppingItem]

    // Блок 2 — что уже куплено (попадает сюда из блока 1).
    @Query(
        filter: #Predicate<ShoppingItem> { $0.isPurchased },
        sort: [SortDescriptor(\.purchasedAt, order: .reverse)]
    )
    private var bought: [ShoppingItem]

    @State private var showingAdd = false
    @State private var editingItem: ShoppingItem?

    var body: some View {
        TabView {
            buyTab
                .tabItem { Label("Купить", systemImage: "cart") }
                .badge(toBuy.count)

            boughtTab
                .tabItem { Label("Куплено", systemImage: "checkmark.circle") }
                .badge(bought.count)
        }
        .sheet(isPresented: $showingAdd) {
            AddItemView()
        }
        .sheet(item: $editingItem) { item in
            EditItemView(item: item)
        }
    }

    // Вкладка 1 — позиции, которые ещё нужно купить.
    private var buyTab: some View {
        NavigationStack {
            List {
                Section {
                    ForEach(toBuy) { item in
                        ItemRowView(
                            item: item,
                            onToggle: { toggle(item) },
                            onEdit: { editingItem = item }
                        )
                            .swipeActions(edge: .trailing) {
                                Button("Куплено") { toggle(item) }
                                    .tint(.green)
                            }
                    }
                    if toBuy.isEmpty {
                        ContentUnavailableView(
                            "Покупать нечего",
                            systemImage: "cart",
                            description: Text("Нажмите «+», чтобы добавить позицию.")
                        )
                    }
                } footer: {
                    if !toBuy.isEmpty {
                        Text("Предполагаемая сумма: \(totalText)")
                    }
                }
            }
            .navigationTitle("Купить")
            .toolbar { addButton }
        }
    }

    // Вкладка 2 — уже купленные позиции.
    private var boughtTab: some View {
        NavigationStack {
            List {
                ForEach(bought) { item in
                    ItemRowView(
                        item: item,
                        onToggle: { toggle(item) },
                        onEdit: { editingItem = item }
                    )
                        .swipeActions(edge: .trailing) {
                            Button("Вернуть") { toggle(item) }
                                .tint(.orange)
                        }
                }
                if bought.isEmpty {
                    ContentUnavailableView(
                        "Пусто",
                        systemImage: "checkmark.circle",
                        description: Text("Отметьте позицию кружком — она попадёт сюда.")
                    )
                }
            }
            .navigationTitle("Куплено")
            .toolbar { addButton }
        }
    }

    // Блок 3 — добавление позиции вручную (доступно с обеих вкладок).
    private var addButton: some ToolbarContent {
        ToolbarItem(placement: .primaryAction) {
            Button {
                showingAdd = true
            } label: {
                Image(systemName: "plus")
            }
            .accessibilityIdentifier("add")
        }
    }

    /// Перенос позиции между «Купить» и «Куплено».
    private func toggle(_ item: ShoppingItem) {
        item.isPurchased.toggle()
        item.purchasedAt = item.isPurchased ? .now : nil
        try? context.save()
    }

    /// Сумма только тех позиций «Купить», у которых указана цена.
    private var totalText: String {
        let total = toBuy.reduce(0) { $0 + ($1.price ?? 0) }
        return total.currencyText ?? "—"
    }
}

#Preview {
    ContentView()
        .modelContainer(for: ShoppingItem.self, inMemory: true)
}
