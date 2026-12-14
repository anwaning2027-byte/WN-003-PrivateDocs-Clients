"""Verify the fixed official HarmonyOS CLI ZIP and report its logical unpacked size."""

import argparse
import hashlib
import json
import os
from pathlib import Path
import re
from zipfile import BadZipFile, ZipFile


CLI_SHA256 = "a884ba67162d1678a352fbe4eddb233042953429b5bd93802232e0feeb2022c3"
LICENSE_NAME = re.compile(r"(?:license|licence|eula|agreement|notice)(?:[._-].*)?", re.I)


def inspect_package(path: Path, verify_contents: bool = False) -> dict:
    with path.open("rb") as stream:
        digest = hashlib.file_digest(stream, "sha256").hexdigest()
        if digest != CLI_SHA256:
            raise ValueError(f"SHA-256 mismatch ({digest}); expected {CLI_SHA256}")
        archive_bytes = os.fstat(stream.fileno()).st_size
        with ZipFile(stream) as package:
            files = [entry for entry in package.infolist() if not entry.is_dir()]
            licenses = [
                entry.filename for entry in files
                if LICENSE_NAME.fullmatch(entry.filename.rsplit("/", 1)[-1])
            ]
            result = {
                "name": path.name,
                "sha256": digest,
                "archive_bytes": archive_bytes,
                "zip_members": len(files),
                "zip_expanded_logical_bytes": sum(entry.file_size for entry in files),
                "largest_zip_member_bytes": max((entry.file_size for entry in files), default=0),
                "license_file_paths": licenses,
            }
            if verify_contents:
                decoded_bytes = 0
                for entry in files:
                    with package.open(entry) as member:
                        while chunk := member.read(1024 * 1024):
                            decoded_bytes += len(chunk)
                if decoded_bytes != result["zip_expanded_logical_bytes"]:
                    raise ValueError("Decoded ZIP length differs from the directory total")
                result["verified_decoded_bytes"] = decoded_bytes
            return result


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("zip", type=Path)
    parser.add_argument("--verify-contents", action="store_true",
                        help="stream-decode all members and verify CRCs without creating files")
    args = parser.parse_args()

    try:
        print(json.dumps(inspect_package(args.zip, args.verify_contents), indent=2, ensure_ascii=False))
    except (BadZipFile, OSError, ValueError) as error:
        parser.exit(1, f"{error}\n")


if __name__ == "__main__":
    main()
