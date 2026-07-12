# Hay!Pet 2.0 Dockerfile
# 多阶段构建：frontend (Node + Vite) + Python (FastAPI + Alembic)

# ===== Stage 1: 前端构建 =====
FROM node:20-alpine AS frontend-builder
WORKDIR /workspace/frontend

# 先拷贝依赖文件，利用 Docker 缓存
COPY frontend/package.json frontend/package-lock.json ./
RUN npm ci

# 拷贝源码并构建
COPY frontend .
ARG VITE_API_BASE_URL=/api/v1
ARG VERSION=dev
ENV VITE_API_BASE_URL=$VITE_API_BASE_URL
ENV VITE_APP_VERSION=$VERSION
RUN npm run build


# ===== Stage 2: Python 运行环境 =====
FROM python:3.12-slim

ARG VERSION=dev

ENV PYTHONDONTWRITEBYTECODE=1 \
    PYTHONUNBUFFERED=1

WORKDIR /app

# 系统依赖:
#  - tzdata: 时区数据
#  - curl: 健康检查用
#  - ffmpeg: 视频缩略图生成
RUN apt-get update && apt-get install -y --no-install-recommends \
    tzdata \
    curl \
    ffmpeg \
    && rm -rf /var/lib/apt/lists/*

# 先装 Python 依赖（单独一层，改业务代码时不用重装）
COPY server/requirements.txt /app/requirements.txt
RUN pip install --no-cache-dir -r requirements.txt

# 后端代码
COPY server/alembic.ini /app/alembic.ini
COPY server/alembic /app/alembic
COPY server/src /app/src
COPY server/server.py /app/server.py

# 静态资源（前端构建产物）
COPY --from=frontend-builder /workspace/frontend/dist /app/static

# 数据目录：所有持久化数据统一放 /data
RUN mkdir -p /data /app/logs
ENV APP_ENV=production \
    DATA_DIR=/data \
    DATABASE_URL=sqlite:////data/haypet.db \
    WEB_STATIC_DIR=/app/static \
    APP_VERSION=${VERSION}

# 记下版本号
RUN echo "${VERSION}" > /app/VERSION

# 默认时区
ENV TZ=Asia/Shanghai

EXPOSE 8080

# 健康检查
HEALTHCHECK --interval=30s --timeout=10s --start-period=10s --retries=3 \
    CMD curl -fsSL http://localhost:8080/healthz || exit 1

CMD ["sh", "-c", "alembic upgrade head && uvicorn server:app --host 0.0.0.0 --port 8080"]
