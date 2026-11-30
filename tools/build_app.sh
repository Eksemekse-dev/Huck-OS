#!/usr/bin/env bash
set -euo pipefail

if [ "$#" -lt 1 ]; then
    echo "Użycie: $0 <plik.c> [wyjście.bin]" >&2
    exit 1
fi

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
SRC="$1"
OUT="${2:-${SRC%.c}.bin}"
ELF="${OUT%.bin}.elf"

arm-none-eabi-gcc \
    -mcpu=cortex-m4 \
    -mthumb \
    -mfloat-abi=soft \
    -Os \
    -Wall -Wextra -Werror \
    -fPIC \
    -msingle-pic-base \
    -mpic-register=r9 \
    -mpic-data-is-text-relative \
    -ffunction-sections \
    -fdata-sections \
    -ffreestanding \
    -nostdlib \
    -nostartfiles \
    -I"$SCRIPT_DIR" \
    -Wl,-T,"$SCRIPT_DIR/huck_app.ld" \
    -Wl,--gc-sections \
    -Wl,-e,huck_main \
    "$SRC" -lgcc -o "$ELF"

arm-none-eabi-objcopy -O binary "$ELF" "$OUT"
rm -f "$ELF"

python3 - "$OUT" <<'PY'
import struct, sys
path = sys.argv[1]
data = open(path, "rb").read()
if len(data) < 32:
    raise SystemExit(f"Błąd: {path} jest za mały ({len(data)} B)")
magic, abi, flags, entry, got_off, got_cnt, bss_off, bss_sz, total_sz = struct.unpack("<IHHIIIIII", data[:32])
assert magic == 0x4E494248, f"Zły magic: {hex(magic)}"
assert abi == 1, f"Złe ABI: {abi}"
if len(data) > 4095:
    raise SystemExit(f"Błąd: {path} ma {len(data)} B (limit slotu to 4095 B)")
if total_sz > 8192:
    raise SystemExit(f"Błąd: {path} wymaga {total_sz} B RAM (limit to 8192 B)")
print(f"OK: {path} | {len(data)} B (entry=0x{entry:x}, got={got_cnt}, bss={bss_sz} B, ram={total_sz} B)")
PY
