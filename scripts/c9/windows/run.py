"""Windows entry point. No shell on Windows, no signing files in the upload list."""
from pathlib import Path
import base64
import getpass
import hashlib
import json
import os
import re
import subprocess
import sys
import tempfile
import time

K = Path(__file__).resolve().parents[1]
sys.path.insert(0,str(K/'linux'))
from preflight import ARCHIVE, PRODUCT, CORE, SDK, MODULE, read_list, require, sha, unpack, gate
from verify import verify

DEVICES = ['phone','tablet']
FILES = ['output/'+x for x in ('build.log','build.exit','BUILD-METADATA.txt','environment.txt','hvigor-version.txt')]
for dev in DEVICES:
    FILES += ['output/'+dev+ext for ext in ['.sha256','.exit','.verify.txt','.module.sha256']]
    FILES += [f'output/PrivateDocs-0.1.3-{dev}-arm64-release-unsigned.app']


def check(root, sums):
    for name,h in sums.items():
        require(sha(root/name)==h, '摘要不一致 '+name)


def restore(base, signed=False):
    table=read_list(base/'SHA256SUMS.txt')
    require(set(table)==set(FILES)|set(upload), '回传清单有缺失或多余项')
    check(base,table)
    check(base,upload)
    out=base/'output'
    require((out/'build.exit').read_text().strip()=='exit_code=0','未成功退出')
    require(all((base/n).stat().st_size for n in FILES), '空证据')
    meta=dict(line.split('=',1) for line in (out/'BUILD-METADATA.txt').read_text().splitlines())
    require(meta==dict(source_commit=PRODUCT,core_commit=CORE,release_version='0.1.3',version_code='4',
                       source_sha256=upload[ARCHIVE],cli_sha256=SDK,cli_version='26.0.1.450'), '构建信息异常')
    with tempfile.TemporaryDirectory(dir=base) as temp:
        src=Path(temp)
        unpack(base/ARCHIVE,src)
        gate(src,base/'INPUT-MANIFEST.txt')
        for dev in DEVICES:
            require((out/(dev+'.exit')).read_text().strip()=='0', dev+' 失败')
            name=f'PrivateDocs-0.1.3-{dev}-arm64-release-unsigned.app'
            require(read_list(out/(dev+'.sha256'))=={'output/'+name:sha(out/name)},'设备摘要不匹配')
            gate(src,base/'INPUT-MANIFEST.txt',dev,True)
            require((out/(dev+'.module.sha256')).read_text().strip()==sha(src/MODULE), '设备声明摘要不一致')
            verify(src,dev,out/name)
            if signed:
                verify(src,dev,base/'Signed'/name.replace('unsigned','signed'),out/name)
    print('完整回传、解包、双端结构及哈希通过')


def retry(fn):
    for i in range(3):
        try:
            return fn()
        except (subprocess.CalledProcessError,subprocess.TimeoutExpired):
            if i==2:
                raise
            print('传输中断，正在重试',i+1,flush=True)
            time.sleep(2)


def sdk_url(value):
    from urllib.parse import urlsplit
    url=value.strip()
    require(re.fullmatch(r"[A-Za-z0-9:/?&=.%_+~,;-]+", url), '请粘贴原始 HTTPS 直链，勿使用 Markdown 或转义')
    parts=urlsplit(url)
    require(parts.scheme=='https' and parts.netloc in ('contentcenter-vali-drcn.dbankcdn.cn','developer.huawei.com')
            and parts.path.endswith('/commandline-tools-linux-x64-26.0.1.450.zip')
            and not re.search(r'%(?![a-fA-F0-9]{2})', url), '下载来源或 CLI 版本不符')
    return url


def host_key(line, expected):
    rows = [p for row in line if len(p := row.split()) == 3 and p[1] == b'ssh-ed25519' and not p[0].startswith(b'#')]
    require(len(rows) == 1, 'Expected one ED25519 host key')
    kind,data = rows[0][1:]
    fp='SHA256:'+base64.b64encode(hashlib.sha256(base64.b64decode(data,validate=True)).digest()).decode().rstrip('=')
    require(fp==expected,'主机指纹不匹配，禁止连接')
    return kind,data


def connect():
    host,user,port=c['ServerAddress'],c['SshUser'],c['ServerPort']
    require(re.fullmatch('[a-zA-Z0-9][a-zA-Z0-9.-]*',host) and re.fullmatch('[a-z_][a-z0-9_-]*',user)
            and type(port)==int and 0<port<65536,'请检查主机、用户和端口')
    binpath=Path(c['GitForWindowsOpenSshBin'])
    key=Path(os.path.expandvars(c['SshKeyPath']))
    require(key.is_file(),'SSH 密钥路径不存在')
    line=subprocess.check_output([binpath/'ssh-keyscan.exe','-T','10','-p',str(port),'-t','ed25519',host],
                                 timeout=30,stderr=subprocess.DEVNULL).splitlines()
    kind,data=host_key(line,c['HostKeyFingerprint'])
    known=base/'known_hosts'
    addr=host if port==22 else f'[{host}]:{port}'
    known.write_bytes(addr.encode()+b' '+kind+b' '+data+b'\n')
    ssh=[binpath/'ssh.exe','-F','none','-p',str(port),'-i',key.as_posix(),'-o','BatchMode=yes',
         '-o','StrictHostKeyChecking=yes','-o','GlobalKnownHostsFile=none','-o','HostKeyAlgorithms=ssh-ed25519',
         '-o','UserKnownHostsFile=known_hosts','-o','IdentitiesOnly=yes','-o','ForwardAgent=no',
         '-o','ConnectTimeout=15','-o','ServerAliveInterval=15','-o','ServerAliveCountMax=3',user+'@'+host]
    remote='/opt/wanning/wn003-c9/'+run
    # Fresh Ubuntu droplet. A non-root user needs passwordless sudo.
    def call(cmd,data=b'',timeout=150):
        import shlex
        script='set -euo pipefail; umask 077; '+cmd.replace('@ROOT@',remote)
        prefix='' if user=='root' else 'sudo -n '
        return subprocess.run(ssh+[prefix+'bash -c '+shlex.quote(script)],cwd=base,input=data,
                              stdout=subprocess.PIPE,check=True,timeout=timeout).stdout
    call('mkdir -p @ROOT@/{linux,sources}; cd @ROOT@; test "$(id -u)" = 0')
    return lambda cmd,*args: call('cd @ROOT@; '+cmd,*args)


def send(name,h):
    size=(K/name).stat().st_size
    def attempt():
        stat=remote(f'if test -f {name}; then sha256sum {name}; else touch {name}.part; wc -c <{name}.part; fi').split()
        if len(stat)>1:
            require(stat[0].decode()==h,'同名冲突，请更换 RunId')
            return
        n=int(stat[0])
        require(n<=size,'上传残片异常，请更换 RunId')
        with (K/name).open('rb') as src:
            src.seek(n)
            while buf:=src.read(4*1024*1024):
                remote(f'test "$(wc -c <{name}.part)" = {n}; cat >>{name}.part',buf)
                n+=len(buf)
                print('上传',name,n,'/',size,flush=True)
        remote(f"echo '{h}  {name}.part' | sha256sum -c -; mv -n {name}.part {name}")
    retry(attempt)


def fetch(name,h):
    out=base/name
    out.parent.mkdir(exist_ok=True,parents=True)
    if out.exists():
        require(sha(out)==h,'本地文件冲突 '+name)
        return
    part=out.with_name(out.name+'.part')
    size=int(retry(lambda: remote('wc -c <'+name)))
    with part.open('ab') as f:
        while f.tell()<size:
            offset=f.tell()
            count=min(4194304,size-offset)
            buf=retry(lambda: remote(f'dd if={name} bs=1M iflag=skip_bytes,count_bytes skip={offset} count={count} status=none'))
            require(len(buf)==count,'片段长度异常，请重新回传')
            f.write(buf)
            print('回传',name,f.tell(),'/',size,flush=True)
    require(sha(part)==h,'残片校验失败，请移开对应 .part 后重试')
    part.rename(out)


def download():
    manifest=retry(lambda:remote('test -s SHA256SUMS.txt && sha256sum -c --quiet SHA256SUMS.txt && cat SHA256SUMS.txt'))
    path=base/'SHA256SUMS.txt'
    if path.exists():
        require(path.read_bytes()==manifest,'既有回传记录不匹配')
    else:
        path.write_bytes(manifest)
    table=read_list(path)
    require(set(table)==set(FILES)|set(upload) and all(table[n]==h for n,h in upload.items()),'远端清单不匹配')
    for n,h in table.items():
        fetch(n,h)
    restore(base)


if __name__=='__main__':
    action=sys.argv[1]
    check(K,read_list(K/'SHA256SUMS.txt'))
    upload=read_list(K/'UPLOAD.txt')
    require(set(upload)=={ARCHIVE,'INPUT-MANIFEST.txt','linux/preflight.py','linux/build.sh',
                         'linux/device.sh','linux/prepare.sh','linux/verify.py'},'上传白名单不符')
    upload['UPLOAD.txt']=sha(K/'UPLOAD.txt')
    if action in ('check','upload'):
        with tempfile.TemporaryDirectory(dir=K) as tmp:
            src=Path(tmp)
            unpack(K/ARCHIVE,src)
            for dev in DEVICES:
                gate(src,K/'INPUT-MANIFEST.txt',dev,True)
        if action=='check':
            print('本地预检通过，不连接服务器')
            sys.exit()
    c=json.loads((K/'CONFIG.json').read_text(encoding='utf-8-sig'))
    run=c['RunId']
    require(re.fullmatch('C9-[A-Za-z0-9-]{1,40}',run) and c['ExpectedSourceCommit']==PRODUCT
            and c['ExpectedCoreCommit']==CORE,'RunId 或提交不匹配')
    base=K/'runs'/run
    base.mkdir(parents=True,exist_ok=True)
    if action=='candidate':
        dev, file=sys.argv[2:]
        require(dev in DEVICES,'设备错误')
        with tempfile.TemporaryDirectory(dir=base) as temp:
            src=Path(temp)
            unpack(K/ARCHIVE,src)
            verify(src,dev,file,base/'output'/f'PrivateDocs-0.1.3-{dev}-arm64-release-unsigned.app')
        sys.exit()
    if action in ('verify','signed'):
        restore(base,action=='signed')
        sys.exit()
    remote=connect()
    if action=='upload':
        for n,h in upload.items():
            send(n,h)
        remote('sha256sum -c UPLOAD.txt')
        print('上传及远端核验通过')
    elif action=='build':
        remote("echo '"+upload['UPLOAD.txt']+"  UPLOAD.txt' | sha256sum -c -; sha256sum -c UPLOAD.txt")
        state=remote('if test -s SHA256SUMS.txt; then echo done; elif flock -n .lock true; then echo idle; else echo active; fi').strip()
        if state==b'idle':
            url=''
            if remote('test -f cli.zip || echo need').strip():
                require(sys.stdin.isatty(),'请在交互式终端运行')
                url=getpass.getpass('粘贴官方 Linux CLI 临时下载地址（隐藏输入） ').strip()
                url=sdk_url(url)
            remote('IFS= read -r url; nohup bash linux/build.sh <<<"$url" >launch.log 2>&1 &', (url+'\n').encode())
            del url
            time.sleep(3)
        for i in range(150):
            status=retry(lambda:remote('if test -s SHA256SUMS.txt; then echo done; elif flock -n .lock true; then echo failed; else echo active; fi; tail -n 3 output/build.log || tail launch.log'))
            print(status.decode('utf8','replace'),flush=True)
            if status.startswith(b'done'):
                download()
                break
            require(status.startswith(b'active'),'构建未完成，请检查 output/build.log、build.exit 与 launch.log')
            time.sleep(20)
        else:
            sys.exit('监控超时，重新运行 02 接续，勿销毁主机')
    elif action=='download':
        download()
    else:
        sys.exit('未知步骤')
