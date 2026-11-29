#!/usr/bin/env python3
"""Turns a Pybricks firmware.zip into files that are ready to flash.

huck-os-cityhub.bin     raw image with checksum, used by the iOS app
huck-os-pybricks.zip    same firmware with 2.1.0 metadata, for code.pybricks.com
"""

import json
import struct
import sys
import zipfile


def sum_complement(data: bytes, max_size: int) -> int:
    """Checksum the LEGO bootloader verifies: all words add up to zero."""
    if len(data) % 4 or len(data) + 4 > max_size:
        raise ValueError("bad firmware size")
    total = sum(word for (word,) in struct.iter_unpack("<I", data))
    # Unused flash reads as all ones.
    total += 0xFFFFFFFF * ((max_size - 4 - len(data)) // 4)
    return -total & 0xFFFFFFFF


def main(source: str, out_dir: str) -> None:
    with zipfile.ZipFile(source) as archive:
        metadata = json.loads(archive.read("firmware.metadata.json"))
        variant = metadata.get("variants", [metadata])[0]
        base = archive.read(variant.get("firmware", "firmware-base.bin"))
        readme = archive.read("ReadMe_OSS.txt")

    if metadata["device-id"] != 0x41 or variant["checksum-type"] != "sum":
        raise ValueError("not a City Hub firmware")

    checksum = sum_complement(base, variant["checksum-size"])

    with open(f"{out_dir}/huck-os-cityhub.bin", "wb") as f:
        f.write(base + struct.pack("<I", checksum))

    compatible = {
        "metadata-version": "2.1.0",
        "firmware-version": metadata["firmware-version"],
        "device-id": metadata["device-id"],
        "checksum-type": variant["checksum-type"],
        "checksum-size": variant["checksum-size"],
        "hub-name-offset": variant["hub-name-offset"],
        "hub-name-size": variant["hub-name-size"],
    }
    with zipfile.ZipFile(f"{out_dir}/huck-os-pybricks.zip", "w", zipfile.ZIP_DEFLATED) as archive:
        archive.writestr("firmware-base.bin", base)
        archive.writestr("firmware.metadata.json", json.dumps(compatible, indent=4))
        archive.writestr("ReadMe_OSS.txt", readme)

    print(f"image: {len(base) + 4} bytes, version {metadata['firmware-version']}")


if __name__ == "__main__":
    main(sys.argv[1], sys.argv[2])
