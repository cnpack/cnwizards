{ WANT - A Build Management tool.
  EchoTasks.pas - 输出任务（复刻原 EchoTasks.pas）。

  两种模式：
  1. message/text 模式：输出消息（支持多行文本，展开属性）；
  2. input+file 模式（CnPack 扩展）：读入模板文件，展开全部属性后写出，
     CnWizards 的 .rc/.inc 模板即由此生成；
  3. file 模式：将 message 写入文件（可 append）。
  level 可取 error/warning/normal/verbose/debug。 }

{$I Want.inc}
unit EchoTasks;

interface

uses
  SysUtils, Classes, WantClasses, WantUtils;

type
  TEchoTask = class(TTask)
  private
    FMessage: string;
    FText: string;
    FFile: string;
    FAppend: Boolean;
    FLevel: string;
    FInput: string;
    function ParseLevel: TLogLevel;
  public
    procedure Execute; override;
    function HandleSpecialAttribute(const AName, AValue: string): Boolean; override;
  published
    property Message: string read FMessage write FMessage;
    property Text: string read FText write FText;
    property Input: string read FInput write FInput;
    property Append: Boolean read FAppend write FAppend;
    property Level: string read FLevel write FLevel;
  end;

implementation

{ TEchoTask }

function TEchoTask.ParseLevel: TLogLevel;
begin
  Result := vlNormal;
  if AnsiSameText(FLevel, 'error') then
    Result := vlErrors
  else if AnsiSameText(FLevel, 'warning') then
    Result := vlWarnings
  else if AnsiSameText(FLevel, 'verbose') then
    Result := vlVerbose
  else if AnsiSameText(FLevel, 'debug') then
    Result := vlDebug;
end;

function TEchoTask.HandleSpecialAttribute(const AName, AValue: string): Boolean;
begin
  if AnsiSameText(AName, 'file') then
  begin
    FFile := AValue;
    Result := True;
  end
  else
    Result := inherited HandleSpecialAttribute(AName, AValue);
end;

procedure TEchoTask.Execute;
var
  Msg, Content, Dest: string;
begin
  if FInput <> '' then
  begin
    // 模板模式：读入 input，展开属性后写入 file
    Dest := Project.ResolvePath(FInput);
    if not LoadFileToString(Dest, Content) then
      raise ETaskError.Create(Format('file "%s" not found', [FInput]));
    Content := Project.Expand(Content);
    Dest := Project.ResolvePath(FFile);
    if not SaveStringToFile(Content, Dest, FAppend) then
      raise ETaskError.Create(Format('无法写入文件 "%s"', [FFile]));
    Log(Format('%s -> %s', [FInput, FFile]), vlVerbose);
    Exit;
  end;

  Msg := Project.Expand(FMessage);
  if Msg = '' then
    Msg := Project.Expand(FText);

  if FFile <> '' then
  begin
    // 写文件模式
    Dest := Project.ResolvePath(FFile);
    if not SaveStringToFile(Msg, Dest, FAppend) then
      raise ETaskError.Create(Format('无法写入文件 "%s"', [FFile]));
    Log(Format('%s -> %s', [Copy(Msg, 1, 40), FFile]), vlVerbose);
    Exit;
  end;

  Log(Msg, ParseLevel);
end;

initialization
  RegisterElement('echo', TEchoTask, [TTarget, TProject]);
end.
