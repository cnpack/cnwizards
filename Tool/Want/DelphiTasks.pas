{ WANT - A Build Management tool.
  DelphiTasks.pas - Delphi 编译器与资源编译器任务
  （复刻原 DelphiTasks.pas + CnPack 的 exename 扩展）。

  元素：dcc / brcc，子元素：define / option / unitalias / usepackage /
  warning / unitpath / resourcepath / includepath / objectpath。

  复刻的原版行为：
  - 编译器经 versions 属性定位（注册表
    SOFTWARE\Borland\Delphi|C++Builder\<版本>\RootDir + ToolName），
    其次环境变量 delphi_version，再按默认 '10,9,8,7,6,5,4' 枚举；
    'c6' 形式的版本号选择 C++Builder 根；
  - CnPack 扩展：exename 属性直接指定工具路径；
  - 开关参数（-$D、-Q、-B 等）只在属性出现于 XML 时生成
    （HasAttribute 门控），并采用原版默认值；
    console -> -CC/-CG；map -> -GS/-GP/-GD；
  - warnings=true 时按编译器版本门控输出 -W+-NAME 列表；
  - source 支持通配符（Wild），无匹配时以
    'Could not find %s to compile' 判失败；
  - usecfg=false 时把 source.cfg 改名为 source.want.cfg，编译后恢复；
  - 编译器输出按原版正则 ^(.*)(\([0-9]+\)) *([HWEF][a-z]+:.*)$ 分类：
    命中行重排为 '<相对路径> (行号)' + 换行 + 消息；Fatal:/Error: 行
    直接判任务失败，其余按警告输出；其余行经继承的 quiet 过滤处理。 }

{$I Want.inc}
unit DelphiTasks;

interface

uses
  SysUtils, Classes, TypInfo, WantClasses, WantUtils, ExecTasks,
  WantProcesses, WildPaths, Win32Implementations
  {$IFDEF MSWINDOWS}, Windows {$ENDIF};

type
  TMapType = (none, segments, publics, detailed);

  TWarning = (
    UNSAFE_CODE,
    UNSAFE_TYPE,
    UNSAFE_CAST,
    SYMBOL_PLATFORM,
    SYMBOL_LIBRARY,
    SYMBOL_DEPRECATED,
    UNIT_PLATFORM,
    UNIT_LIBRARY,
    UNIT_DEPRECATED
  );
  TWarningsSet = set of TWarning;

  TPathSet = class(TScriptElement)
  protected
    FIncludes: TStringList;
  public
    constructor Create; override;
    destructor Destroy; override;
    procedure Include(const APath: string);
    procedure SetPathStr(const AValue: string);
    function GetPaths: TPaths;
    function HasPaths: Boolean;
  published
    property Path: string write SetPathStr;
  end;

  TUnitPathElement = class(TPathSet);
  TResourcePathElement = class(TPathSet);
  TIncludePathElement = class(TPathSet);
  TObjectPathElement = class(TPathSet);

  TCustomDelphiTask = class(TCustomExecTask)
  protected
    FVersions: string;
    FExeName: string;
    FVersionFound: string;
    FDelphiDir: string;
    FToolPath: string;
    FVersionNumber: Extended;
    procedure HandleOutputLine(Line: string); override;
    procedure FindTool; virtual;
    function GetToolName: string; virtual; abstract;
  public
    class function TagName: string; override;
    function BuildExecutable: string; override;
    procedure Execute; override;
  published
    property versions: string read FVersions write FVersions;
    property exename: string read FExeName write FExeName;
  end;

  TDelphiCompileTask = class(TCustomDelphiTask)
  protected
    FExesPath: string;
    FDCUPath: string;
    FBPLPath: string;
    FDCPPath: string;
    FSource: string;

    FQuiet: Boolean;          // dcc 自己的 quiet（遮蔽 exec 的 quiet 字段）
    FMake: Boolean;
    FBuild: Boolean;
    FOptimize: Boolean;
    FOptimization: Boolean;
    FDebug: Boolean;
    FDebugInfo: Boolean;
    FAllDebugInfo: Boolean;
    FLocalSymbols: Boolean;
    FDefinitionInfo: Boolean;
    FReferenceInfo: Boolean;
    FConsole: Boolean;
    FEnableWarnings: Boolean;
    FEnableHints: Boolean;
    FUseLibraryPath: Boolean;
    FUseCFG: Boolean;
    FHugeStrings: Boolean;
    FOpenStrings: Boolean;
    FVarStringChecks: Boolean;
    FIoChecks: Boolean;
    FOverFlowChecks: Boolean;
    FRangeChecks: Boolean;
    FAssertions: Boolean;
    FAllChecks: Boolean;
    FBoolEval: Boolean;
    FTypedAddress: Boolean;
    FStackFrames: Boolean;
    FWriteableConst: Boolean;
    FMap: TMapType;
    FMinEnumSize: Integer;
    FUseDebugDCUs: Boolean;
    FSafeDivide: Boolean;
    FExtendedSyntax: Boolean;
    FImportedData: Boolean;
    FTypeInfo: Boolean;
    FAlign: Boolean;
    FAlignSize: Integer;

    FUnitPaths: TUnitPathElement;
    FResourcePaths: TResourcePathElement;
    FIncludePaths: TIncludePathElement;
    FObjectPaths: TObjectPathElement;

    FDefines: TStringList;
    FPackages: TStringList;
    FUnitAliases: TStringList;
    FWarningsSet: TWarningsSet;

    FRenamedCFGs: Boolean;

    function GetToolName: string; override;
    function BuildArguments: string; override;
    function ReadLibraryPaths: string;
    function OutputPathElements(const AOptionDescription, AOptionFlag: string;
      APaths: TPaths): string;
    function PathOpt(const AOpt, APath: string): string;
    procedure AddDefine(AName, AValue: string);
    procedure AddPackage(AName: string);
    procedure AddWarning(AName: TWarning; AValue: Boolean);
    procedure AddUnitAlias(AOldUnit, ANewUnit: string);
    procedure RestoreCFGs;
  public
    constructor Create; override;
    destructor Destroy; override;
    class function TagName: string; override;
    procedure Execute; override;
  published
    property Arguments;
    property SkipLines;
    property exeoutput: string read FExesPath write FExesPath;
    property dcuoutput: string read FDCUPath write FDCUPath;
    property bploutput: string read FBPLPath write FBPLPath;
    property dcpoutput: string read FDCPPath write FDCPPath;
    property quiet: Boolean read FQuiet write FQuiet;
    property make: Boolean read FMake write FMake;
    property build: Boolean read FBuild write FBuild;
    property assertions: Boolean read FAssertions write FAssertions;
    property booleval: Boolean read FBoolEval write FBoolEval;
    property optimize: Boolean read FOptimize write FOptimize;
    property optimization: Boolean read FOptimization write FOptimization;
    property iochecks: Boolean read FIoChecks write FIoChecks;
    property overflowchecks: Boolean read FOverFlowChecks write FOverFlowChecks;
    property rangechecks: Boolean read FRangeChecks write FRangeChecks;
    property allchecks: Boolean read FAllChecks write FAllChecks;
    property debug: Boolean read FDebug write FDebug;
    property debuginfo: Boolean read FDebugInfo write FDebugInfo;
    property alldebuginfo: Boolean read FAllDebugInfo write FAllDebugInfo;
    property localsymbols: Boolean read FLocalSymbols write FLocalSymbols;
    property definitioninfo: Boolean read FDefinitionInfo write FDefinitionInfo;
    property referenceinfo: Boolean read FReferenceInfo write FReferenceInfo;
    property console: Boolean read FConsole write FConsole;
    property warnings: Boolean read FEnableWarnings write FEnableWarnings;
    property hints: Boolean read FEnableHints write FEnableHints;
    property usecfg: Boolean read FUseCFG write FUseCFG;
    property hugestrings: Boolean read FHugeStrings write FHugeStrings;
    property openstrings: Boolean read FOpenStrings write FOpenStrings;
    property varstringchecks: Boolean read FVarStringChecks write FVarStringChecks;
    property typedaddress: Boolean read FTypedAddress write FTypedAddress;
    property stackframes: Boolean read FStackFrames write FStackFrames;
    property writeableconst: Boolean read FWriteableConst write FWriteableConst;
    property usedebugdcu: Boolean read FUseDebugDCUs write FUseDebugDCUs;
    property minenumsize: Integer read FMinEnumSize write FMinEnumSize;
    property safedivide: Boolean read FSafeDivide write FSafeDivide;
    property extendedsyntax: Boolean read FExtendedSyntax write FExtendedSyntax;
    property importeddata: Boolean read FImportedData write FImportedData;
    property _typeinfo: Boolean read FTypeInfo write FTypeInfo;
    property align: Boolean read FAlign write FAlign;
    property alignsize: Integer read FAlignSize write FAlignSize;
    property map: TMapType read FMap write FMap;
    property uselibrarypath: Boolean read FUseLibraryPath write FUseLibraryPath;
    property source: string read FSource write FSource;
  end;

  TResourceCompileTask = class(TCustomDelphiTask)
  protected
    FResFile: string;
    FResOutput: string;
    function GetToolName: string; override;
    function BuildArguments: string; override;
  public
    constructor Create; override;
    class function TagName: string; override;
    procedure Execute; override;
    function HandleSpecialAttribute(const AName, AValue: string): Boolean; override;
  end;

  TOptionElement = class(TScriptElement)
  end;

  TDefineElement = class(TOptionElement)
  private
    FValue: string;
  public
    procedure ExecuteElement;
  published
    property Value: string read FValue write FValue;
  end;

  TUsePackageElement = class(TOptionElement)
  public
    procedure ExecuteElement;
  end;

  TWarningElement = class(TOptionElement)
  private
    FWarnValue: Boolean;
  public
    procedure ExecuteElement;
  published
    property Value: Boolean read FWarnValue write FWarnValue;
  end;

  TUnitAliasElement = class(TOptionElement)
  private
    FOldUnit: string;
    FNewUnit: string;
  public
    procedure ExecuteElement;
  published
    property OldUnit: string read FOldUnit write FOldUnit;
    property NewUnit: string read FNewUnit write FNewUnit;
  end;

function FindDelphiVersion(const AVersions: string): string;

implementation

var
  WarningVersion: array[TWarning] of Extended =
    (7.0, 7.0, 7.0, 6.0, 6.0, 6.0, 6.0, 6.0, 6.0);

const
  DelphiRegRoot = 'SOFTWARE\Borland\Delphi';
  CBuilderRegRoot = 'SOFTWARE\Borland\C++Builder';
  DelphiRootKey = 'RootDir';
  RENAMED_CFG_EXT = '.want.cfg';

{ 注册表辅助 - 委托 Win32Implementations.BorlandRootDir }
function ReadDelphiDir(const AVer: string; AUseCBuilder: Boolean): string;
begin
  Result := BorlandRootDir(AVer, AUseCBuilder);
end;

{ 版本查找：versions 属性 / 环境变量 delphi_version / 默认列表 }
function FindDelphiVersion(const AVersions: string): string;
var
  V: string;
  Vers: TStringList;
  I: Integer;
  UseCBuilder: Boolean;
begin
  Result := '';
  V := AVersions;
  if V = '' then
    V := GetEnvVar('delphi_version');
  if V = '' then
    V := '10,9,8,7,6,5,4';
  Vers := Tokenize(V, ',');
  try
    for I := 0 to Vers.Count - 1 do
    begin
      if Vers[I] = '' then
        Continue;
      if Copy(Vers[I], Length(Vers[I]) - 1, 2) <> '.0' then
        Vers[I] := Vers[I] + '.0';
      UseCBuilder := False;
      if AnsiLowerCase(Copy(Vers[I], 1, 1)) = 'c' then
      begin
        Vers[I] := Copy(Vers[I], 2, MaxInt);
        UseCBuilder := True;
      end;
      if ReadDelphiDir(Vers[I], UseCBuilder) <> '' then
      begin
        Result := Vers[I];
        Break;
      end;
    end;
  finally
    Vers.Free;
  end;
end;

{ TPathSet }

constructor TPathSet.Create;
begin
  inherited Create;
  FIncludes := TStringList.Create;
end;

destructor TPathSet.Destroy;
begin
  FIncludes.Free;
  inherited Destroy;
end;

procedure TPathSet.Include(const APath: string);
begin
  FIncludes.Add(APath);
end;

procedure TPathSet.SetPathStr(const AValue: string);
var
  S, Pat: string;
begin
  // 逗号分隔的包含列表（原 TPathSet.SetPath）
  S := AValue;
  while S <> '' do
  begin
    Pat := StrToken(S, ',');
    if Pat <> '' then
      Include(Pat);
  end;
end;

function TPathSet.GetPaths: TPaths;
var
  I: Integer;
begin
  SetLength(Result, FIncludes.Count);
  for I := 0 to FIncludes.Count - 1 do
    Result[I] := ToAbsolutePath(FIncludes[I]);
end;

function TPathSet.HasPaths: Boolean;
begin
  Result := FIncludes.Count <> 0;
end;

{ TCustomDelphiTask }

procedure TCustomDelphiTask.FindTool;
var
  Version: string;
  Dir, Tool: string;
  UseCBuilder: Boolean;
  Vers: TStringList;
  I: Integer;
begin
  FToolPath := '';
  FDelphiDir := '';
  FVersionFound := '';
  FVersionNumber := 0;
  // CnPack 扩展：exename 直接覆盖整个查找过程
  if FExeName <> '' then
  begin
    FToolPath := Project.Expand(FExeName);
    // exename 指向的编译器不存在时直接报错，不进入执行
    if not PathIsFile(FToolPath) then
      TaskError('Could not find ' + PathToSystem(FToolPath));
    FDelphiDir := PathDir(PathDir(FToolPath));
    FVersionFound := '';
    FVersionNumber := 0;
    Exit;
  end;
  Version := FVersions;
  if Version = '' then
    Version := GetEnvVar('delphi_version');
  if Version = '' then
    Version := '10,9,8,7,6,5,4';
  Vers := Tokenize(Version, ',');
  try
    for I := 0 to Vers.Count - 1 do
    begin
      if Vers[I] = '' then
        Continue;
      if Copy(Vers[I], Length(Vers[I]) - 1, 2) <> '.0' then
        Vers[I] := Vers[I] + '.0';
      UseCBuilder := False;
      if AnsiLowerCase(Copy(Vers[I], 1, 1)) = 'c' then
      begin
        Vers[I] := Copy(Vers[I], 2, MaxInt);
        UseCBuilder := True;
      end;
      Dir := ReadDelphiDir(Vers[I], UseCBuilder);
      if Dir <> '' then
      begin
        Tool := PathToSystem(Dir) + '\' + GetToolName;
        if FileExists(Tool) then
        begin
          FVersionFound := Vers[I];
          FDelphiDir := Dir;
          FToolPath := Tool;
          Break;
        end;
      end;
    end;
  finally
    Vers.Free;
  end;
  if FToolPath = '' then
    TaskError('Could not find ' + GetToolName);
  // 解析版本号，供版本门控的警告开关使用
  if FVersionFound <> '' then
  begin
    // 与区域设置无关地解析 '7.0' -> 7.0
    I := Pos('.', FVersionFound);
    if I = 0 then
      I := Length(FVersionFound) + 1;
    FVersionNumber := StrToIntDef(Copy(FVersionFound, 1, I - 1), 0) +
      StrToIntDef(Copy(FVersionFound, I + 1, MaxInt), 0) / 10;
  end;
end;

{ 按原版正则对 dcc 消息行分类
  ^(.*)(\([0-9]+\)) *([HWEF][a-z]+:.*)$ ；贪婪的第一组绑定
  最后一个 '(行号)' 出现；返回三个子表达式 }
function MatchDccMessage(const ALine: string;
  out AName, ALineNo, AMsg: string): Boolean;
var
  I, J, K, MsgStart: Integer;
begin
  Result := False;
  AName := '';
  ALineNo := '';
  AMsg := '';
  // 从右向左扫描，使贪婪的 ".*" 绑定最后一个 "(行号)"
  for I := Length(ALine) downto 1 do
  begin
    if ALine[I] <> '(' then
      Continue;
    // 先是数字，随后是右括号
    J := I + 1;
    while (J <= Length(ALine)) and (ALine[J] >= '0') and (ALine[J] <= '9') do
      Inc(J);
    if (J = I + 1) or (J > Length(ALine)) or (ALine[J] <> ')') then
      Continue;
    // 可选的空格
    K := J + 1;
    while (K <= Length(ALine)) and (ALine[K] = ' ') do
      Inc(K);
    // [HWEF][a-z]+ 加 ':'
    if (K <= Length(ALine)) and (ALine[K] in ['H', 'W', 'E', 'F']) then
    begin
      MsgStart := K;
      Inc(K);
      while (K <= Length(ALine)) and (ALine[K] >= 'a') and (ALine[K] <= 'z') do
        Inc(K);
      if (K <= Length(ALine)) and (ALine[K] = ':') then
      begin
        AName := Copy(ALine, 1, I - 1);
        ALineNo := Copy(ALine, I, J - I + 1);
        AMsg := Copy(ALine, MsgStart, MaxInt);
        Result := True;
        Exit;
      end;
    end;
  end;
end;

class function TCustomDelphiTask.TagName: string;
begin
  // 由 dcc / brcc 覆盖（原 TDelphiCompileTask.TagName）
  Result := 'delphicompile';
end;

procedure TCustomDelphiTask.HandleOutputLine(Line: string);
var
  NamePart, LinePart, MsgPart: string;
begin
  // original classification regex: ^(.*)(\([0-9]+\)) *([HWEF][a-z]+:.*)$
  if (Pos(':', Line) <> 0) and
     MatchDccMessage(Line, NamePart, LinePart, MsgPart) then
  begin
    Line := ToRelativePath(ToPath(NamePart)) + ' ' + LinePart + #10 + MsgPart;
    if (Pos('Fatal:', Line) <> 0) or (Pos('Error:', Line) <> 0) then
      TaskFailure(Line)
    else
      Log(Line, vlWarnings);
  end
  else if (Pos('Fatal:', Line) <> 0) or (Pos('Error:', Line) <> 0) then
    TaskFailure(Line)
  else if Pos('Warning', Line) <> 0 then
    Log(Line, vlWarnings)
  else
    inherited HandleOutputLine(Line);
end;

procedure TCustomDelphiTask.Execute;
begin
  FindTool;
  FExecutable := ToWantPath(FToolPath);
  inherited Execute;
end;

function TCustomDelphiTask.BuildExecutable: string;
begin
  FindTool;
  FExecutable := ToWantPath(FToolPath);
  Result := inherited BuildExecutable;
end;

{ TDelphiCompileTask }

constructor TDelphiCompileTask.Create;
begin
  inherited Create;
  FSkipLines := 2;
  SetExecQuiet(True); // exec 的 quiet（用于输出过滤）
  FQuiet := True;     // dcc 的 quiet（用于 -Q 开关）

  FUnitPaths := TUnitPathElement.Create;
  FResourcePaths := TResourcePathElement.Create;
  FIncludePaths := TIncludePathElement.Create;
  FObjectPaths := TObjectPathElement.Create;
  FUnitPaths.Parent := Self;
  FResourcePaths.Parent := Self;
  FIncludePaths.Parent := Self;
  FObjectPaths.Parent := Self;

  FDefines := TStringList.Create;
  FPackages := TStringList.Create;
  FUnitAliases := TStringList.Create;

  FQuiet := True;
  FMake := False;
  FBuild := True;

  FAssertions := True;
  FBoolEval := False;
  FOptimize := False;
  FOptimization := True;
  FIoChecks := True;
  FOverFlowChecks := False;
  FRangeChecks := False;
  FDebug := True;
  FDebugInfo := True;
  FLocalSymbols := True;
  FDefinitionInfo := True;
  FReferenceInfo := False;
  FConsole := False;
  FEnableWarnings := True;
  FEnableHints := True;
  FUseCFG := False;
  FHugeStrings := True;
  FOpenStrings := True;
  FVarStringChecks := True;
  FTypedAddress := False;
  FStackFrames := False;
  FWriteableConst := False;
  FUseDebugDCUs := False;
  FMinEnumSize := 1;
  FSafeDivide := False;
  FExtendedSyntax := True;
  FImportedData := True;
  FTypeInfo := False;
  FAlign := True;
  FAlignSize := 8;
  FAllChecks := False;
  FAllDebugInfo := True;

  FMap := none;
  FUseLibraryPath := False;

  AddWarning(UNSAFE_CODE, False);
  AddWarning(UNSAFE_TYPE, False);
  AddWarning(UNSAFE_CAST, False);
  AddWarning(SYMBOL_PLATFORM, True);
  AddWarning(SYMBOL_LIBRARY, True);
  AddWarning(SYMBOL_DEPRECATED, True);
  AddWarning(UNIT_PLATFORM, True);
  AddWarning(UNIT_LIBRARY, True);
  AddWarning(UNIT_DEPRECATED, True);
end;

destructor TDelphiCompileTask.Destroy;
begin
  FDefines.Free;
  FPackages.Free;
  FUnitAliases.Free;
  inherited Destroy;
end;

class function TDelphiCompileTask.TagName: string;
begin
  Result := 'dcc';
end;

function TDelphiCompileTask.GetToolName: string;
begin
  Result := 'bin\dcc32.exe';
end;

procedure TDelphiCompileTask.AddDefine(AName, AValue: string);
begin
  if Trim(AValue) <> '' then
    FDefines.Values[AName] := AValue
  else
    FDefines.Add(AName + '=');
end;

procedure TDelphiCompileTask.AddPackage(AName: string);
begin
  FPackages.Add(AName);
end;

procedure TDelphiCompileTask.AddWarning(AName: TWarning; AValue: Boolean);
begin
  if AValue then
    Include(FWarningsSet, AName)
  else
    Exclude(FWarningsSet, AName);
end;

procedure TDelphiCompileTask.AddUnitAlias(AOldUnit, ANewUnit: string);
begin
  FUnitAliases.Add(AOldUnit + '=' + ANewUnit);
end;

procedure TDelphiCompileTask.Execute;
var
  I: Integer;
  El: TScriptElement;
begin
  // 子选项元素（原版在 configure 期的 Init）
  for I := 0 to ChildCount - 1 do
  begin
    El := Child[I];
    if El is TDefineElement then
      TDefineElement(El).ExecuteElement
    else if El is TUsePackageElement then
      TUsePackageElement(El).ExecuteElement
    else if El is TWarningElement then
      TWarningElement(El).ExecuteElement
    else if El is TUnitAliasElement then
      TUnitAliasElement(El).ExecuteElement;
  end;
  Log(ToRelativePath(FSource));
  try
    inherited Execute;
  finally
    RestoreCFGs;
  end;
end;

function TDelphiCompileTask.PathOpt(const AOpt, APath: string): string;
begin
  Result := Format(' -%s%s', [AOpt, PathToSystem(ToPath(APath))]);
end;

function TDelphiCompileTask.OutputPathElements(const AOptionDescription,
  AOptionFlag: string; APaths: TPaths): string;
var
  I: Integer;
begin
  Result := '';
  for I := Low(APaths) to High(APaths) do
  begin
    Log(Format('%s %s', [AOptionDescription, ToRelativePath(APaths[I])]), vlVerbose);
    Result := Result + PathOpt(AOptionFlag, APaths[I]);
  end;
end;

procedure TDelphiCompileTask.RestoreCFGs;
var
  Cfgs: TPaths;
  Cfg: string;
  I: Integer;
begin
  if not FUseCFG then
  begin
    Cfgs := Wild('*' + RENAMED_CFG_EXT);
    for I := Low(Cfgs) to High(Cfgs) do
    begin
      Cfg := Cfgs[I];
      // 去掉 '.want.cfg' 后缀，再补 '.cfg'
      SetLength(Cfg, Length(Cfg) - Length(RENAMED_CFG_EXT));
      Cfg := Cfg + '.cfg';
      Log(Format('Restoring configuration file: %s', [Cfg]), vlDebug);
      try
        WildPaths.MoveFile(Cfgs[I], Cfg);
      except
        Log(Format('Could not restore configuration file: %s', [Cfg]), vlWarnings);
      end;
    end;
  end;
end;

function TDelphiCompileTask.ReadLibraryPaths: string;
begin
  Result := BorlandUserOption('Library', 'Search Path', FVersionFound) + ';' +
            BorlandUserOption('Library', 'SearchPath', FVersionFound);
end;

function TDelphiCompileTask.BuildArguments: string;
var
  Sources: TPaths;
  D, A, S, P: Integer;
  W: TWarning;
  WName: string;
  LibPath, Path: string;
  LibPaths: TStringList;
  Cfg: string;
begin
  Log(Format('sources %s', [ToRelativePath(FSource)]), vlVerbose);
  Sources := Wild(Project.Expand(FSource), GetBasePath);
  if Length(Sources) = 0 then
    TaskFailure(Format('Could not find %s to compile',
      [PathToSystem(ConcatPaths(GetBasePath, FSource))]));

  LibPath := PathToSystem(FDelphiDir) + '\Lib';

  for S := Low(Sources) to High(Sources) do
  begin
    Log(Format('source %s', [ToRelativePath(Sources[S])]), vlVerbose);
    Result := Result + ' ' + PathToSystem(Sources[S]);
  end;

  if not FUseCFG then
  begin
    for S := Low(Sources) to High(Sources) do
    begin
      if (AnsiLowerCase(Copy(Sources[S], Length(Sources[S]) - 3, 4)) = '.dpr') or
         (AnsiLowerCase(Copy(Sources[S], Length(Sources[S]) - 3, 4)) = '.dpk') then
      begin
        Cfg := Copy(Sources[S], 1, Length(Sources[S]) - 4);
        if PathIsFile(Cfg + '.cfg') then
        begin
          Log(Format('Renaming configuration file for %s', [Sources[S]]), vlVerbose);
          try
            WildPaths.MoveFile(Cfg + '.cfg', Cfg + RENAMED_CFG_EXT);
            FRenamedCFGs := True;
          except
            Log(Format('Could not rename configuration file: %s', [Cfg]), vlWarnings);
          end;
        end;
      end;
    end;
  end
  else
    Log('usecfg=true', vlVerbose);

  if FExesPath <> '' then
  begin
    Log('exeoutput=' + ToRelativePath(FExesPath), vlVerbose);
    Result := Result + PathOpt('E', FExesPath);
  end;

  if FDCUPath <> '' then
  begin
    Log('dcuoutput=' + ToRelativePath(FDCUPath), vlVerbose);
    Result := Result + PathOpt('N', FDCUPath);
  end;

  if FBPLPath <> '' then
  begin
    Log('bploutput=' + ToRelativePath(FBPLPath), vlVerbose);
    Result := Result + PathOpt('LE', FBPLPath);
  end;

  if FDCPPath <> '' then
  begin
    Log('dcpoutput=' + ToRelativePath(FDCPPath), vlVerbose);
    Result := Result + PathOpt('LN', FDCPPath);
  end;

  { meta options - all gated on attribute presence }

  if HasAttribute('debug') then
  begin
    if FDebug then
    begin
      Log('debug=true', vlVerbose);
      Result := Result + ' -$D+ -$L+ -$YD -$C+ -$Q+ -$R+ -$O- -GD';
    end;
  end;

  if HasAttribute('optimize') then
  begin
    if FOptimize then
    begin
      Log('optimize=true', vlVerbose);
      Result := Result + ' -$C- -$Q- -$R- -$O+';
    end;
  end;

  if HasAttribute('alldebuginfo') then
  begin
    if FAllDebugInfo then
    begin
      Log('alldebuginfo=true', vlVerbose);
      Result := Result + ' -$D+ -$L+ -$YD';
    end
    else
    begin
      Log('alldebuginfo=false', vlVerbose);
      Result := Result + ' -$D- -$L- -$Y-';
    end;
  end;

  if HasAttribute('allchecks') then
  begin
    if FAllChecks then
    begin
      Log('allchecks=true', vlVerbose);
      Result := Result + ' -$C+ -$Q+ -$R+';
    end
    else
    begin
      Log('allchecks=false', vlVerbose);
      Result := Result + ' -$C- -$Q- -$R-';
    end;
  end;

  { basic options }

  if HasAttribute('console') then
  begin
    if FConsole then
    begin
      Log('console=true', vlVerbose);
      Result := Result + ' -CC';
    end
    else
      Result := Result + ' -CG';
  end;

  if HasAttribute('warnings') then
  begin
    if FEnableWarnings then
      Result := Result + ' -W+'
    else
    begin
      Log('warnings=false', vlVerbose);
      Result := Result + ' -W-';
    end;
  end;

  if HasAttribute('hints') then
  begin
    if FEnableHints then
      Result := Result + ' -H+'
    else
    begin
      Log('hints=false', vlVerbose);
      Result := Result + ' -H-';
    end;
  end;

  if HasAttribute('debuginfo') then
  begin
    if FDebugInfo then
      Result := Result + ' -$D+'
    else
    begin
      Log('debuginfo=false', vlVerbose);
      Result := Result + ' -$D-';
    end;
  end;

  if HasAttribute('localsymbols') then
  begin
    if FLocalSymbols then
      Result := Result + ' -$L+'
    else
    begin
      Log('localsymbols=false', vlVerbose);
      Result := Result + ' -$L-';
    end;
  end;

  if HasAttribute('referenceinfo') or HasAttribute('definitioninfo') then
  begin
    if FReferenceInfo then
      Result := Result + ' -$Y+'
    else if FDefinitionInfo then
      Result := Result + ' -$YD'
    else
      Result := Result + ' -$Y-';
  end;

  if HasAttribute('optimization') then
  begin
    if FOptimization then
      Result := Result + ' -$O+'
    else
    begin
      Log('optimization=false', vlVerbose);
      Result := Result + ' -$O-';
    end;
  end;

  if HasAttribute('overflowchecks') then
  begin
    if FOverFlowChecks then
    begin
      Log('overflowchecks=true', vlVerbose);
      Result := Result + ' -$Q+';
    end
    else
      Result := Result + ' -$Q-';
  end;

  if HasAttribute('rangechecks') then
  begin
    if FRangeChecks then
    begin
      Log('rangechecks=true', vlVerbose);
      Result := Result + ' -$R+';
    end
    else
      Result := Result + ' -$R-';
  end;

  if HasAttribute('assertions') then
  begin
    if FAssertions then
      Result := Result + ' -$C+'
    else
    begin
      Log('assertions=false', vlVerbose);
      Result := Result + ' -$C-';
    end;
  end;

  if HasAttribute('iochecks') then
  begin
    if FIoChecks then
      Result := Result + ' -$I+'
    else
    begin
      Log('iochecks=false', vlVerbose);
      Result := Result + ' -$I-';
    end;
  end;

  if HasAttribute('hugestrings') then
  begin
    if FHugeStrings then
      Result := Result + ' -$H+'
    else
    begin
      Log('hugestrings=false', vlVerbose);
      Result := Result + ' -$H-';
    end;
  end;

  if HasAttribute('openstrings') then
  begin
    if FOpenStrings then
      Result := Result + ' -$P+'
    else
    begin
      Log('openstrings=false', vlVerbose);
      Result := Result + ' -$P-';
    end;
  end;

  if HasAttribute('varstringchecks') then
  begin
    if FVarStringChecks then
      Result := Result + ' -$V+'
    else
    begin
      Log('varstringchecks=false', vlVerbose);
      Result := Result + ' -$V-';
    end;
  end;

  if HasAttribute('booleval') then
  begin
    if FBoolEval then
    begin
      Log('booleval=true', vlVerbose);
      Result := Result + ' -$B+';
    end
    else
      Result := Result + ' -$B-';
  end;

  if HasAttribute('typedaddress') then
  begin
    if FTypedAddress then
    begin
      Log('typedaddress=true', vlVerbose);
      Result := Result + ' -$T+';
    end
    else
      Result := Result + ' -$T-';
  end;

  if HasAttribute('stackframes') then
  begin
    if FStackFrames then
    begin
      Log('stackframes=true', vlVerbose);
      Result := Result + ' -$W+';
    end
    else
      Result := Result + ' -$W-';
  end;

  // 旧版 want.exe 从不主动发射 $-开关（一律按 XML 属性门控），usecfg=true 时工程
  // cfg 的 $-开关行由 dcc32 直接生效。但 1384/1385 二进制对比（issue#255 调查）
  // 表明旧版产物的实际等效状态是 dcc32 内建默认值：$O+（优化开）与 $W-（不强制
  // 栈帧），cfg 中遗留的 -$O- 与 -$W+ 在旧版 exe 下从未体现在产物中——新工具令其
  // 首次生效后，所有 Delphi 目标 DLL 均匀增大约 400KB 且 EBP 栈帧序言数增至 3 倍。
  // 故此处按默认值显式补发这两个开关（dcc32 命令行优先于 cfg 文件），对齐旧版
  // exe 的实际编译行为；若 XML 已显式指定相关属性（其发射串已含对应开关）则跳过，
  // 避免同一开关在命令行重复出现。
  if not (HasAttribute('optimization') or HasAttribute('optimize') or
    HasAttribute('debug')) then
    Result := Result + ' -$O+';
  if not (HasAttribute('stackframes') or HasAttribute('debug')) then
    Result := Result + ' -$W-';

  if HasAttribute('writeableconst') then
  begin
    if FWriteableConst then
    begin
      Log('writeableconst=true', vlVerbose);
      Result := Result + ' -$J+';
    end
    else
      Result := Result + ' -$J-';
  end;

  if HasAttribute('safedivide') then
  begin
    if FSafeDivide then
    begin
      Log('safedivide=true', vlVerbose);
      Result := Result + ' -$U+';
    end
    else
      Result := Result + ' -$U-';
  end;

  if HasAttribute('extendedsyntax') then
  begin
    if FExtendedSyntax then
      Result := Result + ' -$X+'
    else
    begin
      Log('extendedsyntax=false', vlVerbose);
      Result := Result + ' -$X-';
    end;
  end;

  if HasAttribute('importeddata') then
  begin
    if FImportedData then
      Result := Result + ' -$G+'
    else
    begin
      Log('importeddata=false', vlVerbose);
      Result := Result + ' -$G-';
    end;
  end;

  if HasAttribute('typeinfo') then
  begin
    if FTypeInfo then
    begin
      Log('typeinfo=true', vlVerbose);
      Result := Result + ' -$M+';
    end
    else
      Result := Result + ' -$M-';
  end;

  if HasAttribute('alignsize') then
  begin
    if FAlignSize in [1, 2, 4, 8] then
    begin
      if FAlignSize <> 8 then
        Log('alignsize=' + IntToStr(FAlignSize), vlVerbose);
      Result := Result + ' -$A' + IntToStr(FAlignSize);
    end
    else
      Log('Invalid align size value (not one of [1,2,4,8]): ' +
          IntToStr(FAlignSize), vlErrors);
  end
  else if HasAttribute('align') then
  begin
    if FAlign then
      Result := Result + ' -$A+'
    else
    begin
      Log('align=false', vlVerbose);
      Result := Result + ' -$A-';
    end;
  end;

  if HasAttribute('minenumsize') then
  begin
    if FMinEnumSize in [1, 2, 4] then
      Result := Result + ' -$Z' + IntToStr(FMinEnumSize)
    else
      Log('Invalid enum size value (not one of [1,2,4]): ' +
          IntToStr(FMinEnumSize), vlErrors);
  end;

  if (not FUseCFG) or HasAttribute('quiet') then
  begin
    if FQuiet then
      Result := Result + ' -Q'
    else
      Log('verbose=true', vlVerbose);
  end;

  // build/make 按字段默认值无条件发射（原版 exe 行为：默认全量编译 -B，
  // 避免 dcc64 复用同目录下上一次 32 位任务留下的 x86 DCU）
  if FBuild then
  begin
    Log('build=true', vlVerbose);
    Result := Result + ' -B';
  end
  else if FMake then
  begin
    Log('make=true', vlVerbose);
    Result := Result + ' -M';
  end;

  case FMap of
    segments: Result := Result + ' -GS';
    publics:  Result := Result + ' -GP';
    detailed: Result := Result + ' -GD';
  end;

  for D := 0 to FDefines.Count - 1 do
  begin
    Log(Format('define %s', [FDefines.Names[D]]), vlVerbose);
    Result := Result + ' -D' + FDefines.Names[D];
  end;

  if FUnitAliases.Count <> 0 then
  begin
    Result := Result + ' -A';
    for A := 0 to FUnitAliases.Count - 1 do
    begin
      Log(Format('unit alias %s', [FUnitAliases[A]]), vlVerbose);
      Result := Result + FUnitAliases[A] + ';';
    end;
    SetLength(Result, Length(Result) - 1);
  end;

  if HasAttribute('warnings') then
  begin
    if FEnableWarnings then
    begin
      for W := Low(TWarning) to High(TWarning) do
      begin
        if FVersionNumber >= WarningVersion[W] then
        begin
          WName := GetEnumName(TypeInfo(TWarning), Ord(W));
          if W in FWarningsSet then
            Result := Result + ' -W+' + WName
          else
            Result := Result + ' -W-' + WName;
        end;
      end;
    end;
  end;

  Result := Result + ' ' + inherited BuildArguments;

  for P := 0 to FPackages.Count - 1 do
  begin
    Log(Format('package %s', [FPackages[P]]), vlVerbose);
    Result := Result + ' -LU' + FPackages[P];
  end;

  if (not FUseCFG) or HasAttribute('uselibrarypath') then
  begin
    if FUseLibraryPath then
    begin
      Log('uselibrarypath=true', vlVerbose);
      LibPaths := Tokenize(ReadLibraryPaths, ';');
      try
        for P := LibPaths.Count - 1 downto 0 do
        begin
          LibPaths[P] := Trim(LibPaths[P]);
          if LibPaths[P] <> '' then
          begin
            Path := StrReplace(LibPaths[P], '$(DELPHI)', PathToSystem(FDelphiDir));
            FUnitPaths.Include(Path);
            FResourcePaths.Include(Path);
            FIncludePaths.Include(Path);
          end;
        end;
      finally
        LibPaths.Free;
      end;
    end;
  end;

  if (not FUseCFG) or HasAttribute('usedebugdcu') then
  begin
    if FUseDebugDCUs then
    begin
      Path := LibPath;
      if PathExists(Path + '\Debug') then
        Path := Path + '\Debug';
      FUnitPaths.Include(Path);
      FResourcePaths.Include(Path);
      FIncludePaths.Include(Path);
    end
    else if not FUseLibraryPath then
    begin
      FUnitPaths.Include(LibPath);
      FResourcePaths.Include(LibPath);
      FIncludePaths.Include(LibPath);
    end;
  end;

  if FUnitPaths.HasPaths then
    Result := Result + OutputPathElements('unitpath', 'U', FUnitPaths.GetPaths);
  if FResourcePaths.HasPaths then
    Result := Result + OutputPathElements('resourcepath', 'R', FResourcePaths.GetPaths);
  if FIncludePaths.HasPaths then
    Result := Result + OutputPathElements('includepath', 'I', FIncludePaths.GetPaths);
  if FObjectPaths.HasPaths then
    Result := Result + OutputPathElements('objectpath', 'O', FObjectPaths.GetPaths);
end;

{ TResourceCompileTask }

constructor TResourceCompileTask.Create;
begin
  inherited Create;
  FSkipLines := 2;
end;

class function TResourceCompileTask.TagName: string;
begin
  Result := 'brcc';
end;

function TResourceCompileTask.GetToolName: string;
begin
  Result := 'bin\brcc32.exe';
end;

function TResourceCompileTask.HandleSpecialAttribute(const AName,
  AValue: string): Boolean;
begin
  Result := True;
  if AnsiSameText(AName, 'file') then
    FResFile := AValue
  else if AnsiSameText(AName, 'output') then
    FResOutput := AValue
  else
    Result := inherited HandleSpecialAttribute(AName, AValue);
end;

function TResourceCompileTask.BuildArguments: string;
begin
  Result := inherited BuildArguments;
  Result := Result + ' -r ' + PathToSystem(FResFile);
  if FResOutput <> '' then
    Result := Result + ' -fo' + PathToSystem(FResOutput);
end;

procedure TResourceCompileTask.Execute;
begin
  Log(ToRelativePath(FResFile));
  inherited Execute;
end;

{ 子选项元素 }

procedure TDefineElement.ExecuteElement;
begin
  if Enabled then
  begin
    if Name = '' then
      TaskError('name attribute is required');
    Log(Format('define %s=%s', [TagName, Name, Value]), vlDebug);
    (Parent as TDelphiCompileTask).AddDefine(Name, Value);
  end;
end;

procedure TUsePackageElement.ExecuteElement;
begin
  if Enabled then
  begin
    if Name = '' then
      TaskError('name attribute is required');
    Log(Format('%s %s', [TagName, Name]), vlDebug);
    (Parent as TDelphiCompileTask).AddPackage(Name);
  end;
end;

procedure TWarningElement.ExecuteElement;
var
  WarnEnum: TWarning;
  Idx: Integer;
begin
  if Enabled then
  begin
    if Name = '' then
      TaskError('name attribute is required');
    Idx := GetEnumValue(TypeInfo(TWarning), Name);
    if Idx < 0 then
      TaskError(Format('"%s" is not a valid warning name', [Name]));
    WarnEnum := TWarning(Idx);
    (Parent as TDelphiCompileTask).AddWarning(WarnEnum, FWarnValue);
  end;
end;

procedure TUnitAliasElement.ExecuteElement;
begin
  if Enabled then
  begin
    if (FOldUnit = '') or (FNewUnit = '') then
      TaskError('oldunit and newunit attributes are required');
    Log(Format('%s %s=%s', [TagName, FOldUnit, FNewUnit]), vlDebug);
    (Parent as TDelphiCompileTask).AddUnitAlias(FOldUnit, FNewUnit);
  end;
end;

var
  Ver: string;

initialization
  RegisterElement('dcc', TDelphiCompileTask, [TTarget, TProject]);
  RegisterElement('brcc', TResourceCompileTask, [TTarget, TProject]);
  RegisterElement('define', TDefineElement, [TDelphiCompileTask]);
  RegisterElement('option', TOptionElement, [TDelphiCompileTask]);
  RegisterElement('unitalias', TUnitAliasElement, [TDelphiCompileTask]);
  RegisterElement('usepackage', TUsePackageElement, [TDelphiCompileTask]);
  RegisterElement('warning', TWarningElement, [TDelphiCompileTask]);
  RegisterElement('unitpath', TUnitPathElement, [TDelphiCompileTask]);
  RegisterElement('resourcepath', TResourcePathElement, [TDelphiCompileTask]);
  RegisterElement('includepath', TIncludePathElement, [TDelphiCompileTask]);
  RegisterElement('objectpath', TObjectPathElement, [TDelphiCompileTask]);

  // 原版初始化：把定位到的 Delphi 暴露到环境变量
  {$IFDEF MSWINDOWS}
  Ver := FindDelphiVersion('');
  if Ver <> '' then
  begin
    Windows.SetEnvironmentVariable('delphi.version', PChar(Ver));
    Windows.SetEnvironmentVariable('delphi.dir',
      PChar(BorlandRootDir(Ver, False)));
  end;
  {$ENDIF}
end.
