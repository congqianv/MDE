# MDE

极简、纯粹的 macOS 原生 Markdown 阅读与编辑工具。

## 特性

- **默认纯净阅读**：打开软件或任意 `.md` 文件直接进入居中只读阅读模式，防止误触。
- **零干扰无边框画布**：无顶部格式工具栏、默认不展示侧边栏；仅在鼠标移至窗口顶部边缘时轻柔浮现 `阅读 / 编辑 / 分栏` 与深浅色切换按钮。
- **精准深浅色主题**：
  - 深色模式主色：`#272727`
  - 浅色模式主色：`#FFFFFF`
- **三模式自由切换**：支持 **纯净阅读**、**所见即所得编辑** 与 **左右源码分栏** 无缝切换。
- **按需目录与大纲**：按下 `⌘\` 随时呼出/收起文章标题大纲（TOC）与本地文件夹 `.md` 目录树。

## 快捷键

| 快捷键 | 功能 |
| :--- | :--- |
| `⌘O` / `⌘⇧O` | 打开 `.md` 文件 / 打开文件夹 |
| `⌘N` | 新建 Markdown 文档 |
| `⌘S` / `⌘⇧S` | 保存 / 另存为 |
| `⌘E` | 切换 **纯净阅读** / **所见即所得编辑** |
| `⌘1` / `⌘2` / `⌘3` | 纯净阅读 / 所见即所得 / 源码分栏 |
| `⌘⇧L` | 切换深色 (`#272727`) 与浅色 (`#FFFFFF`) |
| `⌘\` | 显示 / 隐藏大纲与文件夹侧边栏 |
| `⌘B` / `⌘I` / `⌘K` | 加粗 / 斜体 / 插入链接（编辑态） |

## 本地构建与打包

无需完整 Xcode，使用 macOS Command Line Tools (`Swift 5.10+`) 即可直接编译打包：

```bash
# 开发编译运行
swift run MDE

# 打包 Release 版 dist/MDE.app 与 dist/MDE.dmg
./scripts/package-dmg.sh
```

## GitHub Actions 自动打包与发版

仓库内置 [`.github/workflows/package.yml`](.github/workflows/package.yml)：

1. **自动发布 Release**：每次推送到 `main` 分支（或在 Actions 页面手动点击 **Run workflow**），自动按 `v1.0.<构建号>` 编译 Universal (`arm64` + `x86_64`) 安装包，并将 `MDE.dmg` 与 `MDE-macOS.zip` 自动发布到 **GitHub Releases**。
2. **自定义版本号**：也可手动推送自定义标签（如 `git tag v2.0.0 && git push origin v2.0.0`）按指定版本号创建 Release。
