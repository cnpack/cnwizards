{ WANT - A Build Management tool.
  WantExpr.pas - CnPack 扩展的表达式求值（property value 以 = 前缀）。

  支持整数四则：+ - * / div mod、一元负号与括号。
  例如脚本 value 先经属性展开得到 "=1 + 1380" 形式的表达式文本，
  再由本单元求值。注意：本注释中不得出现半角花括号，
  否则会形成嵌套注释导致整单元被吞。 }

{$I Want.inc}
unit WantExpr;

interface

uses
  SysUtils, WantClasses;

// 求值整数表达式；出错抛出 EWantError。
function EvaluateExpression(const AExpr: string): Integer;

implementation

type
  TExprParser = class
  private
    FText: string;
    FPos: Integer;
    procedure SkipSpaces;
    function PeekChar: Char;
    function ParseExpression: Integer;
    function ParseTerm: Integer;
    function ParseFactor: Integer;
  public
    constructor Create(const AText: string);
    function Evaluate: Integer;
  end;

procedure ExprError(const AMsg: string);
begin
  raise EWantError.Create(AMsg);
end;

{ TExprParser }

constructor TExprParser.Create(const AText: string);
begin
  inherited Create;
  FText := AText;
  FPos := 1;
end;

procedure TExprParser.SkipSpaces;
begin
  while (FPos <= Length(FText)) and (FText[FPos] = ' ') do
    Inc(FPos);
end;

function TExprParser.PeekChar: Char;
begin
  SkipSpaces;
  if FPos <= Length(FText) then
    Result := FText[FPos]
  else
    Result := #0;
end;

function TExprParser.ParseExpression: Integer;
var
  C: Char;
begin
  Result := ParseTerm;
  while True do
  begin
    C := PeekChar;
    if C = '+' then
    begin
      Inc(FPos);
      Result := Result + ParseTerm;
    end
    else if C = '-' then
    begin
      Inc(FPos);
      Result := Result - ParseTerm;
    end
    else
      Break;
  end;
end;

function TExprParser.ParseTerm: Integer;
var
  C: Char;
begin
  Result := ParseFactor;
  while True do
  begin
    C := PeekChar;
    if C = '*' then
    begin
      Inc(FPos);
      Result := Result * ParseFactor;
    end
    else if C = '/' then
    begin
      Inc(FPos);
      if ParseFactor = 0 then
        ExprError('表达式除零');
      Result := Result div ParseFactor;
    end
    else if (C = 'd') or (C = 'D') then
    begin
      // div / mod 关键字
      if AnsiSameText(Copy(FText, FPos, 3), 'div') then
      begin
        Inc(FPos, 3);
        if ParseFactor = 0 then
          ExprError('表达式除零');
        Result := Result div ParseFactor;
      end
      else if AnsiSameText(Copy(FText, FPos, 3), 'mod') then
      begin
        Inc(FPos, 3);
        if ParseFactor = 0 then
          ExprError('表达式模零');
        Result := Result mod ParseFactor;
      end
      else
        Break;
    end
    else
      Break;
  end;
end;

function TExprParser.ParseFactor: Integer;
var
  C: Char;
  Start: Integer;
begin
  C := PeekChar;
  if C = '-' then
  begin
    Inc(FPos);
    Result := -ParseFactor;
  end
  else if C = '+' then
  begin
    Inc(FPos);
    Result := ParseFactor;
  end
  else if C = '(' then
  begin
    Inc(FPos);
    Result := ParseExpression;
    if PeekChar <> ')' then
      ExprError('表达式缺少 ")"');
    Inc(FPos);
  end
  else if (C >= '0') and (C <= '9') then
  begin
    Start := FPos;
    while (FPos <= Length(FText)) and (FText[FPos] >= '0') and (FText[FPos] <= '9') do
      Inc(FPos);
    Result := StrToIntDef(Copy(FText, Start, FPos - Start), 0);
  end
  else
    ExprError(Format('表达式在位置 %d 出错: "%s"', [FPos, FText]));
end;

function TExprParser.Evaluate: Integer;
begin
  Result := ParseExpression;
  SkipSpaces;
  if FPos <= Length(FText) then
    ExprError(Format('表达式存在多余字符: "%s"', [FText]));
end;

function EvaluateExpression(const AExpr: string): Integer;
begin
  Result := TExprParser.Create(AExpr).Evaluate;
end;

end.
