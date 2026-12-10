{ WANT - A Build Management tool.
  EditTasks.pas - 文本编辑类任务（复刻原 EditTasks.pas 中的 LoadFile 部分）。

  原版该单元还含 tempfile/style/xmlproperty/input/regexp 任务，
  依赖 PerlRe 正则与 MSXML，未被 cnwizards/Make/want.xml 使用，
  本实现仅复刻 loadfile，其余留作扩展点。

  loadfile：srcfile 读入内容赋给 property 指定的属性；
  failonerror=false 且文件不存在时仅告警。 }

{$I Want.inc}
unit EditTasks;

interface

uses
  SysUtils, Classes, WantClasses, WantUtils;

type
  TLoadFileTask = class(TTask)
  private
    FSrcFile: string;
    FTargetProperty: string;
    FFailOnError: Boolean;
  public
    constructor Create; override;
    procedure Execute; override;
    function HandleSpecialAttribute(const AName, AValue: string): Boolean; override;
  published
    property FailOnError: Boolean read FFailOnError write FFailOnError;
  end;

implementation

{ TLoadFileTask }

constructor TLoadFileTask.Create;
begin
  inherited Create;
  FFailOnError := True;
end;

function TLoadFileTask.HandleSpecialAttribute(const AName, AValue: string): Boolean;
begin
  if AnsiSameText(AName, 'property') then
  begin
    FTargetProperty := AValue;
    Result := True;
  end
  else if AnsiSameText(AName, 'srcfile') then
  begin
    FSrcFile := AValue;
    Result := True;
  end
  else
    Result := inherited HandleSpecialAttribute(AName, AValue);
end;

procedure TLoadFileTask.Execute;
var
  Content: string;
begin
  if FSrcFile = '' then
    raise ETaskError.Create('srcfile attribute is required');
  if FTargetProperty = '' then
    raise ETaskError.Create('property attribute is required');
  if LoadFileToString(Project.ResolvePath(FSrcFile), Content) then
    Project.SetProperty(FTargetProperty, Content)
  else if FFailOnError then
    raise ETaskError.Create(Format('file "%s" not found', [FSrcFile]))
  else
    LogWarning(Format('file "%s" not found', [FSrcFile]));
end;

initialization
  RegisterElement('loadfile', TLoadFileTask, [TTarget, TProject]);
end.
