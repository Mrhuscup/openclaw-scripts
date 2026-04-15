#!/bin/bash
# 合同审查模块启动脚本
# 用法: bash scripts/start-contract-review.sh

set -e

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ROOT_DIR="$(dirname "$SCRIPT_DIR")"
CR_DIR="$ROOT_DIR/tender-ai/contract-review"

echo "========== 合同审查模块启动 =========="

# ── 1. 检查 Docker ──
if ! command -v docker &> /dev/null; then
    echo "❌ Docker 未安装，请先安装 Docker Desktop"
    exit 1
fi

if ! docker info &> /dev/null; then
    echo "❌ Docker 未运行，请先启动 Docker Desktop"
    exit 1
fi

# ── 2. 检查 .env 文件 ──
if [ ! -f "$CR_DIR/backend/.env" ]; then
    echo "📋 创建 backend/.env ..."
    cp "$CR_DIR/backend/.env.example" "$CR_DIR/backend/.env"
    echo "⚠️  请编辑 $CR_DIR/backend/.env 填入 API 密钥"
    echo "   LLM_API_KEY / EMBEDDING_API_KEY / RERANK_API_KEY"
fi

if [ ! -f "$CR_DIR/frontend/.env.development" ]; then
    echo "📋 创建 frontend/.env.development ..."
    cp "$CR_DIR/frontend/.env.example" "$CR_DIR/frontend/.env.development"
fi

# ── 3. 拉起基础服务 ──
echo "🐳 启动 Docker 服务 (PostgreSQL / Milvus / OnlyOffice) ..."
cd "$CR_DIR"
docker compose up -d

# 等待 PostgreSQL 就绪
echo "⏳ 等待 PostgreSQL 就绪 ..."
for i in {1..30}; do
    if docker exec contract-review-postgres pg_isready -U contract_review &> /dev/null; then
        echo "✅ PostgreSQL 已就绪"
        break
    fi
    sleep 2
done

# ── 4. 安装后端依赖 ──
echo "📦 安装后端依赖 ..."
cd "$CR_DIR/backend"
npm install

# ── 5. 安装前端依赖 ──
echo "📦 安装前端依赖 ..."
cd "$CR_DIR/frontend"
npm install

# ── 6. 法律数据（/lhcos-data COS 存储桶） ──
DATA_LAWS="$CR_DIR/backend/data/laws"
DATA_CASES="$CR_DIR/backend/data/candidate_55192"
COS_DATA="/lhcos-data/contract-review-laws"

mkdir -p "$CR_DIR/backend/data"

if [ -d "$COS_DATA/laws" ]; then
    echo "✅ 找到 /lhcos-data/contract-review-laws 法律数据"
    [ ! -d "$DATA_LAWS/民法典" ] && ln -sf "$COS_DATA/laws" "$CR_DIR/backend/data/laws"
    [ -d "$COS_DATA/candidate_55192" ] && [ ! -d "$DATA_CASES" ] && ln -sf "$COS_DATA/candidate_55192" "$CR_DIR/backend/data/candidate_55192"
else
    echo "⚠️  法律数据未找到，请手动下载到 /lhcos-data/："
    echo "   下载地址：https://github.com/xiaodingfeng/contract-review-laws/archive/refs/heads/main.zip"
    echo "   解压到 /lhcos-data/contract-review-laws/"
    echo "   或：cd /lhcos-data && git clone --depth 1 https://github.com/xiaodingfeng/contract-review-laws.git"
fi

# ── 7. 启动后端（Node 1） ──
echo "🚀 启动后端服务 ..."
cd "$CR_DIR/backend"
npm run dev &
BACKEND_PID=$!

# ── 8. 启动前端（Node 2） ──
echo "🚀 启动前端服务 ..."
cd "$CR_DIR/frontend"
npm run dev &
FRONTEND_PID=$!

echo ""
echo "========== 启动完成 =========="
echo "📋 合同审查后端:  http://localhost:3001"
echo "📋 合同审查前端:  http://localhost:8080"
echo ""
echo "停止服务: kill $BACKEND_PID $FRONTEND_PID"
echo "停止Docker: cd $CR_DIR && docker compose down"

# 等待用户中断
wait
