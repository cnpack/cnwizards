{ WANT - A Build Management tool.
  WantTasks.pas - 嵌套 want 任务（复刻原 WantTasks.pas）。

  元素：want（buildfile + target + dir 属性），
  在新工程上下文中执行另一脚本的目标。 }

{$I Want.inc}
unit WantTasks;

interface

uses
  SysUtils, Classes, WantClasses, WantUtils, ScriptParser, ScriptRunner;

type
  TWantTask = class(TTask)
  private
    FBuildFile: string;
    FTarget: string;
    FDir: string;
  public
    procedure Execute; override;
  published
    property BuildFile: string read FBuildFile write FBuildFile;
    property Target: string read FTarget write FTarget;
    property Dir: string read FDir write FDir;
  end;

implementation

{ TWantTask }

procedure TWantTask.Execute;
var
  Runner: TScriptRunner;
  FileName: string;
begin
  if FBuildFile = '' then
    raise ETaskError.Create('buildfile attribute is required');
  FileName := Project.ResolvePath(FBuildFile);
  if FDir <> '' then
    FileName := Project.ResolvePath(FBuildFile, Project.ResolvePath(FDir));

  Runner := TScriptRunner.Create;
  try
    Runner.Listener := Project.Listener;
    Runner.ExecuteFile(FileName, Project.Expand(FTarget));
  finally
    Runner.Free;
  end;
end;

initialization
  RegisterElement('want', TWantTask, [TTarget, TProject]);
end.
