import SwiftUI
import StoreKit

/// Экран «Покупки Pro»: состав Pro и кнопка разовой покупки (StoreKit 2).
/// Цена приходит из App Store (Product.displayPrice); без продукта кнопка
/// заблокирована — цену не выдумываем.
struct PaywallView: View {
    @EnvironmentObject private var purchase: PurchaseManager
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                List {
                    Section {
                        feature("Несколько списков")
                        feature("Синхронизация iCloud")
                        feature("Виджет и Live Activity")
                    } header: {
                        Text("Разовая покупка — навсегда")
                    }
                }

                VStack(spacing: 10) {
                    if purchase.isPro {
                        Label("Pro активен — все функции открыты",
                              systemImage: "checkmark.circle.fill")
                            .font(.subheadline)
                            .foregroundStyle(.green)
                            .accessibilityIdentifier("proActive")
                    } else {
                        Button {
                            Task {
                                if await purchase.purchase() {
                                    // успех показан выше — кнопка сама сменится
                                }
                            }
                        } label: {
                            Text(purchase.priceText
                                 ?? "Оформить покупку")
                                .font(.headline)
                                .frame(maxWidth: .infinity)
                        }
                        .buttonStyle(.borderedProminent)
                        .disabled(purchase.priceText == nil || purchase.busy)
                        .accessibilityIdentifier("paywallBuy")

                        Button("Восстановить покупки") {
                            Task { await purchase.restore() }
                        }
                        .font(.footnote)
                        .accessibilityIdentifier("paywallRestore")

                        if purchase.priceText == nil {
                            Text("load: " + (purchase.lastLoadError ?? "no products"))
                                .font(.caption2)
                                .foregroundStyle(.secondary)
                                .accessibilityIdentifier("paywallErr")
                        }
                    }
                }
                .padding()
            }
            .navigationTitle("Покупки Pro")
            .navigationBarTitleDisplayMode(.inline)
            .onAppear {
                // продукт мог не отдаться на раннем старте приложения —
                // повторяем запрос при каждом открытии paywall
                if purchase.product == nil && !purchase.mockMode {
                    Task { await purchase.load() }
                }
            }
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Готово") { dismiss() }
                }
            }
        }
    }

    private func feature(_ title: String) -> some View {
        Label {
            Text(title)
        } icon: {
            Image(systemName: "checkmark.circle.fill")
                .foregroundStyle(.green)
        }
    }
}

#Preview {
    PaywallView()
        .environmentObject(PurchaseManager())
}
