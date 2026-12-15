{ WANT - A Build Management tool.
  ConsoleScriptRunner.pas - 命令行入口（复刻原版）。

  命令行（开关字符 '-' 与 '/'）：
    -h -H -? -help   输出版权与用法后退出码 2
    -v -version      输出版本后退出码 2
    -L               输出许可信息后退出码 3
    -buildfile <f>   构建文件（默认：可执行文件同名 .xml，逐级向上
                     查找，再找 build.xml）
    -Dname[=value]   定义属性（先于脚本解析生效，与原版一致）
    -verbose / -debug / -q -quiet -warnings / -nocolor / -n
    其余参数          一律视为目标名

  命令行解析出错时先以 vlErrors 打印消息再重新抛出；
  EWantException 以退出码 1 结束（消息已打印），其余异常打印消息后
  以退出码 2 结束。 }

{$I Want.inc}
unit ConsoleScriptRunner;

interface

uses
  SysUtils, Classes,
  WildPaths, WantClasses, BuildListeners, ConsoleListener, ScriptRunner,
  Win32Implementations;

type
  TConsoleScriptRunner = class(TScriptRunner)
  protected
    FBuildFile: string;
    FTargets: TStringList;
    procedure ParseCommandLine(AProject: TProject); virtual;
    function ParseArgument(AProject: TProject; var N: Integer;
      const AArgument: string): Boolean; virtual;
    function ParseOption(AProject: TProject; var N: Integer;
      const ASwitch: string): Boolean; virtual;
    function GetUseColor: Boolean;
    procedure SetUseColor(AValue: Boolean);
  public
    constructor Create;
    destructor Destroy; override;
    procedure CreateListener; override;
    property UseColor: Boolean read GetUseColor write SetUseColor;
    procedure Execute; virtual;
  end;

const
  C_EOL = #13#10;

function Copyright: string;
procedure Usage;

implementation

uses
  WantUtils;

function Copyright: string;
begin
  Result :=
    'WANT - A Build Management tool. v' + GetFileVersionString('') + C_EOL +
    'Copyright (c) 2001-2003 Juancarlo Anez, Caracas, Venezuela.' + C_EOL +
    'All rights reserved' + C_EOL;
end;

procedure Usage;
begin
  Writeln(
    'Usage:' + C_EOL +
    '  want [options] [target]' + C_EOL +
    C_EOL +
    'Options:' + C_EOL +
    '  -h, -H, -?, -help      Displays this help text.' + C_EOL +
    '  -L                     Displays licensing information.' + C_EOL +
    '  -buildfile <file>      Specifies the build file. Default is want64.xml on' + C_EOL +
    '                         Win64, want32.xml on Win32, then want.xml' + C_EOL +
    '  -Dname=value           Define property "name".' + C_EOL +
    '  -q, -quiet, -warnings  Be very quiet. ' + C_EOL +
    '  -verbose               Be extra verbose.' + C_EOL +
    '  -debug                 Print debugging information.' + C_EOL +
    '  -nocolor               Do not use color in console output.');
end;

function License: string;
begin
  // 原版从 'LICENSE' TEXT 资源加载；此处为等价内容
  Result :=
    Copyright + C_EOL +
    'This library is free software; you can redistribute it and/or' + C_EOL +
    'modify it under the terms of the GNU Lesser General Public' + C_EOL +
    'License as published by the Free Software Foundation; either' + C_EOL +
    'version 2.1 of the License, or (at your option) any later version.' + C_EOL +
    C_EOL +
    'WANT uses the following third party libraries which may be licensed' + C_EOL +
    'under different terms. Visit the library web sites or see the specific' + C_EOL +
    'source code directories for details.' + C_EOL +
    C_EOL +
    '  The JCL (JEDI Code Library).' + C_EOL +
    '  http://www.delphi-jedi.org/' + C_EOL +
    C_EOL +
    '  PCRE -- Perl regular expressions library.' + C_EOL +
    '  Written by: Philip Hazel <ph10@cam.ac.uk>' + C_EOL +
    '  Copyright (c) 1997-2000 University of Cambridge' + C_EOL +
    '  http://www.pcre.org/' + C_EOL +
    C_EOL +
    '  paszlib -- Pascal translation of zlib' + C_EOL +
    '  zlib.h -- Interface of the ''zlib'' general purpose compression library' + C_EOL +
    '  Copyright (C) 1995-1998 Jean-loup Gailly and Mark Adler' + C_EOL +
    '  http://www.tu-chemnitz.de/~nomssi/paszlib.html' + C_EOL +
    C_EOL +
    '  Info-ZIP.' + C_EOL +
    '  http://www.info-zip.org/pub/infozip/Info-ZIP.html' + C_EOL +
    C_EOL +
    '  Copyright (C) Luu Tran <luutran@geocities.com>' + C_EOL +
    '  http://xnews.3dnews.net/' + C_EOL;
end;

procedure More(const AText: string);
var
  S: TStringList;
  I: Integer;
begin
  // 原版按 "---" 行分页显示；此处不做分页，
  // 直接全部输出
  S := TStringList.Create;
  try
    StrToStrings(AText, C_EOL, S);
    for I := 0 to S.Count - 1 do
      Writeln(S[I]);
  finally
    S.Free;
  end;
end;

{ TConsoleScriptRunner }

constructor TConsoleScriptRunner.Create;
begin
  inherited Create;
  FTargets := TStringList.Create;
end;

destructor TConsoleScriptRunner.Destroy;
begin
  FTargets.Free;
  inherited Destroy;
end;

procedure TConsoleScriptRunner.CreateListener;
begin
  Listener := TConsoleListener.Create;
end;

function TConsoleScriptRunner.GetUseColor: Boolean;
begin
  Result := TConsoleListener(Listener).UseColor;
end;

procedure TConsoleScriptRunner.SetUseColor(AValue: Boolean);
begin
  TConsoleListener(Listener).UseColor := AValue;
end;

procedure TConsoleScriptRunner.Execute;
var
  Project: TProject;
begin
  Project := TProject.Create;
  try
    Project.Listener := Listener;
    ParseCommandLine(Project);
    if FBuildFile = '' then
      FBuildFile := FindBuildFile(True);
    LoadProject(Project, FBuildFile);
    BuildProject(Project, FTargets);
  finally
    Project.Free;
  end;
end;

procedure TConsoleScriptRunner.ParseCommandLine(AProject: TProject);
var
  P: Integer;
  Param: string;
begin
  try
    P := 1;
    while P <= ParamCount do
    begin
      Param := ParamStr(P);
      if (Param[1] = '-') or (Param[1] = '/') then
      begin
        if not ParseOption(AProject, P, Copy(Param, 2, MaxInt)) then
          raise EWantError.Create('Unknown commandline option: ' + Param);
      end
      else if not ParseArgument(AProject, P, Param) then
        raise EWantError.Create('Don''t know what to do with argument : ' + Param);
      Inc(P);
    end;
  except
    on E: Exception do
    begin
      Listener.Log(vlErrors, E.Message);
      raise;
    end;
  end;
end;

function TConsoleScriptRunner.ParseArgument(AProject: TProject;
  var N: Integer; const AArgument: string): Boolean;
begin
  FTargets.Add(AArgument);
  Result := True;
end;

function TConsoleScriptRunner.ParseOption(AProject: TProject; var N: Integer;
  const ASwitch: string): Boolean;
var
  PropName, PropValue: string;
  EqPos: Integer;
begin
  Result := True;
  if (ASwitch = 'h') or (ASwitch = 'H') or (ASwitch = '?') or
     (ASwitch = 'help') then
  begin
    Writeln(Copyright);
    Usage;
    Halt(2);
  end
  else if (ASwitch = 'v') or (ASwitch = 'version') or (ASwitch = '-version') then
  begin
    Writeln(Copyright);
    Halt(2);
  end
  else if ASwitch = 'L' then
  begin
    More(License);
    Halt(3);
  end
  else if ASwitch = 'buildfile' then
  begin
    Inc(N);
    if N <= ParamCount then
      FBuildFile := ToPath(ParamStr(N));
  end
  else if ASwitch = 'verbose' then
    Listener.Level := vlVerbose
  else if ASwitch = 'debug' then
  begin
    Listener.Level := vlDebug;
    Log(vlDebug, 'Parsing commandline');
  end
  else if (ASwitch = 'quiet') or (ASwitch = 'q') or (ASwitch = 'warnings') then
    Listener.Level := vlQuiet
  else if ASwitch = 'n' then
  begin
    // NoChanges 标志 - 仅为选项兼容保留
  end
  else if ASwitch = 'nocolor' then
    UseColor := False
  else if Copy(ASwitch, 1, 1) = 'D' then
  begin
    // -Dname[=value] 在脚本加载之前定义属性
    PropName := Copy(ASwitch, 2, MaxInt);
    EqPos := Pos('=', PropName);
    if EqPos = 0 then
      EqPos := Length(PropName) + 1;
    PropValue := Copy(PropName, EqPos + 1, MaxInt);
    PropName := Copy(PropName, 1, EqPos - 1);
    PropValue := StrTrimQuotes(PropValue);
    AProject.SetProperty(PropName, PropValue);
  end
  else
    Result := False;
end;

end.
