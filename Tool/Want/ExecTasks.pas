{ WANT - A Build Management tool.
  ExecTasks.pas - 进程执行任务（复刻原 ExecTasks.pas）。

  元素：exec / shell，子元素 arg。
  - errorlevel：允许的退出码上限，超过则任务失败（failonerror=false 时不失败）；
  - defaultfilters=true 时按输出行内容检测错误/警告（复刻原默认过滤器：
    [Ee]rror|ERROR|[Ff]atal|FATAL -> 错误，[Ww]arning|WARNING -> 警告），
    仅影响输出着色与日志级别，不改变失败判定；
  - output：将输出重定向写入文件。 }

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
    property Value: string read FValue write FValue;
  end;

  TCustomExecTask = class(TTask)
  protected
    // 子类（DelphiTasks 等）跨单元访问，故为 protected
    FBasedir: string;
    FArguments: string;
    FExecutable: string;
    FSkipLines: Integer;
    FFailOnError: Boolean;
    FErrorLevel: Integer;
    FOutput: string;
    FQuiet: Boolean;
    FFilter: string;
    FErrorFilter: string;
    FWarningFilter: string;
    FDefaultFilters: Boolean;
    function BuildArguments: string;
    procedure ResolvePaths(var AExe, ACwd: string);
    procedure RunCommand;
    procedure HandleLine(const ALine: string);
  public
    constructor Create; override;
  published
    property Basedir: string read FBasedir write FBasedir;
    property Arguments: string read FArguments write FArguments;
    property Executable: string read FExecutable write FExecutable;
    property SkipLines: Integer read FSkipLines write FSkipLines;
    property FailOnError: Boolean read FFailOnError write FFailOnError;
    property ErrorLevel: Integer read FErrorLevel write FErrorLevel;
    property Output: string read FOutput write FOutput;
    property Quiet: Boolean read FQuiet write FQuiet;
    property Filter: string read FFilter write FFilter;
    property ErrorFilter: string read FErrorFilter write FErrorFilter;
    property WarningFilter: string read FWarningFilter write FWarningFilter;
    property DefaultFilters: Boolean read FDefaultFilters write FDefaultFilters;
  end;

  TExecTask = class(TCustomExecTask)
  public
    procedure Execute; override;
  end;

  TShellTask = class(TCustomExecTask)
  private
    FCommand: string;
  public
    procedure Execute; override;
  published
    property Command: string read FCommand write FCommand;
  end;

implementation

constructor TCustomExecTask.Create;
begin
  inherited Create;
  FFailOnError := True;
  FErrorLevel := 0;
  FSkipLines := 0;
end;

function TCustomExecTask.BuildArguments: string;
var
  I: Integer;
  Arg: string;
begin
  Result := Project.Expand(FArguments);
  for I := 0 to ChildCount - 1 do
  begin
    if Child[I] is TArgElement then
    begin
      Arg := Project.Expand(TArgElement(Child[I]).Value);
      if Arg <> '' then
      begin
        if Result <> '' then
          Result := Result + ' ';
        Result := Result + Arg;
      end;
    end;
  end;
end;

procedure TCustomExecTask.ResolvePaths(var AExe, ACwd: string);
begin
  if FBasedir <> '' then
    ACwd := Project.ResolvePath(FBasedir)
  else
    ACwd := Project.BaseDir;
  AExe := Project.Expand(FExecutable);
  if AExe = '' then
    raise ETaskError.Create('executable attribute is required');
  if (Pos('\', AExe) > 0) or (Pos('/', AExe) > 0) then
    AExe := Project.ResolvePath(AExe);
  // ResolvePath 返回 WildPaths 归一化形式（'/' 分隔符），
  // 传给 OS 前统一转系统分隔符，并剥离可能混入的首尾引号
  AExe := PathToSystem(Trim(AExe));
  ACwd := PathToSystem(Trim(ACwd));
  if (Length(AExe) >= 2) and (AExe[1] = '"') and (AExe[Length(AExe)] = '"') then
    AExe := Copy(AExe, 2, Length(AExe) - 2);
end;

procedure TCustomExecTask.HandleLine(const ALine: string);
begin
  if FDefaultFilters and
     (StrContainsText('error', ALine) or StrContainsText('fatal', ALine)) then
  begin
    LogError(ALine);
    Exit;
  end;
  if FDefaultFilters and StrContainsText('warning', ALine) then
  begin
    LogWarning(ALine);
    Exit;
  end;
  if (FErrorFilter <> '') and StrContainsText(FErrorFilter, ALine) then
  begin
    LogError(ALine);
    Exit;
  end;
  if (FWarningFilter <> '') and StrContainsText(FWarningFilter, ALine) then
  begin
    LogWarning(ALine);
    Exit;
  end;
  Log(ALine, vlNormal);
end;

procedure TCustomExecTask.RunCommand;
var
  Exe, Cwd, Args: string;
  Proc: TChildProcess;
  I, Skip: Integer;
  LineOut: string;
begin
  ResolvePaths(Exe, Cwd);
  Args := BuildArguments;
  if not FQuiet then
  begin
    Log(Format('executable=%s', [Exe]), vlVerbose);
    Log(Format('arguments=%s', [Args]), vlVerbose);
  end;

  Proc := GetChildProcessClass.Create;
  try
    Proc.Executable := Exe;
    Proc.Parameters := Args;
    Proc.CurrentDir := Cwd;
    Proc.Execute;

    Skip := FSkipLines;
    for I := 0 to Proc.Output.Count - 1 do
    begin
      if Skip > 0 then
      begin
        Dec(Skip);
        Continue;
      end;
      HandleLine(Proc.Output[I]);
    end;

    if FOutput <> '' then
    begin
      LineOut := '';
      for I := 0 to Proc.Output.Count - 1 do
        LineOut := LineOut + Proc.Output[I] + #13#10;
      if not SaveStringToFile(LineOut, Project.ResolvePath(FOutput)) then
        LogWarning(Format('could not write output to "%s"', [FOutput]))
      else
        Log(Format('output to "%s"', [FOutput]), vlVerbose);
    end;

    if FFailOnError and (Proc.ExitCode > FErrorLevel) then
      raise ETaskFailure.Create(Format('Exit code was %d', [Proc.ExitCode]));
  finally
    Proc.Free;
  end;
end;

procedure TExecTask.Execute;
begin
  RunCommand;
end;

procedure TShellTask.Execute;
var
  SavedExe: string;
begin
  if FCommand = '' then
    raise ETaskError.Create('command attribute is required');
  SavedExe := FExecutable;
  try
    // 经 COMSPEC 执行（复刻原版 cmd.exe /c 行为）
    FExecutable := GetEnvVar('COMSPEC');
    if FExecutable = '' then
      FExecutable := 'cmd.exe';
    FArguments := '/c ' + Project.Expand(FCommand);
    RunCommand;
  finally
    FExecutable := SavedExe;
  end;
end;

initialization
  RegisterElement('exec', TExecTask, [TTarget, TProject]);
  RegisterElement('shell', TShellTask, [TTarget, TProject]);
  RegisterElement('arg', TArgElement, [TCustomExecTask]);
end.
