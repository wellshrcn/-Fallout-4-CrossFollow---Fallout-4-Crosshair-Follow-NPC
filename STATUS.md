# CrossFollow 状态文档 (2026-06-10)

https://falloutck.uesp.net/wiki/Main_Page 
https://papyrus.bellcube.dev/fallout4/
这是mod开发手册


## 项目概述

Fallout 4 模组：按 L 键跟随准星瞄准的 NPC，使用 PathToReference + Timer 实时换向实现丝滑伴随式跟随移动。

## 目录结构

```
d:\f4\
├── mod-dev/                          # 开发自动化脚本
│   ├── config.ps1                    # 路径配置（F4_ROOT, MO2_ROOT, MOD_NAME 等）
│   ├── compile.ps1                   # Papyrus 编译脚本（默认编译 FollowQuest.psc）
│   ├── build-travel-esp.ps1          # 调用 create-follow-travel-esp.py 构建 ESP
│   ├── create-follow-travel-esp.py   # *** Python 构建 ESP 的主脚本 ***
│   ├── apply-travel-esp.bat          # 一键构建：ESP + 编译
│   ├── setup-tools.ps1               # 工具安装脚本
│   └── STATUS.md                     # 本文档
├── Mod Organizer 2\
│   └── mods\CrossFollow-Dev\               # MO2 加载的模组目录
│       ├── CrossFollow-Dev.esp             # *** 插件文件（由 Python 生成） ***
│       └── Scripts\
│           ├── Source\User\MyMod\FollowQuest.psc  # *** 主逻辑脚本 ***
│           ├── Source\Quest.psc      # 自定义 stub（引擎原生类型声明）
│           ├── Source\Game.psc       # 自定义 stub
│           ├── Source\Actor.psc      # 自定义 stub
│           └── FollowQuest.pex       # 编译后的脚本
└── tools\                            # Caprica, FO4Edit 等工具
```

## 关键 FormID 常量

| 常量 | 值 | 说明 |
|------|---|------|
| `QUEST_FORM_ID` | `0x00000801` | Quest 记录 FormID（ESP 内） |
| `PACK_FORM_ID` | `0x00000800` | Travel Package 记录 FormID（ESP 内） |
| `TRAVEL_TEMPLATE_ID` | `0x249038` | 模板 Package：`BoS_TravelToLinkedRefWeaponDrawn` |
| `MARKER_FORM_ID` | `0x0000003B` (十进制 59) | XMarkerHeading 静态对象 |
| `SPEED_MULT_FORM_ID` | `0x000002DA` (十进制 730) | SpeedMult Actor Value |
| `ALIAS_PLAYER_ID` | 10 | 玩家 ReferenceAlias 索引 |
| `ALIAS_MARKER_ID` | 11 | 跟随标记 ReferenceAlias 索引 |
| `STAGE_FOLLOWING` | 10 | "正在跟随"阶段 |

## ESP 结构（QUST 记录）

`create-follow-travel-esp.py` 构建的 Quest 记录包含：

### DNAM (8 bytes)
```
flags:  0x01       → Start Game Enabled（自动启动，无需手动 Start()）
priority: 60
pad:    0x0000
delay:  0.0
```

### 阶段 (Stages)
- **Stage 0** (Startup Stage, QSDT=1)：启动阶段，引擎初始化 quest 时自动运行
- **Stage 10** (QSDT=0)：跟随激活阶段，Travel Package 的 CTDA 条件检查此阶段

### Alias
1. **Player Alias** (id=10, FNAM=0x08 unique actor)
   - `ALUA=0x00000007` → PlayerCharacter
   - `ALPC=PACK_FORM_ID` → 绑定 Travel Package
2. **Marker Alias** (id=11, FNAM=0x01 empty/optional)
   - 脚本通过 `ForceRefTo()` 动态填充 XMarker

### Travel Package (PACK 记录)
- 从模板 `0x249038` 克隆子记录
- `PLDT` 类型改为 8（linked ref alias），指向 marker alias (id=11)
- `CTDA` 条件：`GetStage == 10`（quest 在跟随阶段时才激活）

## 脚本逻辑流程

### 启动流程
```
OnInit() / OnPlayerLoadGame()
  → Bootstrap()
    → InitDistanceConstants()
    → EnsureQuestRunning()      [仅日志检查，quest 已 Start Game Enabled]
    → InitFollowControls()
       → RegisterForKey(76)     [L 键]
       → RegisterFollowCancelKeys()   [所有键用于取消跟随]
       → RegisterFollowCancelControls() [移动/跳跃等控件用于取消]
       → Notification: "跟随模组：已就绪"
```

### 开始跟随 (按 L 键)
```
OnKeyDown(keyCode=76)
  → GetCrosshairNPC()          [LL_FourPlay.LastCrossHairRef() 获取准星目标]
  → StartFollowing(target)
    → InitDistanceConstants()
    → SetCurrentStageID(10)        [激活 Travel Package 条件]
    → EnsureFollowMarker()         [PlaceAtMe XMarker + ForceRefTo alias]
    → 保存 SpeedMult 原始值
    → BeginPlayerFollowAI()        [SetPlayerAIDriven(true) + EvaluatePackage]
    → UpdateFollowMarkerNearNpc()  [marker.MoveTo(NPC, offset)]
    → FollowTravelUpdate()         [核心更新 + TryToEvaluatePackage]
    → StartTimer(0, TIMER_RETARGET)
```

### 每帧跟随更新 (OnTimer → FollowTick → FollowTravelUpdate)
```
FollowTravelUpdate()
  → 检查 NPC 存活/加载
  → RefreshTargetMovement()        [计算 NPC 移动增量]
  → UpdateFollowMarkerNearNpc()    [marker 跟随 NPC 位置]
  → 距离检查 (FollowMaxDistance=4096)
  → ShouldKeepFollowing(gap)
     → gap > FollowStopDistance    → true
     → gap > FollowTight*0.9       → true
     → TargetIsMovingAway()        → true (NPC 在奔跑/冲刺/位移)
     → 否则停止（但不退出跟随，仍 TryToEvaluatePackage）
  → ApplyFollowSpeed(gap)
     → gap > FollowTight(3m) → SpeedMult=200
     → gap ≤ FollowTight(3m) → SpeedMult=120
  → SetPlayerAIDriven(true)
  → playerAlias.TryToEvaluatePackage()  [持续评估 AI Package]
```

### 停止跟随 (任意按键/控件)
```
OnKeyDown → StopFollowing()
OnControlDown → StopFollowing()
  → SetCurrentStageID(0)        [回到 stage 0，Travel Package 条件失效]
  → EndPlayerFollowAI()         [SetPlayerAIDriven(false) + EvaluatePackage(true)]
  → _FollowMarker.Disable() + Delete()
  → markerAlias.Clear()
  → RestorePlayerSpeed()
```

## 关键 Papyrus stub 签名

### Quest.psc
```papyrus
Bool Function Start() Native          ; 返回值 Bool，引擎可能因 alias 填充失败返回 false
Bool Function IsRunning() Native
Function SetCurrentStageID(Int aiStageID) Native  ; void 返回（引擎原生无返回值）
Alias Function GetAlias(int aiAliasID) Native
```

### Game.psc
```papyrus
Function SetPlayerAIDriven(bool abAIDriven) Global Native  ; void 返回
Actor Function GetPlayer() Global Native
Form Function GetFormFromFile(int aiFormID, string asFilename) Global Native
```

## Bug 修复历史

### Bug 1: Mismatched types assigning to variable named "::nonevar"
- **原因**: `Quest.Start()` 引擎返回 `Bool`，但脚本用 `Self.Start()` 不接收返回值，VM 抛出类型不匹配
- **修复**: stub 改为 `Bool Function Start() Native`，脚本用 `If !Self.Start()` 接收

### Bug 2: "quest Start() failed" — Quest 启动失败
- **原因**: `Quest.Start()` 返回 false
- **根因分析** (CK Wiki):
  1. DNAM 结构错误：原 12 bytes，FO4 规范是 8 bytes (`flags:1 + priority:1 + pad:2 + delay:4`)
  2. 缺少 Stage 0 (Startup Stage)：引擎要求 quest 有启动阶段才能正确初始化
  3. Alias 填充失败：非 StartGameEnabled quest 的 Player alias 可能在 Start() 时尚未填充
- **修复**:
  1. DNAM 改为 8 bytes，`flags=0x01` (Start Game Enabled)
  2. 添加 Stage 0，`QSDT=1` (Start Up Stage)
  3. Quest 设为 Start Game Enabled，引擎自动启动，脚本不再调用 `Self.Start()`
  4. 脚本改用 `SetCurrentStageID(10)` 单步完成"启动 + 激活跟随"

### Bug 3: ALST (Alias Storage) 为 0
- **原因**: Python 构建脚本中 ALST 值写错
- **修复**: 正确设为 ALIAS_PLAYER_ID=10 和 ALIAS_MARKER_ID=11

### Bug 4: Marker alias FNAM=0 (required) 导致无法 Clear
- **修复**: FNAM 改为 `0x00000001` (empty fill, optional)

### Bug 5: PLDT 子记录内容错误
- **原因**: PLDT 数据类型和 alias 指向未正确 patch
- **修复**: `patch_pldt_alias_data` 直接修改 PLDT data bytes，type→8, alias→11

### Bug 6: 按下 L 无响应 — 256 个按键注册耗尽 F4SE RegisterForKey 上限
- **原因**: `RegisterFollowCancelKeys()` 循环注册了 256 个按键 (0~255)，F4SE 在上限耗尽后 `RegisterForKey(76)` 的 L 键注册静默失败
- **修复**: `cancelKeys` 从 256 个缩减为 3 个（ESC/Space/LeftShift），主要取消手段依赖 `RegisterForControl`

### Bug 7: 按下 L 后直接取消 — W(87) 在 cancelKeys 中与移动冲突
- **原因**: W(87) 被加入 `cancelKeys`，L 开始跟随 → 用户按 W 移动 → 触发 `OnKeyDown(87)` → 进入 `If _IsFollowing → StopFollowing()` 分支
- **修复**: 从 `cancelKeys` 中移除 W(87)，只用 `OnControlDown("Forward")` 来取消

### Bug 8: SetCurrentStageID 类型错误导致 VM 调用栈污染
- **原因**: `Quest.psc` stub 声明 `Bool Function SetCurrentStageID(...)`，但引擎原生为 void。`If !Self.SetCurrentStageID(10)` 从调用栈读取垃圾值作为 Bool，虽碰巧通过但会污染栈
- **修复**: `Quest.psc` stub 改为 `Function SetCurrentStageID(Int) Native`（void），脚本中所有 `Bool _ = Self.SetCurrentStageID(...)` 改为直接调用

### Bug 9: BeginPlayerFollowAI 用 false 参数 resetAI 不刷新 Package
- **原因**: `akPlayer.EvaluatePackage(False)` 保留当前 AI 状态，不强制重新评估包栈。FO4 面板不保证 Travel Package 从静止状态开始导航
- **修复**: 改为 `akPlayer.EvaluatePackage(True)`，完整重置 AI 状态后重新评估包栈
- **说明**: 参考 [CK Wiki](https://falloutck.uesp.net/wiki/EvaluatePackage_-_Actor)，`True` 参数表示"完全重置并重新开始"，相当于 `ResetAI` 的效果

### Bug 10: Travel Package PKDT 标志复制了模板的 Weapon Drawn，缺少 Must Complete
- **症状**: 脚本通知"开始跟随 NPC"，tick 正常触发、SpeedMult 设了、TryToEvaluatePackage 调了，但玩家完全不动，gap 持续增大
- **原因**: 模板 `BoS_TravelToLinkedRefWeaponDrawn` (0x249038) 的 PKDT 标志含 `0x00800000` (Weapon Drawn) 且缺少 `0x00000004` (Must Complete) / `0x08000000` (No Combat Alert)。"Weapon Drawn" 要求角色持武器才执行包，玩家触发后 AI 实际上拒绝执行移动
- **修复**:
  1. PKDT 标志改为 `0x080C2006` = Always Run + Must Complete + Must Reach + Allow Swim + Allow Falls + No Combat Alert
  2. CTDA 从过程记录之后移到 POBA/POEA/POCA 之前（引擎正确的读取顺序）

### Bug 12: 玩家在跟随 NPC 3 米内抽搐抖动
- **症状**: 玩家接近 NPC（3m 内）时原地抽搐抖动或弹跳，无法正常跟随
- **根因**: 每 0.15s Timer tick 无条件调用 `PathToReference`，即使 NPC 原地不动。引擎内部只有 3 次寻路重试额度，每秒 ~6.7 次重定向瞬间耗尽 → 引擎放弃寻路 → 抽搐。
- **修复**:
  1. 新增 `ShouldRedirectFollow()` 守卫函数：仅在 marker 显著位移（≥16 units）时才发起新的路径请求
  2. 新增 marker 位置追踪：`_LastMarkerX/Y/Z` + `_HasMarkerSample` + `GetMarkerMoved()`
  3. 首次 tick 必重定向（`_HasMarkerSample=false`），之后只有 NPC 实际移动时才重定向
- **效果**: 有效重定向频率从每秒 6.7 次降至仅在 NPC 移动时触发，节省约 90% 的无谓寻路调用

### Bug 13: 停止跟随后玩家跑速异常快
- **症状**: 停止跟随后玩家跑步速度极快（SpeedMult 显示 200 而非 100）
- **根因**: `_SavedPlayerSpeedMult` 在保存时可能已被污染（如被其他 mod 改成 200），`RestorePlayerSpeed()` 恢复时直接写回被污染的值
- **修复**: `RestorePlayerSpeed()` 改为硬编码恢复到 `DefaultSpeedMult`（100），不再依赖可能被污染的保存值。同时删除不再使用的 `_SavedPlayerSpeedMult` 变量

### Bug 11: CTDA 条件追加在过程记录之后，引擎可能无法读取
- **原因**: 原 `build_pack_record` 在 `for` 循环结束后 `rec.add_subrecord("CTDA", ...)`，此时 CTDA 排在 POBA/POEA/POCA 之后
- **修复**: 改为在碰到第一个 POBA/POEA/POCA 签名时插入 CTDA，保证 CTDA 在过程记录之前

## 构建命令

```powershell
# 一键构建（ESP + 编译）
cd d:\f4\mod-dev
.\apply-travel-esp.bat

# 单独构建 ESP
powershell -NoProfile -File build-travel-esp.ps1

# 单独编译脚本
powershell -NoProfile -File compile.ps1 -Compiler caprica -File "User\MyMod\FollowQuest.psc"
```

## 调试指南

### 查看日志

**日志路径：**
```
F:\wodewendang\My Games\Fallout4\Logs\Script\Papyrus.0.log
```
`Papyrus.0.log` 是最近一次游戏会话的日志。之前的会话依次为 `Papyrus.1.log`, `Papyrus.2.log`...

**启用 Papyrus 日志（需要 ini 配置）：**

在 `F:\wodewendang\My Games\Fallout4\Fallout4Custom.ini` 中添加：
```ini
[Papyrus]
bEnableLogging=1
bEnableTrace=1
bLoadDebugInformation=1
bEnableProfiling=0
```

如果文件不存在则创建。`bEnableTrace=1` 才会输出 `Debug.Trace()` 的内容。

关键日志关键词: `MyMod`, `已就绪`, `开始跟随`, `跟随启动失败`, `quest Start() failed`, `F3000801`

### 游戏内控制台
```
sqv MyMod_FollowQuest    # 查看 quest 状态和 alias 填充情况
```

### 已知检查点
- 读档后应看到通知 "跟随模组：已就绪" → 说明 Bootstrap 和按键注册成功
- 按 L 键对准 NPC 应看到 "开始跟随 NPC" → 说明 SetCurrentStageID 和 marker 创建成功
- 跟随中按任意键应看到 "已停止跟随" → 说明取消逻辑正常
- 如果没有任何 MyMod 日志 → ESP 未加载或 quest 未启动

### 需要注意的约束
- 默认无 LL_FourPlay 日志输出；`LL_FourPlay.LastCrossHairRef()` 需要 LL FourPlay 模组正确安装
- SpeedMult (FormID 730) 是引擎内置 Actor Value，修改后影响玩家移动速度
- `SetPlayerAIDriven(true)` 后玩家完全由 AI 控制，按任意键需要先 `SetPlayerAIDriven(false)`
- Travel Package 依赖 `TryToEvaluatePackage()` 持续刷新，否则 AI 可能停止响应
- `RetargetInterval=0.25` 秒，标记位置每 0.25 秒更新一次
