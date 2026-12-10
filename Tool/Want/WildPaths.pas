{ WANT - A Build Management tool.
  WildPaths.pas - 路径处理工具（复刻原 lib/WildPaths.pas 的职责）。

  want 脚本中的路径统一使用 '/' 分隔符书写（Ant 风格），Windows 下执行时
  转换为 '\'。本单元同时提供通配符（* ? **）匹配支持。 }

{$I Want.inc}
unit WildPaths;

interface

uses
  SysUtils, Classes;

// '/''\'（Windows 系统路径）
function PathToSystem(const APath: string): string;
// '\' '/'
function PathToUniversal(const APath: string): string;
// 是否以盘符或 '\'、'/' 开头
function IsAbsolutePath(const APath: string): Boolean;
// 连接两段路径（处理分隔符）
function ConcatPaths(const ABase, ARelative: string): string;
// 折叠 './''..' 段（字符串级处理，不做磁盘访问）
function CleanPath(const APath: string): string;
// 归一化：分隔符转换 + CleanPath
function NormalizePath(const APath: string): string;
// 相对路径转绝对（APath 已是绝对则原样返回，仅归一化）
function MakeAbsolutePath(const ABase, APath: string): string;
// Path 相对 Base 的相对形式；不在 Base 下时返回原路径
function RelativePath(const ABase, APath: string): string;
// 是否包含通配符
function ContainsWildcards(const APath: string): Boolean;
// 单段文件名与掩码匹配（* ? 通配，不区分大小写）
function MatchFileName(const AName, AMask: string): Boolean;
// 相对路径与模式匹配（** 支持跨目录段，不区分大小写）
function MatchPath(const ARelative, APattern: string): Boolean;

implementation

function PathToSystem(const APath: string): string;
begin
  Result := StringReplace(APath, '/', PathDelim, [rfReplaceAll]);
end;

function PathToUniversal(const APath: string): string;
begin
  Result := StringReplace(APath, '\', '/', [rfReplaceAll]);
end;

function IsAbsolutePath(const APath: string): Boolean;
begin
  Result := (Length(APath) >= 2) and (APath[2] = ':');
  if not Result then
    Result := (Length(APath) >= 1) and
              ((APath[1] = '\') or (APath[1] = '/'));
end;

function ConcatPaths(const ABase, ARelative: string): string;
begin
  Result := CleanPath(Trim(ABase) + PathDelim + Trim(ARelative));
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
    Prefix := Copy(S, 1, 2); // 'X:'
    S := Copy(S, 3, MaxInt);
  end;
  // 保留开头连续 '/'（根路径）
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
        if OutParts.Count > 0 then
        begin
          if OutParts[OutParts.Count - 1] <> '..' then
          begin
            OutParts.Delete(OutParts.Count - 1);
            Continue;
          end;
        end;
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
    if (S <> '') and (S[Length(S)] = '/') then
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
    Result := CleanPath(CleanPath(ABase) + '/' + APath);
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

end.
