inherited CnShortCutConflictForm: TCnShortCutConflictForm
  Left = 384
  Top = 224
  BorderStyle = bsDialog
  Caption = 'Shortcut Conflicts'
  ClientHeight = 382
  ClientWidth = 578
  OnCreate = FormCreate
  PixelsPerInch = 96
  TextHeight = 13
  object btnLocate: TButton
    Left = 102
    Top = 349
    Width = 110
    Height = 21
    Anchors = [akRight, akBottom]
    Caption = '&Locate Command'
    Default = True
    TabOrder = 0
    OnClick = btnLocateClick
  end
  object btnLocateOccupied: TButton
    Left = 222
    Top = 349
    Width = 110
    Height = 21
    Anchors = [akRight, akBottom]
    Caption = 'Locate &Occupied'
    TabOrder = 1
    OnClick = btnLocateOccupiedClick
  end
  object btnIgnoreAll: TButton
    Left = 340
    Top = 349
    Width = 110
    Height = 21
    Anchors = [akRight, akBottom]
    Caption = '&Keep All'
    TabOrder = 2
    OnClick = btnIgnoreAllClick
  end
  object btnCancel: TButton
    Left = 458
    Top = 349
    Width = 110
    Height = 21
    Anchors = [akRight, akBottom]
    Cancel = True
    Caption = '&Cancel'
    ModalResult = 2
    TabOrder = 3
  end
  object grpShortcut: TGroupBox
    Left = 8
    Top = 8
    Width = 561
    Height = 329
    Caption = 
      'Shortcuts Below are Already Occupied. Locate to Modify them or K' +
      'eep All.'
    TabOrder = 4
    object lvConflicts: TListView
      Left = 8
      Top = 18
      Width = 546
      Height = 303
      Anchors = [akLeft, akTop, akRight, akBottom]
      Columns = <
        item
          Caption = 'Command'
          Width = 150
        end
        item
          Caption = 'ShortCut'
          Width = 120
        end
        item
          Caption = 'Occupied By'
          Width = 150
        end
        item
          Caption = 'Source'
          Width = 100
        end>
      ReadOnly = True
      RowSelect = True
      TabOrder = 0
      ViewStyle = vsReport
      OnDblClick = lvConflictsDblClick
      OnSelectItem = lvConflictsSelectItem
    end
  end
end
