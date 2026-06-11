# Fallout 4 Mod 开发环境搭建指南

> 本文档写给 AI Agent（Cursor / Claude Code 等），指导如何从零搭建一个 Fallout 4 Papyrus Mod 的开发和编译环境。
> 本文档与 `AGENTS.md`（操作协议）配套使用。

---

## 目录结构约定

```
D:\f4\
├── steam\steamapps\common\Fallout 4\     ← 游戏本体
│   ├── f4se_loader.exe                   ← F4SE 启动器
│   └── Data\Scripts\Source\              ← 原版 Papyrus 头文件（编译时的 import 源）
│
├── Mod Organizer 2\                       ← MO2 管理器
│   ├── ModOrganizer.exe
│   └── mods\                              ← 所有 mod 放在这
│
├── tools\                                 ← 开发工具集（不通过 MO2 管理）
│   ├── Caprica\                           ← Papyrus 编译器（推荐使用）
│   │   ├── Caprica.exe
│   │   └── Institute_Papyrus_Flags.flg
│   ├── Champollion\                       ← PEX → PSC 反编译器（逆向分析用）
│   ├── FO4Edit\                           ← ESP/ESM 编辑（xEdit）
│   │   ├── xFOEdit64.exe
│   │   └── BSArch64.exe                 ← BA2 解包工具
│   └── script-sources\                    ← 反编译的原版脚本头文件（可选，编译慢）
│       └── vanilla\
│
└── mod-dev\                               ← 开发辅助脚本（本文档所在目录）
    ├── config.ps1                          ← **核心**：所有路径变量定义
    ├── compile.ps1                         ← 编译脚本（支持 Caprica / CK 编译器）
    ├── new-mod.ps1                         ← 快速创建新 mod 模板
    ├── setup-tools.ps1                     ← 下载/安装工具
    ├── setup-script-sources.ps1             ← 从游戏 ba2 提取原版脚本
    ├── create-follow-travel-esp.py          ← Python ESP 构建（bethkit 库）
    ├── AGENTS.md                           ← AI Agent 操作协议
    └── ENVIRONMENT.md                      ← 本文档
```

---

## 环境需求

| 工具 | 必需？ | 用途 |
|------|--------|------|
| **Fallout 4 + DLC** | ✅ | 游戏本体 |
| **F4SE** (f4se.silverlock.org) | ✅ | 脚本扩展 |
| **Mod Organizer 2** | ✅ | Mod 管理器 |
| **Caprica** (Papyrus 编译器) | ✅ | 编译 `.psc` → `.pex` |
| **FO4Edit (xEdit)** | 推荐 | ESP 查看/编辑 |
| **Champollion** | 推荐 | 反编译别人的 mod 学 API |
| **7-Zip** | 推荐 | 解压 ba2 等 |
| **Python 3** (含 `pip install bethkit`) | 可选 | 用 Python 构建 ESP |

---

## Phase 1：确认游戏和工具已就绪

### 1.1 验证游戏安装路径

```
D:\f4\steam\steamapps\common\Fallout 4\Fallout4.exe
D:\f4\steam\steamapps\common\Fallout 4\f4se_loader.exe
D:\f4\steam\steamapps\common\Fallout 4\Data\Scripts\Source\
```

### 1.2 验证编译工具

```
D:\f4\tools\Caprica\Caprica.exe
D:\f4\tools\FO4Edit\xFOEdit64.exe
D:\f4\tools\Champollion\Champollion.exe
```

如果 Caprica 不存在，从 https://github.com/Orvid/Caprica/releases 下载 `Caprica.zip`，解压到 `D:\f4\tools\Caprica\`。`Institute_Papyrus_Flags.flg` 可以从 CK 的 `Papyrus Compiler\` 目录复制，或从 `D:\f4\tools\Caprica\` 下的示例生成。

---

## Phase 2：理解 config.ps1（所有路径的唯一定义点）

`D:\f4\mod-dev\config.ps1` 定义了整个项目的路径变量。**任何脚本都应通过 source 它来获取路径，不要硬编码。**

```powershell
# 核心路径
$F4_ROOT      = 'D:\f4\steam\steamapps\common\Fallout 4'   # 游戏目录
$MO2_ROOT     = 'D:\f4\Mod Organizer 2'                     # MO2 目录
$TOOLS_ROOT   = 'D:\f4\tools'                               # 工具目录
$MOD_DEV_ROOT = 'D:\f4\mod-dev'                             # 开发脚本目录

# 当前开发的 mod（修改此变量切换项目）
$MOD_NAME     = 'CrossFollow-Dev'                           # MO2/mods 下的文件夹名

# 派生路径
$MOD_DIR      = "$MO2_ROOT\mods\$MOD_NAME"                  # mod 根目录
$GAME_SOURCE  = "$F4_ROOT\Data\Scripts\Source"              # 原版头文件
$CAPRICA      = "$TOOLS_ROOT\Caprica\Caprica.exe"           # 编译器
$FO4EDIT      = "$TOOLS_ROOT\FO4Edit\xFOEdit64.exe"         # xEdit
```

---

## Phase 3：创建新 Mod

### 3.1 建目录结构

用 `new-mod.ps1` 快速生成模板：

```powershell
powershell -NoProfile -File D:\f4\mod-dev\new-mod.ps1 -Name "My Awesome Mod" -AuthorPrefix MyMod
```

生成结构：

```
MO2\mods\Dev-My Awesome Mod\
├── meta.ini                            ← MO2 识别
└── Scripts\
    ├── Source\User\MyMod\MyMod_MainScript.psc   ← 主脚本模板
    └──                                      ← 编译产物 .pex 会输出到这
```

### 3.2 切换到新 Mod

编辑 `D:\f4\mod-dev\config.ps1`，改 `$MOD_NAME`：

```powershell
$Global:MOD_NAME = 'Dev-My Awesome Mod'
```

---

## Phase 4：写 Papyrus 脚本

### 4.1 脚本结构

```papyrus
Scriptname User:MyMod:MyScript extends Quest

Event OnInit()
    Debug.Trace("MyMod: loaded", 0)
EndEvent
```

### 4.2 关键约定

- **所有 import 来自**：
  1. `$MOD_DIR\Scripts\Source\`（你的 mod 的脚本，优先级最高）
  2. `$F4_ROOT\Data\Scripts\Source\`（原版头文件）
  3. 自动检测的 MCM / LL_FourPlay 等 mod 的脚本

- **Custom Stub 文件**：如果需要非标准 native 函数签名，在 `$MOD_DIR\Scripts\Source\` 下放同名 `.psc` stub 文件，它们会覆盖原版。

- **严禁修改** `$F4_ROOT\Data\Scripts\Source\` 下的任何文件。

---

## Phase 5：编译

```powershell
# 编译默认目标（FollowQuest.psc）
powershell -NoProfile -File D:\f4\mod-dev\compile.ps1 -Compiler caprica

# 编译指定文件
powershell -NoProfile -File D:\f4\mod-dev\compile.ps1 -Compiler caprica -File "User\MyMod\MyScript.psc"

# 用 Creation Kit 编译器（需安装 CK）
powershell -NoProfile -File D:\f4\mod-dev\compile.ps1 -Compiler ck
```

### 5.1 编译失败常见错误

| 错误 | 含义 | 修复 |
|------|------|------|
| `Unknown type 'XXX'` | import 路径找不到这个类 | 检查 config.ps1 的 import 路径 |
| `Unresolved function name 'X'` | native 函数在 stub 里没声明 | 去对应的 stub `.psc` 补上，或去原版 Source 查真实签名 |
| `Mismatched input '...' expecting ...` | 语法错误 | 检查括号、分号 |
| `The file 'X.pex' is already in use` | 上次编译产物被锁定 | 关掉游戏重试 |

---

## Phase 6：ESP 构建（可选）

### Python 方式

```powershell
# 安装依赖
pip install bethkit

# 运行构建
python D:\f4\mod-dev\create-follow-travel-esp.py
```

ESP 结构在 `.py` 中定义，用 `bethkit` 做二进制读写。

### xEdit 方式

```
MO2 右上运行 xFOEdit64.exe
→ 右键 New File → 选 Fallout4.esm 为 Master
→ 添加 QUST / ARMO / ALCH 等 record
→ Ctrl+S 保存
```

---

## Phase 7：在 MO2 中测试

1. 确保 `$MOD_NAME` 文件夹在 `MO2\mods\` 下
2. MO2 左侧勾选启用
3. MO2 右上选择 `F4SE` 启动
4. 查看 `F:\wodewendang\My Games\Fallout4\Logs\Script\Papyrus.0.log`（日志）
5. 控制台 `sqv <quest_id>` 查看 quest 状态

---

## 调试流程

```
无日志 → ESP 未加载 → 检查 MO2 右侧 Plugins 列表
"ready" 无响应 → 按键注册失败 → F4SE RegisterForKey 上限
触发但逻辑不对 → 读 Papyrus.0.log 看 stack trace
编译过但游戏报错 → 检查 native 函数签名是否匹配引擎
```

---

## 附加工具用法

### FO4Edit 查看别人的 mod

```
MO2 右上运行 xFOEdit64.exe
→ 只勾选目标 mod → OK
→ 展开树形结构查看 record
```

### Champollion 反编译

```powershell
# 反编译单个 .pex 看 API
D:\f4\tools\Champollion\Champollion.exe "path\to\SomeMod.pex"
```

### BSArch 解包原版资源

```powershell
# 列出 ba2 内容
D:\f4\tools\FO4Edit\BSArch64.exe "D:\f4\steam\steamapps\common\Fallout 4\Data\Fallout4 - Meshes.ba2" -l

# 提取 ba2
D:\f4\tools\FO4Edit\BSArch64.exe "source.ba2" "output_dir" -e
```
