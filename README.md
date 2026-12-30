# CnPlugin64

面向 64 位 PL/SQL Developer 的 CnPlugin 功能重写项目，使用 Free Pascal 和 Lazarus。

## 下载与安装

下载 [CnPlugin64 1.0.1 Windows x64 安装包](https://github.com/happy6310/CnPlugin64/raw/v1.0.1/releases/CnPlugin64-1.0.1-win64.zip)。将压缩包直接解压到 PL/SQL Developer 安装目录下的 `PlugIns` 文件夹。解压后目录如下。

```text
PlugIns/
  CnPlugin64.dll
  CnPlugin64/
    CnPlugin.ini
    sqlite3.dll
    *.bmp
```

退出并重新启动 64 位 PL/SQL Developer，在 Tools → Configure Plug-Ins 中启用 CnPlugin64。已有配置时请先备份 `CnPlugin64/CnPlugin.ini`，避免覆盖个人快捷模板。

## 界面与使用

插件菜单提供注释、取消注释、重连、批量添加引号、建表注释、脚本收藏、只读切换和查找等操作。

1.0.1 为 11 个命令注册了专用图标。下图来自 Windows 实际运行界面。详见[版本说明](docs/release-1.0.1.md)。

![插件菜单](docs/images/menu.png)

启动页可设置启动时打开的 SQL 文件及是否执行。

![启动设置](docs/images/startup.png)

快捷键页可维护触发词和模板，选择 SPACE 或 TAB。例如输入 `if` 后按所选键即可展开模板。`|` 表示光标位置，`VK_ENTER` 表示换行。

![快捷模板](docs/images/shortcuts.png)

更多操作见[操作说明](CnPlugin64/操作说明.md)。

## 使用源码和编译

源码位于 `CnPlugin64/`，`.lpi` 是 Lazarus 项目，`.lpr` 是 DLL 入口，`.pas` 是实现，`.lfm` 是窗体资源。

### Windows 编译

安装 Lazarus 和支持 x86_64-win64 的 Free Pascal。用 Lazarus 打开 `CnPlugin64/CnPlugin64.lpi`，选择 Win64 目标和 Release 构建模式，执行 Build。将生成的 DLL 命名为 `CnPlugin64.dll`，按上面的目录结构部署。运行脚本库需要 64 位 `sqlite3.dll`。

### macOS 交叉编译

准备 Lazarus、Free Pascal 和 Win64 交叉编译工具链。构建脚本默认从 `~/fpc-toolchain` 查找便携工具链，可用 `FPC_TOOLCHAIN` 指定位置。

```bash
FPC_TOOLCHAIN=/path/to/fpc-toolchain ./CnPlugin64/build.sh release
```

构建成功后生成 `CnPlugin64/CnPlugin64.dll`。在类 Unix 环境中，使用以下命令把最新 DLL 和资源打包到 `releases/`。需要安装 `zip`。

```bash
bash scripts/package.sh 1.0.1
```

## 兼容性

仅供 64 位宿主使用。脚本收藏目前使用 SQLite，尚不兼容原版 Access MDB 文件。Windows 高 DPI 和宿主回调行为需在实际 PL/SQL Developer 环境中验证。截图来自用户的 Windows 配置界面。
