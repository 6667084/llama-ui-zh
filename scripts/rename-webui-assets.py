#!/usr/bin/env python3
"""将自建 llama-ui 产物中的哈希资产名对齐 llama-server 内嵌版名单。

背景：llama-server 启用 --api-key-file 时，鉴权白名单只放行编译期内嵌
UI 的资产路径（按精确文件名字符串匹配，见 server-http.cpp 的
get_public_endpoints）。--path 目录中内容有改动、哈希名变化的文件
（bundle.<hash>.js）不在白名单，浏览器加载会 401，界面白屏。

解法：白名单只看文件名不看内容——把自建 bundle 重命名为内嵌版同名文件，
并同步替换 index.html / sw.js 中的引用。未改动的文件（CSS、字体、图标）
哈希不变、天然同名，无需处理。PWA service worker 因此可正常注册与更新。

内嵌版文件名获取：临时起一个不带 --path 的 llama-server（任意端口），
    curl --compressed -H 'Accept-Encoding: gzip' http://127.0.0.1:<port>/
    从返回的 index.html 提取 bundle.*.js 名（scripts/deploy.sh 已自动完成）。

用法:
  rename-webui-assets.py <dist_dir> <embedded_bundle_js_name>   # 如 bundle.DTl4vBWL.js
"""
import re
import sys
from pathlib import Path


def main() -> None:
    dist = Path(sys.argv[1])
    embed_js = sys.argv[2].strip()
    if not embed_js.startswith("bundle.") or not embed_js.endswith(".js"):
        print(f"ERROR: 非法的嵌入版 bundle 名: {embed_js}", file=sys.stderr)
        sys.exit(1)

    our_js = sorted(dist.glob("_app/immutable/bundle.*.js"))
    if len(our_js) != 1:
        print(f"ERROR: 期望恰好 1 个 bundle js，找到 {len(our_js)}", file=sys.stderr)
        sys.exit(1)
    our_js = our_js[0]

    renamed = []
    if our_js.name != embed_js:
        target = our_js.with_name(embed_js)
        if target.exists():
            target.unlink()
        our_js.rename(target)
        renamed.append(f"{our_js.name} -> {embed_js}")
        old_name, new_name = our_js.name, embed_js

        for f in [dist / "index.html", dist / "sw.js"]:
            if f.exists():
                text = f.read_text(encoding="utf-8")
                if old_name in text:
                    f.write_text(text.replace(old_name, new_name), encoding="utf-8")
                    print(f"已更新引用: {f.name}")

    print(f"完成: {len(renamed)} 个重命名 ({'; '.join(renamed) if renamed else '无需重命名'})")


if __name__ == "__main__":
    main()
