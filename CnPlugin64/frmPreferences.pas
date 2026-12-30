{************************************************************************
  frmPreferences.pas
  Preferences dialog: enable/disable Shortcuts, edit shortcut templates,
  toggle Startup, key-char behavior. Backed by CnPrefs.pas.
************************************************************************}
unit frmPreferences;

{$mode objfpc}{$H+}

interface

uses
  Classes, SysUtils, Forms, Controls, Graphics, Dialogs, StdCtrls,
  Buttons, ComCtrls, Grids, CnPrefs;

type
  TFrmPreferences = class(TForm)
    cbStartup: TCheckBox;
    cbShortcuts: TCheckBox;
    cbKeyChar: TCheckBox;
    lblShortcuts: TLabel;
    sgShortcuts: TStringGrid;
    btnAdd: TBitBtn;
    btnDelete: TBitBtn;
    btnOK: TBitBtn;
    btnCancel: TBitBtn;
    btnApply: TBitBtn;
    procedure FormCreate(Sender: TObject);
    procedure btnAddClick(Sender: TObject);
    procedure btnDeleteClick(Sender: TObject);
    procedure btnApplyClick(Sender: TObject);
    procedure btnOKClick(Sender: TObject);
  private
    FShortcuts: TStringList;
    edStartupFile: TEdit;
    cbStartupExecute: TCheckBox;
    btnBrowseStartup: TButton;
    cbTriggerKey: TComboBox;
    cbLanguage: TComboBox;
    Pages: TPageControl;
    StartupPage, ShortcutsPage: TTabSheet;
    procedure BrowseStartupClick(Sender: TObject);
    procedure ApplyLanguage;
    procedure FormResize(Sender: TObject);
    procedure LoadShortcutsToGrid;
    procedure SaveGridToShortcuts;
    procedure Persist;
  public
  end;

procedure ShowPreferences;

implementation

uses CnShortcuts, PlugInIntf;

{$R *.lfm}

function MinInt(A, B: Integer): Integer; inline;
begin
  if A < B then Result := A else Result := B;
end;

function MaxIntValue(A, B: Integer): Integer; inline;
begin
  if A > B then Result := A else Result := B;
end;

function Scale96(Value, PPI: Integer): Integer; inline;
begin
  Result := (Value * PPI + 48) div 96;
end;

procedure ShowPreferences;
var
  Frm: TFrmPreferences;
begin
  Frm := TFrmPreferences.Create(nil);
  try
    Frm.ShowModal;
  finally
    Frm.Free;
  end;
end;

procedure TFrmPreferences.FormCreate(Sender: TObject);
var
  M, Gap, BtnW, BtnH, MaxW, MaxH, DpiScale: Integer;
  Y: Integer;
begin
  { 强制统一字体和 AutoSize。 }
  Font.Name := 'Tahoma';
  Font.Height := -16;
  Scaled := False;
  cbStartup.AutoSize := True;
  cbShortcuts.AutoSize := True;
  cbKeyChar.AutoSize := True;
  lblShortcuts.AutoSize := True;

  Caption := 'CnPlugin64 Preferences';
  cbStartup.Checked   := GStartupEnabled;
  cbShortcuts.Checked := GShortcutsEnabled;
  cbKeyChar.Checked   := GKeyCharEnabled;
  FShortcuts := LoadShortcutList;
  LoadShortcutsToGrid;

  { Startup SQL configuration compatible with the original ini keys. }
  lblShortcuts.Caption := 'Startup SQL file (optional):';
  lblShortcuts.Top := 76;
  edStartupFile := TEdit.Create(Self);
  edStartupFile.Parent := Self;
  edStartupFile.SetBounds(12, 96, 540, 26);
  edStartupFile.Text := GStartupFile;
  btnBrowseStartup := TButton.Create(Self);
  btnBrowseStartup.Parent := Self;
  btnBrowseStartup.SetBounds(560, 96, 90, 26);
  btnBrowseStartup.Caption := 'Browse...';
  btnBrowseStartup.OnClick := @BrowseStartupClick;
  cbStartupExecute := TCheckBox.Create(Self);
  cbStartupExecute.Parent := Self;
  cbStartupExecute.SetBounds(12, 128, 400, 24);
  cbStartupExecute.Caption := 'Execute the SQL file at startup';
  cbStartupExecute.Checked := GStartupExecute;
  cbTriggerKey := TComboBox.Create(Self);
  cbTriggerKey.Parent := Self;
  cbTriggerKey.SetBounds(430, 128, 150, 26);
  cbTriggerKey.Style := csDropDownList;
  cbTriggerKey.Items.Add('SPACE');
  cbTriggerKey.Items.Add('TAB');
  cbTriggerKey.ItemIndex := GShortcutTrigger;
  if cbTriggerKey.ItemIndex < 0 then cbTriggerKey.ItemIndex := 0;
  cbLanguage := TComboBox.Create(Self);
  cbLanguage.Parent := Self;
  cbLanguage.Style := csDropDownList;
  cbLanguage.Items.Add('简体中文');
  cbLanguage.Items.Add('English');
  cbLanguage.ItemIndex := GLanguage;
  if cbLanguage.ItemIndex < 0 then cbLanguage.ItemIndex := 0;
  lblShortcuts.Caption := 'Shortcut templates (trigger = expansion):';
  lblShortcuts.Top := 164;
  sgShortcuts.Top := 188;

  { === 完整布局 === }
  { Runtime-assigned coordinates do not participate in LCL's form
    resource scaling. Scale these logical 96-DPI values explicitly. }
  DpiScale := Screen.PixelsPerInch;
  if DpiScale < 96 then DpiScale := 96;
  M := Scale96(12, DpiScale);
  Gap := Scale96(8, DpiScale);
  BtnW := Scale96(84, DpiScale);
  BtnH := Scale96(28, DpiScale);

  // Form 内容区宽度
  MaxW := Screen.WorkAreaWidth;
  MaxH := Screen.WorkAreaHeight;
  ClientWidth := MinInt(Scale96(820, DpiScale), MaxW - 2 * M);

  // Stack options vertically so they remain visible at normal DPI.
  Y := M;
  cbStartup.Left := M;
  cbStartup.Top := Y;
  cbStartup.Width := ClientWidth - 2 * M;
  Inc(Y, cbStartup.Height + Scale96(4, DpiScale));
  cbShortcuts.Left := M;
  cbShortcuts.Top := Y;
  cbShortcuts.Width := ClientWidth - 2 * M;
  Inc(Y, cbShortcuts.Height + Scale96(4, DpiScale));
  cbKeyChar.Left := M;
  cbKeyChar.Top := Y;
  cbKeyChar.Width := ClientWidth - 2 * M;
  Inc(Y, cbKeyChar.Height + Gap);

  // Row 2: lblShortcuts 标签
  lblShortcuts.Left := M;
  lblShortcuts.Top := Y;
  Inc(Y, lblShortcuts.Height + Gap);

  // Row 3: sgShortcuts 表格
  sgShortcuts.Left := M;
  sgShortcuts.Top := Y;
  sgShortcuts.Width := ClientWidth - M - M;
  sgShortcuts.Height := MinInt(Scale96(360, DpiScale), MaxIntValue(Scale96(160, DpiScale), MaxH - Scale96(260, DpiScale)));
  // LCL TStringGrid 用 ColWidths[] 数组（不是 Delphi 的 Columns 集合）
  sgShortcuts.ColWidths[0] := Scale96(100, DpiScale);
  sgShortcuts.ColWidths[1] := sgShortcuts.ClientWidth - sgShortcuts.ColWidths[0] - Scale96(20, DpiScale);
  Inc(Y, sgShortcuts.Height + Gap);

  // Row 4: Add / Delete 按钮（表格下方左）
  btnAdd.Left := M;
  btnAdd.Top := Y;
  btnAdd.Width := BtnW;
  btnAdd.Height := BtnH;

  btnDelete.Left := M + BtnW + Gap;
  btnDelete.Top := Y;
  btnDelete.Width := BtnW;
  btnDelete.Height := BtnH;

  // Row 4 (对齐): OK / Apply / Cancel 在底部右
  // Apply 在中间
  btnApply.Left := ClientWidth - M - BtnW;
  btnApply.Top := Y;
  btnApply.Width := BtnW;
  btnApply.Height := BtnH;

  btnOK.Left := btnApply.Left - Gap - BtnW;
  btnOK.Top := Y;
  btnOK.Width := BtnW;
  btnOK.Height := BtnH;

  btnCancel.Left := btnOK.Left - Gap - BtnW;
  btnCancel.Top := Y;
  btnCancel.Width := BtnW;
  btnCancel.Height := BtnH;

  Inc(Y, BtnH + M);

  ClientHeight := MinInt(Y, MaxH - 60);
  Constraints.MinWidth := MinInt(Scale96(520, DpiScale), MaxW - 2 * M);
  Constraints.MinHeight := MinInt(Scale96(360, DpiScale), MaxH - 2 * M);
  Constraints.MaxWidth := MaxW;
  Constraints.MaxHeight := MaxH;
  Position := poScreenCenter;
  BorderStyle := bsSizeable;
  sgShortcuts.Anchors := [akLeft, akTop, akRight, akBottom];
  btnAdd.Anchors := [akLeft, akBottom];
  btnDelete.Anchors := [akLeft, akBottom];
  btnOK.Anchors := [akRight, akBottom];
  btnCancel.Anchors := [akRight, akBottom];
  btnApply.Anchors := [akRight, akBottom];
  btnAdd.Top := ClientHeight - M - BtnH;
  btnDelete.Top := btnAdd.Top;
  btnApply.Top := btnAdd.Top;
  btnOK.Top := btnAdd.Top;
  btnCancel.Top := btnAdd.Top;
  sgShortcuts.Height := btnAdd.Top - Gap - sgShortcuts.Top;
  sgShortcuts.ColWidths[1] := sgShortcuts.ClientWidth - sgShortcuts.ColWidths[0] - 24;
  sgShortcuts.Options := sgShortcuts.Options + [goColSizing, goEditing, goTabs];
  { Match the original two-page Preferences workflow. }
  Pages := TPageControl.Create(Self);
  Pages.Parent := Self;
  Pages.SetBounds(M, M, ClientWidth - 2 * M, ClientHeight - 3 * M - BtnH);
  Pages.Anchors := [akLeft, akTop, akRight, akBottom];
  StartupPage := TTabSheet.Create(Pages);
  StartupPage.PageControl := Pages;
  StartupPage.Caption := 'Startup';
  ShortcutsPage := TTabSheet.Create(Pages);
  ShortcutsPage.PageControl := Pages;
  ShortcutsPage.Caption := 'Shortcuts';
  cbStartup.Parent := StartupPage;
  edStartupFile.Parent := StartupPage;
  btnBrowseStartup.Parent := StartupPage;
  cbStartupExecute.Parent := StartupPage;
  cbShortcuts.Parent := ShortcutsPage;
  cbKeyChar.Parent := ShortcutsPage;
  cbTriggerKey.Parent := ShortcutsPage;
  lblShortcuts.Parent := ShortcutsPage;
  sgShortcuts.Parent := ShortcutsPage;
  btnAdd.Parent := ShortcutsPage;
  btnDelete.Parent := ShortcutsPage;
  cbStartup.SetBounds(M, M, 400, 28);
  edStartupFile.SetBounds(M, M + 42, Pages.ClientWidth - 2 * M - 100, 28);
  btnBrowseStartup.SetBounds(Pages.ClientWidth - M - 90, M + 42, 90, 28);
  cbStartupExecute.SetBounds(M, M + 82, Pages.ClientWidth - 2 * M, 28);
  cbShortcuts.SetBounds(M, M, 300, 28);
  cbKeyChar.SetBounds(M, M + 32, 300, 28);
  cbTriggerKey.SetBounds(Pages.ClientWidth - 170, M, 150, 28);
  lblShortcuts.SetBounds(M, M + 64, Pages.ClientWidth - 2 * M, 22);
  sgShortcuts.SetBounds(M, M + 90, Pages.ClientWidth - 2 * M, Pages.ClientHeight - 150);
  btnAdd.SetBounds(M, Pages.ClientHeight - 48, BtnW, BtnH);
  btnDelete.SetBounds(M + BtnW + Gap, Pages.ClientHeight - 48, BtnW, BtnH);
  btnAdd.Anchors := [akLeft, akBottom];
  btnDelete.Anchors := [akLeft, akBottom];
  sgShortcuts.Anchors := [akLeft, akTop, akRight, akBottom];
  btnApply.Parent := Self;
  btnOK.Parent := Self;
  btnCancel.Parent := Self;
  cbLanguage.Parent := Self;
  cbLanguage.SetBounds(M, ClientHeight - M - BtnH, 150, BtnH);
  btnCancel.SetBounds(ClientWidth - M - BtnW, ClientHeight - M - BtnH, BtnW, BtnH);
  btnOK.SetBounds(btnCancel.Left - Gap - BtnW, btnCancel.Top, BtnW, BtnH);
  btnApply.SetBounds(btnOK.Left - Gap - BtnW, btnOK.Top, BtnW, BtnH);
  btnCancel.Visible := True;
  btnOK.Visible := True;
  btnApply.Visible := True;
  Pages.SendToBack;
  cbLanguage.BringToFront;
  btnApply.BringToFront;
  btnOK.BringToFront;
  btnCancel.BringToFront;
  btnAdd.Visible := True;
  btnDelete.Visible := True;
  ApplyLanguage;
  OnResize := @FormResize;
  FormResize(Self);
end;

procedure TFrmPreferences.BrowseStartupClick(Sender: TObject);
var
  D: TOpenDialog;
begin
  D := TOpenDialog.Create(Self);
  try
    D.Filter := 'SQL files (*.sql;*.pls)|*.sql;*.pls|All files (*.*)|*.*';
    D.FileName := edStartupFile.Text;
    if D.Execute then edStartupFile.Text := D.FileName;
  finally D.Free; end;
end;

procedure TFrmPreferences.ApplyLanguage;
begin
  if GLanguage = 0 then
  begin
    Caption := 'CnPlugin 配置';
    StartupPage.Caption := '启动';
    ShortcutsPage.Caption := '快捷键';
    cbStartup.Caption := '启用启动时打开 SQL 文件';
    cbStartupExecute.Caption := '启动后执行 SQL 文件';
    btnBrowseStartup.Caption := '浏览...';
    cbShortcuts.Caption := '启用快捷模板';
    cbKeyChar.Caption := '启用按键触发';
    lblShortcuts.Caption := '快捷模板（触发词 = 展开内容）：';
    btnAdd.Caption := '添加';
    btnDelete.Caption := '删除';
    btnApply.Caption := '应用';
    btnOK.Caption := '确定';
    btnCancel.Caption := '取消';
  end
  else
  begin
    Caption := 'CnPlugin Preferences';
    StartupPage.Caption := 'Startup';
    ShortcutsPage.Caption := 'Shortcuts';
    cbStartup.Caption := 'Enable startup SQL file';
    cbStartupExecute.Caption := 'Execute SQL file at startup';
    btnBrowseStartup.Caption := 'Browse...';
    cbShortcuts.Caption := 'Enable shortcut templates';
    cbKeyChar.Caption := 'Enable key trigger';
    lblShortcuts.Caption := 'Shortcut templates (trigger = expansion):';
    btnAdd.Caption := 'Add';
    btnDelete.Caption := 'Delete';
    btnApply.Caption := 'Apply';
    btnOK.Caption := 'OK';
    btnCancel.Caption := 'Cancel';
  end;
end;

procedure TFrmPreferences.FormResize(Sender: TObject);
var
  ButtonTop, M, Gap, DpiScale: Integer;
begin
  { LCL/Windows DPI scaling can resize the form after OnCreate. Recompute
    child geometry from the final client bounds instead of relying on the
    designer's unscaled coordinates. }
  if not Assigned(sgShortcuts) then Exit;
  DpiScale := Screen.PixelsPerInch;
  if DpiScale < 96 then DpiScale := 96;
  M := Scale96(12, DpiScale);
  Gap := Scale96(8, DpiScale);
  if not Assigned(Pages) or not Assigned(ShortcutsPage) then Exit;
  cbLanguage.SetBounds(M, ClientHeight - M - btnApply.Height, 150, btnApply.Height);
  btnCancel.SetBounds(ClientWidth - M - btnCancel.Width,
    ClientHeight - M - btnCancel.Height, btnCancel.Width, btnCancel.Height);
  btnOK.SetBounds(btnCancel.Left - Gap - btnOK.Width,
    btnCancel.Top, btnOK.Width, btnOK.Height);
  btnApply.SetBounds(btnOK.Left - Gap - btnApply.Width,
    btnOK.Top, btnApply.Width, btnApply.Height);
  Pages.SetBounds(M, M, ClientWidth - 2 * M,
    ClientHeight - 3 * M - btnApply.Height);
  cbLanguage.BringToFront;
  btnApply.BringToFront;
  btnOK.BringToFront;
  btnCancel.BringToFront;
  ButtonTop := ShortcutsPage.ClientHeight - M - btnAdd.Height;
  sgShortcuts.Width := ShortcutsPage.ClientWidth - 2 * M;
  sgShortcuts.Height := ButtonTop - Gap - sgShortcuts.Top;
  if sgShortcuts.ColCount >= 2 then
    sgShortcuts.ColWidths[1] := sgShortcuts.ClientWidth - sgShortcuts.ColWidths[0] - Scale96(24, DpiScale);
  btnAdd.Top := ButtonTop;
  btnDelete.Top := ButtonTop;
  btnApply.Top := ButtonTop;
  btnOK.Top := ButtonTop;
  btnCancel.Top := ButtonTop;
  btnApply.Left := ClientWidth - M - btnApply.Width;
  btnOK.Left := btnApply.Left - Gap - btnOK.Width;
  btnCancel.Left := btnOK.Left - Gap - btnCancel.Width;
end;

procedure TFrmPreferences.LoadShortcutsToGrid;
var
  i: Integer;
begin
  sgShortcuts.RowCount := FShortcuts.Count + 1;
  sgShortcuts.ColCount := 2;
  sgShortcuts.Cells[0, 0] := 'Trigger';
  sgShortcuts.Cells[1, 0] := 'Template';
  for i := 0 to FShortcuts.Count - 1 do
  begin
    sgShortcuts.Cells[0, i + 1] := FShortcuts.Names[i];
    sgShortcuts.Cells[1, i + 1] := FShortcuts.ValueFromIndex[i];
  end;
  if sgShortcuts.RowCount = 1 then
    sgShortcuts.RowCount := 2;
end;

procedure TFrmPreferences.SaveGridToShortcuts;
var
  i: Integer;
  Key, Val: AnsiString;
begin
  FShortcuts.Clear;
  for i := 1 to sgShortcuts.RowCount - 1 do
  begin
    Key := Trim(sgShortcuts.Cells[0, i]);
    Val := sgShortcuts.Cells[1, i];
    if (Key <> '') and (Val <> '') then
      FShortcuts.Add(Key + '=' + Val);
  end;
end;

procedure TFrmPreferences.Persist;
begin
  SaveGridToShortcuts;
  GStartupEnabled   := cbStartup.Checked;
  GShortcutsEnabled := cbShortcuts.Checked;
  GKeyCharEnabled   := cbKeyChar.Checked;
  GStartupFile := edStartupFile.Text;
  GStartupExecute := cbStartupExecute.Checked;
  GShortcutTrigger := cbTriggerKey.ItemIndex;
  GLanguage := cbLanguage.ItemIndex;
  ApplyLanguage;
  SaveConfig;
  SaveShortcutList(FShortcuts);
  if GShortcutsEnabled then CnShortcuts.InstallEditorHook
  else CnShortcuts.RemoveEditorHook;
  if Assigned(IDE_RefreshMenus) then IDE_RefreshMenus(GPlugInID);
end;

procedure TFrmPreferences.btnAddClick(Sender: TObject);
begin
  sgShortcuts.RowCount := sgShortcuts.RowCount + 1;
  sgShortcuts.Row := sgShortcuts.RowCount - 1;
end;

procedure TFrmPreferences.btnDeleteClick(Sender: TObject);
var
  r: Integer;
begin
  r := sgShortcuts.Row;
  if r < 1 then Exit;
  if sgShortcuts.RowCount = 2 then
  begin
    sgShortcuts.Cells[0, 1] := '';
    sgShortcuts.Cells[1, 1] := '';
  end
  else
    sgShortcuts.DeleteRow(r);
end;

procedure TFrmPreferences.btnApplyClick(Sender: TObject);
begin
  Persist;
end;

procedure TFrmPreferences.btnOKClick(Sender: TObject);
begin
  Persist;
  ModalResult := mrOk;
end;

end.
