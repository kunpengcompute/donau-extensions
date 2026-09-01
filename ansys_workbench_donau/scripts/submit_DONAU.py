import sys
#import ansLocale
import os
import tempfile
import os.path
import shutil
import glob
import shlex
import subprocess
import time
import platform

# 配置需要使用exagear转码的应用如fluent应用需要转码，则配置exagearApp = {"Workbench_FLUENT", "Workbench_OPENFOAM"}
exagearApp = {}

print('RSM_HPC_DEBUG=Overriding DONAU dsub with this wrapper...')

_dsub = "dsub"

# if RSM_HPC_QUEUE not defined then assume in native
_queue = os.getenv("RSM_HPC_QUEUE")
if not _queue == None:
    _dsub += " -q " + _queue

# 在 RSM 中定义配置时，HPC 资源选项卡上“Job submission arguments”属性的数值。
# 工作台/RSM 并不定义或操作这些由管理员指定的选项,相当于透传过来的
_nativeOptions = os.getenv("RSM_HPC_NATIVEOPTIONS")
if not _nativeOptions == None:
    _dsub += " " + _nativeOptions

# 限制在1个节点执行作业
_distributed = os.getenv("RSM_HPC_DISTRIBUTED")
if _distributed == None or _distributed == "FALSE":
    _dsub += " -nn 1 "

# 在-R"cpu=1"的场景下， 作业副本数
_cores = os.getenv("RSM_HPC_CORES")
if not _cores == None:
   _dsub += " -N " + _cores

# 作业名称
_jobname = os.getenv("RSM_HPC_JOBNAME")
if not _jobname == None:
   _dsub += " --name \\\"" + _jobname + "\\\"" 

# 标准输出
_stdoutfile = os.getenv("RSM_HPC_STDOUTFILE")
if not _stdoutfile == None:
   _dsub += " -o " + _stdoutfile

# 错误输出
_stderrfile = os.getenv("RSM_HPC_STDERRFILE")
if not _stderrfile == None:
   _dsub += " -e " + _stderrfile

# 任务执行路径
_share = os.getenv("RSM_HPC_STAGING")
if not _share == None:
    _dsub += " --cwd " + _share

# 将占位符替换为实际值，如$var替换为环境变量中的var
_dsub = os.path.expandvars(_dsub);
os.chdir(_share)

# 执行命令
_subCommand = os.getenv("RSM_HPC_COMMAND")
_jobType = os.getenv("RSM_HPC_JOBTYPE")

if not _subCommand== None:
    if not _jobType== None and _jobType in exagearApp:
        _dsub += "exagear -- /bin/sh " + _share + "/" + _subCommand
    else:
        _dsub += " /bin/sh " + _share + "/" + _subCommand
   
print(('RSM_HPC_DEBUG=' + _dsub));

# 将字符串按照shell语法拆分成列表
_argList = shlex.split(_dsub)
print(('RSM_HPC_DEBUG=' + str(_argList)))

# 打输出标识符，解释的时候使用
print('START')
sys.stdout.flush()
sys.stderr.flush()

# 在当前路径下执行shell命令
_process = subprocess.Popen(_argList, cwd=os.getcwd())

try:
    # 循环等待执行结果
    while _process.poll() == None:
        time.sleep(1)
except:
    pass

sys.stdout.flush()
sys.stderr.flush()

sys.exit(0)

