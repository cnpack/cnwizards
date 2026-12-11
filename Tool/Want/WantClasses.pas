{ WANT - A Build Management tool.
  WantClasses.pas - 核心模型与引擎。

  复刻原版 want-0.3.3 的 WantClasses.pas 语义：
  - TScriptElement / TTask / TTarget / TProject 元素树，属性以
    name=value 记录（支持 HasAttribute 判断）；
  - 属性存储：先到先得（overwrite=false 时默认不覆盖），空值存 #0
    占位（属性存在但视为"未定义"）；
  - 宏展开 Evaluate() 支持五种宏：环境变量宏、属性宏、表达式宏、
    INI 宏（问号开头，带竖线默认值）与路径宏（@ 开头）；
    未定义的属性宏保留字面量，留待执行期再展开（原版的双重求值）；
  - 条件属性 if/ifdef/unless/ifndef 按属性表判断（已定义且非空）；
    与原 exe 二进制一致，不支持 env. 前缀；
  - TagName 按类名合成（用于 [task] 前缀与日志消息）；
  - BasePath 链：元素 basedir 逐级拼接在所有者 BasePath 之上；
    TProject 的 BasePath = RootPath + basedir 属性；
  - TaskFailure 先以警告级别记录消息再抛出（原版行为：失败消息
    出现在 BUILD FAILED 之前）。

  Copyright (c) 2001-2003 Juancarlo Anez (原 WANT, LGPL)。
  本实现按 LGPL 重新编写。 }

{$I Want.inc}
unit WantClasses;

interface

uses
  SysUtils, Classes, TypInfo, IniFiles, WildPaths, WantUtils;

const
  AntBuildFileName = 'build.xml';

  WANT_VERSION = '1.0.0.0';

type
  TLogLevel = (
    vlErrors,    // 0 - 仅错误
    vlWarnings,  // 1 - 警告及以上
    vlNormal,    // 2 - 常规消息
    vlVerbose,   // 3 - 详细（-verbose）
    vlDebug      // 4 - 调试（-debug）
  );

const
  vlVeryQuiet = vlErrors;
  vlQuiet     = vlWarnings;

type
  TScriptElement = class;
  TProject = class;
  TTarget = class;

  EWantException   = class(Exception);
  EWantError       = class(EWantException);
  EWantParseError  = class(EWantError);
  ETargetException = class(EWantException);
  ENoDefaultTargetError     = class(ETargetException);
  ETargetNotFoundException  = class(ETargetException);
  ECircularTargetDependency = class(ETargetException);
  ETaskException = class(EWantException);
  ETaskError     = class(ETaskException);
  ETaskFailure   = class(ETaskException);

  { 构建监听器接口（原 TBuildListener） }
  TBuildListener = class
  protected
    FLevel: TLogLevel;
  public
    constructor Create;
    procedure Log(Level: TLogLevel; Msg: string = ''); virtual;
    procedure BuildFileLoaded(AProject: TProject; FileName: string); virtual;
    procedure BuildStarted; virtual;
    procedure BuildFinished; virtual;
    procedure BuildFailed(AProject: TProject; Msg: string = ''); virtual;
    procedure ProjectStarted(AProject: TProject); virtual;
    procedure ProjectFinished(AProject: TProject); virtual;
    procedure TargetStarted(ATarget: TTarget); virtual;
    procedure TargetFinished(ATarget: TTarget); virtual;
    procedure TaskStarted(ATask: TScriptElement); virtual;
    procedure TaskFinished(ATask: TScriptElement); virtual;
    procedure TaskFailed(ATask: TScriptElement; Msg: string); virtual;
    property Level: TLogLevel read FLevel write FLevel;
  end;

  {$M+}
  TScriptElement = class(TPersistent)
  private
    FName: string;
    FParent: TScriptElement;
    FProject: TProject;
    FChildren: TList;
    FAttributes: TStringList;  // 属性原始记录 'name=value'
  protected
    FDescription: string;
    FIfCondition: string;      // if / ifdef 条件
    FIfDefCondition: string;
    FUnlessCondition: string;  // unless / ifndef 条件
    FIfNotCondition: string;
    FBaseDir: string;          // basedir 属性原始值（want 路径）
    // 宏展开取值辅助（原 TScriptElement.Evaluate）
    function EnvironmentValue(Name: string): string;
    function PropertyValue(Name: string): string;
    function ExpressionValue(Expre: string): string;
    function INIValue(Expre: string): string;
    function PathValue(Expre: string): string;
  public
    constructor Create; virtual;
    destructor Destroy; override;
    procedure AddChild(AElement: TScriptElement);
    function GetChild(AIndex: Integer): TScriptElement;
    function GetChildCount: Integer;
    function GetProject: TProject;
    // 记录属性是否出现及原始值（原 SetAttribute）
    procedure StoreAttribute(const AName, AValue: string);
    function GetAttribute(const AName: string): string;
    function HasAttribute(const AName: string): Boolean;
    // 条件判断：先展开再查 PropertyDefined（原版语义）
    function Enabled: Boolean;
    // 运行入口：禁用时记日志跳过，否则 Execute
    procedure Run; virtual;
    procedure Execute; virtual;
    // 任务对 RTTI 无法表达的属性名的处理钩子（'file'、'property'）
    function HandleSpecialAttribute(const AName, AValue: string): Boolean; virtual;
    // 日志（原 Log 各重载合并为 级别+消息）
    procedure Log(const AMsg: string; ALevel: TLogLevel = vlNormal);
    procedure LogWarning(const AMsg: string);
    procedure LogError(const AMsg: string);
    // 错误辅助（原 TTask.TaskFailure / TaskError）
    procedure TaskFailure(const AMsg: string);
    procedure TaskError(const AMsg: string);
    // 路径
    function GetBasePath: string; virtual;
    function ToAbsolutePath(const APath: string): string;
    function ToRelativePath(const APath: string; const ABase: string = ''): string;
    function ToSystemPath(const APath: string): string;
    function ToWantPath(const ASystemPath: string): string;
    // 检查破坏性操作的目标在基准路径之内（原版）
    procedure AboutToScratchPath(const APath: string);
    // 前缀/消息用的标签名（按类名合成）
    class function TagName: string; virtual;
    property Name: string read FName write FName;
    property Parent: TScriptElement read FParent write FParent;
    property Project: TProject read GetProject write FProject;
    // basedir 属性原始值（want 路径），经基路径链解析
    property BaseDir: string read FBaseDir write FBaseDir;
    // 条件属性原始值（运行期求值）
    property IfCondition: string read FIfCondition write FIfCondition;
    property IfDefCondition: string read FIfDefCondition write FIfDefCondition;
    property UnlessCondition: string read FUnlessCondition write FUnlessCondition;
    property IfNotCondition: string read FIfNotCondition write FIfNotCondition;
    property ChildCount: Integer read GetChildCount;
    property Child[AIndex: Integer]: TScriptElement read GetChild;
    property Children: TList read FChildren;
    property Attributes: TStringList read FAttributes;
  published
    // published 使 description 等属性可经 RTTI 由解析器赋值
    property Description: string read FDescription write FDescription;
  end;
  {$M-}

  TTask = class(TScriptElement)
  public
    procedure Execute; override;
  end;

  TTarget = class(TScriptElement)
  private
    FDepends: string;
    FForEach: string;
    FTargetProperty: string;
  public
    constructor Create; override;
    procedure Execute; override;
  published
    property Depends: string read FDepends write FDepends;
    property ForEach: string read FForEach write FForEach;
    property _Property: string read FTargetProperty write FTargetProperty;
  end;

  TElementClass = class of TScriptElement;

  TExpandFunc = function(AName: string): string of object;

  TElementRec = class
  public
    Name: string;
    Cls: TElementClass;
    Parents: TList; // 保存 TClass
    destructor Destroy; override;
  end;

  TProject = class(TScriptElement)
  private
    FProperties: TStringList;   // 'name=value'（值可能含 #0 占位）
    FTargets: TList;
    FExecuted: TStringList;
    FStack: TStringList;
    FListener: TBuildListener;
    FRootPath: string;          // 构建文件所在目录
    FRootPathSet: Boolean;
    FDefaultTarget: string;
  public
    constructor Create; override;
    destructor Destroy; override;
    // 原版语义：先到先得除非 overwrite；空值存为 #0
    procedure SetProperty(const AName, AValue: string;
      AOverwrite: Boolean = False);
    function GetProperty(const AName: string): string;
    function PropertyValue(AName: string): string;
    function PropertyDefined(const AName: string): Boolean;
    function Expand(const AText: string; ADepth: Integer = 0): string;
    function ResolvePath(const APath: string; const ABase: string = ''): string;
    procedure RegisterTarget(ATarget: TTarget);
    function TargetByName(const AName: string): TTarget;
    procedure RunTarget(const AName: string);
    procedure ClearRunState;
    function GetBasePath: string; override;
    property Properties: TStringList read FProperties;
    property Targets: TList read FTargets;
    property Elements: TList read FChildren;
    property Listener: TBuildListener read FListener write FListener;
    property RootPath: string read FRootPath write FRootPath;
    property ScriptDir: string read FRootPath;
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

constructor TBuildListener.Create;
begin
  inherited Create;
  FLevel := vlNormal;
end;

procedure TBuildListener.Log(Level: TLogLevel; Msg: string);
begin
end;

procedure TBuildListener.BuildFileLoaded(AProject: TProject; FileName: string);
begin
end;

procedure TBuildListener.BuildStarted;
begin
end;

procedure TBuildListener.BuildFinished;
begin
end;

procedure TBuildListener.BuildFailed(AProject: TProject; Msg: string);
begin
end;

procedure TBuildListener.ProjectStarted(AProject: TProject);
begin
end;

procedure TBuildListener.ProjectFinished(AProject: TProject);
begin
end;

procedure TBuildListener.TargetStarted(ATarget: TTarget);
begin
end;

procedure TBuildListener.TargetFinished(ATarget: TTarget);
begin
end;

procedure TBuildListener.TaskStarted(ATask: TScriptElement);
begin
end;

procedure TBuildListener.TaskFinished(ATask: TScriptElement);
begin
end;

procedure TBuildListener.TaskFailed(ATask: TScriptElement; Msg: string);
begin
end;

{ TScriptElement }

constructor TScriptElement.Create;
begin
  inherited Create;
  FChildren := TList.Create;
  FAttributes := TStringList.Create;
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
  FAttributes.Free;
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

function TScriptElement.GetProject: TProject;
begin
  if Self is TProject then
    Result := TProject(Self)
  else
    Result := FProject;
end;

procedure TScriptElement.StoreAttribute(const AName, AValue: string);
begin
  if AValue <> '' then
    FAttributes.Values[AName] := AValue
  else
    FAttributes.Add(AName + '=');
end;

function TScriptElement.GetAttribute(const AName: string): string;
begin
  Result := FAttributes.Values[AName];
end;

function TScriptElement.HasAttribute(const AName: string): Boolean;
begin
  Result := FAttributes.IndexOfName(AName) >= 0;
end;

class function TScriptElement.TagName: string;
begin
  // 按类名合成：去掉开头的 T 与结尾的
  // Element / Task 一类后缀（同原版）
  Result := ClassName;
  if Copy(Result, 1, 1) = 'T' then
    Delete(Result, 1, 1);
  if Copy(Result, Length(Result) - Length('Element') + 1, MaxInt) = 'Element' then
    SetLength(Result, Length(Result) - Length('Element'));
  if Copy(Result, Length(Result) - Length('Task') + 1, MaxInt) = 'Task' then
    SetLength(Result, Length(Result) - Length('Task'));
  Result := AnsiLowerCase(Result);
end;

function TScriptElement.Enabled: Boolean;
var
  PropName: string;
begin
  Result := True;
  // 原版：if 回退到 ifdef，unless 回退到 ifndef
  PropName := FIfCondition;
  if PropName = '' then
    PropName := FIfDefCondition;
  PropName := Project.Expand(PropName);
  if (PropName <> '') and not Project.PropertyDefined(PropName) then
  begin
    Log(Format('disabling <%s> because "%s" not defined', [TagName, PropName]), vlDebug);
    Result := False;
    Exit;
  end;
  PropName := FUnlessCondition;
  if PropName = '' then
    PropName := FIfNotCondition;
  PropName := Project.Expand(PropName);
  if (PropName <> '') and Project.PropertyDefined(PropName) then
  begin
    Log(Format('skipping <%s> because "%s" defined', [TagName, PropName]), vlDebug);
    Result := False;
  end;
end;

procedure TScriptElement.Run;
begin
  if not Enabled then
    Exit;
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
    FProject.Listener.Log(ALevel, AMsg);
end;

procedure TScriptElement.LogWarning(const AMsg: string);
begin
  Log(AMsg, vlWarnings);
end;

procedure TScriptElement.LogError(const AMsg: string);
begin
  Log(AMsg, vlErrors);
end;

procedure TScriptElement.TaskFailure(const AMsg: string);
begin
  // 原 TTask.TaskFailure：先按警告记录再抛出
  LogWarning(AMsg);
  raise ETaskFailure.Create(AMsg);
end;

procedure TScriptElement.TaskError(const AMsg: string);
begin
  LogError(AMsg);
  raise ETaskError.Create(AMsg);
end;

function TScriptElement.GetBasePath: string;
begin
  // basedir 拼接在所有者的 BasePath 之上
  Result := FBaseDir;
  if FParent <> nil then
    Result := ConcatPaths(FParent.GetBasePath, Result)
  else if FProject <> nil then
    Result := ConcatPaths(FProject.GetBasePath, Result);
end;

function TScriptElement.ToAbsolutePath(const APath: string): string;
begin
  Result := MakeAbsolutePath(GetBasePath, APath);
end;

function TScriptElement.ToRelativePath(const APath: string;
  const ABase: string): string;
begin
  if ABase = '' then
    Result := RelativePath(GetBasePath, APath)
  else
    Result := RelativePath(ABase, APath);
end;

function TScriptElement.ToSystemPath(const APath: string): string;
begin
  Result := PathToSystem(MakeAbsolutePath(GetBasePath, APath));
end;

function TScriptElement.ToWantPath(const ASystemPath: string): string;
begin
  Result := PathToUniversal(ASystemPath);
end;

procedure TScriptElement.AboutToScratchPath(const APath: string);
var
  Base, Full: string;
begin
  // 拒绝对元素基准路径之外的破坏性操作
  Base := AnsiLowerCase(MakeAbsolutePath(GetBasePath, ''));
  Full := AnsiLowerCase(MakeAbsolutePath(GetBasePath, APath));
  if PathExists(Full) and (AnsiPos(Base, Full) <> 1) then
    TaskError(Format('Will not scratch %s outside of %s',
      [ToSystemPath(APath), ToSystemPath('')]));
end;

{ 数值表达式求值（替代 JALExpressions.evaluate）：
  + - * / div mod、一元负号与括号；“/” 为浮点除法；
  解析失败时同原版抛出 EWantError }
function EvalWantExpression(const AExpr: string): Extended;

  function SkipSpaces(const S: string; P: Integer): Integer;
  begin
    while (P <= Length(S)) and (S[P] = ' ') do
      Inc(P);
    Result := P;
  end;

  function EvalExpr(const S: string; var P: Integer): Extended; forward;

  function EvalAtom(const S: string; var P: Integer): Extended;
  var
    Start: Integer;
  begin
    P := SkipSpaces(S, P);
    if P > Length(S) then
      raise EWantError.Create('unexpected end of expression');
    if S[P] = '(' then
    begin
      Inc(P);
      Result := EvalExpr(S, P);
      P := SkipSpaces(S, P);
      if (P > Length(S)) or (S[P] <> ')') then
        raise EWantError.Create('missing ")" in expression');
      Inc(P);
      Exit;
    end;
    if S[P] = '-' then
    begin
      Inc(P);
      Result := -EvalAtom(S, P);
      Exit;
    end;
    if S[P] = '+' then
    begin
      Inc(P);
      Result := EvalAtom(S, P);
      Exit;
    end;
    // 数字字面量
    Start := P;
    while (P <= Length(S)) and
          (((S[P] >= '0') and (S[P] <= '9')) or (S[P] = '.')) do
      Inc(P);
    if P = Start then
      raise EWantError.Create('number expected in expression');
    Result := StrToFloat(Copy(S, Start, P - Start));
  end;

  function EvalTerm(const S: string; var P: Integer): Extended;
  var
    Op: Char;
    Right: Extended;
  begin
    Result := EvalAtom(S, P);
    P := SkipSpaces(S, P);
    while (P <= Length(S)) and (S[P] in ['*', '/']) or
          ((P + 2 <= Length(S)) and
           ((Copy(S, P, 3) = 'div') or (Copy(S, P, 3) = 'mod'))) do
    begin
      if (Copy(S, P, 3) = 'div') or (Copy(S, P, 3) = 'mod') then
      begin
        Op := S[P];
        Inc(P, 3);
        Right := EvalAtom(S, P);
        if Op = 'd' then
        begin
          if Right = 0 then
            raise EWantError.Create('division by zero');
          Result := Trunc(Result) div Trunc(Right);
        end
        else
        begin
          if Right = 0 then
            raise EWantError.Create('division by zero');
          Result := Trunc(Result) mod Trunc(Right);
        end;
      end
      else
      begin
        Op := S[P];
        Inc(P);
        Right := EvalAtom(S, P);
        if Op = '*' then
          Result := Result * Right
        else
        begin
          if Right = 0 then
            raise EWantError.Create('division by zero');
          Result := Result / Right;
        end;
      end;
      P := SkipSpaces(S, P);
    end;
  end;

  function EvalExpr(const S: string; var P: Integer): Extended;
  var
    Op: Char;
    Right: Extended;
  begin
    Result := EvalTerm(S, P);
    P := SkipSpaces(S, P);
    while (P <= Length(S)) and (S[P] in ['+', '-']) do
    begin
      Op := S[P];
      Inc(P);
      Right := EvalTerm(S, P);
      if Op = '+' then
        Result := Result + Right
      else
        Result := Result - Right;
      P := SkipSpaces(S, P);
    end;
  end;

var
  P: Integer;
begin
  P := 1;
  Result := EvalExpr(AExpr, P);
  P := SkipSpaces(AExpr, P);
  if P <= Length(AExpr) then
    raise EWantError.Create('unexpected characters in expression');
end;

function TScriptElement.INIValue(Expre: string): string;

  function StrExtractAfter(const APat: string; var AVal: string): string;
  var
    I: Integer;
  begin
    Result := '';
    I := StrLastPos(APat, AVal);
    if I > 0 then
    begin
      Result := Copy(AVal, I + Length(APat), MaxInt);
      Delete(AVal, I, Length(AVal));
    end;
  end;

var
  FileName, Section, Key, Def: string;
begin
  // 提取顺序：|默认值、:键、:节 - 取最后一个分隔符，
  // 含 ':' 的文件名（盘符）因此得以保留
  Def := StrExtractAfter('|', Expre);
  Key := StrExtractAfter(':', Expre);
  Section := StrExtractAfter(':', Expre);
  FileName := ToAbsolutePath(Expre);

  if not PathExists(FileName) or (Section = '') or (Key = '') then
    Result := Def
  else
  begin
    Result := IniReadString(ToSystemPath(FileName), Section, Key);
    if Result = IniMissingSentinel then
      Result := Def;
  end;
end;

function TScriptElement.PathValue(Expre: string): string;
begin
  Result := ToSystemPath(Expre);
end;

{ 宏展开取值辅助 }

function TScriptElement.EnvironmentValue(Name: string): string;
begin
  Result := GetEnvVarExpand(Name);
end;

function TScriptElement.PropertyValue(Name: string): string;
begin
  if Name = '' then
    Result := ''
  else if Project <> nil then
    Result := Project.PropertyValue(Name)
  else
    Result := '${' + Name + '}';
end;

function TScriptElement.ExpressionValue(Expre: string): string;
begin
  try
    Result := FloatToStr(EvalWantExpression(Expre));
  except
    Result := '#error!';
  end;
end;

{ TTask }

procedure TTask.Execute;
begin
  if Description <> '' then
    Log(Description);
end;

{ TTarget }

constructor TTarget.Create;
begin
  inherited Create;
  FTargetProperty := 'each'; // 原 TTarget.Create
end;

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
  FExecuted := TStringList.Create;
  FStack := TStringList.Create;
  FRootPath := GetCurrentDirStr;
  FRootPathSet := False;
end;

destructor TProject.Destroy;
begin
  FExecuted.Free;
  FStack.Free;
  FProperties.Free;
  FTargets.Free;
  inherited Destroy;
end;

procedure TProject.SetProperty(const AName, AValue: string;
  AOverwrite: Boolean);
var
  V: string;
begin
  if AName = '' then
    raise EWantError.Create('property name missing');
  V := AValue;
  if V = '' then
    V := #0; // 原版：空值存为 #0 占位
  if FProperties.IndexOfName(AName) < 0 then
    FProperties.Values[AName] := V
  else if AOverwrite then
    FProperties.Values[AName] := V;
end;

function TProject.GetProperty(const AName: string): string;
var
  V: string;
begin
  V := FProperties.Values[AName];
  // 去掉 #0 占位符
  if (Length(V) = 1) and (V[1] = #0) then
    V := '';
  Result := V;
end;

{ 原 TScriptElement.PropertyValue：已定义属性返回去尾部空白后的值，
  未定义的保持原样字面量 }
function TProject.PropertyValue(AName: string): string;
begin
  if FProperties.IndexOfName(AName) >= 0 then
    Result := TrimRight(GetProperty(AName))
  else
    Result := '${' + AName + '}';
end;

function TProject.PropertyDefined(const AName: string): Boolean;
begin
  Result := (FProperties.IndexOfName(AName) >= 0)
            and (Trim(FProperties.Values[AName]) <> '');
end;

function TProject.Expand(const AText: string; ADepth: Integer): string;

  function ExpandAt(AMacroStart: Integer; AVal: string;
    AExpansion: TExpandFunc): string;
  var
    MacroEnd: Integer;
    Content: string;
  begin
    Result := AVal;
    // 去掉 '<宏>{'，递归展开余下字符串
    Result := Copy(Result, 1, AMacroStart - 1) +
      Expand(Copy(Result, AMacroStart + 2, MaxInt), ADepth + 1);
    MacroEnd := StrSearch('}', Result, AMacroStart + 1);
    if MacroEnd > 0 then
    begin
      Content := Copy(Result, AMacroStart, MacroEnd - AMacroStart);
      Delete(Result, AMacroStart, 1 + Length(Content));
      Insert(AExpansion(Content), Result, AMacroStart);
    end;
  end;

var
  MacroStart: Integer;
begin
  if ADepth > 64 then
    raise EWantError.Create('macro expansion too deep (circular property?)');
  Result := AText;
  // 从第 2 个字符起找 '{'，按其前一个字符分派
  MacroStart := StrSearch('{', Result, 2) - 1;
  while MacroStart > 0 do
  begin
    case Result[MacroStart] of
      '%': Result := ExpandAt(MacroStart, Result, EnvironmentValue);
      '$': Result := ExpandAt(MacroStart, Result, PropertyValue);
      '=': Result := ExpandAt(MacroStart, Result, ExpressionValue);
      '?': Result := ExpandAt(MacroStart, Result, INIValue);
      '@': Result := ExpandAt(MacroStart, Result, PathValue);
    end;
    MacroStart := StrSearch('{', Result, MacroStart + 2) - 1;
  end;
end;

function TProject.ResolvePath(const APath: string; const ABase: string): string;
var
  Base: string;
begin
  if ABase = '' then
    Base := GetBasePath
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
    if TTarget(FTargets[I]).Name = AName then
    begin
      Result := TTarget(FTargets[I]);
      Exit;
    end;
  if Result = nil then
    raise ETargetNotFoundException.Create(Format('Target "%s" not found',
      [AName]));
end;

procedure TProject.ClearRunState;
begin
  FExecuted.Clear;
  FStack.Clear;
end;

function TProject.GetBasePath: string;
begin
  Result := ConcatPaths(FRootPath, FBaseDir);
end;

procedure TProject.RunTarget(const AName: string);
var
  Target: TTarget;
  Deps: TStringList;
  I: Integer;
begin
  if FExecuted.IndexOf(AName) >= 0 then
    Exit;
  Target := TargetByName(AName);
  // 原 BuildSchedule：禁用的目标连同其依赖一起跳过
  if not Target.Enabled then
  begin
    // 原版此处传 TagName（即 "target"），不是目标名
    Log(Format('Skipping disabled target "%s"', [Target.TagName]), vlVerbose);
    FExecuted.Add(AName);
    Exit;
  end;
  if FStack.IndexOf(AName) >= 0 then
    raise ECircularTargetDependency.Create(
      Format('circular dependency with target "%s"', [AName]));
  FStack.Add(AName);
  try
    Deps := Tokenize(Expand(Target.Depends), ',');
    try
      for I := 0 to Deps.Count - 1 do
        if Deps[I] <> '' then
          RunTarget(Deps[I]);
    finally
      Deps.Free;
    end;
    if FExecuted.IndexOf(AName) >= 0 then
      Exit;
    FExecuted.Add(AName);
    if Listener <> nil then
      Listener.TargetStarted(Target);
    Target.Run;
    if Listener <> nil then
      Listener.TargetFinished(Target);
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
      raise EWantError.Create(Format('element "%s" already registered', [AName]));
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
  // 从后向前扫描，使后注册的覆盖先注册的
  for I := ElementRegistry.Count - 1 downto 0 do
  begin
    Rec := TElementRec(ElementRegistry[I]);
    if AnsiSameText(Rec.Name, AName) then
    begin
      if AParent = nil then
      begin
        Result := Rec.Cls;
        Exit;
      end;
      for J := 0 to Rec.Parents.Count - 1 do
        if AParent.InheritsFrom(TClass(Rec.Parents[J])) then
        begin
          Result := Rec.Cls;
          Exit;
        end;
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
