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

{******************************************************************************}
{ Unit Note:                                                                   }
{    This file is partly derived from GExperts 1.2                             }
{                                                                              }
{ Original author:                                                             }
{    GExperts, Inc  http://www.gexperts.org/                                   }
{    Erik Berry <eberry@gexperts.org> or <eb@techie.com>                       }
{******************************************************************************}

unit CnWizUtils;
{* |<PRE>
================================================================================
* 软件名称：CnPack IDE 专家包
* 单元名称：公共运行期过程库单元
* 单元作者：CnPack 开发组
* 备    注：该单元定义了 CnWizards 专家包的公共过程库
*           该单元部分内容移植自 GExperts
*           其原始内容受 GExperts License 的保护
*           注意：IOTAEditBlock.Start/Ending/Column/Row 是 1 开始的。
*           IOTAEditView.Position.Move的参数，其 Col 也是 1 开始的。
* 开发平台：PWin2000Pro + Delphi 5.01
* 兼容测试：PWin9X/2000/XP + Delphi 5/6/7 + C++Builder 5/6
* 本 地 化：该单元中的字符串均符合本地化处理方式
* 修改记录：2015.04 by liuxiao
*               加入一批 Unicode 版本的函数
*           2012.10.01 by shenloqi
*               修复 CnOtaGetCurrLineText 不能获取最后一行和未 TrimRight 的 BUG
*               修复 CnOtaInsertSingleLine 不能正确在第一行插入的 BUG
*           2012.09.19 by shenloqi
*               移植到 Delphi XE3
*           2005.05.06 by hubdog
*               追加设置项目属性值的函数，修改 CnOtaGetActiveProjectOptions
*           2005.05.04 by hubdog
*               复制控件名称后，自动切换到代码模式
*           2002.09.17 V1.0
*               创建单元
================================================================================
|</PRE>}

interface

{$I CnWizards.inc}

uses
  Windows, Messages, Classes, Graphics, Controls, SysUtils, Menus, ActnList,
  Forms, ImgList, ExtCtrls, ComObj, IniFiles, FileCtrl, Buttons,
  {$IFDEF FPC} LCLProc, {$IFDEF LAZARUS} LazIDEIntf, ProjectIntf, ComponentEditors,
  SrcEditorIntf, FormEditingIntf, PropEdits, CompOptsIntf, ProjectGroupIntf,
  IDEOptionsIntf, IDEOptEditorIntf, {$ENDIF} {$ENDIF}
  {$IFDEF DELPHI_OTA} ExptIntf, ToolsAPI, {$IFDEF IDE_SUPPORT_HDPI} Vcl.VirtualImageList,
  Vcl.BaseImageCollection, Vcl.ImageCollection, {$ENDIF}
  {$IFDEF COMPILER6_UP} DesignIntf, DesignEditors, ComponentDesigner, Variants, Types,
  {$ELSE} DsgnIntf, LibIntf,{$ENDIF} {$ENDIF}
  {$IFDEF DELPHIXE3_UP} Actions,{$ENDIF} {$IFDEF USE_CODEEDITOR_SERVICE} ToolsAPI.Editor, {$ENDIF}
  {$IFDEF IDE_SUPPORT_THEMING} CnIDEMirrorIntf, {$ENDIF}
  mPasLex, mwBCBTokenList, AsRegExpr, CnNative,
  {$IFNDEF CNWIZARDS_MINIMUM} CnSearchCombo, CnSM4, CnAEAD, {$ENDIF}
  Clipbrd, TypInfo, ComCtrls, StdCtrls, Imm, Contnrs, CnIDEStrings,
  CnPasWideLex, CnBCBWideTokenList, CnStrings, CnWizCompilerConst, CnWizConsts,
  CnCommon, CnConsts, CnWideStrings, CnWizShortCut, CnWizClasses, CnWizIni,
  CnPasCodeParser, CnCppCodeParser, CnWidePasParser, CnWideCppParser;

const
  CRLF = #13#10;
  SAllAlphaNumericChars = 'ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz1234567890';

  InvalidNotifierIndex = -1;
  NonvisualClassNamePattern = 'TContainer';

  // 最大源代码行长度
  csMaxLineLength = 1023;

type
  ECnEmptyCommand = class(ECnWizardException);

  TFormType = (ftBinary, ftText, ftUnknown);

  TShortCutDuplicated = (sdNoDuplicated, sdDuplicatedIgnore, sdDuplicatedStop);
  // 快捷键冲突的三种状态

  TCnShortCutConflictOwner = (scoIDEAction, scoWizShortCut, scoInnerItem);
  {* 快捷键占用者类别：scoIDEAction - IDE 中的 Action；
    scoWizShortCut - CnWizards 中注册的快捷键；scoInnerItem - 同一列表内的其它条目}

  PCnShortCutConflict = ^TCnShortCutConflict;
  TCnShortCutConflict = record
    OwnerKind: TCnShortCutConflictOwner; // 占用者类别
    OwnerName: string;                   // 占用者名称
    ItemIndex: Integer;                  // scoInnerItem 时为占用条目在列表中的行号，其余为 -1
    OwnerAction: TCustomAction;          // IDE Action 或列表条目对应的 Action，可能为 nil
    OwnerShortCut: TCnWizShortCut;       // CnWizards 快捷键对象，可能为 nil
  end;
  {* 快捷键占用冲突信息，由 FindShortCutConflict 填充}

  TCnLoadIconProc = procedure(ABigIcon: TIcon; ASmallIcon: TIcon; const IconName: string);

{$IFDEF DELPHI_OTA}
{$IFNDEF COMPILER6_UP}
  IDesigner = IFormDesigner;
{$ENDIF}
{$ENDIF}

  // 封装的一个 EditView 和 SourceEditorInterface 的定义
{$IFDEF STAND_ALONE}
  TCnEditViewSourceInterface = Pointer;
  TCnIDEEditorInterface = Pointer;
  TCnSourceEditorInterface = Pointer;
  TCnEditBufferInterface = Pointer;
  TCnEditReaderInterface = Pointer;
  TCnIDEProjectGroupInterface = Pointer;
  TCnIDEProjectInterface = Pointer;
  TCnIDEProjectOptionsInterface = Pointer;
  TCnIDEProjectResourceInterface = Pointer;
  TCnIDEDesigner = Pointer;
  TCnDesignerSelectionList = Pointer;
  TCnIDEFormEditor = Pointer;
  TCnIDEInterfaceList = TList;
{$ELSE}
  {$IFDEF LAZARUS}
  TCnEditViewSourceInterface = TSourceEditorInterface;
  TCnIDEEditorInterface = TSourceEditorInterface;
  TCnSourceEditorInterface = TSourceEditorInterface;
  TCnEditBufferInterface = TSourceEditorInterface;
  TCnEditReaderInterface = TSourceEditorInterface;
  TCnIDEProjectGroupInterface = TProjectGroup;
  TCnIDEProjectInterface = TLazProject;
  TCnIDEProjectOptionsInterface = TLazCompilerOptions;
  TCnIDEProjectResourceInterface = TObject;
  TCnIDEDesigner = TIDesigner;
  TCnDesignerSelectionList = TPersistentSelectionList;
  TCnIDEFormEditor = TComponentEditorDesigner;
  TCnIDEInterfaceList = TList;
  {$ELSE}
  TCnEditViewSourceInterface = IOTAEditView;
  TCnIDEEditorInterface = IOTAEditor;
  TCnSourceEditorInterface = IOTASourceEditor;
  TCnEditBufferInterface = IOTAEditBuffer;
  TCnEditReaderInterface = IOTAEditReader;
  TCnIDEProjectGroupInterface = IOTAProjectGroup;
  TCnIDEProjectInterface = IOTAProject;
  TCnIDEProjectOptionsInterface = IOTAProjectOptions;
  TCnIDEProjectResourceInterface = IOTAProjectResource;
  TCnIDEDesigner = IDesigner;
  TCnDesignerSelectionList = IDesignerSelections;
  TCnIDEFormEditor = IOTAFormEditor;
  TCnIDEInterfaceList = TInterfaceList;
  {$ENDIF}
{$ENDIF}

  TCnBookmarkObject = class
  private
    FLine: Integer;
    FCol: Integer;
    FID: Integer;
  public
    property ID: Integer read FID write FID;
    property Line: Integer read FLine write FLine;
    property Col: Integer read FCol write FCol;
  end;

var
  CnNoIconList: TStrings;
  IdeClosing: Boolean = False;
  CnLoadIconProc: TCnLoadIconProc = nil; // 加载完每一个图标后调用，给外部一个机会修改图标内容

{$IFNDEF LAZARUS}

//==============================================================================
// 公共信息函数
//==============================================================================

{$IFDEF WIN64}
function CnIntToObject(AInt: Int64): TObject;
{* 供 Pascal Script 使用的将整型值转换成 TObject 的函数}
function CnObjectToInt(AObject: TObject): Int64;
{* 供 Pascal Script 使用的将 TObject 转换成整型值的函数}
{$ELSE}
function CnIntToObject(AInt: Integer): TObject;
{* 供 Pascal Script 使用的将整型值转换成 TObject 的函数}
function CnObjectToInt(AObject: TObject): Integer;
{* 供 Pascal Script 使用的将 TObject 转换成整型值的函数}
{$ENDIF}

{$IFDEF WIN64}
function CnIntToInterface(AInt: Int64): IUnknown;
{* 供 Pascal Script 使用的将整型值转换成 IUnknown 的函数}
function CnInterfaceToInt(Intf: IUnknown): Int64;
{* 供 Pascal Script 使用的将 IUnknown 转换成整型值的函数}
{$ELSE}
function CnIntToInterface(AInt: Integer): IUnknown;
{* 供 Pascal Script 使用的将整型值转换成 IUnknown 的函数}
function CnInterfaceToInt(Intf: IUnknown): Integer;
{* 供 Pascal Script 使用的将 IUnknown 转换成整型值的函数}
{$ENDIF}

{$IFDEF WIN64}
function CnGetClassFromClassName(const AClassName: string): Int64;
{* 供 Pascal Script 使用的从类名获取类信息并转换成整型值的函数}
function CnGetClassFromObject(AObject: TObject): Int64;
{* 供 Pascal Script 使用的从对象获取类信息并转换成整型值的函数}
function CnGetClassNameFromClass(AClass: Int64): string;
{* 供 Pascal Script 使用的从整型的类信息获取类名的函数}
function CnGetClassParentFromClass(AClass: Int64): Int64;
{* 供 Pascal Script 使用的从整型的类信息获取父类信息的函数}
{$ELSE}
function CnGetClassFromClassName(const AClassName: string): Integer;
{* 供 Pascal Script 使用的从类名获取类信息并转换成整型值的函数}
function CnGetClassFromObject(AObject: TObject): Integer;
{* 供 Pascal Script 使用的从对象获取类信息并转换成整型值的函数}
function CnGetClassNameFromClass(AClass: Integer): string;
{* 供 Pascal Script 使用的从整型的类信息获取类名的函数}
function CnGetClassParentFromClass(AClass: Integer): Integer;
{* 供 Pascal Script 使用的从整型的类信息获取父类信息的函数}
{$ENDIF}

{$ENDIF}

function CnWizLoadIcon(AIcon: TIcon; ASmallIcon: TIcon; const ResName: string;
  UseDefault: Boolean = False; IgnoreDisabled: Boolean = False): Boolean;
{* 从资源或文件中装载图标，执行时先从图标目录中查找，如果失败再从资源中查找，
   返回结果为 AIcon 图标装载成功标志。参数 ResName 请不要带 .ico 扩展名。
   AIcon 加载系统默认尺寸一般是 32*32，ASmallIcon 加载 16*16 如果有的话，否则为空
   注意 ASmallIcon 本身的尺寸仍可能是 32*32，只是左上角 16*16 有内容}
function CnWizLoadBitmap(ABitmap: TBitmap; const ResName: string): Boolean;
{* 从资源或文件中装载位图，执行时先从图标目录中查找，如果失败再从资源中查找，
   返回结果为位图装载成功标志。参数 ResName 请不要带 .bmp 扩展名}
function AddIconToImageList(AIcon: TIcon; ImageList: TCustomImageList;
  Stretch: Boolean = True): Integer;
{* 增加图标到 ImageList 中，可使用平滑处理}

{$IFDEF IDE_SUPPORT_HDPI}
{$IFDEF DELPHI_OTA}

procedure CopyImageListToVirtual(SrcImageList: TCustomImageList;
  DstVirtual: TVirtualImageList; const ANamePrefix: string = '';
  Disabled: Boolean = False);
{* 将传统的 ImageList 复制进 TVirtualImageList，内部会先往 ImageCollection 中塞}
function AddGraphicToVirtualImageList(Graphic: TGraphic; DstVirtual: TVirtualImageList;
  const ANamePrefix: string = ''; Disabled: Boolean = False): Integer;
{* 将普通的 TGraphic 复制进 TVirtualImageList，内部会先往 ImageCollection 中塞}
procedure CopyVirtualImageList(SrcVirtual, DstVirtual: TVirtualImageList;
  Disabled: Boolean = False);
{* 将 TVirtualImageList 复制进 TVirtualImageList，源和目标可以共用一个 ImageCollection
  如不共用，则内部先复制 ImageCollection 内容。后面复制 ImageList 引用内容再内部绘图}

{$ENDIF}
{$ENDIF}

function CreateDisabledBitmap(Glyph: TBitmap): TBitmap;
{* 创建一个 Disabled 的位图，返回对象需要调用方释放}
procedure AdjustButtonGlyph(Glyph: TBitmap);
{* Delphi 的按钮在 Disabled 状态时，显示的图像很难看，该函数通过在该位图的基础上
   创建一个新的灰度位图来解决这一问题。调整完成后 Glyph 宽度变为高度的两倍，需要
   设置 Button.NumGlyphs := 2 }

function SameFileName(const S1, S2: string): Boolean;
{* 文件名相同}
function CompressWhiteSpace(const Str: string): string;
{* 压缩字符串中间的空白字符}

procedure ShowHelp(const Topic: string);
{* 显示指定主题的帮助内容}
procedure CenterForm(const Form: TCustomForm);
{* 窗体居中}
procedure EnsureFormVisible(const Form: TCustomForm);
{* 保证窗体可见}
function GetCaptionOrgStr(const Caption: string): string;
{* 删除标题中热键信息}

function GetIDEImageList: TCustomImageList;
{* 取得 IDE 主 ImageList}
{$IFDEF IDE_SUPPORT_HDPI}
{$IFDEF DELPHI_OTA}
function GetIDEImagecollection: TCustomImageCollection;
{* 取得 IDE 主 ImageList 且是 VirtualImageList 时对应的 ImageCollection}
{$ENDIF}
{$ENDIF}
procedure SaveIDEImageListToPath(ImgList: TCustomImageList; const Path: string);
{* 保存 IDE ImageList 中的图像到指定目录下}
procedure SaveMenuNamesToFile(AMenu: TMenuItem; const FileName: string);
{* 保存菜单名称列表到文件}
function GetIDEMainMenu: TMainMenu;
{* 取得 IDE 主菜单}
function GetIDEToolsMenu: TMenuItem;
{* 取得 IDE 主菜单下的 Tools 菜单}
function GetIdeRootDirectory: string;
{* 取得 IDE 根目录}

function GetIDEActionList: TCustomActionList;
{* 取得 IDE 主 ActionList，Lazarus 下为 nil}
function GetIDEActionFromName(const AName: string): TCustomAction;
{* 取得 IDE 主 ActionList 中指定名称的 Action}
function GetIDEActionFromShortCut(ShortCut: TShortCut): TCustomAction;
{* 取得 IDE 主 ActionList 中指定快捷键的 Action}

procedure SaveIDEActionListToFile(const FileName: string);
{* 保存 IDE ActionList 中的内容到指定文件}

function FindIDEAction(const ActionName: string): TContainedAction;
{* 根据 IDE Action 名，返回对象}
procedure FindIDEActionByShortCut(AShortCut: TShortCut; Actions: TObjectList);
{* 根据快捷键返回 IDE 对应的 Action 对象，可能有多个}
function FindShortCutConflict(AShortCut: TShortCut; OriginalAction: TCustomAction;
  var AConflict: TCnShortCutConflict): Boolean;
{* 静默查询快捷键是否被其它 IDE Action 或 CnWizards 快捷键占用，排除 OriginalAction，
  不弹出任何提示。无冲突返回 False；有冲突返回 True 并填充 AConflict}
function CheckQueryShortCutDuplicated(AShortCut: TShortCut;
  OriginalAction: TCustomAction): TShortCutDuplicated;
{* 判断快捷键是否和现有其他 Action 冲突，排除 OriginalAction
  有冲突则弹框询问，返回无冲突、有冲突但用户同意、有冲突用户停止}
function ExecuteIDEAction(const ActionName: string): Boolean;
{* 根据 IDE Action 名，执行它}

{$IFDEF DELPHI_OTA}
function ReplaceToActualPath(const Path: string; Project: IOTAProject = nil): string;
{* 将 $(DELPHI) 这样的符号替换为 Delphi 所在路径}
procedure SaveIDEOptionsNameToFile(const FileName: string);
{* 保存 IDE 环境设置变量名到指定文件}
procedure SaveProjectOptionsNameToFile(const FileName: string);
{* 保存当前工程环境设置变量名到指定文件}
{$ENDIF}

function AddMenuItem(Menu: TMenuItem; const Caption: string;
  OnClick: TNotifyEvent = nil; Action: TContainedAction = nil;
  ShortCut: TShortCut = 0; const Hint: string = ''; Tag: TCnNativeInt = 0;
  ImgIndex: Integer = -1): TMenuItem;
{* 创建一个子菜单项}
function AddSepMenuItem(Menu: TMenuItem): TMenuItem;
{* 创建一个分隔菜单项}
procedure SortListByMenuOrder(List: TList);
{* 根据 TCnMenuWizard 列表中的 MenuOrder 值进行由小到大的排序}
function IsTextForm(const FileName: string): Boolean;
{* 返回 DFM 文件是否文本格式}

procedure DoHandleException(const ErrorMsg: string; E: Exception = nil);
{* 处理一些执行方法中的异常}
function FindComponentByClass(AWinControl: TWinControl;
  AClass: TClass; const AComponentName: string = ''): TComponent;
{* 在窗口控件中查找指定类的子组件}
function FindComponentByClassName(AWinControl: TWinControl;
  const AClassName: string; const AComponentName: string = ''): TComponent;
{* 在窗口控件中查找指定类名的子组件}

//==============================================================================
// 控件处理函数
//==============================================================================

type
  TCnSelectMode = (smAll, smNothing, smInvert);

function CnGetComponentText(Component: TComponent): string;
{* 返回组件的标题}
function CnGetComponentAction(Component: TComponent): TBasicAction;
{* 取控件关联的 Action}
procedure RemoveListViewSubImages(ListView: TListView); overload;
{* 更新 ListView 控件，去除子项的 SubItemImages}
procedure RemoveListViewSubImages(ListItem: TListItem); overload;
{* 更新 ListItem，去除子项的 SubItemImages}
function GetListViewWidthString(AListView: TListView; DivFactor: Single = 1.0): string;
{* 转换 ListView 子项宽度为字符串，允许设手动缩小倍数。
  注意代码中直接拿的 Columns 宽度，该值在 D11.3 之前未乘过 HDPI 放大系数，11.3 及之后乘过，行为不一致。}
procedure SetListViewWidthString(AListView: TListView; const Text: string; MulFactor: Single = 1.0);
{* 转换字符串为 ListView 子项宽度，允许设手动放大倍数。
  注意代码中直接设置 Columns 宽度，该值在从 D11.3 到 D13.0 版（或者说 13.0 及之前所有版本），
  需要的是未 HDPI 转换后的原始值，VCL 内部会按需乘以 HDPI 系数以符合正常视觉效果。
  但在 D13.1 开始，该值竟然需要已经乘过 HDPI 系数的了，它内部不乘了！行为不一致。}
function ListViewSelectedItemsCanUp(AListView: TListView): Boolean;
{* ListView 当前选择项是否允许上移}
function ListViewSelectedItemsCanDown(AListView: TListView): Boolean;
{* ListView 当前选择项是否允许下移}
procedure ListViewSelectItems(AListView: TListView; Mode: TCnSelectMode);
{* 修改 ListView 当前选择项}

function IsDelphiRuntime: Boolean;
{* 用各种法子判断当前 IDE 是否是 Delphi(.NET)，是则返回 True，其他则返回 False。Lazarus 也返回 True}

function IsCSharpRuntime: Boolean;
{* 用各种法子判断当前 IDE 是否是 C#，是则返回 True，其他则返回 False。Lazarus 也返回 False}

function ScreenHasModalForm: Boolean;
{* 存在模式窗口}

procedure SendKey(vk: Word);
{* 发送一个按键事件}

function IMMIsActive: Boolean;
{* 判断输入法是否打开，Windows IMM32 API，Lazarus 下同样可用}

function GetCaretPosition(var Pt: TPoint): Boolean;
{* 取编辑光标在屏幕的坐标}

{$IFNDEF LAZARUS}

procedure SetFormNoTitle(Form: TForm);
{* 去掉窗体的标题}
procedure GetCursorList(List: TStrings);
{* 取 Cursor 标识符列表 }
procedure GetCharsetList(List: TStrings);
{* 取 FontCharset 标识符列表 }
procedure GetColorList(List: TStrings);
{* 取 Color 标识符列表 }

function GetListViewWidthString2(AListView: TListView; DivFactor: Single = 1.0): string;
{* 转换 ListView 子项宽度为字符串，允许设手工缩小倍数。
  内部会处理 D11.3 及以上版本带来的已经乘过 HDPI 放大倍数的 Bug 机制（我们补除），均确保拿到原始宽度。}

procedure SetListViewWidthString2(AListView: TListView; const Text: string; MulFactor: Single = 1.0);
{* 从字符串转换并设置 ListView 子项宽度，值要求是未乘 HDPI 的原始宽度，允许设手工缩小倍数。
  内部会处理 D13.1 及以上版本宽度需要乘过 HDPI 放大倍数的不兼容问题（我们补乘），
  均确保从原始宽度准确设置 HDPI 放大宽度。}

//==============================================================================
// 运行期判断 IDE/BDS 是 Delphi 还是 C++Builder 还是别的
//==============================================================================

{$IFDEF DELPHI_OTA}

function IsDelphiProject(Project: IOTAProject): Boolean;
{* 判断当前是否是 Delphi 工程}

function IsVCLFormEditor(FormEditor: IOTAFormEditor = nil): Boolean;
{* 窗体编辑器对象是否 VCL 窗体（非 .NET 窗体）}

{$ENDIF}
{$ENDIF}

//==============================================================================
// 文件名判断处理函数 (来自 GExperts Src 1.12)
//==============================================================================

resourcestring
  SCnDefDelphiSourceMask = '.PAS;.DPR';
  SCnDefCppSourceMask = '.CPP;.C;.HPP;.H;.CXX;.CC;.HXX;.HH;.ASM';
  SCnDefSourceMask = '.PAS;.DPR;CPP;.C;.HPP;.H;.CXX;.CC;.HXX;.HH;.ASM';

function CurrentIsDelphiSource: Boolean;
{* 当前编辑的文件是 Delphi 源文件，但可能在设计器里取到 dfm 等而判断为 False}
function CurrentIsCSource: Boolean;
{* 当前编辑的文件是 C/C++ 源文件，但可能在设计器里取到 dfm 等而判断为 False}
function CurrentIsSource: Boolean;
{* 当前编辑的文件是 Delphi 或 C/C++ 源文件，但可能在设计器里取到 dfm 等而判断为 False}
function CurrentSourceIsDelphi: Boolean;
{* 当前编辑的源文件（非窗体）是 Delphi 源文件，即使设计器里取到 dfm 也判断对应源文件}
function CurrentSourceIsC: Boolean;
{* 当前编辑的源文件（非窗体）是 C/C++ 源文件，即使设计器里取到 dfm 也判断对应源文件}
function CurrentSourceIsDelphiOrCSource: Boolean;
{* 当前编辑的源文件（非窗体）是 Delphi 或 C/C++ 源文件，即使设计器里取到 dfm 也判断对应源文件}
function CurrentIsForm: Boolean;
{* 当前编辑的文件是窗体文件。在 Lazarus 中返回最靠前端的设计器是否是窗体设计器}

function ExtractUpperFileExt(const FileName: string): string;
{* 取大写文件扩展名}
procedure AssertIsDprOrPas(const FileName: string);
{* 假定是 .dpr或.pas文件}
procedure AssertIsDprOrPasOrInc(const FileName: string);
{* 假定是 .dpr、.pas 或 .inc文件}
procedure AssertIsPasOrInc(const FileName: string);
{* 假定是 .pas 或 .inc文件}
function IsSourceModule(const FileName: string): Boolean;
{* 判断是否 Delphi 或 C/C++ 源文件}
function IsDelphiSourceModule(const FileName: string): Boolean;
{* 判断是否 Delphi 源文件}
function IsDprOrPas(const FileName: string): Boolean;
{* 判断是否 .dpr或.pas 文件}
function IsDpr(const FileName: string): Boolean;
{* 判断是否 .dpr 文件}
function IsBpr(const FileName: string): Boolean;
{* 判断是否 .bpr 文件}
function IsLpr(const FileName: string): Boolean;
{* 判断是否 .lpr 文件}
function IsProject(const FileName: string): Boolean;
{* 判断是否 .bpr或 .dpr文件}
function IsBdsProject(const FileName: string): Boolean;
{* 判断是否 .bdsproj 文件}
function IsDProject(const FileName: string): Boolean;
{* 判断是否 .dproj 文件}
function IsCbProject(const FileName: string): Boolean;
{* 判断是否 .cbproj 文件}
function IsDpk(const FileName: string): Boolean;
{* 判断是否 .dpk 文件}
function IsBpk(const FileName: string): Boolean;
{* 判断是否 .bpk 文件}
function IsLpk(const FileName: string): Boolean;
{* 判断是否 .lpk 文件}
function IsPackage(const FileName: string): Boolean;
{* 判断是否 .dpk或.bpk 文件}
function IsBpg(const FileName: string): Boolean;
{* 判断是否 .bpg 文件}
function IsPas(const FileName: string): Boolean;
{* 判断是否 .pas 文件}
function IsPp(const FileName: string): Boolean;
{* 判断是否 .pp 文件}
function IsDcu(const FileName: string): Boolean;
{* 判断是否 .dcu 文件}
function IsInc(const FileName: string): Boolean;
{* 判断是否 .inc 文件}
function IsDfm(const FileName: string): Boolean;
{* 判断是否 .dfm 文件}
function IsForm(const FileName: string): Boolean;
{* 判断是否窗体文件，包括 dfm/xfm/fmx 等}
function IsXfm(const FileName: string): Boolean;
{* 判断是否 .xfm 文件}
function IsFmx(const FileName: string): Boolean;
{* 判断是否 .fmx 文件}
function IsCppSourceModule(const FileName: string): Boolean;
{* 判断是否所有类型的 C/C++ 源文件，不依赖于 WizOptions 中的设置}
function IsHpp(const FileName: string): Boolean;
{* 判断是否 .hpp 文件}
function IsCpp(const FileName: string): Boolean;
{* 判断是否 .cpp 文件}
function IsC(const FileName: string): Boolean;
{* 判断是否 .c 文件}
function IsH(const FileName: string): Boolean;
{* 判断是否 .h 文件}
function IsAsm(const FileName: string): Boolean;
{* 判断是否 .asm 文件}
function IsRC(const FileName: string): Boolean;
{* 判断是否 .rc 文件}
function IsKnownSourceFile(const FileName: string): Boolean;
{* 判断是否未知文件}
function IsTypeLibrary(const FileName: string): Boolean;
{* 判断是否是 TypeLibrary 文件}
function IsLua(const FileName: string): Boolean;
{* 判断是否是 lua 文件}
function IsSpecifiedExt(const FileName: string; const Ext: string): Boolean;
{* 判断是否是指定扩展名的文件，Ext 参数要带点号}
function ObjectIsInheritedFromClass(AObj: TObject; const AClassName: string): Boolean;
{* 使用字符串的方式判断对象是否继承自此类}
function FindControlByClassName(AParent: TWinControl; const AClassName: string;
  const AComponentName: string = ''): TControl;
{* 使用字符串的方式判断控件是否包含指定类名的子控件，存在则返回最上面一个}

//==============================================================================
// OTA 接口操作相关函数
//==============================================================================

function QuerySvcs(const Instance: IUnknown; const Intf: TGUID; out Inst): Boolean;
{* 查询输入的服务接口并返回一个指定接口实例，如果失败，返回 False}
function CnOtaGetCurrentSelection: string;
{* 取当前选择的文本，格式大概是 Ansi/Ansi/Utf16/Utf8}
function CnOtaGetTopMostEditView: TCnEditViewSourceInterface; overload;
{* 取当前最前端的 IOTAEditView 接口或 Lazarus 的活动编辑器}
{$IFNDEF CNWIZARDS_MINIMUM}
function CnOtaDeSelection(CursorStopAtEnd: Boolean = True): Boolean;
{* 取消当前选择，光标根据 CursorStopAtEnd 值按需停留在选择区尾部或头部。如无选择区则返回 False}
{$ENDIF}

function CnOtaGetCurrentProject: TCnIDEProjectInterface;
{* 取当前工程接口，支持 Delphi 和 Lazarus。}
function CnOtaGetCurrentProjectName: string;
{* 取当前工程名称，无扩展名，支持 Delphi 和 Lazarus。}
function CnOtaGetCurrentProjectFileName: string;
{* 取当前工程文件名称，扩展名可能是 dpr/bdsproj/dproj，支持 Delphi 和 Lazarus。}
function CnOtaGetCurrentProjectFileNameEx: string;
{* 取当前工程文件名称扩展，支持 Delphi 和 Lazarus。}

function CnOtaGetEditor(const FileName: string): TCnIDEEditorInterface;
{* 根据文件名返回编辑器接口，支持 Delphi 和 Lazarus。}
function CnOtaGetCurrentSourceEditor: TCnSourceEditorInterface;
{* 取当前源码编辑器，支持 Delphi 和 Lazarus。}
function CnOtaGetEditBuffer: TCnEditBufferInterface;
{* 取 IOTAEditBuffer 接口，支持 Delphi 和 Lazarus。}

function CnOtaGetLineText(LineNum: Integer; EditBuffer: TCnEditBufferInterface = nil;
  Count: Integer = 1): string;
{* 取指定行的源代码，行号以 1 开始，返回结果在 Delphi 下为 Ansi/Unicode，非 UTF8，在 Lazarus 下为 Utf8}
function CnOtaGetTopOpenedEditViewFromFileName(const FileName: string; ForceOpen: Boolean = True): TCnEditViewSourceInterface;
{* 根据文件名返回编辑器中打开的第一个 EditView，支持 Delphi 和 Lazarus。
  未打开时如 ForceOpen 为 True 则尝试打开，否则返回 nil}

function CnOtaGetFormDesigner({$IFDEF DELPHI_OTA} FormEditor: IOTAFormEditor = nil {$ENDIF}): TCnIDEDesigner;
{* 取当前的窗体设计器}
function CnOtaGetProjectVersion(Project: TCnIDEProjectInterface = nil): string;
{* 取工程版本号字符串}
function CnOtaGetActiveProjectOptions(Project: TCnIDEProjectInterface = nil): TCnIDEProjectOptionsInterface;
{* 取当前工程选项}

function CnOtaGetProjectSourceFiles(Sources: TStrings;
  IncludeDpr: Boolean = True; Project: TCnIDEProjectInterface = nil): Boolean;
{* 获取指定工程所包含的源码文件完整路径名称并放入 Sources，如不指定工程则用当前工程，返回是否获取成功}

procedure CnOtaDeleteCurrentSelection;
{* 删除选中的文本}

function CnOtaGetProjectGroup: TCnIDEProjectGroupInterface;
{* 取当前工程组}
function CnOtaGetProjectGroupFileName: string;
{* 取当前工程组文件名}
function CnOtaGetProjectSourceFileName(Project: TCnIDEProjectInterface): string;
{* 取工程的源码文件 dpr/dpk}
function CnOtaGetProjectResource(Project: TCnIDEProjectInterface): TCnIDEProjectResourceInterface;
{* 取工程资源}
function CnOtaGetProject: TCnIDEProjectInterface;
{* 取第一个工程}
function CnOtaGetUnitName(Editor: TCnSourceEditorInterface): string;
{* 返回单元名称}
function CnOtaGetRootComponentFromEditor(Editor: TCnIDEFormEditor): TComponent;
{* 返回窗体编辑器设计窗体组件，或 DataModule 设计器的实例。它应该是其上的设计期及运行期组件的 Owner}
function CnOtaGetCurrentFormEditor: TCnIDEFormEditor;
{* 取当前窗体编辑器，也即在编辑的源文件对应的设计器}
procedure CnOtaEditBackspace(Many: Integer);
{* 在编辑器中退格}
procedure CnOtaEditDelete(Many: Integer);
{* 在编辑器中删除}

function CnOtaGetBlockIndent: Integer;
{* 获得当前编辑器块缩进宽度 }

procedure CnOtaGetProjectList(const List: TCnIDEInterfaceList);
{* 取得所有工程列表。Delphi 中是 IOTAProject 接口实例，Lazarus 中则不同}

function CnOtaGetCurrentEditControl: TWinControl;
{* 以 OTA 的方式取当前的 EditControl 控件。兼容 Lazarus，取得其 TSynEdit 编辑器控件}

function CnOtaGetCurrLineText(var Text: string; var LineNo: Integer;
  var CharIndex: Integer; View: TCnEditViewSourceInterface = nil): Boolean;
{* 取当前行源代码}

{$IFDEF LAZARUS}

function CnOtaGetLazProjectFileName(Item: TObject): string;
{* Lazarus 下取列表项对应工程的文件完整路径（.lpi 或 .lpk），
   Item 可为 TLazProject 或 TPGCompileTarget，未知项返回空串}

function CnOtaGetLazProjectDisplayName(Item: TObject): string;
{* Lazarus 下取 CnOtaGetProjectList 列表项对应工程的显示名（.lpi/.lpk 文件名）。
   Item 可为 TLazProject（无工程组时的当前活动工程）或 TPGCompileTarget
   （有工程组时的 Target，类型为 Project 或 Package）}

function CnOtaGetLazProjectFiles(Item: TObject; Files: TStrings;
  OnlyPartOfProject: Boolean = True): Boolean;
{* Lazarus 下取列表项对应工程的全部源文件。
   Item 为 TLazProject 时直接遍历其内存文件表（OnlyPartOfProject 生效）；
   Item 为 TPGCompileTarget 时走其 GetFileCount/GetFiles（惰性加载：活动工程
   取内存，非活动工程自动解析其 .lpi/.lpk；此时 OnlyPartOfProject 不生效）。
   返回 False 表示该项不提供文件列表}

function CnOtaGetOpenedLazPackages(Pkgs: TList): Integer;
{* Lazarus 下取当前在包编辑器中打开的 lpk 包对象列表（TIDEPackage）。
   扫描类名为 TPackageEditorForm 的 IDE 窗体，经官方接口
   PackageEditingInterface.GetPackageOfEditorItem 取其对应包对象（LazPackage
   属性为 public 无 RTTI，不可经 TypInfo 读取）。Pkgs 为 nil 时仅返回数量}

function CnOtaGetLazPackageFileName(Item: TObject): string;
{* Lazarus 下取打开的 lpk 包对象（TIDEPackage）的 .lpk 文件完整路径}

function CnOtaGetLazPackageFiles(Item: TObject; Files: TStrings): Boolean;
{* Lazarus 下取打开的 lpk 包的文件列表，首项为 .lpk 自身，其后为包内实际
   存在的单元与包含文件（LFM/LRS/虚拟单元等不列入）。
   返回 False 表示 Item 不是 TIDEPackage}

{$ENDIF}

function CnOtaGetProjectCountFromGroup: Integer;
{* 取当前工程组中工程数，无工程组返回 -1}

function CnOtaGetProjectOutputDirectory(Project: TCnIDEProjectInterface): string;
{* 获得项目的二进制文件输出目录，Lazarus 下通过 LazCompilerOptions.CreateTargetFilename 实现}

function CnOtaGetProjectOutputTarget(Project: TCnIDEProjectInterface): string;
{* 获得项目的二进制文件输出完整路径，Lazarus 下通过 LazCompilerOptions.CreateTargetFilename 实现}

{$IFNDEF CNWIZARDS_MINIMUM}

function CnOtaGeneralGetCurrPosToken(var Token: TCnIdeTokenString; var CurrIndex: Integer;
  CheckCursorOutOfLineEnd: Boolean = True; FirstSet: TAnsiCharSet = [];
  CharSet: TAnsiCharSet = [] {$IFDEF DELPHI_OTA}; EditView: IOTAEditView = nil {$ENDIF}): Boolean;
{* 封装的获取当前光标下的标识符以及索引号的函数，BDS 以上允许 Unicode 标识符，不存在 Unicode 转 Ansi 的丢字符的问题。
  Token: D567 下返回 AnsiString，2005~2007 下返回 WideString，2009 或以上及 Lazarus 返回 UnicodeString
  CurrIndex: 0 开始，D567 下返回当前光标在 Token 内的 Ansi 偏移，2007 或以上及 Lazarus 返回 WideChar 偏移}

{$ENDIF}

function CnOtaGetCurrChar(OffsetX: Integer = 0; View: TCnEditViewSourceInterface = nil): Char;
{* 取当前光标下的字符，允许偏移量}

{$IFNDEF CNWIZARDS_MINIMUM}

function CnOtaDeleteCurrToken(FirstSet: TAnsiCharSet = [];
  CharSet: TAnsiCharSet = []): Boolean;
{* 删除当前光标下的标识符}
function CnOtaDeleteCurrTokenLeft(FirstSet: TAnsiCharSet = [];
  CharSet: TAnsiCharSet = []): Boolean;
{* 删除当前光标下的标识符左半部分}
function CnOtaDeleteCurrTokenRight(FirstSet: TAnsiCharSet = [];
  CharSet: TAnsiCharSet = []): Boolean;
{* 删除当前光标下的标识符右半部分}

{$ENDIF}

function CnNtaGetCurrLineText(var Text: string; var LineNo: Integer;
  var CharIndex: Integer; ActualPosWhenEmpty: Boolean = False): Boolean;
{* 使用 NTA 方法取当前行源代码。速度快，但取回的文本是将 Tab 扩展成空格的。
   如果使用 ConvertPos 来转换成 EditPos 可能会有问题。直接将 CharIndex + 1
   赋值给 EditPos.Col 即可。
   ActualPosWhenEmpty 控制当前文本为空时，CharIndex 使用 0 还是光标的真实位置
   D567 取到的是AnsiString，CharIndex 是当前光标在 Text 中的 Ansi 位置，0 开始。
   BDS 非 Unicode 下取到的是 UTF8 格式的 AnsiString，CharIndex 是当前光标在 Text 中的 Utf8 位置，0 开始。
   Unicode IDE 下取得的是 UTF16 字符串。CharIndex 是当前光标在 Text 中的 Utf16 位置，0 开始。}

{$IFNDEF LAZARUS}
{$IFDEF DELPHI_OTA}

function CnOtaGetEditPosition: IOTAEditPosition;
{* 取 IOTAEditPosition 接口}
function CnOtaGetTopMostEditView(SourceEditor: IOTASourceEditor): IOTAEditView; overload;
{* 取指定编辑器最前端的 IOTAEditView 接口}
function CnOtaEditViewSupportsSyntaxHighlight(EditView: IOTAEditView = nil): Boolean;
{* 取指定 IOTAEditView 是否使用语法高亮}
function CnOtaGetTopMostEditActions: IOTAEditActions;
{* 取当前最前端的 IOTAEditActions 接口}
function CnOtaGetCurrentModule: IOTAModule;
{* 取当前模块}
function CnOtaGetFileEditorForModule(Module: IOTAModule; Index: Integer): IOTAEditor;
{* 取模块编辑器}
function CnOtaGetFormEditorFromModule(const Module: IOTAModule): IOTAFormEditor;
{* 取窗体编辑器}
function CnOtaGetDesignContainerFromEditor(FormEditor: IOTAFormEditor = nil): TWinControl;
{* 取得窗体编辑器的容器控件如 Form1 实例或 DataModule 的容器，注意 DataModule 容器不一定是顶层窗口。
  另外当是嵌入式设计器时会返回 Form1 的容器 TFormContainerForm，但 FMX 下不一定能返回}
function CnOtaGetCurrentDesignContainer: TWinControl;
{* 取得当前窗体编辑器的容器控件如 Form1 或 DataModule 的容器，注意 DataModule 容器不一定是顶层窗口。
  另外当是嵌入式设计器时会返回 Form1 的容器 TFormContainerForm，但 FMX 下不一定能返回}
function CnOtaGetSelectedComponentFromCurrentForm(List: TList): Boolean; overload;
{* 取得当前窗体编辑器的已选择的组件的实例}
function CnOtaGetSelectedControlFromCurrentForm(List: TList): Boolean; overload;
{* 取得当前窗体编辑器的已选择的控件的实例}
function CnOtaGetSelectedComponentFromCurrentForm(List: TInterfaceList): Boolean; overload;
{* 取得当前窗体编辑器的已选择的组件的 IComponent 接口}
function CnOtaGetSelectedControlFromCurrentForm(List: TInterfaceList): Boolean; overload;
{* 取得当前窗体编辑器的已选择的控件的 IComponent 接口}
function CnOtaShowFormForModule(const Module: IOTAModule): Boolean;
{* 显示指定模块的窗体 (来自 GExperts Src 1.2)}
procedure CnOtaShowDesignerForm;
{* 显示当前设计窗体 }
function CnOtaGetActiveDesignerType: string;
{* 取当前设计器的类型，返回字符串 dfm 或 xfm}
function CnOtaGetComponentName(Component: IOTAComponent; var Name: string): Boolean;
{* 取组件的名称}
function CnOtaGetComponentText(Component: IOTAComponent): string;
{* 返回组件的标题}
function CnOtaGetModule(const FileName: string): IOTAModule;
{* 根据文件名返回模块接口}
function CnOtaGetModuleCountFromProject(Project: IOTAProject): Integer;
{* 取当前工程中模块数，无工程返回 -1}
function CnOtaGetModuleFromProjectByIndex(Project: IOTAProject; Index: Integer): IOTAModuleInfo;
{* 取当前工程中的第 Index 个模块信息，从 0 开始}
function CnOtaGetFormDesignerGridOffset: TPoint;
{* 返回窗体设计器的格点也就是 Grid 的横竖步进像素数}
function CnOtaGetCurrentEditWindowSubViewContainer: TWinControl;
{* 以 OTA 的方式取当前的 EditWindow 下的 SubView 们的容器}
function CnOtaGetCurrentEditWindowSubViewControl: TControl;
{* 以 OTA 的方式取当前的 EditWindow 下的当前 SubView，如编辑器、设计器、CPU 等}
function CnOtaGetProjectFromGroupByIndex(Index: Integer): IOTAProject;
{* 取当前工程组中的第 Index 个工程，从 0 开始}
function CnOtaGetProjectGroupSourceFiles(Sources: TStrings;
  IncludeDpr: Boolean = True): Boolean;
{* 获取当前工程组里所有工程中的源码文件并放入 Sources，返回是否获取成功}
procedure CnOtaGetOptionsNames(Options: IOTAOptions; List: TStrings;
  IncludeType: Boolean = True); overload;
function CnOtaGetOptionsNames(Options: IOTAOptions; IncludeType:
  Boolean = True): string; overload;
{* 取得 IDE 设置变量名列表}
procedure CnOtaSetProjectOptionValue(Options: IOTAProjectOptions; const AOption,
  AValue: string);
{* 设置当前项目的属性值}

function CnOtaGetProjectPlatform(Project: IOTAProject): string;
{* 获得项目的当前 Platform 值，返回字符串，如不支持此特性则返回空字符串}
function CnOtaGetProjectFrameworkType(Project: IOTAProject): string;
{* 获得项目的当前 FrameworkType 值，返回字符串，如不支持此特性则返回空字符串}
function CnOtaGetProjectCurrentBuildConfigurationValue(Project:IOTAProject; const APropName: string): string;
{* 获得项目的当前 BuildConfiguration 中的属性值，返回字符串，如不支持此特性则返回空字符串}
procedure CnOtaSetProjectCurrentBuildConfigurationValue(Project:IOTAProject; const APropName,
  AValue: string);
{* 设置项目的当前 BuildConfiguration 中的属性值，如不支持此特性则什么都不做}

{$IFDEF SUPPORT_CROSS_PLATFORM}
procedure CnOtaGetPlatformsFromBuildConfiguration(BuildConfig: IOTABuildConfiguration; Platforms: TStrings);
{* 获取 BuildConfiguration 的 Platforms 至 TStrings 中，以避免低版本与脚本不支持泛型的问题}
{$ENDIF}

function CnOtaGetCurrentFormName: string;
{* 取当前窗体名称}
function CnOtaGetCurrentFormFileName: string;
{* 取当前窗体文件名称}
function CnOtaGetFileNameOfModule(Module: IOTAModule;
  GetSourceEditorFileName: Boolean = False): string;
{* 取指定模块文件名，GetSourceEditorFileName 表示是否返回在代码编辑器中打开的文件}
function CnOtaGetFileNameOfCurrentModule(GetSourceEditorFileName: Boolean = False): string;
{* 取当前模块文件名}
function CnOtaGetEnvironmentOptions: IOTAEnvironmentOptions;
{* 取当前环境设置}
function CnOtaGetEnvironmentOptionValue(const OptionName: string): Variant;
{* 取当前环境的指定设置值}
procedure CnOtaSetEnvironmentOptionValue(const OptionName: string; OptionValue: Variant);
{* 设置当前环境的指定设置值}
function CnOtaGetEditOptions: IOTAEditOptions;
{* 取当前编辑器设置}
function CnOtaGetActiveProjectOption(const Option: string; var Value: Variant): Boolean;
{* 取当前工程指定选项}
function CnOtaGetPackageServices: IOTAPackageServices;
{* 取当前包与组件服务}

{$IFDEF SUPPORT_OTA_PROJECT_CONFIGURATION}
function CnOtaGetActiveProjectOptionsConfigurations(Project: IOTAProject = nil): IOTAProjectOptionsConfigurations;
{* 取当前工程配置选项，2009 后才有效}
{$ENDIF}

function CnOtaGetNewFormTypeOption: TFormType;
{* 取环境设置中新建窗体的文件类型}
function CnOtaGetSourceEditorFromModule(Module: IOTAModule; const FileName: string = ''): IOTASourceEditor;
{* 返回指定模块指定文件名的单元编辑器}
function CnOtaGetEditorFromModule(Module: IOTAModule; const FileName: string): IOTAEditor;
{* 返回指定模块指定文件名的编辑器}
function CnOtaGetEditActionsFromModule(Module: IOTAModule = nil): IOTAEditActions;
{* 返回指定模块的 EditActions }
function CnOtaReplaceCurrentSelection(const Text: string; NoSelectionInsert: Boolean = True;
  KeepSelecting: Boolean = False; LineMode: Boolean = False): Boolean;
{* 用文本替换选中的文本。
  Text：插入的内容，2007 下 Text 是 AnsiString（可能丢字符），2009 以上是 UnicodeString。
  NoSelectionInsert：控制无选择区时是否在当前位置插入。
  KeepSelecting：控制插入后是否选中插入内容。
  LineMode 是否先将选区扩展到整行。
  返回是否成功。已知问题：D5下似乎选择无效}
function CnOtaReplaceCurrentSelectionUtf8(const Utf8Text: AnsiString; NoSelectionInsert: Boolean = True;
  KeepSelecting: Boolean = False; LineMode: Boolean = False): Boolean;
{* 用文本替换选中的文本，参数是 Utf8 的 Ansi 字符串，可在 D2005~2007 下使用，不丢字符}

{$IFNDEF CNWIZARDS_MINIMUM}

function CnOtaGetCurrentOuterBlock: string;
{* 获取当前光标所在的类名或声明}

{$IFDEF UNICODE}
function CnNtaGetCurrLineTextW(var Text: string; var LineNo: Integer;
  var Utf16CharIndex: Integer; PreciseMode: Boolean = False): Boolean;
{* 使用 NTA 方法取当前行源代码的纯 Unicode 版本。速度快，但取回的文本是将 Tab 扩展成空格的。
   不适用于 ConvertPos 转成 EditPos。只能将 CharIndex 转成 Ansi 后 + 1 赋给 EditPos.Col。
   Utf16CharIndex 是当前光标在 Text 中的 Utf16 真实位置，0 开始，+ 1 便可下标
   PreciseMode 为 True 时使用 Canvas.TextWidth 来衡量宽字符的实际宽度，准确但略慢
   为 False 时直接判断字符 Unicode 编码是否大于 $1100 来决定其是一字符宽还是二字符宽，
   碰上部分古怪 Unicode 字符时会产生偏差}
{$ENDIF}

function CnOtaGetCurrLineInfo(var LineNo, CharIndex, LineLen: Integer): Boolean;
{* 返回 SourceEditor 当前行信息}

function CnOtaGetCurrPosToken(var Token: string; var CurrIndex: Integer;
  CheckCursorOutOfLineEnd: Boolean = True; FirstSet: TAnsiCharSet = [];
  CharSet: TAnsiCharSet = []; EditView: IOTAEditView = nil;
  SupportUnicodeIdent: Boolean = False): Boolean;
{* 取当前光标下的标识符及光标在标识符中的索引号，速度较快，允许 Unicode 标识符
  Token 以 2009 为界返回 Ansi 或 Utf16，但对于 2005 ~ 2007，有 Utf8 转 Ansi 的可能丢字符的情形}

function CnOtaGetCurrPosNumber(var Number: string; var CurrIndex: Integer;
  CheckCursorOutOfLineEnd: Boolean = True; EditView: IOTAEditView = nil): Boolean;
{* 取当前光标下的数字及光标在数字中的索引号，速度较快，Number 以 2009 为界返回 Ansi 或 Utf16}

{$IFDEF IDE_STRING_ANSI_UTF8}

function CnOtaGetCurrPosTokenUtf8(var Token: WideString; var CurrIndex: Integer;
  CheckCursorOutOfLineEnd: Boolean = True; FirstSet: TAnsiCharSet = [];
  CharSet: TAnsiCharSet = []; EditView: IOTAEditView = nil;
  SupportUnicodeIdent: Boolean = False; IndexUsingWide: Boolean = False): Boolean;
{* 取当前光标下的标识符及光标在标识符中的索引号，允许 Unicode 标识符，用于 2005 ~ 2007，
  输出用 WideString，避免 Utf8 转 Ansi 的丢字符情形。
  CurrIndex 0 开始，根据 IndexUsingWide 参数返回 Ansi 或 Wide 偏移}

function CnOtaGetCurrPosNumberUtf8(var Number: WideString; var CurrIndex: Integer;
  CheckCursorOutOfLineEnd: Boolean = True; EditView: IOTAEditView = nil): Boolean;
{* 取当前光标下的数字及光标在数字中的索引号，用于 2005 ~ 2007，
  输出用 WideString。CurrIndex 0 开始。}

{$ENDIF}

{$IFDEF UNICODE}

function CnOtaGetCurrPosTokenW(var Token: string; var CurrIndex: Integer;
  CheckCursorOutOfLineEnd: Boolean = True; FirstSet: TCharSet = [];
  CharSet: TCharSet = []; EditView: IOTAEditView = nil; SupportUnicodeIdent: Boolean = False;
  IndexUsingWide: Boolean = False; PreciseMode: Boolean = False): Boolean;
{* 取当前光标下的标识符及光标在标识符中的索引号的 Unicode 版本，允许 Unicode 标识符，
  可用于 2009 或以上。CurrIndex 0 开始，根据 IndexUsingWide 参数返回 Ansi 或 Wide 偏移
  PreciseMode 为 True 时使用 Canvas.TextWidth 来衡量宽字符的实际宽度，准确但略慢
   为 False 时直接判断字符是否大于 $1100 来决定其是一字符宽还是二字符宽，碰上部分古怪 Unicode 字符会产生偏差}

function CnOtaGetCurrPosNumberW(var Number: string; var CurrIndex: Integer;
  CheckCursorOutOfLineEnd: Boolean = True; EditView: IOTAEditView = nil): Boolean;
{* 取当前光标下的数字及光标在数字中的索引号的 Unicode 版本，可用于 2009 或以上。
  CurrIndex 0 开始。}

{$ENDIF}

function CnOtaGeneralGetCurrPosNumber(var Number: TCnIdeTokenString; var CurrIndex: Integer;
  CheckCursorOutOfLineEnd: Boolean = True; EditView: IOTAEditView = nil): Boolean;
{* 封装的获取当前光标下的数字以及索引号的函数。
  Token: D567 下返回 AnsiString，2005~2007 下返回 WideString，2009 或以上返回 UnicodeString
  CurrIndex: 0 开始，D567 下返回当前光标在 Token 内的 Ansi 偏移，2007 或以上返回 WideChar 偏移}

function CnOtaIsEditPosOutOfLine(EditPos: TOTAEditPos; View: IOTAEditView = nil): Boolean;
{* 判断位置是否超出行尾了。此机制在 Unicode 环境下当前行含有超过一个宽字符时可能会不准，慎用 }
procedure CnOtaGetCurrentBreakpoints(Results: TList);
{* 使用 CnWizDebuggerNotifierServices 获取当前源文件内的断点，
   List 中返回 TCnBreakpointDescriptor 实例}
function CnOtaSelectCurrentToken(FirstSet: TAnsiCharSet = [];
  CharSet: TAnsiCharSet = []): Boolean;
{* 选中当前光标下的标识符，如果光标下没有标识符则返回 False}
function CnOtaSelectCurrentNumber: Boolean;
{* 选中当前光标下的数字，如果光标下没有数字则返回 False}

{$ENDIF}

function IsValidDotIdentifier(const Ident: string): Boolean;
{* 是否是符合当前 Delphi 版本的合法标识符，允许加点但点不能在最前后}

procedure CnOtaSelectBlock(const Editor: IOTASourceEditor; const Start, After: TOTACharPos);
{* 选择一个代码块，貌似不特别可靠}
function CnOtaMoveAndSelectBlock(const Start, After: TOTACharPos; View: IOTAEditView = nil): Boolean;
{* 用 Block 的方式设置代码块选区，返回是否成功。D5 下有 Bug 可能导致 D5 下无法选中。
   另外起始位置必须小于结束位置，否则也无法选中。选择成功后光标停留在结束处}
function CnOtaMoveAndSelectLine(LineNum: Integer; View: IOTAEditView = nil): Boolean;
{* 用 Block Extend 的方式选中一行，返回是否成功，光标处于行首}
function CnOtaMoveAndSelectLines(StartLineNum, EndLineNum: Integer; View: IOTAEditView = nil): Boolean;
{* 用 Block Extend 的方式选中多行，光标停留在 End 行所标识的地方，返回是否成功}
function CnOtaMoveAndSelectByRowCol(const OneBasedStartRow, OneBasedStartCol,
  OneBasedEndRow, OneBasedEndCol: Integer; View: IOTAEditView = nil): Boolean;
{* 直接用起止行列为参数选中代码块，均以一开始，返回是否成功
   如果起行列大于止行列，内部会互换}
function CnOtaCloseFileByAction(const FileName: string): Boolean;
{* 用 ActionService 来关闭文件}
function CnOtaOpenUnSaveForm(const FormName: string): Boolean;
{* 打开未保存的窗体}
{$ENDIF}
{$ENDIF}

function CnOtaGetCurrentEditWindow(CheckScreen: Boolean = False): TCustomForm;
{* 以 OTA 的方式取当前的 EditWindow，某些场合取不到则按 CheckScreen 要求去遍历
   Screen 的 Form 们，但在有多个 EditWindow 的情况下可能不是最前端那个。
   Lazarus 下经活动编辑器的 EditorControl 取宿主窗体}

function CnOtaGetBlockOffsetForLineMode(var StartPos: TOTACharPos; var EndPos: TOTACharPos;
  View: TCnEditViewSourceInterface = nil): Boolean;
{* 返回当前选择的块扩展成行模式后的起始位置，不实际扩展选择区}

{$IFNDEF CNWIZARDS_MINIMUM}
function CnOtaGetCurrentProcedure: string;
{* 获取当前光标所在的过程或函数名，必须是实现区域，不包括声明区域}
{$ENDIF}

function CnOtaCurrBlockEmpty: Boolean;
{* 返回当前选择的块是否为空}
function CnOtaOpenFile(const FileName: string): Boolean;
{* 打开文件}
function CnOtaIsFileOpen(const FileName: string): Boolean;
{* 判断文件是否打开}
function CnOtaGetBaseModuleFileName(const FileName: string): string;
{* 取模块的单元文件名}

function CnOtaMakeSourceVisible(const FileName: string; Lines: Integer = 0): Boolean;
{* 让指定文件可见。如果 Lines 参数大于 0，则滚动到让第 Lines 行垂直居中。
   注意 Delphi 下支持源码文件和窗体文件，Lazarus 中只支持源码文件。}

{$IFNDEF LAZARUS}
{$IFDEF DELPHI_OTA}
procedure CnOtaSaveFile(const FileName: string; ForcedSave: Boolean = False);
{* 保存文件}
function CnOtaSaveFileByAction(const FileName: string): Boolean;
{* 用 ActionService 来保存文件，居然会弹出保存对话框？}
procedure CnOtaCloseFile(const FileName: string; ForceClosed: Boolean = False);
{* 关闭文件}
function CnOtaIsFormOpen(const FormName: string): Boolean;
{* 判断窗体是否打开}
function CnOtaIsModuleModified(AModule: IOTAModule): Boolean;
{* 判断模块是否已被修改}
function CnOtaModuleIsShowingFormSource(Module: IOTAModule): Boolean;
{* 指定模块是否以文本窗体方式显示, Lines 为转到指定行，<= 0 忽略}
function CnOtaIsDebugging: Boolean;
{* 当前是否在调试状态}

function CnOtaIsPersistentBlocks: Boolean;
{* 当前 PersistentBlocks 是否为 True}

{$ENDIF}

//==============================================================================
// 源代码操作相关函数
//==============================================================================

function ConvertNtaEditorStringToAnsi(const LineText: string; UseAlterChar: Boolean = False): AnsiString;
{* 将通过 Nta 方法获得的字符串 AnsiString/AnsiUtf8/Utf16 尽量转换为 AnsiString}

{$ENDIF}

function StrToSourceCode(const Str, ADelphiReturn, ACReturn: string;
  Wrap: Boolean; MaxLen: Integer = 0; AddAtHead: Boolean = False): string;
{* 字符串转为源代码串}

function CodeAutoWrap(Code: string; Width, Indent: Integer;
  IndentOnceOnly: Boolean): string;
{* 长代码自动切换为多行代码。
 |<PRE>
   Code: string            - 源代码
   Len: Integer            - 行宽度
   Indent: Integer         - 换行后的缩进字符数
   IndentOnceOnly: Boolean - 是否仅在产生第二行时进行缩进
 |</PRE>}

{$IFDEF UNICODE}
function ConvertTextToEditorUnicodeText(const Text: string): string;
{* Unicode 环境下转换字符串为编辑器使用的字符串，避免 AnsiString 转换}
{$ENDIF}

function ConvertTextToEditorText(const Text: AnsiString): AnsiString;
{* 转换字符串为编辑器使用的字符串}

function ConvertEditorTextToText(const Text: AnsiString): AnsiString;
{* 转换编辑器使用的字符串为普通字符串}

{$IFNDEF LAZARUS}

{$IFDEF COMPILER6_UP}
function FastUtf8ToAnsi(const Text: AnsiString): AnsiString;
{* 快速转换 Utf8 到 Ansi 字符串，适用于长度短且主要是 Ansi 字符的字符串}
{$ENDIF}

{$IFDEF IDE_WIDECONTROL}

function ConvertWTextToEditorText(const Text: WideString): AnsiString;
{* 转换宽字符串为编辑器使用的字符串（Utf8），D2005~2007 版本使用}

function ConvertEditorTextToWText(const Text: AnsiString): WideString;
{* 转换编辑器使用的字符串（Utf8）为宽字符串，D2005~2007 版本使用}

{$ENDIF}

{$IFDEF UNICODE}

function ConvertTextToEditorTextW(const Text: string): AnsiString;
{* 转换字符串为编辑器使用的字符串（Utf8），D2009 以上版本使用}

function ConvertEditorTextToTextW(const Text: AnsiString): string;
{* 转换编辑器使用的字符串（Utf8）为 Unicode 字符串，D2009 以上版本使用}

{$ENDIF}

{$ENDIF}

function CnOtaGetCurrentSourceFile: string;
{* 取当前编辑的源文件。Delphi 中，编辑器活动时返回在编辑的源文件，
  在设计窗体活动时，会返回 dfm 或类似文件，不是源码文件。这里的“活动”大概是指哪个 ZOrder 靠前。
  Lazarus 中没有这个活动的概念，所以返回的总是当前编辑器所编辑的源文件。}

function CnOtaGetCurrentSourceFileName: string;
{* 取当前编辑的 Pascal 或 Cpp 源文件，判断限制较多。
  如取到 dfm 等，会判断对应 pas/cpp 源文件是否打开，打开则返回对应源文件}

{$IFDEF DELPHI_OTA}

procedure CnOtaPositionInsertText(EditPosition: IOTAEditPosition; const Text: string);
{* 在 EditPosition 中插入一段文本，支持 D2005 下使用 utf-8 格式}

{$IFNDEF CNWIZARDS_MINIMUM}

function CnOtaGetLinesElideInfo(Infos: TList; EditControl: TControl = nil): Boolean;
{* 拿一编辑器中的行折叠信息，Infos 这个 List 里顺序放入折叠的开始行和结束行
  无折叠或不支持折叠时返回 False，注意暂时无法区分紧邻的两个折叠块}

{$ENDIF}

{$ENDIF}

type
  TInsertPos = (ipCur, ipFileHead, ipFileEnd, ipLineHead, ipLineEnd);
{* 文本插入位置
 |<PRE>
   ipCur         - 当前光标处
   ipFileHead    - 文件头部
   ipFileEnd     - 文件尾部
   ipLineHead    - 当前行首
   ipLineEnd     - 当前行尾
 |</PRE>}

function CnOtaInsertTextToCurSource(const Text: string; InsertPos: TInsertPos
  = ipCur): Boolean;
{* 插入一段文本到当前正在编辑的源文件中，返回成功标志。注意 Lazarus 下 Text 需要 Utf8 格式。
   另外 Delphi 中插入多行文本时可能出现不必要的缩进，是 EditPosition.InsertText 的局限
 |<PRE>
   Text: string           - 文本内容
   InsertPos: TInsertPos  - 插入位置，默认为 ipCurr 当前位置
 |</PRE>}

function CnOtaGetCurSourcePos(var Col, Row: Integer): Boolean;
{* 获得当前编辑的源文件中光标的位置，返回成功标志
 |<PRE>
   Col: Integer           - 行位置
   Row: Integer           - 列位置
 |</PRE>}

function CnOtaSetCurSourcePos(Col, Row: Integer): Boolean;
{* 设定当前编辑的源文件中光标的位置，返回成功标志
 |<PRE>
   Col: Integer           - 行位置
   Row: Integer           - 列位置
 |</PRE>}

function CnOtaSetCurSourceCol(Col: Integer): Boolean;
{* 设定当前编辑的源文件中光标的位置，返回成功标志}

function CnOtaSetCurSourceRow(Row: Integer): Boolean;
{* 设定当前编辑的源文件中光标的位置，返回成功标志}

function CnOtaMovePosInCurSource(APos: TInsertPos; OffsetRow, OffsetCol: Integer): Boolean;
{* 在当前编辑的源文件中移动光标，返回成功标志
 |<PRE>
   APos: TInsertPos       - 光标位置类型
   Offset: Integer        - 偏移量
 |</PRE>}

 procedure CnOtaInsertTextIntoEditor(const Text: string);
{* 插入文本到当前 IOTASourceEditor 的当前光标位置，允许多行文本。Lazarus 中要求 Text 格式是 Utf8
  注意该方法内部使用了当前光标的线性位置，线性位置转换结果有不会超过行尾的限制，因此该方法插入文本时会往当前行的左边靠。}

{$IFNDEF STAND_ALONE}

function CnGeneralGetCurrLinearPos(SourceEditor: TCnSourceEditorInterface = nil): Integer;
{* 与 CnGeneralSaveEditorToStream 且 FromCurrPos 为 False 时配合使用的、
  返回当前光标在 Stream 中的字符偏移量，0 开始，与 Stream 格式对应为 Ansi/Utf16/Utf16}

function CnOtaGetCurrLinearPos(SourceEditor: TCnSourceEditorInterface = nil): Integer;
{* 返回 SourceEditor 当前光标位置的线性地址，均为 0 开始的 Ansi/Utf8/Utf8，Lazarus 下也为 Utf8
  本来在Delphi 的 Unicode 环境下当前位置之前有宽字符时 CharPosToPos 其值不靠谱，但函数中
  做了处理，将当前行的 Utf8 偏移量单独计算了，凑合着保证了 Unicode 环境下的 Utf8}

{$ENDIF}

procedure CnGeneralPasParserParseSource(Parser: TCnGeneralPasStructParser;
  Stream: TMemoryStream; AIsDpr, AKeyOnly: Boolean);
{* 封装的解析器解析 Pascal 代码的过程，要求 Stream 里是 Ansi/Utf16/Utf16，不包括对当前光标的处理}

procedure CnGeneralPasParserParseString(Parser: TCnGeneralPasStructParser;
  Stream: TMemoryStream);
{* 封装的解析器解析 Pascal 代码中的字符串的过程，要求 Stream 里是 Ansi/Utf16/Utf16，不包括对当前光标的处理}

procedure CnGeneralCppParserParseSource(Parser: TCnGeneralCppStructParser;
  Stream: TMemoryStream; CurrLine: Integer = 0; CurCol: Integer = 0;
  ParseCurrent: Boolean = False; NeedRoundSquare: Boolean = False);
{* 封装的解析器解析 Cpp 代码的过程，包括了对当前光标的处理，以及是否需要小中括号分号。
   Line 和 Col 为 Cpp 解析器使用的 Ansi/Wide/Wide 偏移，1 开始}

procedure CnGeneralCppParserParseString(Parser: TCnGeneralCppStructParser;
  Stream: TMemoryStream);
{* 封装的解析器解析 C/C++ 代码中的字符串的过程，不包括对当前光标的处理}

{$IFNDEF STAND_ALONE}

procedure CnGeneralParsePasCodePosInfo(EditBuffer: TCnEditBufferInterface;
  Line, Col: Integer; var PosInfo: TCodePosInfo);
{* 封装的解析包含 Pascal 源文件的 EditBuffer 中指定光标所在代码的位置信息
   Line/Col 对应 View 的 CursorPos，均为 1 开始}

procedure CnGeneralParseCppCodePosInfo(EditBuffer: TCnEditBufferInterface;
  Line, Col: Integer; var PosInfo: TCodePosInfo);
{* 封装的解析包含 C/C++ 源文件 EditView 中指定光标所在代码的位置信息
   Line/Col 对应 View 的 CursorPos，均为 1 开始}

{$ENDIF}

{$IFNDEF CNWIZARDS_MINIMUM}

function CnOtaGetCurrentCharPosFromCursorPosForParser(out CharPos: TOTACharPos): Boolean;
{* 获取当前光标位置并将其转换成为 StructureParser 所需的 CharPos，也就是行 1 开始，列 0 开始}

{$ENDIF}

function CnOtaSaveEditorToStream(Editor: TCnSourceEditorInterface; Stream: TMemoryStream;
  FromCurrPos: Boolean = False; CheckUtf8: Boolean = True; AlternativeWideChar: Boolean = False): Boolean;
{* 保存编辑器文本到流中，CheckUtf8 为 True 时均为 Ansi 格式，包括 Lazarus，否则为 Ansi/Utf8/Utf8/Utf8}

function CnOtaSaveCurrentEditorToStream(Stream: TMemoryStream; FromCurrPos:
  Boolean; CheckUtf8: Boolean = True; AlternativeWideChar: Boolean = False): Boolean;
{* 保存当前编辑器文本到流中，CheckUtf8 为 True 时均为 Ansi 格式，包括 Lazarus，否则为 Ansi/Utf8/Utf8/Utf8}

procedure CnOtaGotoPosition(Position: Longint; EditView: TCnEditViewSourceInterface = nil;
  Middle: Boolean = True);
{* 移动光标到指定位置，如果 EditView 为空使用当前值。Position 是线性位置，一般都是 Ansi 或 Utf8
  Middle 为 True 时表示垂直方向上滚动至居中，False 表示仅滚动到最近可见，如本来可见就不滚动}

procedure CnOtaInsertTextIntoEditorAtPos(const Text: string; Position: Longint;
  SourceEditor: TCnSourceEditorInterface = nil);
{* 在指定位置处插入文本，内部会根据需要做 Utf8 转换，如果 SourceEditor 为空使用当前值。
  Position 线性位置可由光标位置 ConvertPos 以及 CharPosToPos 转换而来，注意转换结果不会超过行尾。}

procedure CnOtaInsertSingleLine(Line: Integer; const Text: string;
  EditView: TCnEditViewSourceInterface = nil);
{* 插入一行文本到当前 EditView，Line 为行号，Text 为单行文本}

function CnGeneralFilerLoadFileFromStream(const FileName: string; Stream: TMemoryStream): Boolean;
{* 封装的一通用方法，使用 Filer 将流内容加载入指定文件。流要求 BDS 以上均使用 WideChar，
  D567 使用 AnsiChar，均不带 UTF8，也就是 Ansi/Utf16/Utf16，末尾不能有结束字符 #0。
  不区分磁盘文件还是内存，供 Ansi 与 Wide 版的语法处理后写入文件用}

function CnGeneralFilerSaveFileToStream(const FileName: string; Stream: TMemoryStream): Boolean;
{* 封装的一通用方法，使用 Filer 将指定文件内容保存至流中，BDS 以上均使用 WideChar，
  D567 使用 AnsiChar，均不带 UTF8，也就是 Ansi/Utf16/Utf16，末尾均有结束字符 #0。
  不区分磁盘文件还是内存，供 Ansi 与 Wide 版的语法分析用}

procedure CnGeneralStringsLoadFromStream(Strings: TCnIdeStringList; Stream: TMemoryStream);
{* 封装的一通用方法，将 General 系列取到的 Stream 格式的 Ansi/Utf16/Utf16/Utf16 内容写入对应格式的 StringList}

procedure CnGeneralStringsSaveToStream(Strings: TCnIdeStringList; Stream: TMemoryStream);
{* 封装的一通用方法，将 Ansi/Utf16/Utf16/Utf16 格式的 StringList 的内容写入 Stream 中供 General 系列使用}

function CnGeneralGetSelectionOfView(View: TCnEditViewSourceInterface = nil): TCnIdeTokenString;
{* 封装的一通用方法，获取选择区字符串，返回格式 Ansi/Utf16/Utf16/Utf16}

procedure CnGeneralSetSelectionOfView(const Str: TCnIdeTokenString;
  View: TCnEditViewSourceInterface = nil);
{* 封装的一通用方法，设置选择区字符串，要求字符串格式 Ansi/Utf16/Utf16/Utf16}

procedure ConvertGeneralTokenPos({$IFDEF DELPHI_OTA} EditView: Pointer; {$ENDIF}
  AToken: TCnGeneralPasToken);
{* 将解析器解析出来的 Token 的行列转换成 IDE 所需的 EditPos，支持 Delphi 和 Lazarus。
  AToken 可以是 C/C++ 的 TCnGeneralCppToken。}

function CnOtaGetCurrentEditorSource(CheckUtf8: Boolean = True): string;
{* 取得当前编辑器源代码}

procedure CnOtaSetCurrentEditorSource(const Text: string);
{* 设置当前编辑器源代码，可在各版本使用，要求根据编译器版本内容是对应的 Ansi/Ansi/Utf16
   Lazarus 下则要求 Text 是 Utf8 编码。在 2005~2007 下内部有多余的 Ansi 到 Utf8 转换可能导致丢内容
   另外注意内容中如果一行太长譬如超过 1024，可能会被 Delphi IDE 截断，以下同}

function CnOtaEditPosToLinePos(EditPos: TOTAEditPos; EditView: TCnEditViewSourceInterface = nil): Integer; {$IFDEF UNICODE} deprecated; {$ENDIF}
{* 编辑位置（ Delphi 下类似于 Ansi 的直观列，但 Lazarus 下是 Utf8 列，均以 1 开始）转换为线性位置，
   均为 0 开始的 Ansi/Utf8/Utf8，Lazarus 下的线性位置也为 Utf8
   在 Delphi 下的 Unicode 环境下该位置之前有宽字符时其值不靠谱，因而不推荐使用}

function CnOtaLinePosToEditPos(LinePos: Integer; EditView: TCnEditViewSourceInterface = nil): TOTAEditPos; {$IFDEF UNICODE} deprecated; {$ENDIF}
{* 线性位置转换为编辑位置（ Delphi 下类似于 Ansi 的直观列，但 Lazarus 下是 Utf8 列，均以 1 开始），
   线性位置要求为 0 开始的 Ansi/Utf8/Utf8，Lazarus 下的线性位置也要求为 Utf8
   在 Delphi 下的 Unicode 环境下该位置之前有宽字符时传参没法靠谱，因而不推荐使用}

{$IFNDEF CNWIZARDS_MINIMUM}

procedure CnOtaGotoEditPosAndRepaint(EditView:
  {$IFDEF DELPHI_OTA} TCnEditViewSourceInterface {$ENDIF}
  {$IFDEF LAZARUS} TControl {$ENDIF}
  {$IFDEF STAND_ALONE} Pointer {$ENDIF};
  EditPosLine: Integer; EditPosCol: Integer = 0);
{* 光标跳至指定的行与列并重画，行列均是 1 开始，Delphi 下传 IOTAEditView，
  Lazarus 下传编辑器控件。EditPosCol 为 0 时也表示行首。}

{$ENDIF}

procedure CnOtaSaveReaderToStream(EditReader: TCnEditReaderInterface; Stream:
  TMemoryStream; StartPos: Integer = 0; EndPos: Integer = 0;
  PreSize: Integer = 0; CheckUtf8: Boolean = True; AlternativeWideChar: Boolean = False);
{* 保存 EditReader 内容到流中，流中的内容 CheckUtf8 为默认 True 时为 Ansi 格式，否则为 Ansi/Utf8/Utf8，均带末尾 #0 字符，
   AlternativeWideChar 表示 CheckUtf8 为 True 时，在纯英文 OS 的 Unicode 环境下，
   是否将转换成的 Ansi 中的每个宽字符手动替换成两个空格。此选项用于躲过纯英文 OS
   的 Unicode 环境下 UnicodeString 直接转 Ansi 时的丢字符问题}

procedure CnOtaSaveEditorToStreamEx(Editor: TCnSourceEditorInterface; Stream:
  TMemoryStream; StartPos: Integer = 0; EndPos: Integer = 0;
  PreSize: Integer = 0; CheckUtf8: Boolean = True; AlternativeWideChar: Boolean = False);
{* 保存编辑器文本到流中，CheckUtf8 为 True 时均为 Ansi 格式，否则为 Ansi/Utf8/Utf8}

{$IFDEF DELPHI_OTA}

function CnOtaGetLinePosFromEditPos(EditPos: TOTAEditPos; SourceEditor: IOTASourceEditor = nil): Integer;
{* 返回 SourceEditor 指定编辑位置的线性地址，均为 0 开始的 Ansi/Utf8/Utf8，
  本来在 Unicode 环境下当前位置之前有宽字符时 CharPosToPos 其值不靠谱，但函数中
  做了处理，将当前行的 Utf8 偏移量单独计算了，凑合着保证了 Unicode 环境下的 Utf8}

function CnOtaGetCurrCharPos(SourceEditor: IOTASourceEditor = nil): TOTACharPos;
{* 返回 SourceEditor 当前光标位置}

{$IFDEF IDE_STRING_ANSI_UTF8}

procedure CnOtaSaveReaderToWideStream(EditReader: IOTAEditReader; Stream:
  TMemoryStream; StartPos: Integer = 0; EndPos: Integer = 0;
  PreSize: Integer = 0);
{* 保存 EditReader 内容到流中，流中的内容为 WideString 格式，带末尾 #0 字符，2005 ~ 2007 中使用}

procedure CnOtaSaveEditorToWideStreamEx(Editor: IOTASourceEditor; Stream:
  TMemoryStream; StartPos: Integer = 0; EndPos: Integer = 0;
  PreSize: Integer = 0);
{* 保存编辑器文本到流中，Utf8 内容转为 WideString，带末尾 #0 字符，2005 ~ 2007 中使用}

function CnOtaSaveEditorToWideStream(Editor: IOTASourceEditor; Stream: TMemoryStream;
  FromCurrPos: Boolean = False): Boolean;
{* 保存编辑器文本到流中，Utf8 内容转为 WideString，带末尾 #0 字符，2005 ~ 2007 中使用}

function CnOtaSaveCurrentEditorToWideStream(Stream: TMemoryStream; FromCurrPos:
  Boolean): Boolean;
{* 保存当前编辑器文本到流中，Utf8 内容转为 WideString，带末尾 #0 字符，2005 ~ 2007 中使用}

{$ENDIF}

{$IFDEF UNICODE}

procedure CnOtaSaveReaderToStreamW(EditReader: IOTAEditReader; Stream:
  TMemoryStream; StartPos: Integer = 0; EndPos: Integer = 0;
  PreSize: Integer = 0);
{* 保存 EditReader 内容到流中，流中的内容默认为 Unicode 格式，带末尾 #0 字符，2009 以上使用}

procedure CnOtaSaveEditorToStreamWEx(Editor: IOTASourceEditor; Stream:
  TMemoryStream; StartPos: Integer = 0; EndPos: Integer = 0;
  PreSize: Integer = 0);
{* 保存编辑器文本到流中，Unicode 版本，带末尾 #0 字符，2009 以上使用}

function CnOtaSaveEditorToStreamW(Editor: IOTASourceEditor; Stream: TMemoryStream;
  FromCurrPos: Boolean = False): Boolean;
{* 保存编辑器文本到流中，Unicode 版本，带末尾 #0 字符，2009 以上使用}

function CnOtaSaveCurrentEditorToStreamW(Stream: TMemoryStream; FromCurrPos:
  Boolean): Boolean;
{* 保存当前编辑器文本到流中，Unicode 版本，带末尾 #0 字符，2009 以上使用}

function CnOtaGetCurrentEditorSourceW: string;
{* 取得当前编辑器源代码，Unicode 版本，2009 以上使用}

procedure CnOtaSetCurrentEditorSourceW(const Text: string);
{* 设置当前编辑器源代码，Unicode 版本，2009 以上使用}

{$ENDIF}

{$IFDEF IDE_STRING_ANSI_UTF8}
procedure CnOtaSetCurrentEditorSourceUtf8(const Text: string);
{* 设置当前编辑器源代码，只在 D2005~2007 版本使用，参数为原始 Utf8 内容}
{$ENDIF}

procedure CnOtaInsertLineIntoEditor(const Text: string);
{* 插入一个字符串到当前 IOTASourceEditor，仅在 Text 为单行文本时有用
   它会替换当前所选的文本。}

procedure CnOtaInsertTextIntoEditorUtf8(const Utf8Text: AnsiString);
{* 插入文本到当前 IOTASourceEditor，允许多行文本。
  可在 D2005~2007 下替代上面的 CnOtaInsertTextIntoEditor 以避免转成 Ansi 而可能丢字符的问题}

function CnOtaGetEditWriterForSourceEditor(SourceEditor: IOTASourceEditor = nil): IOTAEditWriter;
{* 为指定 SourceEditor 返回一个 Writer，如果输入为空返回当前值。}

procedure CnOtaInsertTextIntoEditorAtPosUtf8(const Utf8Text: AnsiString; Position: Longint;
  SourceEditor: IOTASourceEditor = nil);
{* 在指定位置处插入 Utf8 字符串，如果 SourceEditor 为空使用当前值。
  可在 D2005~2007 下替代上面的 CnOtaInsertTextIntoEditorAtPos 以避免转成 Ansi 而可能丢字符的问题。
  Position 线性位置可由光标位置 ConvertPos 以及 CharPosToPos 转换而来，注意转换结果不会超过行尾。}

{$IFDEF UNICODE}
procedure CnOtaInsertTextIntoEditorAtPosW(const Text: string; Position: Longint;
  SourceEditor: IOTASourceEditor = nil);
{* 在指定位置处插入文本，如果 SourceEditor 为空使用当前值，D2009 以上使用。
  Position 线性位置可由光标位置 ConvertPos 以及 CharPosToPos 转换而来，注意转换结果不会超过行尾。}
{$ENDIF}

function CnOtaGetEditPos(EditView: IOTAEditView = nil): TOTAEditPos;
{* 返回当前光标位置，如果 EditView 为空使用当前值。 }

procedure CnOtaGotoEditPos(EditPos: TOTAEditPos; EditView: IOTAEditView = nil;
  Middle: Boolean = True);
{* 移动光标到指定位置，BDS 以上的列使用 Utf8 的列值。如果 EditView 为空使用当前值。
  Middle 为 True 时表示垂直方向上滚动至居中，但似乎有问题
  False 表示仅滚动到最近可见，如本来可见就不滚动
  另外高版本 Delphi 如 10.x 以上，有选择区时可能会造成跳转与绘制偏差}

function CnOtaGetCharPosFromPos(Position: LongInt; EditView: IOTAEditView): TOTACharPos;
{* 转换一个线性位置到 TOTACharPos，因为在 D5/D6 下 IOTAEditView.PosToCharPos
   可能不能正常工作}

procedure CnOtaClosePage(EditView: IOTAEditView);
{* 关闭模块视图}

procedure CnOtaCloseEditView(AModule: IOTAModule);
{* 仅关闭模块的视图，而不关闭模块}

procedure CnOtaConvertEditViewCharPosToEditPos(EditViewPtr: Pointer;
  CharPosLine, CharPosCharIndex: Integer; var EditPos: TOTAEditPos);
{* 将 EditView 中的 CharPos 转为 EditPos，封装并处理了 2009 以上有偏差的问题
  EditView 使用 Pointer 进行传递以提高效率。2005 以上不使用 ConvertPos，从而
  转换出来的结果在内容中有 Tab 键时不符合实际情况，但由于宽字符串结构语法解析器
  里已经进行了预先的 Tab 展开，因此正好能用}

{$IFNDEF CNWIZARDS_MINIMUM}

procedure CnOtaConvertEditPosToParserCharPos(EditViewPtr: Pointer; var EditPos:
  TOTAEditPos; var CharPos: TOTACharPos);
{* 将 EditPos 转换成为 StructureParser 所需的 CharPos，未完善，暂未使用}

function CnOtaConvertEditPosToLinearPos(EditViewPtr: Pointer; var EditPos: TOTAEditPos;
  out Position: Integer): Boolean;
{* 将 EditPos 转换成为 EditWriter 所需的线性 Pos，内部封装 Unicode 环境下当前行宽字符偏差}

{$ENDIF}

procedure CnConvertGeneralTokenPositionToCharPos(EditViewPtr: Pointer;
  Token: TCnGeneralPasToken; out CharPos: TOTACharPos);
{* 封装的把 Pascal Token 解析出来的 Ansi/Wide 位置参数转换成 IDE 所需的 CharPos 的过程
  输出 CharPos，以备让 EditView 转换成 EditPos。Token 可以是 C/C++ 的 TCnGeneralCppToken}

procedure ParseUnitUsesFromFileName(const FileName: string; UsesList: TStrings);
{* 分析源代码中引用的单元，FileName 是完整文件名}

//==============================================================================
// 窗体操作相关函数
//==============================================================================

function CnOtaSelectedComponentIsRoot(FormEditor: IOTAFormEditor = nil): Boolean;
{* 判断当前选择的控件是否为设计窗体本身}

function CnOtaPropertyExists(const Component: IOTAComponent; const PropertyName: string): Boolean;
{* 判断设计期控件的指定属性是否存在}

procedure CnOtaSetCurrFormSelectRoot;
{* 设置当前设计期窗体选择的组件为设计窗体本身}

procedure CnOtaGetCurrFormSelectionsName(List: TStrings);
{* 取得当前选择的控件的名称列表}

procedure CnOtaCopyCurrFormSelectionsName;
{* 复制当前选择的控件的名称列表到剪贴板}

procedure CnOtaGetCurrFormSelectionsClassName(List: TStrings);
{* 取得当前选择的控件的类名列表}

procedure CnOtaCopyCurrFormSelectionsClassName(IgnoreDuplicated: Boolean = False);
{* 复制当前选择的控件的类名列表到剪贴板}

function CnOtaIDESupportsTheming: Boolean;
{* 获得 IDE 是否支持主题切换}

function CnOtaGetIDEThemingEnabled: Boolean;
{* 获得 IDE 是否启用了主题切换}

function CnOtaGetActiveThemeName: string;
{* 获得 IDE 当前主题名称}

function HWndIsNonvisualComponent(hWnd: HWND): Boolean;
{* 判断一控件窗口是否是非可视化控件}

function FileExists(const Filename: string): Boolean;
{* Tests for file existence, a lot faster than the RTL implementation }

procedure ReplaceBookMarksFromObjectList(EditView: TCnEditViewSourceInterface; BookMarkList: TObjectList);
{* 从 ObjectList 中替换一部分 EditView 中的书签}

{$ENDIF}

procedure SaveBookMarksToObjectList(EditView: TCnEditViewSourceInterface; BookMarkList: TObjectList);
{* 将一 EditView 中的书签信息保存至一 ObjectList 中}

procedure LoadBookMarksFromObjectList(EditView: TCnEditViewSourceInterface; BookMarkList: TObjectList);
{* 从 ObjectList 中全部恢复一 EditView 中的书签}

function CnOtaGetCurrDesignedForm(var AForm: TCustomForm; Selections: TList;
  ExcludeForm: Boolean = True): Boolean;
{* 取得当前设计的窗体及选择的组件列表，返回成功标志
 |<PRE>
   var AForm: TCustomForm    - 正在设计的窗体
   Selections: TList         - 当前选择的组件列表，如果传入 nil 则不返回
   ExcludeForm: Boolean      - 不包含 Form 本身
   Result: Boolean           - 如果成功返回为 True
 |</PRE>}

 function CnOtaGetCurrFormSelectionsCount: Integer;
 {* 取当前设计的窗体上选择控件的数量}

 function CnOtaIsCurrFormSelectionsEmpty: Boolean;
 {* 判断当前设计的窗体上是否选择有控件}

 procedure CnOtaNotifyFormDesignerModified(FormEditor: TCnIDEFormEditor = nil);
{* 通知窗体设计器内容已变更}

{$IFNDEF CNWIZARDS_MINIMUM}
procedure TranslateFormFromLangFile(AForm: TCustomForm; const ALangDir, ALangFile: string;
  LangID: Cardinal);
{* 加载指定的语言文件翻译窗体}
{$ENDIF}

function OTACharPos(CharIndex: SmallInt; Line: Longint): TOTACharPos;
{* 返回一个位置值}

function OTAEditPos(Col: SmallInt; Line: Longint): TOTAEditPos;
{* 返回一个编辑位置值 }

function SameEditPos(Pos1, Pos2: TOTAEditPos): Boolean;
{* 判断两个编辑位置是否相等 }

function SameCharPos(Pos1, Pos2: TOTACharPos): Boolean;
{* 判断两个字符位置是否相等 }

{$IFNDEF CNWIZARDS_MINIMUM}

procedure CloneSearchCombo(var ASearchCombo: TCnSearchComboBox; ACombo: TComboBox);
{* 将一个 Combo 复制为 CnSearchCombo，供调用者替换掉}

{$ENDIF}

function RegExpContainsText(ARegExpr: TRegExpr; const AText: string;
  APattern: string; IsMatchStart: Boolean = False): Boolean;
{* 判断正则表达式匹配}

procedure CnEnlargeButtonGlyphForHDPI(const Button: TControl);
{* 根据 HDPI 设置，放大 Button 中的 Glyph，Button 只能是 SpeedButton 或 BitBtn}

{$IFNDEF STAND_ALONE}

{$IFDEF LAZARUS}

procedure CnLazMoveViewToCursor(Editor: TSourceEditorInterface);
{* Lazarus 下将编辑器的光标处变为可见。}

procedure CnLazSourceEditorCenterLine(Editor: TSourceEditorInterface; LineNo: Integer);
{* Lazarus 下将光标跳至编辑器指定行的行首并将其垂直居中定位。}

function CnLazSaveEditorToStream(Editor: TSourceEditorInterface; Stream: TMemoryStream;
  FromCurrPos: Boolean = False; CheckUtf8: Boolean = False): Boolean;
{* Lazarus 下保存编辑器文本到流中，不支持 Ansi 模式。
  CheckUtf8 为 True 时为 Utf8 格式带 #0，否则为 Utf16 格式带宽 #0}

function CnLazEditBackspaceDelete(Editor: TSourceEditorInterface;
  Many: Integer): Boolean;
{* Lazarus 下实现光标朝左退格，类似于 EditPosition.BackspaceDelete
  删除光标前 Many 个字符（字符数口径，跨行时换行符算一个字符）。
  删除范围若不足 Many（到文件头为止），删到能删的为止；返回是否实际删除了内容。}

function CnLazEditDelete(Editor: TSourceEditorInterface; Many: Integer): Boolean;
{* Lazarus 下实现光标朝右删除，类似于 EditPosition.Delete
  删除光标后 Many 个字符（字符数口径，跨行时换行符算一个字符）。
  删除范围若不足 Many（到文件尾为止），删到能删的为止；返回是否实际删除了内容。}

{$ENDIF}

function CnGeneralSaveEditorToStream(Editor: TCnSourceEditorInterface;
  Stream: TMemoryStream; FromCurrPos: Boolean = False): Boolean;
{* 封装的一通用方法保存编辑器文本到流中，Lazarus 和 BDS 以上均使用 WideChar，D567 使用 AnsiChar，均不带 UTF8
  也就是 Ansi/Utf16/Utf16，Lazarus 下也返回 Utf16，末尾均有结束字符 #0，供 Ansi 与 Wide 版的语法分析用。
  如果是 MemoryStream，其 Memory 可直接转换成 PCnIdeTokenChar，同样是 Ansi/Wide/Wide
  如果要在 FromCurrPos 为 False 的情况下获取当前光标在 Stream 中的偏移量
  需用 CnGeneralGetCurrLinearPos 函数，偏移量也符合 Ansi/Utf16/Utf16}

function CnGeneralSaveEditorToUtf8Stream(Editor: TCnSourceEditorInterface;
  Stream: TMemoryStream; FromCurrPos: Boolean = False): Boolean;
{* 封装的一通用方法保存编辑器文本到流中，Lazarus 和 BDS 以上均使用 Utf8，D567 还是不得不使用 Ansi。
  也就是 Ansi/Utf8/Utf8，Lazarus 下也返回 Utf8，末尾均有结束字符 #0}

{$ENDIF}

{$IFDEF VCL_HOTKEY_NEWKEY}

procedure DisableNewKeysInHotKey(HotKey: THotKey);
{* 接管 KeyDown 事件，恢复 D12 或以上的 THotKey 可通过退格、删除清空热键的功能}

{$ENDIF}

function CnWizInputQuery(const ACaption, APrompt: string;
  var Value: string; Ini: TCustomIniFile = nil;
  const Section: string = csDefComboBoxSection): Boolean;
{* 封装的输入对话框，内部允许回调设置放大等}

function CnWizInputBox(const ACaption, APrompt, ADefault: string;
   Ini: TCustomIniFile = nil; const Section: string = csDefComboBoxSection): string;
{* 封装的输入对话框，内部允许回调设置放大等}

function CnWizInputMultiLineQuery(const ACaption, APrompt: string;
  var Value: string): Boolean;
{* 封装的输入多行字符串的对话框，内部允许回调设置放大等}

function CnWizInputMultiLineBox(const ACaption, APrompt, ADefault: string): string;
{* 封装的输入多行字符串的对话框，内部允许回调设置放大等}

procedure CnWizAssert(Expr: Boolean; const Msg: string = '');
{* 封装 Assert 判断}

{$IFNDEF CNWIZARDS_MINIMUM}

function CnWizEncryptKey(const Key: string): string;
{* 封装的加密方法}

function CnWizDecryptKey(const Text: string): string;
{* 封装的解密方法}

{$ENDIF}

var
  CnLoadedIconCount: Integer = 0; // 暗中记录加载的 Icon 数量

{$IFNDEF DELPHI_OTA}
  // 几个模拟替换的变量
  CnStubRefMainForm: TCustomForm = nil;
  CnStubRefMainMenu: TMainMenu = nil;
  CnStubRefImageList: TCustomImageList = nil;
  CnStubRefActionList: TActionList = nil;
{$ENDIF}

implementation

uses
{$IFDEF DEBUG}
  CnDebug,
{$ENDIF}
{$IFDEF SUPPORT_FMX}
  CnFmxUtils,
{$ENDIF}
  Math, CnWizOptions, CnGraphUtils, CnWizMenuAction, CnWizIdeUtils, CnWizEditFiler
  {$IFDEF LAZARUS}, PackageIntf {$ENDIF}
  {$IFNDEF CNWIZARDS_MINIMUM}, CnWizHelp, CnLangMgr, CnLangStorage, CnHashLangStorage{$IFNDEF STAND_ALONE}
  , CnWizMultiLang, CnEditControlWrapper, CnIDEVersion
  {$IFDEF LAZARUS} , SynEdit {$ELSE}, CnWizScaler, CnWizDebuggerNotifier
  {$ENDIF} {$ENDIF} {$ENDIF}
  ;

const
  MAX_LINE_LENGTH = 2048;
  CNWIZARDDEFAULT_ICO = 'CnWizardDefault';

{$IFDEF LAZARUS}
  MAX_BOOKMARK_COUNT = 9;
{$ELSE}
  MAX_BOOKMARK_COUNT = 20; // 20 是因为 Toggle Var/Uses 曾经使用到了 19 和 20
{$ENDIF}

{$IFNDEF CNWIZARDS_MINIMUM}
  CN_SM4_KEY: TCnSM4Key = ($43, $6E, $50, $61, $63, $6B, $20, $41, $49, $20, $43, $72, $79, $70, $74, $21);
  CN_SM4_IV: TCnSM4Iv   = ($18, $40, $19, $21, $19, $31, $19, $37, $19, $45, $19, $49, $19, $53, $19, $78);
  CN_SM4_AD: AnsiString = 'CnPack';
{$ENDIF}

type
  TControlAccess = class(TControl);
  TGraphicHack = class(TGraphic);
{$IFDEF VCL_HOTKEY_NEWKEY}
  THotKeyAccess = class(THotKey);

  TCnHotKeyHook = class(TComponent)
  private
    FHotKey: THotKey;
    procedure HookKeyDown(Sender: TObject; var Key: Word;
      Shift: TShiftState);
  public
    constructor Create(AOwner: TComponent); override;
    destructor Destroy; override;

    property HotKey: THotKey read FHotKey;
  end;
{$ENDIF}

{$IFNDEF LAZARUS}

var
{$IFDEF COMPILER7_UP}
  OldRegisterNoIconProc: procedure(const ComponentClasses: array of TComponentClass) = nil;
{$ELSE}
  OldRegisterNoIconProc: procedure(ComponentClasses: array of TComponentClass) = nil;
{$ENDIF COMPILER7_UP}

{$IFDEF COMPILER7_UP}
procedure CnRegisterNoIconProc(const ComponentClasses: array of TComponentClass);
{$ELSE}
procedure CnRegisterNoIconProc(ComponentClasses: array of TComponentClass);
{$ENDIF COMPILER7_UP}
var
  I: Integer;
begin
  for I := Low(ComponentClasses) to High(ComponentClasses) do
  begin
    if CnNoIconList.IndexOf(ComponentClasses[I].ClassName) < 0 then
    begin
      CnNoIconList.Add(ComponentClasses[I].ClassName);
    end;
  end;

  if Assigned(OldRegisterNoIconProc) then
    OldRegisterNoIconProc(ComponentClasses);
end;

procedure AddNoIconToList(const ClassName: string);
var
  AClass: TPersistentClass;
begin
  AClass := GetClass(ClassName);
  if Assigned(AClass) then
    CnNoIconList.Add(AClass.ClassName);
end;

//==============================================================================
// 公共信息函数
//==============================================================================

{$IFDEF WIN64}

// 供 Pascal Script 使用的将整型值转换成 TObject 的函数
function CnIntToObject(AInt: Int64): TObject;
begin
  Result := TObject(AInt);
end;

// 供 Pascal Script 使用的将 TObject 转换成整型值的函数
function CnObjectToInt(AObject: TObject): Int64;
begin
  Result := Int64(AObject);
end;

{$ELSE}

// 供 Pascal Script 使用的将整型值转换成 TObject 的函数
// （因为 Pascal Script 不支持 TObject(0) 这种语法）
function CnIntToObject(AInt: Integer): TObject;
begin
  Result := TObject(AInt);
end;

// 供 Pascal Script 使用的将 TObject 转换成整型值的函数
function CnObjectToInt(AObject: TObject): Integer;
begin
  Result := Integer(AObject);
end;

{$ENDIF}

{$IFDEF WIN64}

// 供 Pascal Script 使用的将整型值转换成 Interface 的函数
function CnIntToInterface(AInt: Int64): IUnknown;
begin
  Result := IUnknown(AInt);
end;

// 供 Pascal Script 使用的将 Interface 转换成整型值的函数
function CnInterfaceToInt(Intf: IUnknown): Int64;
begin
  Result := Int64(Intf);
end;

{$ELSE}

// 供 Pascal Script 使用的将整型值转换成 Interface 的函数
function CnIntToInterface(AInt: Integer): IUnknown;
begin
  Result := IUnknown(AInt);
end;

// 供 Pascal Script 使用的将 Interface 转换成整型值的函数
function CnInterfaceToInt(Intf: IUnknown): Integer;
begin
  Result := Integer(Intf);
end;

{$ENDIF}

{$IFDEF WIN64}

// 供 Pascal Script 使用的从类名获取类信息并转换成整型值的函数
function CnGetClassFromClassName(const AClassName: string): Int64;
begin
  Result := Int64(GetClass(AClassName));
end;

// 供 Pascal Script 使用的从对象获取类信息并转换成整型值的函数
function CnGetClassFromObject(AObject: TObject): Int64;
begin
  Result := Int64(AObject.ClassType);
end;

// 供 Pascal Script 使用的从整型的类信息获取类名的函数
function CnGetClassNameFromClass(AClass: Int64): string;
begin
  Result := TClass(AClass).ClassName;
end;

// 供 Pascal Script 使用的从整型的类信息获取父类信息的函数
function CnGetClassParentFromClass(AClass: Int64): Int64;
begin
  Result := Int64(TClass(AClass).ClassParent);
end;

{$ELSE}

// 供 Pascal Script 使用的从类名获取类信息并转换成整型值的函数
function CnGetClassFromClassName(const AClassName: string): Integer;
begin
  Result := Integer(GetClass(AClassName));
end;

// 供 Pascal Script 使用的从对象获取类信息并转换成整型值的函数
function CnGetClassFromObject(AObject: TObject): Integer;
begin
  Result := Integer(AObject.ClassType);
end;

// 供 Pascal Script 使用的从整型的类信息获取类名的函数
function CnGetClassNameFromClass(AClass: Integer): string;
begin
  Result := TClass(AClass).ClassName;
end;

// 供 Pascal Script 使用的从整型的类信息获取父类信息的函数
function CnGetClassParentFromClass(AClass: Integer): Integer;
begin
  Result := Integer(TClass(AClass).ClassParent);
end;

{$ENDIF}

{$ENDIF}

{$IFNDEF CNWIZARDS_MINIMUM}

function CnWizEncryptKey(const Key: string): string;
var
  K, Iv, AD: TBytes;
begin
  if Key = '' then
  begin
    Result := '';
    Exit;
  end;

  SetLength(K, SizeOf(CN_SM4_KEY));
  Move(CN_SM4_KEY[0], K[0], SizeOf(CN_SM4_KEY));

  SetLength(Iv, SizeOf(CN_SM4_IV));
  Move(CN_SM4_IV[0], Iv[0], SizeOf(CN_SM4_IV));

  SetLength(AD, Length(CN_SM4_AD));
  Move(CN_SM4_AD[1], AD[0], Length(AD));

  Result := SM4GCMEncryptToHex(K, Iv, AD, AnsiToBytes(Key));
end;

function CnWizDecryptKey(const Text: string): string;
var
  K, Iv, AD, Res: TBytes;
begin
  if Text = '' then
  begin
    Result := '';
    Exit;
  end;

  SetLength(K, SizeOf(CN_SM4_KEY));
  Move(CN_SM4_KEY[0], K[0], SizeOf(CN_SM4_KEY));

  SetLength(Iv, SizeOf(CN_SM4_IV));
  Move(CN_SM4_IV[0], Iv[0], SizeOf(CN_SM4_IV));

  SetLength(AD, Length(CN_SM4_AD));
  Move(CN_SM4_AD[1], AD[0], Length(AD));

  Res := SM4GCMDecryptFromHex(K, Iv, AD, Text);
  Result := BytesToString(Res);
end;

{$ENDIF}

var
  FResInited: Boolean;
  HResModule: HMODULE;

// 加载资源 DLL 文件
function LoadResDll: Boolean;
begin
  if not FResInited then
  begin
    HResModule := LoadLibrary(PChar(WizOptions.DllPath + SCnWizResDllName));
{$IFDEF DEBUG}
    CnDebugger.LogInteger(HResModule, 'HResModule');
{$ENDIF}
    FResInited := True;
  end;
  Result := HResModule <> 0;
end;

// 释放资源 DLL 文件
procedure FreeResDll;
begin
  if HResModule <> 0 then
    FreeLibrary(HResModule);
  FResInited := False;
end;

// 从资源或文件中装载图标
function CnWizLoadIcon(AIcon: TIcon; ASmallIcon: TIcon; const ResName: string;
  UseDefault: Boolean; IgnoreDisabled: Boolean): Boolean;
var
  FileName: string;
  AHandle: HICON;

  procedure AfterIconLoad;
  begin
    if Assigned(CnLoadIconProc) then
      CnLoadIconProc(AIcon, ASmallIcon, ResName);
  end;

  // 专门只加载 16x16 小图标
  procedure LoadAndCheckSmallIcon;
  begin
    // 指定小尺寸再加载图标
    if ASmallIcon <> nil then
    begin
      ASmallIcon.Height := 16;
      ASmallIcon.Width := 16;
      ASmallIcon.LoadFromFile(FileName);

      // 如果加载到的图标尺寸不是 16x16 则清除
      if ASmallIcon.Handle <> 0 then
        if (ASmallIcon.Height <> 16) or (ASmallIcon.Width <> 16) then
          ASmallIcon.Handle := 0;
    end;
  end;

begin
  Result := False;
  if WizOptions = nil then
    Exit;

  if WizOptions.DisableIcons and not IgnoreDisabled then // 参数可强制忽略 WizOptions.DisableIcons
    Exit;

  // 从文件中装载
  try
    if SameFileName(_CnExtractFileName(ResName), ResName) then
      FileName := WizOptions.IconPath + ResName + SCnIcoFileExt
    else
      FileName := ResName;

    if FileExists(FileName) then
    begin
      if AIcon <> nil then
      begin
        AIcon.LoadFromFile(FileName); // AIcon 使用正常的 32 * 32 尺寸
        if not AIcon.Empty then
        begin
          Result := True;
          Inc(CnLoadedIconCount);

          LoadAndCheckSmallIcon;
          AfterIconLoad;
          Exit;
        end;
      end
      else
      begin
        Result := True;
        Inc(CnLoadedIconCount);

        LoadAndCheckSmallIcon;
        AfterIconLoad;
        Exit;
      end;
    end;
  except
    ;
  end;

  // 从资源中装载
  if LoadResDll then
  begin
    if AIcon <> nil then
    begin
      // 先装载最匹配尺寸 32 * 32
      AHandle := LoadImage(HResModule, PChar(UpperCase(ResName)), IMAGE_ICON, 32, 32, 0);
      if AHandle <> 0 then
      begin
        AIcon.Handle := AHandle;
        Inc(CnLoadedIconCount);
        Result := True;

        // 再指定小尺寸加载
        if ASmallIcon <> nil then
        begin
          AHandle := LoadImage(HResModule, PChar(UpperCase(ResName)), IMAGE_ICON, 16, 16, 0);
          if AHandle <> 0 then
          begin
            ASmallIcon.Handle := AHandle;
            Inc(CnLoadedIconCount);
          end;
        end;

        AfterIconLoad;
        Exit;
      end;
    end
    else if ASmallIcon <> nil then // 只装载小尺寸的，对于只有 32x32 的图标文件来说可能不成功
    begin
      AHandle := LoadImage(HResModule, PChar(UpperCase(ResName)), IMAGE_ICON, 16, 16, 0);
      if AHandle <> 0 then
      begin
        ASmallIcon.Handle := AHandle;
        Result := True;

        Inc(CnLoadedIconCount);
        AfterIconLoad;
        Exit;
      end;
    end;
  end;

  // 以上未加载成功才到这里
  if UseDefault then
  begin
    FileName := WizOptions.IconPath + CNWIZARDDEFAULT_ICO + SCnIcoFileExt;
    if FileExists(FileName) then // 找默认的 ico 文件
    begin
      if AIcon <> nil then
      begin
        AIcon.LoadFromFile(FileName);
        if not AIcon.Empty then
        begin
          Result := True;
          Inc(CnLoadedIconCount);

          // 指定小尺寸再加载图标
          if ASmallIcon <> nil then
          begin
            ASmallIcon.Height := 16;
            ASmallIcon.Width := 16;
            ASmallIcon.LoadFromFile(FileName);
            Inc(CnLoadedIconCount);
          end;
          Exit;
        end;
      end
      else if ASmallIcon <> nil then
      begin
        ASmallIcon.Height := 16;
        ASmallIcon.Width := 16;
        ASmallIcon.LoadFromFile(FileName);
        Result := True;

        Inc(CnLoadedIconCount);
        Exit;
      end;
    end;
  end;

  if UseDefault then // 再找默认图标资源
  begin
    if AIcon <> nil then
    begin
      AHandle := LoadImage(HResModule, PChar(UpperCase(CNWIZARDDEFAULT_ICO)), IMAGE_ICON, 0, 0, 0);
      if AHandle <> 0 then
      begin
        AIcon.Handle := AHandle;
        Inc(CnLoadedIconCount);
        Result := True;

        // 再指定小尺寸加载
        if ASmallIcon <> nil then
        begin
          AHandle := LoadImage(HResModule, PChar(UpperCase(CNWIZARDDEFAULT_ICO)), IMAGE_ICON, 16, 16, 0);
          if AHandle <> 0 then
          begin
            ASmallIcon.Handle := AHandle;
            Inc(CnLoadedIconCount);
          end;
        end;

        Exit;
      end;
    end
    else if ASmallIcon <> nil then
    begin
      AHandle := LoadImage(HResModule, PChar(UpperCase(CNWIZARDDEFAULT_ICO)), IMAGE_ICON, 16, 16, 0);
      if AHandle <> 0 then
      begin
        ASmallIcon.Handle := AHandle;
        Result := True;

        Inc(CnLoadedIconCount);
        Exit;
      end;
    end;
  end;
end;

// 从资源或文件中装载位图
function CnWizLoadBitmap(ABitmap: TBitmap; const ResName: string): Boolean;
var
  FileName: string;
begin
  Result := False;
  // if WizOptions.DisableIcons then // Bitmap 较少，不省略
  //   Exit;

  // 从文件中装载
  try
    if SameFileName(_CnExtractFileName(ResName), ResName) then
      FileName := WizOptions.IconPath + ResName + SCnBmpFileExt
    else
      FileName := ResName;
    if FileExists(FileName) then
    begin
      ABitmap.LoadFromFile(FileName);
      if not ABitmap.Empty then
      begin
        Result := True;
        Exit;
      end;
    end;
  except
    ;
  end;

  // 从资源中装载
  if LoadResDll then
  begin
    ABitmap.LoadFromResourceName(HResModule, UpperCase(ResName));
    Result := not ABitmap.Empty;
  end;
end;

// 增加图标到 ImageList 中，可使用平滑拉伸处理
function AddIconToImageList(AIcon: TIcon; ImageList: TCustomImageList;
  Stretch: Boolean): Integer;
const
  MaskColor = clBtnFace;
var
  SrcBmp, DstBmp: TBitmap;
  PSrc1, PSrc2, PDst: PRGBArray;
  X, Y: Integer;
begin
  Assert(Assigned(AIcon));
  Assert(Assigned(ImageList));

{$IFDEF DEBUG}
  if not AIcon.Empty then
    CnDebugger.LogFmt('AddIcon %dx%d To ImageList %dx%d', [AIcon.Width, AIcon.Height,
      ImageList.Width, ImageList.Height]);
{$ENDIF}

  if (ImageList.Width = 16) and (ImageList.Height = 16) and not AIcon.Empty and
    (AIcon.Width = 32) and (AIcon.Height = 32) then
  begin
    if Stretch then // ImageList 尺寸比图标大，指定拉伸的情况下，使用平滑处理
    begin
      SrcBmp := nil;
      DstBmp := nil;
      try
        SrcBmp := CreateEmptyBmp24(32, 32, MaskColor);
        DstBmp := CreateEmptyBmp24(16, 16, MaskColor);
        SrcBmp.Canvas.Draw(0, 0, AIcon);
        for Y := 0 to DstBmp.Height - 1 do
        begin
          PSrc1 := SrcBmp.ScanLine[Y * 2];
          PSrc2 := SrcBmp.ScanLine[Y * 2 + 1];
          PDst := DstBmp.ScanLine[Y];
          for X := 0 to DstBmp.Width - 1 do
          begin
            PDst^[X].b := (PSrc1^[X * 2].b + PSrc1^[X * 2 + 1].b + PSrc2^[X * 2].b
              + PSrc2^[X * 2 + 1].b) shr 2;
            PDst^[X].g := (PSrc1^[X * 2].g + PSrc1^[X * 2 + 1].g + PSrc2^[X * 2].g
              + PSrc2^[X * 2 + 1].g) shr 2;
            PDst^[X].r := (PSrc1^[X * 2].r + PSrc1^[X * 2 + 1].r + PSrc2^[X * 2].r
              + PSrc2^[X * 2 + 1].r) shr 2;
          end;
        end;
        Result := ImageList.AddMasked(DstBmp, MaskColor);
      finally
        if Assigned(SrcBmp) then FreeAndNil(SrcBmp);
        if Assigned(DstBmp) then FreeAndNil(DstBmp);
      end;
    end
    else
    begin
      // 指定不拉伸的情况下，把 32*32 图标的左上角 16*16 部分绘制来加入
      DstBmp := nil;
      try
        DstBmp := CreateEmptyBmp24(16, 16, MaskColor);
        DstBmp.Canvas.Draw(0, 0, AIcon);
        Result := ImageList.AddMasked(DstBmp, MaskColor);
      finally
        DstBmp.Free;
      end;
    end;
  end
  else if not AIcon.Empty then
  begin
{$IFDEF FPC}
    DstBmp := nil;
    try
      DstBmp := CreateEmptyBmp24(16, 16, MaskColor);
      DstBmp.Canvas.Draw(0, 0, AIcon);
      Result := ImageList.AddMasked(DstBmp, MaskColor);
    finally
      DstBmp.Free;
    end;
{$ELSE}
    Result := ImageList.AddIcon(AIcon);
{$ENDIF}
  end
  else
    Result := -1;
end;

{$IFDEF IDE_SUPPORT_HDPI}
{$IFDEF DELPHI_OTA}

procedure CopyImageListToVirtual(SrcImageList: TCustomImageList;
  DstVirtual: TVirtualImageList; const ANamePrefix: string; Disabled: Boolean);
var
  I, C1, C2: Integer;
  Ico: TIcon;
  Mem: TMemoryStream;
  Collection: TImageCollection;
begin
  if (SrcImageList = nil) or (DstVirtual = nil) or
    (DstVirtual.ImageCollection = nil) then
    Exit;

  if DstVirtual.ImageCollection is TImageCollection then
    Collection := DstVirtual.ImageCollection as TImageCollection
  else
    Exit;

  C1 := Collection.Count;
  Mem := TMemoryStream.Create;
  try
    for I := 0 to SrcImageList.Count - 1 do
    begin
      Ico := TIcon.Create;
      try
        SrcImageList.GetIcon(I, Ico);
        Mem.Clear;
        Ico.SaveToStream(Mem);
      finally
        Ico.Free;
      end;
      Collection.Add(ANamePrefix + IntToStr(I), Mem);
    end;
  finally
    Mem.Free;
  end;
  C2 := Collection.Count;

  DstVirtual.Add('', C1, C2 - 1, Disabled);
end;

function AddGraphicToVirtualImageList(Graphic: TGraphic; DstVirtual: TVirtualImageList;
  const ANamePrefix: string; Disabled: Boolean): Integer;
var
  C: Integer;
  R: TRect;
  Bmp: TBitmap;
  Mem: TMemoryStream;
  Collection: TImageCollection;
begin
  Result := -1;
  if (Graphic = nil) or (DstVirtual = nil) then
    Exit;

  if DstVirtual.ImageCollection is TImageCollection then
    Collection := DstVirtual.ImageCollection as TImageCollection
  else
    Exit;

  C := Collection.Count;
  Mem := TMemoryStream.Create;
  try
    if Graphic is TIcon then // 是 Icon 则直接存避免丢失透明度
    begin
      Mem.Clear;
      (Graphic as TIcon).SaveToStream(Mem);
    end
    else if Graphic is TBitmap then
    begin
      Mem.Clear;
      (Graphic as TBitmap).SaveToStream(Mem);
    end
    else
    begin
      Bmp := TBitmap.Create;
      try
        Bmp.PixelFormat := pf32bit;
        Bmp.AlphaFormat := afIgnored;
        Bmp.Width := Graphic.Width;
        Bmp.Height := Graphic.Height;
        R := Rect(0, 0, Bmp.Width, Bmp.Height);
        TGraphicHack(Graphic).Draw(Bmp.Canvas, R);

        Mem.Clear;
        Bmp.SaveToStream(Mem);
      finally
        Bmp.Free;
      end;
    end;
    Collection.Add(ANamePrefix + IntToStr(C), Mem);
  finally
    Mem.Free;
  end;

  DstVirtual.Add('', C, C, Disabled);
  Result := DstVirtual.Count - 1;
end;

procedure CopyVirtualImageList(SrcVirtual, DstVirtual: TVirtualImageList;
  Disabled: Boolean);
begin
  if (SrcVirtual = nil) or (DstVirtual = nil) then
    Exit;

  if SrcVirtual.ImageCollection = nil then
    Exit;

  // 如果目标没有，则共用源的
  if DstVirtual.ImageCollection = nil then
    DstVirtual.ImageCollection := SrcVirtual.ImageCollection;

  // 如果目标有且不同于源，则复制
  if SrcVirtual.ImageCollection <> DstVirtual.ImageCollection then
    DstVirtual.ImageCollection.Assign(SrcVirtual.ImageCollection);

  // 再复制内容，内部引用全 Assign 完成
  DstVirtual.Images := SrcVirtual.Images;
end;

{$ENDIF}
{$ENDIF}

// 创建一个 Disabled 的位图，返回对象需要调用方释放
function CreateDisabledBitmap(Glyph: TBitmap): TBitmap;
const
  ROP_DSPDxax = $00E20746;
var
  MonoBmp: TBitmap;
  Col: TColor;
  tr, tg, tb: Byte;
  P, P1, P2, P3: PRGBArray;
  R: PRGBColor;
  C: array[0..3] of PRGBColor;
  x, y, I: Integer;
  IsEdge: Boolean;
begin
  Result := TBitmap.Create;
  if Assigned(Glyph) then
  begin
    Glyph.PixelFormat := pf24bit;
    Result.Assign(Glyph);
    Result.PixelFormat := pf24bit;
    Result.Canvas.Brush.Color := Glyph.TransparentColor;
    Result.Canvas.FillRect(Rect(0, 0, Result.Width, Result.Height));

    Col := ColorToRGB(Glyph.TransparentColor);
    tr := GetRValue(Col);
    tg := GetGValue(Col);
    tb := GetBValue(Col);
    for y := 0 to Result.Height - 1 do
    begin
      P := Result.ScanLine[y];
      P1 := Glyph.ScanLine[Max(y - 1, 0)];
      P2 := Glyph.ScanLine[y];
      P3 := Glyph.ScanLine[Min(y + 1, Result.Height - 1)];
      for x := 0 to Result.Width - 1 do
      begin
        R := @P2^[x];
        if (R^.r <> tr) or (R^.g <> tg) or (R^.b <> tb) then
        begin
          IsEdge := (R^.r + R^.g + R^.b) < 3 * $80;
          if not IsEdge then
          begin
            C[0] := @P1^[x];
            C[1] := @P3^[x];
            C[2] := @P2^[Max(x - 1, 0)];
            C[3] := @P2^[Min(x + 1, Result.Width - 1)];
            for I := 0 to 3 do
              if (C[I]^.r = tr) and (C[I]^.g = tg) and (C[I]^.b = tb) then
              begin
                IsEdge := True;
                Break;
              end;
          end;

          if IsEdge then
          begin
            R := @P^[x];
            R^.b := 0;
            R^.g := 0;
            R^.r := 0;
          end
        end;
      end;
    end;

    MonoBmp := TBitmap.Create;
    try
      with MonoBmp do
      begin
        Assign(Result);
        HandleType := bmDDB;
        Canvas.Brush.Color := clBlack;
        Width := Result.Width;
        if Monochrome then
        begin
          Canvas.Font.Color := clWhite;
          Monochrome := False;
          Canvas.Brush.Color := clWhite;
        end;
        Monochrome := True;
      end;
      with Result.Canvas do
      begin
        Brush.Color := clBtnFace;
        FillRect(Rect(0, 0, Result.Width, Result.Height));
        Brush.Color := clBtnHighlight;
        SetTextColor(Handle, clBlack);
        SetBkColor(Handle, clWhite);
        BitBlt(Handle, 1, 1, Result.Width, Result.Height,
          MonoBmp.Canvas.Handle, 0, 0, ROP_DSPDxax);
        Brush.Color := clBtnShadow;
        SetTextColor(Handle, clBlack);
        SetBkColor(Handle, clWhite);
        BitBlt(Handle, 0, 0, Result.Width, Result.Height,
          MonoBmp.Canvas.Handle, 0, 0, ROP_DSPDxax);
      end;
    finally
      MonoBmp.Free;
    end;
  end;
end;

// Delphi 的按钮在 Disabled 状态时，显示的图像很难看，该函数通过在原位图的基础上
// 创建一个新的灰度位图来解决这一问题，调整完成后 Glyph 宽度变为高度的两倍，需要
// 设置 Button.NumGlyphs := 2
procedure AdjustButtonGlyph(Glyph: TBitmap);
var
  Bmp, Bmp2: TBitmap;
begin
  if Assigned(Glyph) then
  begin
    Bmp := CreateDisabledBitmap(Glyph);
    try
      Bmp2 := TBitmap.Create;
      try
        Bmp2.Assign(Glyph);
        Glyph.Width := Glyph.Width * 2;
        Glyph.Canvas.Brush.Color := Glyph.TransparentColor;
        Glyph.Canvas.FillRect(Rect(0, 0, Glyph.Width, Glyph.Height));
        Glyph.Canvas.Draw(0, 0, Bmp2);
        Glyph.Canvas.Draw(Bmp.Width, 0, Bmp);
      finally
        Bmp2.Free;
      end;
    finally
      Bmp.Free;
    end;
  end;
end;

// 文件名相同
function SameFileName(const S1, S2: string): Boolean;
begin
  Result := (CompareText(S1, S2) = 0);
end;

// 压缩字符串中间的空白字符
function CompressWhiteSpace(const Str: string): string;
var
  I: Integer;
  Len: Integer;
  NextResultChar: Integer;
  CheckChar: Char;
  NextChar: Char;
begin
  Len := Length(Str);
  NextResultChar := 1;
  SetLength(Result, Len);

  for I := 1 to Len do
  begin
    CheckChar := Str[I];
    NextChar := Str[I + 1];
    case CheckChar of
      #9, #10, #13, #32:
        begin
          if CharInSet(NextChar, [#0, #9, #10, #13, #32]) or (NextResultChar = 1) then
            Continue
          else
          begin
            Result[NextResultChar] := #32;
            Inc(NextResultChar);
          end;
        end;
      else
        begin
          Result[NextResultChar] := Str[I];
          Inc(NextResultChar);
        end;
    end;
  end;
  if Len = 0 then
    Exit;
  SetLength(Result, NextResultChar - 1);
end;

// 显示指定主题的帮助内容
procedure ShowHelp(const Topic: string);
begin
{$IFNDEF CNWIZARDS_MINIMUM}
  if not CnWizHelp.ShowHelp(Topic) then
    ErrorDlg(SCnNoHelpofThisLang);
{$ENDIF}
end;

// 窗体居中
procedure CenterForm(const Form: TCustomForm);
var
  Rect: TRect;
begin
  if Form = nil then
    Exit;

  SystemParametersInfo(SPI_GETWORKAREA, 0, @Rect, 0);

  with Form do
  begin
    SetBounds((Rect.Right - Rect.Left - Width) div 2,
      (Rect.Bottom - Rect.Top - Height) div 2, Width, Height);
  end;
end;

// 保证窗体可见
procedure EnsureFormVisible(const Form: TCustomForm);
var
  Rect: TRect;
begin
  Rect.Top := 0;
  Rect.Left := 0;
  Rect.Right := Screen.Width;
  Rect.Bottom := Screen.Height;
  SystemParametersInfo(SPI_GETWORKAREA, 0, @Rect, 0);
  if (Form.Left + Form.Width > Rect.Right) then
    Form.Left := Form.Left - ((Form.Left + Form.Width) - Rect.Right);
  if (Form.Top + Form.Height > Rect.Bottom) then
    Form.Top := Form.Top - ((Form.Top + Form.Height) - Rect.Bottom);
  if Form.Left < 0 then
    Form.Left := 0;
  if Form.Top < 0 then
    Form.Top := 0;
end;

// 删除标题中热键信息
function GetCaptionOrgStr(const Caption: string): string;
var
  I, L: Integer;
begin
  Result := Caption;
  for I := Length(Result) downto 1 do
  begin
    if Result[I] = '.' then
      Delete(Result, I, 1);
  end;

  L := Length(Result);
  if L > 4 then
  begin
    if CharInSet(Result[L - 3], ['(', '[']) and (Result[L - 2] = '&') and
      CharInSet(Result[L], [')', ']']) then
      Delete(Result, L - 3, 4);
  end;

  Result := StringReplace(Result, '&', '', [rfReplaceAll]);
end;

//取得 IDE 主 ImageList
function GetIDEImageList: TCustomImageList;
{$IFDEF DELPHI_OTA}
var
  Svcs40: INTAServices40;
{$ENDIF}
begin
{$IFDEF STAND_ALONE}
  Result := CnStubRefImageList;
{$ELSE}
{$IFDEF LAZARUS}
  Result := GetIDEMainMenu.Images;
{$ELSE}
  QuerySvcs(BorlandIDEServices, INTAServices40, Svcs40);
  Result := Svcs40.ImageList;
{$ENDIF}
{$ENDIF}
end;

{$IFDEF IDE_SUPPORT_HDPI}
{$IFDEF DELPHI_OTA}

// 取得 IDE 主 ImageList 且是 VirtualImageList 时对应的 ImageCollection
function GetIDEImagecollection: TCustomImageCollection;
var
  IL: TCustomImageList;
begin
  IL := GetIDEImageList;
  if (IL <> nil) and (IL is TVirtualImageList) then
    Result := (IL as TVirtualImageList).ImageCollection
  else
    Result := nil;
end;

{$ENDIF}
{$ENDIF}

// 保存 IDE ImageList 中的图像到指定目录下}
procedure SaveIDEImageListToPath(ImgList: TCustomImageList; const Path: string);
var
  Bmp: TBitmap;
  I: Integer;
begin
  if (ImgList = nil) or not DirectoryExists(Path) then
    Exit;

  Bmp := TBitmap.Create;
  Bmp.PixelFormat := pf24bit;
  Bmp.Width := ImgList.Width;
  Bmp.Height := ImgList.Height;
  try
    for I := 0 to ImgList.Count - 1 do
    begin
      Bmp.Canvas.Brush.Color := clFuchsia;
      Bmp.Canvas.FillRect(Rect(0, 0, Bmp.Width, Bmp.Height));
      ImgList.GetBitmap(I, Bmp);
      Bmp.SaveToFile(MakePath(Path) + IntToStrEx(I, 3) + '.bmp');
    end;
  finally
    Bmp.Free;
  end;
end;

// 保存菜单名称列表到文件
procedure SaveMenuNamesToFile(AMenu: TMenuItem; const FileName: string);
var
  I: Integer;
  List: TStrings;
begin
  List := TStringList.Create;
  try
    for I := 0 to AMenu.Count - 1 do
      List.Add(AMenu.Items[I].Name + ' | ' + AMenu.Items[I].Caption);
    List.SaveToFile(FileName);
  finally
    List.Free;
  end;
end;

// 取得 IDE 主菜单
function GetIDEMainMenu: TMainMenu;
{$IFNDEF STAND_ALONE}
var
{$IFDEF LAZARUS}
  I: Integer;
  F: TCustomForm;
{$ENDIF}
{$IFDEF DELPHI_OTA}
  Svcs40: INTAServices40;
{$ENDIF}
{$ENDIF}
begin
{$IFDEF STAND_ALONE}
  Result := CnStubRefMainMenu;
{$ELSE}
{$IFDEF LAZARUS}
  F := GetIDEMainForm;
  for I := 0 to F.ComponentCount - 1 do
  begin
    if F.Components[I] is TMainMenu then
    begin
      Result := F.Components[I] as TMainMenu;
      Exit;
    end;
  end;
{$ENDIF}
{$IFDEF DELPHI_OTA}
  QuerySvcs(BorlandIDEServices, INTAServices40, Svcs40);
  Result := Svcs40.MainMenu;
{$ENDIF}
{$ENDIF}
end;

// 取得 IDE 主菜单下的 Tools 菜单
function GetIDEToolsMenu: TMenuItem;
var
  MainMenu: TMainMenu;
  I: Integer;
begin
  MainMenu := GetIDEMainMenu; // IDE 主菜单
  if MainMenu <> nil then
  begin
{$IFDEF LAZARUS}
    Result := MainMenu.Items.Items[8]; // Lazarus 下写死这个
    Exit;
{$ELSE}
    for I := 0 to MainMenu.Items.Count - 1 do
    begin
      if AnsiCompareText(SToolsMenuName, MainMenu.Items[I].Name) = 0 then
      begin
        Result := MainMenu.Items[I];
        Exit;
      end;
    end;
{$ENDIF}
  end;
  Result := nil;
end;

// 取得 IDE 根目录
function GetIdeRootDirectory: string;
begin
  Result := _CnExtractFilePath(_CnExtractFileDir(Application.ExeName));
end;

// 取得 IDE 主 ActionList
function GetIDEActionList: TCustomActionList;
{$IFDEF DELPHI_OTA}
var
  Svcs40: INTAServices40;
{$ENDIF}
begin
{$IFDEF STAND_ALONE}
  Result := CnStubRefActionList;
{$ENDIF}
{$IFDEF LAZARUS}
  // Lazarus 的 IDE 未提供全局 ActionList（命令体系为 TIDECommand），
  // 此处只能返回 nil，调用方需自行判空
  Result := nil;
{$ENDIF}
{$IFDEF DELPHI_OTA}
  QuerySvcs(BorlandIDEServices, INTAServices40, Svcs40);
  Result := Svcs40.ActionList;
{$ENDIF}
end;

// 取得 IDE 主 ActionList 中指定名称的 Action
function GetIDEActionFromName(const AName: string): TCustomAction;
var
  I: Integer;
  ActionList: TCustomActionList;
begin
  Result := nil;
  ActionList := GetIDEActionList;
  if ActionList <> nil then
  begin
    for I := 0 to ActionList.ActionCount - 1 do
    begin
      if ActionList.Actions[I] is TCustomAction then
      begin
        if TCustomAction(ActionList.Actions[I]).Name = AName then
        begin
          Result := TCustomAction(ActionList.Actions[I]);
          Exit;
        end;
      end;
    end;
  end;
end;

// 取得 IDE 主 ActionList 中指定快捷键的 Action
function GetIDEActionFromShortCut(ShortCut: TShortCut): TCustomAction;
var
  I: Integer;
  ActionList: TCustomActionList;
begin
  Result := nil;
  ActionList := GetIDEActionList;
  if ActionList <> nil then
  begin
    for I := 0 to ActionList.ActionCount - 1 do
    begin
      if ActionList.Actions[I] is TCustomAction then
      begin
        if TCustomAction(ActionList.Actions[I]).ShortCut = ShortCut then
        begin
          Result := TCustomAction(ActionList.Actions[I]);
          Exit;
        end;
      end;
    end;
  end;
end;

// 保存 IDE ActionList 中的内容到指定文件
procedure SaveIDEActionListToFile(const FileName: string);
var
  ActionList: TCustomActionList;
  I: Integer;
  List: TStrings;
begin
  ActionList := GetIDEActionList;
  if ActionList = nil then
    Exit;

  List := TStringList.Create;
  try
    for I := 0 to ActionList.ActionCount - 1 do
    begin
      if ActionList.Actions[I] is TCustomAction then
        with ActionList.Actions[I] as TCustomAction do
          List.Add(Name + ' | ' + Caption)
      else
        List.Add(ActionList.Actions[I].Name);
    end;
    List.SaveToFile(FileName);
  finally
    List.Free;
  end;
end;

// 根据 IDE Action 名，返回对象
function FindIDEAction(const ActionName: string): TContainedAction;
var
  ActionList: TCustomActionList;
  I: Integer;
begin
  if ActionName = '' then
  begin
    Result := nil;
    Exit;
  end;

  ActionList := GetIDEActionList;
  if ActionList <> nil then
  begin
    for I := 0 to ActionList.ActionCount - 1 do
    begin
      if SameText(ActionList.Actions[I].Name, ActionName) then
      begin
        Result := ActionList.Actions[I];
        Exit;
      end;
    end;
  end;
  Result := nil;
{$IFDEF DEBUG}
  CnDebugger.LogMsgError('FindIDEAction can NOT find ' + ActionName);
{$ENDIF}
end;

// 根据快捷键返回 IDE 对应的 Action 对象，可能有多个
procedure FindIDEActionByShortCut(AShortCut: TShortCut; Actions: TObjectList);
var
  ActionList: TCustomActionList;
  I: Integer;
begin
  if AShortCut = 0 then
    Exit;

  ActionList := GetIDEActionList;
  if ActionList = nil then
    Exit;

  Actions.Clear;
  for I := 0 to ActionList.ActionCount - 1 do
  begin
    if (ActionList.Actions[I] is TCustomAction) and
      ((ActionList.Actions[I] as TCustomAction).ShortCut = AShortCut) then
      Actions.Add(ActionList.Actions[I]);
  end;
end;

// 静默查询快捷键是否被其它 IDE Action 或 CnWizards 快捷键占用，不弹任何提示
function FindShortCutConflict(AShortCut: TShortCut; OriginalAction: TCustomAction;
  var AConflict: TCnShortCutConflict): Boolean;
var
  Actions: TObjectList;
  Idx: Integer;
  WS: TCnWizShortCut;
begin
  Result := False;
  AConflict.OwnerKind := scoIDEAction;
  AConflict.OwnerName := '';
  AConflict.ItemIndex := -1;
  AConflict.OwnerAction := nil;
  AConflict.OwnerShortCut := nil;

  if AShortCut = 0 then  // 0 表示无快捷键，不判断，统统返回不冲突
    Exit;

  Actions := TObjectList.Create(False);
  try
    FindIDEActionByShortCut(AShortCut, Actions);
    Actions.Remove(OriginalAction); // 删除自身

    if Actions.Count > 0 then // 有不同于自己的目标 Action
    begin
      Result := True;
      AConflict.OwnerAction := TCustomAction(Actions[0]);
      AConflict.OwnerName := AConflict.OwnerAction.Caption;
      if AConflict.OwnerName = '' then
        AConflict.OwnerName := AConflict.OwnerAction.Name;
      // CnWizards 的专家 Action 也注册在 IDE 的主 ActionList 中，
      // 若命中的是自己人，应归类为 CnWizards 冲突而非 IDE 命令冲突
      if AConflict.OwnerAction is TCnWizAction then
        AConflict.OwnerKind := scoWizShortCut
      else
        AConflict.OwnerKind := scoIDEAction;
      Exit;
    end;

    // 目标 Action 不存在，再去快捷键管理器里查单纯的 ShortCuts
    Idx := WizShortCutMgr.IndexOfShortCut(AShortCut);
    if Idx >= 0 then
    begin
      WS := WizShortCutMgr.ShortCuts[Idx];
      if WS.Action <> OriginalAction then // 有但属于该 Action 也不算
      begin
        Result := True;
        AConflict.OwnerKind := scoWizShortCut;
        AConflict.OwnerShortCut := WS;
        if WS.Action <> nil then
          AConflict.OwnerAction := WS.Action;
        AConflict.OwnerName := WS.MenuName;
        if AConflict.OwnerName = '' then
          AConflict.OwnerName := WS.Name;
      end;
    end;
  finally
    Actions.Free;
  end;

  // 占用者名称统一去除热键标记（&Q 之类），保持显示一致
  if Result then
    AConflict.OwnerName := StripHotkey(AConflict.OwnerName);
end;

// 判断快捷键是否和现有 Action 冲突，有冲突则弹框询问，返回无冲突、有冲突但用户同意、有冲突用户停止
function CheckQueryShortCutDuplicated(AShortCut: TShortCut;
  OriginalAction: TCustomAction): TShortCutDuplicated;
const
  SCN_ACTION = 'Action: ';
  SCN_MENU = 'Menu: ';
var
  Conflict: TCnShortCutConflict;
  S: string;
begin
  Result := sdNoDuplicated;
  if AShortCut = 0 then  // 0 表示无快捷键，不判断，统统返回不重复
    Exit;

  if not FindShortCutConflict(AShortCut, OriginalAction, Conflict) then
    Exit;

  S := Conflict.OwnerName;
  if S <> '' then
  begin
    if Conflict.OwnerKind = scoIDEAction then
      S := SCN_ACTION + S
    else
      S := SCN_MENU + S;
  end;

  if S = '' then
    S := SCnNoName;

  if QueryDlg(Format(SCnShortCutUsingByActionQuery, [ShortCutToText(AShortCut), S])) then
    Result := sdDuplicatedIgnore
  else
    Result := sdDuplicatedStop;
end;

// 根据 IDE Action 名，执行它
function ExecuteIDEAction(const ActionName: string): Boolean;
var
  Action: TContainedAction;
begin
  Action := FindIDEAction(ActionName);
  if Assigned(Action) then
    Result := Action.Execute
  else
  begin
    Result := False;
{$IFDEF DEBUG}
    CnDebugger.LogMsgError('ExecuteIDEAction can NOT Find ' + ActionName);
{$ENDIF}
  end;
end;

{$IFDEF DELPHI_OTA}

// 将 $(DELPHI) 这样的符号替换为 Delphi 所在路径
function ReplaceToActualPath(const Path: string; Project: IOTAProject): string;
{$IFDEF COMPILER6_UP}
var
  Vars: TStringList;
  I: Integer;
{$IFDEF DELPHI2011_UP}
  BC: IOTAProjectOptionsConfigurations;
{$ENDIF}
begin
  Result := Path;
  Vars := TStringList.Create;
  try
    GetEnvironmentVars(Vars, True);
    for I := 0 to Vars.Count - 1 do
    begin
{$IFDEF DELPHIXE6_UP}
      // There's a $(Platform) values '' in XE6, will make Platform Empty.
      if Trim(Vars.Values[Vars.Names[I]]) = '' then
        Continue;
{$ENDIF}
      Result := StringReplace(Result, '$(' + Vars.Names[I] + ')',
        Vars.Values[Vars.Names[I]], [rfReplaceAll, rfIgnoreCase]);
    end;

{$IFDEF DELPHI2011_UP}
    BC := CnOtaGetActiveProjectOptionsConfigurations(Project);
    if BC <> nil then
    begin
      if BC.GetActiveConfiguration <> nil then
      begin
        Result := StringReplace(Result, '$(Config)',
          BC.GetActiveConfiguration.GetName, [rfReplaceAll, rfIgnoreCase]);
  {$IFDEF DELPHI2012_UP}
        if BC.GetActiveConfiguration.GetPlatform <> '' then
        begin
          Result := StringReplace(Result, '$(Platform)',
            BC.GetActiveConfiguration.GetPlatform, [rfReplaceAll, rfIgnoreCase]);
        end
        else if Project <> nil then
        begin
          Result := StringReplace(Result, '$(Platform)',
            Project.CurrentPlatform, [rfReplaceAll, rfIgnoreCase]);
        end;
  {$ENDIF}
      end;
    end;
{$ENDIF}

    if Project <> nil then
    begin
      Result := StringReplace(Result, '$(MSBuildProjectName)',
        _CnChangeFileExt(_CnExtractFileName(Project.FileName), ''),
        [rfReplaceAll, rfIgnoreCase]);
    end;
  finally
    Vars.Free;
  end;
end;
{$ELSE}
begin
  // Delphi5 下不支持环境变量
  Result := StringReplace(Path, SCnIDEPathMacro, MakeDir(GetIdeRootDirectory),
    [rfReplaceAll, rfIgnoreCase]);
end;
{$ENDIF}

// 保存 IDE 环境设置变量名到指定文件
procedure SaveIDEOptionsNameToFile(const FileName: string);
var
  Options: IOTAEnvironmentOptions;
begin
  Options := CnOtaGetEnvironmentOptions;
  if Assigned(Options) then
    SaveStringToFile(CnOtaGetOptionsNames(Options), FileName);
end;

// 保存当前工程环境设置变量名到指定文件
procedure SaveProjectOptionsNameToFile(const FileName: string);
var
  Options: IOTAProjectOptions;
begin
  Options := CnOtaGetActiveProjectOptions;
  if Assigned(Options) then
    SaveStringToFile(CnOtaGetOptionsNames(Options), FileName);
end;

{$ENDIF}

// 创建一个子菜单项
function AddMenuItem(Menu: TMenuItem; const Caption: string;
  OnClick: TNotifyEvent = nil; Action: TContainedAction = nil;
  ShortCut: TShortCut = 0; const Hint: string = ''; Tag: TCnNativeInt = 0;
  ImgIndex: Integer = -1): TMenuItem;
begin
  Result := TMenuItem.Create(Menu);
  Result.Caption := Caption;
  Result.OnClick := OnClick;
  Result.ShortCut := ShortCut;
  if Hint = '' then
    Result.Hint := StripHotkey(Caption)
  else
    Result.Hint := Hint;
  Result.Tag := Tag;
  Result.ImageIndex := ImgIndex;
  Result.Action := Action;
  Menu.Add(Result);
end;

// 创建一个分隔菜单项
function AddSepMenuItem(Menu: TMenuItem): TMenuItem;
begin
  Result := AddMenuItem(Menu, '-');
end;

// 根据 TCnMenuWizard 列表中的 MenuOrder 值进行由小到大的排序
procedure SortListByMenuOrder(List: TList);
var
  I, J: Integer;
  P: Pointer;
begin
  // 冒泡排序
  if List.Count = 1 then
    Exit;

  for I := List.Count - 2 downto 0 do
  begin
    for J := 0 to I do
    begin
      if TCnMenuWizard(List.Items[J]).MenuOrder >
        TCnMenuWizard(List.Items[J + 1]).MenuOrder then  // 大头在后边
        begin
          P := List.Items[J];
          List.Items[J] := List.Items[J + 1];
          List.Items[J + 1] := P;
        end;
    end;
  end;
end;

// 返回 DFM 文件是否文本格式
function IsTextForm(const FileName: string): Boolean;
var
  FileStream: TFileStream;
  C: Char;
begin
  Result := False;
  try
    FileStream := TFileStream.Create(FileName, fmOpenRead or fmShareDenyWrite);
    try
      FileStream.Position := 0;
      if FileStream.Read(C, SizeOf(C)) = SizeOf(C) then
        if CharInSet(C, ['o','O','i','I',' ',#13,#11,#9]) then
          Result := True;
    finally
      FileStream.Free;
    end;
  except
    ;
  end;
end;

// 处理一些执行方法中的异常
procedure DoHandleException(const ErrorMsg: string; E: Exception = nil);
begin
{$IFDEF DEBUG}
  if E = nil then
    CnDebugger.LogMsgWithType('Error: ' + ErrorMsg, cmtError)
  else
  begin
    CnDebugger.LogMsgWithType('Error ' + ErrorMsg + ' : ' + E.Message, cmtError);
    CnDebugger.LogStackFromAddress(ExceptAddr, 'Call Stack');
  end;
{$ENDIF}
end;

// 在窗口控件中查找指定类的子组件
function FindComponentByClass(AWinControl: TWinControl;
  AClass: TClass; const AComponentName: string = ''): TComponent;
var
  I: Integer;
begin
  if AWinControl <> nil then
  begin
    for I := 0 to AWinControl.ComponentCount - 1 do
    begin
      if (AWinControl.Components[I] is AClass) and ((AComponentName = '') or
        (SameText(AComponentName, AWinControl.Components[I].Name))) then
      begin
        Result := AWinControl.Components[I];
        Exit;
      end;
    end;
  end;
  Result := nil;
end;

// 在窗口控件中查找指定类名的子组件
function FindComponentByClassName(AWinControl: TWinControl;
  const AClassName: string; const AComponentName: string): TComponent;
var
  I: Integer;
begin
  for I := 0 to AWinControl.ComponentCount - 1 do
  begin
    if AWinControl.Components[I].ClassNameIs(AClassName) and ((AComponentName =
      '') or (SameText(AComponentName, AWinControl.Components[I].Name))) then
    begin
      Result := AWinControl.Components[I];
      Exit;
    end;
  end;
  Result := nil;
end;


//==============================================================================
// 控件处理函数
//==============================================================================

// 返回组件的标题
function CnGetComponentText(Component: TComponent): string;
var
  Text: string;

  function GetCompPropText(const PropName: string; var AText: string): Boolean;
  var
    PInfo: PPropInfo;
  begin
    Result := False;
    PInfo := GetPropInfo(Component, PropName, [tkString, tkLString, tkWString
      {$IFDEF UNICODE}, tkUString{$ENDIF}]);
    if PInfo <> nil then
    begin
      AText := GetStrProp(Component, PInfo);
      Result := AText <> '';
    end;
  end;

begin
  Result := '';
  if Assigned(Component) then
  begin
    if Component is TCustomAction then
      Result := TCustomAction(Component).Caption
    else if Component is TMenuItem then
      Result := TMenuItem(Component).Caption
  {$IFDEF COMPILER6_UP}
    else if Component is TLabeledEdit then
      Result := TLabeledEdit(Component).EditLabel.Caption
  {$ENDIF}
    else if GetCompPropText('Caption', Text) or GetCompPropText('Text', Text) or
      GetCompPropText('Title', Text) or GetCompPropText('Filter', Text) or
      GetCompPropText('FieldName', Text) or GetCompPropText('TableName', Text) then
      Result := Text
    else if Component is TControl then
      Result := TControlAccess(Component).Text;
  end;
end;

// 取控件关联的 Action
function CnGetComponentAction(Component: TComponent): TBasicAction;
begin
  if Component is TControl then
    Result := TControl(Component).Action
  else if Component is TMenuItem then
    Result := TMenuItem(Component).Action
  else
    Result := nil;
end;

// 更新 ListView 控件，去除子项的 SubItemImages
procedure RemoveListViewSubImages(ListView: TListView);
{$IFDEF BDS}
var
  I, J: Integer;
{$ENDIF}
begin
{$IFDEF BDS}
  for I := 0 to ListView.Items.Count - 1 do
  begin
    for J := 0 to ListView.Items[I].SubItems.Count - 1 do
      ListView.Items[I].SubItemImages[J] := -1;
  end;
{$ENDIF}
end;

// 更新 ListItem，去除子项的 SubItemImages
procedure RemoveListViewSubImages(ListItem: TListItem);
{$IFDEF BDS}
var
  I: Integer;
{$ENDIF}
begin
{$IFDEF BDS}
  for I := 0 to ListItem.SubItems.Count - 1 do
    ListItem.SubItemImages[I] := -1;
{$ENDIF}
end;

{* 转换 ListView 子项宽度为字符串 }
function GetListViewWidthString(AListView: TListView; DivFactor: Single): string;
var
  I: Integer;
  Lines: TStringList;
begin
  Lines := TStringList.Create;
  try
    if SingleEqual(DivFactor, 1.0) then
      for I := 0 to AListView.Columns.Count - 1 do
        Lines.Add(IntToStr(AListView.Columns[I].Width))
    else
      for I := 0 to AListView.Columns.Count - 1 do
        Lines.Add(IntToStr(Round(AListView.Columns[I].Width / DivFactor)));

    Result := Lines.CommaText;
  finally
    Lines.Free;
  end;
end;

{* 转换字符串为 ListView 子项宽度 }
procedure SetListViewWidthString(AListView: TListView; const Text: string;
  MulFactor: Single);
var
  I: Integer;
  Lines: TStringList;
begin
  Lines := TStringList.Create;
  try
    Lines.CommaText := Text;
    if SingleEqual(MulFactor, 1.0) then
    begin
      for I := 0 to Min(AListView.Columns.Count - 1, Lines.Count - 1) do
        AListView.Columns[I].Width := StrToIntDef(Lines[I], AListView.Columns[I].Width);
    end
    else
    begin
      for I := 0 to AListView.Columns.Count - 1 do
      begin
        if I < Lines.Count then
          AListView.Columns[I].Width := Round(StrToIntDef(Lines[I], AListView.Columns[I].Width) * MulFactor)
        else // 无设置，则按原始情况放大
          AListView.Columns[I].Width := Round(AListView.Columns[I].Width * MulFactor);
      end;
    end;
  finally
    Lines.Free;
  end;
end;

// ListView 当前选择项是否允许上移
function ListViewSelectedItemsCanUp(AListView: TListView): Boolean;
var
  I: Integer;
begin
  Result := False;
  for I := 1 to AListView.Items.Count - 1 do
  begin
    if AListView.Items[I].Selected and not AListView.Items[I - 1].Selected then
    begin
      Result := True;
      Exit;
    end;
  end;
end;

// ListView 当前选择项是否允许下移
function ListViewSelectedItemsCanDown(AListView: TListView): Boolean;
var
  I: Integer;
begin
  Result := False;
  for I := AListView.Items.Count - 2 downto 0 do
  begin
    if AListView.Items[I].Selected and not AListView.Items[I + 1].Selected then
    begin
      Result := True;
      Exit;
    end;
  end;
end;

// 修改 ListView 当前选择项
procedure ListViewSelectItems(AListView: TListView; Mode: TCnSelectMode);
var
  I: Integer;
begin
  for I := 0 to AListView.Items.Count - 1 do
  begin
    if Mode = smAll then
      AListView.Items[I].Selected := True
    else if Mode = smNothing then
      AListView.Items[I].Selected := False
    else
      AListView.Items[I].Selected := not AListView.Items[I].Selected;
  end;
end;


// 用各种法子判断当前 IDE/BDS 是否是 Delphi，是则返回 True，C++Builder 则返回 False
function IsDelphiRuntime: Boolean;
{$IFDEF DELPHI_OTA}
{$IFDEF COMPILER9_UP}
var
  Project: IOTAProject;
  Personality: string;
{$ENDIF}
{$ENDIF}
begin
{$IFDEF LAZARUS}
  Result := True;
{$ELSE}
{$IFNDEF COMPILER9_UP} // 不是 BDS 2005/2006 或以上，则以编译期为准
  {$IFDEF DELPHI}
  Result := True;
  {$ELSE}
  Result := False;
  {$ENDIF}
  Exit;
{$ELSE} // 是 BDS 2005/2006 或以上则需要动态判断
  Result := CurrentSourceIsDelphi;
{$IFDEF DELPHI_OTA}
  Project := CnOtaGetCurrentProject;
  if Project <> nil then
  begin
    Personality := Project.Personality;
    if (Personality = sDelphiPersonality) or (Personality = sDelphiDotNetPersonality) then
      Result := True
    else if (Personality = sCBuilderPersonality) or (Personality = sCSharpPersonality) then
      Result := False;
  end;
{$ENDIF}
{$ENDIF}
{$ENDIF}
end;

// 用各种法子判断当前 IDE 是否是 C#，是则返回 True，其他则返回 False
function IsCSharpRuntime: Boolean;
{$IFDEF DELPHI_OTA}
{$IFDEF COMPILER9_UP}
var
  Project: IOTAProject;
  Personality: string;
{$ENDIF}
{$ENDIF}
begin
  Result := False;
{$IFDEF DELPHI_OTA}
{$IFDEF COMPILER9_UP}
  Project := CnOtaGetCurrentProject;
  if Project <> nil then
  begin
    Personality := Project.Personality;
    if Personality = sCSharpPersonality then
      Result := True;
  end;
{$ENDIF}
{$ENDIF}
end;

// 存在模式窗口
function ScreenHasModalForm: Boolean;
var
  I: Integer;
begin
  for I := 0 to Screen.CustomFormCount - 1 do
  begin
    if fsModal in Screen.CustomForms[I].FormState then
    begin
      Result := True;
      Exit;
    end;
  end;
  Result := False;
end;

// 发送一个按键事件
procedure SendKey(vk: Word);
begin
  keybd_event(vk, 0, 0, 0);
  keybd_event(vk, 0, KEYEVENTF_KEYUP, 0);
end;

// 判断输入法是否打开
function IMMIsActive: Boolean;
begin
  Result := ImmIsIME(GetKeyBoardLayOut(0));
end;

// 取编辑光标在屏幕的坐标
function GetCaretPosition(var Pt: TPoint): Boolean;
begin
  Result := Windows.GetCaretPos(Pt);
  if Result then
    Windows.ClientToScreen(Windows.GetFocus(), Pt);
end;

{$IFNDEF LAZARUS}

// 去掉窗体的标题
procedure SetFormNoTitle(Form: TForm);
var
  Style: Integer;
  H: Integer;
  Max: boolean;                         // for refresh form
begin
  Max := Form.WindowState = wsMaximized;
  if Max then Form.WindowState := wsNormal;
  H := Form.Width;
  Style := GetWindowLong(Form.Handle, GWL_STYLE);
  SetWindowLong(Form.Handle, GWL_STYLE, Style and not WS_CAPTION);
  // only for refresh form
  Form.Width := H + 1;
  Form.Width := H;
  if Max then Form.WindowState := wsNormal;
end;

type
  TCnGetListClass = class
    FList: TStrings;
    procedure GetProc(const S: string);
  end;

procedure TCnGetListClass.GetProc(const S: string);
begin
  FList.Add(S);
end;

// 取 Cursor 标识符列表
procedure GetCursorList(List: TStrings);
begin
  with TCnGetListClass.Create do
  try
    FList := List;
    GetCursorValues(GetProc);
  finally
    Free;
  end;
end;

// 取 FontCharset 标识符列表
procedure GetCharsetList(List: TStrings);
begin
  with TCnGetListClass.Create do
  try
    FList := List;
    GetCharsetValues(GetProc);
  finally
    Free;
  end;
end;

// 取 Color 标识符列表
procedure GetColorList(List: TStrings);
begin
  with TCnGetListClass.Create do
  try
    FList := List;
    GetColorValues(GetProc);
  finally
    Free;
  end;
end;

function GetListViewWidthString2(AListView: TListView; DivFactor: Single = 1.0): string;
{$IFDEF IDE_SUPPORT_HDPI}
{$IFDEF DELPHI_OTA}
{$IFNDEF CNWIZARDS_MINIMUM}
var
  I: Integer;
  Lines: TStringList;
  HdpiFactor: Single;
{$ENDIF}
{$ENDIF}
{$ENDIF}
begin
  Result := GetListViewWidthString(AListView, DivFactor);
{$IFDEF IDE_SUPPORT_HDPI}
{$IFDEF DELPHI_OTA}
{$IFNDEF CNWIZARDS_MINIMUM}
  if CnIsGEDelphi11Dot3 then
  begin
    Lines := TStringList.Create;
    HdpiFactor := AListView.CurrentPPI / Windows.USER_DEFAULT_SCREEN_DPI;

    try
      if SingleEqual(DivFactor, 1.0) then
        for I := 0 to AListView.Columns.Count - 1 do
          Lines.Add(IntToStr(Round(AListView.Columns[I].Width / HdpiFactor)))
      else
        for I := 0 to AListView.Columns.Count - 1 do
          Lines.Add(IntToStr(Round(AListView.Columns[I].Width / (HdpiFactor * DivFactor))));

      Result := Lines.CommaText;
    finally
      Lines.Free;
    end;
  end
  else
    Result := GetListViewWidthString(AListView, DivFactor);
{$ENDIF}
{$ENDIF}
{$ENDIF}
end;

procedure SetListViewWidthString2(AListView: TListView; const Text: string; MulFactor: Single);
{$IFDEF IDE_SUPPORT_HDPI}
{$IFDEF DELPHI_OTA}
{$IFNDEF CNWIZARDS_MINIMUM}
var
  I: Integer;
  Lines: TStringList;
  HdpiFactor: Single;
{$ENDIF}
{$ENDIF}
{$ENDIF}
begin
{$IFDEF IDE_SUPPORT_HDPI}
{$IFDEF DELPHI_OTA}
{$IFNDEF CNWIZARDS_MINIMUM}
  if CnIsGEDelphi11Dot3 then // 11.3 到 13.0 有此 HDPI 机制更改
  begin
    Lines := TStringList.Create;
    HdpiFactor := AListView.CurrentPPI / Windows.USER_DEFAULT_SCREEN_DPI;
    try
      Lines.CommaText := Text;
      if CnIsGEDelphi13Dot1 then
      begin
        // 注意这里最终经过测试，13.1 起，我们设置的宽度值得额外乘以 HdpiFactor，因为系统要求，自己不会额外乘
        // 默认值中的 Width 是已经乘过 HDPI 的，我们要先除，确保参与运算的都是原始值
        if SingleEqual(MulFactor, 1.0) then
        begin
          for I := 0 to Min(AListView.Columns.Count - 1, Lines.Count - 1) do
            AListView.Columns[I].Width := Round(StrToIntDef(Lines[I], Round(AListView.Columns[I].Width / HdpiFactor)) * HdpiFactor);
        end
        else
        begin
          for I := 0 to AListView.Columns.Count - 1 do
          begin
            if I < Lines.Count then
              AListView.Columns[I].Width := Round(StrToIntDef(Lines[I], Round(AListView.Columns[I].Width / HdpiFactor)) * HdpiFactor * MulFactor)
            else
              AListView.Columns[I].Width := Round(AListView.Columns[I].Width * MulFactor);
          end;
        end;
      end
      else
      begin
        // 注意这里最终经过测试，11.3 到 13.0 中无需处理 HdpiFactor，给原始值即可，因为系统会自动乘
        // 但默认值中的 Width 仍然是已经乘过 HDPI 的，我们要先除，确保参与运算的都是原始值
        if SingleEqual(MulFactor, 1.0) then
        begin
          for I := 0 to Min(AListView.Columns.Count - 1, Lines.Count - 1) do
            AListView.Columns[I].Width := Round(StrToIntDef(Lines[I], Round(AListView.Columns[I].Width / HdpiFactor)));
        end
        else
        begin
          for I := 0 to AListView.Columns.Count - 1 do
          begin
            if I < Lines.Count then
              AListView.Columns[I].Width := Round(StrToIntDef(Lines[I], Round(AListView.Columns[I].Width / HdpiFactor)) * MulFactor)
            else
              AListView.Columns[I].Width := Round(AListView.Columns[I].Width * MulFactor);
          end;
        end;
      end;
    finally
      Lines.Free;
    end;
    Exit;
  end;
{$ENDIF}
{$ENDIF}
{$ENDIF}
  SetListViewWidthString(AListView, Text, MulFactor);
end;

{$ENDIF}
//==============================================================================
// 文件名判断处理函数 (来自 GExperts Src 1.12)
//==============================================================================

// 当前编辑的文件是 Delphi 源文件
function CurrentIsDelphiSource: Boolean;
begin
  Result := WizOptions.IsDelphiSource(CnOtaGetCurrentSourceFile);
end;

// 当前编辑的文件是 C/C++ 源文件
function CurrentIsCSource: Boolean;
begin
  Result := WizOptions.IsCSource(CnOtaGetCurrentSourceFile);
end;

// 当前编辑的文件是 Delphi 或 C/C++ 源文件
function CurrentIsSource: Boolean;
begin
{$IFDEF BDS}
  Result := (CurrentIsDelphiSource or CurrentIsCSource) {$IFDEF DELPHI_OTA} and
    (CnOtaGetEditPosition <> nil) {$ENDIF};
{$ELSE}
  Result := CurrentIsDelphiSource or CurrentIsCSource;
{$ENDIF}
end;

// 当前编辑的源文件（非窗体）是 Delphi 源文件
function CurrentSourceIsDelphi: Boolean;
begin
  Result := WizOptions.IsDelphiSource(CnOtaGetCurrentSourceFileName);
end;

// 当前编辑的源文件（非窗体）是 C/C++ 源文件
function CurrentSourceIsC: Boolean;
begin
  Result := WizOptions.IsCSource(CnOtaGetCurrentSourceFileName);
end;

// 当前编辑的源文件（非窗体）是 Delphi 或 C/C++ 源文件
function CurrentSourceIsDelphiOrCSource: Boolean;
begin
  Result := CurrentSourceIsDelphi or CurrentSourceIsC;
end;

// 当前编辑的文件是窗体文件
function CurrentIsForm: Boolean;
begin
{$IFDEF DELPHI_OTA}
  Result := IsForm(CnOtaGetCurrentSourceFile);
{$ENDIF}
{$IFDEF LAZARUS}
  // GlobalDesignHook.LookupRoot 会返回设计器中最靠前端的那个容器
  Result := (GlobalDesignHook.LookupRoot <> nil) and (GlobalDesignHook.LookupRoot is TCustomForm);
{$ENDIF}
end;

function ExtractUpperFileExt(const FileName: string): string;
begin
  Result := UpperCase(_CnExtractFileExt(FileName));
end;

procedure AssertIsDprOrPas(const FileName: string);
begin
  if not IsDprOrPas(FileName) then
    raise Exception.Create(SCnWizardForPasOrDprOnly);
end;

procedure AssertIsPasOrInc(const FileName: string);
begin
  if not (IsPas(FileName) or IsInc(FileName)) then
    raise Exception.Create(SCnWizardForPasOrIncOnly);
end;

procedure AssertIsDprOrPasOrInc(const FileName: string);
begin
  if not (IsDprOrPas(FileName) or IsInc(FileName)) then
    raise Exception.Create(SCnWizardForDprOrPasOrIncOnly);
end;

function IsSourceModule(const FileName: string): Boolean;
begin
  Result := IsDelphiSourceModule(FileName) or IsCppSourceModule(FileName);
end;

function IsDelphiSourceModule(const FileName: string): Boolean;
begin
  Result := IsDprOrPas(FileName);
end;

function IsDprOrPas(const FileName: string): Boolean;
var
  FileExt: string;
begin
  FileExt := ExtractUpperFileExt(FileName);
  Result := ((FileExt = '.PAS') or (FileExt = '.DPR')
    {$IFDEF FPC} or (FileExt = '.LPR') or (FileExt = '.PP') {$ENDIF});
end;

function IsDpr(const FileName: string): Boolean;
var
  FileExt: string;
begin
  FileExt := ExtractUpperFileExt(FileName);
  Result := (FileExt = '.DPR');
end;

function IsBpr(const FileName: string): Boolean;
var
  FileExt: string;
begin
  FileExt := ExtractUpperFileExt(FileName);
  Result := (FileExt = '.BPR');
end;

function IsLpr(const FileName: string): Boolean;
var
  FileExt: string;
begin
  FileExt := ExtractUpperFileExt(FileName);
  Result := (FileExt = '.LPR');
end;

function IsProject(const FileName: string): Boolean;
begin
  Result := IsDpr(FileName) or IsBpr(FileName) {$IFDEF LAZARUS} or IsLpr(FileName) {$ENDIF};
end;

function IsBdsProject(const FileName: string): Boolean;
var
  FileExt: string;
begin
  FileExt := ExtractUpperFileExt(FileName);
  Result := (FileExt = '.BDSPROJ');
end;

function IsDProject(const FileName: string): Boolean;
var
  FileExt: string;
begin
  FileExt := ExtractUpperFileExt(FileName);
  Result := (FileExt = '.DPROJ');
end;

function IsCbProject(const FileName: string): Boolean;
var
  FileExt: string;
begin
  FileExt := ExtractUpperFileExt(FileName);
  Result := (FileExt = '.CBPROJ');
end;

function IsDpk(const FileName: string): Boolean;
var
  FileExt: string;
begin
  FileExt := ExtractUpperFileExt(FileName);
  Result := (FileExt = '.DPK');
end;

function IsBpk(const FileName: string): Boolean;
var
  FileExt: string;
begin
  FileExt := ExtractUpperFileExt(FileName);
  Result := (FileExt = '.BPK');
end;

function IsLpk(const FileName: string): Boolean;
var
  FileExt: string;
begin
  FileExt := ExtractUpperFileExt(FileName);
  Result := (FileExt = '.LPK');
end;

function IsPackage(const FileName: string): Boolean;
begin
  Result := IsDpk(FileName) or IsBpk(FileName) {$IFDEF LAZARUS} or IsLPK(FileName) {$ENDIF};
end;

function IsBpg(const FileName: string): Boolean;
var
  FileExt: string;
begin
  FileExt := ExtractUpperFileExt(FileName);
  Result := (FileExt = '.BPG')  or (FileExt = '.BDSGROUP') or (FileExt = '.GROUPPROJ');
end;

function IsPas(const FileName: string): Boolean;
var
  FileExt: string;
begin
  FileExt := ExtractUpperFileExt(FileName);
  Result := (FileExt = '.PAS');
end;

function IsPp(const FileName: string): Boolean;
var
  FileExt: string;
begin
  FileExt := ExtractUpperFileExt(FileName);
  Result := (FileExt = '.PP');
end;

function IsDcu(const FileName: string): Boolean;
var
  FileExt: string;
begin
  FileExt := ExtractUpperFileExt(FileName);
  Result := (FileExt = '.DCU');
end;

function IsInc(const FileName: string): Boolean;
var
  FileExt: string;
begin
  FileExt := ExtractUpperFileExt(FileName);
  Result := (FileExt = '.INC');
end;

function IsDfm(const FileName: string): Boolean;
begin
  Result := (ExtractUpperFileExt(FileName) = '.DFM');
end;

// 判断文件是否窗体
function IsForm(const FileName: string): Boolean;
var
  FileExt: string;
begin
  FileExt := ExtractUpperFileExt(FileName);
  Result := (FileExt = '.DFM') or (FileExt = '.XFM')
    {$IFDEF LAZARUS} or (FileExt = '.LFM') {$ENDIF};
{$IFDEF SUPPORT_FMX}
  if not Result then
    Result := (FileExt = '.FMX');
{$ENDIF}
end;

function IsXfm(const FileName: string): Boolean;
begin
  Result := (ExtractUpperFileExt(FileName) = '.XFM');
end;

function IsFmx(const FileName: string): Boolean;
begin
  Result := (ExtractUpperFileExt(FileName) = '.FMX');
end;

function IsCppSourceModule(const FileName: string): Boolean;
var
  FileExt: string;
begin
  FileExt := ExtractUpperFileExt(FileName);
  Result := ((FileExt = '.CPP') or (FileExt = '.C') or
             (FileExt = '.HPP') or (FileExt = '.H') or
             (FileExt = '.CXX') or (FileExt = '.CC') or
             (FileExt = '.HXX') or (FileExt = '.HH') or
             (FileExt = '.ASM'));
end;

function IsHpp(const FileName: string): Boolean;
var
  FileExt: string;
begin
  FileExt := ExtractUpperFileExt(FileName);
  Result := (FileExt = '.HPP') or (FileExt = '.HH');
end;

function IsCpp(const FileName: string): Boolean;
var
  FileExt: string;
begin
  FileExt := ExtractUpperFileExt(FileName);
  Result := (FileExt = '.CPP') or (FileExt = '.CC');
end;

function IsC(const FileName: string): Boolean;
var
  FileExt: string;
begin
  FileExt := ExtractUpperFileExt(FileName);
  Result := (FileExt = '.C');
end;

function IsH(const FileName: string): Boolean;
var
  FileExt: string;
begin
  FileExt := ExtractUpperFileExt(FileName);
  Result := (FileExt = '.H');
end;

function IsAsm(const FileName: string): Boolean;
var
  FileExt: string;
begin
  FileExt := ExtractUpperFileExt(FileName);
  Result := (FileExt = '.ASM');
end;

function IsRC(const FileName: string): Boolean;
var
  FileExt: string;
begin
  FileExt := ExtractUpperFileExt(FileName);
  Result := (FileExt = '.RC');
end;

function IsKnownSourceFile(const FileName: string): Boolean;
begin
  Result := IsDprOrPas(FileName) or IsCppSourceModule(FileName);
end;

function IsTypeLibrary(const FileName: string): Boolean;
var
  FileExt: string;
begin
  FileExt := ExtractUpperFileExt(FileName);
  Result := ((FileExt = '.TLB')
          or (FileExt = '.OLB')
          or (FileExt = '.OCX')
          or (FileExt = '.DLL')
          or (FileExt = '.EXE'));
end;

function IsLua(const FileName: string): Boolean;
begin
  Result := IsSpecifiedExt(FileName, '.LUA');
end;

function IsSpecifiedExt(const FileName: string; const Ext: string): Boolean;
var
  FileExt: string;
begin
  FileExt := ExtractUpperFileExt(FileName);
  Result := FileExt = UpperCase(Ext);
end;

// 使用字符串的方式判断对象是否继承自此类
function ObjectIsInheritedFromClass(AObj: TObject; const AClassName: string): Boolean;
var
  AClass: TClass;
begin
  Result := False;
  AClass := AObj.ClassType;
  while AClass <> nil do
  begin
    if AClass.ClassNameIs(AClassName) then
    begin
      Result := True;
      Exit;
    end;
    AClass := AClass.ClassParent;
  end;
end;

// 使用字符串的方式判断控件是否包含指定类名的子控件，存在则返回最上面一个
function FindControlByClassName(AParent: TWinControl; const AClassName: string;
  const AComponentName: string): TControl;
var
  I: Integer;
begin
  if AParent <> nil then
  begin
    for I := AParent.ControlCount - 1 downto 0 do // 倒序以先找到最上面的
    begin
      if AParent.Controls[I].ClassNameIs(AClassName) and
        ((AComponentName = '') or (AParent.Controls[I].Name = AComponentName)) then
      begin
        Result := AParent.Controls[I];
        Exit;
      end;
    end;
  end;
  Result := nil;
end;

//==============================================================================
// OTA 接口操作相关函数
// 以下部分代码修改自 GxExperts Src 1.11，并持续加入 Lazarus 的支持
//==============================================================================

// 查询输入的服务接口并返回一个指定接口实例，如果失败，返回假
function QuerySvcs(const Instance: IUnknown; const Intf: TGUID; out Inst): Boolean;
begin
  Result := (Instance <> nil) and Supports(Instance, Intf, Inst);
{$IFDEF DEBUG}
  if not Result then
    CnDebugger.LogMsgWithType('Query Services Interface Fail: ' + GUIDToString(Intf), cmtError);
{$ENDIF}
end;

// 取当前选择的文本
function CnOtaGetCurrentSelection: string;
var
  EditView: TCnEditViewSourceInterface;
{$IFDEF DELPHI_OTA}
  EditBlock: IOTAEditBlock;
{$ENDIF}
begin
  Result := '';
{$IFNDEF STAND_ALONE}
  EditView := CnOtaGetTopMostEditView;
  if not Assigned(EditView) then
    Exit;

{$IFDEF LAZARUS}
  if (SourceEditorManagerIntf <> nil) and (SourceEditorManagerIntf.ActiveEditor <> nil) then
    Result := SourceEditorManagerIntf.ActiveEditor.Selection;
{$ENDIF}

{$IFDEF DELPHI_OTA}
  EditBlock := EditView.Block;
  if Assigned(EditBlock) then
    Result := EditBlock.Text;

{$IFDEF IDE_STRING_ANSI_UTF8}
  // 注意 BDS 2005/2006/2007 下 Block.Text 是 Utf8 格式
  Result := CnUtf8ToAnsi2(Result);
{$ENDIF}
{$ENDIF}
{$ENDIF}
end;

// 取当前最前端的 IOTAEditView 接口或 Lazarus 的活动编辑器
function CnOtaGetTopMostEditView: TCnEditViewSourceInterface;
{$IFDEF DELPHI_OTA}
var
  iEditBuffer: IOTAEditBuffer;
{$ENDIF}
begin
{$IFDEF STAND_ALONE}
  Result := nil;
{$ELSE}
{$IFDEF LAZARUS}
  if SourceEditorManagerIntf <> nil then
    Result := SourceEditorManagerIntf.ActiveEditor
  else
    Result := nil;
{$ENDIF}

{$IFDEF DELPHI_OTA}
  iEditBuffer := CnOtaGetEditBuffer;
  if iEditBuffer <> nil then
  begin
    Result := iEditBuffer.GetTopView;
    Exit;
  end;
  Result := nil;
{$ENDIF}
{$ENDIF}
end;

{$IFNDEF CNWIZARDS_MINIMUM}

function CnOtaDeSelection(CursorStopAtEnd: Boolean): Boolean;
var
  EditView: TCnEditViewSourceInterface;
{$IFDEF DELPHI_OTA}
  R, C: Integer;
{$ENDIF}
begin
  Result := False;
{$IFNDEF STAND_ALONE}
  EditView := CnOtaGetTopMostEditView;
  if EditView = nil then
    Exit;

{$IFDEF LAZARUS}
  if (SourceEditorManagerIntf <> nil) and (SourceEditorManagerIntf.ActiveEditor <> nil) then
  begin
    if SourceEditorManagerIntf.ActiveEditor.SelStart <> SourceEditorManagerIntf.ActiveEditor.SelEnd then
    begin;
      if CursorStopAtEnd then
        SourceEditorManagerIntf.ActiveEditor.SelStart := SourceEditorManagerIntf.ActiveEditor.SelEnd
      else
        SourceEditorManagerIntf.ActiveEditor.SelEnd := SourceEditorManagerIntf.ActiveEditor.SelStart;
    end;
  end;
{$ENDIF}

{$IFDEF DELPHI_OTA}
  if EditView.Block = nil then
    Exit;

  if CursorStopAtEnd then
  begin
    R := EditView.Block.EndingRow;
    C := EditView.Block.EndingColumn;
  end
  else
  begin
    R := EditView.Block.StartingRow;
    C := EditView.Block.StartingColumn;
  end;

  EditView.Block.Reset;
  CnOtaGotoEditPosAndRepaint(EditView, R, C);
  Result := True;
{$ENDIF}
{$ENDIF}
end;

{$ENDIF}

// 取当前工程
function CnOtaGetCurrentProject: TCnIDEProjectInterface;
{$IFDEF DELPHI_OTA}
var
  IProjectGroup: IOTAProjectGroup;
{$ENDIF}
begin
{$IFDEF STAND_ALONE}
  Result := nil;
{$ELSE}
{$IFDEF LAZARUS}
  Result := LazarusIDE.ActiveProject;
{$ENDIF}

{$IFDEF DELPHI_OTA}
  IProjectGroup := CnOtaGetProjectGroup;
  if Assigned(IProjectGroup) then
  begin
    try
      // This raises exceptions in D5 with .bat projects active
      Result := IProjectGroup.ActiveProject;
      Exit;
    except
      ;
    end;
  end;
  Result := nil;
{$ENDIF}
{$ENDIF}
end;

// 取当前工程名称，无扩展名
function CnOtaGetCurrentProjectName: string;
var
  IProject: TCnIDEProjectInterface;
begin
  Result := '';
{$IFNDEF STAND_ALONE}
  IProject := CnOtaGetCurrentProject;
  if Assigned(IProject) then
  begin
{$IFDEF LAZARUS}
    Result := _CnExtractFileName(IProject.MainFile.FileName);
{$ENDIF}
{$IFDEF DELPHI_OTA}
    Result := _CnExtractFileName(IProject.FileName);
{$ENDIF}
    Result := _CnChangeFileExt(Result, '');
  end;
{$ENDIF}
end;

// 取当前工程文件名称，扩展名可能是 dpr/bdsproj/dproj
function CnOtaGetCurrentProjectFileName: string;
var
  CurrentProject: TCnIDEProjectInterface;
begin
{$IFNDEF STAND_ALONE}
  CurrentProject := CnOtaGetCurrentProject;
  if Assigned(CurrentProject) then
  begin
{$IFDEF LAZARUS}
    Result := CurrentProject.MainFile.FileName;
{$ENDIF}
{$IFDEF DELPHI_OTA}
    Result := CurrentProject.FileName;
{$ENDIF}
  end
  else
    Result := '';
{$ENDIF}
end;

// 取当前工程文件名称扩展
function CnOtaGetCurrentProjectFileNameEx: string;
begin
  // 修改以符合返回全路径的规则
  Result := _CnChangeFileExt((CnOtaGetCurrentProjectFileName), '');
{$IFDEF DELPHI_OTA}
  if Result <> '' then
    Exit;

  Result := _CnChangeFileExt((CnOtaGetProject.FileName), '');
  if Result <> '' then
    Exit;

  Result := Trim(Application.MainForm.Caption);
  Delete(Result, 1, AnsiPos('-', Result) + 1);
{$ENDIF}
end;

// 根据文件名返回编辑器接口
function CnOtaGetEditor(const FileName: string): TCnIDEEditorInterface;
var
{$IFDEF DELPHI_OTA}
  ModuleServices: IOTAModuleServices;
  Module: IOTAModule;
{$ENDIF}
  I, J: Integer;
begin
{$IFNDEF STAND_ALONE}
{$IFDEF LAZARUS}
  if SourceEditorManagerIntf <> nil then
  begin
    for I := 0 to SourceEditorManagerIntf.SourceEditorCount - 1 do
    begin
      // 用 AnsiCompareFileName 比较文件名，Windows 下不区分大小写、Linux 下区分
      if AnsiCompareFileName(SourceEditorManagerIntf.SourceEditors[I].FileName, FileName) = 0 then
      begin
        Result := SourceEditorManagerIntf.SourceEditors[I];
        Exit;
      end;
    end;
  end;
{$ENDIF}
{$IFDEF DELPHI_OTA}
  QuerySvcs(BorlandIDEServices, IOTAModuleServices, ModuleServices);
  if ModuleServices <> nil then
  begin
    for I := 0 to ModuleServices.ModuleCount - 1 do
    begin
      Module := ModuleServices.Modules[I];
      for J := 0 to Module.GetModuleFileCount - 1 do
      begin
        if Module.GetModuleFileEditor(J) <> nil then
        begin
          if SameFileName(FileName, Module.GetModuleFileEditor(J).FileName) then
          begin
            Result := Module.GetModuleFileEditor(J);
            Exit;
          end;
        end;
      end;
    end;
  end;
{$ENDIF}
{$ENDIF}
  Result := nil;
end;

// 取当前源码编辑器
function CnOtaGetCurrentSourceEditor: TCnSourceEditorInterface;
{$IFDEF DELPHI_OTA}
var
  EditBuffer: IOTAEditBuffer;
{$ENDIF}
begin
{$IFNDEF STAND_ALONE}
{$IFDEF LAZARUS}
  if SourceEditorManagerIntf <> nil then
    Result := SourceEditorManagerIntf.ActiveEditor
  else
    Result := nil;
{$ENDIF}
{$IFDEF DELPHI_OTA}
  EditBuffer := CnOtaGetEditBuffer;
  if Assigned(EditBuffer) and (EditBuffer.FileName <> '') then
    Result := CnOtaGetSourceEditorFromModule(CnOtaGetCurrentModule, EditBuffer.FileName);
  if Result = nil then
    Result := CnOtaGetSourceEditorFromModule(CnOtaGetCurrentModule);
{$ENDIF}
{$ENDIF}
end;

// 取 IOTAEditBuffer 接口
function CnOtaGetEditBuffer: TCnEditBufferInterface;
{$IFDEF DELPHI_OTA}
var
  iEditorServices: IOTAEditorServices;
{$ENDIF}
begin
{$IFDEF STAND_ALONE}
  Result := nil;
{$ELSE}
{$IFDEF DELPHI_OTA}
  QuerySvcs(BorlandIDEServices, IOTAEditorServices, iEditorServices);
  if iEditorServices <> nil then
  begin
    Result := iEditorServices.GetTopBuffer;
    Exit;
  end;
  Result := nil;
{$ENDIF}
{$IFDEF LAZARUS}
  if SourceEditorManagerIntf <> nil then
    Result := SourceEditorManagerIntf.ActiveEditor
  else
    Result := nil;
{$ENDIF}
{$ENDIF}
end;

// 取指定行的源代码，行号以 1 开始，返回结果在 Delphi 下为 Ansi/Unicode，非 UTF8，在 Lazarus 下为 Utf8
// 注：该函数可能会取到上一行结尾的 #13#10 和本行尾部的 #13，外部要做兼容处理
function CnOtaGetLineText(LineNum: Integer; EditBuffer: TCnEditBufferInterface;
  Count: Integer): string;
{$IFDEF DELPHI_OTA}
var
  L1, L2: Integer;
  Reader: IOTAEditReader;
  View: IOTAEditView;
  OutStr: AnsiString;
{$ENDIF}
{$IFDEF LAZARUS}
var
  I: Integer;
  List: TStringList;
{$ENDIF}
begin
  Result := '';
{$IFNDEF STAND_ALONE}
  if LineNum < 1 then
  begin
    Count := Count + LineNum - 1;
    LineNum := 1;
  end;
  if Count <= 0 then Exit;

  if not Assigned(EditBuffer) then
    EditBuffer := CnOtaGetEditBuffer;
{$IFDEF DELPHI_OTA}
  if LineNum >= EditBuffer.GetLinesInBuffer then Exit;
{$ENDIF}
{$IFDEF LAZARUS}
  if LineNum >= EditBuffer.Lines.Count then Exit;
{$ENDIF}

  if Assigned(EditBuffer) then
  begin
{$IFDEF DELPHI_OTA}
    View := EditBuffer.TopView;
    if Assigned(View) then
    begin
      L1 := View.CharPosToPos(OTACharPos(0, LineNum));
      L2 := View.CharPosToPos(OTACharPos(csMaxLineLength, Min(LineNum +
        Count - 1, EditBuffer.GetLinesInBuffer)));
      SetLength(OutStr , L2 - L1);
      Reader := EditBuffer.CreateReader;
      try
        Reader.GetText(L1, PAnsiChar(OutStr), L2 - L1);
      finally
        Reader := nil;
      end;
      {$IFDEF UNICODE}
      Result := ConvertEditorTextToTextW(OutStr);
      {$ELSE}
      Result := string(ConvertEditorTextToText(OutStr));
      {$ENDIF}

    {$IFDEF UNICODE}
      // 此函数在 D2009 下 Result 长度不对，需要 TrimRight
      Result := TrimRight(Result);
    {$ENDIF}
    end;
{$ENDIF}
{$IFDEF LAZARUS}
    List := TStringList.Create;
    try
      for I := 0 to Count - 1 do
        List.Add(EditBuffer.Lines[LineNum - 1 + I]);
      Result := List.Text;
    finally
      List.Free;
    end;
{$ENDIF}
  end;
{$ENDIF}
end;

// 根据文件名返回编辑器中打开的第一个 EditView，未打开时如 ForceOpen 为 True 则尝试打开，否则返回 nil
function CnOtaGetTopOpenedEditViewFromFileName(const FileName: string;
  ForceOpen: Boolean): TCnEditViewSourceInterface;
{$IFDEF DELPHI_OTA}
var
  Editor: IOTAEditor;
  SrcEditor: IOTASourceEditor;
{$ENDIF}
begin
  Result := nil;
{$IFDEF LAZARUS}
  Result := CnOtaGetEditor(FileName);
  if (Result = nil) and ForceOpen then
    CnOtaOpenFile(FileName);
{$ENDIF}

{$IFDEF DELPHI_OTA}
  Editor := CnOtaGetEditor(FileName);
  if (Editor = nil) and not ForceOpen then
    Exit;

  if not CnOtaOpenFile(FileName) then
    Exit;

  if not Supports(Editor, IOTASourceEditor, SrcEditor) then
    Exit;

  if SrcEditor.EditViewCount = 0 then
    Exit;

  Result := SrcEditor.EditViews[0];
{$ENDIF}
end;

// 取当前的窗体设计器
function CnOtaGetFormDesigner({$IFDEF DELPHI_OTA} FormEditor: IOTAFormEditor {$ENDIF}): TCnIDEDesigner;
{$IFDEF DELPHI_OTA}
var
  NTAFormEditor: INTAFormEditor;
{$ENDIF}
begin
{$IFNDEF STAND_ALONE}
{$IFDEF DELPHI_OTA}
  if not Assigned(FormEditor) then
    FormEditor := CnOtaGetFormEditorFromModule(CnOtaGetCurrentModule);

  if (FormEditor = nil) or not IsVCLFormEditor(FormEditor) then
  begin
    Result := nil;
    Exit;
  end;
  QuerySvcs(FormEditor, INTAFormEditor, NTAFormEditor);
  if NTAFormEditor <> nil then
  begin
    Result := NTAFormEditor.GetFormDesigner;
    Exit;
  end;
{$ENDIF}
{$IFDEF LAZARUS}
  if FormEditingHook <> nil then
  begin
    Result := FormEditingHook.GetCurrentDesigner;
    Exit;
  end;
{$ENDIF}
{$ENDIF}
  Result := nil;
end;

// 取工程版本号字符串
function CnOtaGetProjectVersion(Project: TCnIDEProjectInterface): string;
var
  Options: TCnIDEProjectOptionsInterface;
begin
  Result := '';

  Options := CnOtaGetActiveProjectOptions(Project);
  if not Assigned(Options) then
    Exit;

  try
    if Project = nil then
      Project := CnOtaGetCurrentProject;
{$IFDEF DELPHI_OTA}
{$IFDEF VERSIONINFO_PER_CONFIGURATION}
    Result := Format('%d.%d.%d.%d',
      [StrToIntDef(VarToStr(CnOtaGetProjectCurrentBuildConfigurationValue(Project, 'VerInfo_MajorVer')), 0),
      StrToIntDef(VarToStr(CnOtaGetProjectCurrentBuildConfigurationValue(Project, 'VerInfo_MinorVer')), 0),
      StrToIntDef(VarToStr(CnOtaGetProjectCurrentBuildConfigurationValue(Project, 'VerInfo_Release')), 0),
      StrToIntDef(VarToStr(CnOtaGetProjectCurrentBuildConfigurationValue(Project, 'VerInfo_Build')), 0)]);
{$ELSE}
    Result := Format('%d.%d.%d.%d',
      [StrToIntDef(VarToStr(Options.GetOptionValue('MajorVersion')), 0),
      StrToIntDef(VarToStr(Options.GetOptionValue('MinorVersion')), 0),
      StrToIntDef(VarToStr(Options.GetOptionValue('Release')), 0),
      StrToIntDef(VarToStr(Options.GetOptionValue('Build')), 0)]);
{$ENDIF}
{$ENDIF}

{$IFDEF LAZARUS}
    // TODO: 实在找不到如何拿
    Result := '0.0.0.0';
{$ENDIF}
  except
    ;
  end;
end;

// 取当前工程选项
function CnOtaGetActiveProjectOptions(Project: TCnIDEProjectInterface): TCnIDEProjectOptionsInterface;
begin
{$IFNDEF STAND_ALONE}
  if Assigned(Project) then
  begin
{$IFDEF LAZARUS}
    Result := Project.LazCompilerOptions;
{$ELSE}
    Result := Project.ProjectOptions;
{$ENDIF}
    Exit;
  end;

  Project := CnOtaGetCurrentProject;
  if Assigned(Project) then
  begin
{$IFDEF LAZARUS}
    Result := Project.LazCompilerOptions;
{$ELSE}
    Result := Project.ProjectOptions;
{$ENDIF}
  end
  else
{$ENDIF}
    Result := nil;
end;

// 获取指定工程所包含的源码文件完整路径名称并放入 Sources，如不指定工程则用当前工程，返回是否获取成功
function CnOtaGetProjectSourceFiles(Sources: TStrings;
  IncludeDpr: Boolean; Project: TCnIDEProjectInterface): Boolean;
var
  I: Integer;
begin
  Result := False;
  Sources.Clear;

  if Project = nil then
    Project := CnOtaGetCurrentProject;
  if Project = nil then
    Exit;

{$IFDEF LAZARUS}
  if IncludeDpr and IsSourceModule(Project.MainFile.Filename) then
    Sources.Add(Project.MainFile.Filename);

  for I := 0 to Project.FileCount - 1 do
  begin
    if Project.Files[I].IsPartOfProject and IsSourceModule(Project.Files[I].FileName) then
      Sources.Add(Project.Files[I].FileName);
  end;
{$ENDIF}

{$IFDEF DELPHI_OTA}
  if IncludeDpr and IsSourceModule(Project.FileName) then
    Sources.Add(Project.FileName);
{$IFDEF BDS}
  if IncludeDpr and not IsDpr(Project.FileName) then
    Sources.Add(_CnChangeFileExt(Project.FileName, '.dpr'));
{$ENDIF}

  for I := 0 to Project.GetModuleCount - 1 do
  begin
    if IsSourceModule(Project.GetModule(I).FileName) then
      Sources.Add(Project.GetModule(I).FileName);
  end;
{$ENDIF}

  Result := Sources.Count > 0;
end;

// 删除选中的文本
procedure CnOtaDeleteCurrentSelection;
var
  EditView: TCnEditViewSourceInterface;
{$IFDEF DELPHI_OTA}
  EditBlock: IOTAEditBlock;
{$ENDIF}
begin
  EditView := CnOtaGetTopMostEditView;
  if not Assigned(EditView) then
    Exit;

{$IFDEF DELPHI_OTA}
  EditBlock := EditView.Block;
  if Assigned(EditBlock) then
    EditBlock.Delete;
{$ENDIF}

{$IFDEF LAZARUS}
  if EditView.SelStart <> EditView.SelEnd then
    EditView.ReplaceText(EditView.BlockBegin, EditView.BlockEnd, '');
{$ENDIF}
end;

// 取当前工程组
function CnOtaGetProjectGroup: TCnIDEProjectGroupInterface;
{$IFDEF DELPHI_OTA}
var
  IModuleServices: IOTAModuleServices;
{$IFNDEF BDS}
  IModule: IOTAModule;
  I: Integer;
{$ENDIF}
{$ENDIF}
begin
{$IFDEF DELPHI_OTA}
  QuerySvcs(BorlandIDEServices, IOTAModuleServices, IModuleServices);
{$IFDEF BDS}
  Result := IModuleServices.MainProjectGroup;
{$ELSE}
  if IModuleServices <> nil then
  begin
    for I := 0 to IModuleServices.ModuleCount - 1 do
    begin
      IModule := IModuleServices.Modules[I];
      if Supports(IModule, IOTAProjectGroup, Result) then
        Exit;
    end;
  end;
  Result := nil;
{$ENDIF}
{$ENDIF}

{$IFDEF LAZARUS}
  if ProjectGroupManager <> nil then
    Result := ProjectGroupManager.CurrentProjectGroup
  else
    Result := nil;
{$ENDIF}
end;

// 取当前工程组文件名
function CnOtaGetProjectGroupFileName: string;
{$IFDEF DELPHI_OTA}
var
  IModuleServices: IOTAModuleServices;
  IModule: IOTAModule;
  IProjectGroup: IOTAProjectGroup;
  I: Integer;
{$ENDIF}
begin
  Result := '';
{$IFDEF LAZARUS}
  if ProjectGroupManager <> nil then
    Result := ProjectGroupManager.CurrentProjectGroup.FileName;
{$ENDIF}
{$IFDEF DELPHI_OTA}
  IModuleServices := BorlandIDEServices as IOTAModuleServices;
  if IModuleServices = nil then Exit;

  IProjectGroup := nil;
  for I := 0 to IModuleServices.ModuleCount - 1 do
  begin
    IModule := IModuleServices.Modules[I];
    if IModule.QueryInterface(IOTAProjectGroup, IProjectGroup) = S_OK then
      Break;
  end;
  // Delphi 5 does not return the file path when querying IOTAProjectGroup directly
  if IProjectGroup <> nil then
    Result := IModule.FileName;
{$ENDIF}
end;

// 取工程的源码文件 dpr/dpk
function CnOtaGetProjectSourceFileName(Project: TCnIDEProjectInterface): string;
{$IFNDEF PROJECT_FILENAME_DPR}
var
  I: Integer;
{$ENDIF}
begin
  Result := '';
  if Project = nil then
    Project := CnOtaGetCurrentProject;
  if Project = nil then
    Exit;

{$IFDEF DELPHI_OTA}
{$IFDEF PROJECT_FILENAME_DPR}
  // D567 下 Project 的 FileName 就是 dpr/dpk
  if IsDpr(Project.FileName) or IsDpk(Project.FileName) then
    Result := Project.FileName;
{$ELSE}
  // 跳过 bdsproj/dproj，找 dpr/dpk
  for I := 0 to Project.GetModuleFileCount - 1 do
  begin
    if IsDpr(Project.GetModuleFileEditor(I).FileName) or
      IsDpk(Project.GetModuleFileEditor(I).FileName) then
    begin
      Result := Project.GetModuleFileEditor(I).FileName;
      Exit;
    end;
  end;
{$ENDIF}
{$ENDIF}

{$IFDEF LAZARUS}
  Result := Project.MainFile.Filename;
{$ENDIF}
end;

// 取工程资源
function CnOtaGetProjectResource(Project: TCnIDEProjectInterface): TCnIDEProjectResourceInterface;
{$IFDEF DELPHI_OTA}
var
  I: Integer;
  IEditor: IOTAEditor;
{$ENDIF}
begin
{$IFDEF DELPHI_OTA}
  for I:= 0 to Project.GetModuleFileCount - 1 do
  begin
    IEditor := Project.GetModuleFileEditor(I);
    if Supports(IEditor, IOTAProjectResource, Result) then
      Exit;
  end;
{$ENDIF}

{$IFDEF LAZARUS}
  if Project = nil then
    Project := CnOtaGetCurrentProject;
  if Project <> nil then
  begin
    Result := Project.Resources;
    Exit;
  end;
{$ENDIF}
  Result := nil;
end;

// 取第一个工程
function CnOtaGetProject: TCnIDEProjectInterface;
{$IFDEF DELPHI_OTA}
var
  IModuleServices: IOTAModuleServices;
  IModule: IOTAModule;
  I: Integer;
{$ENDIF}
begin
{$IFDEF DELPHI_OTA}
  QuerySvcs(BorlandIDEServices, IOTAModuleServices, IModuleServices);
  if IModuleServices <> nil then
  begin
    for I := 0 to IModuleServices.ModuleCount - 1 do
    begin
      IModule := IModuleServices.Modules[I];
      if Supports(IModule, IOTAProject, Result) then
        Exit;
    end;
  end;
{$ENDIF}
{$IFDEF LAZARUS}
  Result := CnOtaGetCurrentProject;
{$ENDIF}
  Result := nil;
end;

// 返回单元名称
function CnOtaGetUnitName(Editor: TCnSourceEditorInterface): string;
begin
{$IFDEF STAND_ALONE}
  Result := '';
{$ELSE}
  Result := _CnExtractFileName(Editor.FileName);
{$ENDIF}
end;

// 返回窗体编辑器设计窗体组件
function CnOtaGetRootComponentFromEditor(Editor: TCnIDEFormEditor): TComponent;
{$IFDEF DELPHI_OTA}
var
  Component: IOTAComponent;
  NTAComponent: INTAComponent;
{$ENDIF}
begin
{$IFDEF DELPHI_OTA}
  if Assigned(Editor) and IsVCLFormEditor(Editor) then
  begin
    try
      Component := Editor.GetRootComponent;
    except
      // 打开某些文件时会出错（Delphi5）
      Result := nil;
      Exit;
    end;

    if Assigned(Component) and QuerySvcs(Component, INTAComponent,
      NTAComponent) then
    begin
      Result := NTAComponent.GetComponent;
      Exit;
    end;
  end;
  Result := nil;
{$ENDIF}

{$IFDEF LAZARUS}
  Result := Editor.Form;
{$ENDIF}
end;

// 取当前窗体编辑器
function CnOtaGetCurrentFormEditor: TCnIDEFormEditor;
{$IFDEF DELPHI_OTA}
var
  Module: IOTAModule;
{$ENDIF}
begin
{$IFDEF DELPHI_OTA}
  Module := CnOtaGetCurrentModule;
  if Assigned(Module) then
  begin
    Result := CnOtaGetFormEditorFromModule(Module);
    Exit;
  end;
  Result := nil;
{$ENDIF}

{$IFDEF LAZARUS}
  if (SourceEditorManagerIntf <> nil) and (SourceEditorManagerIntf.ActiveEditor <> nil) then
    Result := LazarusIDE.GetDesignerForProjectEditor(SourceEditorManagerIntf.ActiveEditor, True) as TCnIDEFormEditor;
{$ENDIF}
end;

// 在编辑器中退格
procedure CnOtaEditBackspace(Many: Integer);
var
{$IFDEF DELPHI_OTA}
  EditPosition: IOTAEditPosition;
{$ENDIF}
  EditView: TCnEditViewSourceInterface;
begin
{$IFDEF DELPHI_OTA}
  EditPosition := CnOtaGetEditPosition;
  if Assigned(EditPosition) then
  begin
    EditPosition.BackspaceDelete(Many);
    EditView := CnOtaGetTopMostEditView;
    if Assigned(EditView) then
      EditView.Paint;
  end;
{$ENDIF}
{$IFDEF LAZARUS}
  EditView := CnOtaGetTopMostEditView;
  if EditView <> nil then
    CnLazEditBackspaceDelete(EditView, Many);
{$ENDIF}
end;

// 在编辑器中删除
procedure CnOtaEditDelete(Many: Integer);
var
{$IFDEF DELPHI_OTA}
  EditPosition: IOTAEditPosition;
{$ENDIF}
  EditView: TCnEditViewSourceInterface;
begin
{$IFDEF DELPHI_OTA}
  EditPosition := CnOtaGetEditPosition;
  if Assigned(EditPosition) then
  begin
    EditPosition.Delete(Many);
    EditView := CnOtaGetTopMostEditView;
    if Assigned(EditView) then
      EditView.Paint;
  end;
{$ENDIF}
{$IFDEF LAZARUS}
  EditView := CnOtaGetTopMostEditView;
  if EditView <> nil then
    CnLazEditDelete(EditView, Many);
{$ENDIF}
end;

// 获得当前编辑器块缩进宽度
function CnOtaGetBlockIndent: Integer;
var
  V: Integer;
{$IFDEF DELPHI_OTA}
  EditOptions: IOTAEditOptions;
{$ENDIF}
{$IFDEF LAZARUS}
  Editor: TSourceEditorInterface;

  function ReadBlockIndentFromObject(Obj: TObject): Integer;
  begin
    // BlockIndent 属性若非 published，RTTI 读不到，返回 0 由外层回退
    Result := StrToIntDef(GetPropValue(Obj, 'BlockIndent'), 0);
  end;

{$ENDIF}
begin
{$IFDEF DELPHI_OTA}
  EditOptions := CnOtaGetEditOptions;
  if Assigned(EditOptions) then
    Result := EditOptions.GetBlockIndent
  else
    Result := 2;
{$ENDIF}

{$IFDEF LAZARUS}
  Result := 0;

  // 1、IDE 编辑器设置（不依赖编辑器控件实例）
  try
    if IDEEditorOptions <> nil then
      Result := ReadBlockIndentFromObject(IDEEditorOptions);
  except
    Result := 0;
  end;

  // 2、回退：当前活动编辑器的 SynEdit 控件
  if Result <= 0 then
  begin
    Editor := nil;
    if SourceEditorManagerIntf <> nil then
      Editor := SourceEditorManagerIntf.ActiveEditor;
    if Editor <> nil then
    begin
      try
        if Editor.EditorControl <> nil then
          Result := ReadBlockIndentFromObject(Editor.EditorControl);
      except
        Result := 0;
      end;
    end;
  end;

  // 3、兜底默认值
  if Result <= 0 then
    Result := 2;
{$ENDIF}
end;

// 取得所有工程列表
procedure CnOtaGetProjectList(const List: TCnIDEInterfaceList);
var
{$IFDEF DELPHI_OTA}
  IModuleServices: IOTAModuleServices;
  IModule: IOTAModule;
  IProject: IOTAProject;
{$ENDIF}
{$IFDEF LAZARUS}
  ProjectGroup: TCnIDEProjectGroupInterface;
  Target: TPGCompileTarget;
{$ENDIF}
  I: Integer;
begin
  if not Assigned(List) then
    Exit;

{$IFDEF DELPHI_OTA}
  QuerySvcs(BorlandIDEServices, IOTAModuleServices, IModuleServices);
  if IModuleServices <> nil then
  begin
    for I := 0 to IModuleServices.ModuleCount - 1 do
    begin
      IModule := IModuleServices.Modules[I];
      if Supports(IModule, IOTAProject, IProject) then
        List.Add(IProject);
    end;
  end;
{$ENDIF}
{$IFDEF LAZARUS}
  // 如果没 ProjectGroup，则返回当前活动工程
  ProjectGroup := CnOtaGetProjectGroup;
  if ProjectGroup = nil then
  begin
    if CnOtaGetCurrentProject <> nil then
      List.Add(Pointer(CnOtaGetCurrentProject));
  end
  else
  begin
    // 如果有 ProjectGroup 则遍历其 Target 返回符合的类型
    for I := 0 to ProjectGroup.TargetCount - 1 do
    begin
      Target := ProjectGroup.Targets[I];
      if (Target.TargetType in [ttProject, ttPackage]) then
        List.Add(Pointer(Target));
    end;
  end;
{$ENDIF}
end;

// 取当前的 EditControl 控件
function CnOtaGetCurrentEditControl: TWinControl;
{$IFDEF DELPHI_OTA}
var
{$IFDEF USE_CODEEDITOR_SERVICE}
  CES: INTACodeEditorServices;
{$ELSE}
  EditWindow: TCustomForm;
  Comp: TComponent;
{$ENDIF}
{$ENDIF}
begin
{$IFDEF DELPHI_OTA}
{$IFDEF USE_CODEEDITOR_SERVICE}
  if Supports(BorlandIDEServices, INTACodeEditorServices, CES) then
    Result := CES.GetTopEditor
  else
    Result := nil;
{$ELSE}
  EditWindow := CnOtaGetCurrentEditWindow;
  if EditWindow <> nil then
  begin
    Comp := FindComponentByClassName(EditWindow, 'TEditControl', 'Editor');
    if (Comp <> nil) and (Comp is TWinControl) then
    begin
      Result := TWinControl(Comp);
      Exit;
    end;
  end;
  Result := nil;
{$ENDIF}
{$ENDIF}
{$IFDEF LAZARUS}
  if (SourceEditorManagerIntf <> nil) and (SourceEditorManagerIntf.ActiveEditor <> nil) then
    Result := SourceEditorManagerIntf.ActiveEditor.EditorControl
  else
    Result := nil;
{$ENDIF}
end;

// 取当前行源代码
function CnOtaGetCurrLineText(var Text: string; var LineNo: Integer;
  var CharIndex: Integer; View: TCnEditViewSourceInterface): Boolean;
var
  L1, L2: Integer;
{$IFDEF DELPHI_OTA}
  Reader: IOTAEditReader;
  EditBuffer: IOTAEditBuffer;
  EditPos: TOTAEditPos;
  CharPos: TOTACharPos;
  OutStr: AnsiString;
{$ENDIF}
{$IFDEF LAZARUS}
  P: TPoint;
{$ENDIF}
begin
  Result := False;
  if not Assigned(View) then
    View := CnOtaGetTopMostEditView;
  if not Assigned(View) then Exit;

{$IFDEF DELPHI_OTA}
  EditPos := View.CursorPos;
  View.ConvertPos(True, EditPos, CharPos);
  LineNo := CharPos.Line;
  CharIndex := CharPos.CharIndex;

  EditBuffer := View.Buffer;
  L1 := CnOtaEditPosToLinePos(OTAEditPos(1, LineNo), EditBuffer.TopView);
  if (LineNo >= View.Buffer.GetLinesInBuffer) then
    L2 := CnOtaEditPosToLinePos(OTAEditPos(High(SmallInt), LineNo + 1), EditBuffer.TopView)
  else
    L2 := CnOtaEditPosToLinePos(OTAEditPos(1, LineNo + 1), EditBuffer.TopView) - 2;
  SetLength(OutStr, L2 - L1);
  Reader := EditBuffer.CreateReader;
  try
    Reader.GetText(L1, PAnsiChar(OutStr), L2 - L1);
  finally
    Reader := nil;
  end;
  {$IFDEF UNICODE}
  Text := TrimRight(ConvertEditorTextToTextW(OutStr));
  {$ELSE}
  Text := TrimRight(string(ConvertEditorTextToText(OutStr)));
  {$ENDIF}
  Result := True;
{$ENDIF}

{$IFDEF LAZARUS}
  P := View.CursorTextXY;
  LineNo := P.Y;                 // 行号，1 开始
  CharIndex := P.X - 1;          // 行内位置，0 开始，与 Delphi 版语义一致
  if (LineNo >= 1) and (LineNo <= View.Lines.Count) then
  begin
    Text := TrimRight(View.Lines[LineNo - 1]);   // UTF-8，已去行尾空白
    Result := True;
  end;
{$ENDIF}
end;

{$IFDEF LAZARUS}

// Lazarus：取列表项对应工程的文件完整路径
function CnOtaGetLazProjectFileName(Item: TObject): string;
begin
  Result := '';
  if Item = nil then
    Exit;

  if Item is TLazProject then
    Result := TLazProject(Item).ProjectInfoFile
  else if Item is TPGCompileTarget then
    Result := TPGCompileTarget(Item).Filename;
end;

// Lazarus：取列表项对应工程的显示名
function CnOtaGetLazProjectDisplayName(Item: TObject): string;
begin
  Result := '';
  if Item = nil then
    Exit;

  if Item is TLazProject then
    Result := ExtractFileName(TLazProject(Item).ProjectInfoFile)
  else if Item is TPGCompileTarget then
    Result := ExtractFileName(TPGCompileTarget(Item).Filename);
end;

// Lazarus：取列表项对应工程的全部源文件
function CnOtaGetLazProjectFiles(Item: TObject; Files: TStrings;
  OnlyPartOfProject: Boolean): Boolean;
var
  I: Integer;
begin
  Result := False;
  if (Item = nil) or (Files = nil) then
    Exit;

  if Item is TLazProject then
  begin
    // 无工程组：当前活动工程，直接遍历内存中的文件表
    for I := 0 to TLazProject(Item).FileCount - 1 do
      if (not OnlyPartOfProject
        or TLazProject(Item).Files[I].IsPartOfProject) then
        Files.Add(TLazProject(Item).Files[I].Filename);
    Result := True;
  end
  else if Item is TPGCompileTarget then
  begin
    // 有工程组：走 Target 的文件表（惰性加载——活动工程取内存，
    // 非活动工程由其解析 .lpi/.lpk 得到；返回的已是工程内文件）
    for I := 0 to TPGCompileTarget(Item).FileCount - 1 do
      Files.Add(TPGCompileTarget(Item).Files[I]);
    Result := True;
  end;
end;

// Lazarus: Get the packages currently opened in package editors. The package
// editor form class name is fixed to TPackageEditorForm. Its LazPackage
// property is public (no RTTI), so the official interface method
// PackageEditingInterface.GetPackageOfEditorItem is used instead: the IDE
// itself checks the form type and returns the package. Note that the interface
// method may return nil for non package editor forms.
function CnOtaGetOpenedLazPackages(Pkgs: TList): Integer;
var
  I: Integer;
  F: TCustomForm;
  Pkg: TObject;
begin
  Result := 0;
  if (Pkgs = nil) or (PackageEditingInterface = nil) then
    Exit;

  for I := 0 to Screen.CustomFormCount - 1 do
  begin
    F := Screen.CustomForms[I];
    if (F <> nil) and F.ClassNameIs('TPackageEditorForm') and F.Visible then
    begin
      Pkg := PackageEditingInterface.GetPackageOfEditorItem(F);
      if (Pkg is TIDEPackage) and (TIDEPackage(Pkg).Filename <> '') then
      begin
        Pkgs.Add(Pkg);
        Inc(Result);
      end;
    end;
  end;
end;

// Lazarus: Get the .lpk file full path of an opened package object.
function CnOtaGetLazPackageFileName(Item: TObject): string;
begin
  Result := '';
  if Item is TIDEPackage then
    Result := TIDEPackage(Item).Filename;
end;

// Lazarus: Get the file list of an opened package. The first item is the
// .lpk file itself, followed by the real units and include files in the
// package. LFM/LRS and virtual units are excluded.
function CnOtaGetLazPackageFiles(Item: TObject; Files: TStrings): Boolean;
var
  I: Integer;
  Pkg: TIDEPackage;
  PkgFile: TLazPackageFile;
begin
  Result := False;
  if (Item = nil) or (Files = nil) then
    Exit;

  if Item is TIDEPackage then
  begin
    Pkg := TIDEPackage(Item);
    if Pkg.Filename <> '' then
      Files.Add(Pkg.Filename);

    for I := 0 to Pkg.FileCount - 1 do
    begin
      PkgFile := Pkg.Files[I];
      if (PkgFile <> nil) and (PkgFile.Filename <> '') and
        (PkgFile.FileType in [pftUnit, pftMainUnit, pftInclude]) then
        Files.Add(PkgFile.Filename);
    end;
    Result := True;
  end;
end;

{$ENDIF}

// 取当前工程组中工程数，无工程组返回 -1
function CnOtaGetProjectCountFromGroup: Integer;
begin
  Result := -1;
  if CnOtaGetProjectGroup <> nil then
  begin
{$IFDEF DELPHI_OTA}
    Result := CnOtaGetProjectGroup.GetProjectCount;
{$ENDIF}
{$IFDEF LAZARUS}
    Result := CnOtaGetProjectGroup.TargetCount;
{$ENDIF}
  end;
end;

{$IFNDEF CNWIZARDS_MINIMUM}

// 封装的获取当前光标下的标识符以及索引号的函数
function CnOtaGeneralGetCurrPosToken(var Token: TCnIdeTokenString; var CurrIndex: Integer;
  CheckCursorOutOfLineEnd: Boolean; FirstSet, CharSet: TAnsiCharSet {$IFDEF DELPHI_OTA};
  EditView: IOTAEditView {$ENDIF}): Boolean;
{$IFDEF LAZARUS}
var
  View: TCnEditViewSourceInterface;
  WT: WideString;
  WPos, WStart, WEnd, X, Y, Cnt, BW: Integer;
  P: PAnsiChar;

  function IsIdentChar(C: WideChar; First: Boolean): Boolean;
  begin
    if Ord(C) <= 255 then
    begin
      if First then
        Result := (C in ['A'..'Z', 'a'..'z', '_']) or (AnsiChar(C) in FirstSet)
      else
        // 和 Delphi 扫描时统一用 FirstSet + CharSet，标识符中间字符两侧字符集都要认
        Result := (C in ['A'..'Z', 'a'..'z', '_', '0'..'9']) or (AnsiChar(C) in CharSet)
          or (AnsiChar(C) in FirstSet);
    end
    else
      Result := True; // 宽字符（汉字等）默认算标识符字符，同 Delphi 宽字符标识符语义
  end;
{$ENDIF}
begin
{$IFDEF DELPHI_OTA}
{$IFDEF UNICODE}
  {$IFDEF DELPHI110_ALEXANDRIA_UP}
  Result := CnOtaGetCurrPosTokenW(Token, CurrIndex, CheckCursorOutOfLineEnd,
    FirstSet, CharSet, EditView, _SUPPORT_WIDECHAR_IDENTIFIER, True, False); // D110 以上改成固定宽度了
  {$ELSE}
  Result := CnOtaGetCurrPosTokenW(Token, CurrIndex, CheckCursorOutOfLineEnd,
    FirstSet, CharSet, EditView, _SUPPORT_WIDECHAR_IDENTIFIER, True, True); // 使用精确模式来计算字符宽度
{$ENDIF}
{$ELSE}
  {$IFDEF IDE_STRING_ANSI_UTF8}
  Result := CnOtaGetCurrPosTokenUtf8(Token, CurrIndex, CheckCursorOutOfLineEnd,
    FirstSet, CharSet, EditView, _SUPPORT_WIDECHAR_IDENTIFIER, True);
  {$ELSE}
  Result := CnOtaGetCurrPosToken(Token, CurrIndex, CheckCursorOutOfLineEnd,
    FirstSet, CharSet, EditView, _SUPPORT_WIDECHAR_IDENTIFIER);
  {$ENDIF}
{$ENDIF}
{$ENDIF}

{$IFDEF LAZARUS}
  Result := False;
  Token := '';
  CurrIndex := 0;

  View := CnOtaGetTopMostEditView;
  if View = nil then
    Exit;
  Y := View.CursorTextXY.Y;
  X := View.CursorTextXY.X; // 1 基 UTF8 字节列
  if (Y < 1) or (Y > View.Lines.Count) or (X < 1) then
    Exit;

  // 行文本转 UTF16，再把光标字节列换算成行内 0 基 UTF16 偏移
  //（CursorTextXY.X 是 1 基 UTF8 字节列，光标位于该列字节之前，见 srceditorintf 的注释）
  WT := CnUtf8DecodeToWideString(AnsiString(View.Lines[Y - 1]));
  if WT = '' then
    Exit;

  // 光标左侧的字节数是 X - 1，按整字符累计得到光标左侧的 UTF16 字符数
  P := PAnsiChar(AnsiString(View.Lines[Y - 1]));
  Cnt := 0;
  WPos := 0;
  while (P^ <> #0) and (Cnt < X - 1) do
  begin
    BW := GetByteWidthFromUtf8(P);
    if BW = 4 then
      Inc(WPos, 2) // UTF8-MB4 对应 UTF16 代理对，占两个 WideChar
    else
      Inc(WPos);
    Inc(P, BW);
    Inc(Cnt, BW); // 按字节累计，X 为 1 基字节列
  end;
  // 未扫满光标左侧的字节数说明光标已越过行尾
  if CheckCursorOutOfLineEnd and (Cnt < X - 1) then
    Exit;

  // 与 Delphi 的 CnOtaGetCurrPosTokenW 保持一致：以光标左侧字符为起点，
  // 先向左、再向右按标识符字符扩展，最后校验整个词的首字符。
  // 这样 ABC|（光标紧贴标识符末尾）与 FORM|1（左侧字母、右侧数字）都能正确识别
  WStart := WPos; // 0 基：光标左侧的 UTF16 字符数
  CurrIndex := 0;
  while (WStart > 0) and IsIdentChar(WT[WStart], False) do
  begin
    Dec(WStart);
    Inc(CurrIndex);
  end;
  Inc(WStart); // 转成 1 基的 Token 起始索引
  WEnd := WStart;
  while (WEnd <= Length(WT)) and IsIdentChar(WT[WEnd], False) do
    Inc(WEnd);

  Token := Copy(WT, WStart, WEnd - WStart);
  // 词首必须是合法标识符起始字符（数字只能出现在中间），否则不当作标识符
  if (Token <> '') and not IsIdentChar(Token[1], True) then
    Token := '';
  Result := Token <> '';
{$ENDIF}
end;

{$ENDIF}

// 取当前光标下的字符，允许偏移量
function CnOtaGetCurrChar(OffsetX: Integer; View: TCnEditViewSourceInterface): Char;
var
  CharIndex: Integer;
  LineText: string;
  LineNo: Integer;
begin
  Result := #0;
  if (View = nil) or (View = CnOtaGetTopMostEditView) then
  begin
    if CnOtaGetCurrLineText(LineText, LineNo, CharIndex) then
    begin
      CharIndex := CharIndex + OffsetX + 1;
      if (CharIndex > 0) and (CharIndex <= Length(LineText)) then
        Result := LineText[CharIndex];
    end;
  end
  else if CnOtaGetCurrLineText(LineText, LineNo, CharIndex, View) then
  begin
    CharIndex := CharIndex + OffsetX + 1;
    if (CharIndex > 0) and (CharIndex <= Length(LineText)) then
      Result := LineText[CharIndex];
  end;
end;

{$IFNDEF CNWIZARDS_MINIMUM}

function _DeleteCurrToken(DelLeft, DelRight: Boolean; FirstSet: TAnsiCharSet;
  CharSet: TAnsiCharSet): Boolean;
var
  Token: TCnIdeTokenString; // Ansi/Wide/Wide
  CurrIndex: Integer;       // Ansi/Wide/Wide
  MoveToRightCount: Integer;    // 从光标处移至右端所需的 Col，不用移到左
  BkspDelLeftCount, BkspDelRightCount: Integer;  // 从光标退格删到左与从右退格删到光标所需的字符数
{$IFDEF DELPHI_OTA}
  EditPos: IOTAEditPosition;
{$ENDIF}
{$IFDEF LAZARUS}
  View: TCnEditViewSourceInterface;
  Utf8Line: AnsiString;
  P: PAnsiChar;
  Y, X, Cnt, BW: Integer;
  WPos: Integer;            // 光标左侧的 UTF16 字符数（0 基偏移）
  WStartPos, WEndPos: Integer; // Token 起止的行内 0 基 UTF16 偏移
  ColStart, ColEnd, ColCursor: Integer; // 对应的 1 基 UTF8 逻辑列

  function Utf16OffToUtf8Col(const AUtf8Line: AnsiString; WOff: Integer): Integer;
  {* 行内 0 基 UTF16 偏移转 1 基 UTF8 逻辑列，超出行尾则停在行尾后一列}
  var
    PP: PAnsiChar;
    W: Integer;
  begin
    Result := 1;
    PP := PAnsiChar(AUtf8Line);
    W := 0;
    while (PP^ <> #0) and (W < WOff) do
    begin
      BW := GetByteWidthFromUtf8(PP);
      if BW = 4 then
        Inc(W, 2) // UTF8-MB4 对应 UTF16 代理对，占两个 WideChar
      else
        Inc(W);
      Inc(PP, BW);
      Inc(Result);
    end;
  end;
{$ENDIF}
begin
  Result := False;
  if CnOtaGeneralGetCurrPosToken(Token, CurrIndex, True, FirstSet, CharSet
    {$IFDEF DELPHI_OTA}, nil {$ENDIF}) then
  begin
{$IFDEF DELPHI_OTA}
    EditPos := CnOtaGetEditPosition;
    if not Assigned(EditPos) then
      Exit;

    // MoveRelative: 0  Ansi/Utf8/Utf8
    // BackspaceDelete: Wide/Wide/Wide
{$IFDEF BDS}
    // 2005 以上的，包括 2009，移动光标都要求 UTF8 偏移量，删除字符都要求 WideChar 偏移量
    MoveToRightCount := CalcUtf8LengthFromWideString(PWideChar(Copy(Token, CurrIndex + 1, MaxInt)));
{$ELSE}
    // D567 下标识符无双字节字符，直接运算就行
    MoveToRightCount := Length(Token) - CurrIndex;
{$ENDIF}
    BkspDelLeftCount := CurrIndex;
    BkspDelRightCount := Length(Token) - CurrIndex;

    if DelLeft and DelRight then
    begin
      EditPos.MoveRelative(0, MoveToRightCount);
      EditPos.BackspaceDelete(BkspDelLeftCount + BkspDelRightCount);
    end
    else if DelLeft and (CurrIndex > 0) then
      EditPos.BackspaceDelete(BkspDelLeftCount)
    else if DelRight and (CurrIndex < Length(Token) - 1) then
    begin
      EditPos.MoveRelative(0, MoveToRightCount);
      EditPos.BackspaceDelete(BkspDelRightCount);
    end;
{$ENDIF}

{$IFDEF LAZARUS}
    View := CnOtaGetTopMostEditView;
    if View = nil then
      Exit;
    Y := View.CursorTextXY.Y;
    X := View.CursorTextXY.X; // 1 基 UTF8 字节列
    if (Y < 1) or (Y > View.Lines.Count) or (X < 1) then
      Exit;

    // 与 CnOtaGeneralGetCurrPosToken 同法，把光标字节列换算成行内 0 基 UTF16 偏移
    //（光标左侧的字节数是 X - 1）
    Utf8Line := View.Lines[Y - 1];
    WPos := 0;
    Cnt := 0;
    P := PAnsiChar(Utf8Line);
    while (P^ <> #0) and (Cnt < X - 1) do
    begin
      BW := GetByteWidthFromUtf8(P);
      if BW = 4 then
        Inc(WPos, 2)
      else
        Inc(WPos);
      Inc(P, BW);
      Inc(Cnt, BW);
    end;

    // CurrIndex 为光标前 token 内字符数，token 起点 0 基偏移 = WPos - CurrIndex
    WStartPos := WPos - CurrIndex;
    WEndPos := WStartPos + Length(Token); // token 尾字符后一位置
    if WStartPos < 0 then
      Exit;
    ColCursor := Utf16OffToUtf8Col(Utf8Line, WPos);
    ColStart := Utf16OffToUtf8Col(Utf8Line, WStartPos);
    ColEnd := Utf16OffToUtf8Col(Utf8Line, WEndPos);

    // Token 必在单行内，按行列区间替换删除
    if DelLeft and DelRight then
      View.ReplaceText(Point(ColStart, Y), Point(ColEnd, Y), '')
    else if DelLeft and (CurrIndex > 0) then
      View.ReplaceText(Point(ColStart, Y), Point(ColCursor, Y), '')
    else if DelRight and (CurrIndex < Length(Token) - 1) then
      View.ReplaceText(Point(ColCursor, Y), Point(ColEnd, Y), '');
{$ENDIF}
    Result := True;
  end;
end;

// 删除当前光标下的标识符
function CnOtaDeleteCurrToken(FirstSet: TAnsiCharSet = [];
  CharSet: TAnsiCharSet = []): Boolean;
begin
  Result := _DeleteCurrToken(True, True, FirstSet, CharSet);
end;

// 删除当前光标下的标识符左半部分
function CnOtaDeleteCurrTokenLeft(FirstSet: TAnsiCharSet = [];
  CharSet: TAnsiCharSet = []): Boolean;
begin
  Result := _DeleteCurrToken(True, False, FirstSet, CharSet);
end;

// 删除当前光标下的标识符右半部分
function CnOtaDeleteCurrTokenRight(FirstSet: TAnsiCharSet = [];
  CharSet: TAnsiCharSet = []): Boolean;
begin
  Result := _DeleteCurrToken(False, True, FirstSet, CharSet);
end;

{$ENDIF}

// 使用 NTA 方法取当前行源代码。速度快，但取回的文本是将 Tab 扩展成空格的。
// 如果使用 ConvertPos 来转换成 EditPos 可能会有问题。直接将 CharIndex + 1
// 赋值给 EditPos.Col 即可
// D7 及以下取到的是AnsiString，CharIndex 是 CursorPos.Col（编辑器中状态栏的 Col） - 1，一致。
//   可以直接根据 CharIndex 处理 Text
// BDS 非 Unicode 下取到的是 UTF8 格式的 AnsiString，CharIndex 是 CursorPos.Col（UTF8 格式的 Col） - 1，和编辑器中状态栏显示的 Ansi Col 对不上号
//   也可以直接根据 CharIndex 处理 Text，但要注意双字节字符变成了仨字节
// Unicode IDE 下取得的是 UTF16 字符串，CharIndex 是 CursorPos.Col（编辑器中状态栏的 Col）- 1，和编辑器中状态栏显示的一致
//   如果要根据 CharIndex 处理 Text，则需要将 Text 转换为 AnsiString
// AnsiString[CharIndex] 字符是光标左边那个字符
{
  以如下表格为准：
                      获取的 Text 格式   CharIndex(CursorPos.Col - 1) 编辑器状态栏的真实列状况（Ansi）   ConvertPos 得到的 TOTACharPos

  Delphi5/6/7         Ansi               同左、一致                   同左、与 CursorPos 一致            Ansi

  Delphi 2005~2007    Ansi with UTF8     同左、与 UTF8 一致           Ansi、与 UTF8 不一致               Utf8

  Delphi 2009~        UTF16              Ansi、与 UTF16 不一致        同左 Ansi、与 CursorPos 一致       Ansi？（混乱）
                                                                      与 UTF16 不一致
}
function CnNtaGetCurrLineText(var Text: string; var LineNo: Integer;
  var CharIndex: Integer; ActualPosWhenEmpty: Boolean): Boolean;
{$IFNDEF STAND_ALONE}
var
{$IFDEF DELPHI_OTA}
  EditControl: TControl;
  View: IOTAEditView;
{$ENDIF}
{$IFDEF LAZARUS}
  P: TPoint;
{$ENDIF}
{$ENDIF}
begin
  Result := False;
{$IFDEF DELPHI_OTA}
  EditControl := GetCurrentEditControl;
  View := CnOtaGetTopMostEditView;
  if (EditControl <> nil) and (View <> nil) then
  begin
    Text := GetStrProp(EditControl, 'LineText');
    // LineText 在 D5~D7 下为 AnsiString，CharIndex 也是 Ansi 位置。
    // 在 D2005~2007 下是包含 UTF8 字符的 AnsiString，CursorPos.Col 是 Utf8 位置，
    // 所以 CharIndex 在 D2005~2007 下也是 Utf8 偏移。
    // 在 D2009 以上直接是 UnicodeString。但 CursorPos.Col 在 Unicode IDE 中是 Ansi 位置，
    // 所以比较需要将 LineText 转成 Ansi 后才能进行

    if ActualPosWhenEmpty and (Text = '') then
    begin
      CharIndex := View.CursorPos.Col - 1;
      // 无文字时本来 CharIndex 为 0，但根据参数决定是否使用真实的光标位置
    end
    else
    begin
{$IFDEF UNICODE}
      // 转换成 Ansi 长度来计算，不直接转 AnsiString 以避免英文平台丢字符
      CharIndex := Min(View.CursorPos.Col - 1,
        CalcAnsiDisplayLengthFromWideString(PWideChar(Text), @IDEWideCharIsWideLength));
{$ELSE}
      CharIndex := Min(View.CursorPos.Col - 1, Length(Text));
{$ENDIF}
    end;

    LineNo := View.CursorPos.Line;
    Result := True;
  end;
{$ENDIF}

{$IFDEF LAZARUS}
  Text := '';
  LineNo := 0;
  CharIndex := 0;
  if (SourceEditorManagerIntf = nil) or (SourceEditorManagerIntf.ActiveEditor = nil) then
    Exit;

  P := SourceEditorManagerIntf.ActiveEditor.CursorTextXY;
  LineNo := P.Y;
  if (LineNo >= 1) and (LineNo <= SourceEditorManagerIntf.ActiveEditor.Lines.Count) then
    Text := SourceEditorManagerIntf.ActiveEditor.Lines[LineNo - 1];

  // CursorTextXY 的 X 是逻辑列（1 基），转 0 基字符位置
  CharIndex := P.X - 1;
  if (CharIndex < 0) and ActualPosWhenEmpty then
    CharIndex := 0;
  if (CharIndex < 0) and (Length(Text) = 0) then
    CharIndex := 0;
  if CharIndex > Length(Text) then
    CharIndex := Length(Text);
  Result := True;
{$ENDIF}
end;

{$IFNDEF LAZARUS}
{$IFDEF DELPHI_OTA}

// 取 IOTAEditPosition 接口
function CnOtaGetEditPosition: IOTAEditPosition;
var
  iEditBuffer: IOTAEditBuffer;
begin
  iEditBuffer := CnOtaGetEditBuffer;
  if iEditBuffer <> nil then
  begin
    Result := iEditBuffer.GetEditPosition;
    Exit;
  end;
  Result := nil;
end;

// 取指定编辑器最前端的 IOTAEditView 接口
function CnOtaGetTopMostEditView(SourceEditor: IOTASourceEditor): IOTAEditView;
var
  EditBuffer: IOTAEditBuffer;
begin
  if SourceEditor = nil then
    SourceEditor := CnOtaGetCurrentSourceEditor;
  if SourceEditor <> nil then
  begin
    QuerySvcs(SourceEditor, IOTAEditBuffer, EditBuffer);
    if EditBuffer <> nil then
    begin
      Result := EditBuffer.TopView;
      Exit;
    end
    else if SourceEditor.EditViewCount > 0 then
    begin
      Result := SourceEditor.EditViews[0];
      Exit;
    end;
  end;
  Result := nil;
end;

// 取指定 IOTAEditView 是否使用语法高亮
function CnOtaEditViewSupportsSyntaxHighlight(EditView: IOTAEditView): Boolean;
var
  Buffer: IOTAEditBuffer;
  Options: IOTABufferOptions;
begin
  Result := False;
  if EditView = nil then
    EditView := CnOtaGetTopMostEditView;

  if EditView <> nil then
  begin
    Buffer := EditView.GetBuffer;
    if Buffer <> nil then
    begin
      Options := Buffer.GetBufferOptions;
      if Options <> nil then
        Result := Options.GetSyntaxHighlight;
    end;
  end;
end;

// 取当前最前端的 IOTAEditActions 接口
function CnOtaGetTopMostEditActions: IOTAEditActions;
var
  EditView: IOTAEditView;
begin
  EditView := CnOtaGetTopMostEditView;
  if EditView <> nil then
  begin
    QuerySvcs(EditView, IOTAEditActions, Result);
    Exit;
  end;
  Result := nil;
end;

// 取当前模块
function CnOtaGetCurrentModule: IOTAModule;
var
  iModuleServices: IOTAModuleServices;
begin
  QuerySvcs(BorlandIDEServices, IOTAModuleServices, iModuleServices);
  if iModuleServices <> nil then
  begin
    Result := iModuleServices.CurrentModule;
    Exit;
  end;
  Result := nil;
end;

// 取模块编辑器 (来自 GExperts Src 1.12)
function CnOtaGetFileEditorForModule(Module: IOTAModule; Index: Integer): IOTAEditor;
begin
  Result := nil;
  if not Assigned(Module) then Exit;
  try
    // BCB 5 下为一个简单的单元调用 GetModuleFileEditor(1) 会出错
    {$IFDEF BCB5}
    if IsCpp(Module.FileName) and (Module.GetModuleFileCount = 2) and (Index = 1) then
      Index := 2;
    {$ENDIF}
    Result := Module.GetModuleFileEditor(Index);
  except
    Result := nil; // 在 IDE 释放时，可能会有异常发生
  end;
end;

// 取窗体编辑器 (来自 GExperts Src 1.12)
function CnOtaGetFormEditorFromModule(const Module: IOTAModule): IOTAFormEditor;
var
  I: Integer;
  Editor: IOTAEditor;
  FormEditor: IOTAFormEditor;
begin
  if Assigned(Module) then
  begin
    for I := 0 to Module.GetModuleFileCount - 1 do
    begin
      Editor := CnOtaGetFileEditorForModule(Module, I);
      if Supports(Editor, IOTAFormEditor, FormEditor) then
      begin
        Result := FormEditor;
        Exit;
      end;
    end;
  end;
  Result := nil;
end;

// 取得窗体编辑器的容器控件或 DataModule 的容器，注意 DataModule 容器不一定是顶层窗口
function CnOtaGetDesignContainerFromEditor(FormEditor: IOTAFormEditor): TWinControl;
var
  Root: TComponent;
begin
  Result := nil;
  if FormEditor = nil then
    FormEditor := CnOtaGetCurrentFormEditor;
  if FormEditor = nil then
    Exit;

  { 支持为 Root 非 TWinControl 的设计对象取其 Container }
  Root := CnOtaGetRootComponentFromEditor(FormEditor);
  if Root = nil then
    Exit;

  // Root 也可能是 FMX 的 Form，如何拿其 Win 下的 Container？
  if Root is TWinControl then
  begin
    Result := Root as TWinControl;
    while Assigned(Result) and Assigned(Result.Parent) do
    begin
      Result := Result.Parent;
      if Result.ClassNameIs(SCnFormContainerFormClassName) then // 指定类名的容器
        Exit;
    end;
  end
  else if (Root is TDataModule) and (Root.Owner <> nil) and (Root.Owner is TWinControl) then
  begin
    // DataModule 实例的 Owner 是设计器容器 TDataModuleDesigner/TDataModuleForm
    Result := TWinControl(Root.Owner);
  end;
end;

// 取得当前窗体编辑器的容器控件或 DataModule 的容器，注意 DataModule 容器不一定是顶层窗口
function CnOtaGetCurrentDesignContainer: TWinControl;
begin
  if CurrentIsForm then
    Result := CnOtaGetDesignContainerFromEditor(CnOtaGetCurrentFormEditor)
  else
    Result := nil;
end;

// 取得当前窗体编辑器的已选择的组件
function CnOtaGetSelectedComponentFromCurrentForm(List: TList): Boolean;
var
  FormEditor: IOTAFormEditor;
  IComponent: IOTAComponent;
  Component: TComponent;
  I: Integer;
begin
  Result := False;
  if List = nil then
    Exit;
  List.Clear;

  FormEditor := CnOtaGetFormEditorFromModule(CnOtaGetCurrentModule);
  if not Assigned(FormEditor) then Exit;

  for I := 0 to FormEditor.GetSelCount - 1 do
  begin
    IComponent := FormEditor.GetSelComponent(I);
    if Assigned(IComponent) and Assigned(IComponent.GetComponentHandle) and
      (TObject(IComponent.GetComponentHandle) is TComponent) then
    begin
      Component := TObject(IComponent.GetComponentHandle) as TComponent;
      if Assigned(Component) then
        List.Add(Component);
    end;
  end;

  Result := List.Count > 0;
end;

// 取得当前窗体编辑器的已选择的控件
function CnOtaGetSelectedControlFromCurrentForm(List: TList): Boolean;
var
  FormEditor: IOTAFormEditor;
  IComponent: IOTAComponent;
  Component: TComponent;
  I: Integer;
begin
  Result := False;
  if List = nil then
    Exit;
  List.Clear;

  FormEditor := CnOtaGetFormEditorFromModule(CnOtaGetCurrentModule);
  if not Assigned(FormEditor) then Exit;

  for I := 0 to FormEditor.GetSelCount - 1 do
  begin
    IComponent := FormEditor.GetSelComponent(I);
    if Assigned(IComponent) and Assigned(IComponent.GetComponentHandle) and
      (TObject(IComponent.GetComponentHandle) is TComponent) then
    begin
      Component := TObject(IComponent.GetComponentHandle) as TComponent;
      if Assigned(Component) then
      begin
        if (Component is TControl) and Assigned(TControl(Component).Parent) then
          List.Add(Component);
{$IFDEF SUPPORT_FMX}
        if CnFmxIsInheritedFromControl(Component) then
        begin
          if Assigned(CnFmxGetControlParent(Component)) then
            List.Add(Component);
        end;
{$ENDIF}
      end;
    end;
  end;

  Result := List.Count > 0;
end;

// 取得当前窗体编辑器的已选择的组件的 IComponent 接口
function CnOtaGetSelectedComponentFromCurrentForm(List: TInterfaceList): Boolean;
var
  FormEditor: IOTAFormEditor;
  IComponent: IOTAComponent;
  Component: TComponent;
  I: Integer;
begin
  Result := False;
  if List = nil then
    Exit;
  List.Clear;

  FormEditor := CnOtaGetFormEditorFromModule(CnOtaGetCurrentModule);
  if not Assigned(FormEditor) then Exit;

  for I := 0 to FormEditor.GetSelCount - 1 do
  begin
    IComponent := FormEditor.GetSelComponent(I);
    if Assigned(IComponent) and Assigned(IComponent.GetComponentHandle) and
      (TObject(IComponent.GetComponentHandle) is TComponent) then
    begin
      Component := TObject(IComponent.GetComponentHandle) as TComponent;
      if Assigned(Component) then
          List.Add(IComponent);
    end;
  end;

  Result := List.Count > 0;
end;

// 取得当前窗体编辑器的已选择的控件的 IComponent 接口
function CnOtaGetSelectedControlFromCurrentForm(List: TInterfaceList): Boolean;
var
  FormEditor: IOTAFormEditor;
  IComponent: IOTAComponent;
  Component: TComponent;
  I: Integer;
begin
  Result := False;
  if List = nil then
    Exit;
  List.Clear;

  FormEditor := CnOtaGetFormEditorFromModule(CnOtaGetCurrentModule);
  if not Assigned(FormEditor) then Exit;

  for I := 0 to FormEditor.GetSelCount - 1 do
  begin
    IComponent := FormEditor.GetSelComponent(I);
    if Assigned(IComponent) and Assigned(IComponent.GetComponentHandle) and
      (TObject(IComponent.GetComponentHandle) is TComponent) then
    begin
      Component := TObject(IComponent.GetComponentHandle) as TComponent;
      if Assigned(Component) then
      begin
        if (Component is TControl) and Assigned(TControl(Component).Parent) then
          List.Add(IComponent);
{$IFDEF SUPPORT_FMX}
        if CnFmxIsInheritedFromControl(Component) then
        begin
          if Assigned(CnFmxGetControlParent(Component)) then
            List.Add(IComponent);
        end;
{$ENDIF}
      end;
    end;
  end;

  Result := List.Count > 0;
end;

// 显示指定模块的窗体 (来自 GExperts Src 1.2)
function CnOtaShowFormForModule(const Module: IOTAModule): Boolean;
var
  FormEditor: IOTAFormEditor;
begin
  Result := False;
  if Module = nil then Exit;
  FormEditor := CnOtaGetFormEditorFromModule(Module);
  if Assigned(FormEditor) then
  begin
    FormEditor.Show;
    Result := True;
  end;
end;

// 取当前设计器的类型，返回字符串 dfm 或 xfm
function CnOtaGetActiveDesignerType: string;
{$IFDEF COMPILER6_UP}
var
  Svcs: IOTAServices;
{$ENDIF}
begin
  Result := 'dfm';
{$IFDEF COMPILER6_UP}
  QuerySvcs(BorlandIDEServices, IOTAServices, Svcs);
  if Assigned(Svcs) then
    Result := Svcs.GetActiveDesignerType;
{$ENDIF}
end;

// 显示当前设计窗体
procedure CnOtaShowDesignerForm;
{$IFDEF COMPILER6_UP}
var
  EditActions: IOTAEditActions;
{$ENDIF}
begin
  try
  {$IFDEF COMPILER6_UP}
    if (ComponentDesigner.ActiveRoot <> nil)
      and Assigned(ComponentDesigner.ActiveRoot.GetFormEditor) then
      ComponentDesigner.ActiveRoot.GetFormEditor.Show
    else
    begin
      if CurrentIsSource then
      begin
        // BDS 下 ComponentDesigner.ActiveRoot 为 nil，只能不顾后果地手工执行 IOTAEditActions.ToggleFormUnit
        EditActions := CnOtaGetEditActionsFromModule(nil);
        if EditActions <> nil then
          EditActions.ToggleFormUnit;
      end;
    end;
  {$ELSE}
    if Assigned(CompLib) and Assigned(CompLib.GetActiveForm)
      and (CompLib.GetActiveForm.GetFormEditor <> nil) then
      CompLib.GetActiveForm.GetFormEditor.Show;
  {$ENDIF}
  except
    ;
  end;
end;

// 取组件的名称
function CnOtaGetComponentName(Component: IOTAComponent; var Name: string): Boolean;
var
{$IFDEF COMPILER6_UP}
  CompIntf: INTAComponent;
{$ELSE}
  CompIntf: IComponent;
{$ENDIF}
begin
  Result := False;
{$IFDEF COMPILER6_UP}
  CompIntf := Component as INTAComponent;
{$ELSE}
  CompIntf := Component.GetIComponent;
{$ENDIF}
  Name := '';
  if CompIntf = nil then
    Exit
  else
  begin
  {$IFDEF COMPILER6_UP}
    Name := CompIntf.GetComponent.Name;
  {$ELSE}
    Name := CompIntf.Name;
  {$ENDIF}
    Result := True;
  end;
end;

// 如果组件是 TControl，返回其标题
function CnOtaGetComponentText(Component: IOTAComponent): string;
var
  NTAComp: INTAComponent;
begin
  NTAComp := Component as INTAComponent;
  Result := CnGetComponentText(NTAComp.GetComponent);
end;

// 根据文件名返回模块接口
function CnOtaGetModule(const FileName: string): IOTAModule;
var
  ModuleServices: IOTAModuleServices;
begin
  Result := nil;
  QuerySvcs(BorlandIDEServices, IOTAModuleServices, ModuleServices);
  if ModuleServices <> nil then
    Result := ModuleServices.FindModule(FileName);
end;

// 取当前工程中模块数，无工程返回 -1
function CnOtaGetModuleCountFromProject(Project: IOTAProject): Integer;
begin
  Result := -1;
  if Project <> nil then
    Result := Project.GetModuleCount;
end;

// 取当前工程中的第 Index 个模块信息，从 0 开始
function CnOtaGetModuleFromProjectByIndex(Project: IOTAProject; Index: Integer): IOTAModuleInfo;
begin
  if Project <> nil then
    Result := Project.GetModule(Index)
  else
    Result := nil;
end;

// 返回窗体设计器的格点也就是 Grid 的横竖步进像素数
function CnOtaGetFormDesignerGridOffset: TPoint;
var
  Svcs: IOTAServices;
begin
  Result.x := 0;
  Result.y := 0;
  try
    QuerySvcs(BorlandIDEServices, IOTAServices, Svcs);
    if Assigned(Svcs) then
    begin
      Result.x := Svcs.GetEnvironmentOptions.GetOptionValue('GridSizeX');
      Result.y := Svcs.GetEnvironmentOptions.GetOptionValue('GridSizeY');
    end;
  except
    ;
  end;
end;

// 以 OTA 的方式取当前的 EditWindow 下的 SubView 们的容器
function CnOtaGetCurrentEditWindowSubViewContainer: TWinControl;
var
  F: TCustomForm;
  C: TComponent;
begin
  Result := nil;
  F := CnOtaGetCurrentEditWindow(True);

  // TEditWindow 的 Components 里有个 CodePanel:TPanel，也有个 EditorPanel: TPanel，
  // 前者 Controls 下面有后者，后者下面才是各个 SubView
  if F <> nil then
  begin
    C := F.FindComponent('EditorPanel');
    if (C <> nil) and (C is TPanel) then
    begin
      Result := TWinControl(C);
      Exit;
    end;
  end;
end;

// 以 OTA 的方式取当前的 EditWindow 下的当前 SubView，如编辑器、设计器、CPU 等
function CnOtaGetCurrentEditWindowSubViewControl: TControl;
var
  I: Integer;
  F: TCustomForm;
  C: TComponent;
begin
  Result := nil;
  F := CnOtaGetCurrentEditWindow(True);

  // TEditWindow 的 Components 里有个 CodePanel:TPanel，也有个 EditorPanel: TPanel，
  // 前者 Controls 下面有后者，后者下面才是各个 SubView
  if F <> nil then
  begin
    C := F.FindComponent('EditorPanel');
    if (C <> nil) and (C is TPanel) then
    begin
      for I := TPanel(C).ControlCount - 1 downto 0 do
      begin
        if Pos('Cn', TPanel(C).Controls[I].Name) <> 1 then
        begin
          Result := TPanel(C).Controls[I];
          Exit;
        end;
      end;
    end;
  end;
end;

//设定项目配置值
procedure CnOtaSetProjectOptionValue(Options: IOTAProjectOptions; const AOption,
  AValue: string);
begin
  Assert(Options <> nil, ' Options can not be null');
  Options.Values[AOption] := AValue;
end;

// 获得项目的当前 Platform 值，返回字符串，如不支持此特性则返回空字符串
function CnOtaGetProjectPlatform(Project: IOTAProject): string;
begin
  Result := '';
{$IFDEF SUPPORT_CROSS_PLATFORM}
  if Project = nil then
    Project := CnOtaGetCurrentProject;
  if Project = nil then
    Exit;
  Result := Project.CurrentPlatform;
{$ENDIF}
end;

// 获得项目的当前 FrameworkType 值，返回字符串，如不支持此特性则返回空字符串
function CnOtaGetProjectFrameworkType(Project: IOTAProject): string;
begin
  Result := '';
{$IFDEF SUPPORT_CROSS_PLATFORM}
  if Project = nil then
    Project := CnOtaGetCurrentProject;
  if Project = nil then
    Exit;
  Result := Project.FrameworkType;
{$ENDIF}
end;

// 获得当前项目的当前 BuildConfiguration 中的属性值，返回字符串，如不支持此特性则返回空字符串
function CnOtaGetProjectCurrentBuildConfigurationValue(Project:IOTAProject;
  const APropName: string): string;
{$IFDEF SUPPORT_OTA_PROJECT_CONFIGURATION}
var
  POCS: IOTAProjectOptionsConfigurations;
  BC: IOTABuildConfiguration;
  I: Integer;
{$IFDEF SUPPORT_CROSS_PLATFORM}
  PS: string;
  PlatformConfig: IOTABuildConfiguration;
  Proj: IOTAProject;
  CurrPs: string;
{$ENDIF}
{$ENDIF}
begin
  Result := '';
{$IFDEF SUPPORT_OTA_PROJECT_CONFIGURATION}
  BC := nil;
  POCS := CnOtaGetActiveProjectOptionsConfigurations(Project);
  if POCS <> nil then
  begin
    for I := 0 to POCS.GetConfigurationCount - 1 do
    begin
      if POCS.GetConfiguration(I).GetName = POCS.GetActiveConfiguration.GetName then
      begin
        BC := POCS.GetConfiguration(I);
        Break;
      end;
    end;

    if BC <> nil then
    begin
{$IFDEF SUPPORT_CROSS_PLATFORM}
      Proj := Project;
      if Proj = nil then
        Proj := CnOtaGetCurrentProject;

      CurrPs := '';
      if Proj <> nil  then
      begin
        CurrPs := Proj.CurrentPlatform;
{$IFDEF DEBUG}
        CnDebugger.LogFmt('CnOtaGetProjectCurrentBuildConfigurationValue. Current Project Platform %s.', [CurrPs]);
{$ENDIF}
        for PS in BC.Platforms do
        begin
          PlatformConfig := BC.PlatformConfiguration[PS];
{$IFDEF DEBUG}
          CnDebugger.LogFmt('CnOtaGetProjectCurrentBuildConfigurationValue. Name %s, Platform %s, Value %s.',
            [APropName, PS, PlatformConfig.Value[APropName]]);
{$ENDIF}
          if PS = CurrPs then
            Result := PlatformConfig.Value[APropName];
        end;
      end;
{$ELSE}
      Result := BC.GetValue(APropName);
{$ENDIF}
    end;
  end;
{$ENDIF}
end;

// 设置当前项目的当前 BuildConfiguration 中的属性值
procedure CnOtaSetProjectCurrentBuildConfigurationValue(Project:IOTAProject;const APropName,
  AValue: string);
{$IFDEF SUPPORT_OTA_PROJECT_CONFIGURATION}
var
  POCS: IOTAProjectOptionsConfigurations;
  BC: IOTABuildConfiguration;
  I: Integer;
{$IFDEF SUPPORT_CROSS_PLATFORM}
  PS: string;
  PlatformConfig: IOTABuildConfiguration;
  Proj: IOTAProject;
  CurrPs: string;
{$ENDIF}
{$ENDIF}
begin
{$IFDEF SUPPORT_OTA_PROJECT_CONFIGURATION}
  BC := nil;
  POCS := CnOtaGetActiveProjectOptionsConfigurations(Project);

  if POCS <> nil then
  begin
    for I := 0 to POCS.GetConfigurationCount - 1 do
    begin
      if POCS.GetConfiguration(I).GetName = POCS.GetActiveConfiguration.GetName then
      begin
        BC := POCS.GetConfiguration(I);
        Break;
      end;
    end;

    if BC <> nil then
    begin
{$IFDEF SUPPORT_CROSS_PLATFORM}
      Proj := Project;
      if Proj = nil then
        Proj := CnOtaGetCurrentProject;

      CurrPs := '';
      if Proj <> nil  then
      begin
        CurrPs := Proj.CurrentPlatform;
        for PS in BC.Platforms do
        begin
          PlatformConfig := BC.PlatformConfiguration[PS];
          if PS = CurrPs then
          begin
{$IFDEF DEBUG}
          CnDebugger.LogFmt('CnOtaSetProjectCurrentBuildConfigurationValue. Name %s, Platform %s, Value %s.',
            [APropName, PS, AValue]);
{$ENDIF}
            PlatformConfig.SetValue(APropName, AValue);
            Exit;
          end;
        end;
      end;
{$ELSE}
      BC.SetValue(APropName, AValue);
{$ENDIF}
    end;
  end;
{$ENDIF}
end;

{$IFDEF SUPPORT_CROSS_PLATFORM}
// 获取 BuildConfiguration 的 Platforms 至 TStrings 中，以避免低版本与脚本不支持泛型的问题}
procedure CnOtaGetPlatformsFromBuildConfiguration(BuildConfig: IOTABuildConfiguration;
  Platforms: TStrings);
var
  S: string;
begin
  if (BuildConfig = nil) or (Platforms = nil) then
    Exit;

  Platforms.Clear;
  for S in BuildConfig.Platforms do
    Platforms.Add(S);
end;
{$ENDIF}

// 取得 IDE 设置变量名列表
procedure CnOtaGetOptionsNames(Options: IOTAOptions; List: TStrings;
  IncludeType: Boolean = True);
var
  Names: TOTAOptionNameArray;
  I: Integer;
begin
  List.Clear;
  Names := nil;
  if not Assigned(Options) then Exit;

  Names := Options.GetOptionNames;
  try
    for I := Low(Names) to High(Names) do
    begin
      if IncludeType then
        List.Add(Names[I].Name + ': ' + GetEnumName(TypeInfo(TTypeKind),
          Ord(Names[I].Kind)))
      else
        List.Add(Names[I].Name);
    end;
  finally
    Names := nil;
  end;
end;

function CnOtaGetOptionsNames(Options: IOTAOptions; IncludeType:
  Boolean = True): string;
var
  List: TStringList;
begin
  Result := '';
  List := TStringList.Create;
  try
    CnOtaGetOptionsNames(Options, List, IncludeType);
    Result := List.Text;
  finally
    List.Free;
  end;
end;

// 取当前工程组中的第 Index 个工程，从 0 开始
function CnOtaGetProjectFromGroupByIndex(Index: Integer): IOTAProject;
begin
  if CnOtaGetProjectGroup <> nil then
    Result := CnOtaGetProjectGroup.GetProject(Index)
  else
    Result := nil;
end;

// 获取当前工程组里所有工程中的源码文件并放入 Sources，返回是否获取成功
function CnOtaGetProjectGroupSourceFiles(Sources: TStrings;
  IncludeDpr: Boolean): Boolean;
var
  B: Boolean;
  I: Integer;
  G: IOTAProjectGroup;
  P: IOTAProject;
  SL: TStringList;
begin
  Result := False;
  G := CnOtaGetProjectGroup;
  if G <> nil then
  begin
    Sources.Clear;
    SL := TStringList.Create;
    try
      for I := 0 to G.ProjectCount - 1 do
      begin
        P := G.Projects[I];
        B := CnOtaGetProjectSourceFiles(SL, IncludeDpr, P);
        if B then
        begin
          Sources.AddStrings(SL);
          Result := True;
        end;
      end;
    finally
      SL.Free;
    end;
  end;
end;

// 取当前窗体名称
function CnOtaGetCurrentFormName: string;
var
  FormDesigner: IDesigner;
  AForm: TCustomForm;
  AFrame: TFrame;
begin
  Result := '';
  try
    FormDesigner := CnOtaGetFormDesigner;
    if FormDesigner = nil then Exit;
  {$IFDEF COMPILER6_UP}
    if FormDesigner.Root is TCustomForm then
    begin
      AForm := TCustomForm(FormDesigner.Root);
      Result := AForm.Name;
    end
    else
    if FormDesigner.Root is TFrame then
    begin
      AFrame := TFrame(FormDesigner.Root);
      Result := AFrame.Name;
    end;
  {$ELSE}
    if FormDesigner.GetRoot is TCustomForm then
    begin
      AForm := TCustomForm(FormDesigner.Form);
      Result := AForm.Name;
    end
    else
    if FormDesigner.GetRoot is TFrame then
    begin
      AFrame := TFrame(FormDesigner.GetRoot);
      Result := AFrame.Name;
    end;
  {$ENDIF}
  except
    ;
  end;
end;

// 取当前窗体文件名称
function CnOtaGetCurrentFormFileName: string;
var
  CurrentModule: IOTAModule;
begin
  CurrentModule := CnOtaGetCurrentModule;
  if Assigned(CurrentModule) then
    Result := _CnChangeFileExt(CurrentModule.FileName, '.dfm')
  else
    Result := '';
end;

// 取指定模块文件名，GetSourceEditorFileName 表示是否返回在代码编辑器中打开的文件
function CnOtaGetFileNameOfModule(Module: IOTAModule;
  GetSourceEditorFileName: Boolean): string;
var
  I: Integer;
  Editor: IOTAEditor;
  SourceEditor: IOTASourceEditor;
begin
  Result := '';
  if Assigned(Module) then
  begin
    if not GetSourceEditorFileName then
      Result := Module.FileName
    else
    begin
      for I := 0 to Module.GetModuleFileCount - 1 do
      begin
        Editor := Module.GetModuleFileEditor(I);
        if Supports(Editor, IOTASourceEditor, SourceEditor) then
        begin
          Result := Editor.FileName;
          Break;
        end;
      end;
    end;
  end;
end;

// 取当前模块文件名
function CnOtaGetFileNameOfCurrentModule(GetSourceEditorFileName: Boolean): string;
begin
  Result := CnOtaGetFileNameOfModule(CnOtaGetCurrentModule, GetSourceEditorFileName);
end;

// 取当前环境设置
function CnOtaGetEnvironmentOptions: IOTAEnvironmentOptions;
var
  Svcs: IOTAServices;
begin
  QuerySvcs(BorlandIDEServices, IOTAServices, Svcs);
  if Assigned(Svcs) then
    Result := Svcs.GetEnvironmentOptions
  else
    Result := nil;
end;

// 取当前环境的指定设置值
function CnOtaGetEnvironmentOptionValue(const OptionName: string): Variant;
var
  Svcs: IOTAServices;
begin
  QuerySvcs(BorlandIDEServices, IOTAServices, Svcs);
  if Assigned(Svcs) then
    Result := Svcs.GetEnvironmentOptions.GetOptionValue(OptionName)
  else
    Result := Null;
end;

// 设置当前环境的指定设置值
procedure CnOtaSetEnvironmentOptionValue(const OptionName: string; OptionValue: Variant);
var
  Svcs: IOTAServices;
begin
  QuerySvcs(BorlandIDEServices, IOTAServices, Svcs);
  if Assigned(Svcs) then
    Svcs.GetEnvironmentOptions.SetOptionValue(OptionName, OptionValue);
end;

// 取当前编辑器设置
function CnOtaGetEditOptions: IOTAEditOptions;
var
  Svcs: IOTAEditorServices;
begin
  QuerySvcs(BorlandIDEServices, IOTAEditorServices, Svcs);
  if Assigned(Svcs) then
  begin
  {$IFDEF COMPILER7_UP}
    if Assigned(Svcs.GetTopBuffer) then
      Result := Svcs.GetTopBuffer.EditOptions
    else if Svcs.EditOptionsCount > 0 then
      Result := Svcs.GetEditOptionsIndex(0)
    else
      Result := nil;
  {$ELSE}
    Result := Svcs.GetEditOptions;
  {$ENDIF}
  end
  else
    Result := nil;
end;

// 取当前工程指定选项
function CnOtaGetActiveProjectOption(const Option: string; var Value: Variant): Boolean;
var
  ProjectOptions: IOTAProjectOptions;
begin
  Result := False;
  Value := '';
  ProjectOptions := CnOtaGetActiveProjectOptions;
  if Assigned(ProjectOptions) then
  begin
    Value := ProjectOptions.Values[Option];
    Result := True;
  end;
end;

// 取当前包与组件服务
function CnOtaGetPackageServices: IOTAPackageServices;
begin
  if not QuerySvcs(BorlandIDEServices, IOTAPackageServices, Result) then
    Result := nil;
end;

{$IFDEF SUPPORT_OTA_PROJECT_CONFIGURATION}

// * 取当前工程配置选项，2009 后才有效
function CnOtaGetActiveProjectOptionsConfigurations
  (Project: IOTAProject = nil): IOTAProjectOptionsConfigurations;
var
  ProjectOptions: IOTAProjectOptions;
begin
  ProjectOptions := CnOtaGetActiveProjectOptions(Project);
  if ProjectOptions <> nil then
    if Supports(ProjectOptions, IOTAProjectOptionsConfigurations, Result) then
      Exit;

  Result := nil;
end;

{$ENDIF}

// 取环境设置中新建窗体的文件类型
function CnOtaGetNewFormTypeOption: TFormType;
var
  Options: IOTAEnvironmentOptions;
begin
  Result := ftUnknown;

  Options := CnOtaGetEnvironmentOptions;
  if not Assigned(Options) then Exit;

  case Options.Values['DFMAsText'] of
    -1: Result := ftText;
    0: Result := ftBinary;
  end;
end;

// 返回指定模块指定文件名的单元编辑器
function CnOtaGetSourceEditorFromModule(Module: IOTAModule; const FileName: string): IOTASourceEditor;
var
  I: Integer;
  IEditor: IOTAEditor;
  ISourceEditor: IOTASourceEditor;
begin
  if not Assigned(Module) then
  begin
    Result := nil;
    Exit;
  end;

  for I := 0 to Module.GetModuleFileCount - 1 do
  begin
    IEditor := CnOtaGetFileEditorForModule(Module, I);

    if Supports(IEditor, IOTASourceEditor, ISourceEditor) then
    begin
      if Assigned(ISourceEditor) then
      begin
        if (FileName = '') or SameFileName(ISourceEditor.FileName, FileName) then
        begin
          Result := ISourceEditor;
          Exit;
        end;
      end;
    end;
  end;
  Result := nil;
end;

// 返回指定模块指定文件名的编辑器
function CnOtaGetEditorFromModule(Module: IOTAModule; const FileName: string): IOTAEditor;
var
  I: Integer;
  Editor: IOTAEditor;
begin
  Assert(Assigned(Module));
  for I := 0 to Module.GetModuleFileCount - 1 do
  begin
    Editor := CnOtaGetFileEditorForModule(Module, I);
    if SameFileName(Editor.FileName, FileName) then
    begin
      Result := Editor;
      Exit;
    end;
  end;
  Result := nil;
end;

// 返回指定模块的 EditActions
function CnOtaGetEditActionsFromModule(Module: IOTAModule): IOTAEditActions;
var
  I: Integer;
  EditView: IOTAEditView;
  SourceEditor: IOTASourceEditor;
begin
  if Module = nil then
    Module := CnOtaGetCurrentModule;

  if Module <> nil then
  begin
    SourceEditor := CnOtaGetSourceEditorFromModule(Module);
    if SourceEditor = nil then
    begin
      Result := nil;
      Exit;
    end;

    for I := 0 to SourceEditor.GetEditViewCount - 1 do
    begin
      EditView := SourceEditor.GetEditView(I);
      if Supports(EditView, IOTAEditActions, Result) then
        Exit;
    end;
  end;
  Result := nil;
end;

// 用文本替换选中的文本
function CnOtaReplaceCurrentSelection(const Text: string; NoSelectionInsert:
  Boolean; KeepSelecting: Boolean; LineMode: Boolean): Boolean;
var
  EditView: IOTAEditView;
  EditBlock: IOTAEditBlock;
  EditPos, InsPos: TOTAEditPos;
  StartPos, EndPos: TOTACharPos;
  LinearPos: Integer;
  InsertLen: Integer;
begin
  Result := False;
  EditView := CnOtaGetTopMostEditView;
  if not Assigned(EditView) then
    Exit;

  EditBlock := EditView.Block;
  if not Assigned(EditBlock) or not EditBlock.IsValid then
  begin
    EditPos := EditView.CursorPos;
    EditView.ConvertPos(True, EditPos, StartPos);
    // 无选择区
    if not NoSelectionInsert then
      Exit;

    // 插入当前光标所在位置
    CnOtaInsertTextIntoEditor(Text);
  end
  else
  begin
    if LineMode then
    begin
      // 把块延伸到行头尾
      if not CnOtaGetBlockOffsetForLineMode(StartPos, EndPos, EditView) then
        Exit;

      CnOtaMoveAndSelectBlock(StartPos, EndPos, EditView);
{$IFDEF DEBUG}
//    CnDebugger.LogFmt('CnOtaReplaceCurrentSelection Line Selection %s', [EditBlock.Text]);
{$ENDIF}
    end;

    InsPos.Line := EditBlock.StartingRow;
    InsPos.Col := EditBlock.StartingColumn;

    EditView.ConvertPos(True, InsPos, StartPos); // 1 开始变成了 0 开始
    EditBlock.Delete;

    // EditBlock.Delete 后当前光标位置不确定，不能直接调用 CnOtaInsertTextIntoEditor
    // 来在当前光标位置处插入文本，否则可能产生插入位置偏差
    LinearPos := EditView.CharPosToPos(StartPos);
{$IFDEF UNICODE}
    CnOtaInsertTextIntoEditorAtPosW(Text, LinearPos);
{$ELSE}
    CnOtaInsertTextIntoEditorAtPos(Text, LinearPos);
{$ENDIF}
  end;

  EditBlock := nil;
  if KeepSelecting then
  begin
    // StartPos 此时是没选择区时的当前光标位置或有选择区的选择区头
    // InsertLen 参与线性偏移运算，是 Ansi(D7y以下) 或 Utf8 (D2007以上)的偏移。
{$IFDEF IDE_WIDECONTROL}
    InsertLen := Length(CnAnsiToUtf8(AnsiString(Text)));
{$ELSE}
    InsertLen := Length(Text);
{$ENDIF}

    LinearPos := EditView.CharPosToPos(StartPos); // 起始位置转为线性位置
    EndPos := EditView.PosToCharPos(LinearPos + InsertLen); // 线性位置加后转换为结束位置

{$IFDEF DEBUG}
//  CnDebugger.LogFmt('CnOtaReplaceCurrentSelection StartPos %d:%d. Linear %d. Insert Length %d. EndPos %d:%d',
//    [StartPos.Line, StartPos.CharIndex, LinearPos, InsertLen, EndPos.Line, EndPos.CharIndex]);
{$ENDIF}

    // 选中插入的内容，从 StartPos 到 EndPos 加线性位置
    CnOtaMoveAndSelectBlock(StartPos, EndPos, EditView);
  end;
  Result := True;
end;

// 用文本替换选中的文本，参数是 Utf8 的 Ansi 字符串，可在 D2005~2007 下使用
function CnOtaReplaceCurrentSelectionUtf8(const Utf8Text: AnsiString;
  NoSelectionInsert: Boolean; KeepSelecting: Boolean; LineMode: Boolean): Boolean;
var
  EditView: IOTAEditView;
  EditBlock: IOTAEditBlock;
  EditPos, InsPos: TOTAEditPos;
  StartPos, EndPos: TOTACharPos;
  LinearPos: Integer;
  InsertLen: Integer;
begin
  Result := False;
  EditView := CnOtaGetTopMostEditView;
  if not Assigned(EditView) then
    Exit;

  EditBlock := EditView.Block;
  if not Assigned(EditBlock) or not EditBlock.IsValid then
  begin
    EditPos := EditView.CursorPos;
    EditView.ConvertPos(True, EditPos, StartPos);
    // 无选择区
    if not NoSelectionInsert then
      Exit;

    // 插入当前光标所在位置
    CnOtaInsertTextIntoEditorUtf8(Utf8Text);
  end
  else
  begin
    if LineMode then
    begin
      // 把块延伸到行头尾
      if not CnOtaGetBlockOffsetForLineMode(StartPos, EndPos, EditView) then
        Exit;

      CnOtaMoveAndSelectBlock(StartPos, EndPos, EditView);
{$IFDEF DEBUG}
//    CnDebugger.LogFmt('CnOtaReplaceCurrentSelection Line Selection %s', [EditBlock.Text]);
{$ENDIF}
    end;

    InsPos.Line := EditBlock.StartingRow;
    InsPos.Col := EditBlock.StartingColumn;

    EditView.ConvertPos(True, InsPos, StartPos); // 1 开始变成了 0 开始
    EditBlock.Delete;

    // EditBlock.Delete 后当前光标位置不确定，不能直接调用 CnOtaInsertTextIntoEditor
    // 来在当前光标位置处插入文本，否则可能产生插入位置偏差
    LinearPos := EditView.CharPosToPos(StartPos);
    CnOtaInsertTextIntoEditorAtPosUtf8(Utf8Text, LinearPos);
  end;

  EditBlock := nil;
  if KeepSelecting then
  begin
    // StartPos 此时是没选择区时的当前光标位置或有选择区的选择区头
    // InsertLen 参与线性偏移运算，是 Utf8 (D2007以上) 的偏移。
    InsertLen := Length(Utf8Text);
    LinearPos := EditView.CharPosToPos(StartPos); // 起始位置转为线性位置
    EndPos := EditView.PosToCharPos(LinearPos + InsertLen); // 线性位置加后转换为结束位置

{$IFDEF DEBUG}
//  CnDebugger.LogFmt('CnOtaReplaceCurrentSelection StartPos %d:%d. Linear %d. Insert Length %d. EndPos %d:%d',
//    [StartPos.Line, StartPos.CharIndex, LinearPos, InsertLen, EndPos.Line, EndPos.CharIndex]);
{$ENDIF}

    // 选中插入的内容，从 StartPos 到 EndPos 加线性位置
    CnOtaMoveAndSelectBlock(StartPos, EndPos, EditView);
  end;
  Result := True;
end;

{$IFNDEF CNWIZARDS_MINIMUM}

// 获取当前光标所在的类名或声明
function CnOtaGetCurrentOuterBlock: string;
var
  EditView: IOTAEditView;
  Stream: TMemoryStream;
  CharPos: TOTACharPos;
  EditPos: TOTAEditPos;
  Parser: TCnPasStructureParser;
  Vis: TTokenKind;
begin
  Result := '';
  EditView := CnOtaGetTopMostEditView;
  if EditView = nil then
    Exit;

  Parser := TCnPasStructureParser.Create;
  Stream := TMemoryStream.Create;
  try
    CnOtaSaveEditorToStream(EditView.Buffer, Stream);
    Parser.ParseSource(PAnsiChar(Stream.Memory),
      IsDpr(EditView.Buffer.FileName), False);
  finally
    Stream.Free;
  end;

  EditPos := EditView.CursorPos;
  EditView.ConvertPos(True, EditPos, CharPos);
  Result := string(Parser.FindCurrentDeclaration(CharPos.Line, CharPos.CharIndex, Vis));
  Parser.Free;
end;

{$IFDEF UNICODE}

var
  VirtualEditControlBitmap: TBitmap = nil;

// 使用 Canvas 的 TextWidth 来更精准计算宽字符串的 Ansi 子串长度
function CalcWideStringLengthFromAnsiOffsetOnCanvas(Text: PWideChar;
  AnsiOffset: Integer): Integer;
var
  C: array[0..1] of WideChar;
  Idx, WidthLimit: Integer;
begin
  Result := 0;
  if (Text <> nil) and (AnsiOffset > 0) then
  begin
    Idx := 0;

    // 同步编辑器字体过来
    if VirtualEditControlBitmap = nil then
    begin
      VirtualEditControlBitmap := TBitmap.Create;
      VirtualEditControlBitmap.Canvas.Font := EditControlWrapper.EditorBaseFont;
    end
    else
    begin
      if (VirtualEditControlBitmap.Canvas.Font.Name <> EditControlWrapper.EditorBaseFont.Name)
        or (VirtualEditControlBitmap.Canvas.Font.Size <> EditControlWrapper.EditorBaseFont.Size) then
        VirtualEditControlBitmap.Canvas.Font := EditControlWrapper.EditorBaseFont;
    end;

    WidthLimit := VirtualEditControlBitmap.Canvas.TextWidth('a');
    WidthLimit := WidthLimit + (WidthLimit shr 1);
    C[1] := #0;

    while (Text^ <> #0) and (Idx < AnsiOffset) do
    begin
      C[0] := Text^;
      if (Ord(C[0]) > $FF) and (VirtualEditControlBitmap.Canvas.TextWidth(C) > WidthLimit) then
        Inc(Idx, SizeOf(WideChar))
      else
        Inc(Idx, SizeOf(AnsiChar));

      Inc(Text);
      Inc(Result);
    end;
  end;
end;

//  使用 NTA 方法取当前行源代码的纯 Unicode 版本。速度快，但取回的文本是将 Tab 扩展成空格的。
//  不适用于 ConvertPos 转成 EditPos。只能将 CharIndex 转成 Ansi 后 + 1
//  赋值给 EditPos.Col。Utf16CharIndex 是当前光标在 Text 中的 Utf16 真实位置，0 开始。
function CnNtaGetCurrLineTextW(var Text: string; var LineNo: Integer;
  var Utf16CharIndex: Integer; PreciseMode: Boolean): Boolean;
var
  EditControl: TControl;
  View: IOTAEditView;
  AnsiCharIndex: Integer;
begin
  Result := False;
  EditControl := GetCurrentEditControl;
  View := CnOtaGetTopMostEditView;
  if (EditControl <> nil) and (View <> nil) then
  begin
    Text := GetStrProp(EditControl, 'LineText');

    // CursorPos 在 Unicode IDE 下反映的是 Ansi（非 UTF8）方式的列，
    // 需要把 string 转成 Ansi 后才能得到光标对应到 Text 中的真实位置
    AnsiCharIndex := View.CursorPos.Col - 1;
    if not PreciseMode then
      Utf16CharIndex := CalcWideStringDisplayLengthFromAnsiOffset(PWideChar(Text),
        AnsiCharIndex, False, @IDEWideCharIsWideLength)
    else
      Utf16CharIndex := CalcWideStringLengthFromAnsiOffsetOnCanvas(PWideChar(Text),
        AnsiCharIndex);

    LineNo := View.CursorPos.Line;
    Result := True;
  end;
end;

{$ENDIF}

// 返回 SourceEditor 当前行信息
function CnOtaGetCurrLineInfo(var LineNo, CharIndex, LineLen: Integer): Boolean;
var
  LineText: string;
begin
  Result := CnNtaGetCurrLineText(LineText, LineNo, CharIndex);
  if Result then
    LineLen := Length(LineText);
end;

// 判断一字符串是否是合法的标识符，SupportUnicodeIdent 为 True 时只在 Unicode 环境下调用
function _IsValidIdent(const Ident: string; SupportUnicodeIdent: Boolean): Boolean;
begin
  if SupportUnicodeIdent then
    Result := IsValidIdentW(Ident)
  else
    Result := IsValidIdent(Ident);
end;

// 判断一宽字符串是否是合法的标识符
function _IsValidIdentWide(const Ident: WideString; SupportUnicodeIdent: Boolean): Boolean;
begin
  if SupportUnicodeIdent then
    Result := IsValidIdentWide(Ident)
  else
    Result := IsValidIdent(string(Ident));
end;

// 取当前光标下的标识符及光标在标识符中的索引号，速度较快
function CnOtaGetCurrPosToken(var Token: string; var CurrIndex: Integer;
  CheckCursorOutOfLineEnd: Boolean; FirstSet, CharSet: TAnsiCharSet;
  EditView: IOTAEditView; SupportUnicodeIdent: Boolean): Boolean;
var
  LineNo: Integer;
  CharIndex: Integer;
  LineText: string;
  AnsiText: AnsiString;
  I: Integer;
{$IFDEF IDE_STRING_ANSI_UTF8}
  Utf8Text: AnsiString;
{$ENDIF}

  function _IsValidIdentChar(C: AnsiChar; First: Boolean): Boolean;
  begin
    if (FirstSet = []) and (CharSet = []) then
    begin
      if SupportUnicodeIdent then
        Result := IsValidIdentChar(Char(C), First) or (Ord(C) > 127)
      else
        Result := IsValidIdentChar(Char(C), First);
    end
    else
      Result := CharInSet(Char(C), FirstSet + CharSet);
  end;

begin
  Token := '';
  CurrIndex := 0;
  Result := False;

  if not Assigned(EditView) then
    EditView := CnOtaGetTopMostEditView;
  if (EditView <> nil) and CnNtaGetCurrLineText(LineText, LineNo, CharIndex) and
    (LineText <> '') then
  begin
    if CheckCursorOutOfLineEnd and CnOtaIsEditPosOutOfLine(EditView.CursorPos) then
      Exit;

    AnsiText := ConvertNtaEditorStringToAnsi(LineText);
{$IFDEF IDE_STRING_ANSI_UTF8}
    // 注意上面拿到的 CharIndex 在 D2005~2007 下是 Utf8 的，需要转换成 Ansi 的
    // TODO: 直接 Utf8 转 Ansi，暂不考虑代码页未设置导致丢字符的问题
    Utf8Text := Copy(LineText, 1, CharIndex);
    CharIndex := Length(CnUtf8ToAnsi(Utf8Text));
{$ENDIF}

    I := CharIndex;
    CurrIndex := 0;
    // 查找起始字符
    while (I > 0) and _IsValidIdentChar(AnsiText[I], False) do
    begin
      Dec(I);
      Inc(CurrIndex);
    end;
    Delete(AnsiText, 1, I);

    // 查找结束字符
    I := 1;
    while (I <= Length(AnsiText)) and _IsValidIdentChar(AnsiText[I], False) do
      Inc(I);
    Delete(AnsiText, I, MaxInt);
    Token := string(AnsiText);
  end;

  if Token <> '' then
  begin
    if CharInSet(Token[1], FirstSet) or _IsValidIdent(Token, SupportUnicodeIdent) then
      Result := True
    else
    begin
      // 如果又不是合法标识符，首字符也不对，那么删掉首字符试一试
      Delete(Token, 1, 1);
      if Token <> '' then
        if CharInSet(Token[1], FirstSet) or _IsValidIdent(Token, SupportUnicodeIdent) then
          Result := True
    end;
  end;

  if not Result then
    Token := '';
end;

function CnOtaGetCurrPosNumber(var Number: string; var CurrIndex: Integer;
  CheckCursorOutOfLineEnd: Boolean; EditView: IOTAEditView): Boolean;
var
  LineNo: Integer;
  CharIndex: Integer;
  LineText: string;
  AnsiText: AnsiString;
  I: Integer;
{$IFDEF IDE_STRING_ANSI_UTF8}
  Utf8Text: AnsiString;
{$ENDIF}
begin
  Number := '';
  CurrIndex := 0;
  Result := False;

  if not Assigned(EditView) then
    EditView := CnOtaGetTopMostEditView;
  if (EditView <> nil) and CnNtaGetCurrLineText(LineText, LineNo, CharIndex) and
    (LineText <> '') then
  begin
    if CheckCursorOutOfLineEnd and CnOtaIsEditPosOutOfLine(EditView.CursorPos) then
      Exit;

    AnsiText := ConvertNtaEditorStringToAnsi(LineText);
{$IFDEF IDE_STRING_ANSI_UTF8}
    // 注意上面拿到的 CharIndex 在 D2005~2007 下是 Utf8 的，需要转换成 Ansi 的
    // TODO: 直接 Utf8 转 Ansi，暂不考虑代码页未设置导致丢字符的问题
    Utf8Text := Copy(LineText, 1, CharIndex);
    CharIndex := Length(CnUtf8ToAnsi(Utf8Text));
{$ENDIF}

    I := CharIndex;
    CurrIndex := 0;
    // 查找起始字符
    while (I > 0) and IsValidNumberChar(Char(AnsiText[I])) do
    begin
      Dec(I);
      Inc(CurrIndex);
    end;
    Delete(AnsiText, 1, I);

    // 查找结束字符
    I := 1;
    while (I <= Length(AnsiText)) and IsValidNumberChar(Char(AnsiText[I])) do
      Inc(I);
    Delete(AnsiText, I, MaxInt);
    Number := string(AnsiText);
  end;

  if Number <> '' then
    Result := IsValidNumber(Number);

  if not Result then
    Number := '';
end;

{$IFDEF IDE_STRING_ANSI_UTF8}

// 取当前光标下的标识符及光标在标识符中的索引号，允许 Unicode 标识符，用于 2005 ~ 2007，
// 输出用 WideString，避免 Utf8 转 Ansi 的丢字符情形。
// CurrIndex 根据 IndexUsingWide 参数返回 Ansi 或 Wide 偏移
function CnOtaGetCurrPosTokenUtf8(var Token: WideString; var CurrIndex: Integer;
  CheckCursorOutOfLineEnd: Boolean; FirstSet, CharSet: TAnsiCharSet;
  EditView: IOTAEditView; SupportUnicodeIdent: Boolean; IndexUsingWide: Boolean): Boolean;
var
  LineNo: Integer;
  CharIndex: Integer;
  LineText: string;
  Utf8Text: AnsiString;
  WideText: WideString;
  I: Integer;

  function _IsValidIdentChar(C: WideChar; First: Boolean): Boolean;
  begin
    if (FirstSet = []) and (CharSet = []) then
    begin
      if SupportUnicodeIdent then
        Result := IsValidIdentChar(Char(C), First) or (Ord(C) > 127)
      else
        Result := IsValidIdentChar(Char(C), First);
    end
    else
      Result := CharInSet(Char(C), FirstSet + CharSet);
  end;

begin
  Token := '';
  CurrIndex := 0;
  Result := False;

  if not Assigned(EditView) then
    EditView := CnOtaGetTopMostEditView;

  if (EditView <> nil) and CnNtaGetCurrLineText(LineText, LineNo, CharIndex) and
    (LineText <> '') then
  begin
    if CheckCursorOutOfLineEnd and CnOtaIsEditPosOutOfLine(EditView.CursorPos) then
      Exit;

    // CharIndex 是 Utf8 位置，LineText 这里也是 Utf8，不能把 Utf8 转 Ansi，怕丢字符
    // 因此需要把 LineText 转 WideString，CharIndex 对应转 WideString 的 Index
    Utf8Text := Copy(LineText, 1, CharIndex);
    CharIndex := Length(Utf8Decode(Utf8Text));
    WideText := Utf8Decode(LineText);

    I := CharIndex;
    CurrIndex := 0;

    // 查找起始字符
    while (I > 0) and _IsValidIdentChar(WideText[I], False) do
    begin
      Dec(I);
      Inc(CurrIndex);
    end;
    Delete(WideText, 1, I);

    // 查找结束字符
    I := 1;
    while (I <= Length(WideText)) and _IsValidIdentChar(WideText[I], False) do
      Inc(I);
    Delete(WideText, I, MaxInt);
    Token := WideText;

    if not IndexUsingWide then
    begin
      // CurrIndex 是 WideString 的，需要转换回 Ansi 的
      WideText := Copy(WideText, 1, CurrIndex);
      CurrIndex := CalcAnsiDisplayLengthFromWideString(PWideChar(WideText));
    end;
  end;

  if Token <> '' then
  begin
    // 判断得到的 WideString 是否是合法的标识符
    if CharInSet(Char(Token[1]), FirstSet) or _IsValidIdentWide(Token, SupportUnicodeIdent) then
      Result := True;
  end;

  if not Result then
    Token := '';
end;

// 取当前光标下的数字及光标在数字中的索引号，用于 2005 ~ 2007，输出用 WideString。CurrIndex 0 开始。
function CnOtaGetCurrPosNumberUtf8(var Number: WideString; var CurrIndex: Integer;
  CheckCursorOutOfLineEnd: Boolean; EditView: IOTAEditView): Boolean;
var
  LineNo: Integer;
  CharIndex: Integer;
  LineText: string;
  Utf8Text: AnsiString;
  WideText: WideString;
  I: Integer;
begin
  Number := '';
  CurrIndex := 0;
  Result := False;

  if not Assigned(EditView) then
    EditView := CnOtaGetTopMostEditView;

  if (EditView <> nil) and CnNtaGetCurrLineText(LineText, LineNo, CharIndex) and
    (LineText <> '') then
  begin
    if CheckCursorOutOfLineEnd and CnOtaIsEditPosOutOfLine(EditView.CursorPos) then
      Exit;

    // CharIndex 是 Utf8 位置，LineText 这里也是 Utf8，不能把 Utf8 转 Ansi，怕丢字符
    // 因此需要把 LineText 转 WideString，CharIndex 对应转 WideString 的 Index
    Utf8Text := Copy(LineText, 1, CharIndex);
    CharIndex := Length(Utf8Decode(Utf8Text));
    WideText := Utf8Decode(LineText);

    I := CharIndex;
    CurrIndex := 0;

    // 查找起始字符
    while (I > 0) and (Ord(WideText[I]) < 127) and
      IsValidNumberChar(AnsiChar(WideText[I]), False) do
    begin
      Dec(I);
      Inc(CurrIndex);
    end;
    Delete(WideText, 1, I);

    // 查找结束字符
    I := 1;
    while (I <= Length(WideText)) and (Ord(WideText[I]) < 127) and
      IsValidNumberChar(AnsiChar(WideText[I]), False) do
      Inc(I);
    Delete(WideText, I, MaxInt);
    Number := WideText;
  end;

  if Number <> '' then
    Result := IsValidNumber(Number);

  if not Result then
    Number := '';
end;

{$ENDIF}

{$IFDEF UNICODE}

// 取当前光标下的标识符及光标在标识符中的索引号的 Unicode 版本，允许 Unicode 标识符
function CnOtaGetCurrPosTokenW(var Token: string; var CurrIndex: Integer;
  CheckCursorOutOfLineEnd: Boolean; FirstSet, CharSet: TCharSet;
  EditView: IOTAEditView; SupportUnicodeIdent: Boolean;
  IndexUsingWide: Boolean; PreciseMode: Boolean): Boolean;
var
  LineNo: Integer;
  CharIndex: Integer;
  LineText: string;
  AnsiText: AnsiString;
  I: Integer;

  function _IsValidIdentChar(C: Char; First: Boolean): Boolean;
  begin
    if (FirstSet = []) and (CharSet = []) then
    begin
      if SupportUnicodeIdent then
        Result := IsValidIdentChar(Char(C), First) or (Ord(C) > 127)
      else
        Result := IsValidIdentChar(Char(C), First);
    end
    else
      Result := CharInSet(Char(C), FirstSet + CharSet);
  end;

  function StrHasUnicodeChar(const S: string): Boolean;
  var
    I: Integer;
  begin
    Result := False;
    if Length(S) = 0 then
      Exit;
    for I := 0 to Length(S) - 1 do
    begin
      if Ord(S[I]) > 127 then
      begin
        Result := True;
        Exit;
      end;
    end;
  end;

begin
  Token := '';
  CurrIndex := 0;
  Result := False;

  if not Assigned(EditView) then
    EditView := CnOtaGetTopMostEditView;

  if (EditView <> nil) and CnNtaGetCurrLineTextW(LineText, LineNo, CharIndex,
     PreciseMode) and (LineText <> '') then
  begin
    if CheckCursorOutOfLineEnd then
    begin
      if StrHasUnicodeChar(LineText) then
      begin
        // CnOtaIsEditPosOutOfLine 的判断在当前行文字有宽字节字符时可能不准
        // 改用直接判断，两者都是 UTF16，可直接判断。
        if CharIndex > Length(LineText) then
          Exit;
      end
      else
      begin
        if CnOtaIsEditPosOutOfLine(EditView.CursorPos) then
          Exit;
      end;
    end;

    // CharIndex 是 Utf16 位置，可以直接计算
    I := CharIndex;
    CurrIndex := 0;
    // 查找起始字符
    while (I > 0) and _IsValidIdentChar(LineText[I], False) do
    begin
      Dec(I);
      Inc(CurrIndex);
    end;
    Delete(LineText, 1, I);

    // 查找结束字符
    I := 1;
    while (I <= Length(LineText)) and _IsValidIdentChar(LineText[I], False) do
      Inc(I);
    Delete(LineText, I, MaxInt);
    Token := LineText;

    if not IndexUsingWide then
    begin
      // CurrIndex 是 Utf16 的，需要转换回 Ansi 的
      AnsiText := ConvertNtaEditorStringToAnsi(Copy(Token, 1, CurrIndex), True);
      CurrIndex := Length(AnsiText);
    end;
  end;

  if Token <> '' then
  begin
    if CharInSet(Token[1], FirstSet) or _IsValidIdent(Token, SupportUnicodeIdent) then
      Result := True;
  end;

  if not Result then
    Token := '';
end;

// 取当前光标下的数字及光标在数字中的索引号的 Unicode 版本，可用于 2009 或以上，CurrIndex 0 开始。}
function CnOtaGetCurrPosNumberW(var Number: string; var CurrIndex: Integer;
  CheckCursorOutOfLineEnd: Boolean = True; EditView: IOTAEditView = nil): Boolean;
var
  LineNo: Integer;
  CharIndex: Integer;
  LineText: string;
  AnsiText: AnsiString;
  I: Integer;

  function StrHasUnicodeChar(const S: string): Boolean;
  var
    I: Integer;
  begin
    Result := False;
    if Length(S) = 0 then
      Exit;
    for I := 0 to Length(S) - 1 do
    begin
      if Ord(S[I]) > 127 then
      begin
        Result := True;
        Exit;
      end;
    end;
  end;

begin
  Number := '';
  CurrIndex := 0;
  Result := False;

  if not Assigned(EditView) then
    EditView := CnOtaGetTopMostEditView;

  if (EditView <> nil) and CnNtaGetCurrLineTextW(LineText, LineNo, CharIndex)
    and (LineText <> '') then
  begin
    if CheckCursorOutOfLineEnd then
    begin
      if StrHasUnicodeChar(LineText) then
      begin
        // CnOtaIsEditPosOutOfLine 的判断在当前行文字有宽字节字符时可能不准
        // 改用直接判断，两者都是 UTF16，可直接判断。
        if CharIndex > Length(LineText) then
          Exit;
      end
      else
      begin
        if CnOtaIsEditPosOutOfLine(EditView.CursorPos) then
          Exit;
      end;
    end;

    // CharIndex 是 Utf16 位置，可以直接计算
    I := CharIndex;
    CurrIndex := 0;
    // 查找起始字符
    while (I > 0) and IsValidNumberChar(LineText[I], False) do
    begin
      Dec(I);
      Inc(CurrIndex);
    end;
    Delete(LineText, 1, I);

    // 查找结束字符
    I := 1;
    while (I <= Length(LineText)) and IsValidNumberChar(LineText[I], False) do
      Inc(I);
    Delete(LineText, I, MaxInt);
    Number := LineText;
  end;

  if Number <> '' then
    Result := IsValidNumber(Number);

  if not Result then
    Number := '';
end;

{$ENDIF}

function CnOtaGeneralGetCurrPosNumber(var Number: TCnIdeTokenString; var CurrIndex: Integer;
  CheckCursorOutOfLineEnd: Boolean; EditView: IOTAEditView): Boolean;
begin
{$IFDEF UNICODE}
  Result := CnOtaGetCurrPosNumberW(Number, CurrIndex, CheckCursorOutOfLineEnd,
    EditView);
{$ELSE}
  {$IFDEF IDE_STRING_ANSI_UTF8}
  Result := CnOtaGetCurrPosNumberUtf8(Number, CurrIndex, CheckCursorOutOfLineEnd, EditView);
  {$ELSE}
  Result := CnOtaGetCurrPosNumber(Number, CurrIndex, CheckCursorOutOfLineEnd, EditView);
  {$ENDIF}
{$ENDIF}
end;

// 判断位置是否超出行尾了。此机制在 Unicode 环境下当前行含有宽字符时可能会不准，慎用
// 一般 Unicode 环境下，行内含有几个宽字符，使用 ConvertPos 就会可能产生几列的偏差，
// 也即超过行尾再加几列才会判断为超出行尾，而且这个规则还不靠谱，需要另做处理
function CnOtaIsEditPosOutOfLine(EditPos: TOTAEditPos; View: IOTAEditView): Boolean;
var
  APos: TOTAEditPos;
  CPos: TOTACharPos;
{$IFDEF UNICODE}
  EditControl: TControl;
  S: AnsiString;
  I, Idx, Len: Integer;
  HasWide: Boolean;
{$ENDIF}
begin
  Result := True;
  if View = nil then
    View := CnOtaGetTopMostEditView;
  if View <> nil then
  begin
    View.ConvertPos(True, EditPos, CPos);
    View.ConvertPos(False, APos, CPos);
{$IFDEF DEBUG}
//  CnDebugger.LogFmt('CnOtaIsEditPosOutOfLine EditPos: %d,%d. APos %d,%d.',
//   [EditPos.Line, EditPos.Col, APos.Line, APos.Col]);
{$ENDIF}
    Result := not SameEditPos(EditPos, APos);

{$IFDEF UNICODE}
    // Unicode 环境下可能有误差，补算一把
    EditControl := EditControlWrapper.GetEditControl(View);
    if EditControl = nil then
      Exit;

    // 使用 EditControlWrapper.GetTextAtLine 较快获取行文字，并且 Tab 已展开
    S := AnsiString(TrimRight(EditControlWrapper.GetTextAtLine(EditControl, EditPos.Line)));
    if S = '' then
      Exit;

    HasWide := False;
    Idx := -1;
    Len := Length(S);

    for I := 1 to Len do
    begin
      if Ord(S[I]) > 127 then
      begin
        HasWide := True;
        Idx := I;
        Break;
      end;
    end;

    if not HasWide then
      Exit;
    if EditPos.Col < Idx + 1 then
      Exit;

    // Unicode 环境下含有双字节字符时，并且需要判断的位置在第一个双字节字符后时
    // 可能有偏差，换这种判断方式。
    Result := EditPos.Col > Len + 1; // Col is 0 based.
{$ENDIF}
  end;  
end;

// 使用 CnWizDebuggerNotifierServices 获取当前源文件内的断点，List 中返回 TCnBreakpointDescriptor 实例
procedure CnOtaGetCurrentBreakpoints(Results: TList);
begin
  if Results <> nil then
    CnWizDebuggerNotifierServices.RetrieveBreakpoints(Results, CnOtaGetCurrentSourceFileName);
end;

// 选中当前光标下的标识符，如果光标下没有标识符则返回 False
function CnOtaSelectCurrentToken(FirstSet: TAnsiCharSet = [];
  CharSet: TAnsiCharSet = []): Boolean;
var
  View: IOTAEditView;
  Token: TCnIdeTokenString; // Ansi/Wide/Wide
  CurrIndex: Integer;       // Ansi/Wide/Wide
  EditPos: IOTAEditPosition;
  Block: IOTAEditBlock;
  MoveToRightCount: Integer;    // 从光标处移至右端所需的 Col，不用移到左
begin
  Result := False;
  if CnOtaGeneralGetCurrPosToken(Token, CurrIndex, True, FirstSet, CharSet, nil) then
  begin
    View := CnOtaGetTopMostEditView;
    if View = nil then
      Exit;

    Block := View.Block;
    if Block = nil then
      Exit;

    EditPos := CnOtaGetEditPosition;
    if not Assigned(EditPos) then
      Exit;

{$IFDEF BDS}
    // CurrIndex 是 0 开始的 Ansi/Wide/Wide，用来移动光标时需要转成 0 开始的 Ansi/Utf8/Utf8
    CurrIndex := CalcUtf8LengthFromWideString(PWideChar(Copy(Token, 1, CurrIndex)));
    // MoveToRightCount 用来移动光标到标识符尾，是 0 开始的 Ansi/Utf8/Utf8
    MoveToRightCount := CalcUtf8LengthFromWideString(PWideChar(Token));
{$ELSE}
    // D567 下标识符无双字节字符，直接计算 Token 长度
    MoveToRightCount := Length(Token);
{$ENDIF}

    // 往前移动 CurrIndex，开始选中并朝后移动 MoveToRightCount，再结束选择
    // MoveRelative: 0  Ansi/Utf8/Utf8

    EditPos.MoveRelative(0, -CurrIndex);

    Block.Reset;
    Block.Style := btNonInclusive;
    Block.BeginBlock;

    EditPos.MoveRelative(0, MoveToRightCount);

    Block.EndBlock;
    Result := True;
  end;
end;

function CnOtaSelectCurrentNumber(): Boolean;
var
  View: IOTAEditView;
  Number: TCnIdeTokenString; // Ansi/Wide/Wide
  CurrIndex: Integer;        // Ansi/Wide/Wide
  EditPos: IOTAEditPosition;
  Block: IOTAEditBlock;
  MoveToRightCount: Integer;    // 从光标处移至右端所需的 Col，不用移到左
begin
  Result := False;
  if CnOtaGeneralGetCurrPosNumber(Number, CurrIndex, True) then
  begin
    View := CnOtaGetTopMostEditView;
    if View = nil then
      Exit;

    Block := View.Block;
    if Block = nil then
      Exit;

    EditPos := CnOtaGetEditPosition;
    if not Assigned(EditPos) then
      Exit;

{$IFDEF BDS}
    // CurrIndex 是 0 开始的 Ansi/Wide/Wide，用来移动光标时需要转成 0 开始的 Ansi/Utf8/Utf8
    CurrIndex := CalcUtf8LengthFromWideString(PWideChar(Copy(Number, 1, CurrIndex)));
    // MoveToRightCount 用来移动光标到标识符尾，是 0 开始的 Ansi/Utf8/Utf8
    MoveToRightCount := CalcUtf8LengthFromWideString(PWideChar(Number));
{$ELSE}
    // D567 下标识符无双字节字符，直接计算 Token 长度
    MoveToRightCount := Length(Number);
{$ENDIF}

    // 往前移动 CurrIndex，开始选中并朝后移动 MoveToRightCount，再结束选择
    // MoveRelative: 0  Ansi/Utf8/Utf8

    EditPos.MoveRelative(0, -CurrIndex);

    Block.Reset;
    Block.Style := btNonInclusive;
    Block.BeginBlock;

    EditPos.MoveRelative(0, MoveToRightCount);

    Block.EndBlock;
    Result := True;
  end;
end;

{$ENDIF}

// 是否是符合当前 Delphi 版本的合法标识符，允许加点但点不能在最前后
function IsValidDotIdentifier(const Ident: string): Boolean;
const
  Alpha = ['A'..'Z', 'a'..'z', '_'];
  AlphaNumeric = Alpha + ['0'..'9', '.'];
var
  I: Integer;
begin
  Result := False;
{$IFDEF UNICODE} // Unicode Identifier Supports
  if (Length(Ident) = 0) or not (CharInSet(Ident[1], Alpha) or (Ord(Ident[1]) > 127)) then
    Exit;
  for I := 2 to Length(Ident) do
  begin
    if not (CharInSet(Ident[I], AlphaNumeric) or (Ord(Ident[I]) > 127)) then
      Exit;
  end;
{$ELSE}
  if (Length(Ident) = 0) or not CharInSet(Ident[1], Alpha) then
    Exit;
  for I := 2 to Length(Ident) do
  begin
    if not CharInSet(Ident[I], AlphaNumeric) then
      Exit;
  end;
{$ENDIF}
  Result := True;

  if Result and (Ident[Length(Ident)] = '.') then
    Result := False;
end;

// 选择一个代码块
procedure CnOtaSelectBlock(const Editor: IOTASourceEditor; const Start, After: TOTACharPos);
var
  View: IOTAEditView;
  Ed: IOTASourceEditor;
begin
  Ed := Editor;
  if Ed = nil then
  begin
    View := CnOtaGetTopMostEditView;
    if View = nil then
      Exit;
    Ed := View.GetBuffer;
  end;

  if Ed = nil then
    Exit;

  Ed.BlockVisible := False;
  try
    Ed.BlockType := btNonInclusive;
    Ed.BlockStart := Start;
    Ed.BlockAfter := After;
  finally
    Ed.BlockVisible := True;
  end;
end;

// 用 Block 的方式设置代码块选区，返回是否成功
function CnOtaMoveAndSelectBlock(const Start, After: TOTACharPos; View: IOTAEditView): Boolean;
var
  Block: IOTAEditBlock;
  Row, Col: Integer;
begin
  Result := False;
  if View = nil then
    View := CnOtaGetTopMostEditView;
  if View = nil then
    Exit;

  Row := Start.Line;       // 2005~2007 下 Col 为 0 会导致光标随机出现在行中间所以必须限制最小为 1
  Col := Start.CharIndex;
  if Col <= 0 then
    Col := 1;

  View.Position.Move(Row, Col);
  Block := View.Block;
  if Block = nil then
    Exit;

  Block.Reset;
  Block.Style := btNonInclusive;
  Block.BeginBlock;

  Row := After.Line;
  Col := After.CharIndex;
  if Col <= 0 then
    Col := 1;

  View.Position.Move(Row, Col);
  Block.EndBlock;
  Result := True;
end;

// 用 Block Extend 的方式选中一行，返回是否成功，光标处于行首
function CnOtaMoveAndSelectLine(LineNum: Integer; View: IOTAEditView): Boolean;
var
  Position: IOTAEditPosition;
  Block: IOTAEditBlock;
  EndRow, EndCol: Integer;
begin
  Result := False;
  if View = nil then
    View := CnOtaGetTopMostEditView;
  if View = nil then
    Exit;

  Position := View.Position;
  Block := View.Block;
  Block.Save;
  try
    Position.Move(LineNum, 1);
    Position.MoveEOL;
    Position.Save;
    try
      Position.MoveBOL;
      EndRow := Position.Row;
      EndCol := Position.Column;
    finally
      Position.Restore;
    end;
  finally
    Block.Restore;
  end;
  Block.Extend(EndRow, EndCol);
  View.Paint;

  Result := True;
end;

// 用 Block Extend 的方式选中多行，光标停留在 End 行所标识的地方，返回是否成功
function CnOtaMoveAndSelectLines(StartLineNum, EndLineNum: Integer;
  View: IOTAEditView = nil): Boolean;
var
  Block: IOTAEditBlock;
  Position: IOTAEditPosition;
  EndRow, EndCol: Integer;
begin
  if StartLineNum = EndLineNum then
    Result := CnOtaMoveAndSelectLine(StartLineNum, View)
  else
  begin
    Result := False;
    if View = nil then
      View := CnOtaGetTopMostEditView;
    if View = nil then
      Exit;

    Position := View.Position;
    Block := View.Block;
    Block.Save;
    try
      Position.Move(StartLineNum, 1);
      if StartLineNum > EndLineNum then
        Position.MoveEOL
      else
        Position.MoveBOL;

      Position.Save;
      try
        Position.Move(EndLineNum, 1);
        if StartLineNum > EndLineNum then
          Position.MoveBOL
        else
          Position.MoveEOL;
        EndRow := Position.Row;
        EndCol := Position.Column;
      finally
        Position.Restore;
      end;
    finally
      Block.Restore;
    end;
    Block.Extend(EndRow, EndCol);
    View.Paint;

    Result := True;
  end;
end;

// 直接用起止行列为参数选中代码块，均以一开始，返回是否成功
function CnOtaMoveAndSelectByRowCol(const OneBasedStartRow, OneBasedStartCol,
  OneBasedEndRow, OneBasedEndCol: Integer; View: IOTAEditView = nil): Boolean;
var
  Start, After: TOTACharPos;
  R1, R2, C1, C2, T: Integer;
begin
  R1 := OneBasedStartRow;
  R2 := OneBasedEndRow;
  C1 := OneBasedStartCol;
  C2 := OneBasedEndCol;

  // 如果起始位置大于结束位置，则互换
  if (R1 > R2) or ((R1 = R2) and (C1 > C2)) then
  begin
    T := R1; R1 := R2; R2 := T;
    T := C1; C1 := C2; C2 := T;
  end;

  Start.Line := R1;
  Start.CharIndex := C1;
  After.Line := R2;
  After.CharIndex := C2;

  Result := CnOtaMoveAndSelectBlock(Start, After, View);
end;

// 用 ActionService 来关闭文件
function CnOtaCloseFileByAction(const FileName: string): Boolean;
var
  ActionServices: IOTAActionServices;
begin
  Result := False;
  try
    ActionServices := BorlandIDEServices as IOTAActionServices;
    if ActionServices <> nil then
      Result := ActionServices.CloseFile(FileName);
  except
    ;
  end;
end;

// 用 ActionService 来保存文件
function CnOtaSaveFileByAction(const FileName: string): Boolean;
var
  ActionServices: IOTAActionServices;
begin
  Result := False;
  try
    ActionServices := BorlandIDEServices as IOTAActionServices;
    if ActionServices <> nil then
      Result := ActionServices.SaveFile(FileName);
  except
    ;
  end;
end;

// 打开未保存的窗体
function CnOtaOpenUnSaveForm(const FormName: string): Boolean;
var
  iModuleServices: IOTAModuleServices;
begin
  Result := False;
  QuerySvcs(BorlandIDEServices, IOTAModuleServices, iModuleServices);
  if iModuleServices <> nil then
    Result := CnOtaShowFormForModule(iModuleServices.FindFormModule(FormName));
end;

{$ENDIF}
{$ENDIF}

// 以 OTA 的方式取当前的 EditWindow
function CnOtaGetCurrentEditWindow(CheckScreen: Boolean): TCustomForm;
var
  I: Integer;
  EditView: TCnEditViewSourceInterface;
{$IFDEF DELPHI_OTA}
  EditWindow: INTAEditWindow;
{$ENDIF}
begin
  EditView := CnOtaGetTopMostEditView;

{$IFDEF DELPHI_OTA}
  if Assigned(EditView) then
  begin
    EditWindow := EditView.GetEditWindow;
    if Assigned(EditWindow) then
    begin
      Result := EditWindow.Form;
      Exit;
    end;
  end;
{$ENDIF}

{$IFDEF LAZARUS}
  if (EditView <> nil) and (EditView.EditorControl <> nil) and
    (EditView.EditorControl is TWinControl) then
  begin
    Result := GetParentForm(TWinControl(EditView.EditorControl));
    Exit;
  end;
{$ENDIF}

  if CheckScreen then
  begin
    for I := 0 to Screen.CustomFormCount - 1 do
    begin
      if IsIdeEditorForm(Screen.CustomForms[I]) then
      begin
        Result := Screen.CustomForms[I];
        Exit;
      end;
    end;
  end;
  Result := nil;
end;

// 获得项目的二进制文件输出目录
function CnOtaGetProjectOutputDirectory(Project: TCnIDEProjectInterface): string;
{$IFNDEF STAND_ALONE}
var
{$IFDEF LAZARUS}
  Target: string;
{$ENDIF}
{$IFDEF DELPHI_OTA}
  Options: IOTAProjectOptions;
  ProjectDir: string;
{$IFNDEF DELPHIXE_UP}
  Dir: Variant;
  OutputDir: string;
{$ENDIF}
{$ENDIF}
{$ENDIF}
begin
  Result := '';
  if Project = nil then
    Project := CnOtaGetCurrentProject;
  if Project = nil then
    Exit;

{$IFDEF LAZARUS}
  // CreateTargetFilename 会替换宏并将相对路径按工程目录展开为绝对路径，
  // 未设置 TargetFilename 时默认输出到 UnitOutputDirectory（如 lib/$(TargetCPU)-$(TargetOS)）
  if Project.LazCompilerOptions <> nil then
  begin
    Target := Project.LazCompilerOptions.CreateTargetFilename;
    if Target <> '' then
      Result := _CnExtractFilePath(Target);
  end;

  if (Result = '') and (Project.MainFile <> nil) then
    Result := _CnExtractFilePath(Project.MainFile.Filename);
{$ENDIF}

{$IFDEF DELPHI_OTA}
  ProjectDir := _CnExtractFileDir(Project.FileName);
  Options := Project.ProjectOptions;

{$IFDEF DELPHIXE_UP}  // XE 以上直接走 TargetName，要验证是否和当前 Configuration 的目录一致
  if Options <> nil then
    Result := _CnExtractFilePath(Options.TargetName)
  else
    Result := ProjectDir;
{$ELSE}
  if Options <> nil then
  begin
    Dir := Options.GetOptionValue('OutputDir');
    OutputDir := VarToStr(Dir);

    if OutputDir <> '' then // $(Config)/$(Platform) 的形式，需要替换
      Result := LinkPath(ProjectDir, ReplaceToActualPath(OutputDir));
  end;

  if Result = '' then
    Result := ProjectDir;
{$ENDIF}
{$ENDIF}
end;

// 获得项目的二进制文件输出完整路径
function CnOtaGetProjectOutputTarget(Project: TCnIDEProjectInterface): string;
{$IFDEF DELPHI_OTA}
var
  Dir, ProjectFileName: string;
{$IFNDEF DELPHIXE_UP}
  OutExt, IntermediaDir: string;
  Val: Variant;
{$ENDIF}
{$ENDIF}
begin
  Result := '';

{$IFDEF LAZARUS}
  if Project = nil then
    Exit;
  // CreateTargetFilename 返回带扩展名的可执行文件完整路径
  if Project.LazCompilerOptions <> nil then
    Result := Project.LazCompilerOptions.CreateTargetFilename;
{$ENDIF}

{$IFDEF DELPHI_OTA}
  ProjectFileName := Project.GetFileName;
  if ProjectFileName = '' then
    Exit;

  Dir := CnOtaGetProjectOutputDirectory(Project);
  if Dir = '' then
    Exit;

{$IFDEF DELPHIXE_UP}
  if CnOtaGetActiveProjectOptions <> nil then
    Result := CnOtaGetActiveProjectOptions.TargetName;
{$ELSE}
  { TODO : 自定义的输出扩展名暂不支持 }
  try
    if CnOtaGetActiveProjectOption('GenPackage', Val) and Val then
      OutExt := '.bpl';
  except
    ;
  end;

  try
    if (OutExt = '') and CnOtaGetActiveProjectOption('GenStaticLibrary', Val) and Val then
      OutExt := '.lib';
  except
    ;
  end;

  try
    if (OutExt = '') and CnOtaGetActiveProjectOption('GenDll', Val) and Val then
      OutExt := '.dll';
  except
    ;
  end;

  if OutExt = '' then
    OutExt := '.exe';

{$IFDEF IDE_CONF_MANAGER}
  if not IsDelphiRuntime then
  begin
{$IFDEF BDS2009_UP}
    if CnOtaGetActiveProjectOptionsConfigurations <> nil then
    begin
      if CnOtaGetActiveProjectOptionsConfigurations.GetActiveConfiguration <> nil then
      begin
        IntermediaDir := MakePath(CnOtaGetActiveProjectOptionsConfigurations.GetActiveConfiguration.GetName);
      end;
    end;
{$ELSE}
    // TODO: BCB2007 下无 OTA 接口得到 Configuration，得想别的法子
    try
      if CnOtaGetActiveProjectOption('UnitOutputDir', Val) then
        IntermediaDir := MakePath(VarToStr(Val));
    except
      ;
    end;
{$ENDIF}
  end;
{$ENDIF}
  Result := MakePath(Dir) + IntermediaDir + _CnChangeFileExt(_CnExtractFileName(ProjectFileName), OutExt);
{$ENDIF}
{$ENDIF}
end;

// 返回当前选择的块扩展成行模式后的起始位置，不实际扩展选择区
function CnOtaGetBlockOffsetForLineMode(var StartPos: TOTACharPos; var EndPos: TOTACharPos;
  View: TCnEditViewSourceInterface): Boolean;
{$IFDEF DELPHI_OTA}
var
  Block: IOTAEditBlock;
{$ENDIF}
begin
  Result := False;
  if View = nil then
    View := CnOtaGetTopMostEditView;

{$IFDEF DELPHI_OTA}
  if Assigned(View) and View.Block.IsValid then
  begin
    Block := View.Block;
    StartPos.Line := Block.StartingRow;
    StartPos.CharIndex := 1;
    EndPos.Line := Block.EndingRow;
    EndPos.CharIndex := Block.EndingColumn;
    if EndPos.CharIndex > 1 then
    begin
      if EndPos.Line < View.Buffer.GetLinesInBuffer then
      begin
        Inc(EndPos.Line);
        EndPos.CharIndex := 1;
      end
      else
        EndPos.CharIndex := 1024; // 用个大数代替行尾
    end;
    Result := True;
  end;
{$ENDIF}
{$IFDEF LAZARUS}
  if View.SelStart <> View.SelEnd then
  begin
    StartPos.Line := View.BlockBegin.Y;
    StartPos.CharIndex := 1;
    EndPos.Line := View.BlockEnd.Y;
    EndPos.CharIndex := View.BlockEnd.X;

    if EndPos.CharIndex > 1 then
    begin
      if EndPos.Line < View.LineCount then
      begin
        Inc(EndPos.Line);
        EndPos.CharIndex := 1;
      end
      else
        EndPos.CharIndex := 1024; // 用个大数代替行尾
    end;
    Result := True;
  end;
{$ENDIF}
end;

{$IFNDEF CNWIZARDS_MINIMUM}

// 获取当前光标所在的过程或函数名，必须是实现区域，不包括声明区域
function CnOtaGetCurrentProcedure: string;
var
  EditView: TCnEditViewSourceInterface;
  Stream: TMemoryStream;
  CharPos: TOTACharPos;
  EditPos: TOTAEditPos;
  PasParser: TCnPasStructureParser;
  CParser: TCnCppStructureParser;
  S: string;
begin
  Result := '';
  EditView := CnOtaGetTopMostEditView;
  if EditView = nil then
    Exit;

{$IFDEF LAZARUS}
  S := EditView.FileName;
{$ENDIF}
{$IFDEF DELPHI_OTA}
  S := EditView.Buffer.FileName;
{$ENDIF}

  Stream := TMemoryStream.Create;
{$IFDEF LAZARUS}
  CnOtaSaveEditorToStream(EditView, Stream);
{$ENDIF}
{$IFDEF DELPHI_OTA}
  CnOtaSaveEditorToStream(EditView.Buffer, Stream);
{$ENDIF}

  try
    if IsDprOrPas(S) or IsInc(S) then
    begin
      PasParser := TCnPasStructureParser.Create;
      try
        PasParser.ParseSource(PAnsiChar(Stream.Memory),
          IsDpr(S), False);

{$IFDEF LAZARUS}
        CnOtaGetCurrentCharPosFromCursorPosForParser(CharPos);
        PasParser.FindCurrentBlock(CharPos.Line, CharPos.CharIndex);
{$ENDIF}
{$IFDEF DELPHI_OTA}
        EditPos := EditView.CursorPos;
        EditView.ConvertPos(True, EditPos, CharPos);
        PasParser.FindCurrentBlock(CharPos.Line, CharPos.CharIndex);
{$ENDIF}

        if PasParser.CurrentChildMethod <> '' then
          Result := string(PasParser.CurrentChildMethod)
        else if PasParser.CurrentMethod <> '' then
          Result := string(PasParser.CurrentMethod);
      finally
        PasParser.Free;
      end;
    end
    else if IsCppSourceModule(S) then
    begin
      CParser := TCnCppStructureParser.Create;

      try
{$IFDEF LAZARUS}
        CParser.ParseSource(PAnsiChar(Stream.Memory), Stream.Size,
          EditView.CursorTextXY.Y, EditView.CursorTextXY.X, True);
{$ENDIF}
{$IFDEF DELPHI_OTA}
        EditPos := EditView.CursorPos;
        EditView.ConvertPos(True, EditPos, CharPos);
        // 是否需要转换？
        CParser.ParseSource(PAnsiChar(Stream.Memory), Stream.Size,
          CharPos.Line, CharPos.CharIndex, True);
{$ENDIF}

        Result := string(CParser.CurrentMethod);
      finally
        CParser.Free;
      end;
    end;
  finally
    Stream.Free;
  end;
end;

{$ENDIF}

// 返回当前选择的块是否为空
function CnOtaCurrBlockEmpty: Boolean;
var
  View: TCnEditViewSourceInterface;
begin
  Result := True;
{$IFNDEF STAND_ALONE}
  View := CnOtaGetTopMostEditView;
{$IFDEF DELPHI_OTA}
  if Assigned(View) and View.Block.IsValid then
    Result := False;
{$ENDIF}
{$IFDEF LAZARUS}
  if Assigned(View) and (View.SelStart <> View.SelEnd) then
    Result := False;
{$ENDIF}
{$ENDIF}
end;

// 打开文件
function CnOtaOpenFile(const FileName: string): Boolean;
{$IFDEF DELPHI_OTA}
var
  ActionServices: IOTAActionServices;
{$ENDIF}
begin
  Result := False;
{$IFNDEF STAND_ALONE}
{$IFDEF LAZARUS}
  LazarusIDE.DoOpenEditorFile(FileName, -1, -1, []);
{$ELSE}
  try
    ActionServices := BorlandIDEServices as IOTAActionServices;
    if ActionServices <> nil then
    begin
      try
{$IFNDEF CNWIZARDS_MINIMUM}
        DisableWaitDialogShow;
{$ENDIF}
        // 10.4.2 下打开文件时可能 IDE 会被莫名其妙塞到后台
        // 需要通过 Hook 掉 WaitDialogService 的方式去掉
        Result := ActionServices.OpenFile(FileName);
      finally
{$IFNDEF CNWIZARDS_MINIMUM}
        EnableWaitDialogShow; // 恢复 WaitDialogService
{$ENDIF}
      end;
    end;
  except
    ;
  end;
{$ENDIF}
{$ENDIF}
end;

// 判断文件是否打开
function CnOtaIsFileOpen(const FileName: string): Boolean;
{$IFNDEF STAND_ALONE}
var
{$IFDEF LAZARUS}
  Editor: TSourceEditorInterface;
  FullPath, EditorPath: string;
{$ELSE}
  ModuleServices: IOTAModuleServices;
  Module: IOTAModule;
  FileEditor: IOTAEditor;
{$ENDIF}
  I: Integer;
{$ENDIF}
begin
  Result := False; // 独立模式下直接返回未打开
{$IFNDEF STAND_ALONE}
{$IFDEF LAZARUS}
  if SourceEditorManagerIntf <> nil then
  begin
    for I := 0 to SourceEditorManagerIntf.SourceEditorCount - 1 do
    begin
      Editor := SourceEditorManagerIntf.SourceEditors[I];
      EditorPath := Editor.FileName;

      if EditorPath = '' then
        Continue;

      Result := CompareText(FileName, Editor.FileName) = 0;
      if Result then
        Exit;
    end;
  end;
{$ELSE}
  ModuleServices := BorlandIDEServices as IOTAModuleServices;
  if ModuleServices = nil then
    Exit;

  Module := ModuleServices.FindModule(FileName);
  if Assigned(Module) then
  begin
    for I := 0 to Module.GetModuleFileCount-1 do
    begin
      FileEditor := CnOtaGetFileEditorForModule(Module, I);
      Assert(Assigned(FileEditor));

      Result := CompareText(FileName, FileEditor.FileName) = 0;
      if Result then
        Exit;
    end;
  end;
{$ENDIF}
{$ENDIF}
end;

// 取模块的单元文件名
function CnOtaGetBaseModuleFileName(const FileName: string): string;
var
  AltName: string;
begin
  Result := FileName;
  if IsForm(FileName) then
  begin
    {$IFDEF BCB}
    AltName := _CnChangeFileExt(FileName, '.cpp');
    if CnOtaIsFileOpen(AltName) or FileExists(AltName) then
      Result := AltName;
    {$ENDIF BCB}
    AltName := _CnChangeFileExt(FileName, '.pas');
    if CnOtaIsFileOpen(AltName) or FileExists(AltName) then
      Result := AltName;
  end;
end;

// 让指定文件可见
function CnOtaMakeSourceVisible(const FileName: string; Lines: Integer): Boolean;
var
{$IFDEF DELPHI_OTA}
  EditActions: IOTAEditActions;
  Module: IOTAModule;
  FormEditor: IOTAFormEditor;
  FileEditor: IOTAEditor;
  SourceEditor: IOTASourceEditor;
{$ENDIF}
{$IFDEF LAZARUS}
  View: TCnEditViewSourceInterface;
{$ENDIF}
  I: Integer;
  BaseFileName: string;
begin
  Result := False;
{$IFDEF DELPHI_OTA}
  BaseFileName := CnOtaGetBaseModuleFileName(FileName);
  Module := CnOtaGetModule(BaseFileName);

  if Module <> nil then
  begin
    if IsForm(FileName) then
    begin
      if not CnOtaModuleIsShowingFormSource(Module) then
      begin
        SourceEditor := CnOtaGetSourceEditorFromModule(Module, BaseFileName);
        if Assigned(SourceEditor) then
          SourceEditor.Show;
        SourceEditor := nil;
        EditActions := CnOtaGetEditActionsFromModule(Module);
        if EditActions <> nil then
        begin
          FormEditor := CnOtaGetFormEditorFromModule(Module);
          FormEditor.Show;
          EditActions.SwapSourceFormView;
          Result := True;
        end;
      end;
    end
    else // We are focusing a regular text file, not a form
    begin
      if CnOtaModuleIsShowingFormSource(Module) then
      begin
        SourceEditor := CnOtaGetSourceEditorFromModule(Module);
        if Assigned(SourceEditor) then
          SourceEditor.Show;
        SourceEditor := nil;
        EditActions := CnOtaGetEditActionsFromModule(Module);
        if EditActions <> nil then
        begin
          EditActions.SwapSourceFormView;
          Result := True;
        end;
      end
      else
        Result := True;
    end;
  end;

  if not CnOtaIsFileOpen(BaseFileName) then
    Result := CnOtaOpenFile(FileName);

  // D5 sometimes delays opening the file until messages are processed
  Application.ProcessMessages;

  if Result then
  begin
    Module := CnOtaGetModule(BaseFileName);
    if Module <> nil then
    begin
      for I := 0 to Module.GetModuleFileCount-1 do
      begin
        FileEditor := Module.GetModuleFileEditor(I);
        Assert(Assigned(FileEditor));

        if CompareText(FileEditor.FileName, FileName) = 0 then
        begin
          FileEditor.Show;
          if Lines > 0 then
          begin
            Supports(FileEditor, IOTASourceEditor, SourceEditor);
            if (SourceEditor <> nil) and (SourceEditor.EditViewCount > 0) then
            begin
              SourceEditor.EditViews[0].Center(Lines, 1);
              SourceEditor.EditViews[0].Paint;
            end;
          end;
          Exit;
        end;
      end;
    end;
    Result := False;
  end;
{$ENDIF}

{$IFDEF LAZARUS}
  // Lazarus 不支持窗体文件切换成源文件
  if not CnOtaIsFileOpen(FileName) then
    Result := CnOtaOpenFile(FileName);

  View := CnOtaGetTopOpenedEditViewFromFileName(FileName);
  if View <> nil then
  begin
    SourceEditorManagerIntf.ActiveEditor := View;
    if Lines > 0 then
      CnLazSourceEditorCenterLine(View, Lines);
  end;
{$ENDIF}
end;

{$IFNDEF LAZARUS}
{$IFDEF DELPHI_OTA}

// 保存文件
procedure CnOtaSaveFile(const FileName: string; ForcedSave: Boolean);
var
  ModuleServices: IOTAModuleServices;
  Module: IOTAModule;
begin
  ModuleServices := BorlandIDEServices as IOTAModuleServices;
  if ModuleServices = nil then
    Exit;

  Module := ModuleServices.FindModule(FileName);
  if Assigned(Module) then
    Module.Save(False, ForcedSave);
end;

// 关闭文件
procedure CnOtaCloseFile(const FileName: string; ForceClosed: Boolean);
var
  ModuleServices: IOTAModuleServices;
  Module: IOTAModule;
begin
  ModuleServices := BorlandIDEServices as IOTAModuleServices;
  if ModuleServices = nil then
    Exit;

  Module := ModuleServices.FindModule(FileName);
  if Assigned(Module) then
    Module.CloseModule(ForceClosed);
end;

// 判断窗体是否打开
function CnOtaIsFormOpen(const FormName: string): Boolean;
var
  ModuleServices: IOTAModuleServices;
  Module: IOTAModule;
  FormEditor: IOTAFormEditor;
begin
  Result := False;

  ModuleServices := BorlandIDEServices as IOTAModuleServices;
  if ModuleServices = nil then
    Exit;

  Module := ModuleServices.FindFormModule(FormName);
  if Assigned(Module) then
  begin
    FormEditor := CnOtaGetFormEditorFromModule(Module);
    Result := Assigned(FormEditor);
  end;
end;

// 判断模块是否已被修改
function CnOtaIsModuleModified(AModule: IOTAModule): Boolean;
var
  I: Integer;
begin
  Result := False;
  for I := 0 to AModule.GetModuleFileCount - 1 do
  begin
    if AModule.GetModuleFileEditor(I).Modified then
    begin
      Result := True;
      Exit;
    end;
  end;
end;

// 当前是否在调试状态
function CnOtaIsDebugging: Boolean;
var
  DebugScvs: IOTADebuggerServices;
begin
  Result := False;
  QuerySvcs(BorlandIDEServices, IOTADebuggerServices, DebugScvs);
  if Assigned(DebugScvs) then
    Result := DebugScvs.ProcessCount > 0;
end;

// 指定模块是否以文本窗体方式显示
function CnOtaModuleIsShowingFormSource(Module: IOTAModule): Boolean;
var
  Editor: IOTAEditor;
begin
  Result := False;
  if Module.GetModuleFileCount = 1 then
  begin
    Editor := CnOtaGetFileEditorForModule(Module, 0);
    Assert(Assigned(Editor));
    if IsForm(Editor.GetFileName) then
      Result := True;
  end;
end;

// 当前 PersistentBlocks 是否为 True
function CnOtaIsPersistentBlocks: Boolean;
var
  EnvOptions: IOTAEnvironmentOptions;
begin
  Result := False;
  try
    EnvOptions := CnOtaGetEnvironmentOptions;
    if Assigned(EnvOptions) then
      Result := EnvOptions.Values['PersistentBlocks'];
  except
    ;
  end;
end;

{$ENDIF}

//==============================================================================
// 源代码操作相关函数
//==============================================================================

// 将通过 Nta 方法获得的字符串 AnsiString/AnsiUtf8/Utf16 尽量转换为 AnsiString
function ConvertNtaEditorStringToAnsi(const LineText: string;
  UseAlterChar: Boolean): AnsiString;
begin
{$IFDEF UNICODE}
  // D2009 或以上
  if UseAlterChar then // 纯英文 Unicode 环境下不能直接转 Ansi
    Result := ConvertUtf16ToAlterDisplayAnsi(PWideChar(LineText), 'C')
  else
    Result := AnsiString(LineText);
{$ELSE}
  {$IFDEF IDE_STRING_ANSI_UTF8}
     // D2005 ~ 2007 Utf8 to Ansi
     if UseAlterChar then // 纯英文环境下 Utf8 不能直接转 Ansi
       Result := ConvertUtf8ToAlterDisplayAnsi(PAnsiChar(LineText), 'C')
     else
       Result := Utf8ToAnsi(LineText);
  {$ELSE}
     // D5、6、7 等同于直接返回
     Result := AnsiString(LineText);
  {$ENDIF}
{$ENDIF}
end;

{$ENDIF}

// 字符串转为源代码串
function StrToSourceCode(const Str, ADelphiReturn, ACReturn: string;
  Wrap: Boolean; MaxLen: Integer; AddAtHead: Boolean): string;
var
  Strings: TStrings;
  I, J: Integer;
  S, Line, SingleLine: string;
{$IFDEF UNICODE}
  TmpLine: string;
{$ELSE}
  TmpLine: WideString;
{$ENDIF}
  IsDelphi: Boolean;
begin
  Result := '';
{$IFNDEF DELPHI_OTA}
  IsDelphi := True; // 独立运行或 Laz 下，默认生成 Pascal 代码
{$ELSE}
  IsDelphi := CurrentIsDelphiSource;
{$ENDIF}

  if Str = '' then
  begin
    if IsDelphi then
      Result := ''''''
    else
      Result := '""';
    Exit;
  end;

  Strings := TStringList.Create;
  try
    if Wrap then                     // 是否插入换行符
      S := CRLF
    else
      S := '';
        
    Strings.Text := Str;
    for I := 0 to Strings.Count - 1 do
    begin
      Line := Strings[I];

      if MaxLen <= 1 then
      begin
        for J := Length(Line) downto 1 do
        begin
          if IsDelphi then             // Delphi 将 ' 号转换为 ''
          begin
            if Line[J] = '''' then
              Insert('''', Line, J);
          end
          else begin                   // C++Builder 将 " 号转换为 \"
            if Line[J] = '"' then
              Insert('\', Line, J);
          end;
        end;
      end
      else
      begin
        // 把 Line 按长度劈成多个字符串，然后分别转换，然后再拼起来。
        // ANSI 模式下要考虑宽字符串的问题，所以转成 WideString 处理。
        TmpLine := Line;
        Line := '';
        repeat
          SingleLine := string(Copy(TmpLine, 1, MaxLen));
          Delete(TmpLine, 1, MaxLen);

          for J := Length(SingleLine) downto 1 do
          begin
            if IsDelphi then             // Delphi 将 ' 号转换为 ''
            begin
              if SingleLine[J] = '''' then
                Insert('''', SingleLine, J);
            end
            else
            begin                   // C++Builder 将 " 号转换为 \"
              if SingleLine[J] = '"' then
                Insert('\', SingleLine, J);
            end;
          end;

          if Line = '' then
            Line := SingleLine
          else
            Line := Line + ''' + ''' + SingleLine;
        until Length(TmpLine) = 0;
      end;

      if IsDelphi then // Delphi 字符串需 + 号才能将字符串连在一起且 #13#10 在字符串外
      begin
        if I = Strings.Count - 1 then  // 最后一行不加换行符
        begin
          if Line <> '' then
            Result := Format('%s''%s''', [Result, Line])
          else
            Delete(Result, Length(Result) - Length(' + ' + S) + 1,
              Length(' + ' + S));
        end
        else
        begin
          if Trim(ADelphiReturn) <> '' then
          begin
            if AddAtHead then
            begin
              if Wrap or (Line <> '') then
                Result := Format('%s''%s'' + %s%s+ ', [Result, Line, ADelphiReturn, S])
              else
                Result := Result + ADelphiReturn + ' + ' + S;
            end
            else
            begin
              if Wrap or (Line <> '') then
                Result := Format('%s''%s'' + %s + %s', [Result, Line, ADelphiReturn, S])
              else
                Result := Result + ADelphiReturn + ' + ' + S;
            end;
          end
          else
          begin
            if Wrap or (Line <> '') then
              Result := Format('%s''%s'' + %s', [Result, Line, S])
            else
              Result := Result + S;
          end;
        end;
      end
      else // C 字符串无需 + 号便能将字符串连在一起且 \n 在字符串内
      begin
        if I = Strings.Count - 1 then
          Result := Format('%s"%s"', [Result, Line])
        else
          Result := Format('%s"%s%s" %s', [Result , Line, ACReturn, S]);
      end;
    end;
  finally
    Strings.Free;
  end;
end;

// 长代码自动切换为多行代码
function CodeAutoWrap(Code: string; Width, Indent: Integer;
  IndentOnceOnly: Boolean): string;
var
  Strings: TStrings;
  I: Integer;
begin
  if Length(Code) <= Width then
  begin
    Result := Code;
    Exit;
  end;

  Result := StrLeft(Code, Indent); // 先处理第一行由于缩进多出来的字符
  Delete(Code, 1, Indent);
  
  Strings := TStringList.Create;
  try
    Strings.Text := WrapText(Code, #13#10, [' '], Width - Indent);
    Result := Result + Strings[0] + #13#10;
    for I := 1 to Strings.Count - 1 do
      if (I = 1) or not IndentOnceOnly then
        Result := Result + Spc(Indent) + Trim(Strings[I]) + #13#10  // 考虑缩进
      else
        Result := Result + Strings[I] + #13#10;
    Delete(Result, Length(Result) - 1, 2); // 删除后面的换行符
  finally
    Strings.Free;
  end;
end;

{$IFDEF UNICODE}

// Unicode 环境下转换字符串为编辑器使用的字符串，避免 AnsiString 转换
function ConvertTextToEditorUnicodeText(const Text: string): string;
begin
  Result := Text;
end;

{$ENDIF}

// 转换字符串为编辑器使用的字符串
function ConvertTextToEditorText(const Text: AnsiString): AnsiString;
begin
{$IFDEF IDE_WIDECONTROL}
  // 只适合于非 Unicode 环境的 BDS。
  Result := CnAnsiToUtf8(Text);
{$ELSE}
  Result := Text;  // D567 及 Lazarus 环境下直接使用即可，但 Unicode 环境下，直接用其 string 似乎不行？存疑
{$ENDIF}
end;

// 转换编辑器使用的字符串为普通字符串
function ConvertEditorTextToText(const Text: AnsiString): AnsiString;
begin
{$IFDEF IDE_WIDECONTROL}
  // 只适合于非 Unicode 环境的 BDS。Unicode 环境下，直接用其 string 即可
  Result := CnUtf8ToAnsi(Text);
{$ELSE}
  // 只适合于 D7 及以下及 Lazarus
  Result := Text;
{$ENDIF}
end;

{$IFNDEF LAZARUS}
{$IFDEF COMPILER6_UP}
// 快速转换Utf8到Ansi字符串，适用于长度短且主要是Ansi字符的字符串
function FastUtf8ToAnsi(const Text: AnsiString): AnsiString;
var
  I, L, Len: Cardinal;
  IsMultiBytes: Boolean;
  P: PDWORD;
begin
  if Text <> '' then
  begin
    Len := Length(Text);
    L := Len and $FFFFFFFC;
    P := PDWORD(@Text[1]);
    IsMultiBytes := False;
    for I := 0 to L div 4 do
    begin
      if P^ and $80808080 <> 0 then
      begin
        IsMultiBytes := True;
        Break;
      end;
      Inc(P);  
    end;
    
    if not IsMultiBytes then
    begin
      for I := L + 1 to Len do
      begin
        if Ord(Text[I]) and $80 <> 0 then
        begin
          IsMultiBytes := True;
          Break;
        end;  
      end;  
    end;

    if IsMultiBytes then
      Result := CnUtf8ToAnsi(Text)
    else
      Result := Text;
  end
  else
    Result := '';
end;

{$ENDIF}

{$IFDEF IDE_WIDECONTROL}

// 转换宽字符串为编辑器使用的字符串（Utf8），D2005~2007 版本使用
function ConvertWTextToEditorText(const Text: WideString): AnsiString;
begin
  Result := Utf8Encode(Text);
end;

// 转换编辑器使用的字符串（Utf8）为宽字符串，D2005~2007 版本使用
function ConvertEditorTextToWText(const Text: AnsiString): WideString;
begin
  Result := UTF8Decode(Text);
end;

{$ENDIF}

{$IFDEF UNICODE}

// 转换字符串为编辑器使用的字符串（Utf8），D2009 以上版本使用
function ConvertTextToEditorTextW(const Text: string): AnsiString;
begin
  Result := Utf8Encode(Text);
end;

// 转换编辑器使用的字符串（Utf8）为 Unicode 字符串，D2009 以上版本使用
function ConvertEditorTextToTextW(const Text: AnsiString): string;
begin
  Result := UTF8ToUnicodeString(Text);
end;

{$ENDIF}

{$ENDIF}

// 取当前编辑的源文件  (来自 GExperts Src 1.12，有改动)
function CnOtaGetCurrentSourceFile: string;
{$IFNDEF STAND_ALONE}
{$IFNDEF LAZARUS}
{$IFDEF COMPILER6_UP}
var
  iModule: IOTAModule;
  iEditor: IOTAEditor;
{$ENDIF}
{$ENDIF}
{$ENDIF}
begin
{$IFDEF STAND_ALONE}
  Result := 'C:\CnPack\Unit1.pas'; // 独立运行模式下模拟返回一个固定文件名
{$ELSE}
{$IFDEF LAZARUS}
  if (SourceEditorManagerIntf <> nil) and (SourceEditorManagerIntf.ActiveEditor <> nil) then
    Result := SourceEditorManagerIntf.ActiveEditor.FileName
  else
    Result := '';
{$ELSE}
{$IFDEF COMPILER6_UP}
  iModule := CnOtaGetCurrentModule;
  if iModule <> nil then
  begin
    iEditor := iModule.GetCurrentEditor;
    if iEditor <> nil then
    begin
      Result := iEditor.FileName;
      if Result <> '' then
        Exit;
    end;
  end;
  Result := '';
  {$IFDEF BCB}  // BCB 下可能存在无法获得当前工程的 cpp 文件的问题，特此加上此功能
  if (Result = '') and (CnOtaGetEditBuffer <> nil) then
    Result := CnOtaGetEditBuffer.FileName;
  {$ENDIF}
{$ELSE}
  // Delphi5/BCB5/K1 下仍然要采用旧的方式
  Result := ToolServices.GetCurrentFile;
{$ENDIF}
{$ENDIF}
{$ENDIF}
end;

// 取当前编辑的 Pascal 或 C 源文件，判断限制较多
function CnOtaGetCurrentSourceFileName: string;
var
  TmpName: string;
begin
  Result := CnOtaGetCurrentSourceFile;
  if IsForm(Result) then
  begin
    TmpName := _CnChangeFileExt(Result, '.pas');
    if CnOtaIsFileOpen(TmpName) then
      Result := TmpName
    else
    begin
{$IFDEF LAZARUS}
      TmpName := _CnChangeFileExt(Result, '.pp');
      if CnOtaIsFileOpen(TmpName) then
        Result := TmpName
      else
      begin
{$ENDIF}
        TmpName := _CnChangeFileExt(Result, '.cpp');
        if CnOtaIsFileOpen(TmpName) then
          Result := TmpName
        else
        begin
          TmpName := _CnChangeFileExt(Result, '.h');
          if CnOtaIsFileOpen(TmpName) then
            Result := TmpName
          else
          begin
            TmpName := _CnChangeFileExt(Result, '.cc');
            if CnOtaIsFileOpen(TmpName) then
              Result := TmpName
            else
            begin
              TmpName := _CnChangeFileExt(Result, '.hh');
              if CnOtaIsFileOpen(TmpName) then
                Result := TmpName
            end;
          end;
        end;
{$IFDEF LAZARUS}
      end;
{$ENDIF}
    end;
  end
  else
  begin
    if not (IsDprOrPas(Result) or IsTypeLibrary(Result) or IsInc(Result)
      or IsCpp(Result) or IsC(Result) or IsHpp(Result) or IsH(Result)
      {$IFDEF LAZARUS} or IsPp(Result) or IsLpr(Result) {$ENDIF}) then
    begin
      // ErrorDlg(SPasOrDprOrCPPOnly, mtError, [mbOK], 0)
      Result := '';
    end;
  end;
end;

{$IFDEF DELPHI_OTA}

// 在 EditPosition 中插入一段文本，支持 D2005 下使用 utf-8 格式
procedure CnOtaPositionInsertText(EditPosition: IOTAEditPosition; const Text: string);
begin
{$IFDEF UNICODE}
  EditPosition.InsertText(Text); // InsertText 在 Unicode 环境里使用 Unicode 字符串，无需 Utf8 转换
{$ELSE}
  EditPosition.InsertText(ConvertTextToEditorText(Text));
{$ENDIF}
end;

{$IFNDEF CNWIZARDS_MINIMUM}

// 拿一编辑器中的行折叠信息，Infos 这个 List 里顺序放入折叠的开始行和结束行，无折叠或不支持折叠时返回 False
function CnOtaGetLinesElideInfo(Infos: TList; EditControl: TControl): Boolean;
{$IFDEF IDE_EDITOR_ELIDE}
var
  I: Integer;
  Obj: TCnEditorObject;
  Old, B: Boolean;
{$ENDIF}
begin
  Result := False;
  if Infos = nil then
    Exit;

  if EditControl = nil then
    EditControl := CnOtaGetCurrentEditControl;

  Infos.Clear;
  if EditControl = nil then
    Exit;

{$IFDEF IDE_EDITOR_ELIDE}
  Obj := EditControlWrapper.GetEditorObject(EditControl);
  Old := False;

  for I := 1 to Obj.Context.LineCount do
  begin
    B := EditControlWrapper.GetLineIsElided(EditControl, I);
    if B <> Old then
    begin
      Infos.Add(Pointer(I - 1));
      Old := B;
    end;
  end;

  if (Infos.Count mod 2) <> 0 then
    Infos.Add(Pointer(Obj.Context.LineCount));
{$ENDIF}

  Result := Infos.Count > 0;
end;

{$ENDIF}

{$ENDIF}

// 插入一段文本到当前正在编辑的源文件中，返回成功标志
function CnOtaInsertTextToCurSource(const Text: string; InsertPos: TInsertPos): Boolean;
{$IFNDEF STAND_ALONE}
var
{$IFDEF LAZARUS}
  P: TPoint;
  Editor: TSourceEditorInterface;
{$ELSE}
  iEditPosition: IOTAEditPosition;
  iEditView: IOTAEditView;
{$ENDIF}
{$ENDIF}
begin
{$IFDEF STAND_ALONE}
  Result := True; // 独立运行模式下啥都不做直接返回成功
{$ELSE}
  Result := False;
{$IFDEF LAZARUS}
  if not CnOtaMovePosInCurSource(InsertPos, 0, 0) then Exit;

  Editor := nil;
  if SourceEditorManagerIntf <> nil then
    Editor := SourceEditorManagerIntf.ActiveEditor;
  if Assigned(Editor) then
  begin
    P := Editor.CursorTextXY;
    Editor.ReplaceText(P, P, Text);
    Result := True;
  end;
{$ELSE}
  try
    iEditPosition := CnOtaGetEditPosition;
    if iEditPosition = nil then Exit;
    iEditView := CnOtaGetTopMostEditView;
    if iEditView = nil then Exit;
    if not CnOtaMovePosInCurSource(InsertPos, 0, 0) then Exit;
    CnOtaPositionInsertText(iEditPosition, Text);
    iEditView.Paint;
    Result := True;
  except
    ;
  end;
{$ENDIF}
{$ENDIF}
end;

// 获得当前编辑的源文件中光标的位置，返回成功标志
function CnOtaGetCurSourcePos(var Col, Row: Integer): Boolean;
{$IFNDEF STAND_ALONE}
var
{$IFDEF LAZARUS}
  P: TPoint;
  Editor: TSourceEditorInterface;
{$ELSE}
  iEditPosition: IOTAEditPosition;
{$ENDIF}
{$ENDIF}
begin
{$IFDEF STAND_ALONE}
  Col := 1;
  Row := 1;
  Result := True; // 独立运行模式下模拟返回固定位置
{$ELSE}
  Result := False;
{$IFDEF LAZARUS}
  Editor := nil;
  if SourceEditorManagerIntf <> nil then
    Editor := SourceEditorManagerIntf.ActiveEditor;
  if Assigned(Editor) then
  begin
    P := Editor.CursorTextXY;
    Row := P.Y;
    Col := P.X;
    Result := True;
  end;
{$ELSE}
  try
    iEditPosition := CnOtaGetEditPosition;
    if iEditPosition = nil then Exit;
    Col := iEditPosition.Column;
    Row := iEditPosition.Row;
    Result := True;
  except
    ;
  end;
{$ENDIF}
{$ENDIF}
end;

// 设定当前编辑的源文件中光标的位置，返回成功标志
function CnOtaSetCurSourcePos(Col, Row: Integer): Boolean;
{$IFNDEF STAND_ALONE}
var
{$IFDEF LAZARUS}
  P: TPoint;
  Editor: TSourceEditorInterface;
{$ELSE}
  iEditPosition: IOTAEditPosition;
{$ENDIF}
{$ENDIF}
begin
{$IFDEF STAND_ALONE}
  Result := True; // 独立运行模式下暂时啥都不做
{$ELSE}
  Result := False;
{$IFDEF LAZARUS}
  Editor := nil;
  if SourceEditorManagerIntf <> nil then
    Editor := SourceEditorManagerIntf.ActiveEditor;
  if Assigned(Editor) then
  begin
    P.X := Col;
    P.Y := Row;
    Editor.CursorTextXY := P;
    Result := True;
  end;
{$ELSE}
  try
    iEditPosition := CnOtaGetEditPosition;
    if iEditPosition = nil then Exit;
    iEditPosition.Move(Row, Col);
    Result := True;
  except
    ;
  end;
{$ENDIF}
{$ENDIF}
end;

// 设定当前编辑的源文件中光标的位置，返回成功标志
function CnOtaSetCurSourceCol(Col: Integer): Boolean;
{$IFNDEF STAND_ALONE}
var
{$IFDEF LAZARUS}
  P: TPoint;
  Editor: TSourceEditorInterface;
{$ELSE}
  iEditPosition: IOTAEditPosition;
{$ENDIF}
{$ENDIF}
begin
{$IFDEF STAND_ALONE}
  Result := True; // 独立运行模式下暂时啥都不做
{$ELSE}
  Result := False;
{$IFDEF LAZARUS}
  Editor := nil;
  if SourceEditorManagerIntf <> nil then
    Editor := SourceEditorManagerIntf.ActiveEditor;
  if Assigned(Editor) then
  begin
    P.X := Col;
    P.Y := Editor.CursorTextXY.Y;
    Editor.CursorTextXY := P;
    Result := True;
  end;
{$ELSE}
  try
    iEditPosition := CnOtaGetEditPosition;
    if iEditPosition = nil then Exit;
    iEditPosition.Move(iEditPosition.Row, Col);
    Result := True;
  except
    ;
  end;
{$ENDIF}
{$ENDIF}
end;

// 设定当前编辑的源文件中光标的位置，返回成功标志
function CnOtaSetCurSourceRow(Row: Integer): Boolean;
{$IFNDEF STAND_ALONE}
var
{$IFDEF LAZARUS}
  P: TPoint;
  Editor: TSourceEditorInterface;
{$ELSE}
  iEditPosition: IOTAEditPosition;
{$ENDIF}
{$ENDIF}
begin
{$IFDEF STAND_ALONE}
  Result := True; // 独立运行模式下暂时啥都不做
{$ELSE}
  Result := False;
{$IFDEF LAZARUS}
  Editor := nil;
  if SourceEditorManagerIntf <> nil then
    Editor := SourceEditorManagerIntf.ActiveEditor;
  if Assigned(Editor) then
  begin
    P.X := Editor.CursorTextXY.X;
    P.Y := Row;
    Editor.CursorTextXY := P;
    Result := True;
  end;
{$ELSE}
  try
    iEditPosition := CnOtaGetEditPosition;
    if iEditPosition = nil then Exit;
    iEditPosition.Move(Row, iEditPosition.Column);
    Result := True;
  except
    ;
  end;
{$ENDIF}
{$ENDIF}
end;

// 在当前源文件中移动光标
function CnOtaMovePosInCurSource(APos: TInsertPos; OffsetRow, OffsetCol: Integer): Boolean;
{$IFNDEF STAND_ALONE}
var
{$IFDEF LAZARUS}
  P: TPoint;
  Editor: TSourceEditorInterface;
{$ELSE}
  iEditPosition: IOTAEditPosition;
{$ENDIF}
{$ENDIF}
begin
{$IFDEF STAND_ALONE}
  Result := True; // 独立运行模式下暂时啥都不做
{$ELSE}
  Result := False;
{$IFDEF LAZARUS}
  Editor := nil;
  if SourceEditorManagerIntf <> nil then
    Editor := SourceEditorManagerIntf.ActiveEditor;
  if Assigned(Editor) then
  begin
    P := Editor.CursorTextXY;
    case APos of
      ipFileHead:
        begin
          P.X := 1;
          P.Y := 1;
        end;
      ipFileEnd:
        begin
          P.Y := Editor.Lines.Count;
          if Editor.Lines.Count > 0 then
            P.X := Length(Editor.Lines[Editor.Lines.Count - 1])
          else
            P.X := 1;
        end;
      ipLineHead:
        begin
          P.X := 1;
        end;
      ipLineEnd:
        begin
          if P.Y <= Editor.Lines.Count then
            P.X := Length(Editor.Lines[P.Y - 1])
          else
            P.X := 1;
        end;
    end;

    if (OffsetRow <> 0) or (OffsetCol <> 0) then
    begin
      P.X := P.X + OffsetCol;
      P.Y := P.Y + OffsetRow;
    end;
    Editor.CursorTextXY := P;
    Result := True;
  end;
{$ELSE}
  try
    iEditPosition := CnOtaGetEditPosition;
    if iEditPosition = nil then Exit;
    case APos of
      ipFileHead: if not iEditPosition.Move(1, 1) then Exit;
      ipFileEnd: if not iEditPosition.MoveEOF then Exit;
      ipLineHead: if not iEditPosition.MoveBOL then Exit;
      ipLineEnd: if not iEditPosition.MoveEOL then Exit;
    end;
    if (OffsetRow <> 0) or (OffsetCol <> 0) then
      if not iEditPosition.MoveRelative(OffsetRow, OffsetCol) then Exit;
    Result := True;
  except
    ;
  end;
{$ENDIF}
{$ENDIF}
end;

procedure CnOtaInsertTextIntoEditor(const Text: string);
{$IFDEF DELPHI_OTA}
var
  EditView: IOTAEditView;
  Position: Longint;
  EditPos: TOTAEditPos;
{$ENDIF}
begin
{$IFNDEF STAND_ALONE}
{$IFDEF LAZARUS}
  if (SourceEditorManagerIntf <> nil) and (SourceEditorManagerIntf.ActiveEditor <> nil) then
  begin
    SourceEditorManagerIntf.ActiveEditor.ReplaceText(SourceEditorManagerIntf.ActiveEditor.CursorTextXY,
      SourceEditorManagerIntf.ActiveEditor.CursorTextXY, Text);
  end;
{$ELSE}
  EditView := CnOtaGetTopMostEditView;
  Assert(Assigned(EditView));
  EditPos := EditView.CursorPos;

{$IFNDEF CNWIZARDS_MINIMUM}
  if not CnOtaConvertEditPosToLinearPos(Pointer(EditView), EditPos, Position) then
    Exit;
{$ENDIF}

{$IFDEF UNICODE}
  CnOtaInsertTextIntoEditorAtPosW(Text, Position);
{$ELSE}
  CnOtaInsertTextIntoEditorAtPos(Text, Position);
{$ENDIF}
  EditView.MoveViewToCursor;
  EditView.Paint;
{$ENDIF}
{$ENDIF}
end;

{$IFNDEF STAND_ALONE}

function CnGeneralGetCurrLinearPos(SourceEditor: TCnSourceEditorInterface): Integer;
{$IFDEF BDS}
var
  Stream: TMemoryStream;
  Utf8Text: AnsiString;
  WideText: WideString;
{$ENDIF}
begin
  Result := CnOtaGetCurrLinearPos(SourceEditor);
{$IFDEF BDS}
  // Utf8 偏移量需转换成 Utf16 偏移量，等于取 1 到 Utf8 偏移量的子串，转 UnicodeString 再求字符长度
  if Result <= 0 then
    Exit;

  Stream := TMemoryStream.Create;
  try
    CnGeneralSaveEditorToUtf8Stream(SourceEditor, Stream); // 返回 Stream 是 Utf8
    if Stream.Size <= 0 then
      Exit;

    if Stream.Size < Result then
      Result := Stream.Size;

    SetLength(Utf8Text, Result);
    Move(Stream.Memory^, Utf8Text[1], Result);
    WideText := CnUtf8DecodeToWideString(Utf8Text);
    Result := Length(WideText);
  finally
    Stream.Free;
  end;
{$ENDIF}
end;

// 返回 SourceEditor 当前光标位置的线性地址，均为 0 开始的 Ansi/Utf8/Utf8
function CnOtaGetCurrLinearPos(SourceEditor: TCnSourceEditorInterface): Integer;
var
{$IFDEF LAZARUS}
  Editor: TSourceEditorInterface;
{$ELSE}
  IEditView: IOTAEditView;
  EditPos: TOTAEditPos;
{$ENDIF}
begin
{$IFDEF LAZARUS}
  if not Assigned(SourceEditor) and (SourceEditorManagerIntf <> nil) then
    SourceEditor := SourceEditorManagerIntf.ActiveEditor;

  if SourceEditor <> nil then
  begin
    Result := SourceEditor.SelStart;
  end
  else
    Result := 0;
{$ELSE}
  if not Assigned(SourceEditor) then
    SourceEditor := CnOtaGetCurrentSourceEditor;
  if SourceEditor.EditViewCount > 0 then
  begin
    IEditView := CnOtaGetTopMostEditView(SourceEditor);
    Assert(IEditView <> nil);
    EditPos := IEditView.CursorPos;

    Result := CnOtaGetLinePosFromEditPos(EditPos, SourceEditor);
  end
  else
    Result := 0;
{$ENDIF}
end;

{$ENDIF}

// 封装的解析器解析 Pascal 代码的过程
procedure CnGeneralPasParserParseSource(Parser: TCnGeneralPasStructParser;
  Stream: TMemoryStream; AIsDpr, AKeyOnly: Boolean);
begin
  if (Parser = nil) or (Stream = nil) then
    Exit;

{$IFDEF LAZARUS}
  Parser.ParseSource(PWideChar(Stream.Memory), AIsDpr, AKeyOnly);
{$ELSE}
{$IFDEF SUPPORT_WIDECHAR_IDENTIFIER}
  Parser.ParseSource(PWideChar(Stream.Memory), AIsDpr, AKeyOnly);
{$ELSE}
  Parser.ParseSource(PAnsiChar(Stream.Memory), AIsDpr, AKeyOnly);
{$ENDIF}
{$ENDIF}
end;

// 封装的解析器解析 Pascal 代码中的字符串的过程，不包括对当前光标的处理
procedure CnGeneralPasParserParseString(Parser: TCnGeneralPasStructParser;
  Stream: TMemoryStream);
begin
  if (Parser = nil) or (Stream = nil) then
    Exit;

{$IFDEF LAZARUS}
  Parser.ParseString(PWideChar(Stream.Memory));
{$ELSE}
{$IFDEF SUPPORT_WIDECHAR_IDENTIFIER}
  Parser.ParseString(PWideChar(Stream.Memory));
{$ELSE}
  Parser.ParseString(PAnsiChar(Stream.Memory));
{$ENDIF}
{$ENDIF}
end;

// 封装的解析器解析 Cpp 代码的过程
procedure CnGeneralCppParserParseSource(Parser: TCnGeneralCppStructParser;
  Stream: TMemoryStream; CurrLine: Integer; CurCol: Integer;
  ParseCurrent: Boolean; NeedRoundSquare: Boolean);
begin
  if (Parser = nil) or (Stream = nil) then
    Exit;

{$IFDEF LAZARUS}
  Parser.ParseSource(PWideChar(Stream.Memory), Stream.Size div SizeOf(WideChar),
    CurrLine, CurCol, ParseCurrent, NeedRoundSquare);
{$ELSE}
{$IFDEF SUPPORT_WIDECHAR_IDENTIFIER}
  Parser.ParseSource(PWideChar(Stream.Memory), Stream.Size div SizeOf(WideChar),
    CurrLine, CurCol, ParseCurrent, NeedRoundSquare);
{$ELSE}
  Parser.ParseSource(PAnsiChar(Stream.Memory), Stream.Size, CurrLine, CurCol,
    ParseCurrent, NeedRoundSquare);
{$ENDIF}
{$ENDIF}
end;

// 封装的解析器解析 C/C++ 代码中的字符串的过程，不包括对当前光标的处理
procedure CnGeneralCppParserParseString(Parser: TCnGeneralCppStructParser;
  Stream: TMemoryStream);
begin
  if (Parser = nil) or (Stream = nil) then
    Exit;

{$IFDEF LAZARUS}
  Parser.ParseString(PWideChar(Stream.Memory), Stream.Size div SizeOf(WideChar));
{$ELSE}
{$IFDEF SUPPORT_WIDECHAR_IDENTIFIER}
  Parser.ParseString(PWideChar(Stream.Memory), Stream.Size div SizeOf(WideChar));
{$ELSE}
  Parser.ParseString(PAnsiChar(Stream.Memory), Stream.Size);
{$ENDIF}
{$ENDIF}
end;

{$IFNDEF STAND_ALONE}

procedure CnGeneralParsePasCodePosInfo(EditBuffer: TCnEditBufferInterface;
  Line, Col: Integer; var PosInfo: TCodePosInfo);
var
  Stream: TMemoryStream;
{$IFNDEF UNICODE}
  CurrPos: Integer;
  EditPos: TOTAEditPos;
{$ENDIF}
begin
  Stream := TMemoryStream.Create;
  try
    CnGeneralSaveEditorToStream(EditBuffer, Stream); // Ansi/Utf16/Utf16

{$IFDEF LAZARUS}
    ParsePasCodePosInfoW(PChar(Stream.Memory), Line, Col, PosInfo); // Utf16
{$ELSE}
{$IFDEF UNICODE}
    ParsePasCodePosInfoW(PChar(Stream.Memory), Line, Col, PosInfo); // Utf16
{$ELSE}
  {$IFDEF IDE_STRING_ANSI_UTF8}
    ParsePasCodePosInfoW(PWideChar(Stream.Memory), Line, Col, PosInfo); // Utf16
  {$ELSE}
    EditPos.Line := Line;
    EditPos.Col := Col;
    CurrPos := CnOtaGetLinePosFromEditPos(EditPos);

    ParsePasCodePosInfo(PChar(Stream.Memory), CurrPos, PosInfo); // Ansi
  {$ENDIF}
{$ENDIF}
{$ENDIF}
  finally
    Stream.Free;
  end;
end;

procedure CnGeneralParseCppCodePosInfo(EditBuffer: TCnEditBufferInterface;
  Line, Col: Integer; var PosInfo: TCodePosInfo);
var
  Stream: TMemoryStream;
{$IFNDEF UNICODE}
  CurrPos: Integer;
  EditPos: TOTAEditPos;
{$ENDIF}
begin
  Stream := TMemoryStream.Create;
  try
    CnGeneralSaveEditorToStream(EditBuffer, Stream); // Ansi/Utf16/Utf16

{$IFDEF LAZARUS}
    ParseCppCodePosInfoW(PChar(Stream.Memory), Line, Col, PosInfo); // Utf16
{$ELSE}
{$IFDEF UNICODE}
    ParseCppCodePosInfoW(PChar(Stream.Memory), Line, Col, PosInfo); // Utf16
{$ELSE}
  {$IFDEF IDE_STRING_ANSI_UTF8}
    ParseCppCodePosInfoW(PWideChar(Stream.Memory), Line, Col, PosInfo); // Utf16
  {$ELSE}
    EditPos.Line := Line;
    EditPos.Col := Col;
    CurrPos := CnOtaGetLinePosFromEditPos(EditPos);

    ParseCppCodePosInfo(PChar(Stream.Memory), CurrPos, PosInfo); // Ansi
  {$ENDIF}
{$ENDIF}
{$ENDIF}
  finally
    Stream.Free;
  end;
end;

{$ENDIF}

{$IFNDEF CNWIZARDS_MINIMUM}

function CnOtaGetCurrentCharPosFromCursorPosForParser(out CharPos: TOTACharPos): Boolean;
var
  Text: string;
  LineNo: Integer;
  CharIndex: Integer;
begin
  Result := False;
{$IFNDEF STAND_ALONE}
{$IFDEF LAZARUS}
  if (SourceEditorManagerIntf <> nil) and (SourceEditorManagerIntf.ActiveEditor <> nil) then
  begin
    Text := SourceEditorManagerIntf.ActiveEditor.CurrentLineText;
    CharPos.Line := SourceEditorManagerIntf.ActiveEditor.CursorTextXY.Y;
    CharPos.CharIndex := 0;

    // Text 从 1 到 x - 1 的 Copy 子串
    CharIndex := SourceEditorManagerIntf.ActiveEditor.CursorTextXY.X;
    if CharIndex > 0 then
    begin
      Text := Copy(Text, 1, CharIndex - 1);
      CharPos.CharIndex := Length(Utf8Decode(Text));
    end;
    Result := True;
  end;
{$ELSE}
{$IFDEF UNICODE}
  if not CnNtaGetCurrLineTextW(Text, LineNo, CharIndex) then
    Exit;
{$ELSE}
  if not CnNtaGetCurrLineText(Text, LineNo, CharIndex) then
    Exit;

  {$IFDEF IDE_STRING_ANSI_UTF8}
    // CharIndex is Utf8, convert to Utf16
    Delete(Text, CharIndex + 1, MaxInt);
    CharIndex := Length(UTF8Decode(Text));
  {$ENDIF}
{$ENDIF}
  CharPos.Line := LineNo;
  CharPos.CharIndex := CharIndex;
  Result := True;
{$ENDIF}
{$ENDIF}
end;

{$ENDIF}

// 保存编辑器文本到流中
function CnOtaSaveEditorToStream(Editor: TCnSourceEditorInterface; Stream: TMemoryStream;
  FromCurrPos: Boolean; CheckUtf8: Boolean; AlternativeWideChar: Boolean): Boolean;
{$IFNDEF STAND_ALONE}
var
{$IFDEF LAZARUS}
  I, X, Y: Integer;
  Utf8Text, Text: string;
  UniText: UnicodeString;
  List: TStringList;
{$ENDIF}
{$IFDEF DELPHI_OTA}
  IPos: Integer;
  PreSize: Integer;
{$ENDIF}
{$ENDIF}
begin
  Assert(Stream <> nil);
  Result := False;

  if Editor = nil then
  begin
    Editor := CnOtaGetCurrentSourceEditor;
    if Editor = nil then
      Exit;
  end;

{$IFDEF DELPHI_OTA}
  if Editor.EditViewCount > 0 then
  begin
    if FromCurrPos then
      IPos := CnOtaGetCurrLinearPos(Editor)
    else
      IPos := 0;

    // 如果此文件未保存，则会出现 FileSize 与其不一致的情况，
    // 可能导致 PreSize 为负从而出现问题
    if FileExists(Editor.FileName) then
      PreSize := Round(GetFileSize(Editor.FileName) * 1.5) - IPos
    else
      PreSize := 0;

    // 修补上述问题
    if PreSize < 0 then
      PreSize := 0;

    CnOtaSaveEditorToStreamEx(Editor, Stream, IPos, 0, PreSize, CheckUtf8, AlternativeWideChar);
    Result := True;
  end;
{$ENDIF}

{$IFDEF LAZARUS}
  if FromCurrPos then
  begin
    X := Editor.CursorTextXY.X;
    Y := Editor.CursorTextXY.Y;

    List := TStringList.Create;
    try
      // Y - 1 行的 X 列到尾，Y 行到尾
      List.Add(Copy(Editor.Lines[Y - 1], X, MaxInt));
      for I := Y to Editor.Lines.Count - 1 do
        List.Add(Editor.Lines[I]);

      Utf8Text := List.Text;
    finally
      List.Free;
    end;
  end
  else
    Utf8Text := Editor.SourceText;

  if CheckUtf8 then
  begin
    AlternativeWideChar := AlternativeWideChar and _UNICODE_STRING and CodePageOnlySupportsEnglish;

    if AlternativeWideChar then
    begin
      // 纯英文 OS 下不能按照后面的转 Ansi，以免丢字符。
      // 需要转成 UTF16 的再硬替成 Ansi。
      UniText := UnicodeString(Utf8Text);
      Text := ConvertUtf16ToAlterDisplayAnsi(PWideChar(UniText));
    end
    else
    begin
      Text := CnUtf8ToAnsi2(Utf8Text);
    end;

    // 写 Text
    Stream.Size := Length(Text) + 1;
    Stream.Position := 0;
    Stream.Write(PAnsiChar(Text)^, Length(Text) + 1);
  end
  else
  begin
    // 直接写 Utf8Text
    Stream.Size := Length(Utf8Text) + 1;
    Stream.Position := 0;
    Stream.Write(PAnsiChar(Utf8Text)^, Length(Utf8Text) + 1);
  end;
  Result := True;
{$ENDIF}
end;

// 保存当前编辑器文本到流中
function CnOtaSaveCurrentEditorToStream(Stream: TMemoryStream; FromCurrPos:
  Boolean; CheckUtf8: Boolean; AlternativeWideChar: Boolean): Boolean;
begin
  Result := CnOtaSaveEditorToStream(nil, Stream, FromCurrPos, CheckUtf8, AlternativeWideChar);
end;

// 移动光标到指定位置，如果 EditView 为空使用当前值。
procedure CnOtaGotoPosition(Position: Longint; EditView: TCnEditViewSourceInterface; Middle: Boolean);
var
  CurPos: TOTAEditPos;
  CharPos: TOTACharPos;
begin
  if not Assigned(EditView) then
    EditView := CnOtaGetTopMostEditView;
  Assert(Assigned(EditView));

{$IFDEF LAZARUS}
  EditView.SelStart := Position;
  EditView.SelEnd := Position;
{$ENDIF}

{$IFDEF DELPHI_OTA}
  CharPos := CnOtaGetCharPosFromPos(Position, EditView);
  CurPos.Col := CharPos.CharIndex + 1;
  CurPos.Line := CharPos.Line;
  CnOtaGotoEditPos(CurPos, EditView, Middle);
{$ENDIF}
end;

// 在指定位置处插入文本，如果 SourceEditor 为空使用当前值。
procedure CnOtaInsertTextIntoEditorAtPos(const Text: string; Position: Longint;
  SourceEditor: TCnSourceEditorInterface);
{$IFDEF DELPHI_OTA}
var
  EditWriter: IOTAEditWriter;
{$ENDIF}
begin
  if Text = '' then
    Exit;

{$IFDEF DELPHI_OTA}
  EditWriter := CnOtaGetEditWriterForSourceEditor(SourceEditor);
  try
    EditWriter.CopyTo(Position);
  {$IFDEF UNICODE}
    EditWriter.Insert(PAnsiChar(ConvertTextToEditorTextW(Text)));
  {$ELSE}
    EditWriter.Insert(PAnsiChar(ConvertTextToEditorText(Text)));
  {$ENDIF}
  finally
    EditWriter := nil;
  end;
{$ENDIF}

{$IFDEF LAZARUS}
  if SourceEditor = nil then
    SourceEditor := CnOtaGetCurrentSourceEditor;

  if SourceEditor <> nil then
  begin
    SourceEditor.SelStart := Position;
    SourceEditor.SelEnd := Position;

    SourceEditor.ReplaceText(SourceEditor.CursorTextXY, SourceEditor.CursorTextXY, Text);
  end;
{$ENDIF}
end;

// 插入一行文本到当前 EditView，Line 为行号，Text 为单行文本
procedure CnOtaInsertSingleLine(Line: Integer; const Text: string;
  EditView: TCnEditViewSourceInterface);
begin
  if not Assigned(EditView) then
    EditView := CnOtaGetTopMostEditView;

  if Assigned(EditView) then
  begin
{$IFDEF DELPHI_OTA}
    if Line > 1 then
    begin
      // 先插入一个换行
      EditView.Position.Move(Line - 1, 1);
      EditView.Position.MoveEOL;
    end
    else
    begin
      EditView.Position.Move(1, 1);
    end;
    CnOtaPositionInsertText(EditView.Position, CRLF);
    // 再插入文本以避免下一行自动缩进
    EditView.Position.Move(Line, 1);
    CnOtaPositionInsertText(EditView.Position, Text);
    EditView.Paint;
{$ENDIF}

{$IFDEF LAZARUS}
    EditView.InsertLine(Line, Text);
{$ENDIF}
  end;
end;

// 封装的一通用方法，使用 Filer 将流内容加载入指定文件。流要求 Ansi/Utf16/Utf16，
// 末尾不能有结束字符 #0。不区分磁盘文件还是内存，供 Ansi 与 Wide 版的语法处理后写入文件用
function CnGeneralFilerLoadFileFromStream(const FileName: string; Stream: TMemoryStream): Boolean;
{$IFDEF IDE_STRING_ANSI_UTF8}
var
  Utf8: AnsiString;
  Text: WideString;
{$ENDIF}
begin
  Result := False;
  if Stream.Size <= 0 then
    Exit;
{$IFDEF IDE_STRING_ANSI_UTF8}
  // BDS 2005~2007 的 Stream 要求是 Utf8，需要从 Utf16 转换而来
  SetLength(Text, Stream.Size div SizeOf(WideChar));
  Move(Stream.Memory^, Text[1], Length(Text) * SizeOf(WideChar));
  Utf8 := CnUtf8EncodeWideString(Text);

  Stream.Size := Length(Utf8);
  Stream.Position := 0;
  Stream.Write(PAnsiChar(Utf8)^, (Length(Utf8)));
  Stream.Position := 0;
{$ENDIF}
  EditFilerLoadFileFromStream(FileName, Stream, False);
  Result := True;
end;

// 封装的一通用方法，使用 Filer 将指定文件内容保存至流中，Ansi/Utf16/Utf16，末尾均有结束字符 #0，
// 不区分磁盘文件还是内存，供 Ansi 与 Wide 版的语法分析用
function CnGeneralFilerSaveFileToStream(const FileName: string; Stream: TMemoryStream): Boolean;
{$IFDEF IDE_STRING_ANSI_UTF8}
var
  Utf8: AnsiString;
  Text: WideString;
{$ENDIF}
begin
  EditFilerSaveFileToStream(FileName, Stream, False);
{$IFDEF IDE_STRING_ANSI_UTF8}
  // BDS 2005~2007 的 Stream 如从 IDE 中读出，则可能是 Utf8，需要转换成 Utf16
  if Stream.Size > 0 then
  begin
    SetLength(Utf8, Stream.Size);
    Move(Stream.Memory^, Utf8[1], Stream.Size);
    Text := CnUtf8DecodeToWideString(Utf8);

    if Text <> '' then
    begin
      Stream.Size := (Length(Text) + 1) * SizeOf(WideChar);
      Stream.Position := 0;
      Stream.Write(Pointer(Text)^, (Length(Text) + 1) * SizeOf(WideChar));
    end
    else
    begin
      // 如果转 UTF16 失败，说明不是 Utf8，当成 Ansi 处理，直接转换为 WideString
{$IFDEF DEBUG}
      CnDebugger.LogMsg('CnGeneralFilerSaveFileToStream Utf8 to Wide Fail, use Ansi to Wide.');
{$ENDIF}
      Text := WideString(Utf8);
    end;
  end;
{$ENDIF}
  Result := Stream.Size > 0;
end;

// 封装的一通用方法，将 General 系列取到的 Stream 格式的 Ansi/Utf16/Utf16/Utf16 内容写入对应格式的 StringList
procedure CnGeneralStringsLoadFromStream(Strings: TCnIdeStringList; Stream: TMemoryStream);
var
  BomStream: TMemoryStream;

  procedure MakeBomStream;
  var
    C: Byte;
  begin
    // 写入要插入的两个字节
    C := $FF;
    BomStream.Write(C, SizeOf(Byte));
    C := $FE;
    BomStream.Write(C, SizeOf(Byte));

    // 将原流的所有数据复制到临时流（从当前位置之后追加）
    Stream.Position := 0;
    BomStream.CopyFrom(Stream, Stream.Size);
    BomStream.Position := 0;
  end;

begin
  BomStream := nil;
  try
{$IFDEF UNICODE}
    Strings.LoadFromStream(Stream, TEncoding.Unicode);
{$ELSE}
  {$IFDEF IDE_STRING_ANSI_UTF8}
    BomStream := TMemoryStream.Create;
    MakeBomStream;
    Strings.LoadFromStream(BomStream);   // TCnWideStringList 加载 WideString
  {$ELSE}
    {$IFDEF FPC}
    BomStream := TMemoryStream.Create;
    MakeBomStream;
    Strings.LoadFromStream(BomStream);   // TCnWideStringList 加载 WideString
    {$ELSE}
    Strings.LoadFromStream(Stream);      // D567 的 Ansi
    {$ENDIF}
  {$ENDIF}
{$ENDIF}
  finally
    BomStream.Free;
  end;
end;

// 封装的一通用方法，将 Ansi/Utf16/Utf16/Utf16 格式的 StringList 的内容写入 Stream 中供 General 系列使用
procedure CnGeneralStringsSaveToStream(Strings: TCnIdeStringList; Stream: TMemoryStream);

  procedure RemoveUtf16Bom;
  var
    P: PByteArray;
    NewSize: Int64;
  begin
    if Stream.Size < 2 then
      Exit;

    P := PByteArray(Stream.Memory);
    if (P[0] = $FF) and (P[1] = $FE) then
    begin
      NewSize := Stream.Size - 2;
      if NewSize > 0 then
        Move(P[2], P[0], NewSize);

      Stream.Size := NewSize;
    end;
  end;

begin
{$IFDEF UNICODE}
  // Unicode 下尽量先声明不写 BOM，不支持而写了，再删
  {$IFDEF TSTRINGS_HAS_WRITEBOM}
  Strings.WriteBOM := False;
  {$ENDIF}
  Strings.SaveToStream(Stream, TEncoding.Unicode);
  {$IFNDEF TSTRINGS_HAS_WRITEBOM}
  RemoveUtf16Bom;
  {$ENDIF}
{$ELSE}
  {$IFDEF IDE_STRING_ANSI_UTF8}
  Strings.WriteBOM := False;
  Strings.SaveToStream(Stream, wlfUnicode);
  {$ELSE}
    {$IFDEF FPC}
    Strings.WriteBOM := False;
    Strings.SaveToStream(Stream, wlfUnicode);
    {$ELSE}
    Strings.SaveToStream(Stream);
    {$ENDIF}
  {$ENDIF}
{$ENDIF}
end;

// 封装的一通用方法，获取选择区字符串，返回格式 Ansi/Utf16/Utf16/Utf16
function CnGeneralGetSelectionOfView(View: TCnEditViewSourceInterface): TCnIdeTokenString;
var
  S: string;
begin
  Result := '';

  if View = nil then
    View := CnOtaGetTopMostEditView;
  if View = nil then
    Exit;

{$IFDEF DELPHI_OTA}
  if (View.Block <> nil) and View.Block.IsValid then
  begin
    S := View.Block.Text; // Ansi/Utf8/Utf16
{$IFDEF IDE_STRING_ANSI_UTF8}
    Result := CnUtf8DecodeToWideString(S); // Utf8 转 Utf16
{$ELSE}
    Result := S;
{$ENDIF}
  end;
{$ENDIF}
{$IFDEF LAZARUS}
  if View.Selection <> '' then // Utf8 转 Utf16
    Result := CnUtf8DecodeToWideString(View.Selection);
{$ENDIF}
end;

// 封装的一通用方法，设置选择区字符串，要求字符串格式 Ansi/Utf16/Utf16/Utf16
procedure CnGeneralSetSelectionOfView(const Str: TCnIdeTokenString;
  View: TCnEditViewSourceInterface);
begin
  if View = nil then
    View := CnOtaGetTopMostEditView;
  if View = nil then
    Exit;

{$IFDEF DELPHI_OTA}
{$IFDEF IDE_STRING_ANSI_UTF8}
  CnOtaReplaceCurrentSelectionUtf8(CnUtf8EncodeWideString(Str), True); // Utf16 转 Utf8
{$ELSE}
  CnOtaReplaceCurrentSelection(Str, True);  // Ansi/Utf16
{$ENDIF}
{$ENDIF}

{$IFDEF LAZARUS}
  // TODO: NOT Implemented
  raise Exception.Create('NOT Implemented');
  // View.Selection := CnUtf8EncodeWideString(Str);    // Utf16 转 Utf8
{$ENDIF}
end;

// 将解析器解析出来的 Token 的行列转换成 IDE 所需的 EditPos
procedure ConvertGeneralTokenPos({$IFDEF DELPHI_OTA} EditView: Pointer; {$ENDIF}
  AToken: TCnGeneralPasToken);
{$IFDEF DELPHI_OTA}
var
  EditPos: TOTAEditPos;
  CharPos: TOTACharPos;
{$ENDIF}
begin
{$IFDEF DELPHI_OTA}
  // 将解析器解析出来的字符偏移转换成 CharPos
  CnConvertGeneralTokenPositionToCharPos(EditView, AToken, CharPos);
  // 再把 CharPos 转换成 EditPos
  CnOtaConvertEditViewCharPosToEditPos(EditView,
    CharPos.Line, CharPos.CharIndex, EditPos);

  AToken.EditCol := EditPos.Col;
  AToken.EditLine := EditPos.Line;
{$IFDEF IDE_STRING_ANSI_UTF8}
  // D2005~2007 下 EditPos 的 Col 是 Utf8 的，但绘制需要 Ansi 的，
  // 所以额外开个属性使用其 AnsiIndex
  AToken.EditAnsiCol := AToken.AnsiIndex + 1;
{$ENDIF}
{$ENDIF}
{$IFDEF LAZARUS}
  // Lazarus 下先这么简单转换
  AToken.EditLine := AToken.LineNumber + 1;
  AToken.EditCol := AToken.CharIndex + 1;
{$ENDIF}
end;

// 取得当前编辑器源代码
function CnOtaGetCurrentEditorSource(CheckUtf8: Boolean): string;
var
  Strm: TMemoryStream;
begin
  Strm := TMemoryStream.Create;
  try
    if CnOtaSaveCurrentEditorToStream(Strm, False, CheckUtf8) then
      Result := string(PAnsiChar(Strm.Memory));
  finally
    Strm.Free;
  end;
end;

// 设置当前编辑器源代码
procedure CnOtaSetCurrentEditorSource(const Text: string);
{$IFDEF DELPHI_OTA}
var
  EditWriter: IOTAEditWriter;
{$ENDIF}
begin
  if Text = '' then
    Exit;

{$IFDEF DELPHI_OTA}
  EditWriter := CnOtaGetEditWriterForSourceEditor(nil);
  try
    EditWriter.DeleteTo(MaxInt);
  {$IFDEF UNICODE}
    EditWriter.Insert(PAnsiChar(ConvertTextToEditorTextW(Text)));
  {$ELSE}
    EditWriter.Insert(PAnsiChar(ConvertTextToEditorText(Text)));
  {$ENDIF}
  finally
    EditWriter := nil;
  end;
{$ENDIF}

{$IFDEF LAZARUS}
  if CnOtaGetCurrentSourceEditor <> nil then
    CnOtaGetCurrentSourceEditor.Lines.Text := Text;
{$ENDIF}
end;

// 编辑位置转换为线性位置
function CnOtaEditPosToLinePos(EditPos: TOTAEditPos; EditView: TCnEditViewSourceInterface): Integer;
{$IFNDEF STAND_ALONE}
var
{$IFDEF DELPHI_OTA}
  CharPos: TOTACharPos;
{$ENDIF}
{$IFDEF LAZARUS}
  I: Integer;
  P: TPoint;
{$ENDIF}
{$ENDIF}
begin
  Result := 0;
  if EditView = nil then
    EditView := CnOtaGetTopMostEditView;

{$IFDEF DELPHI_OTA}
  if Assigned(EditView) then
  begin
    EditView.ConvertPos(True, EditPos, CharPos);
    Result := EditView.CharPosToPos(CharPos);
  end
  else
    Result := 0;
{$ENDIF}

{$IFDEF LAZARUS}
  // 都是 Utf8 无需编解码了
  P.X := EditPos.Col;
  P.Y := EditPos.Line;

  // 从首行到当前行前一行的所有长度（包括每行尾的回车换行）
  if P.Y > 1 then
  begin
    for I := 0 to P.Y - 2 do
      Result := Result + Length(EditView.Lines[I]) + 2; // Lines 的下标、前一行，因而各减一
  end;

  if P.X > 1 then
    Result := Result + P.X - 1;
{$ENDIF}
end;

// 线性位置转换为编辑位置
function CnOtaLinePosToEditPos(LinePos: Integer; EditView: TCnEditViewSourceInterface): TOTAEditPos;
{$IFNDEF STAND_ALONE}
var
{$IFDEF DELPHI_OTA}
  CharPos: TOTACharPos;
{$ENDIF}
{$IFDEF LAZARUS}
  I, T: Integer;
  P: TPoint;
{$ENDIF}
{$ENDIF}
begin
  if EditView = nil then
    EditView := CnOtaGetTopMostEditView;

{$IFDEF DELPHI_OTA}
  if Assigned(EditView) then
  begin
    CharPos := CnOtaGetCharPosFromPos(LinePos, EditView);
    EditView.ConvertPos(False, Result, CharPos);
  end
  else
  begin
    Result.Col := 0;
    Result.Line := 0;
  end;
{$ENDIF}

{$IFDEF LAZARUS}
  // 都是 Utf8 无需编解码了

  // 叠加计算每行的长度（包括每行尾的回车换行）
  Result.Line := 1;
  Result.Col := 1;
  T := 0;

  for I := 0 to EditView.LineCount - 1 do
  begin
    T := T + Length(EditView.Lines[I]) + 2; // Lines 的下标、前一行，因而各减一
    // T 拿到本行尾

    if T >= LinePos then // 如果本行尾超出需要找的位置，说明位置在本行
    begin
      Result.Line := I + 1;
      if T > LinePos then
      begin
        T := T - (Length(EditView.Lines[I]) + 2); // T 回到本行头
        Result.Col := LinePos - T;
      end;
    end;
  end;
{$ENDIF}
end;

{$IFNDEF CNWIZARDS_MINIMUM}

procedure CnOtaGotoEditPosAndRepaint(EditView:
  {$IFDEF DELPHI_OTA} TCnEditViewSourceInterface {$ENDIF}
  {$IFDEF LAZARUS} TControl {$ENDIF}
  {$IFDEF STAND_ALONE} Pointer {$ENDIF};
  EditPosLine: Integer; EditPosCol: Integer);
{$IFNDEF STAND_ALONE}
var
{$IFDEF DELPHI_OTA}
  EditControl: TControl;
  EditPos: TOTAEditPos; // 都是 1 开始
{$ENDIF}
{$IFDEF LAZARUS}
  SynEd: TSynEdit;
{$ENDIF}
{$ENDIF}
begin
  if EditView <> nil then
  begin
{$IFDEF DELPHI_OTA}
    if EditPosLine > 0 then
    begin
      EditPos.Line := EditPosLine;
      if EditPosCol <= 0 then
        EditPos.Col := 1
      else
        EditPos.Col := EditPosCol;

      EditView.CursorPos := EditPos;
      if EditPosCol <= 0 then
        EditView.Center(EditPosLine, 1);

      CnOtaMakeSourceVisible(EditView.Buffer.FileName);
      EditView.MoveViewToCursor;
      EditView.Paint;

      EditControl := GetCurrentEditControl;
      if (EditControl <> nil) and (EditControl is TWinControl) then
        (EditControl as TWinControl).SetFocus;
    end;
{$ENDIF}

{$IFDEF LAZARUS}
  SynEd := GetSynEditOfControl(EditView);
  if (SynEd <> nil) and (EditPosLine > 0) then
  begin
    if EditPosCol <= 0 then
      EditPosCol := 1;
    SynEd.CaretXY := Point(EditPosCol, EditPosLine);
    SynEd.EnsureCursorPosVisible;
  end;
{$ENDIF}
  end;
end;

{$ENDIF}

// 保存 EditReader 内容到流中，流中的内容 CheckUtf8 时默认为 Ansi，否则 Ansi/Utf8/Utf8 格式
procedure CnOtaSaveReaderToStream(EditReader: TCnEditReaderInterface; Stream:
  TMemoryStream; StartPos: Integer; EndPos: Integer;
  PreSize: Integer; CheckUtf8: Boolean; AlternativeWideChar: Boolean);
const
  // Leave typed constant as is - needed for streaming code.
  TerminatingNulChar: Char = #0;
  BufferSize = 1024 * 24;
{$IFNDEF STAND_ALONE}
var
{$IFDEF DELPHI_OTA}
  Buffer: PAnsiChar;
  EditReaderPos: Integer;
  DataLen: Integer;
  ReadDataSize: Integer;
{$ENDIF}
{$IFDEF IDE_WIDECONTROL}
  Text: AnsiString;
{$ENDIF}
{$IFDEF UNICODE}
  UniText: string;
{$ENDIF}
{$IFDEF LAZARUS}
  Utf8Text: string;
{$ENDIF}
{$ENDIF}
begin
  Assert(EditReader <> nil);
  Assert(Stream <> nil);

{$IFDEF DEBUG}
//  CnDebugger.LogFmt('CnOtaSaveReaderToStream. StartPos %d, EndPos %d, PreSize %d.',
//    [StartPos, EndPos, PreSize]);
{$ENDIF}

{$IFDEF DELPHI_OTA}
  if EndPos > 0 then
  begin
    DataLen := EndPos - StartPos;
    Stream.Size := DataLen + 1;
  end
  else
  begin
    // 分配预计的内存以提高性能
    DataLen := MaxInt;
    Stream.Size := PreSize;
  end;
  Stream.Position := 0;
  GetMem(Buffer, BufferSize);
  try
    EditReaderPos := StartPos;
    ReadDataSize := EditReader.GetText(EditReaderPos, Buffer, Min(BufferSize, DataLen));
    Inc(EditReaderPos, ReadDataSize);
    Dec(DataLen, ReadDataSize);
    while (ReadDataSize = BufferSize) and (DataLen > 0) do
    begin
      Stream.Write(Buffer^, ReadDataSize);
      ReadDataSize := EditReader.GetText(EditReaderPos, Buffer, Min(BufferSize, DataLen));
      Inc(EditReaderPos, ReadDataSize);
      Dec(DataLen, ReadDataSize);
    end;
    Stream.Write(Buffer^, ReadDataSize);
    Stream.Write(TerminatingNulChar, SizeOf(TerminatingNulChar));
    if Stream.Size > Stream.Position then
      Stream.Size := Stream.Position;
  finally
    FreeMem(Buffer);
  end;

  // 此时读到的内容是 Ansi/Utf8/Utf8，CheckUtf8 如果是 True，则全转 Ansi

{$IFDEF IDE_WIDECONTROL}
  if CheckUtf8 then
  begin
    AlternativeWideChar := AlternativeWideChar and _UNICODE_STRING and CodePageOnlySupportsEnglish;

    if AlternativeWideChar then
    begin
{$IFDEF UNICODE}
      // Unicode 环境里在纯英文 OS 下不能按照后面的转 Ansi，以免丢字符。
      // 需要转成 UTF16 的再硬替成 Ansi。
      UniText := Utf8Decode(PAnsiChar(Stream.Memory));
      Text := ConvertUtf16ToAlterDisplayAnsi(PWideChar(UniText));
{$ELSE}
      Text := CnUtf8ToAnsi(PAnsiChar(Stream.Memory));
{$ENDIF}
    end
    else
    begin
      Text := CnUtf8ToAnsi(PAnsiChar(Stream.Memory));
    end;
    Stream.Size := Length(Text) + 1;
    Stream.Position := 0;
    Stream.Write(PAnsiChar(Text)^, Length(Text) + 1);
  end;
{$ENDIF}
{$ENDIF}

{$IFDEF LAZARUS}
  // Lazarus：直接取 SourceText（Utf8）按字节区间截取，StartPos/EndPos 与线性偏移
  // 同为 Utf8 字节口径；EndPos 为 0 表示从 StartPos 取到结尾，PreSize 仅为预分配
  // 提示，此处已知精确长度故无需使用。CheckUtf8 为 True 时转 Ansi——FPC 为 Ansi
  // 编译器，不存在 Delphi Unicode 环境纯英文 OS 下的丢字符问题，故
  // AlternativeWideChar 无需特判（与 Delphi 非 Unicode 编译器的行为一致）
  if StartPos < 0 then
    StartPos := 0;
  Utf8Text := EditReader.SourceText;
  if EndPos > 0 then
  begin
    if EndPos > StartPos then
      Utf8Text := Copy(Utf8Text, StartPos + 1, EndPos - StartPos)
    else
      Utf8Text := '';
  end
  else
    Utf8Text := Copy(Utf8Text, StartPos + 1, MaxInt);

  if CheckUtf8 then
    Utf8Text := CnUtf8ToAnsi(Utf8Text);

  Stream.Size := Length(Utf8Text) + 1;
  Stream.Position := 0;
  if Length(Utf8Text) > 0 then
    Stream.Write(Utf8Text[1], Length(Utf8Text));
  Stream.Write(TerminatingNulChar, SizeOf(TerminatingNulChar));
{$ENDIF}

  Stream.Position := 0;
end;

// 保存编辑器文本到流中
procedure CnOtaSaveEditorToStreamEx(Editor: TCnSourceEditorInterface; Stream:
  TMemoryStream; StartPos: Integer; EndPos: Integer;
  PreSize: Integer; CheckUtf8: Boolean; AlternativeWideChar: Boolean);
begin
  if Editor = nil then
  begin
    Editor := CnOtaGetCurrentSourceEditor;
    if Editor = nil then
      Exit;
  end;

{$IFDEF DELPHI_OTA}
  CnOtaSaveReaderToStream(Editor.CreateReader, Stream, StartPos, EndPos, PreSize, CheckUtf8, AlternativeWideChar);
{$ENDIF}
{$IFDEF LAZARUS}
  CnOtaSaveReaderToStream(Editor, Stream, StartPos, EndPos, PreSize, CheckUtf8, AlternativeWideChar);
{$ENDIF}
end;

{$IFDEF DELPHI_OTA}

function CnOtaGetLinePosFromEditPos(EditPos: TOTAEditPos;
  SourceEditor: IOTASourceEditor): Integer;
var
  CharPos: TOTACharPos;
  IEditView: IOTAEditView;
{$IFDEF UNICODE}
{$IFNDEF CNWIZARDS_MINIMUM}
  Text: string;
  LineNo: Integer;
  CharIdx: Integer;
  EditControl: TControl;
{$ENDIF}
{$ENDIF}
begin
  if not Assigned(SourceEditor) then
    SourceEditor := CnOtaGetCurrentSourceEditor;
  if SourceEditor.EditViewCount > 0 then
  begin
    IEditView := CnOtaGetTopMostEditView(SourceEditor);
    Assert(IEditView <> nil);

{$IFDEF UNICODE}
    CharPos.Line := EditPos.Line;
    CharPos.CharIndex := 0;

    Result := IEditView.CharPosToPos(CharPos); // 得到行首的线性位置，以 Utf8 计算

  {$IFDEF CNWIZARDS_MINIMUM}
    Inc(Result, EditPos.Col - 1);
  {$ELSE}
    // Unicode 环境下有宽字符时 ConvertPos 与 CharPosToPos 都不靠谱，只能手工转换
    // 先将当前行首的内容求线性地址，是正确的 Utf8，再加上本行行首到当前列这段的 Utf8 长度
    EditControl := EditControlWrapper.GetEditControl(IEditView);
    if EditControl = nil then
    begin
      Inc(Result, EditPos.Col - 1);
      Exit;
    end;

    CnNtaGetCurrLineTextW(Text, LineNo, CharIdx);
    Text := Copy(Text, 1, CharIdx); // 拿到光标前的 UTF16 字符串
    // 转换成 Utf8 并求长度，加到至行首长度上
    Inc(Result, Length(UTF8Encode(Text)));
  {$ENDIF}
{$ELSE}
    IEditView.ConvertPos(True, EditPos, CharPos);
    Result := IEditView.CharPosToPos(CharPos);
{$ENDIF}
    if Result < 0 then
      Result := 0;
  end
  else
    Result := 0;
end;

// 返回 SourceEditor 当前光标位置
function CnOtaGetCurrCharPos(SourceEditor: IOTASourceEditor): TOTACharPos;
var
  IEditView: IOTAEditView;
  EditPos: TOTAEditPos;
begin
  if not Assigned(SourceEditor) then
    SourceEditor := CnOtaGetCurrentSourceEditor;
  if Assigned(SourceEditor) and (SourceEditor.EditViewCount > 0) then
  begin
    IEditView := CnOtaGetTopMostEditView(SourceEditor);
    Assert(IEditView <> nil);
    EditPos := IEditView.CursorPos;
    IEditView.ConvertPos(True, EditPos, Result);
  end
  else
  begin
    Result.CharIndex := 0;
    Result.Line := 0;
  end;
end;

{$IFDEF UNICODE}

// 保存 EditReader 内容到流中，流中的内容默认为 Unicode 格式，2009 以上使用
procedure CnOtaSaveReaderToStreamW(EditReader: IOTAEditReader; Stream:
  TMemoryStream; StartPos: Integer; EndPos: Integer; PreSize: Integer);
const
  // Leave typed constant as is - needed for streaming code.
  TerminatingNulChar: AnsiChar = #0;
  BufferSize = 1024 * 24;
var
  Buffer: PAnsiChar;
  EditReaderPos: Integer;
  DataLen: Integer;
  ReadDataSize: Integer;
  Text: string;
begin
  Assert(EditReader <> nil);
  Assert(Stream <> nil);

{$IFDEF DEBUG}
//  CnDebugger.LogFmt('CnOtaSaveReaderToStreamW. StartPos %d, EndPos %d, PreSize %d.',
//    [StartPos, EndPos, PreSize]);
{$ENDIF}

  if EndPos > 0 then
  begin
    DataLen := EndPos - StartPos;
    Stream.Size := DataLen + 1;
  end
  else
  begin
    // 分配预计的内存以提高性能
    DataLen := MaxInt;
    Stream.Size := PreSize;
  end;
  Stream.Position := 0;
  GetMem(Buffer, BufferSize);
  try
    EditReaderPos := StartPos;
    ReadDataSize := EditReader.GetText(EditReaderPos, Buffer, Min(BufferSize, DataLen));
    Inc(EditReaderPos, ReadDataSize);
    Dec(DataLen, ReadDataSize);
    while (ReadDataSize = BufferSize) and (DataLen > 0) do
    begin
      Stream.Write(Buffer^, ReadDataSize);
      ReadDataSize := EditReader.GetText(EditReaderPos, Buffer, Min(BufferSize, DataLen));
      Inc(EditReaderPos, ReadDataSize);
      Dec(DataLen, ReadDataSize);
    end;
    Stream.Write(Buffer^, ReadDataSize);
    Stream.Write(TerminatingNulChar, SizeOf(TerminatingNulChar));
    if Stream.Size > Stream.Position then
      Stream.Size := Stream.Position;
  finally
    FreeMem(Buffer);
  end;

  // 即使 Unicode 环境下，EditReader 读到的仍然是 Utf8 的 AnsiString，在此转成 UnicodeString
  Text := UTF8ToUnicodeString(PAnsiChar(Stream.Memory));
  Stream.Size := (Length(Text) + 1) * SizeOf(Char);
  Stream.Position := 0;
  Stream.Write(PChar(Text)^, (Length(Text) + 1) * SizeOf(Char));

  Stream.Position := 0;
end;

// 保存编辑器文本到流中，Unicode 版本，2009 以上使用
procedure CnOtaSaveEditorToStreamWEx(Editor: IOTASourceEditor; Stream:
  TMemoryStream; StartPos: Integer; EndPos: Integer; PreSize: Integer);
begin
  if Editor = nil then
  begin
    Editor := CnOtaGetCurrentSourceEditor;
    if Editor = nil then
      Exit;
  end;

  CnOtaSaveReaderToStreamW(Editor.CreateReader, Stream, StartPos, EndPos, PreSize);
end;

// 保存编辑器文本到流中，Unicode 版本，2009 以上使用
function CnOtaSaveEditorToStreamW(Editor: IOTASourceEditor; Stream: TMemoryStream;
  FromCurrPos: Boolean): Boolean;
var
  IPos: Integer;
  PreSize: Integer;
begin
  Assert(Stream <> nil);
  Result := False;

  if Editor = nil then
  begin
    Editor := CnOtaGetCurrentSourceEditor;
    if Editor = nil then
      Exit;
  end;

  if Editor.EditViewCount > 0 then
  begin
    if FromCurrPos then
      IPos := CnOtaGetCurrLinearPos(Editor)
    else
      IPos := 0;

    // 如果此文件未保存，则会出现 FileSize 与其不一致的情况，
    // 可能导致 PreSize 为负从而出现问题
    if FileExists(Editor.FileName) then
      PreSize := Round(GetFileSize(Editor.FileName) * 1.5) - IPos
    else
      PreSize := 0;

    // 修补上述问题
    if PreSize < 0 then
      PreSize := 0;

    CnOtaSaveEditorToStreamWEx(Editor, Stream, IPos, 0, PreSize);
    Result := True;
  end;
end;

// 保存当前编辑器文本到流中，Unicode 版本，2009 以上使用
function CnOtaSaveCurrentEditorToStreamW(Stream: TMemoryStream; FromCurrPos:
  Boolean): Boolean;
begin
  Result := CnOtaSaveEditorToStreamW(nil, Stream, FromCurrPos);
end;

// 取得当前编辑器源代码，Unicode 版本，2009 以上使用
function CnOtaGetCurrentEditorSourceW: string;
var
  Stream: TMemoryStream;
begin
  Stream := TMemoryStream.Create;
  try
    if CnOtaSaveCurrentEditorToStreamW(Stream, False) then
      Result := string(PChar(Stream.Memory));
  finally
    Stream.Free;
  end;
end;

// 设置当前编辑器源代码，Unicode 版本，2009 以上使用
procedure CnOtaSetCurrentEditorSourceW(const Text: string);
var
  EditWriter: IOTAEditWriter;
begin
  if Text = '' then
    Exit;
  EditWriter := CnOtaGetEditWriterForSourceEditor(nil);
  try
    EditWriter.DeleteTo(MaxInt);
    EditWriter.Insert(PAnsiChar(ConvertTextToEditorTextW(Text)));
  finally
    EditWriter := nil;
  end;
end;

{$ENDIF}

{$IFDEF IDE_STRING_ANSI_UTF8}

// 保存 EditReader 内容到流中，流中的内容为 WideString 格式，带末尾 #0 字符，2005 ~ 2007 中使用
procedure CnOtaSaveReaderToWideStream(EditReader: IOTAEditReader; Stream:
  TMemoryStream; StartPos: Integer = 0; EndPos: Integer = 0;
  PreSize: Integer = 0);
const
  // Leave typed constant as is - needed for streaming code.
  TerminatingNulChar: AnsiChar = #0;
  BufferSize = 1024 * 24;
var
  Buffer: PAnsiChar;
  EditReaderPos: Integer;
  DataLen: Integer;
  ReadDataSize: Integer;
  Text: WideString;
begin
  Assert(EditReader <> nil);
  Assert(Stream <> nil);

{$IFDEF DEBUG}
//  CnDebugger.LogFmt('CnOtaSaveReaderToStreamW. StartPos %d, EndPos %d, PreSize %d.',
//    [StartPos, EndPos, PreSize]);
{$ENDIF}

  if EndPos > 0 then
  begin
    DataLen := EndPos - StartPos;
    Stream.Size := DataLen + 1;
  end
  else
  begin
    // 分配预计的内存以提高性能
    DataLen := MaxInt;
    Stream.Size := PreSize;
  end;
  Stream.Position := 0;
  GetMem(Buffer, BufferSize);
  try
    EditReaderPos := StartPos;
    ReadDataSize := EditReader.GetText(EditReaderPos, Buffer, Min(BufferSize, DataLen));
    Inc(EditReaderPos, ReadDataSize);
    Dec(DataLen, ReadDataSize);
    while (ReadDataSize = BufferSize) and (DataLen > 0) do
    begin
      Stream.Write(Buffer^, ReadDataSize);
      ReadDataSize := EditReader.GetText(EditReaderPos, Buffer, Min(BufferSize, DataLen));
      Inc(EditReaderPos, ReadDataSize);
      Dec(DataLen, ReadDataSize);
    end;
    Stream.Write(Buffer^, ReadDataSize);
    Stream.Write(TerminatingNulChar, SizeOf(TerminatingNulChar));
    if Stream.Size > Stream.Position then
      Stream.Size := Stream.Position;
  finally
    FreeMem(Buffer);
  end;

  // EditReader 读到的是 Utf8 的 AnsiString，在此转成 WideString
  Text := UTF8Decode(PAnsiChar(Stream.Memory));
  Stream.Size := (Length(Text) + 1) * SizeOf(WideChar);
  Stream.Position := 0;
  Stream.Write(PWideChar(Text)^, (Length(Text) + 1) * SizeOf(WideChar));

  Stream.Position := 0;
end;

// 保存编辑器文本到流中，Utf8 内容转为 WideString，2005 ~ 2007 中使用
procedure CnOtaSaveEditorToWideStreamEx(Editor: IOTASourceEditor; Stream:
  TMemoryStream; StartPos: Integer = 0; EndPos: Integer = 0;
  PreSize: Integer = 0);
begin
  if Editor = nil then
  begin
    Editor := CnOtaGetCurrentSourceEditor;
    if Editor = nil then
      Exit;
  end;

  CnOtaSaveReaderToWideStream(Editor.CreateReader, Stream, StartPos, EndPos, PreSize);
end;

// 保存编辑器文本到流中，Utf8 内容转为 WideString，2005 ~ 2007 中使用
function CnOtaSaveEditorToWideStream(Editor: IOTASourceEditor; Stream: TMemoryStream;
  FromCurrPos: Boolean = False): Boolean;
var
  IPos: Integer;
  PreSize: Integer;
begin
  Assert(Stream <> nil);
  Result := False;

  if Editor = nil then
  begin
    Editor := CnOtaGetCurrentSourceEditor;
    if Editor = nil then
      Exit;
  end;

  if Editor.EditViewCount > 0 then
  begin
    if FromCurrPos then
      IPos := CnOtaGetCurrLinearPos(Editor)
    else
      IPos := 0;

    // 如果此文件未保存，则会出现 FileSize 与其不一致的情况，
    // 可能导致 PreSize 为负从而出现问题
    if FileExists(Editor.FileName) then
      PreSize := Round(GetFileSize(Editor.FileName) * 1.5) - IPos
    else
      PreSize := 0;

    // 修补上述问题
    if PreSize < 0 then
      PreSize := 0;

    CnOtaSaveEditorToWideStreamEx(Editor, Stream, IPos, 0, PreSize);
    Result := True;
  end;
end;

// 保存当前编辑器文本到流中，Utf8 内容转为 WideString，2005 ~ 2007 中使用
function CnOtaSaveCurrentEditorToWideStream(Stream: TMemoryStream; FromCurrPos:
  Boolean): Boolean;
begin
  Result := CnOtaSaveEditorToWideStream(nil, Stream, FromCurrPos);
end;

// 设置当前编辑器源代码，只在 D2005~2007 版本使用，参数为原始 UTF8 内容
procedure CnOtaSetCurrentEditorSourceUtf8(const Text: string);
var
  EditWriter: IOTAEditWriter;
begin
  if Text = '' then
    Exit;
  EditWriter := CnOtaGetEditWriterForSourceEditor(nil);
  try
    EditWriter.DeleteTo(MaxInt);
    EditWriter.Insert(PAnsiChar(Text));
  finally
    EditWriter := nil;
  end;
end;

{$ENDIF}

// 插入一个字符串到当前 IOTASourceEditor，仅在 Text 为单行文本时有用
procedure CnOtaInsertLineIntoEditor(const Text: string);
var
  EditView: IOTAEditView;
begin
  EditView := CnOtaGetTopMostEditView;
  if Assigned(EditView) then
  begin
    CnOtaPositionInsertText(EditView.Position, Text);
    EditView.Paint;
  end;
end;

procedure CnOtaInsertTextIntoEditorUtf8(const Utf8Text: AnsiString);
var
  EditView: IOTAEditView;
  Position: Longint;
  CharPos: TOTACharPos;
  EditPos: TOTAEditPos;
begin
  EditView := CnOtaGetTopMostEditView;
  Assert(Assigned(EditView));
  EditPos := EditView.CursorPos;
  EditView.ConvertPos(True, EditPos, CharPos);
  Position := EditView.CharPosToPos(CharPos);
  CnOtaInsertTextIntoEditorAtPosUtf8(Utf8Text, Position);
  EditView.MoveViewToCursor;
  EditView.Paint;
end;

// 为指定 SourceEditor 返回一个 Writer，如果输入为空返回当前值。
function CnOtaGetEditWriterForSourceEditor(SourceEditor: IOTASourceEditor = nil): IOTAEditWriter;
resourcestring
  SEditWriterNotAvail = 'Edit writer not available';
begin
  if not Assigned(SourceEditor) then
    SourceEditor := CnOtaGetCurrentSourceEditor;
  if Assigned(SourceEditor) then
    Result := SourceEditor.CreateUndoableWriter;
  Assert(Assigned(Result), SEditWriterNotAvail);
end;

procedure CnOtaInsertTextIntoEditorAtPosUtf8(const Utf8Text: AnsiString; Position: Longint;
  SourceEditor: IOTASourceEditor);
var
  EditWriter: IOTAEditWriter;
begin
  if Utf8Text = '' then
    Exit;
  EditWriter := CnOtaGetEditWriterForSourceEditor(SourceEditor);
  try
    EditWriter.CopyTo(Position);
    EditWriter.Insert(PAnsiChar(Utf8Text));
  finally
    EditWriter := nil;
  end;
end;

{$IFDEF UNICODE}

// 在指定位置处插入文本，如果 SourceEditor 为空使用当前值，D2009 以上使用。
procedure CnOtaInsertTextIntoEditorAtPosW(const Text: string; Position: Longint;
  SourceEditor: IOTASourceEditor);
var
  EditWriter: IOTAEditWriter;
begin
  if Text = '' then
    Exit;
  EditWriter := CnOtaGetEditWriterForSourceEditor(SourceEditor);
  try
    EditWriter.CopyTo(Position);
    EditWriter.Insert(PAnsiChar(ConvertTextToEditorTextW((Text))));
  finally
    EditWriter := nil;
  end;
end;

{$ENDIF}

// 返回当前光标位置，如果 EditView 为空使用当前值。
function CnOtaGetEditPos(EditView: IOTAEditView): TOTAEditPos;
begin
  if not Assigned(EditView) then
    EditView := CnOtaGetTopMostEditView;
  if Assigned(EditView) then
    Result := EditView.CursorPos
  else
  begin
    Result.Col := 0;
    Result.Line := 0;
  end;
end;

// 移动光标到指定位置，如果 EditView 为空使用当前值。
procedure CnOtaGotoEditPos(EditPos: TOTAEditPos; EditView: IOTAEditView; Middle: Boolean);
var
  TopRow: TOTAEditPos;
begin
  if not Assigned(EditView) then
    EditView := CnOtaGetTopMostEditView;

  if EditView = nil then
    Exit;

  if EditPos.Line < 1 then
    EditPos.Line := 1;

  TopRow.Col := 1;
  TopRow.Line := EditPos.Line;

  if Middle then
  begin
    TopRow.Line := TopRow.Line - (EditView.ViewSize.cy div 2) + 1;
    if TopRow.Line < 1 then
      TopRow.Line := 1;
    EditView.TopPos := TopRow;
{$IFDEF DEBUG}
    CnDebugger.LogFmt('CnOtaGotoEditPos Set Middle TopPos Line %d Col %d', [TopRow.Line, TopRow.Col]);
{$ENDIF}
  end
  else
  begin
    if EditView.TopPos.Line > EditPos.Line then
    begin
      TopRow.Line := EditPos.Line;
      EditView.TopPos := TopRow;
    end
    else if (EditView.TopPos.Line + EditView.ViewSize.cy) < EditPos.Line then
    begin
      TopRow.Line := EditPos.Line - EditView.ViewSize.cy;
      EditView.TopPos := TopRow;
    end;
{$IFDEF DEBUG}
    CnDebugger.LogFmt('CnOtaGotoEditPos Set Non-Middle TopPos Line %d Col %d', [TopRow.Line, TopRow.Col]);
{$ENDIF}
  end;

  EditView.CursorPos := EditPos;
  EditView.MoveViewToCursor; // FIXME: TopPos 赋值似乎有问题？
  Application.ProcessMessages;
  EditView.Paint;
end;

// 转换一个线性位置到 TOTACharPos，因为在 D5/D6 下 IOTAEditView.PosToCharPos
// 可能不能正常工作
function CnOtaGetCharPosFromPos(Position: LongInt; EditView: IOTAEditView): TOTACharPos;
var
  EditWriter: IOTAEditWriter;
begin
  Assert(Assigned(EditView));
  EditWriter := EditView.Buffer.CreateUndoableWriter;
  try
    Assert(Assigned(EditWriter));
    EditWriter.CopyTo(Position);
    Result := EditWriter.CurrentPos;
  finally
    EditWriter := nil;
  end;          
end;

// 关闭模块视图
procedure CnOtaClosePage(EditView: IOTAEditView);
var
  EditActions: IOTAEditActions;
begin
  if not Assigned(EditView) then Exit;
  QuerySvcs(EditView, IOTAEditActions, EditActions);
  if Assigned(EditActions) then
    EditActions.ClosePage;
end;

// 仅关闭模块的视图，而不关闭模块
procedure CnOtaCloseEditView(AModule: IOTAModule);
var
  Editor: IOTASourceEditor;
  View: IOTAEditView;
begin
  Editor := CnOtaGetSourceEditorFromModule(AModule);
  if Editor = nil then Exit;
  View := CnOtaGetTopMostEditView(Editor);
  if View = nil then Exit;
  Editor.Show;
  CnOtaClosePage(View);
end;

// 将 EditView 中的 CharPos 转为 EditPos，封装并处理了 2009 以上有偏差的问题
// EditView 使用 Pointer 进行传递以提高效率。2005 以上不使用 ConvertPos，而
// 使用宽字符串结构语法解析器进行预先 Tab 展开
procedure CnOtaConvertEditViewCharPosToEditPos(EditViewPtr: Pointer;
  CharPosLine, CharPosCharIndex: Integer; var EditPos: TOTAEditPos);
{$IFNDEF BDS}
var
  EditView: IOTAEditView;
  CharPos: TOTACharPos;
{$ENDIF}
begin
{$IFDEF BDS}
  // 2005 以上，Pascal/Cpp 宽字符语法结构解析器里已经做了 Tab 展开，无须 Convert 了
  EditPos.Line := CharPosLine;
  EditPos.Col := CharPosCharIndex + 1;
{$ELSE}
  if EditViewPtr = nil then
  begin
    EditPos.Line := CharPosLine;
    EditPos.Col := CharPosCharIndex + 1;
    Exit;
  end;

  CharPos := OTACharPos(CharPosCharIndex, CharPosLine);
  EditView := IOTAEditView(EditViewPtr);
  try
    EditView.ConvertPos(False, EditPos, CharPos);
  except
    // D5/6 下 ConvertPos 在只有一个大于号时会出错，只能屏蔽
    EditPos.Line := CharPosLine;
    EditPos.Col := CharPosCharIndex + 1;
  end;
{$ENDIF}

{$IFDEF DEBUG}
//  CnDebugger.LogFmt('CnOtaConvertEditViewCharPosToEditPos %d:%d to %d:%d',
//    [CharPosLine, CharPosCharIndex, EditPos.Line, EditPos.Col]);
{$ENDIF}
end;

{$IFNDEF CNWIZARDS_MINIMUM}

// 将 EditPos 转换成为 StructureParser 所需的 CharPos
procedure CnOtaConvertEditPosToParserCharPos(EditViewPtr: Pointer; var EditPos:
  TOTAEditPos; var CharPos: TOTACharPos);
var
{$IFNDEF BDS2009_UP}
  EditView: IOTAEditView;
{$ENDIF}
  EditControl: TControl;
  Text: string;
begin
  if EditViewPtr = nil then
    EditViewPtr := Pointer(CnOtaGetTopMostEditView);
  EditControl := EditControlWrapper.GetEditControl(IOTAEditView(EditViewPtr));
  if EditControl = nil then
    Exit;

  Text := EditControlWrapper.GetTextAtLine(EditControl, EditPos.Line);
  // 获得当前行内容，Ansi/Utf8/Utf16

{$IFDEF BDS2009_UP}
  CharPos.Line := EditPos.Line;
  CharPos.CharIndex := EditPos.Col - 1;

  // TODO: Convert AnsiCharIndex to WideCharIndex
{$ELSE}
  if EditViewPtr = nil then
  begin
    CharPos.Line := EditPos.Line;
    CharPos.CharIndex := EditPos.Col - 1;

  {$IFDEF IDE_STRING_ANSI_UTF8}
    // TODO: Convert Utf8 CharIndex to WideCharIndex
  {$ENDIF}
  end;

  EditView := IOTAEditView(EditViewPtr);
  try
    EditView.ConvertPos(True, EditPos, CharPos);
  except
    // D5/6 下 ConvertPos 在只有一个大于号时会出错，只能屏蔽
    CharPos.Line := EditPos.Line;
    CharPos.CharIndex := EditPos.Col - 1;
  end;
  {$IFDEF IDE_STRING_ANSI_UTF8}
    // TODO: Convert Utf8 CharIndex to WideCharIndex
  {$ENDIF}
{$ENDIF}
end;

function CnOtaConvertEditPosToLinearPos(EditViewPtr: Pointer; var EditPos: TOTAEditPos;
  out Position: Integer): Boolean;
var
  EditView: IOTAEditView;
  EditControl: TControl;
  Text: string;
  CharPos: TOTACharPos;
begin
  Result := False;
  if EditViewPtr = nil then
    EditViewPtr := Pointer(CnOtaGetTopMostEditView);
  if EditViewPtr = nil then
    Exit;
  EditControl := EditControlWrapper.GetEditControl(IOTAEditView(EditViewPtr));
  if EditControl = nil then
    Exit;

  Text := EditControlWrapper.GetTextAtLine(EditControl, EditPos.Line);
  // 获得当前行内容，Ansi/Utf8/Utf16
{$IFDEF UNICODE}
  CharPos.Line := EditPos.Line;
  CharPos.CharIndex := 0; // 先获得行头的线性位置

  EditView := IOTAEditView(EditViewPtr);
  Position := EditView.CharPosToPos(CharPos);

  // 根据当前行光标前的宽字符数量，增加 Position
  Inc(Position, CalcUtf8LengthFromWideStringOffset(PWideChar(Text), EditPos.Col));
  Result := True;
{$ELSE}
  EditView := IOTAEditView(EditViewPtr);
  try
    EditView.ConvertPos(True, EditPos, CharPos);
  except
    // D5/6 下 ConvertPos 在只有一个大于号时会出错，只能屏蔽
    CharPos.Line := EditPos.Line;
    CharPos.CharIndex := EditPos.Col - 1;
  end;

  Position := EditView.CharPosToPos(CharPos);
  Result := True;
{$ENDIF}
end;

{$ENDIF}

// 封装的把 Pascal Token 解析出来的 Ansi/Wide 位置参数转换成 IDE 所需的 CharPos 的过程
// 输出 CharPos，以备让 EditView 转换成 EditPos
procedure CnConvertGeneralTokenPositionToCharPos(EditViewPtr: Pointer;
  Token: TCnGeneralPasToken; out CharPos: TOTACharPos);
{$IFDEF IDE_STRING_ANSI_UTF8}
var
  Text: string;
  EditControl: TControl;
{$ENDIF}
begin
  if Token = nil then
    Exit;

  CharPos.Line := Token.LineNumber + 1; // 0 开始变成 1 开始

{$IFDEF SUPPORT_WIDECHAR_IDENTIFIER}
  {$IFDEF IDE_STRING_ANSI_UTF8}
  CharPos.CharIndex := Token.CharIndex; // 先使用 0 开始的 WideChar 偏移

  // CharPos 需要 Utf8，把基于 WideChar 的 CharIndex 转换过来
  EditControl := EditControlWrapper.GetEditControl(IOTAEditView(EditViewPtr));
  if EditControl <> nil then
  begin
    Text := EditControlWrapper.GetTextAtLine(EditControl, CharPos.Line);
    // 得到 Utf8 的 Text，转成 WideString 并截取再转回来求长度
    CharPos.CharIndex := CalcUtf8StringLengthFromWideOffset(PAnsiChar(Text), CharPos.CharIndex);
  end;
  {$ELSE}
  CharPos.CharIndex := Token.AnsiIndex; // 使用 WideToken 的 Ansi 偏移，都是 0 开始
  {$ENDIF}
{$ELSE}
  CharPos.CharIndex := Token.CharIndex; // 均是 Ansi 偏移，都是 0 开始
{$ENDIF}

{$IFDEF DEBUG}
//  CnDebugger.LogFmt('CnConvertPasTokenPositionToCharPos %d:%d/(A)%d to %d:%d - %s.',
//    [Token.LineNumber, Token.CharIndex, {$IFDEF SUPPORT_WIDECHAR_IDENTIFIER}
//     Token.AnsiIndex, {$ELSE} 0, {$ENDIF} CharPos.Line, CharPos.CharIndex, Token.Token])
{$ENDIF}
end;

// 分析源代码中引用的单元，FileName 是完整文件名
procedure ParseUnitUsesFromFileName(const FileName: string; UsesList: TStrings);
var
  Stream: TMemoryStream;
begin
  Stream := TMemoryStream.Create;
  try
    EditFilerSaveFileToStream(FileName, Stream);
{$IFDEF UNICODE}
    ParseUnitUsesW(PChar(Stream.Memory), UsesList);
{$ELSE}
    ParseUnitUses(PAnsiChar(Stream.Memory), UsesList);
{$ENDIF}
  finally
    Stream.Free;
  end;
end;

//==============================================================================
// 窗体操作相关函数
//==============================================================================

// 判断当前选择的控件是否为设计窗体本身
function CnOtaSelectedComponentIsRoot(FormEditor: IOTAFormEditor): Boolean;
var
  SelCount: Integer;
  CurrentComponent: IOTAComponent;
  RootComponent: IOTAComponent;
begin
  Result := False;
  if not Assigned(FormEditor) then
    FormEditor := CnOtaGetFormEditorFromModule(CnOtaGetCurrentModule);

  if FormEditor = nil then Exit;
  SelCount := FormEditor.GetSelCount;
  if SelCount = 1 then
  begin
    CurrentComponent := FormEditor.GetSelComponent(0);
    Assert(Assigned(CurrentComponent));
    RootComponent := FormEditor.GetRootComponent;
    Assert(Assigned(RootComponent));
    Result := SameText(RootComponent.GetComponentType, CurrentComponent.GetComponentType);
  end
  else
    Result := False;
end;

// 判断设计期控件的指定属性是否存在
function CnOtaPropertyExists(const Component: IOTAComponent; const PropertyName: string): Boolean;
var
  I: Integer;
begin
  Result := False;
  Assert(Assigned(Component));
  for I := 0 to Component.GetPropCount - 1 do
  begin
    Result := SameText(Component.GetPropName(I), PropertyName);
    if Result then
      Break;
  end;
end;

// 设置当前设计期窗体选择的组件为设计窗体本身
procedure CnOtaSetCurrFormSelectRoot;
var
  FormDesigner: IDesigner;
begin
  FormDesigner := CnOtaGetFormDesigner;
  if FormDesigner = nil then Exit;
  FormDesigner.SelectComponent(FormDesigner.GetRoot);
end;

// 取得当前选择的控件的名称列表
procedure CnOtaGetCurrFormSelectionsName(List: TStrings);
var
  AForm: TCustomForm;
  AList: TList;
  I: Integer;
begin
  List.Clear;
  AList := TList.Create;
  try
    if not CnOtaGetCurrDesignedForm(AForm, AList) then Exit;

    for I := 0 to AList.Count - 1 do
      List.Add(TComponent(AList[I]).Name);
  finally
    AList.Free;
  end;
end;

// 复制当前选择的控件的名称列表到剪贴板
procedure CnOtaCopyCurrFormSelectionsName;
var
  List: TStrings;
begin
  List := TStringList.Create;
  try
    CnOtaGetCurrFormSelectionsName(List);
    if List.Count = 1 then
      Clipboard.AsText := List[0]  // 只有一行时去掉换行符
    else
      Clipboard.AsText := List.Text;
  finally
    List.Free;
  end;
end;

// 取得当前选择的控件的名称列表
procedure CnOtaGetCurrFormSelectionsClassName(List: TStrings);
var
  AForm: TCustomForm;
  AList: TList;
  I: Integer;
begin
  List.Clear;
  AList := TList.Create;
  try
    if not CnOtaGetCurrDesignedForm(AForm, AList) then Exit;

    for I := 0 to AList.Count - 1 do
      List.Add(TComponent(AList[I]).ClassName);
  finally
    AList.Free;
  end;
end;

// 复制当前选择的控件的类名列表到剪贴板
procedure CnOtaCopyCurrFormSelectionsClassName(IgnoreDuplicated: Boolean);
var
  List: TStringList;
begin
  List := TStringList.Create;
  try
    if IgnoreDuplicated then
    begin
      List.Sorted := True;
      List.Duplicates := dupIgnore; // 类名去重
    end;

    CnOtaGetCurrFormSelectionsClassName(List);
    if List.Count = 1 then
      Clipboard.AsText := List[0]  // 只有一行时去掉换行符
    else
      Clipboard.AsText := List.Text;
  finally
    List.Free;
  end;
end;

// 获得 IDE 是否支持主题切换
function CnOtaIDESupportsTheming: Boolean;
{$IFDEF IDE_SUPPORT_THEMING}
var
  {$IFDEF DELPHI102_TOKYO}
  Theming: ICnOTAIDEThemingServices250;
  {$ELSE}
  Theming: IOTAIDEThemingServices250;
  {$ENDIF}
{$ENDIF}
begin
  Result := False;
{$IFDEF IDE_SUPPORT_THEMING}
  if Supports(BorlandIDEServices, StringToGUID(GUID_IOTAIDETHEMINGSERVICES), Theming) then
    Result := True;
{$ENDIF}
end;

// 获得 IDE 是否启用了主题切换
function CnOtaGetIDEThemingEnabled: Boolean;
{$IFDEF IDE_SUPPORT_THEMING}
var
  {$IFDEF DELPHI102_TOKYO}
  Theming: ICnOTAIDEThemingServices;
  {$ELSE}
  Theming: IOTAIDEThemingServices;
  {$ENDIF}
{$ENDIF}
begin
  Result := False;
{$IFDEF IDE_SUPPORT_THEMING}
  if Supports(BorlandIDEServices, StringToGUID(GUID_IOTAIDETHEMINGSERVICES), Theming) then
    if Theming <> nil then
      Result := Theming.IDEThemingEnabled;
{$ENDIF}
end;

// 获得 IDE 当前主题名称
function CnOtaGetActiveThemeName: string;
{$IFDEF IDE_SUPPORT_THEMING}
var
  {$IFDEF DELPHI102_TOKYO}
  Theming: ICnOTAIDEThemingServices;
  {$ELSE}
  Theming: IOTAIDEThemingServices;
  {$ENDIF}
{$ENDIF}
begin
  Result := '';
{$IFDEF IDE_SUPPORT_THEMING}
  try
    if Supports(BorlandIDEServices, StringToGUID(GUID_IOTAIDETHEMINGSERVICES), Theming) then
      if Theming <> nil then
        Result := Theming.ActiveTheme;
  except
    ; // 可能出错，只能屏蔽
  end;
{$ENDIF}
end;

// 判断一控件窗口是否是非可视化控件
function HWndIsNonvisualComponent(hWnd: HWND): Boolean;
var
  AClassName: array[0..256] of Char;
begin
  //FillChar(AClassName, SizeOf(AClassName), #0);
  AClassName[GetClassName(hWnd, @AClassName, SizeOf(AClassName) - 1)] := #0;
  Result := string(AClassName) = NonvisualClassNamePattern;
end;

// Tests for file existence, a lot faster than the RTL implementation
function FileExists(const Filename: string): Boolean;
var
  a: Cardinal;
begin
  a := GetFileAttributes(PChar(Filename));
  Result := (a <> $FFFFFFFF) and (a and FILE_ATTRIBUTE_DIRECTORY = 0);
end;

{$IFDEF DELPHI_OTA}

// 判断当前是否是 Delphi 工程
function IsDelphiProject(Project: IOTAProject): Boolean;
{$IFDEF COMPILER9_UP}
var
  Personality: string;
{$ENDIF}
begin
  Result := False;
  if Project <> nil then
  begin
{$IFDEF COMPILER9_UP}
    Personality := Project.Personality;
    if (Personality = sDelphiPersonality) or (Personality = sDelphiDotNetPersonality) then
      Result := True;
{$ELSE}
    Result := IsDpr(Project.FileName) or IsDpk(Project.FileName);
{$ENDIF}
  end;
end;

// 窗体编辑器对象是否 VCL 窗体（非 .NET 窗体）
function IsVCLFormEditor(FormEditor: IOTAFormEditor = nil): Boolean;
begin
  if FormEditor = nil then
    Result := CurrentIsForm
  else
  begin
{$IFDEF COMPILER6_UP}
    Result := IsForm(FormEditor.FileName);
{$ELSE}
    Result := True;
{$ENDIF}
  end;
end;

{$ENDIF}

// 从 ObjectList 中替换一部分 EditView 中的书签
procedure ReplaceBookMarksFromObjectList(EditView: TCnEditViewSourceInterface; BookMarkList: TObjectList);
var
  I: Integer;
  APos: TOTACharPos;
  EditPos, SavePos: TOTAEditPos;
  BookMarkObj: TCnBookmarkObject;

  function BookMarkIdInList(BID: Integer): Boolean;
  var
    J: Integer;
  begin
    for J := 0 to BookMarkList.Count - 1 do
    begin
      if TCnBookmarkObject(BookMarkList[J]).ID = BID then
      begin
        Result := True;
        Exit;
      end;
    end;
    Result := False;
  end;

begin
  if (EditView = nil) or (BookMarkList = nil) then Exit;

  if BookMarkList.Count > 0 then
  begin
    SavePos := EditView.CursorPos;
    for I := 0 to MAX_BOOKMARK_COUNT do // 先清除存在于 BookMarkList 中的书签
    begin
      if not BookMarkIdInList(I) then
        Continue;

      APos := EditView.BookmarkPos[I];
      if (APos.Line <> 0) or (APos.CharIndex <> 0) then
      begin
        EditPos := EditView.CursorPos;
        EditPos.Line := APos.Line;
        EditView.CursorPos := EditPos;
        EditView.BookmarkToggle(I);
      end;
    end;

    for I := 0 to BookMarkList.Count - 1 do
    begin
      BookMarkObj := TCnBookmarkObject(BookMarkList.Extract(BookMarkList.First));
      EditPos := EditView.CursorPos;
      EditPos.Line := BookMarkObj.Line;
      EditView.CursorPos := EditPos;
      EditView.BookmarkToggle(BookMarkObj.ID);
      BookMarkObj.Free;
    end;
    EditView.CursorPos := SavePos;
  end;
end;

{$ENDIF}

// 将一 EditView 中的书签信息保存至一 ObjectList 中
procedure SaveBookMarksToObjectList(EditView: TCnEditViewSourceInterface; BookMarkList: TObjectList);
var
  I {$IFDEF LAZARUS}, X, Y {$ENDIF}: Integer;
{$IFDEF DELPHI_OTA}
  APos: TOTACharPos;
{$ENDIF}
  BookMarkObj: TCnBookmarkObject;
begin
  if (EditView = nil) or (BookMarkList = nil) then Exit;
  BookMarkList.Clear;
{$IFDEF DELPHI_OTA}
  for I := 0 to MAX_BOOKMARK_COUNT do
  begin
    APos := EditView.BookmarkPos[I];
    if (APos.CharIndex <> 0) or (APos.Line <> 0) then
    begin
      BookMarkObj := TCnBookmarkObject.Create;
      BookMarkObj.ID := I;
      BookMarkObj.Line := APos.Line;
      BookMarkObj.Col := APos.CharIndex;
      BookMarkList.Add(BookMarkObj);
    end;
  end;
{$ENDIF}
{$IFDEF LAZARUS}
  for I := 0 to MAX_BOOKMARK_COUNT do
  begin
    if EditView.GetBookMark(I, X, Y) then
    begin
      BookMarkObj := TCnBookmarkObject.Create;
      BookMarkObj.ID := I;
      BookMarkObj.Line := Y;
      BookMarkObj.Col := X;
      BookMarkList.Add(BookMarkObj);
    end;
  end;
{$ENDIF}
{$IFDEF DEBUG}
  CnDebugger.LogFmt('SaveBookMarksToObjectList Got %d Bookmarks.', [BookMarkList.Count]);
{$ENDIF}
end;

// 从 ObjectList 中恢复一 EditView 中的书签
procedure LoadBookMarksFromObjectList(EditView: TCnEditViewSourceInterface; BookMarkList: TObjectList);
var
  I: Integer;
{$IFDEF DELPHI_OTA}
  APos: TOTACharPos;
  EditPos, SavePos: TOTAEditPos;
{$ENDIF}
{$IFDEF LAZARUS}
  {$IFNDEF CNWIZARDS_MINIMUM} SynEd: TSynEdit;{$ENDIF}
{$ENDIF}
  BookMarkObj: TCnBookmarkObject;
begin
  if (EditView = nil) or (BookMarkList = nil) then Exit;

{$IFDEF DELPHI_OTA}
  if BookMarkList.Count > 0 then
  begin
    SavePos := EditView.CursorPos;
    for I := 0 to MAX_BOOKMARK_COUNT do // 先清除以前的书签
    begin
      APos := EditView.BookmarkPos[I];
      if (APos.Line <> 0) or (APos.CharIndex <> 0) then
      begin
        EditPos := EditView.CursorPos;
        EditPos.Line := APos.Line;
        EditView.CursorPos := EditPos;
        EditView.BookmarkToggle(I);
      end;
    end;

    for I := 0 to BookMarkList.Count - 1 do
    begin
      BookMarkObj := TCnBookmarkObject(BookMarkList.Extract(BookMarkList.First));
      EditPos := EditView.CursorPos;
      EditPos.Line := BookMarkObj.Line;
      EditView.CursorPos := EditPos;
      EditView.BookmarkToggle(BookMarkObj.ID);
      BookMarkObj.Free;
    end;
    EditView.CursorPos := SavePos;
  end;
{$ENDIF}
{$IFDEF LAZARUS}
{$IFNDEF CNWIZARDS_MINIMUM}
  if EditView.EditorControl is TSynEdit then
  begin
    SynEd := TSynEdit(EditView.EditorControl);
    for I := 0 to MAX_BOOKMARK_COUNT do // 先清除原有书签
      SynEd.ClearBookMark(I);

    for I := 0 to BookMarkList.Count - 1 do
    begin
      BookMarkObj := TCnBookmarkObject(BookMarkList[I]);
      SynEd.SetBookMark(BookMarkObj.ID, BookMarkObj.Col, BookMarkObj.Line);
    end;
  end;
{$ENDIF}
{$ENDIF}
end;

// 取得当前设计的窗体及选择的组件列表，返回成功标志
function CnOtaGetCurrDesignedForm(var AForm: TCustomForm; Selections: TList;
  ExcludeForm: Boolean): Boolean;
var
  I: Integer;
  AObj: TPersistent;
  FormDesigner: TCnIDEDesigner;
{$IFNDEF STAND_ALONE}
  AList: TCnDesignerSelectionList;
{$ENDIF}
begin
  Result := False;
  try
    FormDesigner := CnOtaGetFormDesigner;
    if FormDesigner = nil then
      Exit;

{$IFDEF LAZARUS}
    if GlobalDesignHook.LookupRoot is TCustomForm then
      AForm := TCustomForm(GlobalDesignHook.LookupRoot);
{$ENDIF}

{$IFDEF DELPHI_OTA}
  {$IFDEF COMPILER6_UP}
    if FormDesigner.Root is TCustomForm then
      AForm := TCustomForm(FormDesigner.Root);
  {$ELSE}
    AForm := FormDesigner.Form;
  {$ENDIF}
{$ENDIF}

{$IFNDEF STAND_ALONE}
    if Selections <> nil then
    begin
      Selections.Clear;
{$IFDEF LAZARUS}
      AList := TCnDesignerSelectionList.Create;
      GlobalDesignHook.GetSelection(AList);
{$ENDIF}
{$IFDEF DELPHI_OTA}
      AList := CreateSelectionList;
      FormDesigner.GetSelections(AList);
{$ENDIF}

      for I := 0 to AList.Count - 1 do
      begin
        AObj := nil;
{$IFDEF LAZARUS}
        AObj := TPersistent(AList[I]);
{$ENDIF}
{$IFDEF DELPHI_OTA}
      {$IFDEF COMPILER6_UP}
        AObj := TPersistent(AList[I]);
      {$ELSE}
        AObj := TryExtractPersistent(AList[I]);
      {$ENDIF}
{$ENDIF}
        if AObj <> nil then // perhaps is nil when disabling packages in the IDE
          Selections.Add(AObj);
      end;

      if ExcludeForm and (Selections.Count = 1) and (Selections[0] = AForm) then
        Selections.Clear;
    end;
    Result := True;
{$ENDIF}
  except
    ;
  end;
end;

// 取当前设计的窗体上选择控件的数量
function CnOtaGetCurrFormSelectionsCount: Integer;
var
  AForm: TCustomForm;
  AList: TList;
begin
  Result := 0;
  AList := TList.Create;
  try
    if not CnOtaGetCurrDesignedForm(AForm, AList) then Exit;
    Result := AList.Count;
  finally
    AList.Free;
  end;
end;

// 判断当前设计的窗体上是否选择有控件
function CnOtaIsCurrFormSelectionsEmpty: Boolean;
begin
  Result := CnOtaGetCurrFormSelectionsCount <= 0;
end;

// 通知窗体设计器内容已变更
procedure CnOtaNotifyFormDesignerModified(FormEditor: TCnIDEFormEditor);
var
  FormDesigner: TCnIDEDesigner;
begin
  FormDesigner := CnOtaGetFormDesigner({$IFDEF DELPHI_OTA} FormEditor {$ENDIF});
  if FormDesigner = nil then Exit;

{$IFDEF DELPHI_OTA}
  FormDesigner.Modified;
{$ENDIF}
{$IFDEF LAZARUS}
  GlobalDesignHook.Modified(FormEditor);
{$ENDIF}
end;

{$IFNDEF CNWIZARDS_MINIMUM}

// 加载指定的语言文件翻译窗体
procedure TranslateFormFromLangFile(AForm: TCustomForm; const ALangDir, ALangFile: string;
  LangID: Cardinal);
var
  LangMgr: TCnLangManager;
  Storage: TCnHashLangFileStorage;
begin
  LangMgr := nil;
  Storage := nil;
  try
    LangMgr := TCnLangManager.Create(nil);
    LangMgr.AutoTranslate := False;
    LangMgr.TranslateTreeNode := True;
    LangMgr.UseDefaultFont := True;
    Storage := TCnHashLangFileStorage.Create(nil);
    Storage.StorageMode := smByDirectory;
    Storage.FileName := ALangFile;
    Storage.LanguagePath := ALangDir;
    LangMgr.LanguageStorage := Storage;
    if Storage.Languages.Find(LangID) >= 0 then
    begin
      LangMgr.CurrentLanguageIndex := Storage.Languages.Find(LangID);
      LangMgr.TranslateForm(AForm);
    end;
  finally
    LangMgr.Free;
    Storage.Free;
  end;
end;

{$ENDIF}

// 返回一个位置值
function OTACharPos(CharIndex: SmallInt; Line: Longint): TOTACharPos;
begin
  Result.CharIndex := CharIndex;
  Result.Line := Line;
end;

// 返回一个编辑位置值
function OTAEditPos(Col: SmallInt; Line: Longint): TOTAEditPos;
begin
  Result.Col := Col;
  Result.Line := Line;
end;

// 判断两个编辑位置是否相等
function SameEditPos(Pos1, Pos2: TOTAEditPos): Boolean;
begin
  Result := (Pos1.Col = Pos2.Col) and (Pos1.Line = Pos2.Line);
end;

// 判断两个字符位置是否相等
function SameCharPos(Pos1, Pos2: TOTACharPos): Boolean;
begin
  Result := (Pos1.CharIndex = Pos2.CharIndex) and (Pos1.Line = Pos2.Line);
end;

{$IFNDEF CNWIZARDS_MINIMUM}

procedure CloneSearchCombo(var ASearchCombo: TCnSearchComboBox; ACombo: TComboBox);
begin
  ASearchCombo := TCnSearchComboBox.Create(ACombo.Owner);
  ASearchCombo.MatchMode := mmAnywhere;

  ASearchCombo.Parent := ACombo.Parent;
  ASearchCombo.Top := ACombo.Top;
  ASearchCombo.Left := ACombo.Left;
  ASearchCombo.Width := ACombo.Width;
  ASearchCombo.Height := ACombo.Height;
  ASearchCombo.DropDownList.Width := ASearchCombo.Width;
  ASearchCombo.Font := ACombo.Font;
  ASearchCombo.OnSelect := ACombo.OnChange;

  ASearchCombo.Visible := True;
  ACombo.Visible := False;
end;

{$ENDIF}

// 判断正则表达式匹配
function RegExpContainsText(ARegExpr: TRegExpr; const AText: string;
  APattern: string; IsMatchStart: Boolean = False): Boolean;
begin
  Result := True;
  if (APattern = '') or (ARegExpr = nil) then Exit;

  if IsMatchStart and (APattern[1] <> '^') then // 额外的从头匹配
    APattern := '^' + APattern;

  ARegExpr.Expression := APattern;
  try
    Result := ARegExpr.Exec(AText);
  except
    Result := False;
  end;
end;

// 根据 HDPI 设置，放大 Button 中的 Glyph，Button 只能是 SpeedButton 或 BitBtn
procedure CnEnlargeButtonGlyphForHDPI(const Button: TControl);
var
  SB: TSpeedButton;
  BB: TBitBtn;
  N: Integer;
  Bmp: TBitmap;
  S: Single;
begin
  if Button = nil then
    Exit;

  S := IdeGetScaledFactor(Button);
  if S < 1.2 then // 太小了不缩放
    Exit;

  Bmp := nil;
  try
    if Button is TSpeedButton then
    begin
      SB := Button as TSpeedButton;
      N := SB.NumGlyphs;
      if SB.Glyph.Empty then
        Exit;

      Bmp := TBitmap.Create;
      Bmp.Width := Trunc(N * SB.Glyph.Width * S);
      Bmp.Height := Trunc(SB.Glyph.Height * S);

      Bmp.Canvas.StretchDraw(Rect(0, 0, Bmp.Width, Bmp.Height), SB.Glyph);
      SB.Glyph.Assign(Bmp);
    end
    else if Button is TBitBtn then
    begin
      BB := Button as TBitBtn;
      N := BB.NumGlyphs;

      if BB.Glyph.Empty then
        Exit;

      Bmp := TBitmap.Create;
      Bmp.Width := Trunc(N * BB.Glyph.Width * S);
      Bmp.Height := Trunc(BB.Glyph.Height * S);

      Bmp.Canvas.StretchDraw(Rect(0, 0, Bmp.Width, Bmp.Height), BB.Glyph);
      BB.Glyph.Assign(Bmp);
    end;
  finally
    Bmp.Free;
  end;
end;

{$IFNDEF STAND_ALONE}

{$IFDEF LAZARUS}

procedure CnLazMoveViewToCursor(Editor: TSourceEditorInterface);
var
  P: TPoint;
begin
  if Editor = nil then Exit;
  P := Editor.CursorTextXY;
  if P.Y < Editor.TopLine then
    Editor.TopLine := P.Y                                  // 光标在可视区上方
  else if P.Y >= Editor.TopLine + Editor.LinesInWindow then
    Editor.TopLine := P.Y - Editor.LinesInWindow + 1;      // 光标在可视区下方
end;

procedure CnLazSourceEditorCenterLine(Editor: TSourceEditorInterface; LineNo: Integer);
var
  P: TPoint;
  L: Integer;
begin
  if Editor <> nil then
  begin
    if LineNo > Editor.LineCount then
      LineNo := Editor.LineCount;

    P.X := 1;
    P.Y := LineNo;
    Editor.CursorTextXY := P;

    L := LineNo - (Editor.LinesInWindow div 2);
    if L < 0 then
      L := 1;
    Editor.TopLine := L;
  end;
end;

function CnLazSaveEditorToStream(Editor: TSourceEditorInterface; Stream: TMemoryStream;
  FromCurrPos: Boolean; CheckUtf8: Boolean): Boolean;
var
  Utf8Text: string;
  Utf16Text: WideString;
begin
  Assert(Stream <> nil);
  Result := False;

  if (Editor = nil) and (SourceEditorManagerIntf <> nil) then
    Editor := SourceEditorManagerIntf.ActiveEditor;

  if Editor = nil then
    Exit;

  Utf8Text := Editor.SourceText;
  if FromCurrPos then
    Utf8Text := Copy(Utf8Text, Editor.SelStart, MaxInt);

  if Length(Utf8Text) > 0 then
  begin
    if CheckUtf8 then
    begin
      // 直接写入 Utf8
      Stream.Write(Utf8Text[1], Length(Utf8Text) + 1);
      Result := True;
    end
    else
    begin
      Utf16Text := CnUtf8DecodeToWideString(Utf8Text);
      if Length(Utf16Text) > 0 then
      begin
        Stream.Write(Utf16Text[1], (Length(Utf16Text) + 1) * SizeOf(WideChar));
        Result := True;
      end;
    end;
  end;
end;

function CnLazEditBackspaceDelete(Editor: TSourceEditorInterface;
  Many: Integer): Boolean;
var
  FromP, CurP: TPoint;
begin
  Result := False;
  if (Editor = nil) or (Many <= 0) then
    Exit;

  CurP := Editor.CursorTextXY;
  FromP := CurP;

  while Many > 0 do
  begin
    if FromP.X > 1 then
    begin
      if FromP.X - 1 >= Many then
      begin
        FromP.X := FromP.X - Many; // 整段回退在本行内
        Many := 0;
      end
      else
      begin
        Dec(Many, FromP.X - 1); // 先退到本行行首
        FromP.X := 1;
      end;
    end
    else
    begin
      if FromP.Y <= 1 then
        Break; // 已到文件头，能删多少删多少
      // 跨行：换行符本身算一个被删除的字符
      Dec(FromP.Y);
      FromP.X := GetCharLengthFromUtf8(PAnsiChar(Editor.Lines[FromP.Y - 1])) + 1;
      Dec(Many);
    end;
  end;

  if (FromP.Y < CurP.Y) or (FromP.X < CurP.X) then
  begin
    Editor.ReplaceText(FromP, CurP, ''); // 删除区间，光标停在删除起点
    Result := True;
  end;
end;

// 删除光标后 Many 个字符（字符数口径，跨行时换行符算一个字符）。
// 删除范围若不足 Many（到文件尾为止），删到能删的为止；返回是否实际删除了内容。
function CnLazEditDelete(Editor: TSourceEditorInterface; Many: Integer): Boolean;
var
  CurP, ToP: TPoint;
  LineChars: Integer;
begin
  Result := False;
  if (Editor = nil) or (Many <= 0) then
    Exit;
  if Editor.Lines.Count = 0 then
    Exit;

  CurP := Editor.CursorTextXY;
  ToP := CurP;

  while Many > 0 do
  begin
    // 当前行字符数（UTF-8 码点口径，与 SynEdit 列语义一致）
    LineChars := GetCharLengthFromUtf8(PAnsiChar(Editor.Lines[ToP.Y - 1]));

    if ToP.X + Many <= LineChars + 1 then
    begin
      // 整段前移在本行内（含恰好删到行尾后一列的情况）
      Inc(ToP.X, Many);
      Many := 0;
    end
    else
    begin
      // 删掉本行光标后的剩余字符
      Dec(Many, LineChars - ToP.X + 1);
      if ToP.Y >= Editor.Lines.Count then
        Break; // 已是最后一行，删到行尾为止
      // 跨行：换行符本身算一个被删除的字符
      Inc(ToP.Y);
      ToP.X := 1;
      Dec(Many);
    end;
  end;

  if (ToP.Y > CurP.Y) or (ToP.X > CurP.X) then
  begin
    Editor.ReplaceText(CurP, ToP, ''); // 删除区间，光标停在删除起点
    Result := True;
  end;
end;

{$ENDIF}

// 封装的一通用方法保存编辑器文本到流中，BDS 以上均使用 WideChar，D567 使用 AnsiChar，均不带 UTF8
function CnGeneralSaveEditorToStream(Editor: TCnSourceEditorInterface;
  Stream: TMemoryStream; FromCurrPos: Boolean): Boolean;
begin
{$IFDEF LAZARUS}
  Result := CnLazSaveEditorToStream(Editor, Stream, FromCurrPos);
{$ELSE}
{$IFDEF UNICODE}
  Result := CnOtaSaveEditorToStreamW(Editor, Stream, FromCurrPos);
{$ELSE}
  {$IFDEF IDE_STRING_ANSI_UTF8}
  Result := CnOtaSaveEditorToWideStream(Editor, Stream, FromCurrPos);
  {$ELSE}
  Result := CnOtaSaveEditorToStream(Editor, Stream, FromCurrPos, False);
  {$ENDIF}
{$ENDIF}
{$ENDIF}
end;

function CnGeneralSaveEditorToUtf8Stream(Editor: TCnSourceEditorInterface;
  Stream: TMemoryStream; FromCurrPos: Boolean): Boolean;
begin
{$IFDEF LAZARUS}
  Result := CnLazSaveEditorToStream(Editor, Stream, FromCurrPos, True);
{$ELSE}
  Result := CnOtaSaveEditorToStream(Editor, Stream, FromCurrPos, False);
{$ENDIF}
end;

{$ENDIF}

{$IFDEF VCL_HOTKEY_NEWKEY}

{ TCnHotKeyHook }

constructor TCnHotKeyHook.Create(AOwner: TComponent);
begin
  inherited;
  if AOwner is THotKey then
  begin
    FHotKey := THotKey(AOwner);
    THotKeyAccess(FHotKey).OnKeyDown := HookKeyDown;
  end;
end;

destructor TCnHotKeyHook.Destroy;
begin

  inherited;
end;

procedure TCnHotKeyHook.HookKeyDown(Sender: TObject; var Key: Word;
  Shift: TShiftState);
begin
  if (FHotKey <> nil) and (Key in [VK_DELETE, VK_BACK]) and (Shift = []) then
  begin
    FHotKey.HotKey := 0;  // 清空，与 D11 及以前的原生行为一致
    Key := 0;             // 吞键，阻止 D12 登记为快捷键值
  end;
end;

procedure DisableNewKeysInHotKey(HotKey: THotKey);
begin
  if HotKey = nil then
    Exit;

  TCnHotKeyHook.Create(HotKey);
end;

{$ENDIF}

procedure FormCallBack(Sender: TObject);
begin
{$IFNDEF STAND_ALONE}
{$IFNDEF CNWIZARDS_MINIMUM}
{$IFNDEF LAZARUS}
  if Sender is TForm then
    ScaleForm(Sender as TForm, IdeGetScaledFactor);
{$ENDIF}
{$ENDIF}
{$ENDIF}
end;

function CnWizInputQuery(const ACaption, APrompt: string;
  var Value: string; Ini: TCustomIniFile; const Section: string): Boolean;
begin
  Result := CnCommon.CnInputQuery(ACaption, APrompt, Value, Ini, Section, False, FormCallBack);
end;

function CnWizInputBox(const ACaption, APrompt, ADefault: string;
   Ini: TCustomIniFile; const Section: string): string;
begin
  Result := CnInputBox(ACaption, APrompt, ADefault, Ini, Section, FormCallBack);
end;

function CnWizInputMultiLineQuery(const ACaption, APrompt: string;
  var Value: string): Boolean;
begin
  Result := CnInputMultiLineQuery(ACaption, APrompt, Value, FormCallBack);
end;

function CnWizInputMultiLineBox(const ACaption, APrompt, ADefault: string): string;
begin
  Result := CnInputMultiLineBox(ACaption, APrompt, ADefault, FormCallBack);
end;

// 封装 Assert 判断
procedure CnWizAssert(Expr: Boolean; const Msg: string = '');
begin
{$IFDEF DEBUG}
  if Expr then
    CnDebugger.LogMsg('Assert Passed: ' + Msg)
  else
    CnDebugger.LogMsgError('Assert Failed! ' + Msg);
{$ENDIF}
  Assert(Expr, Msg);
end;

initialization
{$IFNDEF LAZARUS}
  CnNoIconList := TStringList.Create;
  AddNoIconToList('TMenuItem'); // TMenuItem 等在专家加载之前已注册
  AddNoIconToList('TField');
  AddNoIconToList('TAction');
  OldRegisterNoIconProc := RegisterNoIconProc;
  RegisterNoIconProc := CnRegisterNoIconProc;
{$ENDIF}

{$IFDEF DEBUG}
  CnDebugger.LogMsg('Initialization Done: CnWizUtils.');
{$ENDIF}

finalization
{$IFDEF DEBUG}
  CnDebugger.LogEnter('CnWizUtils finalization.');
{$ENDIF}

{$IFNDEF CNWIZARDS_MINIMUM}
{$IFDEF DELPHI_OTA}
{$IFDEF UNICODE}
  VirtualEditControlBitmap.Free;
{$ENDIF}
{$ENDIF}
{$ENDIF}

{$IFNDEF LAZARUS}
  RegisterNoIconProc := OldRegisterNoIconProc;
  FreeAndNil(CnNoIconList);
{$ENDIF}
  FreeResDll;

{$IFDEF DEBUG}
  CnDebugger.LogLeave('CnWizUtils finalization.');
{$ENDIF}

end.

