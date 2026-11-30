import Foundation
import CoreBluetooth

final class HuckHubManager: NSObject, ObservableObject, CBCentralManagerDelegate, CBPeripheralDelegate {
    enum ConnectionState: Equatable {
        case disconnected
        case scanning
        case connecting
        case ready
    }

    private let pybricksService = CBUUID(string: "c5f50001-8280-46da-89f4-6d8051e4aeef")
    private let huckServiceUUID = CBUUID(string: "8E3F0001-5A1C-4B7E-9D2A-48756B4F5300")
    private let statusCharUUID = CBUUID(string: "8E3F0002-5A1C-4B7E-9D2A-48756B4F5300")
    private let controlCharUUID = CBUUID(string: "8E3F0003-5A1C-4B7E-9D2A-48756B4F5300")
    private let payloadCharUUID = CBUUID(string: "8E3F0004-5A1C-4B7E-9D2A-48756B4F5300")

    private var central: CBCentralManager!
    private var peripheral: CBPeripheral?
    private var statusChar: CBCharacteristic?
    private var controlChar: CBCharacteristic?
    private var payloadChar: CBCharacteristic?

    private var watchdog: Timer?
    private var statusPollTimer: Timer?

    private var writeQueue: [(CBCharacteristic, Data)] = []
    private var isWriting = false
    private var onWriteQueueEmpty: (() -> Void)?

    private var syncQueue: [Int] = []
    private var readingSlot: Int?

    @Published var connectionState: ConnectionState = .disconnected
    @Published var hubName = "SPIKE Hub"
    @Published var statusMessage = "Nie połączono"
    @Published var selectedSlot = 0
    @Published var hubMode: UInt8 = 0
    @Published var usbConnected = false
    @Published var lastResult: UInt8 = 0
    @Published var lastSlot = 0
    @Published var busy = false
    @Published var maxScriptBytes = 4095
    @Published var typingSpeedMs: Int = 12
    @Published var keyHoldMs: Int = 4

    @Published var slots: [String] = [
        "GUI r\nDELAY 800\nSTRINGLN https://google.com",
        "GUI r\nDELAY 800\nSTRINGLN cmd",
        "GUI r\nDELAY 800\nSTRINGLN powershell",
        "GUI SPACE\nDELAY 500\nSTRINGLN https://google.com",
        "CTRL SHIFT ESC",
    ]

    @Published var slotBinaries: [Int: Data] = [:]

    @Published var slotIcons: [Int: [UInt8]] = [
        0: HuckPresets.defaultIcons[0],
        1: HuckPresets.defaultIcons[1],
        2: HuckPresets.defaultIcons[2],
        3: HuckPresets.defaultIcons[3],
        4: HuckPresets.defaultIcons[4],
    ]

    var isConnected: Bool {
        connectionState == .ready
    }

    struct BinInfo {
        let abiVersion: UInt16
        let entryOffset: UInt32
        let gotCount: UInt32
        let bssSize: UInt32
        let totalRam: UInt32
        let fileBytes: Int
    }

    static func isHuckBinary(_ data: Data) -> Bool {
        guard data.count >= 32 else { return false }
        return data[0] == 0x48 && data[1] == 0x42 && data[2] == 0x49 && data[3] == 0x4E // "HBIN"
    }

    static func parseBinInfo(_ data: Data) -> BinInfo? {
        guard isHuckBinary(data) else { return nil }
        func u16(_ off: Int) -> UInt16 {
            UInt16(data[off]) | (UInt16(data[off + 1]) << 8)
        }
        func u32(_ off: Int) -> UInt32 {
            UInt32(data[off])
                | (UInt32(data[off + 1]) << 8)
                | (UInt32(data[off + 2]) << 16)
                | (UInt32(data[off + 3]) << 24)
        }
        return BinInfo(
            abiVersion: u16(4),
            entryOffset: u32(8),
            gotCount: u32(16),
            bssSize: u32(24),
            totalRam: u32(28),
            fileBytes: data.count
        )
    }

    func isSlotBin(_ slot: Int) -> Bool {
        guard slot > 0, slot < 5 else { return false }
        if let bin = slotBinaries[slot] {
            return Self.isHuckBinary(bin)
        }
        return false
    }

    static func isCApp(_ text: String) -> Bool {
        let markers = [
            "#HUCK_APP", "#include", "pbdrv_led_", "pbio_light_matrix_",
            "PBIO_OS_ASYNC_BEGIN", "PBIO_OS_AWAIT_MS", "pbio_os_delay_ms",
            "pbdrv_beep_start", "hub_led(", "set_pixel(",
            "int main(", "void main(", "void app(",
            "for (", "for(", "while (", "while("
        ]
        return markers.contains { text.contains($0) }
    }

    func isSlotCApp(_ slot: Int, draft: String? = nil) -> Bool {
        guard slot > 0, slot < slots.count else { return false }
        let src = draft ?? slots[slot]
        return Self.isCApp(src)
    }

    override init() {
        super.init()
        central = CBCentralManager(delegate: self, queue: nil)
    }

    func startScan() {
        disconnect()
        guard central.state == .poweredOn else {
            statusMessage = "Włącz Bluetooth w telefonie"
            return
        }
        connectionState = .scanning
        statusMessage = "Szukam huba w trybie aplikacji (zielona dioda)…"
        central.scanForPeripherals(withServices: [pybricksService])
        startWatchdog("Nie znaleziono huba. Włącz hub i przytrzymaj środkowy przycisk przez 2 s (miga zielono).")
    }

    func disconnect() {
        watchdog?.invalidate()
        watchdog = nil
        statusPollTimer?.invalidate()
        statusPollTimer = nil
        central?.stopScan()
        if let peripheral {
            central?.cancelPeripheralConnection(peripheral)
        }
        peripheral = nil
        statusChar = nil
        controlChar = nil
        payloadChar = nil
        writeQueue.removeAll()
        isWriting = false
        onWriteQueueEmpty = nil
        syncQueue.removeAll()
        readingSlot = nil
        connectionState = .disconnected
        busy = false
    }

    func refreshStatus() {
        guard let statusChar, isConnected, !busy else { return }
        peripheral?.readValue(for: statusChar)
    }

    func selectSlot(_ slot: Int, completion: (() -> Void)? = nil) {
        guard isConnected, let controlChar, slot >= 0, slot < 5 else { return }
        selectedSlot = slot
        enqueueWrite(controlChar, Data([0x01, UInt8(slot)])) {
            completion?()
        }
    }

    func saveSlot(_ slot: Int, script: String, icon: [UInt8]? = nil, completion: (() -> Void)? = nil) {
        slotBinaries.removeValue(forKey: slot)
        slots[slot] = script
        let bytes = Array(script.utf8)
        saveRawPayload(slot, bytes: bytes, icon: icon, completion: completion)
    }

    func saveSlotBinary(_ slot: Int, data: Data, icon: [UInt8]? = nil, completion: (() -> Void)? = nil) {
        guard slot > 0, slot < 5 else { return }
        slotBinaries[slot] = data
        slots[slot] = ""
        saveRawPayload(slot, bytes: Array(data), icon: icon, completion: completion)
    }

    private func saveRawPayload(_ slot: Int, bytes: [UInt8], icon: [UInt8]? = nil, completion: (() -> Void)? = nil) {
        guard isConnected, let controlChar, let payloadChar, slot >= 0, slot < 5 else { return }
        busy = true
        statusMessage = "Zapisuję Slot \(slot + 1)…"

        let capped = min(bytes.count, maxScriptBytes)
        let total = UInt16(capped)
        let chunkLimit = 180

        if capped == 0 {
            let pkt = Data([UInt8(slot), 0, 0, 0, 0])
            enqueueWrite(payloadChar, pkt)
        } else {
            var offset = 0
            while offset < capped {
                let end = min(offset + chunkLimit, capped)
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

        if let icon, icon.count >= 5 {
            slotIcons[slot] = Array(icon.prefix(5))
            var iconPkt = Data([0x06, UInt8(slot)])
            iconPkt.append(contentsOf: icon.prefix(5))
            enqueueWrite(controlChar, iconPkt)
        }

        enqueueWrite(controlChar, Data([0x01, UInt8(slot)])) { [weak self] in
            self?.busy = false
            self?.statusMessage = "Zapisano Slot \(slot + 1) (\(capped) B)"
            self?.refreshStatus()
            completion?()
        }
    }

    func clearSlot(_ slot: Int, completion: (() -> Void)? = nil) {
        guard isConnected, let controlChar, slot >= 0, slot < 5 else { return }
        busy = true
        statusMessage = "Czyszczę Slot \(slot + 1)…"
        slots[slot] = ""
        slotBinaries.removeValue(forKey: slot)
        slotIcons[slot] = [0x00, 0x00, 0x00, 0x00, 0x00]

        enqueueWrite(controlChar, Data([0x05, UInt8(slot)])) { [weak self] in
            self?.busy = false
            self?.statusMessage = "Slot \(slot + 1) został wyczyszczony"
            self?.refreshStatus()
            completion?()
        }
    }

    func setSlotIcon(slot: Int, rows: [UInt8], completion: (() -> Void)? = nil) {
        guard isConnected, let controlChar, slot >= 0, slot < 5, rows.count >= 5 else { return }
        let clean = Array(rows.prefix(5))
        slotIcons[slot] = clean
        var pkt = Data([0x06, UInt8(slot)])
        pkt.append(contentsOf: clean)
        enqueueWrite(controlChar, pkt) {
            completion?()
        }
    }

    func setTypingSpeed(charDelayMs: Int, keyHoldMs: Int, completion: (() -> Void)? = nil) {
        guard isConnected, let controlChar else { return }
        let cDelay = UInt8(clamping: max(1, min(100, charDelayMs)))
        let kHold = UInt8(clamping: max(1, min(50, keyHoldMs)))
        self.typingSpeedMs = Int(cDelay)
        self.keyHoldMs = Int(kHold)

        enqueueWrite(controlChar, Data([0x07, cDelay, kHold])) { [weak self] in
            self?.statusMessage = "Ustawiono szybkość: \(cDelay) ms / znak"
            completion?()
        }
    }

    func saveAndRunSlot(_ slot: Int, script: String, icon: [UInt8]? = nil) {
        saveSlot(slot, script: script, icon: icon) { [weak self] in
            self?.triggerSlot(slot)
        }
    }

    func saveAndRunSlotBinary(_ slot: Int, data: Data, icon: [UInt8]? = nil) {
        saveSlotBinary(slot, data: data, icon: icon) { [weak self] in
            self?.triggerSlot(slot)
        }
    }

    func triggerSlot(_ slot: Int) {
        guard isConnected, let controlChar, slot >= 0, slot < 5 else { return }
        busy = true
        let isBin = isSlotBin(slot)
        let isApp = isBin || isSlotCApp(slot)
        statusMessage = isBin
            ? "Uruchamiam aplikację .bin (Slot \(slot + 1))…"
            : (isApp ? "Uruchamiam aplikację .c (Slot \(slot + 1))…" : "Uruchamiam klawiaturę USB (Slot \(slot + 1))…")
        enqueueWrite(controlChar, Data([0x02, UInt8(slot)])) { [weak self] in
            guard let self else { return }
            self.busy = false
            if isBin {
                self.statusMessage = "Aplikacja .bin działa na hubie (Slot \(slot + 1))"
            } else if isApp {
                self.statusMessage = "Aplikacja .c działa na hubie (Slot \(slot + 1))"
            } else {
                self.statusMessage = self.usbConnected
                    ? "Wysłano po USB (Slot \(slot + 1))"
                    : "Uzbrojono Slot \(slot + 1) — podłącz kabel USB"
            }
            self.refreshStatus()
        }
    }

    func stopRunning() {
        guard isConnected, let controlChar else { return }
        enqueueWrite(controlChar, Data([0x04])) { [weak self] in
            self?.statusMessage = "Zatrzymano wykonywanie"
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
            if data.count >= 10 {
                if b[8] > 0 { typingSpeedMs = Int(b[8]) }
                if b[9] > 0 { keyHoldMs = Int(b[9]) }
            }
        } else if characteristic.uuid == controlCharUUID, data.count >= 10 {
            let b = [UInt8](data)
            let slot = min(Int(b[0]), 4)
            if b[3] > 0 { typingSpeedMs = Int(b[3]) }
            if b[4] > 0 { keyHoldMs = Int(b[4]) }
            slotIcons[slot] = Array(b[5..<10])
        } else if characteristic.uuid == payloadCharUUID, let slotIdx = readingSlot {
            if Self.isHuckBinary(data) {
                slotBinaries[slotIdx] = data
                slots[slotIdx] = ""
            } else {
                slotBinaries.removeValue(forKey: slotIdx)
                let text = String(data: data, encoding: .utf8) ?? ""
                slots[slotIdx] = text
            }
            if let controlChar {
                peripheral?.readValue(for: controlChar)
            }
            readNextSlot()
        }
    }
}
