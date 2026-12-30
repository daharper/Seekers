object HelpForm: THelpForm
  Left = 0
  Top = 0
  BorderIcons = [biSystemMenu]
  BorderStyle = bsDialog
  Caption = 'Seekers Help'
  ClientHeight = 839
  ClientWidth = 563
  Color = clBtnFace
  Font.Charset = DEFAULT_CHARSET
  Font.Color = clWindowText
  Font.Height = -12
  Font.Name = 'Segoe UI'
  Font.Style = []
  KeyPreview = True
  Position = poMainFormCenter
  OnKeyDown = FormKeyDown
  TextHeight = 15
  object Label1: TLabel
    Left = 8
    Top = 6
    Width = 79
    Height = 25
    Caption = 'Objective'
    Font.Charset = DEFAULT_CHARSET
    Font.Color = clDarkorange
    Font.Height = -19
    Font.Name = 'Segoe UI'
    Font.Style = []
    ParentFont = False
    StyleElements = [seClient, seBorder]
  end
  object Label2: TLabel
    Left = 8
    Top = 152
    Width = 71
    Height = 25
    Caption = 'Controls'
    Font.Charset = DEFAULT_CHARSET
    Font.Color = clDarkorange
    Font.Height = -19
    Font.Name = 'Segoe UI'
    Font.Style = []
    ParentFont = False
    StyleElements = [seClient, seBorder]
  end
  object Label3: TLabel
    Left = 8
    Top = 408
    Width = 146
    Height = 25
    Caption = 'Seeker Behaviour'
    Font.Charset = DEFAULT_CHARSET
    Font.Color = clDarkorange
    Font.Height = -19
    Font.Name = 'Segoe UI'
    Font.Style = []
    ParentFont = False
    StyleElements = [seClient, seBorder]
  end
  object Label4: TLabel
    Left = 8
    Top = 648
    Width = 181
    Height = 25
    Caption = 'Difficulty and Scoring'
    Font.Charset = DEFAULT_CHARSET
    Font.Color = clDarkorange
    Font.Height = -19
    Font.Name = 'Segoe UI'
    Font.Style = []
    ParentFont = False
    StyleElements = [seClient, seBorder]
  end
  object Label5: TLabel
    Left = 8
    Top = 40
    Width = 545
    Height = 90
    AutoSize = False
    Caption = 
      'Navigate the maze and reach the green exit before the seekers ca' +
      'pture you. '#13#10#13#10'Movement generates sound, allowing nearby seekers' +
      ' to detect'#13#10'your presence and communicate with one another.'
    Font.Charset = DEFAULT_CHARSET
    Font.Color = clWhitesmoke
    Font.Height = -16
    Font.Name = 'Segoe UI'
    Font.Style = []
    ParentFont = False
    WordWrap = True
    StyleElements = [seClient, seBorder]
  end
  object Label6: TLabel
    Left = 8
    Top = 192
    Width = 545
    Height = 193
    AutoSize = False
    Caption = 
      'Arrow Keys             Move through the maze'#13#10#13#10'Space           ' +
      '           Teleport to a random nearby passage.'#13#10'               ' +
      '                 May also teleport seekers. '#13#10#13#10'T               ' +
      '               Please a single-use teleport trap.'#13#10'             ' +
      '                   Any entity can trigger it.'#13#10#13#10'ESC            ' +
      '             Return to the entrace without consuming a teleport.'
    Font.Charset = DEFAULT_CHARSET
    Font.Color = clWhitesmoke
    Font.Height = -16
    Font.Name = 'Segoe UI'
    Font.Style = []
    ParentFont = False
    WordWrap = True
    StyleElements = [seClient, seBorder]
  end
  object Label7: TLabel
    Left = 8
    Top = 447
    Width = 545
    Height = 112
    AutoSize = False
    Caption = 
      'Grey                        Wandering'#13#10#13#10'Amber                  ' +
      '  Investigating'#13#10#13#10'Red                         Pursuing a known ' +
      'location'
    Font.Charset = DEFAULT_CHARSET
    Font.Color = clWhitesmoke
    Font.Height = -16
    Font.Name = 'Segoe UI'
    Font.Style = []
    ParentFont = False
    WordWrap = True
    StyleElements = [seClient, seBorder]
  end
  object Label8: TLabel
    Left = 8
    Top = 576
    Width = 545
    Height = 49
    AutoSize = False
    Caption = 
      'Remaining stationary makes you harder to detect,'#13#10'but seekers ma' +
      'y still discover you by chance.'
    Font.Charset = DEFAULT_CHARSET
    Font.Color = clWhitesmoke
    Font.Height = -16
    Font.Name = 'Segoe UI'
    Font.Style = []
    ParentFont = False
    WordWrap = True
    StyleElements = [seClient, seBorder]
  end
  object Label9: TLabel
    Left = 8
    Top = 688
    Width = 545
    Height = 137
    AutoSize = False
    Caption = 
      'Your score increases with the number and speed of seekers, '#13#10'rem' +
      'aining health and difficulty of the maze.'#13#10#13#10'Fewer moves and red' +
      'uced use of teleports and traps result in higher scores.'#13#10#13#10'Good' +
      ' luck!'
    Font.Charset = DEFAULT_CHARSET
    Font.Color = clWhitesmoke
    Font.Height = -16
    Font.Name = 'Segoe UI'
    Font.Style = []
    ParentFont = False
    WordWrap = True
    StyleElements = [seClient, seBorder]
  end
end
