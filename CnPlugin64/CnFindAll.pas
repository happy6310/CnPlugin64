unit CnFindAll;

{$mode objfpc}{$H+}

interface

procedure ShowFindAll;

implementation

uses Classes, SysUtils, Forms, StdCtrls, Dialogs, Controls, PlugInIntf, RegExpr;

procedure ShowFindAll;
var
  Query, Source, Line: AnsiString;
  TextPtr: PChar;
  Lines, Matches: TStringList;
  I, N: Integer;
  F: TForm;
  L: TListBox;
  RE: TRegExpr;
begin
  if not Assigned(IDE_GetText) then Exit;
  Query := '';
  if not InputQuery('Find All', 'Text to find (regular expressions supported):', Query) then Exit;
  if Query = '' then Exit;
  TextPtr := IDE_GetText();
  if TextPtr = nil then Exit;
  Source := StrPas(TextPtr);
  Lines := TStringList.Create;
  Matches := TStringList.Create;
  RE := TRegExpr.Create;
  try
    RE.Expression := Query;
    try RE.Compile; except on E: Exception do begin MessageDlg('Invalid regular expression: ' + E.Message, mtError, [mbOK], 0); Exit; end; end;
    Lines.Text := Source;
    for I := 0 to Lines.Count - 1 do
      if RE.Exec(Lines[I]) then
        Matches.Add(IntToStr(I + 1) + ': ' + Lines[I]);
    F := TForm.Create(nil);
    try
      F.Caption := 'Find All Results';
      F.Position := poScreenCenter;
      F.Width := 720; F.Height := 460;
      L := TListBox.Create(F); L.Parent := F; L.Align := alClient;
      L.Items.Assign(Matches);
      N := F.ShowModal;
    finally F.Free; end;
  finally
    RE.Free; Matches.Free; Lines.Free;
  end;
end;

end.
