{ WANT - A Build Management tool.
  FileTasks.pas - 文件集与文件操作（复刻原 FileTasks.pas 中
  CnWizards 构建用到的行为）。

  元素：copy / move / delete / mkdir / touch，文件集子元素
  include / exclude（模式支持 '*'、'?' 与跨目录的 '**'）。
  默认排除：**/%*%、**/*.bak、**/dunit.ini。消息复刻原版
  （'fileset basepath=%s'、'nothing to delete'、' %4d files from %s'、
  'del <路径>'、'to %s'、'<源> -> <目标>'）。 }

{$I Want.inc}
unit FileTasks;

interface

uses
  SysUtils, Classes, WantClasses, WildPaths, WantUtils;

type
  TIncludeElement = class(TScriptElement)
  end;

  TExcludeElement = class(TScriptElement)
  end;

  { 文件集基础：include/exclude 模式保存在元素 Name 中 }
  TFileSetTask = class(TTask)
  private
    FDir: string;
    FDefaultExcludes: Boolean;
  protected
    // 文件集基准目录（Dir 展开并绝对化；Dir 为空时用工程 basedir）
    function GetBaseDir: string;
    // 扫描文件集，AFiles 收集绝对路径文件名（去重）
    procedure CollectFileList(AFiles: TStrings);
    procedure ExpandPattern(const APattern: string; AExcludes: TStrings;
      ABaseDir: string; AFiles: TStrings);
    procedure WalkFiles(const ADir: string; AFiles: TStrings);
    function IsExcluded(const AFileName, ARelative: string;
      AExcludes: TStrings): Boolean;
  public
    constructor Create; override;
  published
    property Dir: string read FDir write FDir;
    property DefaultExcludes: Boolean read FDefaultExcludes write FDefaultExcludes;
  end;

  TMkDirTask = class(TTask)
  private
    FDir: string;
  public
    procedure Execute; override;
  published
    property Dir: string read FDir write FDir;
  end;

  TTouchTask = class(TTask)
  private
    FTouchFile: string;
  public
    procedure Execute; override;
    function HandleSpecialAttribute(const AName, AValue: string): Boolean; override;
  end;

  TDeleteTask = class(TFileSetTask)
  private
    FFile: string;
    FDeleteReadOnly: Boolean;
  public
    procedure Execute; override;
    function HandleSpecialAttribute(const AName, AValue: string): Boolean; override;
  published
    property DeleteReadOnly: Boolean read FDeleteReadOnly write FDeleteReadOnly;
  end;

  TMoveCopyTask = class(TFileSetTask)
  private
    FToFile: string;
    FToDir: string;
  protected
    procedure CopyOne(const AFrom, ATo: string);
    function DestFor(const AFileName: string): string;
    procedure AfterCopy(AFiles: TStrings); virtual;
  public
    procedure Execute; override;
  published
    property ToFile: string read FToFile write FToFile;
    property ToDir: string read FToDir write FToDir;
  end;

  TCopyTask = class(TMoveCopyTask)
  end;

  TMoveTask = class(TMoveCopyTask)
  protected
    procedure AfterCopy(AFiles: TStrings); override;
  end;

implementation

const
  DefaultExcludePatterns: array[0..2] of string =
    ('**/%*%', '**/*.bak', '**/dunit.ini');

{ TFileSetTask }

constructor TFileSetTask.Create;
begin
  inherited Create;
  FDefaultExcludes := True;
end;

function TFileSetTask.GetBaseDir: string;
begin
  if FDir = '' then
    Result := Project.GetBasePath
  else
    Result := Project.ResolvePath(FDir);
end;

procedure TFileSetTask.CollectFileList(AFiles: TStrings);
var
  Base: string;
  I: Integer;
  Includes, Excludes: TStringList;
begin
  Base := GetBaseDir;
  Log(Format('fileset basepath=%s', [Base]), vlDebug);
  Includes := TStringList.Create;
  Excludes := TStringList.Create;
  try
    for I := 0 to ChildCount - 1 do
    begin
      if Child[I] is TIncludeElement then
        Includes.Add(Project.Expand(Child[I].Name))
      else if Child[I] is TExcludeElement then
        Excludes.Add(Project.Expand(Child[I].Name));
    end;
    // 原版 delete：给了 dir 但无显式文件集 -> dir/**
    if (Includes.Count = 0) and (FDir <> '') then
      Includes.Add(PathToUniversal(FDir) + '/**');
    if FDefaultExcludes then
      for I := Low(DefaultExcludePatterns) to High(DefaultExcludePatterns) do
        Excludes.Add(DefaultExcludePatterns[I]);

    AFiles.Clear;
    for I := 0 to Includes.Count - 1 do
      if Includes[I] <> '' then
        ExpandPattern(Includes[I], Excludes, Base, AFiles);
  finally
    Includes.Free;
    Excludes.Free;
  end;
end;

procedure TFileSetTask.ExpandPattern(const APattern: string;
  AExcludes: TStrings; ABaseDir: string; AFiles: TStrings);
var
  Pattern, DirPart, MaskPart: string;
  RelTemplate, FullPattern: string;
  WalkBase: string;
  P, R: Integer;
  Info: TSearchRec;
  FileName, Rel: string;
  FileList: TStringList;
  I: Integer;
begin
  Pattern := PathToSystem(Project.Expand(APattern));
  if not IsAbsolutePath(Pattern) then
    Pattern := MakeAbsolutePath(ABaseDir, Pattern);

  // 无通配符：单个文件
  if not ContainsWildcards(Pattern) then
  begin
    if FileExists(Pattern) then
    begin
      Rel := RelativePath(ABaseDir, Pattern);
      if not IsExcluded(Pattern, Rel, AExcludes) then
        if AFiles.IndexOf(Pattern) < 0 then
          AFiles.Add(Pattern);
    end;
    Exit;
  end;

  // 拆分目录部分与掩码部分
  P := Length(Pattern);
  while (P > 0) and (Pattern[P] <> PathDelim) do
    Dec(P);
  DirPart := Copy(Pattern, 1, P - 1);
  MaskPart := Copy(Pattern, P + 1, MaxInt);
  if DirPart = '' then
    DirPart := '.';

  if Pos('**', DirPart) > 0 then
  begin
    // '**' 跨目录：遍历 '**' 之前的固定部分
    WalkBase := DirPart;
    P := Pos('**', WalkBase);
    WalkBase := Copy(WalkBase, 1, P - 1);
    if (WalkBase <> '') and (WalkBase[Length(WalkBase)] = PathDelim) then
      SetLength(WalkBase, Length(WalkBase) - 1);
    WalkBase := CleanPath(WalkBase);
    // '**' 之后的剩余目录段
    RelTemplate := DirPart;
    P := Pos('**', RelTemplate);
    RelTemplate := Copy(RelTemplate, P + 2, MaxInt);
    while (RelTemplate <> '') and (RelTemplate[1] = PathDelim) do
      RelTemplate := Copy(RelTemplate, 2, MaxInt);
    // 相对遍历根的匹配模式，隐含 '**' 前缀
    FullPattern := '**';
    if RelTemplate <> '' then
      FullPattern := FullPattern + PathDelim + RelTemplate;
    FullPattern := FullPattern + PathDelim + MaskPart;

    FileList := TStringList.Create;
    try
      WalkFiles(WalkBase, FileList);
      for I := 0 to FileList.Count - 1 do
      begin
        FileName := FileList[I];
        Rel := RelativePath(ABaseDir, FileName);
        if MatchPath(RelativePath(WalkBase, FileName), FullPattern) and
           not IsExcluded(FileName, Rel, AExcludes) then
          if AFiles.IndexOf(FileName) < 0 then
            AFiles.Add(FileName);
      end;
    finally
      FileList.Free;
    end;
  end
  else
  begin
    // 单层目录通配
    R := FindFirst(DirPart + PathDelim + '*', faAnyFile, Info);
    try
      while R = 0 do
      begin
        if (Info.Attr and faDirectory) = 0 then
        begin
          FileName := DirPart + PathDelim + Info.Name;
          if MatchFileName(Info.Name, MaskPart) then
          begin
            Rel := RelativePath(ABaseDir, FileName);
            if not IsExcluded(FileName, Rel, AExcludes) then
              if AFiles.IndexOf(FileName) < 0 then
                AFiles.Add(FileName);
          end;
        end;
        R := FindNext(Info);
      end;
    finally
      FindClose(Info);
    end;
  end;
end;

procedure TFileSetTask.WalkFiles(const ADir: string; AFiles: TStrings);
var
  Info: TSearchRec;
  R: Integer;
  Sub: string;
begin
  R := FindFirst(ADir + PathDelim + '*', faAnyFile, Info);
  try
    while R = 0 do
    begin
      if (Info.Name <> '.') and (Info.Name <> '..') then
      begin
        if (Info.Attr and faDirectory) <> 0 then
        begin
          Sub := ADir + PathDelim + Info.Name;
          WalkFiles(Sub, AFiles);
        end
        else
          AFiles.Add(ADir + PathDelim + Info.Name);
      end;
      R := FindNext(Info);
    end;
  finally
    FindClose(Info);
  end;
end;

function TFileSetTask.IsExcluded(const AFileName, ARelative: string;
  AExcludes: TStrings): Boolean;
var
  I: Integer;
begin
  Result := False;
  for I := 0 to AExcludes.Count - 1 do
    if MatchPath(ARelative, AExcludes[I]) or
       MatchFileName(ExtractFileName(AFileName), AExcludes[I]) then
    begin
      Result := True;
      Exit;
    end;
end;

{ TMkDirTask }

procedure TMkDirTask.Execute;
var
  Dir: string;
begin
  Dir := PathToSystem(ToAbsolutePath(FDir));
  Log('creating dir ' + Dir, vlVerbose);
  if FDir = '' then
    TaskError('<dir> attribute not set');
  if not DirectoryExists(Dir) then
  begin
    if FileExists(Dir) then
      TaskFailure(Format('cannot create dir %s. A file is in the way.', [FDir]));
    Log(ToRelativePath(FDir));
    ForceDirectories(Dir);
    if not DirectoryExists(Dir) then
      TaskFailure(Format('cannot create dir %s.', [FDir]));
  end;
end;

{ TTouchTask }

function TTouchTask.HandleSpecialAttribute(const AName,
  AValue: string): Boolean;
begin
  Result := True;
  if AnsiSameText(AName, 'file') then
    FTouchFile := AValue
  else
    Result := inherited HandleSpecialAttribute(AName, AValue);
end;

procedure TTouchTask.Execute;
var
  FileName: string;
  Stream: TFileStream;
begin
  if FTouchFile = '' then
    TaskError('<file> attribute not set');
  FileName := PathToSystem(Project.ResolvePath(FTouchFile));
  if FileExists(FileName) then
  begin
    Stream := TFileStream.Create(FileName, fmOpenReadWrite or fmShareDenyNone);
    try
      FileSetDate(Stream.Handle, DateTimeToFileDate(Now));
    finally
      Stream.Free;
    end;
  end
  else
    StringToFile(FileName, '');
end;

{ TDeleteTask }

function TDeleteTask.HandleSpecialAttribute(const AName,
  AValue: string): Boolean;
begin
  Result := True;
  if AnsiSameText(AName, 'file') then
    FFile := AValue
  else
    Result := inherited HandleSpecialAttribute(AName, AValue);
end;

procedure TDeleteTask.Execute;
var
  Files: TStringList;
  Base: string;
  I: Integer;
  FileName: string;
  Attr: Integer;
  Failed: string;
begin
  Files := TStringList.Create;
  try
    Base := GetBaseDir;
    if FFile <> '' then
    begin
      FileName := Project.ResolvePath(FFile);
      if FileExists(FileName) then
        Files.Add(FileName)
      else
      begin
        Log('nothing to delete', vlVerbose);
        Exit;
      end;
    end
    else
    begin
      CollectFileList(Files);
      if Files.Count = 0 then
      begin
        Log('nothing to delete', vlVerbose);
        Exit;
      end;
      if FDir <> '' then
        Log(Format(' %4d files from %s', [Files.Count, ToRelativePath(FDir)]))
      else
        Log(Format(' %4d files from %s', [Files.Count, ToRelativePath(Base)]));
    end;

    Failed := '';
    for I := 0 to Files.Count - 1 do
    begin
      FileName := Files[I];
      Log('del ' + FileName, vlVerbose);
      // 不允许删除文件集基准目录之外的文件
      if (FDir <> '') and (RelativePath(Base, FileName) = FileName) then
        raise ETaskError.Create(Format('Will not scratch %s outside of %s',
          [FileName, Base]));
      Attr := FileGetAttr(FileName);
      if (Attr >= 0) and ((Attr and faReadOnly) <> 0) then
      begin
        if FDeleteReadOnly then
          FileSetAttr(FileName, Attr and (not faReadOnly))
        else
        begin
          if Failed = '' then
            Failed := FileName;
          Continue;
        end;
      end;
      if not SysUtils.DeleteFile(FileName) then
      begin
        if Failed = '' then
          Failed := FileName;
      end;
    end;
    if Failed <> '' then
      TaskFailure(Format('Could not delete %s', [Failed]));
  finally
    Files.Free;
  end;
end;

{ TMoveCopyTask }

procedure TMoveCopyTask.CopyOne(const AFrom, ATo: string);
var
  Src, Dst: TFileStream;
  Age: LongInt;
begin
  ForceDirectories(ExtractFilePath(ATo));
  Src := TFileStream.Create(AFrom, fmOpenRead or fmShareDenyWrite);
  try
    Dst := TFileStream.Create(ATo, fmCreate);
    try
      Dst.CopyFrom(Src, Src.Size);
    finally
      Dst.Free;
    end;
  finally
    Src.Free;
  end;
  // 保留原始时间戳
  Age := FileAge(AFrom);
  if Age >= 0 then
  begin
    Dst := TFileStream.Create(ATo, fmOpenReadWrite or fmShareDenyNone);
    try
      FileSetDate(Dst.Handle, Age);
    finally
      Dst.Free;
    end;
  end;
end;

function TMoveCopyTask.DestFor(const AFileName: string): string;
var
  Base: string;
begin
  if FToFile <> '' then
    Result := FToFile
  else
  begin
    Base := GetBaseDir;
    Result := FToDir + PathDelim + RelativePath(Base, AFileName);
  end;
end;

procedure TMoveCopyTask.AfterCopy(AFiles: TStrings);
begin
end;

procedure TMoveCopyTask.Execute;
var
  Files: TStringList;
  I: Integer;
  Dest: string;
begin
  if (FToFile = '') and (FToDir = '') then
    TaskError('todir or tofile attribute is required');
  Files := TStringList.Create;
  try
    CollectFileList(Files);
    // Original behavior: an empty fileset is silently skipped, no error raised
    if FToFile <> '' then
    begin
      FToFile := Project.ResolvePath(FToFile);
      Dest := FToFile;
    end
    else
    begin
      FToDir := Project.ResolvePath(FToDir);
      Dest := FToDir;
    end;

    Log(Format('to %s', [ToRelativePath(FToDir)]));
    for I := 0 to Files.Count - 1 do
    begin
      if FToDir <> '' then
        Dest := DestFor(Files[I]);
      Log(Format(' %s -> %s', [Files[I], Dest]), vlVerbose);
      try
        CopyOne(Files[I], Dest);
      except
        on E: Exception do
          TaskFailure(Format('could not copy %s to %s', [Files[I], Dest]));
      end;
    end;
    AfterCopy(Files);
  finally
    Files.Free;
  end;
end;

{ TMoveTask }

procedure TMoveTask.AfterCopy(AFiles: TStrings);
var
  I: Integer;
begin
  for I := 0 to AFiles.Count - 1 do
    if not SysUtils.DeleteFile(AFiles[I]) then
      TaskFailure(Format('Could not move %s to %s',
        [AFiles[I], DestFor(AFiles[I])]));
end;

initialization
  RegisterElement('include', TIncludeElement, [TFileSetTask]);
  RegisterElement('exclude', TExcludeElement, [TFileSetTask]);
  RegisterElement('mkdir', TMkDirTask, [TTarget, TProject]);
  RegisterElement('touch', TTouchTask, [TTarget, TProject]);
  RegisterElement('delete', TDeleteTask, [TTarget, TProject]);
  RegisterElement('copy', TCopyTask, [TTarget, TProject]);
  RegisterElement('move', TMoveTask, [TTarget, TProject]);
end.
