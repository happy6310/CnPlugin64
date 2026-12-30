# CnPlugin64

面向 64 位 PL/SQL Developer 的 CnPlugin 功能重写项目，使用 Free Pascal 和 Lazarus。

## 功能

- SQL 注释、取消注释、批量添加引号和只读切换
- 快捷模板，支持 SPACE / TAB 触发和光标标记
- 启动 SQL 文件配置、查找全部、数据库重连
- 表结构查询、注释生成和 RTF 文档导出
- SQLite 脚本收藏库及中英文配置界面

## 源码与构建

源码位于 `CnPlugin64/`。使用 Lazarus、Free Pascal 和 Win64 编译工具链执行 `CnPlugin64/build.sh release`。脚本支持通过 `FPC_TOOLCHAIN` 指定交叉编译工具链目录。也可在 Windows 上使用 Lazarus 打开 `CnPlugin64.lpi`，选择 Win64 目标构建。

## 安装

将编译得到的 `CnPlugin64.dll` 放入 PL/SQL Developer 的 `PlugIns` 目录，将配套资源放入 `PlugIns/CnPlugin64/`。脚本库需要 64 位 `sqlite3.dll`。重启 PL/SQL Developer 并启用插件。

## 使用与限制

参见[操作说明](CnPlugin64/操作说明.md)。脚本库目前使用 SQLite，尚不兼容原版 Access MDB。Windows 上的宿主集成及高 DPI 界面效果仍需实际验证。仓库不包含原版插件二进制文件或数据库。
