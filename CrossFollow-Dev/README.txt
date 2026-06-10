MyMod-Dev - 跟随 NPC（Travel Package / 引擎原生走路）

操作：
  - 准星对准 NPC + 按 L：开始跟随
  - 跟随中按任意键：停止跟随

机制（CK 手册）：
  - 玩家 Alias(10) 挂 Travel Package → 目标 Marker Alias(11)
  - 脚本只做：marker.MoveTo(NPC) + TryToEvaluatePackage
  - 引擎 NavMesh 持续走路（最像同伴），不是 PathToReference 分段寻路
  - >3m SpeedMult=200，≤3m=120

依赖：
  - F4SE + LL FourPlay（准星检测）
  - MyMod-Dev.esp 须含 Player/Marker Alias + Travel Pack（见下方）

安装：
  1. MO2 启用 MyMod-Dev
  2. 插件列表勾选 MyMod-Dev.esp
  3. F4SE 启动 → 重新读档

ESP（Travel 完整版，FO4Edit 一次即可）：
  当前若只有 217 字节的 minimal ESP，Travel 不会生效，需生成完整 ESP：

  方式 A（推荐，MO2 里操作）：
    1. MO2 → 运行 FO4Edit，只勾选 Fallout4.esm，OK
    2. 菜单 Apply Script → 选 create-follow-travel-esp.pas
       （位于 d:\f4\mod-dev\，需先复制到 FO4Edit\Edit Scripts\）
    3. 看 Messages 窗口应有 Player alias / Travel Pack / Saved 提示
    4. 确认 mod 目录出现 MyMod-Dev.esp（应 >500 字节）

  方式 B（命令行，约 2 分钟，路径勿含空格问题已用 8.3 路径）：
    cd d:\f4\mod-dev
    .\build-travel-esp.ps1

  FO4Edit 若报错路径：注册表仍指向旧盘 H:\F4Mod2，build 脚本已用
  D:\f4\steam\STEAMA~1\common\FALLOU~1\Data 绕过。

编译脚本：
  cd d:\f4\mod-dev
  .\compile.ps1

仅 Quest 占位 ESP（无 Travel）：
  python d:\f4\mod-dev\create-esp.py
