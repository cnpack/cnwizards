# WANT 构建工具 - CnPack 复刻版 Pascal 源码

本目录是根据 `cnwizards/Make/want.exe`（原 Juancarlo Anez 的 WANT 0.3.3 + CnPack 扩展，
源码已遗失）的**逆向分析 + 原版 0.3.3 开源源码比对**复刻出的 Pascal 源码，可用
Delphi 7（及 5 - RAD Studio 2007 等非 Unicode 版本）编译为 Windows 控制台程序，
亦可被 FPC 编译（用于语法检查 / POSIX 平台运行）。

XML 解析使用 CnVCL 的 CnXML 单元，不再使用自制 MiniDOM/MiniXML。

## 源码文件

```
  Want.inc                     共享编译设置（FPC 模式 / 平台宏归一化）
  Want.dpr                     主程序（控制台；EWantException 退出码 1，其余 2）
  WantClasses.pas              核心：元素树、属性存储（先到先得/overwrite）、
                               ${} %{} ={} ?{} @{} 五种宏展开、目标调度、元素注册表
  WantUtils.pas                字符串/文件/环境/INI 工具（替代原 JALStrings + Jcl*）
  WildPaths.pas                路径与 * ? ** 通配匹配（原 lib/WildPaths.pas），
                               含 CurrentDir/ChangeDir/Wild/StringToFile 等
  WantProcesses.pas            子进程（复刻 JalProcesses：lpCommandLine 裸命令行 +
                               匿名管道捕获 stdout/stderr，EOF/ReadLine 行读取）
  Win32Implementations.pas     VERSIONINFO 与 Borland 注册表（RootDir/Library Search Path）
  ScriptParser.pas             CnXML -> 构建模型（属性解析期即展开、'_' 前缀回退、
                               HasAttribute 记录、property 元素解析期即生效）
  ScriptRunner.pas             构建编排（复刻原 ScriptRunner：Schedule 调度、
                               目标/任务级 ChangeDir、任务失败转换）
  ConsoleScriptRunner.pas      命令行入口（-h/-v/-L/-buildfile/-D/verbose/debug/quiet/nocolor）
  BuildListeners.pas           监听器基类（级别过滤 + #10 分行 + 失败标志）
  ConsoleListener.pas          控制台输出（[task] 前缀右对齐 14 列、按级别着色、
                               右边距 76 折行、BUILD FAILED / Build complete.）
  ExecTasks.pas                exec/shell + arg（quiet/过滤器/errorlevel/output/SkipLines）
  DelphiTasks.pas              dcc/brcc（HasAttribute 门控开关、消息正则分类、
                               exename 扩展、注册表定位、cfg 改名恢复、define/unitalias 等）
  FileTasks.pas                copy/move/delete/mkdir/touch + include/exclude
  EchoTasks.pas                echo（含 input 模板模式，复刻原版语义）
  IniFileTasks.pas             ini + read/write
  Properties.pas               property 任务
  TimeElements.pas             tstamp/format（dstamp/tstamp(hhnn)/today/ticks 等）
  WantTasks.pas                嵌套 want（子工程构建）
  EditTasks.pas                loadfile（原 EditTasks.pas 的子集）
```

原 exe 中的 DUnit、CVS、FTP、Zip/GZip、style/xmlproperty/input/regexp、say/log 等
任务未被 cnwizards/Make/want.xml 使用，未复刻。

## 编译

Delphi（dcc32，D7 等非 Unicode 版本）：

```
cd cnwizards/Tool/Want
dcc32 -B -Q -Ebin -U.;..\..\cnvcl\Source\Common;..\..\cnvcl\Source\Crypto -I.;..\..\cnvcl\Source\Common Want.dpr
```

FPC（语法检查 / POSIX 构建）：

```
fpc -B -O1 -FE. -FU. -Fu../../cnvcl/Source/Common -Fu../../cnvcl/Source/Crypto -Fi../../cnvcl/Source/Common Want.dpr
```

注意：本目录所有 .pas 按仓库惯例为 GBK + CRLF；文件头与注释均为中文（GBK 编码，
已校验注释中无 0x7B/0x7D 双字节尾字节，FPC 非 DBCS 感知也能正确编译）。脚本（want.xml）支持带 BOM 的 UTF-8、UTF-16 与无 BOM 文本
（由 CnXML 识别）。

## 命令行（与原版一致）

```
want [选项] [目标...]
  -h, -H, -?, -help      显示帮助（Copyright + Usage）后退出码 2
  -v, -version           显示版本后退出码 2
  -L                     显示许可信息后退出码 3
  -buildfile <file>      指定脚本；默认 = 可执行文件同名 .xml（want.exe -> want.xml），
                         且按 OS 位数先试同基础名的 64/32 变体（Win64 先找 want64.xml，
                         Win32 先找 want32.xml，未命中再回退 want.xml），
                         从当前目录逐级向上查找，再找 build.xml
  -Dname[=value]         定义属性（先于脚本解析生效，脚本同名属性不会覆盖）
  -q, -quiet, -warnings  安静（只显示错误/警告）
  -verbose / -debug      详细 / 调试输出
  -nocolor               关闭着色
  目标名                  其余参数一律视为目标名；带 - / / 前缀且不匹配任何
                         选项时报 'Unknown commandline option'（与原版一致，
                         因此 -prepare 这类带横线目标无法直接作为参数运行）
```

## 与原版行为对应的关键语义

- 属性存储先到先得（overwrite=false 为默认；空值存 #0 占位，视为"已定义但为空"）；
- 宏展开：`${name}`（未定义时**保留原样**）、`%{NAME}` 环境变量（含 %VAR% 二次展开）、
  `={expr}` 表达式、`?{file:sec:key|default}` 读 INI（从最后一个 ':' 拆分，容错盘符）、
  `@{path}` 路径转换；
- 条件属性 if/ifdef/unless/ifndef：展开后查属性表（已定义且非空）；
  **没有 env. 前缀支持**（与原 exe 二进制一致，`if="env.X"` 永不成立）；
- exec：先以 vlNormal 记录可执行文件名，verbose 记录完整命令行；
  defaultfilters=true 置 quiet=true 并安装默认过滤器
  ([Ee]rror/ERROR/[Ff]atal/FATAL -> 错误，[Ww]arning/WARNING -> 警告)，
  quiet 模式下**未命中过滤器的输出行全部丢弃**（子串匹配替代原 PerlRe 正则）；
  退出码超过 errorlevel 且 failonerror（默认 true）时任务失败；
- dcc/brcc：所有开关（-$D、-Q、-B 等）**仅在属性出现于 XML 时**才生成
  （HasAttribute 门控 + 原版默认值）；quiet/SkipLines(=2)/console(-CC/-CG)/map(-GS/-GP/-GD)、
  warnings 版本门控 -W+-NAME 列表；编译器输出按原版正则
  `^(.*)(\([0-9]+\)) *([HWEF][a-z]+:.*)$` 分类：命中行重排为 `<相对路径> (行号)` +
  换行 + `Warning:/Error:/Fatal: ...`，Fatal:/Error: 行直接判任务失败，
  其余 Warning 行按警告输出，其余输出行经 quiet 过滤后多被丢弃；
  usecfg=false 时将 source.cfg 临时改名为 source.want.cfg 并在结束后恢复；
- 例外：未指定 optimization/optimize/debug 属性时默认补发 `-$O+`，未指定
  stackframes/debug 属性时默认补发 `-$W-`（dcc32 内建默认值，命令行优先于
  cfg 文件）——工程 cfg 中遗留的 `-$O-`/`-$W+` 不再生效，对齐旧版 exe 的实际
  产物（1385 nightly 曾因缺省导致全线 DLL 强制栈帧增大 400KB，见 issue#255）。
- dcc/brcc 的 exename 属性（CnPack 扩展）直接指定编译器路径（如 DCC64.EXE），
  否则按 versions 从注册表 SOFTWARE\Borland\Delphi|C++Builder\<n>.0\RootDir 定位
  bin\dcc32.exe / bin\brcc32.exe，versions 为空时按环境变量 delphi_version、
  再按 '10,9,8,7,6,5,4' 枚举，'c6' 形式选择 C++Builder 根；
- 目标调度：Schedule 先展开 depends（每个目标一次、环检测、禁用目标连同其依赖跳过），
  再依次执行；执行前 ChangeDir 到目标/任务各自的 BasePath（exec/dcc 的相对路径
  与子进程工作目录由此而来，与原版一致）；
- 任务失败：失败消息先以警告色打印（带 [task] 前缀），最后打印 BUILD FAILED；
  非 EWantException 的异常以 vlErrors 记录后转为 ETaskError。

## 已知实现差异

- 过滤器（filter/errorfilter/warningfilter/defaultfilters）为大小写无关子串匹配，
  非正则（原版为 PerlRe 正则；默认过滤器集合的匹配结果等价）；
- id/refid 元素引用、TInputTask 交互输入、-- More 分页许可输出未实现；
- 未经 want.xml 覆盖的边角任务（zip/cvs/ftp/dunit 等）未复刻。
