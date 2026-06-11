# Fallout 4 玩家跟随 NPC Mod 开发经验总结

## 概述

实现一个看似简单的功能：**按 L 键让玩家角色自动跟随准星瞄准的 NPC**，用了 5 轮迭代、11 个 Bug，踩遍了 FO4 Papyrus + F4SE + ESP 二进制结构的坑。以下是过程中每条弯路和对应教训。

---

## 1. 脚本层面的坑

### 1.1 Native 函数签名必须与引擎一致

**问题**：自写 stub 文件来绕过 Caprica 编译缺失的原版类时，给 `SetCurrentStageID` 写了 `Bool Function SetCurrentStageID(...)`。

**后果**：`If !Self.SetCurrentStageID(10)` 期望从 VM 栈读一个 Bool，但引擎原生是 void 返回——栈上没有返回值，读出来的是垃圾。Papyrus 日志报 `Mismatched types`，函数调用栈被污染。

**教训**：写 stub 时必须查 CK Wiki 确认每个 native 函数的真实返回类型，不能猜。void 函数在 Papyrus 里就是 `Function` 前缀，不带类型。

### 1.2 RegisterForRemoteEvent 返回 Bool

**问题**：`RegisterForRemoteEvent` native 返回 `bool`，但不接收返回值直接丢弃。

**后果**：引擎打包返回值时找不到目标变量，日志报 `Mismatched types assigning to ::nonevar`。虽不致命，但污染日志并增加调试噪音。

**教训**：所有 native 函数——即使你不需要返回值——只要返回类型不是 void，都应该用变量接收。

### 1.3 F4SE RegisterForKey 有注册上限

**问题**：为了"按任意键取消跟随"，循环注册了 256 个按键 (`RegisterForKey(0)` 到 `RegisterForKey(255)`)。

**后果**：256 次注册耗尽了 F4SE 的内部上限，后续 `RegisterForKey(76)`（L 键）静默失败——日志显示 "跟随模组：已就绪"，但 L 键永远不触发。这是最隐蔽的 Bug。

**教训**：
- F4SE 按键注册有上限，不要大量注册。
- 按键取消用 `RegisterForControl`（移动、跳跃、冲刺等控件）覆盖面更广且零消耗。
- 只给少数几个控件覆盖不到的键（ESC、Space、Shift）走 `RegisterForKey`。

### 1.4 PathToReference 是 latent 函数

**问题**：用 While 循环 + 阻塞式 `PathToReference` 驱动玩家移动。

**后果**：玩家走到 NPC **旧位置**后才返回，此时 NPC 早就走远了。玩家走一段、停一下、重新算路、再走——走停走停。

**教训**：`PathToReference` 的 Notes 明确写了 _"This function is latent. It will suspend the script's execution until the path is either complete or failed"_

正确用法是用 **高频 Timer 中断上一个 PathToReference**：

```
OnTimer (0.15s):
  marker.MoveTo(NPC)         ← NPC 最新位置
  player.PathToReference()   ← 新的调用自动中断旧的 → 实时换向
```

### 1.5 TryToEvaluatePackage 对玩家无效

**问题**：整个初版方案的核心假设：给 Quest alias 绑 Travel Package → `SetPlayerAIDriven(true)` → `TryToEvaluatePackage()` → 玩家自动走向 marker。

**后果**：脚本通知正常、SpeedMult 设置了、Timer tick 触发——但玩家原地不动。gap 从 134 涨到 862，说明 AI 根本没在处理 Travel Package。

**根因**：FO4 的 Package 系统是为 NPC 设计的。玩家即使 `SetPlayerAIDriven`，也不会走 NPC 那一套 Package 栈。正确的玩家移动 API 是 `PathToReference`。

**教训**：设计之前先确认 API 的适用范围。不要假设 NPC 可用的机制对玩家同样有效。

---

## 2. ESP 二进制层面的坑

### 2.1 模板 Package 的标志位是地雷

**问题**：从 `BoS_TravelToLinkedRefWeaponDrawn` (0x249038) 模板复制 PACK 记录时，原样复制了 PKDT 标志。

**后果**：模板标志含 `0x00800000` (Weapon Drawn) —— 要求持武器才执行包。包不会激活。

**修复**：PKDT 标志手工设为：

```
Always Run (0x2000)
| Must Complete (0x04)
| Must Reach Location (0x02)
| Allow Swimming (0x40000)
| Allow Falls (0x80000)
| No Combat Alert (0x08000000)
```

**教训**：从模板克隆 ESP 记录时，**必须**检查并手动覆盖标志位。模板是为特定场景（NPC 战斗）设计的，标志组合不通用。

### 2.2 CTDA 条件的位置很重要

**问题**：CTDA（条件）数据追加在所有子记录之后（POBA/POEA/POCA 之后）。

**后果**：引擎解析 PACK 记录时，CTDA 应该在过程树（procedure tree）之前。放错位置导致条件在解析流程中不可见或延迟生效。

**教训**：ESP 子记录的顺序不是随意的。CTDA 必须插入到 POBA/POEA/POCA 之前。

### 2.3 DNAM 结构必须精确

**问题**：最初 DNAM 设为 12 bytes，FO4 规范是 8 bytes。

**后果**：引擎解析失败，`Quest.Start()` 返回 false，quest 无法初始化。

**修复**：

```
flags(1) + priority(1) + pad(2) + delay(4) = 8 bytes
```

**教训**：ESP 二进制结构不同版本长度不同，必须以 FO4 CK Wiki / xEdit 文档为准。

### 2.4 Quest 需要 Stage 0 (Startup Stage) 才能正确初始化

**问题**：只有 Stage 10（跟随激活阶段），缺少 Stage 0。

**后果**：引擎初始化 quest 时需要启动阶段来运行 `OnInit()`，缺少导致 quest 虽然 "Start Game Enabled" 但 `OnInit` 不触发。

**修复**：添加 `Stage 0`，`QSDT=1` 标记为 Start Up Stage。

---

## 3. 调试方法论

### 3.1 Papyrus 日志是唯一的眼睛

FO4 没有 IDE 调试器，没有断点，没有变量监视。唯一的信息来源是 `Papyrus.0.log`。

关键配置：

```ini
[Papyrus]
bEnableLogging=1
bEnableTrace=1      # 没有这一行，Debug.Trace 不会输出
bLoadDebugInformation=1
```

### 3.2 日志驱动的调试流程

1. 在 **每个函数入口 / 出口 / 分支** 加 `Debug.Trace`
2. 尤其要在 `OnKeyDown`、`OnTimer`、状态切换处加
3. 日志中有 trace → 代码执行到了 → 找下一层
4. 日志中无 trace → 代码没执行到 → 往前追溯注册或条件
5. 日志有 trace 但行为不对 → 就是这层的逻辑/API 有问题

### 3.3 典型案例

"跟随模组：已就绪"出现 → Bootstrap + 按键注册完成。  
按 L 无任何日志 → `OnKeyDown` 未触发 → 按键注册失败 → 根因在 `RegisterForKey` 被 256 次调用耗尽上限。

"开始跟随 NPC"出现但人不动 → `StartFollowing` 执行完成 → AI 驱动层无响应 → 根因在 Package/Travel 机制不适用于玩家 → 换 `PathToReference`。

gap 递增 → 玩家没在走 → AI 驱动无变化 → 根因在标志位 (Weapon Drawn)。

### 3.4 分层排查

| 症状 | 检查层 |
|------|--------|
| 无任何日志 | ESP 未加载、quest 未启动、游戏没开 Papyrus 日志 |
| 有 ready 但按键无响应 | F4SE 按键注册上限 / 注册逻辑 |
| 按键触发但无 follow 日志 | LL_FourPlay 未安装 / GetCrosshairNPC 条件拦截 |
| follow 日志有但人不走 | Package 层面（PKDT 标志）/ API 选择错误 |
| 人走走停停 | PathToReference 是 blocking → 不能放 while 里 |

---

## 4. 核心教训总结

1. **API 要查适用范围** — NPC 能用的 Package 系统对玩家无效。不要假设通用性。
2. **Native 签名一个字都不能错** — void/Bool 搞反会污染 VM 调用栈。
3. **ESP 二进制结构不能偷懒复制** — 模板的标志、子记录顺序、结构体长度都要逐项验证。
4. **F4SE 不是无限资源** — RegisterForKey 有上限，RegisterForControl 是更好的替代。
5. **Latent 函数的行为要理解透** — `PathToReference` 会阻塞，必须用 Timer 中断实现实时换向。
6. **日志驱动开发** — 在 Papyrus 环境里，`Debug.Trace` 是你唯一的调试器。每一层都要埋点。

## 5. 运行时 Bug 修复记录（v1.1）

### 5.1 Timer 驱动的 PathToReference 寻路拒绝服务攻击（Bug 12）

**问题**: `FollowTick()` 每 0.15s 无条件调用 `PathToReference`。当玩家靠近移动中的 NPC（3m 内），timer 的高频重定向不断中断引擎内部的寻路状态机。

**结果**: 引擎内部寻路只有 3 次重试额度。每秒 6.7 次重定向几乎瞬间耗尽。玩家原地抽搐抖动，看起来像癫痫发作。

**修复**: 新增 `ShouldRedirectFollow()` 守卫，追踪 marker 位置（`_LastMarkerX/Y/Z`）。仅在 marker 位移 ≥16 单位时才发起新路径。首次 tick 必重定向，后续 tick 按需。

**教训**: 寻路 API 有内部状态。高频 `PathToReference` 调用不只是浪费 CPU——它们会耗尽引擎的重试额度并导致可见的物理 bug。基于实际位移的节流是必需的，不是可选的。

### 5.2 存读档导致的数值污染（Bug 13）

**问题**: `_SavedPlayerSpeedMult` 在跟随开始时捕获、结束时恢复。但该值可能已被其他 mod 修改（如 200 而非 100），污染值在跟随间持续存在。

**结果**: 停止跟随后玩家速度异常快（SpeedMult=200），只能重启游戏解决。

**修复**: 完全删除保存值机制。`RestorePlayerSpeed()` 改为硬编码常量 `DefaultSpeedMult`（100）。

**教训**: 在 mod 共存环境下，不能信任任何已保存的 actor value 是干净的。优先硬编码恢复目标。缓存外部状态的变量是反模式，除非有保证的重置机制。
