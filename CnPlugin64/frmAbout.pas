{************************************************************************
  frmAbout.pas
  Simple About dialog. Invoked by CnPluginMain.About / OnMenuClick(MI_ABOUT).
************************************************************************}
unit frmAbout;

{$mode objfpc}{$H+}

interface

uses
  Classes, SysUtils, Forms, Controls, Graphics, Dialogs, StdCtrls, Buttons;

type
  TFrmAbout = class(TForm)
    lblTitle: TLabel;
    lblVersion: TLabel;
    lblAuthor: TLabel;
    lblNote: TLabel;
    btnClose: TBitBtn;
    procedure FormCreate(Sender: TObject);
  private
  public
  end;

procedure ShowAbout;

implementation

{$R *.lfm}

procedure ShowAbout;
var
  Frm: TFrmAbout;
begin
  Frm := TFrmAbout.Create(nil);
  try
    Frm.ShowModal;
  finally
    Frm.Free;
  end;
end;

procedure TFrmAbout.FormCreate(Sender: TObject);
var
  M, Gap: Integer;
  Y, TitleH: Integer;
begin
  { 代码强制字体和 AutoSize——同 frmPreferences 注释。 }
  Font.Name := 'Tahoma';
  Font.Height := -11;
  lblTitle.Font.Height := -19;
  lblTitle.Font.Style := [fsBold];
  lblVersion.AutoSize := True;
  lblAuthor.AutoSize := True;
  lblNote.AutoSize := False;

  Caption := 'About CnPlugin64';
  lblTitle.Caption := 'CnPlugin64';
  lblVersion.Caption := 'v1.0.1 (64-bit, Free Pascal rebuild)';
  lblAuthor.Caption := 'Original CnPlugin v1.5.107 by Marc Wang';
  lblNote.Caption :=
    '64-bit Free Pascal reimplementation for PL/SQL Developer x64.' + #13#10 +
    'SQLite-based script store (replaces .mdb).';

  { === 紧凑布局 === }
  M := 16;  // 外边距
  Gap := 10;
  Y := M;

  // 标题（大号加粗，居中）
  lblTitle.Left := M; lblTitle.Top := Y;
  lblTitle.Width := 360; // 居中用整行宽
  lblTitle.Height := lblTitle.Canvas.TextHeight('Qy') + 6;
  lblTitle.Alignment := taCenter;
  Inc(Y, lblTitle.Height + Gap);

  // 版本号
  lblVersion.Left := M; lblVersion.Top := Y;
  lblVersion.Width := 360; lblVersion.Alignment := taCenter;
  Inc(Y, lblVersion.Height + Gap);

  // 作者
  lblAuthor.Left := M; lblAuthor.Top := Y;
  lblAuthor.Width := 360; lblAuthor.Alignment := taCenter;
  Inc(Y, lblAuthor.Height + Gap + Gap);

  // Note (两行，居中，WordWrap)
  lblNote.Left := M; lblNote.Top := Y;
  lblNote.Width := 360;
  lblNote.Height := 32; // 两行高
  lblNote.Alignment := taCenter;
  Inc(Y, lblNote.Height + Gap + Gap);

  // Close 按钮（居中）
  btnClose.Width := 80; btnClose.Height := 32;
  btnClose.Left := M + (360 - btnClose.Width) div 2;
  btnClose.Top := Y;
  Inc(Y, btnClose.Height);

  // Form 尺寸
  ClientWidth := M + 360 + M;
  ClientHeight := Y + M;
  Position := poScreenCenter;
  BorderStyle := bsDialog;
end;

end.
