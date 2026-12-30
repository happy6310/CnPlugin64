{************************************************************************
  CnExPaste.pas
  ExPaste: format the selected text (or the clipboard) into an Oracle
  IN-list string, matching the original CnPlugin behaviour.

  Example:
      AA,BB,CC   (or AA / BB / CC on separate lines)
  becomes
      ('AA','BB','CC')

  Strategy:
    - Read IDE_GetSelectedText (#31); if empty, read Clipboard.AsText.
    - Split on comma, semicolon, TAB, CR and LF.
    - Trim every item, drop empty items.
    - Quote each item with single quotes; embedded quotes are doubled.
    - Write the result back with IDE_SetSelectedText (#155), which
      replaces the selection (or inserts at the caret when nothing is
      selected). If that callback is missing, IDE_SetText is used.
************************************************************************}
unit CnExPaste;

{$mode objfpc}{$H+}

interface

uses
  Classes, SysUtils;

procedure DoExPaste;

implementation

uses
  PlugInIntf, Clipbrd, Dialogs, Windows;

{ PL/SQL Developer's PChar callbacks use the Windows ANSI code page.
  Keep text as UTF-8 bytes while formatting, and convert at the boundary. }
function HostToUTF8(P: PChar): UTF8String;
var
  W: UnicodeString;
  N: Integer;
begin
  Result := '';
  if P = nil then Exit;
  N := MultiByteToWideChar(CP_ACP, 0, P, -1, nil, 0);
  if N <= 1 then Exit;
  SetLength(W, N);
  MultiByteToWideChar(CP_ACP, 0, P, -1, PWideChar(W), N);
  SetLength(W, N - 1);
  Result := UTF8Encode(W);
end;

function UTF8ToHost(const S: UTF8String): RawByteString;
var
  W: UnicodeString;
  N: Integer;
begin
  W := UTF8Decode(S);
  N := WideCharToMultiByte(CP_ACP, 0, PWideChar(W), Length(W), nil, 0, nil, nil);
  SetLength(Result, N);
  if N > 0 then WideCharToMultiByte(CP_ACP, 0, PWideChar(W), Length(W), PAnsiChar(Result), N, nil, nil);
end;

{ Returns the text to format: the current selection when there is one,
  otherwise the clipboard. }
function SourceText: AnsiString;
begin
  Result := '';
  if Assigned(IDE_GetSelectedText) then
    Result := HostToUTF8(IDE_GetSelectedText());
  if Trim(Result) = '' then
    Result := UTF8Encode(UnicodeString(Clipboard.AsText));
end;

function IsDelimiter(C: Char): Boolean;
begin
  Result := (C = ',') or (C = ';') or (C = #9) or (C = #13) or (C = #10);
end;

{ Split S on comma / semicolon / tab / line break, trim the items and
  return them in List. Empty items are skipped. }
procedure SplitItems(const S: AnsiString; List: TStrings);
var
  i, Start: Integer;
  Item: AnsiString;
begin
  List.Clear;
  Start := 1;
  for i := 1 to Length(S) do
  begin
    if IsDelimiter(S[i]) then
    begin
      if i > Start then
      begin
        Item := Trim(Copy(S, Start, i - Start));
        if Item <> '' then
          List.Add(Item);
      end;
      Start := i + 1;
    end;
  end;
  if Length(S) >= Start then
  begin
    Item := Trim(Copy(S, Start, Length(S) - Start + 1));
    if Item <> '' then
      List.Add(Item);
  end;
end;

function Quoted(const V: AnsiString): AnsiString;
begin
  Result := '''' + StringReplace(V, '''', '''''', [rfReplaceAll]) + '''';
end;

procedure DoExPaste;
var
  Raw, Output: AnsiString;
  HostOutput: RawByteString;
  Items: TStringList;
  i: Integer;
begin
  Raw := SourceText;
  if Trim(Raw) = '' then
  begin
    if Assigned(IDE_SetStatusMessage) then
      IDE_SetStatusMessage('CnPlugin64 ExPaste: select text or copy it to the clipboard first')
    else
      MessageDlg('CnPlugin64 ExPaste: select text or copy it to the clipboard first.',
                 mtInformation, [mbOK], 0);
    Exit;
  end;

  Items := TStringList.Create;
  try
    SplitItems(Raw, Items);
    if Items.Count = 0 then
      Exit;

    Output := '(';
    for i := 0 to Items.Count - 1 do
    begin
      if i > 0 then
        Output := Output + ',';
      Output := Output + Quoted(Items[i]);
    end;
    Output := Output + ')';

    HostOutput := UTF8ToHost(Output);
    if Assigned(IDE_SetSelectedText) then
      IDE_SetSelectedText(PChar(HostOutput))
    else
      Clipboard.AsText := UnicodeString(UTF8Decode(Output));
  finally
    Items.Free;
  end;
end;

end.
