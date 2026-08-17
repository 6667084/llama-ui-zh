# llama-ui-zh

> [English](README.en.md) | 简体中文

**llama.cpp 内置 WebUI（llama-ui）的非官方简体中文汉化包** —— 一个补丁 + 一键部署脚本，让你本地 `llama-server` 的聊天界面变成简体中文，无需重编 llama.cpp。

![主界面](docs/screenshots/main.png)

## 这是什么

llama.cpp 从 b104xx 起内置了全新的 SvelteKit WebUI（源码位于仓库 `tools/ui/`，官方称 **llama-ui**），但**官方没有提供任何多语言/中文支持**（上游 [i18n 提案 #19032](https://github.com/ggml-org/llama.cpp/discussions/19032) 讨论已久、尚未实施）。本项目通过：

1. **一个 git 补丁**（约 750 条用户可见文案、145+ 文件）将界面文本替换为简体中文；
2. **一个部署脚本**把补丁后的 UI 构建出来，交给 `llama-server --path` 提供服务——完全不动 llama.cpp 二进制，`brew upgrade` 照常升级。

### 汉化覆盖范围

| 区域 | 内容 |
|---|---|
| 聊天界面 | 欢迎语、输入框、发送/停止/重新生成/继续、分叉、拖放上传、粘贴转附件、上下文用量仪表 |
| 消息渲染 | 助手/用户/系统消息操作、思考（reasoning）块、统计徽章（token 数、t/s、耗时）、全部 12 种内置工具调用卡片 |
| 侧边栏 | 新对话、搜索、对话列表（置顶/重命名/导出/多选/批量删除）、MCP 服务器、设置入口 |
| 设置 | 全部 8 个分区（通用/智能体/开发者/显示/采样/惩罚/工具/导入导出）的 label 与帮助文案 |
| 对话框 | 重命名、删除确认、模型信息、导出/导入、各类错误提示 |
| 模型选择 | 已加载/可用模型、收藏、加载/卸载、模型切换 |
| 服务端状态 | 加载/错误/重连页、API 密钥登录卡片 |

技术术语按惯例保留英文（token、Temperature、Top P、MCP、JSON 等）；参与代码相等比较的字符串（如 `SYSTEM_MESSAGE_PLACEHOLDER`）不翻译以免破坏数据兼容。

<details open>
<summary><b>更多截图</b></summary>

| 对话与思考过程 | 模型选择器 | 设置 |
|:---:|:---:|:---:|
| ![对话](docs/screenshots/conversation.png) | ![模型选择](docs/screenshots/model-picker.png) | ![设置](docs/screenshots/settings.png) |

</details>

## 快速开始

要求：已安装并运行 `llama-server`（b10450 系版本）；Node.js ≥ 20 与 npm；Python 3；`rsync`。大陆网络克隆 GitHub 需要代理（脚本默认读 `http://127.0.0.1:1666`，用 `PROXY=` 覆盖）。

```bash
git clone https://github.com/<你的账号>/llama-ui-zh.git
cd llama-ui-zh
./scripts/deploy.sh            # 默认基于上游 b10450
```

脚本会自动完成：克隆上游 → 应用补丁 → `npm ci && npm run build` → 探测内嵌资产名 → 资产名对齐 → 部署到 `~/llama-ui-zh-dist`（`DEPLOY_DIR=` 可改）。

然后给 `llama-server` 加一个参数并重启：

```bash
llama-server --host 127.0.0.1 --port 8080 --path ~/llama-ui-zh-dist ...其他参数
```

浏览器打开 `http://127.0.0.1:8080/`：

- 配置了 `--api-key` 的，在"服务器连接错误"卡片中粘贴密钥（浏览器会记住）；
- 之前访问过英文版的，**强制刷新一次（⌘⇧R / Ctrl+Shift+R）** 让 service worker 缓存更新。

## 工作原理（三个关键点）

### 1. `--path` 替换内置 UI

`llama-server --path <dir>` 会从目录提供静态文件并**完全取代**内嵌 UI（注意：目录里必须有一份完整的 llama-ui 构建产物，否则首页 404）。llama-ui 使用 hash 路由（`#/settings/...`），静态目录模式下深链接无 404 问题。

### 2. `--api-key-file` 的白名单陷阱（本项目最重要的坑）

llama-server 配置 API Key 时，鉴权中间件只放行两类请求：公开端点（`/health`、`/v1/models` 等）和**编译期内嵌 UI 的资产路径集合**（`server-http.cpp` 中 `get_public_endpoints`，按精确文件名匹配）。

后果：`--path` 目录中**内容被修改过、哈希文件名变化**的文件（典型如 `bundle.<hash>.js`——汉化必然改变其内容）**不在白名单**，浏览器加载会得到 401，界面白屏；而未修改的文件（CSS、字体、图标）哈希不变、恰好同名而放行——这让问题看起来"随机"，非常难排查。

解法（`scripts/rename-webui-assets.py`）：白名单只比对文件名字符串、不校验内容——把汉化后的 bundle **重命名为内嵌版同名文件**（例如 b10450 的 `bundle.DTl4vBWL.js`），并同步替换 `index.html` / `sw.js` 中的引用。整站（含 PWA service worker）即可正常访问。`deploy.sh` 会临时起一个无 `--path` 的 llama-server 自动探测当前二进制的内嵌资产名，因此 **llama.cpp 升级后重跑一次 deploy 即可自动适配**。

### 3. PWA service worker 缓存

llama-ui 是 PWA，旧英文版的 service worker 会缓存旧资源。部署汉化版后浏览器需强刷一次；新 sw.js 正常加载后，之后的更新会自动提示。

## llama.cpp 升级后如何同步

```bash
LLAMA_TAG=b<新版本号> ./scripts/deploy.sh
```

- 补丁基于 b10450；跨小版本通常可以干净应用，若 `git apply --check` 失败，按提示手工处理（或在上游 `tools/ui` 里 `git apply --3way`）。
- UI 与后端 API 会各自演进；升级 llama.cpp 后**建议尽快重跑 deploy**，避免旧 UI 调新 API 出现异常。
- 上游新增的文案会是英文——欢迎把新翻译提交 PR 回本仓库。

## 已知限制

- 测试基线：llama.cpp **b10450**（Homebrew, macOS arm64）。其他版本/平台理论上可用，未逐一验证。
- `--path` 模式下无 gzip 预压缩（内嵌模式有），bundle 约 8.8 MB，本地/局域网访问无感，公网慢链路首屏会慢。
- PWA "安装应用"场景未验证（manifest 内容有汉化，图标资源原样保留）。
- 部分深度技术文案（如开发者分区少量说明）保留英文术语，遵循"术语不译"惯例。

## 目录结构

```
├── README.md / README.en.md        中英文说明
├── LICENSE                          MIT（含上游 llama.cpp 声明）
├── patches/
│   └── 0001-zh-CN-translate-llama-ui-b10450.patch   全部汉化 diff
├── scripts/
│   ├── deploy.sh                    一键部署（clone→patch→build→rename→deploy）
│   └── rename-webui-assets.py       资产名对齐（API Key 白名单解法，可独立使用）
└── docs/screenshots/                界面截图
```

## 致谢

- [ggml-org/llama.cpp](https://github.com/ggml-org/llama.cpp) 及其内置 llama-ui 的开发者
- 上游 i18n 讨论 [#19032](https://github.com/ggml-org/llama.cpp/discussions/19032)（期待官方原生多语言落地的那天，本仓库即可功成身退）

## 许可

MIT。汉化补丁派生自 llama.cpp（MIT）的 `tools/ui` 源码字符串，详见 [LICENSE](LICENSE)。
