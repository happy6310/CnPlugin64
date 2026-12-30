{************************************************************************
  CnScriptStore.pas
  SQLite-backed script library replacing the original Access .mdb file.

  Uses SqliteDyn (our own minimal dynamic loader) so the project has no
  compile-time dependency on FPC's SQLite3 package. The 64-bit sqlite3.dll
  must ship alongside CnPlugin64.dll in the PlugIns\CnPlugin64\ directory.

  Database file: <PlugIns>\CnPlugin64\CnPlugin64.db
  Schema:
    CREATE TABLE IF NOT EXISTS Script (
        ID         INTEGER PRIMARY KEY AUTOINCREMENT,
        Name       TEXT NOT NULL,
        Content    TEXT,
        Comment    TEXT,
        DbName     TEXT,
        UserName   TEXT,
        WindowType INTEGER DEFAULT 0,
        CreateTime TEXT,
        Sequence   INTEGER DEFAULT 0
    );
************************************************************************}
unit CnScriptStore;

{$mode objfpc}{$H+}

interface

uses
  Classes, SysUtils;

type
  TScriptRec = record
    ID: Integer;
    Name: AnsiString;
    Comment: AnsiString;
    DbName: AnsiString;
    UserName: AnsiString;
    WindowType: Integer;
    CreateTime: AnsiString;
    Sequence: Integer;
  end;

{ Initialize the SQLite database (create file + schema if needed). }
function InitScriptStore: Boolean;

{ Returns a list of TScriptRec (as TObject). Caller frees the items and
  the list. }
function ListScripts(const FilterDb, FilterUser: AnsiString;
                     OnlyCurrentUser, OnlyCurrentDb: Boolean): TList;

function LoadScriptContent(ID: Integer; out Content: AnsiString): Boolean;
function SaveScript(const Rec: TScriptRec; const Content: AnsiString;
                    out NewID: Integer): Boolean;
function DeleteScript(ID: Integer): Boolean;

{ UI entry points called from CnPluginMain.OnMenuClick. }
procedure ShowLoadScriptDialog;
procedure DoSaveCurrentScript(SaveAs: Boolean);

implementation

uses
  SqliteDyn, PlugInIntf, CnPrefs, frmLoadScript, frmSaveScript, Forms, Controls, Windows;

var
  GDBPath: AnsiString = '';
  GDB: sqlite3_ptr = nil;

function DllPath: AnsiString;
var
  Buf: array[0..MAX_PATH] of Char;
  Len: Integer;
begin
  Len := GetModuleFileNameA(hInstance, @Buf[0], MAX_PATH);
  if Len > 0 then
    Result := ExtractFilePath(AnsiString(Buf))
  else
    Result := '';
end;

function DBPath: AnsiString;
var
  Root: AnsiString;
begin
  if GDBPath <> '' then Exit(GDBPath);
  if Assigned(SYS_RootDir) then
  begin
    Root := StrPas(SYS_RootDir());
    Root := IncludeTrailingPathDelimiter(Root) + 'PlugIns\CnPlugin64\';
  end
  else
    Root := IncludeTrailingPathDelimiter(DllPath);
  ForceDirectories(Root);
  GDBPath := Root + 'CnPlugin64.db';
  Result := GDBPath;
end;

function InitScriptStore: Boolean;
const
  DDL: AnsiString =
    'CREATE TABLE IF NOT EXISTS Script (' +
    '  ID INTEGER PRIMARY KEY AUTOINCREMENT,' +
    '  Name TEXT NOT NULL,' +
    '  Content TEXT,' +
    '  Comment TEXT,' +
    '  DbName TEXT,' +
    '  UserName TEXT,' +
    '  WindowType INTEGER DEFAULT 0,' +
    '  CreateTime TEXT,' +
    '  Sequence INTEGER DEFAULT 0' +
    ')';
var
  ErrMsg: PChar;
begin
  Result := False;
  if GDB = nil then
  begin
    if not LoadSqlite then Exit;
    if sqlite3_open(PChar(DBPath), @GDB) <> SQLITE_OK then
    begin
      GDB := nil;
      Exit;
    end;
  end;
  ErrMsg := nil;
  if sqlite3_exec(GDB, PChar(DDL), nil, nil, @ErrMsg) <> SQLITE_OK then
  begin
    if ErrMsg <> nil then sqlite3_free(ErrMsg);
    Exit;
  end;
  Result := True;
end;

procedure EnsureDB;
begin
  if GDB = nil then InitScriptStore;
end;

function ListScripts(const FilterDb, FilterUser: AnsiString;
                     OnlyCurrentUser, OnlyCurrentDb: Boolean): TList;
var
  SQL: AnsiString;
  Stmt: sqlite3_stmt_ptr;
  Where: AnsiString;
  Rec: ^TScriptRec;
begin
  Result := TList.Create;
  EnsureDB;
  if GDB = nil then Exit;
  Where := '';
  if OnlyCurrentUser and (FilterUser <> '') then
    Where := 'WHERE UserName = ' + QuotedStr(FilterUser);
  if OnlyCurrentDb and (FilterDb <> '') then
  begin
    if Where <> '' then
      Where := Where + ' AND DbName = ' + QuotedStr(FilterDb)
    else
      Where := 'WHERE DbName = ' + QuotedStr(FilterDb);
  end;
  SQL := 'SELECT ID, Name, Comment, DbName, UserName, WindowType, ' +
         'CreateTime, Sequence FROM Script ' + Where +
         ' ORDER BY Sequence, Name';
  if sqlite3_prepare_v2(GDB, PChar(SQL), -1, @Stmt, nil) <> SQLITE_OK then
    Exit;
  try
    while sqlite3_step(Stmt) = SQLITE_ROW do
    begin
      New(Rec);
      Rec^.ID         := sqlite3_column_int(Stmt, 0);
      Rec^.Name       := StrPas(sqlite3_column_text(Stmt, 1));
      Rec^.Comment    := StrPas(sqlite3_column_text(Stmt, 2));
      Rec^.DbName     := StrPas(sqlite3_column_text(Stmt, 3));
      Rec^.UserName   := StrPas(sqlite3_column_text(Stmt, 4));
      Rec^.WindowType := sqlite3_column_int(Stmt, 5);
      Rec^.CreateTime := StrPas(sqlite3_column_text(Stmt, 6));
      Rec^.Sequence   := sqlite3_column_int(Stmt, 7);
      Result.Add(Rec);
    end;
  finally
    sqlite3_finalize(Stmt);
  end;
end;

function LoadScriptContent(ID: Integer; out Content: AnsiString): Boolean;
var
  Stmt: sqlite3_stmt_ptr;
  SQL: AnsiString;
begin
  Result := False;
  Content := '';
  EnsureDB;
  if GDB = nil then Exit;
  SQL := 'SELECT Content FROM Script WHERE ID = ' + IntToStr(ID);
  if sqlite3_prepare_v2(GDB, PChar(SQL), -1, @Stmt, nil) <> SQLITE_OK then
    Exit;
  try
    if sqlite3_step(Stmt) = SQLITE_ROW then
    begin
      Content := StrPas(sqlite3_column_text(Stmt, 0));
      Result := True;
    end;
  finally
    sqlite3_finalize(Stmt);
  end;
end;

function SaveScript(const Rec: TScriptRec; const Content: AnsiString;
                    out NewID: Integer): Boolean;
var
  SQL: AnsiString;
  ErrMsg: PChar;
begin
  Result := False;
  NewID := 0;
  EnsureDB;
  if GDB = nil then Exit;
  SQL := 'INSERT INTO Script (Name, Content, Comment, DbName, UserName, ' +
         'WindowType, CreateTime, Sequence) VALUES (' +
         QuotedStr(Rec.Name) + ', ' + QuotedStr(Content) + ', ' +
         QuotedStr(Rec.Comment) + ', ' + QuotedStr(Rec.DbName) + ', ' +
         QuotedStr(Rec.UserName) + ', ' + IntToStr(Rec.WindowType) + ', ' +
         QuotedStr(FormatDateTime('yyyy-mm-dd hh:nn:ss', Now)) + ', ' +
         IntToStr(Rec.Sequence) + ')';
  ErrMsg := nil;
  if sqlite3_exec(GDB, PChar(SQL), nil, nil, @ErrMsg) <> SQLITE_OK then
  begin
    if ErrMsg <> nil then sqlite3_free(ErrMsg);
    Exit;
  end;
  NewID := Integer(sqlite3_last_insert_rowid(GDB));
  Result := True;
end;

function DeleteScript(ID: Integer): Boolean;
var
  SQL: AnsiString;
  ErrMsg: PChar;
begin
  Result := False;
  EnsureDB;
  if GDB = nil then Exit;
  SQL := 'DELETE FROM Script WHERE ID = ' + IntToStr(ID);
  ErrMsg := nil;
  if sqlite3_exec(GDB, PChar(SQL), nil, nil, @ErrMsg) <> SQLITE_OK then
  begin
    if ErrMsg <> nil then sqlite3_free(ErrMsg);
    Exit;
  end;
  Result := True;
end;

{ ---------------- UI entry points ---------------- }

procedure ShowLoadScriptDialog;
var
  Frm: TFrmLoadScript;
begin
  EnsureDB;
  Frm := TFrmLoadScript.Create(nil);
  try
    Frm.ShowModal;
  finally
    Frm.Free;
  end;
end;

procedure DoSaveCurrentScript(SaveAs: Boolean);
var
  Frm: TFrmSaveScript;
  Text: AnsiString;
  PText: PChar;
begin
  EnsureDB;
  if not Assigned(IDE_GetText) then Exit;
  PText := IDE_GetText();
  if PText = nil then Exit;
  Text := StrPas(PText);

  Frm := TFrmSaveScript.Create(nil);
  try
    Frm.SetContent(Text);
    Frm.SaveAsMode := SaveAs;
    if Frm.ShowModal = mrOk then
    begin
      { Saving happens inside the form via SaveScript. }
    end;
  finally
    Frm.Free;
  end;
end;

finalization
  if GDB <> nil then
    sqlite3_close(GDB);
  UnloadSqlite;
end.
