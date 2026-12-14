"""Verify every native ELF image in the Android debug APK."""
from pathlib import PurePosixPath
import struct
import sys
import zipfile


def require(condition, message):
    if not condition:
        raise ValueError(message)


def verify_elf(name, image):
    require(len(image) >= 64 and image[:6] == b"\x7fELF\x02\x01", f"{name}: expected 64-bit little-endian ELF")
    kind, machine = struct.unpack_from("<HH", image, 16)
    require(kind == 3 and machine == 183, f"{name}: expected an AArch64 shared object")
    offset = struct.unpack_from("<Q", image, 32)[0]
    stride, count = struct.unpack_from("<HH", image, 54)
    require(stride == 56 and count and offset + count * stride <= len(image), f"{name}: invalid ELF headers")
    alignments = []
    for index in range(count):
        segment, _, file_offset, address, _, file_size, _, alignment = struct.unpack_from(
            "<IIQQQQQQ", image, offset + index * stride
        )
        if segment == 1:  # PT_LOAD
            require(file_offset + file_size <= len(image), f"{name}: truncated LOAD segment")
            require(alignment >= 16384 and alignment & (alignment - 1) == 0
                    and address % alignment == file_offset % alignment,
                    f"{name}: LOAD segment is not 16 KiB compatible")
            alignments.append(alignment)
    require(alignments, f"{name}: no loadable ELF segments")
    print(f"{name}: arm64-v8a, ELF LOAD alignments {alignments}")


with zipfile.ZipFile(sys.argv[1]) as apk:
    objects = [entry for entry in apk.infolist()
               if entry.filename.startswith("lib/") and entry.filename.endswith(".so")]
    require(len({entry.filename for entry in objects}) == len(objects), "duplicate native APK entry")
    require(any(entry.filename == "lib/arm64-v8a/libprivatedocs_client.so" for entry in objects),
            "missing application native library")
    for entry in objects:
        parts = PurePosixPath(entry.filename).parts
        require(len(parts) == 3 and parts[1] == "arm64-v8a", f"unexpected native entry {entry.filename}")
        require(entry.compress_type == zipfile.ZIP_STORED, f"{entry.filename}: native library must be uncompressed")
        verify_elf(entry.filename, apk.read(entry))
    for asset in ("assets/samples/document.png", "assets/licenses/MIT.txt"):
        require(asset in apk.namelist(), f"missing bundled asset {asset}")
