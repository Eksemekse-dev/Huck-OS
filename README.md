# Huck-OS (SPIKE Hub — USB HID)

Firmware dla **LEGO SPIKE Prime Hub (45601)** / **MINDSTORMS Robot Inventor (51515)**: po podłączeniu kablem USB do komputera hub przedstawia się jako standardowa klawiatura **USB HID** (`keyboard`, VID `0x1209`, PID `0x484B`) i otwiera stronę w Windows (`Win+R` → adres → `Enter`).

Oparty na [Pybricks](https://github.com/pybricks/pybricks-micropython) (licencja MIT) oraz gałęzi `city-hub-keyboard` z Huck-OS.

**Status: prototyp wygenerowany na bazie Pybricks `922d142e`, wymaga zbudowania w GitHub Actions i przetestowania na fizycznym hubie.** Adres jest na razie wpisany na stałe w `lib/pbio/include/huck.h`: `https://google.com`.

## Przyciski (hub włączony)

| Gest | Działanie | Światło (przycisk środkowy i BT) |
|---|---|---|
| nic | czeka (normalne USB Pybricks, Bluetooth wyłączony) | białe |
| klik środkowego | przełącza tryb klawiatury USB HID (po wykryciu przez PC wpisuje adres raz i wraca do białego) | czerwone |
| klik w trybie czerwonym | wyłącza tryb klawiatury i przywraca zwykłe USB | białe |
| przytrzymanie środkowego 2 s lub klik przycisku Bluetooth | tryb aplikacji (BLE + USB Pybricks dla `code.pybricks.com`) | miga na zielono (ciągłe po połączeniu) |
| przytrzymanie środkowego 5 s | wyłącza hub | miga na niebiesko |

## Jak działa emulacja klawiatury po kablu USB

1. W trybie domyślnym (białym) i aplikacji (zielonym) port USB działa jako standardowe połączenie Pybricks (`USBD_Pybricks_ClassDriver`), dzięki czemu możesz normalnie łączyć się z `code.pybricks.com`.
2. Po przełączeniu na tryb czerwony (`HUCK_MODE_KEYBOARD`) sterownik `usb_stm32.c` rozłącza na 150 ms stos USB i ponownie inicjalizuje kontroler z deskryptorem **USB HID Boot Keyboard** (`USBD_Huck_HID_ClassDriver`).
3. Jeśli kabel USB jest już podłączony (lub zostanie podłączony w trybie czerwonym), komputer rozpoznaje standardową klawiaturę USB bez żadnych dodatkowych sterowników.
4. Po ok. 1,2 s od konfiguracji USB hub wysyła sekwencję: `Win+R` → `https://google.com` → `Enter`, po czym wraca do trybu białego i zwykłego profilu USB.

## Instalacja na SPIKE Prime Hub

1. Wrzuć pliki z folderu `huck-os-spikehub/` do nowej gałęzi w repozytorium `Eksemekse-dev/Huck-OS` (np. `spike-hub-keyboard`) i uruchom workflow **Build SPIKE Hub firmware** w zakładce **Actions** (lub poczekaj po pushu).
2. Pobierz z artefaktu lub wydania `firmware-spike`:
   - `huck-os-spikehub-f4-pybricks.zip` — dla klasycznego SPIKE Prime / Robot Inventor (STM32F4, prawie wszystkie huby) do wgrania przez [code.pybricks.com](https://code.pybricks.com) (*Install Pybricks Firmware → Advanced → Custom firmware*).
   - `huck-os-spikehub-h5-pybricks.zip` — dla nowszej rewizji sprzętowej STM32H5.
   - `huck-os-spikehub-pybricks.zip` — połączona paczka wielowariantowa (3.0.0) dla nowszych narzędzi Pybricks (`pybricksdev`).

Powrót do oryginału: przywrócenie oficjalnego firmware w Pybricks Code albo w aplikacji LEGO Education SPIKE.
