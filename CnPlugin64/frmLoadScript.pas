{************************************************************************
  frmLoadScript.pas
  Browse saved SQL scripts and load the selected one into the active
  editor window.
************************************************************************}
unit frmLoadScript;

{$mode objfpc}{$H+}

interface

uses
  Classes, SysUtils, Forms, Controls, Graphics, Dialogs, StdCtrls,
  Buttons, ComCtrls, CnScriptStore, PlugInIntf;

type
  TFrmLoadScript = class(TForm)
    lblFilter: TLabel;
    cbOnlyCurrentUser: TCheckBox;
    cbOnlyCurrentDb: TCheckBox;
    lvScripts: TListView;
    btnLoad: TBitBtn;
    btnDelete: TBitBtn;
    btnClose: TBitBtn;
    procedure FormCreate(Sender: TObject);
    procedure FormClose(Sender: TObject; var CloseAction: TCloseAction);
    procedure btnLoadClick(Sender: TObject);
    procedure btnDeleteClick(Sender: TObject);
    procedure cbOnlyCurrentUserChange(Sender: TObject);
  private
    FItems: TList;
    procedure RefreshList;
    procedure FreeItems;
  public
  end;

implementation

{$R *.lfm}

procedure TFrmLoadScript.FormCreate(Sender: TObject);
begin
  Font.Name := 'Tahoma';
  Font.Height := -11;
  cbOnlyCurrentUser.AutoSize := True;
  cbOnlyCurrentDb.AutoSize := True;
  lblFilter.AutoSize := True;

  Caption := 'CnPlugin64 - Load From SQLite';
  FItems := TList.Create;
  RefreshList;
end;

procedure TFrmLoadScript.FormClose(Sender: TObject; var CloseAction: TCloseAction);
begin
  FreeItems;
  FItems.Free;
end;

procedure TFrmLoadScript.FreeItems;
var
  i: Integer;
  P: ^TScriptRec;
begin
  for i := 0 to FItems.Count - 1 do
  begin
    P := FItems[i];
    if P <> nil then Dispose(P);
  end;
  FItems.Clear;
end;

procedure TFrmLoadScript.RefreshList;
var
  CurUser, CurDb: AnsiString;
  PUser, PPass, PDb: PChar;
  i: Integer;
  P: ^TScriptRec;
  Item: TListItem;
begin
  FreeItems;
  lvScripts.BeginUpdate;
  try
    lvScripts.Clear;
    CurUser := ''; CurDb := '';
    if Assigned(IDE_GetConnectionInfo) then
    begin
      PUser := nil; PPass := nil; PDb := nil;
      IDE_GetConnectionInfo(PUser, PPass, PDb);
      if PUser <> nil then CurUser := StrPas(PUser);
      if PDb   <> nil then CurDb   := StrPas(PDb);
    end;
    FItems := ListScripts(CurDb, CurUser, cbOnlyCurrentUser.Checked,
                          cbOnlyCurrentDb.Checked);
    for i := 0 to FItems.Count - 1 do
    begin
      P := FItems[i];
      Item := lvScripts.Items.Add;
      Item.Caption := IntToStr(P^.ID);
      Item.SubItems.Add(P^.Name);
      Item.SubItems.Add(P^.Comment);
      Item.SubItems.Add(P^.DbName);
      Item.SubItems.Add(P^.UserName);
      Item.SubItems.Add(P^.CreateTime);
    end;
  finally
    lvScripts.EndUpdate;
  end;
end;

procedure TFrmLoadScript.btnLoadClick(Sender: TObject);
var
  Item: TListItem;
  P: ^TScriptRec;
  Content: AnsiString;
begin
  if lvScripts.Selected = nil then Exit;
  Item := lvScripts.Selected;
  if Item.Index >= FItems.Count then Exit;
  P := FItems[Item.Index];
  if LoadScriptContent(P^.ID, Content) then
  begin
    if Assigned(IDE_SetText) then
      IDE_SetText(PChar(Content))
    else if Assigned(IDE_CreateWindow) then
      IDE_CreateWindow(3, PChar(Content), False);
  end;
  ModalResult := mrOk;
end;

procedure TFrmLoadScript.btnDeleteClick(Sender: TObject);
var
  Item: TListItem;
  P: ^TScriptRec;
begin
  if lvScripts.Selected = nil then Exit;
  Item := lvScripts.Selected;
  if Item.Index >= FItems.Count then Exit;
  P := FItems[Item.Index];
  if MessageDlg('Delete', 'Delete script "' + P^.Name + '"?',
                mtConfirmation, [mbYes, mbNo], 0) = mrYes then
  begin
    DeleteScript(P^.ID);
    RefreshList;
  end;
end;

procedure TFrmLoadScript.cbOnlyCurrentUserChange(Sender: TObject);
begin
  RefreshList;
end;

end.
