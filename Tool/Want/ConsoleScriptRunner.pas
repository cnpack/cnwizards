{ WANT - A Build Management tool.
  ConsoleScriptRunner.pas - 控制台入口（复刻原 ConsoleScriptRunner.pas）。

  命令行：
    want [选项] [目标...]
  选项（区分大小写：-D 为属性定义，-d 为调试输出）：
    -f <file> / -buildfile <file>   指定构建脚本（亦支持 -f<file>）
    -D<name>[=<value>]              定义属性
    -v / -verbose                   详细输出
    -d / -debug                     调试输出
    -q / -quiet                     安静模式
    -nocolor                        关闭着色
    -version                        显示版本
  复刻输出：横幅、buildfile:、BUILD FAILED / Build complete. }

{$I Want.inc}
unit ConsoleScriptRunner;

interface

procedure Run;

implementation

uses
  SysUtils, Classes, WantClasses, BuildListeners, ConsoleListener,
  ScriptRunner, Win32Implementations;

procedure PrintBanner;
var
  Ver: string;
begin
  Ver := GetFileVersionString('');
  if Ver = '' then
    Ver := WANT_VERSION;
  Writeln('WANT - A Build Management tool. v', Ver);
  Writeln('Copyright (c) 2001-2003 Juancarlo Anez, Caracas, Venezuela.');
  Writeln('All rights reserved. Reimplemented for CnPack.');
  Writeln('');
end;

procedure PrintUsage;
begin
  Writeln('Usage: want [options] [targets ...]');
  Writeln('  -f <file>            build file (default: want.xml or build.xml)');
  Writeln('  -buildfile <file>    same as -f');
  Writeln('  -D<name>[=<value>]   define a property');
  Writeln('  -v, -verbose         verbose output');
  Writeln('  -d, -debug           debug output');
  Writeln('  -q, -quiet           quiet output');
  Writeln('  -nocolor             disable colored output');
  Writeln('  -version             print version and exit');
end;

procedure Run;
var
  I: Integer;
  Arg, LowArg: string;
  ExplicitFile: string;
  Targets: TStringList;
  Defines: TStringList;
  Listener: TConsoleListener;
  Runner: TScriptRunner;
  VersionOnly, OptVerbose, OptDebug, OptQuiet, OptNoColor: Boolean;
  BuildFile: string;
begin
  Targets := TStringList.Create;
  Defines := TStringList.Create;
  Listener := nil;
  Runner := nil;
  VersionOnly := False;
  OptVerbose := False;
  OptDebug := False;
  OptQuiet := False;
  OptNoColor := False;
  try
    try
      I := 1;
      while I <= ParamCount do
      begin
        Arg := ParamStr(I);
        LowArg := AnsiLowerCase(Arg);
        if LowArg = '-version' then
          VersionOnly := True
        else if (LowArg = '-f') or (LowArg = '-buildfile') then
        begin
          Inc(I);
          if I > ParamCount then
          begin
            Writeln('Unknown commandline option: ', Arg);
            PrintUsage;
            Halt(2);
          end;
          ExplicitFile := ParamStr(I);
        end
        else if Copy(LowArg, 1, 2) = '-f' then
          ExplicitFile := Copy(Arg, 3, MaxInt) // -f<file>
        else if (Copy(Arg, 1, 2) = '-D') and (Length(Arg) > 2) then
          Defines.Add(Copy(Arg, 3, MaxInt))   // -D<name>=<value>
        else if (Arg = '-D') and (I < ParamCount) then
        begin
          Inc(I);                              // -D <name>=<value>
          Defines.Add(ParamStr(I));
        end
        else if (Arg = '-v') or (LowArg = '-verbose') then
          OptVerbose := True
        else if (Arg = '-d') or (LowArg = '-debug') then
          OptDebug := True
        else if (Arg = '-q') or (LowArg = '-quiet') then
          OptQuiet := True
        else if LowArg = '-nocolor' then
          OptNoColor := True
        else if (Copy(Arg, 1, 1) = '-') and (Arg <> '-') then
          // 未识别的选项按目标名处理（CnPack 目标名可带 '-' 前缀，如 -prepare）
          Targets.Add(Arg)
        else
          Targets.Add(Arg);
        Inc(I);
      end;

      PrintBanner;
      if VersionOnly then
      begin
        ExitCode := 0;
        Exit;
      end;

      Listener := TConsoleListener.Create;
      Listener.Verbose := OptVerbose or OptDebug;
      Listener.Debug := OptDebug;
      Listener.Quiet := OptQuiet;
      Listener.NoColor := OptNoColor;

      Runner := TScriptRunner.Create;
      Runner.Listener := Listener;
      Runner.CliProperties.Assign(Defines);

      // 先定位构建文件，再输出
      BuildFile := Runner.FindBuildFile(ExplicitFile);
      Writeln('buildfile: ', ExtractFileName(BuildFile));
      Writeln('');

      if Targets.Count = 0 then
        Runner.ExecuteFile(BuildFile, '')
      else
        for I := 0 to Targets.Count - 1 do
          Runner.ExecuteFile(BuildFile, Targets[I]);

      Writeln('');
      Writeln('Build complete.');
      ExitCode := 0;
    except
      on E: EWantException do
      begin
        Writeln('');
        Writeln('BUILD FAILED');
        Writeln(E.Message);
        ExitCode := 1;
      end;
      on E: Exception do
      begin
        Writeln('');
        Writeln('BUILD FAILED');
        Writeln(E.ClassName + ': ' + E.Message);
        ExitCode := 1;
      end;
    end;
  finally
    Runner.Free;
    Listener.Free;
    Targets.Free;
    Defines.Free;
  end;
end;

end.
