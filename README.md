# 机型身份 + HyperOS 4 属性伪装 v2.1

给非小米 ROM（LineageOS 等）统一机型身份，并把系统伪装成 HyperOS 4，让依赖 ROM 检测的应用识别为小米手机。

v2.1 在 v2.0 基础上抹掉 5 条 `ro.lineage.*` 身份痕迹；v2.0 合并了原 `redmi_identity` v3.0 的全部功能，两个模块不要再同时装。

## 下载

到 [Releases](https://github.com/lieqijun/miui_prop_spoof/releases) 下载 `miui_prop_spoof_v2.1.zip`，在 KernelSU / Magisk 里「从本地安装」后重启。

## 配套

属性只能改掉「能被 `getprop` 读到的部分」。`service list` 里那一串 `lineagehealth` / `lineagetrust` / `lineagelivedisplay` 改不掉，任何应用查一次就知道是自定义 ROM。这部分交给 [Yukari](https://github.com/AkiHaza/Yukari)（Zygisk 模块，按应用隐藏自定义 ROM 服务列表），两者互补，作用范围不冲突。

## 它改了什么

**1) 机型身份（原 redmi_identity 的功能）**

八个分区（`ro.product` / `.odm` / `.system` / `.system_ext` / `.product` / `.vendor` / `.bootimage` / `.vendor_dlkm`）的 `brand` / `model` / `name` 统一成 Redmi K60 国行，外加 `ro.product.mod_device`。

值在 `post-fs-data.sh` 顶部三行：

```
BRAND=Redmi
MODEL=23013RK75C
NAME=mondrian
```

**2) 构建标识与八个指纹**

`ro.build.flavor`、`ro.build.version.incremental`、`ro.build.display.id`、`ro.build.description`，以及 `ro.build.fingerprint` + 七个分区指纹，全部对齐到同一串：

```
Redmi/mondrian/mondrian:17/CP2A.260605.016/OS4.0.11.0.XMNCNXM:user/release-keys
```

**3) HyperOS 标识**

```
ro.miui.ui.version.name       = V816      (官方固定值，不是版本号)
ro.miui.ui.version.code       = 816
ro.mi.os.version.code         = 4
ro.mi.os.version.name         = OS4.0
ro.mi.os.version.incremental  = OS4.0.11.0.XMNCNXM
```

**4) 抹掉 LineageOS 身份痕迹**

```
ro.lineage.version=
ro.lineage.display.version=
ro.lineage.build.version=
ro.lineage.device=
ro.lineage.releasetype=
ro.lineagelegal.url=
```

`system.prop` 里「键=」这种等号后留空的写法表示**清空该属性**：脚本先试 `resetprop --delete` 真删除，失败则置为空字符串。这些比指纹矛盾更致命——任何应用读一条 `ro.lineage.version` 就知道是 LineageOS 24.0 nightly。

已实测：本机 KernelSU 的 `resetprop --delete` 可用，六条全部成功删除，`getprop` 返回空。

> 还剩 `init.svc.vendor.lineage_health`、`ro.boottime.vendor.lineage_health` 这两个含 lineage 的属性没动。它们是 init 维护的服务状态，删了会被 init 重新写回，而且可能影响服务跟踪。应用一般不会去读这类 `init.svc.*` 属性。

## 为什么是 Android 17 而不是 Android 15

这是 v2.0 最关键的一处修正。原 `redmi_identity` 把指纹写成 `:15`（Android 15）的 HyperOS 3，但这台机器：

```
ro.build.version.sdk = 37     ← Android 17，运行时决定，改不了
ro.build.version.release = 17
```

`ro.build.version.sdk` 改了系统直接崩，所以不可能伪装。**任何声称 Android 15 的指纹都必然和 SDK 37 硬冲突**，这个矛盾补属性消除不了。

而 HyperOS 4 的底层正好是 Android 17，所以选它。分支前缀字母随 Android 版本递增（S=12 T=13 U=14 V=15 W=16 X=17），K60 的 HyperOS 3 是 `OS3.0.1.0.VMNCNXM`（V=15，MN=mondrian），因此 Android 17 对应 `XMNCNXM`。

> 遗留风险：K60 官方不在 HyperOS 4 升级名单里（批次是 小米17/K90 → K100/K90至尊/K80/Note17 → 小米14/K70/小米13/MIX Fold）。这是「机型与系统版本不匹配」的软矛盾，需要对方维护机型库才能发现，比原来的硬矛盾轻，但不是零。

## 安装

1. **先卸载 `redmi_identity`**（KernelSU 管理器 → 模块 → 卸载），否则两个模块会抢同一批属性
2. 模块 → 从本地安装 → 选择 `miui_prop_spoof_v2.1.zip`
3. 重启

## 修改

- 属性：编辑 `/data/adb/modules/miui_prop_spoof/system.prop`，改完重启
- 机型：编辑 `post-fs-data.sh` 顶部三行，改完重启

两者都不需要重新刷模块。

## 验证

```sh
cat /data/adb/miui_prop_spoof.log
```

开机 25 秒后会追加一段校验，重点看这几行是否都是 `OK`：

```
OK   已无带值的 lineage 属性
OK   指纹版本 17 == release 17
OK   指纹 id == build.id
OK   指纹 incremental == version.incremental
OK   八个分区指纹完全一致
```

出现 `WARN` 说明有别的模块在你之后又改了属性，看日志里 `[指纹]` 那一段是谁的值就知道了。

如果全是 `FAIL`，说明当前 root 方案没提供 `resetprop`，脚本退回 `setprop`，`ro.` 属性大概率改不动。

## 已知副作用

- 伪装成 MIUI/HyperOS 后，部分应用会走进小米专属分支（调用小米系统 API、检查小米市场、走 MIUI 权限模型），可能闪退或功能异常。属性是全局的，没法按应用黑名单，只能整体关掉模块
- 改 `ro.build.flavor` 和 `ro.build.version.incremental` 有额外风险：部分应用用 flavor 判断 ROM、用 incremental 做升级比对
- 在已 root 的设备上叠加这层伪装，会影响支付类应用的风控评分。伪装越自洽风险越低，但不会归零
