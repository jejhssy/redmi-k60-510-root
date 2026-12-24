@echo off
setlocal EnableExtensions
cd /d "%~dp0"
chcp 936 >nul 2>nul
title K60 抓日志（提权失败 / 重启时用）

set "ADB="
if exist "%~dp0adb.exe" set "ADB=adb.exe"
if not defined ADB (
  where adb >nul 2>nul
  if not errorlevel 1 set "ADB=adb"
)
if not defined ADB if exist "%LOCALAPPDATA%\Android\Sdk\platform-tools\adb.exe" set "ADB=%LOCALAPPDATA%\Android\Sdk\platform-tools\adb.exe"
if not defined ADB (
  echo [-] 没找到 adb
  pause
  exit /b 1
)

"%ADB%" start-server >nul 2>nul
set "SERIAL="
for /f "skip=1 tokens=1,2" %%a in ('"%ADB%" devices 2^>nul') do (
  if "%%b"=="device" if not defined SERIAL set "SERIAL=%%a"
)
if not defined SERIAL (
  echo [-] 没有已授权的 ADB 设备，请先连好手机再运行
  "%ADB%" devices
  pause
  exit /b 1
)

set "OUT=%~dp0k60_diag"
if not exist "%OUT%" mkdir "%OUT%"
echo [*] 设备: %SERIAL%
echo [*] 日志目录: %OUT%

rem ---------- 1) 先抓一次本次开机以来的日志 ----------
"%ADB%" -s %SERIAL% shell "ls -l /data/local/tmp/" > "%OUT%\ls_tmp_before.txt" 2>&1
"%ADB%" -s %SERIAL% shell "cat /data/local/tmp/r226k.log" > "%OUT%\r226k_before.log" 2>&1
"%ADB%" -s %SERIAL% shell "cat /data/local/tmp/r198k.log" > "%OUT%\r198k_before.log" 2>&1
"%ADB%" -s %SERIAL% shell "cat /data/local/tmp/r236k2.log" > "%OUT%\r236k2_before.log" 2>&1
"%ADB%" -s %SERIAL% shell "cat /data/local/tmp/rootd_dbg.log" > "%OUT%\rootd_before.log" 2>&1
"%ADB%" -s %SERIAL% shell "cat /data/local/tmp/k60_root.log" > "%OUT%\k60_root_before.log" 2>&1
"%ADB%" -s %SERIAL% shell "ls -l /sys/fs/pstore/" > "%OUT%\pstore_ls.txt" 2>&1
"%ADB%" -s %SERIAL% shell "cat /sys/fs/pstore/console-ramoops* /sys/fs/pstore/pmsg-ramoops* /proc/last_kmsg" > "%OUT%\pstore_before.txt" 2>&1
(
  echo --- model ---
  "%ADB%" -s %SERIAL% shell getprop ro.product.model
  echo --- device ---
  "%ADB%" -s %SERIAL% shell getprop ro.product.device
  echo --- release ---
  "%ADB%" -s %SERIAL% shell getprop ro.build.version.release
  echo --- display ---
  "%ADB%" -s %SERIAL% shell getprop ro.build.display.id
  echo --- incremental ---
  "%ADB%" -s %SERIAL% shell getprop ro.build.version.incremental
  echo --- fingerprint ---
  "%ADB%" -s %SERIAL% shell getprop ro.build.fingerprint
  echo --- uname ---
  "%ADB%" -s %SERIAL% shell uname -a
  echo --- /proc/version ---
  "%ADB%" -s %SERIAL% shell cat /proc/version
  echo --- selinux ---
  "%ADB%" -s %SERIAL% shell getenforce
  echo --- cmdline ---
  "%ADB%" -s %SERIAL% shell cat /proc/cmdline
  echo --- perf_paranoid ---
  "%ADB%" -s %SERIAL% shell cat /proc/sys/kernel/perf_event_paranoid
) > "%OUT%\device.txt" 2>&1

echo [*] 上一次的 r226k.log 内容：
type "%OUT%\r226k_before.log"
type "%OUT%\r198k_before.log"

rem ---------- 2) 边跑边抓 kernel logcat ----------
"%ADB%" -s %SERIAL% logcat -c >nul 2>nul
start "" /b cmd /c ""%ADB%" -s %SERIAL% logcat -b kernel -v threadtime > "%OUT%\kernel_logcat.txt" 2>&1"
start "" /b cmd /c ""%ADB%" -s %SERIAL% logcat -b main -b system -b crash -v threadtime > "%OUT%\android_logcat.txt" 2>&1"
ping -n 2 127.0.0.1 >nul

rem ---------- 3) 跑工具（手机可能会重启） ----------
if not exist "%~dp0mi_k60_root_nopw" (
  echo [-] 同目录缺少 mi_k60_root_nopw
  pause
  exit /b 1
)
"%ADB%" -s %SERIAL% push "%~dp0mi_k60_root_nopw" /data/local/tmp/mi_k60_root_nopw > "%OUT%\push.txt" 2>&1
"%ADB%" -s %SERIAL% shell chmod 755 /data/local/tmp/mi_k60_root_nopw
echo [*] 开始 exploit，手机可能会重启或自己重启...
"%ADB%" -s %SERIAL% shell /data/local/tmp/mi_k60_root_nopw > "%OUT%\tool_output.txt" 2>&1
echo [*] shell 已返回/断开

rem ---------- 4) 等手机回来 ----------
echo [*] 等待手机重启或恢复（最多 120 秒）...
set "WAIT=0"
:waitdev
set /a WAIT+=1
"%ADB%" -s %SERIAL% get-state >nul 2>nul
if not errorlevel 1 goto :back
if %WAIT% GEQ 120 goto :noback
ping -n 2 127.0.0.1 >nul
goto :waitdev

:back
set "WAIT=0"
:waitboot
"%ADB%" -s %SERIAL% shell getprop sys.boot_completed 2>nul | findstr /c:"1" >nul
if not errorlevel 1 goto :ready
set /a WAIT+=1
if %WAIT% GEQ 90 goto :ready
ping -n 2 127.0.0.1 >nul
goto :waitboot

:ready
ping -n 3 127.0.0.1 >nul
echo [*] 设备已回来，正在抓取日志...
"%ADB%" -s %SERIAL% shell "cat /data/local/tmp/r226k.log" > "%OUT%\r226k_after.log" 2>&1
"%ADB%" -s %SERIAL% shell "cat /data/local/tmp/r198k.log" > "%OUT%\r198k_after.log" 2>&1
"%ADB%" -s %SERIAL% shell "cat /data/local/tmp/r236k2.log" > "%OUT%\r236k2_after.log" 2>&1
"%ADB%" -s %SERIAL% shell "cat /data/local/tmp/rootd_dbg.log" > "%OUT%\rootd_after.log" 2>&1
"%ADB%" -s %SERIAL% shell "cat /data/local/tmp/k60_root.log" > "%OUT%\k60_root_after.log" 2>&1
"%ADB%" -s %SERIAL% shell "ls -l /data/local/tmp/" > "%OUT%\ls_tmp_after.txt" 2>&1
"%ADB%" -s %SERIAL% shell "dmesg" > "%OUT%\dmesg_after.txt" 2>&1
"%ADB%" -s %SERIAL% shell "cat /sys/fs/pstore/console-ramoops* /sys/fs/pstore/pmsg-ramoops* /proc/last_kmsg" > "%OUT%\pstore_after.txt" 2>&1
"%ADB%" -s %SERIAL% shell "getprop ro.boot.bootreason; getprop sys.boot.reason" > "%OUT%\bootreason.txt" 2>&1
"%ADB%" -s %SERIAL% shell "su -c id; su -c getenforce" > "%OUT%\su_check.txt" 2>&1
echo.
echo ===== 日志里的 r226k.log =====
type "%OUT%\r226k_after.log"
echo ===== 日志里的 r198k.log =====
type "%OUT%\r198k_after.log"
echo ===== tool_output =====
type "%OUT%\tool_output.txt"
goto :done

:noback
echo [!] 120 秒内设备没回来，可能重启/掉线，等手机起来后再运行一次本脚本；之前 r226k/r198k 的日志存在手机里
goto :done

:done
echo.
echo [+] 完成。请把整个文件夹发回/拷回：
echo     %OUT%
echo     重点文件：r226k_before.log、r226k_after.log、r198k_before.log、r198k_after.log、tool_output.txt、kernel_logcat.txt、pstore_after.txt、device.txt
pause
exit /b 0
