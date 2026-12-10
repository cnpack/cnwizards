{ WANT - A Build Management tool.
  IniFileTasks.pas - INI 文件任务（复刻原 IniFileTasks.pas）。

  元素：ini（file 属性），子元素 read / write。
  - write：section/key/value 写入（CnPack 用法，key 与 name 等价）；
  - read：section/key 读取后赋给 property 属性指定的属性（default 为缺省值）。
  执行完所有子元素后将配置写回磁盘。 }

{$I Want.inc}
unit IniFileTasks;

interface

uses
  SysUtils, Classes, WantClasses, WantUtils;

type
  TEntryElement = class(TScriptElement)
  private
    FSection: string;
    FKey: string;
  published
    property Section: string read FSection write FSection;
    property Key: string read FKey write FKey;
  end;

  TReadElement = class(TEntryElement)
  private
    FTargetProperty: string;
    FDefault: string;
  public
    procedure ExecuteFile(AFileName: string); virtual;
    function HandleSpecialAttribute(const AName, AValue: string): Boolean; override;
  published
    property Default: string read FDefault write FDefault;
  end;

  TWriteElement = class(TEntryElement)
  private
    FValue: string;
  public
    procedure ExecuteFile(AFileName: string); virtual;
  published
    property Value: string read FValue write FValue;
  end;

  TIniTask = class(TTask)
  private
    FFile: string;
  public
    procedure Execute; override;
    function HandleSpecialAttribute(const AName, AValue: string): Boolean; override;
  end;

implementation

{ TReadElement }

function TReadElement.HandleSpecialAttribute(const AName, AValue: string): Boolean;
begin
  if AnsiSameText(AName, 'property') then
  begin
    FTargetProperty := AValue;
    Result := True;
  end
  else
    Result := inherited HandleSpecialAttribute(AName, AValue);
end;

procedure TReadElement.ExecuteFile(AFileName: string);
var
  Value: string;
begin
  if FTargetProperty = '' then
    raise ETaskError.Create('read 需要 property 属性');
  Value := IniReadString(AFileName, Project.Expand(Section), Project.Expand(Key));
  if Value = IniMissingSentinel then
  begin
    Value := Project.Expand(FDefault);
    if Value = '' then
      LogWarning(Format('ini 键 [%s] %s 不存在且未指定 default',
        [Section, Key]));
  end;
  Project.SetProperty(FTargetProperty, Value);
end;

{ TWriteElement }

procedure TWriteElement.ExecuteFile(AFileName: string);
var
  Section, Key, Value: string;
begin
  Section := Project.Expand(Self.Section);
  Key := Project.Expand(Self.Key);
  if Key = '' then
    Key := Project.Expand(Self.Name);
  Value := Project.Expand(FValue);
  IniWriteString(AFileName, Section, Key, Value);
  Log(Format('%s: [%s] %s=%s',
    [ExtractFileName(AFileName), Section, Key, Value]), vlDebug);
end;

{ TIniTask }

function TIniTask.HandleSpecialAttribute(const AName, AValue: string): Boolean;
begin
  if AnsiSameText(AName, 'file') then
  begin
    FFile := AValue;
    Result := True;
  end
  else
    Result := inherited HandleSpecialAttribute(AName, AValue);
end;

procedure TIniTask.Execute;
var
  FileName: string;
  I: Integer;
  El: TScriptElement;
begin
  if FFile = '' then
    raise ETaskError.Create('file attribute is required');
  FileName := Project.ResolvePath(FFile);
  for I := 0 to ChildCount - 1 do
  begin
    El := Child[I];
    if El is TReadElement then
      TReadElement(El).ExecuteFile(FileName)
    else if El is TWriteElement then
      TWriteElement(El).ExecuteFile(FileName);
  end;
  IniFlush(FileName);
end;

initialization
  RegisterElement('ini', TIniTask, [TTarget, TProject]);
  RegisterElement('read', TReadElement, [TIniTask]);
  RegisterElement('write', TWriteElement, [TIniTask]);
end.
