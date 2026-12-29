#!/bin/bash
# 注: 作业 host 级别的 prehoook, 主要功能包括：
# 1) 清理作业执行环境中的缓存
# 2) 设置DDR和OCM大页内存
#
# 用法: 在作业提交时使用 dsub --env "key=value;key1=value1..." 指定
#   如: dsub --env "DDR_64K=4;OCM_2M=10" [其他参数]
#
# -----------------------设置大页内页的环境变量------------------------
#
# DDR_64K         --- 64K ddr大页数量    默认值空，不设置
# DDR_2M          --- 2M  ddr大页数量    默认值空，不设置
# DDR_32M         --- 32M ddr大页数量    默认值空，不设置
# DDR_1G          --- 1G  ddr大页数量    默认值空，不设置
# OCM_64K         --- 64K ocm大页数量    默认值空，不设置
# OCM_2M          --- 2M  ocm大页数量    默认值空，不设置
# OCM_32M         --- 32M ocm大页数量    默认值空，不设置
# DDR_NODE_MASK   --- 节点掩码           默认值空，表示设置0-15所有DDR node
#
# 日志保存时间，默认保存7天
LOG_BACKUP_DURATION=7
# 检查是否为节点独占作业，即环境变量 CCS_EXCLUSIVE_LEVEL 是否存在且值为 "job"
# 目的：防止多个作业并行，重复清理环境内存，可能导致运行中的作业异常
#if [[ -n "$CCS_EXCLUSIVE_LEVEL" && "$CCS_EXCLUSIVE_LEVEL" == "job" ]]; then
#    echo "非节点独占作业，跳过hosthook"
#    exit 0
#if
# 获取当前脚本所在目录为hook脚本主目录
HOOK_HOME="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
#获取当前节点名
HOST=$(hostname)
# 清理过期日志, 默认超过7天的日志将被清理
source "$HOOK_HOME/common.sh"
cleanup_hook_logs "$HOOK_HOME/log" $LOG_BACKUP_DURATION
# 定义需要设置大页内存的项
HP_SET_OPTIONS=("DDR_64K" "DDR_2M" "DDR_32M" "DDR_1G" "OCM_64K" "OCM_2M" "OCM_32M")
HP_SET_OPTION_VALUES=(0 0 0 0 0 0 0 0)
# 获取所有环境变量名（只获取变量名）
all_vars=$(env | cut -d= -f1)
idx=0
has_memset=false
# 忽略环境变量名的大小写，检查是否有对应的内存设置环境变量存在
for var in "${HP_SET_OPTIONS[@]}"; do
    # 转为小写用于匹配
    target_lower="${var,,}"
    
    # 在所有环境变量中查找忽略大小写的匹配
    matched=""
    for env_var in $all_vars; do
        if [[ "${env_var,,}" == "${target_lower}" ]]; then
            matched="$env_var"
            break
        fi
    done
    
    if [[ -n "$matched" ]]; then
        value="${!matched}"
        if [[ -n "${value}" ]]; then
            has_memset=true
            HP_SET_OPTION_VALUES[$idx]=$value
        fi
    fi
    ((idx++))
done
# 如果有设置内存大页的环境变量存在，调用下面的脚本进行设置
if $has_memset; then
    DDR_NODE_MASK=$(get_env_ignore_case DDR_NODE_MASK)
    echo "$(printf "%s\n[%s] host prehook run command: sh %s/huge_pages.sh ${HP_SET_OPTION_VALUES[*]} \"$DDR_NODE_MASK\"" "$HOOK_LOG_CONTENT" "$HOST" "${HOOK_HOME}")" 
    sh "${HOOK_HOME}"/huge_pages.sh ${HP_SET_OPTION_VALUES[*]} "$DDR_NODE_MASK"
    if [ $? != 0 ]; then
        exit 1
    fi
fi