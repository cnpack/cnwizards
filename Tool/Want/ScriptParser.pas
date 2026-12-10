{ WANT - A Build Management tool.
  ScriptParser.pas - 脚本解析器：将 CnXML 文档装配为 WantClasses 模型。
  （原实现基于自带 MiniDOM，2026-12 改用 CnVCL 的 CnXML 单元，不再自造轮子。）

  - <project>：name/default/basedir 特殊处理，其余走 RTTI；
  - 元素按注册表实例化，未知元素/属性报错
    （CnXML 节点不携带行列号，语义错误不再带位置信息；
     语法错误由 ScriptRunner 从 ECnXMLException 转换，保留行列号）；
  - 属性顺序：name/if/ifdef/unless/ifndef/id 特殊处理，
    其次 HandleSpecialAttribute，再次 RTTI published 属性；
  - 工程级任务在解析时按文档顺序立即执行。 }

{$I Want.inc}
unit ScriptParser;

interface

uses
  SysUtils, Classes, TypInfo, WildPaths, CnXML, WantClasses;

type
  TScriptParser = class
  private
    FProject: TProject;
    FScriptDir: string;
    procedure ConfigureElement(AElement: TScriptElement; ANode: TCnXMLElement);
    function CreateElement(ANode: TCnXMLElement; AParent: TScriptElement): TScriptElement;
    procedure ParseChildren(AParent: TScriptElement; ANode: TCnXMLNode;
      ARunTopLevel: Boolean);
    procedure SetAttribute(AElement: TScriptElement; const AName, AValue: string);
  public
    procedure ParseProject(ADoc: TCnXMLDocument; AProject: TProject;
      const AScriptDir: string);
  end;

implementation

procedure ParseError(const AMsg: string);
begin
  raise EWantParseError.Create(AMsg);
end;

{ RTTI 赋值（不区分大小写查找 published 属性） }

procedure SetPropByRTTI(AElement: TObject; const AName, AValue: string);
var
  Count, I: Integer;
  Props: PPropList;
  Info: PPropInfo;
  Kind: TTypeKind;
  EnumName: string;
  Found: Boolean;
begin
  Info := nil;
  Count := GetPropList(AElement.ClassInfo, Props);
  try
    for I := 0 to Count - 1 do
      if AnsiSameText(Props^[I]^.Name, AName) then
      begin
        Info := Props^[I];
        Break;
      end;
  finally
    FreeMem(Props);
  end;
  if Info = nil then
    ParseError(Format('Unknown attribute <%s>.%s',
      [AElement.ClassName, AName]));

  Kind := Info^.PropType^.Kind;
  case Kind of
    tkString, tkLString, tkWString{$IFDEF FPC}, tkAString{$ENDIF}:
      SetStrProp(AElement, Info, AValue);
    tkInteger:
      if StrToIntDef(AValue, MaxInt) = MaxInt then
        ParseError(Format('"%s" is not a valid value for property "%s"',
          [AValue, AName]))
      else
        SetOrdProp(AElement, Info, StrToIntDef(AValue, 0));
    tkEnumeration{$IFDEF FPC}, tkBool{$ENDIF}:
      begin
        if AnsiSameText(AValue, 'true') or AnsiSameText(AValue, 'yes') or
           (AValue = '1') then
          SetOrdProp(AElement, Info, 1)
        else if AnsiSameText(AValue, 'false') or AnsiSameText(AValue, 'no') or
                (AValue = '0') then
          SetOrdProp(AElement, Info, 0)
        else
        begin
          Found := False;
          for I := 0 to GetTypeData(Info^.PropType^)^.MaxValue do
          begin
            EnumName := GetEnumName(Info^.PropType^, I);
            if AnsiSameText(EnumName, AValue) then
            begin
              SetOrdProp(AElement, Info, I);
              Found := True;
              Break;
            end;
          end;
          if not Found then
            ParseError(Format('"%s" is not a valid value for property "%s"',
              [AValue, AName]));
        end;
      end;
    tkFloat:
      SetFloatProp(AElement, Info, StrToFloat(AValue));
  else
    ParseError(Format('"%s" is not a valid value for property "%s"',
      [AValue, AName]));
  end;
end;

{ TScriptParser }

procedure TScriptParser.ParseProject(ADoc: TCnXMLDocument; AProject: TProject;
  const AScriptDir: string);
var
  Node: TCnXMLElement;
  Basedir: string;
begin
  FProject := AProject;
  FScriptDir := AScriptDir;
  Node := ADoc.DocumentElement;
  if Node = nil then
    ParseError('Expected Root Element');
  if not AnsiSameText(Node.TagName, 'project') then
    ParseError(Format('Unexpected root element <%s>, expected <project>',
      [Node.TagName]));

  AProject.Name := Node.GetAttribute('name');
  AProject.DefaultTarget := Node.GetAttribute('default');
  Basedir := Node.GetAttribute('basedir');
  if Basedir = '' then
    AProject.BaseDir := FScriptDir
  else
    AProject.BaseDir := MakeAbsolutePath(FScriptDir, Basedir);
  AProject.ScriptDir := FScriptDir;
  AProject.SetProperty('basedir', AProject.BaseDir);

  ConfigureElement(AProject, Node);
  ParseChildren(AProject, Node, True);
end;

procedure TScriptParser.ConfigureElement(AElement: TScriptElement; ANode: TCnXMLElement);
var
  I: Integer;
begin
  for I := 0 to ANode.AttributeCount - 1 do
    SetAttribute(AElement, ANode.AttributeNames[I], ANode.AttributeValues[I]);
end;

function TScriptParser.CreateElement(ANode: TCnXMLElement;
  AParent: TScriptElement): TScriptElement;
var
  Cls: TElementClass;
begin
  Cls := FindElementClass(ANode.TagName, AParent.ClassType);
  if Cls = nil then
    ParseError(Format('Unknown element <%s><%s>',
      [AParent.ClassName, ANode.TagName]));
  Result := Cls.Create;
  Result.Parent := AParent;
  Result.Project := FProject;
  FProject.Elements.Add(Result);
  AParent.AddChild(Result);
end;

procedure TScriptParser.ParseChildren(AParent: TScriptElement; ANode: TCnXMLNode;
  ARunTopLevel: Boolean);
var
  I: Integer;
  Child: TCnXMLNode;
  Target: TTarget;
  Task: TScriptElement;
begin
  // CnXML 的 Children 含文本/注释节点，只处理元素节点
  for I := 0 to ANode.ChildCount - 1 do
  begin
    Child := ANode.Children[I];
    if Child.NodeType <> xntElement then
      Continue;
    if ARunTopLevel and AnsiSameText(TCnXMLElement(Child).TagName, 'target') then
    begin
      Target := TTarget.Create;
      Target.Parent := AParent;
      Target.Project := FProject;
      FProject.Elements.Add(Target);
      FProject.RegisterTarget(Target);
      AParent.AddChild(Target);
      ConfigureElement(Target, TCnXMLElement(Child));
      ParseChildren(Target, Child, False);
    end
    else
    begin
      Task := CreateElement(TCnXMLElement(Child), AParent);
      ConfigureElement(Task, TCnXMLElement(Child));
      // 递归解析任务的子元素（arg/include/format/define 等）
      ParseChildren(Task, Child, False);
      if ARunTopLevel then
        Task.Run; // 工程级任务解析时立即执行
    end;
  end;
end;

procedure TScriptParser.SetAttribute(AElement: TScriptElement;
  const AName, AValue: string);
begin
  // 解析器特殊属性
  if AnsiSameText(AName, 'name') then
    AElement.Name := AValue
  else if AnsiSameText(AName, 'if') then
    AElement.FIfCondition := AValue
  else if AnsiSameText(AName, 'ifdef') then
    AElement.FIfDefCondition := AValue
  else if AnsiSameText(AName, 'unless') then
    AElement.FUnlessCondition := AValue
  else if AnsiSameText(AName, 'ifndef') then
    AElement.FIfNotCondition := AValue
  else if AnsiSameText(AName, 'id') then
    begin end // 未支持 id/refid 引用，忽略
  // 工程专用
  else if (AElement = TScriptElement(FProject)) and AnsiSameText(AName, 'default') then
    FProject.DefaultTarget := AValue
  else if (AElement = TScriptElement(FProject)) and AnsiSameText(AName, 'basedir') then
    begin end // 已在 ParseProject 处理
  // 元素自定义属性（如 property/file/srcfile）
  else if AElement.HandleSpecialAttribute(AName, AValue) then
    begin end // 已处理
  else
    SetPropByRTTI(AElement, AName, AValue);
end;

end.
