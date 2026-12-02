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
# ============================================================

MODDIR=${0%/*}
LOG=/data/adb/miui_prop_spoof.log

export PATH="/data/adb/ksu/bin:/data/adb/magisk:/system/bin:/system/xbin:$PATH"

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
        echo "  ro.lineage.version           = [$(getprop ro.lineage.version)]"
        echo "  ro.lineage.display.version   = [$(getprop ro.lineage.display.version)]"
        echo "  ro.lineage.build.version     = [$(getprop ro.lineage.build.version)]"
        echo "  ro.lineage.device            = [$(getprop ro.lineage.device)]"
        echo "  ro.lineage.releasetype       = [$(getprop ro.lineage.releasetype)]"
        # 只统计"值非空"的 lineage 属性；置空后仍会出现在 getprop 列表里
        LEFT=$(getprop 2>/dev/null | grep -i lineage | grep -cvE ': \[\]$')
        [ "$LEFT" = "0" ] && echo "  OK   已无带值的 lineage 属性" \
                          || echo "  WARN 仍有 $LEFT 条 lineage 属性带值"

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
