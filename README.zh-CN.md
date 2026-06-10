# CrossFollow ——《辐射4》准星跟随 NPC Mod

按 **L 键**，玩家角色自动跑向准星瞄准的 NPC 并跟随。NPC 走玩家就走，NPC 停玩家也停。

## 环境要求

| 组件 | 版本 |
|------|------|
| Fallout 4 | 1.10.163 |
| F4SE | 0.6.23+ |
| LL FourPlay | F4SE 社区插件（用于准星检测） |
| Mod Organizer 2 | 推荐 |

## 安装

1. 把 `CrossFollow-Dev/` 文件夹复制到 MO2 的 `mods/` 目录
2. 在 MO2 左侧启用 `CrossFollow-Dev`（放在加载列表靠后位置）
3. 用 **F4SE** 启动游戏
4. 进游戏后，准星对准任意 NPC，按 **L**

## 操作方式

| 输入 | 行为 |
|------|------|
| **L** | 对准 NPC → 开始跟随 |
| **再按 L** | 停止跟随 |
| 移动 / 跳跃 / 潜行 | 停止跟随 |
| ESC / 空格 / 左 Shift | 停止跟随 |

## 行为逻辑

- 玩家通过 `PathToReference` 在 navmesh 上自动导航跑向 NPC
- **每 0.15 秒**重新定向一次——NPC 转弯玩家也跟着转，丝滑不卡
- NPC 停下来 + 玩家进入 **0.6 米**内 → 玩家也停下
- NPC 再次走动 + 间距超过 **3 米** → 玩家自动追上去
- NPC 死亡 / 卸载 / 距离超 **4096 单位** → 自动停止

## 架构概览

```
OnInit / 读档
  → Bootstrap()
    → RegisterForKey(76)          ; L 键
    → RegisterForControl(...)     ; 移动/跳跃作为取消信号
    → 注册 3 个取消键             ; ESC/Space/Shift
    → "跟随模组：已就绪"

按 L → OnKeyDown(76)
  → GetCrosshairNPC()            ; 通过 LL_FourPlay 检测准星目标
  → StartFollowing(target)
    → SetPlayerAIDriven(true)     ; 交控制权给 AI
    → PlaceAtMe XMarkerHeading    ; 在玩家脚下放导航标记
    → StartTimer(0.15s)          ; 启动 FollowTick 循环

FollowTick() [每 0.15s]
  → marker.MoveTo(NPC 位置)
  → gap = player.GetDistance(NPC)
  → gap > 3m        → 追
  → gap ≤ 0.6m + NPC 不动 → 停
  → 追: player.PathToReference(marker, 1.0)   ← 新的 PathToReference 自动中断旧的
```

## 构建

```powershell
# 一键构建 ESP + 编译脚本
cd mod-dev
.\apply-travel-esp.bat

# 或分步执行:
python create-follow-travel-esp.py
powershell -NoProfile -File compile.ps1 -Compiler caprica
```

## 调试

在 `Fallout4Custom.ini` 中启用 Papyrus 日志：

```ini
[Papyrus]
bEnableLogging=1
bEnableTrace=1
bLoadDebugInformation=1
```

日志位置：`我的文档\My Games\Fallout4\Logs\Script\Papyrus.0.log`

搜索 `Follow` 关键词可看到 bootstrap、按键触发、tick 循环、速度变化、停止事件等全链路 trace。

## 项目结构

```
mod-dev/
├── create-follow-travel-esp.py   # Python：构建 ESP (QUST + PACK 记录)
├── compile.ps1                   # Papyrus 编译器封装 (Caprica)
├── apply-travel-esp.bat          # 一键构建脚本
├── config.ps1                    # 路径配置
├── README.md                     # 英文说明
├── README.zh-CN.md               # 中文说明 (本文件)
├── STATUS.md                     # 完整开发日志 + Bug 历史
├── EXPERIENCE.md                 # 经验总结（英文）
└── EXPERIENCE.zh-CN.md           # 经验总结（中文）

CrossFollow-Dev/                        # mod 本体（放 MO2 mods 目录）
├── CrossFollow-Dev.esp                 # Quest + Package 记录
└── Scripts/
    ├── Source/
    │   ├── User/MyMod/FollowQuest.psc  ← 主脚本源码
    │   ├── Quest.psc                   ← stub 声明
    │   ├── Actor.psc                   ← stub 声明
    │   └── Game.psc                    ← stub 声明
    └── User/MyMod/FollowQuest.pex      ← 编译产物
```

## 许可

MIT
