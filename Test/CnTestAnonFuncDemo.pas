unit CnTestAnonFuncDemo;

{==============================================================================
 匿名函数显示测试用例：CnProcList 过程列表窗口 + 编辑器工具栏函数下拉

 测试方法：
   1. 在 Delphi 中直接打开本单元即可（无需加入工程，打开后即被解析）；
   2. 打开 CnPack 的"过程列表"窗口，按下"显示匿名函数"按钮，查看【列表】标注；
   3. 将光标移入各匿名函数体内（注释行即可），观察编辑器工具栏右侧函数下拉
      的【下拉】标注；左侧类名下拉应显示 TAnonTestClass。

 预期说明：
   - 匿名函数条目显示为 父方法.赋值目标 或 父方法.<anonymous>（回调参数无目标）；
   - 匿名中匿名的内层：父链层层上溯，只显示最近的命名父方法与最内层目标；
   - 嵌套命名过程内的匿名：父链为最近一层命名过程（InnerProc.H）；
   - 数组元素赋值：下拉显示带下标 FHandlers[0]，列表显示不带下标 FHandlers；
   - implementation 区两处同行 class sealed 用于验证 IsClass 误判的漂移修复：
     TSealedFixture.Bar 应正常列出，其声明处成员 Bar 不应被误列，
     TestLocalSealedType 中的匿名父链不应丢失；
   - 过程类型声明 TIntCallback/TIntFunc/TIntAddFunc 在开启显示匿名时会以
     <anonymous> 条目出现在列表中（专家包既有行为，关闭"显示匿名函数"即隐藏）。
==============================================================================}

interface

uses
  System.SysUtils, System.Classes;

type
  // 过程类型声明放在接口区，避免在列表中产生既有的 <anonymous> 条目
  TIntCallback = procedure(AValue: Integer);
  TIntFunc = function: Integer;
  TIntAddFunc = function(A, B: Integer): Integer;

  TAnonTestClass = class(TComponent)
  public
    procedure DoSimpleWork;
    procedure TestAssignSameLine;
    procedure TestAssignNextLine;
    procedure TestAssignDottedChain;
    procedure TestAssignArrayElement;
    procedure TestCallbackParameter;
    procedure TestInlineVar;
    procedure TestAnonFunction;
    procedure TestNestedAnonymous;
    procedure TestNestedProcParent;
    procedure TestLocalSealedType;
    procedure TestBaseline;
    function GetHandler: TProc;
  end;

implementation

var
  GInitHandler: TProc;

// implementation 区 type 块：同行 class sealed 为词法器 IsClass 误判形态。
// 修复后 TSealedFixture 的成员 Bar 不应被误列为元素，后续方法匿名父链不受影响。
type
  TSealedFixture = class sealed
  public
    FValue: Integer;
    procedure Bar;
  end;

  THandlerOwner = class(TComponent)
  private
    FHandler: TProc;
  public
    property Handler: TProc read FHandler write FHandler;
  end;

procedure TSealedFixture.Bar;
begin
  // 【列表】TSealedFixture.Bar（命名方法，正常显示）
end;

procedure RunWithCallback(ACallback: TProc);
begin
  if Assigned(ACallback) then
    ACallback();
end;

procedure TAnonTestClass.DoSimpleWork;
begin
  // 空操作
end;

procedure TAnonTestClass.TestAssignSameLine;
var
  FSameLine: TProc;
begin
  // 【列表】TAnonTestClass.TestAssignSameLine.FSameLine
  FSameLine := procedure
  begin
    // 【下拉】TAnonTestClass.TestAssignSameLine.FSameLine
    DoSimpleWork;
  end;
end;

procedure TAnonTestClass.TestAssignNextLine;
var
  FNextLine: TIntCallback;
begin
  // := 与目标换行分隔（对应 issue 截图场景）
  // 【列表】TAnonTestClass.TestAssignNextLine.FNextLine
  FNextLine :=
    procedure(AValue: Integer)
    begin
      // 【下拉】TAnonTestClass.TestAssignNextLine.FNextLine
      DoSimpleWork;
    end;
  FNextLine(1);
end;

procedure TAnonTestClass.TestAssignDottedChain;
var
  FOwner: THandlerOwner;
begin
  // 点链目标 Obj.Prop :=
  // 【列表】TAnonTestClass.TestAssignDottedChain.FOwner.Handler
  FOwner := THandlerOwner.Create(nil);
  FOwner.Handler := procedure
  begin
    // 【下拉】TAnonTestClass.TestAssignDottedChain.FOwner.Handler
    DoSimpleWork;
  end;
end;

procedure TAnonTestClass.TestAssignArrayElement;
var
  FHandlers: array[0..1] of TProc;
begin
  // 数组元素目标：列表不带下标，下拉带下标
  // 【列表】TAnonTestClass.TestAssignArrayElement.FHandlers
  try
    FHandlers[0] := procedure
    begin
      // 【下拉】TAnonTestClass.TestAssignArrayElement.FHandlers[0]
      DoSimpleWork;
    end;
  finally
    DoSimpleWork;
  end;
end;

procedure TAnonTestClass.TestCallbackParameter;
begin
  // 匿名函数作为回调参数传入（无赋值目标）
  // 【列表】TAnonTestClass.TestCallbackParameter.<anonymous>
  RunWithCallback(
    procedure
    begin
      // 【下拉】TAnonTestClass.TestCallbackParameter.<anonymous>
      DoSimpleWork;
    end);
end;

procedure TAnonTestClass.TestInlineVar;
begin
  // 内联变量初始化：冒号后的类型名 TProc 不应被误当作目标
  // 【列表】TAnonTestClass.TestInlineVar.LProc
  var LProc: TProc := procedure
  begin
    // 【下拉】TAnonTestClass.TestInlineVar.LProc
    DoSimpleWork;
  end;
  if Assigned(LProc) then
    LProc();
end;

procedure TAnonTestClass.TestAnonFunction;
var
  FFunc: TIntFunc;
  FAdd: TIntAddFunc;
begin
  // 无参数匿名函数（function 后直接跟返回类型冒号）
  // 【列表】TAnonTestClass.TestAnonFunction.FFunc
  FFunc := function: Integer
  begin
    // 【下拉】TAnonTestClass.TestAnonFunction.FFunc
    Result := 42;
  end;

  // 带参数与返回值的匿名函数
  // 【列表】TAnonTestClass.TestAnonFunction.FAdd
  FAdd := function(A, B: Integer): Integer
  begin
    // 【下拉】TAnonTestClass.TestAnonFunction.FAdd
    Result := A + B;
  end;

  if (FFunc() = 42) and (FAdd(1, 2) = 3) then
    DoSimpleWork;
end;

procedure TAnonTestClass.TestNestedAnonymous;
var
  FOuter: TProc;
  FInner: TProc;
begin
  // 匿名中匿名：内层按需求层层上溯，只显示最近的命名父方法与最内层目标
  // 【列表】TAnonTestClass.TestNestedAnonymous.FOuter
  // 【列表】TAnonTestClass.TestNestedAnonymous.FInner
  FOuter := procedure
  begin
    // 【下拉】光标在 FOuter 体内: TAnonTestClass.TestNestedAnonymous.FOuter
    FInner := procedure
    begin
      // 【下拉】光标在 FInner 体内: TAnonTestClass.TestNestedAnonymous.FInner
      DoSimpleWork;
    end;
    DoSimpleWork;
  end;
end;

procedure TAnonTestClass.TestNestedProcParent;
  // 嵌套命名过程内的匿名：父链为最近一层命名过程（不含外层方法与类名前缀）
  procedure InnerProc;
  var
    H: TProc;
  begin
    // 【列表】InnerProc.H
    H := procedure
    begin
      // 【下拉】InnerProc.H
      DoSimpleWork;
    end;
  end;
begin
  InnerProc;
end;

procedure TAnonTestClass.TestLocalSealedType;
type
  // 方法体内局部 type 区 + 同行 class sealed（IsClass 误判 + 层次统计漂移修复验证）
  TLocalSealed = class sealed
  public
    FTag: Integer;
  end;
var
  Handler: TProc;
begin
  // 修复前此处匿名父链会因漂移丢失，修复后应正常：
  // 【列表】TAnonTestClass.TestLocalSealedType.Handler
  Handler := procedure
  begin
    // 【下拉】TAnonTestClass.TestLocalSealedType.Handler
    DoSimpleWork;
  end;
end;

procedure TAnonTestClass.TestBaseline;
var
  I: Integer;
begin
  // 基线：无匿名函数，列表只应有 TestBaseline 自身
  for I := 0 to 9 do
    DoSimpleWork;
end;

function TAnonTestClass.GetHandler: TProc;
begin
  // 赋值给函数结果 Result :=
  // 【列表】TAnonTestClass.GetHandler.Result
  Result := procedure
  begin
    // 【下拉】TAnonTestClass.GetHandler.Result
    DoSimpleWork;
  end;
end;

initialization
  // initialization 区顶层匿名函数：无命名父方法，仅显示赋值目标
  // 【列表】GInitHandler
  GInitHandler := procedure
  begin
    // 【下拉】GInitHandler（光标停在空体内此行即可）
  end;

end.
