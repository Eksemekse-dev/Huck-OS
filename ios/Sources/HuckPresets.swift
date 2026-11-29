import Foundation

struct HuckPreset: Identifiable {
    let id = UUID()
    let title: String
    let subtitle: String
    let script: String
}

enum HuckCommandTarget: String, CaseIterable, Identifiable {
    case winRun = "Win+R"
    case winCmd = "CMD"
    case winPowerShell = "PowerShell"
    case macTerminal = "macOS Terminal"
    case linuxTerminal = "Linux Terminal"

    var id: String { rawValue }
}

enum HuckPresets {
    static let all: [HuckPreset] = [
        HuckPreset(
            title: "Otwórz stronę (Windows)",
            subtitle: "Win+R → https://google.com → Enter",
            script: "GUI r\nDELAY 800\nSTRINGLN https://google.com"
        ),
        HuckPreset(
            title: "Otwórz stronę (macOS)",
            subtitle: "Cmd+Space → adres → Enter",
            script: "GUI SPACE\nDELAY 500\nSTRINGLN https://google.com"
        ),
        HuckPreset(
            title: "Wiersz poleceń (CMD)",
            subtitle: "Otwiera okno cmd.exe",
            script: "GUI r\nDELAY 800\nSTRINGLN cmd"
        ),
        HuckPreset(
            title: "PowerShell",
            subtitle: "Otwiera okno PowerShell",
            script: "GUI r\nDELAY 800\nSTRINGLN powershell"
        ),
        HuckPreset(
            title: "Menedżer zadań",
            subtitle: "Skrót Ctrl+Shift+Esc",
            script: "CTRL SHIFT ESC"
        ),
        HuckPreset(
            title: "Zablokuj ekran (Win)",
            subtitle: "Skrót Win+L",
            script: "GUI l"
        ),
        HuckPreset(
            title: "Terminal (Linux)",
            subtitle: "Skrót Ctrl+Alt+T",
            script: "CTRL ALT t"
        ),
        HuckPreset(
            title: "Zamknij okno",
            subtitle: "Skrót Alt+F4",
            script: "ALT F4"
        ),
    ]

    static let specialKeys: [String] = [
        "r", "l", "d", "t", "c", "v", "x", "a", "w",
        "ENTER", "SPACE", "TAB", "ESC", "BACKSPACE", "DELETE",
        "F1", "F2", "F4", "F5", "F11", "F12",
        "UP", "DOWN", "LEFT", "RIGHT",
    ]

    static func buildURLScript(url: String, macOS: Bool) -> String {
        let clean = url.trimmingCharacters(in: .whitespacesAndNewlines)
        if macOS {
            return "GUI SPACE\nDELAY 500\nSTRINGLN \(clean)"
        }
        return "GUI r\nDELAY 800\nSTRINGLN \(clean)"
    }

    static func buildCommandScript(command: String, target: HuckCommandTarget) -> String {
        let cmd = command.trimmingCharacters(in: .whitespacesAndNewlines)
        switch target {
        case .winRun:
            return "GUI r\nDELAY 800\nSTRINGLN \(cmd)"
        case .winCmd:
            return "GUI r\nDELAY 800\nSTRINGLN cmd\nDELAY 900\nSTRINGLN \(cmd)"
        case .winPowerShell:
            return "GUI r\nDELAY 800\nSTRINGLN powershell\nDELAY 1100\nSTRINGLN \(cmd)"
        case .macTerminal:
            return "GUI SPACE\nDELAY 500\nSTRINGLN Terminal\nDELAY 900\nSTRINGLN \(cmd)"
        case .linuxTerminal:
            return "CTRL ALT t\nDELAY 900\nSTRINGLN \(cmd)"
        }
    }

    static func buildShortcutLine(ctrl: Bool, shift: Bool, alt: Bool, gui: Bool, key: String) -> String {
        var parts: [String] = []
        if ctrl { parts.append("CTRL") }
        if shift { parts.append("SHIFT") }
        if alt { parts.append("ALT") }
        if gui { parts.append("GUI") }
        if !key.isEmpty { parts.append(key) }
        return parts.joined(separator: " ")
    }
}
