{************************************************************************
  CnPlugin64.lpr
  Project file for the 64-bit CnPlugin64.dll.

  Build:
    lazbuild --build-mode=Release --cpu=x86_64 --os=win64 CnPlugin64.lpi

  Deploy:
    Copy CnPlugin64.dll + sqlite3.dll (64-bit) + CnPlugin.ini + *.bmp into
    <PLSQLDev>\PlugIns\CnPlugin64\
************************************************************************}
library CnPlugin64;

{$mode objfpc}{$H+}

uses
  Interfaces, Forms, { LCL widget set is pulled in by the form units. }
  PlugInIntf,
  SqliteDyn,
  CnPrefs,
  CnShortcuts,
  CnComment,
  CnReconnect,
  CnExCreate,
  CnExPaste,
  CnScriptStore,
  CnPluginMain,
  frmPreferences,
  frmLoadScript,
  frmSaveScript,
  frmAbout;

exports
  IdentifyPlugIn,
  CreateMenuItem,
  RegisterCallback,
  OnCreate,
  OnActivate,
  OnDestroy,
  OnWindowChange,
  OnConnectionChange,
  OnMenuClick,
  About,
  Configure,
  PlugInSubName,
  AfterStart,
  CanClose;

begin
  { Deliberately left empty. We do NOT call Application.Initialize here
    (DllMain / DLL_PROCESS_ATTACH) because it blocks PL/SQL Developer's
    startup thread while LCL registers window classes, initializes COM,
    creates the hidden Application window, etc. Instead,
    EnsureLCLInitialized in CnPluginMain lazily calls Application.Initialize
    right before the first dialog is shown (Configure / About / LoadScript). }
end.
