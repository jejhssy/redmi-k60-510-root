@echo off
setlocal EnableExtensions
cd /d "%~dp0"
chcp 936 >nul 2>nul
title 一键 root + SELinux 宽容（红米 K60 高通 5.10.236）

rem 仅用于 Redmi K60（高通）5.10.236，内核 build fb24cf99ad97 / ab14313284
rem 用法：双击即可；也可传参数，例如 k60_root.bat ksu

set "ADB="
if exist "%~dp0adb.exe" set "ADB=adb.exe"
if not defined ADB (
  where adb >nul 2>nul
  if not errorlevel 1 set "ADB=adb"
)
if not defined ADB if exist "%LOCALAPPDATA%\Android\Sdk\platform-tools\adb.exe" set "ADB=%LOCALAPPDATA%\Android\Sdk\platform-tools\adb.exe"
if not defined ADB (
  echo [-] 没找到 adb：请安装 platform-tools 并加入 PATH，或把 adb.exe 放到本目录
  pause
  exit /b 1
)

set "TOOL=%~dp0mi_k60_root_nopw"
if not exist "%TOOL%" (
  echo [-] 同目录下缺少 mi_k60_root_nopw，请把整个压缩包解压后再运行
  pause
  exit /b 1
)

"%ADB%" start-server >nul 2>nul
set "SERIAL="
for /f "skip=1 tokens=1,2" %%a in ('"%ADB%" devices 2^>nul') do (
  if "%%b"=="device" if not defined SERIAL set "SERIAL=%%a"
)
if not defined SERIAL (
  echo [-] 没有找到已授权的 ADB 设备
  "%ADB%" devices
  echo     请打开 USB 调试，手机上点“允许”，再重新运行
  pause
  exit /b 1
)

echo [*] 设备序列号: %SERIAL%
set "MODEL="
set "KREL="
for /f "usebackq delims=" %%i in (`"%ADB%" -s %SERIAL% shell getprop ro.product.model 2^>nul`) do set "MODEL=%%i"
for /f "usebackq delims=" %%i in (`"%ADB%" -s %SERIAL% shell uname -r 2^>nul`) do set "KREL=%%i"
echo     型号: %MODEL%
echo     内核: %KREL%
echo [*] 推送工具...
"%ADB%" -s %SERIAL% push "%TOOL%" /data/local/tmp/mi_k60_root_nopw
if errorlevel 1 (
  echo [-] push 失败
  pause
  exit /b 1
)
"%ADB%" -s %SERIAL% shell chmod 755 /data/local/tmp/mi_k60_root_nopw

echo [*] 开始提权并关闭 SELinux（约 10~30 秒，最多等 150 秒）...
"%ADB%" -s %SERIAL% shell /data/local/tmp/mi_k60_root_nopw %*

set "IDOUT="
set "SEL="
for /f "usebackq delims=" %%i in (`"%ADB%" -s %SERIAL% shell su -c id 2^>nul`) do set "IDOUT=%%i"
for /f "usebackq delims=" %%i in (`"%ADB%" -s %SERIAL% shell su -c getenforce 2^>nul`) do set "SEL=%%i"
echo.
echo [*] id      : %IDOUT%
echo [*] SELinux : %SEL%
echo "%IDOUT%" | findstr /c:"uid=0" >nul
if errorlevel 1 (
  echo.
  echo [-] 提权失败：漏洞触发是一次性的，请重启手机后再运行本脚本重试
  pause
  exit /b 2
)
if /i "%SEL%"=="Permissive" goto :ok
if "%SEL%"=="0" goto :ok
echo [!] 已拿到 root，但 SELinux 不是 Permissive（如果参数带了 ksu，late-load 会切回 Enforcing）
pause
exit /b 0

:ok
echo.
echo [+] 成功：已 root，SELinux = 宽容模式（Permissive），重启后失效
echo     之后可用: adb shell su -c "命令"
pause
exit /b 0
