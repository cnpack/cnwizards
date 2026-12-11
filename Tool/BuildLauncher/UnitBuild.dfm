object AppBuillder: TAppBuillder
  Left = 114
  Top = 97
  Width = 1166
  Height = 710
  Caption = 'Build Launcher for CnPack IDE Wizards - 2.1'
  Color = clBtnFace
  Font.Charset = DEFAULT_CHARSET
  Font.Color = clWindowText
  Font.Height = -11
  Font.Name = 'MS Sans Serif'
  Font.Style = []
  OldCreateOrder = False
  Position = poScreenCenter
  OnCreate = FormCreate
  OnDestroy = FormDestroy
  DesignSize = (
    1158
    683)
  PixelsPerInch = 96
  TextHeight = 13
  object lbl1: TLabel
    Left = 16
    Top = 48
    Width = 137
    Height = 65
    Caption = 
      'Can Run want.exe from Here'#13#10#13#10'to Avoid C++Builder 5'#13#10#13#10'Compiler ' +
      'Bug.'
  end
  object lblCmdPreview: TLabel
    Left = 16
    Top = 148
    Width = 3
    Height = 13
  end
  object bvl1: TBevel
    Left = 16
    Top = 136
    Width = 457
    Height = 17
    Shape = bsTopLine
  end
  object btnCopyCmd: TSpeedButton
    Left = 448
    Top = 144
    Width = 23
    Height = 22
    Hint = 'Copy Command Line'
    Flat = True
    Glyph.Data = {
      36040000424D3604000000000000360000002800000010000000100000000100
      2000000000000004000000000000000000000000000000000000FF00FF00FF00
      FF00FF00FF00FF00FF00FF00FF00B58C8C008C5A5A008C5A5A008C5A5A008C5A
      5A008C5A5A008C5A5A008C5A5A008C5A5A008C5A5A00FF00FF00FF00FF00FF00
      FF00FF00FF00FF00FF00FF00FF00B58C8C00FFF7E700F7EFDE00F7EFDE00F7EF
      DE00F7EFDE00F7EFDE00F7EFDE00F7E7CE008C5A5A00FF00FF00FF00FF00FF00
      FF00FF00FF00FF00FF00FF00FF00B58C8C00F7EFDE00F7DECE00F7DEC600F7DE
      C600F7DEC600F7DEC600EFDECE00EFDECE008C5A5A00FF00FF00FF00FF00FF00
      FF00FF00FF00FF00FF00FF00FF00B58C8C00FFF7E700FFD6A500FFD6A500FFD6
      A500FFD6A500FFD6A500FFD6A500EFDECE008C5A5A00FF00FF00FF00FF00B58C
      8C008C5A5A008C5A5A008C5A5A00B58C8C00FFF7EF00F7DEC600F7DEC600F7DE
      C600F7DEC600F7DEBD00F7E7CE00EFDECE009C6B6300FF00FF00FF00FF00B58C
      8C00FFF7E700F7EFDE00F7EFDE00B58C8C00FFF7EF00F7E7CE00F7DEC600F7DE
      C600F7DEC600F7DEC600F7E7D600EFDECE009C6B6B00FF00FF00FF00FF00B58C
      8C00F7EFDE00F7DECE00F7DEC600B58C8C00FFFFF700FFD6A500FFD6A500FFD6
      A500FFD6A500FFD6A500FFD6A500EFE7D600A57B7300FF00FF00FF00FF00B58C
      8C00FFF7E700FFD6A500FFD6A500B58C8C00FFFFF700FFE7D600FFE7D600F7E7
      D600F7E7CE00FFE7D600FFF7E700EFDEDE00A57B7300FF00FF00FF00FF00B58C
      8C00FFF7EF00F7DEC600F7DEC600B58C8C00FFFFFF00FFFFFF00FFFFFF00FFFF
      F700FFFFF700EFDEDE00D6C6C600BDADAD00B5847300FF00FF00FF00FF00B58C
      8C00FFF7EF00F7E7CE00F7DEC600B58C8C00FFFFFF00FFFFFF00FFFFFF00FFFF
      F700FFFFF700B58C8C00B58C8C00B58C8C00B58C8C00FF00FF00FF00FF00B58C
      8C00FFFFF700FFD6A500FFD6A500B58C8C00FFFFFF00FFFFFF00FFFFFF00FFFF
      FF00FFFFFF00B58C8C00EFB56B00C68C7B00FF00FF00FF00FF00FF00FF00B58C
      8C00FFFFF700FFE7D600FFE7D600B58C8C00B58C8C00B58C8C00B58C8C00B58C
      8C00B58C8C00B58C8C00BD848400FF00FF00FF00FF00FF00FF00FF00FF00B58C
      8C00FFFFFF00FFFFFF00FFFFFF00FFFFF700FFFFF700EFDEDE00D6C6C600BDAD
      AD00B5847300FF00FF00FF00FF00FF00FF00FF00FF00FF00FF00FF00FF00B58C
      8C00FFFFFF00FFFFFF00FFFFFF00FFFFF700FFFFF700B58C8C00B58C8C00B58C
      8C00B58C8C00FF00FF00FF00FF00FF00FF00FF00FF00FF00FF00FF00FF00B58C
      8C00FFFFFF00FFFFFF00FFFFFF00FFFFFF00FFFFFF00B58C8C00EFB56B00C68C
      7B00FF00FF00FF00FF00FF00FF00FF00FF00FF00FF00FF00FF00FF00FF00B58C
      8C00B58C8C00B58C8C00B58C8C00B58C8C00B58C8C00B58C8C00BD848400FF00
      FF00FF00FF00FF00FF00FF00FF00FF00FF00FF00FF00FF00FF00}
    OnClick = btnCopyCmdClick
  end
  object btnRunWant: TButton
    Left = 312
    Top = 16
    Width = 161
    Height = 25
    Caption = 'Run Want To Build'
    TabOrder = 0
    OnClick = btnRunWantClick
  end
  object cbbTarget: TComboBox
    Left = 16
    Top = 16
    Width = 145
    Height = 21
    ItemHeight = 13
    TabOrder = 1
    Text = 'publish'
    OnChange = cbbTargetChange
    Items.Strings = (
      'publish'
      'allgit'
      'all'
      'cb5'
      'd5'
      'd7')
  end
  object rgDef: TRadioGroup
    Left = 184
    Top = 16
    Width = 105
    Height = 105
    Caption = 'Build Type'
    ItemIndex = 0
    Items.Strings = (
      'Nightly'
      'Debug'
      'Preview'
      'Release')
    TabOrder = 2
    OnClick = rgDefClick
  end
  object btnShowCmd: TButton
    Left = 312
    Top = 96
    Width = 161
    Height = 25
    Caption = 'Show Cmd Window'
    TabOrder = 4
    OnClick = btnShowCmdClick
  end
  object lvTargets: TListView
    Left = 16
    Top = 176
    Width = 457
    Height = 492
    Anchors = [akLeft, akTop, akBottom]
    Columns = <
      item
        Caption = 'Target'
        Width = 100
      end
      item
        Caption = 'Description'
        Width = 330
      end>
    ReadOnly = True
    RowSelect = True
    TabOrder = 5
    ViewStyle = vsReport
    OnClick = lvTargetsClick
    OnDblClick = lvTargetsDblClick
  end
  object mmoOutput: TMemo
    Left = 488
    Top = 16
    Width = 658
    Height = 652
    Anchors = [akLeft, akTop, akRight, akBottom]
    Color = clGray
    Font.Charset = DEFAULT_CHARSET
    Font.Color = clLime
    Font.Height = -11
    Font.Name = 'Courier New'
    Font.Style = []
    ParentFont = False
    ReadOnly = True
    ScrollBars = ssBoth
    TabOrder = 6
  end
  object chkShellExecute: TCheckBox
    Left = 312
    Top = 56
    Width = 161
    Height = 17
    Hint = 'If Meet C++Builder 5 Compiler Bug, Check this'
    Caption = 'Use ShellExecute'
    ParentShowHint = False
    ShowHint = True
    TabOrder = 3
  end
end
