# 医路通 MediGuide 运行指南

> 本指南介绍如何在 Mac 电脑和 iPhone 上运行 MediGuide（医保经办智能引导助手）。

---

## 一、环境准备

### 必需
- Mac 电脑（macOS 12+）
- iPhone（iOS 15+，与 Mac 同一 Wi-Fi）
- 已安装 Homebrew、Git
- 已安装 Python 3.12+ 和 uv/pip
- 已安装 Flutter 3.x（用于重新构建前端）

### 可选（如需重新构建前端）
```bash
# 确认 Flutter 可用
flutter doctor
```

---

## 二、快速启动（Mac 电脑 + iPhone）

### 1. 克隆/拉取代码

```bash
git clone https://github.com/easonyujiang/ai_tutorial_demo.git
cd ai_tutorial_demo
```

如果已有代码，先更新：

```bash
cd ai_tutorial_demo
git pull origin main
```

### 2. 构建并启动（一键脚本）

```bash
./build_web.sh        # 构建 Flutter Web 并生成截图
./run_demo.sh         # 启动后端服务
```

`run_demo.sh` 会自动输出局域网地址，例如：

```
🚀 启动 MediGuide 服务

本机访问: http://127.0.0.1:8000
局域网访问（iPhone 用）: http://172.20.10.9:8000
```

### 3. 电脑浏览器验证

Mac 上打开 Safari / Chrome，访问：

```
http://127.0.0.1:8000
```

应看到「医保经办助手」对话首页。

### 4. iPhone 访问

1. iPhone 连接与 Mac 相同的 Wi-Fi。
2. iPhone Safari 打开终端输出的局域网地址（如 `http://172.20.10.9:8000`）。
3. 首次访问建议清除 Safari 缓存：设置 → Safari → 清除历史记录与网站数据。
4. 页面加载后，即可开始体验。

---

## 三、iPhone 屏幕镜像到 Mac（录屏/展示用）

### 方式 1：QuickTime Player（稳定，推荐）

1. iPhone 通过 USB 连接到 Mac。
2. Mac 打开 QuickTime Player。
3. 菜单：文件 → 新建影片录制（⌥⌘N）。
4. 点击录制按钮旁的小箭头，选择你的 iPhone。
5. iPhone 屏幕会实时显示在 Mac 窗口中，可用于录屏或投屏展示。

### 方式 2：无线 AirPlay（方便，偶有延迟）

1. Mac 控制中心 → 屏幕镜像接收器（macOS 12+）。
2. iPhone 控制中心 → 屏幕镜像 → 选择 Mac。

---

## 四、Safari 远程调试

1. Mac Safari → 偏好设置 → 高级 → 勾选「在菜单栏中显示开发菜单」。
2. iPhone 保持 Safari 打开目标页面。
3. Mac Safari → 开发 → [你的 iPhone 名称] → 选择当前页面。
4. 可查看 Console、Network、Elements，调试前端问题。

---

## 五、推荐体验流程

### 1. 政策咨询
在首页输入：
> 「异地就医备案需要哪些材料」

### 2. 经办引导
在首页输入：
> 「我要办理异地就医备案」

### 3. 技能卡片选择
在首页输入：
> 「你好」
然后点击「异地就医备案」卡片。

---

## 六、常见问题

### Q1: iPhone 打不开局域网地址
- 检查 Mac 防火墙是否关闭：系统设置 → 网络 → 防火墙。
- 确认 iPhone 与 Mac 在同一 Wi-Fi。
- 先用 Mac 本机浏览器访问 `http://127.0.0.1:8000` 确认后端正常。

### Q2: 页面空白或显示旧版本
- iPhone Safari 清除缓存后刷新。
- 重新执行 `./build_web.sh`，再启动 `./run_demo.sh`。

### Q3: 后端端口被占用
`run_demo.sh` 会自动 kill 占用 8000 端口的进程。如仍失败：

```bash
lsof -ti:8000 | xargs kill -9
```

### Q4: 想从外网访问
- 使用 ngrok：`ngrok http 8000`，然后 iPhone 打开 ngrok 提供的 HTTPS 地址。
- 或使用 Tailscale 组建虚拟局域网。

---

## 七、停止服务

在运行 `./run_demo.sh` 的终端中按 `Ctrl + C`，或执行：

```bash
lsof -ti:8000 | xargs kill -9
```

---

*最后更新：2026-06-23*
