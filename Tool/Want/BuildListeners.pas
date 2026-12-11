{ WANT - A Build Management tool.
  BuildListeners.pas - 基础构建监听器（复刻原版）。

  TBasicListener.Log 按级别过滤（监听器级别不低于消息级别才输出），
  消息按 #10 拆行后逐行调用 LogLine；同时维护 Failures / Errors 标志，
  供控制台监听器决定输出 "Build complete." 还是 "BUILD FAILED"。 }

{$I Want.inc}
unit BuildListeners;

interface

uses
  SysUtils, Classes, WantClasses, WantUtils;

type
  { 所有监听器的基类：默认不做任何输出。
    实现新监听器（如 GUI、日志文件）时覆盖 TBuildListener 的虚方法即可。 }
  TBasicListener = class(TBuildListener)
  protected
    FErrors: Boolean;
    FFailures: Boolean;
    procedure LogLine(Msg: string; Level: TLogLevel = vlNormal); virtual;
  public
    procedure Log(Level: TLogLevel; Msg: string = ''); override;
    procedure BuildFailed(AProject: TProject; Msg: string = ''); override;
    procedure TaskFailed(ATask: TScriptElement; Msg: string); override;
    property Failures: Boolean read FFailures;
    property Errors: Boolean read FErrors;
  end;

implementation

{ TBasicListener }

procedure TBasicListener.Log(Level: TLogLevel; Msg: string);
var
  Lines: TStringList;
  I: Integer;
begin
  if Self.Level >= Level then
  begin
    Lines := TStringList.Create;
    try
      Msg := Msg + ' ';
      // 按 #10 拆行（消息尾部补的空格用于避免空消息）
      StrToStrings(Msg, #10, Lines);
      for I := 0 to Lines.Count - 1 do
        LogLine(Lines[I], Level);
    finally
      Lines.Free;
    end;
  end;
end;

procedure TBasicListener.BuildFailed(AProject: TProject; Msg: string);
begin
  FErrors := True;
  FFailures := True;
end;

procedure TBasicListener.TaskFailed(ATask: TScriptElement; Msg: string);
begin
  FFailures := True;
end;

procedure TBasicListener.LogLine(Msg: string; Level: TLogLevel);
begin
  // 基础监听器不产生任何输出
end;

end.
