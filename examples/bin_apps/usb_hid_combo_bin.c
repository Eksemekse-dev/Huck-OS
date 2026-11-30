#include "huck_sdk.h"

// Aplikacja hybrydowa: mruga diodą na zielono, otwiera terminal po USB i wpisuje komendę.
int huck_main(const huck_app_api_t *api) {
    static const uint8_t icon_usb[5] = { 0x04, 0x0E, 0x15, 0x04, 0x0E };
    api->matrix_show_bitmap(icon_usb, 100);
    api->led_set_hsv(280, 100, 100);

    if (api->usb_hid_begin()) {
        api->led_set_hsv(120, 100, 100);
        api->usb_hid_key(HUCK_MOD_GUI, HUCK_KEY_R, 20);
        api->delay_ms(700);
        api->usb_hid_type("cmd\n", 8);
        api->delay_ms(800);
        api->usb_hid_type("echo HuckOS native .bin app!\n", 6);
        api->usb_hid_end();
        api->beep(1046, 80);
        api->delay_ms(120);
    } else {
        // Brak kabla USB - zasygnalizuj na czerwono
        for (int i = 0; i < 6 && !api->should_stop(); i++) {
            api->led_set_hsv(0, 100, (i & 1) ? 0 : 100);
            api->delay_ms(180);
        }
    }

    api->led_off();
    api->sound_stop();
    return 0;
}
