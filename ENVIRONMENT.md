# 开发环境详细指南

## 环境一览

```
D:\f4\
├── mod-dev\                         ← 开发脚本（你在这里编辑源码、编译、构建 ESP）
│   ├── config.ps1                   ← 路径配置（顶部改 MOD_NAME 切换 mod）
│   ├── compile.ps1                  ← 编译 Papyrus：.psc → .pex（自动选 Caprica）
│   ├── create-follow-travel-esp.py  ← Python 脚本：用 bethkit 直接写 ESP 二进制
│   ├── build-travel-esp.ps1         ← 单独构建 ESP 的 PowerShell 封装
│   ├── apply-travel-esp.bat         ← 一键：ESP + 编译（双击运行）
│   ├── setup-tools.ps1              ← 首次使用：下载 FO4Edit + Caprica
│   ├── setup-script-sources.ps1     ← 首次使用：解包原版 .psc 头文件（~2400 个）
│   ├── STATUS.md                    ← 开发日志 / Bug 历史
│   ├── README.md                    ← 用户说明
│   └── EXPERIENCE.md                ← 经验总结
│
├── Mod Organizer 2\
│   ├── ModOrganizer.exe             ← MO2 主程序
│   └── mods\
│       └── CrossFollow-Dev\               ← 当前开发的 mod
│           ├── CrossFollow-Dev.esp        ← 编译时生成的插件
│           └── Scripts\
│               ├── Source\
│               │   └── User\MyMod\  ← 脚本源码目录
│               └── User\MyMod\      ← .pex 编译产物
│
├── steam\steamapps\common\Fallout 4\
│   ├── Fallout4.exe
│   ├── f4se_loader.exe              ← 用这个启动游戏！
│   └── Data\Scripts\Source\         ← 原版 Papyrus 头文件（编译时的 import 路径）
│
└── tools\
    ├── Caprica\                      ← Papyrus 编译器（无需 CK）
    └── FO4Edit\                      ← xEdit（ESP 编辑器）
```

## 前置工具安装（全新环境执行一次）

### 1. 安装 7-Zip

https://www.7-zip.org/

### 2. 安装 Python

需要 Python 3.8+，并安装依赖：

```powershell
pip install bethkit
```

### 3. 下载 FO4Edit + Caprica

```powershell
cd D:\f4\mod-dev
.\setup-tools.ps1
```

> 约 20MB，十几秒完成。

### 4. 提取原版 Papyrus 头文件

```powershell
.\setup-script-sources.ps1
```

> 约 1 分钟，从 `Fallout4 - Misc.ba2` 中提取 `.pex` 并用 Champollion 反编译为 `.psc`。
> 这一步**非必须**——当前 mod 只引用了少量原版类，Game.psc / Actor.psc 等核心头文件 FO4 自带了。
> 当你需要 extends 更复杂的原版 class 时才需要。

## 日常开发流程

每当你修改了 **脚本** 或 **ESP 结构**，运行以下命令：

### 只改脚本

```powershell
cd D:\f4\mod-dev
.\compile.ps1
```

等价于：

```powershell
& D:\f4\tools\Caprica\Caprica.exe `
    D:\f4\Mod Organizer 2\mods\CrossFollow-Dev\Scripts\Source\User\MyMod\FollowQuest.psc `
    --game fallout4 `
    -i "D:\f4\Mod Organizer 2\mods\CrossFollow-Dev\Scripts\Source;D:\f4\steam\steamapps\common\Fallout 4\Data\Scripts\Source" `
    -o "D:\f4\Mod Organizer 2\mods\CrossFollow-Dev\Scripts" `
    -f D:\f4\tools\Caprica\Institute_Papyrus_Flags.flg
```

编译产物：`Scripts\User\MyMod\FollowQuest.pex`

### 只改 ESP 结构

```powershell
python D:\f4\mod-dev\create-follow-travel-esp.py
```

生成的 `CrossFollow-Dev.esp` 直接放到 `Mod Organizer 2\mods\CrossFollow-Dev\` 下，MO2 即时生效（无需重启 MO2）。

### 一键全部重构建

```powershell
.\apply-travel-esp.bat
```

## 测试

1. **启动 MO2**（`D:\f4\Mod Organizer 2\ModOrganizer.exe`）
2. 左侧列表确认 `CrossFollow-Dev` 已勾选
3. 右上角下拉选 `F4SE`，点 **Run**
4. 进游戏 → 读档 → 对准 NPC → 按 **L**

### 查看日志

每次运行后日志自动写入：

```
%USERPROFILE%\Documents\My Games\Fallout4\Logs\Script\Papyrus.0.log
```

日志实时更新，可以开着 Notepad++ 等编辑器（支持自动刷新）一边玩一边看。

### 游戏内控制台

```
sqv MyMod_FollowQuest    ; 看 quest 状态和 alias 是否填充
```

## 路径自定义

编辑 `config.ps1` 顶部：

```powershell
$Global:F4_ROOT  = 'D:\f4\steam\steamapps\common\Fallout 4'   # FO4 安装目录
$Global:MO2_ROOT = 'D:\f4\Mod Organizer 2'                     # MO2 目录
$Global:TOOLS_ROOT = 'D:\f4\tools'                             # 工具目录
$Global:MOD_NAME   = 'CrossFollow-Dev'                                # mod 名（MO2 mods 下的文件夹名）
```

改 `$MOD_NAME` 即可切换开发目标——这个值在整个 `mod-dev` 里是唯一的可变常量。

## 常见问题

| 问题 | 原因 | 解决 |
|------|------|------|
| `python: command not found` | 未装 Python | `winget install Python.Python.3.12` |
| `ModuleNotFoundError: bethkit` | 未装依赖 | `pip install bethkit` |
| `Compile failed` + 英文报错 | 语法错误 / import 路径缺失 | 看报错行号，对照 `.psc` 检查 |
| MO2 里 F4SE 不显示 | 未配置 MO2 的 F4SE 入口 | MO2 菜单 → 齿轮 → 添加 → 选 `f4se_loader.exe` |
| 游戏里 mod 不生效 | ESP 未加载 / PEX 不是最新 | 检查 MO2 右侧插件勾选 + 重新编译 |
| "准星下没有 NPC" | LL_FourPlay 未安装或版本不对 | 确认 `LL_fourPlay_1_10_163.dll` 在 `Data/F4SE/Plugins/` 下 |
