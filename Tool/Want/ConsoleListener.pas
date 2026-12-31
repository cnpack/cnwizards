{ WANT - A Build Management tool.
  ConsoleListener.pas - 控制台输出监听器（复刻原版）。

  输出管线（与原版 want.exe 一致）：
  - LogLine 去掉 #13、跳过空行、按右边距（76 - 前缀宽度）在空格处
    折行，每个折行片段带当前任务前缀输出为一行；
  - 任务执行期间每行加任务标签前缀，右对齐 14 列加空格：
    "       [echo] 消息"；
  - 着色：前缀与正文按级别各用一种控制台颜色
    （错误 浅红/黄、警告 洋红/浅洋红、常规 绿/白、详细 蓝/深灰、
    调试 深灰/浅灰）；-nocolor 关闭着色；
  - buildfile: 行 / '<目标>: <说明>' / 任务前缀 / 每个目标后的空行 /
    'Build complete.' 或 'BUILD FAILED'。 }

{$I Want.inc}
unit ConsoleListener;

interface

uses
  SysUtils, Classes, WildPaths, WantClasses, BuildListeners;

const
  DEFAULT_RIGHT_MARGIN = 76;

type
  TConsoleListener = class(TBasicListener)
  protected
    FUseColor: Boolean;
    FRightMargin: Word;
    FPrefix: string;
    FFragments: TStringList;
    procedure LogPrefix(Prefix: string; Level: TLogLevel); virtual;
    procedure LogMessage(Prefix, Msg: string; Level: TLogLevel); virtual;
    procedure LogLine(Msg: string; Level: TLogLevel = vlNormal); override;
    procedure DeleteTaskPrefix(ATask: TScriptElement);
  public
    constructor Create;
    destructor Destroy; override;
    procedure BuildFileLoaded(AProject: TProject; FileName: string); override;
    procedure ProjectStarted(AProject: TProject); override;
    procedure TargetStarted(ATarget: TTarget); override;
    procedure TargetFinished(ATarget: TTarget); override;
    procedure TaskStarted(ATask: TScriptElement); override;
    procedure TaskFinished(ATask: TScriptElement); override;
    procedure TaskFailed(ATask: TScriptElement; Msg: string); override;
    procedure BuildFinished; override;
    procedure BuildFailed(AProject: TProject; Msg: string = ''); override;
    property UseColor: Boolean read FUseColor write FUseColor;
    property RightMargin: Word read FRightMargin write FRightMargin;
  end;

implementation

uses
  {$IFDEF MSWINDOWS} Windows, {$ENDIF}
  WantUtils;

const
  // 原版 CRT32 使用的控制台颜色属性值
  clBlue = 1;
  clGreen = 2;
  clRed = 4;
  clMagenta = 5;
  clLightGray = 7;
  clDarkGray = 8;
  clLightRed = 12;
  clLightMagenta = 13;
  clYellow = 14;
  clWhite = 15;

const
  PrefixColorMap: array[TLogLevel] of Word = (
    clLightRed,      // 错误
    clMagenta,       // 警告
    clGreen,         // 常规
    clBlue,          // 详细
    clDarkGray       // 调试
  );

  MsgColorMap: array[TLogLevel] of Word = (
    clYellow,        // 错误
    clLightMagenta,  // 警告
    clWhite,         // 常规
    clDarkGray,      // 详细
    clLightGray      // 调试
  );

{ 控制台着色辅助 }

procedure ConsoleSetColor(AColor: Word);
begin
  {$IFDEF MSWINDOWS}
  SetConsoleTextAttribute(GetStdHandle(STD_OUTPUT_HANDLE), AColor);
  {$ENDIF}
end;

{ TConsoleListener }

constructor TConsoleListener.Create;
begin
  inherited Create;
  FUseColor := True;
  FRightMargin := DEFAULT_RIGHT_MARGIN;
  FFragments := TStringList.Create;
end;

destructor TConsoleListener.Destroy;
begin
  FFragments.Free;
  inherited Destroy;
end;

procedure TConsoleListener.LogLine(Msg: string; Level: TLogLevel);
var
  N: Integer;
begin
  Msg := StrReplace(Msg, #13, '');
  if Length(Msg) = 0 then
    Exit;
  // 超宽消息按右边距（减去前缀宽度）折行
  Msg := WrapText(Msg, '@@', [' ', #10, #9], FRightMargin - Length(FPrefix));
  if Pos('@@', Msg) = 0 then
    LogMessage(FPrefix, Msg, Level)
  else
  begin
    FFragments.Clear;
    StrToStrings(Msg, '@@', FFragments);
    for N := 0 to FFragments.Count - 1 do
      LogMessage(FPrefix, FFragments[N], Level);
    FFragments.Clear;
  end;
end;

procedure TConsoleListener.LogMessage(Prefix, Msg: string; Level: TLogLevel);
begin
  LogPrefix(Prefix, Level);
  {$IFDEF MSWINDOWS}
  if FUseColor then
    ConsoleSetColor(MsgColorMap[Level]);
  try
    Write(Msg);
    Writeln;
  finally
    if FUseColor then
      ConsoleSetColor(clLightGray);
  end;
  {$ELSE}
  Writeln(Msg);
  {$ENDIF}
  // 输出被重定向到管道时（如 BuildLauncher），及时刷新以便实时显示
  Flush(Output);
end;

procedure TConsoleListener.LogPrefix(Prefix: string; Level: TLogLevel);
begin
  {$IFDEF MSWINDOWS}
  if FUseColor then
    ConsoleSetColor(PrefixColorMap[Level]);
  try
    Write(Prefix);
  finally
    if FUseColor then
      ConsoleSetColor(clLightGray);
  end;
  {$ELSE}
  Write(Prefix);
  {$ENDIF}
end;

procedure TConsoleListener.DeleteTaskPrefix(ATask: TScriptElement);
var
  P: Integer;
  S: string;
begin
  S := '[' + ATask.TagName + ']';
  P := Pos(S, FPrefix);
  if P <> 0 then
    Delete(FPrefix, P, Length(S));
  if Trim(FPrefix) = '' then
    FPrefix := '';
end;

procedure TConsoleListener.BuildFileLoaded(AProject: TProject;
  FileName: string);
begin
  inherited BuildFileLoaded(AProject, FileName);
  Log(vlNormal, 'buildfile: ' + NormalizePath(FileName));
end;

procedure TConsoleListener.ProjectStarted(AProject: TProject);
begin
  inherited ProjectStarted(AProject);
  Log(vlNormal, AProject.Description);
end;

procedure TConsoleListener.TargetStarted(ATarget: TTarget);
begin
  inherited TargetStarted(ATarget);
  Log(vlNormal, ATarget.Name + ': ' + ATarget.Description);
end;

procedure TConsoleListener.TargetFinished(ATarget: TTarget);
begin
  inherited TargetFinished(ATarget);
  Log(vlNormal);
end;

procedure TConsoleListener.TaskStarted(ATask: TScriptElement);
begin
  inherited TaskStarted(ATask);
  FPrefix := Format('%14s ', [Trim(FPrefix) + '[' + ATask.TagName + ']']);
  if ATask.Description <> '' then
    Log(vlNormal, ATask.Description);
end;

procedure TConsoleListener.TaskFinished(ATask: TScriptElement);
begin
  inherited TaskFinished(ATask);
  DeleteTaskPrefix(ATask);
end;

procedure TConsoleListener.TaskFailed(ATask: TScriptElement; Msg: string);
begin
  inherited TaskFailed(ATask, Msg);
  DeleteTaskPrefix(ATask);
end;

procedure TConsoleListener.BuildFinished;
begin
  inherited BuildFinished;
  if Failures or Errors then
    LogMessage('BUILD FAILED', '', vlErrors)
  else
  begin
    Log(vlNormal);
    Log(vlNormal, 'Build complete.');
  end;
end;

procedure TConsoleListener.BuildFailed(AProject: TProject; Msg: string);
begin
  inherited BuildFailed(AProject, Msg);
  Log(vlErrors, Msg);
end;

end.
