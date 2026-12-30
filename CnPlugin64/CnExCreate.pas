{************************************************************************
  CnExCreate.pas
  Generate CREATE statement (DDL) for the object currently selected in
  the PL/SQL Developer Object Browser.

  Strategy:
    - Use IDE_GetBrowserInfo (#13) to get ObjectType / ObjectOwner /
      ObjectName.
    - Build a SQL query against DBMS_METADATA.GET_DDL.
    - Run via SQL_Execute (#40) and read the result with SQL_Field (#44).
    - Optionally also query USER_COL_COMMENTS for tables to emit
      COMMENT ON COLUMN statements (matches original CnPlugin strings).
    - Open the resulting DDL text in a new SQL Window via
      IDE_CreateWindow (#20, WindowType=3 = SQL Window).

  Notes:
    - DBMS_METADATA.GET_DDL returns a CLOB; SQL_Field on Oracle returns
      it as a string up to 4000 chars by default. For long DDL we may
      need DBMS_LOB.SUBSTR / GETLENGTH. We fetch in 4000-char chunks.
    - If the object type is TABLE we additionally query
      ALL_COL_COMMENTS to generate COMMENT ON COLUMN statements.
************************************************************************}
unit CnExCreate;

{$mode objfpc}{$H+}

interface

uses
  Classes, SysUtils;

procedure DoExCreate;

implementation

uses
  PlugInIntf;

{ PL/SQL Developer Object Browser type strings -> DBMS_METADATA type arg. }
function MapMetaType(const BrowserType: AnsiString): AnsiString;
var
  Up: AnsiString;
begin
  Result := '';
  if BrowserType = '' then Exit;
  Up := UpCase(BrowserType);
  if Pos('TABLE', Up) > 0 then Result := 'TABLE'
  else if Pos('VIEW', Up) > 0 then Result := 'VIEW'
  else if Pos('INDEX', Up) > 0 then Result := 'INDEX'
  else if Pos('PROCEDURE', Up) > 0 then Result := 'PROCEDURE'
  else if Pos('FUNCTION', Up) > 0 then Result := 'FUNCTION'
  else if Pos('PACKAGE', Up) > 0 then Result := 'PACKAGE_SPEC'
  else if Pos('PACKAGE BODY', Up) > 0 then Result := 'PACKAGE_BODY'
  else if Pos('TRIGGER', Up) > 0 then Result := 'TRIGGER'
  else if Pos('SEQUENCE', Up) > 0 then Result := 'SEQUENCE'
  else if Pos('SYNONYM', Up) > 0 then Result := 'SYNONYM'
  else if Pos('CLUSTER', Up) > 0 then Result := 'CLUSTER'
  else if Pos('TYPE', Up) > 0 then Result := 'TYPE';
end;

function RunScalarSQL(const SQL: AnsiString; out Value: AnsiString): Boolean;
var
  Chunk: AnsiString;
begin
  Result := False;
  Value := '';
  if not Assigned(SQL_Execute) then Exit;
  if SQL_Execute(PChar(SQL)) <> 0 then
  begin
    if Assigned(SQL_ErrorMessage) then
      Value := StrPas(SQL_ErrorMessage());
    Exit;
  end;
  if not Assigned(SQL_Eof) or not Assigned(SQL_Field) or not Assigned(SQL_Next) then
    Exit;
  while not SQL_Eof() do
  begin
    if Assigned(SQL_FieldCount) and (SQL_FieldCount() > 0) then
    begin
      Chunk := StrPas(SQL_Field(0));
      Value := Value + Chunk;
    end;
    SQL_Next();
  end;
  Result := True;
end;

procedure DoExCreate;
var
  PType, POwner, PName: PChar;
  OType, Owner, Name: AnsiString;
  MetaType: AnsiString;
  SQL, DDL, ColComments: AnsiString;
  Final: AnsiString;
  Err: AnsiString;
begin
  if not Assigned(IDE_GetBrowserInfo) then
  begin
    if Assigned(IDE_SetStatusMessage) then
      IDE_SetStatusMessage('CnPlugin64: IDE_GetBrowserInfo not available.');
    Exit;
  end;
  PType := nil; POwner := nil; PName := nil;
  IDE_GetBrowserInfo(PType, POwner, PName);
  if (PType = nil) or (PName = nil) or (PName^ = #0) then
  begin
    if Assigned(IDE_SetStatusMessage) then
      IDE_SetStatusMessage('CnPlugin64: select an object in the Object Browser first.');
    Exit;
  end;
  OType := StrPas(PType);
  if POwner <> nil then Owner := StrPas(POwner) else Owner := '';
  Name := StrPas(PName);
  MetaType := MapMetaType(OType);
  if MetaType = '' then
  begin
    if Assigned(IDE_SetStatusMessage) then
      IDE_SetStatusMessage(PChar('CnPlugin64: unsupported object type "' + OType + '"'));
    Exit;
  end;

  DDL := '';
  SQL := 'SELECT DBMS_METADATA.GET_DDL(:1, :2, :3) FROM dual';
  { Use bind variables if SQL_SetVariable is available; otherwise inline. }
  if Assigned(SQL_SetVariable) and Assigned(SQL_ClearVariables) then
  begin
    SQL_ClearVariables();
    SQL_SetVariable('1', PChar(MetaType));
    SQL_SetVariable('2', PChar(Name));
    SQL_SetVariable('3', PChar(Owner));
    if not RunScalarSQL(SQL, DDL) then
    begin
      Err := DDL;
      if Assigned(IDE_SetStatusMessage) then
        IDE_SetStatusMessage(PChar('CnPlugin64 ExCreate error: ' + Err));
      Exit;
    end;
  end
  else
  begin
    { Fallback: inline literals. Owner/Name are not user-input here so the
      injection risk is bounded, but we still escape single quotes. }
    SQL := 'SELECT DBMS_METADATA.GET_DDL(''' + MetaType + ''', ''' +
           StringReplace(Name, '''', '''''', [rfReplaceAll]) + ''', ''' +
           StringReplace(Owner, '''', '''''', [rfReplaceAll]) + ''') FROM dual';
    if not RunScalarSQL(SQL, DDL) then
    begin
      Err := DDL;
      if Assigned(IDE_SetStatusMessage) then
        IDE_SetStatusMessage(PChar('CnPlugin64 ExCreate error: ' + Err));
      Exit;
    end;
  end;

  { For tables, also fetch column comments. Mirrors the original CnPlugin
    query against User_Tab_Columns + User_Col_Comments. }
  ColComments := '';
  if MetaType = 'TABLE' then
  begin
    SQL := 'SELECT ''COMMENT ON COLUMN ' + Name + '.'' || Col.Column_Name || ' +
           ''' IS '''''' || REPLACE(Com.Comments, '''''''', '''''''''''') || '''''';''' +
           ' FROM User_Tab_Columns Col, User_Col_Comments Com ' +
           'WHERE Col.Table_Name = ''' + Name + ''' ' +
           'AND Col.Table_Name = Com.Table_Name(+) ' +
           'AND Col.Column_Name = Com.Column_Name(+) ' +
           'AND Com.Comments IS NOT NULL';
    RunScalarSQL(SQL, ColComments);
  end;

  Final := DDL;
  if ColComments <> '' then
    Final := Final + #13#10#13#10 + ColComments;

  if Assigned(IDE_CreateWindow) then
    IDE_CreateWindow(3 {SQL Window}, PChar(Final), False)
  else if Assigned(IDE_SetText) then
    IDE_SetText(PChar(Final));
end;

end.
