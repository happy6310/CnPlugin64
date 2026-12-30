{************************************************************************
  CnPrefs.pas
  Preferences / configuration storage for CnPlugin64.

  Backward-compatible with the original CnPlugin.ini format:
    [Startup]      WindowType / ExistFileName / Execute / MaxWindow / Enabled
    [Shortcuts]    <trigger>=<template>
    [Enabled]      Startup=-1 / Shortcuts=-1
    [LoadFromMDB]  CurrentDB / CurrentUser
    [Grid]         <grid>.<column>=...
    [KeyChar]      KeyChar=1

  The ini file lives next to the DLL at <PlugIns>\CnPlugin64\CnPlugin.ini.
  On first run, if no ini exists, we create one with sensible defaults.
************************************************************************}
unit CnPrefs;

{$mode objfpc}{$H+}

interface

uses
  Classes, SysUtils, IniFiles;

const
  CN_SECTION_STARTUP   = 'Startup';
  CN_SECTION_SHORTCUTS = 'Shortcuts';
  CN_SECTION_ENABLED   = 'Enabled';

var
  { Global config state. Loaded once in LoadConfig, saved in SaveConfig. }
  GIniPath:   UnicodeString = '';
  GStartupEnabled:    Boolean = True;
  GShortcutsEnabled:  Boolean = True;
  GKeyCharEnabled:    Boolean = True;
  GStartupFile: AnsiString = '';
  GStartupExecute: Boolean = False;
  GShortcutTrigger: Integer = 0; { 0=Space, 1=Tab }
  GLanguage: Integer = 0; { 0=简体中文, 1=English }

{ Build the path to CnPlugin.ini next to the DLL. Call after SYS_RootDir
  becomes available. If RootDir is empty, fall back to a folder next to
  the host executable. }
function ComputeIniPath: UnicodeString;

{ Load ini from disk into the globals above. Returns True on success. }
function LoadConfig: Boolean;

{ Save globals back to ini. }
procedure SaveConfig;

{ Read all shortcut templates into the returned stringlist as Name=Value
  pairs. Caller owns the returned object. }
function LoadShortcutList: TStringList;

{ Replace the entire [Shortcuts] section with the contents of the list
  (Name=Value). }
procedure SaveShortcutList(List: TStringList);

implementation

uses
  PlugInIntf, Windows;

{ Default shortcut templates that ship with the plugin. We write these
  into CnPlugin.ini the first time it is created, so the user sees a
  populated table in Preferences instead of a blank grid. The format is
  intentionally identical to the original CnPlugin.ini (with VK_ENTER
  and | markers) so templates can be dropped in verbatim. }
const
  DEFAULT_SHORTCUTS: array[0..22] of AnsiString = (
    'be=beginVK_ENTER	|VK_ENTERexception when others then null;VK_ENTERend;VK_ENTER1D',
    'ex=exception when others then null;1D',
    'f=from 1D',
    'forr=for r_| in(VK_ENTER	select	VK_ENTER	from	VK_ENTER)loopVK_ENTER	VK_ENTERend loop;VK_ENTER1D',
    'func=function |(VK_ENTER	i_	in %typeVK_ENTER) returnVK_ENTERisVK_ENTERbeginVK_ENTER	VK_ENTERend;VK_ENTER1D',
    'g=group by 1D',
    'if=if | thenVK_ENTER	VK_ENTERend if;1D',
    'ife=if | thenVK_ENTER	VK_ENTERelseVK_ENTER	VK_ENTERend if;1D',
    'o=order by 1D',
    'proc=procedure |(VK_ENTER	i_	in %typeVK_ENTER)isVK_ENTERbeginVK_ENTER	VK_ENTERend;VK_ENTER1D',
    's=select * from 1D',
    'sd=select | from dual1D',
    'type=type t_|_tbl is table of  index by binary_integer;VK_ENTER1D',
    'w=where 1D',
    'while=while | loopVK_ENTER	VK_ENTERend loop;1D',
    'ct=Create Table |(VK_ENTERVK_ENTER);1D',
    'td=To_Date(''|'', ''yyyy-mm-dd'')1D',
    'tdt=To_Date(''|'', ''yyyy-mm-dd hh24:mi:ss'')1D',
    'ci=Create Index idx_| On ();1D',
    'ut=Update |VK_ENTERSet VK_ENTERWhere ;1D',
    'sc=schxuser.1D',
    'ctas=Create Table | As 1D',
    'st=select t.*,t.rowid from | t1D'
  );

procedure WriteDefaultShortcuts(Ini: TIniFile);
var
  i: Integer;
  Eq: Integer;
  Key, Val: AnsiString;
begin
  Ini.EraseSection(CN_SECTION_SHORTCUTS);
  for i := 0 to High(DEFAULT_SHORTCUTS) do
  begin
    Eq := Pos('=', DEFAULT_SHORTCUTS[i]);
    if Eq = 0 then Continue;
    Key := Copy(DEFAULT_SHORTCUTS[i], 1, Eq - 1);
    Val := Copy(DEFAULT_SHORTCUTS[i], Eq + 1, MaxInt);
    Ini.WriteString(CN_SECTION_SHORTCUTS, Key, Val);
  end;
end;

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

function ComputeIniPath: UnicodeString;
var
  Root: AnsiString;
begin
  if Assigned(SYS_RootDir) then
  begin
    { SYS_RootDir returns the PL/SQL Developer install root. }
    Root := StrPas(SYS_RootDir());
    Root := IncludeTrailingPathDelimiter(Root) + 'PlugIns\CnPlugin64\';
    ForceDirectories(Root);
    Result := UnicodeString(Root) + 'CnPlugin.ini';
  end
  else
  begin
    { Fallback: ini lives next to the DLL itself. }
    Root := IncludeTrailingPathDelimiter(DllPath);
    ForceDirectories(Root);
    Result := UnicodeString(Root) + 'CnPlugin.ini';
  end;
  GIniPath := Result;
end;

function LoadConfig: Boolean;
var
  Ini: TMemIniFile;
  Path: AnsiString;
  FirstRun: Boolean;
begin
  Result := False;
  Path := AnsiString(ComputeIniPath);
  FirstRun := not FileExists(Path);
  Ini := TMemIniFile.Create(Path);
  try
    if FirstRun then
    begin
      GStartupEnabled   := True;
      GShortcutsEnabled := True;
      GKeyCharEnabled   := True;
      GStartupFile := '';
      GStartupExecute := False;
      { Seed a fresh ini with the default shortcut templates so the
        user sees them in Preferences on the very first run. }
      Ini.WriteBool(CN_SECTION_ENABLED, 'Startup',   True);
      Ini.WriteBool(CN_SECTION_ENABLED, 'Shortcuts', True);
      Ini.WriteBool('KeyChar', 'KeyChar', True);
      WriteDefaultShortcuts(Ini);
      Ini.UpdateFile;
    end
    else
    begin
      try
        GStartupEnabled   := Ini.ReadBool(CN_SECTION_ENABLED, 'Startup', True);
        GShortcutsEnabled := Ini.ReadBool(CN_SECTION_ENABLED, 'Shortcuts', True);
        GKeyCharEnabled   := Ini.ReadBool('KeyChar', 'KeyChar', True);
        GStartupFile := Ini.ReadString(CN_SECTION_STARTUP, 'ExistFileName', '');
        GStartupExecute := Ini.ReadBool(CN_SECTION_STARTUP, 'Execute', False);
        GShortcutTrigger := Ini.ReadInteger('Shortcuts', 'TriggerKey', 0);
        GLanguage := Ini.ReadInteger('General', 'Language', 0);
      except
        on E: Exception do
          { Leave globals at their defaults on a read error. };
      end;
    end;
    Result := True;
  finally
    Ini.Free;
  end;
end;

procedure SaveConfig;
var
  Ini: TIniFile;
  Path: AnsiString;
begin
  Path := AnsiString(GIniPath);
  if Path = '' then
    Path := AnsiString(ComputeIniPath);
  Ini := TIniFile.Create(Path);
  try
    Ini.WriteBool(CN_SECTION_ENABLED, 'Startup',   GStartupEnabled);
    Ini.WriteBool(CN_SECTION_ENABLED, 'Shortcuts', GShortcutsEnabled);
    Ini.WriteBool('KeyChar', 'KeyChar', GKeyCharEnabled);
    Ini.WriteString(CN_SECTION_STARTUP, 'ExistFileName', GStartupFile);
    Ini.WriteBool(CN_SECTION_STARTUP, 'Execute', GStartupExecute);
    Ini.WriteInteger(CN_SECTION_SHORTCUTS, 'TriggerKey', GShortcutTrigger);
    Ini.WriteInteger('General', 'Language', GLanguage);
  finally
    Ini.Free;
  end;
end;

function LoadShortcutList: TStringList;
var
  Ini: TMemIniFile;
  FirstRun: Boolean;
begin
  Result := TStringList.Create;
  if GIniPath = '' then
    ComputeIniPath;
  if not FileExists(AnsiString(GIniPath)) then
  begin
    { Shouldn't normally happen: LoadConfig creates the ini on first run.
      Still, write out defaults so the caller sees something. }
    FirstRun := True;
  end
  else
    FirstRun := False;

  Ini := TMemIniFile.Create(AnsiString(GIniPath));
  try
    Ini.ReadSectionValues(CN_SECTION_SHORTCUTS, Result);
    if (Result.Count = 0) or FirstRun then
    begin
      { The ini exists but has an empty [Shortcuts] section (e.g. a
        user who installed the earlier release that wrote no defaults).
        Seed it with the bundled defaults so Preferences shows content. }
      WriteDefaultShortcuts(Ini);
      Ini.UpdateFile;
      Result.Clear;
      Ini.ReadSectionValues(CN_SECTION_SHORTCUTS, Result);
    end;
  finally
    Ini.Free;
  end;
end;

procedure SaveShortcutList(List: TStringList);
var
  Ini: TIniFile;
  i: Integer;
begin
  if GIniPath = '' then
    ComputeIniPath;
  Ini := TIniFile.Create(AnsiString(GIniPath));
  try
    Ini.EraseSection(CN_SECTION_SHORTCUTS);
    for i := 0 to List.Count - 1 do
      Ini.WriteString(CN_SECTION_SHORTCUTS, List.Names[i], List.ValueFromIndex[i]);
  finally
    Ini.Free;
  end;
end;

end.
