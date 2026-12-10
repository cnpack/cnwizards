{ WANT - A Build Management tool.
  共享编译设置。所有单元最先包含本文件（Want.inc）。

  目标编译器：
  - 非 Unicode 版 Delphi (D5-D2007)，Windows 控制台程序；
  - FPC (Delphi 模式) 用于语法检查与 POSIX 平台构建。 }

{$IFDEF FPC}
  {$MODE DELPHI}
  {$H+}
{$ENDIF}

{ 平台宏归一化：MSWINDOWS 在 Delphi / FPC-Windows 下均有效 }
{$IFNDEF MSWINDOWS}
  {$IFDEF WIN32}{$DEFINE MSWINDOWS}{$ENDIF}
  {$IFDEF WIN64}{$DEFINE MSWINDOWS}{$ENDIF}
{$ENDIF}
