#!/bin/bash
# host posthook 入口脚本，检查CCS_JOB_ID环境变量，确定是否在作业运行环境中执行脚本
[[ ! -n $CCS_JOB_ID ]] && echo "environment variable CCS_JOB_ID is empty, not execute in a job" && exit 1
# host posthook script 在共享文件系统中的目录位置
HOOK_SCRIPT_TOP_DIR=$(cd "$(dirname "$0")" && pwd)
#
# host posthook script 生成的日志文件目录为当前脚本所在目录
HOOK_LOG_TOP_DIR=${HOOK_SCRIPT_TOP_DIR}/log
[[ ! -d "$HOOK_LOG_TOP_DIR" ]] && mkdir "$HOOK_LOG_TOP_DIR" && chmod 755 "$HOOK_LOG_TOP_DIR"
#
# host posthook script 的输出(stdout&stderr)日志文件
HOST_HOOK_LOG_FILE=${HOOK_LOG_TOP_DIR}/host-posthook-${CCS_JOB_ID}.log
#
#
# 下面是节点初始化脚本执行完成后，将host posthook的日志同步到共享文件
#
# 本地 host post hook日志文件临时文件
LOCAL_HOOK_LOG_FILE="${CCS_AGENT_TMP_PATH}/host-posthook-${CCS_JOB_ID}.log"
#
# 执行host环境重置主脚本
sh ${HOOK_SCRIPT_TOP_DIR}/reset_host.sh > ${LOCAL_HOOK_LOG_FILE} 2>&1

[[ ! -f $HOST_HOOK_LOG_FILE ]] && touch $HOST_HOOK_LOG_FILE && chmod 444 $HOST_HOOK_LOG_FILE
# 将本地日志同步到共享, 并删除本地日志
cat $LOCAL_HOOK_LOG_FILE >> $HOST_HOOK_LOG_FILE
rm -f $LOCAL_HOOK_LOG_FILE