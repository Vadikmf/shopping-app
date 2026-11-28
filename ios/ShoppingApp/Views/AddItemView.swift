import SwiftUI
import SwiftData

/// Форма добавления позиции: название обязательно,
/// вес/количество и цена — по желанию.
struct AddItemView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var context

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
            }
            .navigationTitle("Новая позиция")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Отмена") { dismiss() }
                        .accessibilityIdentifier("cancel")
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Добавить") { save() }
                        .accessibilityIdentifier("save")
                        .disabled(name.trimmingCharacters(in: .whitespaces).isEmpty)
                }
            }
        }
    }

    private func save() {
        let trimmed = name.trimmingCharacters(in: .whitespaces)
        let newUnit = hasWeight ? unit : nil
        let newWeight = hasWeight
            ? (unit.isCount ? Double(qty) : Self.parseNumber(weight))
            : nil
        let newPrice = Self.parseNumber(price)

        // Повтор позиции = «+1» к количеству, а не новая строка.
        let all = (try? context.fetch(FetchDescriptor<ShoppingItem>())) ?? []
        if let existing = all.first(where: {
            !$0.isPurchased && $0.name.localizedCaseInsensitiveCompare(trimmed) == .orderedSame
        }) {
            existing.weight = (existing.weight ?? 0) + (newWeight ?? 1)
            if existing.unit == nil { existing.unit = newUnit ?? .piece }
            if existing.price == nil { existing.price = newPrice }
            if existing.category == ItemCategory.none.rawValue { existing.category = category }
        } else {
            context.insert(ShoppingItem(
                name: trimmed,
                weight: newWeight,
                unit: newUnit,
                price: newPrice,
                category: category
            ))
        }
        try? context.save()
        if hasReminder {
            Reminders.schedule(name: trimmed, at: reminderDate)
        }
        if geoReminder {
            Reminders.scheduleGeo(name: trimmed)
        }
        ListSync.sync(context: context)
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
    AddItemView()
        .modelContainer(for: ShoppingItem.self, inMemory: true)
}
