// SPDX-License-Identifier: MIT
// Huck-OS Native ARM (.bin) Application SDK for SPIKE Prime Hub (F4 & H5).
#ifndef HUCK_SDK_H
#define HUCK_SDK_H

#include <stdbool.h>
#include <stdint.h>

#define HUCK_BIN_MAGIC       0x4E494248u // "HBIN"
#define HUCK_BIN_ABI_VERSION 1u

// Button bitmasks returned by api->buttons_get()
#define HUCK_BTN_LEFT   (1u << 0)
#define HUCK_BTN_CENTER (1u << 1)
#define HUCK_BTN_RIGHT  (1u << 2)
#define HUCK_BTN_BT     (1u << 3)

// USB HID modifier bitmasks for api->usb_hid_key(mod, keycode, hold_ms)
#define HUCK_MOD_NONE   0x00u
#define HUCK_MOD_CTRL   0x01u
#define HUCK_MOD_SHIFT  0x02u
#define HUCK_MOD_ALT    0x04u
#define HUCK_MOD_GUI    0x08u

// Common USB HID keycodes
#define HUCK_KEY_A      0x04u
#define HUCK_KEY_C      0x06u
#define HUCK_KEY_L      0x0Fu
#define HUCK_KEY_R      0x15u
#define HUCK_KEY_T      0x17u
#define HUCK_KEY_ENTER  0x28u
#define HUCK_KEY_ESC    0x29u
#define HUCK_KEY_TAB    0x2Bu
#define HUCK_KEY_SPACE  0x2Cu

typedef struct {
    uint32_t abi_version;
    uint32_t struct_size;

    // Timing & lifecycle
    void (*delay_ms)(uint32_t ms);
    uint32_t (*millis)(void);
    void (*yield)(void);
    bool (*should_stop)(void);

    // Central RGB status LED (hue: 0..359, sat: 0..100, val: 0..100)
    void (*led_set_hsv)(uint16_t h, uint8_t s, uint8_t v);
    void (*led_off)(void);

    // 5x5 Light Matrix (row: 0..4, col: 0..4, brightness: 0..100)
    void (*matrix_clear)(void);
    void (*matrix_set_pixel)(uint8_t row, uint8_t col, uint8_t brightness);
    void (*matrix_show_bitmap)(const uint8_t rows[5], uint8_t brightness);

    // Speaker
    void (*beep)(uint16_t freq_hz, uint16_t duration_ms);
    void (*sound_stop)(void);

    // Buttons (HUCK_BTN_*)
    uint32_t (*buttons_get)(void);

    // USB HID Keyboard (turns hub into USB HID keyboard while running)
    bool (*usb_is_connected)(void);
    bool (*usb_hid_begin)(void);
    void (*usb_hid_key)(uint8_t mod, uint8_t keycode, uint16_t hold_ms);
    void (*usb_hid_type)(const char *text, uint16_t char_delay_ms);
    void (*usb_hid_end)(void);
} huck_app_api_t;

// Every .bin app must define: int huck_main(const huck_app_api_t *api)
int huck_main(const huck_app_api_t *api);

#endif // HUCK_SDK_H
