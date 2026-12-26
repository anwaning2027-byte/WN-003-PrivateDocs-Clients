"""Build the independent delivery from immutable Git objects, including submodule headers."""
import gzip
import hashlib
from pathlib import Path
import shutil
import subprocess
import sys
import tarfile
import tempfile
import zipfile

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[1]
sys.path.insert(0, str(HERE/'linux'))
import preflight as pf

paths = """LICENSE apps/harmonyos shared/bridge shared/runtime shared/design scripts/sync_design.py
scripts/check_core_archives.py scripts/check_harmony_release_app.py scripts/check_harmony_host.mjs
apps/ios/PrivateDocs/Design.swift apps/android/app/src/main/java/online/anwaning/privatedocs/Design.kt
prototypes/ui1/site/assets/icons prototypes/ui1/site/assets/brand.png prototypes/ui1/site/assets/document.png
prototypes/ui1/site/assets/employment.png prototypes/ui1/site/assets/rental.png prototypes/ui1/site/assets/chat.png
prototypes/ui1/site/licenses""".split()


def git(repo,*args):
    return subprocess.check_output(['git','-C',repo,*args])


def checkout(repo, commit, dest, includes=()):
    records = git(repo,'ls-tree','-rz',commit,'--',*includes).split(b'\0')
    files = {}
    for record in filter(None,records):
        attrs, rel = record.decode().split('\t',1)
        mode, kind, ref = attrs.split()
        pf.require(kind=='blob' and mode in ('100644','100755'), rel)
        files[rel] = ref
    blobs = subprocess.run(['git','-C',repo,'cat-file','--batch'], check=True,
                           input=''.join(x+'\n' for x in files.values()).encode(), stdout=subprocess.PIPE).stdout
    pos = 0
    for name, ref in files.items():
        line = blobs.index(b'\n',pos)
        oid,kind,size = blobs[pos:line].split()
        pos = line+1
        data = blobs[pos:pos+int(size)]
        pf.require(oid.decode()==ref and hashlib.sha1(b'blob '+size+b'\0'+data).hexdigest()==ref, name)
        path = dest/name
        path.parent.mkdir(parents=True,exist_ok=True)
        path.write_bytes(data)
        pos += len(data)+1


def build(lib, out):
    pf.require(git(ROOT,'rev-parse',pf.PRODUCT+':'+pf.SUB).decode().strip()==pf.CORE, '错误子模块')
    pf.require(pf.sha(lib)==pf.PINS[pf.LIB], '静态库与 C8 不符')
    out.mkdir(exist_ok=True,parents=True)
    with tempfile.TemporaryDirectory(dir=out) as tmp:
        tmp=Path(tmp)
        kit=tmp/'WN-003-C10-BUILD-KIT'
        src=tmp/'source'
        checkout(ROOT,pf.PRODUCT,src,paths)
        checkout(ROOT/pf.SUB,pf.CORE,src/pf.SUB)
        (src/pf.LIB).parent.mkdir(parents=True)
        shutil.copyfile(lib,src/pf.LIB)
        subprocess.run([sys.executable,'-I','-B',src/'scripts/sync_design.py','--check','--harmony-runtime'],check=True)
        (src/'C10-BUILD-INPUT.txt').write_bytes(
            f'source_commit={pf.PRODUCT}\ncore_commit={pf.CORE}\nversion_code=5\nrelease_version=0.1.4\n'.encode())
        archive=kit/pf.ARCHIVE
        archive.parent.mkdir(parents=True)
        for file in HERE.rglob('*'):
            rel=file.relative_to(HERE)
            if file.is_file() and (str(rel) in ('CONFIG.example.json','README.md') or
               rel.parts[0] in ('docs','linux','windows') and file.suffix in ('.py','.md','.sh','.ps1')):
                (kit/rel).parent.mkdir(parents=True,exist_ok=True)
                (kit/rel).write_bytes(file.read_bytes().replace(b'\r\n',b'\n'))
        items=pf.inventory(src)
        manifest=kit/'INPUT-MANIFEST.txt'
        pf.write_list(manifest,items)
        pf.gate(src,manifest)
        with archive.open('wb') as raw, gzip.GzipFile(filename='',fileobj=raw,mode='wb',mtime=0,compresslevel=5) as gz, tarfile.open(fileobj=gz,mode='w') as tar:
            for name in sorted(items):
                info=tarfile.TarInfo(name)
                info.size=(src/name).stat().st_size
                with (src/name).open('rb') as f:
                    tar.addfile(info,f)
        pf.unpack(archive,tmp/'restored')
        pf.gate(tmp/'restored',manifest)
        files=pf.inventory(kit)
        pf.write_list(kit/'UPLOAD.txt',{n:h for n,h in files.items() if n.startswith('linux/') or n in ('INPUT-MANIFEST.txt',pf.ARCHIVE)})
        pf.write_list(kit/'SHA256SUMS.txt',pf.inventory(kit))
        output=out/(kit.name+'.zip')
        with zipfile.ZipFile(output,'x',zipfile.ZIP_DEFLATED) as z:
            for name in sorted(pf.inventory(kit)):
                info=zipfile.ZipInfo(kit.name+'/'+name)
                info.compress_type=zipfile.ZIP_STORED if name==pf.ARCHIVE else zipfile.ZIP_DEFLATED
                z.writestr(info,(kit/name).read_bytes())
        print('source',pf.sha(archive),'zip',pf.sha(output),output)


if __name__=='__main__':
    build(Path(sys.argv[1]),Path(sys.argv[2]).resolve())
