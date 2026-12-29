# Android 17：T1 盘点与 M1 / T2 收口

> 历史实施记录，仅代表文中基线与当时工程核对结果，不作为当前能力、设备验收或后续操作授权。现行阶段清单见 [ANDROID17_MIGRATION.md](../ANDROID17_MIGRATION.md)，文档分类见 [文档索引](../README.md)。

日期：2026-12-29。任务工作树：`android17-v020`。分支：`feat/android17-v020`。核对提交：`634d449ed1db46b1089d66e0a4efef948e5e307a`，与当时 `origin/feat/android17-v020` 一致。对照基线：`master` / `origin/master` 的 `901bd61fcca2feb2551f7db1acddf41d701a836b`（v0.1.9）。草稿 PR：[\#45](https://github.com/lingszb/zhijian/pull/45)。总任务：[\#44](https://github.com/lingszb/zhijian/issues/44)。

本轮范围是 T1 只读盘点，以及 M1 第三项、T2 构建与依赖的工程收口。未改应用源码、测试、工作流、依赖或版本号。未提交、未推送、未更新 Issue \#44。设备安装与功能验收未授权，未执行。主工作树 `master` 保持干净。

## 1. 给审查方的核对入口

请按下列顺序核对。勾选清单只表示本轮工程收口结论，不表示 M0 设备基线、M2–M5 或 T3–T5 已完成。

1. 工作树是否仍为 `feat/android17-v020` @ `634d449`，且未提交差异是否只包含本文、[文档索引](../README.md) 与 [ANDROID17_MIGRATION.md](../ANDROID17_MIGRATION.md)。
2. [ANDROID17_MIGRATION.md](../ANDROID17_MIGRATION.md) 的未提交差异是否只勾选 M1 第三项、T1、T2，并补上 2026-12-29 干净归档复现说明。
3. T1 是否只完成盘点：79 条记录是否覆盖弃用 API、死代码、跨端漂移、历史兼容和隐式引用；删除与迁移是否明确留给 T3–T5。
4. T2 是否核对了 AGP 9 内置 Kotlin、9 个 Android 插件、相对 `901bd61` 的锁文件 4 处变化，以及成组回退条件。
5. M1 干净归档是否在 `634d449` 上复现了 compile 37 / target 36 对照包与 compile 37 / target 37 目标包，覆盖 ARM64 与 x64 Release。
6. 下表 APK 哈希、包名、`compileSdk` / `minSdk` / `targetSdk`、ABI 与 16 KB 对齐是否与本地证据一致。
7. 收口预览包证书是否与更早工作树预览包不同；二者都不能互相覆盖安装。
8. 设备升级对照、冷启动、旧 `SharedPreferences` 读取、Issue \#44 勾选是否仍标为未完成。

本地证据目录：`.tmp/verification/m01/`。其中 APK、日志、干净归档和子报告不进入长期文档，也不作为公开资产提交。

## 2. 本轮实际修改

相对提交 `634d449`，本轮只改文档。应用代码、Gradle、锁文件和 CI 工作流保持该提交原样。

| 路径 | 状态 | 内容 |
| --- | --- | --- |
| `docs/ANDROID17_MIGRATION.md` | 未提交修改 | 勾选 M1 第三项、T1、T2；补充干净归档复现说明与 T1/T2 收口边界 |
| `docs/archive/2026-12-29-android17-t1-m1-t2-closeout.md` | 新增，未提交 | 本记录，供审查核对 |
| `docs/README.md` | 未提交修改 | 在历史实施记录中登记本文 |

`docs/ANDROID17_MIGRATION.md` 的具体差异：

- M1 第三项由未完成改为完成：干净检出可重复构建 ARM64 和 x64 Release。
- 构建复现说明新增：2026-12-29 在提交 `634d449` 的干净归档上完成对照包 target 36、目标包 target 37；ARM64 与 x64 Release 的合并清单、最低版本、ABI、16 KB 对齐已核对。设备升级对照仍待授权。
- T1 勾选，并注明盘点已完成，删除与迁移留待 T3–T5 分批评审。
- T2 勾选，并注明相对 0.1.9 仅 `jni_flutter`、`shared_preferences_android`、`url_launcher_android` 与锁文件 SDK 下限变化；回退须与 AGP 9 / 内置 Kotlin 成组进行；设备端旧偏好读取未验。

未改动的现行结论：M0 第一、三项仍未完成；M2–M5、T3–T5 仍未完成。`pubspec.yaml` 仍为 `0.1.9+14`，SDK 约束仍为 `^3.11.3`。

## 3. 提交与 CI 基线

分支相对 `901bd61` 有两个提交：

| 提交 | 说明 |
| --- | --- |
| `5b71c38` | 建立纸间 0.2.0 Android 17 基线，整合阅读体验并简化开源流程 |
| `634d449` | 统一未签名发行构建开关并校验 SDK、包名及 ARM64 架构 |

`634d449` 上 PR \#45 的检查在 2026-12-29 为成功：Flutter source checks（run `52436661848`）与 Android APK build（run `52436661851`）。其中 Sign preview 步骤成功结束，但因缺少预览签名材料未发布可安装预览包。这些远端结果对应已推送提交，不覆盖本轮未提交文档。

本分支已改为按 Git 跟踪文件做公开源码检查，提交树中不再包含 `tools/public-source-files.txt`。审查新增文档时，以当前 `tools/check_public_source.py` 的敏感信息与本地产物规则为准。

## 4. T1 盘点

T1 由子任务做只读静态盘点，主代理对照源码复核后收口。子报告 79 条，编号 `T1-001` 至 `T1-079`。本轮不删代码、不迁弃用 API、不改 Manifest。

主代理确认的重点：

| 类别 | 结论 | 后续 |
| --- | --- | --- |
| Flutter 弃用 | `cacheExtent` 8 处、`onReorder` 2 处、`SizeTransition.axisAlignment` 2 处，共 12 条 | T3 |
| 目录残留 | `NovelVolume.firstPage` 仅在 `lib/catalog.dart` 声明；`NovelVolume.of()` 不传入；`test/comic_ui_test.dart` 只断言其为空 | T3 |
| 构建链 | 应用模块未应用 `kotlin-android` / `kotlinOptions`；`settings.gradle.kts` 仅 `apply false` 声明 Kotlin 2.3.20 | 与 T2 一致，本轮保留声明 |
| 小组件兼容 | 三个旧 receiver、旧 prefs 键和 `classic` 回退仍在；相对 `901bd61` 的 Manifest 与 provider XML 无差异 | 保留，T4 覆盖升级 |
| 皮肤漂移 | Dart `ReadingWidgetSkin` 含 `ink`；Kotlin `ReadingWidgetContent` 白名单为 `seasons/archive/night/film/paper`，`ink` 会落成 `original` | T4 |
| 动态图标 | `MonetPlugin` 查找 `LauncherOriginal` / `LauncherMonet`，当前 Manifest 只有 `${applicationId}.OpenBook` | 后续单独决定，本轮不改 Manifest |
| 无调用符号 | 抽查仅见定义：`canvas_halftone.dart`、`readerDictionaryUri` / `launchReaderDictionary`、`epubImageStyles`、`bookshelfSourceLabel`、`openLocalLibrary`、`chooseLocalBooksRemoval`、`readerHasMissingIllustrations`、`comicPrePaginatedLayout`、`BookEpubWriter`、`getKeepScreenOn`、`LocalPlatform.exportImage` | T3–T5 分批评审 |
| JNI 残留 | `mobi_jni.c` 导出 `MobiConverter.exportParts`，仓内无该类；CMake 仍把该文件编入 `wenku_mobi` | 与 FFI 词典符号分开处理 |
| 插件注册 | `GeneratedPluginRegistrant` 注册 8 个 Android 插件类；`path_provider_android 2.3.1` 为 `native_build: false`，不进入该生成文件 | 与 T2 的 9 项插件清单不冲突 |
| 历史兼容 | 旧备份、旧章节键、发现页偏好、备份排除规则、小组件 receiver / prefs 键保持读取 | 不在 Android 17 迁移中顺手删除 |

主代理对子报告的修正：

- `T1-023` 写“全仓无 `compilerOptions` / `jvmTarget`”。这对应用仓成立；插件缓存中的 `shared_preferences_android`、`url_launcher_android`、`audio_session` 使用 `compilerOptions`。
- `T1-045` 把热力图主题 `ink` 和皮肤 `ink` 写在同一条。皮肤漂移只发生在 `ReadingWidgetContent` 白名单；热力图的 `ink` 是主题色板。
- 子报告声称重跑了 `flutter analyze`。主代理对照的是既有分析记录：18 条 info，含上述 12 条弃用，无 error / warning。本轮收口未再跑一遍 analyze。

T1 未覆盖：`flutter test`、APK 构建、设备验证、Kotlin 编译器逐条弃用输出、`third_party/liquid_glass_easy` 内部实现、`tools/`、`site/`、运行期原生行为。

本地证据：`.tmp/verification/m01/t1-inventory.md`、`.tmp/verification/m01/t1-closeout.md`。

## 5. T2 构建与依赖

T2 由子任务做只读审查，主代理对照源码、工作流和本机插件缓存复核后收口。

工具链现状（`634d449`）：

| 项 | 值 |
| --- | --- |
| Flutter / JDK | 3.47.9 / 17 |
| AGP / Gradle | 9.1.1 / 9.3.1 |
| Kotlin 声明 | 2.3.20，`apply false` |
| `compileSdk` / `targetSdk` / `minSdk` | 37 / 37 / 24 |
| 内置 Kotlin | `android.builtInKotlin=true`，`android.newDsl=false` |
| Wrapper | 官方 `gradle-9.3.1-bin.zip`，SHA-256 `b266d5ff6b90eada6dc3b20cb090e3731302e553a27c5d3e4df1f0d76beaff06` |
| 应用模块 | 无 `kotlin-android` / `kotlinOptions`；Java 17 `compileOptions` |

当前注册的 9 个 Android 插件：`audio_service 0.18.19`、`audio_session 0.2.4`、`jni`、`jni_flutter 1.0.4+1`、`just_audio 0.10.6`、`path_provider_android 2.3.1`、`shared_preferences_android 2.5.4`、`sqflite_android`、`url_launcher_android 6.3.35`。静态配置与 AGP 9 内置 Kotlin 相容：

- `audio_session 0.2.4` 仅在 AGP 主版本小于 9 时应用 `kotlin-android`。
- `shared_preferences_android 2.5.4` 与 `url_launcher_android 6.3.35` 只应用 `com.android.library`，并用 `kotlin { compilerOptions { jvmTarget = JVM_17 } }`。
- 基线 `shared_preferences_android 2.4.23` 与 `url_launcher_android 6.3.30` 仍显式应用 `kotlin-android`，因此这两项升级有兼容依据。
- `audio_service`、`just_audio` 的 Kotlin 迁移代码保持注释；`sqflite_android`、`jni`、`jni_flutter` 为 Java；`path_provider_android 2.3.1` 无插件 `android/` 目录。

相对 `901bd61`，`pubspec.yaml` 无差异。`pubspec.lock` 仅 4 处变化：

| 包 / 字段 | `901bd61` | `634d449` |
| --- | --- | --- |
| `jni_flutter` | 1.0.4 | 1.0.4+1 |
| `shared_preferences_android` | 2.4.23 | 2.5.4 |
| `url_launcher_android` | 6.3.30 | 6.3.35 |
| `sdks` | Dart `>=3.11.3 <4.0.0`；Flutter `>=3.41.0` | Dart `>=3.12.0 <4.0.0`；Flutter `>=3.44.0` |

主代理对子报告的修正：锁文件 SDK 下限上调同时来自 `shared_preferences_android 2.5.4` 与 `url_launcher_android 6.3.35`，二者 `pubspec.yaml` 均为 Dart `^3.12.0`、Flutter `>=3.44.0`。子报告只写了 `url_launcher_android 6.3.31+`，不完整。

回退必须成组进行。在 `android.builtInKotlin=true` 下，不能单独把上述两个 Android 插件退回基线版本。完整回退需同时还原 Wrapper、AGP / Kotlin 声明、`builtInKotlin`、app Gradle、两条 CI 和 `pubspec.lock`。

其他记录、本轮未改：

- `fork-release.yml` 没有 `android-apk.yml` 中的 `grep -F 'gradle-9.3.1-bin.zip'`。两条 CI 的 Flutter 3.47.9、JDK 17、SDK 35/36/37.0 和 badging 校验已对齐。该缺口不阻断当前构建。
- `shared_preferences_android 2.5.4` 使用 Pigeon JNI，并带 consumer keep rules。Release 冷启动与旧偏好读取仍未做设备验证。
- 未联网核对 pub.dev 最新版本或 CVE。
- 应用模块未显式声明 Kotlin `compilerOptions`；字节码目标版本依赖 AGP 内置 Kotlin 与 Java 17 `compileOptions` 对齐。

本地证据：`.tmp/verification/m01/t2-plugins.md`、`.tmp/verification/m01/t2-closeout.md`。

## 6. M1 干净归档复现

在 `634d449` 的 `git archive` 干净目录中执行 `flutter pub get --enforce-lockfile`，再按对照 36 → 恢复 37 → 目标 37 → 未签名发行 ARM64 → 恢复 x64 预览构建 Release。主代理随后对 6 个 APK 重新计算 SHA-256，并复核 `aapt dump badging`、`apksigner`、`zipalign -c -P 16` 与 ELF 16 KB 对齐。写本文时再次核对了这 6 个文件的 SHA-256，与下表一致。

预览包名 `org.mewx.wenku8_flutter.source_preview`，发行包名 `io.github.lingszb.wenku8.localreader`。全部产物 `compileSdkVersion='37'`、`sdkVersion:'24'`、`versionName='0.1.9'`、`versionCode='14'`。干净检出结束时 `targetSdk = 37`。锁文件保持 `jni_flutter 1.0.4+1`、`shared_preferences_android 2.5.4`。

| 标签 | ABI | targetSdk | 包名 | SHA-256 | 签名 |
| --- | --- | --- | --- | --- | --- |
| control36-arm64 | arm64-v8a | 36 | source_preview | `E09CE8078ED6F5A091DC7B624AE8D91F98BD0471ED4DD34E3AFF0AA68DAB281C` | Debug `1ba576b596b19e702bd1c6ae5a2eee2fdb1c0b126d2589b22be45f708db508af` |
| control36-x64 | x86_64 | 36 | source_preview | `9A2036FBEA53DDA61CD6C48D85D618C501873119649379178DC6DF7368E86C7F` | 同上 |
| target37-arm64 | arm64-v8a | 37 | source_preview | `FCDC0AF26BB857E147DAC85FE9631251BCE60DDFB51825439214FA007141A858` | 同上 |
| target37-x64 | x86_64 | 37 | source_preview | `6F4E449734D29F71AF96E904317C017D8CB271658F07893D804E62BD5AF465CD` | 同上 |
| unsigned-arm64 | arm64-v8a | 37 | localreader | `7BD957EFDFF127DA577724E2196AA6360A88C8A58B88663138E4F42980FFF6B0` | 未签名，`apksigner` 报 `Missing META-INF/MANIFEST.MF` |
| restore-x64 | x86_64 | 37 | source_preview | `E21E765D07C0B8E6620E97F26A13646515F4A601B730E46E39887F7C9904B6F5` | Debug `1ba576b5…08af` |

6 个 APK 均通过 ZIP 16 KB 对齐，且各有 6 个 ELF 通过 16 KB 对齐。未构建 x64 未签名发行包。

R8：`target37-arm64` mapping 含 `min_api: 24` 与 `io.flutter.plugins.sharedpreferences`。对应 configuration 含 `shared_preferences_android` consumer rules，保留 `kotlin.Unit`、`kotlin.Result`、`kotlin.Result$Failure`、`kotlin.coroutines.Continuation`、`CoroutineSingletons`、`IntrinsicsKt`。mapping 源文件时间仍为首次 ARM64 Release（对照 36）；后续增量构建未改写 mapping，configuration 在后续构建中更新。

签名身份：本轮干净归档预览包使用一套 Debug 证书，SHA-256 为 `1ba576b596b19e702bd1c6ae5a2eee2fdb1c0b126d2589b22be45f708db508af`。此前同提交工作树预览包使用另一套 Debug 证书，SHA-256 为 `137f1cfd451f678cead125298a60951445152a836b8de3adac5e8b411270fd4e`。两套证书不能覆盖安装。本轮 APK 只作为工程复现证据，不作为与既有预览包同签名的升级样本。

Release 构建日志中的 `CupertinoIcons.ttf` tree-shaking 提示是 Flutter 默认图标裁剪信息，不作为失败。

本地证据：`.tmp/verification/m01/closeout/`，含 APK、逐包记录、构建日志、mapping、R8 configuration 与复现脚本。干净归档目录为 `.tmp/verification/m01/clean-634d449`。

## 7. 实际验证与未验证项

已执行：

- 核对任务工作树、分支、HEAD、`origin/feat/android17-v020`、主工作树 `master` 与 `git status --short`。
- 审阅 T1 / T2 子报告，并对照源码、工作流、锁文件和插件缓存修正不完整结论。
- 在 `634d449` 干净归档上复现对照包与目标包，并独立复核 6 个 APK 的哈希、清单、签名状态和 16 KB 对齐。
- 核对 `634d449` 上 PR \#45 的远端检查结果。
- 写本文时再次计算 6 个收口 APK 的 SHA-256，并复查 mapping / R8 keep rules。

未执行或未关闭：

- 设备安装后的功能验收、Android 16 / 17 对照、冷启动、阅读内存、同签名升级样本。
- 设备端旧 `SharedPreferences` 读取，以及 `shared_preferences_android 2.5.4` 在 Release 上的启动行为。
- 本轮收口未重跑 `flutter analyze`、`flutter test`；这两项的既有本地记录和 `634d449` CI 不能替代设备验收。
- M0 第一、三项：0.1.9 设备基线、升级样本、旧目标版本回归与 Android 16 / 17 行为差异。
- M2–M5、T3–T5。
- Issue \#44 清单仍全部未勾选。
- `fork-release.yml` 的 Gradle 分发 grep 缺口未修。
- 未构建 x64 未签名发行包。
- 未在 GitHub 上跑 `fork-release.yml`。
- CI 工作流不做 16 KB 对齐检查；该项仅有本地收口证据。

## 8. 审查时不要误判的边界

- 勾选 M1 第三项，只证明 `634d449` 干净归档可重复构建 ARM64 和 x64 Release，并完成清单与 16 KB 核对。目标版本的设备验收仍待授权。
- 勾选 T1，只证明盘点完成。死代码删除、弃用迁移、皮肤对齐分别属于 T3、T4、T5。
- 勾选 T2，只证明构建迁移、插件静态兼容、锁文件变化和成组回退已审查。设备端插件行为未验。
- 本轮没有把 M0 设备基线补齐，也没有把草稿 PR 转为可合并状态。
- 收口 APK 与更早工作树预览包签名不同，不能拿来做覆盖升级。
- 本地 `.tmp/verification/` 产物用于复核，不随公开文档提交。

## 9. 建议审查结论栏

审查方可在此记录是否接受本轮收口，以及需要退回的具体条目：

- M1 第三项：
- T1 盘点：
- T2 构建与依赖：
- 文档差异是否仅限第 2 节所列文件：
- 仍须保持未完成的设备项与后续阶段：
