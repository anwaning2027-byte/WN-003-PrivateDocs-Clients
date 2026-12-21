"""WN-003 C8 explicit public candidate. No glob uploads, no replacement, no draft promotion without a digest check."""
import argparse, hashlib, io, json, re, subprocess, sys, tarfile, zipfile
from pathlib import Path

REPO = 'anwaning2027-byte/WN-003-PrivateDocs-Clients'
TAG = 'wn003-harmonyos-0.1.2-build3'
SOURCE = 'a05dbf0b81183daf61b7eb47a77db7a39a03c970'
ROOT = Path(__file__).resolve().parents[2]
api = 'repos/' + REPO
def need(value, name):
    if not value:
        raise ValueError(name)
def digest(data):
    return hashlib.sha256(data).hexdigest()
def sha(path):
    return digest(path.read_bytes())
def scan(name, data):
    need(not re.search(r'(?i)(?:^|/)(?:\.git|\.ssh|\.env|config\.local\.json)(/|$)|\.(p12|p7b|jks|pem|key|cer|keystore|log|partial)$', name), '文件不在发布范围 '+name)
    need(not any(x in data for x in [b'-----' + b'BEGIN PRIVATE KEY',b'-----' + b'BEGIN OPENSSH',b'-----' + b'BEGIN EC PRIVATE',b'-----' + b'BEGIN RSA PRIVATE',b'github_' + b'pat_',b'HW-CC-' + b'Sign=',b'Authorization:' + b' Bearer',b'X-Amz-' + b'Signature=',b'C:' + b'\\Users\\',b'C:/' + b'Users/', b'-----' + b'BEGIN ENCRYPTED PRIVATE KEY']), '敏感模式 '+name)
    need(not re.search(rb'(?:gh[pousr]_[a-zA-Z0-9]{36}|AKIA[A-Z0-9]{16}|https://[^\s/]+:[^\s/]+@)',data), '令牌模式 '+name)

def audit_pack(signed,unsigned,device):
    subprocess.run([sys.executable,'-X','utf8',str(ROOT/'scripts/check_harmony_release_app.py'),str(signed),'--device',device],check=True)
    with zipfile.ZipFile(signed) as app, zipfile.ZipFile(unsigned) as orig:
        need(sorted(app.namelist())==['entry-default.hap','pac.json','pack.info'],'额外 APP 成员')
        for n in app.namelist():
            need(app.read(n)==orig.read(n),'签名改变包内成员')
        with zipfile.ZipFile(io.BytesIO(app.read('entry-default.hap'))) as hap:
            for name in hap.namelist():
                data=hap.read(name)
                scan(name,data)
                need(not name.endswith(('.py','.pyc','.ps1','.sh','.a','.ts','.ets','.cpp','.bat','.jar')),'开发文件')
                if name.endswith('.so'):
                    need(data[:6]==b'\x7fELF\x02\x01' and data[18:20]==b'\xb7\0' and b'libpython' not in data,'ELF')
            for key in ['不同意','explicitConsentPolicyV2','重新查看隐私政策']:
                need(key.encode() in hap.read('ets/modules.abc'),'隐私入口 '+key)
            need(digest(hap.read('libs/arm64-v8a/libc++_shared.so'))=='f9e10eb9b8b560bd82d72a46882a2810ae2bd9d884e39d6db248f343d23649f6','LLVM 运行库')
            need(hap.read('resources/rawfile/rust_notices.txt')==(ROOT/'apps/harmonyos/entry/src/main/resources/rawfile/rust_notices.txt').read_bytes(),'许可声明')

def stage(cfg):
    path=Path(cfg['LocalProvenanceDirectory'])
    unsigned=Path(cfg['LocalUnsignedDirectory'])
    signed=Path(cfg['LocalSignedDirectory'])
    inputs=path/'inputs'
    dest=path/'public'
    dest.mkdir(exist_ok=True)
    entries={}
    def include(name,data):
        scan(name,data)
        to=dest/name
        if to.exists():
            need(sha(to)==digest(data),'不覆盖 '+name)
        else:
            with to.open('xb') as out: out.write(data)
        entries[name]=sha(to)
    need(cfg['ExpectedSourceCommit']==SOURCE,'产品提交')
    for line in (unsigned/'REMOTE-SHA256SUMS.txt').read_text().splitlines():
        expected,rel=line.split('  ')
        file=unsigned/Path(rel).name if '/' in rel else inputs/rel
        if rel=='build-harmony.sh': file=inputs/'source/scripts/harmony-release'/rel
        need(sha(file)==expected,'云端清单 '+rel)
    a=inputs/'source-with-core.tar.gz'
    need(sha(a)=='e79de3003461f5fc6d1fab011738135ce1e2567b6e5b5e1583dc4171acec24f5','归档')
    with tarfile.open(a) as tar:
        files={}
        for m in tar:
            if m.isdir(): continue
            n=m.name.removeprefix('./')
            need(m.isfile() and n not in files and not n.startswith('/') and '..' not in Path(n).parts,'归档结构')
            data=tar.extractfile(m).read()
            scan(n,data)
            files[n]=digest(data)
        core='third_party/privatedocs-core/'
        need(files['artifacts/ohos/arm64-v8a/libwanning_privatedocs.a']==cfg['CoreArchiveSha256'],'Rust')
        paths=subprocess.check_output(['git','-C',str(ROOT/core),'ls-tree','-r','--name-only',cfg['ExpectedCoreCommit']]).decode().splitlines()
        for n in paths:
            need(files[core+n]==sha(ROOT/core/n),'子模块 '+n)
        print('输入扫描通过',len(files),'完整子模块',len(paths))
    include(a.name,a.read_bytes())
    for name in ['core-abi-include.tar','launch.sh']: include(name,(inputs/name).read_bytes())
    for name in ['BUILD-METADATA.txt','REMOTE-SHA256SUMS.txt','build.exit','hvigor-version.txt']:
        include(name,(unsigned/name).read_bytes())
    log=re.sub(r'\x1b\[[0-9;]*m','',(unsigned/'build.log').read_text(encoding='utf8'))
    log=re.sub(r'/opt/wanning/wn003-harmony-c8/runs/[^/\s]+','<RUN>',log).replace('/opt/wanning/','<TOOLS>/')
    need(not re.search(r'(?i)https?://|/home/|/root/|password=|token=|(?:\d{1,3}\.){3}\d{1,3}:',log),'日志需人工复核')
    include('build-sanitized.txt',log.encode())
    include('LLVM-libcxx-NOTICE.txt',(path/'LLVM-libcxx-NOTICE.txt').read_bytes())
    for n in ['SIGNED-SHA256SUMS.txt','SIGNING-ACCEPTANCE.md']: include(n,(signed/n).read_bytes())
    for device in ['phone','tablet']:
        name=f'PrivateDocs-0.1.2-{device}-arm64-release-signed.app'
        f=signed/name
        need(sha(f)+'  '+name in (signed/'SIGNED-SHA256SUMS.txt').read_text().splitlines(),'正式包哈希')
        need(sha(f)=={'phone':'24e6b9fffaba5949979c5429de6a6b525f517edf76025f89960c28218f69ff86',
                      'tablet':'7b8460e6b2444125597b32677feecca99cddecde3d386f98eef9b5ae5a675a43'}[device],'非验签固定包')
        audit_pack(f,unsigned/name.replace('-signed','-unsigned'),device)
        include(name+'.zip',f.read_bytes())
    for n in ['C8-REPORT.md']:include(n,(ROOT/'docs'/n).read_bytes().replace(b'\r\n',b'\n'))
    buf=io.BytesIO()
    with zipfile.ZipFile(buf,'w',zipfile.ZIP_DEFLATED) as z:
        for pattern in ['01-*.ps1','02-*.sh','03-*.ps1','04-*.ps1','build-harmony.sh','config.example.json','c8_archive.py']:
            f,=Path(__file__).resolve().parent.glob(pattern)
            data=f.read_bytes().replace(b'\r\n',b'\n');scan(f.name,data)
            info=zipfile.ZipInfo('scripts/harmony-release/'+f.name)
            z.writestr(info,data,compress_type=zipfile.ZIP_DEFLATED)
    include('C8-scripts.zip',buf.getvalue())
    include('SHA256SUMS.txt',''.join(f'{entries[n]}  {n}\n' for n in sorted(entries)).encode())
    print('已审核附件',len(entries))
    return dest,entries

def gh(*args,timeout=90):
    return subprocess.check_output(['gh',*args],timeout=timeout,stderr=subprocess.PIPE).decode().strip()

def remote():
    rows=json.loads(gh('api',api+'/releases?per_page=100'))
    return next((x for x in rows if x['tag_name']==TAG),None)

def deliver(dest,entries,publish):
    need(json.loads(gh('api',api))['visibility']=='public','可见性变更')
    release=remote()
    if not release and publish:
        gh('release','create',TAG,'-R',REPO,'--target',SOURCE,'--draft','--prerelease','--title','隐私文档 · HarmonyOS NEXT 0.1.2 (3) 送审候选','--notes',
           '0.1.1 手机正式审核未通过。0.1.2 尚未重新提审，待真机验收。此处为 GitHub 候选归档，不代表华为审核通过或已上架。手机和平板分别提供正式签名 App Pack。下载后仅去掉文件名末尾 .zip，勿解压。校验原始字节请见 SIGNED-SHA256SUMS.txt。仅供华为市场提交，非可直接安装的 HAP。完整构建输入不含商业 SDK 或私钥。')
        release=remote()
    need(release and release['target_commitish']==SOURCE,'Release 目标异常')
    def validate(row):
        got={a['name']:a['digest'] for a in row['assets']}
        for n,v in got.items(): need(n in entries and v=='sha256:'+entries[n],'服务端冲突 '+n)
        return got
    have=validate(release)
    if release['draft'] and publish:
        for n in entries:
            if n in have: continue
            for attempt in range(2):
                try:
                    gh('release','upload',TAG,'-R',REPO,str(dest/n),timeout=180)
                    print('上传',n,flush=True)
                    break
                except (subprocess.CalledProcessError,subprocess.TimeoutExpired):
                    if n in validate(remote()):break
                    if attempt:raise RuntimeError('上传失败 '+n) from None
        need(len(validate(remote()))==len(entries),'草稿不完整')
        gh('release','edit',TAG,'-R',REPO,'--draft=false','--prerelease','--latest=false')
        release=remote()
    need(not release['draft'] and len(validate(release))==len(entries),'附件摘要不齐')
    need(json.loads(gh('api',api+'/git/ref/tags/'+TAG))['object']['sha']==SOURCE,'标签错误')
    print('服务端逐项摘要通过',len(entries),flush=True)
    folder=dest.parent/'readback'
    folder.mkdir(exist_ok=True)
    failed=[]
    for a in sorted(release['assets'],key=lambda a:a['size']):
        n=a['name'];out=folder/n;partial=folder/(n+'.partial')
        if out.exists():need(sha(out)==entries[n],'本地恢复副本冲突');continue
        for url in [a['browser_download_url'],a['url']]:
            if not partial.exists() or partial.stat().st_size<a['size']:
                subprocess.run(['curl.exe','-q','--proto','=https','--proto-redir','=https','--connect-timeout','12','--max-time','105','-fLsS','-H','Accept: application/octet-stream','--continue-at','-','-o',str(partial),url],stderr=subprocess.DEVNULL)
            if partial.exists() and partial.stat().st_size>=a['size']:
                need(sha(partial)==entries[n],'下载哈希不符 '+n)
                partial.rename(out);print('实际下载通过',n,flush=True);break
        else:failed.append(n)
    need(not failed,'未回读 '+str(failed))
    (folder.parent/'verified.json').write_text(json.dumps(entries,indent=2))
    print('恢复通过',len(entries))

if __name__=='__main__':
    parser=argparse.ArgumentParser()
    parser.add_argument('config',type=Path)
    mode=parser.add_mutually_exclusive_group()
    mode.add_argument('--publish',action='store_true')
    mode.add_argument('--readback',action='store_true')
    args=parser.parse_args()
    dest,entries=stage(json.loads(args.config.read_text(encoding='utf-8-sig')))
    if args.publish or args.readback:
        try: deliver(dest,entries,args.publish)
        except subprocess.CalledProcessError as exc:
            print('GitHub CLI error',exc.returncode,re.sub(r'https?://\S+','<url>',exc.stderr.decode(errors='replace'))[:200])
            sys.exit(1)

