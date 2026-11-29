# Huck-OS (SPIKE Hub — LEGO Flipper USB HID)

Firmware dla **LEGO SPIKE Prime Hub (45601)** / **MINDSTORMS Robot Inventor (51515)** wraz z aplikacją **iOS HuckOS**: hub działa po kablu USB jako programowalna klawiatura **USB HID** (w stylu Flipper Zero / BadUSB) z **5 niezależnymi slotami** przechowywanymi w pamięci flash i konfigurowanymi przez Bluetooth z iPhone'a.

Oparty na [Pybricks](https://github.com/pybricks/pybricks-micropython) (licencja MIT).

## Przyciski na hubie

| Gest | Działanie | Światło (przycisk środkowy i BT) |
|---|---|---|
| Lewo / Prawo | wybiera aktywny slot 1–5 (widać na matrycy 5×5) | — |
| nic | czeka (zwykłe USB Pybricks, BT wyłączony) | białe |
| klik środkowego | uruchamia wybrany slot po kablu USB jako klawiaturę HID | czerwone |
| klik w trybie czerwonym | przerywa i wraca do trybu białego | białe |
| przytrzymanie 2 s lub przycisk Bluetooth | tryb aplikacji (łączenie z aplikacją iOS HuckOS lub `code.pybricks.com`) | miga na zielono (ciągłe po połączeniu) |
| przytrzymanie środkowego 5 s | zapisuje sloty do flasha i wyłącza huba | miga na niebiesko |

## Obsługiwany język skryptów (DuckyScript)

Każdy z 5 slotów mieści do 383 znaków skryptu (konfigurowane w aplikacji iOS przez kreator URL / Komend / Skrótów lub ręcznie):

- `STRING tekst` — wpisuje tekst
- `STRINGLN tekst` — wpisuje tekst i wciska `Enter`
- `DELAY 800` — czeka podaną liczbę milisekund
- `DEFAULT_DELAY 40` — domyślna przerwa między liniami
- `GUI r`, `GUI SPACE`, `CTRL SHIFT ESC`, `CTRL ALT t`, `ALT F4`, `CTRL c` — dowolne kombinacje modyfikatorów (`CTRL`, `SHIFT`, `ALT`, `GUI`/`CMD`) i klawiszy (`ENTER`, `SPACE`, `TAB`, `ESC`, `BACKSPACE`, `DELETE`, `UP`/`DOWN`/`LEFT`/`RIGHT`, `F1`–`F12`, `a`–`z`, `0`–`9`)
- `REM komentarz` / `# komentarz` — komentarz

## Domyślne 5 slotów (po pierwszym uruchomieniu)

1. **Slot 1:** `Win+R` → `https://google.com`
2. **Slot 2:** `Win+R` → `cmd`
3. **Slot 3:** `Win+R` → `powershell`
4. **Slot 4:** `Cmd+Space` → `https://google.com` (macOS)
5. **Slot 5:** `Ctrl+Shift+Esc` (Menedżer zadań Windows)

## Instalacja

1. **Firmware SPIKE Hub:** pobierz `huck-os-spikehub-f4-pybricks.zip` (dla standardowego SPIKE Prime F4, lub `-h5-` dla nowszej rewizji H5) z wydania [`firmware-spike`](https://github.com/Eksemekse-dev/Huck-OS/releases/tag/firmware-spike) i wgraj przez [code.pybricks.com](https://code.pybricks.com) (*Install Pybricks Firmware → Advanced → Custom firmware*).
2. **Aplikacja iOS:** pobierz `HuckOS-unsigned.ipa` z wydania [`app`](https://github.com/Eksemekse-dev/Huck-OS/releases/tag/app), podpisz i zainstaluj na iPhonie.
3. **Parowanie z iPhonem:** przytrzymaj środkowy przycisk na hubie przez 2 s (lub kliknij przycisk Bluetooth), aż dioda zacznie migać na zielono, a następnie w aplikacji **HuckOS → Flipper** naciśnij **Połącz**.

*Uwaga: po zapisaniu nowych skryptów z aplikacji iOS działają one od razu z RAM; aby utrwalić je w pamięci flash na kolejne włączenia, wyłącz huba normalnie przytrzymując środkowy przycisk przez 5 s.*
