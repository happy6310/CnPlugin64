{************************************************************************
  PlugInIntf.pas
  PL/SQL Developer Plug-In Interface for Free Pascal / Lazarus (64-bit)

  Based on:
    - Allround Automations "PL/SQL Developer Plug-In interface Documentation"
    - Allround Automations forum post "Fixed C headers"
      (https://forums.allroundautomations.com/threads/fixed-c-headers.16865/)

  All exported DLL functions and all callbacks use the cdecl convention
  (the host enforces C++ calling convention).

  This unit declares the callback function types and stores their
  addresses in global variables. The host calls RegisterCallback for
  every available callback (identified by Index); we dispatch the Addr
  to the matching variable.
************************************************************************}
unit PlugInIntf;

{$mode objfpc}{$H+}
{$packrecords c}

interface

uses
  Classes, SysUtils;

type
  { C++ BOOL is a 32-bit integer; LongBool is the Pascal equivalent. }
  Bool = LongBool;

  { System callbacks }
  TSYS_Version           = function: Integer; cdecl;
  TSYS_Registry          = function: PChar; cdecl;
  TSYS_RootDir           = function: PChar; cdecl;
  TSYS_OracleHome        = function: PChar; cdecl;
  TSYS_OCIDLL            = function: PChar; cdecl;
  TSYS_OCI8Mode          = function: Bool; cdecl;
  TSYS_XPStyle           = function: Bool; cdecl;
  TSYS_TNSNAMES          = function(Param: PChar): PChar; cdecl;
  TSYS_DelphiVersion     = function: Integer; cdecl;

  { IDE callbacks }
  TIDE_MenuState         = procedure(ID, Index: Integer; Enabled: Bool); cdecl;
  TIDE_Connected         = function: Bool; cdecl;
  TIDE_GetConnectionInfo = procedure(var Username, Password, Database: PChar); cdecl;
  TIDE_GetBrowserInfo    = procedure(var ObjectType, ObjectOwner, ObjectName: PChar); cdecl;
  TIDE_GetWindowType     = function: Integer; cdecl;
  TIDE_GetAppHandle      = function: Integer; cdecl;
  TIDE_GetWindowHandle   = function: Integer; cdecl;
  TIDE_GetClientHandle   = function: Integer; cdecl;
  TIDE_GetChildHandle    = function: Integer; cdecl;
  TIDE_Refresh           = procedure; cdecl;
  TIDE_CreateWindow      = procedure(WindowType: Integer; Text: PChar; Execute: Bool); cdecl;
  TIDE_OpenFile          = function(WindowType: Integer; Filename: PChar): Bool; cdecl;
  TIDE_SaveFile          = function: Bool; cdecl;
  TIDE_Filename          = function: PChar; cdecl;
  TIDE_CloseFile         = procedure; cdecl;
  TIDE_SetReadOnly       = procedure(ReadOnly: Bool); cdecl;
  TIDE_GetReadOnly       = function: Bool; cdecl;
  TIDE_ExecuteSQLReport  = function(SQL, Title: PChar; Updateable: Bool): Bool; cdecl;
  TIDE_ReloadFile        = function: Bool; cdecl;
  TIDE_SetFilename       = procedure(Filename: PChar); cdecl;
  TIDE_GetText           = function: PChar; cdecl;
  TIDE_GetSelectedText   = function: PChar; cdecl;
  TIDE_GetCursorWord     = function: PChar; cdecl;
  TIDE_GetEditorHandle   = function: Integer; cdecl;
  TIDE_SetText           = function(Text: PChar): Bool; cdecl;
  TIDE_SetStatusMessage  = function(Text: PChar): Bool; cdecl;
  TIDE_SetErrorPosition  = function(Line, Col: Integer): Bool; cdecl;
  TIDE_ClearErrorPositions = procedure; cdecl;
  TIDE_GetCursorWordPosition = function: Integer; cdecl;
  TIDE_Perform           = function(Param: Integer): Bool; cdecl;
  TIDE_GetCustomKeywords = function: PChar; cdecl;
  TIDE_SetCustomKeywords = procedure(Keywords: PChar); cdecl;
  TIDE_SetKeywords       = procedure(ID, Style: Integer; Keywords: PChar); cdecl;
  TIDE_ActivateKeywords  = procedure; cdecl;
  TIDE_RefreshMenus      = procedure(ID: Integer); cdecl;
  TIDE_SetMenuName       = procedure(ID, Index: Integer; Name: PChar); cdecl;
  TIDE_GetConnectAs      = function: PChar; cdecl;
  TIDE_SetConnectionAs   = procedure(ConnectAs: PChar); cdecl;
  TIDE_SetSelectedText   = procedure(Text: PChar); cdecl;
  TIDE_CreatePopupItem   = procedure(ID, Index: Integer; Name, ObjectType: PChar); cdecl;
  TIDE_GetPopupObject    = procedure(var ObjectType, Owner, Name, SubObject: PChar); cdecl;
  TIDE_SetConnection     = procedure(Username, Password, Database, ConnectAs: PChar); cdecl;

  { SQL callbacks }
  TSQL_Execute           = function(SQL: PChar): Integer; cdecl;
  TSQL_FieldCount        = function: Integer; cdecl;
  TSQL_Eof               = function: Bool; cdecl;
  TSQL_Next              = function: Integer; cdecl;
  TSQL_Field             = function(Field: Integer): PChar; cdecl;
  TSQL_FieldName         = function(Field: Integer): PChar; cdecl;
  TSQL_FieldIndex        = function(Name: PChar): Integer; cdecl;
  TSQL_FieldType         = function(Field: Integer): Integer; cdecl;
  TSQL_ErrorMessage      = function: PChar; cdecl;
  TSQL_UsePlugInSession  = function(PlugInID: Integer): Bool; cdecl;
  TSQL_UseDefaultSession = procedure(PlugInID: Integer); cdecl;
  TSQL_CheckConnection   = function: Bool; cdecl;
  TSQL_GetDBMSGetOutput  = function: PChar; cdecl;
  TSQL_SetVariable       = procedure(Name, Value: PChar); cdecl;
  TSQL_GetVariable       = function(Name: PChar): PChar; cdecl;
  TSQL_ClearVariables    = procedure; cdecl;
  TSQL_SetPlugInSession  = function(PlugInID: Integer; Username, Password, Database,
                                    ConnectAs: PChar): Bool; cdecl;

var
  GPlugInID: Integer = 0;
  { Callback function pointers. They stay nil if the host never registers
    them, so callers must check Assigned() before invoking. }
  SYS_Version:           TSYS_Version;
  SYS_Registry:          TSYS_Registry;
  SYS_RootDir:           TSYS_RootDir;
  SYS_OracleHome:        TSYS_OracleHome;
  SYS_OCIDLL:            TSYS_OCIDLL;
  SYS_OCI8Mode:          TSYS_OCI8Mode;
  SYS_XPStyle:           TSYS_XPStyle;
  SYS_TNSNAMES:          TSYS_TNSNAMES;
  SYS_DelphiVersion:     TSYS_DelphiVersion;

  IDE_MenuState:         TIDE_MenuState;
  IDE_Connected:         TIDE_Connected;
  IDE_GetConnectionInfo: TIDE_GetConnectionInfo;
  IDE_GetBrowserInfo:    TIDE_GetBrowserInfo;
  IDE_GetWindowType:     TIDE_GetWindowType;
  IDE_GetAppHandle:      TIDE_GetAppHandle;
  IDE_GetWindowHandle:   TIDE_GetWindowHandle;
  IDE_GetClientHandle:   TIDE_GetClientHandle;
  IDE_GetChildHandle:    TIDE_GetChildHandle;
  IDE_Refresh:           TIDE_Refresh;
  IDE_CreateWindow:      TIDE_CreateWindow;
  IDE_OpenFile:          TIDE_OpenFile;
  IDE_SaveFile:          TIDE_SaveFile;
  IDE_Filename:          TIDE_Filename;
  IDE_CloseFile:         TIDE_CloseFile;
  IDE_SetReadOnly:       TIDE_SetReadOnly;
  IDE_GetReadOnly:       TIDE_GetReadOnly;
  IDE_ExecuteSQLReport:  TIDE_ExecuteSQLReport;
  IDE_ReloadFile:        TIDE_ReloadFile;
  IDE_SetFilename:       TIDE_SetFilename;
  IDE_GetText:           TIDE_GetText;
  IDE_GetSelectedText:   TIDE_GetSelectedText;
  IDE_GetCursorWord:     TIDE_GetCursorWord;
  IDE_GetEditorHandle:   TIDE_GetEditorHandle;
  IDE_SetText:           TIDE_SetText;
  IDE_SetStatusMessage:  TIDE_SetStatusMessage;
  IDE_SetErrorPosition:  TIDE_SetErrorPosition;
  IDE_ClearErrorPositions: TIDE_ClearErrorPositions;
  IDE_GetCursorWordPosition: TIDE_GetCursorWordPosition;
  IDE_Perform:           TIDE_Perform;
  IDE_GetCustomKeywords: TIDE_GetCustomKeywords;
  IDE_SetCustomKeywords: TIDE_SetCustomKeywords;
  IDE_SetKeywords:       TIDE_SetKeywords;
  IDE_ActivateKeywords:  TIDE_ActivateKeywords;
  IDE_RefreshMenus:      TIDE_RefreshMenus;
  IDE_SetMenuName:       TIDE_SetMenuName;
  IDE_GetConnectAs:      TIDE_GetConnectAs;
  IDE_SetConnectionAs:   TIDE_SetConnectionAs;
  IDE_SetSelectedText:   TIDE_SetSelectedText;
  IDE_CreateToolButton: procedure(ID, Index: Integer; Name, BitmapFile: PChar; BitmapHandle: PtrUInt); cdecl;
  IDE_CreatePopupItem:   TIDE_CreatePopupItem;
  IDE_GetPopupObject:    TIDE_GetPopupObject;
  IDE_SetConnection:     TIDE_SetConnection;   { index 95, may be nil on some versions }

  SQL_Execute:           TSQL_Execute;
  SQL_FieldCount:        TSQL_FieldCount;
  SQL_Eof:               TSQL_Eof;
  SQL_Next:              TSQL_Next;
  SQL_Field:             TSQL_Field;
  SQL_FieldName:         TSQL_FieldName;
  SQL_FieldIndex:        TSQL_FieldIndex;
  SQL_FieldType:         TSQL_FieldType;
  SQL_ErrorMessage:      TSQL_ErrorMessage;
  SQL_UsePlugInSession:  TSQL_UsePlugInSession;
  SQL_UseDefaultSession: TSQL_UseDefaultSession;
  SQL_CheckConnection:   TSQL_CheckConnection;
  SQL_GetDBMSGetOutput:  TSQL_GetDBMSGetOutput;
  SQL_SetVariable:       TSQL_SetVariable;
  SQL_GetVariable:       TSQL_GetVariable;
  SQL_ClearVariables:    TSQL_ClearVariables;
  SQL_SetPlugInSession:  TSQL_SetPlugInSession;

{ The host invokes RegisterCallback for every callback it supports.
  We dispatch Addr into the matching global variable by Index. }
procedure RegisterCallback(Index: Integer; Addr: Pointer); cdecl;

implementation

{ Helper: assign a raw address to a procedural-type variable. FPC objfpc
  mode does not support the Delphi "@var := addr" syntax, so we typecast
  through an untyped var parameter. }
procedure SetCb(var P; Addr: Pointer); inline;
begin
  Pointer(P) := Addr;
end;

procedure RegisterCallback(Index: Integer; Addr: Pointer); cdecl;
begin
  case Index of
     1: SetCb(SYS_Version,           Addr);
     2: SetCb(SYS_Registry,          Addr);
     3: SetCb(SYS_RootDir,           Addr);
     4: SetCb(SYS_OracleHome,        Addr);
     5: SetCb(SYS_OCIDLL,            Addr);
     6: SetCb(SYS_OCI8Mode,          Addr);
     7: SetCb(SYS_XPStyle,           Addr);
     8: SetCb(SYS_TNSNAMES,          Addr);
     9: SetCb(SYS_DelphiVersion,     Addr);
    10: SetCb(IDE_MenuState,         Addr);
    11: SetCb(IDE_Connected,         Addr);
    12: SetCb(IDE_GetConnectionInfo, Addr);
    13: SetCb(IDE_GetBrowserInfo,    Addr);
    14: SetCb(IDE_GetWindowType,     Addr);
    15: SetCb(IDE_GetAppHandle,      Addr);
    16: SetCb(IDE_GetWindowHandle,   Addr);
    17: SetCb(IDE_GetClientHandle,   Addr);
    18: SetCb(IDE_GetChildHandle,    Addr);
    19: SetCb(IDE_Refresh,           Addr);
    20: SetCb(IDE_CreateWindow,      Addr);
    21: SetCb(IDE_OpenFile,          Addr);
    22: SetCb(IDE_SaveFile,          Addr);
    23: SetCb(IDE_Filename,          Addr);
    24: SetCb(IDE_CloseFile,         Addr);
    25: SetCb(IDE_SetReadOnly,       Addr);
    26: SetCb(IDE_GetReadOnly,       Addr);
    27: SetCb(IDE_ExecuteSQLReport,  Addr);
    28: SetCb(IDE_ReloadFile,        Addr);
    29: SetCb(IDE_SetFilename,       Addr);
    30: SetCb(IDE_GetText,           Addr);
    31: SetCb(IDE_GetSelectedText,   Addr);
    32: SetCb(IDE_GetCursorWord,     Addr);
    33: SetCb(IDE_GetEditorHandle,   Addr);
    34: SetCb(IDE_SetText,           Addr);
    35: SetCb(IDE_SetStatusMessage,  Addr);
    36: SetCb(IDE_SetErrorPosition,  Addr);
    37: SetCb(IDE_ClearErrorPositions, Addr);
    38: SetCb(IDE_GetCursorWordPosition, Addr);
    39: SetCb(IDE_Perform,           Addr);
    40: SetCb(SQL_Execute,           Addr);
    41: SetCb(SQL_FieldCount,        Addr);
    42: SetCb(SQL_Eof,               Addr);
    43: SetCb(SQL_Next,              Addr);
    44: SetCb(SQL_Field,             Addr);
    45: SetCb(SQL_FieldName,         Addr);
    46: SetCb(SQL_FieldIndex,        Addr);
    47: SetCb(SQL_FieldType,         Addr);
    48: SetCb(SQL_ErrorMessage,      Addr);
    50: SetCb(SQL_UsePlugInSession,  Addr);
    51: SetCb(SQL_UseDefaultSession, Addr);
    52: SetCb(SQL_CheckConnection,   Addr);
    53: SetCb(SQL_GetDBMSGetOutput,  Addr);
    54: SetCb(SQL_SetVariable,       Addr);
    55: SetCb(SQL_GetVariable,       Addr);
    56: SetCb(SQL_ClearVariables,    Addr);
    57: SetCb(SQL_SetPlugInSession,  Addr);
    60: SetCb(IDE_GetCustomKeywords, Addr);
    61: SetCb(IDE_SetCustomKeywords, Addr);
    62: SetCb(IDE_SetKeywords,       Addr);
    63: SetCb(IDE_ActivateKeywords,  Addr);
    64: SetCb(IDE_RefreshMenus,      Addr);
    65: SetCb(IDE_SetMenuName,       Addr);
    95: SetCb(IDE_SetConnection,     Addr);
    97: SetCb(IDE_GetConnectAs,      Addr);
    98: SetCb(IDE_SetConnectionAs,   Addr);
   150: SetCb(IDE_CreateToolButton,  Addr);
   155: SetCb(IDE_SetSelectedText,   Addr);
    69: SetCb(IDE_CreatePopupItem,   Addr);
    74: SetCb(IDE_GetPopupObject,   Addr);
  end;
end;

initialization
  { All callback pointers default to nil via FPC zero-initialization of globals. }
finalization
  { Nothing to do; the host unloads the DLL. }
end.
