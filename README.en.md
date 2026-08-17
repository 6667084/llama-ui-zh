# llama-ui-zh

> 简体中文 | **English**

**An unofficial Simplified Chinese localization of the Web UI built into llama.cpp (llama-ui)** — a patch plus a one-command deploy script that turns your local `llama-server` chat interface into Simplified Chinese, without recompiling llama.cpp.

![Main UI](docs/screenshots/main.png)

## What is this

Since the b104xx series, llama.cpp ships a brand-new SvelteKit web UI (source at `tools/ui/` in the upstream repo, officially called **llama-ui**), but it is **English-only** — the official i18n effort ([discussion #19032](https://github.com/ggml-org/llama.cpp/discussions/19032)) has been discussed for months and has not landed. This project provides:

1. **A git patch** (~750 user-facing strings across 145+ files) that translates the interface into Simplified Chinese;
2. **A deploy script** that builds the patched UI and serves it via `llama-server --path` — llama.cpp binaries stay untouched, so `brew upgrade` keeps working as usual.

### Coverage

| Area | Contents |
|---|---|
| Chat | Greeting, composer, send/stop/regenerate/continue, forking, drag-and-drop upload, paste-to-attachment, context gauge |
| Message rendering | Assistant/user/system message actions, reasoning blocks, stats badges (token counts, t/s, duration), all 12 built-in tool-call cards |
| Sidebar | New chat, search, conversation list (pin/rename/export/multi-select/bulk delete), MCP servers, settings |
| Settings | All 8 sections (General/Agentic/Developer/Display/Sampling/Penalties/Tools/Import-Export) — labels and help texts |
| Dialogs | Rename, delete confirmations, model info, export/import, error prompts |
| Model picker | Loaded/available models, favorites, load/unload |
| Server status | Loading/error/reconnect screens, API-key login card |

Technical terms stay in English by convention (token, Temperature, Top P, MCP, JSON, ...); strings compared by equality in code (e.g. `SYSTEM_MESSAGE_PLACEHOLDER`) are intentionally left untranslated to preserve data compatibility.

<details open>
<summary><b>More screenshots</b></summary>

| Chat with reasoning | Model picker | Settings |
|:---:|:---:|:---:|
| ![Conversation](docs/screenshots/conversation.png) | ![Model picker](docs/screenshots/model-picker.png) | ![Settings](docs/screenshots/settings.png) |

</details>

## Quick start

Requirements: a running `llama-server` (b10450-series); Node.js ≥ 20 with npm; Python 3; `rsync`. Cloning GitHub from mainland China needs a proxy (the script defaults to `http://127.0.0.1:1666`; override with `PROXY=`).

```bash
git clone https://github.com/<your-account>/llama-ui-zh.git
cd llama-ui-zh
./scripts/deploy.sh            # based on upstream b10450 by default
```

The script automatically: clones upstream → applies the patch → `npm ci && npm run build` → probes the embedded asset names → aligns asset names → deploys to `~/llama-ui-zh-dist` (override with `DEPLOY_DIR=`).

Then add one flag to `llama-server` and restart it:

```bash
llama-server --host 127.0.0.1 --port 8080 --path ~/llama-ui-zh-dist ...other flags
```

Open `http://127.0.0.1:8080/` in a browser:

- If `--api-key` is configured, paste the key into the "server connection error" card (the browser remembers it);
- If you visited the English UI before, **hard-refresh once (⌘⇧R / Ctrl+Shift+R)** so the service worker cache updates.

## How it works (three key points)

### 1. `--path` replaces the embedded UI

`llama-server --path <dir>` serves static files from the directory and **completely replaces** the embedded UI (the directory must contain a full llama-ui build, otherwise `/` returns 404). llama-ui uses hash routing (`#/settings/...`), so deep links work fine in static-directory mode.

### 2. The `--api-key-file` allowlist trap (the single most important gotcha)

When an API key is configured, llama-server's auth middleware only allows public endpoints (`/health`, `/v1/models`, ...) plus **the exact asset paths of the UI embedded at compile time** (`get_public_endpoints` in `server-http.cpp`, matched by exact filename).

Consequence: files in the `--path` directory whose **content changed and therefore whose hashed filename changed** (typically `bundle.<hash>.js` — localization necessarily changes it) are **not on the allowlist**; the browser gets a 401 and a blank page. Unmodified files (CSS, fonts, icons) keep their hash and happen to share names with the embedded ones, so they pass — which makes the failure look random and very hard to debug.

Solution (`scripts/rename-webui-assets.py`): the allowlist compares filename strings only, never content — **rename the localized bundle to the embedded build's filename** (e.g. `bundle.DTl4vBWL.js` for b10450) and rewrite the references in `index.html` / `sw.js`. The whole site (including the PWA service worker) then works. `deploy.sh` briefly starts a `--path`-less llama-server to probe the current binary's embedded asset names, so **re-running deploy after a llama.cpp upgrade adapts automatically**.

### 3. PWA service worker cache

llama-ui is a PWA; the old English service worker caches old assets. Hard-refresh once after deploying the localized build; once the new sw.js loads normally, later updates are picked up automatically.

## Syncing after a llama.cpp upgrade

```bash
LLAMA_TAG=b<new-tag> ./scripts/deploy.sh
```

- The patch is based on b10450; nearby versions usually apply cleanly. If `git apply --check` fails, resolve manually (or `git apply --3way` inside upstream `tools/ui`).
- The UI and backend APIs evolve independently; re-run deploy soon after upgrading llama.cpp to avoid old-UI/new-API mismatches.
- Newly added upstream strings will be English — PRs with new translations are welcome.

## Known limitations

- Tested against llama.cpp **b10450** (Homebrew, macOS arm64). Other versions/platforms are expected to work but are not individually verified.
- No gzip pre-compression in `--path` mode (embedded mode has it); the bundle is ~8.8 MB — negligible on localhost/LAN, slower on first load over WAN.
- PWA "install app" flow not verified (manifest strings are translated; icon assets unchanged).
- A few deeply technical texts (mostly in the Developer section) intentionally keep English terms.

## Repository layout

```
├── README.md / README.en.md        Chinese / English docs
├── LICENSE                          MIT (with upstream llama.cpp attribution)
├── patches/
│   └── 0001-zh-CN-translate-llama-ui-b10450.patch   the full localization diff
├── scripts/
│   ├── deploy.sh                    one-command deploy (clone→patch→build→rename→deploy)
│   └── rename-webui-assets.py       asset-name alignment (the API-key allowlist fix, usable standalone)
└── docs/screenshots/                screenshots
```

## Acknowledgements

- [ggml-org/llama.cpp](https://github.com/ggml-org/llama.cpp) and the developers of the built-in llama-ui
- Upstream i18n discussion [#19032](https://github.com/ggml-org/llama.cpp/discussions/19032) — once official localization lands, this repo can happily retire.

## License

MIT. The localization patch derives from llama.cpp (MIT) `tools/ui` source strings; see [LICENSE](LICENSE).
