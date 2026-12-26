import assert from 'node:assert/strict';
import { readFile } from 'node:fs/promises';
import { stripTypeScriptTypes } from 'node:module';
import { describe, it } from 'node:test';

const source = new URL('../apps/harmonyos/entry/src/main/ets/', import.meta.url);
const read = (name) => readFile(new URL(name + '.ets', source), 'utf8');
const asData = (ts) => 'data:text/javascript;base64,' + Buffer.from(
  stripTypeScriptTypes(ts, { mode: 'transform' }),
).toString('base64');
const domain = asData((await read('Domain')).replace("import { image } from '@kit.ImageKit';", ''));
const fromDomain = (ts) => ts.replace("'./Domain'", JSON.stringify(domain));
const { RectPx, Region, Size, Source, Plan, Effect, Tool } = await import(domain);
const geometry = asData(fromDomain(await read('MaskGeometry')));
const { edgeAnchor, hitMask, changeMask, maskHandles } = await import(geometry);
const { orientationValue } = await import(asData(fromDomain(await read('ImportOrientation'))));

describe('HarmonyOS import orientation normalization', () => {
  it('accepts explicit undefined zero and all documented orientations', () => {
    assert.equal(orientationValue('Unknown Value 0'), 1);
    assert.equal(orientationValue(' 0 '), 1);
    for (let i = 1; i <= 8; i++) assert.equal(orientationValue(String(i)), i);
    assert.equal(orientationValue('Right-top'), 6);
    assert.equal(orientationValue('Right-bottom'), 7);
  });

  it('rejects invalid and ambiguous values', () => {
    for (const value of ['', '9', 'Unknown Value', 'Unknown Value 9', '01', '-1']) {
      assert.throws(() => orientationValue(value), { status: 19 });
    }
  });
});

describe('HarmonyOS mask geometry', () => {
  const r = new RectPx(50, 40, 150, 120);
  const regions = [new Region(r, new Effect()), new Region(new RectPx(70, 60, 90, 80), new Effect())];
  const size = new Size(200, 160);

  it('hits all eight handles, the topmost body, and the viewport margin', () => {
    for (const edge of maskHandles) {
      const x = edgeAnchor(r, edge, true), y = edgeAnchor(r, edge, false);
      const hit = hitMask(regions, 0, x, y, 1.5);
      assert.equal(hit?.edge, edge);
      assert.equal(hit?.index, 0);
    }
    assert.equal(hitMask(regions, 0, 45, 40, 2)?.edge, 'nw');
    assert.equal(hitMask(regions, -1, 80, 70, 2)?.index, 1);
    assert.equal(hitMask(regions, 0, 10, 10, 2), undefined);
  });

  it('maps displacement through fit times zoom once and clamps every edited edge', () => {
    assert.deepEqual(changeMask(r, size, 'move', 24, -9, 1.5), new RectPx(66, 34, 166, 114));
    assert.deepEqual(changeMask(r, size, 'move', 1000, -900, 1), new RectPx(100, 0, 200, 80));
    assert.deepEqual(changeMask(r, size, 'nw', 1000, -1000, 1), new RectPx(149, 0, 150, 120));
    assert.deepEqual(changeMask(r, size, 'se', 1000, -1000, 1), new RectPx(50, 40, 200, 41));
  });
});

// Exercise the editor methods directly without evaluating ArkUI rendering or a device event source.
const editor = await read('Editor');
const body = editor.slice(editor.indexOf('export struct EditorScreen'), editor.indexOf('  @Builder region(i:'));
assert.ok(body.startsWith('export struct EditorScreen') && body.includes('private touch('));
const projected = asData(
  'import { Size, RectPx, Tool, Effect, Region } from ' + JSON.stringify(domain) + ';\n' +
  'import { changeMask, hitMask } from ' + JSON.stringify(geometry) + ';\n' +
  'import { Palette } from ' + JSON.stringify(asData(await read('Design'))) + ';\n' +
  'enum TouchType { Down, Up, Move, Cancel }\n' +
  body.replace('struct EditorScreen', 'class EditorScreen').replace(/@(?:ObjectLink|Prop|State) /g, '') +
  '}',
);
const { EditorScreen } = await import(projected);

function editorFixture() {
  const screen = new EditorScreen(), plan = new Plan(), edits = [];
  plan.regions = [new Region(new RectPx(50, 40, 150, 120), new Effect())];
  screen.store = {
    plan, source: new Source('synthetic','input',new Size(200, 160),new Size(200, 160),false),
    foreground: true, busy: false, originalVisible: false, tool: Tool.Mask,
    edit: (plan) => edits.push(plan),
  };
  screen.canvasWidth = 200;
  return { screen, edits };
}

const p = (id,x,y) => ({ id, x, y });
const event = (screen,type,touches,changedTouches=touches) => screen.touch({ type,touches,changedTouches });

describe('HarmonyOS editor touch dispatch on host', () => {
  it('commits one ProcessingPlan after lifting a finger, including when zoomed', () => {
    const { screen, edits } = editorFixture();
    screen.zoom = 2;
    event(screen, 0, [p(1, 100, 155)]);
    event(screen, 2, [p(1, 120, 165)]);
    assert.equal(edits.length, 0);
    event(screen, 1, [], [p(1, 122, 165)]);
    assert.deepEqual(edits.map(plan => plan.regions[0].rect), [new RectPx(61,45,161,125)]);
    assert.equal(screen.canvasOwnsTouch, false);
  });

  it('abandons a draft after cancellation or a second finger, then accepts a new drag', () => {
    const { screen, edits } = editorFixture();
    event(screen, 0, [p(1, 100, 155)]);
    event(screen, 2, [p(1, 120, 165)]);
    event(screen, 3, []);
    assert.equal(edits.length, 0);
    event(screen, 0, [p(2, 100, 155)]);
    event(screen, 2, [p(2, 110, 165)]);
    event(screen, 0, [p(2, 110, 165),p(3, 140, 165)],[p(3,140,165)]);
    assert.equal(screen.ghost, undefined);
    event(screen, 2, [p(2, 100, 165),p(3, 150, 165)]);
    assert.ok(screen.zoom>1);
    event(screen, 1, [p(2, 100, 165)],[p(3,150,165)]);
    event(screen, 2, [p(2, 120, 175)]);
    event(screen, 1, [],[p(2,120,175)]);
    assert.equal(edits.length, 0);
    assert.equal(screen.canvasOwnsTouch, false);
    event(screen, 0, [p(4, 125, 165)]);
    event(screen, 1, [],[p(4,140,170)]);
    assert.equal(edits.length, 1);
  });
});

// C8 host projection: run the actual Store logic, substitute only platform/native boundaries.
const storeText = await read('Store');
const policy = asData(await read('PrivacyPolicy'));
const storeCode = storeText.slice(storeText.indexOf('export class Store'));
const {Store, calls, Kernel} = await import(asData(
  "import {Plan,Paper,AppScreen,Progress,Tool,PickMode,CoreError,Encoding,Mark,civilDate,errorText,BatchLine,Page} from "+JSON.stringify(domain)+";\n"+
  "import {PRIVACY_POLICY_VERSION} from "+JSON.stringify(policy)+";\n"+
  "export const calls:string[]=[];\n"+
  "export const Kernel={caps:()=>({edge:4096}),cancel:(id:string)=>calls.push('cancel '+id),release:(id:string)=>calls.push('release '+id)};\n"+
  storeCode
));
const { AppScreen } = await import(domain);
const { PRIVACY_POLICY_VERSION } = await import(policy);
function storage(value='') {
  return {value, writes:0, starts:0, reads:0,
    async hasAcceptedPrivacy(v){this.reads++;return this.value===v},
    async acceptPrivacy(v){this.writes++;this.value=v},
    async start(){this.starts++}};
}
describe('C8 privacy gates and continuity',()=>{
  it('reject, restart, reconsider and double-tap',async()=>{
    const disk=storage(), a=new Store();
    await a.start(disk); a.declinePrivacy(); await a.acceptPrivacy();
    assert.equal(a.declined,true);assert.equal(disk.starts+disk.writes,0);
    assert.equal(a.cap,undefined); assert.equal(a.screen,AppScreen.Privacy);
    const b=new Store();await b.start(disk);assert.equal(b.firstRunPrivacy,true);
    b.declinePrivacy(); b.declined=false;
    await Promise.all([b.acceptPrivacy(),b.acceptPrivacy()]);
    assert.equal(b.screen,AppScreen.Home); assert.equal(disk.writes,1);
    const fresh=new Store();await fresh.start(disk);
    assert.equal(fresh.firstRunPrivacy,false);assert.equal(disk.writes,1);
  });
  it('different policy, background and persistence failure remain gated',async()=>{
    const disk=storage('earlier'), a=new Store();await a.start(disk);
    a.setForeground(false);await a.acceptPrivacy();assert.equal(disk.starts,0);
    a.setForeground(true);disk.acceptPrivacy=async()=>{throw new Error('storage')};
    await a.acceptPrivacy();assert.equal(a.firstRunPrivacy,true);assert.equal(a.cap,undefined);
    assert.equal(a.screen,AppScreen.Privacy);assert.ok(a.notice);
  });
  it('C7 entry does not imply explicit consent; Back handler cannot write consent',async()=>{
    const ui=await read('pages/Index'), platform=await read('Platform');
    assert.ok(!platform.includes("'acceptedPolicyVersion'"));
    assert.equal(platform.split("'explicitConsentPolicyV2'").length-1,2);
    assert.equal(ui.split('this.model.acceptPrivacy()').length-1,1);
    assert.doesNotMatch(ui.slice(ui.indexOf('onBackPress()'),ui.indexOf('private back()')),/acceptPrivacy/);
    assert.match(ui,/Button\('不同意'/);
  });
  it('does not cancel a native job or restart session on reattachment',async()=>{
    const disk=storage(PRIVACY_POLICY_VERSION), s=new Store(); await s.start(disk);
    s.screen=AppScreen.Queue;s.originalVisible=true;s.job='17';s.busy=true;
    s.lines=[{saved:'fixture'}];s.progress.done=3;s.result={pages:2};s.pending=[{}];
    s.setForeground(false);await s.start(storage());s.setForeground(true);
    assert.equal(s.originalVisible,false);assert.equal(s.screen,AppScreen.Queue);
    assert.equal(s.progress.done,3);assert.equal(s.lines[0].saved,'fixture');
    assert.equal(s.result.pages,2);assert.equal(s.pending.length,1);
    assert.equal(s.platform,disk);assert.equal(disk.starts,1);assert.deepEqual(calls,[]);
    s.cancel();assert.deepEqual(calls,['cancel 17']);
  });
  it('preserves source anchor and committed masks across width and height changes',()=>{
    const {screen:s,edits}=editorFixture();s.zoom=3;s.panX=12;s.panY=-12;
    const original=JSON.stringify(s.store.plan);
    const centre=()=>[(s.canvasWidth/2-s.left())/s.canvasScale(),(s.canvasHeight/2-s.top())/s.canvasScale()];
    const initial=centre();
    for (const [w,h] of [[850,620],[360,290],[480,280],[200,310]]){
      s.resizeCanvas(w,h);
      assert.ok(centre().every((v,i)=>Math.abs(v-initial[i])<1e-6));
      assert.equal(s.zoom,3); assert.equal(JSON.stringify(s.store.plan),original);
    }
    s.zoom=1;s.panX=0;s.panY=0;
    event(s,0,[p(1,100,155)]);event(s,2,[p(1,120,165)]);
    s.resizeCanvas(340,210);event(s,1,[],[p(1,130,175)]);
    assert.equal(edits.length,0);assert.equal(s.ghost,undefined);
  });
  it('responsive split and selected effect follow current plan after undo',()=>{
    const {screen:s}=editorFixture();
    for(const [w,h,half,wide] of [[320,640,false,false],[910,650,false,true],[800,910,true,false],[810,650,true,true],[600,260,false,true]]){
      s.viewWidth=w;s.viewHeight=h;s.halfFold=half;assert.equal(s.sideBySide(),wide);
    }
    s.selected=0;s.shape='blur';assert.equal(s.currentShape(),'solid');
    assert.match(editor,/label:'租房',active:this.plan.watermark.text===/);
    assert.match(editor,/@Prop active:boolean/);
  });
});

const {CoreError, PickMode, errorText} = await import(domain);
const platformText = await read('Platform');
const {Platform,image} = await import(asData(
  'import {CoreError,Size,Pending} from '+JSON.stringify(domain)+';\nexport const image={};\n'+
  platformText.slice(platformText.indexOf('export class Imported'))
));
const bitmap=()=>({release:async()=>{}});
async function fixture(){
  const s=new Store(), disk=storage(PRIVACY_POLICY_VERSION);
  Object.assign(Kernel,{edit:async()=>{},check:x=>x,call:async()=>({fields:[0,'23']}),
    prepare:async()=> '24',read:async()=>({format:1}),pixel:async()=>bitmap(),encode:x=>x,poll:()=>s.progress});
  Object.assign(disk,{choose:async()=>['one'],pick:async path=>({path,original:new Size(100,150)}),
    ingest:async p=>({source:{path:p.path,size:p.original,alpha:true},session:'11',thumbnail:bitmap()})});
  await s.start(disk);s.cap={items:8,fits:x=>x.width<=4096};return s;
}
describe('C9 host state machine with simulated OS and job boundaries',()=>{
  it('binds export to live state and keeps an offline address',async()=>{
    const ui=await read('pages/Index');
    assert.match(ui,/\.enabled\(!this\.model\.busy&&!!this\.model\.source&&!!this\.model\.preview\)/);
    assert.doesNotMatch(ui+await read('PrivacyPolicy'),/共创|WN-003|Android|iOS/);
    assert.match(ui,/gmail\.com'.*copyOption\(CopyOptions\.LocalDevice\)/);
    assert.equal(PRIVACY_POLICY_VERSION,'2026-12-22');
  });
  it('identifies formats and explains unsupported, animated, broken and HEIC inputs',async()=>{
    const p=new Platform({cacheDir:''});
    for(const [hex,type] of [['ffd8ff','jpeg'],['89504e470d0a1a0a','png'],['524946460000000057454250','webp'],['00000000667479706865696300000000','heic']]){
      const b=Uint8Array.from(Buffer.from(hex,'hex')).buffer;
      assert.equal(p.inputFormat(b),type);p.fileBytes=async()=>b;
      image.createImageSource=()=>({getImageInfo:async()=>({size:{width:20,height:30}}),getFrameCount:async()=>2,release:async()=>{}});
      await assert.rejects(p.inspect('','',{}),{status:17});
      image.createImageSource=()=>{throw Error('decoder')};
      await assert.rejects(p.inspect('','',{}),{status:type==='heic'?-101:18});
    }
    assert.throws(()=>p.inputFormat(new ArrayBuffer(5)),{status:16});
    assert.match(errorText(-101),/HEIC/);
    delete p.fileBytes;
    p.readAuthorized=async()=>{throw Error('private uri')};
    await assert.rejects(p.fileBytes('x',1),{status:33});
  });
  it('keeps a previous result on cancellation and failed reselect, then replaces it',async()=>{
    const s=await fixture();await s.pick(true);assert.equal(s.plan.encoding.format,'png');
    assert.equal(s.preview,s.original);await s.exportImage(false);assert.equal(s.screen,AppScreen.Result);
    const old=s.result; s.platform.choose=async()=>[];await s.pick(false);
    assert.equal(s.result,old);s.platform.choose=async()=>['two'];
    const take=s.platform.ingest;s.platform.ingest=async()=>{throw new CoreError(22)};
    await s.pick(true);assert.equal(s.result,old);assert.match(s.notice,/内存/);assert.equal(s.busy,false);
    s.platform.ingest=take;await s.pick(true);assert.equal(s.result,undefined);assert.equal(s.source.path,'two');
  });
  it('recovers from a failed preview, survives reattachment, blocks premature export',async()=>{
    const s=await fixture();s.scenario={text:'测试'};
    const good=Kernel.pixel;Kernel.pixel=async()=>{throw new CoreError(18)};
    await s.pick(true);assert.equal(s.preview,undefined);assert.match(s.notice,/解码/);
    await s.exportImage(false);assert.equal(s.result,undefined);
    const latch=Promise.withResolvers(),started=Promise.withResolvers();
    Kernel.pixel=()=>{started.resolve();return latch.promise};
    const pending=s.retryPreview();await started.promise;
    s.setForeground(false);s.setForeground(true);await s.exportImage(false);assert.ok(s.busy);
    latch.resolve(bitmap());await pending;assert.ok(s.preview);assert.equal(s.busy,false);
    Kernel.pixel=good;await s.exportImage(false);assert.equal(s.screen,AppScreen.Result);
  });
  it('discards late ingest and export results and releases busy',async()=>{
    const s=await fixture(), take=s.platform.ingest;
    s.platform.ingest=async p=>{s.cancel();return take(p)};
    await s.pick(true);assert.equal(s.source,undefined);assert.equal(s.busy,false);
    s.platform.ingest=take;await s.pick(true);Kernel.read=async()=>{s.cancel();return {format:1}};
    await s.exportImage(false);assert.equal(s.screen,AppScreen.Editor);assert.equal(s.busy,false);
    assert.equal(s.result,undefined);assert.match(s.notice,/取消/);
  });
  it('handles large image consent and partial batch rejection',async()=>{
    const s=await fixture();s.platform.pick=async path=>({path,original:new Size(5000,4000)});
    await s.pick(true);assert.equal(s.pending.length,1);assert.equal(s.source,undefined);
    s.pending=[];s.mode=PickMode.Batch;s.platform.choose=async()=>['bad','ok'];
    s.platform.pick=async path=>{if(path==='bad')throw new CoreError(17);return {path,original:new Size(10,20)}};
    await s.pick(true);assert.equal(s.batchSources.length,1);assert.match(s.notice,/动态图/);assert.equal(s.busy,false);
  });
});

describe('C10 single module across changing windows',()=>{
  it('allocates canvas and settings without losing a selected region, edit or task',()=>{
    const {screen:s,edits}=editorFixture();
    const st=s.store, current=st.plan;
    s.selectRegion(0);s.changeZoom(2);st.busy=true;st.canUndo=true;st.progress={done:3};
    for(const [width,height,half] of [[320,560,false],[412,753,false],[810,900,false],[810,900,true],
       [900,605,true],[1240,740,false],[860,1180,false],[600,256,false],[320,560,false]]){
      s.viewWidth=width;s.viewHeight=height;s.halfFold=half;
      for(const collapsed of [true,false]){
        s.collapsed=collapsed;
        const side=s.sideBySide();
        assert.equal(s.boardWidth()+(side?s.traySize()+s.railWidth():0),width);
        assert.equal(s.boardHeight()+(side?0:s.traySize()+62),height);
        assert.ok(s.boardWidth()>=240&&s.boardHeight()>130);
        s.resizeCanvas(s.boardWidth()-12,s.boardHeight()-52);
        assert.equal(s.selected,0);assert.equal(st.selectedRegion,0);assert.equal(s.zoom,2);
        assert.equal(st.plan,current);assert.ok(st.busy&&st.canUndo);assert.equal(st.progress.done,3);
      }
    }
    s.changeZoom(9);assert.equal(s.zoom,5);s.changeZoom(0.1);assert.equal(s.zoom,1);
    const attached=new EditorScreen();attached.store=st;attached.aboutToAppear();
    assert.equal(attached.selected,0);assert.equal(edits.length,0);
  });
  it('has one product and one entry for both device classes, without permissions',async()=>{
    const json=async path=>JSON.parse(await readFile(new URL(path,source),'utf8'));
    const mod=(await json('../module.json5')).module;
    assert.deepEqual(mod.deviceTypes,['phone','tablet']);assert.equal(mod.requestPermissions,undefined);
    const app=(await json('../../../../AppScope/app.json5')).app;
    assert.deepEqual([app.versionName,app.versionCode],['0.1.4',5]);
    const config=await json('../../../../build-profile.json5');
    assert.equal(config.app.products.length,1);assert.equal(config.modules.length,1);
  });
  it('preserves order across page reordering, delete and undo',()=>{
    const s=new Store();const pages=[1,2,3].map(n=>({source:{path:String(n)}}));
    s.pages=pages;s.movePage(2,0);s.dropPage(1);s.undoDrop();
    assert.deepEqual(s.pages.map(p=>p.source.path),['3','1','2']);
  });
});

it('keeps the centre of a tiny selection draggable without stealing the corner',()=>{
  const r=[new Region(new RectPx(2,4,10,12),new Effect())];
  assert.equal(hitMask(r,0,6,8,1).edge,'move');
  assert.equal(hitMask(r,0,2,4,1).edge,'nw');
});

describe('C10 panel interactions',()=>{
  function setup(){
    const {screen:s,edits}=editorFixture();
    s.store.edit=next=>{edits.push(next);s.store.plan=next;};
    s.selectRegion(0);
    return {s,edits};
  }
  it('keeps the chosen solid colour while switching effects without editing the other region',()=>{
    const {s,edits}=setup();
    s.changeColor('#FFFFFF');s.add();
    assert.equal(s.activeInk(),'#FFFFFF');
    s.changeColor('#B18F78');s.chooseMode('mosaic');
    assert.deepEqual(s.store.plan.regions[1].effect,new Effect('mosaic'));
    s.chooseMode('blur');
    assert.deepEqual(s.store.plan.regions[1].effect,new Effect('blur'));
    s.chooseMode('solid');
    assert.equal(s.activeInk(),'#B18F78');
    s.selectRegion(0);
    assert.equal(s.activeInk(),'#FFFFFF');
    s.changeColor('#FFFFFF');s.chooseMode('solid');
    assert.equal(edits.length,6);
  });
  it('collapses precision on selection, clamps edits and selects a neighbour on deletion',()=>{
    const {s}=setup();
    assert.equal(s.precise,false);
    s.precise=true;s.add();assert.equal(s.precise,false);
    s.exact(1,2,2000);
    assert.equal(s.rect(1).right,200);
    s.precise=true;s.allRegions=true;s.selectRegion(0);
    assert.equal(s.allRegions,false);assert.equal(s.precise,false);
    s.exact(1,0,40);assert.equal(s.rect(1).left,50);
    s.removeRegion();assert.equal(s.selected,0);
    assert.equal(s.rect(0).right,200);
    s.removeRegion();assert.equal(s.selected,-1);assert.equal(s.store.selectedRegion,-1);
    s.chooseMode('blur');s.add();assert.equal(s.currentShape(),'blur');
  });
  it('blocks writes while busy, rejects adding a 33rd region and tolerates undo of an addition',()=>{
    const {s,edits}=setup();
    s.store.busy=true;
    s.chooseMode('mosaic');s.changeColor('#111111');s.add();s.removeRegion();s.exact(0,2,10);
    assert.equal(edits.length,0);s.store.busy=false;
    for(let n=0;n<32;n++)s.add();
    assert.equal(s.store.plan.regions.length,32);
    s.store.plan=edits[29];
    assert.equal(s.hasRegion(),false);
    s.removeRegion();s.exact(31,2,1);assert.equal(edits.length,31);
  });
  it('checks watermark dates, preserves quality and resize constraints across plan edits',async()=>{
    const source=editor.slice(editor.indexOf('export struct PlanPanel'),editor.indexOf('  @Builder formats()'));
    const {PlanPanel}=await import(asData(
      'import { Size, Tool, Plan, Encoding, Mark, Target } from '+JSON.stringify(domain)+';\n'+
      'import { Palette } from '+JSON.stringify(asData(await read('Design')))+';\n'+
      source.replace('struct PlanPanel','class PlanPanel').replace(/@(?:Prop|State) /g,'')+'}'));
    const panel=new PlanPanel();panel.commit=p=>{panel.plan=p;};
    assert.equal(panel.validDate('2024-02-29'),true);
    for(const v of ['2026-02-29','2026-13-01','2026-01',''])assert.equal(panel.validDate(v),false);
    panel.targetValue(500);panel.plan.target.allow_resize=true;panel.targetValue(1000);
    assert.ok(panel.plan.target.allow_resize);
    panel.resizeChoice(1);assert.equal(panel.plan.target.allow_resize,false);
    panel.geometry(600,true);assert.equal(panel.plan.output_size.height,450);
    panel.plan.encoding.quality=77;panel.format('jpeg');assert.equal(panel.plan.encoding.quality,77);
    panel.format('webp');assert.equal(panel.plan.encoding.quality,undefined);
  });
});
