{************************************************************************
  SqliteDyn.pas
  Minimal dynamic loader for sqlite3.dll. Avoids depending on FPC's
  SQLite3 package so the project builds with just FPC + LCL.

  The 64-bit sqlite3.dll must ship alongside CnPlugin64.dll in the
  PlugIns\CnPlugin64\ directory. Download from https://www.sqlite.org/
  (look for "64-bit DLL (x64) for SQLite version XXXX").
************************************************************************}
unit SqliteDyn;

{$mode objfpc}{$H+}

interface

uses
  Classes, SysUtils, DynLibs;

type
  sqlite3_ptr = Pointer;
  sqlite3_stmt_ptr = Pointer;
  sqlite3_int64 = Int64;
  Psqlite3_ptr = ^sqlite3_ptr;
  Psqlite3_stmt_ptr = ^sqlite3_stmt_ptr;

const
  SQLITE_OK         = 0;
  SQLITE_ROW        = 100;
  SQLITE_DONE       = 101;

var
  sqlite3_open: function(filename: PChar; ppDb: Psqlite3_ptr): Integer; cdecl;
  sqlite3_close: function(db: sqlite3_ptr): Integer; cdecl;
  sqlite3_exec: function(db: sqlite3_ptr; sql: PChar;
                         callback: Pointer; arg: Pointer;
                         errmsg: PPChar): Integer; cdecl;
  sqlite3_prepare_v2: function(db: sqlite3_ptr; sql: PChar; nByte: Integer;
                               stmt: Psqlite3_stmt_ptr; pzTail: PPChar): Integer; cdecl;
  sqlite3_finalize: function(stmt: sqlite3_stmt_ptr): Integer; cdecl;
  sqlite3_step: function(stmt: sqlite3_stmt_ptr): Integer; cdecl;
  sqlite3_column_int: function(stmt: sqlite3_stmt_ptr; iCol: Integer): Integer; cdecl;
  sqlite3_column_text: function(stmt: sqlite3_stmt_ptr; iCol: Integer): PChar; cdecl;
  sqlite3_column_int64: function(stmt: sqlite3_stmt_ptr; iCol: Integer): sqlite3_int64; cdecl;
  sqlite3_last_insert_rowid: function(db: sqlite3_ptr): sqlite3_int64; cdecl;
  sqlite3_free: procedure(ptr: Pointer); cdecl;

{ Load sqlite3.dll. Returns True on success. The path is resolved by
  the OS loader: it searches the DLL directory first (the directory
  containing CnPlugin64.dll), then PATH. }
function LoadSqlite: Boolean;
procedure UnloadSqlite;

implementation

var
  GHandle: TLibHandle = 0;

function GetProc(const Name: AnsiString): Pointer;
begin
  Result := GetProcAddress(GHandle, Name);
end;

function LoadSqlite: Boolean;
begin
  Result := False;
  if GHandle <> 0 then
  begin
    Result := True;
    Exit;
  end;
  GHandle := LoadLibrary('sqlite3.dll');
  if GHandle = 0 then
    Exit;

  Pointer(sqlite3_open)               := GetProc('sqlite3_open');
  Pointer(sqlite3_close)              := GetProc('sqlite3_close');
  Pointer(sqlite3_exec)               := GetProc('sqlite3_exec');
  Pointer(sqlite3_prepare_v2)         := GetProc('sqlite3_prepare_v2');
  Pointer(sqlite3_finalize)           := GetProc('sqlite3_finalize');
  Pointer(sqlite3_step)               := GetProc('sqlite3_step');
  Pointer(sqlite3_column_int)         := GetProc('sqlite3_column_int');
  Pointer(sqlite3_column_text)        := GetProc('sqlite3_column_text');
  Pointer(sqlite3_column_int64)       := GetProc('sqlite3_column_int64');
  Pointer(sqlite3_last_insert_rowid)  := GetProc('sqlite3_last_insert_rowid');
  Pointer(sqlite3_free)               := GetProc('sqlite3_free');

  if not Assigned(sqlite3_open) or not Assigned(sqlite3_close) or
     not Assigned(sqlite3_exec) or not Assigned(sqlite3_prepare_v2) or
     not Assigned(sqlite3_step) or not Assigned(sqlite3_finalize) or
     not Assigned(sqlite3_column_text) or not Assigned(sqlite3_column_int) or
     not Assigned(sqlite3_last_insert_rowid) then
  begin
    UnloadSqlite;
    Exit;
  end;
  Result := True;
end;

procedure UnloadSqlite;
begin
  if GHandle <> 0 then
  begin
    FreeLibrary(GHandle);
    GHandle := 0;
  end;
  Pointer(sqlite3_open)              := nil;
  Pointer(sqlite3_close)             := nil;
  Pointer(sqlite3_exec)              := nil;
  Pointer(sqlite3_prepare_v2)        := nil;
  Pointer(sqlite3_finalize)          := nil;
  Pointer(sqlite3_step)              := nil;
  Pointer(sqlite3_column_int)        := nil;
  Pointer(sqlite3_column_text)       := nil;
  Pointer(sqlite3_column_int64)      := nil;
  Pointer(sqlite3_last_insert_rowid) := nil;
  Pointer(sqlite3_free)              := nil;
end;

end.
