#!/system/bin/sh
# ============================================================
#  开机后校验属性是否真的生效，结果追加到日志
#  日志位置：/data/adb/miui_prop_spoof.log
#
#  重点看「一致性自检」那几行：
#    - 指纹里的 :NN 必须等于 ro.build.version.release
#    - 指纹里的 id 必须等于 ro.build.id
#    - 指纹里的 incremental 必须等于 ro.build.version.incremental
#    - 八个分区指纹必须完全一致
#
#  另外在这里补做「痕迹清理」：post-fs-data 阶段删不掉的那批属性，
#  要到开机之后才能真删，详见下面 PURGE_LIST 的注释。
# ============================================================

MODDIR=${0%/*}
LOG=/data/adb/miui_prop_spoof.log

export PATH="/data/adb/ksu/bin:/data/adb/magisk:/system/bin:/system/xbin:$PATH"

# ------------------------------------------------------------
#  需要「真删」而不是「置空」的属性
#
#  1) ro.lineage.*
#     post-fs-data 阶段 resetprop --delete 对 ro.* 不生效，会退化成
#     resetprop -n "$k" ""：值没了，但键名还留在属性表里，
#     getprop | grep -i lineage 照样能匹配到 6 行。开机后 --delete 才真删。
#
#  2) init.svc.* / ro.boottime.*
#     由 init 在服务启动时生成，晚于 post-fs-data，那个阶段根本抓不到。
#     这里补删。服务本身不受影响（init 的服务状态在内存里，属性只是镜像），
#     但服务崩溃重启时 init 会把 init.svc.* 重新写回来，下次开机再清一遍即可。
# ------------------------------------------------------------
PURGE_LIST="
ro.lineage.version
ro.lineage.display.version
ro.lineage.build.version
ro.lineage.device
ro.lineage.releasetype
ro.lineagelegal.url
init.svc.vendor.lineage_health
init.svc_debug_pid.vendor.lineage_health
ro.boottime.vendor.lineage_health
"

# 真删一个属性键。已不存在视为成功。
purge_prop() {
    _k="$1"
    getprop 2>/dev/null | grep -q "^\[$_k\]:" || return 0
    command -v resetprop >/dev/null 2>&1 && resetprop --delete "$_k" >/dev/null 2>&1 && return 0
    [ -x /data/adb/ksu/bin/resetprop ] && /data/adb/ksu/bin/resetprop --delete "$_k" >/dev/null 2>&1 && return 0
    [ -x /data/adb/ksu/bin/ksud ] && /data/adb/ksu/bin/ksud resetprop --delete "$_k" >/dev/null 2>&1 && return 0
    return 1
}

(
    sleep 25

    FP=$(getprop ro.build.fingerprint)
    REL=$(getprop ro.build.version.release)
    BID=$(getprop ro.build.id)
    INC=$(getprop ro.build.version.incremental)
    SDK=$(getprop ro.build.version.sdk)

    # 从指纹里拆出 release / id / incremental
    # 格式 brand/product/device:release/id/incremental:type/tags
    # 按 / 和 : 一起切：$1=brand $2=product $3=device $4=release $5=id $6=incremental
    FP_REL=$(echo "$FP" | awk -F'[:/]' '{print $4}')
    FP_BID=$(echo "$FP" | awk -F'[:/]' '{print $5}')
    FP_INC=$(echo "$FP" | awk -F'[:/]' '{print $6}')

    {
        echo "---- $(date '+%Y-%m-%d %H:%M:%S') 开机后校验 ----"

        echo "[身份]"
        echo "  ro.product.brand            = [$(getprop ro.product.brand)]"
        echo "  ro.product.model            = [$(getprop ro.product.model)]"
        echo "  ro.product.name             = [$(getprop ro.product.name)]"
        echo "  ro.product.vendor.name      = [$(getprop ro.product.vendor.name)]"
        echo "  ro.product.mod_device       = [$(getprop ro.product.mod_device)]"

        echo "[构建]"
        echo "  ro.build.version.sdk        = [$SDK]"
        echo "  ro.build.version.release    = [$REL]"
        echo "  ro.build.id                 = [$BID]"
        echo "  ro.build.version.incremental= [$INC]"
        echo "  ro.build.display.id         = [$(getprop ro.build.display.id)]"
        echo "  ro.build.flavor             = [$(getprop ro.build.flavor)]"
        echo "  ro.build.description        = [$(getprop ro.build.description)]"

        echo "[指纹]"
        echo "  build                       = [$FP]"
        echo "  system                      = [$(getprop ro.system.build.fingerprint)]"
        echo "  system_ext                  = [$(getprop ro.system_ext.build.fingerprint)]"
        echo "  vendor                      = [$(getprop ro.vendor.build.fingerprint)]"
        echo "  vendor_dlkm                 = [$(getprop ro.vendor_dlkm.build.fingerprint)]"
        echo "  odm                         = [$(getprop ro.odm.build.fingerprint)]"
        echo "  product                     = [$(getprop ro.product.build.fingerprint)]"
        echo "  bootimage                   = [$(getprop ro.bootimage.build.fingerprint)]"

        echo "[HyperOS]"
        echo "  ro.miui.ui.version.name     = [$(getprop ro.miui.ui.version.name)]"
        echo "  ro.miui.ui.version.code     = [$(getprop ro.miui.ui.version.code)]"
        echo "  ro.mi.os.version.code       = [$(getprop ro.mi.os.version.code)]"
        echo "  ro.mi.os.version.name       = [$(getprop ro.mi.os.version.name)]"
        echo "  ro.mi.os.version.incremental= [$(getprop ro.mi.os.version.incremental)]"
        echo "  ro.miui.internal.storage    = [$(getprop ro.miui.internal.storage)]"

        echo "[痕迹清理]"
        _purged=0
        _pfail=0
        for _k in $PURGE_LIST; do
            if purge_prop "$_k"; then
                _purged=$((_purged + 1))
            else
                _pfail=$((_pfail + 1))
                echo "  FAIL $_k 删除失败"
            fi
        done
        # 这里统计的是「出现次数」，不是「值非空」——真删成功的键连名字都不该剩下
        _left=$(getprop 2>/dev/null | grep -ic lineage)
        echo "  已处理 $_purged 条，失败 $_pfail 条"
        [ "$_left" = "0" ] && echo "  OK   getprop 中已无任何 lineage 字样" \
                           || echo "  WARN 仍残留 $_left 条 lineage 属性"

        echo "[一致性自检]"
        [ "$FP_REL" = "$REL" ] && echo "  OK   指纹版本 $FP_REL == release $REL" \
                               || echo "  WARN 指纹版本 [$FP_REL] != release [$REL]"
        [ "$FP_BID" = "$BID" ] && echo "  OK   指纹 id == build.id" \
                               || echo "  WARN 指纹 id [$FP_BID] != build.id [$BID]"
        [ "$FP_INC" = "$INC" ] && echo "  OK   指纹 incremental == version.incremental" \
                               || echo "  WARN 指纹 incremental [$FP_INC] != [$INC]"

        # 八个分区指纹是否全部一致（build 那条属性名特殊，单独取）
        UNIQ=$( {
                    getprop ro.build.fingerprint
                    for p in system system_ext vendor vendor_dlkm odm product bootimage; do
                        getprop "ro.${p}.build.fingerprint"
                    done
                } | sort -u | wc -l )
        [ "$UNIQ" = "1" ] && echo "  OK   八个分区指纹完全一致" \
                          || echo "  WARN 八个分区指纹有 $UNIQ 种取值（应为 1）"

        echo "----------------------------------------"
    } >> "$LOG" 2>/dev/null
) &

exit 0
