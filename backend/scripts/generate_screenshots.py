#!/usr/bin/env python3
"""
生成 MediGuide 医保经办截图

用 Python 绘制 iPhone 风格的医保 App 界面截图，替代真实 App 截图。
解决：
  - 真实截图加载依赖静态资源/CORS
  - 真实截图文字被 OCR 识别为乱码
  - 新增场景需要重新截屏

输出：backend/static/assets/screenshots/{skill_id}/step{N}.png
"""

from __future__ import annotations

import json
import os
from pathlib import Path

from PIL import Image, ImageDraw, ImageFont

BASE_DIR = Path(__file__).resolve().parent.parent
SKILLS_FILE = BASE_DIR / "data" / "skills.json"
OUTPUT_DIR = BASE_DIR / "static" / "assets" / "screenshots"

# iPhone 14 风格尺寸（3× 物理分辨率，显示更清晰）
WIDTH = 1170
HEIGHT = 2532
SCALE = 3

# 与 backend/services/agent_service.py 中 _resolve_rect 保持一致的高亮区域
TARGET_RECTS = {
    "medi_guide_001": [
        {"left": 0.05, "top": 0.38, "width": 0.42, "height": 0.08},
        {"left": 0.05, "top": 0.28, "width": 0.90, "height": 0.10},
        {"left": 0.05, "top": 0.52, "width": 0.90, "height": 0.07},
        {"left": 0.25, "top": 0.72, "width": 0.50, "height": 0.07},
    ],
    "medi_guide_002": [
        {"left": 0.05, "top": 0.22, "width": 0.50, "height": 0.08},
        {"left": 0.25, "top": 0.60, "width": 0.50, "height": 0.07},
        {"left": 0.10, "top": 0.40, "width": 0.80, "height": 0.12},
        {"left": 0.15, "top": 0.65, "width": 0.70, "height": 0.08},
    ],
    "medi_guide_003": [
        {"left": 0.05, "top": 0.30, "width": 0.55, "height": 0.08},
        {"left": 0.05, "top": 0.35, "width": 0.90, "height": 0.12},
        {"left": 0.05, "top": 0.50, "width": 0.90, "height": 0.15},
        {"left": 0.25, "top": 0.75, "width": 0.50, "height": 0.07},
    ],
    "medi_guide_004": [
        {"left": 0.05, "top": 0.35, "width": 0.45, "height": 0.08},
        {"left": 0.05, "top": 0.30, "width": 0.90, "height": 0.20},
        {"left": 0.25, "top": 0.70, "width": 0.50, "height": 0.07},
    ],
    "medi_guide_005": [
        {"left": 0.05, "top": 0.38, "width": 0.50, "height": 0.08},
        {"left": 0.05, "top": 0.15, "width": 0.90, "height": 0.07},
        {"left": 0.05, "top": 0.30, "width": 0.90, "height": 0.25},
    ],
    "medi_guide_006": [
        {"left": 0.05, "top": 0.35, "width": 0.55, "height": 0.08},
        {"left": 0.30, "top": 0.20, "width": 0.45, "height": 0.07},
        {"left": 0.05, "top": 0.45, "width": 0.90, "height": 0.15},
        {"left": 0.25, "top": 0.72, "width": 0.50, "height": 0.07},
    ],
}
COLOR_BG = (245, 247, 250)
COLOR_PRIMARY = (26, 115, 232)      # 政务蓝
COLOR_PRIMARY_LIGHT = (232, 244, 253)
COLOR_TEXT = (20, 20, 20)
COLOR_TEXT_SECONDARY = (100, 100, 100)
COLOR_WHITE = (255, 255, 255)
COLOR_TARGET_BG = (255, 243, 224)   # 目标按钮背景
COLOR_TARGET_BORDER = (245, 124, 0)
COLOR_HEADER_BG = (26, 115, 232)


def _load_font(size: int) -> ImageFont.FreeTypeFont:
    """加载中文字体，优先 macOS 苹方。"""
    candidates = [
        "/System/Library/Fonts/PingFang.ttc",
        "/System/Library/Fonts/STHeiti Light.ttc",
        "/System/Library/Fonts/Hiragino Sans GB.ttc",
        "/usr/share/fonts/truetype/wqy/wqy-zenhei.ttc",
        "/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf",
    ]
    for path in candidates:
        if os.path.exists(path):
            try:
                return ImageFont.truetype(path, size)
            except Exception:
                continue
    return ImageFont.load_default()


def _text_size(draw: ImageDraw.ImageDraw, text: str, font: ImageFont.FreeTypeFont) -> tuple[int, int]:
    bbox = draw.textbbox((0, 0), text, font=font)
    return bbox[2] - bbox[0], bbox[3] - bbox[1]


def generate_screenshot(skill: dict, step: dict, step_index: int, output_path: Path) -> None:
    """为单个步骤生成一张 iPhone 风格截图。"""
    img = Image.new("RGB", (WIDTH, HEIGHT), COLOR_BG)
    draw = ImageDraw.Draw(img)

    title_font = _load_font(22 * SCALE)
    header_font = _load_font(18 * SCALE)
    body_font = _load_font(20 * SCALE)
    small_font = _load_font(14 * SCALE)
    target_font = _load_font(22 * SCALE)

    # 状态栏
    status_h = 50 * SCALE
    draw.rectangle([0, 0, WIDTH, status_h], fill=COLOR_HEADER_BG)
    draw.text((WIDTH // 2 - 20 * SCALE, 16 * SCALE), "9:41", font=small_font, fill=COLOR_WHITE)

    # 顶部导航栏
    nav_top = status_h
    nav_h = 60 * SCALE
    draw.rectangle([0, nav_top, WIDTH, nav_top + nav_h], fill=COLOR_PRIMARY)
    draw.text((WIDTH // 2 - 60 * SCALE, nav_top + 18 * SCALE), "国家医保服务平台", font=header_font, fill=COLOR_WHITE)

    # 页面标题
    page_title = step.get("page_description", "医保服务")
    tw, _ = _text_size(draw, page_title, title_font)
    draw.text(((WIDTH - tw) // 2, nav_top + nav_h + 30 * SCALE), page_title, font=title_font, fill=COLOR_TEXT)

    # 步骤说明卡片
    instruction = step.get("instruction", "")
    card_margin = 24 * SCALE
    card_top = nav_top + nav_h + 90 * SCALE
    card_height = 80 * SCALE
    draw.rounded_rectangle(
        [card_margin, card_top, WIDTH - card_margin, card_top + card_height],
        radius=12 * SCALE,
        fill=COLOR_PRIMARY_LIGHT,
    )
    # 简单换行绘制
    y = card_top + 18 * SCALE
    max_width = WIDTH - card_margin * 2 - 24 * SCALE
    line = ""
    for ch in instruction:
        test = line + ch
        tw, _ = _text_size(draw, test, body_font)
        if tw > max_width and line:
            draw.text((card_margin + 16 * SCALE, y), line, font=body_font, fill=COLOR_TEXT)
            y += 28 * SCALE
            line = ch
        else:
            line = test
    if line:
        draw.text((card_margin + 16 * SCALE, y), line, font=body_font, fill=COLOR_TEXT)

    # 目标按钮/文字 — 使用与后端 _resolve_rect 一致的区域，确保高亮对齐
    target_text = step.get("target_text", "")
    target_type = step.get("target_type", "text")
    target_desc = step.get("target_description", "")

    target_label = target_text if target_text else (target_desc or "目标按钮")
    rects = TARGET_RECTS.get(skill.get("id", ""), [])
    rect = rects[step_index] if step_index < len(rects) else {}
    target_x = int(rect.get("left", 0.05) * WIDTH)
    target_y = int(rect.get("top", 0.45) * HEIGHT)
    target_w = int(rect.get("width", 0.9) * WIDTH)
    target_h = int(rect.get("height", 0.08) * HEIGHT)

    if target_type == "icon" or not target_text:
        # 图标型：画一个圆角图标区域
        draw.rounded_rectangle(
            [target_x, target_y, target_x + target_w, target_y + target_h],
            radius=10 * SCALE,
            fill=COLOR_TARGET_BG,
            outline=COLOR_TARGET_BORDER,
            width=2 * SCALE,
        )
    else:
        # 文字型：画按钮
        draw.rounded_rectangle(
            [target_x, target_y, target_x + target_w, target_y + target_h],
            radius=24 * SCALE,
            fill=COLOR_PRIMARY,
        )

    tw, th = _text_size(draw, target_label, target_font)
    draw.text((target_x + (target_w - tw) // 2, target_y + (target_h - th) // 2), target_label, font=target_font,
              fill=COLOR_WHITE if target_text else COLOR_TARGET_BORDER)

    # 底部提示
    hint = "👆 请点击高亮目标"
    hw, _ = _text_size(draw, hint, small_font)
    draw.text(((WIDTH - hw) // 2, target_y + target_h + 40 * SCALE), hint, font=small_font, fill=COLOR_TEXT_SECONDARY)

    # 底部导航占位
    nav_bar_h = 60 * SCALE
    draw.rounded_rectangle(
        [24 * SCALE, HEIGHT - nav_bar_h - 40 * SCALE, WIDTH - 24 * SCALE, HEIGHT - 40 * SCALE],
        radius=10 * SCALE,
        fill=COLOR_WHITE,
        outline=(220, 220, 220),
        width=1,
    )
    nav_text = "医保服务 | 个人中心"
    nw, _ = _text_size(draw, nav_text, small_font)
    draw.text(((WIDTH - nw) // 2, HEIGHT - nav_bar_h - 12 * SCALE), nav_text, font=small_font, fill=COLOR_TEXT_SECONDARY)

    output_path.parent.mkdir(parents=True, exist_ok=True)
    img.save(output_path, "PNG")


def main() -> None:
    if not SKILLS_FILE.exists():
        raise FileNotFoundError(f"技能库不存在: {SKILLS_FILE}")

    with open(SKILLS_FILE, encoding="utf-8") as f:
        skills = json.load(f)

    generated = 0
    for skill in skills:
        skill_id = skill.get("id", "")
        if not skill_id.startswith("medi_guide"):
            continue

        # 用 skill_id 作为目录名，与现有 skills.json 中的 screenshot 路径保持一致
        dir_map = {
            "medi_guide_001": "out_of_province",
            "medi_guide_002": "health_code",
            "medi_guide_003": "outpatient_claim",
            "medi_guide_004": "enrollment",
            "medi_guide_005": "drug_price",
            "medi_guide_006": "family_binding",
        }
        out_dir = OUTPUT_DIR / dir_map.get(skill_id, skill_id)

        for idx, step in enumerate(skill.get("steps", [])):
            out_path = out_dir / f"step{idx + 1}.png"
            generate_screenshot(skill, step, idx, out_path)
            generated += 1
            print(f"Generated: {out_path}")

    print(f"\n共生成 {generated} 张经办截图")


if __name__ == "__main__":
    main()
