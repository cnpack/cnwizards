{ WANT - A Build Management tool.
  WantTasks.pas - 嵌套 want 任务（复刻原 WantTasks.pas）。

  运行另一个构建脚本：buildfile + dir（子工程根）+ target。
  子工程拥有独立的 TProject，经由共享监听器的 TScriptRunner 构建。 }

{$I Want.inc}
unit WantTasks;

interface

uses
  SysUtils, Classes, WantClasses, ScriptRunner, WildPaths;

type
  TCustomWantTask = class(TTask)
  protected
    FTarget: string;
  published
    property _target: string read FTarget write FTarget;
  end;

  TWantTask = class(TCustomWantTask)
  protected
    FBuildFile: string;
    FSubProject: TProject;
    FDir: string;
  public
    constructor Create; override;
    destructor Destroy; override;
    procedure Execute; override;
  published
    property buildfile: string read FBuildFile write FBuildFile;
    property dir: string read FDir write FDir;
  end;

implementation

uses
  WantUtils;

{ TWantTask }

constructor TWantTask.Create;
begin
  inherited Create;
  FSubProject := TProject.Create;
end;

destructor TWantTask.Destroy;
begin
  FSubProject.Free;
  inherited Destroy;
end;

procedure TWantTask.Execute;
var
  Runner: TScriptRunner;
  Targets: TStringList;
begin
  if FBuildFile = '' then
    TaskError('buildfile attribute is required');
  FSubProject.Listener := Project.Listener;
  FSubProject.RootPath := ToAbsolutePath(ConcatPaths(Project.RootPath, FDir));
  Log(Format('dir=%s(%s)', [FDir, ToAbsolutePath(FDir)]), vlDebug);
  Log(Format('BasePath=%s(%s)', [GetBasePath, ToAbsolutePath('')]), vlDebug);
  try
    Runner := TScriptRunner.Create;
    try
      Runner.Listener := Project.Listener;
      ChangeDir(GetBasePath, False);
      Targets := TStringList.Create;
      try
        if Project.Expand(FTarget) <> '' then
          Targets.Add(Project.Expand(FTarget));
        Runner.LoadProject(FSubProject, Project.Expand(FBuildFile), False);
        Runner.BuildProject(FSubProject, Targets);
      finally
        Targets.Free;
      end;
    finally
      Runner.Free;
    end;
  except
    on E: Exception do
      TaskError(E.Message);
  end;
end;

initialization
  RegisterElement('want', TWantTask, [TTarget, TProject]);
end.
