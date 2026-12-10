{ WANT - A Build Management tool.
  Properties.pas - property 任务（复刻原 elements/Properties.pas）。

  用法：
  - name + value：设置属性（value 以 '=' 开头时求值表达式，CnPack 扩展，
    如 value 形如 =(1 + .Build.old)）；
  - name + file：读入文件内容作为属性值；
  - file（+可选 section）：从属性文件（name=value 行）或 INI 节装载属性，
    每个键成为一个属性。
  overwrite=false 时仅在属性未定义时设置。 }

{$I Want.inc}
unit Properties;

interface

uses
  SysUtils, Classes, WantClasses, WantUtils, WantExpr;

type
  TPropertyElement = class(TTask)
  private
    FValue: string;
    FFile: string;
    FSection: string;
    FOverwrite: Boolean;
    // 从文件装载属性：无 section 时按 name=value 行；有 section 时按 INI 节
    procedure LoadFromPropertyFile(const AFileName, ASection: string);
  public
    constructor Create; override;
    procedure Execute; override;
    function HandleSpecialAttribute(const AName, AValue: string): Boolean; override;
  published
    property Value: string read FValue write FValue;
    property Section: string read FSection write FSection;
    property Overwrite: Boolean read FOverwrite write FOverwrite;
  end;

implementation

{ TPropertyElement }

constructor TPropertyElement.Create;
begin
  inherited Create;
  FOverwrite := True;
end;

function TPropertyElement.HandleSpecialAttribute(const AName, AValue: string): Boolean;
begin
  if AnsiSameText(AName, 'file') then
  begin
    FFile := AValue;
    Result := True;
  end
  else
    Result := inherited HandleSpecialAttribute(AName, AValue);
end;

procedure TPropertyElement.LoadFromPropertyFile(const AFileName, ASection: string);
var
  Content: string;
  Lines: TStringList;
  I, P: Integer;
  Line, Key, Value: string;
  InSection: Boolean;
begin
  if not LoadFileToString(AFileName, Content) then
    raise ETaskError.Create(Format('file "%s" not found', [FFile]));
  Lines := TStringList.Create;
  try
    Lines.Text := Content;
    InSection := ASection = '';
    for I := 0 to Lines.Count - 1 do
    begin
      Line := Trim(Lines[I]);
      if (Line = '') or (Line[1] = '#') or (Line[1] = ';') then
        Continue;
      if (ASection <> '') and (Length(Line) >= 2) and (Line[1] = '[') and
         (Line[Length(Line)] = ']') then
      begin
        InSection := AnsiSameText(Copy(Line, 2, Length(Line) - 2), ASection);
        Continue;
      end;
      if not InSection then
        Continue;
      P := Pos('=', Line);
      if P = 0 then
        Continue;
      Key := Trim(Copy(Line, 1, P - 1));
      Value := Trim(Copy(Line, P + 1, MaxInt));
      if Key = '' then
        raise ETaskError.Create(Format('%s(%d): property name missing', [FFile, I + 1]));
      if FOverwrite or (Project.GetProperty(Key) = '') then
        Project.SetProperty(Key, Project.Expand(Value));
    end;
  finally
    Lines.Free;
  end;
end;

procedure TPropertyElement.Execute;
var
  PropName, PropValue, Content, Expr: string;
  I, Depth: Integer;
begin
  PropName := Project.Expand(Name);
  if (PropName = '') and (FFile = '') then
    raise ETaskError.Create('property name missing');

  if FFile <> '' then
  begin
    if PropName = '' then
      LoadFromPropertyFile(Project.ResolvePath(FFile), Project.Expand(FSection))
    else
    begin
      // name + file：文件内容作为属性值
      if not LoadFileToString(Project.ResolvePath(FFile), Content) then
        raise ETaskError.Create(Format('file "%s" not found', [FFile]));
      if FOverwrite or (Project.GetProperty(PropName) = '') then
        Project.SetProperty(PropName, Content);
    end;
    Exit;
  end;

  // name + value
  PropValue := Project.Expand(FValue);
  // CnPack 扩展：value 形如 "={表达式}" 时求值整数表达式
  if (PropValue <> '') and (PropValue[1] = '=') then
  begin
    Expr := Copy(PropValue, 2, MaxInt);
    if (Expr <> '') and (Expr[1] = '{') then
    begin
      // 展开完成后第一个 '}' 即表达式结束（内层 ${} 已被解析）
      I := Length(Expr) + 1;
      for Depth := 1 to Length(Expr) do
        if Expr[Depth] = '}' then
        begin
          I := Depth;
          Break;
        end;
      Expr := Copy(Expr, 2, I - 2);
    end;
    PropValue := IntToStr(EvaluateExpression(Expr));
  end;
  if FOverwrite or (Project.GetProperty(PropName) = '') then
    Project.SetProperty(PropName, PropValue);
end;

initialization
  RegisterElement('property', TPropertyElement, [TTarget, TProject]);
end.
