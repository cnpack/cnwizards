{ WANT - A Build Management tool.
  TimeElements.pas - 时间戳任务（复刻原 elements/TimeElements.pas）。

  元素：tstamp，子元素 format（property + pattern）。
  tstamp 执行时内置设置 DSTAMP = yyyymmdd、TSTAMP = hhnnss、
  TODAY = mmm ddd d yyyy；format 子元素按 pattern
  （SysUtils.FormatDateTime 格式，CnPack 用法 pattern="yyyy-mm-dd"）
  设置属性。 }

{$I Want.inc}
unit TimeElements;

interface

uses
  SysUtils, Classes, WantClasses;

type
  TFormatElement = class(TScriptElement)
  private
    FPattern: string;
    FTargetProperty: string;
  public
    procedure ExecuteStamp;
    function HandleSpecialAttribute(const AName, AValue: string): Boolean; override;
  published
    property Pattern: string read FPattern write FPattern;
  end;

  TTStampTask = class(TTask)
  public
    procedure Execute; override;
  end;

implementation

{ TFormatElement }

function TFormatElement.HandleSpecialAttribute(const AName, AValue: string): Boolean;
begin
  if AnsiSameText(AName, 'property') then
  begin
    FTargetProperty := AValue;
    Result := True;
  end
  else
    Result := inherited HandleSpecialAttribute(AName, AValue);
end;

procedure TFormatElement.ExecuteStamp;
begin
  if FTargetProperty = '' then
    raise ETaskError.Create('format 需要 property 属性');
  if FPattern = '' then
    raise ETaskError.Create('pattern attribute is required');
  Project.SetProperty(FTargetProperty, FormatDateTime(Project.Expand(FPattern), Now));
end;

{ TTStampTask }

procedure TTStampTask.Execute;
var
  I: Integer;
begin
  Project.SetProperty('DSTAMP', FormatDateTime('yyyymmdd', Now));
  Project.SetProperty('TSTAMP', FormatDateTime('hhnnss', Now));
  Project.SetProperty('TODAY', FormatDateTime('mmm ddd d yyyy', Now));
  for I := 0 to ChildCount - 1 do
    if Child[I] is TFormatElement then
      TFormatElement(Child[I]).ExecuteStamp;
end;

initialization
  RegisterElement('tstamp', TTStampTask, [TTarget, TProject]);
  RegisterElement('format', TFormatElement, [TTStampTask]);
end.
