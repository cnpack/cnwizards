{ WANT - A Build Management tool.
  ConsoleListener.pas - 控制台监听器（复刻原 ConsoleListener.pas）。

  按 TLogLevel 过滤输出；Windows 下对警告/错误着色（-nocolor 关闭）。
  输出格式复刻原版：目标名右对齐 14 列加冒号，任务消息原样输出。 }

{$I Want.inc}
unit ConsoleListener;

interface

uses
  SysUtils, Classes, WantClasses;

type
  TConsoleListener = class(TBuildListener)
  private
    FQuiet: Boolean;
    FVerbose: Boolean;
    FDebug: Boolean;
    FNoColor: Boolean;
  protected
    procedure WriteLine(const AMsg: string; AColor: Integer); virtual;
  public
    constructor Create;
    procedure Log(const AMsg: string; ALevel: TLogLevel); override;
    procedure LogWarning(const AMsg: string); override;
    procedure LogError(const AMsg: string); override;
    procedure TargetStarted(AProject: TProject; const ATargetName: string); override;
    property Quiet: Boolean read FQuiet write FQuiet;
    property Verbose: Boolean read FVerbose write FVerbose;
    property Debug: Boolean read FDebug write FDebug;
    property NoColor: Boolean read FNoColor write FNoColor;
  end;

implementation

{$IFDEF MSWINDOWS}
uses
  Windows;
{$ENDIF}

const
  ColorNormal = 7;   // 灰白
  ColorWarning = 14; // 黄
  ColorError = 12;   // 亮红

{ TConsoleListener }

constructor TConsoleListener.Create;
begin
  inherited Create;
  FNoColor := False;
end;

procedure TConsoleListener.WriteLine(const AMsg: string; AColor: Integer);
{$IFDEF MSWINDOWS}
var
  StdOut: THandle;
  Written: DWord;
begin
  StdOut := GetStdHandle(STD_OUTPUT_HANDLE);
  if FNoColor or (GetFileType(StdOut) <> FILE_TYPE_CHAR) then
    Writeln(AMsg)
  else
  begin
    SetConsoleTextAttribute(StdOut, Word(AColor));
    WriteConsoleA(StdOut, PChar(AMsg), Length(AMsg), Written, nil);
    WriteConsoleA(StdOut, PChar(#13#10), 2, Written, nil);
  end;
end;
{$ELSE}
begin
  Writeln(AMsg);
end;
{$ENDIF}

procedure TConsoleListener.Log(const AMsg: string; ALevel: TLogLevel);
begin
  case ALevel of
    vlErrors:
      WriteLine(AMsg, ColorError);
    vlWarnings:
      WriteLine(AMsg, ColorWarning);
    vlNormal:
      if not FQuiet then
        WriteLine(AMsg, ColorNormal);
    vlVerbose:
      if FVerbose or FDebug then
        WriteLine(AMsg, ColorNormal);
    vlDebug:
      if FDebug then
        WriteLine(AMsg, ColorNormal);
  end;
end;

procedure TConsoleListener.LogWarning(const AMsg: string);
begin
  Log(AMsg, vlWarnings);
end;

procedure TConsoleListener.LogError(const AMsg: string);
begin
  Log(AMsg, vlErrors);
end;

procedure TConsoleListener.TargetStarted(AProject: TProject; const ATargetName: string);
begin
  if not FQuiet then
    WriteLine(Format('%14s:', [ATargetName]), ColorNormal);
end;

end.
