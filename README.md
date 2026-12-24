# Redmi K60（高通）5.10.198 / 5.10.226 / 5.10.236 临时 root

红米 K60（mondrian，高通）、**5.10 内核**的一次性 root 工具。单文件、无需刷机、无需解锁。

| 项目 | 说明 |
|---|---|
| 支持内核 | `5.10.198-android12-9-00085-g226a9632f13d-ab11136126`（V816.0.16.0，Android 14）<br>`5.10.226-android12-9-00064-gea4a6f067d3f-ab12969919`（OS2.0.220.0，Android 15）<br>`5.10.236-android12-9-00003-gfb24cf99ad97-ab14313284`（HyperOS 3.0.8.0，Android 15） |
| root 类型 | 临时 root，**重启失效**（BL 锁 + AVB，无法持久化） |
| 效果 | `uid=0(root)` + SELinux Permissive，framework 正常 |
| 附件 | 内嵌 su / rsh / ns_install / KernelSU（可选启用） |

工具按 `uname -r` 的 build id 自动选择对应 exploit。

## 仓库结构

```
mi_k60_root_nopw        构建好的单文件
k60_root.bat            Windows 一键：push → 提权 → 检查 uid=0 / getenforce
k60_diag.bat            Windows 诊断：拉 /data/local/tmp/r198k.log / r226k.log / r236k2.log 等
ksud                    KernelSU 用户态（传 ksu 参数时用）
src/mi_k60_root.c       主程序源码
src/blobs.S             把 src/blobs/ 内的二进制 .incbin 进单文件
src/blobs/              内嵌 blob（exploit + rsh/su/ns_install + ksud + APK）
src/exploit/            exploit 源码（5.10.236 profile）
src/exploit198/         exploit 源码（5.10.198 profile）
src/exploit226/         exploit 源码（5.10.226 profile）
src/su.sh               su 包装
build.sh                构建脚本（NDK）
```

`src/blobs/` 内的 `ksu.apk` 与 `ksud.bin` 是 KernelSU 官方发布件，原样打包未改动。

## 从源码构建

```bash
NDK=/data/android-ndk-r29 ./build.sh            # 编 mi_k60_root_nopw
NDK=/data/android-ndk-r29 ./build.sh --exploit  # 顺带重编三个 exploit -> src/blobs/t198k.bin、t226k.bin、t236k.bin
```

输出 `mi_k60_root_nopw`（动态链接 PIE，已 strip）。

## 用法

Windows：解压后双击 `k60_root.bat` 即可（参数可加 `ksu`）。

手动：

```bash
adb push mi_k60_root_nopw /data/local/tmp/
adb shell chmod 755 /data/local/tmp/mi_k60_root_nopw
adb shell /data/local/tmp/mi_k60_root_nopw
```

或者用一条命令：

```bash
adb push mi_k60_root_nopw /data/local/tmp/ && \
adb shell chmod 755 /data/local/tmp/mi_k60_root_nopw && \
adb shell /data/local/tmp/mi_k60_root_nopw
```

提权成功会输出：

```
[*] K60 root: 5.10.226 (Qualcomm, ea4a6f067d3f)
[*] starting exploit
[+] root ready: uid=0(root) ... Permissive
```

之后即可：

```bash
adb shell su -c id
adb shell su -c getenforce    # 应输出 Permissive
```

## 参数

```
mi_k60_root_nopw [ksu] [--force] [--v 198|226|236]
```

- `ksu`：提权后顺带 late-load KernelSU（不带就是纯 root）
- `--force`：跳过内核版本检查
- `--v 198` / `--v 226` / `--v 236`：强制指定 profile

## KernelSU

```bash
adb shell /data/local/tmp/mi_k60_root_nopw ksu
```

- 自动安装 KernelSU APK（已装则跳过）、推 `ksud`、提权后 `ksud late-load`
- 之后授权只能在手机上点：打开 KernelSU → 设置里打开 **SuCompat** → `adb shell /system/bin/su -c id` 弹窗点允许
- late-load 会把 SELinux 切回 Enforcing
- 每次开机都要重新跑一次

## 注意事项

- **仅用于自己的设备。**
- 非持久化：重启后 root 消失，重新跑一遍即可。
- UAF 偶发内核 panic 导致重启，重跑即可，不会留下脏状态。
- 提权后若黑屏，可能只是灭屏（默认 60 秒），按电源键，或用 root 亮屏：
  ```bash
  su -c 'sendevent /dev/input/event0 1 116 1; sendevent /dev/input/event0 0 0 0; \
         sendevent /dev/input/event0 1 116 0; sendevent /dev/input/event0 0 0 0'
  ```

## 校验

```
f57497573b819633c3b6da3f6847cb87  mi_k60_root_nopw
83119bf61ee021068a09da6627f25f3a  src/blobs/t198k.bin
c534a03376faaaac9249c9249ea221f6  src/blobs/t226k.bin
05452809a27d19527d18ecf4401877aa  src/blobs/t236k.bin
```

## 原理

通过 futex PI（priority inheritance）的 use-after-free（CVE-2026-43499），在免解锁前提下
拿到 uid 0 与完整 capabilities，再用内核态写入完成 SELinux 状态修正与 cred 提权。

## 许可与致谢

本项目以 **GNU General Public License v3.0** 发布，见 `LICENSE`。

- exploit 骨架来自 **Urey0219/ghostlock**（GPL-3.0），`src/exploit/`、`src/exploit198/`、`src/exploit226/` 是它的移植
  （K60 profile / 符号地址 / 结构偏移，加硬件 perf slide 泄漏、drain、
  in-process root daemon、ns_install 挂 `/product/bin/su`）。
- 漏洞：**CVE-2026-43499**，修复提交 3bfdc63（Keenan Dong，Thomas Gleixner 合并）；
  报告者 Yuan Tan / Yifan Wu / Juefei Pu / Xin Liu。
- 思路参考：`x-spy/CVE-2026-43499-popsicle`、民间工具 `mi_mt6895_43499`、
  `dnlid/CVE-2026-43499`。
- 内嵌 `ksud` / `ksu.apk` 为 **tiann/KernelSU** v3.3.1 (32680) 官方发布件（GPL-3.0）。
