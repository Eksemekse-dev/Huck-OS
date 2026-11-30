import Compression
import SwiftUI
import UniformTypeIdentifiers

@main
struct HuckOSApp: App {
    @StateObject private var hub = HuckHubManager()
    @StateObject private var flasher = Flasher()

    var body: some Scene {
        WindowGroup {
            TabView {
                FlipperView(hub: hub)
                    .tabItem {
                        Label("Aplikacje & Sloty", systemImage: "keyboard")
                    }
                MatrixEditorTab(hub: hub)
                    .tabItem {
                        Label("Ekran 5x5 LED", systemImage: "circle.grid.3x3.fill")
                    }
                SpeedSettingsTab(hub: hub)
                    .tabItem {
                        Label("Szybkość pisania", systemImage: "bolt.fill")
                    }
                FirmwareView(flasher: flasher)
                    .tabItem {
                        Label("Firmware", systemImage: "cpu")
                    }
            }
        }
    }
}

// MARK: - Ekran 5x5 Matrix LED Editor
struct MatrixEditorView: View {
    @Binding var rows: [UInt8]
    var onToggle: ((Int, Int) -> Void)? = nil

    private let size = 5

    var body: some View {
        VStack(spacing: 8) {
            ZStack {
                RoundedRectangle(cornerRadius: 16)
                    .fill(Color(white: 0.12))
                    .frame(width: 210, height: 210)
                    .shadow(color: .black.opacity(0.3), radius: 6, x: 0, y: 3)

                VStack(spacing: 8) {
                    ForEach(0..<size, id: \.self) { r in
                        HStack(spacing: 8) {
                            ForEach(0..<size, id: \.self) { c in
                                let isOn = isPixelOn(row: r, col: c)
                                Button {
                                    togglePixel(row: r, col: c)
                                    onToggle?(r, c)
                                } label: {
                                    Circle()
                                        .fill(isOn ? Color.yellow : Color(white: 0.25))
                                        .frame(width: 28, height: 28)
                                        .shadow(color: isOn ? Color.yellow.opacity(0.8) : .clear, radius: 4)
                                        .overlay(
                                            Circle().stroke(Color.white.opacity(isOn ? 0.6 : 0.1), lineWidth: 1)
                                        )
                                }
                                .buttonStyle(.plain)
                            }
                        }
                    }
                }
            }
        }
    }

    private func isPixelOn(row: Int, col: Int) -> Bool {
        guard row < rows.count else { return false }
        return (rows[row] & (1 << (4 - col))) != 0
    }

    private func togglePixel(row: Int, col: Int) {
        guard row < rows.count else { return }
        rows[row] ^= (1 << (4 - col))
    }
}

private struct MatrixEditorTab: View {
    @ObservedObject var hub: HuckHubManager
    @State private var activeSlot = 0
    @State private var currentRows: [UInt8] = [0x1F, 0x15, 0x1F, 0x0E, 0x04]
    @State private var toastMessage = ""

    var body: some View {
        NavigationStack {
            Form {
                Section("Wybór slotu do edycji ikony") {
                    Picker("Slot", selection: $activeSlot) {
                        ForEach(0..<5) { idx in
                            let title = idx == 0 ? "Slot 1 (Klawiatura)" : "Slot \(idx + 1)"
                            Text(title).tag(idx)
                        }
                    }
                    .pickerStyle(.segmented)
                    .onChange(of: activeSlot) { newSlot in
                        loadSlotIcon(newSlot)
                        if hub.isConnected {
                            hub.selectSlot(newSlot)
                        }
                    }
                }

                Section {
                    VStack(alignment: .center, spacing: 14) {
                        Text("Dotknij diody, aby zapalić lub zgasić piksele na SPIKE Hub")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                            .multilineTextAlignment(.center)
                            .frame(maxWidth: .infinity)

                        MatrixEditorView(rows: $currentRows) { _, _ in
                            if hub.isConnected {
                                hub.setSlotIcon(slot: activeSlot, rows: currentRows)
                            }
                        }
                        .frame(maxWidth: .infinity)
                    }
                    .padding(.vertical, 8)
                } header: {
                    Text("Podgląd ekranu 5x5 SPIKE Hub (Slot \(activeSlot + 1))")
                }

                Section("Szablony ikon") {
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 8) {
                            ForEach(HuckPresets.matrixPresets) { preset in
                                Button {
                                    currentRows = preset.rows
                                    if hub.isConnected {
                                        hub.setSlotIcon(slot: activeSlot, rows: currentRows)
                                    }
                                } label: {
                                    VStack(spacing: 4) {
                                        Image(systemName: preset.iconName)
                                            .font(.title3)
                                        Text(preset.name)
                                            .font(.caption2)
                                    }
                                    .frame(minWidth: 70, minHeight: 54)
                                    .padding(.horizontal, 4)
                                    .background(Color(.secondarySystemBackground))
                                    .cornerRadius(8)
                                }
                                .buttonStyle(.plain)
                            }
                        }
                        .padding(.vertical, 4)
                    }
                }

                Section("Zapis i wyświetlenie") {
                    Button {
                        hub.setSlotIcon(slot: activeSlot, rows: currentRows) {
                            hub.selectSlot(activeSlot)
                            toastMessage = "Zapisano ikonę dla slotu \(activeSlot + 1)"
                        }
                    } label: {
                        Label("Wyślij i pokaż na hubie", systemImage: "sparkles")
                    }
                    .disabled(!hub.isConnected || hub.busy)

                    Button("Wyczyść ikonę tego slotu", role: .destructive) {
                        currentRows = [0x00, 0x00, 0x00, 0x00, 0x00]
                        if hub.isConnected {
                            hub.setSlotIcon(slot: activeSlot, rows: currentRows)
                        }
                    }
                    .disabled(!hub.isConnected || hub.busy)

                    if !toastMessage.isEmpty {
                        Text(toastMessage)
                            .font(.caption)
                            .foregroundStyle(.green)
                    }
                }

                Section("Jak to działa?") {
                    Text("Gdy przełączasz sloty przyciskami Lewo/Prawo na SPIKE Hub lub w aplikacji, ekran 5x5 natychmiast zapala wybraną ikonę. Dzięki temu od razu wiesz, który program jest uzbrojony.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
            .navigationTitle("Ekran 5x5 LED")
            .onAppear {
                loadSlotIcon(activeSlot)
            }
        }
    }

    private func loadSlotIcon(_ slot: Int) {
        if let stored = hub.slotIcons[slot], stored.count >= 5 {
            currentRows = stored
        } else if slot < HuckPresets.defaultIcons.count {
            currentRows = HuckPresets.defaultIcons[slot]
        }
    }
}

// MARK: - Przyspieszanie Pisania (Speed Settings Tab)
private struct SpeedSettingsTab: View {
    @ObservedObject var hub: HuckHubManager
    @State private var charDelay: Int = 12
    @State private var keyHold: Int = 4
    @State private var toastMessage = ""

    var body: some View {
        NavigationStack {
            Form {
                Section("Szybkość wpisywania znaków (USB HID)") {
                    ForEach(HuckPresets.speedPresets) { preset in
                        Button {
                            charDelay = preset.charDelay
                            keyHold = preset.keyHold
                            if hub.isConnected {
                                hub.setTypingSpeed(charDelayMs: charDelay, keyHoldMs: keyHold)
                            }
                        } label: {
                            HStack {
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(preset.name)
                                        .font(.headline)
                                        .foregroundStyle(charDelay == preset.charDelay ? .blue : .primary)
                                    Text(preset.subtitle)
                                        .font(.caption)
                                        .foregroundStyle(.secondary)
                                }
                                Spacer()
                                if charDelay == preset.charDelay {
                                    Image(systemName: "checkmark.circle.fill")
                                        .foregroundColor(.blue)
                                }
                            }
                        }
                        .buttonStyle(.plain)
                    }
                }

                Section("Własna regulacja milisekund") {
                    Stepper("Odstęp między znakami: \(charDelay) ms", value: $charDelay, in: 1...60)
                    Stepper("Czas przytrzymania klawisza: \(keyHold) ms", value: $keyHold, in: 1...30)

                    Button {
                        hub.setTypingSpeed(charDelayMs: charDelay, keyHoldMs: keyHold) {
                            toastMessage = "Zapisano szybkość: \(charDelay) ms na znak"
                        }
                    } label: {
                        Label("Zastosuj na hubie", systemImage: "bolt.fill")
                    }
                    .disabled(!hub.isConnected || hub.busy)

                    if !toastMessage.isEmpty {
                        Text(toastMessage)
                            .font(.caption)
                            .foregroundStyle(.green)
                    }
                }

                Section("Wskazówka bezpieczeństwa") {
                    Text("• Tryb Turbo (2 ms) wpisuje długie linki i komendy w ułamku sekundy.\n• Jeśli podłączasz hub do starszego komputera, maszyny wirtualnej lub wolnego terminala i system gubi litery, wybierz tryb Standardowy (12 ms) lub Bezpieczny (25 ms).")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
            .navigationTitle("Przyspieszanie pisania")
            .onAppear {
                charDelay = hub.typingSpeedMs
                keyHold = hub.keyHoldMs
            }
        }
    }
}

// MARK: - Aplikacje & Sloty (Flipper View)
private struct FlipperView: View {
    @ObservedObject var hub: HuckHubManager

    @State private var activeSlot = 0
    @State private var draftScript = ""
    @State private var draftBinary: Data? = nil
    @State private var draftBinaryName = ""
    @State private var downloadingBinName: String? = nil
    @State private var editorTab = EditorMode.templates

    @State private var urlText = "https://google.com"
    @State private var urlTargetMac = false

    @State private var commandText = "calc"
    @State private var commandTarget: HuckCommandTarget = .winRun

    @State private var modCtrl = false
    @State private var modShift = false
    @State private var modAlt = false
    @State private var modGui = true
    @State private var shortcutKey = "r"

    @State private var confirmResetAll = false
    @State private var confirmClearSlot = false
    @State private var showFileImporter = false
    @State private var importErrorMessage: String? = nil

    enum EditorMode: String, CaseIterable, Identifiable {
        case templates = "Szablony"
        case binApps = "Aplikacje .bin"
        case url = "Adres URL"
        case command = "Komenda"
        case shortcut = "Skrót klawiszy"
        case code = "Kod / Plik"
        var id: String { rawValue }
    }

    var body: some View {
        NavigationStack {
            Form {
                // Połączenie z hubem
                Section("Połączenie z SPIKE Hub") {
                    HStack {
                        VStack(alignment: .leading, spacing: 3) {
                            Text(hub.hubName)
                                .font(.headline)
                            Text(hub.statusMessage)
                                .font(.caption)
                                .foregroundStyle(hub.isConnected ? .green : .secondary)
                        }
                        Spacer()
                        if hub.connectionState == .ready {
                            Button("Rozłącz", role: .destructive) { hub.disconnect() }
                        } else if hub.connectionState == .scanning || hub.connectionState == .connecting {
                            ProgressView()
                        } else {
                            Button("Połącz") { hub.startScan() }
                                .buttonStyle(.borderedProminent)
                        }
                    }

                    if hub.isConnected {
                        HStack {
                            Label(
                                hub.usbConnected ? "Kabel USB podłączony" : "Brak kabla USB (podłącz)",
                                systemImage: hub.usbConnected ? "cable.connector" : "cable.connector.slash"
                            )
                            .font(.caption)
                            .foregroundStyle(hub.usbConnected ? .green : .orange)
                            Spacer()
                            Text("Szybkość: \(hub.typingSpeedMs) ms")
                                .font(.caption2)
                                .foregroundStyle(.secondary)
                        }
                    }
                }

                // Mechanizm slotów (Aplikacje na hubie)
                Section("Wybór slotu aplikacji na hubie") {
                    Picker("Slot", selection: $activeSlot) {
                        ForEach(0..<5) { idx in
                            let isProg = isSlotProgrammed(idx)
                            let label = idx == 0
                                ? "Slot 1 (Klawiatura)"
                                : "Slot \(idx + 1) \(isProg ? "●" : "○")"
                            Text(label).tag(idx)
                        }
                    }
                    .pickerStyle(.segmented)
                    .onChange(of: activeSlot) { newSlot in
                        loadSlot(newSlot)
                        if hub.isConnected {
                            hub.selectSlot(newSlot)
                        }
                    }

                    HStack {
                        if activeSlot == 0 {
                            Label("Stały slot: Klawiatura USB HID", systemImage: "keyboard")
                                .font(.caption)
                                .foregroundStyle(.blue)
                        } else if activeSlot > 0, let bin = draftBinary, HuckHubManager.isHuckBinary(bin) {
                            Label("Skompilowana aplikacja ARM (.bin)", systemImage: "memorychip")
                                .font(.caption)
                                .foregroundStyle(.purple)
                        } else if isSlotProgrammed(activeSlot) {
                            let isC = hub.isSlotCApp(activeSlot, draft: draftScript)
                            Label(
                                isC ? "Aplikacja Huba (.c) — wykona się na hubie" : "Klawiatura USB HID (DuckyScript)",
                                systemImage: isC ? "cpu" : "keyboard"
                            )
                            .font(.caption)
                            .foregroundStyle(isC ? .purple : .blue)
                        } else {
                            Text("Slot \(activeSlot + 1): Pusty slot (brak programu)")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                        Spacer()
                        if activeSlot > 0 && isSlotProgrammed(activeSlot) {
                            Button("Usuń program", role: .destructive) {
                                confirmClearSlot = true
                            }
                            .font(.caption)
                            .disabled(!hub.isConnected || hub.busy)
                        }
                    }
                }

                // Generator kodu / Wgrywanie
                Section("Treść programu / Generator") {
                    Picker("Tryb", selection: $editorTab) {
                        ForEach(EditorMode.allCases) { m in
                            Text(m.rawValue).tag(m)
                        }
                    }
                    .pickerStyle(.segmented)

                    switch editorTab {
                    case .templates:
                        ForEach(HuckPresets.all) { preset in
                            Button {
                                draftBinary = nil
                                draftBinaryName = ""
                                draftScript = preset.script
                            } label: {
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(preset.title).foregroundStyle(.primary)
                                    Text(preset.subtitle).font(.caption).foregroundStyle(.secondary)
                                }
                            }
                        }

                    case .binApps:
                        if activeSlot == 0 {
                            Text("Slot 1 jest zawsze zarezerwowany dla klawiatury USB HID. Wybierz Slot 2–5, aby wgrać skompilowaną aplikację .bin.")
                                .font(.caption)
                                .foregroundStyle(.orange)
                        } else {
                            Text("Gotowe skompilowane pliki ARM (.bin) z GitHuba — działają natywnie na procesorze huba (F4 i H5):")
                                .font(.caption)
                                .foregroundStyle(.secondary)

                            ForEach(HuckPresets.binApps) { item in
                                Button {
                                    Task { await downloadBinApp(item) }
                                } label: {
                                    HStack {
                                        VStack(alignment: .leading, spacing: 2) {
                                            Text(item.title).foregroundStyle(.primary)
                                            Text(item.subtitle).font(.caption).foregroundStyle(.secondary)
                                        }
                                        Spacer()
                                        if downloadingBinName == item.fileName {
                                            ProgressView()
                                        } else {
                                            Image(systemName: "icloud.and.arrow.down")
                                                .foregroundColor(.purple)
                                        }
                                    }
                                }
                                .disabled(downloadingBinName != nil)
                            }

                            Button {
                                showFileImporter = true
                            } label: {
                                Label("Wgraj własny plik .bin / .zip z iPhone'a", systemImage: "doc.badge.plus")
                            }
                        }

                    case .url:
                        TextField("https://...", text: $urlText)
                            .textInputAutocapitalization(.never)
                            .autocorrectionDisabled()
                        Toggle("Format macOS (Cmd+Space zamiast Win+R)", isOn: $urlTargetMac)
                        Button("Wstaw skrypt otwierania strony") {
                            draftBinary = nil
                            draftBinaryName = ""
                            draftScript = HuckPresets.buildURLScript(url: urlText, macOS: urlTargetMac)
                        }

                    case .command:
                        TextField("Polecenie (np. cmd, powershell, calc)", text: $commandText)
                            .textInputAutocapitalization(.never)
                            .autocorrectionDisabled()
                        Picker("Środowisko docelowe", selection: $commandTarget) {
                            ForEach(HuckCommandTarget.allCases) { t in
                                Text(t.rawValue).tag(t)
                            }
                        }
                        Button("Wstaw skrypt polecenia") {
                            draftBinary = nil
                            draftBinaryName = ""
                            draftScript = HuckPresets.buildCommandScript(command: commandText, target: commandTarget)
                        }

                    case .shortcut:
                        HStack {
                            Toggle("Ctrl", isOn: $modCtrl).toggleStyle(.button)
                            Toggle("Shift", isOn: $modShift).toggleStyle(.button)
                            Toggle("Alt", isOn: $modAlt).toggleStyle(.button)
                            Toggle("Win/Cmd", isOn: $modGui).toggleStyle(.button)
                        }
                        Picker("Klawisz", selection: $shortcutKey) {
                            ForEach(HuckPresets.specialKeys, id: \.self) { k in
                                Text(k).tag(k)
                            }
                        }
                        HStack {
                            Button("Zastąp skrypt") {
                                draftBinary = nil
                                draftBinaryName = ""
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
                                draftBinary = nil
                                draftBinaryName = ""
                                draftScript = draftScript.isEmpty ? line : draftScript + "\n" + line
                            }
                        }

                    case .code:
                        ScrollView(.horizontal, showsIndicators: false) {
                            HStack(spacing: 6) {
                                helperButton("STRINGLN ")
                                helperButton("DELAY 500")
                                helperButton("GUI r")
                                helperButton("hub_led(280, 100, 100);")
                                helperButton("delay_ms(400);")
                                helperButton("set_pixel(2, 2, 100);")
                            }
                        }

                        Button {
                            showFileImporter = true
                        } label: {
                            Label("Wgraj plik .bin / .c / .ducky / .zip", systemImage: "doc.badge.plus")
                        }
                    }
                }

                // Edytor kodu lub podgląd .bin dla danego slotu
                Section {
                    if activeSlot > 0, let bin = draftBinary, let info = HuckHubManager.parseBinInfo(bin) {
                        VStack(alignment: .leading, spacing: 6) {
                            HStack {
                                Image(systemName: "memorychip.fill")
                                    .foregroundColor(.purple)
                                Text(draftBinaryName.isEmpty ? "Skompilowana aplikacja ARM (.bin)" : draftBinaryName)
                                    .font(.headline)
                            }
                            Text("Nagłówek HBIN v\(info.abiVersion) • Rozmiar: \(info.fileBytes) / \(hub.maxScriptBytes) B")
                                .font(.caption)
                                .foregroundStyle(info.fileBytes > hub.maxScriptBytes ? .red : .secondary)
                            Text("Wejście: 0x\(String(info.entryOffset, radix: 16)) • GOT: \(info.gotCount) • RAM: \(info.totalRam) B")
                                .font(.caption2)
                                .foregroundStyle(.secondary)
                            Button("Przełącz na edytor tekstu (odrzuć .bin)", role: .destructive) {
                                draftBinary = nil
                                draftBinaryName = ""
                            }
                            .font(.caption)
                            .padding(.top, 4)
                        }
                        .padding(.vertical, 4)
                    } else {
                        TextEditor(text: $draftScript)
                            .font(.system(.footnote, design: .monospaced))
                            .frame(minHeight: 140)
                            .textInputAutocapitalization(.never)
                            .autocorrectionDisabled()

                        HStack {
                            Text(activeSlot > 0 && HuckHubManager.isCApp(draftScript)
                                 ? "Tryb aplikacji .c (LED, matryca 5x5, dźwięk, pętle for/while)"
                                 : "Tryb DuckyScript (GUI, CTRL, ALT, SHIFT, STRING, STRINGLN, DELAY)")
                                .font(.caption2)
                                .foregroundStyle(.secondary)
                            Spacer()
                            let byteCount = draftScript.utf8.count
                            Text("\(byteCount)/\(hub.maxScriptBytes) B")
                                .font(.caption2)
                                .foregroundStyle(byteCount > hub.maxScriptBytes ? .red : .secondary)
                        }
                    }
                } header: {
                    Text("Zawartość slotu \(activeSlot + 1)")
                }

                // Wysyłanie i zarządzanie
                Section("Wysyłanie i uruchamianie") {
                    Button {
                        if activeSlot > 0, let bin = draftBinary {
                            hub.saveSlotBinary(activeSlot, data: bin, icon: hub.slotIcons[activeSlot])
                        } else {
                            hub.saveSlot(activeSlot, script: draftScript, icon: hub.slotIcons[activeSlot])
                        }
                    } label: {
                        Label("Zapisz w slocie \(activeSlot + 1)", systemImage: "square.and.arrow.down")
                    }
                    .disabled(!hub.isConnected || hub.busy || currentPayloadByteCount > hub.maxScriptBytes)

                    Button {
                        if activeSlot > 0, let bin = draftBinary {
                            hub.saveAndRunSlotBinary(activeSlot, data: bin, icon: hub.slotIcons[activeSlot])
                        } else {
                            hub.saveAndRunSlot(activeSlot, script: draftScript, icon: hub.slotIcons[activeSlot])
                        }
                    } label: {
                        let isBin = activeSlot > 0 && draftBinary != nil
                        let isApp = activeSlot > 0 && HuckHubManager.isCApp(draftScript)
                        Label(
                            isBin ? "Zapisz i uruchom aplikację .bin"
                                  : (isApp ? "Zapisz i uruchom aplikację .c" : "Zapisz i uruchom po USB teraz"),
                            systemImage: "play.fill"
                        )
                    }
                    .disabled(!hub.isConnected || hub.busy || currentPayloadByteCount > hub.maxScriptBytes)

                    if hub.hubMode == 2 || hub.hubMode == 3 {
                        Button("Zatrzymaj aktualne działanie", role: .destructive) {
                            hub.stopRunning()
                        }
                    }

                    if activeSlot > 0 {
                        Button("Wyczyść / Usuń program ze slotu \(activeSlot + 1)", role: .destructive) {
                            confirmClearSlot = true
                        }
                        .disabled(!hub.isConnected || hub.busy)
                    }

                    Button("Przywróć domyślne 5 slotów", role: .destructive) {
                        confirmResetAll = true
                    }
                    .disabled(!hub.isConnected || hub.busy)
                }

                Section("Obsługa na samym hubie") {
                    Text("• Lewo / Prawo: zmiana slotu 1–5 (na ekranie 5x5 widać przypisaną ikonę).\n• Środkowy przycisk (klik): sprawdza wybrany slot i odpala go (Slot 1 = klawiatura USB; Sloty 2–5 = skompilowana aplikacja .bin, kod .c lub DuckyScript).\n• Tryb biały + Lewo i Prawo naraz: montuje huba jako dysk USB (HUCK-OS, kolor błękitny) z folderami SLOT1–SLOT5 do wrzucania plików .bin / .c / .txt (wyjście: Lewo+Prawo, Środkowy lub Bezpieczne wysuwanie).\n• Przytrzymaj 5 s: trwały zapis do pamięci flash i wyłączenie huba.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
            .navigationTitle("HuckOS Flipper")
            .fileImporter(
                isPresented: $showFileImporter,
                allowedContentTypes: [.data, .plainText, .zip],
                allowsMultipleSelection: false
            ) { result in
                handleFileImport(result)
            }
            .alert("Błąd pliku / pobierania", isPresented: Binding(
                get: { importErrorMessage != nil },
                set: { if !$0 { importErrorMessage = nil } }
            )) {
                Button("OK", role: .cancel) {}
            } message: {
                Text(importErrorMessage ?? "")
            }
            .alert("Wyczyścić program ze slotu \(activeSlot + 1)?", isPresented: $confirmClearSlot) {
                Button("Anuluj", role: .cancel) {}
                Button("Wyczyść", role: .destructive) {
                    hub.clearSlot(activeSlot) {
                        draftScript = ""
                        draftBinary = nil
                        draftBinaryName = ""
                    }
                }
            } message: {
                Text("Usunie to program i wygasi ikonę slotu na hubie.")
            }
            .alert("Przywrócić domyślne sloty?", isPresented: $confirmResetAll) {
                Button("Anuluj", role: .cancel) {}
                Button("Przywróć", role: .destructive) {
                    hub.resetAllSlots()
                }
            } message: {
                Text("Nadpisze to wszystkie 5 slotów domyślnymi aplikacjami.")
            }
            .onAppear {
                loadSlot(activeSlot)
            }
        }
    }

    private var currentPayloadByteCount: Int {
        if activeSlot > 0, let bin = draftBinary {
            return bin.count
        }
        return draftScript.utf8.count
    }

    private func helperButton(_ text: String) -> some View {
        Button(text) {
            draftBinary = nil
            draftBinaryName = ""
            if draftScript.isEmpty {
                draftScript = text
            } else if draftScript.hasSuffix("\n") {
                draftScript += text
            } else {
                draftScript += "\n" + text
            }
        }
        .font(.caption)
        .buttonStyle(.bordered)
    }

    private func isSlotProgrammed(_ idx: Int) -> Bool {
        guard idx < hub.slots.count else { return false }
        if idx == activeSlot {
            if idx > 0 && draftBinary != nil { return true }
            return !draftScript.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        }
        if idx > 0 && hub.slotBinaries[idx] != nil { return true }
        return !hub.slots[idx].trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    private func loadSlot(_ slot: Int) {
        if slot > 0, let bin = hub.slotBinaries[slot] {
            draftBinary = bin
            draftBinaryName = "Zapisana aplikacja .bin (Slot \(slot + 1))"
            draftScript = ""
        } else if slot < hub.slots.count {
            draftBinary = nil
            draftBinaryName = ""
            draftScript = hub.slots[slot]
        }
    }

    private func downloadBinApp(_ item: BinAppCatalogItem) async {
        guard activeSlot > 0 else { return }
        downloadingBinName = item.fileName
        defer { downloadingBinName = nil }
        do {
            var req = URLRequest(url: item.downloadURL)
            req.cachePolicy = .reloadIgnoringLocalCacheData
            let (data, response) = try await URLSession.shared.data(for: req)
            guard (response as? HTTPURLResponse)?.statusCode == 200 else {
                importErrorMessage = "Nie udało się pobrać \(item.fileName) z GitHuba (zbuduj najpierw wydanie apps-bin)."
                return
            }
            guard HuckHubManager.isHuckBinary(data) else {
                importErrorMessage = "Pobrany plik nie ma poprawnego nagłówka HBIN."
                return
            }
            draftBinary = data
            draftBinaryName = item.fileName
            draftScript = ""
        } catch {
            importErrorMessage = "Błąd pobierania: \(error.localizedDescription)"
        }
    }

    private func handleFileImport(_ result: Result<[URL], Error>) {
        guard case .success(let urls) = result, let fileURL = urls.first else { return }
        let scoped = fileURL.startAccessingSecurityScopedResource()
        defer { if scoped { fileURL.stopAccessingSecurityScopedResource() } }

        guard let data = try? Data(contentsOf: fileURL) else {
            importErrorMessage = "Nie można odczytać pliku"
            return
        }

        switch ScriptFileImporter.extractPayload(from: data, fileName: fileURL.lastPathComponent) {
        case .binary(let binData, let entryName):
            guard activeSlot > 0 else {
                importErrorMessage = "Pliki .bin można wgrywać tylko na Sloty 2–5 (Slot 1 to stała klawiatura USB)."
                return
            }
            draftBinary = binData
            draftBinaryName = entryName
            draftScript = ""
        case .text(let extracted):
            draftBinary = nil
            draftBinaryName = ""
            draftScript = extracted
            editorTab = .code
        case .none:
            importErrorMessage = "Nie udało się wyodrębnić poprawnego pliku .bin (HBIN) ani kodu ze wskazanego pliku."
        }
    }
}

// MARK: - Pomocnik odczytu plików .bin / .c / .ducky / .zip (STORE i DEFLATE)
enum ScriptFileImporter {
    enum ExtractedPayload {
        case binary(Data, String)
        case text(String)
    }

    static func extractPayload(from data: Data, fileName: String) -> ExtractedPayload? {
        if HuckHubManager.isHuckBinary(data) {
            return .binary(data, fileName)
        }
        if data.count > 30 && data[0] == 0x50 && data[1] == 0x4B && data[2] == 0x03 && data[3] == 0x04 {
            var offset = 0
            var fallbackText: String? = nil

            while offset + 30 <= data.count {
                guard data[offset] == 0x50 && data[offset + 1] == 0x4B &&
                      data[offset + 2] == 0x03 && data[offset + 3] == 0x04 else {
                    break
                }
                let compMethod = UInt16(data[offset + 8]) | (UInt16(data[offset + 9]) << 8)
                let compSize = Int(
                    UInt32(data[offset + 18]) |
                    (UInt32(data[offset + 19]) << 8) |
                    (UInt32(data[offset + 20]) << 16) |
                    (UInt32(data[offset + 21]) << 24)
                )
                let uncompSize = Int(
                    UInt32(data[offset + 22]) |
                    (UInt32(data[offset + 23]) << 8) |
                    (UInt32(data[offset + 24]) << 16) |
                    (UInt32(data[offset + 25]) << 24)
                )
                let nameLen = Int(UInt16(data[offset + 26]) | (UInt16(data[offset + 27]) << 8))
                let extraLen = Int(UInt16(data[offset + 28]) | (UInt16(data[offset + 29]) << 8))
                let nameStart = offset + 30
                let dataStart = nameStart + nameLen + extraLen

                let entryName: String
                if nameStart + nameLen <= data.count {
                    entryName = String(data: data.subdata(in: nameStart..<(nameStart + nameLen)), encoding: .utf8) ?? ""
                } else {
                    entryName = ""
                }

                if dataStart + compSize <= data.count && compSize > 0 {
                    var extractedData: Data? = nil
                    if compMethod == 0 {
                        extractedData = data.subdata(in: dataStart..<(dataStart + compSize))
                    } else if compMethod == 8 {
                        let outCap = max(uncompSize + 64, compSize * 4)
                        let compSlice = data.subdata(in: dataStart..<(dataStart + compSize))
                        var dst = [UInt8](repeating: 0, count: outCap)
                        let decodedCount = compSlice.withUnsafeBytes { rawBuf -> Int in
                            guard let srcPtr = rawBuf.baseAddress?.assumingMemoryBound(to: UInt8.self) else {
                                return 0
                            }
                            return compression_decode_buffer(&dst, outCap, srcPtr, compSlice.count, nil, COMPRESSION_ZLIB)
                        }
                        if decodedCount > 0 {
                            extractedData = Data(dst[0..<decodedCount])
                        }
                    }

                    if let extractedData {
                        if HuckHubManager.isHuckBinary(extractedData) {
                            return .binary(extractedData, entryName.isEmpty ? fileName : entryName)
                        }
                        if let text = String(data: extractedData, encoding: .utf8) {
                            if entryName.hasSuffix(".c") || entryName.hasSuffix(".h") || entryName.hasSuffix(".ducky") {
                                return .text(text)
                            }
                            if fallbackText == nil && !entryName.hasPrefix("__MACOSX") {
                                fallbackText = text
                            }
                        }
                    }
                }
                offset = max(offset + 30, dataStart + compSize)
            }

            if let fallbackText {
                return .text(fallbackText)
            }
        }

        if let text = String(data: data, encoding: .utf8)
            ?? String(data: data, encoding: .ascii)
            ?? String(data: data, encoding: .isoLatin1) {
            return .text(text)
        }
        return nil
    }
}

// MARK: - Widok wgrywania firmware'u (Firmware View)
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
                Section("SPIKE Prime Hub (USB HID Flipper)") {
                    Text("Dla SPIKE Prime wgraj plik huck-os-spikehub-f4-pybricks.zip (lub huck-os-spikehub-pybricks.zip) przez przeglądarkę na code.pybricks.com (Install Pybricks Firmware → Advanced → Custom firmware).")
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
