#!/usr/bin/env python3
"""Turns Pybricks primehub firmware.zip files into files that are ready to flash.

Outputs in <out_dir>:
  huck-os-spikehub-f4.bin           raw F4 firmware binary (for DFU / mboot)
  huck-os-spikehub-f4-pybricks.zip  2.1.0 metadata zip for code.pybricks.com (SPIKE Prime F4)
  huck-os-spikehub-h5.bin           raw H5 firmware binary (for DFU / mboot)
  huck-os-spikehub-h5-pybricks.zip  2.1.0 metadata zip for code.pybricks.com (SPIKE Prime H5)
  huck-os-spikehub-pybricks.zip     combined 3.0.0 multi-variant zip (F4 + H5)
"""

import json
import os
import shutil
import sys
import zipfile


def export_single_variant(source: str, out_dir: str, label: str) -> None:
    if not os.path.exists(source):
        return

    with zipfile.ZipFile(source) as archive:
        metadata = json.loads(archive.read("firmware.metadata.json"))
        variant = metadata.get("variants", [metadata])[0]
        base = archive.read(variant.get("firmware", "firmware-base.bin"))
        readme = archive.read("ReadMe_OSS.txt")

    if metadata["device-id"] != 0x81:
        raise ValueError(f"not a SPIKE Prime / Robot Inventor firmware: {source}")

    bin_path = os.path.join(out_dir, f"huck-os-spikehub-{label}.bin")
    with open(bin_path, "wb") as f:
        f.write(base)

    compatible = {
        "metadata-version": "2.1.0",
        "firmware-version": metadata["firmware-version"],
        "device-id": metadata["device-id"],
        "checksum-type": variant["checksum-type"],
        "checksum-size": variant["checksum-size"],
        "hub-name-offset": variant["hub-name-offset"],
        "hub-name-size": variant["hub-name-size"],
    }

    zip_path = os.path.join(out_dir, f"huck-os-spikehub-{label}-pybricks.zip")
    with zipfile.ZipFile(zip_path, "w", zipfile.ZIP_DEFLATED) as archive:
        archive.writestr("firmware-base.bin", base)
        archive.writestr("firmware.metadata.json", json.dumps(compatible, indent=4))
        archive.writestr("ReadMe_OSS.txt", readme)

    print(f"{label}: {len(base)} bytes, version {metadata['firmware-version']}")


def main(bricks_dir: str, out_dir: str) -> None:
    os.makedirs(out_dir, exist_ok=True)
    export_single_variant(
        os.path.join(bricks_dir, "primehub_f4", "build", "firmware.zip"),
        out_dir,
        "f4",
    )
    export_single_variant(
        os.path.join(bricks_dir, "primehub_h5", "build", "firmware.zip"),
        out_dir,
        "h5",
    )
    multi_src = os.path.join(bricks_dir, "primehub", "build", "firmware.zip")
    if os.path.exists(multi_src):
        shutil.copy2(multi_src, os.path.join(out_dir, "huck-os-spikehub-pybricks.zip"))


if __name__ == "__main__":
    main(sys.argv[1], sys.argv[2])
