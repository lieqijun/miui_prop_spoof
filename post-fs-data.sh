#!/system/bin/sh
# ------------------------------------------------------------------
# Redmi K60 身份模块 / redmi_identity  v3.0
#
# 作用：在 post-fs-data 阶段（zygote 启动之前）把整套机型身份统一成
#       Redmi K60 国行。zygote 会把这些值读进 Build 类的静态字段，
#       所以必须在这个阶段改，进系统后再改对已运行的进程无效。
#
# 国行真实值来自 /odm/etc/build_CN.prop：
#       ro.product.odm.brand = Redmi
#       ro.product.odm.model = 23013RK75C
#       ro.product.odm.name  = mondrian
#
# 改三块：
#   1) 各分区的 brand / model / name（system、vendor、odm、product...）
#   2) ro.build.description
#   3) 8 个 build.fingerprint（第一段必须等于 brand，否则 fingerprint
#      和 brand 对不上，检测工具一眼就能看出来）
#
# 想改值：只改下面 BRAND / MODEL / NAME 三个变量，重刷 + 重启即可。
# 只改运行时属性，不动任何分区文件，卸载模块 + 重启完全恢复。
# ------------------------------------------------------------------

MODDIR=${0%/*}
LOG="$MODDIR/apply.log"

RP=resetprop
command -v resetprop >/dev/null 2>&1 || RP=/data/adb/ksu/bin/resetprop

# ====================== 只需要改这三行 ======================
BRAND=Redmi
MODEL=23013RK75C
NAME=mondrian
# ==========================================================

# ---------- 1) 各分区的 brand / model / name ----------
for P in "" ".odm" ".system" ".system_ext" ".product" ".vendor" ".bootimage" ".vendor_dlkm"; do
    $RP -n "ro.product${P}.brand" "$BRAND"
    $RP -n "ro.product${P}.model" "$MODEL"
    $RP -n "ro.product${P}.name"  "$NAME"
done
$RP -n ro.product.mod_device "$NAME"

# ---------- 2) build.description ----------
$RP -n ro.build.description "mondrian-user 15 AQ3A.250226.002 OS3.0.5.0.VMNCNXM release-keys"

# ---------- 3) fingerprint ----------
# 主指纹 + 各分区指纹：统一成国行格式
FP="Redmi/mondrian/mondrian:15/AQ3A.250226.002/OS3.0.5.0.VMNCNXM:user/release-keys"
$RP -n ro.build.fingerprint             "$FP"
$RP -n ro.bootimage.build.fingerprint   "$FP"
$RP -n ro.odm.build.fingerprint         "$FP"
$RP -n ro.product.build.fingerprint     "$FP"
$RP -n ro.system_ext.build.fingerprint  "$FP"
$RP -n ro.vendor.build.fingerprint      "$FP"
$RP -n ro.vendor_dlkm.build.fingerprint "$FP"

# system 分区那条是 LineageOS 的 Android 17 指纹，只把第一段 brand 换成 Redmi，
# 保留它自己的 product / build id，避免和 ro.build.id 产生新的矛盾
$RP -n ro.system.build.fingerprint \
    "Redmi/lineage_mondrian/mondrian:17/CP2A.260605.016/a88a3a638c:user/release-keys"

# ---------- 记录结果（不影响功能） ----------
{
    echo "=== $(date) ==="
    echo "brand        = $($RP ro.product.brand)"
    echo "model        = $($RP ro.product.model)"
    echo "name         = $($RP ro.product.name)"
    echo "system.name  = $($RP ro.product.system.name)"
    echo "mod_device   = $($RP ro.product.mod_device)"
    echo "description  = $($RP ro.build.description)"
    echo "fingerprint  = $($RP ro.build.fingerprint)"
    echo "system.fp    = $($RP ro.system.build.fingerprint)"
} > "$LOG" 2>&1
