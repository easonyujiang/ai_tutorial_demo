# MediGuide 医保智能引导框架审计报告

## 一、原版通用教程框架 vs 当前医保实现

### 1.1 原版框架核心流程

原版 `通用教程框架` 面向**通用手机操作教学**，流程为：

```
用户粘贴视频链接
  → 后端下载视频（yt-dlp）+ 抽帧（ffmpeg）
  → OpenAI Vision 分析视频，生成步骤
  → 前端逐步引导：截图 → OCR 定位目标文字 → 高亮 → 用户点击确认 → 下一步
```

技术特点：
- **数据驱动**：视频是唯一的输入源，AI 自动解析步骤。
- **视觉定位**：依赖 EasyOCR 对真实截图做文字识别，返回绝对像素坐标。
- **闭环交互**：create → status → execute → screenshot → confirm 循环。

### 1.2 医保场景下的当前实现

当前 `MediGuide / 医路通` 在医保经办场景中做了如下适配：

| 原版组件 | 医保适配方式 | 文件 |
|---------|-------------|------|
| 视频链接输入 | 改为对话式首页 + 技能卡片选择 | `frontend/lib/screens/agent_chat_page.dart` |
| yt-dlp 视频下载 | **弃用**，改为预置 `skills.json` 技能库 | `backend/data/skills.json` |
| OpenAI Vision 视频分析 | **弃用**，改为人工编排的 6 个医保场景步骤 | `backend/data/skills.json` |
| EasyOCR 实时截图定位 | **半弃用**，改为硬编码 `highlight_rect` 比例坐标 | `backend/services/agent_service.py:_resolve_rect` |
| 单一路由 | 改为多 Agent 编排：`Orchestrator` + `SearchAgent` + `GuideAgent` + `ExecutionAgent` | `backend/services/agent_service.py` |
| 通用步骤模型 | 增加医保字段：`policy_basis`（政策依据）、`launch_package` | `backend/models/skill.py` |
| 前端播放器 | 增加政策依据折叠、完成摘要、自动执行占位 | `frontend/lib/screens/agent_chat_page.dart` |
| 工作流集成 | 增加 `workflow_router.py`，可触发本地 `ai-workflow` | `backend/routers/workflow_router.py` |

### 1.3 适配结论

当前实现把“**视频自动分析 → 通用操作引导**”框架，改造成了“**预置医保知识库 + 对话式 Agent 引导**”框架。这更符合医保经办的特点：

- 医保 App 操作步骤相对固定，不需要每次从视频重新学习。
- 用户问题往往涉及政策解释（如备案条件、报销比例），需要政策依据。
- 需要政务风格的可解释性、合规性和安全感。

---

## 二、当前框架存在的 7 个关键问题

### 2.1 硬编码高亮区域，无法适配真实截图变化

```python
# backend/services/agent_service.py:_resolve_rect
exact = {
    "medi_guide_001": [
        {"left": 0.05, "top": 0.38, "width": 0.42, "height": 0.08},
        ...
    ],
    ...
}
```

**问题**：所有步骤的高亮框都是写死的比例坐标。只要医保 App 界面改版、不同手机分辨率、或用户实际页面与截图不一致，高亮就会错位。

**影响**：示例可用，生产不可用。

### 2.2 没有真正的 OCR / 视觉定位闭环

原版的 `/screenshot` + OCR 定位流程仍然存在（`tutorial_router.py`、`ocr_service.py`），但 Agent 引导流程中已经**不再调用**。当前前端直接显示预置截图 + 硬编码高亮框。

**问题**：失去了“根据用户真实截图动态定位按钮”的核心能力，变成静态幻灯片。

### 2.3 政策依据只是静态字符串，无法回答开放式政策问题

```json
{
  "policy_basis": "《异地就医直接结算经办规程》第3条：参保人员按规定办理异地就医备案后..."
}
```

**问题**：`policy_basis` 是技能库里的固定文案，只能随步骤展示。用户如果问“异地就医备案需要哪些材料”“报销比例是多少”，系统无法动态检索政策库作答。

### 2.4 多 Agent 架构仍然单薄

当前 Agent：
- `SearchAgent`：关键词匹配技能库。
- `GuideAgent`：按步骤返回 `show_step`。
- `ExecutionAgent`：生成自动执行命令（但前端未启用）。
- `LLMRouter`：意图识别。

**问题**：缺少医保场景必需的 Agent：
- **PolicyAgent**：政策问答。
- **EligibilityAgent**：资格预审（用户是否符合备案/报销条件）。
- **FormAgent**：表单预填、材料清单生成。
- **Fallback / HumanHandoff Agent**：复杂问题转人工。

### 2.5 没有用户画像与进度持久化

会话状态仅存于内存字典 `self._conversations`。

**问题**：
- 刷新页面后进度丢失。
- 无法记录用户历史经办记录。
- 无法做个性化推荐（如“您去年办理过异地就医备案”）。

### 2.6 自动执行能力停留在示例占位

前端 `canAutoExecute = false`，且无障碍服务集成未真正完成。

**问题**："帮我操作" 只能返回命令，无法真正帮用户在医保 App 中点击。

### 2.7 技能库与代码耦合过深

技能数据在 `skills.json` 中，但：
- 高亮区域硬编码在 `agent_service.py`。
- 完成摘要的"审核周期""预计到账"写死在 `GuideAgent.build_step_tool_call`。
- 政策依据没有独立的知识库管理。

**问题**：新增一个医保场景需要同时改数据文件 + Python 代码 + 前端，维护成本高。

---

## 三、重构建议（按优先级）

### P0：政策知识库 RAG
- 独立 `PolicyAgent` + `PolicyKnowledgeBase`。
- 加载 `backend/data/policies/` 下的政策文档（Markdown/TXT）。
- 用户政策类问题直接检索并生成带出处的回答。

### P1：恢复视觉定位闭环
- 前端上传真实截图。
- 后端 OCR 识别 + 匹配 `target_text`，返回动态坐标。
- 高亮框根据实际截图计算，替代硬编码比例。

### P2：用户画像与进度持久化
- 增加 `UserProfile` / `SessionProgress` 模型。
- 使用 SQLite/PostgreSQL 替代内存字典。

### P3：Agent 职责拆分
- `PolicyAgent`：政策问答。
- `EligibilityAgent`：条件判断、材料清单。
- `GuideAgent`：纯步骤引导。
- `ExecutionAgent`：自动执行（需 Android 无障碍服务）。

### P4：技能数据与渲染逻辑解耦
- 把高亮区域、完成摘要、预计时间等元数据全部移到 `skills.json` 或数据库。
- `GuideAgent` 只负责读取和组装，不硬编码业务数据。

---

## 四、开源解决方案选型

详见 `docs/open-source-solutions.md`。

---

*审计日期：2026-06-23*
