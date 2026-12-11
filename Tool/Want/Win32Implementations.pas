{ WANT - A Build Management tool.
  Win32Implementations.pas - 平台相关实现。

  - 自身 VERSIONINFO 的 FileVersion 读取（控制台版本信息）；
  - 注册表读取 Delphi / C++Builder 安装根目录
    （SOFTWARE\Borland\Delphi|C++Builder\<版本>\RootDir），
    供 dcc / brcc 定位编译器；
  - 版本根键下的用户选项读取（Library 搜索路径）。

  非 Windows（FPC）构建提供空实现。 }

{$I Want.inc}
unit Win32Implementations;

interface

uses
  SysUtils, Classes {$IFDEF MSWINDOWS}, Windows, Registry {$ENDIF};

// 指定文件的 FileVersion 串（'' 表示自身）；POSIX 下回退
function GetFileVersionString(const AFileName: string): string;

// Delphi/C++Builder 版本的注册表根目录（'7.0'）；无则返回空
function BorlandRootDir(const AVersionKey: string; ABCB: Boolean = False): string;

// 版本根键下的用户选项（原 ReadUserOption）
function BorlandUserOption(const AKey, AName, AVer: string): string;

implementation

const
  WANT_FALLBACK_VERSION = '1.0.0';

{$IFDEF MSWINDOWS}

function GetFileVersionString(const AFileName: string): string;
var
  FName: string;
  Size: DWord;
  Handle: DWord;
  Buffer: Pointer;
  SubBlock: string;
  Value: PChar;
  ValueLen: DWord;
begin
  Result := '';
  if AFileName = '' then
    FName := ParamStr(0)
  else
    FName := AFileName;
  Size := GetFileVersionInfoSize(PChar(FName), Handle);
  if Size = 0 then
    Exit;
  GetMem(Buffer, Size);
  try
    if not GetFileVersionInfo(PChar(FName), 0, Size, Buffer) then
      Exit;
    // 先试标准美式代码页，再试英式
    SubBlock := 'StringFileInfo\040904B0\FileVersion';
    if not VerQueryValue(Buffer, PChar(SubBlock), Pointer(Value), ValueLen) then
    begin
      SubBlock := 'StringFileInfo\040904E4\FileVersion';
      if not VerQueryValue(Buffer, PChar(SubBlock), Pointer(Value), ValueLen) then
        Exit;
    end;
    Result := Value;
  finally
    FreeMem(Buffer);
  end;
end;

function BorlandRootDir(const AVersionKey: string; ABCB: Boolean): string;
var
  Reg: TRegistry;
  Keys: array[0..1] of string;
  I: Integer;
begin
  Result := '';
  // AVersionKey 带子路径（如 'BDS\3.0'）时直接挂在 SOFTWARE\Borland 下；
  // 否则按 Delphi / C++Builder 前缀拼接
  if Pos('\', AVersionKey) > 0 then
    Keys[0] := 'SOFTWARE\Borland\'
  else if ABCB then
    Keys[0] := 'SOFTWARE\Borland\C++Builder\'
  else
    Keys[0] := 'SOFTWARE\Borland\Delphi\';
  Keys[1] := Keys[0];
  for I := 0 to 1 do
  begin
    Reg := TRegistry.Create(KEY_READ);
    try
      if I = 1 then
        Reg.RootKey := HKEY_CURRENT_USER
      else
        Reg.RootKey := HKEY_LOCAL_MACHINE;
      if Reg.OpenKeyReadOnly(Keys[0] + AVersionKey) then
      begin
        if Reg.ValueExists('RootDir') then
        begin
          Result := Reg.ReadString('RootDir');
          if (Result <> '') and (Result[Length(Result)] = '\') then
            SetLength(Result, Length(Result) - 1);
          Exit;
        end;
      end;
    finally
      Reg.Free;
    end;
  end;
end;

function BorlandUserOption(const AKey, AName, AVer: string): string;
var
  Reg: TRegistry;
  Root: string;
begin
  Result := '';
  Root := 'SOFTWARE\Borland\Delphi\' + AVer + '\' + AKey;
  Reg := TRegistry.Create(KEY_READ);
  try
    Reg.RootKey := HKEY_CURRENT_USER;
    if Reg.OpenKeyReadOnly(Root) and Reg.ValueExists(AName) then
      Result := Reg.ReadString(AName);
  finally
    Reg.Free;
  end;
end;

{$ELSE}

function GetFileVersionString(const AFileName: string): string;
begin
  Result := WANT_FALLBACK_VERSION;
end;

function BorlandRootDir(const AVersionKey: string; ABCB: Boolean): string;
begin
  Result := '';
end;

function BorlandUserOption(const AKey, AName, AVer: string): string;
begin
  Result := '';
end;

{$ENDIF}

end.
