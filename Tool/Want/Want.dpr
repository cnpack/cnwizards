{ WANT - A Build Management tool.
  Want.dpr - 控制台主程序。

  XML 解析使用 CnVCL 的 CnXML（lib/ 下为本工具的 vendored 副本，
  与 cnvcl/Source/Common/CnXML.pas、CnWideStrings.pas、
  Crypto/CnNative.pas、Common/CnPack.inc 保持同步）。

  用 Delphi（dcc32）编译：
    dcc32 -B -Q -Ebin -Usrc;src\lib;src\tasks;src\elements -Isrc;src\lib;src\tasks;src\elements Want.dpr
  （非 Unicode Delphi 5-D2007 均可，产物为 Windows 控制台程序）

  用 FPC 编译：
    fpc -B -O2 -FE. -FU. -Fusrc -Fusrc/lib -Fusrc/tasks -Fusrc/elements -Filib Want.dpr }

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
