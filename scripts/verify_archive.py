"""Verify a git archive against every regular file in its source tree."""
import hashlib
from pathlib import Path
import subprocess
import sys
import zipfile

commit, file = sys.argv[1:]
root = Path.cwd().resolve()
git = ["git", "-c", "safe.directory=" + root.as_posix()]
tree = subprocess.check_output([*git, "ls-tree", "-rz", commit])
blobs = {}
for row in tree.split(b"\0"):
    if not row:
        continue
    meta, name = row.split(b"\t", 1)
    _, kind, sha = meta.split()
    if kind == b"blob":
        blobs[name.decode()] = sha.decode()
    elif kind == b"commit":
        print(f"Gitlink {name.decode()} at {sha.decode()}")
    else:
        raise SystemExit("Unexpected object type")
with zipfile.ZipFile(file) as archive:
    assert archive.comment.decode() == commit
    assert archive.testzip() is None
    names = [e.filename for e in archive.infolist() if not e.is_dir()]
    assert len(names) == len(blobs) and set(names) == set(blobs)
    for name, expected in blobs.items():
        data = archive.read(name)
        assert hashlib.sha1(f"blob {len(data)}\0".encode() + data).hexdigest() == expected, name
with open(file, "rb") as stream:
    print(f"{len(blobs)} verified files; SHA-256 {hashlib.file_digest(stream, 'sha256').hexdigest()}")
