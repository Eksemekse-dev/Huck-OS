import SwiftUI
import UniformTypeIdentifiers

@main
struct HuckOSApp: App {
    var body: some Scene {
        WindowGroup { ContentView() }
    }
}

struct ContentView: View {
    @StateObject private var flasher = Flasher()
    @StateObject private var log = LogReader()
    @State private var firmware: Data?
    @State private var source = "Nie pobrano"
    @State private var downloading = false
    @State private var picking = false

    private let url = URL(string: "https://github.com/Eksemekse-dev/Huck-OS/releases/download/firmware/huck-os-cityhub.bin")!

    var body: some View {
        NavigationStack {
            Form {
                Section("1. Firmware") {
                    Text(source)
                    Button(downloading ? "Pobieram…" : "Pobierz z GitHuba") {
                        Task { await download() }
                    }
                    .disabled(downloading || flasher.busy)
                    Button("Wybierz plik .bin") { picking = true }
                        .disabled(flasher.busy)
                }
                Section("2. Przygotuj huba") {
                    Text("Wyłącz huba. Potem przytrzymaj zielony przycisk, aż światło zacznie migać na fioletowo, i trzymaj, aż aplikacja się połączy.")
                }
                Section("3. Wgrywanie") {
                    Button("Wgraj na huba") {
                        if let firmware { flasher.start(firmware) }
                    }
                    .disabled(firmware == nil || flasher.busy)
                    if flasher.busy {
                        ProgressView(value: flasher.progress)
                        Button("Anuluj", role: .destructive) { flasher.cancel() }
                    }
                    Text(flasher.status)
                }
                Section("Log z huba") {
                    Text("Po nieudanej próbie nie wyłączaj huba. Przytrzymaj przycisk 2 sekundy, aż zacznie migać na zielono.")
                    Button(log.busy ? "Czytam…" : "Pobierz log") { log.start() }
                        .disabled(log.busy || flasher.busy)
                    Text(log.status)
                    if !log.text.isEmpty {
                        ShareLink("Udostępnij log", item: log.text)
                        Button("Kopiuj log") { UIPasteboard.general.string = log.text }
                        Text(log.text)
                            .font(.system(.caption2, design: .monospaced))
                            .textSelection(.enabled)
                    }
                }
            }
            .navigationTitle("HuckOS")
            .fileImporter(isPresented: $picking, allowedContentTypes: [.data]) { result in
                open(result)
            }
        }
    }

    private func download() async {
        downloading = true
        defer { downloading = false }
        do {
            var request = URLRequest(url: url)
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
