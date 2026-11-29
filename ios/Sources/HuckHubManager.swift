import CoreBluetooth
import Foundation

final class HuckHubManager: NSObject, ObservableObject, CBCentralManagerDelegate, CBPeripheralDelegate {
    enum ConnectionState: Equatable {
        case disconnected
        case scanning
        case connecting
        case ready
    }

    @Published var connectionState: ConnectionState = .disconnected
    @Published var statusMessage = "Rozłączono"
    @Published var hubName = "SPIKE Hub"
    @Published var selectedSlot = 0
    @Published var hubMode: UInt8 = 0
    @Published var usbConnected = false
    @Published var lastResult: UInt8 = 0
    @Published var lastSlot = 0
    @Published var maxScriptBytes = 383
    @Published var slots: [String] = Array(repeating: "", count: 5)
    @Published var busy = false

    private let pybricksService = CBUUID(string: "C5F50001-8280-46DA-89F4-6D8051E4AEEF")
    private let huckServiceUUID = CBUUID(string: "8E3F0001-5A1C-4B7E-9D2A-48756B4F5300")
    private let statusCharUUID = CBUUID(string: "8E3F0002-5A1C-4B7E-9D2A-48756B4F5300")
    private let controlCharUUID = CBUUID(string: "8E3F0003-5A1C-4B7E-9D2A-48756B4F5300")
    private let payloadCharUUID = CBUUID(string: "8E3F0004-5A1C-4B7E-9D2A-48756B4F5300")

    private var central: CBCentralManager?
    private var peripheral: CBPeripheral?
    private var statusChar: CBCharacteristic?
    private var controlChar: CBCharacteristic?
    private var payloadChar: CBCharacteristic?

    private var writeQueue: [(CBCharacteristic, Data)] = []
    private var isWriting = false
    private var onWriteQueueEmpty: (() -> Void)?
    private var syncQueue: [Int] = []
    private var readingSlot: Int?
    private var watchdog: Timer?
    private var statusPollTimer: Timer?

    var isConnected: Bool {
        connectionState == .ready
    }

    var modeDescription: String {
        switch hubMode {
        case 0: return "Bezczynny (białe)"
        case 1: return "Tryb aplikacji (zielone)"
        case 2: return "Klawiatura USB (czerwone)"
        default: return "Nieznany"
        }
    }

    var lastResultDescription: String {
        switch lastResult {
        case 0: return "Brak"
        case 1: return "Wysłano OK (Slot \(lastSlot + 1))"
        case 2: return "Przerwano (Slot \(lastSlot + 1))"
        case 3: return "Pusty skrypt (Slot \(lastSlot + 1))"
        default: return "Kod \(lastResult)"
        }
    }

    func connect() {
        disconnect()
        connectionState = .scanning
        statusMessage = "Szukam huba (ma migać na zielono)…"
        central = CBCentralManager(delegate: self, queue: .main)
        startWatchdog("Nie znaleziono huba. Przytrzymaj środkowy przycisk 2 s lub kliknij Bluetooth.")
    }

    func disconnect() {
        watchdog?.invalidate()
        statusPollTimer?.invalidate()
        writeQueue.removeAll()
        syncQueue.removeAll()
        isWriting = false
        onWriteQueueEmpty = nil
        readingSlot = nil
        busy = false

        central?.stopScan()
        if let peripheral {
            central?.cancelPeripheralConnection(peripheral)
        }
        peripheral = nil
        central = nil
        statusChar = nil
        controlChar = nil
        payloadChar = nil
        connectionState = .disconnected
        statusMessage = "Rozłączono"
    }

    func refreshStatus() {
        guard let peripheral, let statusChar else { return }
        peripheral.readValue(for: statusChar)
    }

    func selectSlotOnHub(_ slot: Int) {
        guard slot >= 0, slot < 5 else { return }
        selectedSlot = slot
        guard let controlChar, isConnected else { return }
        enqueueWrite(controlChar, Data([0x01, UInt8(slot)])) { [weak self] in
            self?.refreshStatus()
        }
    }

    func saveSlot(_ slot: Int, script: String, completion: (() -> Void)? = nil) {
        guard isConnected, let controlChar, let payloadChar, slot >= 0, slot < 5 else { return }
        var bytes = Array(script.utf8)
        if bytes.count > maxScriptBytes {
            bytes = Array(bytes.prefix(maxScriptBytes))
        }
        let normalized = String(bytes: bytes, encoding: .utf8) ?? ""
        slots[slot] = normalized
        busy = true
        statusMessage = "Zapisuję Slot \(slot + 1)…"

        let total = UInt16(bytes.count)
        let maxWrite = max(peripheral?.maximumWriteValueLength(for: .withResponse) ?? 20, 20)
        let chunkLimit = min(max(maxWrite - 5, 15), 180)

        if bytes.isEmpty {
            let pkt = Data([UInt8(slot), 0, 0, 0, 0])
            enqueueWrite(payloadChar, pkt)
        } else {
            var offset = 0
            while offset < bytes.count {
                let end = min(offset + chunkLimit, bytes.count)
                let off16 = UInt16(offset)
                var pkt = Data([
                    UInt8(slot),
                    UInt8(off16 & 0xFF),
                    UInt8((off16 >> 8) & 0xFF),
                    UInt8(total & 0xFF),
                    UInt8((total >> 8) & 0xFF),
                ])
                pkt.append(contentsOf: bytes[offset..<end])
                enqueueWrite(payloadChar, pkt)
                offset = end
            }
        }

        enqueueWrite(controlChar, Data([0x01, UInt8(slot)])) { [weak self] in
            self?.busy = false
            self?.statusMessage = "Zapisano Slot \(slot + 1) (\(bytes.count) B)"
            self?.refreshStatus()
            completion?()
        }
    }

    func saveAndRunSlot(_ slot: Int, script: String) {
        saveSlot(slot, script: script) { [weak self] in
            self?.triggerSlot(slot)
        }
    }

    func triggerSlot(_ slot: Int) {
        guard isConnected, let controlChar, slot >= 0, slot < 5 else { return }
        busy = true
        statusMessage = "Wysyłam skrypt przez USB (Slot \(slot + 1))…"
        enqueueWrite(controlChar, Data([0x02, UInt8(slot)])) { [weak self] in
            self?.busy = false
            self?.statusMessage = self?.usbConnected == true
                ? "Uruchomiono Slot \(slot + 1) po USB"
                : "Uzbrojono Slot \(slot + 1) — podłącz kabel USB"
            self?.refreshStatus()
        }
    }

    func resetAllSlots() {
        guard isConnected, let controlChar else { return }
        busy = true
        statusMessage = "Przywracam domyślne sloty…"
        enqueueWrite(controlChar, Data([0x03])) { [weak self] in
            self?.startReadingAllSlots()
        }
    }

    private func startWatchdog(_ message: String) {
        watchdog?.invalidate()
        watchdog = Timer.scheduledTimer(withTimeInterval: 18, repeats: false) { [weak self] _ in
            guard let self, self.connectionState != .ready else { return }
            self.disconnect()
            self.statusMessage = message
        }
    }

    private func enqueueWrite(_ char: CBCharacteristic, _ data: Data, completion: (() -> Void)? = nil) {
        writeQueue.append((char, data))
        if let completion {
            onWriteQueueEmpty = completion
        }
        pumpWriteQueue()
    }

    private func pumpWriteQueue() {
        guard !isWriting, let peripheral, !writeQueue.isEmpty else {
            if !isWriting && writeQueue.isEmpty, let done = onWriteQueueEmpty {
                onWriteQueueEmpty = nil
                done()
            }
            return
        }
        isWriting = true
        let next = writeQueue.removeFirst()
        peripheral.writeValue(next.1, for: next.0, type: .withResponse)
    }

    private func startReadingAllSlots() {
        syncQueue = [0, 1, 2, 3, 4]
        busy = true
        statusMessage = "Pobieram sloty z huba…"
        readNextSlot()
    }

    private func readNextSlot() {
        guard !syncQueue.isEmpty, let controlChar, let payloadChar else {
            busy = false
            readingSlot = nil
            statusMessage = "Połączono z \(hubName)"
            if let controlChar {
                enqueueWrite(controlChar, Data([0x01, UInt8(selectedSlot)]))
            }
            return
        }
        let nextSlot = syncQueue.removeFirst()
        readingSlot = nextSlot
        enqueueWrite(controlChar, Data([0x01, UInt8(nextSlot)])) { [weak self] in
            self?.peripheral?.readValue(for: payloadChar)
        }
    }

    // MARK: - CBCentralManagerDelegate

    func centralManagerDidUpdateState(_ central: CBCentralManager) {
        switch central.state {
        case .poweredOn:
            central.scanForPeripherals(withServices: [pybricksService])
        case .poweredOff:
            disconnect()
            statusMessage = "Włącz Bluetooth w iPhonie"
        case .unauthorized:
            disconnect()
            statusMessage = "Zezwól aplikacji na Bluetooth"
        case .unsupported:
            disconnect()
            statusMessage = "Brak obsługi Bluetooth LE"
        default:
            break
        }
    }

    func centralManager(_ central: CBCentralManager, didDiscover found: CBPeripheral,
                        advertisementData: [String: Any], rssi: NSNumber) {
        guard peripheral == nil else { return }
        peripheral = found
        hubName = found.name ?? "SPIKE Hub"
        found.delegate = self
        connectionState = .connecting
        statusMessage = "Łączę z \(hubName)…"
        central.stopScan()
        central.connect(found)
        startWatchdog("Timeout połączenia z hubem")
    }

    func centralManager(_ central: CBCentralManager, didConnect found: CBPeripheral) {
        statusMessage = "Odkrywam usługi HuckOS…"
        found.discoverServices([huckServiceUUID])
    }

    func centralManager(_ central: CBCentralManager, didFailToConnect found: CBPeripheral, error: Error?) {
        disconnect()
        statusMessage = "Nie udało się połączyć"
    }

    func centralManager(_ central: CBCentralManager, didDisconnectPeripheral found: CBPeripheral, error: Error?) {
        disconnect()
        statusMessage = "Hub się rozłączył"
    }

    // MARK: - CBPeripheralDelegate

    func peripheral(_ found: CBPeripheral, didDiscoverServices error: Error?) {
        guard let service = found.services?.first(where: { $0.uuid == huckServiceUUID }) else {
            disconnect()
            statusMessage = "Ten firmware nie obsługuje edycji skryptów (wgraj nowy build)."
            return
        }
        found.discoverCharacteristics([statusCharUUID, controlCharUUID, payloadCharUUID], for: service)
    }

    func peripheral(_ found: CBPeripheral, didDiscoverCharacteristicsFor service: CBService, error: Error?) {
        for ch in service.characteristics ?? [] {
            if ch.uuid == statusCharUUID { statusChar = ch }
            if ch.uuid == controlCharUUID { controlChar = ch }
            if ch.uuid == payloadCharUUID { payloadChar = ch }
        }
        guard statusChar != nil, controlChar != nil, payloadChar != nil else {
            disconnect()
            statusMessage = "Brak charakterystyk konfiguracji na hubie"
            return
        }
        watchdog?.invalidate()
        connectionState = .ready
        refreshStatus()
        startReadingAllSlots()

        statusPollTimer?.invalidate()
        statusPollTimer = Timer.scheduledTimer(withTimeInterval: 1.5, repeats: true) { [weak self] _ in
            guard let self, self.isConnected, !self.busy, self.readingSlot == nil else { return }
            self.refreshStatus()
        }
    }

    func peripheral(_ found: CBPeripheral, didWriteValueFor characteristic: CBCharacteristic, error: Error?) {
        isWriting = false
        if let error {
            writeQueue.removeAll()
            onWriteQueueEmpty = nil
            busy = false
            statusMessage = "Błąd zapisu: \(error.localizedDescription)"
            return
        }
        pumpWriteQueue()
    }

    func peripheral(_ found: CBPeripheral, didUpdateValueFor characteristic: CBCharacteristic, error: Error?) {
        if let error {
            busy = false
            readingSlot = nil
            statusMessage = "Błąd odczytu: \(error.localizedDescription)"
            return
        }
        guard let data = characteristic.value else { return }

        if characteristic.uuid == statusCharUUID, data.count >= 8 {
            let b = [UInt8](data)
            if readingSlot == nil && !busy {
                selectedSlot = min(Int(b[0]), 4)
            }
            hubMode = b[1]
            usbConnected = b[2] != 0
            lastResult = b[3]
            lastSlot = min(Int(b[4]), 4)
            let maxLen = Int(b[6]) | (Int(b[7]) << 8)
            if maxLen > 1 {
                maxScriptBytes = maxLen - 1
            }
        } else if characteristic.uuid == payloadCharUUID, let slotIdx = readingSlot {
            let text = String(data: data, encoding: .utf8) ?? ""
            slots[slotIdx] = text
            readNextSlot()
        }
    }
}
