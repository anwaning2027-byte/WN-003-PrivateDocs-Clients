"""Check a freshly built arm64-only HarmonyOS NEXT unsigned HAP."""

import argparse
import hashlib
import json
from pathlib import Path
import re
import subprocess
import tempfile
from zipfile import ZipFile


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("hap", type=Path)
    parser.add_argument("llvm_readelf", type=Path)
    args = parser.parse_args()

    if not args.hap.name.endswith("-unsigned.hap"):
        raise ValueError("Expected the unsigned Hvigor output")
    with ZipFile(args.hap) as package:
        names = package.namelist()
        if len(names) != len(set(names)) or package.testzip() is not None:
            raise ValueError("HAP ZIP verification failed")
        manifest = json.loads(package.read("module.json"))
        app = manifest["app"]
        entry = manifest["module"]
        if app["bundleName"] != "online.anwaning.privatedocs.native":
            raise ValueError("Unexpected HarmonyOS bundle identifier")
        if entry["name"] != "entry" or entry["deviceTypes"] != ["phone", "tablet"]:
            raise ValueError("Unexpected module or device list")
        if entry.get("requestPermissions"):
            raise ValueError("Unexpected application permissions in HAP manifest")
        if "ets/modules.abc" not in names:
            raise ValueError("Compiled ArkTS bytecode is missing")

        libs = sorted(name for name in names if name.startswith("libs/") and name.endswith(".so"))
        libentry = "libs/arm64-v8a/libentry.so"
        if libentry not in libs or any(not name.startswith("libs/arm64-v8a/") for name in libs):
            raise ValueError("Expected arm64-only shared libraries including libentry.so")
        for name in libs:
            with package.open(name) as member:
                header = member.read(20)
            if header[:6] != b"\x7fELF\x02\x01" or int.from_bytes(header[18:20], "little") != 183:
                raise ValueError(f"Expected a 64-bit little-endian AArch64 ELF: {name}")
        with tempfile.TemporaryDirectory(prefix="inspect-hap-", dir=args.hap.resolve().parent) as temp:
            extracted = Path(temp) / "libentry.so"
            extracted.write_bytes(package.read(libentry))
            elf = subprocess.check_output(
                [str(args.llvm_readelf), "--file-header", "--dynamic", "--dyn-syms", str(extracted)],
                text=True,
            )
        if "AArch64" not in elf or "libace_napi.z.so" not in elf:
            raise ValueError("Expected an AArch64 Node-API shared library")
        if re.search(r"\bUND\s+(?:wnpd_|c1_)", elf):
            raise ValueError("Unresolved Rust or C bridge symbols")

    with args.hap.open("rb") as stream:
        digest = hashlib.file_digest(stream, "sha256").hexdigest()
    print(f"{args.hap}: {args.hap.stat().st_size} bytes; SHA-256 {digest}")
    print("Verified manifest (phone + tablet, no requested permissions), ArkTS bytecode and arm64 Node-API ELF.")


if __name__ == "__main__":
    main()
