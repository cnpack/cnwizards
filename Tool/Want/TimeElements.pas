{ WANT - A Build Management tool.
  TimeElements.pas - 时间戳元素（复刻原 TimeElements.pas）。

  tstamp 设置属性 dstamp（yyyymmdd）、tstamp（hhnn，仅时与分，
  与原版一致）、today、year、month、day、hour、minute、second、
  ticks；format 子元素把 pattern 应用于 tstamp 时刻后写入
  property 指定的属性。 }

{$I Want.inc}
unit TimeElements;

interface

uses
  SysUtils, Classes, WantClasses;

type
  TFormatElement = class(TScriptElement)
  private
    FPattern: string;
    FStamp: TDateTime;
    FTargetProperty: string;
  public
    procedure ExecuteStamp;
    function HandleSpecialAttribute(const AName, AValue: string): Boolean; override;
  published
    property pattern: string read FPattern write FPattern;
  end;

  TTStampElement = class(TScriptElement)
  private
    FTime: TDateTime;
  public
    procedure Execute; override;
  end;

implementation

{ TFormatElement }

function TFormatElement.HandleSpecialAttribute(const AName,
  AValue: string): Boolean;
begin
  Result := True;
  if AnsiSameText(AName, 'property') then
    FTargetProperty := AValue
  else
    Result := inherited HandleSpecialAttribute(AName, AValue);
end;

procedure TFormatElement.ExecuteStamp;
begin
  if FTargetProperty = '' then
    TaskError('property attribute is required');
  if FPattern = '' then
    TaskError('pattern attribute is required');
  Project.SetProperty(FTargetProperty, FormatDateTime(FPattern, FStamp));
end;

{ TTStampElement }

procedure TTStampElement.Execute;
var
  I: Integer;
  El: TScriptElement;
begin
  if Enabled then
  begin
    FTime := Now;
    Project.SetProperty('dstamp', FormatDateTime('yyyymmdd', FTime));
    Project.SetProperty('tstamp', FormatDateTime('hhnn', FTime));
    Project.SetProperty('today', FormatDateTime('mmm ddd d yyyy', FTime));

    Project.SetProperty('year', FormatDateTime('yyyy', FTime));
    Project.SetProperty('month', FormatDateTime('mm', FTime));
    Project.SetProperty('day', FormatDateTime('dd', FTime));

    Project.SetProperty('hour', FormatDateTime('hh', FTime));
    Project.SetProperty('minute', FormatDateTime('nn', FTime));
    Project.SetProperty('second', FormatDateTime('ss', FTime));

    Project.SetProperty('ticks', Format('%8.8d',
      [Round(24 * 60 * 60 * 1000 * Frac(FTime))]));

    for I := 0 to ChildCount - 1 do
    begin
      El := Child[I];
      if El is TFormatElement then
      begin
        TFormatElement(El).FStamp := FTime;
        TFormatElement(El).ExecuteStamp;
      end;
    end;
  end;
end;

initialization
  RegisterElement('tstamp', TTStampElement, [TTarget, TProject]);
  RegisterElement('format', TFormatElement, [TTStampElement]);
end.
