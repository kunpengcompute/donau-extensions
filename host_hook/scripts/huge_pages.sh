#!/bin/bash
# 检查参数个数（允许第9个可选静默参数）
if [ $# -lt 8 ] || [ $# -gt 9 ]; then
    echo "用途：设置本节点的OCM、DDR大页数量，可设置64KB、2M、32M、1G"
    echo "Usage: $0 <ddr_64k> <ddr_2m> <ddr_32m> <ddr_1g> <ocm_64k> <ocm_2m> <ocm_32m> DDR_NODE_MASK [quiet]"
    echo "Example: $0 16 8 2 4 8 4 1 2 DDR_NODE_MASK quiet"
    echo "  quiet: any non-empty value suppresses all output"
    exit 1
fi
# 读取参数（顺序：64k, 2M, 32M, 1G）
ddr_64k=$1
ddr_2m=$2
ddr_32m=$3
ddr_1g=$4
ocm_64k=$5
ocm_2m=$6
ocm_32m=$7
MASK_NODE=$9
if [ -z "${MASK_NODE}" ]; then
    MASK_NODE=$((2#1111111111111111))
fi
HOSTNAME=$(hostname)
# 定义大页类型列表（从小到大）
size_list=("64kB" "2048kB" "32768kB" "1048576kB")
# 初始化累加器（DDR 和 OCM 各4种类型）
declare -A ddr_actual ocm_actual
for size in "${size_list[@]}"; do
    ddr_actual["$size"]=0
    ocm_actual["$size"]=0
done
real_ddr_node_count=0
# 设置 DDR 节点 (0-15)
for i in $(seq 0 15); do
    idx=0
    node_count_added=0
    for size in "${size_list[@]}"; do
        nr_file="/sys/devices/system/node/node${i}/hugepages/hugepages-${size}/nr_hugepages"
        if [ -f "$nr_file" ]; then
        NODE_SHF=$(( 1 << i ))
        if (( ${MASK_NODE} & ${NODE_SHF} )); then
              # 根据索引选择对应的 DDR 参数
              case $idx in
                  0) val=$ddr_64k ;;
                  1) val=$ddr_2m ;;
                  2) val=$ddr_32m ;;
                  3) val=$ddr_1g ;;
              esac
              # 写入目标值
              echo "$val" > "$nr_file" 2>/dev/null
              # 读取实际值并累加
              actual=$(cat "$nr_file" 2>/dev/null)
          if [ "$val" != "$actual" ]; then
          echo "[$HOSTNAME] fail to set ddr huage pages for numa node[$i]"
          exit 1
          fi
              if [ $actual != 0 ]; then
                  ddr_actual["$size"]=$((ddr_actual["$size"] + actual))
              if [ $node_count_added == 0 ]; then
                 ((real_ddr_node_count++))
             node_count_added=1
          fi
          fi
       fi
        else
            # 文件不存在时不累加（实际值为0）
            :
        fi
        ((idx++))
    done
done
# 设置 OCM 节点 (16-31)
for i in $(seq 16 31); do
    idx=0
    for size in "${size_list[@]}"; do
        nr_file="/sys/devices/system/node/node${i}/hugepages/hugepages-${size}/nr_hugepages"
        if [ -f "$nr_file" ]; then
            case $idx in
                0) val=$ocm_64k ;;
                1) val=$ocm_2m ;;
                2) val=$ocm_32m ;;
            esac
            echo "$val" > "$nr_file" 2>/dev/null
            actual=$(cat "$nr_file" 2>/dev/null)
        if [ "$val" != "$actual" ]; then
                echo "[$HOSTNAME] fail to set ocm huage pages for numa node[$i]"
                exit 1
            fi
            if [ -n "$actual" ]; then
                ocm_actual["$size"]=$((ocm_actual["$size"] + actual))
            fi
        fi
        ((idx++))
    done
done
# DDR 输出
ddr_expected_64k=$((ddr_64k * real_ddr_node_count))
ddr_expected_2m=$((ddr_2m * real_ddr_node_count))
ddr_expected_32m=$((ddr_32m * real_ddr_node_count))
ddr_expected_1g=$((ddr_1g * real_ddr_node_count))
echo -n "[$HOSTNAME] DDR: 64K: ${ddr_actual["64kB"]} (exp $ddr_expected_64k), "
echo -n "2M: ${ddr_actual["2048kB"]} (exp $ddr_expected_2m), "
echo -n "32M: ${ddr_actual["32768kB"]} (exp $ddr_expected_32m), "
echo -n "1G: ${ddr_actual["1048576kB"]} (exp $ddr_expected_1g), "
# OCM 输出
ocm_expected_64k=$((ocm_64k * 16))
ocm_expected_2m=$((ocm_2m * 16))
ocm_expected_32m=$((ocm_32m * 16))
echo -n "OCM: 64K: ${ocm_actual["64kB"]} (exp $ocm_expected_64k), "
echo -n "2M: ${ocm_actual["2048kB"]} (exp $ocm_expected_2m), "
echo -n "32M: ${ocm_actual["32768kB"]} (exp $ocm_expected_32m), "
echo "1G: ${ocm_actual["1048576kB"]} (exp $ocm_expected_1g)"
# 检查并输出警告（如果有不符）
warn_flag=0
if [ "${ddr_actual["64kB"]}" -ne $ddr_expected_64k ]; then
    echo "[$HOSTNAME] Warning: DDR 64K actual (${ddr_actual["64kB"]}) != expected ($ddr_expected_64k)" >&2
    warn_flag=1
fi
if [ "${ddr_actual["2048kB"]}" -ne $ddr_expected_2m ]; then
    echo "[$HOSTNAME] Warning: DDR 2M actual (${ddr_actual["2048kB"]}) != expected ($ddr_expected_2m)" >&2
    warn_flag=1
fi
if [ "${ddr_actual["32768kB"]}" -ne $ddr_expected_32m ]; then
    echo "[$HOSTNAME] Warning: DDR 32M actual (${ddr_actual["32768kB"]}) != expected ($ddr_expected_32m)" >&2
    warn_flag=1
fi
if [ "${ddr_actual["1048576kB"]}" -ne $ddr_expected_1g ]; then
    echo "[$HOSTNAME] Warning: DDR 1G actual (${ddr_actual["1048576kB"]}) != expected ($ddr_expected_1g)" >&2
    warn_flag=1
fi
if [ "${ocm_actual["64kB"]}" -ne $ocm_expected_64k ]; then
    echo "[$HOSTNAME] Warning: OCM 64K actual (${ocm_actual["64kB"]}) != expected ($ocm_expected_64k)" >&2
    warn_flag=1
fi
if [ "${ocm_actual["2048kB"]}" -ne $ocm_expected_2m ]; then
    echo "[$HOSTNAME] Warning: OCM 2M actual (${ocm_actual["2048kB"]}) != expected ($ocm_expected_2m)" >&2
    warn_flag=1
fi
if [ "${ocm_actual["32768kB"]}" -ne $ocm_expected_32m ]; then
    echo "[$HOSTNAME] Warning: OCM 32M actual (${ocm_actual["32768kB"]}) != expected ($ocm_expected_32m)" >&2
    warn_flag=1
fi
if [ "${ocm_actual["1048576kB"]}" -ne $ocm_expected_1g ]; then
    echo "[$HOSTNAME] Warning: OCM 1G actual (${ocm_actual["1048576kB"]}) != expected ($ocm_expected_1g)" >&2
    warn_flag=1
fi
# 如果没有任何警告，输出完成信息（可选）
if [ $warn_flag -eq 0 ]; then
    echo "[$HOSTNAME] All huge page settings matched expectations."
    exit 0 
fi
exit 1