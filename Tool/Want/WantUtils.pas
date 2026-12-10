{ WANT - A Build Management tool.
  WantUtils.pas - 字符串、文件、环境与 INI 读写工具。

  复刻原 WantUtils.pas 及 JALStrings/JclStrings 中被用到的部分。
  INI 读写：Windows 下走 GetPrivateProfileString/WritePrivateProfileString，
  非 Windows 平台（FPC 构建用）提供纯 Pascal 等价实现，
  保证 ?(file:Sec:Key) 与 <ini> 任务在两种平台下行为一致。 }

{$I Want.inc}
unit WantUtils;

interface

uses
  SysUtils, Classes {$IFDEF MSWINDOWS}, Windows {$ENDIF};

{ 字符串辅助（D5 时代无 StrUtils，全部自带实现） }

// 替换所有出现的子串（区分大小写）
function StrReplace(const AStr, AFrom, ATo: string): string;
// 不区分大小写的 Starts/Contains/Ends
function StrStartsText(const ASub, AStr: string): Boolean;
function StrContainsText(const ASub, AStr: string): Boolean;
function StrEndsText(const ASub, AStr: string): Boolean;
// 按分隔字符拆分（保留顺序，空段跳过）；返回的 TStringList 由调用者释放
function Tokenize(const AStr: string; const ASeparators: string): TStringList;
// 按 '"' 成对拆分命令行为参数数组（POSIX 子进程使用）
function SplitCommandLine(const ACmdLine: string): TStringList;
// 首字母转大写
function WantCapitalize(const AStr: string): string;

{ 环境变量 }

function GetEnvVar(const AName: string): string;

{ 文件读写 }

// 按字节读取整个文件；成功返回 True
function LoadFileToString(const AFileName: string; out AContent: string): Boolean;
// 按字节写入整个文件（AAppend 为 True 时追加）
function SaveStringToFile(const AContent, AFileName: string; AAppend: Boolean = False): Boolean;
// 目录是否存在（递归确保，FileExists 处先删除同名文件冲突）
function ForceDir(const ADir: string): Boolean;

{ 系统执行 }

// 经系统 shell 执行命令行，返回等待状态（POSIX）或退出码（Windows）
function RunShellCommand(const ACmdLine: string): Integer;

// INI 读写：?(file:Sec:Key) 与 ini 任务共用

// 读取；键不存在返回 ASentinel 以区分空值
const
  IniMissingSentinel = '@WANT@MISSING@';
function IniReadString(const AFile, ASection, AKey: string): string;
procedure IniWriteString(const AFile, ASection, AKey, AValue: string);
// 强制将缓存写回磁盘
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

function WantCapitalize(const AStr: string): string;
begin
  if AStr = '' then
    Result := ''
  else
    Result := AnsiUpperCase(AStr[1]) + Copy(AStr, 2, MaxInt);
end;

function GetEnvVar(const AName: string): string;
begin
  Result := SysUtils.GetEnvironmentVariable(AName);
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

function SaveStringToFile(const AContent, AFileName: string; AAppend: Boolean): Boolean;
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
  // 传入空节/键强制刷新 WritePrivateProfileString 的内部缓存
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
  InSection, Found: Boolean;
  Line, Name, Value: string;
begin
  Result := IniMissingSentinel;
  Lines := TStringList.Create;
  try
    IniReadAll(AFile, Lines);
    InSection := False;
    Found := False;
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
        // 去除成对引号
        if (Length(Value) >= 2) and (Value[1] = '"') and (Value[Length(Value)] = '"') then
          Value := Copy(Value, 2, Length(Value) - 2);
        Result := Value;
        Found := True;
        Break;
      end;
    end;
    if not Found then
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
    // 定位节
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
          KeyIdx := I; // 节末尾插入点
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
      if Lines.Count > 0 then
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
