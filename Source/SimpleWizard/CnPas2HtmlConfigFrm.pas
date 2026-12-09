{******************************************************************************}
{                                                                              }
{                       CnPack For Delphi/C++Builder                           }
{                     中国人自己的开放源码第三方开发包                         }
{                   (C)Copyright 2001-2026 CnPack 开发组                       }
{                   ------------------------------------                       }
{                                                                              }
{            本开发包是开源的自由软件，您可以遵照 CnPack 的发布协议来修        }
{        改和重新发布这一程序。                                                }
{                                                                              }
{            发布这一开发包的目的是希望它有用，但没有任何担保。甚至没有        }
{        适合特定目的而隐含的担保。更详细的情况请参阅 CnPack 发布协议。        }
{                                                                              }
{            您应该已经和开发包一起收到一份 CnPack 发布协议的副本。如果        }
{        还没有，可访问我们的网站：                                            }
{                                                                              }
{            网站地址：https://www.cnpack.org                                  }
{            电子邮件：master@cnpack.org                                       }
{                                                                              }
{******************************************************************************}

unit CnPas2HtmlConfigFrm;
{* |<PRE>
================================================================================
* 软件名称：CnPack IDE 专家包
* 单元名称：代码到 HTML 转换输出专家配置单元
* 单元作者：CnPack 开发组 master@cnpack.org
* 备    注：CnPas2Html 专家配置单元
*           不知咋回事，第二个 Tab 的GroupBox 的 Anchor 里不能有 akBottom
*           否则 FPC 下其里面的 Panel 的 Top 会产生偏差。
* 开发平台：PWin98SE + Delphi 6
* 兼容测试：暂无（PWin9X/2000/XP + Delphi 5/6/7 + C++Builder 5/6）
* 本 地 化：该窗体中的字符串均符合本地化处理方式
* 修改记录：2024.03.31 V1.5
*               支持背景色。
*           2021.05.22 V1.4
*               设置时检查快捷键冲突。
*           2004.06.29 V1.3
*               加入尝试从注册表中载入 IDE 高亮设置的功能。
*           2003.03.09 V1.2
*               加入所有打开文件转换热键。
*           2003.02.28 V1.1
*               加入字体处理。
*           2003.02.23 V1.0
*               创建单元，实现功能
================================================================================
|</PRE>}

interface

{$I CnWizards.inc}

{$IFDEF CNWIZARDS_CNPAS2HTMLWIZARD}

uses
  Windows, Messages, SysUtils, Classes, Graphics, Controls, Forms, Registry,
  Dialogs, StdCtrls, ComCtrls, Menus, ActnList, ExtCtrls, Contnrs, CnWizUtils,
  CnWizMultiLang, CnWizManager, CnWizIdeUtils, CnShortCutConflictFrm
  {$IFDEF FPC}, CnHotKey {$ENDIF};

type

{ TCnPas2HtmlConfigForm }

  TCnPas2HtmlConfigForm = class(TCnTranslateForm)
    btnOK: TButton;
    btnCancel: TButton;
    btnHelp: TButton;
    PageControl: TPageControl;
    TabSheet1: TTabSheet;
    TabSheet2: TTabSheet;
    gbShortCut: TGroupBox;
    Label1: TLabel;
    Label2: TLabel;
    Label3: TLabel;
    Label4: TLabel;
    Label6: TLabel;
    hkCopySelected: THotKey;
    hkExportUnit: THotKey;
    hkExportBPG: THotKey;
    hkConfig: THotKey;
    hkExportDPR: THotKey;
    CheckBoxDispGauge: TCheckBox;
    GroupBox1: TGroupBox;
    Label5: TLabel;
    ComboBoxFont: TComboBox;
    LabelFontDisp: TLabel;
    Label7: TLabel;
    BtnModifyFont: TButton;
    FontDialog: TFontDialog;
    ActionList1: TActionList;
    ChangeFontAction: TAction;
    BtnResetFont: TButton;
    ResetFontAction: TAction;
    PanelDisp: TPanel;
    hkExportOpened: THotKey;
    Label8: TLabel;
    btnLoad: TButton;
    actLoad: TAction;
    lblBackground: TLabel;
    shpBackground: TShape;
    dlgColor: TColorDialog;
    procedure FormCreate(Sender: TObject);
    procedure FormDestroy(Sender: TObject);
    procedure ComboBoxFontChange(Sender: TObject);
    procedure ChangeFontActionExecute(Sender: TObject);
    procedure ResetFontActionExecute(Sender: TObject);
    procedure PanelDispDblClick(Sender: TObject);
    procedure FormShow(Sender: TObject);
    procedure btnHelpClick(Sender: TObject);
    procedure actLoadExecute(Sender: TObject);
    procedure FormCloseQuery(Sender: TObject; var CanClose: Boolean);
    procedure shpBackgroundMouseDown(Sender: TObject; Button: TMouseButton;
      Shift: TShiftState; X, Y: Integer);
  private
    FFontArray: array[0..9] of TFont;
    FBackgroundColor: TColor;
    
    function GetShortCut(const Index: Integer): TShortCut;
    procedure SetShortCut(const Index: Integer; const Value: TShortCut);
    function HotKeyByIndex(const Index: Integer): THotKey;
    function GetDispGauge: Boolean;
    procedure SetDispGauge(const Value: Boolean);
    function GetFonts(const Index: Integer): TFont;
    procedure SetFonts(const Index: Integer; const Value: TFont);
    procedure DispFontText;
    procedure ResetFontsFromBasic(ABasicFont: TFont);
    procedure SetBackgroundColor(const Value: TColor);
  protected
    function GetHelpTopic: string; override;
  public
    property CopySelectedShortCut: TShortCut index 0 read GetShortCut write SetShortCut;
    property ExportUnitShortCut: TShortCut index 1 read GetShortCut write SetShortCut;
    property ExportOpenedShortCut: TShortCut index 2 read GetShortCut write SetShortCut;
    property ExportDPRShortCut: TShortCut index 3 read GetShortCut write SetShortCut;
    property ExportBPGShortCut: TShortCut index 4 read GetShortCut write SetShortCut;
    property ConfigShortCut: TShortCut index 5 read GetShortCut write SetShortCut;
    property DispGauge: Boolean read GetDispGauge write SetDispGauge;
    property BackgroundColor: TColor read FBackgroundColor write SetBackgroundColor;
    property FontBasic: TFont index 0 read GetFonts write SetFonts;
    property FontAssembler: TFont index 1 read GetFonts write SetFonts;
    property FontComment: TFont index 2 read GetFonts write SetFonts;
    property FontDirective: TFont index 3 read GetFonts write SetFonts;
    property FontIdentifier: TFont index 4 read GetFonts write SetFonts;
    property FontKeyWord: TFont index 5 read GetFonts write SetFonts;
    property FontNumber: TFont index 6 read GetFonts write SetFonts;
    property FontSpace: TFont index 7 read GetFonts write SetFonts;
    property FontString: TFont index 8 read GetFonts write SetFonts;
    property FontSymbol: TFont index 9 read GetFonts write SetFonts;
  end;

{$ENDIF CNWIZARDS_CNPAS2HTMLWIZARD}

implementation

{$IFDEF CNWIZARDS_CNPAS2HTMLWIZARD}

uses
  CnWizCompilerConst, CnEditControlWrapper, CnPas2HtmlWizard;

{$R *.DFM}

{ TCnPas2HtmlConfigForm }

procedure TCnPas2HtmlConfigForm.FormCreate(Sender: TObject);
var
  I: Integer;
begin
  for I := Low(FFontArray) to High(FFontArray) do
    FFontArray[I] := TFont.Create;
end;

procedure TCnPas2HtmlConfigForm.FormShow(Sender: TObject);
begin
  PageControl.ActivePageIndex := 0;
  if ComboBoxFont.ItemIndex < 0 then
    ComboBoxFont.ItemIndex := 0;
  shpBackground.Brush.Color := FBackgroundColor;
  ComboBoxFontChange(ComboBoxFont);
end;

procedure TCnPas2HtmlConfigForm.FormDestroy(Sender: TObject);
var
  I: Integer;
begin
  for I := Low(FFontArray) to High(FFontArray) do
    FFontArray[I].Free;
end;

function TCnPas2HtmlConfigForm.GetDispGauge: Boolean;
begin
  Result := CheckBoxDispGauge.Checked;
end;

function TCnPas2HtmlConfigForm.GetFonts(const Index: Integer): TFont;
begin
  Result := FFontArray[Index];
end;

function TCnPas2HtmlConfigForm.GetShortCut(
  const Index: Integer): TShortCut;
begin
  case Index of
    0: Result := hkCopySelected.HotKey;
    1: Result := hkExportUnit.HotKey;
    2: Result := hkExportOpened.HotKey;
    3: Result := hkExportDPR.HotKey;
    4: Result := hkExportBPG.HotKey;
    5: Result := hkConfig.HotKey;
  else
    Result := 0;
  end;
end;

procedure TCnPas2HtmlConfigForm.SetDispGauge(const Value: Boolean);
begin
  CheckBoxDispGauge.Checked := Value;
end;

procedure TCnPas2HtmlConfigForm.SetFonts(const Index: Integer;
  const Value: TFont);
begin
  if Assigned(Value) then
    FFontArray[Index].Assign(Value);
end;

procedure TCnPas2HtmlConfigForm.SetShortCut(const Index: Integer;
  const Value: TShortCut);
begin
  case Index of
    0: hkCopySelected.HotKey := Value;
    1: hkExportUnit.HotKey := Value;
    2: hkExportOpened.HotKey := Value;
    3: hkExportDPR.HotKey := Value;
    4: hkExportBPG.HotKey := Value;
    5: hkConfig.HotKey := Value;
  end;
end;

// 按序号返回对应的热键输入控件，用于冲突定位
function TCnPas2HtmlConfigForm.HotKeyByIndex(const Index: Integer): THotKey;
begin
  case Index of
    0: Result := hkCopySelected;
    1: Result := hkExportUnit;
    2: Result := hkExportOpened;
    3: Result := hkExportDPR;
    4: Result := hkExportBPG;
    5: Result := hkConfig;
  else
    Result := nil;
  end;
end;

procedure TCnPas2HtmlConfigForm.ComboBoxFontChange(Sender: TObject);
begin
  if ComboBoxFont.ItemIndex >= 0 then
  begin
    PanelDisp.Font := FFontArray[ComboBoxFont.ItemIndex];
    DispFontText;
  end;

  if FBackgroundColor <> clNone then
    PanelDisp.Color := FBackgroundColor
  else
    PanelDisp.Color := clWhite; // 默认白色
end;

procedure TCnPas2HtmlConfigForm.DispFontText;
var
  S: string;
begin
  if ComboBoxFont.ItemIndex >= 0 then
  begin
    S := Format('%s, %d', [FFontArray[ComboBoxFont.ItemIndex].Name,
      FFontArray[ComboBoxFont.ItemIndex].Size]);
    if fsBold in FFontArray[ComboBoxFont.ItemIndex].Style then
      S := S + ', Bold';
    if fsItalic in FFontArray[ComboBoxFont.ItemIndex].Style then
      S := S + ', Italic';
    LabelFontDisp.Caption := S;
  end;
end;

procedure TCnPas2HtmlConfigForm.ChangeFontActionExecute(Sender: TObject);
begin
  FontDialog.Font := FFontArray[ComboBoxFont.ItemIndex];
  if FontDialog.Execute then
  begin
    FFontArray[ComboBoxFont.ItemIndex].Assign(FontDialog.Font);
    PanelDisp.Font := FFontArray[ComboBoxFont.ItemIndex];
    if ComboBoxFont.ItemIndex = 0 then
      ResetFontsFromBasic(FFontArray[0]);
    DispFontText;
  end;
end;

procedure TCnPas2HtmlConfigForm.ResetFontActionExecute(Sender: TObject);
var
  TempFont: TFont;
begin
  TempFont := TFont.Create;
  try
    TempFont.Name := 'Courier New';  {Do NOT Localize}
    TempFont.Size := 10;
    ResetFontsFromBasic(TempFont);
  finally
    TempFont.Free;
  end;
  FBackgroundColor := clWhite;
  shpBackground.Brush.Color := FBackgroundColor;

  ComboBoxFont.ItemIndex := 0;
  ComboBoxFontChange(ComboBoxFont);
end;

procedure TCnPas2HtmlConfigForm.ResetFontsFromBasic(ABasicFont: TFont);
var
  TempFont: TFont;
begin
  TempFont := TFont.Create;
  try
    TempFont.Assign(ABasicFont);
    FontBasic := TempFont;
    
    TempFont.Color := clRed;
    FontAssembler := TempFont;

    TempFont.Color := clNavy;
    TempFont.Style := [fsItalic];
    FontComment := TempFont;

    TempFont.Style := [];
    TempFont.Color := clBlack;
    FontIdentifier := TempFont;

    TempFont.Color := clGreen;
    FontDirective := TempFont;

    TempFont.Color := clBlack;
    TempFont.Style := [fsBold];
    FontKeyWord := TempFont;

    TempFont.Style := [];
    FontNumber := TempFont;

    FontSpace := TempFont;

    TempFont.Color := clBlue;
    FontString := TempFont;

    TempFont.Color := clBlack;
    FontSymbol := TempFont;
  finally
    TempFont.Free;
  end;
end;

procedure TCnPas2HtmlConfigForm.PanelDispDblClick(Sender: TObject);
begin
  Self.ChangeFontAction.Execute;
end;

procedure TCnPas2HtmlConfigForm.btnHelpClick(Sender: TObject);
begin
  ShowFormHelp;
end;

function TCnPas2HtmlConfigForm.GetHelpTopic: string;
begin
  Result := 'CnPas2HtmlWizard';
end;

procedure TCnPas2HtmlConfigForm.actLoadExecute(Sender: TObject);
begin
  // 从封装好的注册表读取类中直接载入 IDE 的字体
  FFontArray[0].Assign(EditControlWrapper.FontBasic);
  FFontArray[1].Assign(EditControlWrapper.FontAssembler);
  FFontArray[2].Assign(EditControlWrapper.FontComment);
  FFontArray[3].Assign(EditControlWrapper.FontDirective);
  FFontArray[4].Assign(EditControlWrapper.FontIdentifier);
  FFontArray[5].Assign(EditControlWrapper.FontKeyWord);
  FFontArray[6].Assign(EditControlWrapper.FontNumber);
  FFontArray[7].Assign(EditControlWrapper.FontSpace);
  FFontArray[8].Assign(EditControlWrapper.FontString);
  FFontArray[9].Assign(EditControlWrapper.FontSymbol);
  FBackgroundColor := EditControlWrapper.BackgroundColor;
  shpBackground.Brush.Color := FBackgroundColor;

  ComboBoxFontChange(ComboBoxFont);
end;

procedure TCnPas2HtmlConfigForm.FormCloseQuery(Sender: TObject;
  var CanClose: Boolean);
var
  I, J, K: Integer;
  Wizard: TCnPas2HtmlWizard;
  Conflict: TCnShortCutConflict;
  OwnAct: TCustomAction;
  Items: TObjectList;
  Item: TCnShortCutConflictItem;
  HK: THotKey;
  SelIdx: Integer;
begin
  CanClose := True;
  if ModalResult <> mrOK then
    Exit;

  Wizard := nil;
  if CnWizardMgr.WizardByClass(TCnPas2HtmlWizard) <> nil then
    if CnWizardMgr.WizardByClass(TCnPas2HtmlWizard) is TCnPas2HtmlWizard then
      Wizard := TCnPas2HtmlWizard(CnWizardMgr.WizardByClass(TCnPas2HtmlWizard));

  if Wizard = nil then
    Exit;

  // 静默收集全部冲突（外部占用者与列表内部互相冲突），一次性汇总询问，避免逐条弹窗
  Items := TObjectList.Create(True);
  try
    for I := 0 to 5 do
    begin
      if GetShortCut(I) = 0 then
        Continue;

      // 外部占用者：IDE 中的 Action 或 CnWizards 中已注册的其它快捷键
      if FindShortCutConflict(GetShortCut(I),
        TCustomAction(Wizard.SubActions[I]), Conflict) then
      begin
        // 占用者若为本对话框中其它热键对应的命令，其最终快捷键以本对话框为准：
        // 对方已改走则为假冲突，仍占用则由下面的内部比对统一报告，此处一律跳过
        OwnAct := Conflict.OwnerAction;
        if (OwnAct = nil) and (Conflict.OwnerShortCut <> nil) then
          OwnAct := Conflict.OwnerShortCut.Action;

        J := -1;
        if OwnAct <> nil then
          for K := 0 to 5 do
            if TCustomAction(Wizard.SubActions[K]) = OwnAct then
            begin
              J := K;
              Break;
            end;

        if J < 0 then
        begin
          Item := TCnShortCutConflictItem.Create;
          Item.CommandName := StripHotkey(Wizard.SubActions[I].Caption);
          Item.ShortCutText := ShortCutToText(GetShortCut(I));
          Item.ItemIndex := I;
          Item.OwnerKind := Conflict.OwnerKind;
          Item.OwnerName := Conflict.OwnerName;
          Item.OwnerIndex := Conflict.ItemIndex;
          Item.OwnerAction := Conflict.OwnerAction;
          Item.OwnerShortCut := Conflict.OwnerShortCut;
          Items.Add(Item);
        end;
      end;

      // 内部冲突：与其他热键框设置了相同快捷键
      for J := 0 to I - 1 do
      begin
        if (GetShortCut(J) <> 0) and (GetShortCut(J) = GetShortCut(I)) then
        begin
          Item := TCnShortCutConflictItem.Create;
          Item.CommandName := StripHotkey(Wizard.SubActions[I].Caption);
          Item.ShortCutText := ShortCutToText(GetShortCut(I));
          Item.ItemIndex := I;
          Item.OwnerKind := scoInnerItem;
          Item.OwnerName := StripHotkey(Wizard.SubActions[J].Caption);
          Item.OwnerIndex := J;
          Item.OwnerAction := nil;
          Item.OwnerShortCut := nil;
          Items.Add(Item);
          Break; // 同值多条时只报告第一个占用者，避免重复提示
        end;
      end;
    end;

    if Items.Count = 0 then
      Exit; // 无冲突，正常关闭

    // 一次性汇总所有冲突：定位修改、全部保留或取消关闭
    SelIdx := -1;
    case ShowShortCutConflictSummary(Items, SelIdx) of
      sccIgnoreAll:
        CanClose := True; // 用户确认全部保留，允许关闭
      sccLocate:
        begin
          // 定位到选中冲突对应的热键框，让用户直接修改
          CanClose := False;
          HK := HotKeyByIndex(SelIdx);
          if HK <> nil then
            HK.SetFocus;
        end;
    else
      CanClose := False; // 取消，留在设置对话框中继续编辑
    end;
  finally
    Items.Free;
  end;
end;

procedure TCnPas2HtmlConfigForm.shpBackgroundMouseDown(Sender: TObject;
  Button: TMouseButton; Shift: TShiftState; X, Y: Integer);
begin
  dlgColor.Color := shpBackground.Brush.Color;
  if dlgColor.Execute then
  begin
    shpBackground.Brush.Color := dlgColor.Color;
    BackgroundColor := dlgColor.Color;
    ComboBoxFontChange(ComboBoxFont);
  end;
end;

procedure TCnPas2HtmlConfigForm.SetBackgroundColor(const Value: TColor);
begin
  FBackgroundColor := Value;
  shpBackground.Brush.Color := Value;
  ComboBoxFontChange(ComboBoxFont);
end;

{$ENDIF CNWIZARDS_CNPAS2HTMLWIZARD}
end.
