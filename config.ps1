# Fallout 4 Mod 开发环境路径配置
# 修改 MOD_NAME 即可切换要编译的 mod

$Global:F4_ROOT      = 'D:\f4\steam\steamapps\common\Fallout 4'
$Global:MO2_ROOT     = 'D:\f4\Mod Organizer 2'
$Global:TOOLS_ROOT   = 'D:\f4\tools'
$Global:MOD_DEV_ROOT = 'D:\f4\mod-dev'

# 当前开发的 mod（对应 MO2/mods 下的文件夹名）
$Global:MOD_NAME     = 'CrossFollow-Dev'

$Global:MOD_DIR      = Join-Path $MO2_ROOT "mods\$MOD_NAME"
$Global:GAME_SOURCE  = Join-Path $F4_ROOT 'Data\Scripts\Source'
$Global:VANILLA_SOURCE = Join-Path $TOOLS_ROOT 'script-sources\vanilla'
$Global:CAPRICA      = Join-Path $TOOLS_ROOT 'Caprica\Caprica.exe'
$Global:FO4EDIT      = Join-Path $TOOLS_ROOT 'FO4Edit\xFOEdit64.exe'

# Bethesda 官方编译器（安装 Creation Kit 后自动生效）
$Global:CK_COMPILER  = Join-Path $F4_ROOT 'Papyrus Compiler\PapyrusCompiler.exe'
$Global:CK_FLAGS     = Join-Path $F4_ROOT 'Papyrus Compiler\Institute_Papyrus_Flags.flg'
$Global:PAPYRUS_FLAGS = Join-Path $TOOLS_ROOT 'Caprica\Institute_Papyrus_Flags.flg'

function Get-ModImportPaths {
    param([string]$ModDir = $Global:MOD_DIR)

    $llfpSource = Get-ChildItem (Join-Path $Global:MO2_ROOT 'mods') -Directory -ErrorAction SilentlyContinue |
        Where-Object { Test-Path (Join-Path $_.FullName 'Scripts\Source\User\LL_FourPlay.psc') } |
        ForEach-Object { Join-Path $_.FullName 'Scripts\Source' } |
        Select-Object -First 1

    $mcmSource = Get-ChildItem (Join-Path $Global:MO2_ROOT 'mods') -Directory -ErrorAction SilentlyContinue |
        Where-Object { Test-Path (Join-Path $_.FullName 'Scripts\Source\User\MCM.psc') } |
        ForEach-Object { Join-Path $_.FullName 'Scripts\Source' } |
        Select-Object -First 1

    $paths = @(
        (Join-Path $ModDir 'Scripts\Source')
        $Global:GAME_SOURCE
    )

    if ($mcmSource) { $paths += $mcmSource }
    if ($llfpSource) { $paths += $llfpSource }

    # Full vanilla decompiled headers (slow). Enable when extending complex base-game types.
    # $paths += $Global:VANILLA_SOURCE

    # Only include other mods when explicitly needed; scanning every mod folder is slow.
    # Uncomment below to auto-add all mod script sources:
    # $modsRoot = Join-Path $Global:MO2_ROOT 'mods'
    # if (Test-Path $modsRoot) {
    #     Get-ChildItem $modsRoot -Directory | ForEach-Object {
    #         $src = Join-Path $_.FullName 'Scripts\Source'
    #         if ((Test-Path $src) -and ($src -ne (Join-Path $ModDir 'Scripts\Source'))) {
    #             $paths += $src
    #         }
    #     }
    # }

    ($paths | Select-Object -Unique) -join ';'
}
