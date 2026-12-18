{ WANT - A Build Management tool.
  ExecTasks.pas - 进程执行任务（复刻原 ExecTasks.pas）。

  元素：exec / shell，子元素 arg（value / path 属性）。

  复刻的原版语义：
  - exec 先以 vlNormal 记录可执行文件名，verbose 记录完整命令行；
  - defaultfilters=true 置 quiet=true 并安装默认过滤器
    （[Ee]rror、ERROR、[Ff]atal、FATAL / [Ww]arning、WARNING）；
    quiet 模式下只有命中过滤器的行被记录（错误 -> vlErrors、
    警告 -> vlWarnings、普通过滤器 -> vlNormal），其余输出行全部丢弃；
  - 非 quiet 时每行输出按 vlNormal 记录；
  - errorlevel：退出码超过它且 failonerror（默认 true）时任务失败；
  - output：把输出行重定向写入文件（相对任务当前目录）；
  - SkipLines：丢弃最前 N 行输出；
  - shell 经 COMSPEC 执行（cmd.exe /c ...）；
  - filter / errorfilter / warningfilter 可多次出现，逐条累加。 }

{$I Want.inc}
unit ExecTasks;

interface

uses
  SysUtils, Classes, WantClasses, WantUtils, WantProcesses, WildPaths;

type
  TArgElement = class(TScriptElement)
  private
    FValue: string;
  published
    property value: string read FValue write FValue;
  end;

  TCustomExecTask = class(TTask)
  protected
    FExecutable: string;
    FArguments: TStringList;   // 'arguments' 属性经 CommaText 存取
    FSkipLines: Integer;
    FFailOnError: Boolean;
    FErrorLevel: Integer;
    FOutput: string;
    FQuiet: Boolean;
    FFilters: TStringList;
    FErrorFilters: TStringList;
    FWarningFilters: TStringList;
    FDefaultFilters: Boolean;
    function BuildExecutable: string; virtual;
    function BuildArguments: string; virtual;
    function BuildCmdLine: string; virtual;
    procedure SetArguments(AValue: string);
    function GetArguments: string;
    // 供 exec/dcc/brcc 的输出处理共用
    procedure HandleOutput(Child: TChildProcess);
    procedure HandleOutputLine(Line: string); virtual;
    function MatchFilterList(AList: TStrings; const ALine: string): Boolean;
    // 应用 defaultfilters -> quiet=true 并安装默认过滤器（原版 Init）
    procedure InitExecTask;
    procedure SetExecQuiet(AValue: Boolean);
    procedure Run(ACmdLine: string); reintroduce;
  public
    constructor Create; override;
    destructor Destroy; override;
    procedure Execute; override;
    function HandleSpecialAttribute(const AName, AValue: string): Boolean; override;
  published
    property Arguments: string read GetArguments write SetArguments;
    property Executable: string read FExecutable write FExecutable;
    property SkipLines: Integer read FSkipLines write FSkipLines;
    property failonerror: Boolean read FFailOnError write FFailOnError;
    property errorlevel: Integer read FErrorLevel write FErrorLevel;
    property output: string read FOutput write FOutput;
    property quiet: Boolean read FQuiet write FQuiet;
    property defaultfilters: Boolean read FDefaultFilters write FDefaultFilters;
  end;

  TExecTask = class(TCustomExecTask)
  public
    procedure Execute; override;
  end;

  TShellTask = class(TExecTask)
  protected
    function BuildExecutable: string; override;
  end;

implementation

constructor TCustomExecTask.Create;
begin
  inherited Create;
  FArguments := TStringList.Create;
  FFilters := TStringList.Create;
  FErrorFilters := TStringList.Create;
  FWarningFilters := TStringList.Create;
  FFailOnError := True;
end;

destructor TCustomExecTask.Destroy;
begin
  FArguments.Free;
  FFilters.Free;
  FErrorFilters.Free;
  FWarningFilters.Free;
  inherited Destroy;
end;

function TCustomExecTask.GetArguments: string;
begin
  Result := FArguments.CommaText;
end;

procedure TCustomExecTask.SetArguments(AValue: string);
begin
  FArguments.CommaText := AValue;
end;

function TCustomExecTask.HandleSpecialAttribute(const AName,
  AValue: string): Boolean;
begin
  // 可多次出现的多值属性（原 GetFilters/AddFilter）
  Result := True;
  if AnsiSameText(AName, 'filter') then
    FFilters.Add(AValue)
  else if AnsiSameText(AName, 'errorfilter') then
    FErrorFilters.Add(AValue)
  else if AnsiSameText(AName, 'warningfilter') then
    FWarningFilters.Add(AValue)
  else
    Result := inherited HandleSpecialAttribute(AName, AValue);
end;

procedure TCustomExecTask.SetExecQuiet(AValue: Boolean);
begin
  // 供子类设置输出过滤用的 exec quiet
  // （dcc 为 -Q 开关另设一个 quiet 字段）
  FQuiet := AValue;
end;

procedure TCustomExecTask.InitExecTask;
begin
  // 原 TCustomExecTask.Init：在 configure（执行）期运行，
  // quiet:=true 会覆盖显式给出的 quiet 属性
  if FDefaultFilters then
  begin
    FQuiet := True;
    FErrorFilters.Add('[Ee]rror');
    FErrorFilters.Add('ERROR');
    FErrorFilters.Add('[Ff]atal');
    FErrorFilters.Add('FATAL');
    FWarningFilters.Add('[Ww]arning');
    FWarningFilters.Add('WARNING');
  end;
end;

function TCustomExecTask.BuildExecutable: string;
begin
  // 原 TCustomExecTask.ToSystemPath：含空格的路径加引号
  Result := PathToSystem(FExecutable);
  if Pos(' ', Result) > 0 then
    Result := '"' + Trim(Result) + '"';
end;

function TCustomExecTask.BuildArguments: string;
var
  I: Integer;
begin
  // CommaText 会破坏内容 - 用空格拼接（见原版单元测试注释）
  Result := '';
  for I := 0 to FArguments.Count - 1 do
    Result := Result + ' ' + FArguments[I];
  for I := 0 to ChildCount - 1 do
    if Child[I] is TArgElement then
      Result := Result + ' ' + Project.Expand(TArgElement(Child[I]).FValue);
  Result := Trim(Result);
end;

function TCustomExecTask.BuildCmdLine: string;
begin
  Result := Trim(Trim(BuildExecutable) + ' ' + BuildArguments);
end;

procedure TExecTask.Execute;
begin
  // 原 TExecTask.Execute：以 vlNormal 记录可执行文件名
  Log(PathFile(FExecutable));
  Log('executable=' + PathToUniversal(FExecutable), vlDebug);
  Log('arguments=' + BuildArguments, vlDebug);
  inherited Execute;
end;

procedure TCustomExecTask.Execute;
var
  CmdLine: string;
begin
  InitExecTask;
  Log('currentDir=' + GetCurrentDirStr, vlDebug);
  CmdLine := BuildCmdLine;
  Log(CmdLine, vlVerbose);
  Run(CmdLine);
end;

procedure TCustomExecTask.HandleOutput(Child: TChildProcess);
var
  Line: string;
  LineNo: Integer;
  OutFile: Text;
begin
  LineNo := 0;
  if FOutput <> '' then
  begin
    Log('output to "' + FOutput + '"', vlVerbose);
    AssignFile(OutFile, PathToSystem(FOutput));
    Rewrite(OutFile);
  end;
  try
    // 跳过最前 SkipLines 行输出
    while not Child.EOF do
    begin
      if LineNo >= FSkipLines then
        Break;
      Child.ReadLine;
      Inc(LineNo);
    end;

    while not Child.EOF do
    begin
      Line := Child.ReadLine;
      Log('output :' + Line, vlDebug);
      if FOutput <> '' then
        Writeln(OutFile, Line)
      else
        HandleOutputLine(Line);
    end;
  finally
    if FOutput <> '' then
      CloseFile(OutFile);
  end;
end;

function TCustomExecTask.MatchFilterList(AList: TStrings;
  const ALine: string): Boolean;
var
  I: Integer;
begin
  Result := False;
  for I := 0 to AList.Count - 1 do
    if StrContainsText(AList[I], ALine) then
    begin
      Result := True;
      Break;
    end;
end;

procedure TCustomExecTask.HandleOutputLine(Line: string);
begin
  if not FQuiet then
    Log(Line)
  else
  begin
    // quiet：只有命中过滤器的行显示，其余丢弃
    if MatchFilterList(FErrorFilters, Line) then
      Log(Line, vlErrors)
    else if MatchFilterList(FWarningFilters, Line) then
      Log(Line, vlWarnings)
    else if MatchFilterList(FFilters, Line) then
      Log(Line)
  end;
end;

procedure TCustomExecTask.Run(ACmdLine: string);
var
  Child: TChildProcess;
  ExitCode: Integer;
begin
  Child := GetChildProcessClass.Create;
  try
    try
      Child.Run(ACmdLine);
    except
      on E: Exception do
        TaskFailure(E.Message);
    end;
    HandleOutput(Child);
    ExitCode := Integer(Child.ExitCode);
    if (ExitCode > FErrorLevel) and FFailOnError then
      TaskFailure(Format('Exit code was %d', [ExitCode]));
  finally
    Child.Free;
  end;
end;

{ TShellTask }

function TShellTask.BuildExecutable: string;
var
  ComSpec: string;
begin
  ComSpec := GetEnvVar('COMSPEC');
  if ComSpec <> '' then
    Result := ComSpec + ' /c ' + inherited BuildExecutable
  else
    Result := 'cmd.exe /c ' + inherited BuildExecutable;
end;

initialization
  RegisterElement('exec', TExecTask, [TTarget, TProject]);
  RegisterElement('shell', TShellTask, [TTarget, TProject]);
  RegisterElement('arg', TArgElement, [TCustomExecTask]);
end.
