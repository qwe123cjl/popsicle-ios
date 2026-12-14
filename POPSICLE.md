# popsicle 移植骨架（Xiaomi 17 Pro Max）

从 ShueiTsuki/data-a-live（提交 d2c7089）复制而来。上游 2026-10-30 已归档，后续开发在
yechenan/data-a-live。驱动、补丁和工具仍是 pandora 那一套，板级差异已按本机实测改掉。

## 本机实测（shim/hello，真机 `fastboot boot`，2026-12-14）

| 项 | 值 | 说明 |
|---|---|---|
| 异常级别 | EL1 | ABL 以此级别启动 payload |
| 装载地址 | `0xC7800000` | 写 boot_args 时要对齐 |
| 设备树 | `0xD5C82000`，FDT ok | |
| MIDR | `0x512F0021` | Oryon，impl 0x51 / part 0x002 |
| MMFR0 | `0x210012210001024` | 16K 页 **不支持**，4K 支持，PA 44 位 |
| CNTFRQ | 19200000 Hz | |
| 显存 | **0xFCB00000**，1200×2608，stride **4800** | 四色条红绿蓝白正确 → **RGBA8888** |

注意显存基址不是 splash_region 的起点 0xfc800000，而是后面 3 MiB 处的 0xfcb00000：
主屏的 pipe 扫的是这一段，ABL 交接后自动刷新保持开启。

## 已按本机改掉的地方

| 文件 | 改动 |
|---|---|
| `wsl/pandora_dpu.c` | `SC_PANEL_W/H` 1200/2608，`SC_HALF_W` 600 |
| `wsl/pandora_touch.c` | 触摸像素映射改用 1200×2608（面板像素 → 1125×2436 呈现层） |
| `shim/loader/loader.c` | `FB` 0xfcb00000，`FB_SIZE` 0x2800000，1200×2608 |
| `bootmgr/menu.c` | 同上 |
| `tools/mkadt_pandora.py` | `FB` / `FB_SIZE` / `FB_W` / `FB_H` / `FB_STRIDE` |
| `tools/qemu_loader.py` | 主机侧渲染尺寸同步 |
| `tools/boot_ios.sh`、`bootmgr/update_ios.sh` | 设备校验改为 `$DEVICE`（默认 `popsicle`），`ADB`/`FB` 可用环境变量覆盖 |
| `xnu/patches/0217-pandora-scanout.patch` | 面板常量与半屏分界 600 |
| `xnu/patches/0130-…`、`0134-…` | 触摸坐标映射 |
| `xnu/patches/0125-…`、`0126-…`、`wsl/fix_0125.sh`、`wsl/fix_0126.sh` | 注释里的尺寸与留边 |

## 与 pandora 相同，不要动

GICD 0x17000000 / GICR 0x17080000（stride 0x40000）、19.2 MHz 计时器、SPMI 仲裁器 v8、
PMK8850 PON、UFS 0x1d84000（SMMU SID 0x60、SPI 265）、apps-smmu@15000000、
mdss_mdp@9800000 与 10 个 SSPP 偏移、DSI0 0x9ac0000、Synaptics TCM（spi19 / irq GPIO 158 /
reset GPIO 66）、音量+ GPIO 101 低有效、内核 RAM 窗口 0x8c0000000 + 13 GiB。

## 还没验证的

- **TLMM 真实基址**：DT 写 0x0f000000，pandora 实测 0x0f100000（读错会卡总线重启）。同 SoC，先按 0x0f100000 用，但没在本机试过按键。
- **面板 DSC 时序**：DT 给的是 1200×2608、DSC 双切片 600×16、时钟 1.198 GHz。DPU 半屏 600 正好对齐切片，但要真机验证。
- **背屏**：596×976，触摸换成 Goodix GT9615。当前骨架不初始化背屏。

## 跑起来还差什么

1. **内核**：xnu-8796 + `xnu/patches` 系列，需要在 Linux 上编译（`wsl/local_build.sh` 或 GitHub Actions 的 `xnu.yml`）。这台 Mac 上没有该工具链。
2. **iOS 根文件系统**：iPhone X（iPhone10,3/10,6）iOS 16.7.16 IPSW → 16 GiB HFS+ 镜像，用 ios-fuxi 的 `mkiosroot.sh`（Linux）。
3. **钉文件 + 启动**：`tools/pinfile` 钉三个固定文件，再 `tools/boot_ios.sh`。

## 先验证骨架本身

```sh
shim/hello/build-macos.sh                      # 已通过，产出 out/hello-boot.img
adb reboot bootloader && fastboot boot shim/hello/out/hello-boot.img
```

本机已验证：画面正常、寄存器全部读到、120 秒后自动 reset 回安卓，没有写入任何分区。
