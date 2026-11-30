# Huck-OS (SPIKE Hub — LEGO Flipper USB HID)

Firmware dla **LEGO SPIKE Prime Hub (45601)** / **MINDSTORMS Robot Inventor (51515)** wraz z aplikacją **iOS HuckOS**: hub działa po kablu USB jako programowalna klawiatura **USB HID** (w stylu Flipper Zero / BadUSB) z **5 niezależnymi slotami aplikacji**, własnymi **ikonami na ekranie 5×5 LED**, regulacją **przyspieszania pisania (do 2 ms na znak)** oraz możliwością wgrywania i usuwania programów bezpośrednio z iPhone'a (w tym z plików `.c`, `.ducky`, `.txt` i archiwów `.zip`).

Oparty na [Pybricks](https://github.com/pybricks/pybricks-micropython) (licencja MIT).

## Przyciski na hubie i ekran 5×5 LED

| Gest | Działanie | Światło / Ekran 5×5 |
|---|---|---|
| Lewo / Prawo | wybiera aktywny slot 1–5 | Wyświetla zapisaną dla tego slotu ikonę 5×5 LED |
| nic | czeka w spoczynku (zwykłe USB Pybricks) | białe światło przycisku |
| Lewo + Prawo naraz (w trybie białym) | zamienia hub w **dysk USB (`HUCK-OS`)** z folderami `SLOT1`–`SLOT5` (wrzucanie `.bin` / `.c` / `.txt` bez kabla BLE); wyjście: Lewo+Prawo, Środkowy lub wysunięcie | błękitne światło (miga przy zapisie) + ikona dysku 5×5 |
| klik środkowego | sprawdza wybrany slot i go odpala (Slot 1 = klawiatura USB HID; Sloty 2–5 = plik `.bin`, kod `.c` lub DuckyScript po USB) | czerwone światło (USB) lub fioletowe (aplikacja `.bin`/`.c`) |
| klik w trybie pracy | przerywa wykonywanie klawiatury lub aplikacji i wraca do spoczynku | białe |
| przytrzymanie 2 s / przycisk BT | tryb aplikacji (łączenie z aplikacją iOS HuckOS) | zielone miganie (ciągłe po połączeniu) |
| przytrzymanie środkowego 5 s | trwale zapisuje sloty i ikony do flasha i wyłącza huba | miga na niebiesko |

## Nowe funkcje w systemie aplikacji

1. **Ekran 5×5 LED (Własne ikony slotów):**
   - W aplikacji na iOS w zakładce **Ekran 5×5 LED** można zaznaczać poszczególne piksele (siatka 25 diod) lub wybrać gotowy szablon (Klawiatura, Terminal `>_`, PowerShell `P`, Web `W`, Błyskawica ⚡, Czaszka 💀, Kłódka 🔒, Serce ❤️, Gwiazda ⭐, Cyfry 1–5).
   - Zmiana slotu na hubie przyciskami Lewo/Prawo natychmiast zapala na ekranie LED przypisaną do niego ikonę.

2. **Przyspieszanie pisania (USB HID Timing):**
   - W zakładce **Szybkość pisania** można ustawić opóźnienie między znakami:
     - ⚡ **Turbo (2 ms):** Błyskawiczne wstrzykiwanie tekstu (setki znaków/s) dla nowoczesnych systemów Windows 11 / macOS / Linux.
     - 🚀 **Szybkie (6 ms):** Bardzo szybkie i bezpieczne.
     - ⏱️ **Standardowe (12 ms):** Domyślna prędkość uniwersalna.
     - 🛡️ **Bezpieczne (25 ms):** Dla starszych lub wolniejszych maszyn.
     - Płynny suwak 1–60 ms.

3. **Skompilowane aplikacje ARM `.bin` (HBIN) i zarządzanie slotami (do 4095 B na slot):**
   - **Slot 1:** Główny, stały program klawiatury USB HID.
   - **Sloty 2–5:** Własne programy użytkownika:
     - **Natywne pliki `.bin` (ARM Thumb-2 `HBIN`)** — kompilowane z pełnego C (`./tools/build_app.sh plik.c`, z API diody RGB, matrycy 5×5, głośnika, przycisków i klawiatury USB HID) albo pobierane w aplikacji iOS z wydania `apps-bin`.
     - **Aplikacje `.c` (Mini-C)** uruchamiane bezpośrednio na hubie.
     - **Skrypty DuckyScript** po kablu USB.
   - **Usuwanie programów:** Możliwość wyczyszczenia poszczególnych slotów jednym kliknięciem (przycisk *Usuń program*).
   - **Wgrywanie z pliku / ZIP:** Import plików `.bin`, `.c`, `.ducky`, `.txt` oraz archiwów `.zip` (`STORE` i `DEFLATE`).

## Obsługiwany język skryptów (`.bin`, `.c` oraz DuckyScript)

Każdy ze slotów mieści do **4095 bajtów**:
- `STRING tekst` — wpisuje tekst z ustawioną szybkością
- `STRINGLN tekst` — wpisuje tekst i wciska `Enter`
- `DELAY 800` — pauza w milisekundach
- `DEFAULT_DELAY 20` — zmiana domyślnego opóźnienia
- `GUI r`, `GUI SPACE`, `CTRL SHIFT ESC`, `CTRL ALT t`, `ALT F4` — skróty i kombinacje
- Modyfikatory: `CTRL`, `SHIFT`, `ALT`, `GUI`/`CMD`/`WINDOWS`/`SUPER`
- Klawisze: `ENTER`, `SPACE`, `TAB`, `ESC`, `BACKSPACE`, `DELETE`, `INSERT`, `HOME`, `PAGEUP`, `PAGEDOWN`, `UP`/`DOWN`/`LEFT`/`RIGHT`, `F1`–`F12`, `a`–`z`, `0`–`9`
- `REM komentarz` / `# komentarz`

## Domyślne 5 slotów

1. **Slot 1 (Klawiatura):** `Win+R` → `https://google.com`
2. **Slot 2 (Terminal):** `Win+R` → `cmd`
3. **Slot 3 (PowerShell):** `Win+R` → `powershell`
4. **Slot 4 (macOS Web):** `Cmd+Space` → `https://google.com`
5. **Slot 5 (System):** `Ctrl+Shift+Esc` (Menedżer zadań)

## Instalacja

1. **Firmware SPIKE Hub:** pobierz `huck-os-spikehub-f4-pybricks.zip` z wydania [`firmware-spike`](https://github.com/Eksemekse-dev/Huck-OS/releases/tag/firmware-spike) i wgraj przez [code.pybricks.com](https://code.pybricks.com) (*Install Pybricks Firmware → Advanced → Custom firmware*).
2. **Aplikacja iOS:** pobierz `HuckOS-unsigned.ipa` z wydania [`app`](https://github.com/Eksemekse-dev/Huck-OS/releases/tag/app), podpisz i zainstaluj na iPhonie.
3. **Połączenie:** przytrzymaj środkowy przycisk na hubie przez 2 s (miga na zielono), kliknij **Połącz** w aplikacji iOS.

*Pamiętaj: aby zapisać sloty i ikony trwale w pamięci flash, wyłącz huba przytrzymując środkowy przycisk przez 5 s.*
