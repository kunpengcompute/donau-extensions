#!/bin/bash
# 作业 host 级别的 posthoook, 恢复作业运行完成后的缓存和大页为默认：
# 1) 重置host prehook中设置的DDR和OCM大页内存
# 2) 清理缓存
#
# DROP_CACHE 默认值
DEFUALT_DROP_CACHE=true
#
# 日志保存时间，默认保存7天
LOG_BACKUP_DURATION=7
#
# 获取当前脚本所在目录为hook脚本主目录
HOOK_HOME="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
#获取当前节点名
HOST=$(hostname)
# 清理过期日志, 默认超过7天的日志将被清理
source "$HOOK_HOME/common.sh"
cleanup_hook_logs "$HOOK_HOME/log" $LOG_BACKUP_DURATION
# 清理缓存 drop cache
DROP_CACHE=$(get_env_ignore_case DROP_CACHE)
DROP_CACHE=${DROP_CACHE:-$DEFUALT_DROP_CACHE}
if [ "${DROP_CACHE,,}" = "true" ]; then
    echo "[$HOST] host posthook run command: sh "${HOOK_HOME}"/drop_cache.sh"
    sh ${HOOK_HOME}/drop_cache.sh
    if [ $? != 0 ]; then
    exit 1
    fi
fi
# 定义需要重置大页内存的项
HP_SET_OPTIONS=("DDR_64K" "DDR_2M" "DDR_32M" "DDR_1G" "OCM_64K" "OCM_2M" "OCM_32M")
HP_SET_OPTION_VALUES=(0 0 0 0 0 0 0 0)
#在host prehook已设置过存大页，调用下面脚本，恢复到设置前的全0值
echo "[$HOST] host posthook run command: sh \"${HOOK_HOME}\"/huge_pages.sh ${HP_SET_OPTION_VALUES[*]} \"$DDR_NODE_MASK\""
sh "${HOOK_HOME}"/huge_pages.sh ${HP_SET_OPTION_VALUES[*]} "$DDR_NODE_MASK"
if [ $? != 0 ]; then
    exit 1
fi