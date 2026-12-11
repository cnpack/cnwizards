{ WANT - A Build Management tool.
  ScriptParser.pas - 把 CnXML 文档装配为 WantClasses 模型。

  - 属性在 RTTI 赋值前先做宏展开（Project.Expand），等价于原版
    configure 期求值；未定义的属性宏保留字面量，执行期再展开；
  - 条件属性（if/ifdef/unless/ifndef）与 name/id/basedir 原样存储
    （运行期才求值或解析）；
  - published 属性查找先按原名、再按加 '_' 前缀的名字
    （对应原版 SetDelphiProperty 的回退：message -> _message、
    file -> _file、property -> _property）；
  - 记录属性是否出现过，供任务测试 HasAttribute；
  - 工程级 property 元素解析期立即生效（按文档顺序，模拟原版
    configure 顺序，后续属性展开依赖先前的 property 定义）；
  - 工程级其他任务不在此执行（ScriptRunner.ProjectConfigure 在
    buildfile 行输出之后按文档顺序运行）。 }

{$I Want.inc}
unit ScriptParser;

interface

uses
  SysUtils, Classes, TypInfo, WildPaths, CnXML, WantClasses, Properties;

type
  TScriptParser = class
  private
    FProject: TProject;
    procedure ConfigureElement(AElement: TScriptElement; ANode: TCnXMLElement);
    function CreateElement(ANode: TCnXMLElement; AParent: TScriptElement): TScriptElement;
    procedure ParseChildren(AParent: TScriptElement; ANode: TCnXMLNode);
    procedure SetAttribute(AElement: TScriptElement; const AName, AValue: string);
    function SetPropByRTTI(AElement: TObject; const AName, AValue: string): Boolean;
  public
    procedure ParseProject(ADoc: TCnXMLDocument; AProject: TProject;
      const AScriptDir: string);
  end;

implementation

uses
  WantUtils;

procedure ParseError(const AMsg: string);
begin
  raise EWantParseError.Create(AMsg);
end;

{ RTTI 赋值（published 属性按不区分大小写查找，支持 '_' 前缀回退） }

function TScriptParser.SetPropByRTTI(AElement: TObject; const AName,
  AValue: string): Boolean;
var
  Count, I, EnumVal: Integer;
  Props: PPropList;
  Info: PPropInfo;
  Kind: TTypeKind;
  EnumName: string;
begin
  Result := False;
  Info := nil;
  Count := GetPropList(AElement.ClassInfo, Props);
  try
    for I := 0 to Count - 1 do
      if AnsiSameText(Props^[I]^.Name, AName) then
      begin
        Info := Props^[I];
        Break;
      end;
    // 原版回退：按 'name' 找不到时找 '_name' 属性
    if Info = nil then
      for I := 0 to Count - 1 do
        if AnsiSameText(Props^[I]^.Name, '_' + AName) then
        begin
          Info := Props^[I];
          Break;
        end;
  finally
    FreeMem(Props);
  end;
  if Info = nil then
    Exit;

  Kind := Info^.PropType^.Kind;
  if Kind in [tkString, tkLString, tkWString{$IFDEF FPC}, tkAString{$ENDIF}] then
    SetStrProp(AElement, Info, AValue)
  else if Kind = tkInteger then
  begin
    if StrToIntDef(AValue, 0) = 0 then
    begin
      if Trim(AValue) <> '0' then
        ParseError(Format('"%s" is not a valid value for property "%s"',
          [AValue, AName]));
    end;
    SetOrdProp(AElement, Info, StrToIntDef(AValue, 0));
  end
  else if Kind in [tkEnumeration{$IFDEF FPC}, tkBool{$ENDIF}] then
  begin
    // 布尔接受 true/yes/on 与 false/no/off（原 SetDelphiProperty）
    if AnsiSameText(AValue, 'true') or AnsiSameText(AValue, 'yes') or
       AnsiSameText(AValue, 'on') then
      SetOrdProp(AElement, Info, 1)
    else if AnsiSameText(AValue, 'false') or AnsiSameText(AValue, 'no') or
            AnsiSameText(AValue, 'off') then
      SetOrdProp(AElement, Info, 0)
    else
    begin
      EnumVal := -1;
      for I := 0 to GetTypeData(Info^.PropType^)^.MaxValue do
      begin
        EnumName := GetEnumName(Info^.PropType^, I);
        if AnsiSameText(EnumName, AValue) then
        begin
          EnumVal := I;
          Break;
        end;
      end;
      if EnumVal < 0 then
        ParseError(Format('"%s" is not a valid value for property "%s"',
          [AValue, AName]));
      SetOrdProp(AElement, Info, EnumVal);
    end;
  end
  else if Kind = tkFloat then
    SetFloatProp(AElement, Info, StrToFloat(AValue))
  else
    ParseError(Format('"%s" is not a valid value for property "%s"',
      [AValue, AName]));
  Result := True;
end;

{ TScriptParser }

procedure TScriptParser.ParseProject(ADoc: TCnXMLDocument; AProject: TProject;
  const AScriptDir: string);
var
  Node: TCnXMLElement;
  Basedir: string;
begin
  FProject := AProject;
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
    AProject.BaseDir := ''
  else
    AProject.BaseDir := FProject.Expand(Basedir);
  AProject.StoreAttribute('basedir', Basedir);
  // 原 TProject.SetBaseDir 定义 'basedir' 属性
  AProject.SetProperty('basedir', AProject.GetBasePath, True);

  ConfigureElement(AProject, Node);
  ParseChildren(AProject, Node);
end;

procedure TScriptParser.ConfigureElement(AElement: TScriptElement;
  ANode: TCnXMLElement);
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
      [AParent.TagName, ANode.TagName]));
  Result := Cls.Create;
  Result.Parent := AParent;
  Result.Project := FProject;
  AParent.AddChild(Result);
end;

procedure TScriptParser.ParseChildren(AParent: TScriptElement; ANode: TCnXMLNode);
var
  I: Integer;
  Child: TCnXMLNode;
  Target: TTarget;
  Task: TScriptElement;
begin
  // CnXML 子节点含文本/注释节点 - 只处理元素节点
  for I := 0 to ANode.ChildCount - 1 do
  begin
    Child := ANode.Children[I];
    if Child.NodeType <> xntElement then
      Continue;
    if AnsiSameText(TCnXMLElement(Child).TagName, 'target') and
       (AParent = TScriptElement(FProject)) then
    begin
      Target := TTarget.Create;
      Target.Parent := AParent;
      Target.Project := FProject;
      FProject.RegisterTarget(Target);
      AParent.AddChild(Target);
      ConfigureElement(Target, TCnXMLElement(Child));
      ParseChildren(Target, Child);
    end
    else
    begin
      Task := CreateElement(TCnXMLElement(Child), AParent);
      ConfigureElement(Task, TCnXMLElement(Child));
      // property 元素立即生效（按文档顺序），模拟原版 configure 顺序，
      // 后续属性的展开依赖先前的 property 定义
      // 
      if (Task is TPropertyElement) and Task.Enabled then
        TPropertyElement(Task).Execute;
      ParseChildren(Task, Child);
    end;
  end;
end;

procedure TScriptParser.SetAttribute(AElement: TScriptElement;
  const AName, AValue: string);
var
  Expanded: string;
begin
  // 记录属性是否出现供 HasAttribute 使用（存原始值，同原 SetAttribute）
  // 
  AElement.StoreAttribute(AName, AValue);

  // 解析器特例：if/ifdef/unless/ifndef 存原样（由 Enabled 运行期求值），
  // name/description/default/basedir 在此处展开，对齐原版 configure 期
  // 对所有属性的求值
  if AnsiSameText(AName, 'name') then
    AElement.Name := FProject.Expand(AValue)
  else if AnsiSameText(AName, 'if') then
    AElement.IfCondition := AValue
  else if AnsiSameText(AName, 'ifdef') then
    AElement.IfDefCondition := AValue
  else if AnsiSameText(AName, 'unless') then
    AElement.UnlessCondition := AValue
  else if AnsiSameText(AName, 'ifndef') then
    AElement.IfNotCondition := AValue
  else if AnsiSameText(AName, 'id') then
  begin
    // 元素 id - 上面已记录，不支持 refid（同原版 SetUp）
  end
  else if AnsiSameText(AName, 'description') then
    AElement.Description := FProject.Expand(AValue)
  else if (AElement = TScriptElement(FProject)) and AnsiSameText(AName, 'default') then
    FProject.DefaultTarget := FProject.Expand(AValue)
  else if AnsiSameText(AName, 'basedir') then
    AElement.BaseDir := FProject.Expand(AValue)
  else
  begin
    // 此处展开宏（原版 configure 期求值）；未定义的属性宏保留字面量，
    // 执行期再次解析
    Expanded := FProject.Expand(AValue);
    if not AElement.HandleSpecialAttribute(AName, Expanded) then
    begin
      if not SetPropByRTTI(AElement, AName, Expanded) then
        ParseError(Format('could not configure <%s>: %s not a property of this element',
          [AElement.TagName, AName]));
    end;
  end;
end;

end.
