export const CAPS = Object.freeze({
  pixels: 4194304, edge: 4096, inputBytes: 16 * 1048576, rawBytes: 20 * 1048576,
  imageBytes: 24 * 1048576, pdfBytes: 32 * 1048576, pages: 64, regions: 32,
});

const asset = (name, file, w, h, format, bytes, extra = {}) =>
  Object.freeze({ name, url: "./assets/" + file + ".png", w, h, format, bytes, ...extra });

export const samples = Object.freeze({
  document: asset("虚构资料卡", "document", 1200, 900, "JPG", 151000),
  employment: asset("虚构入职材料", "employment", 900, 1200, "PNG", 166000),
  rental: asset("虚构租房材料", "rental", 900, 1200, "WebP", 121000),
  chat: asset("虚构聊天截图", "chat", 900, 1200, "PNG", 179000, { alpha: true }),
  large: asset("大尺寸资料照片", "document", 4000, 3000, "JPG", 4190000, { large: true }),
  huge: asset("高像素资料照片", "document", 8000, 6000, "JPG", 8700000, { large: true }),
  heic: asset("HEIC 示例", "employment", 900, 1200, "HEIC", 150000),
  noHeic: asset("无法解码的 HEIC", "employment", 900, 1200, "HEIC", 150000, { error: "heic" }),
  unsupported: asset("动态图片示例", "chat", 900, 1200, "GIF", 290000, { error: "unsupported" }),
  broken: asset("损坏图片示例", "rental", 900, 1200, "JPG", 900, { error: "broken" }),
  color: asset("未知色彩配置", "chat", 900, 1200, "PNG", 151000, { error: "color" }),
  cloud: asset("云端资料示例", "document", 1200, 900, "JPG", 170000, { error: "cloud" }),
  resources: asset("编码输入超限", "document", 1200, 900, "PNG", 17825792, { error: "resources" }),
  deferred: asset("读取后损坏的资料", "rental", 900, 1200, "JPG", 37000, { error: "deferred" }),
});
export const knownSamples = ["document", "employment", "rental", "chat"];
export const scenarioSamples = ["large", "huge", "heic", "noHeic", "unsupported", "broken", "color", "cloud", "resources", "deferred"];
export const scenarios = Object.freeze({
  id: { name: "证件提交", description: "用途水印 · JPG", icon: "pdf", text: "仅限证件提交" },
  job: { name: "求职入职", description: "用途水印 · 体积选项", icon: "person", text: "仅限入职办理" },
  rental: { name: "租房材料", description: "租房水印 · JPG", icon: "key", text: "仅限租房使用" },
  shot: { name: "截图分享", description: "优先遮挡 · PNG", icon: "mask" },
});
export const issues = Object.freeze({
  heic: ["无法解码 HEIC", "此设备的模拟解码器无法读取这张图片。当前未导入图片。", "重新选择静态 JPG、PNG 或 WebP。"],
  unsupported: ["不支持这种图片格式", "本原型演示 JPG、PNG、WebP 静态图片导入。当前未导入图片。", "选择支持的静态图片。"],
  broken: ["图片无法读取", "图片内容损坏，当前未导入图片。", "可选另一张图片或重新获取原文件。"],
  color: ["不支持该色彩配置", "此图片的颜色无法在当前契约下可靠转换。当前未导入图片。", "选择具有受支持色彩配置的图片。"],
  cloud: ["暂时无法取得云端文件", "该图片仍需由系统下载。当前未导入图片。", "可模拟系统下载后再导入，或返回重新选择。"],
  resources: ["输入文件超过资源上限", "该示例的编码输入超过 16 MiB，当前未导入。", "选择体积较小的原文件。"],
  font: ["水印文字无法渲染", "模拟字体检测到缺字，尚未生成文件。", "修改水印文字后重试。"],
  fit: ["画面容纳不下水印", "当前字号和文字长度无法在示例尺寸内完整显示，尚未生成文件。", "缩短文字或调小字号。"],
  invalidSize: ["请选择有效的输出尺寸", "当前尺寸超过候选内核的边长或像素限制，尚未生成文件。", "修改宽高或选择保持当前处理尺寸。"],
  permission: ["保存权限不足", "模拟写入未完成，结果仍在本次会话中。", "重新选择有权限的保存位置后重试。"],
  space: ["储存空间不足", "模拟写入未完成，结果仍在本次会话中。", "释放空间或另选保存位置后重试。"],
  interrupted: ["任务已中断", "本次活动任务已停止，未完成项没有交付。", "查看当前任务结果，必要时重新运行。"],
});

export const formatLabel = f => ({ jpeg: "JPG", png: "PNG", webp: "WebP", pdf: "PDF" }[f]);
export const themeLabel = { system: "跟随系统", light: "浅色", dark: "深色" };
export const effectLabel = { solid: "不透明色块", mosaic: "马赛克", blur: "模糊" };
export const sizeLabel = (w, h) => w + " × " + h;
export const byteLabel = n => {
  if (n >= 1000000) return (n / 1000000).toFixed(n % 1000000 ? 2 : 0) + " MB";
  return Number((n / 1000).toFixed(1)) + " KB";
};
export const clone = value => structuredClone(value);
export const clamp = (n, min, max) => Math.max(min, Math.min(max, n));
export const dateString = () => {
  const d = new Date();
  return [d.getFullYear(), d.getMonth() + 1, d.getDate()].map(n => String(n).padStart(2, "0")).join("-");
};
export const basicWatermark = (text = "仅限业务核验", date = null) => ({
  text, date, size_px: 30, color: [56,86,112], opacity: 102, placement: "tile",
  style: "regular", angle_degrees: -30, gap_px: 42,
});
export function encoding(format) {
  if (format === "jpeg") return { format, quality: 85, matte: [255,255,255] };
  return format === "png" ? { format, effort: "balanced" } : { format };
}
export function newPlan(scenario, source, pdf = false) {
  const preset = scenarios[scenario];
  const preferred = scenario === "shot" || source?.alpha ? "png" : "jpeg";
  return {
    version: 2, regions: [], watermark: preset?.text ? basicWatermark(preset.text, dateString()) : null,
    target: null, output_size: null, encoding: encoding(pdf ? "png" : preferred),
  };
}
export function newSource(key, sizeLevel = null) {
  const sample = samples[key];
  const w = sizeLevel ? (sizeLevel === "small" ? 2000 : 2360) : sample.w;
  const h = sizeLevel ? (sizeLevel === "small" ? 1500 : 1770) : sample.h;
  return { ...sample, w, h, key, originalW: sample.w, originalH: sample.h };
}
export function oversize(source) {
  return source.w * source.h > CAPS.pixels || Math.max(source.w, source.h) > CAPS.edge;
}
export function validSize(w, h) {
  return Number.isInteger(w) && Number.isInteger(h) && w >= 1 && h >= 1 &&
    Math.max(w,h) <= CAPS.edge && w*h <= CAPS.pixels;
}
export function defaultRegion(source, kind, color) {
  const l = Math.floor(source.w * .28), t = Math.floor(source.h * .43);
  return {
    rect: { left:l, top:t, right:Math.max(l + 1, Math.ceil(source.w * .62)), bottom:Math.max(t + 1, Math.ceil(source.h * .58)) },
    effect: makeEffect(kind,color),
  };
}
export function makeEffect(kind,color) {
  if (kind === "mosaic") return {kind,block_px:18};
  if (kind === "blur") return {kind,radius_px:18};
  return {kind:"solid",color};
}
export const hex = rgb => "#" + rgb.map(n => n.toString(16).padStart(2, "0")).join("");
export const rgb = text => [1,3,5].map(i => parseInt(text.slice(i,i+2),16));
export const ratioDiffers = (source, output) => output && Math.abs(output.width / output.height / (source.w / source.h) - 1) > .012;
export function outputGeometry(src, plan) {
  return plan.output_size || { width:src.w, height:src.h };
}
export function validatePlan(source, plan) {
  const {width, height} = outputGeometry(source,plan);
  if (!validSize(width,height)) return "invalidSize";
  const mark = plan.watermark;
  if (!mark) return null;
  const letters = Array.from([mark.text,mark.date].filter(Boolean).join(" "));
  if (!letters.length || letters.length > 48 || /[^\u0020-\u024f\u3000-\u30ff\u3400-\u9fff\uff00-\uffef]/u.test(letters.join(""))) return "font";
  if (letters.length * mark.size_px * .75 > width * 1.15 || mark.size_px * 1.7 > height) return "fit";
  return null;
}
export function simulate(source, plan) {
  const error = validatePlan(source,plan);
  if (error) return {error};
  const {width, height} = outputGeometry(source,plan);
  const {format,quality,effort} = plan.encoding;
  const target = plan.target?.max_kb ? plan.target.max_kb * 1000 : null;
  const density = source.key === "chat" ? .78 : 1;
  const edits = (plan.watermark ? 1.10 : 1) * (plan.regions.length ? .93 : 1) * density;
  const estimate = (w,h,q) => {
    const factor = format === "jpeg" ? .039 + q/100 * .104 :
      format === "png" ? ({fast:.33,balanced:.28,best:.24}[effort]) : .175;
    return Math.max(480,Math.round(821 + w*h*factor*edits));
  };
  const trialQualities = target && format === "jpeg" ? [quality,65,48,30,15,5,1].filter(q => q <= quality) : [quality ?? 100];
  const canResize = plan.target?.allow_resize && !plan.output_size;
  for (const scale of (canResize ? [1,.85,.70,.55,.40] : [1])) {
    const w=Math.max(1,Math.round(width*scale)), h=Math.max(1,Math.round(height*scale));
    for (const q of trialQualities) {
      const bytes=estimate(w,h,q);
      if (bytes <= CAPS.imageBytes && (!target || bytes <= target)) {
        return {format,width:w,height:h,bytes,target,q,plan:clone(plan),source};
      }
    }
  }
  return {error:"target"};
}
export const paper = (type,direction) => {
  const size = type === "A4" ? [595.28,841.89] : [612,792];
  return direction === "landscape" ? [size[1],size[0]] : size;
};
export function pdfSimulation(items) {
  for (const [index,item] of items.entries()) {
    const error = validatePlan(item.source,item.plan);
    if (item.source.error === "deferred" || error) return {error:error || "broken", index};
  }
  const bytes = 2400 + items.reduce((sum,{source,plan}) =>
    sum + Math.round(source.w * source.h * (plan.watermark ? .31 : .27)),0);
  return bytes > CAPS.pdfBytes ? {error:"pdfLimit"} : {format:"pdf", bytes, count:items.length};
}
