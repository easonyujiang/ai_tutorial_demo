"""
多 Agent 协同编排引擎 — 医路通 MediGuide

架构：
  Orchestrator (主协调器)
    ├── Router: 意图识别 → 分派给子 Agent
    ├── SearchAgent: 搜索视频/技术文档/教程步骤
    └── GuideAgent: 逐步引导用户完成经办操作

Tool Calling 协议：
  所有 Agent 通过 JSON tool_call 与前端交互。
  前端根据 tool_name 渲染对应的 UI 组件。
"""

from __future__ import annotations

import json
import logging
import re
from dataclasses import dataclass, field
from pathlib import Path
from typing import Any

from config import settings
from services.ai_service import classify_intent
from services.policy_service import get_policy_agent

logger = logging.getLogger(__name__)

SKILLS_PATH = Path(__file__).resolve().parent.parent / "data" / "skills.json"
PRE_ANALYZED_PATH = Path(__file__).resolve().parent.parent / "data" / "pre_analyzed_results.json"


# ── 工具定义（前端渲染协议） ──────────────────────────────────────────

TOOLS_MANIFEST = {
    "show_cards": {
        "description": "展示技能卡片列表，让用户选择要办理的医保经办事项或查看教程",
        "parameters": {
            "cards": "list[{id, title, description, steps_count, tags}] — 技能卡片列表",
            "message": "str — 对用户的提示语",
        },
    },
    "start_guide": {
        "description": "启动分步引导 — 选择一个技能后，前端跳转到全屏播放器或展示第一步",
        "parameters": {
            "skill_id": "str — 技能 ID",
            "title": "str — 技能标题",
            "total_steps": "int — 总步骤数",
            "current_step": "int — 当前步骤 (0-based)",
            "instruction": "str — 当前步骤的操作说明",
            "target_text": "str — 需要点击的目标文字",
            "page_description": "str — 所在页面描述",
            "screenshot": "str — 截图文件名 (从 /assets/screenshots/ 加载)",
            "policy_basis": "str|null — 政策依据条款",
        },
    },
    "search_result": {
        "description": "搜索视频/教程/文档的结果列表",
        "parameters": {
            "query": "str — 用户的搜索关键词",
            "items": "list[{title, description, skill_id, video_url, steps_count, tags}] — 匹配结果",
            "message": "str — 结果摘要",
        },
    },
    "show_step": {
        "description": "引导流程中的一个步骤 — 前端高亮截图特定区域",
        "parameters": {
            "step_index": "int — 步骤序号",
            "total_steps": "int",
            "instruction": "str",
            "target_text": "str",
            "page_description": "str",
            "screenshot": "str",
            "highlight_rect": "{left, top, width, height} — 比例坐标 0-1",
            "policy_basis": "str|null",
        },
    },
    "ask_user": {
        "description": "向用户询问信息（文本输入或选择）",
        "parameters": {
            "question": "str — 问题",
            "input_type": "str — 'text' | 'select'",
            "options": "list[str]|null — 选项列表（input_type=select 时必填）",
            "context": "str|null — 当前收集到的表单信息",
        },
    },
    "complete_task": {
        "description": "经办流程完成 — 展示结果摘要",
        "parameters": {
            "title": "str — 完成的经办事项",
            "summary": "list[{label, value}] — 结果摘要行",
            "policy_basis": "str|null",
            "next_steps": "str|null — 后续步骤提示",
        },
    },
    "execute_step": {
        "description": "自动执行当前步骤 — 打开目标 App 并点击指定元素（Android 端）",
        "parameters": {
            "skill_id": "str — 技能 ID",
            "step_index": "int — 当前步骤序号",
            "launch_package": "str — 目标 App 包名",
            "target_text": "str — 要点击的目标文字",
            "target_description": "str — 目标描述（图标/非文字按钮）",
            "instruction": "str — 当前步骤说明",
            "policy_basis": "str|null",
        },
    },
    "policy_answer": {
        "description": "回答医保政策咨询问题，展示政策依据和来源",
        "parameters": {
            "answer": "str — 自然语言回答",
            "sources": "list[{id, title, section, content, source_file}] — 引用的政策条款",
            "confidence": "float — 回答置信度 0-1",
        },
    },
    "fallback": {
        "description": "无法识别意图时的兜底回复",
        "parameters": {
            "message": "str — 提示用户重新描述或选择技能",
            "suggestions": "list[str]|null — 建议的问题",
        },
    },
}

# ── 意图识别 & 路由 ───────────────────────────────────────────────────

INTENT_PATTERNS = [
    # (pattern, intent, confidence)
    # 政策咨询类意图优先（问题通常包含具体疑问词）
    (r"报销比例|起付线|封顶线|支付比例|报销.*多少", "policy_question", 0.88),
    (r"需要.*材料|准备.*什么|要带.*什么|资料|证件", "policy_question", 0.85),
    (r"有效期|多久|多长时间|期限|几年|几个月", "policy_question", 0.85),
    (r"政策|规定|条款|办法|规程|依据", "policy_question", 0.82),
    (r"条件|要求|资格|符合|才能.*办理", "policy_question", 0.82),
    # 经办场景类意图
    (r"异地就医|备案|转诊|跨省|跨市|外地看病", "remote_medical", 0.90),
    (r"医保电子凭证|医保码|激活|电子医保", "activate_card", 0.90),
    (r"门诊.*报销|报销.*门诊|看病.*报销|门诊费", "outpatient_reimburse", 0.85),
    (r"参保.*登记|登记.*参保|首次.*参保|参保登记|开始.*参保", "enroll_insurance", 0.85),
    (r"药品.*价格|集采|药品.*查询|药价|查.*药", "drug_price", 0.85),
    (r"共济|家庭成员|绑定|亲情.*账户|家庭.*绑定", "family_binding", 0.85),
    (r"视频|教程|搜索|找.*教程|怎么.*操作|如何", "search", 0.80),
    (r"你好|帮助|hello|hi|嗨|功能|能.*什么|有什么", "greeting", 0.95),
]

SKILL_INTENT_MAP = {
    "remote_medical": "medi_guide_001",
    "activate_card": "medi_guide_002",
    "outpatient_reimburse": "medi_guide_003",
    "enroll_insurance": "medi_guide_004",
    "drug_price": "medi_guide_005",
    "family_binding": "medi_guide_006",
}


@dataclass
class Intent:
    name: str
    confidence: float
    skill_id: str | None = None
    entities: dict[str, str] = field(default_factory=dict)

    @property
    def is_medical(self) -> bool:
        return self.name in SKILL_INTENT_MAP

    @property
    def is_search(self) -> bool:
        return self.name == "search"

    @property
    def is_policy(self) -> bool:
        return self.name == "policy_question"


# ── 子 Agent ──────────────────────────────────────────────────────────

class SearchAgent:
    """搜索 Agent — 根据关键词匹配技能库中的技能"""

    def __init__(self) -> None:
        self._skills: list[dict] = []
        self._load()

    def _load(self) -> None:
        if SKILLS_PATH.exists():
            with open(SKILLS_PATH, encoding="utf-8") as f:
                self._skills = json.load(f)
        if PRE_ANALYZED_PATH.exists():
            with open(PRE_ANALYZED_PATH, encoding="utf-8") as f:
                samples = json.load(f)
                seen = {s["id"] for s in self._skills}
                for s in samples:
                    if s["id"] not in seen:
                        self._skills.append({
                            "id": s["id"],
                            "title": s.get("title", ""),
                            "description": "",
                            "steps": s.get("steps", []),
                            "video_url": s.get("video_url", ""),
                        })
        # 仅保留医保相关技能/样本
        self._skills = [
            s for s in self._skills
            if str(s.get("id", "")).startswith(("medi_guide", "medi_sample"))
            or "医保" in s.get("title", "")
        ]

    def search(self, query: str, top_k: int = 5) -> list[dict]:
        q = query.lower()
        scored: list[tuple[int, dict]] = []
        for s in self._skills:
            score = 0
            title = (s.get("title", "") or "").lower()
            desc = (s.get("description", "") or "").lower()
            pkg = (s.get("launch_package", "") or "").lower()
            if q in title:
                score += 10
            elif any(w in title for w in q.split()):
                score += 5
            if q in desc:
                score += 3
            if q in pkg:
                score += 2
            # 医保场景加权
            sid = s.get("id", "")
            if sid.startswith("medi_guide"):
                for kw in ["备案", "就医", "医保", "报销", "参保", "药品", "查询", "共济"]:
                    if kw in q:
                        score += 5
            if score > 0:
                scored.append((score, s))
        scored.sort(key=lambda x: x[0], reverse=True)
        return [s for _, s in scored[:top_k]]


class GuideAgent:
    """引导 Agent — 管理单个经办场景的分步引导流程"""

    def __init__(self, skills: list[dict] | None = None) -> None:
        self._skills = skills or []
        if not self._skills:
            self._load()

    def _load(self) -> None:
        if SKILLS_PATH.exists():
            with open(SKILLS_PATH, encoding="utf-8") as f:
                self._skills = json.load(f)

    def get_skill(self, skill_id: str) -> dict | None:
        for s in self._skills:
            if s.get("id") == skill_id:
                return s
        return None

    def build_step_tool_call(self, skill: dict, step_index: int) -> dict:
        steps = skill.get("steps", [])
        if step_index >= len(steps):
            return {"tool": "complete_task", "params": {
                "title": skill.get("title", ""),
                "summary": [
                    {"label": "完成步骤", "value": f"{len(steps)} 步"},
                    {"label": "审核周期", "value": "15 个工作日"},
                    {"label": "预计到账", "value": "审核通过后 3-5 个工作日"},
                ],
                "policy_basis": skill.get("policy_basis", ""),
                "next_steps": "审核通过后凭医保电子凭证在就医地直接结算",
            }}

        step = steps[step_index]
        return {"tool": "show_step", "params": {
            "step_index": step_index,
            "total_steps": len(steps),
            "instruction": step.get("instruction", ""),
            "target_text": step.get("target_text", ""),
            "page_description": step.get("page_description", ""),
            "screenshot": step.get("screenshot", ""),
            "highlight_rect": self._resolve_rect(skill.get("id"), step_index),
            "policy_basis": skill.get("policy_basis", ""),
        }}

    @staticmethod
    def _resolve_rect(skill_id: str, step_index: int) -> dict:
        # 精确高亮区域映射（来自 medi_guide scenes）
        exact = {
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
        steps = exact.get(skill_id, [])
        if 0 <= step_index < len(steps):
            return steps[step_index]
        return {"left": 0.10, "top": 0.45, "width": 0.55, "height": 0.07}


class LLMRouter:
    """LLM 意图路由 — 优先使用 GPT-4o，失败 fallback 到正则规则。"""

    # 明确执行请求的关键词，命中时优先进入 ExecutionAgent
    EXECUTE_KEYWORDS = re.compile(r"帮我操作|帮我点|自动执行|自动点击|你帮我|帮我办理")

    def classify(self, text: str) -> Intent:
        # 先检测是否是执行请求：如果用户明确说「帮我操作...」
        is_execute_request = self.EXECUTE_KEYWORDS.search(text) is not None

        if settings.enable_llm_intent:
            try:
                result = classify_intent(text)
                intent_name = result.get("intent", "unknown")
                confidence = result.get("confidence", 0.5)
                skill_id = result.get("skill_id") or SKILL_INTENT_MAP.get(intent_name)
                entities = result.get("entities") or {}

                # 如果用户明确要求自动执行，强制改为 execute 意图
                if is_execute_request:
                    intent_name = "execute"
                    # execute 意图不需要 SKILL_INTENT_MAP 中的映射，保留 LLM 返回的 skill_id
                    if not skill_id:
                        skill_id = entities.get("skill_id", "")

                # LLM 返回 execute 意图时，如果没有 skill_id，尝试从实体中恢复
                if intent_name == "execute" and not skill_id:
                    skill_id = entities.get("skill_id", "")

                # 置信度偏低但命中医保关键词时，提升置信度
                if confidence < 0.7 and skill_id and skill_id.startswith("medi_guide"):
                    confidence = 0.75

                return Intent(name=intent_name, confidence=confidence, skill_id=skill_id, entities=entities)
            except Exception as e:
                logger.warning("LLM 意图识别失败，fallback 到正则: %s", e)

        # Fallback: 正则匹配
        for pattern, intent_name, conf in INTENT_PATTERNS:
            if re.search(pattern, text):
                intent = Intent(name=intent_name, confidence=conf,
                               skill_id=SKILL_INTENT_MAP.get(intent_name))
                # 如果是执行请求且命中医保场景，改为 execute 意图但保留 skill_id
                if is_execute_request and intent.skill_id:
                    return Intent(name="execute", confidence=0.9, skill_id=intent.skill_id)
                return intent

        # 纯执行类关键词兜底
        if is_execute_request:
            return Intent(name="execute", confidence=0.85)

        return Intent(name="unknown", confidence=0.3)


class ExecutionAgent:
    """执行 Agent — 生成自动执行命令，供前端 Android 端调用无障碍服务完成点击。"""

    def __init__(self, guide_agent: GuideAgent) -> None:
        self._guide_agent = guide_agent

    def build_execute_tool_call(self, skill: dict, step_index: int) -> dict:
        steps = skill.get("steps", [])
        if step_index >= len(steps):
            return {"tool": "complete_task", "params": {
                "title": skill.get("title", ""),
                "summary": [
                    {"label": "完成步骤", "value": f"{len(steps)} 步"},
                    {"label": "审核周期", "value": "15 个工作日"},
                    {"label": "预计到账", "value": "审核通过后 3-5 个工作日"},
                ],
                "policy_basis": skill.get("policy_basis", ""),
                "next_steps": "审核通过后凭医保电子凭证在就医地直接结算",
            }}

        step = steps[step_index]
        return {"tool": "execute_step", "params": {
            "skill_id": skill.get("id", ""),
            "step_index": step_index,
            "total_steps": len(steps),
            "launch_package": skill.get("launch_package", ""),
            "target_text": step.get("target_text", ""),
            "target_description": step.get("target_description", ""),
            "instruction": step.get("instruction", ""),
            "page_description": step.get("page_description", ""),
            "screenshot": step.get("screenshot", ""),
            "highlight_rect": self._guide_agent._resolve_rect(step.get("target_text", "")),
            "policy_basis": skill.get("policy_basis", ""),
        }}


# ── 编排器 ────────────────────────────────────────────────────────────

class AgentOrchestrator:
    """主协调器 — 接收用户消息，路由到子 Agent，返回 tool_call 序列"""

    def __init__(self) -> None:
        self._search_agent = SearchAgent()
        self._guide_agent = GuideAgent()
        self._execution_agent = ExecutionAgent(self._guide_agent)
        self._policy_agent = get_policy_agent()
        self._router = LLMRouter()
        self._conversations: dict[str, dict] = {}

    # ── Public API ──

    def handle_message(self, session_id: str, text: str) -> list[dict]:
        """处理用户消息，返回 tool_call 列表"""
        state = self._get_or_init(session_id)
        intent = self._router.classify(text)

        # 如果意图是 execute 但没有当前技能，尝试从用户语句中解析 skill_id
        if intent.name == "execute" and not state.get("current_skill"):
            skill_id = intent.skill_id or intent.entities.get("skill_id", "")
            if skill_id:
                skill = self._guide_agent.get_skill(skill_id)
                if skill:
                    state["current_skill"] = skill
                    state["current_step"] = 0

        # 如果意图携带了 skill_id 且是医保场景，更新当前技能
        if intent.skill_id and intent.skill_id.startswith("medi_guide") and intent.name != "execute":
            skill = self._guide_agent.get_skill(intent.skill_id)
            if skill:
                state["current_skill"] = skill
                state["current_step"] = 0

        logger.info("[Agent] session=%s intent=%s(%.2f) skill_id=%s text=%s",
                    session_id, intent.name, intent.confidence, intent.skill_id, text[:60])

        if intent.name == "execute":
            return self._handle_execute(state, intent, text)
        if intent.is_medical:
            return self._handle_medical(state, intent, text)
        if intent.is_policy:
            return self._handle_policy(state, text)
        elif intent.is_search:
            return self._handle_search(state, text)
        elif intent.name == "greeting":
            return self._tool("show_cards", self._greeting_cards())
        else:
            return self._tool("fallback", {
                "message": "我理解您的问题是关于医保经办的。您可以：\n1. 直接说出办理事项（如「我要办理异地就医备案」）\n2. 咨询政策（如「异地就医备案需要哪些材料」）\n3. 搜索医保经办教程（如「搜索异地就医备案教程」）\n4. 点击下方卡片选择要办理的业务",
                "suggestions": ["我要办理异地就医备案", "异地就医备案需要哪些材料", "如何激活医保电子凭证", "搜索异地就医备案教程"],
            })

    def handle_step_confirm(self, session_id: str) -> list[dict]:
        """用户确认当前步骤 → 返回下一步"""
        state = self._get_or_init(session_id)
        skill = state.get("current_skill")
        step_idx = state.get("current_step", 0)

        if skill is None:
            return self._tool("fallback", {
                "message": "当前没有进行中的经办流程。请在下方选择要办理的事项。",
                "suggestions": ["我要办理异地就医备案", "搜索教程"],
            })

        next_idx = step_idx + 1
        state["current_step"] = next_idx
        result = self._guide_agent.build_step_tool_call(skill, next_idx)
        return [result]

    def handle_step_back(self, session_id: str) -> list[dict]:
        state = self._get_or_init(session_id)
        skill = state.get("current_skill")
        step_idx = max(0, state.get("current_step", 1) - 1)
        state["current_step"] = step_idx
        if skill:
            return [self._guide_agent.build_step_tool_call(skill, step_idx)]
        return self._tool("fallback", {"message": "当前没有进行中的流程。"})

    def handle_execute_confirm(self, session_id: str) -> list[dict]:
        """用户完成自动执行后，推进到下一步"""
        return self.handle_step_confirm(session_id)

    def get_current_skill_step(self, session_id: str) -> tuple[dict | None, int]:
        """获取当前会话的技能和步骤索引，供 OCR 截图定位使用。"""
        state = self._get_or_init(session_id)
        return state.get("current_skill"), state.get("current_step", 0)

    # ── Internal ──

    def _get_or_init(self, sid: str) -> dict:
        if sid not in self._conversations:
            self._conversations[sid] = {
                "current_skill": None,
                "current_step": 0,
                "history": [],
                "entities": {},
            }
        return self._conversations[sid]

    def _classify(self, text: str) -> Intent:
        """保留原正则分类方法，作为 LLMRouter 内部 fallback 的兼容入口。"""
        return self._router.classify(text)

    def _handle_medical(self, state: dict, intent: Intent, text: str) -> list[dict]:
        skill = self._guide_agent.get_skill(intent.skill_id) if intent.skill_id else None
        if not skill:
            return self._tool("fallback", {
                "message": "找到相关场景，但数据暂未就绪。请选择下方卡片或换个说法试试。",
                "suggestions": ["我要办理异地就医备案", "如何激活医保电子凭证"],
            })
        state["current_skill"] = skill
        state["current_step"] = 0
        state["entities"].update(intent.entities)
        step0 = self._guide_agent.build_step_tool_call(skill, 0)
        return [step0]

    def _handle_execute(self, state: dict, intent: Intent, text: str) -> list[dict]:
        skill = state.get("current_skill")
        step_idx = state.get("current_step", 0)

        # 如果用户直接说「帮我操作异地就医备案」，先加载技能
        if skill is None and intent.skill_id:
            skill = self._guide_agent.get_skill(intent.skill_id)
            if skill:
                state["current_skill"] = skill
                state["current_step"] = 0
                step_idx = 0

        if skill is None:
            return self._tool("fallback", {
                "message": "请先说您要办理哪项业务，例如「我要办理异地就医备案」，然后我再帮您自动操作。",
                "suggestions": ["我要办理异地就医备案", "帮我操作医保电子凭证激活"],
            })

        return [self._execution_agent.build_execute_tool_call(skill, step_idx)]

    def _handle_policy(self, state: dict, text: str) -> list[dict]:
        """政策咨询：调用 PolicyAgent 检索政策库并返回答复。"""
        try:
            result = self._policy_agent.answer(text)
            return self._tool("policy_answer", result)
        except Exception as e:
            logger.warning("PolicyAgent 处理失败: %s", e)
            return self._tool("fallback", {
                "message": "政策咨询暂时无法处理，请选择具体经办事项查看步骤与政策依据。",
                "suggestions": ["我要办理异地就医备案", "门诊费用报销政策"],
            })

    def _handle_search(self, state: dict, text: str) -> list[dict]:
        # 提取搜索关键词（去掉"搜索""找""视频"等前缀）
        q = re.sub(r"搜索|找.*?视频|帮我找|有没有", "", text).strip()
        results = self._search_agent.search(q)
        if not results:
            return self._tool("fallback", {
                "message": f"没有找到与「{q}」相关的教程。试试其他关键词？",
                "suggestions": ["异地就医备案", "医保电子凭证激活"],
            })
        items = [{
            "title": r.get("title", ""),
            "description": r.get("description", "")[:80],
            "skill_id": r.get("id", ""),
            "video_url": r.get("video_url", ""),
            "steps_count": len(r.get("steps", [])),
            "tags": [r.get("device_allowlist", ""), r.get("os_allowlist", "")],
        } for r in results]
        return self._tool("search_result", {
            "query": q,
            "items": items,
            "message": f"找到 {len(items)} 个相关教程",
        })

    def _greeting_cards(self) -> dict:
        all_cards = self._search_agent.search("医保")
        cards_data = []
        for s in all_cards:
            sid = s.get("id", "")
            if not sid.startswith("medi_guide"):
                continue
            cards_data.append({
                "id": sid,
                "title": s.get("title", ""),
                "description": s.get("description", ""),
                "steps_count": len(s.get("steps", [])),
                "tags": [],
                "policy_basis": s.get("policy_basis", ""),
            })
        if not cards_data:
            cards_data = [
                {"id": "medi_guide_001", "title": "异地就医备案", "description": "跨省/跨市就医备案申请", "steps_count": 4, "tags": ["医保经办"], "policy_basis": ""},
                {"id": "medi_guide_002", "title": "医保电子凭证激活", "description": "激活医保码用于就医购药", "steps_count": 4, "tags": ["医保经办"], "policy_basis": ""},
            ]
        return {"cards": cards_data, "message": "您好！我是医保经办智能助手。请选择需要办理的事项，或直接告诉我您想做什么。"}

    @staticmethod
    def _tool(name: str, params: dict) -> list[dict]:
        return [{"tool": name, "params": params}]


# ── 单例 ──

_orchestrator: AgentOrchestrator | None = None


def get_orchestrator() -> AgentOrchestrator:
    global _orchestrator
    if _orchestrator is None:
        _orchestrator = AgentOrchestrator()
    return _orchestrator
