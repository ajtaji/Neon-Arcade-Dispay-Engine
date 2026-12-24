; ============================================================================
; GlUIFlutterAccessLinux.pbi - the tree of GlUIFlutterAccess.pbi for Orca
; ============================================================================
; Automatically included by GlUIFlutterAccess.pbi on Linux. Do not include standalone.
; GTK gives what ATK objects say to AT-SPI. The OpenGL gadget has such an object already; it keeps its own, whose class
; is replaced by one derived from it that has the tree below it. Every node a client asks for becomes an object of a
; class made here, with the interfaces that node needs. All of it runs on the program's thread, while it fetches its
; events: never while a frame is drawn. The offsets below are those of GTK 3's and ATK 2's public structures, which do
; not change.
; ============================================================================

ImportC ""
  nlTypeNew.i(parent.i, name.p-utf8, *info, flags.l) As "g_type_register_static"
  nlTypeSize(type.i, *query) As "g_type_query"
  nlTypeFace(type.i, face.i, *info) As "g_type_add_interface_static"
  nlTypeClass.i(type.i) As "g_type_class_ref"
  nlNew.i(type.i, *none) As "g_object_new"
  nlRef.i(*obj) As "g_object_ref"
  nlDrop(*obj) As "g_object_unref"
  nlSetData(*obj, key.p-utf8, value.i) As "g_object_set_data"
  nlGetData.i(*obj, key.p-utf8) As "g_object_get_data"
  nlNotify(*obj, name.p-utf8) As "g_object_notify"
  nlSignal.l(name.p-utf8, type.i) As "g_signal_lookup"
  nlTell(*obj, name.p-utf8, a.i, b.i, c.i) As "g_signal_emit_by_name"
  nlDup.i(*text) As "g_strdup"
  nlAlloc.i(bytes.i) As "g_malloc0"
  nlListAdd.i(*list, *what) As "g_slist_prepend"
  nlAccOf.i(*widget) As "gtk_widget_get_accessible"
  nlScale.l(*widget) As "gtk_widget_get_scale_factor"
  nlGrab(*widget) As "gtk_widget_grab_focus"
  nlAtkObject.i() As "atk_object_get_type"
  nlAtkComponent.i() As "atk_component_get_type"
  nlAtkAction.i() As "atk_action_get_type"
  nlAtkValue.i() As "atk_value_get_type"
  nlAtkText.i() As "atk_text_get_type"
  nlAtkEdit.i() As "atk_editable_text_get_type"
  nlInit(*obj, *what) As "atk_object_initialize"
  nlSetName(*obj, name.p-utf8) As "atk_object_set_name"
  nlSetHelp(*obj, name.p-utf8) As "atk_object_set_description"
  nlSetRole(*obj, role.l) As "atk_object_set_role"
  nlSetParent(*obj, *parent) As "atk_object_set_parent"
  nlStateTell(*obj, state.i, value.l) As "atk_object_notify_state_change"
  nlStateSet.i() As "atk_state_set_new"
  nlStateAdd.l(*set, state.l) As "atk_state_set_add_state"
  nlExtents(*comp, *x, *y, *w, *h, coord.l) As "atk_component_get_extents"
  nlRange.i(low.d, high.d, *text) As "atk_range_new"
EndImport

; What a node can do; its class is made for it
#nlDoes   = 1
#nlCounts = 2
#nlReads  = 4
#nlWrites = 8

; ATK's states
#nlChecked = 4 : #nlDefunct = 5 : #nlEditable = 6 : #nlEnabled = 7 : #nlExpandable = 8 : #nlExpanded = 9 : #nlFocusable = 10
#nlFocused = 11 : #nlModal = 14 : #nlMultiLine = 15 : #nlSelectable = 20 : #nlSelected = 21 : #nlSensitive = 22
#nlShowing = 23 : #nlSingleLine = 24 : #nlVisible = 28 : #nlCheckable = 39 : #nlReadOnly = 42

Structure nlSeen                   ; what a client has been told of an object
  *Obj
  *Parent
  Name.s : Help.s : Value.s
  Num.f
  States.q
  Caret.i : Anchor.i
  Round.i
EndStructure
Global NewMap nlNode.nlSeen()      ; by nfAccNode\ID
Global NewMap nlKnown.i()          ; ID -> the round of the frame it was last in the tree
Global *nlRoot = 0, *nlWidget = 0, nlRound.i = 0
Global Dim nlTypes.i(15)

Procedure.i nlText(Text.s)         ; a string GLib frees
  Protected *u = UTF8(Text), *r = nlDup(*u)
  FreeMemory(*u)
  ProcedureReturn *r
EndProcedure

; Characters as ATK counts them, and as a string of this language does (two for one beyond $FFFF)
Procedure.i nlChars(Text.s, Units.i)
  Protected i.i, n.i = 0
  If Units > Len(Text) : Units = Len(Text) : EndIf
  For i = 1 To Units : If (Asc(Mid(Text, i, 1)) & $FC00) <> $DC00 : n + 1 : EndIf : Next
  ProcedureReturn n
EndProcedure
Procedure.i nlUnits(Text.s, Chars.i)
  Protected i.i, n.i = Len(Text)
  If Chars < 0 : ProcedureReturn n : EndIf
  For i = 1 To n
    If (Asc(Mid(Text, i, 1)) & $FC00) <> $DC00 : If Chars = 0 : ProcedureReturn i - 1 : EndIf : Chars - 1 : EndIf
  Next
  ProcedureReturn n
EndProcedure

; Its place in the tree; -1 = the root, -2 = gone
Procedure.i nlAt(*obj)
  Protected id.i, i.i
  If *obj = *nlRoot : ProcedureReturn -1 : EndIf
  id = nlGetData(*obj, "neon") : i = nfAccFind(id)
  If i < 0 : ProcedureReturn -2 : EndIf
  ProcedureReturn i
EndProcedure

Procedure.i nlCanDo(Index.i)
  Protected does.i = 0
  Select nfAcc(Index)\Role
    Case #NEONF_ROLE_EDIT, #NEONF_ROLE_COMBO, #NEONF_ROLE_DOCUMENT : does = #nlReads
  EndSelect
  If does And nfAcc(Index)\Role <> #NEONF_ROLE_DOCUMENT And Not nfAcc(Index)\Flags & #NEONF_IS_READONLY : does | #nlWrites : EndIf
  If nfAcc(Index)\Zone And (does = 0 Or nfAcc(Index)\Role = #NEONF_ROLE_COMBO)
    Select nfAcc(Index)\Role
      Case #NEONF_ROLE_SLIDER, #NEONF_ROLE_SPINNER, #NEONF_ROLE_PROGRESS, #NEONF_ROLE_IMAGE           ; a press would set it to where it is pressed
      Default : does | #nlDoes
    EndSelect
  EndIf
  If nfAcc(Index)\Flags & #nfIsRanged : does | #nlCounts : EndIf
  ProcedureReturn does
EndProcedure

Procedure.l nlRoleOf(Index.i)
  Protected flags.i = nfAcc(Index)\Flags
  Select nfAcc(Index)\Role
    Case #NEONF_ROLE_BUTTON   : ProcedureReturn 42
    Case #NEONF_ROLE_CHECK    : ProcedureReturn 7
    Case #NEONF_ROLE_RADIO    : ProcedureReturn 43
    Case #NEONF_ROLE_SLIDER   : ProcedureReturn 50
    Case #NEONF_ROLE_PROGRESS : ProcedureReturn 41
    Case #NEONF_ROLE_SPINNER  : ProcedureReturn 52
    Case #NEONF_ROLE_EDIT     : If flags & #NEONF_IS_PASSWORD : ProcedureReturn 39 : EndIf : If flags & #NEONF_IS_MULTILINE : ProcedureReturn 60 : EndIf : ProcedureReturn 77
    Case #NEONF_ROLE_COMBO    : ProcedureReturn 11
    Case #NEONF_ROLE_TAB      : ProcedureReturn 36
    Case #NEONF_ROLE_LIST, #NEONF_ROLE_TABLE   : ProcedureReturn 30      ; rows that are read whole
    Case #NEONF_ROLE_LISTITEM, #NEONF_ROLE_ROW : ProcedureReturn 31
    Case #NEONF_ROLE_HEADER   : ProcedureReturn 42
    Case #NEONF_ROLE_TREE     : ProcedureReturn 64
    Case #NEONF_ROLE_TREEITEM : ProcedureReturn 89
    Case #NEONF_ROLE_MENU     : ProcedureReturn 32
    Case #NEONF_ROLE_MENUITEM : If flags & #NEONF_IS_CHECKED : ProcedureReturn 8 : EndIf : ProcedureReturn 34
    Case #NEONF_ROLE_DIALOG   : ProcedureReturn 16
    Case #NEONF_ROLE_LINK     : ProcedureReturn 86
    Case #NEONF_ROLE_IMAGE    : ProcedureReturn 26
    Case #NEONF_ROLE_GROUP    : ProcedureReturn 97
    Case #NEONF_ROLE_DOCUMENT : ProcedureReturn 71
  EndSelect
  ProcedureReturn 28
EndProcedure

Procedure.q nlBit(State.i) : ProcedureReturn 1 << State : EndProcedure

Procedure.q nlStatesOf(Index.i)
  Protected s.q = nlBit(#nlVisible), flags.i = nfAcc(Index)\Flags, role.i = nfAcc(Index)\Role
  If Not flags & #nfIsHidden : s | nlBit(#nlShowing) : EndIf
  If Not flags & #NEONF_IS_DISABLED
    s | nlBit(#nlEnabled) | nlBit(#nlSensitive) : If nfAcc(Index)\Zone : s | nlBit(#nlFocusable) : EndIf
  EndIf
  If nfAcc(Index)\ID = nfAccFocusID : s | nlBit(#nlFocused) : EndIf
  Select role
    Case #NEONF_ROLE_CHECK, #NEONF_ROLE_RADIO : s | nlBit(#nlCheckable)
      If flags & #NEONF_IS_CHECKED Or (role = #NEONF_ROLE_RADIO And flags & #NEONF_IS_SELECTED) : s | nlBit(#nlChecked) : EndIf
    Case #NEONF_ROLE_TAB, #NEONF_ROLE_LISTITEM, #NEONF_ROLE_ROW, #NEONF_ROLE_TREEITEM : s | nlBit(#nlSelectable)
    Case #NEONF_ROLE_MENUITEM : If flags & #NEONF_IS_CHECKED : s | nlBit(#nlCheckable) | nlBit(#nlChecked) : EndIf
    Case #NEONF_ROLE_DIALOG : s | nlBit(#nlModal)
    Case #NEONF_ROLE_EDIT, #NEONF_ROLE_COMBO
      If flags & #NEONF_IS_READONLY : s | nlBit(#nlReadOnly) : Else : s | nlBit(#nlEditable) : EndIf
      If flags & #NEONF_IS_MULTILINE : s | nlBit(#nlMultiLine) : Else : s | nlBit(#nlSingleLine) : EndIf
  EndSelect
  If flags & #NEONF_IS_SELECTED And role <> #NEONF_ROLE_RADIO : s | nlBit(#nlSelected) : EndIf
  If flags & #NEONF_IS_EXPANDABLE : s | nlBit(#nlExpandable) : If flags & #NEONF_IS_EXPANDED : s | nlBit(#nlExpanded) : EndIf : EndIf
  ProcedureReturn s
EndProcedure

; What a node says besides its name: a value that is not counted goes with the help
Procedure.s nlHelpOf(Index.i)
  Protected s.s = nfAcc(Index)\Help
  If nfAcc(Index)\Value <> "" And Not nlCanDo(Index) & (#nlReads | #nlCounts) : s = Trim(nfAcc(Index)\Value + " " + s) : EndIf
  ProcedureReturn s
EndProcedure

Procedure.s nlTextOf(Index.i)
  If nfAcc(Index)\Role = #NEONF_ROLE_DOCUMENT : ProcedureReturn nfAcc(Index)\Name : EndIf
  ProcedureReturn nfAcc(Index)\Value
EndProcedure

Declare.i nlObject(Index.i)

; --- AtkObject ---
ProcedureC.l nlCountOf(*obj)
  Protected at.i = nlAt(*obj), i.i, n.l = 0
  If Not nfAccOn : NeonF_Access() : nfAccWake() : ProcedureReturn 0 : EndIf            ; somebody looks: from the next frame on
  If at = -2 : ProcedureReturn 0 : EndIf
  For i = 0 To nfAccCount - 1 : If nfAcc(i)\Parent = at : n + 1 : EndIf : Next
  ProcedureReturn n
EndProcedure

ProcedureC.i nlChildOf(*obj, which.l)
  Protected at.i = nlAt(*obj), i.i, n.l = 0
  If at = -2 : ProcedureReturn 0 : EndIf
  For i = 0 To nfAccCount - 1
    If nfAcc(i)\Parent = at : If n = which : ProcedureReturn nlRef(nlObject(i)) : EndIf : n + 1 : EndIf
  Next
  ProcedureReturn 0
EndProcedure

Procedure.l nlPlace(Index.i)
  Protected i.i, n.l = 0
  For i = 0 To Index - 1 : If nfAcc(i)\Parent = nfAcc(Index)\Parent : n + 1 : EndIf : Next
  ProcedureReturn n
EndProcedure
ProcedureC.l nlIndexOf(*obj)
  Protected at.i = nlAt(*obj)
  If at < 0 : ProcedureReturn -1 : EndIf
  ProcedureReturn nlPlace(at)
EndProcedure

ProcedureC.i nlStates(*obj)
  Protected *set = nlStateSet(), at.i = nlAt(*obj), s.q, i.i
  If at < 0 : nlStateAdd(*set, #nlDefunct) : ProcedureReturn *set : EndIf
  s = nlStatesOf(at)
  For i = 0 To 62 : If s & nlBit(i) : nlStateAdd(*set, i) : EndIf : Next
  ProcedureReturn *set
EndProcedure

Procedure.i nlAttr(*list, Name.s, Value.i)
  Protected *a = nlAlloc(16)
  PokeI(*a, nlText(Name)) : PokeI(*a + 8, nlText(Str(Value)))
  ProcedureReturn nlListAdd(*list, *a)
EndProcedure
ProcedureC.i nlAttributes(*obj)
  Protected *list = 0, at.i = nlAt(*obj)
  If at < 0 : ProcedureReturn 0 : EndIf
  If nfAcc(at)\Count > 0 : *list = nlAttr(*list, "posinset", nfAcc(at)\Pos) : *list = nlAttr(*list, "setsize", nfAcc(at)\Count) : EndIf
  If nfAcc(at)\Level > 0 : *list = nlAttr(*list, "level", nfAcc(at)\Level) : EndIf
  ProcedureReturn *list
EndProcedure

ProcedureC nlNodeClass(*class, *data)
  PokeI(*class + 160, @nlCountOf()) : PokeI(*class + 168, @nlChildOf()) : PokeI(*class + 176, @nlIndexOf())
  PokeI(*class + 216, @nlStates()) : PokeI(*class + 328, @nlAttributes())
EndProcedure
ProcedureC nlRootClass(*class, *data)
  PokeI(*class + 160, @nlCountOf()) : PokeI(*class + 168, @nlChildOf())
EndProcedure

; --- AtkComponent ---
; Canvas units to the units of the toolkit, from the place of the gadget
Procedure nlSpot(Index.i, Coord.l, *x.Long, *y.Long, *w.Long, *h.Long)
  Protected ox.l, oy.l, ow.l, oh.l, sx.f = 1.0, sy.f = 1.0, scale.f = nlScale(*nlWidget), x.f = nfAcc(Index)\X
  If scale < 1.0 : scale = 1.0 : EndIf
  nlExtents(*nlRoot, @ox, @oy, @ow, @oh, Coord)
  If Util_BaseWidth > 0.0 : sx = GL_ViewportW / Util_BaseWidth : EndIf
  If Util_BaseHeight > 0.0 : sy = GL_ViewportH / Util_BaseHeight : EndIf
  If Neon_MirrorX : x = Util_BaseWidth - x - nfAcc(Index)\W : EndIf
  *x\l = ox + (GL_ViewportX + x * sx) / scale : *y\l = oy + (GL_ViewportY + nfAcc(Index)\Y * sy) / scale
  *w\l = nfAcc(Index)\W * sx / scale : *h\l = nfAcc(Index)\H * sy / scale
EndProcedure

ProcedureC nlGetExtents(*obj, *x.Long, *y.Long, *w.Long, *h.Long, coord.l)
  Protected at.i = nlAt(*obj), x.l, y.l, w.l, h.l
  If at >= 0 : nlSpot(at, coord, @x, @y, @w, @h) : EndIf
  If *x : *x\l = x : EndIf : If *y : *y\l = y : EndIf : If *w : *w\l = w : EndIf : If *h : *h\l = h : EndIf
EndProcedure

ProcedureC.l nlGrabFocus(*obj)
  Protected at.i = nlAt(*obj)
  If at < 0 Or nfAcc(at)\Zone = 0 Or nfAcc(at)\Flags & #NEONF_IS_DISABLED : ProcedureReturn 0 : EndIf
  nlGrab(*nlWidget) : nfAccAsk(#nfAskFocus, nfAcc(at)\Zone)
  ProcedureReturn 1
EndProcedure

ProcedureC.i nlAtPoint(*obj, px.l, py.l, coord.l)
  Protected i.i, best.i = -1, x.l, y.l, w.l, h.l
  For i = 0 To nfAccCount - 1                          ; the last one said lies on top
    If nfAcc(i)\Flags & #nfIsHidden : Continue : EndIf
    nlSpot(i, coord, @x, @y, @w, @h) : If px >= x And px < x + w And py >= y And py < y + h : best = i : EndIf
  Next
  If best < 0 : ProcedureReturn 0 : EndIf
  ProcedureReturn nlRef(nlObject(best))
EndProcedure

ProcedureC nlFaceComponent(*face, *data)
  PokeI(*face + 40, @nlGetExtents()) : PokeI(*face + 64, @nlGrabFocus())
EndProcedure
ProcedureC nlFaceRoot(*face, *data)
  PokeI(*face + 32, @nlAtPoint())
EndProcedure

; --- AtkAction: pressing, and for a branch of a tree or a combo box opening ---
Procedure.b nlOpens(Index.i)
  ProcedureReturn Bool(nfAcc(Index)\Flags & #NEONF_IS_EXPANDABLE And (nfAcc(Index)\Role = #NEONF_ROLE_TREEITEM Or nfAcc(Index)\Role = #NEONF_ROLE_COMBO))
EndProcedure
ProcedureC.l nlDo(*obj, which.l)
  Protected at.i = nlAt(*obj), open.i
  If at < 0 Or nfAcc(at)\Flags & #NEONF_IS_DISABLED : ProcedureReturn 0 : EndIf
  open = Bool(Not nfAcc(at)\Flags & #NEONF_IS_EXPANDED)
  If which = 0 And Not (nfAcc(at)\Role = #NEONF_ROLE_COMBO And Not nfAcc(at)\Flags & #NEONF_IS_READONLY)
    nfAccAsk(#nfAskPress, nfAcc(at)\Zone)
  ElseIf nlOpens(at)
    nfAccAsk(#nfAskNum, nfAcc(at)\Zone, "", open)
  Else
    ProcedureReturn 0
  EndIf
  ProcedureReturn 1
EndProcedure
ProcedureC.l nlDoes(*obj)
  Protected at.i = nlAt(*obj)
  If at < 0 : ProcedureReturn 0 : EndIf
  ProcedureReturn 1 + Bool(nfAcc(at)\Role = #NEONF_ROLE_TREEITEM And nlOpens(at))
EndProcedure
ProcedureC.i nlDoName(*obj, which.l)
  Protected at.i = nlAt(*obj)
  If at >= 0 And (which = 1 Or nlOpens(at)) And nlOpens(at) And Not (which = 0 And nfAcc(at)\Role = #NEONF_ROLE_TREEITEM) : ProcedureReturn ?nlWordOpen : EndIf
  If at >= 0 And nfAcc(at)\Role = #NEONF_ROLE_CHECK : ProcedureReturn ?nlWordToggle : EndIf
  ProcedureReturn ?nlWordPress
EndProcedure
DataSection
  nlWordPress:  : Data.a 'p', 'r', 'e', 's', 's', 0
  nlWordToggle: : Data.a 't', 'o', 'g', 'g', 'l', 'e', 0
  nlWordOpen:   : Data.a 'e', 'x', 'p', 'a', 'n', 'd', ' ', 'o', 'r', ' ', 'c', 'o', 'n', 't', 'r', 'a', 'c', 't', 0
EndDataSection
ProcedureC nlFaceAction(*face, *data)
  PokeI(*face + 16, @nlDo()) : PokeI(*face + 24, @nlDoes()) : PokeI(*face + 40, @nlDoName()) : PokeI(*face + 64, @nlDoName())
EndProcedure

; --- AtkValue ---
ProcedureC nlValue(*obj, *num.Double, *text.Integer)
  Protected at.i = nlAt(*obj)
  If *text : *text\i = 0 : EndIf
  If *num : *num\d = 0.0 : If at >= 0 : *num\d = Round(nfAcc(at)\Num * 100000.0, #PB_Round_Nearest) / 100000.0 : EndIf : EndIf
EndProcedure
ProcedureC.i nlRangeOf(*obj)
  Protected at.i = nlAt(*obj)
  If at < 0 : ProcedureReturn 0 : EndIf
  ProcedureReturn nlRange(nfAcc(at)\MinV, nfAcc(at)\MaxV, 0)
EndProcedure
ProcedureC.d nlStepOf(*obj)
  Protected at.i = nlAt(*obj)
  If at < 0 : ProcedureReturn 0.0 : EndIf
  ProcedureReturn nfAcc(at)\StepV
EndProcedure
ProcedureC nlSetValue(*obj, value.d)
  Protected at.i = nlAt(*obj)
  If at < 0 Or nfAcc(at)\Flags & (#NEONF_IS_READONLY | #NEONF_IS_DISABLED) : ProcedureReturn : EndIf
  nfAccAsk(#nfAskNum, nfAcc(at)\Zone, "", nfClamp(value, nfAcc(at)\MinV, nfAcc(at)\MaxV))
EndProcedure
ProcedureC nlFaceValue(*face, *data)
  PokeI(*face + 56, @nlValue()) : PokeI(*face + 64, @nlRangeOf()) : PokeI(*face + 72, @nlStepOf()) : PokeI(*face + 88, @nlSetValue())
EndProcedure

; --- AtkText ---
ProcedureC.i nlGetText(*obj, from.l, till.l)
  Protected at.i = nlAt(*obj), t.s, a.i, b.i
  If at < 0 : ProcedureReturn nlText("") : EndIf
  t = nlTextOf(at) : a = nlUnits(t, from) : If from < 0 : a = 0 : EndIf
  b = nlUnits(t, till)
  ProcedureReturn nlText(Mid(t, a + 1, nfMax(b - a, 0)))
EndProcedure
ProcedureC.l nlLetter(*obj, offset.l)
  Protected at.i = nlAt(*obj), t.s, a.i, c.i
  If at < 0 Or offset < 0 : ProcedureReturn 0 : EndIf
  t = nlTextOf(at) : a = nlUnits(t, offset) : If a >= Len(t) : ProcedureReturn 0 : EndIf
  c = Asc(Mid(t, a + 1, 1))
  If (c & $FC00) = $D800 : c = $10000 + ((c & $3FF) << 10) + (Asc(Mid(t, a + 2, 1)) & $3FF) : EndIf
  ProcedureReturn c
EndProcedure
; Kind: 0 a character, 1 a word with the spaces after it, 2 to 4 the line as it is shown where the caret is, else a paragraph
ProcedureC.i nlPiece(*obj, offset.l, kind.l, *from.Long, *till.Long)
  Protected at.i = nlAt(*obj), t.s, p.i, a.i, b.i, n.i, lo.i, hi.i
  If *from : *from\l = 0 : EndIf : If *till : *till\l = 0 : EndIf
  If at < 0 : ProcedureReturn 0 : EndIf
  t = nlTextOf(at) : n = Len(t) : p = nlUnits(t, offset) : a = p : b = p
  Select kind
    Case 0 : If p < n : b = nfEditAfter(t, p) : EndIf
    Case 1
      If p < n
        nfWordAt(t, p, @lo, @hi) : a = lo : b = hi
        If Trim(Mid(t, a + 1, b - a)) = "" And a > 0 : nfWordAt(t, a - 1, @lo, @hi) : a = lo : EndIf      ; the spaces go with the word before
        While b < n And Mid(t, b + 1, 1) = " " : b + 1 : Wend
      EndIf
    Default
      If nfAcc(at)\LineB >= 0 And p >= nfAcc(at)\LineA And p <= nfAcc(at)\LineB
        a = nfAcc(at)\LineA : b = nfAcc(at)\LineB
      Else
        While a > 0 And Mid(t, a, 1) <> #LF$ : a - 1 : Wend
        While b < n And Mid(t, b + 1, 1) <> #LF$ : b + 1 : Wend
      EndIf
      If b < n And Mid(t, b + 1, 1) = #LF$ : b + 1 : EndIf
  EndSelect
  If *from : *from\l = nlChars(t, a) : EndIf : If *till : *till\l = nlChars(t, b) : EndIf
  ProcedureReturn nlText(Mid(t, a + 1, b - a))
EndProcedure
ProcedureC.i nlPieceOld(*obj, offset.l, kind.l, *from.Long, *till.Long)      ; AtkTextBoundary: character, word 1 and 2, sentence 3 and 4, line
  Protected unit.l = 3
  If kind = 0 : unit = 0 : ElseIf kind <= 2 : unit = 1 : EndIf
  ProcedureReturn nlPiece(*obj, offset, unit, *from, *till)
EndProcedure
ProcedureC.l nlCaret(*obj)
  Protected at.i = nlAt(*obj)
  If at < 0 : ProcedureReturn -1 : EndIf
  ProcedureReturn nlChars(nlTextOf(at), nfAcc(at)\Caret)
EndProcedure
ProcedureC.l nlLength(*obj)
  Protected at.i = nlAt(*obj), t.s
  If at < 0 : ProcedureReturn 0 : EndIf
  t = nlTextOf(at)
  ProcedureReturn nlChars(t, Len(t))
EndProcedure
ProcedureC.l nlSelections(*obj)
  Protected at.i = nlAt(*obj)
  If at < 0 : ProcedureReturn 0 : EndIf
  ProcedureReturn Bool(nfAcc(at)\Caret <> nfAcc(at)\Anchor)
EndProcedure
ProcedureC.i nlSelection(*obj, which.l, *from.Long, *till.Long)
  Protected at.i = nlAt(*obj), a.i, b.i, t.s
  If *from : *from\l = 0 : EndIf : If *till : *till\l = 0 : EndIf
  If at < 0 Or which <> 0 Or nfAcc(at)\Caret = nfAcc(at)\Anchor : ProcedureReturn 0 : EndIf
  a = nfAcc(at)\Caret : b = nfAcc(at)\Anchor : If a > b : Swap a, b : EndIf
  t = nlTextOf(at) : If *from : *from\l = nlChars(t, a) : EndIf : If *till : *till\l = nlChars(t, b) : EndIf
  ProcedureReturn nlText(Mid(t, a + 1, b - a))
EndProcedure
ProcedureC.l nlSetCaret(*obj, offset.l)
  Protected at.i = nlAt(*obj)
  If at < 0 Or Not nlCanDo(at) & #nlWrites Or nfAcc(at)\Flags & #NEONF_IS_DISABLED : ProcedureReturn 0 : EndIf
  nfAccAsk(#nfAskCaret, nfAcc(at)\Zone, "", nlUnits(nlTextOf(at), offset))
  ProcedureReturn 1
EndProcedure
ProcedureC nlLetterSpot(*obj, offset.l, *x, *y, *w, *h, coord.l)
  nlGetExtents(*obj, *x, *y, *w, *h, coord)
EndProcedure
ProcedureC.l nlNoPlace(*obj, x.l, y.l, coord.l) : ProcedureReturn -1 : EndProcedure
ProcedureC nlFaceText(*face, *data)
  PokeI(*face + 16, @nlGetText()) : PokeI(*face + 32, @nlPieceOld()) : PokeI(*face + 40, @nlLetter()) : PokeI(*face + 56, @nlCaret())
  PokeI(*face + 80, @nlLetterSpot()) : PokeI(*face + 88, @nlLength()) : PokeI(*face + 96, @nlNoPlace())
  PokeI(*face + 104, @nlSelections()) : PokeI(*face + 112, @nlSelection()) : PokeI(*face + 144, @nlSetCaret()) : PokeI(*face + 200, @nlPiece())
EndProcedure

ProcedureC nlSetText(*obj, *text)
  Protected at.i = nlAt(*obj)
  If at >= 0 And *text And Not nfAcc(at)\Flags & #NEONF_IS_DISABLED : nfAccAsk(#nfAskText, nfAcc(at)\Zone, PeekS(*text, -1, #PB_UTF8)) : EndIf
EndProcedure
ProcedureC nlFaceEdit(*face, *data)
  PokeI(*face + 24, @nlSetText())
EndProcedure

; ----------------------------------------------------------------------------
; CLASSES AND OBJECTS
; ----------------------------------------------------------------------------
Procedure.i nlTypeMake(Parent.i, Name.s, *classInit)
  Protected Dim query.i(2), *info = AllocateMemory(72), type.i
  nlTypeSize(Parent, @query(0))                        ; type, name, then the two sizes
  PokeU(*info, PeekL(@query(2))) : PokeI(*info + 24, *classInit) : PokeU(*info + 48, PeekL(@query(2) + 4))
  type = nlTypeNew(Parent, Name, *info, 0)
  FreeMemory(*info)
  ProcedureReturn type
EndProcedure
Procedure nlTypeAdd(Type.i, Face.i, *init)
  Protected Dim info.i(2)
  info(0) = *init : nlTypeFace(Type, Face, @info(0))
EndProcedure

Procedure.i nlTypeFor(Does.i)
  Protected t.i = nlTypes(Does)
  If t : ProcedureReturn t : EndIf
  t = nlTypeMake(nlAtkObject(), "NeonFNode" + Str(Does), @nlNodeClass())
  nlTypeAdd(t, nlAtkComponent(), @nlFaceComponent())
  If Does & #nlDoes   : nlTypeAdd(t, nlAtkAction(), @nlFaceAction()) : EndIf
  If Does & #nlCounts : nlTypeAdd(t, nlAtkValue(), @nlFaceValue()) : EndIf
  If Does & #nlReads  : nlTypeAdd(t, nlAtkText(), @nlFaceText()) : EndIf
  If Does & #nlWrites : nlTypeAdd(t, nlAtkEdit(), @nlFaceEdit()) : EndIf
  nlTypes(Does) = t
  ProcedureReturn t
EndProcedure

; The object of a node, made when it is first asked for
Procedure.i nlObject(Index.i)
  Protected key.s = Str(nfAcc(Index)\ID), *obj, *parent = *nlRoot
  If FindMapElement(nlNode(), key) : ProcedureReturn nlNode()\Obj : EndIf
  If nfAcc(Index)\Parent >= 0 : *parent = nlObject(nfAcc(Index)\Parent) : EndIf
  *obj = nlNew(nlTypeFor(nlCanDo(Index)), 0)
  nlInit(*obj, 0) : nlSetData(*obj, "neon", nfAcc(Index)\ID)
  nlSetName(*obj, nfAcc(Index)\Name) : nlSetHelp(*obj, nlHelpOf(Index)) : nlSetRole(*obj, nlRoleOf(Index)) : nlSetParent(*obj, *parent)
  AddMapElement(nlNode(), key)
  nlNode()\Obj = *obj : nlNode()\Parent = *parent : nlNode()\Name = nfAcc(Index)\Name : nlNode()\Help = nlHelpOf(Index)
  nlNode()\Value = nlTextOf(Index) : nlNode()\Num = nfAcc(Index)\Num : nlNode()\States = nlStatesOf(Index) & ~nlBit(#nlFocused)
  nlNode()\Caret = nfAcc(Index)\Caret : nlNode()\Anchor = nfAcc(Index)\Anchor
  ProcedureReturn *obj
EndProcedure

; The gadget's own object gets the tree
Procedure nlAttach()
  Protected type.i, *widget = 0
  If NeonF_AccessAuto And IsGadget(Util_MainGadgetID) : *widget = GadgetID(Util_MainGadgetID) : EndIf
  If *widget = *nlWidget : ProcedureReturn : EndIf
  ClearMap(nlNode()) : ClearMap(nlKnown())             ; those of a window that is gone
  *nlWidget = *widget : *nlRoot = 0
  If Not *widget : ProcedureReturn : EndIf
  *nlRoot = nlAccOf(*widget)
  If Not *nlRoot : ProcedureReturn : EndIf
  Static rootClass.i
  If rootClass = 0
    type = nlTypeMake(PeekI(PeekI(*nlRoot)), "NeonFRoot", @nlRootClass()) : nlTypeAdd(type, nlAtkComponent(), @nlFaceRoot())
    rootClass = nlTypeClass(type)
  EndIf
  PokeI(*nlRoot, rootClass)
EndProcedure

; ----------------------------------------------------------------------------
; WHAT HAS CHANGED SINCE THE LAST FRAME
; ----------------------------------------------------------------------------
Procedure nlTextTold(*S.nlSeen, Now.s)
  Protected a.i = 0, was.s = *S\Value, n.i = Len(was), m.i = Len(Now), *u, cut.s, put.s
  While a < n And a < m And Mid(was, a + 1, 1) = Mid(Now, a + 1, 1) : a + 1 : Wend
  While n > a And m > a And Mid(was, n, 1) = Mid(Now, m, 1) : n - 1 : m - 1 : Wend
  cut = Mid(was, a + 1, n - a) : put = Mid(Now, a + 1, m - a)
  *S\Value = Now
  If cut <> "" : *u = UTF8(cut) : nlTell(*S\Obj, "text-remove", nlChars(was, a), nlChars(cut, Len(cut)), *u) : FreeMemory(*u) : EndIf
  If put <> "" : *u = UTF8(put) : nlTell(*S\Obj, "text-insert", nlChars(Now, a), nlChars(put, Len(put)), *u) : FreeMemory(*u) : EndIf
EndProcedure

Procedure nfAccSync()
  Protected i.i, k.i, *S.nlSeen, s.q, was.q, key.s, *obj, focus.i = -1
  If Not *nlRoot : ProcedureReturn : EndIf
  nlRound + 1
  ; gone
  For i = 0 To nfAccCount - 1 : If FindMapElement(nlNode(), Str(nfAcc(i)\ID)) : nlNode()\Round = nlRound : EndIf : Next
  ForEach nlNode()
    If nlNode()\Round <> nlRound
      *obj = nlNode()\Obj
      nlStateTell(*obj, #nlDefunct, 1)
      If nlNode()\Parent = *nlRoot : nlTell(*nlRoot, "children-changed::remove", 0, *obj, 0) : EndIf
      DeleteMapElement(nlNode()) : nlDrop(*obj)
    EndIf
  Next
  ; new, or changed
  For i = 0 To nfAccCount - 1
    key = Str(nfAcc(i)\ID)
    If Not FindMapElement(nlKnown(), key) Or nlKnown() < nlRound - 1
      ; below the root, or below what a client already has
      If nfAcc(i)\Parent < 0 : *obj = *nlRoot : ElseIf FindMapElement(nlNode(), Str(nfAcc(nfAcc(i)\Parent)\ID)) : *obj = nlNode()\Obj : Else : *obj = 0 : EndIf
      If *obj : nlTell(*obj, "children-changed::add", nlPlace(i), nlObject(i), 0) : EndIf
    EndIf
    nlKnown(key) = nlRound
    If nfAcc(i)\ID = nfAccFocusID : nlObject(i) : EndIf
    If Not FindMapElement(nlNode(), key) : Continue : EndIf
    *S = @nlNode()
    If *S\Name <> nfAcc(i)\Name : *S\Name = nfAcc(i)\Name : nlSetName(*S\Obj, *S\Name) : EndIf
    If *S\Help <> nlHelpOf(i) : *S\Help = nlHelpOf(i) : nlSetHelp(*S\Obj, *S\Help) : EndIf
    If *S\Num <> nfAcc(i)\Num : *S\Num = nfAcc(i)\Num : nlNotify(*S\Obj, "accessible-value") : EndIf
    If nlCanDo(i) & #nlReads And nfAcc(i)\Role <> #NEONF_ROLE_DOCUMENT
      If *S\Value <> nlTextOf(i) : nlTextTold(*S, nlTextOf(i)) : EndIf
      If *S\Caret <> nfAcc(i)\Caret Or *S\Anchor <> nfAcc(i)\Anchor
        k = Bool(*S\Caret <> *S\Anchor Or nfAcc(i)\Caret <> nfAcc(i)\Anchor)
        *S\Caret = nfAcc(i)\Caret : *S\Anchor = nfAcc(i)\Anchor
        nlTell(*S\Obj, "text-caret-moved", nlCaret(*S\Obj), 0, 0)
        If k : nlTell(*S\Obj, "text-selection-changed", 0, 0, 0) : EndIf
      EndIf
    EndIf
    s = nlStatesOf(i) : was = *S\States : *S\States = s
    If s <> was
      For k = 0 To 62
        If (s ! was) & nlBit(k) : nlStateTell(*S\Obj, k, Bool(s & nlBit(k))) : EndIf
      Next
    EndIf
  Next
  If MapSize(nlKnown()) > 20000 : ForEach nlKnown() : If nlKnown() <> nlRound : DeleteMapElement(nlKnown()) : EndIf : Next : EndIf
EndProcedure

Procedure nfAccChanged(Tree.b, Focus.b) : EndProcedure      ; nfAccSync finds out what

Procedure nfAccAnnounce(Text.s, Now.b = #False)
  Protected *u
  nfAccSaid = Text
  If Not *nlRoot Or Not nfAccOn : ProcedureReturn : EndIf
  *u = UTF8(Text)
  If nlSignal("notification", nlAtkObject())           ; ATK 2.50, with how pressing it is
    nlTell(*nlRoot, "notification", *u, 1 + Bool(Now), 0)
  ElseIf nlSignal("announcement", nlAtkObject())
    nlTell(*nlRoot, "announcement", *u, 0, 0)
  EndIf
  FreeMemory(*u)
EndProcedure
