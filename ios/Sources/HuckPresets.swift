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

struct MatrixIconPreset: Identifiable {
    let id = UUID()
    let name: String
    let iconName: String
    let rows: [UInt8] // 5 rows, bits 4..0
}

struct SpeedPreset: Identifiable {
    let id = UUID()
    let name: String
    let subtitle: String
    let charDelay: Int
    let keyHold: Int
}

struct BinAppCatalogItem: Identifiable {
    let id = UUID()
    let title: String
    let subtitle: String
    let fileName: String

    var downloadURL: URL {
        URL(string: "https://github.com/Eksemekse-dev/Huck-OS/releases/download/apps-bin/\(fileName)")!
    }
}

enum HuckPresets {
    static let binApps: [BinAppCatalogItem] = [
        BinAppCatalogItem(
            title: "Fioletowa dioda LED (.bin)",
            subtitle: "Skompilowana aplikacja ARM: mruga centralną diodą na fioletowo",
            fileName: "purple_blink_bin.bin"
        ),
        BinAppCatalogItem(
            title: "Tęcza RGB + Beep (.bin)",
            subtitle: "Skompilowana aplikacja ARM: płynna tęcza RGB i dźwięki",
            fileName: "rainbow_beep_bin.bin"
        ),
        BinAppCatalogItem(
            title: "Interaktywne 5x5 LED (.bin)",
            subtitle: "Skompilowana aplikacja ARM: steruj kolumną 5x5 przyciskami Lewo/Prawo",
            fileName: "matrix_anim_bin.bin"
        ),
        BinAppCatalogItem(
            title: "USB HID + Dioda + Beep (.bin)",
            subtitle: "Skompilowana aplikacja ARM: otwiera CMD po USB i sygnalizuje diodą",
            fileName: "usb_hid_combo_bin.bin"
        ),
    ]

    static let defaultIcons: [[UInt8]] = [
        // Slot 0: Klawiatura
        [0x1F, 0x15, 0x1F, 0x0E, 0x04],
        // Slot 1: Terminal >_
        [0x10, 0x08, 0x04, 0x08, 0x13],
        // Slot 2: Narzędzie P (PowerShell)
        [0x1E, 0x11, 0x1E, 0x10, 0x10],
        // Slot 3: Web W (Strona www)
        [0x11, 0x11, 0x15, 0x1B, 0x0A],
        // Slot 4: Wykrzyknik ! (Menedżer zadań)
        [0x04, 0x04, 0x04, 0x00, 0x04],
    ]

    static let matrixPresets: [MatrixIconPreset] = [
        MatrixIconPreset(name: "Klawiatura", iconName: "keyboard", rows: [0x1F, 0x15, 0x1F, 0x0E, 0x04]),
        MatrixIconPreset(name: "Terminal", iconName: "chevron.right", rows: [0x10, 0x08, 0x04, 0x08, 0x13]),
        MatrixIconPreset(name: "PowerShell", iconName: "p.square", rows: [0x1E, 0x11, 0x1E, 0x10, 0x10]),
        MatrixIconPreset(name: "Strona WWW", iconName: "globe", rows: [0x11, 0x11, 0x15, 0x1B, 0x0A]),
        MatrixIconPreset(name: "Alert / !", iconName: "exclamationmark", rows: [0x04, 0x04, 0x04, 0x00, 0x04]),
        MatrixIconPreset(name: "Błyskawica ⚡", iconName: "bolt.fill", rows: [0x06, 0x0C, 0x1F, 0x03, 0x06]),
        MatrixIconPreset(name: "Czaszka 💀", iconName: "figure.walk", rows: [0x0E, 0x1F, 0x15, 0x0E, 0x0A]),
        MatrixIconPreset(name: "Kłódka 🔒", iconName: "lock.fill", rows: [0x0E, 0x0A, 0x1F, 0x1B, 0x1F]),
        MatrixIconPreset(name: "Serce ❤️", iconName: "heart.fill", rows: [0x0A, 0x1F, 0x1F, 0x0E, 0x04]),
        MatrixIconPreset(name: "Gwiazda ⭐", iconName: "star.fill", rows: [0x04, 0x15, 0x0E, 0x15, 0x04]),
        MatrixIconPreset(name: "Odtwórz ▶️", iconName: "play.fill", rows: [0x10, 0x18, 0x1C, 0x18, 0x10]),
        MatrixIconPreset(name: "Cyfra 1", iconName: "1.circle", rows: [0x04, 0x0C, 0x04, 0x04, 0x0E]),
        MatrixIconPreset(name: "Cyfra 2", iconName: "2.circle", rows: [0x1E, 0x02, 0x1E, 0x10, 0x1F]),
        MatrixIconPreset(name: "Cyfra 3", iconName: "3.circle", rows: [0x1E, 0x02, 0x0E, 0x02, 0x1E]),
        MatrixIconPreset(name: "Cyfra 4", iconName: "4.circle", rows: [0x12, 0x12, 0x1F, 0x02, 0x02]),
        MatrixIconPreset(name: "Cyfra 5", iconName: "5.circle", rows: [0x1F, 0x10, 0x1E, 0x01, 0x1E]),
        MatrixIconPreset(name: "Wyczyść", iconName: "trash", rows: [0x00, 0x00, 0x00, 0x00, 0x00]),
    ]

    static let speedPresets: [SpeedPreset] = [
        SpeedPreset(
            name: "Turbo ⚡",
            subtitle: "2 ms (ekstremalna szybkość, setki znaków/s)",
            charDelay: 2,
            keyHold: 2
        ),
        SpeedPreset(
            name: "Szybkie 🚀",
            subtitle: "6 ms (bardzo szybkie i stabilne)",
            charDelay: 6,
            keyHold: 3
        ),
        SpeedPreset(
            name: "Standardowe ⏱️",
            subtitle: "12 ms (domyślne, uniwersalna zgodność)",
            charDelay: 12,
            keyHold: 4
        ),
        SpeedPreset(
            name: "Bezpieczne 🛡️",
            subtitle: "25 ms (dla starszych i wolniejszych komputerów)",
            charDelay: 25,
            keyHold: 8
        ),
    ]

    static let all: [HuckPreset] = [
        HuckPreset(
            title: "Aplikacja C: Fioletowa dioda LED",
            subtitle: "Mruga diodą na fioletowo na hubie (Sloty 2–5)",
            script: """
            #include <pbdrv/led.h>
            #include <pbio/color.h>
            #include <pbio/os.h>

            #define PBIO_COLOR_PURPLE_VIOLET PBIO_COLOR_ENCODE(280, 100, 100)

            pbio_error_t purple_blink_thread(pbio_os_state_t *state, void *context) {
                static pbdrv_led_dev_t *status_led = NULL;
                static pbio_os_timer_t timer;
                static uint8_t step = 0;
                static bool light_on = false;

                PBIO_OS_ASYNC_BEGIN(state);

                pbdrv_led_get_dev(0, &status_led);

                for (step = 0; step < 20; step++) {
                    light_on = !light_on;
                    if (light_on) {
                        pbdrv_led_set_hsv(status_led, PBIO_COLOR_PURPLE_VIOLET);
                    } else {
                        pbdrv_led_set_hsv(status_led, PBIO_COLOR_NONE);
                    }
                    PBIO_OS_AWAIT_MS(state, &timer, 400);
                }

                pbdrv_led_set_hsv(status_led, PBIO_COLOR_NONE);
                PBIO_OS_ASYNC_END(PBIO_SUCCESS);
            }
            """
        ),
        HuckPreset(
            title: "Aplikacja C: Tęcza RGB + Beep",
            subtitle: "Płynna tęcza diody huba i sygnał dźwiękowy (Sloty 2–5)",
            script: """
            #include <pbdrv/led.h>
            #include <pbdrv/sound.h>
            #include <pbio/color.h>
            #include <pbio/os.h>

            void app(void) {
                pbdrv_beep_start(880, 80);
                delay_ms(120);
                pbdrv_sound_stop();
                for (int h = 0; h < 360; h = h + 10) {
                    hub_led(h, 100, 100);
                    delay_ms(60);
                }
                hub_led(0, 0, 0);
            }
            """
        ),
        HuckPreset(
            title: "Aplikacja C: Animacja 5x5 LED",
            subtitle: "Animuje piksele na matrycy 5x5 huba (Sloty 2–5)",
            script: """
            #include <pbio/light_matrix.h>
            #include <pbio/os.h>

            void app(void) {
                clear_matrix();
                for (int r = 0; r < 5; r++) {
                    for (int c = 0; c < 5; c++) {
                        set_pixel(r, c, 100);
                        delay_ms(70);
                    }
                }
                delay_ms(300);
                clear_matrix();
            }
            """
        ),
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
