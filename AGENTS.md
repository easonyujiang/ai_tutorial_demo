# AGENTS.md

## 项目概述
医路通 MediGuide — 医保经办智能引导助手（模法黑客松 S4）。Flutter Web 前端 + FastAPI 后端，部署在 https://47.101.204.120（Nginx 反向代理，无需端口号）。

**多 Agent 协同架构**：
- `AgentOrchestrator` — 主协调器，意图识别 + 路由分发
- `SearchAgent` — 搜索技能库中的视频教程和文档
- `GuideAgent` — 6 条医保经办场景的分步引导
- `PolicyAgent` — 医保政策知识库问答（新增）
- 前端 `AgentChatPage` — 对话式 UI，tool_call 驱动渲染

## 常用命令

```bash
# 后端启动
cd backend && source venv/bin/activate && python -m uvicorn main:app --host 0.0.0.0 --port 8000 --reload

# Flutter Web 构建与部署（一键完成）
cd frontend && flutter build web --dart-define=BACKEND_URL=https://47.101.204.120 && cp -r build/web/* ../backend/static/ && echo "Deploy done"

# 本地调试（前端连本地后端）
cd frontend && flutter run -d chrome --dart-define=BACKEND_URL=http://localhost:8000

# Dart 分析（仅改动的文件）
dart analyze frontend/lib/screens/xxx.dart frontend/lib/widgets/xxx.dart

# Python 导入校验
cd backend && python3 -c "from routers import agent_router; print('OK')"

# 清理 Flutter 缓存
cd frontend && flutter clean && flutter pub get

# AI 工作流（Codex + OpenCode + Codex 多 Agent）
ai-workflow --project mediguide --task develop --duration 4h       # CLI 启动
ai-workflow --status                                                # 查看运行中工作流
ai-workflow --stop --workflow mediguide-20260622-143000-develop    # 停止指定工作流
ai-workflow-bot-start.sh                                            # 启动飞书 Bot 监听器
ai-workflow-bot-stop.sh                                             # 停止飞书 Bot 监听器
```

## AI 工作流系统

通用化多 Agent 工作流调度，支持 CLI、飞书 Bot、MediGuide Web 面板三种触发方式：

- **配置**: `~/.ai-workflow/`（项目配置、服务器、agent 映射、审计规则）
- **脚本**: `~/bin/ai-workflow*`（主入口、调度、监控、通知、停止、状态、日志）
- **飞书 Bot**: `~/bin/ai-workflow-feishu-bot.py`（webhook 模式，本地 8787 端口）
- **后端 API**: `backend/routers/workflow_router.py` → `/api/workflow/start|stop|status|logs|health`
- **前端面板**: `frontend/lib/screens/workflow_dashboard_page.dart`

飞书命令示例：
```
/ai start mediguide develop 4h
/ai stop mediguide
/ai status
/ai help
```

任务类型映射：
- `develop` → Codex 主执行 + OpenCode 深度分析
- `audit` → OpenCode prometheus 审计 + Codex 修复
- `refactor` → OpenCode hephaestus 设计 + Codex 执行
- `release` → 轻量发布验证
- `monitor` → 线上监控诊断
- `research` → 技术调研

## 架构核心（移动端 Web 为主 + 多 Agent）
- **前端**: Flutter Web (CanvasKit) — `AgentChatPage` 为默认对话首页，`TutorialPlayerPage` 播放器加载真实截图
- **后端**: FastAPI — `agent_router.py`（对话 API + 步骤 API）、`skill_router.py`（技能库 CRUD）
- **多 Agent**: `AgentOrchestrator` (意图识别→路由) + `SearchAgent` (搜索技能) + `GuideAgent` (分步引导) + `PolicyAgent` (政策问答)
- **数据**: `skills.json`（6 个纯医保技能 + 22 张 screenshot 引用），`pre_analyzed_results.json`（预分析样本视频），`data/policies/`（医保政策文档知识库）
- **截图**: `static/assets/screenshots/` — 22 张压缩医保 App 截图
- **前端主题**: 浅色政务风（背景 `#F5F7FA`，卡片白色，主色 `#1A73E8`）
- **部署**: Nginx 反向代理 → `:8000` 后端 + `/assets/` 静态文件，HTTPS

## 移动端适配规则
- 所有页面用 `SafeArea` 包裹，防止刘海/底部指示条遮挡
- 窄屏(<360px)头部行按钮自动转为 PopupMenu 或 Wrap 折叠
- 文本大小最小 11sp，按钮最小 44×44 点击区域
- 长表单用 `ListView` 或 `SingleChildScrollView`，避免溢出
- 弹窗/底部弹出用 `showModalBottomSheet` 替代 `showDialog`（更适合单手操作）

## 用户偏好
- 中文注释和 UI 文案
- 暗色背景 (#0F0F1A) + 蓝紫渐变主色调 (#667EEA, #764BA2)
- 医保场景蓝白政务风 (#1A73E8, #E8F4FD)
- 提交信息格式: `类型: 简短描述`（如 `fix:`, `feat:`, `refactor:`）
- 偏好一键构建部署，不要分步手动操作
- Dart 文件不需 `const` 到处加 — 只在有意义的地方加
