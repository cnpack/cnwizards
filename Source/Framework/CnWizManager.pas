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

unit CnWizManager;
{* |<PRE>
================================================================================
* 软件名称：CnPack IDE 专家包
* 单元名称：CnWizardMgr 专家管理器实现单元
* 单元作者：周劲羽 (zjy@cnpack.org)
* 备    注：该单元为 CnWizards 框架的一部分，定义了 CnWizardMgr 专家管理器。
*           单元实现了专家 DLL 的入口导出函数，创建专家管理并初始化所有的专家。
*
*           注意专家们实例的启动顺序是 Create LoadSettings SetActive
*           所以宜在 Create 时初始化做准备，LoadSettings 时载入设置的静态内容，
*           在 SetActive 时使其有效或无效
*
* 开发平台：PWin2000Pro + Delphi 5.01
* 兼容测试：PWin9X/2000/XP + Delphi 5/6/7 + C++Builder 5/6
* 本 地 化：该单元中的字符串均符合本地化处理方式
* 修改记录：2015.05.19 V1.3 by liuxiao
*               增加 D6 以上版本的注册设计器右键菜单执行项的机制
*           2003.10.03 V1.2 by 何清(QSoft)
*               增加专家引导工具
*           2003.08.02 V1.1
*               LiuXiao 加入 WizardCanCreate 属性。
*           2002.09.17 V1.0
*               创建单元，实现基本功能
================================================================================
|</PRE>}

interface

{$I CnWizards.inc}

{$IFDEF IDE_INTEGRATE_CASTALIA}
  {$IFNDEF DELPHI101_BERLIN_UP}
    {$DEFINE CASTALIA_KEYMAPPING_CONFLICT_BUG}
  {$ENDIF}
{$ENDIF}

uses
  Windows, Messages, Classes, Graphics, Controls, Sysutils, Menus, ActnList,
  Forms, ImgList, ExtCtrls, IniFiles, Dialogs, Registry, Contnrs,
  {$IFDEF LAZARUS} LCLProc, {$IFNDEF STAND_ALONE} IDECommands, NewItemIntf,
  ProjectIntf, {$ENDIF} {$ELSE}
  {$IFDEF DELPHI_OTA} ToolsAPI, CnWizIdeHooks,
  {$IFDEF COMPILER6_UP} DesignIntf, DesignEditors, DesignMenus,{$ELSE}
  DsgnIntf,{$ENDIF} {$ENDIF} {$ENDIF}
  CnWizClasses, CnWizConsts, CnWizMenuAction, CnWizUtils, CnWizIdeUtils, CnWizNotifier
  {$IFNDEF CNWIZARDS_MINIMUM} {$IFNDEF LAZARUS}, CnRestoreSystemMenu {$ENDIF}, CnLangMgr {$ENDIF};

const
  BootShortCutKey = VK_LSHIFT; // 快捷键为 左 Shift，用户可以在启动 Delphi 时
                               // 按下该键来开启专家引导工具

  // 设置改变时通知出去，通知里放置的粗略的改变内容，
  // 包括专家使能、属性/组件编辑器使能、其他等
  CNWIZARDS_SETTING_WIZARDS_CHANGED            = 1;
  CNWIZARDS_SETTING_PROPERTY_EDITORS_CHANGED   = 2;
  CNWIZARDS_SETTING_COMPONENT_EDITORS_CHANGED  = 4;
  CNWIZARDS_SETTING_OTHERS_CHANGED             = 8;

const
  KEY_MAPPING_REG = '\Editor\Options\Known Editor Enhancements';

type

//==============================================================================
// TCnWizardMgr 主专家类
//==============================================================================

{ TCnWizardMgr }

  TCnWizardMgr = class{$IFDEF DELPHI_OTA}(TNotifierObject, IOTAWizard){$ENDIF}
  {* CnWizardMgr 专家管理器类，用于维护专家列表。
     请不要直接创建该类的实例，该类的实例在专家 DLL 注册时自动创建，请使用全局
     变量 CnWizardMgr 来访问管理器实例。}
  private
{$IFNDEF CNWIZARDS_MINIMUM}
{$IFDEF DELPHI_OTA}
    FRestoreSysMenu: TCnRestoreSystemMenu;
{$ENDIF}
{$ENDIF}
    FProductVersion: Integer;
    FMenu: TMenuItem;
    FToolsMenu: TMenuItem;
    FWizards: TList;              // 专家实例被分别放在这四个 List 中，这是普通专家
    FMenuWizards: TList;          // 菜单专家
    FIDEEnhanceWizards: TList;    // 功能扩展型专家
    FRepositoryWizards: TList;    // 模板向导专家
    FTipTimer: TTimer;
    FLaterLoadTimer: TTimer;
    FSepMenu: TMenuItem;
    FConfigAction: TCnWizMenuAction;
    FWizMultiLang: TCnMenuWizard;
    FWizAbout: TCnMenuWizard;
    FOffSet: array[0..3] of Integer;
    FSettingsLoaded: Boolean;
  {$IFDEF BDS}
    FSplashBmp: TBitmap;   // 启动画面，24x24
    FAboutBmp: TBitmap;    // IDE 关于窗口，36x36
  {$ENDIF}
    procedure CalcProductVersion;
    procedure DoLaterLoad(Sender: TObject);
    procedure DoFreeLaterLoadTimer(Sender: TObject);
{$IFDEF COMPILER5}
    procedure DesignerMenuBuild(Sender: TObject; PopupMenu: TPopupMenu);
{$ENDIF}
    procedure CreateIDEMenu;
    procedure InstallIDEMenu;
    procedure FreeMenu;
    procedure InstallWizards;
    procedure VersionFirstRunWizards;
    procedure FreeWizards;
    procedure CreateMiscMenu;
    procedure InstallMiscMenu;
    procedure EnsureNoParent(Menu: TMenuItem);
    procedure FreeMiscMenu;

    procedure RegisterPluginInfo;
    procedure InternalCreate;
    procedure InstallPropEditors;
    procedure InstallCompEditors;
{$IFNDEF STAND_ALONE}
{$IFNDEF CNWIZARDS_MINIMUM}
    procedure SetTipShowing;
{$ENDIF}
{$ENDIF}
    procedure ShowTipofDay(Sender: TObject);
    procedure CheckIDEVersion;
{$IFNDEF CNWIZARDS_MINIMUM}
{$IFDEF CASTALIA_KEYMAPPING_CONFLICT_BUG}
    procedure CheckKeyMappingEnhModulesSequence;
{$ENDIF}
{$ENDIF}
    function GetWizards(Index: Integer): TCnBaseWizard;
    function GetWizardCount: Integer;
    function GetMenuWizardCount: Integer;
    function GetMenuWizards(Index: Integer): TCnMenuWizard;
    function GetRepositoryWizardCount: Integer;
    function GetRepositoryWizards(Index: Integer): TCnRepositoryWizard;
    procedure OnConfig(Sender: TObject);
    procedure OnIdleLoaded(Sender: TObject);
    procedure OnFileNotify(NotifyCode: TOTAFileNotification; const FileName: string);
    function GetIDEEnhanceWizardCount: Integer;
    function GetIDEEnhanceWizards(Index: Integer): TCnIDEEnhanceWizard;
    function GetWizardCanCreate(WizardClassName: string): Boolean;
    procedure SetWizardCanCreate(WizardClassName: string;
      const Value: Boolean);
    function GetOffSet(Index: Integer): Integer;
    function GetProductVersion: Integer;
  public
    constructor Create;
    {* 类构造器}
    destructor Destroy; override;
    {* 类析构器}

    // IOTAWizard methods
    function GetIDString: string;
    function GetName: string;
    function GetState: TWizardState;
    procedure Execute;

    procedure LoadSettings;
    {* 装载所有专家的设置}
    procedure SaveSettings;
    {* 保存所有专家的设置}
    procedure ConstructSortedMenu;
    {* 重建排序后的菜单 }
    procedure UpdateMenuPos(UseToolsMenu: Boolean);
    {* 重新设置主菜单的位置，判断在主菜单栏还是 Tools 下 }
    procedure RefreshLanguage;
    {* 重新读入专家的各种语言字符串，包括 Action 标题 }
    procedure ChangeWizardLanguage;
    {* 触发专家的语言改变事件，设置专家的语言 }
    function WizardByName(const WizardName: string): TCnBaseWizard;
    {* 根据专家名称返回专家实例，如果找不到专家，返回为 nil}
    function WizardByClass(AClass: TCnWizardClass): TCnBaseWizard;
    {* 根据专家类名返回专家实例，如果找不到专家，返回为 nil}
    function WizardByClassName(const AClassName: string): TCnBaseWizard;
    {* 根据专家类名字符串返回专家实例，如果找不到专家，返回为 nil}
    function ImageIndexByClassName(const AClassName: string): Integer;
    {* 根据专家类名字符串返回专家的图标索引，如果找不到专家或无图标索引，返回为 -1}
    function ActionByWizardClassNameAndCommand(const AClassName: string;
      const ACommand: string): TCnWizAction;
    {* 根据专家类名字符串与命令字返回该子菜单专家的指定子 Action，无则返回 nil}
    function ImageIndexByWizardClassNameAndCommand(const AClassName: string;
      const ACommand: string): Integer;
    {* 根据专家类名字符串与命令字返回该子菜单专家的指定子 Action 的 ImageIndex，无则返回 -1}
    function IndexOf(Wizard: TCnBaseWizard): Integer;
    {* 根据专家实例查找其在专家列表中的索引号}
    procedure DispatchDebugComand(Cmd: string; Results: TStrings);
    {* 分发处理 Debug 输出命令并将结果放置入 Results 中，供内部调试用}
    property Menu: TMenuItem read FMenu;
    {* 插入到 IDE 主菜单中的菜单项}
    property WizardCount: Integer read GetWizardCount;
    {* TCnBaseWizard 及其子类专家的总数，包含了所有的专家}
    property MenuWizardCount: Integer read GetMenuWizardCount;
    {* TCnMenuWizard 菜单专家及其子类的总数}
    property IDEEnhanceWizardCount: Integer read GetIDEEnhanceWizardCount;
    {* TCnIDEEnhanceWizard 专家及其子类的总数}
    property RepositoryWizardCount: Integer read GetRepositoryWizardCount;
    {* TCnRepositoryWizard 模板向导专家及其子类的总数}
    property Wizards[Index: Integer]: TCnBaseWizard read GetWizards; default;
    {* 封装的专家数组，包含了管理器维护的所有专家}
    property MenuWizards[Index: Integer]: TCnMenuWizard read GetMenuWizards;
    {* 菜单专家数组，包含了 TCnMenuWizard 及其子类专家}
    property IDEEnhanceWizards[Index: Integer]: TCnIDEEnhanceWizard
      read GetIDEEnhanceWizards;
    {* IDE 功能扩展专家数组，包含了 TCnIDEEnhanceWizard 及其子类专家}
    property RepositoryWizards[Index: Integer]: TCnRepositoryWizard
      read GetRepositoryWizards;
    {* 模板向导专家数组，包含了 TCnRepositoryWizard 及其子类专家}

    property WizardCanCreate[WizardClassName: string]: Boolean read GetWizardCanCreate
      write SetWizardCanCreate;
    {* 指定专家是否创建 }
    property OffSet[Index: Integer]: Integer read GetOffSet;

    property ProductVersion: Integer read GetProductVersion;
    {* 拿专家包的数字版本号，比如 1.2.3 版就返回 123}
  end;

{$IFDEF DELPHI_OTA}
{$IFDEF COMPILER6_UP}

  TCnDesignSelectionManager = class(TBaseSelectionEditor, ISelectionEditor)
  {* 设计器右键菜单执行项目管理器}
  public
    procedure ExecuteVerb(Index: Integer; const List: IDesignerSelections);
    function GetVerb(Index: Integer): string;
    function GetVerbCount: Integer;
    procedure PrepareItem(Index: Integer; const AItem: IMenuItem);
    procedure RequiresUnits(Proc: TGetStrProc);
  end;

{$ENDIF}
{$ENDIF}

var
  CnWizardMgr: TCnWizardMgr = nil;
  {* TCnWizardMgr 主专家实例}

  InitSplashProc: TProcedure = nil;
  {* 处理封面窗口图片等内容的外挂模块}

procedure RegisterBaseDesignMenuExecutor(Executor: TCnBaseMenuExecutor);
{* 注册一个设计器右键菜单的执行对象实例，应该在专家创建时注册
  注意此方法调用后，Executor 便由此处统一管理并负责释放，请勿外部先行释放它}

procedure RegisterDesignMenuExecutor(Executor: TCnContextMenuExecutor);
{* 注册一个设计器右键菜单的执行对象实例的另一形式}

procedure UnRegisterBaseDesignMenuExecutor(Executor: TCnBaseMenuExecutor);
{* 反注册一个设计器右键菜单的执行对象实例，反注册后 Executor 被自动释放}

procedure UnRegisterDesignMenuExecutor(Executor: TCnContextMenuExecutor);
{* 反注册一个设计器右键菜单的执行对象实例的另一形式，反注册后 Executor 被自动释放}

procedure RegisterEditorMenuExecutor(Executor: TCnContextMenuExecutor);
{* 注册一个编辑器右键菜单的执行对象实例，应该在专家创建时注册}

procedure UnRegisterEditorMenuExecutor(Executor: TCnContextMenuExecutor);
{* 反注册一个编辑器右键菜单的执行对象实例，反注册后 Executor 被自动释放}

function GetEditorMenuExecutorCount: Integer;
{* 返回已注册的编辑器右键菜单条目数量，供编辑器扩展实现自定义编辑器菜单用}

function GetEditorMenuExecutor(Index: Integer): TCnContextMenuExecutor;
{* 返回已注册的编辑器右键菜单条目，供编辑器扩展实现自定义编辑器菜单用}

function GetCnWizardMgr: TCnWizardMgr;
{* 封装的返回 TCnWizardMgr 主专家实例的函数，主要给脚本专家使用}

implementation

uses
{$IFDEF DEBUG}
  CnDebug,
{$ENDIF}
  CnWizOptions, CnWizShortCut, CnCommon,
{$IFNDEF CNWIZARDS_MINIMUM}
  {$IFNDEF STAND_ALONE} CnDesignEditor, {$ENDIF}
  CnWizAbout, CnWizShareImages, CnWizMultiLang, CnWizBoot, CnWizTranslate, CnWizConfigFrm,
  CnWizUpgradeFrm, CnWizCommentFrm, CnWizTipOfDayFrm,
  {$IFNDEF LAZARUS}{$IFNDEF STAND_ALONE}
  CnIDEVersion,
  {$ENDIF}{$ENDIF}
{$ENDIF}
  CnWizCompilerConst;

const
  csCnWizFreeMutex = 'CnWizFreeMutex';
  csMaxWaitFreeTick = 5000;

  SCN_DBG_CMD_SEARCH = 'search';
  SCN_DBG_CMD_DUMP = 'dump';
  SCN_DBG_CMD_OPTION = 'option';
  SCN_DBG_CMD_STATE = 'state';
  SCN_DBG_CMD_NOTIF = 'notif';

var
  CnDesignExecutorList: TObjectList = nil; // 设计器右键菜单执行对象列表

  CnEditorExecutorList: TObjectList = nil; // 编辑器右键菜单执行对象列表

{$IFDEF LAZARUS}

{ Lazarus 下 Repository 专家的 File>New 注册管道：
  将 TCnRepositoryWizard 适配为 TProjectFileDescriptor + TNewItemProjectFile，
  注册到 Lazarus 的 NewIDEItems 中。具体专家通过重载
  TCnRepositoryWizard.GetLazNewFileSource 提供生成内容。}

type
  TCnLazRepositoryFileDescriptor = class(TProjectFileDescriptor)
  {* 将 CnPack Repository 专家适配为 Lazarus File>New 的文件描述符}
  private
    FWizard: TCnRepositoryWizard;
  public
    constructor Create(AWizard: TCnRepositoryWizard); reintroduce;
    function GetLocalizedName: string; override;
    function GetLocalizedDescription: string; override;
    function CreateSource(const aFilename, aSourceName,
      aResourceName: string): string; override;
  end;

  TCnLazRepositoryItem = class(TNewItemProjectFile)
  {* 持有 Descriptor 与专家引用的 New 对话框条目。
     模板条目由 IDE 的分类持有并在其析构时释放，本类析构时负责释放
     自有的 Descriptor（注册时已持有 1 个永久引用）}
  public
    Wizard: TCnRepositoryWizard;
    destructor Destroy; override;
  end;

var
  FLazRepositoryItems: TObjectList = nil; // TCnLazRepositoryItem 列表，OwnsObjects

constructor TCnLazRepositoryFileDescriptor.Create(AWizard: TCnRepositoryWizard);
var
  WizardName, Author, Email, Comment: string;
begin
  inherited Create;
  FWizard := AWizard;
  TCnRepositoryWizardClass(FWizard.ClassType).GetWizardInfo(WizardName, Author, Email, Comment);
  Name := 'CnWizNew' + FWizard.ClassName; // 描述符名要求唯一
  DefaultFilename := 'unit.pas';
  DefaultFileExt := '.pas';
  DefaultSourceName := 'Unit1';
  IsPascalUnit := True;
  AddToProject := True;
  VisibleInNewDialog := True;
end;

destructor TCnLazRepositoryItem.Destroy;
var
  Desc: TProjectFileDescriptor;
begin
  // 分类持有条目但不持有 Descriptor；我们注册时持有 1 个永久引用，
  // New 对话框的 Reference/Release 是成对的临时引用，这里直接释放
  Desc := Descriptor;
  Descriptor := nil;
  FreeAndNil(Desc);
  inherited Destroy;
end;

function TCnLazRepositoryFileDescriptor.GetLocalizedName: string;
var
  WizardName, Author, Email, Comment: string;
begin
  // GetName 为 protected，改用 GetWizardInfo 的 Name
  TCnRepositoryWizardClass(FWizard.ClassType).GetWizardInfo(WizardName, Author, Email, Comment);
  Result := WizardName;
end;

function TCnLazRepositoryFileDescriptor.GetLocalizedDescription: string;
var
  WizardName, Author, Email, Comment: string;
begin
  TCnRepositoryWizardClass(FWizard.ClassType).GetWizardInfo(WizardName, Author, Email, Comment);
  Result := Comment;
end;

function TCnLazRepositoryFileDescriptor.CreateSource(const aFilename,
  aSourceName, aResourceName: string): string;
begin
  // 内容由具体专家的重载方法提供，基类默认返回空串（得到空单元文件）
  Result := FWizard.GetLazNewFileSource(aSourceName);
end;

// 将一个 Repository 专家注册到 Lazarus 的 File>New 对话框
procedure RegisterRepositoryWizardToLaz(Wizard: TCnRepositoryWizard);
var
  Descriptor: TCnLazRepositoryFileDescriptor;
  Item: TCnLazRepositoryItem;
begin
  if NewIDEItems = nil then
    Exit;
  // 条目由 IDE 的分类持有并随其析构释放，这里只保存引用
  if FLazRepositoryItems = nil then
    FLazRepositoryItems := TObjectList.Create(False);

  // IDE 的 RegisterItem 不会自动创建分类，必须先注册 CnPack 根分类，
  // 否则 FindCategoryByPath 会抛 Unknown category 异常导致 IDE 启动失败
  if NewIDEItems.FindByName(SCnWizardsPage) = nil then
    RegisterNewItemCategory(TNewIDEItemCategory.Create(SCnWizardsPage));

  Descriptor := TCnLazRepositoryFileDescriptor.Create(Wizard);
  Descriptor.Reference; // 持有 1 个永久引用，避免 New 对话框 Release 后计数归零被释放
  Item := TCnLazRepositoryItem.Create(Descriptor.Name);
  Item.Descriptor := Descriptor;
  Item.Wizard := Wizard;
  RegisterNewDialogItem(SCnWizardsPage, Item);
  FLazRepositoryItems.Add(Item);
end;

// 注销全部 Repository 专家的 File>New 条目
procedure UnregisterRepositoryWizardsFromLaz;
begin
  // 注意：IDE 的 TNewLazIDEItemCategories.UnregisterItem 目前是 TODO 直接
  // 抛异常，不能调用 UnregisterNewDialogItem；本包只在 IDE 关闭时卸载，
  // 分类与条目随 NewIDEItems 一起释放，这里仅释放本地引用即可
  FreeAndNil(FLazRepositoryItems);
end;

{$ENDIF LAZARUS}

// 封装的返回 TCnWizardMgr 主专家实例的函数，主要给脚本专家使用
function GetCnWizardMgr: TCnWizardMgr;
begin
  Result := CnWizardMgr;
end;

// 注册一个设计器右键菜单的执行对象实例，应该在专家创建时注册
procedure RegisterBaseDesignMenuExecutor(Executor: TCnBaseMenuExecutor);
begin
  Assert(CnDesignExecutorList <> nil, 'CnDesignExecutorList is nil!');
  if CnDesignExecutorList.IndexOf(Executor) < 0 then
    CnDesignExecutorList.Add(Executor);
end;

// 注册一个设计器右键菜单的执行对象实例的另一形式
procedure RegisterDesignMenuExecutor(Executor: TCnContextMenuExecutor);
begin
  RegisterBaseDesignMenuExecutor(Executor);
end;

// 反注册一个设计器右键菜单的执行对象实例，反注册后 Executor 被自动释放
procedure UnRegisterBaseDesignMenuExecutor(Executor: TCnBaseMenuExecutor);
begin
  Assert(CnDesignExecutorList <> nil, 'CnDesignExecutorList is nil!');
  CnDesignExecutorList.Remove(Executor);
end;

// 反注册一个设计器右键菜单的执行对象实例的另一形式，反注册后 Executor 被自动释放
procedure UnRegisterDesignMenuExecutor(Executor: TCnContextMenuExecutor);
begin
  UnRegisterBaseDesignMenuExecutor(Executor);
end;

// 注册一个编辑器右键菜单的执行对象实例，应该在专家创建时注册
procedure RegisterEditorMenuExecutor(Executor: TCnContextMenuExecutor);
begin
  Assert(CnEditorExecutorList <> nil, 'CnEditorExecutorList is nil!');
  if CnEditorExecutorList.IndexOf(Executor) < 0 then
    CnEditorExecutorList.Add(Executor);
end;

// 反注册一个编辑器右键菜单的执行对象实例，反注册后 Executor 被自动释放
procedure UnRegisterEditorMenuExecutor(Executor: TCnContextMenuExecutor);
begin
  Assert(CnEditorExecutorList <> nil, 'CnEditorExecutorList is nil!');
  CnEditorExecutorList.Remove(Executor);
end;

// 返回已注册的编辑器右键菜单条目数量，供编辑器扩展实现自定义编辑器菜单用
function GetEditorMenuExecutorCount: Integer;
begin
  Result := CnEditorExecutorList.Count;
end;

// 返回已注册的编辑器右键菜单条目，供编辑器扩展实现自定义编辑器菜单用
function GetEditorMenuExecutor(Index: Integer): TCnContextMenuExecutor;
begin
  Result := TCnContextMenuExecutor(CnEditorExecutorList[Index]);
end;

//==============================================================================
// TCnWizardMgr 主专家类
//==============================================================================

{ TCnWizardMgr }

procedure TCnWizardMgr.InternalCreate;
begin
{$IFDEF DEBUG}
  CnDebugger.LogEnter('InternalCreate');
{$ENDIF}

  FWizards := TList.Create;
  FMenuWizards := TList.Create;
  FIDEEnhanceWizards := TList.Create;
  FRepositoryWizards := TList.Create;

{$IFNDEF CNWIZARDS_MINIMUM}
  dmCnSharedImages := TdmCnSharedImages.Create(nil);
{$IFDEF DEBUG}
  CnDebugger.LogMsg('InternalCreate ShareImg Copy To IDE');
{$ENDIF}
  dmCnSharedImages.CopyToIDEMainImageList;
{$ENDIF}

{$IFNDEF LAZARUS}
{$IFDEF BDS}
{$IFDEF DEBUG}
  CnDebugger.LogMsg('InternalCreate SpashBmp');
{$ENDIF}
  FSplashBmp := TBitmap.Create;
  CnWizLoadBitmap(FSplashBmp, SCnSplashBmp);
  FAboutBmp := TBitmap.Create;
  CnWizLoadBitmap(FAboutBmp, SCnAboutBmp);
{$ENDIF}
  RegisterPluginInfo;

{$IFNDEF CNWIZARDS_MINIMUM}
{$IFDEF DEBUG}
  CnDebugger.LogMsg('InternalCreate CheckIDEVersion');
{$ENDIF}
  CheckIDEVersion;
{$ENDIF}

{$IFDEF DEBUG}
  CnDebugger.LogMsg('InternalCreate CreateIDEMenu');
{$ENDIF}
{$ENDIF}
  CreateIDEMenu;

  // 创建所有专家
{$IFDEF DEBUG}
  CnDebugger.LogMsg('InternalCreate InstallWizards');
{$ENDIF}
  InstallWizards;

  // 检查专家的版本初始化
{$IFDEF DEBUG}
  CnDebugger.LogMsg('InternalCreate VersionFirstRunWizards');
{$ENDIF}
  VersionFirstRunWizards;

  // 加载所有专家设置并创建子菜单
{$IFDEF DEBUG}
  CnDebugger.LogMsg('InternalCreate LoadSettings');
{$ENDIF}
  LoadSettings;

  // 创建杂项子菜单，菜单排序在外面后面做
{$IFDEF DEBUG}
  CnDebugger.LogMsg('InternalCreate CreateMiscMenu');
{$ENDIF}
  CreateMiscMenu;

{$IFNDEF STAND_ALONE}
{$IFNDEF LAZARUS}
{$IFNDEF CNWIZARDS_MINIMUM}
  // 专家创建完毕并加载设置完毕后，主图标与子菜单图标才被塞进 IDE 的 ImageList 中，
  // 此时复制大号到 IDE 的主 ImageList 中才能保证不漏
{$IFDEF DEBUG}
  CnDebugger.LogMsg('InternalCreate ShareImg Copy Large To IDE');
{$ENDIF}
  dmCnSharedImages.CopyLargeIDEImageList;
{$ENDIF}
{$ENDIF}
{$ENDIF}

  // 创建完菜单项后再插入到 IDE 中，以解决 D7 下菜单点需要点击才能下拉的问题
{$IFDEF DEBUG}
  CnDebugger.LogMsg('InternalCreate InstallIDEMenu');
{$ENDIF}
  InstallIDEMenu;

{$IFDEF DEBUG}
  CnDebugger.LogMsg('InternalCreate InstallPropEditors');
{$ENDIF}
  InstallPropEditors;

{$IFDEF DEBUG}
  CnDebugger.LogMsg('InternalCreate InstallCompEditors');
{$ENDIF}
  InstallCompEditors;

{$IFNDEF CNWIZARDS_MINIMUM}
  // 重刷新语言条目，与语言改变时的处理类似。
  if (CnLanguageManager <> nil) and (CnLanguageManager.LanguageStorage <> nil) then
  begin
    // 注意，无需 Languages 条目存在，由被调用者判断。当前语言索引可为 -1
    RefreshLanguage;
    ChangeWizardLanguage;
{$IFNDEF STAND_ALONE}
{$IFNDEF LAZARUS}
    CnDesignEditorMgr.LanguageChanged(CnLanguageManager);
{$ENDIF}
{$ENDIF}
  end;
{$ENDIF}

{$IFNDEF STAND_ALONE}
{$IFNDEF CNWIZARDS_MINIMUM}
  // 文件通知
  CnWizNotifierServices.AddFileNotifier(OnFileNotify);

{$IFDEF COMPILER5}
  CnWizNotifierServices.AddDesignerMenuBuildNotifier(DesignerMenuBuild);
{$ENDIF}

  // IDE 启动完成后调用 Loaded
{$IFDEF DEBUG}
  CnDebugger.LogMsg('InternalCreate IdleLoaded');
{$ENDIF}
  CnWizNotifierServices.ExecuteOnApplicationIdle(OnIdleLoaded);
{$ENDIF}
{$ENDIF}

{$IFDEF DEBUG}
  CnDebugger.LogLeave('InternalCreate');
{$ENDIF}
end;

// BDS 下注册插件产品信息
procedure TCnWizardMgr.RegisterPluginInfo;
{$IFDEF DELPHI_OTA}
{$IFDEF BDS}
var
  AboutSvcs: IOTAAboutBoxServices;
{$ENDIF}
{$ENDIF}
begin
{$IFDEF DELPHI_OTA}
{$IFDEF BDS}
  if Assigned(SplashScreenServices) then
  begin
    SplashScreenServices.AddPluginBitmap(SCnWizardCaption, FSplashBmp.Handle);
  end;

  if QuerySvcs(BorlandIDEServices, IOTAAboutBoxServices, AboutSvcs) then
  begin
    AboutSvcs.AddPluginInfo(SCnWizardCaption, SCnWizardDesc, FAboutBmp.Handle,
      False, SCnWizardLicense);
  end;
{$ENDIF}
{$ENDIF}
end;

procedure TCnWizardMgr.DoFreeLaterLoadTimer(Sender: TObject);
begin
  FreeAndNil(FLaterLoadTimer);
end;

procedure TCnWizardMgr.DoLaterLoad(Sender: TObject);
var
  I: Integer;
begin
{$IFDEF DEBUG}
  CnDebugger.LogEnter('DoLaterLoad');
{$ENDIF}

{$IFDEF DEBUG}
  {$IFDEF IDE_SUPPORT_HDPI}
    if Application.MainForm <> nil then
    begin
{$IFDEF FPC}
      CnDebugger.LogInteger(Screen.PixelsPerInch, 'Application Screen PPI: ');
{$ELSE}
      CnDebugger.LogInteger(Application.MainForm.CurrentPPI, 'Application MainForm PPI: ');
{$ENDIF}
    end;
  {$ENDIF}
{$ENDIF}

  FLaterLoadTimer.Enabled := False;
  for I := 0 to WizardCount - 1 do
  try
    Wizards[I].LaterLoaded;
  except
    DoHandleException('WizManager ' + Wizards[I].ClassName + '.OnLaterLoad');
  end;

{$IFNDEF CNWIZARDS_MINIMUM}
{$IFNDEF LAZARUS}
  CnWizNotifierServices.ExecuteOnApplicationIdle(DoFreeLaterLoadTimer);
{$ENDIF}
{$ENDIF}

{$IFDEF DEBUG}
  CnDebugger.LogLeave('DoLaterLoad');
{$ENDIF}
end;

// 类构造器
constructor TCnWizardMgr.Create;
begin
{$IFDEF DEBUG}
  CnDebugger.LogEnter('TCnWizardMgr.Create');
{$ENDIF}
  inherited Create;

  // 让专家可以在 Create 和其他过程中能够访问 CnWizardMgr 中的其他属性。
  CnWizardMgr := Self;
  CalcProductVersion;

{$IFNDEF CNWIZARDS_MINIMUM}
{$IFNDEF LAZARUS}
  RegisterThemeClass;
{$ENDIF}  
{$ENDIF}
  WizOptions := TCnWizOptions.Create;
  // 处理封面窗口
  if @InitSplashProc <> nil then
    InitSplashProc();

{$IFNDEF CNWIZARDS_MINIMUM}
  // 提前初始化多语
{$IFDEF DEBUG}
  CnDebugger.LogMsg('CnWizardMgr InitLanguage');
{$ENDIF}
  CreateLanguageManager;
  if CnLanguageManager <> nil then
    InitLangManager;

  CnTranslateConsts(nil);

{$IFDEF CASTALIA_KEYMAPPING_CONFLICT_BUG}
  CheckKeyMappingEnhModulesSequence;
{$ENDIF}

{$IFDEF LAZARUS}
  if WizOptions.DllPath = '' then
    ErrorDlg('No CnPack IDE Wizards Data Found!' + #13#10 + 'Please Install CnPack IDE Wizards First.');
{$ENDIF}
{$ENDIF}

{$IFDEF DEBUG}
  CnDebugger.LogMsg('CnWizardMgr WizShortCutMgr.BeginUpdate');
{$ENDIF}
  WizShortCutMgr.BeginUpdate;
{$IFNDEF STAND_ALONE}
{$IFNDEF CNWIZARDS_MINIMUM}
{$IFNDEF LAZARUS}
  {$IFDEF DEBUG}
  CnDebugger.LogMsg('CnWizardMgr CnListBeginUpdate');
  {$ENDIF}
  CnListBeginUpdate;
{$ENDIF}
{$ENDIF}
{$ENDIF}

  try
    InternalCreate;
  finally
{$IFNDEF STAND_ALONE}
{$IFNDEF CNWIZARDS_MINIMUM}
{$IFNDEF LAZARUS}
  {$IFDEF DEBUG}
    CnDebugger.LogMsg('CnWizardMgr CnListEndUpdate');
  {$ENDIF}
    CnListEndUpdate;
{$ENDIF}
{$ENDIF}
{$ENDIF}

  {$IFDEF DEBUG}
    CnDebugger.LogMsg('CnWizardMgr WizShortCutMgr.EndUpdate');
  {$ENDIF}
    WizShortCutMgr.EndUpdate;
  end;

{$IFDEF DEBUG}
  CnDebugger.LogMsg('CnWizardMgr ConstructSortedMenu');
{$ENDIF}
  ConstructSortedMenu;
{$IFNDEF CNWIZARDS_MINIMUM}
{$IFDEF DELPHI_OTA}
  FRestoreSysMenu := TCnRestoreSystemMenu.Create(nil);
{$ENDIF}
{$ENDIF}

  // Create LaterLoaded Timer
  FLaterLoadTimer := TTimer.Create(nil);
  FLaterLoadTimer.Enabled := False;
  FLaterLoadTimer.Interval := 2000;
  FLaterLoadTimer.OnTimer := DoLaterLoad;
{$IFDEF DEBUG}
  CnDebugger.LogLeave('TCnWizardMgr.Create');
  CnDebugger.LogSeparator;
{$ENDIF}
end;

// 类析构器
destructor TCnWizardMgr.Destroy;
var
  hMutex: THandle;
begin
{$IFDEF LAZARUS}
  // Lazarus 下本析构经由单元 finalization 触发，此时 IDE 主窗体与主菜单
  // 已释放，菜单项的祖先链失效，任何触碰 LCL 菜单的操作都会访问悬挂
  // 指针（TMenuItem.IsInMenuBar AV）。置此标记后，各销毁路径将跳过菜单操作
  IdeClosing := True;
{$ENDIF}

{$IFDEF DEBUG}
  CnDebugger.LogSeparator;
  CnDebugger.LogEnter('TCnWizardMgr.Destroy');
{$ENDIF}

{$IFDEF COMPILER5}
  CnWizNotifierServices.RemoveDesignerMenuBuildNotifier(DesignerMenuBuild);
{$ENDIF}

  // 防止多个 IDE 实例同时释放时保存设置冲突
  hMutex := CreateMutex(nil, False, csCnWizFreeMutex);
{$IFDEF DEBUG}
  if GetLastError = ERROR_ALREADY_EXISTS then
    CnDebugger.LogMsg('Waiting for Another Instance');
{$ENDIF}
  WaitForSingleObject(hMutex, csMaxWaitFreeTick);

  try
    // 防止意外中断时保存无效的设置
    if FSettingsLoaded then
      SaveSettings;

{$IFNDEF STAND_ALONE}
{$IFNDEF CNWIZARDS_MINIMUM}
{$IFNDEF LAZARUS}
    CnWizNotifierServices.RemoveFileNotifier(OnFileNotify);
{$ENDIF}
{$ENDIF}
{$ENDIF}

{$IFDEF LAZARUS}
    // 注销 File>New 中的 Repository 专家条目（须在专家实例释放前）
    UnregisterRepositoryWizardsFromLaz;
{$ENDIF}

{$IFDEF DEBUG}
    CnDebugger.LogMsg('Destroy WizShortCutMgr BeginUpdate');
{$ENDIF}
    WizShortCutMgr.BeginUpdate;
    try
{$IFDEF DEBUG}
      CnDebugger.LogMsg('Destroy FreeMiscMenu');
{$ENDIF}
      FreeMiscMenu;
{$IFDEF DEBUG}
      CnDebugger.LogMsg('Destroy FreeWizards');
{$ENDIF}
      FreeWizards;
    finally
{$IFDEF DEBUG}
      CnDebugger.LogMsg('Destroy WizShortCutMgr EndUpdate');
{$ENDIF}
      WizShortCutMgr.EndUpdate;
    end;

{$IFDEF DEBUG}
    CnDebugger.LogMsg('Destroy FreeMenu');
{$ENDIF}
    FreeMenu;

{$IFNDEF CNWIZARDS_MINIMUM}
    FreeAndNil(dmCnSharedImages);
{$ENDIF}
  {$IFDEF BDS}
    FreeAndNil(FSplashBmp);
    FreeAndNil(FAboutBmp);
  {$ENDIF}

    FreeAndNil(FRepositoryWizards);
    FreeAndNil(FIDEEnhanceWizards);
    FreeAndNil(FMenuWizards);
    FreeAndNil(FWizards);

{$IFDEF DEBUG}
    CnDebugger.LogMsg('Destroy FreeWizActionMgr');
{$ENDIF}
    FreeWizActionMgr;

{$IFDEF DEBUG}
    CnDebugger.LogMsg('Destroy FreeWizShortCutMgr');
{$ENDIF}
    FreeWizShortCutMgr;

    FreeAndNil(WizOptions);
    FreeAndNil(FLaterLoadTimer);
    FreeAndNil(FTipTimer);
{$IFNDEF CNWIZARDS_MINIMUM}
{$IFDEF DELPHI_OTA}
    FreeAndNil(FRestoreSysMenu);
{$ENDIF}
{$ENDIF}

    inherited Destroy;
  finally
    if hMutex <> 0 then
    begin
      ReleaseMutex(hMutex);
      CloseHandle(hMutex);
    end;
  end;

{$IFDEF DEBUG}
  CnDebugger.LogLeave('TCnWizardMgr.Destroy');
{$ENDIF}
end;

{$IFDEF COMPILER5}

procedure TCnWizardMgr.DesignerMenuBuild(Sender: TObject; PopupMenu: TPopupMenu);
var
  Sep, Item: TMenuItem;
  I, Idx: Integer;
  Executor: TCnContextMenuExecutor;
begin
  if CnDesignExecutorList.Count <= 0 then
    Exit;

  Sep := nil;
  for I := 0 to PopupMenu.Items.Count - 1 do
  begin
    if PopupMenu.Items[I].Caption = '-' then
    begin
      Sep := PopupMenu.Items[I];
      Break;
    end;
  end;

  if Sep = nil then
    Idx := 0
  else
    Idx := Sep.MenuIndex + 1;

{$IFDEF DEBUG}
    CnDebugger.LogFmt('WizManager DesignerMenuBuild Check %d Executors to Insert at Index %d',
      [CnDesignExecutorList.Count, Idx]);
{$ENDIF}

  for I := 0 to CnDesignExecutorList.Count - 1 do
  begin
    Executor := TCnContextMenuExecutor(CnDesignExecutorList[I]);
    if ((Executor.Wizard = nil) or Executor.Wizard.Active) then
    begin
      Item := TMenuItem.Create(PopupMenu);

      Item.Caption := Executor.GetCaption;
      Item.Hint := Executor.GetHint;
      Executor.Prepare;
      Item.Visible := Executor.GetActive;
      Item.Enabled := Executor.GetEnabled;
      Item.OnClick := Executor.OnExecute;

      PopupMenu.Items.Insert(Idx, Item);
{$IFDEF DEBUG}
      CnDebugger.LogMsg('WizManager DesignerMenuBuild Insert ' + Item.Caption);
{$ENDIF}
    end;
  end;
end;

{$ENDIF}

//------------------------------------------------------------------------------
// 专家设置相关方法
//------------------------------------------------------------------------------

// 创建专家包菜单项
procedure TCnWizardMgr.CreateIDEMenu;
begin
  FMenu := TMenuItem.Create(nil);
  Menu.Name := SCnWizardsMenuName;
  Menu.Caption := SCnWizardsMenuCaption;
{$IFDEF DELPHI}
  Menu.AutoHotkeys := maManual;
{$ENDIF}
end;

// 安装 IDE 菜单项
procedure TCnWizardMgr.InstallIDEMenu;
var
  MainMenu: TMainMenu;
begin
  MainMenu := GetIDEMainMenu; // IDE 主菜单
  if MainMenu <> nil then
  begin
    FToolsMenu := GetIDEToolsMenu;

    if WizOptions.UseToolsMenu and Assigned(FToolsMenu) then
      FToolsMenu.Insert(0, Menu)
    else if Assigned(FToolsMenu) then // 新菜单插在 Tools 菜单后面
      MainMenu.Items.Insert(MainMenu.Items.IndexOf(FToolsMenu) + 1, Menu)
    else
      MainMenu.Items.Add(Menu);
  {$IFDEF DEBUG}
    CnDebugger.LogMsg('Install Menu Succeed');
  {$ENDIF}
  end;
end;

// 重新读入专家的各种语言字符串，包括 Action 标题
procedure TCnWizardMgr.RefreshLanguage;
var
  I: Integer;
begin
  if FConfigAction <> nil then
  begin
    FConfigAction.Caption := SCnWizConfigCaption;
    FConfigAction.Hint := SCnWizConfigHint;
  end;

  if FWizAbout <> nil then
    FWizAbout.RefreshAction;

  WizActionMgr.MoreAction.Caption := SCnMoreMenu;
  WizActionMgr.MoreAction.Hint := StripHotkey(SCnMoreMenu);

  for I := 0 to WizardCount - 1 do
  begin
    if Wizards[I] is TCnActionWizard then
      TCnActionWizard(Wizards[I]).RefreshAction;
  end;
end;

// 调用专家的语言改变事件，由专家自己处理语言变化
procedure TCnWizardMgr.ChangeWizardLanguage;
{$IFNDEF CNWIZARDS_MINIMUM}
var
  I: Integer;
{$ENDIF}
begin
{$IFNDEF CNWIZARDS_MINIMUM}
  for I := 0 to WizardCount - 1 do
    Wizards[I].LanguageChanged(CnLanguageManager);
{$ENDIF}
end;

// 创建其他菜单项
procedure TCnWizardMgr.CreateMiscMenu;
begin
  FSepMenu := TMenuItem.Create(nil);
  FSepMenu.Caption := '-';
  FConfigAction := WizActionMgr.AddMenuAction(SCnWizConfigCommand, SCnWizConfigCaption,
    SCnWizConfigMenuName, 0, OnConfig, SCnWizConfigIcon, SCnWizConfigHint);

{$IFNDEF CNWIZARDS_MINIMUM}
  FWizMultiLang := TCnWizMultiLang.Create;
  FWizAbout := TCnWizAbout.Create;
{$ENDIF}
end;

// 根据菜单专家列表和父菜单项重建菜单。
procedure TCnWizardMgr.ConstructSortedMenu;
var
  List: TList;
  I: Integer;
begin
  if (FMenuWizards = nil) or (Menu = nil) then Exit;

  List := TList.Create;
  try
    for I := 0 to FMenuWizards.Count - 1 do
    begin
      List.Add(FMenuWizards.Items[I]);
      EnsureNoParent(TCnMenuWizard(FMenuWizards.Items[I]).Menu);
    end;

    for I := Menu.Count - 1 downto 0 do
      Menu.Delete(I);

    SortListByMenuOrder(List);

{$IFDEF DEBUG}
    CnDebugger.LogFmt('ConstructSortedMenu. Before Insert: %d', [Menu.Count]);
{$ENDIF}

    for I := 0 to List.Count - 1 do
    begin
{$IFDEF DEBUG}
      CnDebugger.LogFmt('ConstructSortedMenu. Insert %s', [TCnMenuWizard(List.Items[I]).Menu.Caption]);
{$ENDIF}
      Menu.Add(TCnMenuWizard(List.Items[I]).Menu);
    end;

    InstallMiscMenu;
  finally
    List.Free;
  end;

  WizActionMgr.ArrangeMenuItems(Menu);
end;

procedure TCnWizardMgr.UpdateMenuPos(UseToolsMenu: Boolean);
var
  MainMenu: TMainMenu;
begin
  if FToolsMenu <> nil then
  begin
    MainMenu := GetIDEMainMenu;
    if MainMenu = nil then
      Exit;

    if UseToolsMenu then
    begin
      MainMenu.Items.Remove(FMenu);
      FToolsMenu.Insert(0, FMenu);
    end
    else
    begin
      FToolsMenu.Remove(FMenu);
      MainMenu.Items.Insert(FToolsMenu.MenuIndex + 1, FMenu);
    end;
  end;
end;

// 返回 TCnIDEEnhanceWizard 专家及其子类的总数
function TCnWizardMgr.GetIDEEnhanceWizardCount: Integer;
begin
  Result := FIDEEnhanceWizards.Count;
end;

// 取指定的 IDE 功能扩展专家
function TCnWizardMgr.GetIDEEnhanceWizards(Index: Integer): TCnIDEEnhanceWizard;
begin
  if (Index >= 0) and (Index <= FIDEEnhanceWizards.Count - 1) then
    Result := TCnIDEEnhanceWizard(FIDEEnhanceWizards[Index])
  else
    Result := nil;
end;

// 根据专家类名返回专家实例，如果找不到专家，返回为 nil
function TCnWizardMgr.WizardByClass(AClass: TCnWizardClass): TCnBaseWizard;
var
  I: Integer;
begin
  for I := 0 to WizardCount - 1 do
  begin
    if Wizards[I] is AClass then
    begin
      Result := Wizards[I];
      Exit;
    end;
  end;
  Result := nil;
end;

// 根据专家类名字符串返回专家实例，如果找不到专家，返回为 nil
function TCnWizardMgr.WizardByClassName(const AClassName: string): TCnBaseWizard;
var
  I: Integer;
begin
  for I := 0 to WizardCount - 1 do
  begin
    if Wizards[I].ClassNameIs(AClassName) then
    begin
      Result := Wizards[I];
      Exit;
    end;
  end;
  Result := nil;
end;

function TCnWizardMgr.ImageIndexByClassName(const AClassName: string): Integer;
var
  I: Integer;
begin
  Result := -1;
  for I := 0 to WizardCount - 1 do
  begin
    if Wizards[I].ClassNameIs(AClassName) then
    begin
      if Wizards[I] is TCnActionWizard then
        Result := (Wizards[I] as TCnActionWizard).ImageIndex;
      Exit;
    end;
  end;
end;

function TCnWizardMgr.ActionByWizardClassNameAndCommand(const AClassName: string;
  const ACommand: string): TCnWizAction;
var
  ABase: TCnBaseWizard;
begin
  Result := nil;
  ABase := WizardByClassName(AClassName);
  if (ABase <> nil) and (ABase is TCnSubMenuWizard) then
    Result := (ABase as TCnSubMenuWizard).ActionByCommand(ACommand);
end;

function TCnWizardMgr.ImageIndexByWizardClassNameAndCommand(const AClassName: string;
  const ACommand: string): Integer;
var
  AnAction: TCnWizAction;
begin
  Result := -1;
  AnAction := ActionByWizardClassNameAndCommand(AClassName, ACommand);
  if AnAction <> nil then
    Result := AnAction.ImageIndex;
end;

// 根据专家实例查找其在专家列表中的索引号
function TCnWizardMgr.IndexOf(Wizard: TCnBaseWizard): Integer;
var
  I: Integer;
begin
  for I := 0 to WizardCount - 1 do
  begin
    if Wizards[I] = Wizard then
    begin
      Result := I;
      Exit;
    end;
  end;
  Result := -1;
end;

// 根据专家名称返回专家实例，如果找不到专家，返回为 nil
function TCnWizardMgr.WizardByName(const WizardName: string): TCnBaseWizard;
var
  I: Integer;
begin
  for I := 0 to WizardCount - 1 do
  begin
    if SameText(Wizards[I].WizardName, WizardName) then
    begin
      Result := Wizards[I];
      Exit;
    end;
  end;
  Result := nil;
end;

// 释放菜单项
procedure TCnWizardMgr.FreeMenu;
begin
{$IFDEF LAZARUS}
  if IdeClosing then
  begin
    // IDE 关闭阶段本菜单的祖先链已随 IDE 释放，不触碰，放弃引用即可
    FMenu := nil;
    Exit;
  end;
{$ENDIF}
  if Menu <> nil then
  begin
    while Menu.Count > 0 do
      Menu[0].Free;
    FreeAndNil(FMenu);
{$IFDEF DEBUG}
    CnDebugger.LogMsg('Free menu succeed');
{$ENDIF}
  end;
end;

// 安装专家列表
procedure TCnWizardMgr.InstallWizards;
var
  I: Integer;
  Wizard: TCnBaseWizard;
  MenuWizard: TCnMenuWizard;
  IDEEnhanceWizard: TCnIDEEnhanceWizard;
  RepositoryWizard: TCnRepositoryWizard;
{$IFDEF DELPHI_OTA}
  WizardSvcs: IOTAWizardServices;
{$ENDIF}
{$IFNDEF CNWIZARDS_MINIMUM}
  FrmBoot: TCnWizBootForm;
  KeyState: TKeyboardState;
{$ENDIF}
  UserBoot: Boolean;
  BootList: array of Boolean;
begin
{$IFDEF DELPHI_OTA}
  if not QuerySvcs(BorlandIDEServices, IOTAWizardServices, WizardSvcs) then
  begin
  {$IFDEF DEBUG}
    CnDebugger.LogMsgWithType('Query IOTAWizardServices Fail', cmtError);
  {$ENDIF}
    Exit;
  end;
{$ENDIF}

{$IFDEF DEBUG}
  CnDebugger.LogMsg('Adjust Wizards Class Order');
{$ENDIF}
  AdjustCnWizardsClassOrder;

{$IFDEF DEBUG}
  CnDebugger.LogMsg('Begin Installing Wizards');
{$ENDIF}

  UserBoot := False;

{$IFNDEF CNWIZARDS_MINIMUM}
  GetKeyboardState(KeyState);

  if (KeyState[BootShortCutKey] and $80 <> 0) or // 是否由用户引导专家
    FindCmdLineSwitch(SCnShowBootFormSwitch, ['/', '-'], True) then
  begin
    FrmBoot := TCnWizBootForm.Create(Application);
    try
      if FrmBoot.ShowModal = mrOK then
      begin
        UserBoot := True;
        SetLength(BootList, GetCnWizardClassCount);
        FrmBoot.GetBootList(BootList);
      end;
    finally
      FrmBoot.Free;
    end;
  end;
{$ENDIF}

  for I := 0 to GetCnWizardClassCount - 1 do
  begin
    if ((not UserBoot) and WizardCanCreate[TCnWizardClass(GetCnWizardClassByIndex(I)).ClassName]) or
       (UserBoot and BootList[I]) then
    begin
      try
        Wizard := TCnWizardClass(GetCnWizardClassByIndex(I)).Create;
{$IFDEF DEBUG}
        CnDebugger.LogMsg('Wizard Created: ' + Wizard.ClassName);
{$ENDIF}
      except
{$IFDEF DEBUG}
        CnDebugger.LogMsg('Wizard Create Fail: ' +
          TCnWizardClass(GetCnWizardClassByIndex(I)).ClassName);
{$ENDIF}
        Wizard := nil;
      end;

      if Wizard = nil then
        Continue;

      if Wizard is TCnRepositoryWizard then
      begin
        RepositoryWizard := TCnRepositoryWizard(Wizard);
        FRepositoryWizards.Add(RepositoryWizard);
{$IFNDEF STAND_ALONE}
{$IFDEF LAZARUS}
        RegisterRepositoryWizardToLaz(RepositoryWizard);
{$ELSE}
        RepositoryWizard.WizardIndex := WizardSvcs.AddWizard(RepositoryWizard);
{$ENDIF}
{$ENDIF}
      end
      else if Wizard is TCnMenuWizard then // 菜单类专家
      begin
        MenuWizard := TCnMenuWizard(Wizard);
        FMenuWizards.Add(MenuWizard);
      end
      else if Wizard is TCnIDEEnhanceWizard then  // IDE 功能扩展专家
      begin
        IDEEnhanceWizard := TCnIDEEnhanceWizard(Wizard);
        FIDEEnhanceWizards.Add(IDEEnhanceWizard);
      end
      else
        FWizards.Add(Wizard);

{$IFDEF DEBUG}
      CnDebugger.LogFmt('Wizard [%d] Installed: %s', [I, Wizard.ClassName]);
{$ENDIF}
    end;
  end;

  // 初始化偏移量
  FOffSet[0] := FWizards.Count;
  FOffSet[1] := FOffSet[0] + FMenuWizards.Count;
  FOffSet[2] := FOffSet[1] + FIDEEnhanceWizards.Count;
  FOffSet[3] := FOffSet[2] + FRepositoryWizards.Count;
  if UserBoot then
    SetLength(BootList, 0);
end;

procedure TCnWizardMgr.VersionFirstRunWizards;
var
  I, V: Integer;
  Wizard: TCnBaseWizard;
begin
  for I := 0 to WizardCount - 1 do
  begin
    Wizard := Wizards[I];

    // 检查注册表内，类名对应的值是否是本版本号，不是则执行并改注册表内的版本号
    V := WizOptions.ReadInteger(SCnVersionFirstRun, Wizard.ClassName, 0);
    if V <> CnWizardMgr.ProductVersion then
    begin
      try
        Wizard.VersionFirstRun;
{$IFDEF DEBUG}
        CnDebugger.LogMsg('Wizard VersionFirstRun: ' + Wizard.ClassName);
{$ENDIF}
      except
{$IFDEF DEBUG}
        CnDebugger.LogMsg('Wizard VersionFirstRun Exception: ' + Wizard.ClassName);
{$ENDIF}
      end;
      // 只要执行了，无论是否出错都写本版本号，下次不再执行
      WizOptions.WriteInteger(SCnVersionFirstRun, Wizard.ClassName, CnWizardMgr.ProductVersion);
    end;
  end;
end;  

function TCnWizardMgr.GetOffSet(Index: Integer): Integer;
begin
  Result := FOffSet[Index];
end;

// 释放专家列表
procedure TCnWizardMgr.FreeWizards;
{$IFDEF DELPHI_OTA}
var
  WizardSvcs: IOTAWizardServices;
{$ENDIF}
begin
{$IFDEF DELPHI_OTA}
  if not QuerySvcs(BorlandIDEServices, IOTAWizardServices, WizardSvcs) then
  begin
{$IFDEF DEBUG}
    CnDebugger.LogMsgWithType('Query IOTAWizardServices Error', cmtError);
{$ENDIF}
    Exit;
  end;
{$ENDIF}

  if FWizards <> nil then
  begin
    while FWizards.Count > 0 do
    begin
{$IFDEF DEBUG}
      CnDebugger.LogMsg(TCnBaseWizard(FWizards[0]).ClassName + '.Free');
{$ENDIF}
      try
        try
          TCnBaseWizard(FWizards[0]).Free;
        finally
          FWizards.Delete(0);
        end;
      except
        Continue;
      end;
    end;
  end;

  if FMenuWizards <> nil then
  begin
    while FMenuWizards.Count > 0 do
    begin
{$IFDEF DEBUG}
      CnDebugger.LogMsg(TCnMenuWizard(FMenuWizards[0]).ClassName + '.Free');
{$ENDIF}
      try
        try
          TCnMenuWizard(FMenuWizards[0]).Free;
        finally
          FMenuWizards.Delete(0);
        end;
      except
        Continue;
      end;
    end;
  end;

  if FIDEEnhanceWizards <> nil then
  begin
    while FIDEEnhanceWizards.Count > 0 do
    begin
{$IFDEF DEBUG}
      CnDebugger.LogMsg(TCnIDEEnhanceWizard(FIDEEnhanceWizards[0]).ClassName + '.Free');
{$ENDIF}
      try
        try
          TCnIDEEnhanceWizard(FIDEEnhanceWizards[0]).Free;
        finally
          FIDEEnhanceWizards.Delete(0);
        end;
      except
        Continue;
      end;
    end;
  end;

  if FRepositoryWizards <> nil then
  begin
    while FRepositoryWizards.Count > 0 do
    begin
{$IFDEF DEBUG}
      CnDebugger.LogMsg(TCnRepositoryWizard(FRepositoryWizards[0]).ClassName + '.Free');
{$ENDIF}

{$IFNDEF DELPHI_OTA}
      TObject(FRepositoryWizards[0]).Free;
{$ELSE}
      // 移除专家会自动释放掉
      WizardSvcs.RemoveWizard(TCnRepositoryWizard(FRepositoryWizards[0]).WizardIndex);
{$ENDIF}
      FRepositoryWizards.Delete(0);
    end;
  end;
end;

// 装载专家设置
procedure TCnWizardMgr.LoadSettings;
var
  I: Integer;
begin
{$IFDEF DEBUG}
  CnDebugger.LogEnter('TCnWizardMgr.LoadSettings');
{$ENDIF}
  with WizOptions.CreateRegIniFile do
  try
    // 载入 MenuOrder
    for I := 0 to MenuWizardCount - 1 do
    begin
      MenuWizards[I].MenuOrder := ReadInteger(SCnMenuOrderSection,
        MenuWizards[I].GetIDStr, I);

      // 此处调用 AcquireSubActions, 让 TCnSubMenuWizard 在 Create 时有空初始化
      if MenuWizards[I] is TCnSubMenuWizard then
      begin
        (MenuWizards[I] as TCnSubMenuWizard).ClearSubActions;
{$IFDEF DEBUG}
         CnDebugger.LogFmt('%d %s to AcquireSubActions.', [I, MenuWizards[I].ClassName]);
{$ENDIF}
        (MenuWizards[I] as TCnSubMenuWizard).AcquireSubActions;
      end;
    end;

    // 装载专家设置，并确保加载设置内容后再设置专家的活动状态
    for I := 0 to WizardCount - 1 do
    begin
      Wizards[I].DoLoadSettings;
      Wizards[I].Active := ReadBool(SCnActiveSection,
        Wizards[I].GetIDStr, Wizards[I].Active);
    end;
  finally
    Free;
  end;

{$IFDEF DEBUG}
  CnDebugger.LogLeave('TCnWizardMgr.LoadSettings');
{$ENDIF}
end;

// 保存专家设置
procedure TCnWizardMgr.SaveSettings;
var
  I: Integer;
begin
{$IFDEF DEBUG}
  CnDebugger.LogEnter('TCnWizardMgr.SaveSettings');
{$ENDIF}

  with WizOptions.CreateRegIniFile do
  try
    for I := 0 to WizardCount - 1 do
    begin
      Wizards[I].DoSaveSettings;
      // 保存 Active
      WriteBool(SCnActiveSection, Wizards[I].GetIDStr, Wizards[I].Active);
    end;

    // 保存 MenuOrder
    for I := 0 to MenuWizardCount - 1 do
      WriteInteger(SCnMenuOrderSection, MenuWizards[I].GetIDStr,
        MenuWizards[I].MenuOrder);
  finally
    Free;
  end;

{$IFNDEF STAND_ALONE}
{$IFNDEF CNWIZARDS_MINIMUM}
  with WizOptions.CreateRegIniFile(WizOptions.CompEditorRegPath) do
  try
    for I := 0 to CnDesignEditorMgr.CompEditorCount - 1 do
    begin
      CnDesignEditorMgr.CompEditors[I].DoSaveSettings;
      with CnDesignEditorMgr.CompEditors[I] do
        WriteBool(SCnActiveSection, IDStr, Active);
    end;
  finally
    Free;
  end;

  with WizOptions.CreateRegIniFile(WizOptions.PropEditorRegPath) do
  try
    for I := 0 to CnDesignEditorMgr.PropEditorCount - 1 do
    begin
      CnDesignEditorMgr.PropEditors[I].DoSaveSettings;
      with CnDesignEditorMgr.PropEditors[I] do
        WriteBool(SCnActiveSection, IDStr, Active);
    end;
  finally
    Free;
  end;
{$ENDIF}
{$ENDIF}

{$IFDEF DEBUG}
  CnDebugger.LogLeave('TCnWizardMgr.SaveSettings');
{$ENDIF}
end;

procedure TCnWizardMgr.EnsureNoParent(Menu: TMenuItem);
begin
  if (Menu <> nil) and (Menu.Parent <> nil) then
    Menu.Parent.Remove(Menu);
end;

// 安装其它辅助菜单
procedure TCnWizardMgr.InstallMiscMenu;
begin
{$IFDEF DEBUG}
  CnDebugger.LogEnter('Install Misc Menu Entered.');
{$ENDIF}
  if Menu.Count > 0 then
  begin
    EnsureNoParent(FSepMenu);
    Menu.Add(FSepMenu);
  end;

{$IFNDEF CNWIZARDS_MINIMUM}
  EnsureNoParent(FConfigAction.Menu);
  EnsureNoParent(FWizMultiLang.Menu);
  EnsureNoParent(FWizAbout.Menu);

  Menu.Add(FConfigAction.Menu);
  Menu.Add(FWizMultiLang.Menu);
  Menu.Add(FWizAbout.Menu);
{$ENDIF}

{$IFDEF DEBUG}
  CnDebugger.LogLeave('Install Misc Menu Leave Successed.');
{$ENDIF}
end;

// 释放其它辅助菜单
procedure TCnWizardMgr.FreeMiscMenu;
begin
  WizActionMgr.DeleteAction(TCnWizAction(FConfigAction));
  FWizMultiLang.Free;
  FWizAbout.Free;
{$IFDEF LAZARUS}
  if IdeClosing then
    FSepMenu := nil // IDE 关闭阶段菜单链已失效，不触碰菜单项，放弃引用即可
  else
{$ENDIF}
    FSepMenu.Free;
{$IFDEF DEBUG}
  CnDebugger.LogMsg('Free Misc Menu Succeed');
{$ENDIF}
end;

// 安装组件编辑器
procedure TCnWizardMgr.InstallCompEditors;
{$IFNDEF STAND_ALONE}
{$IFNDEF CNWIZARDS_MINIMUM}
var
  I: Integer;
{$ENDIF}
{$ENDIF}
begin
{$IFDEF DEBUG}
  CnDebugger.LogMsg('Begin Installing Component Editors');
{$ENDIF}
{$IFNDEF STAND_ALONE}
{$IFNDEF CNWIZARDS_MINIMUM}
  with WizOptions.CreateRegIniFile(WizOptions.CompEditorRegPath) do
  try
    for I := 0 to CnDesignEditorMgr.CompEditorCount - 1 do
      with CnDesignEditorMgr.CompEditors[I] do
      begin
        Active := ReadBool(SCnActiveSection, IDStr, True);
{$IFDEF DEBUG}
        if Active then
          CnDebugger.LogMsg('Component Editors Installed: ' + IDStr);
{$ENDIF}
        DoLoadSettings;
      end;
  finally
    Free;
  end;
{$ENDIF}
{$ENDIF}
{$IFDEF DEBUG}
  CnDebugger.LogMsg('Installing Component Editors Succeed');
{$ENDIF}
end;

// 安装属性编辑器
procedure TCnWizardMgr.InstallPropEditors;
{$IFNDEF STAND_ALONE}
{$IFNDEF CNWIZARDS_MINIMUM}
var
  I: Integer;
{$ENDIF}
{$ENDIF}
begin
{$IFDEF DEBUG}
  CnDebugger.LogMsg('Begin Installing Property Editors');
{$ENDIF}
{$IFNDEF STAND_ALONE}
{$IFNDEF CNWIZARDS_MINIMUM}
  with WizOptions.CreateRegIniFile(WizOptions.PropEditorRegPath) do
  try
    for I := 0 to CnDesignEditorMgr.PropEditorCount - 1 do
      with CnDesignEditorMgr.PropEditors[I] do
      begin
        Active := ReadBool(SCnActiveSection, IDStr, True);
{$IFDEF DEBUG}
        if Active then
          CnDebugger.LogMsg('Property Editors Installed: ' + IDStr);
{$ENDIF}
        DoLoadSettings;
      end;
  finally
    Free;
  end;
{$ENDIF}
{$ENDIF}
{$IFDEF DEBUG}
  CnDebugger.LogMsg('Installing Property Editors Succeed');
{$ENDIF}
end;

{$IFNDEF STAND_ALONE}
{$IFNDEF CNWIZARDS_MINIMUM}

// 启动每日一帖的延时
procedure TCnWizardMgr.SetTipShowing;
begin
  FTipTimer := TTimer.Create(nil);
  FTipTimer.Interval := 8000;
  FTipTimer.OnTimer := ShowTipofDay;
end;

{$ENDIF}
{$ENDIF}

// 显示每日一帖
procedure TCnWizardMgr.ShowTipofDay(Sender: TObject);
begin
  FreeAndNil(FTipTimer);
{$IFNDEF STAND_ALONE}
{$IFNDEF CNWIZARDS_MINIMUM}
  ShowCnWizTipOfDayForm(False);
{$ENDIF}
{$ENDIF}
end;

// 检查 IDE 版本并提示
procedure TCnWizardMgr.CheckIDEVersion;
{$IFNDEF STAND_ALONE}
{$IFNDEF CNWIZARDS_MINIMUM}
{$IFNDEF LAZARUS}
var
  LatestUpdate: string;
{$ENDIF}
{$ENDIF}
{$ENDIF}
begin
{$IFNDEF STAND_ALONE}
{$IFNDEF CNWIZARDS_MINIMUM}
{$IFNDEF LAZARUS}
  if not IsIdeVersionLatest(LatestUpdate) then
  begin
    ShowSimpleCommentForm('', Format(SCnIDENOTLatest, [LatestUpdate]),
      SCnCheckIDEVersion + CompilerShortName);
  end;
{$ENDIF}
{$ENDIF}
{$ENDIF}
end;

// 文件通知
procedure TCnWizardMgr.OnFileNotify(NotifyCode: TOTAFileNotification;
  const FileName: string);
begin
  // 启动时设置无效，必须在加载包后再设置
  if NotifyCode = ofnPackageInstalled then
    WizOptions.DoFixThreadLocale;
{$IFDEF DELPHI130_FLORENCE_UP}
  // D13 下某些工程状态会破坏 IDE 键盘绑定分发层：绑定对象仍注册但按键不再
  // 分发到 KeyProc（如缺失 LiveBindings 设计时包的工程，issue#255），且 IDE
  // 自身的绑定重初始化无法恢复。工程打开/切换后延迟重建绑定对象（新建绑定
  // 对象可恢复分发），实现自动治愈。
  if NotifyCode = ofnActiveProjectChanged then
    WizShortCutMgr.DeferredReinstallBinding;
{$ENDIF}
end;

// IDE 已启动事件
procedure TCnWizardMgr.OnIdleLoaded(Sender: TObject);
var
  I: Integer;
begin
{$IFDEF DEBUG}
  CnDebugger.LogEnter('OnIdleLoaded');
{$ENDIF}

{$IFNDEF STAND_ALONE}
{$IFNDEF CNWIZARDS_MINIMUM}
  dmCnSharedImages.CopyLargeIDEImageList(True); // 再复制一次大尺寸图标
{$ENDIF}
{$ENDIF}

  WizShortCutMgr.BeginUpdate;
{$IFNDEF STAND_ALONE}
{$IFNDEF CNWIZARDS_MINIMUM}
{$IFNDEF LAZARUS}
  CnListBeginUpdate;
{$ENDIF}
{$ENDIF}
{$ENDIF}
  try
    for I := 0 to WizardCount - 1 do
    try
      Wizards[I].Loaded;
    except
      DoHandleException('WizManager ' + Wizards[I].ClassName + '.Loaded');
    end;

{$IFNDEF CNWIZARDS_MINIMUM}
    // 这俩内部专家需要调用
    FWizMultiLang.Loaded;
    FWizAbout.Loaded;
{$ENDIF}

{$IFNDEF STAND_ALONE}
{$IFNDEF CNWIZARDS_MINIMUM}
    // 装载组件编辑器设置
    for I := 0 to CnDesignEditorMgr.CompEditorCount - 1 do
    try
      CnDesignEditorMgr.CompEditors[I].Loaded;
    except
      DoHandleException('WizManager ' + CnDesignEditorMgr.CompEditors[I].IDStr + '.Loaded');
    end;

    // 装载属性编辑器设置
    for I := 0 to CnDesignEditorMgr.PropEditorCount - 1 do
    try
      CnDesignEditorMgr.PropEditors[I].Loaded;
    except
      DoHandleException('WizManager ' + CnDesignEditorMgr.PropEditors[I].IDStr + '.Loaded');
    end;
{$ENDIF}
{$ENDIF}

  finally
{$IFNDEF STAND_ALONE}
{$IFNDEF CNWIZARDS_MINIMUM}
{$IFNDEF LAZARUS}
    CnListEndUpdate;
{$ENDIF}
{$ENDIF}
{$ENDIF}
    WizShortCutMgr.UpdateBinding;   // IDE 启动后强制重新绑定一次
    WizShortCutMgr.EndUpdate;
  end;

{$IFNDEF STAND_ALONE}
{$IFNDEF CNWIZARDS_MINIMUM}
  // IDE 启动后再注册编辑器以保证优先级最高
  CnDesignEditorMgr.Register;
{$ENDIF}
{$ENDIF}

  // 全部装载完成置允许保存标志
  FSettingsLoaded := True;

{$IFNDEF STAND_ALONE}
{$IFNDEF CNWIZARDS_MINIMUM}
  // 检查升级
  if (WizOptions.UpgradeStyle = usAllUpgrade) or (WizOptions.UpgradeStyle =
    usUserDefine) and (WizOptions.UpgradeContent <> []) then
    CheckUpgrade(False);

  // 显示每日一帖
  SetTipShowing;
{$ENDIF}
{$ENDIF}

  FLaterLoadTimer.Enabled := True;
{$IFDEF DEBUG}
  CnDebugger.LogLeave('OnIdleLoaded');
  CnDebugger.StopTimeMark('CWS'); // CnWizards Start-up Timing Stop
  CnDebugger.LogSeparator;
{$ENDIF}
end;

// 显示专家设置对话框
procedure TCnWizardMgr.OnConfig(Sender: TObject);
{$IFNDEF CNWIZARDS_MINIMUM}
var
  I: Integer;
{$ENDIF}
begin
{$IFNDEF CNWIZARDS_MINIMUM}
  I := WizActionMgr.IndexOfCommand(SCnWizConfigCommand);
  if I >= 0 then
    ShowCnWizConfigForm(WizActionMgr.WizActions[I].Icon)
  else
    ShowCnWizConfigForm;
{$ENDIF}
end;

//------------------------------------------------------------------------------
// 属性读写方法
//------------------------------------------------------------------------------

// 取专家总数
function TCnWizardMgr.GetWizardCount: Integer;
begin
  Result := OffSet[3];
end;

// 取指定专家
function TCnWizardMgr.GetWizards(Index: Integer): TCnBaseWizard;
begin
  if Index < 0 then
  begin
    Result := nil;
    Exit;
  end;
  // 结果是普通专家
  if (Index <= OffSet[0] - 1) then
    Result := TCnBaseWizard(FWizards[Index])
  // 结果是菜单专家
  else if (Index <= OffSet[1] - 1) then
    Result := TCnBaseWizard(FMenuWizards[Index - OffSet[0]])
  // 结果是 IDE 功能扩展专家
  else if (Index <= OffSet[2] - 1) then
    Result := TCnBaseWizard(FIDEEnhanceWizards[Index - OffSet[1]])
  // 结果是Repository专家
  else if (Index <= OffSet[3] - 1) then
    Result := TCnBaseWizard(FRepositoryWizards[Index - OffSet[2]])
  else
    Result := nil;
end;

// 取菜单专家总数
function TCnWizardMgr.GetMenuWizardCount: Integer;
begin
  Result := FMenuWizards.Count;
end;

// 取指定菜单专家
function TCnWizardMgr.GetMenuWizards(Index: Integer): TCnMenuWizard;
begin
  if (Index >= 0) and (Index <= FMenuWizards.Count - 1) then
    Result := TCnMenuWizard(FMenuWizards[Index])
  else
    Result := nil;
end;

// 取仓库专家总数
function TCnWizardMgr.GetRepositoryWizardCount: Integer;
begin
  Result := FRepositoryWizards.Count;
end;

// 取指定仓库专家
function TCnWizardMgr.GetRepositoryWizards(
  Index: Integer): TCnRepositoryWizard;
begin
  if (Index >= 0) and (Index <= FRepositoryWizards.Count - 1) then
    Result := TCnRepositoryWizard(FRepositoryWizards[Index])
  else
    Result := nil;
end;

// 取指定专家是否创建
function TCnWizardMgr.GetWizardCanCreate(WizardClassName: string): Boolean;
begin
  Result := WizOptions.ReadBool(SCnCreateSection, WizardClassName, True);
  WizOptions.WriteBool(SCnCreateSection, WizardClassName, Result);
end;

// 写指定专家是否创建
procedure TCnWizardMgr.SetWizardCanCreate(WizardClassName: string;
  const Value: Boolean);
begin
  WizOptions.WriteBool(SCnCreateSection, WizardClassName, Value);
end;

// 分发处理 Debug 输出命令并将结果放置入 Results 中，供内部调试用
procedure TCnWizardMgr.DispatchDebugComand(Cmd: string; Results: TStrings);
var
  LocalCmd, ID: string;
  Cmds: TStrings;
  I: Integer;
  Wizard: TCnBaseWizard;
  Matched: Boolean;
begin
  if (Cmd = '') or (Results = nil) then
    Exit;
  Results.Clear;

  Cmds := TStringList.Create;
  try
    ExtractStrings([' '], [], PChar(Cmd), Cmds);
    if Cmds.Count = 0 then
      Exit;

    LocalCmd := LowerCase(Cmds[0]);
    Matched := False;
    Wizard := nil;
    for I := 0 to GetWizardCount - 1 do
    begin
      Wizard := GetWizards(I);
      ID := LowerCase(Wizard.GetIDStr);
      if Pos(LocalCmd, ID) > 0 then
      begin
        Matched := True;
        Break;
      end;
    end;

    // 多语也允许调试
    if not Matched then
    begin
      ID := LowerCase(FWizMultiLang.GetIDStr);
      if Pos(LocalCmd, ID) > 0 then
      begin
        Matched := True;
        Wizard := FWizMultiLang;
      end;
    end;

    if Matched and (Wizard <> nil) then
    begin
      Cmds.Delete(0);
      // 先处理针对 Wizard 的通用命令
      if (Cmds.Count = 1) and (LowerCase(Cmds[0]) = SCN_DBG_CMD_SEARCH) then
        Results.Add(Wizard.GetSearchContent)
      else
        Wizard.DebugComand(Cmds, Results);
    end
    else
    begin
      // 处理一些不针对单个 Wizard 的全局命令
      if LowerCase(Cmds[0]) = SCN_DBG_CMD_DUMP then
      begin
        // 循环打印每个 Wizard 的基本信息
        for I := 0 to GetWizardCount - 1 do
        begin
          Wizard := GetWizards(I);
          if Wizard <> nil then
          begin
            Results.Add('#' + IntToStr(I) + ':');
            GetCnWizardInfoStrs(Wizard, Results);
            Results.Add('');
          end;
        end;
      end
      else if LowerCase(Cmds[0]) = SCN_DBG_CMD_OPTION then
      begin
        WizOptions.DumpToStrings(Results);
        Results.Add('');
      end
      else if LowerCase(Cmds[0]) = SCN_DBG_CMD_STATE then
      begin
        // 打印内部状态
        Results.Add('Loaded Icons: ' + IntToStr(CnLoadedIconCount));
        Results.Add('');
      end
      else if LowerCase(Cmds[0]) = SCN_DBG_CMD_NOTIF then
      begin
        // 打印 NotifierService 的内部状态
        CnWizNotifierServices.DebugComand(Cmds, Results);
      end
      else  // No Wizard can process this debug command, do other stuff
        Results.Add('Unknown Debug Command ' + Cmd);
    end;
  finally
    Cmds.Free;
  end;
end;

//------------------------------------------------------------------------------
// 必须实现的 IOTAWizard 方法
//------------------------------------------------------------------------------

{ TCnWizardMgr.IOTAWizard }

// 专家执行方法（空方法）
procedure TCnWizardMgr.Execute;
begin
  // do nothing
end;

// 取专家ID
function TCnWizardMgr.GetIDString: string;
begin
  Result := SCnWizardMgrID;
end;

// 取专家名
function TCnWizardMgr.GetName: string;
begin
  Result := SCnWizardMgrName;
end;

procedure TCnWizardMgr.CalcProductVersion;
var
  V1, V2, V3, D: Integer;
  S, T: string;
begin
  try
    V1 := StrToInt(SCnWizardMajorVersion) * 100;
    V2 := 0;
    V3 := 0;
    S := SCnWizardMinorVersion;
    D := Pos('.', S);
    if D > 1 then
    begin
      T := Copy(S, 1, D - 1);
      V2 := StrToInt(T) * 10;
      Delete(S, 1, D);

      D := Pos('.', S);
      if D > 1 then
      begin
        T := Copy(S, 1, D - 1);
        V3 := StrToInt(T);
      end;
    end;

    FProductVersion := V1 + V2 + V3;
  except
{$IFDEF DEBUG}
    CnDebugger.LogMsgError('No CnWizards Version Found: ' + SCnWizardVersion);
{$ENDIF}
  end;
end;

// 取专家包数字版本号
function TCnWizardMgr.GetProductVersion: Integer;

begin
  if FProductVersion = 0 then
    CalcProductVersion;

  Result := FProductVersion;
end;

// 返回专家状态
function TCnWizardMgr.GetState: TWizardState;
begin
  Result := [wsEnabled];
end;

{$IFNDEF CNWIZARDS_MINIMUM}
{$IFDEF CASTALIA_KEYMAPPING_CONFLICT_BUG}

procedure TCnWizardMgr.CheckKeyMappingEnhModulesSequence;
const
  PRIORITY_KEY = 'Priority';
  CASTALIA_KEYNAME = 'Castalia';
  CNPACK_KEYNAME = 'CnPack';
var
  List: TStringList;
  Reg: TRegistry;
  I, {MinIdx,} MaxIdx, CnPackIdx, MinValue, MaxValue: Integer;
  Contain: Boolean;
begin
  // 如果上回勾选了不再显示则不再显示。
  if not WizOptions.ReadBool(SCnCommentSection, SCnCheckKeyMappingEnhModulesSequence + CompilerShortName, True) then
    Exit;

  // XE8/10 Seattle 下 IDE 集成的 Castalia 的快捷键和 CnPack 有冲突，
  // 规则：有 Castalia 名字存在，且 CnPack 的 Priority 不是最大，则提示。
  List := TStringList.Create;
  try
    if GetKeysInRegistryKey(WizOptions.CompilerRegPath + KEY_MAPPING_REG, List) then
    begin
      if List.Count <= 1 then
        Exit;

      // List 中存了每个 Key 的名字，Objects 里头存其 Priority 值
      for I := 0 to List.Count - 1 do
      begin
        List.Objects[I] := Pointer(-1);
        Reg := TRegistry.Create(KEY_READ);
        try
          if Reg.OpenKey(WizOptions.CompilerRegPath + KEY_MAPPING_REG + '\' + List[I], False) then
          begin
            List.Objects[I] := Pointer(Reg.ReadInteger(PRIORITY_KEY));
          end;
        finally
          Reg.Free;
        end;
{$IFDEF DEBUG}
        CnDebugger.LogFmt('Key Mapping: %s: Priority %d.', [List[I], Integer(List.Objects[I])]);
{$ENDIF}
      end;

      Contain := False;
      for I := 0 to List.Count - 1 do
      begin
        if Pos(CASTALIA_KEYNAME, List[I]) > 0 then
        begin
          Contain := True;
          Break;
        end;
      end;

      if not Contain then // 如果没 Castalia，大概就没冲突，不处理
        Exit;

      Contain := False;
      CnPackIdx := -1;
      for I := 0 to List.Count - 1 do
      begin
        if Pos(CNPACK_KEYNAME, List[I]) > 0 then
        begin
          Contain := True;
          CnPackIdx := I;
          Break;
        end;
      end;

{$IFNDEF CNWIZARDS_MINIMUM}
      if not Contain then // 没 CnPack 的值，可能是第一次运行，只能提示
      begin
        ShowSimpleCommentForm('', Format(SCnKeyMappingConflictsHint, [WizOptions.CompilerRegPath + KEY_MAPPING_REG]),
          SCnCheckKeyMappingEnhModulesSequence + CompilerShortName, False);
        Exit;
      end;
{$ENDIF}

      // Both exist, check the priority of CnPack
      // MinIdx := 0;
      MaxIdx := 0;
      MinValue := Integer(List.Objects[0]);
      MaxValue := Integer(List.Objects[0]);
      for I := 0 to List.Count - 1 do
      begin
        if Integer(List.Objects[I]) < MinValue then
        begin
          //MinIdx := I;
          MinValue := Integer(List.Objects[I]);
        end;

        if Integer(List.Objects[I]) > MaxValue then
        begin
          MaxIdx := I;
          MaxValue := Integer(List.Objects[I]);
        end;
      end;

      if MaxIdx = CnPackIdx then // CnPack 键盘映射顺序已在最下面。
        Exit;

{$IFNDEF CNWIZARDS_MINIMUM}
      ShowSimpleCommentForm('', Format(SCnKeyMappingConflictsHint, [WizOptions.CompilerRegPath + KEY_MAPPING_REG]),
        SCnCheckKeyMappingEnhModulesSequence + CompilerShortName, False);
{$ENDIF}
    end;
  finally
    List.Free;
  end;
end;

{$ENDIF}
{$ENDIF}

{$IFDEF DELPHI_OTA}
{$IFDEF COMPILER6_UP}

//==============================================================================
// 设计器右键菜单执行项目管理器
//==============================================================================

{ TCnDesignSelectionManager }

procedure TCnDesignSelectionManager.ExecuteVerb(Index: Integer;
  const List: IDesignerSelections);
begin
  TCnBaseMenuExecutor(CnDesignExecutorList[Index]).Execute;
end;

function TCnDesignSelectionManager.GetVerb(Index: Integer): string;
begin
  Result := TCnBaseMenuExecutor(CnDesignExecutorList[Index]).GetCaption;
end;

function TCnDesignSelectionManager.GetVerbCount: Integer;
begin
  Result := CnDesignExecutorList.Count;
end;

procedure TCnDesignSelectionManager.PrepareItem(Index: Integer;
  const AItem: IMenuItem);
var
  Executor: TCnBaseMenuExecutor;
begin
  Executor := TCnBaseMenuExecutor(CnDesignExecutorList[Index]);
  if (Executor <> nil) and ((Executor.Wizard = nil) or Executor.Wizard.Active) then
    Executor.Prepare;

  AItem.Visible := (Executor <> nil) and
    ((Executor.Wizard = nil) or Executor.Wizard.Active)
    and Executor.GetActive;

  if AItem.Visible then
    AItem.Enabled := Executor.GetEnabled;
end;

procedure TCnDesignSelectionManager.RequiresUnits(Proc: TGetStrProc);
begin

end;

{$ENDIF}
{$ENDIF}

initialization
  CnDesignExecutorList := TObjectList.Create(True);
  CnEditorExecutorList := TObjectList.Create(True);

{$IFNDEF STAND_ALONE}
{$IFDEF COMPILER6_UP}
  RegisterSelectionEditor(TComponent, TCnDesignSelectionManager);
{$ENDIF}
{$ENDIF}

{$IFDEF DEBUG}
  CnDebugger.LogMsg('Initialization Done: CnWizManager.');
{$ENDIF}

finalization
{$IFDEF DEBUG}
  CnDebugger.LogEnter('CnWizManager: finalization.');
{$ENDIF}
  FreeAndNil(CnDesignExecutorList);
  FreeAndNil(CnEditorExecutorList);
{$IFDEF DEBUG}
  CnDebugger.LogLeave('CnWizManager: finalization.');
{$ENDIF}

end.

