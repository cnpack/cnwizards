{ WANT - A Build Management tool.
  WantProcesses.pas - 子进程执行（复刻原 JalProcesses.pas + Win32Implementations 的职责）。

  Windows 下用 CreateProcess + 匿名管道捕获 stdout/stderr；
  POSIX（FPC 构建）下经 /bin/sh 重定向到临时文件再读取，
  两平台行为一致：Execute 后 Output 收集输出行，ExitCode 返回退出码。 }

{$I Want.inc}
unit WantProcesses;

interface

uses
  SysUtils, Classes, WantClasses, WantUtils, WildPaths
  {$IFDEF MSWINDOWS}, Windows {$ENDIF};

type
  TChildProcess = class
  public
    Executable: string;  // 可执行文件（绝对路径或 PATH 可解析的名字）
    Parameters: string;  // 参数串（原样传递）
    CurrentDir: string;  // 工作目录，'' 表示继承
    ExitCode: Integer;
    Output: TStringList; // 执行后收集的输出行
    constructor Create; virtual;
    function Execute: Boolean; virtual; abstract;
  end;

  TChildProcessClass = class of TChildProcess;

// 平台对应的子进程实现类
function GetChildProcessClass: TChildProcessClass;

implementation

var
  ProcessClass: TChildProcessClass = nil;

{ TChildProcess }

constructor TChildProcess.Create;
begin
  inherited Create;
  ExitCode := 0;
  Output := TStringList.Create;
end;

function GetChildProcessClass: TChildProcessClass;
begin
  Result := ProcessClass;
end;

{$IFDEF MSWINDOWS}

type
  TWin32ChildProcess = class(TChildProcess)
  public
    function Execute: Boolean; override;
  end;

function TWin32ChildProcess.Execute: Boolean;
var
  CmdLine: string;
  AppNameP, CurrentDirP: PChar;
  SI: TStartupInfo;
  PI: TProcessInformation;
  SA: TSecurityAttributes;
  ReadHandle, WriteHandle: THandle;
  Buffer: array[0..4095] of Char;
  BytesRead: DWord;
  Chunk, Remainder, Line: string;
  EolPos: Integer;
  ExitCodeDWord: DWord;
begin
  Result := False;
  if Executable = '' then
    raise ETaskError.Create('executable 未设置');
  // 归一化输入：WildPaths 归一化形式为 '/' 分隔符，须转系统分隔符；
  // 并剥离可能混入的首尾引号
  Executable := PathToSystem(Trim(Executable));
  if (Length(Executable) >= 2) and (Executable[1] = '"') and
     (Executable[Length(Executable)] = '"') then
    Executable := Copy(Executable, 2, Length(Executable) - 2);

  // 带路径且有扩展名时，用 lpApplicationName 直接传入模块路径，
  // 完全绕开 lpCommandLine 的解析歧义（空格/括号等均无影响）；
  // 否则保持命令行形式（保留 PATH 搜索与自动补 .exe 的行为）
  if (Pos(PathDelim, Executable) > 0) and (ExtractFileExt(Executable) <> '') then
  begin
    // 存在性预检：给出明确错误，而非 CreateProcess 的 error 2
    if not FileExists(Executable) then
      raise ETaskError.Create(Format('Cannot find executable "%s"', [Executable]));
    AppNameP := PChar(Executable);
  end
  else
    AppNameP := nil;

  // 引号包裹可执行文件以支持带空格路径
  CmdLine := '"' + Executable + '"';
  if Parameters <> '' then
    CmdLine := CmdLine + ' ' + Parameters;

  SA.nLength := SizeOf(SA);
  SA.bInheritHandle := True;
  SA.lpSecurityDescriptor := nil;
  if not CreatePipe(ReadHandle, WriteHandle, @SA, 0) then
    raise ETaskError.Create('CreatePipe 失败');

  FillChar(SI, SizeOf(SI), 0);
  SI.cb := SizeOf(SI);
  SI.dwFlags := STARTF_USESTDHANDLES;
  SI.hStdOutput := WriteHandle;
  SI.hStdError := WriteHandle;
  SI.hStdInput := GetStdHandle(STD_INPUT_HANDLE);
  FillChar(PI, SizeOf(PI), 0);

  // 工作目录为空时必须传 nil（空串会导致启动失败）
  if CurrentDir <> '' then
    CurrentDirP := PChar(PathToSystem(Trim(CurrentDir)))
  else
    CurrentDirP := nil;

  try
    // 父进程读端不可被子进程继承
    SetHandleInformation(ReadHandle, HANDLE_FLAG_INHERIT, 0);

    if not CreateProcess(AppNameP, PChar(CmdLine), nil, nil, True,
        CREATE_NO_WINDOW, nil, CurrentDirP, SI, PI) then
      raise ETaskError.Create(Format('CreateProcess: 无法启动 "%s" (%d)',
        [CmdLine, GetLastError]));

    try
      CloseHandle(WriteHandle); // 关闭父进程写端，读端才能读到 EOF
      WriteHandle := 0;
      Remainder := '';
      repeat
        if not ReadFile(ReadHandle, Buffer, SizeOf(Buffer), BytesRead, nil) then
          BytesRead := 0;
        if BytesRead > 0 then
        begin
          SetString(Chunk, Buffer, BytesRead);
          Remainder := Remainder + Chunk;
          // 按行切分（CRLF/LF/CR）
          while True do
          begin
            EolPos := Pos(#13#10, Remainder);
            if EolPos = 0 then
              EolPos := Pos(#10, Remainder);
            if EolPos = 0 then
              EolPos := Pos(#13, Remainder);
            if EolPos = 0 then
              Break;
            Line := Copy(Remainder, 1, EolPos - 1);
            if (Length(Remainder) >= EolPos + 1) and
               (Remainder[EolPos] = #13) and (Remainder[EolPos + 1] = #10) then
              Remainder := Copy(Remainder, EolPos + 2, MaxInt)
            else
              Remainder := Copy(Remainder, EolPos + 1, MaxInt);
            Output.Add(Line);
          end;
        end;
      until BytesRead = 0;
      if Remainder <> '' then
        Output.Add(Remainder);

      WaitForSingleObject(PI.hProcess, INFINITE);
      GetExitCodeProcess(PI.hProcess, ExitCodeDWord);
      ExitCode := Integer(ExitCodeDWord);
      Result := True;
    finally
      CloseHandle(PI.hProcess);
      CloseHandle(PI.hThread);
    end;
  finally
    if WriteHandle <> 0 then
      CloseHandle(WriteHandle);
    CloseHandle(ReadHandle);
  end;
end;

initialization
  ProcessClass := TWin32ChildProcess;

{$ELSE}

type
  TPosixChildProcess = class(TChildProcess)
  public
    function Execute: Boolean; override;
  end;

// 经 /bin/sh 执行，输出重定向到临时文件（等价于管道捕获）
function TPosixChildProcess.Execute: Boolean;
var
  TmpFile: string;
  TmpDir: string;
  CmdLine: string;
  Status: Integer;
begin
  Result := False;
  if Executable = '' then
    raise ETaskError.Create('executable 未设置');
  TmpDir := GetEnvVar('TMPDIR');
  if TmpDir = '' then
    TmpDir := '/tmp';
  TmpFile := TmpDir + '/want_output.tmp';
  if CurrentDir <> '' then
    SetCurrentDir(CurrentDir);
  try
    CmdLine := Executable;
    if Parameters <> '' then
      CmdLine := CmdLine + ' ' + Parameters;
    CmdLine := CmdLine + ' > "' + TmpFile + '" 2>&1';
    Status := RunShellCommand(CmdLine);
    ExitCode := (Status shr 8) and $FF;
    Output.Clear;
    if FileExists(TmpFile) then
      Output.LoadFromFile(TmpFile);
    Result := True;
  finally
    SetCurrentDir(GetEnvVar('PWD'));
    if FileExists(TmpFile) then
      SysUtils.DeleteFile(TmpFile);
  end;
end;

initialization
  ProcessClass := TPosixChildProcess;

{$ENDIF}

end.
