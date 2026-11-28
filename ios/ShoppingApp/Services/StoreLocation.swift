import CoreLocation

/// Координаты «магазина» — в демо фиксированные (ТЦ nearby), в проде —
/// выбор из карты. Хранятся в UserDefaults, чтобы их видел и UI, и сервис.
enum StoreLocation {
    static let defaultsKey = "storeCoord"
    static let latitudeKey = "storeLat"
    static let longitudeKey = "storeLng"

    static var enabled: Bool {
        UserDefaults.standard.bool(forKey: defaultsKey)
    }

    static var coordinate: CLLocationCoordinate2D {
        CLLocationCoordinate2D(
            latitude: UserDefaults.standard.double(forKey: latitudeKey),
            longitude: UserDefaults.standard.double(forKey: longitudeKey)
        )
    }

    /// Демо-точка: ТЦ «Рига» (Колпино) — произвольная, для показа механизма.
    static func enableDemo() {
        let d = UserDefaults.standard
        d.set(true, forKey: defaultsKey)
        d.set(59.7557, forKey: latitudeKey)
        d.set(30.5883, forKey: longitudeKey)
    }

    static func disable() {
        UserDefaults.standard.set(false, forKey: defaultsKey)
    }
}

/// Запрос разрешения на геолокацию (менеджер живёт статически —
/// делегат системному алерту не нужен, ответ уходит в службу).
enum LocationAccess {
    static let manager = CLLocationManager()
    static func request() { manager.requestWhenInUseAuthorization() }
}
