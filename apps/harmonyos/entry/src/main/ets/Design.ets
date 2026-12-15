export class Palette {
  background: string = "#F4F6F8";
  surface: string = "#FFFFFF";
  accent: string = "#385670";
  text: string = "#263747";
  muted: string = "#536678";
  warm: string = "#94612E";
  selected: string = "#DDE7EF";
  border: string = "#E1E7ED";
  positive: string = "#3E7954";
  negative: string = "#AC4747";
}
export const light: Palette = new Palette();
export function darkPalette(): Palette {
  const p: Palette = new Palette();
  p.background = "#151C24";
  p.surface = "#222D38";
  p.accent = "#416481";
  p.text = "#EFF3F7";
  p.muted = "#B8C6D3";
  p.warm = "#E4BE89";
  p.selected = "#35434F";
  p.border = "#35434F";
  p.positive = "#8DC6A3";
  p.negative = "#F2ABAB";
  return p;
}
export const canvasColor: string = "#30353C";
export class Scenario {
  id: string;
  name: string;
  description: string;
  format: string;
  tool: string;
  text: string;

  constructor(id: string, name: string, description: string, format: string, tool: string, text: string) {
    this.id = id;
    this.name = name;
    this.description = description;
    this.format = format;
    this.tool = tool;
    this.text = text;
  }
}
export const scenarios: Scenario[] = [
  new Scenario("id", "证件提交", "用途水印 · JPG", "jpeg", "watermark", "仅限证件提交"),
  new Scenario("job", "求职入职", "用途水印 · 体积选项", "jpeg", "watermark", "仅限入职办理"),
  new Scenario("rental", "租房材料", "租房水印 · JPG", "jpeg", "watermark", "仅限租房使用"),
  new Scenario("shot", "截图分享", "优先遮挡 · PNG", "png", "mask", ""),
];
