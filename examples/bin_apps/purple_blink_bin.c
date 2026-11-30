#include "huck_sdk.h"

// Mruga centralną diodą RGB na fioletowo (H=280, S=100, V=100).
// Zatrzymuje się natychmiast po kliknięciu środkowego przycisku.
int huck_main(const huck_app_api_t *api) {
    for (int step = 0; step < 20; step++) {
        if (api->should_stop()) {
            break;
        }
        if ((step & 1) == 0) {
            api->led_set_hsv(280, 100, 100);
        } else {
            api->led_off();
        }
        api->delay_ms(400);
    }
    api->led_off();
    return 0;
}
