#include "huck_sdk.h"

// Płynna tęcza na centralnej diodzie + krótki sygnał dźwiękowy.
int huck_main(const huck_app_api_t *api) {
    api->beep(880, 90);
    api->delay_ms(120);
    api->beep(1175, 90);
    api->delay_ms(120);
    api->sound_stop();

    while (!api->should_stop()) {
        for (uint16_t h = 0; h < 360; h += 6) {
            if (api->should_stop()) {
                break;
            }
            api->led_set_hsv(h, 100, 100);
            api->delay_ms(30);
        }
    }

    api->led_off();
    api->sound_stop();
    return 0;
}
