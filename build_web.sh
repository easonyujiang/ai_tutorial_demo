#!/bin/bash
# 一键构建 Flutter Web 并部署到 backend/static/
# 用法: ./build_web.sh [BACKEND_URL]

set -e

BACKEND_URL="${1:-http://localhost:8000}"
PROJECT_DIR="$(cd "$(dirname "$0")" && pwd)"

echo "🚀 构建 Flutter Web (backend: $BACKEND_URL)..."
cd "$PROJECT_DIR/frontend"
flutter build web --dart-define=BACKEND_URL="$BACKEND_URL"

echo "📦 复制构建产物到 backend/static/..."
rm -rf "$PROJECT_DIR/backend/static"/*
cp -r "$PROJECT_DIR/frontend/build/web"/* "$PROJECT_DIR/backend/static/"

echo "🖼️ 生成医保经办截图..."
cd "$PROJECT_DIR/backend"
source venv/bin/activate
python3 scripts/generate_screenshots.py

echo "✅ 构建完成: $BACKEND_URL"
