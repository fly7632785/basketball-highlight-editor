# BHE 官网

官网提供中文首页和英文版本。首次访问时会根据浏览器语言选择落地页：中文浏览器进入中文页，其他语言进入英文页；用户手动切换后会记住选择。

- 中文：`/`
- English：`/en/`

`bhe.jafir.top` 的静态官网。纯 HTML/CSS/JS，无构建步骤。

## 目录

```text
website/
  index.html          页面
  en/index.html       English page
  language.js         记录手动语言偏好与 Star 提示（自动跳转位于首页 head）
  styles.css          样式（深色首尾 + 浅色中段）
  app-d024.js          中文下载链接渲染 + 滚动进场
  favicon.svg
  robots.txt          搜索引擎抓取规则
  sitemap.xml         网站地图
  assets/             截图与演示封面（已压缩）
  nginx/              服务器 nginx 站点配置
```

## 本地预览

```bash
python3 -m http.server 8765 --directory website
# 打开 http://localhost:8765
```

## 部署（Oracle 服务器 / nginx）

```bash
scripts/deploy_website.sh
```

脚本做三件事：rsync `website/`（不含 nginx/）到服务器 `/data/web/bhe`、安装
`bhe.jafir.top.conf` 到 `/etc/nginx/conf.d/`、`nginx -t` 后 reload。
可用 `BHE_SERVER` / `BHE_SSH_KEY` 覆盖目标。

服务器侧一次性的前置（已配置，备查）：证书用现有 `/etc/nginx/ssl/cf.pem`
（Cloudflare origin 证书，域名需开启橙云代理）。

## DNS（Cloudflare，一次性）

`bhe` A 记录 → `161.153.44.64`，开启橙云代理。生效后
`https://bhe.jafir.top` 即可访问。

## 安装包分发

中文首页使用 `app-d024.js` 渲染下载按钮。当前桌面端与
Android 均为 `v0.1.19`。四个平台都使用以下固定别名，不在官网服务器存放安装包：

| 平台 | 固定下载地址 |
| --- | --- |
| macOS Apple 芯片 | `https://dl.envsystem.top/BHE-macos-arm64-latest.dmg` |
| macOS Intel | `https://dl.envsystem.top/BHE-macos-x86_64-latest.dmg` |
| Windows x64 | `https://dl.envsystem.top/BHE-windows-x64-latest.zip` |
| Android arm64-v8a | `https://dl.envsystem.top/BHE-android-arm64-v8a-latest.apk` |

GitHub Releases 是备用下载入口，同时提供版本记录与 `.sha256` 校验文件。
Android 目前是侧载测试包，发布补丁后固定别名仍保持不变。
发布新版时核对固定别名对应的文件，并同步更新 `app-d024.js`、首页下载区及本说明的版本文字。

英文 `/en/` 是 iPhone 与 Mac 的 App Store 入口，使用 `en/app.js`，
商店按钮保持 `https://apps.apple.com/app/id6830979546`。商店版与开源版分开发行，
不从开源版本号推断商店版本。中英文页面共用站点目录、语言偏好与隐私页，更新时一并保留。

新版中文功能配图位于 `assets/desktop-0119/`（v0.1.19 脱敏真界面截图，含审片、三列投篮人整理、导入 90° 旋转、首页项目详情、竖屏导出预览与比赛数据）与 `assets/mobile-0118/`，
使用压缩 WebP；页面上的旧版操作视频保留明确的旧界面说明。

## SEO

`index.html` 已包含中文产品标题与描述、Canonical、Open Graph 分享信息、JSON-LD
结构化数据和中英文搜索关键词；`robots.txt` 与 `sitemap.xml` 用于帮助百度和 Google
发现官网。搜索引擎收录需要站点上线并由站长平台抓取，不能仅靠页面标签保证排名。

手动补传时可以运行 `scripts/upload_release_assets_oss.sh <tag>`，脚本也会同时更新固定下载别名。

## 设计说明

- 视觉语言与产品审核工作台同构：深色面板 + 琥珀橙，橙色在产品里
  表示"候选片段"，官网中沿用于候选时间轴（hero 签名元素）、kicker 和 CTA；
- `prefers-reduced-motion` 下动画全部静止；滚动进场不依赖
  IntersectionObserver（同步 scroll + clientHeight 兜底）；
- 中文首页和英文版本延续同一视觉风格，分别使用各自的配图与入口脚本；两种语言均无外部字体/脚本依赖。
