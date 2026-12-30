{************************************************************************
  frmSaveScript.pas
  Save the current editor text as a script entry in the SQLite store.
************************************************************************}
unit frmSaveScript;

{$mode objfpc}{$H+}

interface

uses
  Classes, SysUtils, Forms, Controls, Graphics, Dialogs, StdCtrls,
  Buttons, CnScriptStore, PlugInIntf;

type
  TFrmSaveScript = class(TForm)
    lblName: TLabel;
    edName: TEdit;
    lblComment: TLabel;
    edComment: TEdit;
    lblDb: TLabel;
    edDbName: TEdit;
    lblUser: TLabel;
    edUserName: TEdit;
    lblType: TLabel;
    cbWindowType: TComboBox;
    btnSave: TBitBtn;
    btnCancel: TBitBtn;
    procedure FormCreate(Sender: TObject);
    procedure btnSaveClick(Sender: TObject);
  private
    FContent: AnsiString;
    procedure SetSaveAsMode(Value: Boolean);
  public
    property SaveAsMode: Boolean write SetSaveAsMode;
    procedure SetContent(const Value: AnsiString);
  end;

implementation

{$R *.lfm}

procedure TFrmSaveScript.SetContent(const Value: AnsiString);
begin
  FContent := Value;
end;

procedure TFrmSaveScript.SetSaveAsMode(Value: Boolean);
begin
  if Value then
    Caption := 'CnPlugin64 - Save As To SQLite'
  else
    Caption := 'CnPlugin64 - Save To SQLite';
end;

procedure TFrmSaveScript.FormCreate(Sender: TObject);
var
  PUser, PPass, PDb: PChar;
begin
  Font.Name := 'Tahoma';
  Font.Height := -11;
  lblName.AutoSize := True;
  lblComment.AutoSize := True;
  lblDb.AutoSize := True;
  lblUser.AutoSize := True;
  lblType.AutoSize := True;

  SaveAsMode := False;
  if Assigned(IDE_GetConnectionInfo) then
  begin
    PUser := nil; PPass := nil; PDb := nil;
    IDE_GetConnectionInfo(PUser, PPass, PDb);
    if PUser <> nil then edUserName.Text := StrPas(PUser);
    if PDb   <> nil then edDbName.Text   := StrPas(PDb);
  end;
  if Assigned(IDE_GetWindowType) then
    cbWindowType.ItemIndex := IDE_GetWindowType();
  if cbWindowType.ItemIndex < 0 then
    cbWindowType.ItemIndex := 0;
end;

procedure TFrmSaveScript.btnSaveClick(Sender: TObject);
var
  Rec: TScriptRec;
  NewID: Integer;
begin
  if Trim(edName.Text) = '' then
  begin
    ShowMessage('Name cannot be empty.');
    Exit;
  end;
  Rec.Name       := edName.Text;
  Rec.Comment    := edComment.Text;
  Rec.DbName     := edDbName.Text;
  Rec.UserName   := edUserName.Text;
  Rec.WindowType := cbWindowType.ItemIndex;
  Rec.Sequence   := 0;
  Rec.CreateTime := '';
  if SaveScript(Rec, FContent, NewID) then
  begin
    if Assigned(IDE_SetStatusMessage) then
      IDE_SetStatusMessage(PChar('CnPlugin64: script saved (ID=' + IntToStr(NewID) + ')'));
    ModalResult := mrOk;
  end
  else
    ShowMessage('Failed to save script.');
end;

end.
