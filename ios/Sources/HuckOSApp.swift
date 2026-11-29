import SwiftUI
import UniformTypeIdentifiers

@main
struct HuckOSApp: App {
    var body: some Scene {
        WindowGroup {
            ContentView()
        }
    }
}

struct ContentView: View {
    @StateObject private var hub = HuckHubManager()
    @StateObject private var flasher = Flasher()

    var body: some View {
        TabView {
            FlipperStudioView(hub: hub)
                .tabItem {
                    Label("Flipper", systemImage: "keyboard")
                }

            FirmwareView(flasher: flasher)
                .tabItem {
                    Label("Firmware", systemImage: "cpu")
                }
        }
    }
}

private enum BuilderMode: String, CaseIterable, Identifiable {
    case url = "URL"
    case command = "Komenda"
    case shortcut = "Skrót"
    case presets = "Szablony"

    var id: String { rawValue }
}

private struct FlipperStudioView: View {
    @ObservedObject var hub: HuckHubManager

    @State private var activeSlot = 0
    @State private var draftScript = ""
    @State private var builderMode: BuilderMode = .url

    // URL builder
    @State private var urlInput = "https://google.com"
    @State private var urlMacOS = false

    // Command builder
    @State private var cmdInput = "whoami"
    @State private var cmdTarget: HuckCommandTarget = .winCmd

    // Shortcut builder
    @State private var modCtrl = false
    @State private var modShift = false
    @State private var modAlt = false
    @State private var modGui = true
    @State private var shortcutKey = "r"

    @State private var confirmReset = false

    var body: some View {
        NavigationStack {
            Form {
                Section("Połączenie z SPIKE Hub") {
                    HStack {
                        VStack(alignment: .leading, spacing: 4) {
                            Text(hub.isConnected ? hub.hubName : "Rozłączono")
                                .font(.headline)
                            Text(hub.statusMessage)
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                        Spacer()
                        Button(hub.isConnected ? "Rozłącz" : "Połącz") {
                            if hub.isConnected {
                                hub.disconnect()
                            } else {
                                hub.connect()
                            }
                        }
                        .buttonStyle(.borderedProminent)
                        .disabled(hub.connectionState == .scanning || hub.connectionState == .connecting)
                    }

                    if hub.isConnected {
                        HStack {
                            Label(
                                hub.usbConnected ? "USB podłączony" : "Brak kabla USB",
                                systemImage: hub.usbConnected ? "cable.connector" : "cable.connector.slash"
                            )
                            .foregroundStyle(hub.usbConnected ? .green : .orange)
                            Spacer()
                            Text(hub.modeDescription)
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                        HStack {
                            Text("Ostatnie wykonanie")
                                .foregroundStyle(.secondary)
                            Spacer()
                            Text(hub.lastResultDescription)
                        }
                        .font(.caption)
                    } else {
                        Text("Na hubie przytrzymaj środkowy przycisk 2 s lub naciśnij przycisk Bluetooth, aż dioda zacznie migać na zielono.")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }

                Section("Slot na hubie (1–5)") {
                    Picker("Slot", selection: $activeSlot) {
                        ForEach(0..<5, id: \.self) { idx in
                            Text("Slot \(idx + 1)").tag(idx)
                        }
                    }
                    .pickerStyle(.segmented)
                    .onChange(of: activeSlot) { newSlot in
                        draftScript = hub.slots[newSlot]
                        if hub.isConnected {
                            hub.selectSlotOnHub(newSlot)
                        }
                    }
                    .onChange(of: hub.slots) { newSlots in
                        if !hub.busy {
                            draftScript = newSlots[activeSlot]
                        }
                    }
                    .onChange(of: hub.selectedSlot) { hubSlot in
                        if !hub.busy && hubSlot != activeSlot {
                            activeSlot = hubSlot
                            draftScript = hub.slots[hubSlot]
                        }
                    }

                    Text("Na hubie zmienisz slot przyciskami Lewo/Prawo, a uruchomisz klikając środek (czerwona dioda).")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }

                Section("Kreator (Flipper)") {
                    Picker("Tryb", selection: $builderMode) {
                        ForEach(BuilderMode.allCases) { mode in
                            Text(mode.rawValue).tag(mode)
                        }
                    }
                    .pickerStyle(.segmented)

                    switch builderMode {
                    case .url:
                        TextField("https://...", text: $urlInput)
                            .textInputAutocapitalization(.never)
                            .autocorrectionDisabled()
                            .keyboardType(.URL)
                        Toggle("Tryb macOS (Cmd+Space zamiast Win+R)", isOn: $urlMacOS)
                        Button("Ustaw skrypt otwierający adres") {
                            draftScript = HuckPresets.buildURLScript(url: urlInput, macOS: urlMacOS)
                        }

                    case .command:
                        Picker("Gdzie uruchomić", selection: $cmdTarget) {
                            ForEach(HuckCommandTarget.allCases) { target in
                                Text(target.rawValue).tag(target)
                            }
                        }
                        TextField("Komenda do wpisania", text: $cmdInput)
                            .textInputAutocapitalization(.never)
                            .autocorrectionDisabled()
                        Button("Ustaw skrypt z komendą") {
                            draftScript = HuckPresets.buildCommandScript(command: cmdInput, target: cmdTarget)
                        }

                    case .shortcut:
                        HStack {
                            Toggle("Ctrl", isOn: $modCtrl).toggleStyle(.button)
                            Toggle("Shift", isOn: $modShift).toggleStyle(.button)
                            Toggle("Alt", isOn: $modAlt).toggleStyle(.button)
                            Toggle("Win/Cmd", isOn: $modGui).toggleStyle(.button)
                        }
                        Picker("Klawisz", selection: $shortcutKey) {
                            ForEach(HuckPresets.specialKeys, id: \.self) { key in
                                Text(key).tag(key)
                            }
                        }
                        HStack {
                            Button("Zastąp skrypt") {
                                draftScript = HuckPresets.buildShortcutLine(
                                    ctrl: modCtrl, shift: modShift, alt: modAlt, gui: modGui, key: shortcutKey
                                )
                            }
                            Spacer()
                            Button("Dodaj linię") {
                                let line = HuckPresets.buildShortcutLine(
                                    ctrl: modCtrl, shift: modShift, alt: modAlt, gui: modGui, key: shortcutKey
                                )
                                guard !line.isEmpty else { return }
                                draftScript = draftScript.isEmpty ? line : draftScript + "\n" + line
                            }
                        }

                    case .presets:
                        ForEach(HuckPresets.all) { preset in
                            Button {
                                draftScript = preset.script
                            } label: {
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(preset.title)
                                        .foregroundStyle(.primary)
                                    Text(preset.subtitle)
                                        .font(.caption)
                                        .foregroundStyle(.secondary)
                                }
                            }
                        }
                    }
                }

                Section {
                    TextEditor(text: $draftScript)
                        .font(.system(.footnote, design: .monospaced))
                        .frame(minHeight: 130)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()

                    HStack {
                        Text("DuckyScript: GUI, CTRL, ALT, SHIFT, STRING, STRINGLN, DELAY, ENTER, F1–F12")
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                        Spacer()
                        let byteCount = draftScript.utf8.count
                        Text("\(byteCount)/\(hub.maxScriptBytes) B")
                            .font(.caption2)
                            .foregroundStyle(byteCount > hub.maxScriptBytes ? .red : .secondary)
                    }
                } header: {
                    Text("Skrypt w slocie \(activeSlot + 1)")
                }

                Section("Wysyłanie na huba") {
                    Button {
                        hub.saveSlot(activeSlot, script: draftScript)
                    } label: {
                        Label("Zapisz w slocie \(activeSlot + 1)", systemImage: "square.and.arrow.down")
                    }
                    .disabled(!hub.isConnected || hub.busy || draftScript.utf8.count > hub.maxScriptBytes)

                    Button {
                        hub.saveAndRunSlot(activeSlot, script: draftScript)
                    } label: {
                        Label("Zapisz i uruchom teraz przez USB", systemImage: "play.fill")
                    }
                    .disabled(!hub.isConnected || hub.busy || draftScript.utf8.count > hub.maxScriptBytes)

                    Button("Przywróć domyślne 5 slotów", role: .destructive) {
                        confirmReset = true
                    }
                    .disabled(!hub.isConnected || hub.busy)
                }

                Section("Trwały zapis w pamięci flash") {
                    Text("Skrypty działają od razu w pamięci RAM. Aby zapisały się na stałe w flashu przed odłączeniem zasilania, wyłącz huba przytrzymując środkowy przycisk przez 5 sekund.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
            .navigationTitle("HuckOS Flipper")
            .alert("Przywrócić domyślne sloty?", isPresented: $confirmReset) {
                Button("Anuluj", role: .cancel) {}
                Button("Przywróć", role: .destructive) {
                    hub.resetAllSlots()
                }
            } message: {
                Text("Nadpisze to wszystkie 5 slotów na hubie.")
            }
        }
    }
}

private struct FirmwareView: View {
    @ObservedObject var flasher: Flasher
    @State private var firmware: Data?
    @State private var source = "Nie pobrano"
    @State private var downloading = false
    @State private var picking = false

    private let cityHubURL = URL(string: "https://github.com/Eksemekse-dev/Huck-OS/releases/download/firmware/huck-os-cityhub.bin")!
    private let spikeReleaseURL = URL(string: "https://github.com/Eksemekse-dev/Huck-OS/releases/tag/firmware-spike")!

    var body: some View {
        NavigationStack {
            Form {
                Section("SPIKE Prime Hub (USB HID)") {
                    Text("Dla SPIKE Prime wgraj plik huck-os-spikehub-f4-pybricks.zip przez code.pybricks.com (Install Pybricks Firmware → Advanced → Custom firmware).")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    Link("Otwórz wydanie firmware-spike na GitHubie", destination: spikeReleaseURL)
                }

                Section("City Hub (opcjonalnie .bin przez BLE)") {
                    Text(source)
                    Button(downloading ? "Pobieram…" : "Pobierz City Hub .bin z GitHuba") {
                        Task { await download() }
                    }
                    .disabled(downloading || flasher.busy)
                    Button("Wybierz plik .bin") { picking = true }
                        .disabled(flasher.busy)

                    Button("Wgraj na City Hub") {
                        if let firmware { flasher.start(firmware) }
                    }
                    .disabled(firmware == nil || flasher.busy)

                    if flasher.busy {
                        ProgressView(value: flasher.progress)
                        Button("Anuluj", role: .destructive) { flasher.cancel() }
                    }
                    Text(flasher.status)
                }
            }
            .navigationTitle("Firmware")
            .fileImporter(isPresented: $picking, allowedContentTypes: [.data]) { result in
                open(result)
            }
        }
    }

    private func download() async {
        downloading = true
        defer { downloading = false }
        do {
            var request = URLRequest(url: cityHubURL)
            request.cachePolicy = .reloadIgnoringLocalCacheData
            let (data, response) = try await URLSession.shared.data(for: request)
            guard (response as? HTTPURLResponse)?.statusCode == 200 else {
                source = "Błąd pobierania z GitHuba"
                return
            }
            use(data, name: "Z GitHuba")
        } catch {
            source = "Błąd: \(error.localizedDescription)"
        }
    }

    private func open(_ result: Result<URL, Error>) {
        guard case .success(let file) = result else { return }
        let scoped = file.startAccessingSecurityScopedResource()
        defer { if scoped { file.stopAccessingSecurityScopedResource() } }
        if let data = try? Data(contentsOf: file) {
            use(data, name: file.lastPathComponent)
        } else {
            source = "Nie można odczytać pliku"
        }
    }

    private func use(_ data: Data, name: String) {
        guard Flasher.isCityHubImage(data) else {
            firmware = nil
            source = "To nie jest obraz .bin dla City Hub"
            return
        }
        firmware = data
        source = "\(name): \(data.count) bajtów"
    }
}
