# Donau portal 多集群 LSF 适配脚本示例

## 1. 项目简介

本仓库提供了 Donau Portal 对接 **LSF** 类型集群的最佳实践脚本，方便用户参考集成，脚本主要能力包含：
- 采集LSF集群节点信息
- 采集LSF集群作业信息
- 提交作业到LSF集群
- 查询LSF集群作业信息
- 操作LSF集群作业
- 查询LSF集群队列信息

## 2. 仓库内容

| 脚本类型       | 脚本名称                              |
| -------------- | ------------------------------------- |
| 节点信息采集   | `node`、`nodeSample`                  |
| 作业信息采集   | `job`、`jobSample`、`job_date`、`jobSample_date` |
| 作业提交       | `submit`                              |
| 作业查询       | `query`                               |
| 作业操作       | `stop`、`resume`、`rerun`、`suspend`  |
| 队列查询       | `query-active`、`cluster_queue_info`  |

## 3. 前置条件与注意事项

1. 当前脚本适配是针对Kunpeng DonauKit 26.2.0及之后的版本。
2. 在修改脚本权限和属主之前，请确认当前 Client 安装用户及用户组信息无误。
3. 所有脚本执行前请确保 LSF 调度器服务状态正常且环境变量（`profile.lsf`）配置正确。
4. 涉及文件传输或部署操作时，建议在业务低峰期进行，避免影响正在运行的作业。

## 4. 部署步骤

> **注意**：如果 LSF 节点 `lsf.conf` 文件中未配置 `LSB_DISPLAY_YEAR` 参数，则需要修改脚本 `job_date`、`jobSample_date` 文件名为 `job`、`jobSample`，覆盖原脚本。

### 4.1 放置脚本

将LSF-Script目录下所有文件放置到 `{INSTALL_PATH}/huawei/portal/ac/scripts/scheduler/{SCHEDULER_TYPE}/` 目录下。

```bash
   cp -r LSF-Script/* {INSTALL_PATH}/huawei/portal/ac/scripts/scheduler/{SCHEDULER_TYPE}/
```
> - `INSTALL_PATH`：Client 安装目录
> - `SCHEDULER_TYPE`：调度器类型（如 `LSF`）

### 4.2 目录结构
将附件中的脚本拷贝到对应的目录中，目录结构如下:

```
LSF/
├── collection/
│   ├── job
│   └── jobSample
├── job/
│   ├── query
│   ├── rerun
│   ├── resume
│   ├── stop
│   ├── submit
│   └── suspend
├── node/
│   ├── node
│   └── nodeSample
└── queue/
    ├── query-active
    └── cluster_queue_info
```

### 4.3 修改属主及权限

更改脚本文件属主为 Client 安装用户(示例中为ccp_master)，权限为 `644`。
```bash
   chown -R ccp_master ./LSF/*
   chmod -R 644 ./LSF/*
```

更改脚本目录权限为 `711`。
```bash
   chmod 711 ./LSF/*
```

### 4.4 替换环境变量参数

执行以下命令，修改脚本文件中的环境变量参数（替换占位符 `@SCHEDULER_PROFILE_PATH@` 为实际 LSF profile 路径）。

```bash
sed -i "s#@SCHEDULER_PROFILE_PATH@#/opt/lsf/conf/profile.lsf#g" $(grep -rl '@SCHEDULER_PROFILE_PATH@' /opt/huawei/portal/ac/scripts/scheduler/LSF)
```

> - `/opt/lsf/conf/profile.lsf`：LSF 调度器环境变量路径
> - `/opt/huawei/portal/ac/scripts/scheduler/LSF`：当前 Client 节点调度器脚本目录

### 4.5 统一文件格式

修改脚本文件的文件格式为 **unix**。

**方式一：使用 dos2unix（推荐，已安装可直接使用）**

```bash
dos2unix filename1 filename2 filename3
```

**方式二：手动修改（未安装 dos2unix 时）**

```bash
vim filename
# 输入 :set ff=unix 然后回车
# 输入 :wq! 保存文件
```

## 5. 使用说明

1. 使用 PuTTY 工具，以 `root` 用户登录 Donau Portal Client 节点。
2. 切换至远程集群脚本目录：

   ```bash
   cd /opt/huawei/portal/ac/scripts/scheduler/{scheduler_type}
   ```

   > - `/opt/huawei`：Donau Portal 安装路径
   > - `{scheduler_type}`：第三方调度器类型
   > - 脚本权限均为 `644`
   > - 脚本属主和属组均为 Donau Portal 运维管理员（如 `ccp_master`）及其用户组

3. 集成作业脚本。
   远程集群脚本输入输出参数说明请参见《多集群使用指导说明书》。

   > **须知**
   > - 用户业务场景中会集成多种应用，且应用集成较复杂，Donau Portal 无法预测脚本中的命令输入，用户需确保脚本的安全性，防止恶意命令的注入。
   > - `node` 目录和 `collection` 目录下脚本提供"主机"、"监控中心"、"作业管理"中主机和作业信息来源，若某些字段采集不到，则"主机"、"监控中心"、"作业管理"中该字段对应信息将无法显示。

4. 使用 PuTTY 工具，以 `root` 用户登录 Donau Portal 节点（若为 HA 场景，需登录主备 Donau Portal 节点），参考步骤 2、步骤 3 修改集成脚本。

