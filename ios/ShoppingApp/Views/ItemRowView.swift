import SwiftUI

/// Строка списка: кружок-чекбокс, название, вес/количество, цена.
/// Тап по кружку — «куплено/вернуть», тап по остальной строке — редактирование.
struct ItemRowView: View {
    let item: ShoppingItem
    let onToggle: () -> Void
    var onEdit: () -> Void = {}

    var body: some View {
        HStack(spacing: 12) {
            Button(action: onToggle) {
                Image(systemName: item.isPurchased ? "checkmark.circle.fill" : "circle")
                    .font(.system(size: 22))
                    .foregroundStyle(
                        item.isPurchased
                            ? Color.green
                            : Color(.systemGray3)
                    )
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("toggle")

            VStack(alignment: .leading, spacing: 2) {
                Text(item.name)
                    .strikethrough(item.isPurchased, color: .secondary)
                    .foregroundStyle(item.isPurchased ? Color.secondary : Color.primary)
                if !item.subtitle.isEmpty {
                    Text(item.subtitle)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }

            Spacer(minLength: 8)

            if let price = item.priceText {
                Text(price)
                    .font(.subheadline.weight(.semibold))
            }
        }
        .padding(.vertical, 2)
        .contentShape(Rectangle())
        .onTapGesture(perform: onEdit)
    }
}
