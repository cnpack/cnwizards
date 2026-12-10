{ WANT - A Build Management tool.
  WantClasses.pas - 核心模型与引擎。

  复刻原 WantClasses.pas：
  - TScriptElement / TTask / TTarget / TProject 元素树；
  - 属性存储与展开（$(name) / %(env) / ?(file:Sec:Key)）；
  - 目标调度（depends、if/unless/ifdef/ifndef、循环依赖检测）；
  - 元素注册表（任务单元在 initialization 中注册元素名与允许的父元素）。

  Copyright (c) 2001-2003 Juancarlo Anez (原 WANT, LGPL)。
  本实现按 LGPL 重新编写。 }

{$I Want.inc}
unit WantClasses;

interface

uses
  SysUtils, Classes, TypInfo, WildPaths, WantUtils;

const
  WANT_VERSION = '1.0.0.0';

type
  TLogLevel = (
    vlErrors,    // 只输出错误
    vlWarnings,  // 警告及以上
    vlNormal,    // 常规信息
    vlVerbose,   // 详细信息（-verbose）
    vlDebug      // 调试信息（-debug）
  );

  EWantException = class(Exception);
  EWantError = class(EWantException);
  EWantParseError = class(EWantError);
  ETargetException = class(EWantError);
  ECircularTargetDependency = class(ETargetException);
  ENoDefaultTargetError = class(ETargetException);
  ETaskException = class(EWantException);
  ETaskError = class(ETaskException);
  ETaskFailure = class(ETaskException);

  TProject = class;

  { 构建监听器：输出与进度都经由监听器（原 BuildListeners.pas 的接口职责） }
  TBuildListener = class
  public
    procedure Log(const AMsg: string; ALevel: TLogLevel); virtual;
    procedure LogWarning(const AMsg: string); virtual;
    procedure LogError(const AMsg: string); virtual;
    procedure TargetStarted(AProject: TProject; const ATargetName: string); virtual;
    procedure TargetFinished(AProject: TProject; const ATargetName: string); virtual;
  end;

  {$M+}
  TScriptElement = class(TObject)
  private
    FName: string;
    FParent: TScriptElement;
    FProject: TProject;
    FChildren: TList;
  protected
    FDescription: string;
  public
    // 条件属性文本（解析器直接写入，public 便于访问）
    FIfCondition: string;      // if 属性
    FIfDefCondition: string;   // ifdef 属性
    FUnlessCondition: string;  // unless 属性
    FIfNotCondition: string;   // ifndef 属性
    function GetChild(AIndex: Integer): TScriptElement;
    function GetChildCount: Integer;
  public
    constructor Create; virtual;
    destructor Destroy; override;
    procedure AddChild(AElement: TScriptElement);
    // 条件判断：所有条件展开后以"非空"视为已定义（env.X 前缀检查环境变量）
    function Enabled: Boolean;
    // 条件不满足时输出原因并跳过；满足时执行
    procedure Run; virtual;
    procedure Execute; virtual;
    // 任务可拦截 RTTI 覆盖不了的属性名（如 'property'）
    function HandleSpecialAttribute(const AName, AValue: string): Boolean; virtual;
    procedure Log(const AMsg: string; ALevel: TLogLevel);
    procedure LogWarning(const AMsg: string);
    procedure LogError(const AMsg: string);
    property Name: string read FName write FName;
    property Parent: TScriptElement read FParent write FParent;
    property Project: TProject read FProject write FProject;
    property ChildCount: Integer read GetChildCount;
    property Child[AIndex: Integer]: TScriptElement read GetChild;
    property Children: TList read FChildren;
  published
    // published 使 description 等属性可经 RTTI 由解析器赋值
    property Description: string read FDescription write FDescription;
  end;
  {$M-}

  TTask = class(TScriptElement)
  public
    // 任务在此执行；需要先调用 Project.Expand 展开属性
    procedure Execute; override;
  end;

  TTarget = class(TScriptElement)
  private
    FDepends: string;
  public
    procedure Execute; override;
  published
    property Depends: string read FDepends write FDepends;
  end;

  { 元素注册表条目 }
  TElementClass = class of TScriptElement;

  TElementRec = class
  public
    Name: string;
    Cls: TElementClass;
    Parents: TList; // of TClass
    destructor Destroy; override;
  end;

  TProject = class(TScriptElement)
  private
    FProperties: TStringList;   // 'name=value' 行
    FTargets: TList;            // of TTarget（不拥有，统一由 FElements 释放）
    FElements: TList;           // 所有元素（拥有）
    FExecuted: TStringList;
    FStack: TStringList;
    FListener: TBuildListener;
    FBaseDir: string;           // 绝对路径
    FScriptDir: string;         // 脚本所在目录（绝对路径）
    FDefaultTarget: string;
  public
    constructor Create; override;
    destructor Destroy; override;
    procedure SetProperty(const AName, AValue: string);
    function GetProperty(const AName: string): string;
    function PropertyExists(const AName: string): Boolean;
    // 条件判断用的"已定义"：env.X 检查环境变量，其余检查属性且非空
    function IsDefined(const AName: string): Boolean;
    // 展开属性引用，Depth 用于循环引用检测
    function Expand(const AText: string; ADepth: Integer = 0): string;
    // 展开并解析为绝对路径（默认基于工程 basedir）
    function ResolvePath(const APath: string; const ABase: string = ''): string;
    procedure RegisterTarget(ATarget: TTarget);
    function TargetByName(const AName: string): TTarget;
    // 调度执行目标及其依赖（每个目标一次执行，检测循环依赖）
    procedure RunTarget(const AName: string);
    procedure ClearRunState;
    property Properties: TStringList read FProperties;
    property Targets: TList read FTargets;
    property Elements: TList read FElements;
    property Listener: TBuildListener read FListener write FListener;
    property BaseDir: string read FBaseDir write FBaseDir;
    property ScriptDir: string read FScriptDir write FScriptDir;
    property DefaultTarget: string read FDefaultTarget write FDefaultTarget;
  end;

{ 元素注册：AName 为脚本元素名；AParents 为允许的父元素类型 }
procedure RegisterElement(const AName: string; AClass: TElementClass;
  const AParents: array of TClass);
// 返回 nil 表示未注册（解析器负责报 Unknown element）
function FindElementClass(const AName: string; AParent: TClass): TElementClass;

implementation

var
  ElementRegistry: TList = nil;

{ TBuildListener }

procedure TBuildListener.Log(const AMsg: string; ALevel: TLogLevel);
begin
end;

procedure TBuildListener.LogWarning(const AMsg: string);
begin
end;

procedure TBuildListener.LogError(const AMsg: string);
begin
end;

procedure TBuildListener.TargetStarted(AProject: TProject; const ATargetName: string);
begin
end;

procedure TBuildListener.TargetFinished(AProject: TProject; const ATargetName: string);
begin
end;

{ TScriptElement }

constructor TScriptElement.Create;
begin
  inherited Create;
  FChildren := TList.Create;
end;

destructor TScriptElement.Destroy;
var
  I: Integer;
begin
  if FChildren <> nil then
  begin
    for I := 0 to FChildren.Count - 1 do
      TScriptElement(FChildren[I]).Free;
    FChildren.Free;
    FChildren := nil;
  end;
  inherited Destroy;
end;

procedure TScriptElement.AddChild(AElement: TScriptElement);
begin
  FChildren.Add(AElement);
end;

function TScriptElement.GetChild(AIndex: Integer): TScriptElement;
begin
  Result := TScriptElement(FChildren[AIndex]);
end;

function TScriptElement.GetChildCount: Integer;
begin
  Result := FChildren.Count;
end;

function TScriptElement.Enabled: Boolean;
begin
  Result := True;
  if Result and (FIfCondition <> '') then
    Result := Project.IsDefined(Project.Expand(FIfCondition));
  if Result and (FIfDefCondition <> '') then
    Result := Project.IsDefined(Project.Expand(FIfDefCondition));
  if Result and (FUnlessCondition <> '') then
    Result := not Project.IsDefined(Project.Expand(FUnlessCondition));
  if Result and (FIfNotCondition <> '') then
    Result := not Project.IsDefined(Project.Expand(FIfNotCondition));
end;

procedure TScriptElement.Run;
begin
  if not Enabled then
  begin
    if FIfCondition <> '' then
      Log(Format('disabling <%s> because "%s" not defined', [Name, FIfCondition]), vlVerbose)
    else if FIfDefCondition <> '' then
      Log(Format('disabling <%s> because "%s" not defined', [Name, FIfDefCondition]), vlVerbose)
    else if FUnlessCondition <> '' then
      Log(Format('skipping <%s> because "%s" defined', [Name, FUnlessCondition]), vlVerbose)
    else
      Log(Format('skipping <%s> because "%s" defined', [Name, FIfNotCondition]), vlVerbose);
    Exit;
  end;
  Execute;
end;

procedure TScriptElement.Execute;
begin
end;

function TScriptElement.HandleSpecialAttribute(const AName, AValue: string): Boolean;
begin
  Result := False;
end;

procedure TScriptElement.Log(const AMsg: string; ALevel: TLogLevel);
begin
  if (FProject <> nil) and (FProject.Listener <> nil) then
    FProject.Listener.Log(AMsg, ALevel);
end;

procedure TScriptElement.LogWarning(const AMsg: string);
begin
  if (FProject <> nil) and (FProject.Listener <> nil) then
    FProject.Listener.LogWarning(AMsg);
end;

procedure TScriptElement.LogError(const AMsg: string);
begin
  if (FProject <> nil) and (FProject.Listener <> nil) then
    FProject.Listener.LogError(AMsg);
end;

{ TTask }

procedure TTask.Execute;
begin
  // 空实现，具体任务覆盖
end;

{ TTarget }

procedure TTarget.Execute;
var
  I: Integer;
begin
  for I := 0 to ChildCount - 1 do
    Child[I].Run;
end;

{ TElementRec }

destructor TElementRec.Destroy;
begin
  Parents.Free;
  inherited Destroy;
end;

{ TProject }

constructor TProject.Create;
begin
  inherited Create;
  FProperties := TStringList.Create;
  FTargets := TList.Create;
  FElements := TList.Create;
  FExecuted := TStringList.Create;
  FStack := TStringList.Create;
end;

destructor TProject.Destroy;
begin
  // 注意：所有元素都挂在根（TProject 自身）的 Children 树上，
  // 由 TScriptElement.Destroy 统一释放，FElements/FTargets 仅是引用表
  FElements.Free;
  FTargets.Free;
  FExecuted.Free;
  FStack.Free;
  FProperties.Free;
  inherited Destroy;
end;

procedure TProject.SetProperty(const AName, AValue: string);
begin
  FProperties.Values[AName] := AValue;
  Log(Format('%s=%s', [AName, AValue]), vlDebug);
end;

function TProject.GetProperty(const AName: string): string;
begin
  Result := FProperties.Values[AName];
end;

function TProject.PropertyExists(const AName: string): Boolean;
begin
  Result := FProperties.IndexOfName(AName) >= 0;
end;

function TProject.IsDefined(const AName: string): Boolean;
begin
  // env.XXX 检查环境变量（CnPack 扩展用法 if="env.D2005"）
  if StrStartsText('env.', AName) then
    Result := GetEnvVar(Copy(AName, 5, MaxInt)) <> ''
  else
    Result := (GetProperty(AName) <> '');
end;

function TProject.Expand(const AText: string; ADepth: Integer): string;

  function FindMatchingBrace(const S: string; AOpen: Integer): Integer;
  var
    Depth, I: Integer;
  begin
    Depth := 1;
    Result := 0;
    for I := AOpen + 2 to Length(S) do
    begin
      if S[I] = '{' then
        Inc(Depth)
      else if S[I] = '}' then
      begin
        Dec(Depth);
        if Depth = 0 then
        begin
          Result := I;
          Exit;
        end;
      end;
    end;
  end;

var
  I, BraceEnd, ClosePos: Integer;
  Content, Name, Value, EnvName: string;
begin
  if ADepth > 32 then
    raise EWantError.Create(Format('属性展开深度过大，可能存在循环引用: "%s"', [AText]));
  Result := '';
  I := 1;
  while I <= Length(AText) do
  begin
    // ?{file:Section:Key} - CnPack 扩展的 INI 读取
    if (AText[I] = '?') and (I < Length(AText)) and (AText[I + 1] = '{') then
    begin
      BraceEnd := FindMatchingBrace(AText, I);
      if BraceEnd = 0 then
        raise EWantParseError.Create(Format('"?{" 缺少配对 "}": %s', [AText]));
      Content := Expand(Copy(AText, I + 2, BraceEnd - I - 2), ADepth + 1);
      Value := '';
      if Content <> '' then
      begin
        Name := Content; // file:Section:Key
        // 拆分 file:Section:Key（容错盘符 "C:\..."）
        ClosePos := Pos(':', Name);
        if (ClosePos = 2) and (Length(Name) >= 3) and (Name[3] = '\') then
          ClosePos := Pos(':', Copy(Name, 3, MaxInt)) + 2;
        if ClosePos > 0 then
        begin
          EnvName := Copy(Name, 1, ClosePos - 1); // 文件名
          Name := Copy(Name, ClosePos + 1, MaxInt);
          ClosePos := Pos(':', Name);
          if ClosePos > 0 then
          begin
            Value := IniReadString(ResolvePath(EnvName),
              Copy(Name, 1, ClosePos - 1), Copy(Name, ClosePos + 1, MaxInt));
            if Value = IniMissingSentinel then
              Value := '';
          end
          else
            LogWarning(Format('?{} 需要 file:Section:Key 形式: "%s"', [Content]));
        end
        else
          LogWarning(Format('?{} 需要 file:Section:Key 形式: "%s"', [Content]));
      end;
      Result := Result + Value;
      I := BraceEnd + 1;
    end
    // %{NAME} 或 %{env.NAME} - 环境变量（CnPack 扩展）
    else if (AText[I] = '%') and (I < Length(AText)) and (AText[I + 1] = '{') then
    begin
      BraceEnd := FindMatchingBrace(AText, I);
      if BraceEnd = 0 then
        raise EWantParseError.Create(Format('"%%{" 缺少配对 "}": %s', [AText]));
      EnvName := Expand(Copy(AText, I + 2, BraceEnd - I - 2), ADepth + 1);
      if StrStartsText('env.', EnvName) then
        EnvName := Copy(EnvName, 5, MaxInt);
      Result := Result + GetEnvVar(EnvName);
      I := BraceEnd + 1;
    end
    // $(name) - 工程属性
    else if (AText[I] = '$') and (I < Length(AText)) and (AText[I + 1] = '{') then
    begin
      BraceEnd := FindMatchingBrace(AText, I);
      if BraceEnd = 0 then
        raise EWantParseError.Create(Format('"${" 缺少配对 "}": %s', [AText]));
      Name := Expand(Copy(AText, I + 2, BraceEnd - I - 2), ADepth + 1);
      Value := GetProperty(Name);
      if Value <> '' then
        Value := Expand(Value, ADepth + 1);
      Result := Result + Value;
      I := BraceEnd + 1;
    end
    else
    begin
      Result := Result + AText[I];
      Inc(I);
    end;
  end;
end;

function TProject.ResolvePath(const APath: string; const ABase: string): string;
var
  Base: string;
begin
  if ABase = '' then
    Base := FBaseDir
  else
    Base := ABase;
  Result := MakeAbsolutePath(Expand(Base), Expand(APath));
end;

procedure TProject.RegisterTarget(ATarget: TTarget);
begin
  FTargets.Add(ATarget);
end;

function TProject.TargetByName(const AName: string): TTarget;
var
  I: Integer;
begin
  Result := nil;
  for I := 0 to FTargets.Count - 1 do
    if AnsiSameText(TTarget(FTargets[I]).Name, AName) then
    begin
      Result := TTarget(FTargets[I]);
      Exit;
    end;
end;

procedure TProject.ClearRunState;
begin
  FExecuted.Clear;
  FStack.Clear;
end;

procedure TProject.RunTarget(const AName: string);
var
  Target: TTarget;
  Deps: TStringList;
  I: Integer;
begin
  if FExecuted.IndexOf(AName) >= 0 then
    Exit;
  if FStack.IndexOf(AName) >= 0 then
    raise ECircularTargetDependency.Create(Format('circular dependency with target "%s"', [AName]));
  Target := TargetByName(AName);
  if Target = nil then
    raise ETargetException.Create(Format('Target "%s" not found', [AName]));

  FStack.Add(AName);
  try
    if not Target.Enabled then
    begin
      Log(Format('Skipping disabled target "%s"', [AName]), vlVerbose);
      FExecuted.Add(AName);
      Exit;
    end;
    // depends 属性支持 ${...} 展开（CnPack 扩展用法）
    Deps := Tokenize(Expand(Target.Depends), ',');
    try
      for I := 0 to Deps.Count - 1 do
        if Deps[I] <> '' then
          RunTarget(Deps[I]);
    finally
      Deps.Free;
    end;
    if not Target.Enabled then
      Exit;
    if Listener <> nil then
      Listener.TargetStarted(Self, AName);
    Target.Run;
    if Listener <> nil then
      Listener.TargetFinished(Self, AName);
    FExecuted.Add(AName);
  finally
    if FStack.Count > 0 then
      FStack.Delete(FStack.Count - 1);
  end;
end;

{ 元素注册表 }

procedure RegisterElement(const AName: string; AClass: TElementClass;
  const AParents: array of TClass);
var
  Rec: TElementRec;
  I: Integer;
begin
  if ElementRegistry = nil then
    ElementRegistry := TList.Create;
  for I := 0 to ElementRegistry.Count - 1 do
    if AnsiSameText(TElementRec(ElementRegistry[I]).Name, AName) then
      raise EWantError.Create(Format('元素 "%s" 重复注册', [AName]));
  Rec := TElementRec.Create;
  Rec.Name := AName;
  Rec.Cls := AClass;
  Rec.Parents := TList.Create;
  for I := Low(AParents) to High(AParents) do
    Rec.Parents.Add(TObject(AParents[I]));
  ElementRegistry.Add(Rec);
end;

function FindElementClass(const AName: string; AParent: TClass): TElementClass;
var
  I, J: Integer;
  Rec: TElementRec;
begin
  Result := nil;
  if ElementRegistry = nil then
    Exit;
  for I := 0 to ElementRegistry.Count - 1 do
  begin
    Rec := TElementRec(ElementRegistry[I]);
    if AnsiSameText(Rec.Name, AName) then
    begin
      for J := 0 to Rec.Parents.Count - 1 do
        if AParent.InheritsFrom(TClass(Rec.Parents[J])) then
        begin
          Result := Rec.Cls;
          Exit;
        end;
      // 名称匹配但父元素不允许：返回 nil，由解析器报 Unknown element
      Exit;
    end;
  end;
end;

initialization

finalization
  if ElementRegistry <> nil then
  begin
    while ElementRegistry.Count > 0 do
    begin
      TElementRec(ElementRegistry[0]).Free;
      ElementRegistry.Delete(0);
    end;
    ElementRegistry.Free;
    ElementRegistry := nil;
  end;
end.
