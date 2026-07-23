#!/usr/bin/env bash
set -euo pipefail

MIDAS2_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
AI_DIR="${MIDAS2_ROOT}/ai-service"
SERVER_DIR="${MIDAS2_ROOT}/server"
CLIENT_DIR="${MIDAS2_ROOT}/client"
RUNTIME_DIR="${MIDAS2_ROOT}/.runtime"

if [[ -x "${AI_DIR}/.venv/bin/python" ]]; then
  PYTHON_BIN="${AI_DIR}/.venv/bin/python"
elif [[ -x "${MIDAS2_ROOT}/../.venv/bin/python" ]]; then
  PYTHON_BIN="${MIDAS2_ROOT}/../.venv/bin/python"
else
  echo "未找到 Python 虚拟环境，请先按 README.md 安装 ai-service 依赖。"
  exit 1
fi

if [[ ! -e "${SERVER_DIR}/node_modules" ]]; then
  if [[ -d "${MIDAS2_ROOT}/../server/node_modules" ]]; then
    ln -s ../../server/node_modules "${SERVER_DIR}/node_modules"
  else
    echo "未找到 NestJS 依赖，请先在 midas2/server 执行 npm install。"
    exit 1
  fi
fi

for command_name in npm godot curl; do
  if ! command -v "${command_name}" >/dev/null 2>&1; then
    echo "缺少本地命令：${command_name}"
    exit 1
  fi
done

mkdir -p "${RUNTIME_DIR}"

echo "正在让 Godot 导入桌宠动画资源，首次启动可能需要几十秒。"
godot --headless --path "${CLIENT_DIR}" --import \
  --log-file "${RUNTIME_DIR}/godot-import.log"

AI_PID=""
SERVER_PID=""

cleanup() {
  if [[ -n "${SERVER_PID}" ]]; then
    kill "${SERVER_PID}" 2>/dev/null || true
  fi
  if [[ -n "${AI_PID}" ]]; then
    kill "${AI_PID}" 2>/dev/null || true
  fi
}
trap cleanup EXIT INT TERM

(
  cd "${AI_DIR}"
  "${PYTHON_BIN}" -m uvicorn app.main:app --host 127.0.0.1 --port 8000
) >"${RUNTIME_DIR}/ai-service.log" 2>&1 &
AI_PID=$!

(
  cd "${SERVER_DIR}"
  npm run build
  npm run start
) >"${RUNTIME_DIR}/server.log" 2>&1 &
SERVER_PID=$!

for _attempt in {1..20}; do
  if curl --silent --fail http://127.0.0.1:8000/healthz >/dev/null \
    && curl --silent --fail http://127.0.0.1:3000/health >/dev/null; then
    break
  fi
  sleep 1
done

if ! curl --silent --fail http://127.0.0.1:8000/healthz >/dev/null \
  || ! curl --silent --fail http://127.0.0.1:3000/health >/dev/null; then
  echo "本地服务启动失败，请查看 midas2/.runtime/ 下的日志。"
  exit 1
fi

echo "本地 AI、NestJS 与 SQLite 已启动，正在打开 Godot 客户端。"
godot --path "${CLIENT_DIR}"
