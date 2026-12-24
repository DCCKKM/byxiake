把要内置的 APK 直接放到本目录即可（例如 myapp.apk）。

- 支持多个 APK，文件名任意，扩展名必须是 .apk（大小写不敏感）。
- 首次打开 App 时，会自动把这里的每一个 APK 导入分身引擎，
  并按「设置 → 内置APK自动添加数量」创建对应数量的分身。
- 也可以放到 android/app/src/main/assets/builtin/ 下，
  构建脚本 tools/build.sh 会自动把本目录同步过去。
