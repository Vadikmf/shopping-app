import SwiftUI
import SwiftData

/// Форма добавления позиции: название обязательно,
/// вес/количество и цена — по желанию.
struct AddItemView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var context

    @State private var name = ""
    @State private var weight = ""
    @State private var unit: Unit = .kilogram
    @State private var hasWeight = false
    @State private var price = ""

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
            }
            .navigationTitle("Новая позиция")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Отмена") { dismiss() }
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
        let item = ShoppingItem(
            name: name.trimmingCharacters(in: .whitespaces),
            weight: hasWeight ? Self.parseNumber(weight) : nil,
            unit: hasWeight ? unit : nil,
            price: Self.parseNumber(price)
        )
        context.insert(item)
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
    AddItemView()
        .modelContainer(for: ShoppingItem.self, inMemory: true)
}
