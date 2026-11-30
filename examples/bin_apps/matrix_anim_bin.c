#include "huck_sdk.h"

// Interaktywny punkt na ekranie 5x5 sterowany przyciskami Lewo/Prawo.
// Środkowy przycisk kończy aplikację.
int huck_main(const huck_app_api_t *api) {
    int pos = 2;
    uint32_t prev_btn = 0;

    api->led_set_hsv(200, 100, 80);

    while (!api->should_stop()) {
        uint32_t btn = api->buttons_get();
        if ((btn & HUCK_BTN_LEFT) && !(prev_btn & HUCK_BTN_LEFT)) {
            if (pos > 0) pos--;
            api->beep(520, 40);
        }
        if ((btn & HUCK_BTN_RIGHT) && !(prev_btn & HUCK_BTN_RIGHT)) {
            if (pos < 4) pos++;
            api->beep(660, 40);
        }
        prev_btn = btn;

        api->matrix_clear();
        for (int r = 0; r < 5; r++) {
            api->matrix_set_pixel((uint8_t)r, (uint8_t)pos, r == 2 ? 100 : 35);
        }
        api->delay_ms(40);
    }

    api->matrix_clear();
    api->led_off();
    api->sound_stop();
    return 0;
}
