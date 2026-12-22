---
name: godot-papercraft-comfyui
description: 專為 RTX 4070 (8GB VRAM) 設計的 Godot 4 + ComfyUI 2D 紙片風（Papercraft / Cutout）角色、場景物件與 UI 圖示生成與匯入規範。
---

# Godot 4 + ComfyUI (8GB VRAM) 2D 紙片風素材生產規範

## 1. 8GB VRAM 顯存安全規則
- 每次 API 請求的 `batch_size` 嚴格鎖定為 `1`。
- 單張生圖潛空間解析度上限為 `1024x1024`（或等效面積），生成完畢後腳本會自動呼叫 `/free` 釋放顯存。
- 工作流使用本機已安裝的 `RMBG` 節點（`model: INSPYRENET`、`process_res: 1024`、`unload_model: true`）去背；本機無加速／紙片風 LoRA，故不接 LoRA 節點，亦禁止加入重型放大模型。

## 2. 紙片風美術與執行指令
- **呼叫內建腳本**：生成角色立繪、可互動場景物件或圖示時，保留手工剪紙白邊（預設開啟）：
  ```bash
  python ~/.qoder/skills/godot-papercraft-comfyui/scripts/generate_paper.py --prompt "<英文描述>" --output "<專案路徑.png>" --size "<寬x高，建議 256x256 或 512x512>"
  ```
- **後處理流程**：沿用 RMBG 的 Alpha + 綠幕色相容差去背（含封閉區域）與去綠溢色 → 先裁四邊 5px → 加上暖紙白剪紙邊 → `getbbox()` 自動裁切多餘透明邊界 → LANCZOS 等比縮放 → 水平置中貼齊目標畫布最下緣（角色腳底緊貼圖片底部）。
