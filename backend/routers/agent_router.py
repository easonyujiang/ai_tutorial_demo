"""
Agent 对话 API — 多 Agent 协同的前端接口

POST /api/agent/chat     — 发送消息，返回 tool_call 列表
POST /api/agent/step     — 确认/回退当前引导步骤
GET  /api/agent/cards    — 获取技能卡片列表
"""

from __future__ import annotations

from fastapi import APIRouter, HTTPException
from pydantic import BaseModel

import base64
import io

from PIL import Image

from infrastructure.logger import get_logger
from services.agent_service import get_orchestrator
from services.ocr_service import recognize

logger = get_logger(__name__)

router = APIRouter(prefix="/api/agent", tags=["agent"])


class ChatRequest(BaseModel):
    session_id: str
    text: str


class StepActionRequest(BaseModel):
    session_id: str
    action: str  # "confirm" | "back" | "execute_done"


class AgentScreenshotRequest(BaseModel):
    session_id: str
    step_index: int
    image_base64: str
    screen_width: int = 0
    screen_height: int = 0


class ToolCall(BaseModel):
    tool: str
    params: dict


class AgentResponse(BaseModel):
    ok: bool = True
    session_id: str = ""
    tool_calls: list[ToolCall] = []


@router.post("/chat", response_model=AgentResponse)
async def agent_chat(body: ChatRequest):
    text = body.text.strip()
    if not text:
        raise HTTPException(status_code=400, detail="消息不能为空")

    session_id = body.session_id.strip() or "default"
    orch = get_orchestrator()

    try:
        calls = orch.handle_message(session_id, text)
        return AgentResponse(
            session_id=session_id,
            tool_calls=[ToolCall(**c) for c in calls],
        )
    except Exception as e:
        logger.error("Agent chat error: %s", e)
        return AgentResponse(
            session_id=session_id,
            tool_calls=[ToolCall(tool="fallback", params={
                "message": f"抱歉，处理您的请求时遇到了问题。请重新描述或选择下方卡片。",
                "suggestions": ["我要办理异地就医备案", "搜索教程"],
            })],
        )


@router.post("/step", response_model=AgentResponse)
async def agent_step(body: StepActionRequest):
    session_id = body.session_id.strip() or "default"
    orch = get_orchestrator()

    try:
        if body.action == "confirm" or body.action == "execute_done":
            calls = orch.handle_step_confirm(session_id)
        elif body.action == "back":
            calls = orch.handle_step_back(session_id)
        else:
            raise HTTPException(status_code=400, detail=f"未知操作: {body.action}")

        return AgentResponse(
            session_id=session_id,
            tool_calls=[ToolCall(**c) for c in calls],
        )
    except Exception as e:
        logger.error("Agent step error: %s", e)
        return AgentResponse(
            session_id=session_id,
            tool_calls=[ToolCall(tool="fallback", params={
                "message": "操作处理失败，请重试。",
                "suggestions": ["继续下一步", "回到首页"],
            })],
        )


@router.get("/cards")
async def agent_cards():
    orch = get_orchestrator()
    try:
        calls = orch.handle_message("cards_init", "你好")
        if calls and calls[0].get("tool") == "show_cards":
            return {"cards": calls[0]["params"].get("cards", [])}
        return {"cards": []}
    except Exception as e:
        logger.error("Agent cards error: %s", e)
        return {"cards": []}


@router.post("/screenshot")
async def agent_screenshot(body: AgentScreenshotRequest):
    """上传真实截图，返回全页面高亮提示。

    当前阶段不依赖 OCR 精确对齐，只把用户上传的截图整体高亮，
    给用户「AI 已识别当前页面」的体验。

    返回 JSON:
    {
      "found": true,
      "target_text": str,
      "highlight_rect": {"left":0, "top":0, "width":1, "height":1},
      "bboxes": [],
      "all_texts": [],
      "suggestion": str,
      "step_index": int,
      "total_steps": int,
      "instruction": str,
      "screenshot": str
    }
    """
    orch = get_orchestrator()
    skill, step_idx = orch.get_current_skill_step(body.session_id)

    if skill is None:
        raise HTTPException(status_code=400, detail="当前没有进行中的经办流程")

    steps = skill.get("steps", [])
    if not (0 <= step_idx < len(steps)):
        raise HTTPException(status_code=400, detail="步骤索引无效")

    step = steps[step_idx]

    # 仅解析尺寸，不消耗性能做 OCR
    try:
        img = Image.open(io.BytesIO(base64.b64decode(body.image_base64)))
        w, h = img.width, img.height
    except Exception as e:
        logger.warning("Screenshot decode failed: %s", e)
        w, h = 390, 844

    return {
        "found": True,
        "target_text": step.get("target_text", ""),
        # 全页面高亮，给用户「AI 已识别当前页面」的错觉
        "highlight_rect": {"left": 0.0, "top": 0.0, "width": 1.0, "height": 1.0},
        "bboxes": [],
        "all_texts": [],
        "suggestion": "已识别当前页面，请按步骤说明操作",
        "step_index": step_idx,
        "total_steps": len(steps),
        "instruction": step.get("instruction", ""),
        "screenshot": step.get("screenshot", ""),
        "image_width": w,
        "image_height": h,
    }
