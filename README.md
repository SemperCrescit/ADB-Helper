# ADB助手

![version](https://img.shields.io/badge/version-v4.2.2-3ecf8e)
![platform](https://img.shields.io/badge/platform-KernelSU%20%7C%20Magisk-3b82f6)
![license](https://img.shields.io/badge/license-MIT-9ca3af)

> 开机自动开启 **ADB over TCP（5555）**，免授权连接，内置 WebUI 随时开关。
> 不改开发者选项、不动 `adb_enabled` 总开关，卸载自动还原。

## 截图

| 模块卡片 | WebUI |
| --- | --- |
| ![模块卡片](images/module-card.jpg) | ![WebUI](images/webui.jpg) |

## 功能

- **开机自启**：开机后 adbd 自动监听 `5555`，不用数据线
- **免授权**：内存态关闭 `ro.adb.secure`（不落盘，重启恢复），首次连接不用点“允许”
- **不改开发者选项**：不动 `adb_enabled` 总开关，不影响系统里的 USB 调试设置
- **WebUI 控制**：查看状态、开关 ADB、开关开机自启、看参数和执行日志
- **「临时开启」**：开机自启关掉后，WebUI 点开启只在本次开机有效，**重启自动关闭**
- **状态写回模块描述**：卡片上直接显示 `状态：ADB 已开启｜自启：开`
- **干净卸载**：停止后台进程、还原被改过的持久属性

## 兼容性

| 项目 | 说明 |
| --- | --- |
| Root | KernelSU / KernelSU Next / SukiSU / APatch 等提供 `ksu.exec` 的管理器 |
| Magisk | 可以安装，脚本可用，但**没有 WebUI**（Magisk 不提供 WebUI），只能在终端执行脚本 |
| resetprop | 需要（KernelSU、APatch、Magisk 均自带） |
| Android | 未限定版本，理论 Android 8+ 均可用（未逐一验证） |

## 安装

1. 在 KernelSU 的「模块」页点安装，选择本项目的 zip
2. 重启手机
3. 模块卡片点「打开」进入 WebUI

> 从旧版本覆盖安装：直接装新 zip 即可。安装脚本会净化被旧版本写进持久属性的 `5555=/adb`，
> 并在下次重启或点「关闭 ADB」时清理掉，不用手动改。

## 使用

### 两种模式

| 开机自启 | 点「开启 ADB」 | 重启手机后 |
| --- | --- | --- |
| 开启 | 写持久属性 | **仍然开启** |
| 关闭 | 只写运行时属性 | **自动关闭** |

### 按钮与参数

- **开启 ADB / 关闭 ADB**：立即生效，不影响模块启用状态
- **开机自启**：切换下次开机是否自动开 ADB，模块始终启用
- **刷新**：重新读取状态（页面每 15 秒也会自动同步）

| 参数 | 含义 |
| --- | --- |
| `persist.adb.tcp.port` | 持久端口，`5555` 表示重启后仍监听 |
| `service.adb.tcp.port` | 当前运行时端口，重启后清空 |
| `persist.sys.usb.config` | USB 配置，`adb` 表示启用 USB 调试功能 |
| `ro.adb.secure` | `0` 表示连接不校验密钥（仅内存，重启恢复） |
| 5555 监听 | 端口当前是否在监听 |
| 重启后 | 按当前设置推断的重启结果 |

### 模块卡片状态

描述第一行就是状态，例如：

```
状态：ADB 已开启（临时）｜自启：关
开机自动开 ADB（TCP 5555，免授权），不改开发者选项；WebUI 可开关 ADB 与开机自启。
```

> 如果返回模块列表后还显示旧文字，是管理器缓存：下拉刷新或退出重进 KernelSU 即可。

## 工作原理

| 脚本 | 时机 | 作用 |
| --- | --- | --- |
| `customize.sh` | 安装时 | 备份原始属性、净化旧版本残留、设置权限、生成 `prop.base` 字段模板、初始化描述 |
| `post-fs-data.sh` | 开机早期 | 自启开：关闭授权校验；自启关：清理持久化残留，保证不会自启 |
| `service.sh` | 开机服务阶段 | 自启开：等 `boot_completed` 后设端口、清空 `adb_keys`、重启 adbd |
| `action_on.sh` | 点开启 | 按自启状态走「持久」或「临时」路径 |
| `action_off.sh` | 点关闭 | 还原端口与 USB 配置，重启 adbd |
| `action_toggle_module.sh` | 切自启 | `autostart.off` 标记；ADB 开着时立即按新模式重放 |
| `status_updater.sh` | 常驻 | 每 5 秒巡检，状态变化才写 `module.prop` |
| `uninstall.sh` | 卸载 | 停进程、还原全部改动 |

备份文件 `orig.prop`（安装前原始值）和 `temp.prop`（临时开启时的现场）都在模块目录里，
卸载时自动清理。锁文件在 `/data/local/tmp/adb_autoboot_ksu_status.lock`，
日志在 `/data/local/tmp/adb_autoboot_ksu.log`。

### 目录结构

```
.
├── module.prop              # 模块信息（含动态状态）
├── prop.base                # 安装时生成的字段模板（不随 zip 分发）
├── customize.sh             # 安装脚本
├── post-fs-data.sh          # 开机早期
├── service.sh               # 开机服务
├── lib.sh                   # 公共函数
├── action_on.sh             # 开启
├── action_off.sh            # 关闭
├── action_toggle_module.sh  # 切换开机自启
├── action.sh                # 模块卡片「操作」按钮
├── boot_status.sh           # 启动状态进程
├── status_updater.sh        # 常驻巡检
├── update_desc.sh           # 写模块描述
├── uninstall.sh             # 卸载还原
├── webroot/index.html       # WebUI
└── images/                  # 说明配图
```

`prop.base` 是 `customize.sh` 在安装时从 `module.prop` 剥掉 `description` 后生成的模板。
刷新描述时以它为准重建整份 `module.prop`，再原子替换，所以并发调用不会把
名字 / 版本 / 作者写丢（见更新日志 v4.2.1）。

## 构建

```bash
sh build.sh
# 产物：dist/ADB-Helper-v4.2.1.zip
```

打 tag（如 `v4.2`）推送到 GitHub 后，Actions 会自动构建并发布 Release。

## 卸载

在管理器的模块页卸载并重启即可。卸载脚本会：

1. 结束状态更新进程
2. 还原 `persist.adb.tcp.port`、`service.adb.tcp.port`、`persist.sys.usb.config`
3. 重启 adbd 使设置生效

## 常见问题

**Q：电脑连不上？**
A：确认手机和电脑同一局域网；确认卡片状态是「ADB 已开启」；用 `adb connect 手机IP:5555`。
部分路由器 / 校园网会隔离设备，手机开热点让电脑连通常更稳。

**Q：状态和卡片不一致？**
A：管理器有缓存，退出重进或下拉刷新；WebUI 里的「执行输出」会显示 `描述已更新: …`。

**Q：重启后 ADB 还是开着（未开自启）？**
A：旧版本（v4.0 及以前）写过持久化 5555。覆盖安装 v4.1+ 后，重启或点一次「关闭 ADB」就会清理。

**Q：关闭 ADB 后下次开机又开了？**
A：那是「开机自启」还开着。把开关关掉即可，或点「关闭 ADB」后再关自启。

**Q：影响 MTP / 文件传输吗？**
A：持久模式会写 `persist.sys.usb.config=adb`，插线默认走 ADB；需要时在系统里切回文件传输。

**Q：某些 ROM 上不生效？**
A：部分厂商 ROM 会覆盖 adbd 的端口设置，或限制 `5555` 监听，这种情况模块无法绕过，可到 Issues 反馈机型。

## 安全提示（重要）

- `5555` + 免授权 = **任何能连到这个端口的人都能拿到 shell 权限**
- 只在可信网络使用，公共 WiFi 一定先关掉
- 不用时点「关闭 ADB」；长期不用建议直接卸载
- 本模块修改 `ro.adb.secure`（仅内存），属于对系统安全策略的绕过，请自行评估风险

## 更新日志

- **v4.2.1**：修复重启几次后模块名字 / 介绍 / 版本 / 作者变成 `unknown`。原因是开机时多个脚本（`post-fs-data.sh`、`service.sh`、常驻巡检、Action）会同时改写 `module.prop`，共用同一个临时文件时会把配置截断成 0 字节，而空文件又让脚本永远走失败分支、无法自愈。现在描述更新改为从模板 `prop.base` 重建整份文件、写唯一临时文件、校验字段齐全后原子替换，即使被写坏也会自动恢复；同时锁文件里的 PID 先用 `/proc/<pid>/cmdline` 校验归属，避免重启后 PID 复用误杀无关进程
- **v4.2**：修复覆盖安装后模块描述状态不同步（锁文件带版本号，升级自动换进程）；描述精简、状态置顶；版本与作者信息补齐
- **v4.1**：修复「关闭开机自启后，重启 ADB 仍自动开启」；新增临时开启模式与重启清理；新增旧版本残留自动修补
- **v4.0**：WebUI 控制版，支持开关 ADB、切换开机自启、状态写回描述

## 许可

[MIT](LICENSE)

---

> 仅供个人设备调试使用。刷机、Root、开启免授权 ADB 均有风险，操作前请自行做好备份。
