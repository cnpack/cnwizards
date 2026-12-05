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

unit CnWizMultiLang;
{* |<PRE>
================================================================================
* 软件名称：CnPack IDE 专家包
* 单元名称：专家包多语控制单元
* 单元作者：CnPack 开发组 master@cnpack.org
* 备    注：OldCreateOrder 必须为 False，才能正常调整边距
*           AutoScroll 必须为 False，才能正常缩放
*           所以要检查凡是 Sizable 的 Form，AutoScroll自动为 True，要手工改回来。
* 开发平台：PWin2000Pro + Delphi 5.01
* 兼容测试：PWin9X/2000/XP + Delphi 5/6/7 + C++Builder 5/6
* 本 地 化：该单元中的字符串均符合本地化处理方式
* 修改记录：2018.07.10
*               增加手动缩放的机制，不缩放时才应用 CnFormScaler。
*           2018.02.07
*               调整因主题不同导致客户区尺寸变化导致右下角控件显示不完全的问题。
*           2012.11.30
*               不使用 CnFormScaler 来处理字体，改用固定的96/72进行字体尺寸计算。
*           2009.01.07
*               加入位置保存功能
*           2004.11.19 V1.4
*               修正因多语切换引起的 Scaled=False 时字体还是会 Scaled 的 BUG (shenloqi)
*           2004.11.18 V1.3
*               将 TCnTranslateForm.FScaler 由 Private 变为 Protected (shenloqi)
*           2003.10.30 V1.2
*               增加返回 F1 显示帮助主题的虚拟方法 GetHelpTopic
*           2003.10.20 V1.1
*               增加无语言文件时的处理
*           2003.08.23 V1.0
*               创建单元
================================================================================
|</PRE>}

interface

{$I CnWizards.inc}

{$IFDEF TEST_APP}           // 是独立测试程序，必然是独立应用，本单元这里补一个
  {$DEFINE STAND_ALONE}
{$ENDIF}

// TEST_APP    表示编译成独立应用的测试程序
// STAND_ALONE 表示编译成独立应用，应该包含测试程序的情况，工程选项里应该注意

uses
  Windows, Messages, SysUtils, Classes, Forms, ActnList, Controls, Menus, Contnrs,
  StdCtrls, ExtCtrls, ComCtrls, IniFiles, Clipbrd, CheckLst, CnHashMap,
{$IFNDEF STAND_ALONE}
  CnDesignEditor, CnWizScaler, {$IFNDEF FPC} CnIDETranslator, {$ENDIF}
  {$IFDEF IDE_SUPPORT_THEMING} ToolsAPI, CnIDEMirrorIntf, {$ENDIF}
{$ELSE}
  CnWizLangID, 
{$ENDIF}
  CnConsts, CnWizClasses, CnLangUtils, CnWizTranslate, CnWizManager, CnWizOptions,
  CnWizConsts, CnCommon, CnLangMgr, CnHashLangStorage, CnLangStorage, CnWizHelp,
  CnWizUtils, CnWizIdeUtils, CnFormScaler, CnWizIni, CnLangCollection, CnWizCompilerConst;

type

{ TCnWizMultiLang }

  TCnWizMultiLang = class(TCnSubMenuWizard)
  private
    FLangCapture: Boolean;
{$IFDEF UNICODE}
    FHashMap: TCnStrToStrHashMap;
{$ELSE}
    FHashMap: TCnWideStrToWideStrHashMap;
{$ENDIF}
    FActiveFormChangedReg: Boolean;
    FIndexes: array of Integer;
    FTranslateIndex: Integer;
{$IFNDEF STAND_ALONE}
{$IFNDEF FPC}
    FTranslator: TCnMenuFormTranslator;
{$ENDIF}
{$ENDIF}
    procedure SetExtractorNoNameMode(E: TCnLangStringExtractor; F: TComponent);
  protected
    procedure SubActionExecute(Index: Integer); override;
    procedure SubActionUpdate(Index: Integer); override;

    procedure WizLanguageChanged(Sender: TObject);
    procedure UpdateTranslator(Sender: TObject);

    procedure ExtractorAllowItem(AObject: TObject; const PropName: string; var Allow: Boolean);
    procedure OnReceiveCmd(const Command: Cardinal; const SourceID: PAnsiChar;
      const DestID: PAnsiChar; const IDESets: TCnCompilers; const Params: TStrings); override;
    procedure ActiveFormChanged(Sender: TObject);
  public
    constructor Create; override;
    destructor Destroy; override;

    procedure AcquireSubActions; override;
    procedure RefreshSubActions; override;

    procedure Loaded; override;
    class procedure GetWizardInfo(var Name, Author, Email, Comment: string); override;
    class function IsInternalWizard: Boolean; override;
    function GetCaption: string; override;
    function GetHint: string; override;

    procedure DebugComand(Cmds: TStrings; Results: TStrings); override;
  end;

  { TCnTranslateForm }

  TCnTranslateForm = class(TForm)
  private
    FEnlarge: TCnWizSizeEnlarge;
    FActionList: TActionList;
    FHelpAction: TAction;
    procedure LanguageChanged(Sender: TObject);
    procedure OnHelp(Sender: TObject);
    procedure CheckDefaultFontSize;
    // 部分 Win7 主题会出现右下角超出窗体的现象，原因是 ClientHeight/ClientWidth
    // 会因为主题而缩小，遍历修复。注意重设 Anchors 时如果 FormCreate 事件里修改
    // 了尺寸，则会因为组件的 Explicit Bounds 导致尺寸复原，需要特殊处理，
    // 子类可重载 NeedAdjustRightBottomMargin 以不处理
    procedure AdjustRightBottomMargin;

    procedure ProcessSizeEnlarge;
    procedure ProcessGlyphForHDPI(AControl: TControl);
    procedure ProcessLazarusFormClientSize;
    {* 该函数是为在 FPC 中复用 Delphi 设计的窗体所进行的修补。
       Delphi 设计窗体在部分情况下会将尺寸保存至 ClientHeight 和 ClientWidth 属性中，
       而不是 Width 和 Height。但 FPC 并不使用 DFM/LFM 中记录的 ClientHeight 和 ClientWidth属性
       来设置自身尺寸，导致窗体子类创建后的尺寸永远是基类尺寸。
       此处做一下修补，在窗体 Loading 完成后，我们再读取分析一下本窗体的 DFM 资源字符串，
       找出其中的 ClientHeight 和 ClientWidth 属性的值，对窗体的 Width 和 Height 属性重新赋值。}
    procedure ProcessLazarusGroupBoxOffset;
    {* Delphi 和 Lazarus 的 TGroupBox，内部控件的 Y 坐标有偏差，大约 16，需要减去}

    procedure ProcessHotKeyControl;
    {* Delphi 12 起，HotKey 组件启用了退格删除回车，导致无法清空，此处恢复到旧版行为}

    function GetEnlarged: Boolean;
  protected
    FScaler: TCnFormScaler;

    procedure Loaded; override;
    procedure DoCreate; override;
    procedure DoDestroy; override;
    procedure ReadState(Reader: TReader); override;

    function NeedAdjustRightBottomMargin: Boolean; virtual;
    {* 控制子类是否要调整右下方向边距}

{$IFDEF CREATE_PARAMS_BUG}
    procedure CreateParams(var Params: TCreateParams); override;
{$ENDIF}

    procedure DoHelpError; virtual;
    procedure InitFormControls; virtual;
    {* 初始化窗体子控件}
    procedure DoLanguageChanged(Sender: TObject); virtual;
    {* 当前语言变更通知}
    function GetHelpTopic: string; virtual;
    {* 子类窗体重载此方法返回 F1 对应的帮助主题名称}
    function GetNeedPersistentPosition: Boolean; virtual;
    {* 子类窗体重载此方法返回是否需要保存窗体大小和位置供下次重启后恢复，默认不需要}
    procedure ShowFormHelp;
    {* 显示帮助内容}

    procedure EnlargeListViewColumns(ListView: TListView);
    {* 如果子类中有 ListView，可以用此方法来放大 ListView 的列宽}

    function CalcIntEnlargedValue(Value: Integer): Integer;
    {* 根据原始尺寸计算放大后的尺寸，给子类用的}
    function CalcIntUnEnlargedValue(Value: Integer): Integer;
    {* 根据放大后的尺寸计算原始尺寸，给子类用的}

    property Enlarge: TCnWizSizeEnlarge read FEnlarge;
    {* 供专家包子类窗口使用的缩放比例}
    property Enlarged: Boolean read GetEnlarged;
    {* 是否有缩放}

  public
    constructor Create(AOwner: TComponent); override;

    procedure Translate; virtual;
    {* 进行全窗体翻译}
  end;

function CnWizLangMgr: TCnCustomLangManager;
{* CnLanguageManager 的简略封装，保证返回的管理器能进行翻译 }

procedure InitLangManager;

function GetFileFromLang(const FileName: string): string;

procedure RegisterThemeClass;

implementation

{$R *.DFM}

uses
  CnWizShareImages, CnWizCmdMsg, CnWizNotifier, CnWideStrings
  {$IFDEF DEBUG}, CnDebug {$ENDIF};

type
  TControlHack = class(TControl);

const
  csLanguage = 'Language';
  csUITrans = 'UITrans';

  csEnglishID = 1033;
  csChineseID = 2052;

  csFixPPI = 96;
  csFixPerInch = 72;
  csRightBottomMargin = 8;

{$IFDEF STAND_ALONE}
  csLangDir = 'Lang\';
  csHelpDir = 'Help\';
{$ENDIF}

  csGenFile = 'C:\Temp\DelphiLang.txt';

var
  FStorage: TCnHashLangFileStorage;
  FDefaultFontSize: Integer = 8;

procedure RegisterThemeClass;
{$IFDEF IDE_SUPPORT_THEMING}
var
  {$IFDEF DELPHI102_TOKYO}
  Theming: ICnOTAIDEThemingServices250;
  {$ELSE}
  Theming: IOTAIDEThemingServices250;
  {$ENDIF}
{$ENDIF}
begin
{$IFDEF IDE_SUPPORT_THEMING}
  if Supports(BorlandIDEServices, StringToGUID(GUID_IOTAIDETHEMINGSERVICES250), Theming) then
  begin
    Theming.RegisterFormClass(TCnTranslateForm);
{$IFDEF DEBUG}
    CnDebugger.LogMsg('RegisterThemeClass to TCnTranslateForm.');
{$ENDIF}
  end;
{$ENDIF}
end;


procedure ExtractPopupMenuStrings(Res: TStringList; AForm: TComponent);

  procedure ProcessMenuItem(AMenuItem: TMenuItem);
  var
    I: Integer;
    S: string;
  begin
    if (AMenuItem = nil) or (AMenuItem.Caption = '-') then
      Exit;

    S := StringReplace(AMenuItem.Caption, '&', '', [rfReplaceAll]);

    // 去掉末尾的 ...
    if S <> '' then
    begin
      if S[Length(S)] = '.' then
        SetLength(S, Length(S) - 3);
    end;
    Res.Add(S);

    for I := 0 to AMenuItem.Count - 1 do
      ProcessMenuItem(AMenuItem.Items[I]);
  end;

  procedure ScanComponents(AParent: TComponent);
  var
    I, J: Integer;
    Comp: TComponent;
    Menu: TPopupMenu;
  begin
    if AParent = nil then
      Exit;

    for I := 0 to AParent.ComponentCount - 1 do
    begin
      Comp := AParent.Components[I];
      if Comp is TPopupMenu then
      begin
        Menu := TPopupMenu(Comp);
        Res.Add(AForm.Name + '.' + Menu.Owner.Name + '.' + Menu.Name);
        for J := 0 to Menu.Items.Count - 1 do
          ProcessMenuItem(Menu.Items[J]);
      end;

      if Comp.ComponentCount > 0 then
        ScanComponents(Comp);
    end;
  end;

begin
  if not Assigned(Res) or not Assigned(AForm) then
     Exit;

  ScanComponents(AForm);
end;

procedure InitLangManager;
var
  LangID: Cardinal;
  Idx: Integer;
  Item: TCnLanguageItem;
begin
  CnLanguageManager.AutoTranslate := False;
  CnLanguageManager.TranslateTreeNode := True;
  CnLanguageManager.UseDefaultFont := True;
  CnLanguageManager.UseClassWhenNoCompName := True;
  CnLanguageManager.UseClassExtra := True;

  FStorage := TCnHashLangFileStorage.Create(nil);
  FStorage.FileName := SCnWizLangFile;
  FStorage.StorageMode := smByDirectory;
  FStorage.ListLength := 64 * 1024;  // 一开始大一点准备加载较多条目

  try
{$IFNDEF STAND_ALONE}
    FStorage.LanguagePath := WizOptions.LangPath;
{$ELSE}
    FStorage.LanguagePath := _CnExtractFilePath(ParamStr(0)) + csLangDir;
{$ENDIF}
  except
    ; // 屏蔽自动检测语言文件时可能出的错
{$IFDEF DEBUG}
    CnDebugger.LogMsgError('Language Storage Initialization Error.');
{$ENDIF}
  end;

  // 将 2052 调整至首位
  Idx := FStorage.Languages.Find(csChineseID);
  if Idx > 0 then
  begin
    Item := FStorage.Languages.Add;
    Item.Assign(FStorage.Languages.Items[Idx]);
    FStorage.Languages.Items[Idx].Assign(FStorage.Languages.Items[0]);
    FStorage.Languages.Items[0].Assign(Item);
    Item.Free;
  end;
  CnLanguageManager.LanguageStorage := FStorage;

{$IFNDEF STAND_ALONE}
  LangID := WizOptions.CurrentLangID;
{$ELSE}
  LangID := GetWizardsLanguageID;
{$ENDIF}

  if FStorage.Languages.Find(LangID) >= 0 then
    CnLanguageManager.CurrentLanguageIndex := FStorage.Languages.Find(LangID)
  else
  begin
{$IFNDEF STAND_ALONE}
    // 在设置的 LangID 不存在的时候，默认设置成英文
    WizOptions.CurrentLangID := csEnglishID;
{$ENDIF}
    CnLanguageManager.CurrentLanguageIndex := FStorage.Languages.Find(csEnglishID);
  end;
end;

// CnLanguageManager 的简略封装，保证返回的管理器不为 nil 且能进行翻译
function CnWizLangMgr: TCnCustomLangManager;
begin
  if CnLanguageManager = nil then
    CreateLanguageManager;
  if CnLanguageManager.LanguageStorage = nil then
    InitLangManager;

  Result := CnLanguageManager;
end;

function GetFileFromLang(const FileName: string): string;
begin
  Result := CnWizHelp.GetFileFromLang(FileName);
end;

{ TCnWizMultiLang }

constructor TCnWizMultiLang.Create;
begin
  FTranslateIndex := -1; // 防御性初始化，FPC 下不会注册 CnTranslateMenu 来设置它
  if CnLanguageManager <> nil then
    CnLanguageManager.OnLanguageChanged := WizLanguageChanged;

  inherited;
  // 因为本 Wizard 不会被 Loaded调用，故需要手工 AcquireSubActions;
  if (CnLanguageManager.LanguageStorage <> nil)
    and (CnLanguageManager.LanguageStorage.LanguageCount > 0) then
    AcquireSubActions
  else
    Active := False;

{$IFDEF DEBUG}
  ActivateCmdReceiver; // 按需才开启
{$ENDIF}

{$IFNDEF STAND_ALONE}
{$IFNDEF FPC}
  FTranslator := TCnMenuFormTranslator.Create(FStorage);
{$ENDIF}
{$ENDIF}
end;

procedure TCnWizMultiLang.AcquireSubActions;
var
  I: Integer;
  S: string;
begin
{$IFNDEF STAND_ALONE}
{$IFNDEF FPC}
  FTranslateIndex := RegisterASubAction('CnTranslateMenu', '汉化界面');
  AddSepMenu;
{$ENDIF}
{$ENDIF}

  if FStorage.LanguageCount > 0 then
  begin
    SetLength(FIndexes, FStorage.LanguageCount);
    for I := 0 to FStorage.LanguageCount - 1 do
    begin
      S := CnLanguages.NameFromLocaleID[FStorage.Languages[I].LanguageID];
      if Pos('中国', S) <= 0 then
        S := StringReplace(S, '台湾', '中国台湾', [rfReplaceAll]);
      if Pos('中國', S) <= 0 then
      begin
        S := StringReplace(S, '台灣', '中國台灣', [rfReplaceAll]);
        S := StringReplace(S, '臺灣', '中國臺灣', [rfReplaceAll]);
      end;
 {$IFDEF LAZARUS}
     if Pos(#$E4#$B8#$AD#$E5#$9B#$BD, S) <= 0 then
       S := StringReplace(S, #$E5#$8F#$B0#$E6#$B9, #$E4#$B8#$AD#$E5#$9B#$BD#$E5#$8F#$B0#$E6#$B9, [rfReplaceAll]);
     if Pos(#$E4#$B8#$AD#$E5#$9C#$8B, S) <= 0 then
     begin
       S := StringReplace(S, #$E5#$8F#$B0#$E7#$81#$A3, #$E4#$B8#$AD#$E5#$9C#$8B#$E5#$8F#$B0#$E7#$81#$A3, [rfReplaceAll]);
       S := StringReplace(S, #$E8#$87#$BA#$E7#$81#$A3, #$E4#$B8#$AD#$E5#$9C#$8B#$E8#$87#$BA#$E7#$81#$A3, [rfReplaceAll]);
     end;
 {$ENDIF}
      FIndexes[I] := RegisterASubAction(csLanguage + IntToStr(I) + FStorage.
        Languages[I].Abbreviation, FStorage.Languages[I].LanguageName + ' - ' +
        S, 0, FStorage.Languages[I].LanguageName);
    end;
  end;
end;

destructor TCnWizMultiLang.Destroy;
begin
  FHashMap.Free;

  if FActiveFormChangedReg then
  begin
    CnWizNotifierServices.RemoveActiveFormNotifier(ActiveFormChanged);
    FActiveFormChangedReg := False;
  end;
{$IFNDEF STAND_ALONE}
{$IFNDEF FPC}
  FreeAndNil(FTranslator);
{$ENDIF}
{$ENDIF}
  FreeAndNil(FStorage);
  inherited;
end;

function TCnWizMultiLang.GetCaption: string;
begin
  Result := SCnWizMultiLangCaption;
end;

function TCnWizMultiLang.GetHint: string;
begin
  Result := SCnWizMultiLangHint;
end;

class procedure TCnWizMultiLang.GetWizardInfo(var Name, Author, Email,
  Comment: string);
begin
  Name := SCnWizMultiLangName;
  Author := SCnPack_LiuXiao;
  Email := SCnPack_LiuXiaoEmail;
  Comment := SCnWizMultiLangComment;
end;

class function TCnWizMultiLang.IsInternalWizard: Boolean;
begin
  Result := True;
end;

// 语言事件改变的处理事件
procedure TCnWizMultiLang.WizLanguageChanged(Sender: TObject);
begin
  if (CnLanguageManager <> nil) and (CnLanguageManager.LanguageStorage <> nil)
    and (CnLanguageManager.LanguageStorage.LanguageCount > 0) then
  begin
    CnTranslateConsts(Sender);
    CnWizardMgr.RefreshLanguage;
    CnWizardMgr.ChangeWizardLanguage;
{$IFNDEF STAND_ALONE}
    CnDesignEditorMgr.LanguageChanged(Sender);
{$ENDIF}
  end;
  CnWizNotifierServices.ExecuteOnApplicationIdle(UpdateTranslator);
end;

procedure TCnWizMultiLang.RefreshSubActions;
begin
  // 什么也不做，也不 inherited, 以阻止子 Action 被刷新。
end;

procedure TCnWizMultiLang.SubActionExecute(Index: Integer);
var
  I: Integer;
begin
  // FTranslateIndex 仅在非 FPC 非独立应用时被赋为汉化子项索引，其余情况构造时置为 -1
  if Index = FTranslateIndex then
  begin
    if WizOptions.CurrentLangID = csChineseID then
    begin
      SubActions[Index].Checked := not SubActions[Index].Checked;
{$IFNDEF STAND_ALONE}
{$IFNDEF FPC}
      if FTranslator <> nil then
      begin
        FTranslator.Active := SubActions[Index].Checked;
        WizOptions.TranslateUI := FTranslator.Active;
      end;
{$ENDIF}
{$ENDIF}
    end;
  end
  else
  begin
    for I := Low(FIndexes) to High(FIndexes) do
    begin
      if FIndexes[I] = Index then
      begin
        CnLanguageManager.CurrentLanguageIndex := I;
        WizOptions.CurrentLangID := FStorage.Languages[I].LanguageID;
      end;
    end;
  end;
end;

procedure TCnWizMultiLang.SubActionUpdate(Index: Integer);
var
  I: Integer;
  Sep: TMenuItem;
begin
  // FTranslateIndex 仅在非 FPC 非独立应用时被赋为汉化子项索引，其余情况构造时置为 -1
  if Index = FTranslateIndex then
  begin
    SubActions[Index].Visible := WizOptions.CurrentLangID = csChineseID;

    Sep := nil;
    for I := 0 to Menu.Count - 1 do
    begin
      if Menu.Items[I].Caption = '-' then
      begin
        Sep := Menu.Items[I];
        Break;
      end;
    end;

    if Sep <> nil then
      Sep.Visible := WizOptions.CurrentLangID = csChineseID;

{$IFNDEF STAND_ALONE}
{$IFNDEF FPC}
    if SubActions[Index].Visible then
    begin
      if FTranslator = nil then
        SubActions[Index].Checked := False
      else
        SubActions[Index].Checked := FTranslator.Active;
    end;
{$ENDIF}
{$ENDIF}
  end
  else
  begin
    for I := Low(FIndexes) to High(FIndexes) do
    begin
      if Index = FIndexes[I] then
        SubActions[Index].Checked := WizOptions.CurrentLangID =
          FStorage.Languages[I].LanguageID;
    end;
  end;
end;

procedure TCnWizMultiLang.UpdateTranslator(Sender: TObject);
begin
{$IFDEF DEBUG}
  CnDebugger.LogFmt('TCnWizMultiLang.UpdateTranslator. TranslateUI %d, CurrentLangID %d',
    [Ord(WizOptions.TranslateUI), WizOptions.CurrentLangID]);
{$ENDIF}
{$IFNDEF STAND_ALONE}
{$IFNDEF FPC}
  if FTranslator <> nil then
    FTranslator.Active := WizOptions.TranslateUI and (WizOptions.CurrentLangID = csChineseID);
{$ENDIF}
{$ENDIF}
end;

procedure TCnWizMultiLang.Loaded;
begin
{$IFNDEF STAND_ALONE}
{$IFNDEF FPC}
  UpdateTranslator(Self);
{$ENDIF}
{$ENDIF}
end;

procedure TCnWizMultiLang.DebugComand(Cmds, Results: TStrings);
begin
  inherited DebugComand(Cmds, Results);
{$IFNDEF STAND_ALONE}
{$IFNDEF FPC}
  if FTranslator <> nil then
    FTranslator.DebugCommand(Cmds, Results);
{$ENDIF}
{$ENDIF}
end;

procedure TCnWizMultiLang.OnReceiveCmd(const Command: Cardinal;
  const SourceID, DestID: PAnsiChar; const IDESets: TCnCompilers;
  const Params: TStrings);
var
  E: TCnLangStringExtractor;
  SL: TStringList;
  WL: TCnWideStringList;
  C, I, EP: Integer;
  S: string;
  Key, Value: TCnLangString;
  SV: TControl;

  function StringsContainsHead(const Head: string; Strings: TStrings): Boolean;
  var
    J: Integer;
  begin
    Result := False;
    if Head <> '' then
    begin
      for J := 0 to Strings.Count - 1 do
      begin
        if Pos(Head, Strings[J]) = 1 then
        begin
          Result := True;
          Exit;
        end;
      end;
    end;
  end;

  function CanDeleteItem(const Str: string): Boolean;
  begin
    Result := StrEndWith(Str, '=...') or StrEndWith(Str, '=-') or StrEndWith(Str, '=>')
      or StrEndWith(Str, '=>>') or StrEndWith(Str, '=<') or StrEndWith(Str, '=<<') or StrEndWith(Str, '=');
  end;

  function CreateExtrator: TCnLangStringExtractor;
  begin
    Result := TCnLangStringExtractor.Create;
    Result.SkipEmptyComponentName := False;
    Result.IgnoreRootFont := True;
    Result.FilterOptions := Result.FilterOptions - [tfFont];
    Result.OnAllowItem := ExtractorAllowItem;
  end;

  procedure SetExtractorMode(E: TCnLangStringExtractor;
    const Param: string; AComp: TComponent);
  begin
    if Param = 'class' then
      E.NoNameProcessType := cnptAtClassName
    else if Param = 'index' then
      E.NoNameProcessType := cnptIndex
    else
      SetExtractorNoNameMode(E, AComp);
  end;

  procedure TrimSortTranslationItems(List: TStringList);
  var
    J: Integer;
  begin
    for J := List.Count - 1 downto 0 do
    begin
      if CanDeleteItem(List[J]) then
        List.Delete(J);
    end;
    List.Sort;
  end;

begin
  if Command = CN_WIZ_CMD_GEN_MULTILANG then // 3535
  begin
{$IFDEF DEBUG}
    CnDebugger.LogMsg('CnWizMultiLang Get Cmd CN_WIZ_CMD_GEN_MULTILANG');
{$ENDIF}

    SL := nil;
    E := nil;

    try
      SL := TStringList.Create;
      E := CreateExtrator;

      S := '';
      if (Params <> nil) and (Params.Count > 0) then
        S := Params[0];

      if Screen.ActiveCustomForm <> nil then
      begin
        SetExtractorMode(E, S, Screen.ActiveCustomForm);
        E.GetFormStrings(Screen.ActiveCustomForm, SL, True);
{$IFDEF DEBUG}
        CnDebugger.LogFmt('CnWizMultiLang Get %d Items from %s',
          [SL.Count, Screen.ActiveCustomForm.ClassName]);
{$ENDIF}
        TrimSortTranslationItems(SL);
        Clipboard.AsText := SL.Text;
      end
      else
      begin
{$IFDEF DEBUG}
        CnDebugger.LogMsg('CnWizMultiLang NO Screen.ActiveCustomForm');
{$ENDIF}
      end;
    finally
      E.Free;
      SL.Free;
    end;
  end
  else if Command = CN_WIZ_CMD_GEN_MULTILANG_ALL then // 3536
  begin
{$IFDEF DEBUG}
    CnDebugger.LogMsg('CnWizMultiLang Get Cmd CN_WIZ_CMD_GEN_MULTILANG_ALL');
{$ENDIF}

    SL := nil;
    E := nil;

    try
      SL := TStringList.Create;
      E := CreateExtrator;

      S := '';
      if (Params <> nil) and (Params.Count > 0) then
        S := Params[0];

      for I := 0 to Screen.CustomFormCount - 1 do
      begin
        // 忽略我们专家包的窗体
        if Pos('TCn', Screen.CustomForms[I].ClassName) <> 1 then
        begin
          SetExtractorMode(E, S, Screen.CustomForms[I]);
          E.GetFormStrings(Screen.CustomForms[I], SL, True);
        end;
      end;

      TrimSortTranslationItems(SL);
      Clipboard.AsText := SL.Text;
    finally
      E.Free;
      SL.Free;
    end;
  end
  else if Command = CN_WIZ_CMD_TRANS_MULTILANG then
  begin
{$IFDEF DEBUG}
    CnDebugger.LogMsg('CnWizMultiLang Get Cmd CN_WIZ_CMD_TRANS_MULTILANG');
{$ENDIF}

    if Screen.ActiveCustomForm <> nil then
      CnLanguageManager.TranslateForm(Screen.ActiveCustomForm, True);
  end
  else if Command = CN_WIZ_CMD_TRANS_MULTILANG_ALL then
  begin
{$IFDEF DEBUG}
    CnDebugger.LogMsg('CnWizMultiLang Get Cmd CN_WIZ_CMD_TRANS_MULTILANG_ALL');
{$ENDIF}

    for I := 0 to Screen.CustomFormCount - 1 do
    begin
      // 忽略我们专家包的窗体
      if Pos('TCn', Screen.CustomForms[I].ClassName) <> 1 then
        CnLanguageManager.TranslateForm(Screen.CustomForms[I], True);
    end;
  end
  else if Command = CN_WIZ_CMD_ACTIVECHANGE_TRAN then
  begin
    if not FActiveFormChangedReg then
    begin
{$IFDEF DEBUG}
      CnDebugger.LogMsg('CnWizMultiLang Get Cmd CN_WIZ_CMD_ACTIVECHANGE_TRAN. Register ActiveFormChanged.');
{$ENDIF}
      CnWizNotifierServices.AddActiveFormNotifier(ActiveFormChanged);
      FActiveFormChangedReg := True;
    end;
  end
  else if Command = CN_WIZ_CMD_LOAD_MULTILANG_CLIP then
  begin
    if CnLanguageManager.LanguageStorage <> nil then
    begin
      SL := TStringList.Create;
      try
        SL.Text := Clipboard.AsText;
        C := 0;

        for I := 0 to SL.Count - 1 do
        begin
          S := SL[I];
          EP := Pos(DefEqual, S);
          if EP > 0 then
          begin
            CnLanguageManager.LanguageStorage.AddString(Copy(S, 1, EP - 1),
              Copy(S, EP + 1, Length(S) - EP));
            Inc(C);
          end;
        end;
{$IFDEF DEBUG}
        CnDebugger.LogMsg('CnWizMultiLang Get Cmd CN_WIZ_CMD_LOAD_MULTILANG_CLIP. Get Lang Items ' + IntToStr(C));
{$ENDIF}
      finally
        SL.Free;
      end;
    end;
  end
  else if Command = CN_WIZ_CMD_TRANS_MULTILANG_PRE then
  begin
    if (Params <> nil) and (Params.Count > 0) then
    begin
      for I := 0 to Screen.CustomFormCount - 1 do
      begin
        if StringsContainsHead(Screen.CustomForms[I].ClassName, Params) then
        begin
{$IFDEF DEBUG}
          CnDebugger.LogMsg('CnWizMultiLang Get Cmd CN_WIZ_CMD_TRANS_MULTILANG_PRE to Translate '
            + Screen.CustomForms[I].Name);
{$ENDIF}
          CnLanguageManager.TranslateForm(Screen.CustomForms[I], True, Params);
        end;
      end;
    end;
  end
  else if Command = CN_WIZ_CMD_MULTILANG_START_GEN then
  begin
    FreeAndNil(FHashMap);
    // 如果有文件参数，则载入，加载入 HashMap
    if Params.Count > 0 then
    begin
      S := Params[0];
      if Pos('FileName=', S) = 1 then
        Delete(S, 1, Length(S))
      else
        S := csGenFile;
    end
    else
      S := csGenFile;

{$IFDEF UNICODE}
    FHashMap := TCnStrToStrHashMap.Create;
{$ELSE}
    FHashMap := TCnWideStrToWideStrHashMap.Create;
{$ENDIF}

{$IFDEF DEBUG}
    CnDebugger.LogFmt('CnWizMultiLang Get Cmd CN_WIZ_CMD_MULTILANG_START_GEN. Load from %s', [S]);
{$ENDIF}
    if FileExists(S) then
    begin
      WL := TCnWideStringList.Create;
      try
        WL.LoadFromFile(S);
        for I := 0 to WL.Count - 1 do
        begin
          S := WL[I];
          EP := Pos(DefEqual, S);
          if EP > 0 then
            FHashMap.Add(Copy(S, 1, EP - 1), Copy(S, EP + 1,
              Length(S) - EP))
          else
            FHashMap.Add(S, '');
        end;
      finally
        WL.Free;
      end;
    end;
    FLangCapture := True;
{$IFDEF DEBUG}
    CnDebugger.LogFmt('CnWizMultiLang Load %d Items.', [FHashMap.Size]);
{$ENDIF}

    if not FActiveFormChangedReg then
    begin
      CnWizNotifierServices.AddActiveFormNotifier(ActiveFormChanged);
      FActiveFormChangedReg := True;
    end;
  end
  else if Command = CN_WIZ_CMD_MULTILANG_END_GEN then
  begin
    if FActiveFormChangedReg then
    begin
      CnWizNotifierServices.RemoveActiveFormNotifier(ActiveFormChanged);
      FActiveFormChangedReg := False;
    end;

    FLangCapture := False;

    if (FHashMap <> nil) and (FHashMap.Size > 0) then
    begin
      WL := TCnWideStringList.Create;
      try
        FHashMap.StartEnum;
        while FHashMap.GetNext(Key, Value) do
        begin
          if (Value <> '...') and (Value <> '-') and (Value <> '')
            and (Value <> '>') and (Value <> '>>') and (Value <> '<') and (Value <> '<<') then
            WL.Add(Key + DefEqual + Value);
        end;
        WL.Sort;

        if Params.Count > 0 then
        begin
          S := Params[0];
          if Pos('FileName=', S) = 1 then
            Delete(S, 1, Length(S))
          else
            S := csGenFile;
        end
        else
          S := csGenFile;

        WL.SaveToFile(S);
{$IFDEF DEBUG}
        CnDebugger.LogFmt('CnWizMultiLang Get Cmd CN_WIZ_CMD_MULTILANG_START_GEN. Save Items %d to %s',
          [WL.Count, S]);
{$ENDIF}
        FreeAndNil(FHashMap);
      finally
        WL.Free;
      end;
    end;
  end
  else if Command = CN_WIZ_CMD_GEN_SUBVIEW then
  begin
{$IFDEF DELPHI_OTA}
    SV := CnOtaGetCurrentEditWindowSubViewControl;
    if (SV <> nil) and (SV is TFrame) then
    begin
      SL := nil;
      E := nil;

      try
        SL := TStringList.Create;
        E := CreateExtrator;
        SetExtractorMode(E, S, SV);

        E.ForceFrameToForm := True;
        E.GetFormStrings(SV, SL, True);
        TrimSortTranslationItems(SL);
        Clipboard.AsText := SL.Text;
{$IFDEF DEBUG}
        CnDebugger.LogFmt('CnWizMultiLang Get Cmd CN_WIZ_CMD_GEN_SUBVIEW. Get Items %d',
          [SL.Count]);
{$ENDIF}
      finally
        SL.Free;
        E.Free;
      end;
    end;
{$ENDIF}
  end
  else if Command = CN_WIZ_CMD_TRANS_SUBVIEW then
  begin
{$IFDEF DELPHI_OTA}
    SV := CnOtaGetCurrentEditWindowSubViewControl;
    if (SV <> nil) and (SV is TCustomFrame) then
    begin
{$IFDEF DEBUG}
      CnDebugger.LogFmt('CnWizMultiLang Get Cmd CN_WIZ_CMD_TRANS_SUBVIEW. Trnaslate %s',
          [SV.ClassName]);
{$ENDIF}
      CnLanguageManager.TranslateFrame(TCustomFrame(SV));
    end;
{$ENDIF}
  end
  else if Command = CN_WIZ_CMD_GEN_MENU then
  begin
    SL := TStringList.Create;
    try
      ExtractPopupMenuStrings(SL, Screen.ActiveCustomForm);
{$IFDEF DEBUG}
      CnDebugger.LogFmt('CnWizMultiLang Get Cmd CN_WIZ_CMD_GEN_MENU. Extract %d',
          [SL.Count]);
{$ENDIF}
      if SL.Count > 0 then
        Clipboard.AsText := SL.Text;
    finally
      SL.Free;
    end;
  end;
end;

procedure TCnWizMultiLang.ExtractorAllowItem(AObject: TObject;
  const PropName: string; var Allow: Boolean);
var
  N: string;
  O: TComponent;
begin
{$IFDEF DEBUG}
//  if AObject is TComponent then
//    CnDebugger.LogFmt('CnWizMultiLang Check Name %s(%s).%s', [AObject.ClassName, TComponent(AObject).Name, PropName])
//  else
//    CnDebugger.LogFmt('CnWizMultiLang Check Class %s.%s', [AObject.ClassName, PropName]);
{$ENDIF}
{
  不需要获取的：
    Delphi 内部封装的 TPropCheckBox/TPropRadioGroup 的 PropField/ValueChecked、ValueUChecked 等属性
    我们的标题栏绘制按钮 TmxCaptionBarButtons 的所有相关组件
    TPopupMenu/TMainMenu/TMenuItem/TActionMainMenuBar/TIDEStyleMenuButton/TPopupActionBar，已由 MenuTranslator 翻译
    TCnWizAction/TCnWizMenuAction，（暂时不判断 actCn 开头）
    TAction 的 Category 等
    ...
}
  if AObject.ClassNameIs('TmxCaptionBarButtons') or
    AObject.ClassNameIs('TmxCaptionButtons') or
    AObject.ClassNameIs('TmxCaptionButton') or
    AObject.ClassNameIs('TCnWizAction') or
    AObject.ClassNameIs('TCnWizMenuAction') or
    AObject.ClassNameIs('TActionMainMenuBar') or
    AObject.ClassNameIs('TIDEStyleMenuButton') or
    AObject.ClassNameIs('TPopupActionBar') or
    AObject.ClassNameIs('TComponentToolbarFrame') or
    AObject.ClassNameIs('TInspListBox') or
    AObject.ClassNameIs('TStatusBar') or
    AObject.ClassNameIs('TCustomEditControl') or
    AObject.ClassNameIs('TEditControl') or
    AObject.ClassNameIs('TGalleryList') or
    AObject.ClassNameIs('TExplorerCheckListBox') or
    AObject.InheritsFrom(TMenuItem) or AObject.InheritsFrom(TMainMenu) or
    AObject.InheritsFrom(TPopupMenu) then
    Allow := False
  else if ( AObject.ClassNameIs('TPropCheckBox') or AObject.ClassNameIs('TPropRadioGroup') )
    and
    ((PropName = 'ValueChecked') or (PropName = 'ValueUnchecked') or (PropName = 'PropField')) then
    Allow := False
  else if AObject.ClassNameIs('TPropComboBox') and ( (PropName = 'Text') or (PropName = 'Items') or (PropName = 'PropField') ) then
    Allow := False
  else if AObject.ClassNameIs('THistoryPropComboBox') and
    ((PropName = 'HistoryList') or (PropName = 'Text') or (PropName = 'PropField') or (PropName = 'Items')) then
    Allow := False
  else if AObject is TAction then
  begin
    if PropName = 'Category' then
      Allow := False                 
    else if (TAction(AObject).Owner <> nil) and (PropName = 'Caption') and (TAction(AObject).Owner.ClassNameIs('TAppBuilder')) then
      Allow := False;    // 也不能把所有 Action 的 Caption 都忽略，有一部分没有在菜单项上翻译掉了
  end
  else if ((AObject is TCustomEdit) or AObject.ClassNameIs('TMaskEdit')) and (PropName = 'Text') then
    Allow := False
  else if AObject.ClassNameIs('TPropertySheetItem') and (PropName = 'PropertySheetClassName') then
    Allow := False
  else if (PropName = 'DefaultExt') or (PropName = 'PrioritySchedule') or (PropName = 'ActionBars') or (PropName = 'PropField')
    or (PropName = 'EditMask') or (PropName = 'StyleName') or (PropName = 'ImageName') or (PropName = 'HotImageName')
    or (PropName = 'Area') then  // 单纯的属性名判断
    Allow := False
  else if AObject is TComponent then // 组件进这里判断
  begin
    if csDesigning in TComponent(AObject).ComponentState then
    begin
      Allow := False;
      Exit;
    end;

    N := TComponent(AObject).Name;
    O := TComponent(AObject).Owner;
    if (AObject is TComboBox) and ((N = 'SpeedSetting') or (N = 'LangID') or (N = 'cbRecordAlign') or (N = 'ColorSchemeComboBox')
      or (N = 'PageNames') or (N = 'ClassList') or (N = 'PackageName') or (N = 'cmbxSourceFileType') or (N = 'cmbxSyntaxHighlighter') ) then
      Allow := False
    else if (AObject is TPanel) and ( (N = 'FontSample') or (N = 'GridFontsSample') ) then
      Allow := False
    else if (AObject is TListBox) and
      ((N = 'ElementList') or (N = 'lbEvents') or (N = 'ExceptListBox') or (N = 'ExceptionList') or (N = 'ItemList') or (N = 'PageListBox')
      or (N = 'WarningsList') or (N = 'DesignPackageList') or (N = 'WindowListBox') or (N = 'ControlList') or (N = 'ComponentsListBox')
      or (N = 'ComponentList') or (N = 'CategoryList') or (N = 'lstbxColors') or (N = 'Emulations') or (N = 'Enhancements') or (N = 'CreationList') ) then
      Allow := False
    else if (N = 'PageListBox') or (N = 'LabelPackageFile') or (N = 'TreeView1') or (N = 'ZoomPicker') or (N = 'TreeView')
      or (N = 'FilterImageList') or (N = 'AutoCreateForms') or (N = 'cbMainForm') or (N = 'tbsetPreviews') or (N = 'ElementList')
      or (N = 'cbSpeedSettings') then // 单纯的组件名判断
      Allow := False
    else if (AObject is TCheckListBox) and ( (N = 'ExceptListBox') or (N = 'DesignPackageList') or (N = 'WarningsList') or (N = 'ToolbarList') ) then
      Allow := False
    else if (AObject is TTabControl) and (N = 'TabControl') and (O <> nil) and O.ClassNameIs('TGalleryBrowseDlg') then
      Allow := False
    else if (AObject is TLabel) and
     ( (N = 'CodeSizeLabel') or (N = 'CompiledLabel') or (N = 'CompilerGroup') or (N = 'DataSizeLabel') or (N = 'FileSizeLabel')
      or (N = 'StackSizeLabel') or (N = 'PhysMem') or (N = 'LRegKey') or (N = 'RegisterNumber') or (N = 'PatentInfo') or (N = 'OS')
      or (N = 'Copyright')) then
      Allow := False
    else if (N = 'CnSrcEditorNav') or (N = 'CnSrcEditorToolBar') or (N = 'CnSrcEditorDesignToolBar') or
      ((Pos('Cn', N) = 1) and (Pos('_ToolBar', N) > 1)) then
      Allow := False;
  end;

{$IFDEF DEBUG}
//  CnDebugger.LogFmt('CnWizMultiLang On ExtractorAllowItem %s.%s', [AObject.ClassName, PropName]);
{$ENDIF}
end;

procedure TCnWizMultiLang.ActiveFormChanged(Sender: TObject);
var
  I, EP: Integer;
  E: TCnLangStringExtractor;
  SL: TStringList;
  S: string;
begin
  if FLangCapture then
  begin
    if (Screen.ActiveCustomForm <> nil) and (FHashMap <> nil) then
    begin
      E := TCnLangStringExtractor.Create;
      E.SkipEmptyComponentName := False;
      E.IgnoreRootFont := True;
      E.FilterOptions := E.FilterOptions - [tfFont];
      E.OnAllowItem := ExtractorAllowItem;

      SL := TStringList.Create;
      try
{$IFDEF DEBUG}
        CnDebugger.LogFmt('CnWizMultiLang.ActiveFormChanged. To Capture %s.',
          [Screen.ActiveCustomForm.ClassName]);
{$ENDIF}
        SetExtractorNoNameMode(E, Screen.ActiveCustomForm);
        E.GetFormStrings(Screen.ActiveCustomForm, SL, True);
        for I := 0 to SL.Count - 1 do
        begin
          S := SL[I];
          EP := Pos(DefEqual, S);
          if EP > 0 then
            FHashMap.Add(Copy(S, 1, EP - 1), Copy(S, EP + 1,
              Length(S) - EP))
          else
            FHashMap.Add(S, '');
        end;
{$IFDEF DEBUG}
        CnDebugger.LogFmt('CnWizMultiLang.ActiveFormChanged %s. Capture %d. Total %d',
          [Screen.ActiveCustomForm.ClassName, SL.Count, FHashMap.Size]);
{$ENDIF}
      finally
        SL.Free;
      end;
    end;
  end;
end;

procedure TCnWizMultiLang.SetExtractorNoNameMode(E: TCnLangStringExtractor;
  F: TComponent);
begin
  if (F <> nil) and (E <> nil) then
  begin
    if F.ClassNameIs('TProjectOptionsDialog') {$IFDEF UNCODE} or F.ClassNameIs(SCnEnvOptionDlgClassName) {$ENDIF}
      or F.ClassNameIs('TDelphiProjectOptionsDialog') or F.ClassNameIs('TCppProjOptsDlg') then
      E.NoNameProcessType := cnptAtClassName
    else
      E.NoNameProcessType := cnptIndex;
  end;
end;

{ TCnTranslateForm }

procedure TCnTranslateForm.DoCreate;
{$IFDEF IDE_SUPPORT_THEMING}
var
  Theming: IOTAIDEThemingServices;
{$ENDIF}
begin
  FActionList := TActionList.Create(Self);
  FHelpAction := TAction.Create(Self);
  FHelpAction.ShortCut := ShortCut(VK_F1, []);
  FHelpAction.OnExecute := OnHelp;
  FHelpAction.ActionList := FActionList;
  DisableAlign;
  try
    Translate;
    if not Scaled then
    begin
      CheckDefaultFontSize;
      Font.Height := -MulDiv(FDefaultFontSize, csFixPPI, csFixPerInch);
    end;
  finally
    EnableAlign;
  end;
  DoLanguageChanged(CnLanguageManager);
  inherited;

{$IFDEF IDE_SUPPORT_THEMING}
  try
  if Supports(BorlandIDEServices, IOTAIDEThemingServices, Theming) then
    if (Theming <> nil) and Theming.IDEThemingEnabled then
    begin
      Theming.ApplyTheme(Self);
{$IFDEF DEBUG}
      CnDebugger.LogMsg(ClassName + ' Apply Theme.');
{$ENDIF}
    end;
  except
    ; // Maybe cause NullPointer Exception in IDEServices.TIDEServices.ApplyTheme, Only catch it
{$IFDEF DEBUG}
    CnDebugger.LogMsg(ClassName + ' Apply Theme Error!');
{$ENDIF}
  end;
{$ENDIF}

{$IFNDEF STAND_ALONE}
{$IFDEF DELPHI_IDE_WITH_HDPI}
  if Menu <> nil then
  begin
    if Menu.Images = dmCnSharedImages.Images then
      Menu.Images := dmCnSharedImages.VirtualImages;
  end;
{$ENDIF}
{$ENDIF}

  ProcessSizeEnlarge;
  ProcessGlyphForHDPI(Self);

  ProcessLazarusFormClientSize;
  ProcessLazarusGroupBoxOffset;

  ProcessHotKeyControl;

  if NeedAdjustRightBottomMargin then
    AdjustRightBottomMargin;   // inherited 中会调用 FormCreate 事件，有可能改变了 Width/Height
end;

procedure TCnTranslateForm.DoDestroy;
{$IFNDEF STAND_ALONE}
var
  Ini: TCustomIniFile;
{$ENDIF}
begin
{$IFNDEF STAND_ALONE}
  // 保存位置，但停靠不保存
  if (Parent = nil) and GetNeedPersistentPosition and (Position in [poDesigned,
    poDefault, poDefaultPosOnly, poDefaultSizeOnly]) then
  begin
    Ini := WizOptions.CreateRegIniFile;
    try
      Ini.WriteInteger(SCnFormPosition, ClassName + SCnFormPositionTop, Top);
      Ini.WriteInteger(SCnFormPosition, ClassName + SCnFormPositionLeft, Left);
      Ini.WriteInteger(SCnFormPosition, ClassName + SCnFormPositionWidth, Width);
      Ini.WriteInteger(SCnFormPosition, ClassName + SCnFormPositionHeight, Height);
    finally
      Ini.Free;
    end;
  end;
{$ENDIF}

  FHelpAction.Free;
  FActionList.Free;
  FScaler.Free;
  if CnLanguageManager <> nil then
    CnLanguageManager.RemoveChangeNotifier(LanguageChanged);
  inherited;
end;

procedure TCnTranslateForm.Loaded;
{$IFNDEF STAND_ALONE}
var
  Ini: TCustomIniFile;
  I: Integer;
{$ENDIF}
begin
{$IFDEF IDE_SUPPORT_HDPI}
  Scaled := True;
{$ENDIF}

  inherited;
  FScaler := TCnFormScaler.Create(Self);
{$IFNDEF STAND_ALONE}
  if not GetEnlarged then // 不放大时才处理
    FScaler.DoEffects;
{$ELSE}
  FScaler.DoEffects;
{$ENDIF}
  InitFormControls;

{$IFNDEF STAND_ALONE}
  // 读取并恢复位置
  if GetNeedPersistentPosition then
  begin
    Ini := WizOptions.CreateRegIniFile;
    try
      I := Ini.ReadInteger(SCnFormPosition, ClassName + SCnFormPositionTop, -1);
      if I <> -1 then Top := I;
      I := Ini.ReadInteger(SCnFormPosition, ClassName + SCnFormPositionLeft, -1);
      if I <> -1 then Left := I;
      I := Ini.ReadInteger(SCnFormPosition, ClassName + SCnFormPositionWidth, -1);
      if I <> -1 then Width := I;
      I := Ini.ReadInteger(SCnFormPosition, ClassName + SCnFormPositionHeight, -1);
      if I <> -1 then Height := I;

      Position := poDesigned;
    finally
      Ini.Free;
    end;
  end;
{$ENDIF}
end;

procedure TCnTranslateForm.ReadState(Reader: TReader);
begin
  inherited;
  {$IFNDEF NO_OLDCREATEORDER}
  OldCreateOrder := False;
  {$ENDIF}
end;

{$IFDEF CREATE_PARAMS_BUG}

procedure TCnTranslateForm.CreateParams(var Params: TCreateParams);
var
  OldLong: LongInt;
  AHandle: THandle;
  NeedChange: Boolean;
begin
  NeedChange := False;
  OldLong := 0;
  AHandle := Application.ActiveFormHandle;
  if AHandle <> 0 then
  begin
    OldLong := GetWindowLong(AHandle, GWL_EXSTYLE);
    NeedChange := OldLong and WS_EX_TOOLWINDOW = WS_EX_TOOLWINDOW;
    if NeedChange then
    begin
{$IFDEF DEBUG}
      CnDebugger.LogMsg('TCnTranslateForm: D2009 Bug fix: HWnd for WS_EX_TOOLWINDOW style.');
{$ENDIF}
      SetWindowLong(AHandle, GWL_EXSTYLE, OldLong and not WS_EX_TOOLWINDOW);
    end;
  end;

  inherited; // 先处理完当前窗口的风格后调用原例程，之后恢复

  if NeedChange and (OldLong <> 0) then
    SetWindowLong(AHandle, GWL_EXSTYLE, OldLong);
end;

{$ENDIF CREATE_PARAMS_BUG}

procedure TCnTranslateForm.OnHelp(Sender: TObject);
var
  Topic: string;
begin
  Topic := GetHelpTopic;
  if Topic <> '' then
  begin
{$IFDEF STAND_ALONE}
    if not CnWizHelp.ShowHelp(Topic) then
      DoHelpError;
{$ELSE}
    CnWizUtils.ShowHelp(Topic);
{$ENDIF}
  end;
end;

procedure TCnTranslateForm.AdjustRightBottomMargin;
var
  I, V, MinH, MinW, RightBottomMargin: Integer;
  AControl: TControlHack;
  List: TObjectList;
  AnchorsArray: array of TAnchors;
  Added: Boolean;
{$IFDEF DEBUG}
  C1, C2: Integer;
{$ENDIF}
begin
{$IFNDEF STAND_ALONE}
  RightBottomMargin := Round(csRightBottomMargin * GetFactorFromSizeEnlarge(FEnlarge));
{$ELSE}
  RightBottomMargin := csRightBottomMargin;
{$ENDIF}
  MinH := RightBottomMargin;
  MinW := RightBottomMargin;

{$IFDEF DEBUG}
  CnDebugger.LogFmt('AdjustRightBottomMargin. Original Width %d, Height %d. ClientWidth %d, ClientHeight %d, BorderWidth %d.',
    [Width, Height, ClientWidth, ClientHeight, BorderWidth]);
{$ENDIF}

  List := TObjectList.Create(False);
  try
    for I := ControlCount - 1 downto 0 do
    begin
      if Controls[I].Align <> alNone then
        Continue;

      Added := False;
      V := ClientWidth - BorderWidth - Controls[I].Left - Controls[I].Width;
      if V < RightBottomMargin then
      begin
{$IFDEF DEBUG}
        CnDebugger.LogFmt('AdjustRightBottomMargin. Found Width Beyond Controls: %s, %d. Left %d, Width %d.',
          [Controls[I].Name, V, Controls[I].Left, Controls[I].Width]);
{$ENDIF}

        List.Add(Controls[I]);
        Added := True;

        if V < MinW then
          MinW := V;
      end;

      V := ClientHeight - BorderWidth - Controls[I].Top - Controls[I].Height;
      if V < RightBottomMargin then
      begin
{$IFDEF DEBUG}
        CnDebugger.LogFmt('AdjustRightBottomMargin. Found Height Beyond Controls: %s, %d. Top %d, Height %d.',
          [Controls[I].Name, V, Controls[I].Top, Controls[I].Height]);
{$ENDIF}
        if not Added then
          List.Add(Controls[I]);

        if V < MinH then
          MinH := V;
      end;
    end;

{$IFDEF DEBUG}
    C1 := 0;
    C2 := 0;
{$ENDIF}

    if List.Count > 0 then
    begin
      // List 中的控件，需要保存其 Anchors，然后设置 Left/Top
      // 然后根据 MinW/MinH 重设窗体宽高，然后将 Anchors 设置回来
      SetLength(AnchorsArray, List.Count);
      for I := 0 to List.Count - 1 do
      begin
        AControl := TControlHack(List[I]);
        AnchorsArray[I] := AControl.Anchors;
        if AControl.Anchors <> [akTop, akLeft] then
        begin
{$IFDEF TCONTROL_HAS_EXPLICIT_BOUNDS}
          AControl.UpdateExplicitBounds;
{$ENDIF}
          AControl.Anchors := [akTop, akLeft];
{$IFDEF DEBUG}
          Inc(C1);
{$ENDIF}
        end;
      end;

{$IFDEF DEBUG}
      CnDebugger.LogFmt('AdjustRightBottomMargin Before Change Form Width %d, Height %d. %d Controls to Adjust.',
        [Width, Height, C1]);
{$ENDIF}

      if MinW < RightBottomMargin then
        Width := Width + (RightBottomMargin - MinW);
      if MinH < RightBottomMargin then
        Height := Height + (RightBottomMargin - MinH);

{$IFDEF DEBUG}
      CnDebugger.LogFmt('AdjustRightBottomMargin Changed Form to Width %d, Height %d.',
        [Width, Height]);
{$ENDIF}

      for I := 0 to List.Count - 1 do
      begin
        AControl := TControlHack(List[I]);
        if AControl.Anchors <> AnchorsArray[I] then
        begin
          AControl.Anchors := AnchorsArray[I];
{$IFDEF DEBUG}
          Inc(C2);
{$ENDIF}
        end;
      end;
{$IFDEF DEBUG}
      CnDebugger.LogFmt('AdjustRightBottomMargin %d Controls Restored after Changing Form Size.',
        [C2]);
{$ENDIF}
    end;
  finally
    List.Free;
  end;
end;

procedure TCnTranslateForm.CheckDefaultFontSize;
var
  Storage: TCnCustomLangStorage;
  Language: TCnLanguageItem;
begin
  Storage := CnLanguageManager.LanguageStorage;
  Language := nil;
  if Storage <> nil then
  begin
    Language := Storage.CurrentLanguage;
    if Storage.FontInited and (Storage.DefaultFont <> nil) then
      FDefaultFontSize := Storage.DefaultFont.Size;
  end;

  if (Language <> nil) and (Language.DefaultFont <> nil) then
    FDefaultFontSize := Language.DefaultFont.Size;

{$IFDEF DEBUG}
  CnDebugger.LogMsg('TCnTranslateForm.CheckDefaultFontSize. Get Default Font Size: ' + IntToStr(FDefaultFontSize));
{$ENDIF}        
end;

procedure TCnTranslateForm.LanguageChanged(Sender: TObject);
begin
  DisableAlign;
  try
    CnLanguageManager.TranslateForm(Self);
    if not Scaled then
    begin
      CheckDefaultFontSize;
      Font.Height := -MulDiv(FDefaultFontSize, csFixPPI, csFixPerInch);
    end;
  finally
    EnableAlign;
  end;
  DoLanguageChanged(Sender);
end;

procedure TCnTranslateForm.InitFormControls;
{$IFDEF COMBOBOX_CHS_BUG}
var
  I: Integer;
{$ENDIF}
begin
{$IFDEF COMBOBOX_CHS_BUG}
  for I := 0 to ComponentCount - 1 do
    if Components[I] is TCustomComboBox then
      TComboBox(Components[I]).AutoComplete := False;
{$ENDIF}
end;

procedure TCnTranslateForm.DoLanguageChanged(Sender: TObject);
begin
  // 基类啥都不干
end;

function TCnTranslateForm.GetHelpTopic: string;
begin
  Result := '';
end;

procedure TCnTranslateForm.DoHelpError;
begin
  ErrorDlg(SCnNoHelpofThisLang);
end;

procedure TCnTranslateForm.ShowFormHelp;
begin
  FHelpAction.Execute;
end;

procedure TCnTranslateForm.Translate;
begin
{$IFDEF DEBUG}
  CnDebugger.LogEnter(ClassName + '|TCnTranslateForm.Translate');
{$ENDIF}
  if (CnLanguageManager <> nil) and (CnLanguageManager.LanguageStorage <> nil)
    and (CnLanguageManager.LanguageStorage.LanguageCount > 0) then
  begin
    CnLanguageManager.AddChangeNotifier(LanguageChanged);
    Screen.Cursor := crHourGlass;
    try
      CnLanguageManager.TranslateForm(Self);
    finally
      Screen.Cursor := crDefault;
    end;
  end
  else
  begin
{$IFDEF DEBUG}
    CnDebugger.LogMsgError('CnWizards Form MultiLang Initialization Error. Use English Font as default.');
{$ENDIF}
    // 因初始化失败而无语言条目，因原始窗体是英文，故设置为英文字体
    Font.Charset := DEFAULT_CHARSET;
  end;
{$IFDEF DEBUG}
  CnDebugger.LogLeave(ClassName + '|TCnTranslateForm.Translate');
{$ENDIF}
end;

function TCnTranslateForm.GetNeedPersistentPosition: Boolean;
begin
  Result := False;
end;

constructor TCnTranslateForm.Create(AOwner: TComponent);
begin
{$IFNDEF STAND_ALONE}
  FEnlarge := WizOptions.SizeEnlarge;
{$ENDIF}
  inherited;
  // 避免 Loaded 时还未获得 FEnlarge 值
end;

procedure TCnTranslateForm.ProcessSizeEnlarge;
{$IFNDEF STAND_ALONE}
var
  Factor: Single;
  AEnlarge: TCnWizSizeEnlarge;
{$ENDIF}
begin
{$IFNDEF STAND_ALONE}
  if Enlarged then
  begin
    // 判断单显示器情况下，当前的放大倍数是否会超出 Screen 的尺寸，超则降档
    Factor := GetFactorFromSizeEnlarge(FEnlarge);
    if Screen.MonitorCount = 1 then
    begin
      AEnlarge := FEnlarge;
      while (Width * Factor >= Screen.Width - 30) or
        (Height * Factor >= Screen.Height - 30) do
      begin
        AEnlarge := TCnWizSizeEnlarge(Ord(AEnlarge) - 1);
        Factor := GetFactorFromSizeEnlarge(AEnlarge);

        if AEnlarge = wseOrigin then
          Exit;

{$IFDEF DEBUG}
        CnDebugger.LogFmt('Form %s Width %d Height %d Bigger Than Screen if Enlarged. Shrink it.',
          [ClassName, Width, Height]);
{$ENDIF}
      end;
      FEnlarge := AEnlarge; // 保存修剪过的放大倍数
    end;

    ScaleForm(Self, Factor);
  end;
{$ENDIF}
end;

procedure TCnTranslateForm.EnlargeListViewColumns(ListView: TListView);
var
  I: Integer;
begin
  if (FEnlarge = wseOrigin) or (ListView = nil) or (ListView.ViewStyle <> vsReport) then
    Exit;

  for I := 0 to ListView.Columns.Count - 1 do
  begin
    if ListView.Columns[I].Width > 0 then
      ListView.Columns[I].Width := Round(ListView.Columns[I].Width * GetFactorFromSizeEnlarge(FEnlarge));
  end;
end;

function TCnTranslateForm.CalcIntEnlargedValue(Value: Integer): Integer;
begin
  Result := WizOptions.CalcIntEnlargedValue(FEnlarge, Value);
end;

function TCnTranslateForm.CalcIntUnEnlargedValue(Value: Integer): Integer;
begin
  Result := WizOptions.CalcIntUnEnlargedValue(FEnlarge, Value);
end;

function TCnTranslateForm.GetEnlarged: Boolean;
begin
  Result := FEnlarge <> wseOrigin;
end;

procedure TCnTranslateForm.ProcessGlyphForHDPI(AControl: TControl);
{$IFDEF IDE_SUPPORT_HDPI}
var
  I: Integer;
  W: TWinControl;
{$ENDIF}
begin
{$IFDEF IDE_SUPPORT_HDPI}
  if AControl.ClassNameIs('TSpeedButton') or AControl.ClassNameIs('TBitBtn') then
    CnEnlargeButtonGlyphForHDPI(AControl);

  if AControl is TWinControl then
  begin
    W := AControl as TWinControl;
    for I := 0 to W.ControlCount - 1 do
      ProcessGlyphForHDPI(W.Controls[I]);
  end;
{$ENDIF}
end;

procedure TCnTranslateForm.ProcessLazarusFormClientSize;
{$IFDEF FPC}
var
  ResName, Head, S: string;
  ResInstance: HRSRC;
  Stream: TResourceStream;
  Mem: TMemoryStream;
  Ref: TCustomMemoryStream;
  DFMs: TStringList;
  I, V: Integer;

  function ParseIntValue(const Line: string; const NeedPropName: string;
    out IntValue: Integer): Boolean;
  var
    E: Integer;
    H, T: string;
  begin
    Result := False;
    E := Pos('=', Line);
    if E > 0 then
    begin
      H := Trim(Copy(Line, 1, E - 1));
      if H = NeedPropName then
      begin
        T := Trim(Copy(Line, E + 1, MaxInt));
        Val(T, IntValue, E);
        Result := E = 0;
      end;
    end;
  end;

{$ENDIF}
begin
{$IFDEF FPC}
{$IFDEF DEBUG}
  CnDebugger.LogMsg('TCnTranslateForm.ProcessLazarusFormClientSize');
{$ENDIF}

  ResName := UpperCase(ClassName);
  ResInstance := FindResource(HInstance, PChar(ResName), RT_RCDATA);
  if ResInstance <> 0 then
  begin
{$IFDEF DEBUG}
    CnDebugger.LogMsg('TCnTranslateForm.ProcessLazarusFormClientSize. Found Resoure Instance.');
{$ENDIF}
    Mem := nil;
    Stream := nil;
    DFMs := nil;

    try
      Stream := TResourceStream.Create(HInstance, ResName, RT_RCDATA);
      if Stream.Size > 4 then
      begin
        // 判断 TPF0
        SetLength(Head, 4);
        Move(Stream.Memory^, Head[1], 4);
        if Head = 'TPF0' then
        begin
{$IFDEF DEBUG}
          CnDebugger.LogMsg('TCnTranslateForm.ProcessLazarusFormClientSize. Binary Stream to Convert.');
{$ENDIF}
          Mem := TMemoryStream.Create;
          ObjectBinaryToText(Stream, Mem);
          Mem.Position := 0;
          Ref := Mem;
        end
        else
        begin
{$IFDEF DEBUG}
          CnDebugger.LogMsg('TCnTranslateForm.ProcessLazarusFormClientSize. Text Stream.');
{$ENDIF}
          Ref := Stream;
        end;
        SetLength(S, Ref.Size);
        Move(Ref.Memory^, S[1], Ref.Size);

        DFMs := TStringList.Create;
        DFMs.Text := S;
{$IFDEF DEBUG}
        CnDebugger.LogMsg('TCnTranslateForm.ProcessLazarusFormClientSize. DFM Lines ' + IntToStr(DFMs.Count));
{$ENDIF}
        for I := 1 to DFMs.Count - 1 do // 第一行 object 或 inherited 窗体名不处理
        begin
          if ParseIntValue(DFMs[I], 'ClientHeight', V) then
          begin
            Height := V; // + GetSystemMetrics(SM_CYCAPTION);
{$IFDEF DEBUG}
            CnDebugger.LogMsg('TCnTranslateForm.ProcessLazarusFormClientSize. Set Height to ' + IntToStr(V));
{$ENDIF}
          end
          else if ParseIntValue(DFMs[I], 'ClientWidth', V) then
          begin
            Width := V;
{$IFDEF DEBUG}
            CnDebugger.LogMsg('TCnTranslateForm.ProcessLazarusFormClientSize. Set Width to ' + IntToStr(V));
{$ENDIF}
          end;
          if Copy(Trim(DFMs[I]), 1, Length('object')) = 'object' then
            Break;
        end;
      end;
    finally
      DFMs.Free;
      Stream.Free;
      Mem.Free;
    end;
  end;
{$ENDIF}
end;

procedure TCnTranslateForm.ProcessLazarusGroupBoxOffset;
{$IFDEF FPC}
const
  OFFSET = 16;
var
  I, J: Integer;
  G: TGroupBox;
{$ENDIF}
begin
{$IFDEF FPC}
  for I := 0 to ComponentCount - 1 do
  begin
    if Components[I] is TGroupBox then
    begin
      G := TGroupBox(Components[I]);
      for J := 0 to G.ControlCount - 1 do // 暂不嵌套处理
      begin
        if G.Controls[J].Top >= OFFSET then
          G.Controls[J].Top := G.Controls[J].Top - OFFSET;
      end;
    end;
  end;
{$ENDIF}
end;

procedure TCnTranslateForm.ProcessHotKeyControl;
{$IFDEF VCL_HOTKEY_NEWKEY}
var
  I: Integer;
{$ENDIF}
begin
{$IFDEF VCL_HOTKEY_NEWKEY}
  for I := 0 to ComponentCount - 1 do
  begin
    if Components[I] is THotKey then
      DisableNewKeysInHotKey(THotKey(Components[I]));
  end;
{$ENDIF}
end;

function TCnTranslateForm.NeedAdjustRightBottomMargin: Boolean;
begin
{$IFDEF LAZARUS}
  Result := False;
{$ELSE}
  Result := True;
{$ENDIF}
end;

initialization
{$IFDEF STAND_ALONE}
  CreateLanguageManager;
  InitLangManager;
{$ENDIF}

{$IFDEF DEBUG}
  CnDebugger.LogMsg('Initialization Done: CnWizMultiLang.');
{$ENDIF}

finalization
{$IFDEF DEBUG}
  CnDebugger.LogEnter('CnWizMultiLang finalization.');
{$ENDIF}

  if FStorage <> nil then
    FreeAndNil(FStorage);

{$IFDEF DEBUG}
  CnDebugger.LogLeave('CnWizMultiLang finalization.');
{$ENDIF}
end.
