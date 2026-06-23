# MediGuide 运行指南（iPhone 镜像 + Web 端）

## 一、前置准备

1. Mac 与 iPhone 连接同一 Wi-Fi。
2. iPhone 开启 Safari → 设置 → 高级 → Web 检查器（Web Inspector）。
3. Mac 安装 Safari（默认自带）和 QuickTime Player（默认自带）。
4. 项目已构建：
   ```bash
   cd /Users/ashley/ai_tutorial_demo
   ./build_web.sh
   ```

## 二、启动服务

```bash
cd /Users/ashley/ai_tutorial_demo
./run_demo.sh
```

终端会输出局域网地址，例如：

```
局域网访问（iPhone 用）: http://172.20.10.9:8000
```

## 三、iPhone 访问 Web 端

1. iPhone Safari 打开终端输出的局域网地址。
2. 首次打开建议清除 Safari 缓存：设置 → Safari → 清除历史记录与网站数据。
3. 页面加载后应看到「医保经办助手」对话首页。

## 四、iPhone 屏幕镜像到 Mac

### 方式 1：QuickTime Player（推荐，稳定）

1. iPhone 通过 USB 连接到 Mac。
2. Mac 打开 QuickTime Player。
3. 菜单：文件 → 新建影片录制（⌥⌘N）。
4. 点击录制按钮旁的小箭头，选择你的 iPhone。
5. iPhone 屏幕会实时显示在 Mac 窗口中，可用于录屏或投屏展示。

### 方式 2：无线屏幕镜像（AirPlay）

1. Mac 打开控制中心 → 屏幕镜像接收器（macOS 12+ 支持）。
2. iPhone 控制中心 → 屏幕镜像 → 选择 Mac。
3. 适合无线展示，但偶有延迟。

## 五、Safari 远程调试

1. Mac Safari → 偏好设置 → 高级 → 勾选「在菜单栏中显示开发菜单」。
2. iPhone 保持 Safari 打开目标页面。
3. Mac Safari → 开发 → [你的 iPhone 名称] → 选择 `172.20.10.9:8000`。
4. 可查看 Console、Network、Elements，调试前端问题。

## 六、推荐流程（录制用）

### 示例 1：政策咨询

1. 首页问候语加载后，输入：
   > 「异地就医备案需要哪些材料」
2. Agent 返回 `policy_answer`，展示政策解答与参考条款。
3. 可继续问：
   > 「门诊报销比例是多少」

### 示例 2：经办引导 + OCR 动态高亮

1. 输入：
   > 「我要办理异地就医备案」
2. Agent 返回 `show_step`，展示步骤 1 截图与静态高亮。
3. 点击「用当前截图测试 OCR 高亮」。
4. 页面显示上传的截图 + 高亮框 + 提示「AI 已定位目标区域……」。
5. 点击「确认」进入下一步，重复步骤 3-4 可继续体验。

### 示例 3：技能卡片选择

1. 输入：
   > 「你好」
2. 页面展示医保经办技能卡片。
3. 点击「异地就医备案」卡片，直接进入引导。

## 七、常见问题

### Q1: iPhone 打不开局域网地址
- 检查 Mac 防火墙是否关闭：系统设置 → 网络 → 防火墙。
- 检查 iPhone 与 Mac 是否在同一 Wi-Fi。
- 尝试用 Mac 本机浏览器先访问 `http://127.0.0.1:8000` 确认后端正常。

### Q2: 页面显示空白或旧版本
- iPhone Safari 清除缓存后刷新。
- 重新执行 `./build_web.sh` 再启动 `./run_demo.sh`。

### Q3: OCR 高亮未识别到目标
- 当前 EasyOCR 对 App 截图中文识别有限，系统会自动回退到静态高亮。
- 若配置了 `OPENAI_API_KEY`，可后续接入 GPT-4o Vision 提升定位准确率。

### Q4: 想从外网访问
- 使用 ngrok：`ngrok http 8000`，然后 iPhone 打开 ngrok 提供的 HTTPS 地址。
- 或使用 Tailscale 组建虚拟局域网。

## 八、一键停止

```bash
lsof -ti:8000 | xargs kill -9
```

---

*最后更新：2026-06-23*
