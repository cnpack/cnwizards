{ WANT - A Build Management tool.
  EchoTasks.pas - 输出任务（复刻原 EchoTasks.pas）。

  message/text 记录到日志（或写入文件）；text 块做去缩进处理
  （去掉开头空行、剥离公共缩进）；input 文件内容追加在 text 之后，
  整体做宏展开；带 file 属性时结果写入该文件（append=true 时把
  已有内容前置），输出恒以换行结尾。 }

{$I Want.inc}
unit EchoTasks;

interface

uses
  SysUtils, Classes, Math, WantClasses, WantUtils, WildPaths;

type
  TEchoTask = class(TTask)
  protected
    FMessage: string;
    FText: string;
    FFile: string;
    FAppend: Boolean;
    FLevel: TLogLevel;
    FInput: string;
    function FormatText: string;
  public
    constructor Create; override;
    procedure Execute; override;
  published
    property _message: string read FMessage write FMessage;
    property _text: string read FText write FText;
    property _file: string read FFile write FFile;
    property append: Boolean read FAppend write FAppend;
    property level: TLogLevel read FLevel write FLevel;
    property input: string read FInput write FInput;
  end;

implementation

constructor TEchoTask.Create;
begin
  inherited Create;
  FLevel := vlNormal;
end;

procedure TEchoTask.Execute;
var
  Msg: string;
begin
  inherited Execute;
  Msg := Project.Expand(FMessage + FormatText);
  if FFile = '' then
    Log(Msg, FLevel)
  else
  begin
    if FInput = '' then
      Log(ToRelativePath(FFile), vlVerbose)
    else
      Log(Format('%s -> %s', [ToRelativePath(FInput), ToRelativePath(FFile)]), vlVerbose);
    AboutToScratchPath(FFile);

    if Copy(Msg, Length(Msg), 1) <> #10 then
      Msg := AdjustLineBreaks(Msg + #10);

    if FAppend and PathIsFile(FFile) then
      Msg := FileToString(PathToSystem(FFile)) + Msg;
    StringToFile(PathToSystem(FFile), Msg);
  end;
end;

function TEchoTask.FormatText: string;
var
  S: TStringList;
  Lead: Integer;
  I, P: Integer;
begin
  S := TStringList.Create;
  try
    S.Text := FText;
    Lead := MaxInt;

    // 去掉开头的空行
    while (S.Count > 0) and (S[0] = '') do
      S.Delete(0);

    // 找出首个非空白列
    for I := 0 to S.Count - 1 do
    begin
      if Length(Trim(S[I])) = 0 then
        Continue;
      Lead := Min(Lead, Length(S[I]));
      for P := 1 to Lead do
      begin
        if not (S[I][P] in [' ', #9]) then
        begin
          Lead := P;
          Break;
        end;
      end;
      if Lead <= 0 then
        Break;
    end;

    if Lead > 0 then
    begin
      // 剥离公共缩进
      for I := 0 to S.Count - 1 do
        S[I] := Copy(S[I], Lead, MaxInt);
    end;

    Result := S.Text;

    // input 文件内容追加其后，与文本一起展开
    if FInput <> '' then
    begin
      if not FileExists(PathToSystem(FInput)) then
        TaskFailure(Format('file "%s" not found', [PathToSystem(FInput)]));
      try
        Result := Result + FileToString(PathToSystem(FInput));
      except
        on E: Exception do
          TaskFailure(Format('%s: %s', [FInput, E.Message]));
      end;
    end;
  finally
    S.Free;
  end;
end;

initialization
  RegisterElement('echo', TEchoTask, [TTarget, TProject]);
end.
