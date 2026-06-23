#!/usr/bin/env bash
# 自动获取本机局域网 IP 并运行 Flutter 真机调试

set -e

# 获取本机局域网 IP（优先 en0/en1）
IP=$(ipconfig getifaddr en0 2>/dev/null || ipconfig getifaddr en1 2>/dev/null || ifconfig | grep 'inet ' | grep -v '127.0.0.1' | awk '{print $2}' | head -1)

if [ -z "$IP" ]; then
    echo "❌ 无法获取本机局域网 IP，请检查网络连接"
    exit 1
fi

echo "✅ 本机局域网 IP: $IP"
echo "📱 可用设备："
flutter devices

echo ""
echo "请确认后端服务已在 $IP:8000 运行，然后选择上方设备 ID 执行："
echo ""
echo "Android 示例："
echo "  flutter run -d <你的安卓设备ID> --dart-define=BACKEND_URL=http://$IP:8000"
echo ""
echo "iOS 示例："
echo "  flutter run -d <你的iPhone设备ID> --dart-define=BACKEND_URL=http://$IP:8000"
