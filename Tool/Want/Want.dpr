{ WANT - A Build Management tool.
  Want.dpr - 控制台主程序。

  本目录源码扁平化存放，XML 解析直接引用 cnvcl 的单元
  （CnXML / CnWideStrings / CnNative / CnPack.inc，
  编译时把 cnvcl/Source/Common、cnvcl/Source/Crypto 加入搜索路径）。

  用 Delphi 7（dcc32）编译：
    dcc32 -B -Q -Ebin -U.;..\..\cnvcl\Source\Common;..\..\cnvcl\Source\Crypto -I.;..\..\cnvcl\Source\Common Want.dpr
  （非 Unicode Delphi 5-D2007 均可，产物为 Windows 控制台程序）

  用 FPC 编译（语法检查 / POSIX 构建）：
    fpc -B -O2 -FE. -FU. -Fu../../cnvcl/Source/Common -Fu../../cnvcl/Source/Crypto Want.dpr }

{$APPTYPE CONSOLE}
{$I Want.inc}
program Want;

uses
  WildPaths in 'WildPaths.pas',
  WantUtils in 'WantUtils.pas',
  WantExpr in 'WantExpr.pas',
  WantClasses in 'WantClasses.pas',
  BuildListeners in 'BuildListeners.pas',
  WantProcesses in 'WantProcesses.pas',
  Win32Implementations in 'Win32Implementations.pas',
  ScriptParser in 'ScriptParser.pas',
  ScriptRunner in 'ScriptRunner.pas',
  FileTasks in 'FileTasks.pas',
  ExecTasks in 'ExecTasks.pas',
  DelphiTasks in 'DelphiTasks.pas',
  EchoTasks in 'EchoTasks.pas',
  IniFileTasks in 'IniFileTasks.pas',
  EditTasks in 'EditTasks.pas',
  WantTasks in 'WantTasks.pas',
  Properties in 'Properties.pas',
  TimeElements in 'TimeElements.pas',
  ConsoleScriptRunner in 'ConsoleScriptRunner.pas';

begin
  ConsoleScriptRunner.Run;
end.
