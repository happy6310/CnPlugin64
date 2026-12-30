{************************************************************************
  CnShortcuts.pas
  Code-template expansion engine, mirroring CnPlugin v1.5's Shortcuts
  feature driven by [PlugIns\CnPlugin64\CnPlugin.ini] [Shortcuts].

  Template syntax (preserved verbatim from the original .ini):
    VK_ENTER  -> #13#10
    VK_TAB    -> #9   (also accepts literal Tab in the ini)
    |         -> cursor resting position (only the first | is honored)
    1D        -> end-of-template sentinel. The original CnPlugin uses
                this to mark the end of the expansion; we interpret it
                as "delete the trigger character" (the space that
                fired the expansion) before inserting the template.

  Trigger logic:
    1. The user types a shortcut keyword followed by a space (or Enter).
    2. Our subclassed editor window procedure watches WM_CHAR. We keep
       a ring buffer of the last N alphanumeric characters.
    3. When we see a space (or Enter) we scan the buffer backwards for
       a matching shortcut key.
    4. On match we:
         a) Eat the trigger character (do NOT pass WM_CHAR through).
         b) Use IDE_GetText to fetch the full editor text.
         c) Replace the shortcut keyword at the buffer end with the
            expanded template text.
         d) IDE_SetText to write it back.
         e) Position the caret at the marker (or end of expansion).
    5. If no match, pass WM_CHAR through unchanged.

  Subclassing:
    - On WindowChange we ask IDE_GetWindowType. For editor-like window
      types we ask IDE_GetEditorHandle and subclass that window via
      SetWindowLongPtrW(GWLP_WNDPROC).
    - We keep the previous WndProc pointer so we can chain messages we
      don't handle.
    - On RemoveEditorHook we restore the original WndProc.
************************************************************************}
unit CnShortcuts;

{$mode objfpc}{$H+}

interface

uses
  Classes, SysUtils, Windows;

procedure InstallEditorHook;
procedure RemoveEditorHook;
procedure ReattachIfEditor;

implementation

uses
  PlugInIntf, CnPrefs;

const
  BUFSIZE = 32;          { ring buffer for recent chars }
  WINDOWTYPE_SQLWINDOW = 3;

type
  TShortcut = record
    Key: AnsiString;       { e.g. 'be', 'if', 'proc' }
    Template: AnsiString;  { expanded form (after parsing VK_ENTER etc.) }
    CursorOffset: Integer; { 0-based offset into Template where | was; -1 if none }
  end;

var
  GShortcuts: array of TShortcut;
  GShortcutCount: Integer = 0;

  GHookedHandle: HWND = 0;
  GOriginalProc: WNDPROC = nil;
  GBuffer: array[0..BUFSIZE - 1] of AnsiChar;
  GBufferLen: Integer = 0;

function IsAlphaNum(C: AnsiChar): Boolean;
begin
  Result := ((C >= 'a') and (C <= 'z')) or
            ((C >= 'A') and (C <= 'Z')) or
            ((C >= '0') and (C <= '9')) or (C = '_');
end;

procedure PushChar(C: AnsiChar);
var
  i: Integer;
begin
  if GBufferLen < BUFSIZE then
  begin
    GBuffer[GBufferLen] := C;
    Inc(GBufferLen);
  end
  else
  begin
    { Shift left by one, append at the end. }
    Move(GBuffer[1], GBuffer[0], BUFSIZE - 1);
    GBuffer[BUFSIZE - 1] := C;
  end;
end;

procedure ResetBuffer;
begin
  GBufferLen := 0;
  FillChar(GBuffer, BUFSIZE, 0);
end;

{ Parse the raw .ini template value into the runtime form.
  Returns the expanded template text and the cursor offset (-1 if none). }
function ParseTemplate(const Raw: AnsiString; out CursorOffset: Integer): AnsiString;
const
  VK_ENTER_LIT: AnsiString = 'VK_ENTER';
var
  SB: TStringList;
  i, p, MarkerPos: Integer;
  Chunk, S: AnsiString;
begin
  CursorOffset := -1;
  MarkerPos := -1;
  Result := '';
  S := Raw;

  { Strip trailing "1D" sentinel. }
  if (Length(S) >= 2) and (Copy(S, Length(S) - 1, 2) = '1D') then
    S := Copy(S, 1, Length(S) - 2);

  i := 1;
  while i <= Length(S) do
  begin
    { VK_ENTER -> #13#10 }
    if (i + 6 < Length(S) + 1) and (Copy(S, i, 7) = 'VK_ENTER') then
    begin
      Result := Result + #13#10;
      Inc(i, 7);
      Continue;
    end;
    { Literal Tab in .ini (rare). }
    if S[i] = #9 then
    begin
      Result := Result + #9;
      Inc(i);
      Continue;
    end;
    { Cursor marker. }
    if S[i] = '|' then
    begin
      MarkerPos := Length(Result);
      Inc(i);
      Continue;
    end;
    Result := Result + S[i];
    Inc(i);
  end;

  if MarkerPos >= 0 then
    CursorOffset := MarkerPos
  else
    CursorOffset := -1;
end;

procedure LoadShortcuts;
var
  List: TStringList;
  i: Integer;
  Raw, Key: AnsiString;
  CursorOff: Integer;
begin
  List := LoadShortcutList;
  try
    SetLength(GShortcuts, List.Count);
    GShortcutCount := 0;
    for i := 0 to List.Count - 1 do
    begin
      Key := List.Names[i];
      Raw := List.ValueFromIndex[i];
      if (Key = '') or (Raw = '') then Continue;
      GShortcuts[GShortcutCount].Key := Key;
      GShortcuts[GShortcutCount].Template := ParseTemplate(Raw, CursorOff);
      GShortcuts[GShortcutCount].CursorOffset := CursorOff;
      Inc(GShortcutCount);
    end;
  finally
    List.Free;
  end;
end;

function FindShortcut(const Tail: AnsiString; out Idx: Integer): Boolean;
var
  i: Integer;
  TailUp, KeyUp: AnsiString;
begin
  Result := False;
  TailUp := UpperCase(Tail);
  for i := 0 to GShortcutCount - 1 do
  begin
    KeyUp := UpperCase(GShortcuts[i].Key);
    if (Length(KeyUp) <= Length(TailUp)) and
       (Copy(TailUp, Length(TailUp) - Length(KeyUp) + 1, Length(KeyUp)) = KeyUp) then
    begin
      Idx := i;
      Result := True;
      Exit;
    end;
  end;
end;

{ Take the editor full text, replace the keyword at position (EndPos - KeyLen)
  with the expanded template, set it back, and place the caret. }
procedure ApplyExpansion(ShortcutIdx: Integer);
var
  Key, Expanded: AnsiString;
  CursorPos, SelStart, SelEnd, TextLen: Integer;
  FullText: AnsiString;
  TextPtr: PChar;
  Ed: HWND;
begin
  { Replace the keyword immediately before the current caret. }
  Key := GShortcuts[ShortcutIdx].Key;
  Expanded := GShortcuts[ShortcutIdx].Template;
  Ed := 0;
  if Assigned(IDE_GetEditorHandle) then
    Ed := HWND(IDE_GetEditorHandle());
  if Ed = 0 then Exit;
  TextLen := GetWindowTextLength(Ed);
  SetLength(FullText, TextLen);
  if TextLen > 0 then
    GetWindowText(Ed, PChar(FullText), TextLen + 1);
  SendMessage(Ed, EM_GETSEL, WPARAM(@SelStart), LPARAM(@SelEnd));
  if (SelStart <> SelEnd) or (SelStart < Length(Key)) then Exit;
  if Copy(FullText, SelStart - Length(Key) + 1, Length(Key)) <> Key then Exit;
  SendMessage(Ed, EM_SETSEL, SelStart - Length(Key), SelStart);
  SendMessage(Ed, EM_REPLACESEL, 1, LPARAM(PChar(Expanded)));
  if GShortcuts[ShortcutIdx].CursorOffset >= 0 then
  begin
    CursorPos := SelStart - Length(Key) + GShortcuts[ShortcutIdx].CursorOffset;
    SendMessage(Ed, EM_SETSEL, CursorPos, CursorPos);
  end;
end;

function EditorWndProc(hWnd: HWND; Msg: UINT; wParam: WPARAM;
                       lParam: LPARAM): LRESULT; stdcall;
var
  C: AnsiChar;
  Tail: AnsiString;
  ScIdx: Integer;
  ShouldEat: Boolean;
begin
  if Msg = WM_CHAR then
  begin
    C := AnsiChar(wParam and $FF);
    ShouldEat := False;

    if ((GShortcutTrigger = 0) and ((wParam = Ord(' ')) or (wParam = VK_RETURN))) or
       ((GShortcutTrigger = 1) and (wParam = VK_TAB)) then
    begin
      { Check the buffer tail for a shortcut. }
      SetString(Tail, PChar(@GBuffer[0]), GBufferLen);
      if FindShortcut(Tail, ScIdx) then
      begin
        ApplyExpansion(ScIdx);
        ResetBuffer;
        { Eat the trigger char (space or Enter). The template itself
          already contains the desired line breaks; an extra space or
          newline from the trigger would push the caret out of place. }
        ShouldEat := True;
      end
      else
      begin
        ResetBuffer;
      end;
    end
    else if IsAlphaNum(C) then
    begin
      PushChar(C);
    end
    else
    begin
      { Any other non-alphanumeric breaks the run. }
      ResetBuffer;
    end;

    if ShouldEat then
      Exit(0);
  end
  else if Msg = WM_KEYDOWN then
  begin
    if (wParam = VK_TAB) and (GShortcutTrigger = 1) then
    begin
      SetString(Tail, PChar(@GBuffer[0]), GBufferLen);
      if FindShortcut(Tail, ScIdx) then
      begin
        ApplyExpansion(ScIdx);
        ResetBuffer;
        Exit(0);
      end;
      ResetBuffer;
    end;
    { Reset on navigation keys so we don't fire stale matches. }
    case wParam of
      VK_LEFT, VK_RIGHT, VK_UP, VK_DOWN, VK_HOME, VK_END,
      VK_PRIOR, VK_NEXT, VK_DELETE, VK_BACK:
        ResetBuffer;
    end;
  end;

  if Assigned(GOriginalProc) then
    Result := CallWindowProcW(GOriginalProc, hWnd, Msg, wParam, lParam)
  else
    Result := DefWindowProcW(hWnd, Msg, wParam, lParam);
end;

procedure HookHandle(Handle: HWND);
begin
  if (Handle = 0) or (Handle = GHookedHandle) then Exit;
  RemoveEditorHook;
  GOriginalProc := WNDPROC(SetWindowLongPtrW(Handle, GWLP_WNDPROC, LONG_PTR(@EditorWndProc)));
  GHookedHandle := Handle;
end;

procedure UnhookHandle;
begin
  if (GHookedHandle = 0) or (GOriginalProc = nil) then Exit;
  SetWindowLongPtrW(GHookedHandle, GWLP_WNDPROC, LONG_PTR(GOriginalProc));
  GHookedHandle := 0;
  GOriginalProc := nil;
end;

procedure InstallEditorHook;
begin
  LoadShortcuts;
  ResetBuffer;
  ReattachIfEditor;
end;

procedure RemoveEditorHook;
begin
  UnhookHandle;
end;

procedure ReattachIfEditor;
var
  WType: Integer;
  Ed: HWND;
begin
  if not Assigned(IDE_GetWindowType) or not Assigned(IDE_GetEditorHandle) then Exit;
  WType := IDE_GetWindowType();
  if WType = WINDOWTYPE_SQLWINDOW then
  begin
    Ed := HWND(IDE_GetEditorHandle());
    if Ed <> GHookedHandle then
      HookHandle(Ed);
  end
  else
  begin
    { Switched to a non-editor window: unhook to avoid touching wrong
      controls. We'll re-hook on the next editor focus. }
    UnhookHandle;
  end;
end;

end.
