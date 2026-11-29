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

## Instalacja aplikacją iOS

1. Pobierz `HuckOS-unsigned.ipa` z [wydania `app`](https://github.com/Eksemekse-dev/Huck-OS/releases/tag/app), podpisz i zainstaluj tak jak inne swoje aplikacje.
2. W aplikacji naciśnij **Pobierz z GitHuba**.
3. Wyłącz huba, przytrzymaj zielony przycisk, aż zacznie migać na fioletowo, i trzymając go naciśnij **Wgraj na huba**. Puść po połączeniu.

**Log:** po nieudanym parowaniu przytrzymaj przycisk 2 s (miga na zielono) i w aplikacji naciśnij **Pobierz log**. Log znika po wyłączeniu huba.

Alternatywnie na code.pybricks.com wgraj `huck-os-pybricks.zip` z [wydania `firmware`](https://github.com/Eksemekse-dev/Huck-OS/releases/tag/firmware).

Powrót do oryginału: przywrócenie firmware w Pybricks Code albo aktualizacja w aplikacji LEGO Powered Up.

## Pierwsze parowanie

1. Kliknij przycisk huba (czerwone światło).
2. Windows → Bluetooth → Dodaj urządzenie → `keyboard`.
3. Po sparowaniu hub wciśnie Win+R, wpisze adres i Enter. Komputer musi być odblokowany.

Po wgraniu nowej wersji firmware usuń `keyboard` z urządzeń Windows i sparuj ponownie.

## Jeszcze nie ma

- ustawiania adresu i wyboru komputera z aplikacji iOS (na razie tylko wgrywa firmware).
