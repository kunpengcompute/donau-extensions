# Donau Scheduler Host Hook 脚本示例

## 1. 简介

本仓库提供 Donau Scheduler Host Hook 脚本示例，用于对独占作业执行以下计算节点侧处理：
- 作业执行前设置 DDR/OCM 大页
- 作业执行后清理 cache
- 作业执行后清理大页内存
- 按需执行内存碎片整理等操作

仓库包含执行脚本、节点设置脚本和功能脚本，用户可根据实际环境修改脚本中的参数选项、环境变量，并将脚本部署到所有计算节点均可访问的共享目录中。

## 2. 仓库内容

| 文件|	类型	|说明|
|------|------|------|
|hostPrehook.sh|	执行脚本|	作业执行前调用的 Host Hook 入口脚本|
|hostPosthook.sh|	执行脚本|	作业执行后调用的 Host Hook 入口脚本|
|set_host.sh|	节点设置脚本|	作业执行前设置节点参数，如大页内存等|
|reset_host.sh|	节点设置脚本|	作业执行后恢复节点设置|
|common.sh|	功能脚本|	公共函数、公共变量及参数处理|
|drop_cache.sh|	功能脚本|	清理 cache|
|huage.sh|	功能脚本|	大页内存/内存碎片整理相关功能|

脚本调用关系如下所示：
![图片描述](./css/Script_Relationship.PNG)

## 3. 前置条件与注意事项

1. 脚本需放置在同一个共享目录下，例如 share/hosthook，并确保所有计算节点均可访问。
2. 该目录及子目录的属主需修改为 root:root，脚本权限为500。
3. 脚本中的参数选项、环境变量需根据实际业务修改。

## 4. 部署步骤

### 4.1 放置脚本

将scripts文件夹下所有脚本放置到同一共享目录，例如：

```
mkdir -p /share/hosthook
cp scripts/*.sh /share/hosthook/
```

### 4.2 修改脚本参数

根据实际环境修改脚本中的参数选项、环境变量及共享目录路径。修改前建议备份原脚本。

### 4.3 设置目录属主

将共享目录及子目录权限属主设置为root:root。

```
chown -R root:root /share/hosthook
```

请修改所有的脚本权限为500（其他权限类型会报错）。

```
chmod 500 /share/hosthook/*.sh
```

### 4.4 配置 Host Hook

在 Donau Scheduler 中将 hostPrehook.sh、hostPosthook.sh 配置为 Host Hook 执行脚本，具体配置方法请参见《Kunpeng DonauKit 26.2.0 产品文档 01》。
- 可选：**通过热配置项全局级别配置**。
    1. 以DonauKit运维登录用户（如donau_guest）登录CLI所在节点，切换至具有CLI命令超级管理员权限的用户，并获取token。
    2. 配置Host Hook文件路径。

        ```
        dconf config update -n job.hostPreHook.filePath -v        "/share/hosthook/hostPrehook.sh"
        dconf config update -n job.hostPostHook.filePath -v     "/share/hosthook/hostPosthook.sh"
        ```

    3. 配置Host Hook超时时间。

        ```
        dconf config update -n job.hostPreHook.wallClockLimit -v 600
        dconf config update -n job.hostPostHook.wallClockLimit -v 300
        ```

        > **说明**：job.hostPreHook.wallClockLimit和job.hostPostHook.wallClockLimit分别为hostPreHook和hostPostHook的超时时间，默认为180，取值范围0~31536000，0表示不限制超时时间，单位为秒。

- 可选：**通过命令行进行队列级别配置**。命令行示例如下所示。

    ```
    dconf queue create -n highQueue01 -u 'ccs_cli' --attribute '{"hostPreHook": {"filePath": "/share/hosthook/hostPrehook.sh","wallClockLimit": 180},"hostPostHook": {"filePath": "/share/hosthook/hostPosthook.sh","wallClockLimit": 180}}'
    ```

- 可选：**通过配置文件进行队列级别配置**。在“scheduler-queues-config.yaml”配置文件添加hosthook配置，并重启服务使配置生效，配置文件方式示例如下所示。

    ```
    hostPreHook:
      filePath: /share/hosthook/hostPrehook.sh
      wallClockLimit: 180
    hostPostHook:
      filePath: /share/hosthook/hostPosthook.sh 
      wallClockLimit: 180
    ```

## 5. 提交作业示例

通过 dsub --env 指定环境变量时，格式为 key=value;key1=value1...，多个环境变量使用英文分号;分隔。环境变量 key 不区分大小写，例如 ddr_2m 与 DDR_2M 等效。cmd 为示例占位符，实际使用时请替换为命令。

### 示例 1：作业执行后清理 cache

```
dsub -x job --env "DROP_CACHE=true" cmd
```

> **说明**：DROP_CACHE=true 表示作业执行后清理 cache。-x job表示节点独占作业。

### 示例 2：作业执行前设置大页，作业执行后清理 cache 和大页内存

```
dsub --env "DROP_CACHE=true;DDR_64K=4;OCM_2M=10" cmd
```

> **说明**：
> - DROP_CACHE=true：作业执行后清理 cache。
> - DDR_64K=4：设置 64K DDR 大页数量为 4。
> - OCM_2M=10：设置 2M OCM 大页数量为 10。

相关参数说明请参见“可选参数表”。

### 示例 3：作业执行前不做任何处理，作业执行完成后，默认配置下会自动清理 cache

```
dsub -x job cmd
```

> **说明**：未指定大页及 DROP_CACHE 环境变量，按默认行为执行，不设置大页。-x job表示节点独占作业。

### 环境变量大小写示例

以下两条命令等效：

```
dsub --env "ddr_2m=10;ocm_64k=10" cmd
dsub --env "DDR_2M=10;OCM_64K=10" cmd
```

## 6. 可选参数表

|参数类别|	参数|	数据类型| 	默认值                     |	描述|
|------|------|------|--------------------------|------|
|DDR 大页数量|	DDR_64K|	Integer| 	空：不设置                   |	64K DDR 大页数量|
|DDR 大页数量|	DDR_2M|	Integer	| 空：不设置                    |	2M DDR 大页数量|
|DDR 大页数量|	DDR_32M|	Integer	| 空：不设置                    |	32M DDR 大页数量|
|DDR 大页数量|	DDR_1G|	Integer| 	空：不设置                   |	1G DDR 大页数量|
|OCM 大页数量|	OCM_64K|	Integer| 	空：不设置                   |	64K OCM 大页数量|
|OCM 大页数量|	OCM_2M|	Integer| 	空：不设置                   |	2M OCM 大页数量|
|OCM 大页数量|	OCM_32M|	Integer| 	空：不设置                   |	32M OCM 大页数量|
|节点掩码	|DDR_NODE_MASK|	Integer| 	空：表示设置 0-15 所有 DDR node |	节点掩码|
|清理 cache|	DROP_CACHE|	Boolean	| ture：清理                  |	是否清理 cache|

## 7. 验证与排查

1. 提交作业后，查看/share/hosthook/log下执行日志，确认 hostPrehook.sh、hostPosthook.sh 是否被正常调用。
2. 检查节点大页配置是否符合 DDR_*、OCM_* 参数预期。
3. 检查作业结束后 cache 是否按 DROP_CACHE 配置清理。
4. 若脚本未生效，请检查：
    - 脚本是否位于所有计算节点可访问的共享目录；
    - 目录及子目录属主是否为 root:root；
    - 脚本参数、环境变量拼写是否正确；
    - Donau Scheduler Host Hook 配置是否指向正确的 hostPrehook.sh、hostPosthook.sh；
    - 作业是否为独占作业，以及 --env 参数是否随作业正确传递。