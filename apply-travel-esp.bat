@echo off
chcp 65001 >nul
echo ========================================
echo CrossFollow Travel ESP 构建
echo ========================================
echo.
cd /d D:\f4\mod-dev
powershell -NoProfile -ExecutionPolicy Bypass -File .\build-travel-esp.ps1
if errorlevel 1 goto fail
echo.
powershell -NoProfile -ExecutionPolicy Bypass -File .\compile.ps1
if errorlevel 1 goto fail
echo.
echo 完成。在 MO2 启用 CrossFollow-Dev，F4SE 进游戏按 L 测试。
goto end
:fail
echo.
echo 构建失败，请把上面的错误信息发给开发者。
:end
pause
