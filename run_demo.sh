#!/bin/zsh
# MediGuide 一键运行脚本
# 启动后端并输出局域网访问地址，方便 iPhone / 其他设备访问

set -e

PROJECT_DIR="$(cd "$(dirname "$0")" && pwd)"
BACKEND_DIR="$PROJECT_DIR/backend"
PORT="${1:-8000}"

# 清理已占用的端口
EXISTING_PID=$(lsof -ti:"$PORT" 2>/dev/null || true)
if [[ -n "$EXISTING_PID" ]]; then
  echo "⚠️  端口 $PORT 被占用 (PID: $EXISTING_PID)，尝试释放..."
  kill -9 "$EXISTING_PID" 2>/dev/null || true
  sleep 1
fi

# 获取本机局域网 IP（优先 en0，即 Wi-Fi）
LOCAL_IP=$(ifconfig en0 2>/dev/null | awk '/inet / {print $2}' | head -n1)
if [[ -z "$LOCAL_IP" ]]; then
  LOCAL_IP=$(ifconfig en1 2>/dev/null | awk '/inet / {print $2}' | head -n1)
fi
if [[ -z "$LOCAL_IP" ]]; then
  LOCAL_IP=$(hostname -I 2>/dev/null | awk '{print $1}' | head -n1)
fi
if [[ -z "$LOCAL_IP" ]]; then
  LOCAL_IP="127.0.0.1"
fi

echo "🚀 启动 MediGuide 服务"
echo ""
echo "本机访问: http://127.0.0.1:$PORT"
echo "局域网访问（iPhone 用）: http://$LOCAL_IP:$PORT"
echo ""
echo "iPhone 设置步骤:"
echo "  1. 确保 iPhone 与 Mac 连接同一 Wi-Fi"
echo "  2. iPhone Safari 打开: http://$LOCAL_IP:$PORT"
echo "  3. Mac Safari → 开发 → [你的 iPhone] → 选择页面，开启远程调试"
echo "  4. QuickTime Player → 文件 → 新建影片录制 → 选择 iPhone 作为摄像头，即可镜像投屏"
echo ""

cd "$BACKEND_DIR"
source venv/bin/activate
python3 -m uvicorn main:app --host 0.0.0.0 --port "$PORT"
