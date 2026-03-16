#!/usr/bin/env python3
"""
Patch the iconSize inside the icvp binary-plist blob in a .DS_Store file.
"""
import plistlib
import struct
import sys


def patch_icon_size(path: str, size: float) -> bool:
    with open(path, "rb") as f:
        data = bytearray(f.read())

    i = 0
    while i < len(data) - 8:
        if data[i:i+4] == b'icvp' and data[i+4:i+8] == b'blob':
            blen = struct.unpack_from(">I", data, i + 8)[0]
            blob_start = i + 12
            blob = bytes(data[blob_start:blob_start + blen])
            try:
                pl = plistlib.loads(blob)
            except Exception as e:
                print(f"Failed to parse icvp plist: {e}")
                i += 1
                continue

            old = pl.get("iconSize")
            pl["iconSize"] = float(size)
            new_blob = plistlib.dumps(pl, fmt=plistlib.FMT_BINARY)

            if len(new_blob) != blen:
                # Update the length field and splice
                struct.pack_into(">I", data, i + 8, len(new_blob))
                data[blob_start:blob_start + blen] = new_blob
            else:
                data[blob_start:blob_start + blen] = new_blob

            print(f"Patched icvp iconSize: {old} → {size}")
            with open(path, "wb") as f:
                f.write(data)
            return True
        i += 1

    print("icvp blob not found")
    return False


if __name__ == "__main__":
    if len(sys.argv) != 3:
        print(f"Usage: {sys.argv[0]} <.DS_Store> <icon_size>")
        sys.exit(1)
    patch_icon_size(sys.argv[1], float(sys.argv[2]))
