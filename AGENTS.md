# Agent 操作手册

> 本文档是给 AI Agent（Cursor / Claude Code 等）的工作协议。  
> 详细环境信息见 `ENVIRONMENT.md`。

## 项目目标

为 Fallout 4 编写一个 Papyrus 模组：**按 L 键让玩家自动跟随准星 NPC**。

## 目录结构速览

```
D:\f4\
├── mod-dev\                              ← 开发脚本（Agent 工作区）
│   ├── config.ps1                        ← 路径配置（唯一的路径变量入口）
│   ├── compile.ps1                       ← 编译 Papyrus（默认编译 FollowQuest.psc）
│   ├── create-follow-travel-esp.py       ← Python 构建 ESP（bethkit 库）
│   ├── apply-travel-esp.bat              ← 一键：ESP + 编译
│   ├── README.md / README.zh-CN.md       ← 用户文档
│   ├── STATUS.md                         ← 开发日志
│   ├── EXPERIENCE.md / EXPERIENCE.zh-CN.md ← 经验总结
│   ├── ENVIRONMENT.md                    ← 环境详解
│   └── AGENTS.md                         ← 本文档
│
├── Mod Organizer 2\mods\CrossFollow-Dev\       ← mod 本体
│   ├── CrossFollow-Dev.esp                     ← 插件（Python 生成）
│   └── Scripts\
│       ├── Source\User\MyMod\FollowQuest.psc ← *** 主脚本（Agent 编辑此文件） ***
│       ├── Source\Quest.psc              ← stub：自定义部分 Quest 的 native 声明
│       ├── Source\Actor.psc              ← stub
│       ├── Source\Game.psc               ← stub
│       ├── Source\ObjectReference.psc    ← stub（含 MoveToNearestNavmeshLocation）
│       ├── Source\UI.psc                 ← stub
│       └── User\MyMod\FollowQuest.pex    ← 编译产物
│
├── steam\steamapps\common\Fallout 4\
│   ├── f4se_loader.exe                   ← 用这个启动
│   └── Data\Scripts\Source\              ← 原版 Papyrus 头文件（编译时的 import 源）
│
└── tools\
    ├── Caprica\Caprica.exe               ← Papyrus 编译器
    └── FO4Edit\                          ← xEdit
```

## 核心约束

### 1. 路径约定

所有脚本都从 `D:\f4` 为根。`config.ps1` 中定义了所有路径变量：

```
MOD_DIR = D:\f4\Mod Organizer 2\mods\CrossFollow-Dev
GAME_SOURCE = D:\f4\steam\steamapps\common\Fallout 4\Data\Scripts\Source
CAPRICA = D:\f4\tools\Caprica\Caprica.exe
```

### 2. Stub 体系

`CrossFollow-Dev\Scripts\Source\` 下放有自定义 stub 文件（Quest.psc / Actor.psc / Game.psc / UI.psc / ObjectReference.psc），它们**只声明了脚本用到的 native 函数**，不是完整类定义。编译时 Caprica 会同时搜索：
1. `CrossFollow-Dev\Scripts\Source\`（优先，里面的 stub 会覆盖同名类）
2. `Fallout 4\Data\Scripts\Source\`（原版完整类）

**严禁**修改 Fallout 4 安装目录下的任何 `.psc`。

### 3. 编译命令

```powershell
# 默认编译 FollowQuest.psc
powershell -NoProfile -File compile.ps1 -Compiler caprica

# 编译指定文件
powershell -NoProfile -File compile.ps1 -Compiler caprica -File "User\MyMod\FollowQuest.psc"
```

编译失败时查看 Caprica 的具体错误行号。常见：
- `Mismatched input '...' expecting ...` → 语法错误
- `Attempted to use an invalid value as a value` → Caprica 认为某个 native 函数无返回值但你用了它的返回值（比如 `RegisterForRemoteEvent` 在 Caprica 的解析里有问题）
- `Unknown type 'XXX'` → import 路径找不到这个类
- `Unresolved function name 'X'` → 某个 native 函数在用到的 stub 里没声明。**去对应的 Source\X.psc stub 文件里补上，或去原版 Source\X.psc 查真实签名**。本次 `MoveToNearestNavmeshLocation` 就因此报过错

### 4. ESP 构建

```powershell
python D:\f4\mod-dev\create-follow-travel-esp.py
```

ESP 结构在 `create-follow-travel-esp.py` 中定义，用 `bethkit` 库直接做二进制读写。当前结构：
- TES4 record（header）
- QUST record（quest：Start Game Enabled, Stage 0 + Stage 10, 2 aliases）
- PACK record（Travel Package：从 0x249038 模板克隆 + patch PKDT/PLDT/CTDA）

## 日志调试

### 查看 Papyrus 日志

```powershell
# 搜索 CrossFollow 相关日志
rg "Follow" "F:\wodewendang\My Games\Fallout4\Logs\Script\Papyrus.0.log"
```

日志文件约定：
- `Papyrus.0.log` = 最近一次会话
- `Papyrus.1.log` = 上一次
- `Papyrus.2.log` = 再上一次
- 以此类推

### 日志关键模式

| 日志内容 | 含义 |
|----------|------|
| `Follow: quest not running` | Quest 未自动启动（ESP 可能有问题） |
| `Follow: ready` | Bootstrap + 按键注册完成 |
| `Follow: Bootstrap completed` | 首次初始化完成 |
| `OnKeyDown keyCode=76` | L 键按下 ✓ |
| `starting follow for [Actor <...>]` | StartFollowing 被调用 |
| `Follow: stage set, marker ready` | SetCurrentStageID + marker 创建成功 |
| `tick - gap=XXX speed set` | FollowTick 每 0.15s 触发 |
| `OnKeyDown keyCode=87` | W 键（Forward control 也触发） |
| `stopping follow, cleaned up` | 正常退出跟随 |
| `path failed, marker moved=XXX` | PathToReference 返回 false，寻路失败 |
| 全无日志 | ESP 未加载或 quest 未启动 |

### 典型 Bug 排查路径

```
1. 无 "ready" → ESP 未加载 / quest 不是 Start Game Enabled / OnInit 未触发
2. "ready" 但无 OnKeyDown → RegisterForKey 注册失败（上限耗尽）
3. OnKeyDown 触发但人不走 → API 选错（Package 对玩家无效）
4. gap 持续增大 → 玩家没在移动 → AI 驱动层无响应
5. 走走停停 → PathToReference 是 latent 函数，不能用 While 阻塞
6. 原地抽搐不动 → marker 落在 navmesh 外 / 高频打断耗尽引擎重试预算
```

## 当前方案的技术要点

### 玩家移动：PathToReference + Timer 中断 + Navmesh 守卫

- `PathToReference(target, speed)` — native latent 函数，命令 Actor 沿 navmesh 走向目标
- 是 latent（阻塞式），必须用 **Timer 中断** 实现实时换向
- Timer 间隔 0.15s，每次 tick：
  1. `marker.MoveTo(NPC 当前位置)`
  2. `marker.MoveToNearestNavmeshLocation()` — **关键**，确保目标永远在可达 navmesh 上
  3. 计算 `GetMarkerMoved()`：marker 位移 < 64 units → **跳过本次重定向**，让上一次路径自然完成
  4. 仅当 marker 确实移动了才调 `player.PathToReference(marker, 0.95)`
  5. `0.95` 而非 `1.0` — 避免 PathToReference 边界值被判无效

### 防抽搐机制详解（Bug 12 经验）

**症状**：NPC 站在墙边/台阶边缘时，玩家原地抖动弹跳，一步也走不动。

**四层根因**：
| 层 | 原因 | 参考 |
|----|------|------|
| marker 落在 navmesh 外 | `MoveTo(NPC, offset)` 把 marker 放在 NPC 脚下，但角落/边缘可能在 navmesh 外 | CK Wiki `MoveToNearestNavmeshLocation` |
| 不检查返回值 | `PathToReference` 返回 `false`（无法构建路径）但未读取，下 tick 立刻重试 | CK Wiki `PathToReference` |
| 0.15s 太频繁 | 引擎内部只有 3 次寻路重试额度，每秒 6.7 次 PathToReference 瞬间耗尽 | Steam 社区 (navmesh 3 tries) |
| Speed 1.0 边界值 | 有效范围 0→1，`1.0` 踩在边界，部分引擎版本可能判无效 | CK Wiki 参数文档 |

**修复**：
1. `UpdateFollowMarkerNearNpc()` 后追加 `MoveToNearestNavmeshLocation()`
2. `FollowTick()` 中检查 `PathToReference` 返回值，失败时记录日志不重复调用
3. 新增 `GetMarkerMoved()` — 只有 marker 位移 ≥ 64 units 才重定向，减少不必要的路径打断
4. Speed 改为 `0.95`

**教训**：
- `MoveTo` 不保证目标在 navmesh 上 — 必须显式调 `MoveToNearestNavmeshLocation`
- latent 函数被 Timer 高频打断 = 引擎内部重试三次后彻底放弃 = 抽搐
- 不要每 tick 都打断路径，只在目标**显著移动**时才重定向

### 交互：F4SE RegisterForKey + RegisterForControl

- `RegisterForKey(76)` 注册 L 键
- `RegisterForControl("Forward")` 等注册移动控件（用于取消跟随）
- **不要注册超过 ~10 个键** — F4SE 有内部上限

### 准星检测：LL_FourPlay

- `LL_FourPlay.LastCrossHairRef()` 返回准星瞄准的 ObjectReference
- 需要 `LL_fourPlay_1_10_163.dll` 在 `Data/F4SE/Plugins/`

### AI 控制：SetPlayerAIDriven

- `Game.SetPlayerAIDriven(true)` 交控制权给 AI
- `Game.SetPlayerAIDriven(false)` 恢复玩家控制
- 只在跟随期间设为 true，停止后立即恢复

## Agent 执行检查清单

每次有人报告 "L 键无效" 或 "跟随不动" 时：

1. [ ] 读 `Papyrus.0.log`，搜 `Follow` 关键词
2. [ ] 根据日志内容定位到上面的排查表
3. [ ] 检查 `FollowQuest.psc` 是否最新版本
4. [ ] 执行 `compile.ps1` 确保 PEX 是最新的
5. [ ] 如果需要改 ESP，修改 `create-follow-travel-esp.py` 后执行
6. [ ] 更新 `STATUS.md` 记录新发现的 Bug 和修复
7. [ ] 确认所有改动后通知用户"重新进游戏测试"

**抽搐/原地不动专项检查：**

1. [ ] 检查 `FollowTick()` 中是否调了 `MoveToNearestNavmeshLocation`
2. [ ] 检查 `FollowTick()` 中是否读了 `PathToReference` 返回值
3. [ ] 确认 marker 位置守卫 (`GetMarkerMoved`) 存在且阈值合理 (64 units)
4. [ ] 确认 Speed 参数不是 `1.0`（应为 `0.95`）
5. [ ] 如果问题持续，考虑把 `TimerInterval` 从 0.15 提升到 0.25，降低引擎寻路压力
