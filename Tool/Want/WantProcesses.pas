{ WANT - A Build Management tool.
  WantProcesses.pas - 子进程执行。

  Windows 分支复刻原 JalProcesses.TWin32ChildProcess：
  - Run(CmdLine) 把整条命令行作为 lpCommandLine 传入、
    lpApplicationName=nil，由操作系统处理引号、补 .exe 与 PATH 搜索，
    与原 want.exe 完全一致；
  - 子进程继承进程当前目录（不传 lpCurrentDirectory），
    原版正是靠 ChangeDir 实现 basedir 语义；
  - stdout+stderr 经匿名管道捕获；错误抛出
    'CreateProcess:' + SysErrorMessage(GetLastError)；
  - EOF / ReadLine 提供按行读取子进程输出的接口；
  - ExitCode 等待子进程（INFINITE）后读取退出码。

  POSIX（FPC）分支经 /bin/sh 执行并重定向到临时文件，
  暴露同样的 EOF / ReadLine 接口。 }

{$I Want.inc}
unit WantProcesses;

interface

uses
  SysUtils, Classes, WantClasses, WantUtils
  {$IFDEF MSWINDOWS}, Windows {$ENDIF};

type
  EChildProcessException = class(Exception);

  TChildProcess = class
  protected
    FLastChar: Char;
  public
    constructor Create; virtual;
    function Run(const ACmdLine: string): Boolean; virtual; abstract;
    function EOF: Boolean; virtual; abstract;
    function ReadLine: string; virtual; abstract;
    function GetExitCode: Cardinal; virtual; abstract;
    property ExitCode: Cardinal read GetExitCode;
  end;

  TChildProcessClass = class of TChildProcess;

// 平台对应的子进程实现类
function GetChildProcessClass: TChildProcessClass;

implementation

var
  ProcessClass: TChildProcessClass = nil;

function GetChildProcessClass: TChildProcessClass;
begin
  Result := ProcessClass;
end;

constructor TChildProcess.Create;
begin
  inherited Create;
  FLastChar := #0;
end;

{$IFDEF MSWINDOWS}

type
  { 阻塞式管道读取器：Read 等待数据，EOF 时清空句柄 }
  TPipeReader = class(TObject)
  private
    FHandle: THandle;
  public
    constructor Create(AHandle: THandle);
    function Read(var Buffer; Count: Longint): Longint;
    property Handle: THandle read FHandle write FHandle;
  end;

  TWin32ChildProcess = class(TChildProcess)
  protected
    hChild,
    hInputWrite,
    hOutputRead,
    hInputRead,
    hOutputWrite,
    hErrorWrite: THandle;
    FOutput: TPipeReader;
    FExitCode: Cardinal;
    procedure CreatePipes;
    procedure CloseStreams;
    function Launch(const ACmdLine: string; hInput, hOutput, hError: THandle): THandle;
  public
    constructor Create; override;
    destructor Destroy; override;
    function Run(const ACmdLine: string): Boolean; override;
    function EOF: Boolean; override;
    function ReadLine: string; override;
    function GetExitCode: Cardinal; override;
  end;

constructor TPipeReader.Create(AHandle: THandle);
begin
  inherited Create;
  FHandle := AHandle;
end;

function TPipeReader.Read(var Buffer; Count: Longint): Longint;
var
  BytesRead: DWord;
begin
  Result := 0;
  if FHandle = 0 then
    Exit;
  repeat
    if not ReadFile(FHandle, Buffer, Count, BytesRead, nil)
    or (BytesRead = 0) then
    begin
      if GetLastError <> ERROR_BROKEN_PIPE then
        raise EStreamError('ReadFile:' + SysErrorMessage(GetLastError))
      else
      begin
        CloseHandle(FHandle);
        FHandle := 0;
        Break;
      end;
    end
  until BytesRead > 0;
  Result := BytesRead;
end;

constructor TWin32ChildProcess.Create;
begin
  inherited Create;
  CreatePipes;
  FOutput := TPipeReader.Create(hOutputRead);
end;

destructor TWin32ChildProcess.Destroy;
begin
  CloseStreams;
  inherited Destroy;
end;

procedure TWin32ChildProcess.CreatePipes;
var
  hCurrentProcess: THandle;
  sa: TSecurityAttributes;
begin
  hCurrentProcess := GetCurrentProcess;
  FillChar(sa, SizeOf(sa), 0);
  sa.nLength := SizeOf(sa);
  sa.bInheritHandle := True;

  if not CreatePipe(hOutputRead, hOutputWrite, @sa, 0) then
    raise EChildProcessException('CreatePipe:' + SysErrorMessage(GetLastError));

  // 子进程 stdin：复制本进程 stdin 供子进程读取
  if not DuplicateHandle(hCurrentProcess,
         GetStdHandle(STD_INPUT_HANDLE),
         hCurrentProcess, @hInputRead, 0, True, DUPLICATE_SAME_ACCESS) then
    raise EChildProcessException('CreatePipe:' + SysErrorMessage(GetLastError));

  // stderr 与 stdout 共用写句柄
  if not DuplicateHandle(hCurrentProcess, hOutputWrite,
         hCurrentProcess, @hErrorWrite, 0, True, DUPLICATE_SAME_ACCESS) then
    raise EChildProcessException('CreatePipe:' + SysErrorMessage(GetLastError));
end;

procedure TWin32ChildProcess.CloseStreams;
begin
  if FOutput <> nil then
  begin
    FOutput.Free;
    FOutput := nil;
  end;
  if hOutputRead <> 0 then
  begin
    CloseHandle(hOutputRead);
    hOutputRead := 0;
  end;
  if hInputWrite <> 0 then
  begin
    CloseHandle(hInputWrite);
    hInputWrite := 0;
  end;
  if hChild <> 0 then
  begin
    TerminateProcess(hChild, Cardinal(-1));
    CloseHandle(hChild);
    hChild := 0;
  end;
end;

function TWin32ChildProcess.Launch(const ACmdLine: string;
  hInput, hOutput, hError: THandle): THandle;
var
  StartupInfo: TStartupInfo;
  ProcessInfo: TProcessInformation;
  Success: Boolean;
begin
  Result := 0;
  FillChar(StartupInfo, SizeOf(StartupInfo), #0);
  FillChar(ProcessInfo, SizeOf(ProcessInfo), #0);
  StartupInfo.cb := SizeOf(StartupInfo);
  StartupInfo.dwFlags := STARTF_USESTDHANDLES or STARTF_USESHOWWINDOW;
  StartupInfo.wShowWindow := SW_SHOW;

  StartupInfo.hStdInput := hInput;
  StartupInfo.hStdOutput := hOutput;
  StartupInfo.hStdError := hError;

  // lpApplicationName=nil，裸命令行 - 与原版完全一致
  Success := CreateProcess(nil, PChar(ACmdLine), nil, nil, True,
    NORMAL_PRIORITY_CLASS, nil, nil, StartupInfo, ProcessInfo);
  if not Success then
    raise EChildProcessException('CreateProcess:' + SysErrorMessage(GetLastError))
  else
  begin
    WaitForInputIdle(ProcessInfo.hProcess, INFINITE);
    CloseHandle(ProcessInfo.hThread);
    Result := ProcessInfo.hProcess;
  end;
end;

function TWin32ChildProcess.Run(const ACmdLine: string): Boolean;
begin
  Result := True;
  try
    hChild := Launch(ACmdLine, hInputRead, hOutputWrite, hOutputWrite);
  finally
    CloseHandle(hOutputWrite);
    hOutputWrite := 0;
    if hInputRead <> 0 then
    begin
      CloseHandle(hInputRead);
      hInputRead := 0;
    end;
    CloseHandle(hErrorWrite);
    hErrorWrite := 0;
  end;
end;

function TWin32ChildProcess.EOF: Boolean;
begin
  Result := FOutput.Handle = 0;
end;

function TWin32ChildProcess.ReadLine: string;
var
  C: Char;
begin
  if FLastChar <> #0 then
    Result := FLastChar
  else
    Result := '';
  FLastChar := #0;
  while not EOF do
  begin
    if FOutput.Read(C, 1) = 1 then
    begin
      if not (C in [#13, #10]) then
        Result := Result + C
      else
      begin
        if (C = #13) and not EOF then
        begin
          FOutput.Read(C, 1);
          if C <> #10 then
            FLastChar := C;
        end;
        Break;
      end;
    end;
  end;
end;

function TWin32ChildProcess.GetExitCode: Cardinal;
begin
  if (hChild = 0) then
  begin
    Result := Cardinal(-1);
    Exit;
  end;
  if (WaitForSingleObject(hChild, INFINITE) <> WAIT_OBJECT_0)
  or not GetExitCodeProcess(hChild, Result) then
    raise EChildProcessException(SysErrorMessage(GetLastError));
end;

initialization
  ProcessClass := TWin32ChildProcess;

{$ELSE}

type
  TPosixChildProcess = class(TChildProcess)
  private
    FLines: TStringList;
    FLineIdx: Integer;
    FExitCode: Integer;
  public
    constructor Create; override;
    destructor Destroy; override;
    function Run(const ACmdLine: string): Boolean; override;
    function EOF: Boolean; override;
    function ReadLine: string; override;
    function GetExitCode: Cardinal; override;
  end;

constructor TPosixChildProcess.Create;
begin
  inherited Create;
  FLines := TStringList.Create;
  FLineIdx := 0;
  FExitCode := 0;
end;

destructor TPosixChildProcess.Destroy;
begin
  FLines.Free;
  inherited Destroy;
end;

function TPosixChildProcess.Run(const ACmdLine: string): Boolean;
var
  TmpFile, TmpDir, Cmd: string;
  Status: Integer;
begin
  Result := True;
  TmpDir := GetEnvVar('TMPDIR');
  if TmpDir = '' then
    TmpDir := '/tmp';
  TmpFile := TmpDir + '/want_output.tmp';
  Cmd := ACmdLine + ' > "' + TmpFile + '" 2>&1';
  Status := RunShellCommand(Cmd);
  FExitCode := (Status shr 8) and $FF;
  FLines.Clear;
  if FileExists(TmpFile) then
    FLines.LoadFromFile(TmpFile);
  SysUtils.DeleteFile(TmpFile);
  FLineIdx := 0;
end;

function TPosixChildProcess.EOF: Boolean;
begin
  Result := FLineIdx >= FLines.Count;
end;

function TPosixChildProcess.ReadLine: string;
begin
  if FLineIdx < FLines.Count then
  begin
    Result := FLines[FLineIdx];
    Inc(FLineIdx);
  end
  else
    Result := '';
end;

function TPosixChildProcess.GetExitCode: Cardinal;
begin
  Result := Cardinal(FExitCode);
end;

initialization
  ProcessClass := TPosixChildProcess;

{$ENDIF}

end.
