import CoreBluetooth
import UIKit

/// Flashes a City Hub through the LEGO bootloader.
/// Protocol as implemented by pybricksdev (flash.py, ble/lwp3/bootloader.py).
@MainActor
final class Flasher: NSObject, ObservableObject {
    @Published var status = ""
    @Published var progress = 0.0
    @Published var busy = false

    private static let service = CBUUID(string: "00001625-1212-EFDE-1623-785FEABCD123")
    private static let characteristic = CBUUID(string: "00001626-1212-EFDE-1623-785FEABCD123")
    private static let cityHubID: UInt8 = 0x41

    private enum Command: UInt8 {
        case erase = 0x11, program = 0x22, startApp = 0x33, initLoader = 0x44
        case getInfo = 0x55, getChecksum = 0x66
    }

    private struct Failure: LocalizedError {
        let errorDescription: String?
        init(_ text: String) { errorDescription = text }
    }

    private var central: CBCentralManager?
    private var peripheral: CBPeripheral?
    private var target: CBCharacteristic?
    private var firmware = Data()
    private var task: Task<Void, Never>?

    private var connected: CheckedContinuation<Void, Error>?
    private var reply: CheckedContinuation<Data, Error>?
    private var expected: Command?
    private var early: Data?
    private var written: CheckedContinuation<Void, Error>?
    private var ready: CheckedContinuation<Void, Error>?
    private var timeouts: [Task<Void, Never>] = []

    /// A Cortex-M image starts with the stack pointer and the reset address.
    static func isCityHubImage(_ data: Data) -> Bool {
        guard data.count > 1024, data.count <= 220 * 1024, data.count % 4 == 0 else { return false }
        let stack = uint32(data, 0), reset = uint32(data, 4)
        return (0x2000_0000...0x2000_8000).contains(stack)
            && (0x0800_5000..<0x0804_0000).contains(reset)
    }

    func start(_ data: Data) {
        guard !busy else { return }
        firmware = data
        busy = true
        expected = nil
        progress = 0
        UIApplication.shared.isIdleTimerDisabled = true
        task = Task { await run() }
    }

    func cancel() {
        task?.cancel()
        fail(Failure("Anulowano"))
    }

    private func run() async {
        do {
            try await connect()
            try await flash()
            status = "Gotowe. Hub uruchamia nowy system."
            progress = 1
        } catch {
            status = "Błąd: \(error.localizedDescription)"
        }
        if let peripheral { central?.cancelPeripheralConnection(peripheral) }
        central?.stopScan()
        central?.delegate = nil
        central = nil
        peripheral = nil
        target = nil
        timeouts.forEach { $0.cancel() }
        timeouts = []
        UIApplication.shared.isIdleTimerDisabled = false
        busy = false
    }

    private func connect() async throws {
        status = "Szukam huba w trybie aktualizacji…"
        try await withCheckedThrowingContinuation { (c: CheckedContinuation<Void, Error>) in
            connected = c
            central = CBCentralManager(delegate: self, queue: .main)
            timeout(60) { [weak self] in
                self?.finishConnect(.failure(Failure("Nie znaleziono huba. Sprawdź, czy miga na fioletowo.")))
            }
        }
    }

    private func flash() async throws {
        status = "Połączono. Możesz puścić przycisk."

        let info = try await request(.getInfo)
        guard info.count >= 14 else { throw Failure("Zła odpowiedź huba") }
        let startAddress = Self.uint32(info, 5)
        let endAddress = Self.uint32(info, 9)
        guard info[13] == Self.cityHubID else { throw Failure("To nie jest City Hub") }
        guard endAddress > startAddress, firmware.count <= Int(endAddress - startAddress) + 1 else {
            throw Failure("Firmware nie mieści się w hubie")
        }

        status = "Kasuję stary system…"
        let erased = try await request(.erase, seconds: 15)
        guard erased.count >= 2, erased[1] == 0 else { throw Failure("Kasowanie nieudane") }

        let started = try await request(.initLoader, payload: Self.bytes(UInt32(firmware.count)))
        guard started.count >= 2, started[1] == 0 else { throw Failure("Hub odrzucił rozmiar firmware") }

        status = "Wgrywam. Nie zamykaj aplikacji."
        guard let peripheral else { throw Failure("Rozłączono") }
        // Each message adds 6 bytes to the data; keep whole words.
        let room = peripheral.maximumWriteValueLength(for: .withoutResponse) - 6
        let chunk = min(32, room) / 4 * 4
        guard chunk > 0 else { throw Failure("Za mały pakiet Bluetooth") }

        var offset = 0
        var index = 0
        while offset < firmware.count {
            try Task.checkCancellation()
            // Data packets are not acknowledged; asking for the checksum
            // now and then keeps the hub from being flooded.
            if index % 10 == 9 {
                _ = try await request(.getChecksum, seconds: 3)
            }
            let size = min(chunk, firmware.count - offset)
            var message = Data([Command.program.rawValue, UInt8(size + 4)])
            message.append(Self.bytes(startAddress + UInt32(offset)))
            message.append(firmware.subdata(in: offset..<offset + size))
            offset += size
            index += 1

            if offset == firmware.count {
                // Only the last packet is answered.
                expected = .program
                early = nil
                try await send(message)
                _ = try await waitReply(seconds: 10)
            } else {
                try await send(message)
            }
            progress = Double(offset) / Double(firmware.count)
        }

        expected = nil
        try await send(Data([Command.startApp.rawValue]))
        try await Task.sleep(nanoseconds: 500_000_000)
    }

    // MARK: - Transport

    private func request(_ command: Command, payload: Data = Data(), seconds: Double = 5) async throws -> Data {
        guard let peripheral, let target else { throw Failure("Rozłączono") }
        expected = command
        early = nil
        var message = Data([command.rawValue])
        message.append(payload)
        try await withCheckedThrowingContinuation { (c: CheckedContinuation<Void, Error>) in
            written = c
            peripheral.writeValue(message, for: target, type: .withResponse)
            timeout(seconds) { [weak self] in
                self?.written?.resume(throwing: Failure("Hub nie odpowiada"))
                self?.written = nil
            }
        }
        return try await waitReply(seconds: seconds)
    }

    private func waitReply(seconds: Double) async throws -> Data {
        // The notification can arrive before we start waiting.
        if let data = early {
            early = nil
            return data
        }
        guard peripheral != nil else { throw Failure("Rozłączono") }
        return try await withCheckedThrowingContinuation { c in
            reply = c
            timeout(seconds) { [weak self] in
                self?.reply?.resume(throwing: Failure("Brak odpowiedzi od huba"))
                self?.reply = nil
            }
        }
    }

    private func send(_ message: Data) async throws {
        guard let peripheral, let target else { throw Failure("Rozłączono") }
        if !peripheral.canSendWriteWithoutResponse {
            try await withCheckedThrowingContinuation { (c: CheckedContinuation<Void, Error>) in
                ready = c
                timeout(5) { [weak self] in
                    self?.ready?.resume(throwing: Failure("Bluetooth się zawiesił"))
                    self?.ready = nil
                }
            }
        }
        peripheral.writeValue(message, for: target, type: .withoutResponse)
    }

    /// Runs `action` after a delay unless a newer wait replaced this one.
    private func timeout(_ seconds: Double, _ action: @escaping @MainActor () -> Void) {
        timeouts.forEach { $0.cancel() }
        timeouts = [Task { @MainActor in
            try? await Task.sleep(nanoseconds: UInt64(seconds * 1_000_000_000))
            if !Task.isCancelled { action() }
        }]
    }

    private func finishConnect(_ result: Result<Void, Error>) {
        timeouts.forEach { $0.cancel() }
        connected?.resume(with: result)
        connected = nil
    }

    private func fail(_ error: Error) {
        timeouts.forEach { $0.cancel() }
        connected?.resume(throwing: error)
        connected = nil
        written?.resume(throwing: error)
        written = nil
        reply?.resume(throwing: error)
        reply = nil
        ready?.resume(throwing: error)
        ready = nil
        peripheral.map { central?.cancelPeripheralConnection($0) }
        peripheral = nil
    }

    private static func uint32(_ data: Data, _ offset: Int) -> UInt32 {
        (0..<4).reduce(0) { $0 | UInt32(data[data.startIndex + offset + $1]) << (8 * $1) }
    }

    private static func bytes(_ value: UInt32) -> Data {
        withUnsafeBytes(of: value.littleEndian) { Data($0) }
    }
}

// All callbacks arrive on the main queue.
extension Flasher: CBCentralManagerDelegate, CBPeripheralDelegate {
    nonisolated func centralManagerDidUpdateState(_ central: CBCentralManager) {
        MainActor.assumeIsolated {
            switch central.state {
            case .poweredOn:
                central.scanForPeripherals(withServices: [Self.service])
            case .poweredOff:
                fail(Failure("Włącz Bluetooth w iPhonie"))
            case .unauthorized:
                fail(Failure("Zezwól aplikacji na Bluetooth w Ustawieniach"))
            case .unsupported:
                fail(Failure("Brak Bluetooth"))
            default:
                break
            }
        }
    }

    nonisolated func centralManager(_ central: CBCentralManager, didDiscover found: CBPeripheral,
                                    advertisementData: [String: Any], rssi: NSNumber) {
        MainActor.assumeIsolated {
            guard peripheral == nil else { return }
            peripheral = found
            found.delegate = self
            central.stopScan()
            central.connect(found)
        }
    }

    nonisolated func centralManager(_ central: CBCentralManager, didConnect found: CBPeripheral) {
        MainActor.assumeIsolated { found.discoverServices([Self.service]) }
    }

    nonisolated func centralManager(_ central: CBCentralManager, didFailToConnect found: CBPeripheral, error: Error?) {
        MainActor.assumeIsolated { fail(error ?? Failure("Nie udało się połączyć")) }
    }

    nonisolated func centralManager(_ central: CBCentralManager, didDisconnectPeripheral found: CBPeripheral, error: Error?) {
        MainActor.assumeIsolated {
            // After the start command the hub reboots, which is expected.
            if busy && (connected != nil || expected != nil) { fail(Failure("Hub się rozłączył")) }
        }
    }

    nonisolated func peripheral(_ found: CBPeripheral, didDiscoverServices error: Error?) {
        MainActor.assumeIsolated {
            guard let service = found.services?.first else { return fail(Failure("Brak usługi bootloadera")) }
            found.discoverCharacteristics([Self.characteristic], for: service)
        }
    }

    nonisolated func peripheral(_ found: CBPeripheral, didDiscoverCharacteristicsFor service: CBService, error: Error?) {
        MainActor.assumeIsolated {
            guard let match = service.characteristics?.first else { return fail(Failure("Brak charakterystyki")) }
            target = match
            found.setNotifyValue(true, for: match)
        }
    }

    nonisolated func peripheral(_ found: CBPeripheral, didUpdateNotificationStateFor characteristic: CBCharacteristic, error: Error?) {
        MainActor.assumeIsolated {
            finishConnect(error.map { .failure($0) } ?? .success(()))
        }
    }

    nonisolated func peripheral(_ found: CBPeripheral, didWriteValueFor characteristic: CBCharacteristic, error: Error?) {
        MainActor.assumeIsolated {
            guard let c = written else { return }
            written = nil
            timeouts.forEach { $0.cancel() }
            if let error { c.resume(throwing: error) } else { c.resume() }
        }
    }

    nonisolated func peripheral(_ found: CBPeripheral, didUpdateValueFor characteristic: CBCharacteristic, error: Error?) {
        MainActor.assumeIsolated {
            guard let data = characteristic.value, let first = data.first, let expected else { return }
            // 0x05 is the bootloader's error message.
            if first == 0x05 { return fail(Failure("Hub zgłosił błąd")) }
            guard first == expected.rawValue else { return }
            if let c = reply {
                reply = nil
                timeouts.forEach { $0.cancel() }
                c.resume(returning: data)
            } else {
                early = data
            }
        }
    }

    nonisolated func peripheralIsReady(toSendWriteWithoutResponse found: CBPeripheral) {
        MainActor.assumeIsolated {
            guard let c = ready else { return }
            ready = nil
            timeouts.forEach { $0.cancel() }
            c.resume()
        }
    }
}
