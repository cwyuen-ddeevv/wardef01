import argparse
import colorsys
import io
import json
import os
import random
import time
import urllib.error
import urllib.parse
import urllib.request
from PIL import Image, ImageChops, ImageFilter

COMFY_URL = "http://127.0.0.1:8188"

# 必須與 templates/paper_api.json 的節點 ID 完全一致
CKPT_NODE_ID = "4"
KSAMPLER_NODE_ID = "3"
LATENT_NODE_ID = "5"
POS_NODE_ID = "6"
VAEDECODE_NODE_ID = "8"
SAVE_NODE_ID = "9"
RMBG_NODE_ID = "10"

MAX_GEN_SIZE = 1024
MAX_BATCH_SIZE = 1
JOB_TIMEOUT_SEC = 900

_OPENER = urllib.request.build_opener(urllib.request.ProxyHandler({}))


def _http_json(url, payload=None, timeout=30):
    data = json.dumps(payload).encode("utf-8") if payload is not None else None
    headers = {"Content-Type": "application/json"} if data is not None else {}
    req = urllib.request.Request(url, data=data, headers=headers)
    with _OPENER.open(req, timeout=timeout) as resp:
        body = resp.read()
    return json.loads(body) if body else {}


def queue_prompt(prompt_workflow):
    try:
        return _http_json(f"{COMFY_URL}/prompt", {"prompt": prompt_workflow})["prompt_id"]
    except urllib.error.HTTPError as e:
        raise RuntimeError(f"ComfyUI 拒絕工作流: {e.read().decode('utf-8', 'replace')}") from e


def free_vram():
    try:
        _http_json(f"{COMFY_URL}/free", {"unload_models": True, "free_memory": True})
    except Exception as e:
        print(f"WARNING: 釋放 VRAM 失敗: {e}")


def wait_for_image(prompt_id):
    deadline = time.time() + JOB_TIMEOUT_SEC
    while time.time() < deadline:
        history = _http_json(f"{COMFY_URL}/history/{prompt_id}")
        entry = history.get(prompt_id)
        if entry:
            status = entry.get("status", {})
            if status.get("status_str") == "error":
                detail = status.get("messages", [])
                raise RuntimeError(f"ComfyUI 執行失敗: {detail}")
            for node_output in entry.get("outputs", {}).values():
                images = node_output.get("images")
                if images:
                    return images[0]
            if status.get("completed"):
                raise RuntimeError("ComfyUI 工作流完成但沒有輸出圖片")
        time.sleep(1)
    raise TimeoutError(f"等待 ComfyUI 生圖逾時 ({JOB_TIMEOUT_SEC}s)")


def fetch_image(image_info):
    query = urllib.parse.urlencode({
        "filename": image_info["filename"],
        "subfolder": image_info.get("subfolder", ""),
        "type": image_info.get("type", "output"),
    })
    with _OPENER.open(f"{COMFY_URL}/view?{query}", timeout=60) as resp:
        return Image.open(io.BytesIO(resp.read()))


def _key_green_screen(img):
    """以色相 + 綠色優勢全域去除 #00FF00 綠幕（含封閉區域），並對邊緣去綠色溢色"""
    w, h = img.size
    px = img.load()

    def is_key_green(r, g, b):
        if g < 90 or g - max(r, b) < 40:
            return False
        hh, ss, _ = colorsys.rgb_to_hsv(r / 255.0, g / 255.0, b / 255.0)
        return 80.0 <= hh * 360.0 <= 170.0 and ss >= 0.35

    keyed = Image.new("L", (w, h), 0)
    kpx = keyed.load()
    for y in range(h):
        for x in range(w):
            r, g, b, a = px[x, y]
            if a > 0 and is_key_green(r, g, b):
                px[x, y] = (255, 255, 255, 0)
                kpx[x, y] = 255

    alpha = img.getchannel("A")
    transparent = alpha.point(lambda v: 255 if v < 250 else 0)
    edge_band = ImageChops.lighter(keyed, transparent).filter(ImageFilter.MaxFilter(7))
    eb = edge_band.load()
    for y in range(h):
        for x in range(w):
            r, g, b, a = px[x, y]
            if a > 0 and eb[x, y] > 0:
                limit = max(r, b) + 2
                if g > limit:
                    px[x, y] = (r, limit, b, a)
    return img


def process_papercraft(img, target_size, add_white_border=True):
    """綠幕去背 + 剪紙白邊 + Alpha 邊界裁切 + 等比縮放至畫布底部中央（腳底貼齊下緣）"""
    img = img.convert("RGBA")

    # 1. 以色相容差全域透明化綠幕殘留（含手臂與盾牌之間的封閉小區域）並消除綠色溢色
    img = _key_green_screen(img)

    # 2. 若工作流未產生透明像素（無 RMBG 且非綠幕），fallback 做純白去背
    alpha = img.getchannel("A")
    if alpha.getextrema()[0] > 250:
        datas = img.getdata()
        img.putdata([
            (255, 255, 255, 0)
            if (item[0] > 245 and item[1] > 245 and item[2] > 245)
            else item
            for item in datas
        ])

    # 3. 先裁掉原圖四周 5px，避免邊緣殘留細灰線被 getbbox() 納入
    edge = 5
    if img.width > edge * 2 and img.height > edge * 2:
        img = img.crop((edge, edge, img.width - edge, img.height - edge))
        alpha = img.getchannel("A")

    # 4. 自動加 4px 剪紙手工白邊（暖紙白）
    if add_white_border:
        border_mask = alpha.filter(ImageFilter.MaxFilter(9))
        white_bg = Image.new("RGBA", img.size, (250, 248, 242, 255))
        white_cutout = Image.composite(white_bg, Image.new("RGBA", img.size, (0, 0, 0, 0)), border_mask)
        img = Image.alpha_composite(white_cutout, img)

    # 5. 先裁切四周 5px 後，再依 Alpha 邊界自動裁切多餘透明留白
    bbox = img.getchannel("A").getbbox()
    if bbox:
        img = img.crop(bbox)

    # 6. 等比例縮放進目標畫布，再將底部對齊畫布最下緣、水平置中
    w, h = map(int, target_size.lower().split("x"))
    scale = min(w / img.width, h / img.height)
    new_w = max(1, round(img.width * scale))
    new_h = max(1, round(img.height * scale))
    img_resized = img.resize((new_w, new_h), resample=Image.Resampling.LANCZOS)

    canvas = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    canvas.alpha_composite(img_resized, ((w - new_w) // 2, h - new_h))
    return canvas


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--prompt", required=True)
    parser.add_argument("--output", required=True)
    parser.add_argument("--size", default="512x512", help="紙片風建議 256x256 或 512x512")
    parser.add_argument("--no-border", action="store_true", help="場景背景或地面可關閉白邊")
    parser.add_argument("--seed", type=int, default=-1)
    args = parser.parse_args()

    template_path = os.path.join(os.path.dirname(__file__), "../templates/paper_api.json")
    with open(template_path, "r", encoding="utf-8") as f:
        workflow = json.load(f)

    for node_id in (KSAMPLER_NODE_ID, LATENT_NODE_ID, POS_NODE_ID, VAEDECODE_NODE_ID, SAVE_NODE_ID):
        if node_id not in workflow:
            raise RuntimeError(f"工作流缺少必要節點 ID: {node_id}")

    # 自動注入紙片工藝提示詞
    paper_style_prefix = (
        "standing straight, compact silhouette, solo, single character, centered full body, "
        "super deformed, 2-head-tall chibi, big head, "
        "stubby limbs, cute round eyes, thick dark brown outline, bold cartoon lineart, vibrant colorful "
        "cel shading, paper cutout sticker art, textured cardstock paper, flat 2D game asset, "
        "isolated on solid bright green background (#00FF00)"
    )
    workflow[POS_NODE_ID]["inputs"]["text"] = f"{paper_style_prefix}, {args.prompt}"
    workflow[KSAMPLER_NODE_ID]["inputs"]["seed"] = args.seed if args.seed != -1 else random.randint(1, 999999999)

    # 8GB VRAM 安全鎖：batch_size = 1、解析度上限 1024x1024
    latent_inputs = workflow[LATENT_NODE_ID]["inputs"]
    latent_inputs["batch_size"] = MAX_BATCH_SIZE
    latent_inputs["width"] = min(int(latent_inputs.get("width", MAX_GEN_SIZE)), MAX_GEN_SIZE)
    latent_inputs["height"] = min(int(latent_inputs.get("height", MAX_GEN_SIZE)), MAX_GEN_SIZE)

    prompt_id = queue_prompt(workflow)
    try:
        image_info = wait_for_image(prompt_id)
        img = fetch_image(image_info)
        canvas = process_papercraft(img, args.size, add_white_border=not args.no_border)

        out_dir = os.path.dirname(os.path.abspath(args.output))
        os.makedirs(out_dir, exist_ok=True)
        canvas.save(args.output, "PNG")
        print(f"SUCCESS: 已生成 2D 紙片風素材 -> {args.output}")
    finally:
        free_vram()


if __name__ == "__main__":
    main()
