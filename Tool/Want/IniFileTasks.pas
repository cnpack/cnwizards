{ WANT - A Build Management tool.
  IniFileTasks.pas - INI 文件任务（复刻原 IniFileTasks.pas）。

  ini(file) 下挂 read(section, key, property, default) 与
  write(section, key, value) 子元素；读写在任务执行时进行；
  read 的结果经 SetProperty 先到先得写入属性。 }

{$I Want.inc}
unit IniFileTasks;

interface

uses
  SysUtils, Classes, IniFiles, WantClasses, WantUtils, WildPaths;

type
  TIniTask = class(TTask)
  protected
    FIniFile: string;
  public
    procedure Execute; override;
  published
    property _file: string read FIniFile write FIniFile;
  end;

  TEntryElement = class(TScriptElement)
  protected
    FSection: string;
    FKey: string;
  public
    procedure PerformEntry; virtual;
  published
    property section: string read FSection write FSection;
    property key: string read FKey write FKey;
  end;

  TReadElement = class(TEntryElement)
  protected
    FTargetProperty: string;
    FDefault: string;
  public
    procedure PerformEntry; override;
  published
    property _property: string read FTargetProperty write FTargetProperty;
    property _default: string read FDefault write FDefault;
  end;

  TWriteElement = class(TEntryElement)
  protected
    FValue: string;
  public
    procedure PerformEntry; override;
  published
    property value: string read FValue write FValue;
  end;

implementation

{ TIniTask }

procedure TIniTask.Execute;
var
  I: Integer;
begin
  if FIniFile = '' then
    TaskError('file attribute is required');
  for I := 0 to ChildCount - 1 do
    if Child[I] is TEntryElement then
      TEntryElement(Child[I]).PerformEntry;
end;

{ TEntryElement }

procedure TEntryElement.PerformEntry;
begin
  // 默认不做事
end;

{ TReadElement }

procedure TReadElement.PerformEntry;
var
  Ini: TIniFile;
  Value: string;
begin
  if FTargetProperty = '' then
    TaskError('property attribute is required');
  Ini := TIniFile.Create(PathToSystem(
    (Parent as TIniTask).FIniFile));
  try
    Value := Ini.ReadString(FSection, FKey, FDefault);
  finally
    Ini.Free;
  end;
  Project.SetProperty(FTargetProperty, Value);
end;

{ TWriteElement }

procedure TWriteElement.PerformEntry;
var
  Ini: TIniFile;
begin
  inherited PerformEntry;
  if (FSection = '') or (FKey = '') then
    TaskError('section and key attributes are required');
  Ini := TIniFile.Create(PathToSystem(
    (Parent as TIniTask).FIniFile));
  try
    Ini.WriteString(FSection, FKey, FValue);
  finally
    Ini.Free;
  end;
end;

initialization
  RegisterElement('ini', TIniTask, [TTarget, TProject]);
  RegisterElement('read', TReadElement, [TIniTask]);
  RegisterElement('write', TWriteElement, [TIniTask]);
end.
