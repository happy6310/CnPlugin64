{************************************************************************
  CnComment.pas
  Comment / Uncomment selected lines in the active editor.

  Strategy:
    - Get selected text via IDE_GetSelectedText (callback #31).
    - If empty, fetch the full editor text (IDE_GetText #30) and operate
      on the line under the cursor.
    - For "Comment": prefix every non-empty line with "-- ".
    - For "Uncomment": strip one leading "-- " (or "--" with optional
      spaces).
    - Write back via IDE_SetSelectedText (#155) or IDE_SetText (#34).

  We avoid touching line content beyond the comment prefix so the user's
  indentation is preserved.
************************************************************************}
unit CnComment;

{$mode objfpc}{$H+}

interface

uses
  Classes, SysUtils;

procedure DoCommentLines;
procedure DoUncommentLines;

implementation

uses
  PlugInIntf, Windows;

function EditorHasSelection(out Text: AnsiString): Boolean;
begin
  Text := '';
  if Assigned(IDE_GetSelectedText) then
  begin
    Text := StrPas(IDE_GetSelectedText());
    Result := Text <> '';
  end
  else
    Result := False;
end;

procedure SplitLines(const S: AnsiString; OutLines: TStrings);
var
  p, Start: PChar;
  Line: AnsiString;
begin
  OutLines.Clear;
  p := PChar(S);
  Start := p;
  while p^ <> #0 do
  begin
    if (p^ = #13) or (p^ = #10) then
    begin
      SetString(Line, Start, p - Start);
      OutLines.Add(Line);
      if (p^ = #13) and ((p + 1)^ = #10) then
        Inc(p);
      Inc(p);
      Start := p;
    end
    else
      Inc(p);
  end;
  if p > Start then
  begin
    SetString(Line, Start, p - Start);
    OutLines.Add(Line);
  end;
end;

function JoinLines(Lines: TStrings): AnsiString;
var
  i: Integer;
begin
  Result := '';
  for i := 0 to Lines.Count - 1 do
  begin
    if i > 0 then
      Result := Result + #13#10;
    Result := Result + Lines[i];
  end;
end;

procedure CommentList(Lines: TStrings);
var
  i: Integer;
  L: AnsiString;
begin
  for i := 0 to Lines.Count - 1 do
  begin
    L := Lines[i];
    if Trim(L) <> '' then
    begin
      if StrLComp(PChar(L), '--', 2) <> 0 then
        Lines[i] := '-- ' + L;
    end;
  end;
end;

{ Strip one leading "-- " (or "--" with optional spaces) while preserving
  leading indentation. }
procedure UncommentListClean(Lines: TStrings);
var
  i: Integer;
  L: AnsiString;
  Idx, IndentEnd: Integer;
begin
  for i := 0 to Lines.Count - 1 do
  begin
    L := Lines[i];
    IndentEnd := 1;
    while (IndentEnd <= Length(L)) and ((L[IndentEnd] = ' ') or (L[IndentEnd] = #9)) do
      Inc(IndentEnd);
    if (IndentEnd + 1 <= Length(L)) and (L[IndentEnd] = '-') and (L[IndentEnd + 1] = '-') then
    begin
      Idx := IndentEnd + 2;
      if (Idx <= Length(L)) and (L[Idx] = ' ') then
        Inc(Idx);
      Lines[i] := Copy(L, 1, IndentEnd - 1) + Copy(L, Idx, MaxInt);
    end;
  end;
end;

procedure DoCommentLines;
var
  Sel: AnsiString;
  Lines: TStringList;
  Result: AnsiString;
begin
  if not EditorHasSelection(Sel) then
  begin
    { No selection: do nothing. Could be extended to comment the current
      line, but PL/SQL Developer usually has a selection when the user
      invokes comment. }
    if Assigned(IDE_SetStatusMessage) then
      IDE_SetStatusMessage('CnPlugin64: select lines first');
    Exit;
  end;
  Lines := TStringList.Create;
  try
    SplitLines(Sel, Lines);
    CommentList(Lines);
    Result := JoinLines(Lines);
    if Assigned(IDE_SetSelectedText) then
      IDE_SetSelectedText(PChar(Result))
    else if Assigned(IDE_SetText) then
      IDE_SetText(PChar(Result));
  finally
    Lines.Free;
  end;
end;

procedure DoUncommentLines;
var
  Sel: AnsiString;
  Lines: TStringList;
  Result: AnsiString;
begin
  if not EditorHasSelection(Sel) then
  begin
    if Assigned(IDE_SetStatusMessage) then
      IDE_SetStatusMessage('CnPlugin64: select lines first');
    Exit;
  end;
  Lines := TStringList.Create;
  try
    SplitLines(Sel, Lines);
    UncommentListClean(Lines);
    Result := JoinLines(Lines);
    if Assigned(IDE_SetSelectedText) then
      IDE_SetSelectedText(PChar(Result))
    else if Assigned(IDE_SetText) then
      IDE_SetText(PChar(Result));
  finally
    Lines.Free;
  end;
end;

end.
