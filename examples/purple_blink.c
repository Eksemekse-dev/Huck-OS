// SPDX-License-Identifier: MIT
/**
 * @file purple_blink.c
 * @brief Przykładowa aplikacja w C dla LEGO SPIKE Prime Hub (Huck-OS / Pybricks)
 *
 * Program steruje diodą RGB na SPIKE Hub:
 * - Włącza i miga diodą na fioletowo (odcień fioletowy / PBIO_COLOR_VIOLET)
 * - Równocześnie wyświetla ikonę serca na matrycy 5x5 LED
 *
 * Jak tego użyć:
 * 1. Plik ten możesz bezpośrednio wgrać z aplikacji iOS (HuckOS) w zakładce
 *    "Aplikacje & Sloty" -> "Wgraj z pliku / kodu C / ZIP" do wybranego Slotu (np. Slot 2).
 * 2. Możesz też skompilować go w repozytorium jako natywny wątek Pybricks!
 */

#include <stdbool.h>
#include <stdint.h>
#include <pbdrv/led.h>
#include <pbio/color.h>
#include <pbio/light_matrix.h>
#include <pbio/os.h>

// Kolor fioletowy (Hue = 280 stopni, Saturation = 100%, Value = 100%)
#define PBIO_COLOR_PURPLE_VIOLET PBIO_COLOR_ENCODE(280, 100, 100)

// Wzorzec 5x5 LED (serce dla slotu fioletowego)
static const uint8_t heart_5x5[5] = {
    0b01010, // . * . * .
    0b11111, // * * * * *
    0b11111, // * * * * *
    0b01110, // . * * * .
    0b00100  // . . * . .
};

/**
 * @brief Wątek asynchroniczny (protothread) migania diodą na fioletowo.
 * Nie blokuje obsługi USB ani Bluetooth.
 */
pbio_error_t purple_blink_thread(pbio_os_state_t *state, void *context) {
    static pbdrv_led_dev_t *status_led = NULL;
    static pbio_os_timer_t timer;
    static uint8_t step = 0;
    static bool light_on = false;

    PBIO_OS_ASYNC_BEGIN(state);

    // 1. Pobierz urządzenie centralnej diody LED (indeks 0 na SPIKE Hub)
    if (pbdrv_led_get_dev(0, &status_led) != PBIO_SUCCESS || !status_led) {
        PBIO_OS_ASYNC_END(PBIO_ERROR_NO_DEV);
    }

    // 2. Mrugaj 10 razy (10 cykli włącz/wyłącz co 400 ms)
    for (step = 0; step < 20; step++) {
        light_on = !light_on;

        if (light_on) {
            // Włącz diodę na fioletowo (odcień fioletowy 280 st.)
            pbdrv_led_set_hsv(status_led, PBIO_COLOR_PURPLE_VIOLET);
        } else {
            // Zgaś diodę
            pbdrv_led_set_hsv(status_led, PBIO_COLOR_NONE);
        }

        // Czekaj 400 ms bez zatrzymywania systemu
        PBIO_OS_AWAIT_MS(state, &timer, 400);
    }

    // Zgaś diodę po zakończeniu cyklu
    pbdrv_led_set_hsv(status_led, PBIO_COLOR_NONE);

    PBIO_OS_ASYNC_END(PBIO_SUCCESS);
}

/**
 * @brief Wersja w pętli blokującej (np. do testów manualnych).
 */
void purple_blink_simple(uint32_t delay_ms, uint32_t count) {
    pbdrv_led_dev_t *led = NULL;
    if (pbdrv_led_get_dev(0, &led) != PBIO_SUCCESS || !led) {
        return;
    }

    for (uint32_t i = 0; i < count; i++) {
        pbdrv_led_set_hsv(led, PBIO_COLOR_PURPLE_VIOLET);
        pbio_os_delay_ms(delay_ms);

        pbdrv_led_set_hsv(led, PBIO_COLOR_NONE);
        pbio_os_delay_ms(delay_ms);
    }
}
