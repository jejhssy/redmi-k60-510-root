@echo off
setlocal EnableExtensions
cd /d "%~dp0"
chcp 936 >nul 2>nul
title 红米 K60 root + SELinux 宽容（高通 5.10.198 / 5.10.226 / 5.10.236）

rem 支持 Redmi K60（高通）：
rem   5.10.198-android12-9-00085-g226a9632f13d-ab11136126  (V816.0.16.0)
rem   5.10.226-android12-9-00064-gea4a6f067d3f-ab12969919  (OS2.0.220.0)
rem   5.10.236-android12-9-00003-gfb24cf99ad97-ab14313284
rem 用法：双击运行；也可命令行传参  k60_root.bat ksu

set "ADB="
if exist "%~dp0adb.exe" set "ADB=adb.exe"
if not defined ADB (
  where adb >nul 2>nul
  if not errorlevel 1 set "ADB=adb"
)
if not defined ADB if exist "%LOCALAPPDATA%\Android\Sdk\platform-tools\adb.exe" set "ADB=%LOCALAPPDATA%\Android\Sdk\platform-tools\adb.exe"
if not defined ADB (
  echo [-] 没找到 adb，请安装 platform-tools 或把 adb.exe 放到本目录
  pause
  exit /b 1
)

set "TOOL=%~dp0mi_k60_root_nopw"
if not exist "%TOOL%" (
  echo [-] 同目录下缺少 mi_k60_root_nopw
  pause
  exit /b 1
)

"%ADB%" start-server >nul 2>nul
set "SERIAL="
for /f "skip=1 tokens=1,2" %%a in ('"%ADB%" devices 2^>nul') do (
  if "%%b"=="device" if not defined SERIAL set "SERIAL=%%a"
)
if not defined SERIAL (
  echo [-] 没找到已授权 ADB 设备
  "%ADB%" devices
  echo     请插 USB 并打开手机“开发者选项-USB调试”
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

echo [*] 开始提权（关闭 SELinux，约 10~30 秒，最多 150 秒）...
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
  echo [-] 提权失败：漏洞利用是一次性的，重启手机再运行本脚本
  pause
  exit /b 2
)
if /i "%SEL%"=="Permissive" goto :ok
if "%SEL%"=="0" goto :ok
echo [!] 已拿到 root，但 SELinux 不是 Permissive（传 ksu 做 late-load 会切回 Enforcing）
pause
exit /b 0

:ok
echo.
echo [+] 成功：拿到 root，SELinux = 宽容模式（Permissive），重启后失效
echo     之后可用: adb shell su -c "命令"
pause
exit /b 0
