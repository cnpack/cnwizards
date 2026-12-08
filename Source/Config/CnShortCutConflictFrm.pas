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

unit CnShortCutConflictFrm;
{* |<PRE>
================================================================================
* 软件名称：CnPack IDE 专家包
* 单元名称：快捷键冲突汇总显示对话框单元
* 单元作者：CnPack 开发组
* 备    注：将一批快捷键冲突一次性汇总显示，供用户选择定位修改或全部保留，
*           以替代关闭设置对话框时逐条弹出的询问窗口。
* 开发平台：PWin2000Pro + Delphi 5.01
* 兼容测试：PWin9X/2000/XP + Delphi 5/6/7 + C++Builder 5/6
* 本 地 化：该单元中的字符串均符合本地化处理方式
* 修改记录：2026.12.08 V1.0
*               创建单元
================================================================================
|</PRE>}

interface

{$I CnWizards.inc}

uses
  Windows, Messages, SysUtils, Classes, Graphics, Controls, Forms, Dialogs,
  StdCtrls, ComCtrls, Menus, ActnList, Contnrs, CnWizMultiLang, CnWizShortCut,
  CnWizUtils, CnWizConsts;

type
  TCnShortCutConflictConfirm = (sccCancel, sccLocate, sccIgnoreAll);
  {* 冲突汇总对话框的三种用户决策：取消返回 / 定位到选中命令修改 / 全部保留}

  TCnShortCutConflictItem = class(TObject)
  {* 单条快捷键冲突信息，由调用方构造后传入汇总对话框，对话框不释放它们}
  public
    CommandName: string;
    {* 当前编辑的命令名}
    ShortCutText: string;
    {* 当前设置的快捷键文本}
    ItemIndex: Integer;
    {* 该命令在调用方列表中的行号，用于定位}
    OwnerKind: TCnShortCutConflictOwner;
    {* 占用者类别}
    OwnerName: string;
    {* 占用者名称}
    OwnerIndex: Integer;
    {* 占用者在调用方列表中的行号，scoInnerItem 时有效}
    OwnerAction: TCustomAction;
    {* IDE Action 占用者对象，可能为 nil}
    OwnerShortCut: TCnWizShortCut;
    {* CnWizards 快捷键占用者对象，可能为 nil}
  end;

  TCnShortCutConflictForm = class(TCnTranslateForm)
    btnLocate: TButton;
    btnLocateOccupied: TButton;
    btnIgnoreAll: TButton;
    btnCancel: TButton;
    grpShortcut: TGroupBox;
    lvConflicts: TListView;
    procedure FormCreate(Sender: TObject);
    procedure lvConflictsDblClick(Sender: TObject);
    procedure btnLocateClick(Sender: TObject);
    procedure btnLocateOccupiedClick(Sender: TObject);
    procedure btnIgnoreAllClick(Sender: TObject);
    procedure lvConflictsSelectItem(Sender: TObject; Item: TListItem;
      Selected: Boolean);
  private
    FConfirm: TCnShortCutConflictConfirm;
    FLocateOcc: Boolean; // True 时定位目标为占用者行，否则为当前编辑行
    function GetSelectedItem: TCnShortCutConflictItem;
    procedure UpdateButtons;
  protected
    function GetHelpTopic: string; override;
  public
    property Confirm: TCnShortCutConflictConfirm read FConfirm;
    {* 用户决策结果，模态返回 mrOK 时有效}
  end;

function ShowShortCutConflictSummary(AItems: TObjectList;
  out ASelectedIndex: Integer): TCnShortCutConflictConfirm;
{* 显示快捷键冲突汇总对话框。AItems 中应存放 TCnShortCutConflictItem 实例，
  所有权仍属调用方。返回用户决策；决策为 sccLocate 时 ASelectedIndex 为选中
  命令在调用方列表中的行号，其余情况为 -1}

implementation

{$R *.DFM}

function ShowShortCutConflictSummary(AItems: TObjectList;
  out ASelectedIndex: Integer): TCnShortCutConflictConfirm;
var
  I: Integer;
  Item: TCnShortCutConflictItem;
  ListItem: TListItem;
begin
  ASelectedIndex := -1;
  Result := sccCancel;
  if (AItems = nil) or (AItems.Count = 0) then
    Exit;

  with TCnShortCutConflictForm.Create(nil) do
  try
    for I := 0 to AItems.Count - 1 do
    begin
      Item := TCnShortCutConflictItem(AItems[I]);
      ListItem := lvConflicts.Items.Add;
      ListItem.Caption := Item.CommandName;
      ListItem.Data := Item;
      ListItem.SubItems.Add(Item.ShortCutText);
      ListItem.SubItems.Add(Item.OwnerName);
      case Item.OwnerKind of
        scoIDEAction:
          ListItem.SubItems.Add(SCnShortCutConflictSourceIDE);
        scoWizShortCut:
          ListItem.SubItems.Add(SCnShortCutConflictSourceWiz);
        scoInnerItem:
          ListItem.SubItems.Add(SCnShortCutConflictSourceInner);
      end;
    end;

    if lvConflicts.Items.Count > 0 then
      lvConflicts.Items[0].Selected := True;
    UpdateButtons;

    if ShowModal = mrOK then
    begin
      Result := FConfirm;
      if (Result = sccLocate) and (GetSelectedItem <> nil) then
      begin
        if FLocateOcc then
          ASelectedIndex := GetSelectedItem.OwnerIndex
        else
          ASelectedIndex := GetSelectedItem.ItemIndex;
      end;
    end;
  finally
    Free;
  end;
end;

procedure TCnShortCutConflictForm.FormCreate(Sender: TObject);
begin
  FConfirm := sccCancel;
  FLocateOcc := False;
  EnlargeListViewColumns(lvConflicts);
end;

procedure TCnShortCutConflictForm.UpdateButtons;
var
  Item: TCnShortCutConflictItem;
begin
  Item := GetSelectedItem;
  btnLocate.Enabled := Item <> nil;
  // 仅占用者在本列表内（可定位到占用者行）时允许修改占用者的快捷键
  btnLocateOccupied.Enabled := (Item <> nil) and (Item.OwnerIndex >= 0);
end;

function TCnShortCutConflictForm.GetSelectedItem: TCnShortCutConflictItem;
begin
  if lvConflicts.Selected <> nil then
    Result := TCnShortCutConflictItem(lvConflicts.Selected.Data)
  else
    Result := nil;
end;

procedure TCnShortCutConflictForm.lvConflictsDblClick(Sender: TObject);
begin
  if lvConflicts.Selected <> nil then
  begin
    FConfirm := sccLocate;
    FLocateOcc := False;
    ModalResult := mrOK;
  end;
end;

procedure TCnShortCutConflictForm.btnLocateClick(Sender: TObject);
begin
  if lvConflicts.Selected <> nil then
  begin
    FConfirm := sccLocate;
    FLocateOcc := False;
    ModalResult := mrOK;
  end;
end;

// 定位到占用者所在行，让用户修改占用者的快捷键使其让步
procedure TCnShortCutConflictForm.btnLocateOccupiedClick(Sender: TObject);
var
  Item: TCnShortCutConflictItem;
begin
  Item := GetSelectedItem;
  if (Item <> nil) and (Item.OwnerIndex >= 0) then
  begin
    FConfirm := sccLocate;
    FLocateOcc := True;
    ModalResult := mrOK;
  end;
end;

// 选中行变化时刷新按钮可用状态
procedure TCnShortCutConflictForm.lvConflictsSelectItem(Sender: TObject;
  Item: TListItem; Selected: Boolean);
begin
  if Selected then
    UpdateButtons;
end;

procedure TCnShortCutConflictForm.btnIgnoreAllClick(Sender: TObject);
begin
  FConfirm := sccIgnoreAll;
  ModalResult := mrOK;
end;

function TCnShortCutConflictForm.GetHelpTopic: string;
begin
  Result := 'CnShortCutConflictForm';
end;

end.
