#!/bin/bash
# 获取本机hostname
HOST=$(hostname)
# 从环境变量读取超时时间（秒），默认60秒
TIMEOUT=${DROP_CACHE_TIMEOUT_SECONDS:-120}
# 在指定超时时间内顺序执行两个缓存清理命令
timeout "$TIMEOUT" bash -c -p 'echo 3 > /proc/sys/vm/drop_caches; echo 1 > /proc/sys/vm/compact_memory'
# 检查退出码，124表示超时
if [ $? -eq 124 ]; then
    echo "[$HOST] fail to drop cache, command execution timeout ${TIMEOUT}s"
    exit 124
fi
echo "[$HOST] drop cache successfully"
exit 0