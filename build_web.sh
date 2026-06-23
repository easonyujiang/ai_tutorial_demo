#!/bin/bash
# 一键构建 Flutter Web 并部署到 backend/static/
# 用法: ./build_web.sh [BACKEND_URL]

set -e

BACKEND_URL="${1:-http://localhost:8000}"

cd "$(dirname "$0")/frontend"

echo "🚀 构建 Flutter Web (backend: $BACKEND_URL)..."
flutter build web --dart-define=BACKEND_URL="$BACKEND_URL"

echo "📦 复制构建产物到 backend/static/..."
rm -rf ../backend/static/*
cp -r build/web/* ../backend/static/

echo "🖼️ 复制医保截图到 backend/static/assets/screenshots/..."
mkdir -p ../backend/static/assets/screenshots
cp -r /Users/ashley/medi_guide/assets/screenshots/* ../backend/static/assets/screenshots/

echo "✅ 构建完成: http://localhost:8000"
