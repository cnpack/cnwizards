{ WANT - A Build Management tool.
  WantUtils.pas - 字符串、文件、环境与 INI 读写工具。

  替代原版取自 JALStrings / JclStrings / WantUtils 的部分。
  INI 读写 Windows 下走 GetPrivateProfileString（与原版 TIniFile 相同），
  FPC 非 Windows 构建提供纯 Pascal 等价实现，
  保证 INI 宏（问号开头）与 <ini> 任务在两种平台下行为一致。 }

{$I Want.inc}
unit WantUtils;

interface

uses
  SysUtils, Classes {$IFDEF MSWINDOWS}, Windows {$ENDIF};

{ 字符串辅助（D5 时代无 StrUtils，全部自带实现） }

// 替换所有出现（区分大小写）
function StrReplace(const AStr, AFrom, ATo: string): string;
// 不区分大小写的前缀/包含/后缀判断
function StrStartsText(const ASub, AStr: string): Boolean;
function StrContainsText(const ASub, AStr: string): Boolean;
function StrEndsText(const ASub, AStr: string): Boolean;
// 带起始下标的 Pos（原 WantUtils.StrSearch）
function StrSearch(const ASub, AStr: string; const AIndex: Integer = 1): Integer;
// 最后一次出现（原 JALStrings.StrLastPos）
function StrLastPos(const ASub, AStr: string): Integer;
// 按多个分隔符拆分，跳过空段
function Tokenize(const AStr: string; const ASeparators: string): TStringList;
// 按成对引号拆分命令行（POSIX 子进程用）
function SplitCommandLine(const ACmdLine: string): TStringList;
// 返回分隔符前的记号，余下部分留在 AStr（原 StrToken）
function StrToken(var AStr: string; ASeparator: Char): string;
// 按分隔符串拆分到 AList（原 StrToStrings）
procedure StrToStrings(const AStr, ASep: string; AList: TStrings);
// 去掉首尾引号（原 StrTrimQuotes）
function StrTrimQuotes(const AStr: string): string;

{ 环境变量 }

// 直接读环境变量
function GetEnvVar(const AName: string): string;
// 读环境变量并对值内的 %VAR% 做展开
// （原 GetEnvironmentVar(..., Expand=True)）
function GetEnvVarExpand(const AName: string): string;

{ file IO }

// 整个文件按字节读入字符串；不存在返回 False
function LoadFileToString(const AFileName: string; out AContent: string): Boolean;
// 写入/追加字符串到文件
function SaveStringToFile(const AContent, AFileName: string;
  AAppend: Boolean = False): Boolean;
// 确保目录存在
function ForceDir(const ADir: string): Boolean;

{ shell 执行 }

// 经系统 shell 执行，返回退出码（POSIX 辅助）
function RunShellCommand(const ACmdLine: string): Integer;

{ INI }

// 键不存在时返回的哨兵值
const
  IniMissingSentinel = '@WANT@MISSING@';

function IniReadString(const AFile, ASection, AKey: string): string;
procedure IniWriteString(const AFile, ASection, AKey, AValue: string);
procedure IniFlush(const AFile: string);

implementation

function StrReplace(const AStr, AFrom, ATo: string): string;
begin
  if AFrom = '' then
    Result := AStr
  else
    Result := SysUtils.StringReplace(AStr, AFrom, ATo, [rfReplaceAll]);
end;

function StrStartsText(const ASub, AStr: string): Boolean;
begin
  Result := (ASub <> '') and
            (Pos(AnsiUpperCase(ASub), AnsiUpperCase(AStr)) = 1);
end;

function StrContainsText(const ASub, AStr: string): Boolean;
begin
  Result := (ASub <> '') and
            (Pos(AnsiUpperCase(ASub), AnsiUpperCase(AStr)) > 0);
end;

function StrEndsText(const ASub, AStr: string): Boolean;
var
  Sub, S: string;
begin
  Sub := AnsiUpperCase(ASub);
  S := AnsiUpperCase(AStr);
  Result := (Sub <> '') and (Length(S) >= Length(Sub)) and
            (Copy(S, Length(S) - Length(Sub) + 1, MaxInt) = Sub);
end;

function StrSearch(const ASub, AStr: string; const AIndex: Integer): Integer;
var
  I, J, K: Integer;
  Matched: Boolean;
begin
  Result := 0;
  if (ASub = '') or (AIndex < 1) then
    Exit;
  I := AIndex;
  while I + Length(ASub) - 1 <= Length(AStr) do
  begin
    Matched := True;
    for K := 1 to Length(ASub) do
    begin
      if AStr[I + K - 1] <> ASub[K] then
      begin
        Matched := False;
        Break;
      end;
    end;
    if Matched then
    begin
      Result := I;
      Exit;
    end;
    Inc(I);
  end;
  J := 0; // 消除部分编译器的未使用告警
  if J > 0 then
    Exit;
end;

function StrLastPos(const ASub, AStr: string): Integer;
var
  I: Integer;
begin
  Result := 0;
  I := Length(AStr) - Length(ASub) + 1;
  while I >= 1 do
  begin
    if Copy(AStr, I, Length(ASub)) = ASub then
    begin
      Result := I;
      Exit;
    end;
    Dec(I);
  end;
end;

function Tokenize(const AStr: string; const ASeparators: string): TStringList;
var
  Start, I: Integer;
begin
  Result := TStringList.Create;
  Start := 0;
  for I := 1 to Length(AStr) do
  begin
    if Pos(AStr[I], ASeparators) > 0 then
    begin
      if Start > 0 then
      begin
        Result.Add(Trim(Copy(AStr, Start, I - Start)));
        Start := 0;
      end;
    end
    else if Start = 0 then
      Start := I;
  end;
  if Start > 0 then
    Result.Add(Trim(Copy(AStr, Start, MaxInt)));
end;

procedure StrToStrings(const AStr, ASep: string; AList: TStrings);
var
  I, L: Integer;
  S, Left: string;
begin
  AList.Clear;
  S := AStr;
  L := Length(ASep);
  I := Pos(ASep, S);
  while I > 0 do
  begin
    Left := Copy(S, 1, I - 1);
    AList.Add(Left);
    Delete(S, 1, I + L - 1);
    I := Pos(ASep, S);
  end;
  if S <> '' then
    AList.Add(S);
end;

function StrToken(var AStr: string; ASeparator: Char): string;
var
  I: Integer;
begin
  I := Pos(ASeparator, AStr);
  if I <> 0 then
  begin
    Result := Copy(AStr, 1, I - 1);
    Delete(AStr, 1, I);
  end
  else
  begin
    Result := AStr;
    AStr := '';
  end;
end;

function SplitCommandLine(const ACmdLine: string): TStringList;
var
  I: Integer;
  InQuote, HaveToken: Boolean;
  Token: string;
begin
  Result := TStringList.Create;
  InQuote := False;
  HaveToken := False;
  Token := '';
  for I := 1 to Length(ACmdLine) do
  begin
    if ACmdLine[I] = '"' then
    begin
      InQuote := not InQuote;
      HaveToken := True;
    end
    else if (ACmdLine[I] = ' ') and not InQuote then
    begin
      if HaveToken then
      begin
        Result.Add(Token);
        Token := '';
        HaveToken := False;
      end;
    end
    else
    begin
      Token := Token + ACmdLine[I];
      HaveToken := True;
    end;
  end;
  if HaveToken then
    Result.Add(Token);
end;

function StrTrimQuotes(const AStr: string): string;
begin
  Result := Trim(AStr);
  if (Length(Result) >= 2) and (Result[1] = '"') and
     (Result[Length(Result)] = '"') then
    Result := Copy(Result, 2, Length(Result) - 2);
end;

function GetEnvVar(const AName: string): string;
begin
  Result := SysUtils.GetEnvironmentVariable(AName);
end;

function GetEnvVarExpand(const AName: string): string;
begin
  Result := SysUtils.GetEnvironmentVariable(AName);
  if Result <> '' then
  begin
    {$IFDEF MSWINDOWS}
    SetLength(Result, ExpandEnvironmentStrings(PChar(Result), nil, 0));
    if Length(Result) > 0 then
    begin
      ExpandEnvironmentStrings(PChar(SysUtils.GetEnvironmentVariable(AName)),
        PChar(Result), Length(Result));
      SetLength(Result, StrLen(PChar(Result)));
      Result := TrimRight(Result);
    end;
    {$ENDIF}
  end;
end;

function LoadFileToString(const AFileName: string; out AContent: string): Boolean;
var
  Stream: TFileStream;
  Count: Integer;
begin
  Result := False;
  AContent := '';
  if not FileExists(AFileName) then
    Exit;
  Stream := TFileStream.Create(AFileName, fmOpenRead or fmShareDenyNone);
  try
    Count := Stream.Size;
    SetLength(AContent, Count);
    if Count > 0 then
      Stream.Read(AContent[1], Count);
    Result := True;
  finally
    Stream.Free;
  end;
end;

function SaveStringToFile(const AContent, AFileName: string;
  AAppend: Boolean): Boolean;
var
  Stream: TFileStream;
  Mode: Word;
begin
  Result := False;
  if AAppend and FileExists(AFileName) then
    Mode := fmOpenReadWrite or fmShareDenyWrite
  else
    Mode := fmCreate;
  try
    Stream := TFileStream.Create(AFileName, Mode);
    try
      if AAppend and (Stream.Size > 0) then
        Stream.Seek(0, soFromEnd);
      if Length(AContent) > 0 then
        Stream.Write(AContent[1], Length(AContent));
      Result := True;
    finally
      Stream.Free;
    end;
  except
    Result := False;
  end;
end;

function ForceDir(const ADir: string): Boolean;
begin
  Result := DirectoryExists(ADir);
  if not Result then
    Result := ForceDirectories(ADir);
end;

{$IFDEF MSWINDOWS}

function RunShellCommand(const ACmdLine: string): Integer;
var
  SI: TStartupInfo;
  PI: TProcessInformation;
  Cmd: string;
  Code: DWord;
begin
  Cmd := 'cmd.exe /c ' + ACmdLine;
  FillChar(SI, SizeOf(SI), 0);
  SI.cb := SizeOf(SI);
  SI.wShowWindow := SW_HIDE;
  SI.dwFlags := STARTF_USESHOWWINDOW;
  FillChar(PI, SizeOf(PI), 0);
  if not CreateProcess(nil, PChar(Cmd), nil, nil, False, CREATE_NO_WINDOW,
      nil, nil, SI, PI) then
    Result := 127
  else
  begin
    WaitForSingleObject(PI.hProcess, INFINITE);
    GetExitCodeProcess(PI.hProcess, Code);
    Result := Integer(Code);
    CloseHandle(PI.hProcess);
    CloseHandle(PI.hThread);
  end;
end;

function IniReadString(const AFile, ASection, AKey: string): string;
var
  Buf: array[0..4095] of Char;
  Len: Integer;
begin
  Len := Windows.GetPrivateProfileString(PChar(ASection), PChar(AKey),
    IniMissingSentinel, Buf, SizeOf(Buf), PChar(AFile));
  SetString(Result, Buf, Len);
end;

procedure IniWriteString(const AFile, ASection, AKey, AValue: string);
begin
  Windows.WritePrivateProfileString(PChar(ASection), PChar(AKey),
    PChar(AValue), PChar(AFile));
end;

procedure IniFlush(const AFile: string);
begin
  // 空节/键强制刷出 WritePrivateProfileString 的缓存
  Windows.WritePrivateProfileString(nil, nil, nil, PChar(AFile));
end;

{$ELSE}

{ 非 Windows：纯 Pascal 实现的 INI 读写 }

function CSystem(const ACmd: PAnsiChar): Integer; cdecl; external 'c' name 'system';

function RunShellCommand(const ACmdLine: string): Integer;
begin
  Result := CSystem(PChar(ACmdLine));
end;

procedure IniReadAll(const AFile: string; ALines: TStrings);
begin
  if FileExists(AFile) then
    ALines.LoadFromFile(AFile)
  else
    ALines.Clear;
end;

procedure IniWriteAll(const AFile: string; ALines: TStrings);
begin
  ALines.SaveToFile(AFile);
end;

function IniReadString(const AFile, ASection, AKey: string): string;
var
  Lines: TStringList;
  I, P: Integer;
  InSection: Boolean;
  Line, Name, Value: string;
begin
  Result := IniMissingSentinel;
  Lines := TStringList.Create;
  try
    IniReadAll(AFile, Lines);
    InSection := False;
    for I := 0 to Lines.Count - 1 do
    begin
      Line := Trim(Lines[I]);
      if (Line <> '') and (Line[1] = ';') then
        Continue;
      if (Length(Line) >= 2) and (Line[1] = '[') and (Line[Length(Line)] = ']') then
      begin
        InSection := AnsiSameText(Copy(Line, 2, Length(Line) - 2), ASection);
        Continue;
      end;
      if not InSection then
        Continue;
      P := Pos('=', Line);
      if P = 0 then
        Continue;
      Name := Trim(Copy(Line, 1, P - 1));
      if AnsiSameText(Name, AKey) then
      begin
        Value := Trim(Copy(Line, P + 1, MaxInt));
        if (Length(Value) >= 2) and (Value[1] = '"') and
           (Value[Length(Value)] = '"') then
          Value := Copy(Value, 2, Length(Value) - 2);
        Result := Value;
        Break;
      end;
    end;
    if Result = IniMissingSentinel then
      Result := IniMissingSentinel;
  finally
    Lines.Free;
  end;
end;

procedure IniWriteString(const AFile, ASection, AKey, AValue: string);
var
  Lines: TStringList;
  I, P: Integer;
  SectionIdx, KeyIdx: Integer;
  InSection: Boolean;
  Line, Name: string;
begin
  Lines := TStringList.Create;
  try
    IniReadAll(AFile, Lines);
    SectionIdx := -1;
    KeyIdx := -1;
    InSection := False;
    for I := 0 to Lines.Count - 1 do
    begin
      Line := Trim(Lines[I]);
      if (Length(Line) >= 2) and (Line[1] = '[') and (Line[Length(Line)] = ']') then
      begin
        if InSection and (KeyIdx < 0) then
        begin
          KeyIdx := I;
          Break;
        end;
        InSection := AnsiSameText(Copy(Line, 2, Length(Line) - 2), ASection);
        if InSection then
          SectionIdx := I;
      end
      else if InSection then
      begin
        P := Pos('=', Line);
        if P > 0 then
        begin
          Name := Trim(Copy(Line, 1, P - 1));
          if AnsiSameText(Name, AKey) then
          begin
            KeyIdx := I;
            Break;
          end;
        end;
      end;
    end;

    if (SectionIdx < 0) then
    begin
      if (Lines.Count > 0) and (Trim(Lines[Lines.Count - 1]) <> '') then
        Lines.Add('');
      Lines.Add('[' + ASection + ']');
      Lines.Add(AKey + '=' + AValue);
    end
    else if KeyIdx < 0 then
      Lines.Insert(SectionIdx + 1, AKey + '=' + AValue)
    else
      Lines[KeyIdx] := AKey + '=' + AValue;
    IniWriteAll(AFile, Lines);
  finally
    Lines.Free;
  end;
end;

procedure IniFlush(const AFile: string);
begin
  // 纯 Pascal 实现总是即时落盘
end;

{$ENDIF}

end.
