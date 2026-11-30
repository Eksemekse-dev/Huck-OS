/* Linker script for Huck-OS native ARM Thumb-2 .bin applications (F4 & H5). */
ENTRY(huck_main)

SECTIONS {
    . = 0x00000000;

    .huck_hdr : {
        LONG(0x4E494248);                        /* magic: "HBIN" */
        SHORT(1);                                /* abi_version: 1 */
        SHORT(0);                                /* flags: 0 (Thumb-2 SoftFP PIC) */
        LONG(huck_main);                         /* entry_off (Thumb bit included) */
        LONG(__got_start);                       /* got_off */
        LONG((__got_end - __got_start) / 4);     /* got_count */
        LONG(__bss_start);                       /* bss_off */
        LONG(__bss_end - __bss_start);           /* bss_size */
        LONG(__bss_end);                         /* total_size (image + bss) */
    }

    .text : ALIGN(4) {
        *(.text*)
        *(.rodata*)
    }

    .data : ALIGN(4) {
        *(.data*)
    }

    .got : ALIGN(4) {
        __got_start = .;
        *(.got*)
        *(.got.plt*)
        __got_end = .;
    }

    .bss (NOLOAD) : ALIGN(4) {
        __bss_start = .;
        *(.bss*)
        *(COMMON)
        __bss_end = .;
    }

    /DISCARD/ : {
        *(.ARM.exidx*)
        *(.ARM.extab*)
        *(.comment*)
        *(.note*)
        *(.eh_frame*)
    }
}
