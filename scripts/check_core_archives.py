"""Verify architecture and exported ABI names in locally built Rust archives."""
import argparse
import hashlib
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
SYMBOLS = (b"wnpd_abi_version", b"wnpd_session_open", b"wnpd_job_run", b"wnpd_release")

parser = argparse.ArgumentParser(description=__doc__)
parser.add_argument("platform", nargs="?", choices=("android", "ohos"))
args = parser.parse_args()

for platform in ((args.platform,) if args.platform else ("android", "ohos")):
    path = ROOT / "artifacts" / platform / "arm64-v8a" / "libwanning_privatedocs.a"
    with path.open("rb") as archive:
        assert archive.read(8) == b"!<arch>\n", path
        objects, index = 0, b""
        size = path.stat().st_size
        while archive.tell() < size:
            member = archive.read(60)
            assert len(member) == 60 and member[-2:] == b"\x60\n", path
            length = int(member[48:58])
            start = archive.tell()
            assert start + length <= size, path
            tag = member[:16].rstrip()
            if tag in (b"/", b"/SYM64/"):
                index += archive.read(length)
            else:
                header = archive.read(min(length, 20))
                if header.startswith(b"\x7fELF"):
                    assert header[4:6] == b"\x02\x01", (path, tag)
                    assert int.from_bytes(header[18:20], "little") == 183, (path, tag)
                    objects += 1
            archive.seek(start + length + length % 2)
        assert objects and all(b"\0" + s + b"\0" in index for s in SYMBOLS), path
        archive.seek(0)
        digest = hashlib.file_digest(archive, "sha256").hexdigest()
    print(f"{platform}: {objects} AArch64 ELF members; {size} bytes; sha256 {digest}")
