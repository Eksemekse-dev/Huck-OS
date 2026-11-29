import CoreBluetooth

/// Reads the keyboard mode log from a hub that is blinking green.
final class LogReader: NSObject, ObservableObject, CBCentralManagerDelegate, CBPeripheralDelegate {
    @Published var status = ""
    @Published var text = ""
    @Published var busy = false

    private let pybricksService = CBUUID(string: "C5F50001-8280-46DA-89F4-6D8051E4AEEF")
    private let logService = CBUUID(string: "8E3F0001-5A1C-4B7E-9D2A-48756B4F5300")
    private let logCharacteristic = CBUUID(string: "8E3F0002-5A1C-4B7E-9D2A-48756B4F5300")

    private var central: CBCentralManager?
    private var peripheral: CBPeripheral?
    private var lines: [String] = []
    private var watchdog: Timer?

    func start() {
        busy = true
        text = ""
        lines = []
        status = "Szukam huba (ma migać na zielono)…"
        central = CBCentralManager(delegate: self, queue: .main)
        restartWatchdog()
    }

    private func restartWatchdog() {
        watchdog?.invalidate()
        watchdog = Timer.scheduledTimer(withTimeInterval: 20, repeats: false) { [weak self] _ in
            self?.finish("Brak odpowiedzi od huba")
        }
    }

    private func finish(_ message: String) {
        guard busy else { return }
        busy = false
        status = message
        watchdog?.invalidate()
        if !lines.isEmpty {
            text = "czas zdarzenie status dl a b c\n" + lines.joined(separator: "\n")
        }
        central?.stopScan()
        if let peripheral { central?.cancelPeripheralConnection(peripheral) }
        peripheral = nil
        central = nil
    }

    func centralManagerDidUpdateState(_ central: CBCentralManager) {
        switch central.state {
        case .poweredOn: central.scanForPeripherals(withServices: [pybricksService])
        case .poweredOff: finish("Włącz Bluetooth")
        case .unauthorized: finish("Zezwól aplikacji na Bluetooth")
        default: break
        }
    }

    func centralManager(_ central: CBCentralManager, didDiscover found: CBPeripheral,
                        advertisementData: [String: Any], rssi: NSNumber) {
        guard peripheral == nil else { return }
        peripheral = found
        found.delegate = self
        central.stopScan()
        central.connect(found)
        restartWatchdog()
    }

    func centralManager(_ central: CBCentralManager, didConnect found: CBPeripheral) {
        status = "Połączono, czytam log…"
        found.discoverServices([logService])
    }

    func centralManager(_ central: CBCentralManager, didFailToConnect found: CBPeripheral, error: Error?) {
        finish("Nie udało się połączyć")
    }

    func centralManager(_ central: CBCentralManager, didDisconnectPeripheral found: CBPeripheral, error: Error?) {
        finish("Hub się rozłączył")
    }

    func peripheral(_ found: CBPeripheral, didDiscoverServices error: Error?) {
        guard let service = found.services?.first(where: { $0.uuid == logService }) else {
            return finish("Ten hub nie ma logu. Wgraj najnowszy firmware.")
        }
        found.discoverCharacteristics([logCharacteristic], for: service)
    }

    func peripheral(_ found: CBPeripheral, didDiscoverCharacteristicsFor service: CBService, error: Error?) {
        guard let characteristic = service.characteristics?.first else { return finish("Brak logu") }
        // Writing rewinds the log to the oldest entry.
        found.writeValue(Data([0]), for: characteristic, type: .withResponse)
    }

    func peripheral(_ found: CBPeripheral, didWriteValueFor characteristic: CBCharacteristic, error: Error?) {
        if error != nil { return finish("Błąd zapisu") }
        found.readValue(for: characteristic)
    }

    func peripheral(_ found: CBPeripheral, didUpdateValueFor characteristic: CBCharacteristic, error: Error?) {
        guard error == nil, let data = characteristic.value else { return finish("Błąd odczytu") }
        if data.count < 12 {
            return finish(lines.isEmpty ? "Log jest pusty" : "Odczytano wpisów: \(lines.count)")
        }
        let b = [UInt8](data)
        func word(_ i: Int) -> Int { Int(b[i]) | Int(b[i + 1]) << 8 }
        lines.append(String(format: "%d %04X %02X %d %04X %04X %04X",
                            word(0), word(2), Int(b[4]), Int(b[5]), word(6), word(8), word(10)))
        restartWatchdog()
        found.readValue(for: characteristic)
    }
}
