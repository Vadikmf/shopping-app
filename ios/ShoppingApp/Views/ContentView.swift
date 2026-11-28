import SwiftUI
import SwiftData
import ActivityKit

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
    @State private var searchText = ""
    @State private var deletedSnapshot: DeletedSnapshot?
    @State private var undoToken: Int = 0
    @State private var liveStarted = false
    @State private var showingPaywall = false
    @StateObject private var purchase = PurchaseManager()
    @AppStorage("sortKey") private var sortKey = "date"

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
            EditItemView(item: item, onDeleted: { snapshot in
                deletedSnapshot = snapshot
                undoToken += 1
            })
        }
        .sheet(isPresented: $showingPaywall) {
            PaywallView()
                .environmentObject(purchase)
        }
        .overlay(alignment: .bottom) { undoToast }
        .preferredColorScheme(forcedScheme)
        .onAppear {
            // После рестарта приложения активность могла пережить процесс —
            // иначе кнопка покажет «play» и создаст дубль.
            liveStarted = !Activity<ShopActivityAttributes>.activities.isEmpty
        }
        .task(id: undoToken) {
            //Snackbar живёт 6 секунд, потом исчезает.
            guard undoToken > 0 else { return }
            try? await Task.sleep(for: .seconds(6))
            if !Task.isCancelled { deletedSnapshot = nil }
        }
    }

    /// Тесты и будущие Store-скриншоты пинуют тему аргументом запуска:
    /// -AppleInterfaceStyle на iOS 18 симуляторе не применяется.
    private var forcedScheme: ColorScheme? {
        if CommandLine.arguments.contains("-ForceDark") { return .dark }
        if CommandLine.arguments.contains("-ForceLight") { return .light }
        return nil
    }

    /// Сниackbar «Позиция удалена» с кнопкой «Отменить».
    @ViewBuilder
    private var undoToast: some View {
        if let snapshot = deletedSnapshot {
            HStack(spacing: 10) {
                Text("Позиция удалена")
                Button("Отменить") {
                    deletedSnapshot = nil
                    context.insert(snapshot.restore())
                    try? context.save()
                    ListSync.sync(context: context)
                    refreshLiveActivity()
                }
                .buttonStyle(.borderless)
                .accessibilityIdentifier("undoButton")
            }
            .font(.footnote)
            .padding(.horizontal, 16)
            .padding(.vertical, 11)
            .background(.regularMaterial, in: Capsule())
            .shadow(color: .black.opacity(0.15), radius: 8, y: 2)
            .padding(.bottom, 76)
        }
    }

    // Вкладка 1 — позиции, которые ещё нужно купить.
    private var buyTab: some View {
        NavigationStack {
            List {
                Section {
                    ForEach(displayBuy) { item in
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
                    if displayBuy.isEmpty {
                        ContentUnavailableView(
                            "Покупать нечего",
                            systemImage: "cart",
                            description: Text("Нажмите «+», чтобы добавить позицию.")
                        )
                    }
                } footer: {
                    if !displayBuy.isEmpty {
                        Text("Предполагаемая сумма: \(totalText)")
                    }
                }
            }
            .navigationTitle("Купить")
            .searchable(
                text: $searchText,
                placement: .navigationBarDrawer(displayMode: .always),
                prompt: "Поиск"
            )
            .toolbar {
                addButton
                // На iPhone третий отдельный primaryAction SwiftUI теряет —
                // держим liveAct и сортировку в одном ToolbarItem.
                ToolbarItem(placement: .primaryAction) {
                    HStack(spacing: 14) {
                        proInline
                        liveActInline
                        sortMenu
                    }
                }
            }
        }
    }

    /// Меню порядка сортировки списка «Купить».
    private var sortMenu: some View {
        Menu {
            Picker("Сортировка", selection: $sortKey) {
                Text("По дате добавления").tag("date")
                Text("По цене").tag("price")
                Text("По категории").tag("category")
                Text("По названию").tag("name")
            }
            .pickerStyle(.inline)
        } label: {
            Image(systemName: "arrow.up.arrow.down")
        }
        .accessibilityIdentifier("sortMenu")
    }

    /// Список «Купить» с учётом поиска и выбранной сортировки.
    private var displayBuy: [ShoppingItem] {
        let query = searchText.trimmingCharacters(in: .whitespaces)
        let base = query.isEmpty
            ? toBuy
            : toBuy.filter { $0.name.localizedCaseInsensitiveContains(query) }
        switch sortKey {
        case "price":
            return base.sorted { a, b in
                switch (a.price, b.price) {
                case let (x?, y?): return x < y
                case (_?, nil): return true
                case (nil, _?): return false
                default: return a.createdAt < b.createdAt
                }
            }
        case "category":
            return base.sorted { a, b in
                a.categoryOrder == b.categoryOrder
                    ? a.createdAt < b.createdAt
                    : a.categoryOrder < b.categoryOrder
            }
        case "name":
            return base.sorted {
                $0.name.localizedStandardCompare($1.name) == .orderedAscending
            }
        default:
            return base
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
        ListSync.sync(context: context)
        refreshLiveActivity()
    }

    // MARK: — Pro (StoreKit 2, разовая покупка)

    private var proInline: some View {
        Button { showingPaywall = true } label: {
            Image(systemName: purchase.isPro ? "crown.fill" : "crown")
        }
        .accessibilityIdentifier("proButton")
    }

    // MARK: — Live Activity «Покупки: N из M»

    private var liveActInline: some View {
        Button { toggleLiveActivity() } label: {
            Image(systemName: liveStarted ? "stop.circle" : "play.circle")
        }
        .accessibilityIdentifier("liveAct")
    }

    private var liveState: ShopActivityAttributes.ContentState {
        ShopActivityAttributes.ContentState(
            bought: bought.count, total: toBuy.count + bought.count)
    }

    private func toggleLiveActivity() {
        if !liveStarted {
            guard ActivityAuthorizationInfo().areActivitiesEnabled else { return }
            let state = liveState
            Task {
                _ = try? await Activity<ShopActivityAttributes>.request(
                    attributes: ShopActivityAttributes(title: "Покупки"),
                    contentState: state,
                    pushType: nil)
                await MainActor.run { liveStarted = true }
            }
        } else {
            Task {
                for activity in Activity<ShopActivityAttributes>.activities {
                    await activity.end(using: nil, dismissalPolicy: .immediate)
                }
                await MainActor.run { liveStarted = false }
            }
        }
    }

    private func refreshLiveActivity() {
        let state = liveState
        Task {
            for activity in Activity<ShopActivityAttributes>.activities {
                await activity.update(using: state)
            }
        }
    }

    /// Сумма только тех позиций «Купить», у которых указана цена.
    private var totalText: String {
        let total = displayBuy.reduce(0) { $0 + ($1.price ?? 0) }
        return total.currencyText ?? "—"
    }
}

#Preview {
    ContentView()
        .modelContainer(for: ShoppingItem.self, inMemory: true)
}
