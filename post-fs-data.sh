#!/system/bin/sh
# ============================================================
#  机型身份 + HyperOS 4 属性伪装   v2.0
#
#  合并了原 redmi_identity v3.0 的全部功能：
#    1) 八个分区的 brand / model / name 统一成 Redmi K60 国行
#    2) system.prop 里的构建标识、八个指纹、HyperOS 属性
#
#  必须在 post-fs-data 阶段执行：zygote 会把属性读进 Build 类的
#  静态字段，进系统后再改对已运行的进程无效。
#
#  日志：/data/adb/miui_prop_spoof.log
# ============================================================

MODDIR=${0%/*}
PROPS="$MODDIR/system.prop"
LOG=/data/adb/miui_prop_spoof.log

export PATH="/data/adb/ksu/bin:/data/adb/magisk:/system/bin:/system/xbin:$PATH"

log() { echo "[$(date '+%Y-%m-%d %H:%M:%S')] $*" >> "$LOG" 2>/dev/null; }

# ====================== 只需要改这三行 ======================
BRAND=Redmi
MODEL=23013RK75C
NAME=mondrian
# ==========================================================

ok=0
fail=0
cleared=0

apply_prop() {
    _k="$1"
    _v="$2"

    # ro.* 属性必须先 -n（不经过 property_service），否则会被拒绝
    if command -v resetprop >/dev/null 2>&1; then
        resetprop -n "$_k" "$_v" >/dev/null 2>&1 && return 0
        resetprop "$_k" "$_v" >/dev/null 2>&1 && return 0
    fi

    if [ -x /data/adb/ksu/bin/ksud ]; then
        /data/adb/ksu/bin/ksud resetprop "$_k" "$_v" >/dev/null 2>&1 && return 0
    fi

    setprop "$_k" "$_v" >/dev/null 2>&1 && return 0

    return 1
}

# 清空一个属性：优先真删除，删不掉就置空字符串
# （置空后 getprop 返回空，应用侧判断"非空"的逻辑同样能过）
clear_prop() {
    _k="$1"

    if command -v resetprop >/dev/null 2>&1; then
        resetprop --delete "$_k" >/dev/null 2>&1 && return 0
        resetprop -d "$_k" >/dev/null 2>&1 && return 0
        resetprop -n "$_k" "" >/dev/null 2>&1 && return 0
    fi

    if [ -x /data/adb/ksu/bin/ksud ]; then
        /data/adb/ksu/bin/ksud resetprop --delete "$_k" >/dev/null 2>&1 && return 0
        /data/adb/ksu/bin/ksud resetprop "$_k" "" >/dev/null 2>&1 && return 0
    fi

    return 1
}

: > "$LOG"
log "===== v2.1 开始 ====="
log "机型身份：$BRAND / $MODEL / $NAME"

# ---------- 1) 八个分区的 brand / model / name ----------
for P in "" ".odm" ".system" ".system_ext" ".product" ".vendor" ".bootimage" ".vendor_dlkm"; do
    for FIELD in brand model name; do
        case "$FIELD" in
            brand) V="$BRAND" ;;
            model) V="$MODEL" ;;
            name)  V="$NAME"  ;;
        esac
        K="ro.product${P}.${FIELD}"
        if apply_prop "$K" "$V"; then
            ok=$((ok + 1))
        else
            fail=$((fail + 1)); log "FAIL $K=$V"
        fi
    done
done

K=ro.product.mod_device
if apply_prop "$K" "$NAME"; then ok=$((ok + 1)); else fail=$((fail + 1)); log "FAIL $K=$NAME"; fi

# ---------- 2) system.prop ----------
# 支持两种写法：
#   键=值    正常写入
#   键=      清空该属性（用于抹掉 ROM 身份痕迹）
if [ -f "$PROPS" ]; then
    while IFS= read -r line; do
        line=$(echo "$line" | tr -d '\r')

        case "$line" in
            ''|'#'*) continue ;;
        esac
        case "$line" in
            *=*) ;;
            *) continue ;;
        esac

        key=${line%%=*}
        val=${line#*=}
        key=$(echo "$key" | tr -d '[:space:]')
        val=$(echo "$val" | sed 's/^[[:space:]]*//; s/[[:space:]]*$//')
        [ -n "$key" ] || continue

        if [ -z "$val" ]; then
            if clear_prop "$key"; then
                ok=$((ok + 1)); cleared=$((cleared + 1))
            else
                fail=$((fail + 1)); log "FAIL 清空 $key"
            fi
        else
            if apply_prop "$key" "$val"; then
                ok=$((ok + 1))
            else
                fail=$((fail + 1)); log "FAIL $key=$val"
            fi
        fi
    done < "$PROPS"
else
    log "找不到 system.prop，跳过属性部分"
fi

log "完成：成功 $ok 项（其中清空 $cleared 项），失败 $fail 项"

exit 0
