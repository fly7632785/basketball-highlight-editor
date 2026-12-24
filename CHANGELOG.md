# 变更记录

格式参考 [Keep a Changelog](https://keepachangelog.com/en/1.1.0/)，版本遵循语义化版本约定。

## [0.1.19] - 2026-12-24

### Added

- 投篮人分组支持跨场常用名单：识别到的球员可一键存入常用名单，下场比赛自动补进，并自动补参考照；未命名的分组按上衣颜色自动命名；
- 整理页升级为三列大卡片，按比例放大预览，支持核对面板与特写放大；
- 审核页默认先播放进筐前后片段，可持久切换为观看完整片段；
- 桌面端支持在导入页手动顺时针旋转视频 90°，分析、审片、投篮人预览及横竖屏导出全链路方向与坐标自动对齐；
- 首页最近项目卡片新增菜单：项目详情、原视频重定位与安全清理缓存；
- 新增日语与繁体中文界面，中英日繁四语支持跟随系统与手动切换。

### Changed

- 改名支持直接在输入框输入，弹窗默认勾选前两张参考照；建名单默认只导出本场活跃球友；
- 「可能没进」片段审核后保留在下半区原位，不再跳位；
- 放开按人导出限制；引擎推理支持硬件加速并收窄范围、升级增量缓存。

### Fixed

- 修复手机端杜比视界/HDR 视频预览与导出过曝；
- 补充半场 45° 侧前方机位拍摄指南；原视频挪位重定位时校验指纹并弹窗确认，避免换错视频；
- 完成两轮桌面端交互体检收口：修复未命名分组按上衣颜色名导出的命名对齐、视频旋转后投篮人悬停循环预览方向对齐、首页最近项目进球数与项目详情口径对齐、导入/旋转后草稿保存冲突以及名单校验弹窗不再锁定整理工作台；
- 修复导出历史卡片在英文界面混入中文、跨名单主键冲突等一批界面与引擎问题。

#### English

##### Added

- Shooter grouping gains cross-game saved rosters: recognized players can be saved once and automatically joined in later games, with reference photos filled in; unnamed groups are named after their jersey color;
- The grouping page becomes a three-column card grid with larger previews, a verification panel, and close-up zoom;
- Review plays the moments just before and after the ball passes the rim by default, with a persistent switch to watch full clips;
- Desktop adds manual 90° clockwise video rotation on the import page, keeping orientation and coordinates aligned across analysis, review, shooter previews, and landscape/portrait export;
- The home screen's recent projects gain a menu with project details, source-video relocation, and safe cache cleanup;
- Japanese and Traditional Chinese interfaces join the app, with all four languages following the system or a manual choice.

##### Changed

- Renaming types directly in the field with the first two reference photos preselected; building a roster exports only players active in the current game;
- Reviewed "likely missed" clips keep their place in the lower half of the list instead of jumping;
- Per-player export is no longer restricted; engine inference gains hardware acceleration with narrowed ranges and upgraded incremental caching.

##### Fixed

- Fixed over-exposed Dolby Vision/HDR preview and export on mobile;
- Added a half-court 45° filming guide; relocating a moved source video now verifies its fingerprint with confirmation dialogs so the wrong video cannot be linked;
- Completed two rounds of desktop UX audit fixes: aligned jersey-color export naming for unnamed groups, aligned rotated shooter hover-loop previews, matched home-screen recent-project goal counts with project details, resolved draft-save conflicts after rotation, and prevented roster validation dialogs from locking the grouping workspace;
- Fixed Chinese text leaking into export history cards in the English interface, cross-roster key conflicts, and a batch of other UI and engine issues.

## [0.1.17] - 2026-11-28

### Fixed

- 修复部分 Windows 电脑选择文件时闪退的问题，安装包已随附所需的微软 Visual C++ 运行库。
- 修复桌面端合并导出时片段衔接处出现的短暂停顿。
- 桌面端合并不同帧率的片段时，使用源片段中的最高帧率档位。
- 修复 Android 合并导出时，含 B 帧的视频在剪点附近出现的画面缺失和衔接不顺。
- iPhone 竖屏导出跟随源视频帧率，最高每秒 60 帧。
- 修复画面中有多个篮球时，竖屏导出镜头跟错球的问题。

#### English

##### Fixed

- Fixed a crash when choosing files on some Windows PCs. The download now includes the required Microsoft Visual C++ runtime.
- Fixed brief pauses between clips in merged exports on desktop.
- Desktop exports that merge clips with different frame rates now use the highest source frame-rate tier.
- Fixed missing frames and choppy joins near cut points in merged Android exports of videos containing B-frames.
- Portrait exports on iPhone now follow the source frame rate, up to 60 frames per second.
- Fixed portrait exports following the wrong ball when multiple basketballs are visible.

## [0.1.16] - 2026-11-25

### Added

- 新增「进球 / 疑似 / 排除」三档分级：分析完成后每个片段按篮筐复核结果自动分档，审核页用四个页签（进球、疑似、排除、全部）切换；档位悬停有说明；
- 「可能没进」折叠组：整段没看到球靠近篮筐、或没看到球穿过篮筐的疑似片段收在疑似页最底下的折叠组里，默认收起、想看再点开，避免漏掉真进球；
- 多标签：一个片段可以打多个球员标签，列表卡片固定高度、标签放不下一行时显示 +N；
- 导出页可按档位 + 球员标签组合筛选要导出的片段，可跳到审核页核对该组合后回来导出；
- 英文界面文案补齐（分档、审核依据、九步新手引导、导出页）。

### Changed

- 审核页改版：视频下方默认只显示「档位徽标 + 一句主要依据」，评分与信号收进「详情」浮层，展开状态会被记住；
- 打 ✓ / ✕ 后自动跳到下一条未审片段并播放，快捷键顺序审核会跳过未展开的折叠组；审完本页轻提示「本页已审完」；⌘Z 撤销回到上一条并恢复状态；
- 打开项目、分析完成、筛选变化、切换候选来源时不再自动播放，停在片段开头；点击其他候选、↓/↑/S 切换、回放等仍会播放；
- 「必进」改名为「进球」。

### Fixed

- 粗扫或精扫子进程原生崩溃后，用 CPU（普通处理器）重试失败阶段一次；
- 从首页最近项目打开项目、异步装入候选后不再自动开始播放；
- 修复 0.1.15 已发现问题：重新配置分析过的项目时，只有第一个分段的设置能调整、后面点了没反应（含步骤条只能往回点）；
- 重复的人工判定保留已有原因；粗扫已观察到的自动排除不再回到疑似；旧项目打开时在内存补算缺失的分档校准，缺校准不再整段判为疑似。

### Known trade-offs

- 「可能没进」折叠组默认收起，快速审核不会经过这些片段——需要核对这些片段时可以展开；
- 原生崩溃 CPU 回退只重试一次，连续两次失败仍会报错。

#### English

##### Added

- Three-tier review: clips are sorted into Goals / Uncertain / Excluded after analysis, with four tabs (Goals, Uncertain, Excluded, All) and hover explanations on the review screen;
- "Maybe missed" collapsible group: uncertain clips where the ball never came near the rim, or was never seen going through it, sit collapsed at the bottom of the Uncertain tab;
- Multiple player tags per clip, with fixed-height cards and a "+N" overflow;
- Export page can filter clips by tier and player tags, with a round trip to review the selection first;
- English interface copy completed (tiers, evidence, onboarding, export).

##### Changed

- Review screen redesign: below the video only a tier badge and one-line evidence show by default; scores and signals moved into a details overlay that remembers its state;
- After ✓ / ✕ the next unreviewed clip opens and plays automatically, skipping collapsed groups; ⌘Z goes back and restores the previous decision;
- Opening a project, finishing analysis, changing filters or clip source no longer auto-plays; clicking another clip, ↓/↑/S and replay still do;
- "Sure goals" renamed to "Goals".

##### Fixed

- If the coarse or fine scan process crashes, the app retries that stage once on CPU;
- Opening a project from Recent projects no longer auto-plays once candidates load asynchronously;
- Fixed in 0.1.15 issues: reconfiguring an analyzed project only let the first segment be adjusted, and step navigation was back-only;
- Repeated manual verdicts keep their existing reason; observed auto-exclusions stay excluded; legacy projects get missing calibration recomputed in memory instead of defaulting to Uncertain.

##### Known trade-offs

- The "maybe missed" group stays collapsed during quick review — expand it to check those clips;
- The CPU fallback retries once; two consecutive crashes still fail the analysis.

## [0.1.15] - 2026-11-15

### Fixed

- 改进英特尔 Mac 的分析兼容性，自动模式使用 CPU（普通处理器）；
- 改进小球与相邻出手的候选保留，证据不足时标为低可信，并按穿筐事件减少重复片段；
- 改善 Windows 打开导出目录和共享文件夹视频播放，改进慢盘等待与预览取消；
- 审核切换保留、排除、全部时选择最近片段，并滚动和定位到该片段；快速切到空筛选时不再越界；
- 保留 Windows.5 的导入设置保存、HDR（高动态范围视频）预览颜色、显卡出错重试及文件窗口恢复修复；离开导入页后打开或新建项目、退出应用也会等待待写草稿完成。

### Changed

- 统一项目和片段命名，改善 Mac 保存窗口的显示与找回。

### Known trade-offs

- 低可信片段仍需人工确认；普通处理器计算可能较慢；等待草稿保存超过两秒后继续操作时，最后一次修改仍可能丢失。

## [0.1.14-windows.5] - 2026-11-09

### Fixed

- 修复 Windows 导入页拖动篮筐框、分析范围时界面无响应：草稿保存改为停手 400ms 后写一次，同一时刻只有一个写入在途，拖动期间的新改动在写完后补一次；
- 多段项目「保存这一段」、切换步骤、「确认并开始分析」、丢弃草稿、更换视频、重新关联和切换分段都会先把待写草稿写完再继续，已经应用并清除的旧草稿不会被延迟的定时器写回；
- 草稿写入绑定当时的项目和视频，切换项目或更换视频后排队中的写入直接丢弃，不会写进新项目；
- 切换项目、关闭应用前会把草稿链尾写完再继续；导入页离页保存失败时弹出「配置草稿保存失败」提示，不再只写日志；
- 修复 Windows 预览/封面帧偏色发灰：HDR 源片按与导出相同的条件做 SDR 色调映射，切到非 HDR 视频时复位；
- 修复 Windows 显卡（DirectML）推理偶发报错直接让整次分析失败：非 CPU 后端出错时自动重建 CPU 会话重试一次，日志保留原始异常；
- 文件选择窗口的 90 秒恢复定时器改到平台线程，网络位置无响应时主界面也能恢复；COM 初始化失败时立即应答错误，不再让之后的选文件都报「对话框已打开」；
- 弹窗输入框中文输入法失效、文件选择窗口卡死这两项沿用 windows.4 的修复。

### Known trade-offs

- 切换项目或关闭应用时最多等 2 秒，超时按放行处理，极端情况下可能丢掉最后一次草稿改动（下一次正常改动会重新写入）；
- 输入法与文件对话框的 C++ 改动在 macOS 上无法编译验证，需 Windows 构建与真机验证；
- 显卡回退后走 CPU，比加速后端慢；CPU 也失败时仍然报错。

## [0.1.14-windows.4] - 2026-11-08

### Fixed

- 修复 Windows 弹窗输入框中文输入法失效的问题：窗口切到别的应用再切回来后，输入法组合输入会停止响应（候选框不出现、打字上不去），现在恢复焦点时会自动重建输入法上下文；
- 修复文件/文件夹选择窗口可能让整个应用卡死的问题（映射网络盘或网络位置无响应时）：选择窗口改在独立线程打开，卡住时主界面保持可操作，约 90 秒自动关闭卡住的窗口并恢复主界面，可换本地路径重试；选择窗口默认打开本地文件夹，不再自动枚举可能无响应的网络位置。

## [0.1.14-windows.2] - 2026-11-05

### Fixed

- 修复 Windows「检查更新」下载完成后一直提示「准备更新超时」的问题：升级助手改用能随本应用存活的正常子进程方式启动，并把助手的输出记录到升级文件夹，失败时能直接看到原因；
- Windows 升级前的安装目录检查不再被 Python 运行时自己生成的 `__pycache__` 字节码缓存挡住：这类机器生成的缓存会自动清理，打包清单里有、后来被清理掉的缓存条目也不再报错；普通文件或文件夹的多余、缺失仍然照常拦截升级。

## [0.1.14] - 2026-11-04

### Added

- 新手引导增加到 20 步，第一次用也能顺着走完导入、框区域、分析、审核和导出；审核页新增快捷键速查，按键不用再记；
- 检测区域引导拆成两步：先框「投篮分析区」（橙色框，判断进球），再框「篮网检测区」（白色框，减少误判），每一步都配了示例图，点「看示例」能看框得对大、太小、太大分别是什么样；
- 桌面播放器新增音量和静音控制：按 `M` 静音／取消静音，按 `-` 和 `=` 调小调大，音量会被记住，下次打开还是上次的大小；
- 安卓新增「关于」页，能看到当前版本号和分析引擎版本，反馈入口也在里面；
- 桌面运行日志记录更完整（播放器、导出、项目状态），反馈时能带上更清楚的排查线索。

### Changed

- 打开已有项目进审核页时，如果分析引擎正忙，会自己等一会儿再取预览，不再一进去就弹「项目正忙」的错误；等待期间界面显示加载中。
- 安卓上，杜比视界（手机拍的 HDR 视频）合并导出后会按普通 HDR 输出：画面和声音正常，但杜比视界的动态元数据会丢失。

### Fixed

- 修复 Windows 上点导出后界面卡住不动的问题；导出过程中界面保持可操作，进度照常刷新；
- 修复混合帧率视频（同一项目里 30fps 和 60fps 混在一起）导出后时长或画面不对的问题；
- 修复安卓上杜比视界视频合并导出时报「合并结果视频样本不完整」、成品被删掉的问题：这类视频在系统里会被识别成两条视频轨，现在只保留其中一条，成品能正常播放；
- 修复打开项目后预览偶尔加载不出来、或者要等很久才显示的问题；
- 安卓选文件时，如果系统文件窗口还没关，点第二次会提示稍等几秒再试，不再直接报错。

## [0.1.13] - 2026-10-28

### Added

- 桌面不加进球效果时，合并导出会自动合并同一视频中重叠的片段；审核列表显示「已调整」和「重叠」标记，便于检查片段范围；
- Windows 分析前检查引擎运行环境，遇到明确的运行库启动错误时提前提示解决方向，不必等代理视频处理完成才发现；
- 桌面端诊断信息记录更多运行环境和失败线索；安卓新增「反馈与诊断」入口、诊断信息复制和更清楚的错误提示，方便反馈和排查；
- 安卓审核支持撤销最近 20 步操作，批量调整可作为一步撤销；
- 安卓项目内球员标签支持重命名和删除，项目支持重命名；
- 安卓开始分析前可以选择球员分组、勾选出场名单；支持管理、编辑和排序分组，以及设置默认分组；已有项目名单只追加所选球员，不删除或重排原名单；
- 安卓合并导出会合并同一视频中重叠或相接的片段，并提示合并后减少的片段数；
- 安卓分析或导出任务未确认停止时，提供诊断复制、再次尝试停止、检查状态和恢复指引；
- 桌面球员分组支持改名、增删和调整顺序，新建项目时可以选择分组中的球员；
- 从 0.1.13 起支持 macOS、Windows、Android 分别发布补丁，官网下载与 App 内检查更新使用本平台的新包和说明；跳过一个补丁不会屏蔽后续补丁。旧 App 仍可跨完整版本升级，同版本补丁识别需先更新到 0.1.13。
- 安卓新增「项目列表」：集中查看全部本机项目，可打开、重命名、删除，并可关闭当前项目回到空首页；分析或导出进行中不能关闭、切换或删除；
- 安卓导出页新增「输出方式」：每个片段原样导出、合并成一个视频、每个标签各合成一个视频（未标记片段单独成组），开始前显示将导出几个视频；按标签合成时部分完成也能保存、分享已完成的文件；
- 安卓导出页新增「比赛数据」：命中率估算、每人进球、进球时间分布；
- 安卓新增本机「导出历史」：记录每次导出的方式、完成数量和用时，默认显示最近 3 条，最多保留 50 条，不随项目包导出；
- 安卓导出前，如果还有保留片段没标标签，会提醒你返回审核或仍然导出；
- 平台补丁发布前验证已有更新清单签名，串行合并目标平台条目并防止倒序覆盖；Windows 补丁包保留旧客户端安装助手要求的基础版本，另记补丁身份。

### Changed

- 安卓审核页的撤销移入右上角「⋮」菜单，不再弹出底部提示条；保存失败仍会提示并可一键反馈。
- 安卓分析和导出同一时刻只允许一个重任务；切换项目后会等待之前尚未结束的导出完成清理。分别导出改为逐个处理，批量导出可能更慢，实际耗时待真机验证。

### Fixed

- 修复安卓第一次打开「设置检测区域」时视频画面一直转圈、切换区域后才出现的问题；
- 修复安卓导出带 iPhone 空间音频等视频时报 `Failed to add the track to the muxer`：分别导出和合并导出会跳过无法写入 MP4 的音轨，并在完成后提示部分音轨未保留；正常音轨继续保留，视频轨无法写入时会报错并说明格式；
- 修复安卓视频缓存被清理后项目无法播放：选入的视频保存到应用目录，旧项目会尝试迁移；原视频丢失或打不开时提示重新选择，找回后无需重启即可恢复预览；
- 修复安卓导入项目包的路径安全问题：校验项目 ID，拦截可能越出项目目录的路径，导入失败时保留已有项目文件；
- 修复安卓导出竖拍视频时方向丢失，导出画面保留原视频的显示方向；
- 修复安卓重新分析时原视频校验失败仍清掉已有审核结果；取消发生在新分析启动确认之前时，也保留旧候选和撤销记录；
- 修复安卓模型准备期间取消后分析仍可能迟到启动；原生分析首次进度等待最多 60 秒、取消回执等待最多 5 秒，无法确认任务停止时保留恢复入口；
- 安卓合并导出在完成文件检查后替换旧成品，失败或提交前取消时保留旧成品；成品已提交后收到取消仍按成功处理；
- 修复安卓视频不可用时预览一直转圈、分析按钮仍可点击的问题；统一视频找回提示并调整按钮对齐和间距；
- 修复安卓区域编辑器遇到视频初始化或定位失败时卡住的问题，提供明确提示；
- 修复分析失败时界面只显示一两个字母（如 `scan_video.py 执行失败: eo`）：错误输出原来从末尾 1200 个字符处硬切，第一行常常只剩半个词，而界面只显示第一行；现在第一行显示错误输出的最后一行（异常通常在那里），完整输出跟在后面，复制诊断信息时也一并带上；
- 修复多段视频项目导入分析后审核页「原视频」开关点了没反应：切换判断不再依赖导入页静帧，改用当前段实际播放源，切到原视频后可整段拖动时间轴、补漏候选；
- 修复部分 macOS 视频含有无法识别的音轨时，普通导出报 `no decoder found for: none`（FFmpeg 退出码 234）：普通导出与慢动作导出统一遵循音轨检测结果，无可用音轨时仅导出画面，正常音轨继续保留；覆盖分段、合并及手动片段导出。
- macOS 平台热修复包的应用内版本号使用 `+macos.N` 构建标记，确保后续检查更新仍能比较版本；发布标签和安装包文件名继续使用 `-macos.N`。

## [0.1.12-windows.1] - 2026-10-26

### Added

- Windows 增加「安装并重启」：校验安装包和程序文件清单，等待应用与引擎退出后替换，安装失败时尝试回退，并保留最近一次旧版本；首次安装此修复包仍需手动下载替换。
- 包含最新球员分组编辑、默认分组及新建项目时的名单选择功能。

### Fixed

- 普通导出遵循音轨检测结果，跳过无法识别的音轨，正常音轨继续保留。
- Windows 热修复包的应用内版本号使用 `+windows.N` 构建标记，确保后续检查更新仍能比较版本；发布标签、文件清单版本和安装包文件名保留 `-windows.N`。
- Windows 打包前运行既有更新助手安全、替换和大规模文件清单回归检查。

## [0.1.12-macos.2] - 2026-10-26

### Fixed

- 修复部分 macOS 视频含有无法识别的音轨时，普通导出报 `no decoder found for: none`（FFmpeg 退出码 234）：普通导出与慢动作导出统一遵循音轨检测结果，无可用音轨时仅导出画面，正常音轨继续保留；覆盖分段、合并及手动片段导出。
- macOS 平台热修复包的应用内版本号使用 `+macos.N` 构建标记，确保后续检查更新仍能比较版本；发布标签和安装包文件名继续使用 `-macos.N`。
- 本次基于 v0.1.12，仅发布 macOS Apple Silicon 和 Intel 安装包。

## [0.1.12] - 2026-10-26

### Added

- 导出可选进球效果：不加效果、临门慢动作（进球前 1 秒到进球后 0.3 秒放慢一半，片段多约 1.3 秒）、慢放特写回放（片段后接一段按球路取景、放慢一半的进球回放）；导出页说明各自的时长变化，手动添加的片段原样导出；
- 导出页显示比赛数据：审核结果、命中率估算（保留的进球 ÷ 全部疑似片段）、每人进球数和每 10 分钟进球分布；
- 导出时可以按标签各合成一个视频，文件名用标签名；
- 审核增加 0.5／0.75 倍速和 Shift+←／→ 0.1 秒精细快进，第 10–19 位球员用 Q–P 打标签，` 键排除，球员菜单随人数变高；
- 项目可以重命名，首页新增项目信息面板（创建时间、段数、候选数、进球数、存储位置）；
- Windows 桌面端可用显卡识别（ONNX Runtime DirectML，随包带动态 batch 模型），分析结果显示实际使用的推理后端；
- 文件找不到、没有权限、磁盘满时给出明确提示；其它异常写入运行日志并附调用栈，建项目失败时记下各级目录的状态；

### Changed

- 默认片段范围改为进球前 3 秒、后 1 秒（引擎、桌面、手机共用）；
- 球员按添加顺序排列，新加球员不再打乱已有的标签快捷键；
- 桌面端分析算法版本升到 `python-v2.15-crop-scale-clamp`：已有项目重新分析会重新跑一遍，不复用旧缓存，人工审核结果保留；
- 粗扫与精扫不再把裁切图放大后再交给模型：裁切长边已达到模型输入尺寸时，放大只会被下一步缩回，现在按裁切尺寸把放大倍率钳制到「刚好够用」，坐标回映射同步改用实际倍率；6 分钟 1080p 素材粗扫从 41 秒降到 32.5 秒、精扫从 49.3 秒降到 33.5 秒，24 个候选全部保留、检测框平均重合度 0.996、精扫判定一致，基准见 `docs/benchmarks/CROP_SCALE_BENCHMARK_20261025.md`；
- macOS 桌面端识别改走 ONNX Runtime 的 CoreML（Metal）后端：同一份模型另外导出一份静态 640×640 ONNX，检测交给 CoreML 执行，torch 与 `.pt` 仍保留做 Metal/CPU 回退，Windows 与移动端不变；6 分钟 1080p 素材粗扫从 35.9 秒降到 23.1 秒、精扫从 34.9 秒降到 27.9 秒、篮筐复核从 28.3 秒降到 18.1 秒，三段合计 99.2 秒降到 69.2 秒（−30%），24 个候选、精扫判定与复核结论逐条一致、检测框平均重合度 0.9999；只在 Apple Silicon 上启用，没装加速包或缺静态模型时自动回落，基准见 `docs/benchmarks/COREML_BACKEND_BENCHMARK_20261025.md`；

### Fixed

- 修复安卓正式包没有联网权限，App 里检查更新连不上更新服务器：从 v0.1.12 起安卓才能用 App 内更新，装着 v0.1.11 的用户需要手动下载安装这一次，发版时增加了对 APK 联网权限的检查；
- 修复 Windows 上手机竖拍视频在分析范围、检测区域和审核页画面左右重复、带绿边、方向不对，以及 iPhone 拍的视频头下脚上（#8）：Windows 播放器的软件渲染不处理视频的旋转信息，现在按原始方向输出，再在界面里转正；
- 修复导出时保存名不写扩展名、或保存路径是符号链接时，可能覆盖并删掉原视频：补全扩展名后再检查，与原视频冲突直接拦下；
- 修复 Windows 随包 FFmpeg 不含 `libx264` 时，硬件编码器都不可用的电脑上导出回退中断、走不到 MPEG-4；
- 修复部分 Windows 电脑 torch 加载失败（WinError 1114）时无法分析：改用 ONNX Runtime 在 CPU 上识别，结果与原路径一致；
- 修复部分 Windows 电脑在「视频」文件夹里建不了项目（WinError 2）：自动改存到 `%LOCALAPPDATA%\BHE\Projects` 并提示保存位置；
- 修复 Windows 显卡（DirectML）识别时输入补边方式与原路径不同，检测结果有偏差；
- 修复视频横竖方向：按显示旋转存尺寸，已有项目打开时自动修正，方向被修正时提示重新确认篮筐和候选；
- 修复精修阶段篮筐区域超出画面时空图导致分析失败；
- 修复进入检测区域时标记画面不是分析范围的起点；
- 修复审核页源视频被移动或删除时静默播放失败，改为提示到导入页重新定位；
- 修复导出日志的视频段数总是显示 1；
- 修复安卓更新包下载地址：OSS 默认域名不允许下载 APK，改用自定义域名；
- macOS 上 CoreML 静态模型损坏或会话建不起来时，自动退回 Metal（mps），不再让分析失败或变慢；
- 修复导出的文件名没写 `.mp4` 时必然失败：临时文件不再以 `.part` 结尾，并显式指定封装格式；导出开始前先检查保存位置，路径或权限有问题直接提示，不用等六个编码器把同一个 muxer 错误各报一遍（#8）；
- 修复导出失败时把封装格式、路径这类错误当成编码器不可用，连续重试六个编码器、真实原因被最后一次尝试淹没；FFmpeg 退出码按有符号显示（-22，而不是 4294967274）；
- 修复单段视频项目重新打开后审核页候选预览无法播放：审核播放源不再回退到导入页的 JPG 静帧，缺少审核视频时直接使用原视频；引擎在未指定 `video_id` 时也会为单段项目返回审核视频；

## [0.1.11] - 2026-10-23

### Added

- 桌面端和安卓检查更新：启动后每天自动检查一次，也可以手动检查（桌面端在「关于」，安卓在右上角更多菜单）；更新信息用发版私钥签名，App 校验通过才显示；安装包后台下载、断点续传，下载完校验 SHA-256；桌面端打开安装包手动替换，安卓交给系统安装器；正在分析或导出时提示等任务完成。从 v0.1.10 及更早版本升级需要手动下载这一次；
- 桌面端反馈窗口：一键复制诊断信息（版本、系统、最近的运行日志，用户目录和用户名会隐藏），可发到交流群、邮件或 GitHub；出错提示和分析失败时可以直接反馈；第一次分析完成或第一次出错时提示反馈入口在哪；
- 运行日志记录运行环境（系统、CPU、内存、FFmpeg 版本）、导入视频的参数、分析和导出的每个阶段与耗时、识别用的设备、失败时所在阶段与原因，以及导出时每个失败的编码器；

### Changed

- 安卓安装包改为每次用同一个证书签名，发版时核对签名指纹，以后可以直接覆盖安装升级。之前每个版本的签名都不同，已安装 v0.1.10 及更早版本的用户需要先在 App 里导出项目包，卸载后安装新版，再导入项目包；

### Fixed

- 修复多段视频项目在审核页无法播放：播放器误打开了导入页的篮筐截图，改为播放当前段的原视频；

## [0.1.10] - 2026-10-23

### Added

- 桌面端一个项目可以放同一场比赛的多段视频：新建时一次选择或拖入多个文件，按录制时间自动排序，也可以手动调整顺序、之后继续添加；连续录制的后续段沿用上一段的篮筐，自动识别把握不足的段先标为待确认；点「分析全部」按顺序排队分析，可暂停、继续，关闭后重新打开会接着排队；审核页按段显示和筛选候选，切换候选自动切换到对应视频；导出时所有段的片段合在一起，尺寸不同的片段缩放到同一画面，片段文件名带段号；
- 单独导出的片段文件名附带球员名（桌面端与移动端）；
- 球员分组：把一组球员名单保存下来，在其他项目里一键导入（桌面端与移动端）；
- 桌面端引擎运行日志写入固定目录（macOS `~/Library/Logs/BHE`，Windows `%LOCALAPPDATA%\BHE\logs`），超过 2MB 自动轮换，可在「关于」里打开日志目录，方便反馈问题时附上；

### Fixed

- 修复中文 Windows 上分析卡在 1%：引擎读取子进程输出统一按 UTF-8 解码，不再因系统编码报错中断；
- 导出失败时提示把 FFmpeg 给出的原因放在最前面，不用再翻到错误信息末尾找；
- 修复源视频带 iPhone 空间音频（APAC）等无法解码的音轨时导出直接失败：片段只映射第一条音轨，FFmpeg 失败时把 stderr 尾部写入任务错误信息，界面不再只显示退出码；

## [0.1.9] - 2026-10-22

### Added

- Android 分析在骁龙 8 至尊版第五代上使用 NPU（高通 QNN HTP，随包带预编译模型）：单帧推理从约 35ms 降到 3–5ms，10 分钟视频分析从只用 CPU 时的约 12 分钟缩短到约 4.5 分钟；其他芯片使用 CPU，NPU 加载失败或分析中途出错时自动改用 CPU 重新分析；
- Android 标准分析增加篮筐逐帧复核，与桌面端使用同一套规则（Rust 实现）：确认没进的候选默认自动排除，没看清的标为“未确认”并保留；
- Android 精扫没能确认的快扫穿框也保留为候选并交给篮筐复核，与桌面端一致，复核确认没进的自动排除；
- Android 审核列表支持按保留／排除、复核结果和球员筛选，显示已审核进度和未审核标记；
- Android 片段范围编辑改为与桌面端相同的时间轴：播放头、进球时刻与原范围标记，范围内循环播放、预览结尾、设为开始／结束、±0.5／1 秒微调和快捷延长；
- Android 首页最近项目显示封面，取自第一个通过复核的保留片段；

### Changed

- Android CPU 推理改为 6 线程，画面缩放改用更快的实现，快扫跳过用不到的篮网运动计算：CPU 上每帧快扫从约 172ms 降到 64ms、精扫从约 108ms 降到 44ms；
- Android 安装包随包携带高通 QNN 运行库和预编译 NPU 模型，体积从约 33MB 增加到约 46MB；

### Fixed

- 修复 Android 机位在比赛中途偏移后漏掉后半段进球：精扫在每个候选片段里按看到的篮筐重新校准位置，篮筐偏离太远时不再用错位的篮网区域；篮筐复核按每个候选自己的篮筐位置裁剪。57 分钟样例里桌面端复核为进球的 57 个，手机从 44 个找回到 56 个；
- 修复自动识别篮筐时，背景里形似篮筐的窗户等与真篮筐被并成一组、框落在两者之间（桌面端与 Android）：每个检测按自身大小聚类，再放大裁剪逐组确认，只保留放大后仍能认出篮筐的那组；

## [0.1.8 及更早] - 2026-10-21

### Added

- 标准分析新增篮筐逐帧复核：候选前后 1 秒逐帧只裁篮筐周围检测，要求球从篮筐上方落下、穿过篮筐并从网底落出，确认没进的候选默认自动排除，人工审核结果不会被覆盖；审核页显示复核结论和自动排除标记；
- 网挡不住球的低机位细网视频按视频关闭“被网挡住”规则，改为检查球过筐后篮网是否被冲动，基准见 `docs/benchmarks/RIM_CHECK_BENCHMARK_20261020.md`；
- 首页支持把视频拖到新建项目卡片上直接新建项目，不支持的文件会给出提示；
- 首页最近项目和继续上次卡片显示项目封面，封面取自分析时已抽取的进球画面，列出项目时不额外调用 FFmpeg；
- 审核列表增加球员标签筛选和数量统计，可与保留／排除筛选叠加；
- 审核列表每行标出篮筐复核“通过／未确认”，并可按复核结果筛选，便于先过通过的、再重点看未确认的；
- 范围编辑增加播放头、进球时刻与原范围标记，片段在范围内循环播放、可预览结尾，支持 I / O 以当前位置设定起止、±0.5／1 秒微调、快捷延长，以及拖到边缘自动扩展时间轴；
- 审核时按数字键 1–9 为当前片段设置对应球员标签，0 清除标签；
- 增加中英文根 README、入门、FAQ、开发和发布入口；
- 增加文档任务索引、模型/数据授权说明、第三方 notices 和开源审计记录；
- 增加源码树公开前检查脚本；
- 增加模型、数据、标签和截图目录的本地使用说明。

### Changed

- 篮筐复核改为宁可多留：只有看到一颗下落的球从篮筐外穿过、从网侧出来、弹起、在挡得住球的网前掠过或篮网没动，或者精扫与复核都没看到球过筐、也没看到球落向篮筐时才自动排除；其余没通过的标为“未确认”并保持打勾。三个已审核视频上漏判从 47 个降到 0 个，需要审的候选比不复核少 44%，基准见 `docs/benchmarks/RIM_CHECK_RECALL_BENCHMARK_20261021.md`；
- 用 CPU 识别时（Windows）篮筐复核每次送 8 张图而不是 16 张：CPU 一次处理 16 张会慢约 5 倍，6 个候选的复核从 80 秒降到 27 秒，结果不变；
- Windows 生成代理视频时先用显卡解码（D3D11VA），显卡解码不可用时回退纯软件；
- Windows 导出依次尝试 NVIDIA、Intel、AMD 硬件编码和 Media Foundation 编码，都不可用时再回退 `libx264`、`libopenh264`、`mpeg4`；导出过程中后续片段直接使用第一个成功的编码器；
- 首页改为新建入口、继续上次项目卡片和带状态的最近项目网格；导入改为带摘要的步骤条与固定底栏，分析范围限制视频高度并支持 ±5 秒和设为当前，确认配置改为摘要加分析模式、片段长度步进器；导出改为设置与最近导出两栏，单一导出按钮配合输出方式卡片；
- 统一主题对比度：两套主题的文字色在主要背景上不低于 4.5:1，主按钮改用橙底专用文字色，球员配色随主题切换；最小字号调整为 11px；审核面板增加已审核进度和未审核标记；
- 将 macOS 打包说明合并到 `docs/RELEASE.md`；
- 将第三方许可证研究信息合并到 `docs/THIRD_PARTY_NOTICES.md`；
- 将单样本分析基准移动到 `docs/benchmarks/`，与用户运行文档分开；
- README 明确桌面端、Android 和 iOS 当前实现边界，不把移动端或二进制发布写成已完成；
- 移除审核列表的批量勾选模式，批量设置片段时长改为作用于当前筛选后的列表；
- 审核预览默认开启循环播放、默认关闭标注。

### Fixed

- 修复浅色主题下部分标题、数值和说明文字显示成白色看不清：主题补齐所有字号的文字颜色；
- 浅色主题主按钮改用与深色主题一致的亮橙色和深色文字，不再显得发暗；白底上的橙色文字仍用加深的橙色保证可读；
- 修复审核时切到原视频再切回候选预览后循环播放被关闭；
- 修复 Windows 上 1920×1440 等非 16:9 视频在分析范围、检测区域和片段范围预览里四周留黑边、检测框与画面对不上：软件渲染的画面比例可能不对，预览框按原视频比例显示并裁掉画面里的黑边；
- 修复快速滚动审核候选列表后，鼠标悬停行刚打开的提示框让整个窗口不再响应鼠标；
- 重试导出先完成视频、磁盘空间和可导出片段检查，通过后才结束旧任务，检查失败时旧任务仍可再次重试；
- 批量设置片段时长时跳过靠近视频结尾、无法放下新范围的片段，不再让整批失败，并在提示中说明跳过数量；
- 修复审核列表重排时，正在显示的提示框导致鼠标追踪异常、界面无响应：列表行不再使用全局 key 重新挂载；
- 修复审核／导出球员筛选在切换项目、删除标签和追加选择时的状态；导出重试保留原球员筛选，但使用当前审核结果与片段范围；
- 修复重复审核保存失败不能回滚、保存未完成时撤销目标错误，以及重新分析丢失同 ID 片段手动范围；
- 修复范围编辑直接应用丢失输入、超出初始时间窗口被截断和恢复默认不准确；打开范围弹窗前等待主预览暂停，错误提示支持中英文；
- 修复视频时长缺失时打开范围编辑崩溃、范围编辑期间后台预览自行恢复播放，以及 Cmd/Ctrl+C、Cmd/Ctrl+X 等系统组合键误触发保留／排除；
- 针对 Windows 审核后保存窗口弹出前卡住：离开视频页面暂停后台预览，打开原生导出对话框前等待预览暂停并完成一帧，阻止重复打开并在失败后允许重试；
- 范围选择按原视频比例显示完整画面，标签保存提示不再挤动审核列表；主界面统一保留／排除状态和筛选，保留内部人工确认记录；
- 修复审核缩略图提取阻塞球员标签保存及关闭项目：预览改为独立后台队列，标签按顺序保存并局部更新，关闭项目等待已提交修改完成；
- 修复审核视频铺满布局：解除外层尺寸限制并显式启用覆盖缩放，让视频和标注使用同一裁剪坐标空间；
- 修复 macOS 构建机制作 DMG 时偶发 `Resource busy`：关闭临时构建机索引、显式采用 HFS+，仅对资源占用有限重试，并验证镜像完整性；
- 修复 Windows 随包 FFmpeg 不含 `libx264` 时的片段导出与合并重新编码失败，依次尝试可用的 H.264 编码器和高质量 MPEG-4；
- 修复 Windows 引擎未直接查找运行时目录中 `ffmpeg.exe`、`ffprobe.exe` 的问题，打包前增加真实代理与导出检查；
- 更换返回 HTTP 410 的 macOS Intel FFmpeg 下载地址，并校验下载二进制的摘要、架构与可执行性；
- 移除两个视频制作脚本中的开发机绝对路径，支持通过环境变量指定素材与剪映草稿目录。

## 已知限制（当前）

- 当前不是包含 Python、FFmpeg、模型和原生 Runtime 的最终用户安装包；
- 模型权重、训练数据、真实比赛视频、截图和原生二进制仍需独立核验授权；
- macOS/Windows 分发、iOS 本地分析和移动端真机验收仍未完成；
- 篮筐复核在篮筐小于 30 像素的视频上跳过；远机位、小篮筐视频的打勾准确率约一半；有人进入篮网区域或球擦网时仍会误判为进球。
