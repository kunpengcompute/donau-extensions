# 实施目标

为解决本地工作站仿真算力不足、单机求解效率低的问题，预期打通 Ansys Workbench 与 Donau 高性能集群的业务链路：依托远程调度能力，实现用户直接在 Workbench 原生界面完成仿真作业提交、进度实时查询、计算结果回传与报告查看，最大化利用集群高性能计算资源，大幅提升仿真求解效率与工作便捷度。

# 实施方案

RSM（Remote Solve Manager，远程求解管理器）是 Ansys 官方提供的远程调度管理工具，核心用于实现本地 Ansys 仿真作业向远端高性能集群的分发、调度与管理，是打通 Ansys 桌面端与 HPC 集群的核心中间组件。

本案例基于 **本地工作站部署 RSM Client（客户端）+ Donau 集群登录节点部署 RSM Launcher（服务端）** 架构，实现 Workbench 与 Donau 调度器的对接。

整体业务流转逻辑：

1. **作业发起**：用户在本地Workbench完成仿真工程，将作业下发至本地RSM Client；

2. **连接同步**：RSM Client通过专属内部通信协议，与Donau集群登录节点上的RSM Launcher建立稳定连接，并同步作业数据；

3. **转换提交**：RSM Launcher将作业信息转换为Donau调度器的CLI命令，最终通过命令行接口将作业提交至Donau集群计算节点执行。

   ![image-20260825145844848](resource/image-20260825145844848.png)

# 实践案例

## 软件版本

| 软件                      | 版本                              |
| ------------------------- | --------------------------------- |
| Ansys                     | ANSYS.2024.R1.Products.Linux64    |
| Donau调度器               | Kunpeng_DonauKit_26.2.0_Linux-x64 |
| 本地工作站操作系统        | CentOS-7.6-x86_64                 |
| Donau集群登录节点操作系统 | CentOS-7.6-x86_64                 |

## 前置要求

1. 本地工作站已完成Ansys套件的安装，包括 Workbench、RSM、Fluent 组件；
2. Donau 集群已部署完成，集群服务运行正常、节点通信正常。

## 调整Donau调度器认证信息过期时间

为避免用户频繁执行[多瑙调度器的登录认证](#普通用户登录Donau调度器)，建议调整调度器认证信息过期时间，具体操作步骤如下：

1. 以root用户登录Donau调度器管理节点；
2. 打开 **[DonauInstall]/batch/auth_server/config/config.properties** 配置文件，修改 **expire.time.ak** 配置项的值为2147483647；
3. 执行命令`systemctl restart batch-auth_server.service`重启调度器Auth Server认证服务。

> 说明: 若瑙调度器的部署方式为HA，则需要在主备节点均执行操作1-3；
>
> [DonauInstall]为Donau调度器安装路径。

## Donau集群登录节点配置

### 安装Ansys RSM Launcher和仿真软件

Donau集群登录节点，安装Ansys相关组件， 安装过程参考[Ansys安装官方文档](https://ansyshelp.ansys.com/public/account/secured?returnurl=/Views/Secured/corp/v242/en/auto_inst/auto_inst_running.html)，本章节不再赘述，需要注意以下两点：

1. 需要将软件安装在Donau集群共享路径，以便Donau集群计算节点可以运行仿真任务;

2. 部分组件包括 **RSM Launcher** 和 必要的仿真软件，在安装时，注意勾选**Remote Solve Manager Standalone Services**，安装RSM Launcher。

![image-20260808095104932](resource/image-20260808095104932.png)

### 启动Ansys RSM Launcher

RSM Launcher 以守护进程形式运行，负责与本地 RSM Client 建立通信、转发作业任务，软件安装后默认不会自启动，需手动配置启动，步骤如下：

1. 切换到 **[AnsysInstall]/RSM/Config/tools/linux** 路径，执行命令以守护进程模式启动服务（默认开机自启）：

   ```shell
   ./rsmconfig -launcher
   ```

2. 执行进程查询命令验证启动状态`ps aux | grep Ans.Rsm`，回显结果包含**Ans.Rsm.Launcher.exe -noshutdown**即为启动成功，成功示例：

   ```shell
   [root@node1 linux]# ps aux | grep Ans.Rsm
   root      3007  0.0  0.0 112712   984 pts/4    S+   10:49   0:00 grep --color=auto Ans.Rsm
   rsmadmin 13537  0.1  0.2 656220 33956 ?        Sl   10:42   0:00 mono /ansys/ansys_inc/v241/RSM/bin/Ans.Rsm.Launcher.exe -noshutdown
   ```

### Ansys RSM Launcher对接 Donau 脚本部署

1. 当前仓库目录下提供了 Ansys Workbench 对接 Donau 集群的配置文件及对接脚本，请通过克隆仓库或下载本模块的方式获取；

2. 编辑 RSM 核心配置文件 `[AnsysInstall]/RSM/Config/xml/jobConfiguration.xml`，新增 Donau 调度器适配配置：

   ```xml
   <keyword name="DONAU">
   	<hpcCommands name="hpc_commands_DONAU.xml" />
   </keyword>
   ```

3. 将仓库 `xml` 目录下的 `hpc_commands_DONAU.xml` 配置文件，上传至服务器 `[AnsysInstall]/RSM/Config/xml` 目录；
4. 将仓库 `scripts` 目录下的 `donauParsing.py`、`submit_DONAU.py` 脚本文件，上传至服务器 `[AnsysInstall]/RSM/Config/scripts` 目录。

## 本地工作站配置

注意：RSM Client 集群配置为**用户独立配置**，不同操作系统登录用户需单独配置，配置不共享。

### 普通用户登录Donau调度器

1. 普通用户ssh登录到Donau集群登录节点，执行命令dlogin，输入用户密码，完成调度器身份认证：

   ```shell
   [ccs_cli@node1 ~]$ dlogin
   Please enter the password:
   ****************************************************************************
   The token is obtained successfully.
   ```

### RSM Client 配置 Donau 集群连接信息

1. 普通用户登录本地工作站，切换到 **[AnsysInstall]/RSM/Config/tools/linux** 路径下，执行命令`./rsmclusterconfig`，进入RSM Client配置页面：

   ![image-20260808114611324](resource/image-20260808114611324.png)

2. 增加Donau集群配置项

   ![image-20260808115019256](resource/image-20260808115019256.png)

   选中界面左侧集群区域（圈 1），点击加号按钮（圈 2）新增集群配置，右侧会生成全新的集群配置页面（圈 3），后续依次完成三大模块参数配置（圈 4）。

3. HPC Resource 集群资源参数配置

   ![image-20260808120142550](resource/image-20260808120142550.png)

   切换至 HPC Resource 卡片（圈 1），按如下参数配置：


-  圈 2：自定义集群展示名称（Workbench 作业提交界面展示名称）；
-  圈 3：选择 `Custom` 自定义模式；
-  圈 4：填写 Donau 集群登录节点 IP 或域名；
-  圈 5：固定填写 `DONAU`；
-  圈 6：选择登录节点对应的操作系统类型；
-  圈 7、圈 8：勾选对应功能选项；
 配置完成后点击 `Apply` 保存参数。

4. File Management 文件传输配置
   ![image-20260808141853058](resource/image-20260808141853058.png)

- 圈 1：启用 RSM 内置文件传输功能，填写 Donau 集群共享存储路径，作为本地工作站传输文件到Donau集群的目标路径；
- 圈 2：勾选该选项，将上述共享路径设为集群作业运行工作目录；
  配置完成后点击 `Apply` 保存参数。

5. 配置Queues
   ![image-20260808142721203](resource/image-20260808142721203.png)

- 圈 1：点击加号新增队列映射规则；
- 圈 2：填写 RSM 前端队列名称（Workbench 提交作业可选队列）；
- 圈 3：填写 Donau 集群后端真实调度队列名称，实现前后端队列映射；
- 配置完成点击 `Apply` 保存；
- 圈 4：点击 `Submit` 执行连通性测试，首次测试需输入 Donau 集群用户名及密码，系统自动提交测试作业；
- 圈 5: 出现绿色对勾即代表集群对接测试成功；
- 圈 6 可查看完整测试日志。

## 业务操作案例

### 集群仿真作业提交

1. 普通用户登录本地工作站，执行命令 **[AnsysInstall]/Framework/bin/Linux64/runwb2**启动Workbench

   ![image-20260808144524444](resource/image-20260808144524444.png)

2. 将 Fluent 仿真模块拖拽至工程空白窗口，新建仿真工程

   ![image-20260808144622872](resource/image-20260808144622872.png)

3. 导入仿真算例 cas 文件，测试算例可从对应仓库 cas 目录获取

   ![image-20260808144853805](resource/image-20260808144853805.png)

4. 配置远端集群求解参数

	1）打开Solution的属性面板

   ![image-20260808145418700](resource/image-20260808145418700.png)

	2）配置作业远端提交规则

   ![image-20260808145736471](resource/image-20260808145736471.png)
   
- 圈 1：选择 `Submit to Remote Solve Manager`，开启远端集群提交模式；
  
- 圈 2：选择已配置的 RSM 队列，系统自动匹配映射的 Donau 集群及队列信息（圈 3）；
- 圈 4：自定义仿真作业名称；
- 圈 5：选择并行执行模式；
- 圈 6：填写并行计算进程数；

	配置完成后 `Ctrl+S` 保存工程文件。

5. 提交作业至 Donau 集群

	1）提交作业

	![image-20260808150353824](resource/image-20260808150353824.png)

	2）作业运行进度查看

	![image-20260808151014010](resource/image-20260808151014010.png)

	点击圈 1 按钮可打开集群作业详情面板（圈 2），查看作业在Donau集群的执行信息；
	点击圈 3 可打开任务进度面板（圈 4），实时查看整体仿真任务求解进度。

### 作业报告获取

1. 更新报告

	![image-20260808151436188](resource/image-20260808151436188.png)

2. 打开报告查看

	![image-20260808151507347](resource/image-20260808151507347.png)

	![image-20260808151608267](resource/image-20260808151608267.png)