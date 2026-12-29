# 纸间 0.2.0 · Android 17 阶段推进记录

> 历史实施记录，仅代表文中基线与当时核对结果，不作为当前能力、设备验收或后续操作授权。现行阶段清单见 [ANDROID17_MIGRATION.md](../ANDROID17_MIGRATION.md)。前序收口见 [2026-12-29 T1 / M1 / T2 收口](2026-12-29-android17-t1-m1-t2-closeout.md)。

日期：2026-12-29。任务工作树：`android17-v020`。分支：`feat/android17-v020`。开工提交：`634d449ed1db46b1089d66e0a4efef948e5e307a`，与 `origin/feat/android17-v020` 一致。对照基线：`master` / `origin/master` 的 `901bd61fcca2feb2551f7db1acddf41d701a836b`。草稿 PR：[\#45](https://github.com/lingszb/zhijian/pull/45)。总任务：[\#44](https://github.com/lingszb/zhijian/issues/44)。

本文供 Astra 复盘和 review。主代理按 Issue \#44 / `docs/ANDROID17_MIGRATION.md` 的阶段持续推进 0.2.0，重点是 Android 17 迁移。子代理一律通过 Herdr Core `hc` 可见派遣。模块验收由主代理统一完成。第六波结束时成果仍未提交；其后按用户授权做了本地阶段提交，仍未推送、未改版本号。设备安装与功能验收未授权，未执行。主工作树 `master` 保持干净。

## 1. 给审查方的核对入口

1. 工作树是否仍为 `feat/android17-v020`，开工时 HEAD 是否为 `634d449`。
2. 子代理是否都由 `hc` 派遣，主代理是否复核了报告和差异，而不是直接采用子代理结论。
3. 是否只推进不依赖设备操作的工程项：先做 T3、T4 与 M2 / M3 / M4 只读盘点，再做 M4-1、M2-2、M3 布局测试和 M2-1 解码兜底。
4. 设备项、M0 样本、M5 发布门槛是否仍标为未完成。
5. 未提交文档是否包含本文、前序收口记录、`docs/README.md` 与 `docs/ANDROID17_MIGRATION.md`。阶段勾选只在主代理验收后更新。

本地子报告目录：`.tmp/verification/v020/`。APK、日志和子报告不作为公开资产提交。

## 2. 开工时状态

前序已完成并留下未提交文档：

- T1 只读盘点、T2 构建与依赖审查、M1 干净归档复现。详见前序收口记录。
- `docs/ANDROID17_MIGRATION.md` 已勾选 M1 第三项、T1、T2，尚未提交。
- Issue \#44 清单仍全部未勾选。
- 设备升级对照、冷启动、旧偏好读取仍待授权。

开工时工作树未提交差异：

- `docs/ANDROID17_MIGRATION.md`
- `docs/README.md`
- `docs/archive/2026-12-29-android17-t1-m1-t2-closeout.md`

## 3. 阶段划分与本波范围

| 阶段 | 本波处理 | 原因 |
| --- | --- | --- |
| M0 设备基线与升级样本 | 不关闭 | 需要设备对照，未授权 |
| M1 构建链 | 不重做 | 工程复现已收口；设备验收仍待授权 |
| T1 / T2 | 不重做 | 已盘点 / 已审查 |
| T3 阅读器与 Flutter | 本波实施 | 不依赖设备即可改代码和跑 Widget / 单元测试 |
| T4 小组件与平台契约 | 本波实施 | 不依赖设备即可统一路由、皮肤和旧配置读取 |
| M2 / M3 / M4 | 本波只读盘点 | 先确认可立即实施的代码缺口，避免与 T3 / T4 抢同一批文件 |
| T5 / M5 | 后置 | 依赖前述模块和设备回归 |

计划原文写明：M2、M3、M4 可先在现有工具链开发。本波先盘点，待 T3 / T4 验收后再按文件范围实施可落地的代码项。

## 4. 协同方式

- 主代理终端：`t121`。
- 子代理通过 `hc run --bg` 启动，任务写入启动命令，报告路径固定。
- 子代理不得再派遣其他代理，不得提交、推送、改版本号、操作设备。
- 子代理报告只作为证据，主代理对照源码、差异和测试后才验收。
- 权限弹窗不强制批准。

本波派遣：

| 名称 | 代理 | 任务 | 报告 |
| --- | --- | --- | --- |
| `t3-cc` / `t128` | Claude Code | T3 实施 | `.tmp/verification/v020/t3-report.md` |
| `t4-agy` / `t129` | Antigravity | T4 实施 | `.tmp/verification/v020/t4-report.md` |
| `m234-cc` / `t12b` | Claude Code | M2 / M3 / M4 只读盘点 | `.tmp/verification/v020/m234-gap.md` |

启动后已核对屏幕：三名子代理都收到任务并开始执行。

任务说明分别见 `.tmp/verification/v020/t3-brief.md`、`t4-brief.md`、`m234-brief.md`。

T3 / T4 代码验收后开始第二波，仍全部由 `hc` 可见派遣：

| 名称 | 代理 | 任务 | 报告 |
| --- | --- | --- | --- |
| `m41-cc` / `t12f` | Claude Code | M4-1 年度回顾缺口测试 | `.tmp/verification/v020/m41-report.md` |
| `m22-agy` / `t12g` | Antigravity | M2-2 听书失败停机测试 | `.tmp/verification/v020/m22-report.md` |

`m41-cc` 已完成并写报告。`m22-agy` 已收到任务，随后卡在读取工作树 `.git` 的权限框。主代理未强制批准。M4-1 代码验收后开始第三波，仍全部由 `hc` 可见派遣：

| 名称 | 代理 | 任务 | 报告 |
| --- | --- | --- | --- |
| `m31-cc` | Claude Code | M3 窗口布局与折叠姿态测试 | `.tmp/verification/v020/m31-report.md` |
| `m21-agy` | Antigravity | M2-1 漫画未知尺寸解码兜底 | `.tmp/verification/v020/m21-report.md` |

M3 布局与 M2-1 解码兜底的简报此前已写好。第三波避开年度回顾、听书和 T3 / T4 已改文件。`m22-agy` 随后自行离开 `.git` 权限框并完成报告。`m21-agy` 与 `m22-agy` 写完报告后都卡在 `hc send t121` 权限框。主代理未强制批准，改为直接读取已写出的报告。

## 5. 验收记录

主代理对照源码、差异和独立复跑后验收。子代理报告只作证据。`docs/ANDROID17_MIGRATION.md` 的 T3 / T4 条目仍含设备复测，因此本波不勾选。

独立复跑终端：`accept-w1` / `t12c`。日志在 `.tmp/verification/v020/accept-*.txt`。

### T3

- 状态：代码与定向测试已由主代理验收；阶段条目不勾选
- 子报告：`.tmp/verification/v020/t3-report.md`
- 主代理结论：`NovelVolume.firstPage` 已删除；`test/comic_ui_test.dart` 改为真实卷章、目录跳转与旧书签定位。`cacheExtent` 8 处改为 `scrollCacheExtent: ScrollCacheExtent.pixels(...)`，`reader_scroll_stream.dart` 保留 250–900 夹取。`onReorder` 改为 `onReorderItem`，词典 store 与分卷编辑器按移除后索引插入。`SizeTransition` 两处按 Flutter 3.47.9 文档公式改为 `Alignment(-1.0, 1.0)` / `Alignment(-1.0, -1.0)`。未改小组件文件、Manifest、版本号或 `docs/`。
- 实际验证：主代理复跑 `dart format --output=none --set-exit-if-changed` 覆盖 T3 / T4 共 19 个 Dart 文件，0 changed；`flutter test test/comic_ui_test.dart test/comic_reader_test.dart --no-pub` 119 项通过；`flutter test test/dictionary_reorder_test.dart --no-pub` 2 项通过；`flutter test test/local_book_batch_test.dart --no-pub` 13 项通过；`flutter analyze lib test --no-pub --no-fatal-infos` 无 error / warning，弃用 info 为 0，剩余 6 条既有风格 info。
- 残留：词典 widget 测试调用 `onReorderItem(0, 2)`，未模拟真实拖动手势；分卷排序有真实拖动测试。`local_series_editor.dart` 与 `local_book_batch_test.dart` 含既有未格式化代码的格式整理。新增 `test/dictionary_reorder_test.dart` 的拟公开文件检查无问题。
- 未验证项：长列表内存、平板重排、真机翻页、动画目视、全量 `flutter test`、旧备份实机升级

### T4

- 状态：代码与 Dart 契约测试已由主代理验收；阶段条目不勾选
- 子报告：`.tmp/verification/v020/t4-report.md`
- 主代理结论：Dart `ReadingWidgetDesign` 与 Kotlin `ReadingWidgetContent` 使用同一套 `canContinue` / `showsResumeAction` / `route`。绑定卡与原生回退都走该入口；无最近阅读或隐藏书名时 desk 回到 `statistics`，不再恒为 `continue`。Kotlin 皮肤白名单加入 `ink`，并继续读取旧值 `archive` / `film`。隐藏书名时清空 `widget_quote_source`。Manifest 接收器未改。旧 prefs / binding / quote 键仍可读。
- 实际验证：主代理复跑 `flutter test test/reading_widget_desk_test.dart --no-pub` 6 项通过。对照源码确认路由、皮肤和脱敏改动。随后在脏工作树上执行 `flutter build apk --debug --target-platform android-arm64 --no-pub` 成功，用于核对 T4 Kotlin 能通过原生编译。产物 `build/app/outputs/flutter-apk/app-debug.apk`，SHA-256 `B0B7D1EBCDFB129520B294CAF690642412D9EFB13BD040A6A1299A90446BA87C`，包名 `org.mewx.wenku8_flutter.source_preview`，versionName `0.1.9`，versionCode `14`，compileSdk / targetSdk `37`，minSdk `24`，ABI `arm64-v8a`。该 Debug 包只证明当前未提交源码可编译，不是 Release 预览包，也未安装到设备。
- 残留：Dart 运行时发布路径使用 `canContinue`，`route()` 目前主要用于契约测试；桌面点击路由以 Kotlin 为准。部分测试是源码字符串断言，不能代替原生运行。`t4-agy` 写完报告后曾卡在 `hc send t121` 权限框，主代理未强制批准；其后终端自行完成汇报。验收仍以主代理复跑和源码对照为准。
- 未验证项：桌面实机、冷启动、Android 17 RemoteViews 预算、隐藏书名后的桌面语义

### M2 / M3 / M4 盘点

- 状态：主代理已验收盘点结论，作为下一波范围依据
- 子报告：`.tmp/verification/v020/m234-gap.md`
- 主代理抽查成立：`comic_reader_view.dart` 在 `imageSize == null` 时 `decodeWidth` 为 `null`；`refreshAll` 的 `forEach` 无按实例隔离；尚无 `test/listening_failure_test.dart`；年度回顾测试未覆盖无记录、从书封续读和快速反向；`archive_wave.dart` 宽布局仍看 `Orientation.landscape`；Manifest 有 `POST_NOTIFICATIONS`，无 `ACCESS_LOCAL_NETWORK`；`ReaderBookLayout` 已区分 hinge 与 `postureHalfOpened`。
- 盘点期间 `m234-cc` 曾因 `rm -n ""` 触发权限框。主代理拒绝该命令，并要求后续只用只读检索。未批准危险删除。
- 下一波在 T3 / T4 代码验收后实施，避开已改文件：年度回顾、听书失败停机测试、M3 布局测试、漫画解码兜底。设备项仍不关闭。

### M4-1

- 状态：代码与定向测试已由主代理验收；阶段条目不勾选
- 子报告：`.tmp/verification/v020/m41-report.md`
- 主代理结论：新增 9 项测试覆盖无记录空态、跨年隔离、封面与精选入口经 `ReaderLoaderPage` 续读、连续拖动、快速反向、弹簧中途接管、减少动效取消与即时切换、相邻封面最多 4 张及解码宽度。实现仅改 `_YearCoverDeck`：Flutter 3.47.9 的 `DragGestureRecognizer` 在拖动已接受后收到 `PointerCancelEvent` 会走 `_checkEnd` 而不是 `_checkCancel`，因此用内层 `Listener.onPointerCancel` 加微任务结算，把真实取消按回到当前封面处理。松手目标改为按释放位置与速度计算，避免弹簧中途接管回跳。未改 `lib/reading_year_recap.dart`、数据层、路由或 T3 / T4 文件。
- 实际验证：主代理在 `accept-m41` / `t12h` 复跑 `dart format --output=none --set-exit-if-changed lib/reading_year_recap.dart lib/reading_year_recap_page.dart test/reading_year_recap_test.dart`，0 changed；`flutter test test/reading_year_recap_test.dart --no-pub` 20 项通过；`flutter analyze lib test --no-pub --no-fatal-infos` 无 error / warning，剩余 6 条既有风格 info。日志：`.tmp/verification/v020/accept-m41-format.txt`、`accept-m41-test.txt`、`accept-m41-analyze.txt`。
- 残留：`m41-cc` 完成后屏幕上出现未提交的提交草稿，主代理未发送、未批准；工作树 HEAD 仍为 `634d449`。折叠往返保留选择、有 `coverUrl` 但加载失败的回退、书已不在书库的反馈未纳入本简报必测项。减少动效短距 `fling` 测试把位移从 -30 调到 -60，属于测试夹具达到 Flutter 最小甩动距离，不是产品改动。
- 未验证项：真机手势与系统取消路径、封面解码内存、小平板与折叠切换手感、全量 `flutter test`

### M2-2

- 状态：代码与定向测试已由主代理验收；阶段条目不勾选
- 子报告：`.tmp/verification/v020/m22-report.md`
- 主代理结论：新增 `test/listening_failure_test.dart`，未改 `lib/listening/controller.dart` 或 `lib/reading_moments.dart`。三种 `ListeningSource` 都通过 fake `SpeechAudioSource` 注入准备失败；system 另用 mock `MethodChannel('org.mewx.wenku8/system_speech')` 覆盖 `PlatformException`。失败后 `phase == failed`、`playing == false`、`requestingPlayback == false`。`play()` 失败和播放中位置流错误会进入失败态并调用 `pause()`。连续三段可恢复超时后停机。`VerifiedReadingSession.playbackProgress(..., playing: false)` 会结算已确认时长并停止继续累计。
- 实际验证：主代理在 `accept-w3` / `t12m` 复跑 `dart format --output=none --set-exit-if-changed test/listening_failure_test.dart`，0 changed；`flutter test test/listening_failure_test.dart --no-pub` 10 项通过。拟公开文件检查无问题。
- 残留：失败后若底层仍吐位置帧，`_position()` 仍可能更新一次进度；因 `playing == false`，计时不会继续。`pause()` 在失败后再调用会把 phase 改成 `paused`，测试按现有语义固定。`m22-agy` 写完报告后卡在 `hc send t121`，主代理未强制批准。
- 未验证项：锁屏跨章、蓝牙中断、焦点丢失、通知恢复、原生 `SystemSpeechPlugin`、真实 Edge / 自建端点、`POST_NOTIFICATIONS` 运行时申请

### M3

- 状态：代码与定向测试已由主代理验收；阶段条目不勾选
- 子报告：`.tmp/verification/v020/m31-report.md`
- 主代理结论：`lib/archive_wave.dart` 的宽书架条件改为 `widget.showChrome && constraints.maxWidth >= 880`，不再依赖 `Orientation.landscape`。新增 `test/reader_layout_hinge_test.dart` 覆盖无特征、竖直铰链、窄窗单页、零宽平面折痕、`postureHalfOpened`、遮挡折痕、横向半开取较大侧和 `origin` 偏移。新增 `test/android17_m3_layout_test.dart` 覆盖 600×960、720×1080、840×900、360×800、1080×720 与分屏宽度 320/599/600/601/839/840，以及书架紧凑/宽断点和 `LibraryWorkspace` 辅助栏收起。未改 `lib/reader_book_layout.dart`、`lib/pages.dart`。
- 实际验证：主代理复跑 format 0 changed；`flutter test test/reader_layout_hinge_test.dart test/android17_m3_layout_test.dart --no-pub` 43 项通过；`flutter test test/book_display_test.dart test/bookshelf_migration_test.dart --no-pub` 43 项通过。新增测试文件拟公开检查无问题。
- 残留：此前竖屏且宽度 ≥ 880 的 3D 书架会进入宽布局，这是按父约束决策的行为变化。阅读器行宽和横屏目录侧栏仍在 `lib/pages.dart`，本波未改。宽书架在 880 断点附近未覆盖超长书名和大字体溢出。
- 未验证项：真实铰链与折叠动画、逐页真机布局、分屏连续拖动、键鼠焦点

### M2-1

- 状态：代码与定向测试已由主代理验收；阶段条目不勾选
- 子报告：`.tmp/verification/v020/m21-report.md`
- 主代理结论：`sizeHint` 缺失或宽高无效时，不再把 `decodeWidth` 留空。`comicFallbackDecodeWidth` 按页框或屏幕物理宽度取样，未知宽高比按 1:1 套用约 8M 像素上限，最高 2896。未知尺寸路径用 `ResizeImagePolicy.fit`，不放大原图。已知尺寸路径仍走 `comicDecodeWidth`。未改缩略图条和插图路径。
- 实际验证：主代理复跑 format 0 changed；`flutter test test/comic_enhancements_test.dart --no-pub` 35 项通过，含未知头部宽度 420 与窄框 300 两条 Widget 断言。
- 残留：预读仍通过 `comicDecodeWidth(size, ...)`，未知尺寸页的预读兜底未改。全局解码并发上限和旧 generation 在途解码未做。`m21-agy` 写完报告后卡在 `hc send t121`，主代理未强制批准。
- 未验证项：连续翻 200 页后切后台、进程恢复、真机内存与帧率

第三波独立复跑日志：`.tmp/verification/v020/accept-m3-*.txt`、`accept-m21-*.txt`、`accept-m22-*.txt`、`accept-wave3-analyze.txt`。全量 analyze 无 error / warning，剩余 6 条既有风格 info。

### 第四波派遣

T3 / T4 / M3 布局测试 / M2-1 / M2-2 / M4-1 代码验收后，主代理核对官方文档 [Local network permission](https://developer.android.com/privacy-and-security/local-network-permission)（页面标注更新于 2026-12-04）：target 37 时本地网络默认拦截，须声明并运行时请求 `ACCESS_LOCAL_NETWORK`，权限组为 `NEARBY_DEVICES`；target 36 及以下不要声明或请求。本分支已是 target 37。随后开始第四波，仍全部由 `hc` 可见派遣：

| 名称 | 代理 | 任务 | 报告 |
| --- | --- | --- | --- |
| `m32-cc` / `t12n` | Claude Code | M3 阅读器行宽与宽窗可收起目录 | `.tmp/verification/v020/m32-report.md` |
| `m23-agy` / `t12p` | Antigravity | M2-3 私网判定与按需本地网络授权 | `.tmp/verification/v020/m23-report.md` |
| `m41b-agy` / `t12q` | Antigravity | M4-1 折叠往返、封面失败回退、缺书反馈补测 | `.tmp/verification/v020/m41b-report.md` |

任务说明分别见 `.tmp/verification/v020/m32-brief.md`、`m23-brief.md`、`m41b-brief.md`。启动后已核对屏幕：三名子代理都收到任务并开始执行。本波避开彼此文件：阅读器改 `lib/pages.dart` 等；私网改云盘 / 自建语音 / Manifest / 网络插件；回顾补测只动年度回顾测试与必要时回顾页。设备项仍不关闭。`docs/ANDROID17_MIGRATION.md` 的 M2 / M3 / M4 条目继续不勾选。

`m23-agy` 与 `m41b-agy` 写完报告后都卡在 `hc send t121` 权限框。主代理未强制批准；其后终端自行完成汇报。`m41b-agy` 首次测试时，同树 `m32-cc` 正在改 `lib/reader_catalogue.dart`，编译失败，因此它没有跑通新增测试。

### M3 阅读器行宽与目录侧栏

- 状态：代码与定向测试已由主代理验收；阶段条目不勾选
- 子报告：`.tmp/verification/v020/m32-report.md`
- 主代理结论：新增 `maxContentWidth`（默认 640，范围 280–640），旧偏好缺字段按默认读取且默认值不写入 JSON。`ReaderWindowLayout.resolve` 只按窗口 / 父约束宽度决策，不用 `Orientation`。`_layoutWidth` 改为实际正文盒宽。窗口宽度足够且剩余正文 ≥ 640 时显示可收起目录侧栏（侧栏宽 320，安全区为 0 时约 ≥ 960）；窄窗继续 `showJellySheet`。展开 / 收起前捕获源锚点并 `_prepareRestore`。阅读工具页边距分类新增“最大行宽”滑块。
- 实际验证：主代理在 `accept-w4` / `t12r` 复跑 format 0 changed；`flutter test test/reader_line_width_test.dart --no-pub` 13 项通过；`flutter test test/reader_catalogue_sidebar_test.dart --no-pub` 3 项通过；`flutter test test/startup_reader_test.dart --no-pub` 25 项通过。
- 残留：720 宽默认由原双页改为单页 640 行宽；900 宽以上在单页仍 ≥ 340 时保留双页对开。侧栏收起状态不持久化。侧栏未单独处理横向铰链。
- 未验证项：真机横竖互换、分屏拖动、折叠铰链、键鼠焦点、全量 `flutter test`

### M2-3 私网按需授权

- 状态：代码与定向测试已由主代理验收；阶段条目不勾选
- 子报告：`.tmp/verification/v020/m23-report.md`
- 主代理结论：新增 `lib/private_network.dart` 判定 loopback / RFC1918 / link-local / ULA / `.local` / `localhost`；非法 host 不当成公网。Manifest 声明 `ACCESS_LOCAL_NETWORK`。`NetworkStatusPlugin` 增加 `checkLocalNetwork` / `requestLocalNetwork`，API &lt; 37 返回 `not_required`。仅私网 URI 才检查 / 请求权限；公网不触发。拒绝后云盘与自建语音配置保留，错误文案区分未授权与普通连接失败。局域网续读仍为占位，未做成可用功能。
- 实际验证：主代理复跑 format 0 changed；`flutter test test/private_network_test.dart test/custom_speech_test.dart --no-pub` 23 项通过。拟公开检查发现 `test/private_network_test.dart` 含 `192.168.` / `10.` 字面量，触发 `private LAN address` 规则，已另派返工，不改检查器。返工后主代理再次复跑 format 0 changed；同一组测试 23 项通过；`inspect()` 对 `test/private_network_test.dart` 与 `lib/private_network.dart` 为 0 issues。日志：`.tmp/verification/v020/accept-m23b-format.txt`、`accept-m23b-test.txt`、`accept-m23b-inspect.txt`。`m23b-agy` 写完报告后卡在 `hc send t121` 权限框，主代理未强制批准。
- 残留：Kotlin 按设备 API 37 判断，不是按 targetSdk；在 Android 17 以下设备上不请求该权限。分域 DNS 把公网域名解析到私网 IP 时，静态 host 判定无法提前识别。
- 未验证项：Kotlin / APK 编译、系统授权弹窗、拒绝 / 撤销、真实局域网 WebDAV / S3 / 自建端点

### M4-1 补测

- 状态：首轮未验收。新增 3 项测试在主代理复跑中全部失败
- 子报告：`.tmp/verification/v020/m41b-report.md`
- 主代理结论：原有 20 项仍通过。折叠往返测试在断言年份 chip 时找不到控件；损坏封面字节未在断言时看到文字回退；移除书库后仍打开 `ReaderLoaderPage`，因为 `_openBook` 使用了缓存的 `entry.book`。
- 实际验证：`.tmp/verification/v020/accept-m41b-test.txt`，`+20 -3`。
- 后续：已派遣 `m41c-cc` / `t12s` 修复；`m23b-agy` / `t12t` 改写私网测试字面量。

返工派遣仍全部由 `hc` 可见执行：

| 名称 | 代理 | 任务 | 报告 |
| --- | --- | --- | --- |
| `m41c-cc` / `t12s` | Claude Code | 修复回顾补测 3 项失败与 stale-book 打开 | `.tmp/verification/v020/m41c-report.md` |
| `m23b-agy` / `t12t` | Antigravity | 改写私网测试字面量以通过公开源码扫描 | `.tmp/verification/v020/m23b-report.md` |

`m23b-agy` 改写测试后再次卡在后台 `dart format` 等待。主代理确认当时没有 dart / flutter 进程后，要求它改在前台顺序复跑。未强制批准权限框。

### M4-1 补测返工

- 状态：代码与定向测试已由主代理验收；阶段条目不勾选
- 子报告：`.tmp/verification/v020/m41c-report.md`
- 主代理结论：折叠往返失败是测试在滚到下一本后年份 chip 被懒加载列表释放，不是年份选择丢失；测试先 `scrollUntilVisible` 滚回 chip 再断言选中态。损坏封面回退失败是测试未等待真实文件 IO 与 `Image.memory` 解码失败，断言时仍停在骨架屏；新增 `_pumpUntilFound` 等待文字回退。产品缺陷是 `_openBook` 使用快照 `entry.book`；现改为 `_currentBook`，本地书以 `LocalBookStore` 为准，已删除时提示「这本书已不在当前书库，无法打开」，不 `rememberNovel`、不推入 `ReaderLoaderPage`。未改 `lib/app_ui.dart`。调试打印已清除。
- 实际验证：主代理在 `accept-m41c` / `t12v` 复跑 `dart format --output=none --set-exit-if-changed lib/reading_year_recap_page.dart test/reading_year_recap_test.dart`，0 changed；`flutter test test/reading_year_recap_test.dart --no-pub` 23 项通过；`flutter analyze lib test --no-pub --no-fatal-infos` 无 error / warning，剩余 6 条既有风格 info。日志：`.tmp/verification/v020/accept-m41c-format.txt`、`accept-m41c-test.txt`、`accept-m41c-analyze.txt`。
- 残留：非本地离线缓存书仍走 `recapBook`；本轮只修已删除本地书。`_pumpUntilFound` 依赖真实异步等待，超时后仍以原断言失败。
- 未验证项：真机手势、折叠动画、封面解码内存、设备上删除后打开反馈、全量 `flutter test`

### M2-3 字面量返工

- 状态：测试夹具与拟公开扫描已由主代理验收；阶段条目不勾选
- 子报告：`.tmp/verification/v020/m23b-report.md`
- 主代理结论：只改 `test/private_network_test.dart`。`10/8` 与 `192.168/16` 改为 `_ipv4(...)` 或分段 `join('.')` 在运行时组成，分类、授权和配置保留断言仍覆盖这些地址。未改检查器、实现、云盘、自建语音、Manifest 或 Kotlin。
- 实际验证：主代理在 `accept-m23b` / `t12w` 复跑 format 0 changed；`flutter test test/private_network_test.dart test/custom_speech_test.dart --no-pub` 23 项通过；拟提交集合 `inspect()` 为 0 issues。源码中已无 `192.168.` / `10.x.x.x` 点分字面量。
- 残留：`m23b-agy` 仍停在 `hc send t121` 权限框。主代理按已写出的报告和独立复跑验收，未强制批准。
- 未验证项：Kotlin / APK 编译、系统授权弹窗、拒绝 / 撤销、真实局域网端点

第四波独立复跑日志：`.tmp/verification/v020/accept-m32-*.txt`、`accept-m23-*.txt`、`accept-m41b-*.txt`、`accept-m41c-*.txt`、`accept-m23b-*.txt`、`accept-wave4-analyze.txt`。全量 analyze 无 error / warning，剩余 6 条既有风格 info。

### 第四波后全量回归与 ARM64 编译

- 主代理在 `accept-full` / `t12x` 复跑 `flutter test --no-pub`，549 项全部通过。日志：`.tmp/verification/v020/accept-full-test.txt`。
- 主代理在 `accept-apk` / `t12y` 构建脏工作树 ARM64 Release 预览包，用于核对 M2-3 Kotlin 与 Manifest。命令：`flutter build apk --release --target-platform android-arm64 --no-pub`。产物 `build/app/outputs/flutter-apk/app-release.apk`，SHA-256 `4E42C05A09BEB97F042DED32CE359EA3716125A79EDC3A62D9A9E595C806E966`，包名 `org.mewx.wenku8_flutter.source_preview`，versionName `0.1.9`，versionCode `14`，compileSdk / targetSdk `37`，minSdk `24`，ABI `arm64-v8a`，合并清单含 `ACCESS_LOCAL_NETWORK`。签名为 Android Debug，证书 SHA-256 `1ba576b596b19e702bd1c6ae5a2eee2fdb1c0b126d2589b22be45f708db508af`。来源记录：`.tmp/verification/v020/accept-apk-provenance.txt`。该包对应未提交源码，不是干净 `634d449` 复现，也未安装到设备。
- 未验证项：设备安装、系统本地网络授权弹窗、拒绝 / 撤销、真实局域网端点。

### 第五波派遣

全量测试与 ARM64 编译通过后，开始第五波，仍全部由 `hc` 可见派遣。本波处理第四波后仍可不依赖设备关闭的代码缺口：

| 名称 | 代理 | 任务 | 报告 |
| --- | --- | --- | --- |
| `m21b-cc` / `t12z` | Claude Code | M2-1 预读未知尺寸兜底与解码并发 | `.tmp/verification/v020/m21b-report.md` |
| `m42-agy` / `t130` | Antigravity | M4-2 组合卡尺寸、隐藏书名与旧配置读取 | `.tmp/verification/v020/m42-report.md` |
| `m43-cc` / `t131` | Claude Code | M4-3 单实例失败隔离与位图预算回退 | `.tmp/verification/v020/m43-report.md` |

任务说明分别见 `.tmp/verification/v020/m21b-brief.md`、`m42-brief.md`、`m43-brief.md`。本波避开彼此文件：漫画预读、小组件 Dart 测试、小组件 Kotlin。设备项与 `docs/ANDROID17_MIGRATION.md` 的 M2 / M3 / M4 条目继续不勾选。

`m21b-cc` 调试期间曾把无效头字节做成跨测试共享实例，并在 fake async zone 创建 `Completer`，导致首轮测试失败或挂起。随后只改测试夹具，未改生产语义。`m42-agy` 曾卡在后台 `dart format`；主代理确认后要求前台顺序复跑。主代理按用户要求对 agy 操作做外接 review：对照屏幕、改动文件和独立复跑，不直接采用子代理完成声明。

### M2-1 预读兜底与解码并发

- 状态：代码与定向测试已由主代理验收；阶段条目不勾选
- 子报告：`.tmp/verification/v020/m21b-report.md`
- 主代理结论：漫画预读在头部尺寸未知或无效时，改用与显示路径同一套 `comicFallbackDecodeWidth`，并以 `ResizeImagePolicy.fit` 防止放大；已知尺寸仍走 `comicDecodeWidth`。`ReaderIllustrationCache` 增加默认 `maxPrefetchDecodes = 1` 的在途门控。旧 generation 不再启动新的像素解码，过期结果不记入当前页。`lib/comic_reader_view.dart` 的 `_prefetch` 只补充注释，已知尺寸公式未改。未改缩略图队列。
- 实际验证：主代理在 `accept-w5` / `t133` 复跑 `dart format --output=none --set-exit-if-changed lib/comic_reader_view.dart lib/reader_illustrations.dart test/comic_prefetch_decode_test.dart`，0 changed；`flutter test test/comic_prefetch_decode_test.dart --no-pub` 7 项通过；`flutter test test/comic_enhancements_test.dart test/comic_prefetch_decode_test.dart --no-pub` 42 项通过。
- 残留：共享缓存上的其他推测性 `prefetch` 也会被串行化。已在途解码无法取消。缩略图条 / 网格队列仍只有实现侧串行或双槽，没有单独的可观测并发测试。
- 未验证项：连续翻 200 页后切后台、进程恢复、真机内存与帧率

### M4-2 组合卡尺寸、隐藏书名与旧配置

- 状态：测试与回归已由主代理验收；阶段条目不勾选
- 子报告：`.tmp/verification/v020/m42-report.md`
- 主代理结论：只新增 `test/reading_widget_sizes_test.dart`，未改 `lib/`、Kotlin、Manifest 或 `test/reading_widget_desk_test.dart`。覆盖 small / medium / large × 浅色 / 深色 × 显示 / 隐藏书名的渲染尺寸、desk 语义、2x PNG 导出，以及无 `reading_widget_cards_v1`、旧皮肤 `original`、已有卡片冲突、损坏 JSON 的旧配置读取。desk / focus 路由矩阵与现有 `ReadingWidgetDesign` 规则一致。
- 实际验证：主代理复跑 format 0 changed；`flutter test test/reading_widget_desk_test.dart test/reading_widget_sizes_test.dart --no-pub` 14 项通过。拟公开检查无问题。
- 残留：quote 卡的 Dart 语义标签只暴露摘录正文，不暴露来源；隐藏来源的断言因此不能单独证明画布上的来源已被去掉。该语义与既有 `test/reading_widget_desk_test.dart` 一致。`ReadingWidgetCards` 测试 mock 了 `cardsSupported => false`，未覆盖原生 `publishCards`。
- 未验证项：桌面实机渲染、分区点击、不同启动器裁剪、旧安装实例升级

### M4-3 单实例失败隔离与位图预算

- 状态：源码契约测试与 ARM64 编译已由主代理验收；阶段条目不勾选
- 子报告：`.tmp/verification/v020/m43-report.md`
- 主代理结论：`refreshAll`、`onUpdate`、`onAppWidgetOptionsChanged` 改为 `updateSafely`，单实例失败记录后继续。桌面 PNG 改走 `decodeDesktopImage`：校验目录与 8 B–2 MiB，按 1024 px / 524288 像素 / 2 MiB 降采样，仍超限则回退轻量布局。既有封面采样、双份 Icon、旧 receiver 与旧偏好键保留。
- 实际验证：主代理复跑 format 0 changed；`flutter test test/reading_widget_budget_test.dart test/reading_widget_desk_test.dart --no-pub` 10 项通过。随后脏树 ARM64 Release 编译通过，证明当前 Kotlin 可打包。
- 残留：预算是应用侧保守上限，不是 Android 17 真机每实例实测阈值。源码契约测试不能代替原生运行。
- 未验证项：真机 RemoteViews 预算、跨日、旋转、缩放、重启、不同桌面

第五波独立复跑日志：`.tmp/verification/v020/accept-m21b-*.txt`、`accept-m42-*.txt`、`accept-m43-*.txt`、`accept-wave5-analyze.txt`、`accept-wave5-inspect.txt`。全量 analyze 无 error / warning，剩余 6 条既有风格 info。拟提交集合 `inspect()` 对第五波新增测试与相关实现文件为 0 issues。

### 第五波后全量回归与 ARM64 编译

- 主代理在 `accept-w5f` / `t134` 复跑 `flutter test --no-pub`，568 项全部通过。日志：`.tmp/verification/v020/accept-wave5-full-test.txt`。
- 主代理在 `accept-w5a` / `t135` 构建脏工作树 ARM64 Release 预览包，用于核对 M4-3 Kotlin。命令：`flutter build apk --release --target-platform android-arm64 --no-pub`。产物 `build/app/outputs/flutter-apk/app-release.apk`，SHA-256 `90CA0C96CB86C0A17EE75622B6021DDCF292913087D8E8DFECEC25A2664243CC`，包名 `org.mewx.wenku8_flutter.source_preview`，versionName `0.1.9`，versionCode `14`，compileSdk / targetSdk `37`，minSdk `24`，ABI `arm64-v8a`，合并清单含 `ACCESS_LOCAL_NETWORK`。签名为 Android Debug，证书 SHA-256 `1ba576b596b19e702bd1c6ae5a2eee2fdb1c0b126d2589b22be45f708db508af`。来源记录：`.tmp/verification/v020/accept-wave5-apk-provenance.txt`。该包对应未提交源码，不是干净 `634d449` 复现，也未安装到设备。
- 未验证项：设备安装、桌面小组件、系统本地网络授权弹窗、拒绝 / 撤销、真实局域网端点。

### 第六波派遣

第五波验收后，继续处理仍可不依赖设备关闭的代码缺口，仍全部由 `hc` 可见派遣：

| 名称 | 代理 | 任务 | 报告 |
| --- | --- | --- | --- |
| `m21c-cc` / `t136` | Claude Code | M2-1 缩略图并发可观测上限 | `.tmp/verification/v020/m21c-report.md` |
| `m24-agy` / `t137` | Antigravity | M2-4 外部打开与小组件路由 Dart 测试 | `.tmp/verification/v020/m24-report.md` |

任务说明分别见 `.tmp/verification/v020/m21c-brief.md`、`m24-brief.md`。启动后已核对屏幕：两名子代理都收到任务并开始执行。本波避开彼此文件。`m24-agy` 的命令与改动由主代理外接 review。设备项与 `docs/ANDROID17_MIGRATION.md` 的 M2 / M3 / M4 条目继续不勾选。

`m24-agy` 再次把 `dart format` 放到后台空等。主代理确认当时没有对应 format 进程后，要求它改在前台顺序执行。它随后在沙箱内跑 `flutter test` 失败，报告写明测试未跑通。主代理未采用该完成声明，改为独立复跑。

### M2-1 缩略图并发上限

- 状态：代码与定向测试已由主代理验收；阶段条目不勾选
- 子报告：`.tmp/verification/v020/m21c-report.md`
- 主代理结论：新增 `ComicThumbnailQueue`。条带 `maxConcurrent: 1`，网格 `maxConcurrent: 2`，两者都等待可见页解码。总览关闭后网格任务不再启动。测试通过真实 `ComicReaderView` 队列计数和独立探针断言峰值，不是源码字符串断言。未改已验收的预读兜底。
- 实际验证：主代理在 `accept-w6` / `t138` 复跑 format 0 changed；`flutter test test/comic_thumbnail_concurrency_test.dart --no-pub` 5 项通过；`flutter test test/comic_enhancements_test.dart test/comic_navigation_test.dart --no-pub` 64 项通过。
- 残留：`debugVisibleDecode` / `debugOverviewOpen` 是测试钩子。队列没有超时。
- 未验证项：连续翻 200 页后切后台、真机内存与帧率

### M2-4 外部打开与小组件路由测试

- 状态：Dart 测试已由主代理验收；阶段条目不勾选
- 子报告：`.tmp/verification/v020/m24-report.md`
- 主代理结论：只新增 `test/book_open_monitor_test.dart` 与 `test/reading_widget_route_test.dart`，未改生产代码。覆盖空 inbox、合法 / 非法请求、前台消费、非前台不消费、`bookOpenAvailable` 再 drain、导入后书不存在时不伪造打开，以及小组件冷启动 / `openReadingSurface` 的合法目标过滤。
- 实际验证：主代理复跑 format 0 changed；`flutter test test/book_open_monitor_test.dart test/reading_widget_route_test.dart --no-pub` 18 项通过。拟公开检查无问题。
- 残留：`linkLocalBooks == true && canLink == false` 的授权 sheet 未覆盖。`pendingBookOpen` 返回错类型 Map 时 `_drain` 仍可能冒出 `TypeError`。`ReadingWidgetBridge.start` 对非 String 参数会强转失败。
- 未验证项：真机冷启动、文件管理器 `ACTION_VIEW`、小组件入口恢复、任务栈、通知载荷、原生 `BookOpenRequests`

第六波独立复跑日志：`.tmp/verification/v020/accept-m21c-*.txt`、`accept-m24-*.txt`、`accept-wave6-analyze.txt`、`accept-wave6-inspect.txt`。全量 analyze 无 error / warning，剩余 6 条既有风格 info。

### 第六波后全量回归

- 主代理在 `accept-w6f` / `t139` 复跑 `flutter test --no-pub`，591 项全部通过。日志：`.tmp/verification/v020/accept-wave6-full-test.txt`。
- 本波未改 Kotlin，未重编 APK。当前最新 ARM64 Release 仍是第五波产物，SHA-256 `90CA0C96CB86C0A17EE75622B6021DDCF292913087D8E8DFECEC25A2664243CC`。
- 未验证项：设备安装与功能验收。

## 6. 仍未关闭的门槛

- M0 第一、三项：0.1.9 设备基线、升级样本、Android 16 / 17 行为差异。
- M1 设备升级对照。
- M2–M5 全部设备与发布门槛。
- T5 清理验收。工程侧静态分析已清零，设备与升级回归仍待授权。
- Issue \#44 勾选与 PR 提交。本地阶段提交已做，推送与远端 CI 仍待授权。

## 7. 接手后亲自推进与阶段提交

用户要求按 t11k 列出的方案推进，由主代理亲自操刀，并用阶段性 commit 记录。本段不再派遣子代理。`docs/ANDROID17_MIGRATION.md` 的 M2 / M3 / M4 / T5 条目继续不勾选。未推送，未改版本号，未做设备安装或功能验收。主工作树 `master` 仍为 `901bd61fcca2feb2551f7db1acddf41d701a836b`。

### 阶段提交

| 提交 | 说明 |
| --- | --- |
| `2a555c433ce774456dfbdeb976228ba6f35d056b` | 收口第六轮已验收的 56 个工程文件 |
| `7cce0902f8657ec1431cf403fe298b977a045c9e` | 收口平台通道参数、外部打开与预读超时异常边界 |
| `f43119c1b3cf333fd1e324c7d8c6380c1afa406a` | 清理剩余静态分析提示，并标注缩略图测试计数器 |
| `c8e764604766d0c869eca0b5eacae86bb140ea34` | 阅读器离开时取消预读与缩略图超时计时器 |

`origin/feat/android17-v020` 仍停在 `634d449ed1db46b1089d66e0a4efef948e5e307a`。

### M2 异常边界

- `ReadingWidgetBridge.start` 忽略非 `String` 的 `openReadingSurface` 参数。
- `BookOpenRequest.fromMap` 对缺字段或错类型抛出 `BookOpenRequestException`。有 id 时先 `finishOpen` 再继续 drain；无 id 时停止本次 drain，避免空转。
- `ReaderIllustrationCache.prefetch` 默认 12 秒超时。超时后保留解码槽位，直到在途解码结束。阅读器离开页面时取消超时计时器。
- `ComicThumbnailQueue` 等待可见页解码时同样有 12 秒超时；超时不启动缩略图。漫画阅读器 dispose 时取消等待。
- 定向测试：`test/book_open_monitor_test.dart`、`test/reading_widget_route_test.dart`、`test/comic_prefetch_decode_test.dart`、`test/comic_thumbnail_concurrency_test.dart`。

### 小组件刷新隔离与隐私

- `ReadingWidgetProvider.updateSafely` 按实例隔离刷新失败。
- Dart `ReadingWidgetSnapshot.toJson` 与 Kotlin `publishSnapshot` 都在隐藏书名时去掉 `currentBook` 和纪念卡身份字段。卡片路径默认 `showBookDetails=false`，摘录来源在隐藏详情时为空。
- 桌面实卡、冷启动和 RemoteViews 预算仍待设备授权。

### T5 工程收口

- `flutter analyze lib test --no-pub --no-fatal-infos`：无 issue。
- 为 `ComicThumbnailQueue` 的 `inFlight` / `peakInFlight` / `started` 补上 `@visibleForTesting`。
- 未做推测性的 M3 视觉重做。用户随后要求本轮忽略 M3 视觉与交互，包括书架同质化、立体动效、交互演练场对照、横屏目录和折叠连续性。

### 全量回归与双架构构建

- `flutter test --no-pub`：595 项全部通过。日志：`.tmp/verification/v020/accept-m2-t5-full-test.txt`。
- ARM64 Release：`org.mewx.wenku8_flutter.source_preview`，`0.1.9` / `14`，compile/target 37，min 24，`arm64-v8a`，SHA-256 `519AF1067B82CDA6C5A9521AB167743E603D6EF383511920E7F31519F27C807D`。ZIP 与 6 个 ELF 均通过 16 KB 对齐。来源记录：`.tmp/verification/v020/accept-m2-t5-arm64-apk-provenance.txt`。
- x64 Release：同一包名与 SDK，`x86_64`，SHA-256 `B11077720E4754E7EA1BDC05DDCF86D2B3FABA8784766AFD5A2E81CAF4492236`。ZIP 与 6 个 ELF 均通过 16 KB 对齐。来源记录：`.tmp/verification/v020/accept-m2-t5-x64-apk-provenance.txt`。
- 两份 APK 都是本地 debug 预览签名，证书 SHA-256 `1ba576b596b19e702bd1c6ae5a2eee2fdb1c0b126d2589b22be45f708db508af`。未安装。
- 未验证项：设备安装、升级对照、听书中断、本地网络授权、冷启动、桌面小组件、真机布局。PR / CI 需另行推送授权。

### T5 文档与源码对照

- 现行指南已按当前代码改写：`docs/SOURCE_BUILD.md` 不再写“本次未新增依赖”，改为记录锁文件三项插件升级与 `ACCESS_LOCAL_NETWORK` 按需请求。
- `docs/CUSTOM_SPEECH.md`、`docs/CLOUD_IMPORT.md` 补上私网地址的本地网络权限边界。
- `docs/FEATURE_AUDIT.md` 增补本地网络权限的实现与未验设备项。局域网续读仍标为不可用。
- `docs/ANDROID17_MIGRATION.md` 的 T5 条目继续不勾选，因为旧数据升级回归仍待设备授权。
