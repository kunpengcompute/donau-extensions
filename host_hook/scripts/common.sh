#!/bin/bash
# hook日志文件清理函数
cleanup_hook_logs() {
    local log_dir="${1:-log}"  # 第一个参数为目录，默认log
    local duration="${2:-${LOG_BACKUP_DURATION:-7}}"  # 第二个参数为天数
    
    # 检查目录是否存在
    if [[ ! -d "$log_dir" ]]; then
        return 1
    fi
    
    # 验证天数是否为有效数字
    if ! [[ "$duration" =~ ^[0-9]+$ ]]; then
        return 1
    fi
    
    # 统计要删除的文件数量
    local file_count=$(find "$log_dir" -type f -name "*.log" -mtime +$duration 2>/dev/null | wc -l)
    
    if [[ $file_count -eq 0 ]]; then
        return 0
    fi
    
    # 删除文件
    find "$log_dir" -type f -name "*.log" -mtime +$duration -delete 2>/dev/null
    
    if [[ $? -eq 0 ]]; then
        echo "成功清理 ${file_count} 个hosthook日志文件"
    else
        echo "hosthook日志文件清理失败"
        return 1
    fi
}
# 获取环境变量，忽略大小写
get_env_ignore_case() {
    local target_key="$1"
    local target_lower=$(echo "$target_key" | tr '[:upper:]' '[:lower:]')
    while IFS='=' read -r key value; do
        local key_lower=$(echo "$key" | tr '[:upper:]' '[:lower:]')
        if [[ "$key_lower" == "$target_lower" ]]; then
            echo "$value"
            return 0
        fi
    done < <(env)
    return 1
}