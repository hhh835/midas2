# Midas2 中期检查版

这是从现有 Midas 工程中裁剪出的本地最小闭环，不是重新设计的网页项目。它沿用原项目的三段式结构：

- Godot 4.6 客户端；
- NestJS 本地业务服务；
- FastAPI 模型适配服务；
- SQLite 本地文件数据库。

当前只保留 AI 聊天、`idle / replying / happy` 三个宠物动作，以及 `weather.current` 一个天气 Skill。桌宠使用和主项目相同的透明、无边框、置顶原生窗口，聊天面板随桌宠在桌面展开。该目录不含账户、配额、成长、专注、其他 Skill，也不含跨会话记忆模块。

## 本地准备

要求：Godot 4.6、Node.js 22.5+（建议 26）、Python 3.11+，以及可用的 Ollama 模型或 OpenAI-compatible 模型接口。

```bash
cd midas2/ai-service
python3 -m venv .venv
.venv/bin/pip install -r requirements.txt
cp .env.example .env

cd ../server
npm install
cp .env.example .env
```

如果只想查看桌宠窗口、拖拽和动画，可以不创建 `.env`，直接启动。需要验证实际功能时再编辑 `ai-service/.env`：

- 本地 Ollama：设置 `AI_CHAT_PROVIDER=ollama` 和已安装的模型名；
- 兼容接口：设置 `AI_CHAT_PROVIDER=openai_compatible`、接口地址、模型名和密钥。

天气查询需要在 `server/.env` 中填写和风天气的 `QWEATHER_API_KEY`、`QWEATHER_API_HOST` 和 `QWEATHER_GEO_API_HOST`。真实密钥只放在本地 `.env`，不要提交。

## 启动

在仓库根目录执行：

```bash
./midas2/start-local.sh
```

脚本会先调用 Godot `--import` 等待动画资源导入完成，再启动本机进程：FastAPI 监听 `127.0.0.1:8000`，NestJS 监听 `127.0.0.1:3000`，随后拉起 Godot 桌面悬浮客户端。SQLite 文件写入 `midas2/server/.data/midas2.sqlite`。关闭 Godot 后，脚本会停止本次拉起的两个服务。

首次运行会导入主项目的 306 张完整动画帧，因此可能需要等待几十秒。导入完成后，后续启动会明显更快。

桌宠操作：

- 左键单击宠物：播放开心动作；
- 左键拖动宠物：移动桌面位置；
- 右键单击宠物：打开聊天、天气和三个动作的菜单；
- 点击回复气泡：展开聊天面板。

## 当前闭环

1. Godot 打开或创建本地聊天会话；
2. 用户发送消息，宠物进入 `replying`；
3. NestJS 将消息写入 SQLite，并请求 FastAPI；
4. FastAPI 调用已配置的真实模型；
5. 回复返回 Godot，宠物切换为 `happy` 或回到 `idle`；
6. 天气页可独立调用现有 `weather.current` Skill。

聊天只向模型携带当前会话最近 8 条消息作为即时上下文；没有向量检索、用户画像、跨会话召回或其他记忆能力。

## 中期限制

- 暂未实现流式输出和中途取消；
- 暂未实现模型配置界面，配置仍通过本地 `.env`；
- 暂未实现天气图标卡片，仅显示文本摘要；
- 暂未接入完整原项目的登录、配额和成长系统；
- 仅完成基础编译与闭环检查，尚未开展完整自动化测试和异常恢复。

中期审核文档见 [`docs/中期检查项目文档.md`](docs/中期检查项目文档.md)。
