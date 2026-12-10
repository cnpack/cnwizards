{ WANT - A Build Management tool.
  DelphiTasks.pas - Delphi 编译器与资源编译器任务（复刻原 DelphiTasks.pas）。

  元素：dcc（TDelphiCompileTask）/ brcc（TResourceCompileTask），
  子元素：define / option / unitalias / usepackage / warning。

  CnPack 扩展：dcc/brcc 支持 exename 直接指定编译器（如 DCC64.EXE），
  否则按 versions 从注册表定位 Borland Delphi RootDir 下的 dcc32.exe。
  usecfg=false 时将 source.cfg 临时改名为 source.want.cfg，编译后恢复。 }

{$I Want.inc}
unit DelphiTasks;

interface

uses
  SysUtils, Classes, WantClasses, WantUtils, ExecTasks, WantProcesses,
  Win32Implementations;

type
  TDefineElement = class(TScriptElement)
  private
    FValue: string;
  published
    property Value: string read FValue write FValue;
  end;

  TOptionElement = class(TScriptElement)
  private
    FValue: string;
  published
    property Value: string read FValue write FValue;
  end;

  TUnitAliasElement = class(TScriptElement)
  private
    FOldUnit: string;
    FNewUnit: string;
  published
    property OldUnit: string read FOldUnit write FOldUnit;
    property NewUnit: string read FNewUnit write FNewUnit;
  end;

  TUsePackageElement = class(TScriptElement)
  end;

  TWarningElement = class(TScriptElement)
  private
    FValue: string;
  published
    property Value: string read FValue write FValue;
  end;

  TCustomDelphiTask = class(TCustomExecTask)
  private
    FVersions: string;
    FExeName: string;
  protected
    function FindCompilerExe(const ADefaultExe: string; ABCB: Boolean = False): string;
  published
    property Versions: string read FVersions write FVersions;
    property ExeName: string read FExeName write FExeName;
  end;

  TDelphiCompileTask = class(TCustomDelphiTask)
  private
    FSource: string;
    FUseCfg: Boolean;
    FExeOutput, FDcuOutput, FBplOutput, FDcpOutput: string;
    FBuild, FMake, FQuiet, FVerbose: Boolean;
    FDebug, FDebugInfo, FAllDebugInfo, FLocalSymbols: Boolean;
    FDefinitionInfo, FReferenceInfo, FConsole: Boolean;
    FWarnings, FHints, FAssertions, FBoolEval: Boolean;
    FOptimize, FIOChecks, FOverflowChecks, FRangeChecks, FAllChecks: Boolean;
    FHugeStrings, FOpenStrings, FVarStringChecks: Boolean;
    FTypedAddress, FStackFrames, FWriteableConst, FUseDebugDcu: Boolean;
    FMinEnumSize: Integer;
    FSafeDivide, FExtendedSyntax, FImportedData: Boolean;
    FTypeInfo, FAlign: Boolean;
    FAlignSize: Integer;
    FUseLibraryPath: Boolean;
  protected
    function BuildSwitchOptions: string;
    procedure CollectChildOptions(var AOptions: string);
    procedure HandleCfg(const ASourceNoExt: string; var ARenamedCfg: string);
    procedure RestoreCfg(const ARenamedCfg: string);
  public
    procedure Execute; override;
  published
    property Source: string read FSource write FSource;
    property UseCfg: Boolean read FUseCfg write FUseCfg;
    property ExeOutput: string read FExeOutput write FExeOutput;
    property DcuOutput: string read FDcuOutput write FDcuOutput;
    property BplOutput: string read FBplOutput write FBplOutput;
    property DcpOutput: string read FDcpOutput write FDcpOutput;
    property Build: Boolean read FBuild write FBuild;
    property Make: Boolean read FMake write FMake;
    property Quiet: Boolean read FQuiet write FQuiet;
    property Verbose: Boolean read FVerbose write FVerbose;
    property Debug: Boolean read FDebug write FDebug;
    property DebugInfo: Boolean read FDebugInfo write FDebugInfo;
    property AllDebugInfo: Boolean read FAllDebugInfo write FAllDebugInfo;
    property LocalSymbols: Boolean read FLocalSymbols write FLocalSymbols;
    property DefinitionInfo: Boolean read FDefinitionInfo write FDefinitionInfo;
    property ReferenceInfo: Boolean read FReferenceInfo write FReferenceInfo;
    property Console: Boolean read FConsole write FConsole;
    property Warnings: Boolean read FWarnings write FWarnings;
    property Hints: Boolean read FHints write FHints;
    property Assertions: Boolean read FAssertions write FAssertions;
    property BoolEval: Boolean read FBoolEval write FBoolEval;
    property Optimize: Boolean read FOptimize write FOptimize;
    property IOChecks: Boolean read FIOChecks write FIOChecks;
    property OverflowChecks: Boolean read FOverflowChecks write FOverflowChecks;
    property RangeChecks: Boolean read FRangeChecks write FRangeChecks;
    property AllChecks: Boolean read FAllChecks write FAllChecks;
    property HugeStrings: Boolean read FHugeStrings write FHugeStrings;
    property OpenStrings: Boolean read FOpenStrings write FOpenStrings;
    property VarStringChecks: Boolean read FVarStringChecks write FVarStringChecks;
    property TypedAddress: Boolean read FTypedAddress write FTypedAddress;
    property StackFrames: Boolean read FStackFrames write FStackFrames;
    property WriteableConst: Boolean read FWriteableConst write FWriteableConst;
    property UseDebugDcu: Boolean read FUseDebugDcu write FUseDebugDcu;
    property MinEnumSize: Integer read FMinEnumSize write FMinEnumSize;
    property SafeDivide: Boolean read FSafeDivide write FSafeDivide;
    property ExtendedSyntax: Boolean read FExtendedSyntax write FExtendedSyntax;
    property ImportedData: Boolean read FImportedData write FImportedData;
    property TypeInfo: Boolean read FTypeInfo write FTypeInfo;
    property Align: Boolean read FAlign write FAlign;
    property AlignSize: Integer read FAlignSize write FAlignSize;
    property UseLibraryPath: Boolean read FUseLibraryPath write FUseLibraryPath;
  end;

  TResourceCompileTask = class(TCustomDelphiTask)
  private
    FFile: string;
  public
    procedure Execute; override;
    function HandleSpecialAttribute(const AName, AValue: string): Boolean; override;
  end;

implementation

function BoolSwitch(const AValue: Boolean; const AOn, AOff: string): string;
begin
  if AValue then
    Result := AOn
  else
    Result := AOff;
end;

{ TCustomDelphiTask }

function TCustomDelphiTask.FindCompilerExe(const ADefaultExe: string;
  ABCB: Boolean): string;
var
  VersionsList: TStringList;
  I: Integer;
  Key, Root, Exe: string;
begin
  Result := '';
  if FExeName <> '' then
  begin
    Exe := Project.Expand(FExeName);
    if (Pos(PathDelim, Exe) > 0) or (Pos('/', Exe) > 0) then
      Exe := Project.ResolvePath(Exe);
    Result := Exe;
    Exit;
  end;
  VersionsList := Tokenize(Project.Expand(FVersions), ',');
  try
    for I := 0 to VersionsList.Count - 1 do
    begin
      Key := Trim(VersionsList[I]);
      if Key = '' then
        Continue;
      // '7' -> '7.0'
      if Pos('.', Key) = 0 then
        Key := Key + '.0';
      Root := BorlandRootDir(Key, ABCB);
      if Root <> '' then
      begin
        Exe := Root + PathDelim + 'bin' + PathDelim + ADefaultExe;
        if FileExists(Exe) then
        begin
          Log(Format('delphi_version=%s', [Key]), vlVerbose);
          Result := Exe;
          Exit;
        end;
      end;
    end;
  finally
    VersionsList.Free;
  end;
  raise ETaskError.Create(Format('Could not find %s (versions: %s)',
    [ADefaultExe, Project.Expand(FVersions)]));
end;

{ TDelphiCompileTask }

function TDelphiCompileTask.BuildSwitchOptions: string;
begin
  // 开关到 dcc32 参数的映射复刻原 DelphiTasks.pas 的字面行为
  Result := '';
  if FQuiet then
    Result := Result + ' -Q';
  if FVerbose then
    Result := Result + ' -V';
  if FBuild then
    Result := Result + ' -B';
  if FMake then
    Result := Result + ' -M';
  if FDebug then
    Result := Result + ' -$D+ -$L+ -$YD -$C+ -$Q+ -$R+ -$O- -GD';
  if FAllDebugInfo then
    Result := Result + ' -$D+ -$L+ -$YD'
  else
    Result := Result + BoolSwitch(FDebugInfo, ' -$D+', ' -$D-');
  Result := Result + BoolSwitch(FLocalSymbols, ' -$L+', ' -$L-');
  if FReferenceInfo then
    Result := Result + ' -$YD'
  else if FDefinitionInfo then
    Result := Result + ' -$Y+'
  else
    Result := Result + ' -$Y-';
  Result := Result + BoolSwitch(FAssertions, ' -$C+', ' -$C-');
  Result := Result + BoolSwitch(FBoolEval, ' -$B+', ' -$B-');
  Result := Result + BoolSwitch(FOptimize, ' -$O+', ' -$O-');
  Result := Result + BoolSwitch(FIOChecks, ' -$I+', ' -$I-');
  Result := Result + BoolSwitch(FOverflowChecks, ' -$Q+', ' -$Q-');
  Result := Result + BoolSwitch(FRangeChecks, ' -$R+', ' -$R-');
  if FAllChecks then
    Result := Result + ' -$C+ -$Q+ -$R+';
  Result := Result + BoolSwitch(FHugeStrings, ' -$H+', ' -$H-');
  Result := Result + BoolSwitch(FOpenStrings, ' -$P+', ' -$P-');
  Result := Result + BoolSwitch(FVarStringChecks, ' -$V+', ' -$V-');
  Result := Result + BoolSwitch(FTypedAddress, ' -$T+', ' -$T-');
  Result := Result + BoolSwitch(FStackFrames, ' -$W+', ' -$W-');
  Result := Result + BoolSwitch(FWriteableConst, ' -$J+', ' -$J-');
  Result := Result + BoolSwitch(FSafeDivide, ' -$U+', ' -$U-');
  Result := Result + BoolSwitch(FExtendedSyntax, ' -$X+', ' -$X-');
  Result := Result + BoolSwitch(FImportedData, ' -$G+', ' -$G-');
  Result := Result + BoolSwitch(FTypeInfo, ' -$M+', ' -$M-');
  Result := Result + BoolSwitch(FAlign, ' -$A+', ' -$A-');
  if FAlignSize > 0 then
  begin
    if not (FAlignSize in [1, 2, 4, 8]) then
      raise ETaskError.Create(Format('Invalid align size value (not one of [1,2,4,8]): %d',
        [FAlignSize]));
    Result := Result + Format(' -$A%d', [FAlignSize]);
  end;
  if FMinEnumSize > 0 then
  begin
    if not (FMinEnumSize in [1, 2, 4]) then
      raise ETaskError.Create(Format('Invalid enum size value (not one of [1,2,4]): %d',
        [FMinEnumSize]));
    Result := Result + Format(' -$Z%d', [FMinEnumSize]);
  end;
  if not FWarnings then
    Result := Result + ' -W-';
  if not FHints then
    Result := Result + ' -H-';
  // console=true 在原版中不产生编译开关，仅保留属性
end;

procedure TDelphiCompileTask.CollectChildOptions(var AOptions: string);
var
  I: Integer;
  El: TScriptElement;
  Value: string;
begin
  for I := 0 to ChildCount - 1 do
  begin
    El := Child[I];
    if El is TDefineElement then
    begin
      Value := Project.Expand(El.Name);
      if Value <> '' then
      begin
        Log(Format('define %s', [Value]), vlVerbose);
        AOptions := AOptions + ' -D' + Value;
        if TDefineElement(El).Value <> '' then
          AOptions := AOptions + '=' + Project.Expand(TDefineElement(El).Value);
      end;
    end
    else if El is TUnitAliasElement then
    begin
      Value := Project.Expand(TUnitAliasElement(El).OldUnit) + '=' +
               Project.Expand(TUnitAliasElement(El).NewUnit);
      Log(Format('unit alias %s', [Value]), vlVerbose);
      AOptions := AOptions + ' -A' + Value;
    end
    else if El is TUsePackageElement then
    begin
      Value := Project.Expand(El.Name);
      Log(Format('package %s', [Value]), vlVerbose);
      AOptions := AOptions + ' -LU' + Value;
    end
    else if El is TWarningElement then
    begin
      Value := Project.Expand(TWarningElement(El).Value);
      if Value <> '' then
        AOptions := AOptions + ' -W' + Value;
    end
    else if El is TOptionElement then
    begin
      Value := Project.Expand(TOptionElement(El).Value);
      if Value <> '' then
        AOptions := AOptions + ' ' + Value;
    end;
  end;
end;

procedure TDelphiCompileTask.HandleCfg(const ASourceNoExt: string;
  var ARenamedCfg: string);
var
  CfgFile, WantCfg: string;
begin
  ARenamedCfg := '';
  if FUseCfg then
    Exit;
  // 不使用配置文件时：临时改名 source.cfg -> source.want.cfg
  CfgFile := ASourceNoExt + '.cfg';
  if not FileExists(CfgFile) then
  begin
    Log(Format('Should not use configuration files but could not rename "%s"',
      [CfgFile]), vlVerbose);
    Exit;
  end;
  WantCfg := ChangeFileExt(CfgFile, '.want.cfg');
  Log(Format('Renaming configuration file for %s', [CfgFile]), vlVerbose);
  if FileExists(WantCfg) then
    SysUtils.DeleteFile(WantCfg);
  if not RenameFile(CfgFile, WantCfg) then
    raise ETaskError.Create(Format('Could not rename configuration file: %s', [CfgFile]));
  ARenamedCfg := WantCfg;
end;

procedure TDelphiCompileTask.RestoreCfg(const ARenamedCfg: string);
var
  CfgFile: string;
begin
  if ARenamedCfg = '' then
    Exit;
  CfgFile := ChangeFileExt(ARenamedCfg, '.cfg');
  Log(Format('Restoring configuration file: %s', [CfgFile]), vlVerbose);
  if FileExists(CfgFile) then
    SysUtils.DeleteFile(CfgFile);
  if not RenameFile(ARenamedCfg, CfgFile) then
    LogError(Format('Could not restore configuration file: %s', [ARenamedCfg]));
end;

procedure TDelphiCompileTask.Execute;
var
  Exe, Cwd, Options, Args, Source, SourceNoExt: string;
  RenamedCfg: string;
  Proc: TChildProcess;
  I, Skip: Integer;
begin
  if FSource = '' then
    raise ETaskError.Create('source attribute is required');
  if FBasedir <> '' then
    Cwd := Project.ResolvePath(FBasedir)
  else
    Cwd := Project.BaseDir;
  Source := Project.ResolvePath(FSource, Cwd);
  if not FileExists(Source) then
    raise ETaskError.Create(Format('Could not find %s to compile', [FSource]));
  SourceNoExt := ChangeFileExt(Source, '');
  Exe := FindCompilerExe('dcc32.exe');
  Log(Format('source %s', [FSource]), vlVerbose);

  Options := BuildSwitchOptions;
  CollectChildOptions(Options);
  // 输出目录开关
  if FExeOutput <> '' then
    Options := Options + ' -E' + Project.ResolvePath(FExeOutput, Cwd);
  if FDcuOutput <> '' then
    Options := Options + ' -N' + Project.ResolvePath(FDcuOutput, Cwd);
  if FBplOutput <> '' then
    Options := Options + ' -LE' + Project.ResolvePath(FBplOutput, Cwd);
  if FDcpOutput <> '' then
    Options := Options + ' -LN' + Project.ResolvePath(FDcpOutput, Cwd);
  if FUseLibraryPath then
    Options := Options + ' -I"$(DELPHI)"';
  // arguments 属性与 arg 子元素（继承自 exec 语义）
  Args := BuildArguments;

  HandleCfg(SourceNoExt, RenamedCfg);
  try
    Log(Format('%s %s', [Exe, Options + ' ' + Args + ' ' + FSource]), vlVerbose);
    Proc := GetChildProcessClass.Create;
    try
      Proc.Executable := Exe;
      Proc.Parameters := Options;
      if Args <> '' then
        Proc.Parameters := Proc.Parameters + ' ' + Args;
      Proc.Parameters := Proc.Parameters + ' ' + FSource;
      Proc.CurrentDir := Cwd;
      Proc.Execute;

      Skip := FSkipLines;
      for I := 0 to Proc.Output.Count - 1 do
      begin
        if Skip > 0 then
        begin
          Dec(Skip);
          Continue;
        end;
        HandleLine(Proc.Output[I]);
      end;

      if FFailOnError and (Proc.ExitCode > FErrorLevel) then
        raise ETaskFailure.Create(Format('Exit code was %d', [Proc.ExitCode]));
    finally
      Proc.Free;
    end;
  finally
    RestoreCfg(RenamedCfg);
  end;
end;

{ TResourceCompileTask }

function TResourceCompileTask.HandleSpecialAttribute(const AName,
  AValue: string): Boolean;
begin
  if AnsiSameText(AName, 'file') then
  begin
    FFile := AValue;
    Result := True;
  end
  else
    Result := inherited HandleSpecialAttribute(AName, AValue);
end;

procedure TResourceCompileTask.Execute;
var
  Exe, Cwd, RCFile, ResFile, Options: string;
  Proc: TChildProcess;
  I, Skip: Integer;
begin
  if FFile = '' then
    raise ETaskError.Create('file attribute is required');
  if FBasedir <> '' then
    Cwd := Project.ResolvePath(FBasedir)
  else
    Cwd := Project.BaseDir;
  RCFile := Project.ResolvePath(FFile, Cwd);
  if not FileExists(RCFile) then
    raise ETaskError.Create(Format('Could not find %s to compile', [FFile]));
  if FOutput <> '' then
    ResFile := Project.ResolvePath(FOutput, Cwd)
  else
    ResFile := ChangeFileExt(RCFile, '.res');

  Exe := FindCompilerExe('brcc32.exe', True);
  Log(Format('source %s', [FFile]), vlVerbose);

  Options := '-fo' + ResFile;
  if BuildArguments <> '' then
    Options := Options + ' ' + BuildArguments;

  Proc := GetChildProcessClass.Create;
  try
    Proc.Executable := Exe;
    Proc.Parameters := Options + ' ' + '"' + RCFile + '"';
    Proc.CurrentDir := Cwd;
    Proc.Execute;

    Skip := FSkipLines;
    for I := 0 to Proc.Output.Count - 1 do
    begin
      if Skip > 0 then
      begin
        Dec(Skip);
        Continue;
      end;
      HandleLine(Proc.Output[I]);
    end;

    if FFailOnError and (Proc.ExitCode > FErrorLevel) then
      raise ETaskFailure.Create(Format('Exit code was %d', [Proc.ExitCode]));
  finally
    Proc.Free;
  end;
end;

initialization
  RegisterElement('dcc', TDelphiCompileTask, [TTarget, TProject]);
  RegisterElement('brcc', TResourceCompileTask, [TTarget, TProject]);
  RegisterElement('define', TDefineElement, [TCustomDelphiTask]);
  RegisterElement('option', TOptionElement, [TCustomDelphiTask]);
  RegisterElement('unitalias', TUnitAliasElement, [TCustomDelphiTask]);
  RegisterElement('usepackage', TUsePackageElement, [TCustomDelphiTask]);
  RegisterElement('warning', TWarningElement, [TCustomDelphiTask]);
end.
