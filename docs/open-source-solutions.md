# MediGuide 开源解决方案调研

> 调研目标：为医保经办智能引导助手寻找可借鉴、可集成的开源项目，覆盖智能客服、医疗 RAG、多 Agent 编排、Android 无障碍自动化四个方向。

---

## 一、医保 / 医疗智能客服

| 项目 | 地址 | 许可 | 适用场景 | 与 MediGuide 的关系 |
|------|------|------|---------|-------------------|
| **MedChat-AI** | [HealthInnovators/MedChat-AI](https://github.com/HealthInnovators/MedChat-AI) | MIT | 医疗/医保政策对话，支持 RAG | 可直接参考其 RAG + 医疗微调模型方案，替换政策知识库即可用于医保 |
| **ai-medical-chatbot (MedOS)** | [ruslanmv/ai-medical-chatbot](https://github.com/ruslanmv/ai-medical-chatbot) | Apache 2.0 | 多语言医疗问诊、用药记录、健康档案 | 适合扩展 MediGuide 的健康档案/长期随访能力 |
| **medicalbot** | [Chinelonweke/medicalbot](https://github.com/Chinelonweke/medicalbot) | 未明确 | Llama 3.3 + RAG + Streamlit | 最小可用医疗 RAG 模板，适合快速验证医保政策问答原型 |

### 选型建议

- 如果重点是**医保政策问答 + RAG**，优先参考 **MedChat-AI** 和 **medicalbot**，把知识库换成中国医保政策文档即可。
- 如果需要**企业级客服能力（人工接管、审计日志、多渠道）**，建议基于 **Rasa** 或 **OpenDialog** 重新构建 NLU/对话管理，而不是在 MediGuide 当前的多 Agent 代码上继续堆叠。

---

## 二、医疗 RAG / 知识库

| 项目 | 地址 | 许可 | 核心能力 | 可借鉴点 |
|------|------|------|---------|---------|
| **MedRAG** | [Teddy-XiongGZ/MedRAG](https://github.com/Teddy-XiongGZ/MedRAG) | MIT | 医学 QA，支持知识图谱 + 多语料检索 | 检索增强生成流程、医学领域评估方法 |
| **Clinical Guidelines AI** | `ravindra-kumar25/clinical-guidelines-ai` | — | 临床指南检索，带引用和分级推荐 | 政策/指南类文档的引用展示方式 |
| **Medical-RAG-LLM** | [AquibPy/Medical-RAG-LLM](https://github.com/AquibPy/Medical-RAG-LLM) | — | BioMistral 7B + PubMedBERT + Qdrant + LangChain | 本地部署、向量数据库选型 |
| **RAGFlow** | [infiniflow/ragflow](https://github.com/infiniflow/ragflow) | Apache 2.0 | 复杂 PDF/表格解析的企业级 RAG | 医保政策 PDF（含表格）解析与检索 |
| **Dify** | [langgenius/dify](https://github.com/langgenius/dify) | Apache 2.0 | 可视化 LLM 工作流编排 | 快速搭接医保问答工作流、Agent 节点 |
| **LlamaIndex** | [run-llama/llama_index](https://github.com/run-llama/llama_index) | MIT | 知识图谱、多模态 RAG | 构建跨文档的医保政策知识图谱 |

### 选型建议

- **MVP 阶段**：继续沿用 MediGuide 当前轻量政策库方案（Markdown + TF-IDF/jieba + 可选 OpenAI 嵌入），成本低、无需运维向量库。
- **政策文档增多/需要引用 PDF**：迁移到 **RAGFlow** 或 **LlamaIndex**，解决表格、章节引用问题。
- **需要可视化运营后台**：引入 **Dify** 管理 Prompt、工作流和知识库。

---

## 三、多 Agent 编排框架

| 项目 | 地址 | 许可 | 特点 | 与 MediGuide 的对比 |
|------|------|------|------|-------------------|
| **LangGraph** | [langchain-ai/langgraph](https://github.com/langchain-ai/langgraph) | MIT | 状态机驱动的 Agent 图，适合复杂流程 | MediGuide 当前是硬编码 if/else，LangGraph 可替代状态流转 |
| **AutoGen** | [microsoft/autogen](https://github.com/microsoft/autogen) | MIT | 多 Agent 对话、代码执行、工具调用 | 适合把 Policy/Guide/Execution Agent 改写成可对话协作的 Agent 群 |
| **CrewAI** | [joaomdmoura/crewAI](https://github.com/joaomdmoura/crewAI) | MIT | 角色扮演型 Agent 团队 | 适合扩展“政策审核员”“引导员”等角色 |
| **mcp-agent-orchestrator** | [NxtGenCodeBase/mcp-agent-orchestrator](https://github.com/NxtGenCodeBase/mcp-agent-orchestrator) | — | MCP + LangGraph + Ollama 本地编排 | 如果希望用 MCP 协议接入医保局系统或本地模型可参考 |

### 选型建议

- **当前阶段**：MediGuide 的 Agent 数量少（Search/Guide/Execution/Policy），手写路由足够。
- **扩展阶段**：当需要 5+ Agent 协作、条件分支复杂时，迁移到 **LangGraph** 或 **AutoGen**，把 tool_call 协议保留为前端渲染层即可。

---

## 四、Android 无障碍自动执行

| 项目 | 地址 | 许可 | 能力 | 集成建议 |
|------|------|------|------|---------|
| **flutter_accessibility_service** | [X-SLAYER/flutter_accessibility_service](https://github.com/X-SLAYER/flutter_accessibility_service) | MIT | Flutter 插件封装 Android AccessibilityService，支持点击、滚动、事件监听 | **首选**：在 Flutter 端直接调用，实现 MediGuide 的「自动执行」按钮 |
| **assists** | [ven-coder/assists](https://github.com/ven-coder/assists) | Apache 2.0 | Kotlin 无障碍自动化框架，支持节点查找、截图、OpenCV 图像识别、脚本编排 | 作为 native 模块，通过 MethodChannel 与 Flutter 通信，适合复杂自动执行 |
| **accessibility** | [alicemmm/accessibility](https://github.com/alicemmm/accessibility) | — | 高仿豌豆荚免 Root 自动安装示例 | 参考 `findAccessibilityNodeInfosByText` → `performAction(ACTION_CLICK)` 模式 |
| **AutoClicker** | [nestorm001/AutoClicker](https://github.com/nestorm001/AutoClicker) | Apache 2.0 | 原生 Android 自动点击器 | 参考点击坐标/手势注入实现 |

### 重要注意事项

1. **权限**：AccessibilityService 必须用户手动在系统设置中开启。
2. **Google Play 政策**：无障碍服务必须有真实的无障碍辅助用途，纯自动化/机器人用途可能被拒。
3. **稳定性**：医保 App 界面更新会导致基于文字的节点查找失败，建议结合 OCR/图像识别做兜底。

### 选型建议

- **Flutter 优先、快速验证**：使用 `flutter_accessibility_service` 插件实现「打开国家医保服务平台 App → 查找目标文字 → 点击」。
- **生产级复杂自动化**：在 Android native 层集成 `assists` 框架，支持截图回传 + OpenCV 匹配 + 脚本化流程。

---

## 五、综合推荐路线

| 阶段 | 推荐方案 | 理由 |
|------|---------|------|
| **当前版本** | 保留 MediGuide 现有架构 + 本次新增 PolicyAgent | 轻量、可展示、无需额外基础设施 |
| **政策库增强** | 接入 **RAGFlow** 或 **LlamaIndex** | 支持 PDF/表格政策文档、引用更准确 |
| **Agent 扩展** | 引入 **LangGraph** 替代手写路由 | 5+ Agent 时状态机更清晰 |
| **自动执行落地** | `flutter_accessibility_service` → `assists` | 从 Flutter 插件验证到 native 框架升级 |
| **企业客服能力** | 评估 **Rasa** / **OpenDialog** | 人工接管、审计、多渠道是 MediGuide 当前缺失的 |

---

## 六、可直接 Fork/学习的仓库清单

1. [HealthInnovators/MedChat-AI](https://github.com/HealthInnovators/MedChat-AI) — 医疗/医保 RAG 对话
2. [ruslanmv/ai-medical-chatbot](https://github.com/ruslanmv/ai-medical-chatbot) — 多语言医疗助手
3. [Teddy-XiongGZ/MedRAG](https://github.com/Teddy-XiongGZ/MedRAG) — 医学检索增强生成
4. [infiniflow/ragflow](https://github.com/infiniflow/ragflow) — 企业级文档 RAG
5. [langchain-ai/langgraph](https://github.com/langchain-ai/langgraph) — Agent 工作流编排
6. [X-SLAYER/flutter_accessibility_service](https://github.com/X-SLAYER/flutter_accessibility_service) — Flutter 无障碍服务
7. [ven-coder/assists](https://github.com/ven-coder/assists) — Android 无障碍自动化框架

---

*调研日期：2026-06-23*
