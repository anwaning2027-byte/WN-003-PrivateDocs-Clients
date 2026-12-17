"""Independently audit the C6 Android APK and its frozen C5 icon set."""
import argparse
from hashlib import sha256
from io import BytesIO
import json
from pathlib import Path, PurePosixPath
from struct import pack, unpack_from
from zipfile import ZipFile

from PIL import Image

DEBUG_CERT = "87d12a5a5c5d70d927f2758d2685f30d72e2275e510c0c83bc6cb4e55065d62c"
PERMISSIONS = {"online.anwaning.privatedocs.DYNAMIC_RECEIVER_NOT_EXPORTED_PERMISSION"}

U16 = lambda b, p: unpack_from("<H", b, p)[0]
U32 = lambda b, p: unpack_from("<I", b, p)[0]
U64 = lambda b, p: unpack_from("<Q", b, p)[0]


def chunks(b, start, end):
    while start < end:
        kind, header_size, size = unpack_from("<HHI", b, start)
        assert 8 <= header_size <= size <= end - start
        yield kind, start, header_size, size
        start += size
    assert start == end


def variable(b, pos, width):
    high = 1 << (width * 8 - 1)
    read = U16 if width == 2 else lambda data, offset: data[offset]
    value = read(b, pos)
    pos += width
    if value & high:
        value = ((value & (high - 1)) << (width * 8)) | read(b, pos)
        pos += width
    return value, pos


def pool(b, pos, hs):
    n, _, flags, str_start = unpack_from("<IIII", b, pos + 8)
    values = []
    for i in range(n):
        start = pos + str_start + U32(b, pos + hs + 4 * i)
        if flags & 0x100:
            _, start = variable(b, start, 1)
            size, start = variable(b, start, 1)
            values.append(b[start:start + size].decode("utf-8", errors="surrogatepass"))
        else:
            size, start = variable(b, start, 2)
            values.append(b[start:start + 2 * size].decode("utf-16le", errors="surrogatepass"))
    return values


def xml_elements(b):
    assert U16(b, 0) == 3 and U32(b, 4) == len(b)
    strings = []
    for kind, p, h, _ in chunks(b, U16(b, 2), len(b)):
        if kind == 1:
            strings = pool(b, p, h)
        if kind == 0x102:
            ext = p + h
            name = strings[U32(b, ext + 4)]
            offset, stride, count = unpack_from("<HHH", b, ext + 8)
            attrs = {}
            for index in range(count):
                item = ext + offset + index * stride
                key = strings[U32(b, item + 4)]
                data_type = b[item + 15]
                value = U32(b, item + 16)
                attrs[key] = data_type, strings[value] if data_type == 3 else value
            yield name, attrs


def resources(b, ident):
    assert U16(b, 0) == 2 and U32(b, 4) == len(b)
    package, type_id, entry = ident >> 24, (ident >> 16) & 255, ident & 65535
    strings = []
    for kind, p, h, size in chunks(b, U16(b, 2), len(b)):
        if kind == 1:
            strings = pool(b, p, h)
        if kind != 0x200 or U32(b, p + 8) != package:
            continue
        type_id_offset = U32(b, p + 284) if h >= 288 else 0
        for tid, t, th, ts in chunks(b, p + h, p + size):
            if tid != 0x201 or b[t + 8] + type_id_offset != type_id:
                continue
            flags, count, skip = b[t + 9], U32(b, t + 12), U32(b, t + 16)
            table = t + th
            if flags & 1:
                offset = next((4 * U16(b, j + 2) for j in range(table, table + 4 * count, 4)
                               if U16(b, j) == entry), None)
            elif entry >= count:
                offset = None
            elif flags & 2:
                value = U16(b, table + 2 * entry)
                offset = None if value == 0xffff else value * 4
            else:
                value = U32(b, table + 4 * entry)
                offset = None if value == 0xffffffff else value
            if offset is None:
                continue
            at = t + skip + offset
            density = U16(b, t + 34)
            os_min = U16(b, t + 44)
            size, flags = unpack_from("<HH", b, at)
            if flags & 8:
                assert flags >> 8 == 3
                filename = strings[U32(b, at + 4)]
            else:
                assert flags & 1 == 0 and b[at + size + 3] == 3
                filename = strings[U32(b, at + size + 4)]
            yield os_min, density, filename


def der_certificate(data, cd):
    assert data[cd - 16:cd] == b"APK Sig Block 42"
    length = U64(data, cd - 24)
    start = cd - length - 8
    assert U64(data, start) == length

    def field(blob, pos):
        size = U32(blob, pos)
        end = pos + 4 + size
        assert end <= len(blob)
        return blob[pos + 4:end], end

    p = start + 8
    while p < cd - 24:
        size = U64(data, p)
        assert 4 <= size <= cd - 24 - p - 8
        if U32(data, p + 8) == 0x7109871A:
            signers, _ = field(data[p + 12:p + 8 + size], 0)
            signer, _ = field(signers, 0)
            signed, _ = field(signer, 0)
            _, next_pos = field(signed, 0)
            certs, _ = field(signed, next_pos)
            first, _ = field(certs, 0)
            return sha256(first).hexdigest()
        p += 8 + size
    raise ValueError("APK v2 signing block missing")


def pixel_digest(data):
    with Image.open(BytesIO(data), formats=["PNG"]) as image:
        assert 0 < image.width <= 512 and 0 < image.height <= 512, "Unexpected launcher image dimensions"
        rgba = image.convert("RGBA")
        visible = rgba.getchannel("A").point(lambda alpha: 255 if alpha else 0)
        transparent = Image.new("RGBA", rgba.size)
        canonical = Image.composite(rgba, transparent, visible)
        return sha256(pack("<II", *rgba.size) + canonical.tobytes()).hexdigest()


def verify_launcher(z, manifest):
    # AAPT2 Release optimizes physical APK paths. Bind the frozen visible pixels to
    # resource-table references, density and adaptive layer role instead.
    table = z.read("resources.arsc")
    kind, ident = manifest["application"]["icon"]
    assert kind == 1, "Launcher icon is not a resource reference"
    icons = list(resources(table, ident))
    expected = json.loads(Path(__file__).with_name("c5-android-icons.json").read_text(encoding="utf-8"))
    legacy = [(str(density), filename) for _, density, filename in icons if filename.endswith(".png")]
    layers = [(sdk, filename) for sdk, _, filename in icons if filename.endswith(".xml")]
    assert len(legacy) == len(expected["legacy"]) and {key for key, _ in legacy} == expected["legacy"].keys()
    assert len(layers) == 2 and len(legacy) + len(layers) == len(icons)
    for density, filename in legacy:
        assert pixel_digest(z.read(filename)) == expected["legacy"][density], f"C5 launcher PNG differs at density {density}"
    role_variants = set()
    for sdk, filename in layers:
        nodes = dict(xml_elements(z.read(filename)))
        has_monochrome = "monochrome" in nodes
        roles = {"foreground", "background"} | ({"monochrome"} if has_monochrome else set())
        assert set(nodes) == {"adaptive-icon"} | roles and (sdk >= 33) == has_monochrome
        role_variants.add(has_monochrome)
        for role in sorted(roles):
            kind, ident = nodes[role]["drawable"]
            assert kind == 1
            variants = list(resources(table, ident))
            assert len(variants) == 1
            image_name = variants[0][2]
            assert pixel_digest(z.read(image_name)) == expected["adaptive"][role], f"C5 adaptive launcher layer differs: {role}"
    assert role_variants == {False, True}, "Missing Android 13 monochrome or standard adaptive launcher"
    return len(expected["legacy"]) + len(expected["adaptive"])


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("apk", type=Path)
    parser.add_argument("--certificate")
    parser.add_argument("--debug-reference", action="store_true")
    args = parser.parse_args()
    data = args.apk.read_bytes()
    with ZipFile(args.apk) as z:
        names = z.namelist()
        assert len(names) == len(set(names)) and z.testzip() is None, "APK ZIP entries or CRC invalid"
        for name in names:
            file = PurePosixPath(name.lower())
            assert not file.is_absolute() and ".." not in file.parts
            assert file.suffix not in {".py", ".pyc", ".pyd", ".whl", ".sh", ".ps1", ".bat", ".p12", ".jks", ".gpg", ".p7b", ".key", ".pem"}
            assert not set(file.parts) & {"tests", "__pycache__", "scripts", "site-packages", ".git"}
            assert not any(item.startswith(("libpython", "python.exe", "pypy")) for item in file.parts)
        elements = list(xml_elements(z.read("AndroidManifest.xml")))
        manifest = dict(elements)
        assert manifest["manifest"]["package"] == (3, "online.anwaning.privatedocs")
        assert manifest["manifest"]["versionName"] == (3, "0.1.2")
        assert manifest["manifest"]["versionCode"] == (16, 3)
        assert manifest["uses-sdk"]["minSdkVersion"] == (16, 28)
        assert manifest["uses-sdk"]["targetSdkVersion"] == (16, 35)
        debug = bool(manifest["application"].get("debuggable", (18, 0))[1])
        assert debug == args.debug_reference, "Unexpected android:debuggable (Android defaults omitted value to false)"
        permissions = {attrs["name"][1] for element, attrs in elements if element.startswith("uses-permission")}
        assert permissions == PERMISSIONS, "Unexpected application permissions"
        library_count = 0
        for entry in z.infolist():
            if entry.filename.startswith("lib/") and entry.filename.endswith(".so"):
                assert entry.filename.startswith("lib/arm64-v8a/")
                offset = entry.header_offset
                assert data[offset:offset + 4] == b"PK\x03\x04"
                assert entry.compress_type == 0 and (offset + 30 + U16(data, offset + 26) + U16(data, offset + 28)) % 16384 == 0
                library_count += 1
        assert "lib/arm64-v8a/libprivatedocs_client.so" in names and library_count
        icon_count = verify_launcher(z, manifest)
        if args.certificate:
            recorded = der_certificate(data, z.start_dir)
            assert recorded == args.certificate, "APK v2 certificate fingerprint differs"
            assert (recorded == DEBUG_CERT) == args.debug_reference, "Wrong signing channel"
            print(f"APK v2 certificate fingerprint: {recorded}")
    print(f"Manifest: online.anwaning.privatedocs, 0.1.2/3, debuggable={str(debug).lower()}, permissions={sorted(permissions)}")
    print(f"ZIP/CRC, {library_count} arm64 native ZIP alignments and {icon_count} C5 launcher PNG pixel sets verified; SHA-256 {sha256(data).hexdigest()}")


if __name__ == "__main__":
    main()
