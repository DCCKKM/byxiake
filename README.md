# 安卓侠客 (BYXiaKe)

Flutter 安卓分身多开引擎 —— **无限多开 · 32/64 位双架构 · 内置 APK 自动分身 · 自定义图标 · Android 5.0 ~ 16 全兼容**

---

## 一、功能总览

| 需求 | 实现方式 |
| --- | --- |
| 兼容最新及旧系统 | `minSdk 21`（Android 5.0），`targetSdk 34`（Android 14）；引擎不强制依赖隐藏 API，`Activity#attach` 按参数类型动态适配，5.0 ~ 16 都能跑 |
| 32 / 64 位多开 | 通用 APK 同时打包 `armeabi-v7a + arm64-v8a + x86_64`；插件 `.so` 按当前进程 ABI 解压并由 `PluginClassLoader#findLibrary` 加载；另提供 32 位宿主包（`./tools/build.sh --abi32`）用于跑纯 32 位应用 |
| 无数量限制分身 | `PluginManager.addInstance()` 无上限，实例 ID 递增，每个分身独立沙箱（files/cache/databases/shared_prefs） |
| 内置 APK 自动分身 | `assets/builtin/*.apk` 自动识别；首次打开按「设置 → 自动添加数量」创建 N 个分身 |
| 显示官方网站 | 设置页 / 官网页展示 `https://www.byxiake.com`，支持内嵌 WebView（原生平台视图）与外部浏览器打开 |
| 界面美观 | Material 3 + 渐变头部 + 玻璃卡片 + 6 套主题色 + 深浅色模式 + 启动页 |
| 自定义图标 | ① 设置页「桌面启动图标」5 套内置图标即时切换（activity-alias，无需重装）② 相册图片作为 App 内品牌图标 ③ 构建期 `custom_icon.png` 生成全密度桌面图标 |
| 媲美商用多开助手 | 影子上下文 / 影子 Instrumentation / 桩 Activity / 独立沙箱 / 独立图标 / 独立数据 |

---

## 二、目录结构

```
byxiake/
├── pubspec.yaml
├── custom_icon.png              ← 放这里即可自定义桌面图标（可选）
├── assets/
│   ├── builtin/                 ← ★ 内置 APK 放这里（任意文件名，.apk 结尾）
│   └── images/brand_logo.png
├── lib/
│   ├── main.dart
│   ├── app.dart
│   ├── core/
│   │   ├── constants.dart       ← 官网地址 / 应用名 / 版本号
│   │   ├── bridge.dart          ← Flutter ⇄ 原生 通道
│   │   ├── models.dart
│   │   └── app_state.dart       ← 全局状态（启动流程 / 自动导入内置 APK）
│   └── ui/
│       ├── home_page.dart       ← 首页（渐变头 + 统计 + 应用网格）
│       ├── add_app_sheet.dart   ← 添加应用：已安装 / 内置 / 本地 APK
│       ├── app_detail_page.dart ← 分身管理（增删改 / 启动 / 清数据）
│       ├── settings_page.dart   ← 设置（内置数量 / 主题 / 图标 / 官网 / 引擎）
│       ├── website_page.dart    ← 内嵌官网
│       ├── splash_page.dart
│       ├── theme/app_theme.dart
│       └── widgets/app_widgets.dart
├── tools/
│   ├── build.sh                 ← 一键构建（同步内置 APK → 生成图标 → 打包）
│   ├── set_icon.sh              ← 设置自定义图标
│   └── gen_icons.pl             ← 纯 Perl 图标生成器（已生成好 5 套图标）
└── android/app/src/main/
    ├── AndroidManifest.xml      ← 5 个图标 alias + 10 个桩 Activity
    ├── assets/builtin/          ← build.sh 自动同步
    └── kotlin/com/byxiake/clone/
        ├── CloneApplication.kt
        ├── MainActivity.kt
        ├── bridge/BridgeChannel.kt      ← 全部原生能力
        ├── bridge/WebViewFactory.kt     ← 内嵌浏览器
        ├── engine/AxmlParser.kt         ← 二进制 Manifest 解析
        ├── engine/ShadowContext.kt      ← 影子上下文 + 沙箱重定向
        ├── engine/ShadowInstrumentation.java ← 影子 Instrumentation
        ├── engine/StubActivity.kt       ← 桩 Activity ×10 + 生命周期转发
        ├── engine/PluginClassLoader.kt  ← dex / .so 加载（32/64 位）
        ├── engine/ActivityAttach.kt     ← 反射 attach，跨版本适配
        ├── engine/CloneEngine.kt        ← 启动入口 + 架构检查
        ├── engine/HookManager.kt        ← Intent 重写
        ├── engine/HiddenApi.kt          ← 隐藏 API 绕过（尽力而为）
        ├── plugin/PluginParser.kt       ← APK 解析（图标/包名/ABI/启动组件）
        ├── plugin/PluginManager.kt      ← 插件 + 实例 + 沙箱持久化
        └── util/DeviceUtil.kt
```

---

## 三、构建

环境：Flutter 3.16+ / Dart 3.3+、JDK 17、Android SDK 34。

```bash
cd byxiake
./tools/build.sh                 # 通用包（32+64，推荐）
./tools/build.sh --abi32         # 32 位宿主包（跑纯 32 位应用）
./tools/build.sh --prep          # 只做预处理：同步内置 APK + 生成图标（不需要 Flutter）
```

产物：`build/app/outputs/flutter-apk/app-release.apk`

也可以直接用 Android Studio 打开 `byxiake/` 目录运行。

> ⚠️ 手机上跑 `flutter: inaccessible or not found`（exit 127）是**正常现象**：
> 手机系统本身不带 Flutter SDK。见下一节「没有电脑怎么出包」。

---

## 三·五、没有电脑怎么出包（纯手机用户）

### 方案 A：先用手机做预处理

```bash
cd /sdcard/分析2/byxiake
./tools/build.sh --prep
```

这一步在手机上就能跑通，会把 `assets/builtin/*.apk` 同步到 `android/app/src/main/assets/builtin/`，
并检查/生成桌面图标。

### 方案 B：GitHub Actions 云端出包（无需电脑）

工程里已经放了 `.github/workflows/build-apk.yml`，流程：上传代码 → 云端装 Flutter/JDK17 → 自动构建 → 直接下载 APK。

1. 手机浏览器打开 github.com 注册 / 登录，新建一个仓库（比如 `byxiake`）。
2. 用 MT 管理器把 `分析2/byxiake` 整个目录压缩成 zip，在 GitHub 仓库页面用 **Add file → Upload files** 上传并提交（或装个 Termux 用 git 推）。
3. 仓库 → **Actions** 标签页 → 等 `Build APK` 跑完（约 5~10 分钟）。
4. 点进这次运行 → 页面底部 **Artifacts** → 下载 `byxiake-apk.zip`，解压就是 APK。

**注意（重要）**：GitHub 单个文件限制 100 MB，你现在放进 `assets/builtin/` 的 `8.0.81.apk` 有 283 MB，直接推会失败。三种处理：

- 先用 `./tools/build.sh --prep` 前的状态推仓库 → 即**推送前临时把大 APK 移出 `assets/builtin/`**，云端只构建空壳；
- 或者用 Git LFS（`git lfs track "*.apk"`）再推；
- 或者云端构建时改用手动上传：在 workflow 里加一步用 `gh release upload` 拉取。

> 顺带提醒：内置 283 MB 的 APK 会让最终安装包接近 300 MB。
> 而且首次打开时引擎需要把它从 assets 复制到私有目录再解析，**手机要预留 ≥600 MB 剩余空间**，首次导入会花十几秒，属正常。

### 方案 C：电脑 / 云 IDE

- 电脑：装 Flutter SDK + JDK 17 + Android SDK 34，`cd byxiake && ./tools/build.sh`
- 云 IDE（Gitpod / Replit / Google Colab 等）同样可直接跑上面的命令，跑完在 `build/app/outputs/flutter-apk/` 下载。

### 网络慢时先设镜像

```bash
export PUB_HOSTED_URL=https://pub.flutter-io.cn
export FLUTTER_STORAGE_BASE_URL=https://storage.flutter-io.cn
```

---

## 三·六、推送到 GitHub 并云端出包

仓库：`https://github.com/DCCKKM/byxiake.git`

```bash
# 方式一：一条命令（Termux / 电脑）
GITHUB_TOKEN=ghp_你的token bash tools/push_github.sh

# 方式二：手动
git init -b main && git add -A
git commit -m "feat: 安卓侠客分身引擎"
git remote add origin https://github.com/DCCKKM/byxiake.git
git push -u origin main
```

> ⚠️ **不要用网页上传 zip**：GitHub 不会自动解压，仓库里只会多一个 `byxiake.zip`，
> 没有 `.github/workflows` 就不会触发云端构建。必须走 git 推送。
> 如果仓库里已经躺着一个 zip，`tools/push_github.sh` 会自动用 `--force` 覆盖成真实工程树。

Token 获取：`github.com → Settings → Developer settings → Personal access tokens → Tokens(classic) → 勾选 repo`。

推送成功后：仓库 **Actions** → `Build APK` → 底部 **Artifacts** → 下载 `byxiake-apk.zip`，解压得到
`byxiake-universal.apk`（32+64 通用）和 `byxiake-arm32.apk`（32 位宿主包）。

要让云端打的包带上内置 APK：把 apk 传到 **Releases**（单文件上限 2 GB），复制直链填进
`.github/workflows/build-apk.yml` 顶部的 `BUILTIN_APK_URL`。

---

## 四、内置 APK（重点）

1. 把要做成内置分身的 APK 丢进：

```
byxiake/assets/builtin/你的应用.apk
```

2. `./tools/build.sh` 会自动同步到 `android/app/src/main/assets/builtin/`（也可手动复制过去）。

3. 重新装包后**首次打开**「安卓侠客」：
   - 引擎扫描 `builtin/` 下所有 `.apk`；
   - 逐个解析包名 / 图标 / 版本 / ABI / 启动组件；
   - 按「设置 → 内置安装包 → 自动添加数量」为每个 APK 创建 N 个分身（0 = 关闭）。

4. 首页立刻出现该应用卡片，点进去就是 N 个可独立启动的分身。

> 数量可随时改：设置页滑块 0~10 + 快捷选项（0/1/2/3/5/10），点「立即导入」立即按新数量重建。

---

## 五、自定义图标

**方式 A（App 内，免重装）**
设置 → 应用图标 → 桌面启动图标 → 点「图标 1~5」任意一套，`activity-alias` 即时切换（部分桌面需要几秒刷新，或重启桌面）。

**方式 B（App 内，品牌图标）**
设置 → 自定义品牌图标 → 从相册选择图片，会替换首页 Logo / 启动页 Logo。

**方式 C（构建期，彻底自定义）**

```bash
./tools/set_icon.sh 我的图标.png      # 会复制成 custom_icon.png
./tools/build.sh
```

构建时 Gradle 任务 `generateLauncherIcons` 会用 `javax.imageio` 生成 mdpi/hdpi/xhdpi/xxhdpi/xxxhdpi 全部密度（含圆形版），无需任何外部依赖。

---

## 六、分身引擎原理（简版）

```
点「启动分身」
   └─ CloneEngine.launch()
        ├─ 读取插件 APK → 目标启动组件
        ├─ 按当前进程 ABI 解压 .so
        ├─ 生成桩 Intent（10 个桩轮询，避免单实例冲突）
        └─ startActivity(StubActivityN)
             └─ BaseStubActivity.onCreate()
                  ├─ 取出真正的目标 Intent + 分身 ID
                  ├─ ShadowContext  → 资源 / 类加载器 / 数据目录全部指向沙箱
                  ├─ PluginClassLoader → DexClassLoader + findLibrary(自定义 .so 路径)
                  ├─ ActivityAttach → 反射调用 Activity#attach（按参数类型适配各版本）
                  ├─ 插件 Activity.onCreate()
                  └─ adoptContentView() → 接管插件视图到宿主的窗口
```

- **隔离**：每个分身独立 `files/cache/databases/shared_prefs`，互不干扰；
- **多开**：同一 App 的多个分身使用不同沙箱目录 + 不同 SharedPreferences 前缀；
- **32/64 位**：`.so` 按 ABI 解压到插件目录，`findLibrary` 优先命中；宿主进程是 64 位时只能跑 64 位插件——这时 UI 会明确提示「该应用架构与当前进程不匹配」，并建议用 32 位宿主包；
- **内部跳转**：插件里 `startActivity` 会经过 `ShadowInstrumentation` 被重写成桩 Activity，再启动新的桩实例。

### 与商用方案的差异说明

本引擎定位"轻量影子引擎"，能稳定跑通绝大多数工具类/轻量应用，但相较 VirtualApp / 双开助手这类重型虚拟化：
- 不支持插件四大组件全代理（ContentProvider / Service / Broadcast 仅走宿主进程）；
- 插件 Activity 视图由桩 `setContentView` 接管，个别深度定制 Window 的应用可能出现布局异常；
- 未做 IO 重定向（`java.io.File` 级别的路径改写），部分硬编码绝对路径的应用可能读不到自己以前的数据。

需要 100% 隔离（含直装、多用户、沙箱 IO）时，商用做法是 `VirtualApp` 级别的完整虚拟化或 Work Profile（设备管理器方案）。

---

## 七、常见问题

**Q：为什么点击应用详情里的「启动」没反应？**
A：看设置页「分身引擎」的架构提示。若显示"与当前进程不匹配"，说明插件是 32 位而宿主是 64 位，用 `./tools/build.sh --abi32` 出 32 位宿主包即可。

**Q：内置 APK 放了但首页没显示？**
A：① 确认扩展名是小写 `.apk`；② 确认已重新构建/安装（assets 是打进 APK 的静态资源）；③ 到「设置 → 内置安装包」看"已识别内置 APK：N 个"，为 0 说明没进包。

**Q：切换桌面图标没效果？**
A：部分桌面（MIUI、HarmonyOS）会缓存图标，等几秒或重启桌面试试；`activity-alias` 方案要求至少保留一个 alias 处于启用状态，代码里已经保证。

**Q：能不能改官网地址？**
A：`lib/core/constants.dart` → `AppConst.website` / `websiteDisplay`，改完重新构建即可。

---

## 八、许可

仅用于个人学习与自有应用测试环境使用。
