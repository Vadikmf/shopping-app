import SwiftUI
import SwiftData

@main
struct ShoppingAppApp: App {
    init() {
        // Тестам и генерации Store-скриншотов нужен чистый стор:
        // аргумент запуска -ResetStore чистит контейнер SwiftData.
        if CommandLine.arguments.contains("-ResetStore") {
            let fm = FileManager.default
            var dirs: [URL] = []
            if let base = fm.urls(for: .applicationSupportDirectory,
                                  in: .userDomainMask).first {
                dirs.append(base)
                dirs.append(base.appendingPathComponent("Library/Application Support"))
            }
            for dir in dirs {
                let stores = dir.appendingPathComponent("default.store").path
                for suffix in ["", "-wal", "-shm", "-ctlg"] {
                    try? fm.removeItem(atPath: stores + suffix)
                }
            }
        }
    }

    var body: some Scene {
        WindowGroup {
            ContentView()
        }
        .modelContainer(for: ShoppingItem.self)
    }
}
