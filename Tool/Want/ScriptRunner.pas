{ WANT - A Build Management tool.
  ScriptRunner.pas - 构建文件定位与构建编排（复刻原 ScriptRunner.pas 流程）。

  流程：LoadProject（解析 + buildfile 行输出）-> BuildProject
  （工程开始 -> 工程级任务 -> Schedule 调度 -> 切换到工程 BasePath ->
  逐个 BuildTarget -> 工程结束）。

  - 未知目标抛 'Target "%s" not found'；
  - 循环依赖抛 'circular dependency with target "%s"'；
  - 禁用目标连同其依赖被跳过（verbose 记录）；
  - 每个目标把进程目录切到自己的 BasePath，每个任务切到自己的
    （原版 exec/dcc 的 basedir 语义即由此而来）；
  - 任务失败：EWantException 在 TaskFailed 后原样重抛；其他异常
    以 vlErrors 记录后转为 ETaskError。 }

{$I Want.inc}
unit ScriptRunner;

interface

uses
  SysUtils, Classes, CnXML, WantClasses, BuildListeners, ScriptParser;

type
  TScriptRunner = class
  protected
    FListener: TBuildListener;
    FListenerCreated: Boolean;
    procedure DoCreateListener; virtual;
    procedure CreateListener; virtual;
    procedure SetListener(AValue: TBuildListener);
    procedure BuildTarget(ATarget: TTarget);
    procedure ExecuteTask(ATask: TScriptElement);
    procedure ProjectConfigure(AProject: TProject);
    procedure BuildSchedule(AProject: TProject; const ATargetName: string;
      ASeen, ASched: TList);
    procedure Schedule(AProject: TProject; ATargets: TStringList; ASched: TList);
  public
    constructor Create;
    destructor Destroy; override;
    procedure LoadProject(AProject: TProject; const ABuildFile: string;
      ASearchUp: Boolean = False);
    procedure BuildProject(AProject: TProject; ATargets: TStringList);
    procedure Build(const ABuildFile: string; ATargets: TStringList;
      ALevel: TLogLevel = vlNormal);
    procedure Log(ALevel: TLogLevel; const AMsg: string);
    class function DefaultBuildFileName: string;
    class function ArchBuildFileName: string;
    function FindBuildFile(const ABuildFile: string;
      ASearchUp: Boolean = False): string; overload;
    function FindBuildFile(ASearchUp: Boolean = False): string; overload;
    property Listener: TBuildListener read FListener write SetListener;
    property ListenerCreated: Boolean read FListenerCreated;
  end;

implementation

uses
{$IFDEF MSWINDOWS}
  Windows,
{$ENDIF}
  WildPaths, WantUtils;

function StringToList(const ACommaText: string): TStringList;
var
  I: Integer;
  S: string;
begin
  Result := TStringList.Create;
  S := ACommaText;
  while S <> '' do
  begin
    I := Pos(',', S);
    if I = 0 then
    begin
      if Trim(S) <> '' then
        Result.Add(Trim(S));
      Break;
    end;
    if Trim(Copy(S, 1, I - 1)) <> '' then
      Result.Add(Trim(Copy(S, 1, I - 1)));
    Delete(S, 1, I);
  end;
end;

{$IFDEF MSWINDOWS}
{ 运行环境是否为 64 位 Windows：64 位进程必在 64 位系统上；
  32 位进程（如 D7 编译的 want.exe 在 Win64 下）用 IsWow64Process
  动态探测 WOW64，Kernel32 无该导出（Win9x/老 NT）按 32 位处理。 }
function IsWin64OS: Boolean;
type
  TIsWow64ProcessFunc = function(AProcess: THandle;
    var AWow64: BOOL): BOOL; stdcall;
var
  Lib: THandle;
  Proc: TIsWow64ProcessFunc;
  Wow64: BOOL;
begin
{$IFDEF WIN64}
  Result := True;
{$ELSE}
  Result := False;
  Lib := GetModuleHandle(kernel32);
  if Lib = 0 then
    Exit;
  Proc := GetProcAddress(Lib, 'IsWow64Process');
  if not Assigned(Proc) then
    Exit;
  if Proc(GetCurrentProcess, Wow64) then
    Result := Wow64;
{$ENDIF}
end;
{$ELSE}
function IsWin64OS: Boolean;
begin
  Result := False;
end;
{$ENDIF}

constructor TScriptRunner.Create;
begin
  inherited Create;
  DoCreateListener;
end;

destructor TScriptRunner.Destroy;
begin
  if FListenerCreated then
  begin
    FListener.BuildFinished;
    FreeAndNil(FListener);
  end;
  inherited Destroy;
end;

procedure TScriptRunner.DoCreateListener;
begin
  if FListener = nil then
  begin
    CreateListener;
    FListenerCreated := True;
  end;
end;

procedure TScriptRunner.CreateListener;
begin
  FListener := TBasicListener.Create;
end;

procedure TScriptRunner.SetListener(AValue: TBuildListener);
begin
  if FListener <> AValue then
  begin
    if FListenerCreated then
    begin
      FListener.Free;
      FListener := nil;
    end;
    FListenerCreated := False;
    FListener := AValue;
  end;
end;

procedure TScriptRunner.Log(ALevel: TLogLevel; const AMsg: string);
begin
  if FListener <> nil then
    FListener.Log(ALevel, AMsg);
end;

class function TScriptRunner.DefaultBuildFileName: string;
var
  AppName: string;
begin
  // want.exe -> want.xml（转小写），同原版
  AppName := ExtractFileName(ParamStr(0));
  Result := LowerCase(ChangeFileExt(AppName, '.xml'));
end;

{ 按操作系统位数取缺省脚本名：want.exe -> want64.xml / want32.xml }
class function TScriptRunner.ArchBuildFileName: string;
var
  Base: string;
begin
  Base := ChangeFileExt(DefaultBuildFileName, '');
  if IsWin64OS then
    Result := Base + '64.xml'
  else
    Result := Base + '32.xml';
end;

function TScriptRunner.FindBuildFile(const ABuildFile: string;
  ASearchUp: Boolean): string;
var
  Dir: string;
  F: string;
begin
  if ABuildFile = '' then
    Result := FindBuildFile(ASearchUp)
  else
  begin
    Log(vlDebug, 'Finding buildfile ' + ABuildFile);
    F := PathConcat(GetCurrentDirStr, ABuildFile);
    Dir := SuperPath(F);
    Log(vlDebug, Format('Looking for "%s in "%s"', [ABuildFile, Dir]));
    while not PathIsFile(F)
          and ASearchUp
          and (Dir <> '')
          and (Dir <> SuperPath(Dir)) do
    begin
      if PathIsDir(Dir) then
      begin
        F := PathConcat(Dir, ABuildFile);
        Dir := SuperPath(Dir);
        Log(vlDebug, Format('Looking for "%s in "%s"', [ABuildFile, Dir]));
      end
      else
        Break;
    end;
    if not PathIsFile(F) then
      F := ABuildFile;
    Result := F;
  end;
end;

function TScriptRunner.FindBuildFile(ASearchUp: Boolean): string;
begin
  // 64 位 Windows 先找 want64.xml，32 位先找 want32.xml，
  // 未命中再回退 exe 同名的 want.xml，最后回退 build.xml
  Result := FindBuildFile(ArchBuildFileName, ASearchUp);
  if not PathIsFile(Result) then
    Result := FindBuildFile(DefaultBuildFileName, ASearchUp);
  if not PathIsFile(Result) then
    Result := FindBuildFile(AntBuildFileName, ASearchUp);
  if not PathIsFile(Result) then
    Result := DefaultBuildFileName;
end;

procedure TScriptRunner.LoadProject(AProject: TProject;
  const ABuildFile: string; ASearchUp: Boolean);
var
  Doc: TCnXMLDocument;
  BuildFile: string;
  Parser: TScriptParser;
begin
  BuildFile := FindBuildFile(ABuildFile, ASearchUp);
  Parser := TScriptParser.Create;
  Doc := TCnXMLDocument.Create;
  try
    // 原 LoadProject：所有失败都经 BuildFailed
    try
      if not PathIsFile(BuildFile) then
        raise EWantParseError.Create(Format('(0:0): Cannot find build file "%s"',
          [BuildFile]));
      Doc.LoadFromFile(PathToSystem(BuildFile));
      AProject.RootPath := SuperPath(MakeAbsolutePath(GetCurrentDirStr, BuildFile));
      Parser.ParseProject(Doc, AProject, PathToUniversal(ExtractFileDir(
        MakeAbsolutePath(GetCurrentDirStr, BuildFile))));
    except
      on E: Exception do
      begin
        E.Message := RelativePath(GetCurrentDirStr, BuildFile) + ' ' + E.Message;
        FListener.BuildFailed(AProject, E.Message);
        raise;
      end;
    end;
    FListener.BuildFileLoaded(AProject,
      RelativePath(GetCurrentDirStr, BuildFile));
  finally
    Doc.Free;
    Parser.Free;
  end;
end;

procedure TScriptRunner.ProjectConfigure(AProject: TProject);
var
  I: Integer;
  El: TScriptElement;
begin
  // 原 TProject.Configure：工程级元素按文档顺序运行
  // （目标到构建期才处理）
  for I := 0 to AProject.ChildCount - 1 do
  begin
    El := AProject.Child[I];
    if not (El is TTarget) then
      El.Run;
  end;
end;

procedure TScriptRunner.BuildProject(AProject: TProject;
  ATargets: TStringList);
var
  Sched: TList;
  I: Integer;
  LastDir: string;
begin
  Sched := TList.Create;
  try
    FListener.ProjectStarted(AProject);
    try
      try
        ProjectConfigure(AProject);
        Log(vlDebug, Format('rootdir="%s"', [AProject.RootPath]));
        Log(vlDebug, Format('basedir="%s"', [AProject.GetBasePath]));

        if (ATargets = nil) or (ATargets.Count = 0) then
        begin
          if AProject.DefaultTarget <> '' then
            ATargets := StringToList(AProject.DefaultTarget)
          else
            raise ENoDefaultTargetError.Create('No default target');
        end;
      except
        on E: Exception do
        begin
          Log(vlDebug, E.Message);
          if E is ETaskException then
            FListener.BuildFailed(AProject)
          else
            FListener.BuildFailed(AProject, E.Message);
          raise;
        end;
      end;

      try
        Schedule(AProject, ATargets, Sched);

        if Sched.Count = 0 then
          FListener.Log(vlWarnings, 'Nothing to build')
        else
        begin
          LastDir := GetCurrentDirStr;
          try
            for I := 0 to Sched.Count - 1 do
            begin
              ChangeDir(AProject.GetBasePath, False);
              BuildTarget(TTarget(Sched[I]));
            end;
          finally
            ChangeDir(LastDir, False);
          end;
        end;
      except
        on E: Exception do
        begin
          Log(vlDebug, E.Message);
          if E is ETaskException then
            FListener.BuildFailed(AProject)
          else
            FListener.BuildFailed(AProject, E.Message);
          raise;
        end;
      end;
    finally
      FListener.ProjectFinished(AProject);
    end;
  finally
    Sched.Free;
  end;
end;

procedure TScriptRunner.Build(const ABuildFile: string; ATargets: TStringList;
  ALevel: TLogLevel);
var
  Project: TProject;
begin
  if FListener <> nil then
    FListener.Level := ALevel;
  Project := TProject.Create;
  try
    Project.Listener := FListener;
    LoadProject(Project, ABuildFile);
    BuildProject(Project, ATargets);
  finally
    Project.Free;
  end;
end;

{ TScriptRunner 目标调度（原 TProject.BuildSchedule） }

procedure TScriptRunner.BuildSchedule(AProject: TProject;
  const ATargetName: string; ASeen, ASched: TList);
var
  Target: TTarget;
  Deps: TStringList;
  I: Integer;
begin
  Target := AProject.TargetByName(ATargetName);
  if ASched.IndexOf(Target) >= 0 then
    Exit;
  if not Target.Enabled then
  begin
    // 原版此处传 TagName，文本显示为 "target"
    Log(vlVerbose, Format('Skipping disabled target "%s"', [Target.TagName]));
    Exit;
  end;
  if ASeen.IndexOf(Target) >= 0 then
    raise ECircularTargetDependency.Create(
      Format('circular dependency with target "%s"', [ATargetName]));
  ASeen.Add(Target);

  Deps := Tokenize(Target.Depends, ',');
  try
    for I := 0 to Deps.Count - 1 do
      if Deps[I] <> '' then
        BuildSchedule(AProject, Deps[I], ASeen, ASched);
  finally
    Deps.Free;
  end;

  if ASched.IndexOf(Target) >= 0 then
    raise ECircularTargetDependency.Create(
      Format('circular dependency with target "%s"', [ATargetName]));
  ASched.Add(Target);
end;

procedure TScriptRunner.Schedule(AProject: TProject; ATargets: TStringList;
  ASched: TList);
var
  Seen: TList;
  I: Integer;
begin
  Seen := TList.Create;
  try
    for I := 0 to ATargets.Count - 1 do
      BuildSchedule(AProject, ATargets[I], Seen, ASched);
    Log(vlDebug, 'schedule:');
    for I := 0 to ASched.Count - 1 do
      Log(vlDebug, TTarget(ASched[I]).Name);
  finally
    Seen.Free;
  end;
end;

procedure TScriptRunner.BuildTarget(ATarget: TTarget);
var
  I, P: Integer;
  LastDir: string;
  PathList: TPaths;
begin
  if not ATarget.Enabled then
    Exit;

  FListener.TargetStarted(ATarget);
  Log(vlDebug, Format('basedir="%s"', [ATarget.BaseDir]));
  Log(vlDebug, Format('basepath="%s"', [ATarget.GetBasePath]));

  LastDir := GetCurrentDirStr;
  try
    ChangeDir(ATarget.GetBasePath, False);

    PathList := Wild(ATarget.ForEach);
    if Length(PathList) = 0 then
    begin
      SetLength(PathList, 1);
      PathList[0] := '';
    end;

    for P := Low(PathList) to High(PathList) do
    begin
      ATarget.Project.SetProperty(ATarget._Property, PathList[P], True);
      for I := 0 to ATarget.ChildCount - 1 do
        ExecuteTask(ATarget.Child[I]);
      ATarget.Project.SetProperty(ATarget._Property, '', True);
    end;

    FListener.TargetFinished(ATarget);
  finally
    ChangeDir(LastDir, False);
  end;
end;

procedure TScriptRunner.ExecuteTask(ATask: TScriptElement);
var
  LastDir: string;
begin
  if not ATask.Enabled then
  begin
    Log(vlVerbose, Format('skipping disabled task <%s>', [ATask.TagName]));
    Exit;
  end;
  FListener.TaskStarted(ATask);

  Log(vlDebug, Format('basedir="%s"', [ATask.BaseDir]));
  Log(vlDebug, Format('basepath="%s"', [ATask.GetBasePath]));

  LastDir := GetCurrentDirStr;
  try
    try
      // 原 TTask.DoExecute：在任务自己的 basedir 中运行
      ChangeDir(ATask.GetBasePath, False);
      ATask.Execute;
      FListener.TaskFinished(ATask);
    except
      on E: Exception do
      begin
        Log(vlDebug, 'caught: ' + E.Message);
        if E is EWantException then
        begin
          FListener.TaskFailed(ATask, E.Message);
          raise;
        end
        else
        begin
          Log(vlErrors, E.Message);
          FListener.TaskFailed(ATask, E.Message);
          raise ETaskError.Create(E.Message);
        end;
      end;
    end;
  finally
    ChangeDir(LastDir, False);
  end;
end;

end.
