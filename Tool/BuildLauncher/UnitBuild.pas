unit UnitBuild;

interface

uses
  Windows, Messages, SysUtils, Classes, Graphics, Controls, Forms,
  Dialogs, StdCtrls, ShellAPI, ExtCtrls, ComCtrls, Buttons, Clipbrd, CnStdio;

type
  TAppBuillder = class(TForm)
    btnRunWant: TButton;
    cbbTarget: TComboBox;
    rgDef: TRadioGroup;
    lbl1: TLabel;
    btnShowCmd: TButton;
    lvTargets: TListView;
    lblCmdPreview: TLabel;
    bvl1: TBevel;
    btnCopyCmd: TSpeedButton;
    mmoOutput: TMemo;
    chkShellExecute: TCheckBox;
    procedure btnRunWantClick(Sender: TObject);
    procedure btnShowCmdClick(Sender: TObject);
    procedure FormCreate(Sender: TObject);
    procedure cbbTargetChange(Sender: TObject);
    procedure rgDefClick(Sender: TObject);
    procedure lvTargetsDblClick(Sender: TObject);
    procedure lvTargetsClick(Sender: TObject);
    procedure btnCopyCmdClick(Sender: TObject);
    procedure FormDestroy(Sender: TObject);
  private
    FStdioProcess: TCnStdioProcess;
    procedure LoadXML(const FileName: string);
    procedure UpdateCmdPreview;
    procedure StdioProcessLine(Sender: TObject; StreamKind: TCnStdioStreamKind;
      const Line: string);
    procedure StdioProcessExited(Sender: TObject; ExitCode: Cardinal);
  public
    procedure PrepareCmd(var Cmd, Param: string);
  end;

var
  AppBuillder: TAppBuillder;

implementation

{$R *.dfm}

uses
  CnXML, CnCommon;

const
  SXProject = 'project';
  SXDefault = 'default';
  SXTarget = 'target';
  SXName = 'name';
  SXDescription = 'description';

procedure OpenCmdAtDirectory(const Directory: string);
begin
  ShellExecute(0, 'open', 'cmd.exe', PChar('/K cd /d "' + Directory + '"'), nil, SW_SHOW);
end;

procedure TAppBuillder.btnRunWantClick(Sender: TObject);
var
  Cmd, Param: string;
begin
  PrepareCmd(Cmd, Param);
  if chkShellExecute.Checked then
  begin
    ShellExecute(0, 'open', PChar(Cmd), PChar(Param),
      PChar(ExtractFilePath(Application.ExeName)), SW_SHOWNORMAL)
  end
  else
  begin
    FStdioProcess.Free;
    FStdioProcess := TCnStdioProcess.Create;
    FStdioProcess.OnLine := StdioProcessLine;
    FStdioProcess.OnExited := StdioProcessExited;
    FStdioProcess.ApplicationName := Cmd;
    FStdioProcess.CommandLine := Cmd + ' ' + Param;
    FStdioProcess.WorkingDirectory := ExtractFilePath(Application.ExeName);
    FStdioProcess.CreateNoWindow := True;
    FStdioProcess.Start;
  end;
end;

procedure TAppBuillder.StdioProcessLine(Sender: TObject;
  StreamKind: TCnStdioStreamKind; const Line: string);
begin
  mmoOutput.Lines.Add(Line);
  mmoOutput.SelStart := Length(mmoOutput.Text);
  mmoOutput.SelLength := 0;
end;

procedure TAppBuillder.StdioProcessExited(Sender: TObject; ExitCode: Cardinal);
begin
  mmoOutput.Lines.Add('');
  mmoOutput.Lines.Add('=== WANT Exited with Code: ' + IntToStr(ExitCode) + ' ===');
end;

procedure TAppBuillder.btnShowCmdClick(Sender: TObject);
begin
  OpenCmdAtDirectory(ExtractFilePath(Application.ExeName));
end;

procedure TAppBuillder.LoadXML(const FileName: string);
var
  XMLDoc: TCnXMLDocument;
  Root: TCnXMLElement;
  Item: TCnXMLNode;
  Def, Name, Disc: string;
  I: Integer;
begin
  lvTargets.Items.Clear;

  XMLDoc := TCnXMLDocument.Create;
  try
    XMLDoc.LoadFromFile(FileName);

    if Assigned(XMLDoc.DocumentElement) and
       SameText(XMLDoc.DocumentElement.NodeName, SXProject) then
    begin
      Root := XMLDoc.DocumentElement;
      Def := Root.GetAttribute(SXDefault);

      for I := 0 to Root.ChildCount - 1 do
      begin
        Item := Root.Children[I];
        if SameText(Item.NodeName, SXTarget) then
        begin
          // Get name attribute
          if Item is TCnXMLElement then
          begin
            Name := TCnXMLElement(Item).GetAttribute(SXName);

            if (Name <> '') and (Name[1] <> '-') then
            begin
              // Get description attribute
              Disc := TCnXMLElement(Item).GetAttribute(SXDescription);

              with lvTargets.Items.Add do
              begin
                Caption := Name;
                SubItems.Add(Disc);
                if CompareStr(Def, Name) = 0 then
                begin
                  lvTargets.Selected := lvTargets.Items[Index];
                  lvTargets.ItemFocused := lvTargets.Selected;
                end;
              end;
            end;
          end;
        end;
      end;
    end;
  finally
    XMLDoc.Free;
  end;
end;

procedure TAppBuillder.FormCreate(Sender: TObject);
var
  I: Integer;
begin
  LoadXML('want.xml');
  if lvTargets.Items.Count > 0 then
  begin
    cbbTarget.Items.Clear;
    for I := 0 to lvTargets.Items.Count - 1 do
      cbbTarget.Items.Add(lvTargets.Items[I].Caption);
  end;
  UpdateCmdPreview;
end;

procedure TAppBuillder.PrepareCmd(var Cmd, Param: string);
var
  S: string;
begin
  S := '';
  case rgDef.ItemIndex of
    0: S := ' -Dnightly=true';
    1: S := ' -Ddebug=true';
    2: S := ' -Dpreview=true';
    3: S := ' -Drelease=true';
  end;

  Cmd := ExtractFilePath(Application.ExeName) + 'want.exe';
  Param := cbbTarget.Text;
  if S <> '' then
    Param := Param + S;
end;

procedure TAppBuillder.UpdateCmdPreview;
var
  Cmd, Param: string;
begin
  PrepareCmd(Cmd, Param);
  lblCmdPreview.Caption := Cmd + ' ' + Param;
end;

procedure TAppBuillder.cbbTargetChange(Sender: TObject);
begin
  UpdateCmdPreview;
end;

procedure TAppBuillder.rgDefClick(Sender: TObject);
begin
  UpdateCmdPreview;
end;

procedure TAppBuillder.lvTargetsDblClick(Sender: TObject);
var
  Cmd, Param: string;
begin
  if lvTargets.Selected <> nil then
  begin
    cbbTarget.Text := lvTargets.Selected.Caption;
    UpdateCmdPreview;

    PrepareCmd(Cmd, Param);
    if chkShellExecute.Checked then
    begin
      ShellExecute(0, 'open', PChar(Cmd), PChar(Param),
        PChar(ExtractFilePath(Application.ExeName)), SW_SHOWNORMAL)
    end
    else
    begin
      FStdioProcess.Free;
      FStdioProcess := TCnStdioProcess.Create;
      FStdioProcess.OnLine := StdioProcessLine;
      FStdioProcess.OnExited := StdioProcessExited;
      FStdioProcess.ApplicationName := Cmd;
      FStdioProcess.CommandLine := Cmd + ' ' + Param;
      FStdioProcess.WorkingDirectory := ExtractFilePath(Application.ExeName);
      FStdioProcess.CreateNoWindow := True;
      FStdioProcess.Start;
    end;
  end;
end;

procedure TAppBuillder.lvTargetsClick(Sender: TObject);
begin
  if lvTargets.Selected <> nil then
  begin
    cbbTarget.Text := lvTargets.Selected.Caption;
    UpdateCmdPreview;
  end;
end;

procedure TAppBuillder.btnCopyCmdClick(Sender: TObject);
var
  S: string;
  I: Integer;
begin
  S := lblCmdPreview.Caption;
  I := Pos('want.exe ', S);
  if I > 1 then
    Delete(S, 1, I - 1);

  Clipboard.AsText := S;
end;

procedure TAppBuillder.FormDestroy(Sender: TObject);
begin
  FStdioProcess.Free;
end;

end.
