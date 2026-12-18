# Redmi K60（高通）5.10.236 临时 root + SELinux 宽容

红米 K60（mondrian，高通）**5.10.236** 内核的一次性 root 工具。单文件、无需刷机、无需解锁。

- 漏洞：**CVE-2026-43499**（Linux futex PI `remove_waiter()` use-after-free）
- 目标内核：`5.10.236-android12-9-00003-gfb24cf99ad97-ab14313284`
  （Android 15 / HyperOS 3.0.8.0；**与 pearl/MTK 的 236 不是同一构建**，所以单独做）
- root 只在本次开机有效，重启失效（BL 锁 + AVB，无法持久化）
- 已在 K60 真机实测通过：`uid=0(root)`、`getenforce` = Permissive、framework 正常

## 文件

```
mi_k60_root_nopw       提权工具（bat 调用）
k60_root.bat           Windows 一键：push → 提权 → 检查 uid=0 / getenforce
k60_diag.bat           Windows 诊断：拉 /data/local/tmp/r236k2*.log
ksud                   KernelSU 用户态（传 ksu 参数时用）
src/mi_k60_root.c      单文件包装器源码
src/blobs.S / src/blobs/  内嵌 blob（exploit + rsh/su/ns_install + ksud + APK）
src/exploit/           exploit 源码（port236k2，GPL-3.0）
build.sh               构建脚本（NDK）
LICENSE                GPL-3.0
```

## 用法

Windows：解压后双击 `k60_root.bat`（参数可加 `ksu`）。

手动：

```bash
adb push mi_k60_root_nopw /data/local/tmp/
adb shell chmod 755 /data/local/tmp/mi_k60_root_nopw
adb shell /data/local/tmp/mi_k60_root_nopw
adb shell su -c "id; getenforce"
```

参数：`mi_k60_root_nopw [ksu] [--force]`

- 只认 K60 那串 build id（`fb24cf99ad97` / `ab14313284`），不匹配会拒绝运行，`--force` 可跳过检查
- `ksu`：提权后 late-load KernelSU（会切回 Enforcing，之后用 `/system/bin/su`，需在 App 里打开 SuCompat）

md5：

```
9110b6ff8f737e7e5cde6f828465d7a3  mi_k60_root_nopw
05452809a27d19527d18ecf4401877aa  src/blobs/t236k.bin (exploit)
```

## 从源码构建

```bash
NDK=/data/android-ndk-r29 ./build.sh            # 只编 mi_k60_root_nopw
NDK=/data/android-ndk-r29 ./build.sh --exploit  # 顺带重编 exploit -> src/blobs/t236k.bin
```

## 原理与 v2 修复

利用链（`src/exploit/root236k2.cpp`）：

1. **触发 UAF**：`gl_trigger_run()` 用三线程 `FUTEX_LOCK_PI / FUTEX_WAIT_REQUEUE_PI / FUTEX_CMP_REQUEUE_PI`
   制造悬空的 `pi_blocked_on`（本机 `remove_waiter` @ `0xffffffc0081ecc18` 仍用 `current`）
2. **泄漏 KASLR slide**：`PERF_TYPE_HARDWARE + CPU_CYCLES + PERF_SAMPLE_IP`，在 `prctl(PR_SET_NAME)`
   循环里按 `__set_task_comm`（`0xffffffc008555400`，perf 返回点 `+0x270`）的 2MB 窗口低位匹配；
   不依赖 tracefs / REGS_INTR
3. **SELinux 置 permissive**：写 `selinux_state`（`0xffffffc00aa42b90`），value 指向
   `panic.buf + slide + 0x210`（byte2=0x99 奇，保持 `initialized` 位）
4. **泄漏当前 task_struct**：perf `REGS_INTR` 在 `__set_task_comm` 范围内采样拿 task 指针
5. **改 cred**：把 `init_cred`（`0xffffffc00a7b0a60`）写到 `task+0x780` / `task+0x778`
6. 起 in-process root daemon（`/data/local/tmp/.root.sock` + rsh），ns_install 挂 `/product/bin/su`

v1 在 K60 真机上卡在 `step selinux write` 后 panic：旧版用线性映射别名
（`PAGE_OFFSET + 符号 - _text`），前提是内核物理加载在 DRAM 起始处（MTK pearl 成立），
高通 K60 物理加载偏移不同 → 别名指错物理页直接写死机。
v2 全部改用 `link_va + slide`（内核镜像虚拟映射），不再依赖线性映射别名。

内核符号/地址推导记录（静态分析 `k60boot236.img`）：

- `__set_task_comm` = `0xffffffc008555400`；perf 返回点 = `0xffffffc008555670`
- `remove_waiter` = `0xffffffc0081ecc18`（pi_lock `0x86c`、pi_blocked_on `0x898`）
- `init_cred` = `0xffffffc00a7b0a60`；`init_task` = `0xffffffc00a79be80`
- `empty_zero_page` = `0xffffffc00a98e000`；`panic.buf` = `0xffffffc00a9901f0`
- `selinux_state` = `0xffffffc00aa42b90`
- 结构偏移同 pearl 236：comm `0x790`、cred `0x780`、real_cred `0x778`、prio `0x84`、mm `0x518`

## 注意事项

- **仅用于自己的设备。**
- root 不持久化，重启后消失；UAF 是一次性的，偶发 panic 重启重跑即可。
- 提权后若黑屏，可能只是灭屏，按电源键即可。

## 许可与致谢

本项目以 **GNU General Public License v3.0** 发布，见 `LICENSE`。

- exploit 骨架来自 **Urey0219/ghostlock**（GPL-3.0）；`src/exploit/` 是它的移植
  （改 K60 profile / 符号地址 / 结构偏移，加硬件 perf slide 泄漏、drain、
  in-process root daemon、ns_install 挂 `/product/bin/su`）。同一套移植的 MTK 版见
  `jejhssy/xiaomi-mtk-510-root`。
- 漏洞：**CVE-2026-43499**，修复提交 3bfdc63（Keenan Dong，Thomas Gleixner 合并）；
  报告者 Yuan Tan / Yifan Wu / Juefei Pu / Xin Liu。
- 思路参考：`x-spy/CVE-2026-43499-popsicle`、民间工具 `mi_mt6895_43499`、
  `dnlid/CVE-2026-43499`。
- 内嵌 `ksud` / `ksu.apk` 为 **tiann/KernelSU** v3.3.1 (32680) 官方发布件（GPL-3.0）。
