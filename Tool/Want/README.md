# WANT 构建工具 - CnPack 复刻版 Pascal 源码

本目录是根据 `cnwizards/Make/want.exe`（原 Juancarlo Anez 的 WANT 0.3.3 + CnPack 扩展，
源码已遗失）的行为经 AI 分析复刻出的完整 Pascal 源码，可用非 Unicode 版 Delphi
（Delphi 5 - RAD Studio 2007）编译为 Windows 控制台程序，亦可被 FPC 编译
（用于语法检查 / POSIX 平台运行）。

XML 解析使用 CnVCL 的 CnXML 单元，不再使用自制 MiniDOM/MiniXML。

## 目录结构（对照原 want 0.3.3 布局）

```
src/
  Want.inc                     共享编译设置（FPC 模式 / 平台宏归一化）
  Want.dpr                     主程序（控制台）
  WantClasses.pas              核心：TProject/TTarget/TTask、属性展开、注册表
  WantUtils.pas                字符串/文件/环境/INI 工具（替代原 JALStrings + Jcl*）
  WantExpr.pas                 CnPack 扩展：={...} 整数表达式求值
  ScriptParser.pas             CnXML 文档到构建模型的解析器（RTTI 属性赋值）
  ScriptRunner.pas             构建文件查找与执行编排
  ConsoleScriptRunner.pas      命令行入口
  ConsoleListener.pas          控制台输出与着色
  BuildListeners.pas           监听器基类
  WantProcesses.pas            子进程（CreateProcess+管道 / POSIX sh）
  Win32Implementations.pas     版本信息与 Borland 注册表查询
  WildPaths.pas                路径与 * ? ** 通配匹配（原 lib/WildPaths.pas）
  FileTasks.pas                copy/move/delete/mkdir/touch + include/exclude
  ExecTasks.pas                exec/shell + arg
  DelphiTasks.pas              dcc/brcc + define/option/unitalias/usepackage/warning
  IniFileTasks.pas             ini + read/write
  EchoTasks.pas                echo（含 CnPack 模板模式）
  EditTasks.pas                loadfile（原 EditTasks.pas 的子集）
  WantTasks.pas                嵌套 want
  Properties.pas               property 任务
  TimeElements.pas             tstamp/format
```

原 exe 中的 DUnit（dunit 任务）、CVS、FTP、Zip/GZip、style/xmlproperty/input/regexp、
say/log 等任务未被 cnwizards/Make/want.xml 使用，未复刻；新增任务参照
tasks/ 各单元 initialization 中 `RegisterElement('名字', 类, [允许的父元素])` 模式即可。

## 编译

Delphi（dcc32，产物为 Windows 控制台程序）：

```
cd cnwizards/Make/src
dcc32 -B -Q -Ebin -Usrc;src\lib;src\tasks;src\elements -Isrc;src\lib;src\tasks;src\elements Want.dpr
```

FPC（语法检查 / POSIX 构建）：

```
fpc -B -O2 -FE. -FU. -Fusrc -Fusrc/lib -Fusrc/tasks -Fusrc/elements -Filib Want.dpr
```

注意：本目录所有 .pas 按仓库惯例为 GBK + CRLF 编码；编辑时请勿引入 BOM。
脚本（want.xml）支持带 BOM 的 UTF-8、UTF-16 与无 BOM 文本（由 CnXML 识别），
脚本中的中文建议存为 UTF-8；GBK 脚本的中文注释不影响解析，
但中文属性值在非 UTF-8 环境下可能显示为乱码。

## 命令行

```
want [选项] [目标...]
  -f <file> / -buildfile <file>   指定脚本（默认在当前目录及上级找 want.xml，再找 build.xml）
  -D<name>[=<value>]              定义属性
  -v / -verbose、-d / -debug      详细 / 调试输出
  -q / -quiet、-nocolor           安静 / 无色
  -version                        版本
```

## 与原版行为对应的关键语义

- 属性展开：`${name}`（未定义为空串）；`%{NAME}` / `%{env.NAME}` 环境变量；
  `?(file:Section:Key)` 读 INI（即脚本中的 ?{...}，CnPack 扩展）；属性值可嵌套引用。
- 条件属性 if / ifdef / unless / ifndef：展开后非空视为已定义；
  `env.X` 形式直接检查环境变量（如 `if="env.D2005"`）。
- 工程级（target 外）任务在解析时按文档顺序立即执行；
  任务属性在执行时才展开，故 target 内前序任务设置的属性可被后续任务使用。
- depends 支持属性展开（如 `depends="-prepare,${cnwizards_list}"`）；
  每个目标一次构建只执行一次；未定义目标报 Target not found，
  循环依赖报 circular dependency。
- exec：`errorlevel` 为允许的退出码上限；`defaultfilters=true` 时输出行按
  error/fatal 到错误、warning 到警告着色（子串匹配，替代原版 PerlRe 正则）；
  退出码超过 errorlevel 时任务失败。
- dcc：`versions` 指定注册表候选版本（SOFTWARE 下 Borland/Delphi/<n>.0 的 RootDir），
  `exename` 直接指定编译器（如 DCC64.EXE）；`usecfg=false` 时将
  source.cfg 临时改名为 source.want.cfg，编译后恢复；各布尔开关映射为
  -$X 参数（与原版字面映射一致，console=true 不产生开关）。
- 文件集：include/exclude 支持 `*` `?` 与 `**` 跨目录；默认排除
  `**/%*%`、`**/*.bak`、`**/dunit.ini`；delete 拒绝删除文件集目录之外的文件。

## 差异说明（相对原 want.exe）

- XML 解析使用 CnVCL 的 CnXML，无 JCL/JAL/PerlRe/Indy/DUnit 依赖；
  支持 BOM 与 UTF-8/UTF-16 编码识别（较原版增强）；
- XML 语法错误带行列号（来自 ECnXMLException）；
  语义错误（未知元素/属性、非法值）因 CnXML 节点不保存行列号而不带位置；
- 属性名匹配：CnXML 按 XML 规范区分大小写读取属性原文，
  解析器分派属性名/元素名时大小写不敏感（与原版一致）；
- 过滤器（filter/errorfilter/warningfilter/defaultfilters）为大小写无关子串匹配，
  非正则（原版为 PerlRe 正则）；
- tstamp 的 format pattern 使用 SysUtils.FormatDateTime 格式
  （原版即如此，故 want.xml 中 yyyy-mm-dd 可直接沿用）；
- 原版的 -- More 分页输出、id/refid 元素引用、TInputTask 交互输入未实现。

## 验证记录

- FPC 3.2.2 (Delphi 模式) 全部单元编译通过并生成可执行文件；
- `want -f src/test/test.xml`（POSIX 构建）通过全部功能点：
  INI 读写、={表达式}、%{env}、tstamp、模板展开、copy/move/delete 通配、
  exec 输出捕获与 errorlevel、目标调度与失败路径；
- 在 cnwizards/Make 下对真实 want.xml（GBK 编码、含中文注释）验证：
  `want help`、`want -prepare`、`want cleanbin`、未定义目标报错、`-version`；
- XML 错误报告：语法错误带行列号（如 `(6:0) Expected End Tag`），
  语义错误如 `Unknown element <TTarget><nosuchtask>`；
- BOM 容忍验证通过。
