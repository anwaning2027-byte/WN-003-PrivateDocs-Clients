"""End-to-end UI-1 checks with an already installed browser and Playwright."""
from pathlib import Path
import os
import sys
from playwright.sync_api import sync_playwright, expect

ROOT = Path(__file__).resolve().parents[1]
EVIDENCE = ROOT / ".local" / "evidence"
EVIDENCE.mkdir(parents=True, exist_ok=True)
BASE = sys.argv[1] if len(sys.argv) > 1 else "http://127.0.0.1:4173/"
EDGE = "C:/Program Files (x86)/Microsoft/Edge/Application/msedge.exe"


def click(page, action, value=None):
    suffix = f'[data-value="{value}"]' if value is not None else ""
    page.locator(f'[data-action="{action}"]{suffix}').first.click()


def heading(page, title):
    expect(page.get_by_role("heading", name=title, exact=True)).to_be_visible()


def field(page, name, value):
    page.locator(f'[data-field="{name}"]').evaluate(
        "(node, value) => { node.value=value; node.dispatchEvent(new Event('change', {bubbles:true})); }", value
    )


def screenshot(page, name):
    page.screenshot(path=EVIDENCE / f"{name}.png", full_page=True, animations="disabled")


def verify_width(page):
    assert page.evaluate("document.documentElement.scrollWidth <= document.documentElement.clientWidth + 1")


def start(page):
    page.goto(BASE)
    heading(page, "隐私文档")
    verify_width(page)


def choose(page, *ids):
    for key in ids:
        click(page, "pick-file", key)


def make_context(browser, **options):
    defaults = {"viewport": {"width": 390, "height": 844}, "is_mobile": True, "device_scale_factor": 1, "has_touch": True}
    return browser.new_context(**(defaults | options))


def run(browser):
    context = make_context(browser)
    page = context.new_page()
    errors = []
    external = []
    page.on("pageerror", lambda error: errors.append(str(error)))
    page.on("request", lambda request: external.append(request.url) if not request.url.startswith(BASE) else None)
    page.on("response", lambda response: errors.append(str(response.status) + " " + response.url) if response.status >= 400 else None)
    start(page)
    screenshot(page, "home-light")
    click(page, "demo")
    expect(page.locator("#editor-canvas")).to_be_visible()
    page.wait_for_function("document.querySelector('#editor-canvas').width === 900")
    click(page, "add-mask")
    expect(page.locator(".region")).to_have_count(1)
    expect(page.locator(".handle")).to_have_count(8)
    box = page.locator(".region").bounding_box()
    x, y = box["x"] + box["width"] / 2, box["y"] + box["height"] / 2
    page.mouse.move(x, y)
    page.mouse.down()
    page.mouse.move(x + 24, y + 13, steps=5)
    page.mouse.up()
    assert page.locator(".region").bounding_box()["x"] > box["x"] + 15
    handle = page.locator(".handle.se").bounding_box()
    page.mouse.move(handle["x"]+15, handle["y"]+15)
    page.mouse.down()
    page.mouse.move(handle["x"]+27, handle["y"]+21, steps=5)
    page.mouse.up()
    assert page.locator(".region").bounding_box()["width"] > box["width"] + 8
    page.get_by_text("精确调整选区位置与尺寸").click()
    field(page, "rect-x", "310")
    expect(page.locator("#f-rect-x")).to_have_value("310")
    click(page, "effect", "blur")
    expect(page.get_by_text("马赛克和模糊仅能弱化视觉信息", exact=False)).to_be_visible()
    click(page, "undo")
    expect(page.get_by_text("马赛克和模糊仅能弱化视觉信息", exact=False)).to_have_count(0)
    click(page, "redo")
    expect(page.get_by_text("马赛克和模糊仅能弱化视觉信息", exact=False)).to_be_visible()
    click(page, "effect", "solid")
    point = page.locator("#editor-canvas").evaluate("""canvas => {
      const r=document.querySelector(".region"), p=r.parentElement.getBoundingClientRect(), b=r.getBoundingClientRect();
      return [Math.round((b.left+b.width/2-p.left)/p.width*canvas.width),
              Math.round((b.top+b.height/2-p.top)/p.height*canvas.height)];
    }""")
    def center_pixel():
        return page.locator("#editor-canvas").evaluate(
            "(canvas, point) => Array.from(canvas.getContext('2d').getImageData(point[0],point[1],1,1).data)", point)
    assert center_pixel() == [38,55,71,255]
    original = page.locator('[data-action="hold-original"]').bounding_box()
    page.mouse.move(original["x"]+15,original["y"]+20)
    page.mouse.down()
    expect(page.locator("#workshot")).to_have_class("workshot original")
    assert center_pixel() != [38,55,71,255]
    page.mouse.up()
    expect(page.locator("#workshot")).to_have_class("workshot")
    assert center_pixel() == [38,55,71,255]
    click(page, "toggle-original")
    expect(page.locator("#workshot")).to_have_class("workshot original")
    click(page, "tool", "watermark")
    expect(page.locator("#workshot")).to_have_class("workshot")
    page.locator("#f-wm-on").check()
    field(page, "wm-text", "仅限入职办理")
    click(page, "tool", "mask")
    expect(page.locator(".region")).to_have_count(1)
    verify_width(page)
    screenshot(page, "workbench")
    click(page, "tool", "compress")
    page.locator("#f-target-on").check()
    click(page, "target-preset", "100")
    click(page, "estimate")
    heading(page, "试算结果")
    expect(page.locator("dialog")).to_contain_text("模拟符合目标")
    click(page, "use-estimate")
    heading(page, "导出结果")
    expect(page.locator("main")).to_contain_text("≤ 100 KB · 模拟符合")
    page.wait_for_function("document.querySelector('#result-canvas').width > 300")
    assert page.locator("#result-canvas").evaluate("(c) => c.width/c.height") == 4/3
    click(page, "view-result")
    heading(page, "结果预览")
    expect(page.locator("dialog")).to_have_class("wide-dialog full-preview")
    click(page, "dismiss")
    page.get_by_text("模拟保存异常").click()
    click(page, "save-simulation", "permission")
    click(page, "save-result")
    heading(page, "保存权限不足")
    click(page, "dismiss")
    click(page, "save-simulation", "space")
    click(page, "save-result")
    heading(page, "储存空间不足")
    click(page, "dismiss")
    click(page, "save-simulation", "ok")
    click(page, "save-result")
    expect(page.locator('[data-action="save-result"]')).to_be_disabled()
    click(page, "share-result")
    click(page, "share-confirm")
    expect(page.get_by_text("已模拟调用系统分享", exact=False)).to_be_visible()
    screenshot(page, "result")
    click(page, "result-back")
    field(page, "target-kb", "1")
    click(page, "export")
    heading(page, "无法达到目标大小")
    click(page, "retry-resize")
    heading(page, "允许等比缩小后重试？")
    click(page, "do-retry-resize")
    heading(page, "无法达到目标大小")
    click(page, "retry-no-target")
    heading(page, "导出结果")
    print("PASS main workflow, drag handles, undo/redo, retained plan, target success/failure, saving and sharing")

    start(page)
    click(page, "preset", "shot")
    choose(page, "chat")
    click(page, "tool", "format")
    expect(page.locator("#f-jpg-quality")).to_have_count(0)
    click(page, "encoding", "webp")
    expect(page.get_by_text("此版本仅无损输出", exact=False)).to_be_visible()
    click(page, "encoding", "jpeg")
    expect(page.locator("#f-jpg-matte")).to_be_visible()
    click(page, "tool", "compress")
    expect(page.locator('[data-action="encoding"][data-value="jpeg"]')).to_have_attribute("aria-pressed","true")
    click(page, "size-mode", "custom")
    page.locator("#f-lock-ratio").uncheck()
    field(page,"out-width","700")
    click(page, "export")
    heading(page, "输出宽高会改变画面比例")
    click(page, "confirm-ratio", "export")
    heading(page, "导出结果")
    expect(page.locator("main")).to_contain_text("700 × 1200")
    print("PASS formats, JPEG matte, shared encoding, explicit aspect ratio approval")

    start(page)
    click(page,"pick-single")
    page.get_by_text("体验导入异常与超限图片").click()
    for key, title in [("unsupported","不支持这种图片格式"),("broken","图片无法读取"),("noHeic","无法解码 HEIC"),("color","不支持该色彩配置"),("resources","输入文件超过资源上限"),("cloud","暂时无法取得云端文件")]:
        choose(page,key)
        heading(page,title)
        click(page,"dismiss")
    choose(page,"large")
    heading(page,"图片超出导入尺寸")
    expect(page.locator("dialog")).to_contain_text("4000 × 3000")
    click(page,"import-resize")
    expect(page.locator("main")).to_contain_text("来源 4000 × 3000 · 处理 2360 × 1770")
    click(page,"export")
    heading(page,"导出结果")
    expect(page.locator("main")).to_contain_text("4000 × 3000 → 2360 × 1770")
    start(page)
    click(page,"open-batch")
    page.get_by_text("体验导入异常与超限图片").click()
    choose(page,"large","huge")
    click(page,"pick-commit")
    heading(page,"部分图片超出导入尺寸")
    expect(page.locator("dialog")).to_contain_text("8000 × 6000")
    page.locator('input[name="import-size"][value="small"]').check()
    click(page,"import-resize")
    expect(page.get_by_text("已选 2 张",exact=True)).to_be_visible()
    start(page)
    click(page,"pick-single")
    page.get_by_text("体验导入异常与超限图片").click()
    choose(page,"heic")
    expect(page.locator("main")).to_contain_text("平台解码模拟")
    print("PASS recoverable import errors, grouped oversized import and simulated HEIC")

    start(page)
    click(page,"open-pdf")
    click(page,"pdf-add")
    choose(page,"document","employment","rental")
    click(page,"pick-commit")
    expect(page.locator(".paper-card")).to_have_count(3)
    cards = page.locator(".paper-card")
    assert "虚构资料卡" in cards.nth(0).inner_text()
    click(page,"pdf-down",cards.nth(0).get_attribute("data-page"))
    assert "虚构入职材料" in cards.nth(0).inner_text()
    first, second = cards.nth(0).bounding_box(), cards.nth(1).bounding_box()
    source = cards.nth(0).locator('[data-action="pdf-grip"]').bounding_box()
    page.mouse.move(source["x"]+22,source["y"]+22)
    page.mouse.down()
    page.mouse.move(second["x"]+40,second["y"]+50,steps=12)
    page.mouse.up()
    assert "虚构资料卡" in cards.nth(0).inner_text()
    click(page,"pdf-delete",cards.nth(2).get_attribute("data-page"))
    expect(cards).to_have_count(2)
    click(page,"pdf-undo")
    click(page,"pdf-paper","Letter")
    click(page,"pdf-direction","landscape")
    click(page,"pdf-margin","0")
    ratio=cards.nth(0).locator(".paper-mock").evaluate("(el)=>el.clientWidth/el.clientHeight")
    assert abs(ratio-792/612)<.035, ratio
    click(page,"pdf-edit",cards.nth(0).get_attribute("data-page"))
    expect(page.locator('[data-action="tool"][data-value="format"]')).to_have_count(0)
    click(page,"add-mask")
    click(page,"done-page")
    page.get_by_text("模拟生成故障").click()
    page.locator("#f-pdf-fail").check()
    click(page,"pdf-generate")
    expect(page.get_by_text("整份文件未交付。可修改",exact=False)).to_be_visible()
    page.locator("#f-pdf-fail").uncheck()
    click(page,"pdf-generate")
    click(page,"pdf-cancel")
    expect(page.get_by_text("已取消 PDF 生成",exact=False)).to_be_visible()
    click(page,"pdf-generate")
    heading(page,"导出结果")
    expect(page.locator("main")).to_contain_text("3 页 · Letter 横向")
    click(page,"view-result")
    expect(page.locator("dialog .paper-mock")).to_have_count(3)
    assert page.locator("dialog [data-paper]").evaluate_all("""nodes => nodes.every(c => {
        const page=c.closest(".paper-mock").getBoundingClientRect(), r=c.getBoundingClientRect();
        return r.width<=page.width && r.height<=page.height && getComputedStyle(c).objectFit==="contain";
    })""")
    screenshot(page,"pdf")
    print("PASS PDF drag and alternate sorting, undo removal, per-page edits, layout, cancellation and failure")

    start(page)
    click(page,"open-batch")
    choose(page,"document","employment","rental")
    click(page,"pick-commit")
    page.get_by_text("模拟任务异常").click()
    page.locator("#f-batch-fail").check()
    click(page,"folder")
    click(page,"batch-start")
    heading(page,"批量处理结果")
    expect(page.locator(".queue-state.saved")).to_have_count(2)
    expect(page.locator(".queue-state.failed")).to_have_count(1)
    screenshot(page,"batch-partial")
    click(page,"retry-failed")
    heading(page,"批量处理结果")
    expect(page.locator(".queue-state.saved")).to_have_count(3)
    start(page)
    click(page,"open-batch")
    choose(page,"document","employment","rental","chat")
    click(page,"pick-commit")
    click(page,"folder")
    click(page,"batch-start")
    expect(page.locator(".queue-state.saved")).to_have_count(1)
    click(page,"queue-cancel")
    heading(page,"取消批量任务？")
    click(page,"confirm-queue-cancel","false")
    heading(page,"批量处理结果")
    expect(page.locator(".queue-state.saved")).to_have_count(1)
    expect(page.get_by_text("已取消，已保存项保留",exact=False)).to_be_visible()
    print("PASS batch partial success, retry only failed, confirmed cancellation preserves committed result")

    start(page)
    click(page,"privacy")
    heading(page,"隐私承诺")
    click(page,"about")
    heading(page,"关于隐私文档")
    click(page,"licenses")
    expect(page.get_by_role("link",name="第一方内核与 C ABI · MIT")).to_be_visible()
    click(page,"dismiss")
    click(page,"theme")
    click(page,"set-theme","dark")
    expect(page.locator("html")).to_have_attribute("data-theme","dark")
    click(page,"back")
    screenshot(page,"home-dark")
    assert not errors, errors
    assert not external, external
    context.close()

    small=make_context(browser,viewport={"width":320,"height":710},color_scheme="dark")
    page=small.new_page()
    start(page)
    assert page.locator("body").evaluate("(el)=>getComputedStyle(el).color")=="rgb(239, 243, 247)"
    page.add_style_tag(content=":root { font-size: 137.5% }")
    assert page.locator("html").evaluate("(el)=>getComputedStyle(el).fontSize") == "22px"
    verify_width(page)
    screenshot(page,"small-large-type")
    click(page,"demo")
    viewport=page.locator("#workshot").bounding_box()
    center_x=round(viewport["x"]+viewport["width"]/2)
    center_y=round(viewport["y"]+viewport["height"]/2)
    devtools=small.new_cdp_session(page)
    def pair(gap):
        return [{"x":center_x-gap,"y":center_y,"id":1},{"x":center_x+gap,"y":center_y,"id":2}]
    devtools.send("Input.dispatchTouchEvent",{"type":"touchStart","touchPoints":pair(22)})
    devtools.send("Input.dispatchTouchEvent",{"type":"touchMove","touchPoints":pair(60)})
    devtools.send("Input.dispatchTouchEvent",{"type":"touchEnd","touchPoints":[]})
    zoom=page.locator("#picture-layer").evaluate("(el)=>Number(el.style.getPropertyValue('--zoom'))")
    assert zoom > 2, zoom
    click(page,"reset-view")
    click(page,"tool","compress")
    verify_width(page)
    small.close()
    print("PASS privacy, about, local licenses, system and manual themes, 320px with enlarged type, zero off-origin requests")


with sync_playwright() as session:
    browser=session.chromium.launch(executable_path=os.environ.get("UI1_EDGE", EDGE),headless=True,
                                   args=["--disable-background-networking","--no-first-run"])
    try:
        run(browser)
    finally:
        browser.close()

