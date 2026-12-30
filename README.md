# donau-extensions

## 简介
donau-extensions 是面向鲲鹏 HPC 集群调度场景的生态与功能扩展仓库，用于帮助使用者快速完成各类应用的调度适配。

## 案例说明
### ansys_workbench_donau
为解决本地工作站算力不足、单机仿真效率低的问题，打通 Ansys Workbench 与 Donau HPC集群业务链路。用户可在 Workbench 原生界面提交仿真作业、查看任务进度，自动回传计算结果，充分复用集群算力，提升仿真求解效率。

### host_hook
提供 Donau Scheduler Host Hook 脚本示例，用于对独占作业的计算节点执行作业前处理与作业后处理：作业执行前按需设置 DDR/OCM 大页内存，作业执行后清理 cache、恢复节点设置。用户通过提交作业时的环境变量（如 DDR_2M、OCM_2M、DROP_CACHE）控制各项功能开关。脚本部署到所有计算节点可访问的共享目录，并在 Donau Scheduler 中完成 Host Hook 配置后，即可随作业自动执行。

仓库后续将陆续新增各类HPC应用的Donau适配案例。

## 使用说明
所有应用适配案例均独立存放于各自子目录中，具体使用方法，请参考对应目录内的 README 文档。

## 声明
本仓库所有适配脚本、模板文件与配置示例均为技术参考样例，用于辅助业务快速适配Donau调度能力。生产环境使用请根据集群实际配置、运维规范自行测试与调整。
