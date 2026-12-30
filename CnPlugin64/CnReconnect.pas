{************************************************************************
  CnReconnect.pas
  Reconnect to the current database.

  Strategy:
    1. Read the current connection via IDE_GetConnectionInfo (#12).
    2. Try the (possibly undocumented on some versions) IDE_SetConnection
       callback at index 95 with the same credentials.
    3. If #95 is not registered, fall back to SQL_SetPlugInSession (#57),
       which forces a fresh logon for our PlugIn ID.
    4. As a last resort, pop up a simple input dialog pre-filled with the
       current user/database so the user can retype the password.

  Note: PL/SQL Developer does not expose a "reconnect" callback directly.
  The original CnPlugin most likely used callback #95 or sent keystrokes
  to the IDE menu. We choose the explicit API route and degrade
  gracefully.
************************************************************************}
unit CnReconnect;

{$mode objfpc}{$H+}

interface

uses
  Classes, SysUtils;

procedure DoReconnect;

implementation

uses
  PlugInIntf, CnPluginMain, Dialogs;

procedure DoReconnect;
var
  User, Pass, Db, ConnectAs: AnsiString;
  PUser, PPass, PDb, PConnAs: PChar;
  Ok: Boolean;
begin
  if not Assigned(IDE_Connected) then
  begin
    ShowMessage('CnPlugin64: IDE_Connected callback not available.');
    Exit;
  end;
  if not IDE_Connected() then
  begin
    if Assigned(IDE_SetStatusMessage) then
      IDE_SetStatusMessage('CnPlugin64: not connected, nothing to reconnect.');
    Exit;
  end;

  PUser := nil; PPass := nil; PDb := nil;
  if Assigned(IDE_GetConnectionInfo) then
  begin
    IDE_GetConnectionInfo(PUser, PPass, PDb);
    if PUser <> nil then User := StrPas(PUser) else User := '';
    if PPass <> nil then Pass := StrPas(PPass) else Pass := '';
    if PDb   <> nil then Db   := StrPas(PDb)   else Db := '';
  end;
  if Assigned(IDE_GetConnectAs) then
  begin
    PConnAs := IDE_GetConnectAs();
    if PConnAs <> nil then
      ConnectAs := StrPas(PConnAs)
    else
      ConnectAs := '';
  end
  else
    ConnectAs := '';

  Ok := False;

  { Preferred path: explicit IDE_SetConnection. }
  if Assigned(IDE_SetConnection) then
  begin
    try
      IDE_SetConnection(PChar(User), PChar(Pass), PChar(Db), PChar(ConnectAs));
      Ok := True;
    except
      Ok := False;
    end;
  end;

  { Fallback: SQL_SetPlugInSession with our PlugInID. }
  if not Ok and Assigned(SQL_SetPlugInSession) then
  begin
    try
      Ok := SQL_SetPlugInSession(GPlugInID, PChar(User), PChar(Pass),
                                 PChar(Db), PChar(ConnectAs));
    except
      Ok := False;
    end;
  end;

  { Final fallback: ask the user to type the password. }
  if not Ok then
  begin
    Pass := InputBox('CnPlugin64 ReConnect',
                     'Re-enter password for ' + User + '@' + Db + ':', '');
    if Pass <> '' then
    begin
      if Assigned(SQL_SetPlugInSession) then
        Ok := SQL_SetPlugInSession(GPlugInID, PChar(User), PChar(Pass),
                                   PChar(Db), PChar(ConnectAs))
      else if Assigned(IDE_SetConnection) then
      begin
        IDE_SetConnection(PChar(User), PChar(Pass), PChar(Db), PChar(ConnectAs));
        Ok := True;
      end;
    end;
  end;

  if Assigned(IDE_SetStatusMessage) then
  begin
    if Ok then
      IDE_SetStatusMessage(PChar('CnPlugin64: reconnected to ' + User + '@' + Db))
    else
      IDE_SetStatusMessage('CnPlugin64: reconnect failed.');
  end;
end;

end.
