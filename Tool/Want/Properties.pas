{ WANT - A Build Management tool.
  Properties.pas - property 任务（复刻原 elements/Properties.pas）。

  name/value 赋值采用先到先得语义（overwrite=false 时不覆盖，
  除非给出 overwrite 属性）；file/section 变体读取 INI 的整个节
  或属性文件（'#' 开头的行跳过）。 }

{$I Want.inc}
unit Properties;

interface

uses
  SysUtils, Classes, IniFiles, WantClasses, WantUtils, WildPaths;

type
  TPropertyElement = class(TScriptElement)
  protected
    FValue: string;
    FFileName: string;
    FSection: string;
    FOverwrite: Boolean;
    procedure ProcessFile;
  public
    procedure Execute; override;
  published
    property value: string read FValue write FValue;
    property _file: string read FFileName write FFileName;
    property section: string read FSection write FSection;
    property overwrite: Boolean read FOverwrite write FOverwrite;
  end;

implementation

procedure TPropertyElement.Execute;
begin
  if Enabled then
  begin
    // 原 RequireAttributes(['name|file', 'value|file'])
    if not (HasAttribute('name') or HasAttribute('file')) then
      TaskError('name or file attribute is required');
    if not (HasAttribute('value') or HasAttribute('file')) then
      TaskError('value or file attribute is required');
    if FFileName <> '' then
      ProcessFile
    else
      Project.SetProperty(Name, FValue, FOverwrite);
  end;
end;

procedure TPropertyElement.ProcessFile;
var
  I: Integer;
  IniFile: TMemIniFile;
  PropList: TStringList;
  N, V: string;
begin
  PropList := TStringList.Create;
  try
    if FSection <> '' then
    begin
      IniFile := TMemIniFile.Create(PathToSystem(ToAbsolutePath(FFileName)));
      try
        if IniFile.SectionExists(FSection) then
          IniFile.ReadSectionValues(FSection, PropList);
      finally
        IniFile.Free;
      end;
    end
    else
      PropList.LoadFromFile(PathToSystem(ToAbsolutePath(FFileName)));
    for I := PropList.Count - 1 downto 0 do
    begin
      N := PropList.Names[I];
      V := PropList.Values[N];
      if (N <> '') and (N[1] <> '#') then
        Project.SetProperty(N, V, FOverwrite);
    end;
  finally
    PropList.Free;
  end;
end;

initialization
  RegisterElement('property', TPropertyElement, [TTarget, TProject]);
end.
