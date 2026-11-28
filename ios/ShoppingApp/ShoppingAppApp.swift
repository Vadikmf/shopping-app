import SwiftUI
import SwiftData

@main
struct ShoppingAppApp: App {
    var body: some Scene {
        WindowGroup {
            ContentView()
        }
        .modelContainer(for: ShoppingItem.self)
    }
}
