import SwiftUI
import SwiftData

/// Экран редактирования позиции: те же поля, что при добавлении,
/// плюс удаление. Открывается тапом по строке списка.
struct EditItemView: View {
    let item: ShoppingItem
    private var onDeleted: ((DeletedSnapshot) -> Void)?

    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss

    @State private var name = ""
    @State private var weight = ""
    @State private var qty = 1
    @State private var unit: Unit = .kilogram
    @State private var hasWeight = false
    @State private var category = ItemCategory.none.rawValue
    @State private var price = ""
    @State private var hasReminder = false
    @State private var reminderDate = Date().addingTimeInterval(3600)
    @State private var geoReminder = false

    init(item: ShoppingItem, onDeleted: ((DeletedSnapshot) -> Void)? = nil) {
        self.item = item
        self.onDeleted = onDeleted
        _name = State(initialValue: item.name)
        _weight = State(initialValue: item.weight.map(ShoppingItem.formatNumber) ?? "")
        _qty = State(initialValue: item.weight.map { max(1, Int($0)) } ?? 1)
        _unit = State(initialValue: item.unit ?? .kilogram)
        _hasWeight = State(initialValue: item.weight != nil)
        _category = State(initialValue: item.category)
        _price = State(initialValue: item.price.map(ShoppingItem.formatNumber) ?? "")
        _hasReminder = State(initialValue: item.reminderAt != nil)
        _reminderDate = State(initialValue: item.reminderAt ?? Date().addingTimeInterval(3600))
        _geoReminder = State(initialValue: StoreLocation.enabled)
    }

    var body: some View {
        NavigationStack {
            Form {
                Section("Наименование") {
                    TextField("Например: Молоко", text: $name)
                        .accessibilityIdentifier("nameField")
                }

                Section {
                    Toggle("Указать вес / количество", isOn: $hasWeight.animation())
                        .accessibilityIdentifier("weightToggle")
                    if hasWeight {
                        if unit.isCount {
                            HStack {
                                Text("Количество")
                                Spacer()
                                Button {
                                    if qty > 1 { qty -= 1 }
                                } label: {
                                    Image(systemName: "minus.circle.fill")
                                        .font(.title3)
                                }
                                .buttonStyle(.borderless)
                                .disabled(qty <= 1)
                                .accessibilityIdentifier("qtyMinus")
                                Text("\(qty)")
                                    .font(.body.monospacedDigit())
                                    .frame(minWidth: 34, alignment: .center)
                                    .accessibilityIdentifier("qtyValue")
                                Button {
                                    qty += 1
                                } label: {
                                    Image(systemName: "plus.circle.fill")
                                        .font(.title3)
                                }
                                .buttonStyle(.borderless)
                                .accessibilityIdentifier("qtyPlus")
                            }
                        } else {
                            TextField("Например: 1,2", text: $weight)
                                .keyboardType(.decimalPad)
                                .accessibilityIdentifier("weightField")
                        }
                        Picker("Единица", selection: $unit) {
                            ForEach(Unit.allCases, id: \.self) { unit in
                                Text(LocalizedStringKey(unit.rawValue)).tag(unit)
                            }
                        }
                    }
                } header: {
                    Text("Вес / количество — необязательно")
                }

                Section("Категория — необязательно") {
                    Picker("Категория", selection: $category) {
                        ForEach(ItemCategory.allCases, id: \.self) { cat in
                            Text(LocalizedStringKey(cat.key)).tag(cat.rawValue)
                        }
                    }
                }

                Section("Цена — необязательно") {
                    TextField("Например: 89", text: $price)
                        .keyboardType(.decimalPad)
                        .accessibilityIdentifier("priceField")
                }

                Section("Напоминание — необязательно") {
                    Toggle("Напомнить", isOn: $hasReminder.animation())
                        .accessibilityIdentifier("reminderToggle")
                        .onChange(of: hasReminder) { _, on in
                            if on { Reminders.requestAccess() }
                        }
                    if hasReminder {
                        DatePicker(
                            "Время", selection: $reminderDate,
                            in: Date.now...Date.now.addingTimeInterval(60 * 60 * 24 * 30)
                        )
                        .accessibilityIdentifier("reminderDate")
                    }
                    Toggle("Рядом с магазином", isOn: $geoReminder)
                        .accessibilityIdentifier("geoToggle")
                        .onChange(of: geoReminder) { _, on in
                            if on {
                                StoreLocation.enableDemo()
                                LocationAccess.request()
                            } else {
                                StoreLocation.disable()
                            }
                        }
                }

                Section {
                    Button("Удалить позицию", role: .destructive) { delete() }
                        .accessibilityIdentifier("deleteButton")
                }
            }
            .navigationTitle("Редактирование")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Отмена") { dismiss() }
                        .accessibilityIdentifier("cancel")
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Сохранить") { save() }
                        .accessibilityIdentifier("save")
                        .disabled(name.trimmingCharacters(in: .whitespaces).isEmpty)
                }
            }
        }
    }

    /// Переносит поля формы в модель. False, если наименование пусто.
    @discardableResult
    private func apply() -> Bool {
        let trimmed = name.trimmingCharacters(in: .whitespaces)
        guard !trimmed.isEmpty else { return false }
        item.name = trimmed
        item.weight = hasWeight
            ? (unit.isCount ? Double(qty) : Self.parseNumber(weight))
            : nil
        item.unit = hasWeight ? unit : nil
        item.price = Self.parseNumber(price)
        item.category = category
        item.reminderAt = hasReminder ? reminderDate : nil
        try? context.save()
        Reminders.cancel(name: item.name)
        if hasReminder {
            Reminders.schedule(name: item.name, at: reminderDate)
        }
        if geoReminder {
            Reminders.scheduleGeo(name: item.name)
        }
        ListSync.sync(context: context)
        return true
    }

    private func save() {
        guard apply() else { return }
        dismiss()
    }

    private func delete() {
        let snapshot = DeletedSnapshot.from(item)
        Reminders.cancel(name: item.name)
        context.delete(item)
        try? context.save()
        ListSync.sync(context: context)
        onDeleted?(snapshot)
        dismiss()
    }

    /// Принимает и «1,2», и «1.2», и «1 2».
    private static func parseNumber(_ s: String) -> Double? {
        let cleaned = s
            .replacingOccurrences(of: " ", with: "")
            .replacingOccurrences(of: ",", with: ".")
        return Double(cleaned)
    }
}

#Preview {
    let container = try! ModelContainer(
        for: ShoppingItem.self,
        configurations: ModelConfiguration(isStoredInMemoryOnly: true)
    )
    let sample = ShoppingItem(name: "Молоко", weight: 1, unit: .liter, price: 89)
    container.mainContext.insert(sample)
    return EditItemView(item: sample)
        .modelContainer(container)
}
