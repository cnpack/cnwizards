{ WANT - A Build Management tool.
  ScriptRunner.pas - 构建文件定位与执行编排（复刻原 ScriptRunner.pas）。

  构建文件查找顺序（复刻原版行为）：
  1. 显式指定（-f/-buildfile）；
  2. 可执行文件同名 .xml（want.exe -> want.xml，CnPack 布局依赖此特性）；
  3. build.xml；
  从当前目录逐级向上查找。

  XML 解析改用 CnXML：语法错误（ECnXMLException）转换为带行列号的
  EWantParseError 抛出。 }

{$I Want.inc}
unit ScriptRunner;

interface

uses
  SysUtils, Classes, CnXML, WantClasses, ScriptParser;

type
  TScriptRunner = class
  private
    FListener: TBuildListener;
    FCliProperties: TStringList; // 'name=value'，命令行 -D 定义
  public
    constructor Create;
    destructor Destroy; override;
    function FindBuildFile(const AExplicit: string): string;
    procedure ExecuteFile(const AFileName, ATarget: string);
    property Listener: TBuildListener read FListener write FListener;
    property CliProperties: TStringList read FCliProperties;
  end;

implementation

uses
  WantUtils;

{ TScriptRunner }

constructor TScriptRunner.Create;
begin
  inherited Create;
  FCliProperties := TStringList.Create;
end;

destructor TScriptRunner.Destroy;
begin
  FCliProperties.Free;
  inherited Destroy;
end;

function TScriptRunner.FindBuildFile(const AExplicit: string): string;
var
  Dir, ExeBase, Candidate: string;
  Candidates: TStringList;
  I: Integer;
begin
  Result := '';
  if AExplicit <> '' then
  begin
    if FileExists(AExplicit) then
    begin
      Result := ExpandFileName(AExplicit);
      Exit;
    end;
    raise EWantError.Create(Format('Cannot find build file "%s"', [AExplicit]));
  end;

  // want.exe -> want.xml（CnPack 布局），再退回 build.xml
  ExeBase := ExtractFileName(ParamStr(0));
  ExeBase := Copy(ExeBase, 1, Length(ExeBase) - Length(ExtractFileExt(ExeBase)));
  Candidates := TStringList.Create;
  try
    Candidates.Add(ExeBase + '.xml');
    Candidates.Add('build.xml');
    Dir := ExcludeTrailingPathDelimiter(GetCurrentDir);
    while True do
    begin
      for I := 0 to Candidates.Count - 1 do
      begin
        Candidate := Dir + PathDelim + Candidates[I];
        if FileExists(Candidate) then
        begin
          Result := Candidate;
          Exit;
        end;
      end;
      if Length(ExtractFileDir(Dir)) >= Length(Dir) then
        Break; // 到达根目录
      Dir := ExtractFileDir(Dir);
    end;
  finally
    Candidates.Free;
  end;
  raise EWantError.Create('Cannot find build file "want.xml" or "build.xml"');
end;

procedure TScriptRunner.ExecuteFile(const AFileName, ATarget: string);
var
  Doc: TCnXMLDocument;
  Parser: TScriptParser;
  Project: TProject;
  I, P: Integer;
begin
  Doc := TCnXMLDocument.Create;
  try
    try
      Doc.LoadFromFile(AFileName);
    except
      on E: ECnXMLException do
        raise EWantParseError.Create(Format('(%d:%d) %s',
          [E.Line, E.Column, E.Message]));
    end;

    Project := TProject.Create;
    try
      Project.Listener := FListener;
      Parser := TScriptParser.Create;
      try
        Parser.ParseProject(Doc, Project, ExtractFileDir(ExpandFileName(AFileName)));
      finally
        Parser.Free;
      end;
      // 命令行 -D 属性（脚本可覆盖）
      for I := 0 to FCliProperties.Count - 1 do
      begin
        P := Pos('=', FCliProperties[I]);
        if P > 0 then
          Project.SetProperty(Copy(FCliProperties[I], 1, P - 1),
            Copy(FCliProperties[I], P + 1, MaxInt))
        else
          Project.SetProperty(FCliProperties[I], '');
      end;
      Project.ClearRunState;
      if ATarget = '' then
      begin
        if Project.DefaultTarget = '' then
          raise ENoDefaultTargetError.Create('Nothing to build');
        Project.RunTarget(Project.DefaultTarget);
      end
      else
        Project.RunTarget(ATarget);
    finally
      Project.Free;
    end;
  finally
    Doc.Free;
  end;
end;

end.
