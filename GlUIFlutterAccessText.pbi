; ============================================================================
; GlUIFlutterAccessText.pbi - text inputs, read place by place (Windows)
; ============================================================================
; Automatically included by GlUIFlutterAccess.pbi on Windows. Do not include standalone.
; ITextProvider and ITextProvider2 are two more faces of a node's object; ITextRangeProvider is an object of its own: a
; piece of the text from one place to another, which a screen reader moves about, asks for its words, and selects.
; Places are counted in the units of a string, as Windows does. A text may change while such a piece is out there: it is
; fitted into what there is each time it is used.
; ============================================================================

Structure nfReadRange
  *Face
  Ref.i
  Node.i                           ; nfAccNode\ID
  From.i : Till.i
EndStructure
Structure nfReadPoint
  x.d : y.d
EndStructure

Global *nfReadTable = 0
#nfReadBad = $80070057             ; E_INVALIDARG

DataSection
  nfIidRange: : Data.l $5347AD7B : Data.w $C355, $46F8 : Data.b $AF, $F5, $90, $90, $33, $58, $2F, $63
EndDataSection

Procedure.i nfReadMake(Node.i, From.i, Till.i)
  Protected *R.nfReadRange = AllocateStructure(nfReadRange)
  If *R : *R\Face = *nfReadTable : *R\Ref = 1 : *R\Node = Node : *R\From = From : *R\Till = Till : nfUiaLive + 1 : EndIf
  ProcedureReturn *R
EndProcedure

; Its node, with the range fitted into the text; -1 = gone
Procedure.i nfReadAt(*R.nfReadRange, *Text.String)
  Protected index.i = nfAccFind(*R\Node), n.i
  If index < 0 Or Not nfUiaReads(index) : ProcedureReturn -1 : EndIf
  *Text\s = nfAccTextOf(index) : n = Len(*Text\s)
  If *R\From > n : *R\From = n : EndIf
  If *R\Till > n : *R\Till = n : EndIf
  If *R\Till < *R\From : *R\Till = *R\From : EndIf
  ProcedureReturn index
EndProcedure

; ----------------------------------------------------------------------------
; STEPS THROUGH THE TEXT
; ----------------------------------------------------------------------------
; UI Automation's units - character, format, word, line, paragraph, page, document - as nfAccPiece has them
Procedure.i nfReadUnit(Unit.l)
  Select Unit
    Case 0 : ProcedureReturn 0
    Case 2 : ProcedureReturn 1
    Case 3 : ProcedureReturn 2
    Case 4 : ProcedureReturn 3
  EndSelect
  ProcedureReturn 4                ; the text has one format and one page
EndProcedure

; One place moved by Count units. Returns how many it could go.
Procedure.i nfReadStep(Index.i, Text.s, *Pos.Integer, Unit.i, Count.i)
  Protected a.i, b.i, done.i = 0, n.i = Len(Text)
  While done < Count And *Pos\i < n
    nfAccPiece(Index, Text, *Pos\i, Unit, @a, @b) : If b <= *Pos\i : Break : EndIf
    *Pos\i = b : done + 1
  Wend
  While done > Count And *Pos\i > 0
    nfAccPiece(Index, Text, *Pos\i, Unit, @a, @b)
    If a >= *Pos\i : nfAccPiece(Index, Text, *Pos\i - 1, Unit, @a, @b) : EndIf
    If a >= *Pos\i : a = *Pos\i - 1 : EndIf
    *Pos\i = a : done - 1
  Wend
  ProcedureReturn done
EndProcedure

; ----------------------------------------------------------------------------
; ITextRangeProvider
; ----------------------------------------------------------------------------
Procedure.i nfReadQuery(*R.nfReadRange, *iid, *out.Integer)
  If Not *out : ProcedureReturn $80004003 : EndIf
  *out\i = 0
  If Not CompareMemory(*iid, ?nfIidUnknown, 16) And Not CompareMemory(*iid, ?nfIidRange, 16) : ProcedureReturn #nfUiaNo : EndIf
  *out\i = *R : *R\Ref + 1
  ProcedureReturn 0
EndProcedure
Procedure.i nfReadAddRef(*R.nfReadRange)
  *R\Ref + 1
  ProcedureReturn *R\Ref
EndProcedure
Procedure.i nfReadRelease(*R.nfReadRange)
  *R\Ref - 1
  If *R\Ref <= 0 : nfUiaLive - 1 : FreeStructure(*R) : ProcedureReturn 0 : EndIf
  ProcedureReturn *R\Ref
EndProcedure

Procedure.i nfReadClone(*R.nfReadRange, *out.Integer)
  *out\i = nfReadMake(*R\Node, *R\From, *R\Till)
  ProcedureReturn 0
EndProcedure
Procedure.i nfReadSame(*R.nfReadRange, *Other.nfReadRange, *out.Long)
  *out\l = 0 : If Not *Other : ProcedureReturn #nfReadBad : EndIf
  *out\l = Bool(*R\Node = *Other\Node And *R\From = *Other\From And *R\Till = *Other\Till)
  ProcedureReturn 0
EndProcedure
Procedure.i nfReadEnd(*R.nfReadRange, Which.l)
  If Which : ProcedureReturn *R\Till : EndIf
  ProcedureReturn *R\From
EndProcedure
Procedure.i nfReadCompare(*R.nfReadRange, which.l, *Other.nfReadRange, otherWhich.l, *out.Long)
  *out\l = 0 : If Not *Other : ProcedureReturn #nfReadBad : EndIf
  *out\l = nfReadEnd(*R, which) - nfReadEnd(*Other, otherWhich)
  ProcedureReturn 0
EndProcedure
; An end that passes the other takes it along
Procedure nfReadSetEnd(*R.nfReadRange, Which.l, Pos.i)
  If Which
    *R\Till = Pos : If *R\From > Pos : *R\From = Pos : EndIf
  Else
    *R\From = Pos : If *R\Till < Pos : *R\Till = Pos : EndIf
  EndIf
EndProcedure

Procedure.i nfReadExpand(*R.nfReadRange, unit.l)
  Protected t.String, index.i = nfReadAt(*R, @t), a.i, b.i
  If index < 0 : ProcedureReturn #nfUiaGone : EndIf
  nfAccPiece(index, t\s, *R\From, nfReadUnit(unit), @a, @b) : *R\From = a : *R\Till = b
  ProcedureReturn 0
EndProcedure

Procedure.i nfReadFindLook(*R.nfReadRange, id.l, *value, backward.l, *out.Integer)
  *out\i = 0
  ProcedureReturn 0
EndProcedure
Procedure.i nfReadFind(*R.nfReadRange, *what, backward.l, anyCase.l, *out.Integer)
  Protected t.String, index.i = nfReadAt(*R, @t), text.s, what.s, at.i, found.i = 0
  *out\i = 0
  If index < 0 : ProcedureReturn #nfUiaGone : EndIf
  If Not *what : ProcedureReturn #nfReadBad : EndIf
  what = PeekS(*what) : If what = "" : ProcedureReturn #nfReadBad : EndIf
  text = Mid(t\s, *R\From + 1, *R\Till - *R\From) : If anyCase : text = LCase(text) : what = LCase(what) : EndIf
  at = FindString(text, what) : found = at
  While backward And at : found = at : at = FindString(text, what, at + 1) : Wend
  If found : *out\i = nfReadMake(*R\Node, *R\From + found - 1, *R\From + found - 1 + Len(what)) : EndIf
  ProcedureReturn 0
EndProcedure

Procedure.i nfReadLook(*R.nfReadRange, id.l, *var)
  Protected t.String, index.i = nfReadAt(*R, @t), *none
  FillMemory(*var, 24)
  If index < 0 : ProcedureReturn #nfUiaGone : EndIf
  Select id
    Case 40005 : nfUiaSetText(*var, Neon_FaceUI)                                                     ; the font's name
    Case 40013 : nfUiaSetBool(*var, #False)                                                          ; hidden
    Case 40015 : nfUiaSetBool(*var, Bool(nfAcc(index)\Role = #NEONF_ROLE_DOCUMENT Or nfAcc(index)\Flags & #NEONF_IS_DISABLED))      ; read only
    Default
      If nfUiaNone And nfUiaNone(@*none) = 0 : PokeW(*var, 13) : PokeI(*var + 8, *none) : EndIf      ; "not known here"
  EndSelect
  ProcedureReturn 0
EndProcedure

; A rectangle of the screen for every line of it that shows
Procedure.i nfReadRects(*R.nfReadRange, *out.Integer)
  Protected t.String, index.i = nfReadAt(*R, @t), pos.i, line.i = 0, a.i, b.i, last.i, x.f, y.f, w.f, h.f, n.i = 0, *sa, *data
  Protected Dim spot.nfUiaRect(255)
  *out\i = 0
  If index < 0 : ProcedureReturn #nfUiaGone : EndIf
  If *R\Till > *R\From And Not nfAcc(index)\Flags & #nfIsHidden
    If nfAcc(index)\Edit = 0
      x = nfAcc(index)\X : If Neon_MirrorX : x = Util_BaseWidth - x - nfAcc(index)\W : EndIf
      nfUiaToScreen(x, nfAcc(index)\Y, nfAcc(index)\W, nfAcc(index)\H, @spot(0)) : n = 1      ; a styled text: all of it
    Else
      Repeat
        If Not nfLineOf(nfAcc(index)\Edit, t\s, pos, @a, @b) : a = 0 : b = Len(t\s) : EndIf
        last = b : If last > a And Mid(t\s, last, 1) = #LF$ : last - 1 : EndIf
        If b > *R\From And a < *R\Till
          If nfLineSpot(nfAcc(index)\Edit, t\s, line, nfMax(a, *R\From), nfMin(last, *R\Till), @x, @y, @w, @h) And w > 0.0
            nfUiaToScreen(x, y, w, h, @spot(n)) : n + 1
          EndIf
        EndIf
        pos = b : line + 1
      Until b >= *R\Till Or b <= a Or n > 255
    EndIf
  EndIf
  *sa = nfSafeArray(5, 0, n * 4)
  If *sa And n > 0 And nfSafeData(*sa, @*data) = 0 : CopyMemory(@spot(0), *data, n * SizeOf(nfUiaRect)) : nfSafeUn(*sa) : EndIf
  *out\i = *sa
  ProcedureReturn 0
EndProcedure

Procedure.i nfReadOwner(*R.nfReadRange, *out.Integer)
  *out\i = nfUiaMake(*R\Node)
  ProcedureReturn 0
EndProcedure
Procedure.i nfReadText(*R.nfReadRange, most.l, *out.Integer)
  Protected t.String, index.i = nfReadAt(*R, @t), text.s
  *out\i = 0 : If index < 0 : ProcedureReturn #nfUiaGone : EndIf
  text = Mid(t\s, *R\From + 1, *R\Till - *R\From) : If most >= 0 : text = Left(text, most) : EndIf
  *out\i = SysAllocString_(@text)
  ProcedureReturn 0
EndProcedure

Procedure.i nfReadMove(*R.nfReadRange, unit.l, count.l, *moved.Long)
  Protected t.String, index.i = nfReadAt(*R, @t), kind.i = nfReadUnit(unit), empty.b, pos.i, a.i, b.i, n.i
  *moved\l = 0 : If index < 0 : ProcedureReturn #nfUiaGone : EndIf
  empty = Bool(*R\From = *R\Till) : pos = *R\From
  If Not empty : nfAccPiece(index, t\s, pos, kind, @a, @b) : pos = a : EndIf
  n = nfReadStep(index, t\s, @pos, kind, count)
  If Not empty And n > 0 And pos >= Len(t\s) And Right(t\s, 1) <> #LF$      ; behind the last unit there is none to stand on
    nfReadStep(index, t\s, @pos, kind, -1) : n - 1
  EndIf
  If n <> 0 Or count = 0
    *R\From = pos : *R\Till = pos
    If Not empty : nfAccPiece(index, t\s, pos, kind, @a, @b) : *R\From = a : *R\Till = b : EndIf
  EndIf
  *moved\l = n
  ProcedureReturn 0
EndProcedure
Procedure.i nfReadMoveEnd(*R.nfReadRange, which.l, unit.l, count.l, *moved.Long)
  Protected t.String, index.i = nfReadAt(*R, @t), pos.i
  *moved\l = 0 : If index < 0 : ProcedureReturn #nfUiaGone : EndIf
  pos = nfReadEnd(*R, which) : *moved\l = nfReadStep(index, t\s, @pos, nfReadUnit(unit), count)
  nfReadSetEnd(*R, which, pos)
  ProcedureReturn 0
EndProcedure
Procedure.i nfReadMoveTo(*R.nfReadRange, which.l, *Other.nfReadRange, otherWhich.l)
  If Not *Other : ProcedureReturn #nfReadBad : EndIf
  nfReadSetEnd(*R, which, nfReadEnd(*Other, otherWhich))
  ProcedureReturn 0
EndProcedure

Procedure.i nfReadSelect(*R.nfReadRange)
  Protected t.String, index.i = nfReadAt(*R, @t)
  If index < 0 : ProcedureReturn #nfUiaGone : EndIf
  If nfAcc(index)\Zone = 0 Or nfAcc(index)\Edit = 0 Or nfAcc(index)\Flags & #NEONF_IS_DISABLED : ProcedureReturn $80131509 : EndIf
  nfAccAsk(#nfAskCaret, nfAcc(index)\Zone, Str(*R\From), *R\Till)
  ProcedureReturn 0
EndProcedure
Procedure.i nfReadNoMore(*R.nfReadRange) : ProcedureReturn $80131509 : EndProcedure      ; one selection at a time
Procedure.i nfReadShow(*R.nfReadRange, top.l)
  Protected index.i = nfAccFind(*R\Node)
  If index < 0 : ProcedureReturn #nfUiaGone : EndIf
  If nfAcc(index)\Flags & #nfIsHidden And nfAcc(index)\Zone : nfAccAsk(#nfAskFocus, nfAcc(index)\Zone) : EndIf
  ProcedureReturn 0
EndProcedure
Procedure.i nfReadKids(*R.nfReadRange, *out.Integer)
  *out\i = nfSafeArray(13, 0, 0)
  ProcedureReturn 0
EndProcedure

; ----------------------------------------------------------------------------
; ITextProvider, ITextProvider2
; ----------------------------------------------------------------------------
Procedure.i nfReadOne(*range)      ; one range in an array, which has it from now on
  Protected *sa = nfSafeArray(13, 0, 1), at.l = 0
  If *sa And *range : nfSafePut(*sa, @at, *range) : EndIf
  If *range : nfReadRelease(*range) : EndIf
  ProcedureReturn *sa
EndProcedure

Procedure.i nfTextSelected(*This, *out.Integer)
  Protected *O.nfUiaObj = nfUiaBase(*This), index.i = nfAccFind(*O\Node), a.i, b.i
  *out\i = 0 : If index < 0 : ProcedureReturn #nfUiaGone : EndIf
  a = nfAcc(index)\Caret : b = nfAcc(index)\Anchor : If a > b : Swap a, b : EndIf
  *out\i = nfReadOne(nfReadMake(*O\Node, a, b))
  ProcedureReturn 0
EndProcedure
Procedure.i nfTextAll(*This, *out.Integer)
  Protected *O.nfUiaObj = nfUiaBase(*This), index.i = nfAccFind(*O\Node)
  *out\i = 0 : If index < 0 : ProcedureReturn #nfUiaGone : EndIf
  *out\i = nfReadMake(*O\Node, 0, Len(nfAccTextOf(index)))
  ProcedureReturn 0
EndProcedure
Procedure.i nfTextVisible(*This, *out.Integer)
  Protected *all = 0, hr.i = nfTextAll(*This, @*all)
  *out\i = 0 : If hr = 0 : *out\i = nfReadOne(*all) : EndIf
  ProcedureReturn hr
EndProcedure
Procedure.i nfTextOfChild(*This, *child, *out.Integer)
  *out\i = 0
  ProcedureReturn #nfReadBad       ; there are no elements in the text
EndProcedure
Procedure.i nfTextAt(*This, *P.nfReadPoint, *out.Integer)
  Protected *O.nfUiaObj = nfUiaBase(*This), index.i = nfAccFind(*O\Node), r.nfUiaRect, pos.i
  *out\i = 0 : If index < 0 : ProcedureReturn #nfUiaGone : EndIf
  nfUiaToScreen(0.0, 0.0, Util_BaseWidth, Util_BaseHeight, @r)
  If r\width > 0.0 And r\height > 0.0 : pos = nfTextHit(nfAcc(index)\Edit, nfAccTextOf(index), (*P\x - r\left) / r\width * Util_BaseWidth, (*P\y - r\top) / r\height * Util_BaseHeight) : EndIf
  If pos < 0 : pos = 0 : EndIf
  *out\i = nfReadMake(*O\Node, pos, pos)
  ProcedureReturn 0
EndProcedure
Procedure.i nfTextHow(*This, *out.Long)
  *out\l = 1                       ; one piece of it can be selected
  ProcedureReturn 0
EndProcedure
Procedure.i nfTextOfNote(*This, *note, *out.Integer)
  *out\i = 0
  ProcedureReturn #nfReadBad
EndProcedure
Procedure.i nfTextCaret(*This, *active.Long, *out.Integer)
  Protected *O.nfUiaObj = nfUiaBase(*This), index.i = nfAccFind(*O\Node)
  *out\i = 0 : *active\l = 0 : If index < 0 : ProcedureReturn #nfUiaGone : EndIf
  *active\l = Bool(*O\Node = nfAccFocusID)
  *out\i = nfReadMake(*O\Node, nfAcc(index)\Caret, nfAcc(index)\Caret)
  ProcedureReturn 0
EndProcedure

Procedure nfReadTables()
  Protected *t = AllocateMemory(11 * 8), i.i
  PokeI(*t, @nfUiaQuery()) : PokeI(*t + 8, @nfUiaAddRef()) : PokeI(*t + 16, @nfUiaRelease())
  PokeI(*t + 24, @nfTextSelected()) : PokeI(*t + 32, @nfTextVisible()) : PokeI(*t + 40, @nfTextOfChild()) : PokeI(*t + 48, @nfTextAt())
  PokeI(*t + 56, @nfTextAll()) : PokeI(*t + 64, @nfTextHow()) : PokeI(*t + 72, @nfTextOfNote()) : PokeI(*t + 80, @nfTextCaret())
  *nfUiaTable(11) = *t
  *nfUiaTable(10) = AllocateMemory(9 * 8) : CopyMemory(*t, *nfUiaTable(10), 9 * 8)      ; the same without the last two
  *t = AllocateMemory(21 * 8)
  PokeI(*t, @nfReadQuery()) : PokeI(*t + 8, @nfReadAddRef()) : PokeI(*t + 16, @nfReadRelease())
  PokeI(*t + 24, @nfReadClone()) : PokeI(*t + 32, @nfReadSame()) : PokeI(*t + 40, @nfReadCompare()) : PokeI(*t + 48, @nfReadExpand())
  PokeI(*t + 56, @nfReadFindLook()) : PokeI(*t + 64, @nfReadFind()) : PokeI(*t + 72, @nfReadLook()) : PokeI(*t + 80, @nfReadRects())
  PokeI(*t + 88, @nfReadOwner()) : PokeI(*t + 96, @nfReadText()) : PokeI(*t + 104, @nfReadMove()) : PokeI(*t + 112, @nfReadMoveEnd())
  PokeI(*t + 120, @nfReadMoveTo()) : PokeI(*t + 128, @nfReadSelect()) : PokeI(*t + 136, @nfReadNoMore()) : PokeI(*t + 144, @nfReadNoMore())
  PokeI(*t + 152, @nfReadShow()) : PokeI(*t + 160, @nfReadKids())
  *nfReadTable = *t
EndProcedure
