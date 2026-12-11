{ WANT - A Build Management tool.
  WildPaths.pas - 路径处理与通配符匹配。

  复刻原 lib/WildPaths.pas 的约定：
  - want 路径统一用 '/' 分隔符，系统路径用 '\'（Windows）；
  - ToSystemPath / ToPath 互转；
  - Wild() 按路径段递归匹配文件系统，返回排序后的 want 路径列表；
  - CurrentDir / ChangeDir 以 want 路径形式管理进程当前目录
    （ChangeDir 用于让任务 / exec 获得各自 basedir 的工作目录）；
  - StringToFile / FileToString / MoveFile / CopyFile 等文件操作。 }

{$I Want.inc}
unit WildPaths;

interface

uses
  SysUtils, Classes;

type
  TPaths = array of string;

// '/' <-> '\' conversions
function PathToSystem(const APath: string): string;
function PathToUniversal(const APath: string): string;
// want 路径 <-> 系统路径（沿用原版别名）
function ToSystemPath(const APath: string): string;
function ToPath(const ASystemPath: string): string;

// absolute if drive letter or leading '/' or '\'
function IsAbsolutePath(const APath: string): Boolean;
function PathIsAbsolute(const APath: string): Boolean;

// 连接两段路径（不访问磁盘）
function ConcatPaths(const ABase, ARelative: string): string;
function PathConcat(const APath1, APath2: string): string;
// 折叠 './' 与 '..' 段（字符串级处理）
function CleanPath(const APath: string): string;
// 归一化：分隔符转换 + CleanPath
function NormalizePath(const APath: string): string;
// 相对 ABase 把 APath 绝对化（已是绝对路径则原样）
function MakeAbsolutePath(const ABase, APath: string): string;
// APath 相对 ABase 的形式；不在其下时保持原样
function RelativePath(const ABase, APath: string): string;

// 文件名部分 / 目录部分 / 上级路径（want 路径语义）
function PathFile(const APath: string): string;
function PathDir(const APath: string): string;
function SuperPath(const APath: string): string;

// 进程当前目录（want 路径形式）
function GetCurrentDirStr: string;
function ChangeDir(const APath: string; AVerify: Boolean = True): Boolean;

// 存在性检查（want 路径输入）
function PathExists(const APath: string): Boolean;
function PathIsDir(const APath: string): Boolean;
function PathIsFile(const APath: string): Boolean;

// 通配符辅助
function ContainsWildcards(const APath: string): Boolean;
// 单段文件名与掩码匹配（* ? 通配，不区分大小写）
function MatchFileName(const AName, AMask: string): Boolean;
// 相对路径与模式匹配（** 支持跨目录段，不区分大小写）
function MatchPath(const ARelative, APattern: string): Boolean;

// 在 ABasePath 下展开逗号分隔的模式列表，
// 返回排序后的 want 路径列表（复刻原版 Wild）
function Wild(const APattern: string; const ABasePath: string = ''): TPaths;

// 文件操作（want 路径输入）
function FileToString(const APath: string): string;
procedure StringToFile(const APath, AContent: string);
procedure CopyFile(const ASrc, ADst: string);
procedure MoveFile(const ASrc, ADst: string);

implementation

function PathToSystem(const APath: string): string;
begin
  Result := StringReplace(APath, '/', PathDelim, [rfReplaceAll]);
end;

function PathToUniversal(const APath: string): string;
begin
  Result := StringReplace(APath, '\', '/', [rfReplaceAll]);
end;

function ToSystemPath(const APath: string): string;
begin
  Result := PathToSystem(APath);
end;

function ToPath(const ASystemPath: string): string;
begin
  Result := PathToUniversal(ASystemPath);
end;

function IsAbsolutePath(const APath: string): Boolean;
begin
  Result := (Length(APath) >= 2) and (APath[2] = ':');
  if not Result then
    Result := (Length(APath) >= 1) and
              ((APath[1] = '\') or (APath[1] = '/'));
end;

function PathIsAbsolute(const APath: string): Boolean;
begin
  Result := IsAbsolutePath(APath);
end;

function ConcatPaths(const ABase, ARelative: string): string;
var
  Base, Rel: string;
begin
  Base := Trim(ABase);
  Rel := Trim(ARelative);
  if Base = '' then
    Result := CleanPath(Rel)
  else if Rel = '' then
    Result := CleanPath(Base)
  else if IsAbsolutePath(Rel) then
    Result := CleanPath(Rel)
  else
    Result := CleanPath(Base + '/' + Rel);
end;

function PathConcat(const APath1, APath2: string): string;
begin
  Result := ConcatPaths(APath1, APath2);
end;

function CleanPath(const APath: string): string;

  procedure SplitSlashes(const AStr: string; AList: TStrings);
  var
    Start, I: Integer;
  begin
    AList.Clear;
    Start := 1;
    for I := 1 to Length(AStr) do
      if AStr[I] = '/' then
      begin
        AList.Add(Copy(AStr, Start, I - Start));
        Start := I + 1;
      end;
    AList.Add(Copy(AStr, Start, MaxInt));
  end;

var
  Parts, OutParts: TStringList;
  I: Integer;
  Prefix: string;
  S, Part: string;
begin
  S := StringReplace(APath, '\', '/', [rfReplaceAll]);
  // 保留盘符前缀
  Prefix := '';
  if (Length(S) >= 2) and (S[2] = ':') then
  begin
    Prefix := Copy(S, 1, 2);
    S := Copy(S, 3, MaxInt);
  end;
  // 保留开头的斜杠（UNC 主机部分折叠）
  while (Length(S) >= 2) and (S[1] = '/') and (S[2] = '/') do
  begin
    Prefix := Prefix + '/';
    S := Copy(S, 2, MaxInt);
  end;
  if (Length(S) >= 1) and (S[1] = '/') then
  begin
    Prefix := Prefix + '/';
    S := Copy(S, 2, MaxInt);
  end;

  Parts := TStringList.Create;
  OutParts := TStringList.Create;
  try
    SplitSlashes(S, Parts);
    for I := 0 to Parts.Count - 1 do
    begin
      Part := Parts[I];
      if (Part = '') or (Part = '.') then
        Continue
      else if Part = '..' then
      begin
        if (OutParts.Count > 0) and (OutParts[OutParts.Count - 1] <> '..') then
          OutParts.Delete(OutParts.Count - 1)
        else
          OutParts.Add('..');
      end
      else
        OutParts.Add(Part);
    end;
    S := Prefix;
    for I := 0 to OutParts.Count - 1 do
    begin
      if I > 0 then
        S := S + '/';
      S := S + OutParts[I];
    end;
    if (Length(S) > 1) and (S[Length(S)] = '/') then
      SetLength(S, Length(S) - 1);
    Result := StringReplace(S, '/', PathDelim, [rfReplaceAll]);
  finally
    Parts.Free;
    OutParts.Free;
  end;
end;

function NormalizePath(const APath: string): string;
begin
  Result := CleanPath(APath);
end;

function MakeAbsolutePath(const ABase, APath: string): string;
begin
  if IsAbsolutePath(APath) then
    Result := CleanPath(APath)
  else
    Result := ConcatPaths(ABase, APath);
end;

function RelativePath(const ABase, APath: string): string;
var
  Base, Path: string;
begin
  Base := CleanPath(ABase);
  Path := CleanPath(APath);
  if Base = '' then
  begin
    Result := Path;
    Exit;
  end;
  if (Length(Path) > Length(Base)) and
     (Copy(Path, 1, Length(Base)) = Base) and
     (Path[Length(Base) + 1] = PathDelim) then
    Result := Copy(Path, Length(Base) + 2, MaxInt)
  else
    Result := Path;
end;

function PathFile(const APath: string): string;
var
  I: Integer;
begin
  Result := APath;
  for I := Length(Result) downto 1 do
    if (Result[I] = '\') or (Result[I] = '/') then
    begin
      Result := Copy(Result, I + 1, MaxInt);
      Exit;
    end;
end;

function PathDir(const APath: string): string;
var
  I: Integer;
begin
  Result := APath;
  for I := Length(Result) downto 1 do
    if (Result[I] = '\') or (Result[I] = '/') then
    begin
      Result := Copy(Result, 1, I - 1);
      Exit;
    end;
  Result := '';
end;

function SuperPath(const APath: string): string;
begin
  Result := PathDir(CleanPath(APath));
end;

function GetCurrentDirStr: string;
begin
  Result := PathToUniversal(GetCurrentDir);
end;

function ChangeDir(const APath: string; AVerify: Boolean): Boolean;
var
  S: string;
begin
  Result := True;
  if APath = '' then
    Exit;
  S := PathToSystem(MakeAbsolutePath(GetCurrentDirStr, APath));
  if not IsAbsolutePath(APath) then
    S := PathToSystem(APath);
  if AVerify and not DirectoryExists(S) then
    Result := False
  else
    SysUtils.SetCurrentDir(S);
end;

function PathExists(const APath: string): Boolean;
var
  S: string;
begin
  S := PathToSystem(APath);
  if not IsAbsolutePath(S) then
    S := PathToSystem(MakeAbsolutePath(GetCurrentDirStr, APath));
  Result := FileExists(S) or DirectoryExists(S);
end;

function PathIsDir(const APath: string): Boolean;
begin
  Result := DirectoryExists(PathToSystem(APath));
end;

function PathIsFile(const APath: string): Boolean;
begin
  Result := FileExists(PathToSystem(APath));
end;

function ContainsWildcards(const APath: string): Boolean;
begin
  Result := (Pos('*', APath) > 0) or (Pos('?', APath) > 0);
end;

function MatchFileName(const AName, AMask: string): Boolean;
var
  N, M: string;
  NP, MP, StarP, StarNP: Integer;
  Matched: Boolean;
begin
  // 经典带回溯的 * ? 匹配，不区分大小写
  N := AnsiUpperCase(AName);
  M := AnsiUpperCase(AMask);
  NP := 1;
  MP := 1;
  StarP := 0;
  StarNP := 0;
  Matched := True;
  while (NP <= Length(N)) and Matched do
  begin
    if (MP <= Length(M)) and ((M[MP] = '?') or (M[MP] = N[NP])) then
    begin
      Inc(NP);
      Inc(MP);
    end
    else if (MP <= Length(M)) and (M[MP] = '*') then
    begin
      StarP := MP;
      StarNP := NP;
      Inc(MP);
    end
    else if StarP > 0 then
    begin
      MP := StarP + 1;
      Inc(StarNP);
      NP := StarNP;
    end
    else
      Matched := False;
  end;
  if Matched then
    while (MP <= Length(M)) and (M[MP] = '*') do
      Inc(MP);
  Result := Matched and (MP > Length(M)) and (NP > Length(N));
end;

function MatchPath(const ARelative, APattern: string): Boolean;

  procedure SplitSegs(const AStr: string; AList: TStrings);
  var
    Start, I: Integer;
  begin
    AList.Clear;
    Start := 1;
    for I := 1 to Length(AStr) do
      if (AStr[I] = '\') or (AStr[I] = '/') then
      begin
        AList.Add(Copy(AStr, Start, I - Start));
        Start := I + 1;
      end;
    AList.Add(Copy(AStr, Start, MaxInt));
  end;

  function MatchFrom(PIdx, RIdx: Integer; PSegs, RSegs: TStrings): Boolean;
  begin
    if PIdx > PSegs.Count - 1 then
      Result := RIdx > RSegs.Count - 1
    else if PSegs[PIdx] = '**' then
    begin
      // '**' 匹配零个或多个路径段
      if MatchFrom(PIdx + 1, RIdx, PSegs, RSegs) then
        Result := True
      else if RIdx <= RSegs.Count - 1 then
        Result := MatchFrom(PIdx, RIdx + 1, PSegs, RSegs)
      else
        Result := False;
    end
    else if RIdx > RSegs.Count - 1 then
      Result := False
    else
      Result := MatchFileName(RSegs[RIdx], PSegs[PIdx]) and
                MatchFrom(PIdx + 1, RIdx + 1, PSegs, RSegs);
  end;

var
  PSegs, RSegs: TStringList;
begin
  PSegs := TStringList.Create;
  RSegs := TStringList.Create;
  try
    SplitSegs(AnsiUpperCase(StringReplace(APattern, '/', '\', [rfReplaceAll])), PSegs);
    SplitSegs(AnsiUpperCase(StringReplace(ARelative, '/', '\', [rfReplaceAll])), RSegs);
    Result := MatchFrom(0, 0, PSegs, RSegs);
  finally
    PSegs.Free;
    RSegs.Free;
  end;
end;

function Wild(const APattern: string; const ABasePath: string): TPaths;

  // 列出 ABase 下匹配 AMask 的名字（单层掩码），
  // ADirsOnly 仅取目录（原 FindPaths/FindDirs 语义）
  function FindPaths(const AMask, ABase: string; ADirsOnly: Boolean): TPaths;
  var
    Info: TSearchRec;
    R: Integer;
    Lookup: string;
    List: TStringList;
  begin
    Result := nil;
    Lookup := PathToSystem(MakeAbsolutePath(ABase, AMask));
    List := TStringList.Create;
    List.Sorted := True;
    List.Duplicates := dupIgnore;
    try
      R := FindFirst(Lookup, faAnyFile, Info);
      try
        while R = 0 do
        begin
          if (Info.Name <> '.') and (Info.Name <> '..') then
          begin
            if ADirsOnly then
            begin
              if (Info.Attr and faDirectory) <> 0 then
                List.Add(Info.Name);
            end
            else if (AMask = '**') or MatchFileName(Info.Name, AMask) then
              List.Add(Info.Name);
          end;
          R := FindNext(Info);
        end;
      finally
        FindClose(Info);
      end;
      SetLength(Result, List.Count);
      for R := 0 to List.Count - 1 do
        Result[R] := List[R];
    finally
      List.Free;
    end;
  end;

  // 递归分段匹配，复刻原 Wild(Files, Patterns,
  // BasePath, Index)：开头的非通配段并入基路径，
  // 最后一段选定条目，'**' 递归进入目录
  procedure WildSegs(AFiles: TStrings; ASegs: TStrings; AIndex: Integer;
    const ABase: string);
  var
    NewBase, Seg, NewFile: string;
    Matches: TPaths;
    I: Integer;
  begin
    if AIndex > ASegs.Count - 1 then
      Exit;
    NewBase := ABase;
    Seg := ASegs[AIndex];
    // 吸收除最后一段之外的所有非通配段
    while (AIndex < ASegs.Count - 1) and
          (not ContainsWildcards(Seg) or (Seg = '.')) do
    begin
      NewBase := ConcatPaths(NewBase, Seg);
      Inc(AIndex);
      Seg := ASegs[AIndex];
    end;
    if AIndex = ASegs.Count - 1 then
    begin
      // 最后一段：加入匹配条目（文件与目录）
      Matches := FindPaths(Seg, NewBase, False);
      for I := Low(Matches) to High(Matches) do
      begin
        NewFile := ConcatPaths(NewBase, Matches[I]);
        if AFiles.IndexOf(NewFile) < 0 then
          AFiles.Add(NewFile);
      end;
    end;
    if Seg = '**' then
    begin
      // '**' 可匹配零段，随后递归进入每个目录
      WildSegs(AFiles, ASegs, AIndex + 1, NewBase);
      Matches := FindPaths('*', NewBase, True);
      for I := Low(Matches) to High(Matches) do
        WildSegs(AFiles, ASegs, AIndex, ConcatPaths(NewBase, Matches[I]));
    end
    else if AIndex < ASegs.Count - 1 then
    begin
      // 按掩码匹配目录并下钻
      Matches := FindPaths(Seg, NewBase, True);
      for I := Low(Matches) to High(Matches) do
        WildSegs(AFiles, ASegs, AIndex + 1, ConcatPaths(NewBase, Matches[I]));
    end;
  end;

  procedure WildPattern(const APattern: string; const ABase: string;
    AFiles: TStrings);
  var
    Rest, Pat: string;
    Segs: TStringList;
    Start, I: Integer;
  begin
    // 逗号分隔的模式列表（原版 Wild 按 "," 拆分）
    Rest := APattern;
    while Rest <> '' do
    begin
      I := Pos(',', Rest);
      if I > 0 then
      begin
        Pat := Copy(Rest, 1, I - 1);
        Rest := Copy(Rest, I + 1, MaxInt);
      end
      else
      begin
        Pat := Rest;
        Rest := '';
      end;
      if Pat = '' then
        Continue;
      Segs := TStringList.Create;
      try
        Start := 1;
        for I := 1 to Length(Pat) do
          if (Pat[I] = '/') or (Pat[I] = '\') then
          begin
            Segs.Add(Copy(Pat, Start, I - Start));
            Start := I + 1;
          end;
        Segs.Add(Copy(Pat, Start, MaxInt));
        if IsAbsolutePath(Pat) then
          WildSegs(AFiles, Segs, 0, '')
        else
          WildSegs(AFiles, Segs, 0, ABase);
      finally
        Segs.Free;
      end;
    end;
  end;

var
  Files: TStringList;
  I: Integer;
begin
  Files := TStringList.Create;
  try
    Files.Sorted := True;
    Files.Duplicates := dupIgnore;
    WildPattern(APattern, ABasePath, Files);
    SetLength(Result, Files.Count);
    for I := 0 to Files.Count - 1 do
      Result[I] := Files[I];
  finally
    Files.Free;
  end;
end;

function FileToString(const APath: string): string;
var
  Stream: TFileStream;
  Count: Integer;
begin
  Result := '';
  Stream := TFileStream.Create(PathToSystem(APath), fmOpenRead or fmShareDenyNone);
  try
    Count := Stream.Size;
    SetLength(Result, Count);
    if Count > 0 then
      Stream.Read(Result[1], Count);
  finally
    Stream.Free;
  end;
end;

procedure StringToFile(const APath, AContent: string);
var
  Stream: TFileStream;
begin
  Stream := TFileStream.Create(PathToSystem(APath), fmCreate);
  try
    if Length(AContent) > 0 then
      Stream.Write(AContent[1], Length(AContent));
  finally
    Stream.Free;
  end;
end;

procedure CopyFile(const ASrc, ADst: string);
var
  Src, Dst: TFileStream;
begin
  ForceDirectories(PathToSystem(PathDir(ADst)));
  Src := TFileStream.Create(PathToSystem(ASrc), fmOpenRead or fmShareDenyWrite);
  try
    Dst := TFileStream.Create(PathToSystem(ADst), fmCreate);
    try
      Dst.CopyFrom(Src, Src.Size);
    finally
      Dst.Free;
    end;
  finally
    Src.Free;
  end;
end;

procedure MoveFile(const ASrc, ADst: string);
begin
  CopyFile(ASrc, ADst);
  SysUtils.DeleteFile(PathToSystem(ASrc));
end;

end.
