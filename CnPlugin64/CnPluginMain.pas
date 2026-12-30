{************************************************************************
  CnPluginMain.pas
  Main entry points for the CnPlugin64 DLL.

  Implements the PL/SQL Developer Plug-In API:
    - IdentifyPlugIn / CreateMenuItem / OnMenuClick / RegisterCallback
    - OnCreate / OnActivate / OnDestroy / OnWindowChange / OnConnectionChange
    - About / Configure / PlugInSubName / AfterStart / CanClose

  Menu indices (1..99) follow the plan in cnplugin64-rebuild.md.
************************************************************************}
unit CnPluginMain;

{$mode objfpc}{$H+}

interface

uses
  Classes, SysUtils, Windows;

const
  { Menu item indices. Return '' from CreateMenuItem for any other index
    to signal "no more items". }
  MI_SEPARATOR1   = 1;
  MI_PREFERENCES  = 2;
  MI_SEPARATOR2   = 3;
  MI_COMMENT      = 4;
  MI_UNCOMMENT    = 5;
  MI_RECONNECT    = 6;
  MI_EXPASTE      = 7;
  MI_EXCREATE     = 8;
  MI_LOAD_SCRIPT  = 9;
  MI_SAVE_SCRIPT  = 10;
  MI_SAVEAS_SCRIPT = 11;
  MI_SEPARATOR3   = 12;
  MI_READONLY     = 13;
  MI_FINDALL      = 14;
  MI_ABOUT        = 15;
  MI_CTX_OPEN     = 101;
  MI_CTX_EXEC     = 102;
  MI_CTX_ALIAS    = 103;

var
  GMenuEnabled: array [1..99] of Bool;

{ Exported DLL entry points (cdecl, named exports in .lpr) }
function IdentifyPlugIn(ID: Integer): PChar; cdecl;
function CreateMenuItem(Index: Integer): PChar; cdecl;
procedure OnMenuClick(Index: Integer); cdecl;
procedure OnCreate; cdecl;
procedure OnActivate; cdecl;
procedure OnDestroy; cdecl;
procedure OnWindowChange; cdecl;
procedure OnConnectionChange; cdecl;
function About: PChar; cdecl;
procedure Configure; cdecl;
function PlugInSubName: PChar; cdecl;
procedure AfterStart; cdecl;
function CanClose: Bool; cdecl;

implementation

uses
  PlugInIntf, CnPrefs, CnShortcuts, CnComment, CnReconnect, CnExCreate,
  CnExPaste, CnScriptStore, CnFindAll, frmPreferences, frmAbout, Forms,
  Dialogs;

const
  PLUGIN_DESC = 'CnPlugin64 v1.0.1 (64-bit, Free Pascal rebuild)';

var
  GDescription: AnsiString;
  GLCLInitialized: Boolean = False;
  GPopupType, GPopupOwner, GPopupName, GPopupSub: PChar;
  GMenuText: array[1..15] of AnsiString;

function HostText(const S: AnsiString): AnsiString;
var
  W: UnicodeString;
  N: Integer;
begin
  W := UTF8Decode(S);
  N := WideCharToMultiByte(CP_ACP, 0, PWideChar(W), Length(W), nil, 0, nil, nil);
  SetLength(Result, N);
  if N > 0 then
    WideCharToMultiByte(CP_ACP, 0, PWideChar(W), Length(W), PAnsiChar(Result), N, nil, nil);
end;

procedure EnsureLCLInitialized; forward;

function SQLQuote(const S: AnsiString): AnsiString;
begin Result := StringReplace(S, '''', '''''', [rfReplaceAll]); end;

procedure TablePopupAction(ExportDoc: Boolean);
var
  ObjType, Owner, Name, SubObj, SQL, Col, Comm, RTF, Path: AnsiString;
  L, OutLines: TStringList;
  I, P: Integer;
  D: TSaveDialog;
begin
  if not Assigned(IDE_GetPopupObject) then Exit;
  ObjType := ''; Owner := ''; Name := ''; SubObj := '';
  GPopupType := nil; GPopupOwner := nil; GPopupName := nil; GPopupSub := nil;
  IDE_GetPopupObject(GPopupType, GPopupOwner, GPopupName, GPopupSub);
  if GPopupName = nil then Exit;
  Name := StrPas(GPopupName);
  if GPopupOwner <> nil then Owner := StrPas(GPopupOwner);
  if Owner = '' then Owner := 'USER';
  SQL := 'select column_name, comments from all_col_comments where owner=''' + SQLQuote(UpperCase(Owner)) +
    ''' and table_name=''' + SQLQuote(UpperCase(Name)) + ''' order by column_name';
  if not Assigned(SQL_Execute) or (SQL_Execute(PChar(SQL)) <> 0) then Exit;
  L := TStringList.Create;
  try
    while Assigned(SQL_Eof) and not SQL_Eof() do
    begin
      Col := ''; Comm := '';
      if Assigned(SQL_Field) then begin if SQL_Field(0) <> nil then Col := StrPas(SQL_Field(0)); if SQL_Field(1) <> nil then Comm := StrPas(SQL_Field(1)); end;
      L.Add(Col + #9 + Comm);
      if Assigned(SQL_Next) then SQL_Next() else Break;
    end;
    if ExportDoc then
    begin
      EnsureLCLInitialized;
      D := TSaveDialog.Create(nil);
      try
        D.Filter := 'Word RTF document (*.rtf)|*.rtf';
        D.FileName := Name + '.rtf';
        if not D.Execute then Exit;
        RTF := '{\rtf1\ansi\deff0{\fonttbl{\f0 Arial;}}\fs22\b ' + Name + ' Table Documentation\b0\par\par';
        OutLines := TStringList.Create;
        try
        for I := 0 to L.Count - 1 do
        begin
          P := Pos(#9, L[I]);
          Col := Copy(L[I], 1, P - 1); Comm := Copy(L[I], P + 1, MaxInt);
          RTF := RTF + Col + '  ' + Comm + '\par' + #13#10;
        end;
        RTF := RTF + '}';
        OutLines.Text := RTF; OutLines.SaveToFile(D.FileName);
        finally OutLines.Free; end;
      finally D.Free; end;
    end
    else
    begin
      SQL := 'select ';
      for I := 0 to L.Count - 1 do
      begin
        P := Pos(#9, L[I]);
        Col := Copy(L[I], 1, P - 1);
        Comm := Copy(L[I], P + 1, MaxInt);
        if I > 0 then SQL := SQL + ', ';
        SQL := SQL + Col;
        if Comm <> '' then SQL := SQL + ' "' + StringReplace(Comm, '"', '""', [rfReplaceAll]) + '"';
      end;
      SQL := SQL + ' from ' + Owner + '.' + Name;
      if Assigned(IDE_CreateWindow) then IDE_CreateWindow(1, PChar(SQL), False);
    end;
  finally L.Free; end;
end;

{ Lazily run Application.Initialize the first time we need to show a
  modal dialog. Delaying this keeps DLL_PROCESS_ATTACH short — that is
  the callback that blocks PL/SQL Developer's startup thread. The actual
  font selection happens in each .lfm (all 4 dialog forms declare
  Font.Name='Tahoma', Font.Height=-11) so LCL uses a consistent
  rendering regardless of the host's configured default font. }
procedure EnsureLCLInitialized;
begin
  if not GLCLInitialized then
  begin
    Application.Initialize;
    GLCLInitialized := True;
  end;
end;

procedure SetMenuState(Index: Integer; Enabled: Boolean);
begin
  if (Index < Low(GMenuEnabled)) or (Index > High(GMenuEnabled)) then
    Exit;
  GMenuEnabled[Index] := Enabled;
  if Assigned(IDE_MenuState) then
    IDE_MenuState(GPlugInID, Index, Enabled);
end;

function IdentifyPlugIn(ID: Integer): PChar; cdecl;
begin
  GPlugInID := ID;
  GDescription := PLUGIN_DESC;
  Result := PChar(GDescription);
end;

function CreateMenuItem(Index: Integer): PChar; cdecl;
var
  Root, Cmt, Scr: AnsiString;
begin
  Result := nil;
  if (Index >= 1) and (Index <= 15) then
  begin
    if GLanguage = 0 then
    begin Root := 'Plugins / CnPlugin / '; Cmt := '注释'; Scr := '脚本'; end
    else begin Root := 'Plugins / CnPlugin / '; Cmt := 'Comment'; Scr := 'Script'; end;
    case Index of
      1,3,12: GMenuText[Index] := Root + '-';
      2: if GLanguage = 0 then GMenuText[Index] := Root + '&配置...' else GMenuText[Index] := Root + '&Preferences...';
      4: if GLanguage = 0 then GMenuText[Index] := Root + Cmt + ' / 注释选中行' else GMenuText[Index] := Root + Cmt + ' / &Comment Lines';
      5: if GLanguage = 0 then GMenuText[Index] := Root + Cmt + ' / 取消注释' else GMenuText[Index] := Root + Cmt + ' / &Uncomment Lines';
      6: if GLanguage = 0 then GMenuText[Index] := Root + '重连' else GMenuText[Index] := Root + '&ReConnect';
      7: if GLanguage = 0 then GMenuText[Index] := Root + '批量添加引号 (&ExPaste)' else GMenuText[Index] := Root + '&ExPaste';
      8: if GLanguage = 0 then GMenuText[Index] := Root + '建表注释 (&ExCreate)' else GMenuText[Index] := Root + '&ExCreate';
      9: if GLanguage = 0 then GMenuText[Index] := Root + Scr + ' / 从 MDB 加载...' else GMenuText[Index] := Root + Scr + ' / &Load From MDB...';
      10: if GLanguage = 0 then GMenuText[Index] := Root + Scr + ' / 保存到 MDB...' else GMenuText[Index] := Root + Scr + ' / &Save To MDB...';
      11: if GLanguage = 0 then GMenuText[Index] := Root + Scr + ' / 另存到 MDB...' else GMenuText[Index] := Root + Scr + ' / Save &As To MDB...';
      13: if GLanguage = 0 then GMenuText[Index] := Root + '切换只读' else GMenuText[Index] := Root + 'Toggle Read Only';
      14: if GLanguage = 0 then GMenuText[Index] := Root + '查找全部...' else GMenuText[Index] := Root + 'Find All...';
      15: if GLanguage = 0 then GMenuText[Index] := Root + '关于' else GMenuText[Index] := Root + '&About';
    end;
    GMenuText[Index] := HostText(GMenuText[Index]);
    Result := PChar(GMenuText[Index]);
  end;
end;

procedure OnMenuClick(Index: Integer); cdecl;
begin
  case Index of
    MI_PREFERENCES:
      begin EnsureLCLInitialized; ShowPreferences; end;
    MI_COMMENT:       CnComment.DoCommentLines;
    MI_UNCOMMENT:     CnComment.DoUncommentLines;
    MI_RECONNECT:     CnReconnect.DoReconnect;
    MI_EXPASTE:       CnExPaste.DoExPaste;
    MI_EXCREATE:      CnExCreate.DoExCreate;
    MI_LOAD_SCRIPT:
      begin EnsureLCLInitialized; CnScriptStore.ShowLoadScriptDialog; end;
    MI_SAVE_SCRIPT:
      begin EnsureLCLInitialized; CnScriptStore.DoSaveCurrentScript(False); end;
    MI_SAVEAS_SCRIPT:
      begin EnsureLCLInitialized; CnScriptStore.DoSaveCurrentScript(True); end;
    MI_READONLY:
      if Assigned(IDE_SetReadOnly) and Assigned(IDE_GetReadOnly) then
        IDE_SetReadOnly(not IDE_GetReadOnly());
    MI_CTX_OPEN, MI_CTX_EXEC:
      if Assigned(IDE_GetSelectedText) and Assigned(IDE_CreateWindow) then
      begin
        GDescription := StrPas(IDE_GetSelectedText());
        if Trim(GDescription) <> '' then
          IDE_CreateWindow(1, PChar(GDescription), Index = MI_CTX_EXEC);
      end;
    MI_CTX_ALIAS: TablePopupAction(False);
    104: TablePopupAction(True);
    MI_FINDALL:
      begin EnsureLCLInitialized; CnFindAll.ShowFindAll; end;
    MI_ABOUT:
      begin EnsureLCLInitialized; ShowAbout; end;
  end;
end;

procedure OnCreate; cdecl;
var
  i: Integer;
begin
  for i := Low(GMenuEnabled) to High(GMenuEnabled) do
    GMenuEnabled[i] := False;
end;

procedure RegisterToolButtons;
const
  Icons: array[MI_SEPARATOR1..MI_ABOUT] of string = (
    '', 'Preferences', '', 'Comment', 'Uncomment', 'ReConnect', 'ExPaste',
    'ExCreate', 'LoadMDB', 'SaveMDB', 'SaveAsMDB', '', 'ReadOnly', 'FindAll', '');
var
  Index: Integer;
  Path, Caption: AnsiString;
begin
  if not Assigned(IDE_CreateToolButton) then Exit;
  for Index := Low(Icons) to High(Icons) do
  begin
    if Icons[Index] = '' then Continue;
    Path := ExtractFilePath(GetModuleName(HInstance)) + 'CnPlugin64\' + Icons[Index] + '.bmp';
    if not FileExists(Path) then Continue;
    Caption := StrPas(CreateMenuItem(Index));
    Delete(Caption, 1, LastDelimiter('/', Caption));
    Caption := StringReplace(Trim(Caption), '&', '', [rfReplaceAll]);
    IDE_CreateToolButton(GPlugInID, Index, PChar(Caption), PChar(Path), 0);
  end;
end;

procedure OnActivate; cdecl;
begin
  { Callbacks are now registered; safe to call SYS_RootDir / IDE_Connected. }
  LoadConfig;
  RegisterToolButtons;
  SetMenuState(MI_PREFERENCES,   True);
  SetMenuState(MI_COMMENT,       True);
  SetMenuState(MI_UNCOMMENT,     True);
  SetMenuState(MI_RECONNECT,     Assigned(IDE_Connected));
  SetMenuState(MI_EXPASTE,       True);
  SetMenuState(MI_EXCREATE,      Assigned(IDE_GetBrowserInfo));
  SetMenuState(MI_LOAD_SCRIPT,   True);
  SetMenuState(MI_SAVE_SCRIPT,   True);
  SetMenuState(MI_SAVEAS_SCRIPT, True);
  SetMenuState(MI_ABOUT,         True);
  SetMenuState(MI_READONLY,      Assigned(IDE_SetReadOnly) and Assigned(IDE_GetReadOnly));
  SetMenuState(MI_FINDALL,       Assigned(IDE_GetText));

  if GShortcutsEnabled then
    CnShortcuts.InstallEditorHook;
  if Assigned(IDE_CreatePopupItem) then
  begin
    IDE_CreatePopupItem(GPlugInID, MI_CTX_OPEN, 'Open in new SQL Window', 'SQLWINDOW');
    IDE_CreatePopupItem(GPlugInID, MI_CTX_EXEC, 'Execute in new SQL Window', 'SQLWINDOW');
    IDE_CreatePopupItem(GPlugInID, MI_CTX_ALIAS, 'Query data using alias', 'TABLE');
    IDE_CreatePopupItem(GPlugInID, 104, 'Generate Word Documentation', 'TABLE');
  end;
end;

procedure OnDestroy; cdecl;
begin
  CnShortcuts.RemoveEditorHook;
end;

procedure OnWindowChange; cdecl;
begin
  { The editor handle changes when the user switches child windows.
    Re-attach the keyboard hook to the new editor. }
  if GShortcutsEnabled then
    CnShortcuts.ReattachIfEditor;
end;

procedure OnConnectionChange; cdecl;
begin
  SetMenuState(MI_RECONNECT, Assigned(IDE_Connected) and IDE_Connected());
end;

function About: PChar; cdecl;
begin
  Result := 'CnPlugin64 v1.0.1' + #13#10 +
            '64-bit Free Pascal rebuild of CnPlugin v1.5.107' + #13#10 +
            'Original by Marc Wang. Reimplemented for PL/SQL Developer x64.';
end;

procedure Configure; cdecl;
begin
  EnsureLCLInitialized;
  ShowPreferences;
end;

function PlugInSubName: PChar; cdecl;
begin
  Result := '';
end;

procedure AfterStart; cdecl;
begin
  { Called after the IDE finishes startup. Refresh menu states. }
  OnConnectionChange;
  if GStartupEnabled and (GStartupFile <> '') and Assigned(IDE_OpenFile) then
    if IDE_OpenFile(1, PChar(GStartupFile)) and GStartupExecute and Assigned(IDE_Perform) then
      IDE_Perform(1);
end;

function CanClose: Bool; cdecl;
begin
  Result := True;
end;

end.
