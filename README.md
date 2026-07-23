# Midas2 AI 智能桌面伙伴

Midas2 是团队自主立项并从零搭建的一款本地 AI 智能体应用，以桌面萌宠作为核心交互载体。项目通过透明、无边框、置顶的 Godot 原生窗口，将 AI 对话、角色动画和工具能力融入电脑桌面，为用户提供自然、轻量且具有陪伴感的人机交互体验。

项目采用三层架构：

- Godot 4.6：桌面悬浮客户端、聊天界面与角色动画；
- NestJS：会话管理、业务接口与 Skill 调度；
- FastAPI：大语言模型适配与 AI 对话服务；
- SQLite：本地会话和消息持久化。

当前版本已实现 AI 聊天闭环、`idle / replying / happy` 三种宠物动作，以及 `weather.current` 实时天气 Skill。

## 已实现功能

- 透明、无边框、置顶的原生桌面宠物窗口；
- 桌宠拖拽、单击互动、右键功能菜单和回复气泡；
- 本地聊天会话创建、消息保存和历史会话恢复；
- 对接 Ollama 或 OpenAI-compatible 大语言模型；
- 根据对话状态自动切换待机、回复中和开心动画；
- 城市搜索与实时天气摘要；
- SQLite 本地数据存储；
- 一键启动 Godot、NestJS 和 FastAPI。

## 本地准备

运行环境：

- Godot 4.6
- Node.js 22.5+（建议使用 Node.js 26）
- Python 3.11+
- 可用的 Ollama 模型或 OpenAI-compatible 模型接口

安装依赖：

```bash
cd ai-service
python3 -m venv .venv
.venv/bin/pip install -r requirements.txt
cp .env.example .env

cd ../server
npm install
cp .env.example .env
```

如果只想查看桌宠窗口、拖拽和动画效果，可以跳过 `.env` 配置直接启动。需要体验 AI 聊天时，再编辑 `ai-service/.env`：

- 本地 Ollama：设置 `AI_CHAT_PROVIDER=ollama` 和已安装的模型名；
- 兼容接口：设置 `AI_CHAT_PROVIDER=openai_compatible`、接口地址、模型名和密钥。

天气查询需要在 `server/.env` 中填写和风天气的 `QWEATHER_API_KEY`、`QWEATHER_API_HOST` 和 `QWEATHER_GEO_API_HOST`。真实密钥仅保存在本地 `.env` 中，请勿提交。

## 启动

在 Midas2 仓库根目录执行：

```bash
./start-local.sh
```

启动脚本会自动完成 Godot 动画资源导入，并依次拉起以下本机服务：

- FastAPI：`127.0.0.1:8000`
- NestJS：`127.0.0.1:3000`
- Godot：桌面悬浮客户端

SQLite 数据文件保存在 `server/.data/midas2.sqlite`。关闭 Godot 后，启动脚本会自动停止本次拉起的两个本地服务。

首次运行需要导入 306 张动画帧，可能需要等待几十秒；导入完成后，后续启动速度会明显提升。

## 桌宠操作

- 左键单击宠物：播放开心动作；
- 左键拖动宠物：移动桌面位置；
- 右键单击宠物：打开聊天、天气和动作菜单；
- 点击回复气泡：展开聊天面板。

## 运行流程

1. Godot 创建或恢复本地聊天会话；
2. 用户发送消息，宠物进入 `replying` 状态；
3. NestJS 将消息写入 SQLite，并请求 FastAPI；
4. FastAPI 调用已配置的大语言模型；
5. 模型回复返回客户端，宠物切换为 `happy`，随后回到 `idle`；
6. 用户可通过天气面板调用 `weather.current` Skill 获取实时天气。

聊天会携带当前会话最近 8 条消息作为上下文，在兼顾对话连贯性的同时控制模型调用开销。

## 后续规划

- 增加流式回复、生成取消与失败重试；
- 完善会话列表、重命名与删除管理；
- 增加可视化模型配置页面；
- 丰富天气图标、预报信息与定位能力；
- 扩展日程提醒、文件整理等实用 Skill；
- 增加更多角色动作和智能动作调度；
- 完善自动化测试、异常恢复与跨平台发布流程。

中期审核材料见 [`docs/中期检查项目文档.md`](docs/中期检查项目文档.md)。
