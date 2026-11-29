# Huck-OS

Firmware dla LEGO City Hub (88009): hub udaje klawiaturę Bluetooth i otwiera stronę w Windows.
Oparty na [Pybricks](https://github.com/pybricks/pybricks-micropython) (licencja MIT).

**Status: prototyp, nietestowany na sprzęcie.** Adres jest na razie wpisany na stałe: `https://google.com`.

## Przycisk (hub włączony)

| Gest | Działanie | Światło |
|---|---|---|
| nic | czeka | białe |
| klik | tryb klawiatury, po połączeniu otwiera stronę raz i się rozłącza | czerwone |
| klik w trybie czerwonym | wyłącza tryb | białe |
| przytrzymanie 2 s | tryb aplikacji (na razie łączy się z nim tylko Pybricks Code) | miga na zielono |
| przytrzymanie 5 s | wyłącza hub | miga na niebiesko |

## Instalacja

1. GitHub → **Actions** → ostatni udany build → pobierz `huck-os-cityhub-firmware` i rozpakuj raz (w środku jest `firmware.zip`; jego nie rozpakowuj).
2. Otwórz [code.pybricks.com](https://code.pybricks.com) w Chrome/Edge, wybierz instalację firmware i opcję własnego pliku, wskaż `firmware.zip`.
3. Postępuj według instrukcji na ekranie (włączanie huba z przytrzymanym przyciskiem).

Powrót do oryginału: przywrócenie firmware w Pybricks Code albo aktualizacja w aplikacji LEGO Powered Up.

## Pierwsze parowanie

1. Kliknij przycisk huba (czerwone światło).
2. Windows → Bluetooth → Dodaj urządzenie → `keyboard`.
3. Po sparowaniu hub wciśnie Win+R, wpisze adres i Enter. Komputer musi być odblokowany.

Po wgraniu nowej wersji firmware usuń `keyboard` z urządzeń Windows i sparuj ponownie.

## Jeszcze nie ma

- aplikacji iOS (ustawianie adresu i komputera, wgrywanie firmware z GitHuba).
