import SwiftUI
import SwiftData

/// Экран редактирования позиции: те же поля, что при добавлении,
/// плюс удаление. Открывается тапом по строке списка.
struct EditItemView: View {
    let item: ShoppingItem

    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var context

    @State private var name = ""
    @State private var weight = ""
    @State private var unit: Unit = .kilogram
    @State private var hasWeight = false
    @State private var price = ""

    init(item: ShoppingItem) {
        self.item = item
        _name = State(initialValue: item.name)
        _weight = State(initialValue: item.weight.map(ShoppingItem.formatNumber) ?? "")
        _unit = State(initialValue: item.unit ?? .kilogram)
        _hasWeight = State(initialValue: item.weight != nil)
        _price = State(initialValue: item.price.map(ShoppingItem.formatNumber) ?? "")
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
                        TextField("Например: 1,2", text: $weight)
                            .keyboardType(.decimalPad)
                            .accessibilityIdentifier("weightField")
                        Picker("Единица", selection: $unit) {
                            ForEach(Unit.allCases, id: \.self) { unit in
                                Text(unit.rawValue).tag(unit)
                            }
                        }
                    }
                } header: {
                    Text("Вес / количество — необязательно")
                }

                Section("Цена — необязательно") {
                    TextField("Например: 89", text: $price)
                        .keyboardType(.decimalPad)
                        .accessibilityIdentifier("priceField")
                }

                Section {
                    Button("Удалить позицию", role: .destructive) { delete() }
                }
            }
            .navigationTitle("Редактирование")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Отмена") { dismiss() }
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
        item.weight = hasWeight ? Self.parseNumber(weight) : nil
        item.unit = hasWeight ? unit : nil
        item.price = Self.parseNumber(price)
        try? context.save()
        return true
    }

    private func save() {
        guard apply() else { return }
        dismiss()
    }

    private func delete() {
        context.delete(item)
        try? context.save()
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
