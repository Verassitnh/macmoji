import Base
import ./Engine.bend as E
import ./Grid.bend as G

def implies(p: Bool, q: Bool) -> Bool:
  match p:
    case True{}:
      q
    case False{}:
      True{}

def out_acts(o: E.Out) -> List<&2, E.Act>:
  match o:
    case E.Out{acts, p, m}:
      acts

def out_pass(o: E.Out) -> Bool:
  match o:
    case E.Out{acts, p, m}:
      p

def out_mode(o: E.Out) -> E.Mode:
  match o:
    case E.Out{acts, p, m}:
      m

def doc_before(d: E.Doc) -> List<&2, E.Ch>:
  match d:
    case E.Doc{b, m, a}:
      b

def doc_marked(d: E.Doc) -> List<&2, E.Ch>:
  match d:
    case E.Doc{b, m, a}:
      m

def doc_after(d: E.Doc) -> List<&2, E.Ch>:
  match d:
    case E.Doc{b, m, a}:
      a

def is_nil(s: List<&2, E.Ch>) -> Bool:
  match s:
    case Nil{}:
      True{}
    case h <> t:
      False{}

def all_names(q: List<&2, E.Ch>) -> Bool:
  match q:
    case Nil{}:
      True{}
    case h <> t:
      E.is_name(h) && all_names(t)

def wf(m: E.Mode) -> Bool:
  match m:
    case E.Idle{last}:
      True{}
    case E.Comp{q}:
      all_names(q)

def raw_open(s: List<&2, E.Ch>) -> Bool:
  match s:
    case Nil{}:
      False{}
    case Con{E.Colon{}, t}:
      is_nil(t)
    case Con{E.Apos{}, t}:
      raw_open(t)
    case Con{E.Name{n}, t}:
      raw_open(t)
    case Con{h, t}:
      False{}

def allowed(+s: List<&2, E.Ch>) -> Bool:
  match s:
    case Nil{}:
      True{}
    case Con{E.Emo{n}, t}:
      is_nil(t)
    case Con{E.Colon{}, t}:
      is_nil(t) || raw_open(t)
    case Con{E.Apos{}, t}:
      raw_open(t)
    case Con{E.Name{n}, t}:
      raw_open(t)
    case Con{h, t}:
      False{}

def all_allowed(acts: List<&2, E.Act>) -> Bool:
  match acts:
    case Nil{}:
      True{}
    case Con{E.Mark{s}, t}:
      all_allowed(t)
    case Con{E.Ins{s}, t}:
      allowed(s) && all_allowed(t)

type TKey is Data:
  TChar{c: E.Ch}
  TBack{}

def to_key(k: TKey) -> E.Key:
  match k:
    case TChar{c}:
      E.KChar{c}
    case TBack{}:
      E.KBack{}

def engine_run(keys: List<&2, TKey>, +dict: List<&2, E.Entry>, +m: E.Mode, +d: E.Doc) -> E.Doc:
  match keys:
    case Nil{}:
      E.apply(out_acts(E.end_session(m)), d)
    case Con{+k, rest}:
      +o = E.step(True{}, dict, m, to_key(k), E.context(d), None{}, False{})
      engine_run(rest, dict, out_mode(o), E.feed(d, o, to_key(k)))

type Ref is Data:
  Ref{text: List<&2, E.Ch>, start: Maybe<&2, Nat>}

def head_of(t: List<&2, E.Ch>) -> Maybe<&2, E.Ch>:
  match t:
    case Nil{}:
      None{}
    case h <> rest:
      Some{h}

def ref_open(ok: Bool, t: List<&2, E.Ch>) -> Ref:
  match ok:
    case True{}:
      Ref{E.Colon{} <> t, Some{0n}}
    case False{}:
      Ref{E.Colon{} <> t, None{}}

def ref_plain(c: E.Ch, +t: List<&2, E.Ch>) -> Ref:
  match c:
    case E.Colon{}:
      ref_open(E.can_start(head_of(t)), t)
    case c:
      Ref{c <> t, None{}}

def ref_resolved(r: Maybe<&2, Nat>, n: Nat, +t: List<&2, E.Ch>) -> Ref:
  match r:
    case Some{e}:
      Ref{E.Emo{e} <> List.drop(&2, E.Ch, t, 1n+n), None{}}
    case None{}:
      Ref{E.Colon{} <> t, None{}}

def ref_close(+dict: List<&2, E.Entry>, +n: Nat, +t: List<&2, E.Ch>) -> Ref:
  match n:
    case 0n:
      Ref{E.Colon{} <> t, Some{0n}}
    case 1n+p:
      ref_resolved(E.resolve(dict, List.take(&2, E.Ch, t, n)), n, t)

def ref_in_code(+dict: List<&2, E.Entry>, +n: Nat, +t: List<&2, E.Ch>, c: E.Ch) -> Ref:
  match c:
    case E.Colon{}:
      ref_close(dict, n, t)
    case E.Apos{}:
      Ref{E.Apos{} <> t, Some{1n+n}}
    case E.Name{x}:
      Ref{E.Name{x} <> t, Some{1n+n}}
    case c:
      Ref{c <> t, None{}}

def back_start(s: Maybe<&2, Nat>) -> Maybe<&2, Nat>:
  match s:
    case None{}:
      None{}
    case Some{0n}:
      None{}
    case Some{1n+p}:
      Some{p}

def ref_back(t: List<&2, E.Ch>, s: Maybe<&2, Nat>) -> Ref:
  match t:
    case Nil{}:
      Ref{[], s}
    case h <> rest:
      Ref{rest, back_start(s)}

def ref_type(+dict: List<&2, E.Entry>, r: Ref, k: TKey) -> Ref:
  match r k:
    case Ref{t, None{}} TChar{c}:
      ref_plain(c, t)
    case Ref{t, Some{n}} TChar{c}:
      ref_in_code(dict, n, t, c)
    case Ref{t, s} TBack{}:
      ref_back(t, s)

def ref_text(r: Ref) -> List<&2, E.Ch>:
  match r:
    case Ref{t, s}:
      t

def ref_run(keys: List<&2, TKey>, +dict: List<&2, E.Entry>, r: Ref) -> List<&2, E.Ch>:
  match keys:
    case Nil{}:
      ref_text(r)
    case Con{k, rest}:
      ref_run(rest, dict, ref_type(dict, r, k))

law pass_only_when_idle:
  for conv: Bool
  for dict: List<&2, E.Entry>
  for m: E.Mode
  for k: E.Key
  for ctx: E.Ctx
  for sel: Maybe<&2, Nat>
  for has: Bool
  {implies(out_pass(E.step(conv, dict, m, k, ctx, sel, has)), E.is_idle(out_mode(E.step(conv, dict, m, k, ctx, sel, has)))) == True{} : Bool}

law marked_in_sync:
  for conv: Bool
  for dict: List<&2, E.Entry>
  for m: E.Mode
  for k: E.Key
  for ctx: E.Ctx
  for sel: Maybe<&2, Nat>
  for has: Bool
  for b: List<&2, E.Ch>
  for a: List<&2, E.Ch>
  {doc_marked(E.apply(out_acts(E.step(conv, dict, m, k, ctx, sel, has)), E.Doc{b, E.marked(m), a})) == E.marked(out_mode(E.step(conv, dict, m, k, ctx, sel, has))) : List<&2, E.Ch>}

law after_caret_untouched:
  for +d: E.Doc
  for o: E.Out
  for k: E.Key
  {doc_after(E.feed(d, o, k)) == doc_after(d) : List<&2, E.Ch>}

law inserts_allowed:
  for conv: Bool
  for dict: List<&2, E.Entry>
  for m: E.Mode
  for k: E.Key
  for ctx: E.Ctx
  for sel: Maybe<&2, Nat>
  for has: Bool
  {implies(wf(m), all_allowed(out_acts(E.step(conv, dict, m, k, ctx, sel, has)))) == True{} : Bool}

law query_stays_names:
  for conv: Bool
  for dict: List<&2, E.Entry>
  for m: E.Mode
  for k: E.Key
  for ctx: E.Ctx
  for sel: Maybe<&2, Nat>
  for has: Bool
  {implies(wf(m), wf(out_mode(E.step(conv, dict, m, k, ctx, sel, has)))) == True{} : Bool}

law matches_reference_editor:
  for keys: List<&2, TKey>
  for dict: List<&2, E.Entry>
  for b: List<&2, E.Ch>
  for a: List<&2, E.Ch>
  {doc_before(engine_run(keys, dict, E.Idle{None{}}, E.Doc{b, [], a})) == ref_run(keys, dict, Ref{b, None{}}) : List<&2, E.Ch>}

law end_session_commits_marked:
  for m: E.Mode
  for b: List<&2, E.Ch>
  for a: List<&2, E.Ch>
  {E.apply(out_acts(E.end_session(m)), E.Doc{b, E.marked(m), a}) == E.Doc{List.append(&2, E.Ch, E.marked(m), b), [], a} : E.Doc}

law end_session_idles:
  for m: E.Mode
  {E.is_idle(out_mode(E.end_session(m))) == True{} : Bool}

law grid_selection_in_bounds:
  for +sections: List<&2, Nat>
  for +sel: Nat
  for d: G.Dir
  {Nat.is_lt(sel, G.total(sections)) == True{} : Bool} -> {Nat.is_lt(G.move(G.rows_of(sections, 0n), G.total(sections), sel, d), G.total(sections)) == True{} : Bool}

def down_up_ok(+rows: List<&2, G.Row>, +n: Nat, +sel: Nat) -> Bool:
  implies(G.below_has(G.find(rows, sel, 0n), rows), Nat.is_eq(G.move(rows, n, G.move(rows, n, sel, G.Down{}), G.Up{}), sel))

def down_up_every_sel(+k: Nat, +rows: List<&2, G.Row>, +n: Nat) -> Bool:
  match k:
    case 0n:
      True{}
    case 1n+p:
      down_up_ok(rows, n, p) && down_up_every_sel(p, rows, n)

def down_up_grid(+sections: List<&2, Nat>) -> Bool:
  +n = G.total(sections)
  down_up_every_sel(n, G.rows_of(sections, 0n), n)

def grid_sizes() -> List<&2, Nat>:
  [0n, 1n, 2n, 8n, 9n, 10n, 11n, 17n, 18n, 19n, 20n]

def grids_ending(xs: List<&2, Nat>, +tail: List<&2, Nat>) -> Bool:
  match xs:
    case Nil{}:
      True{}
    case Con{+x, rest}:
      down_up_grid(x <> tail) && grids_ending(rest, tail)

def grids_of_two(xs: List<&2, Nat>, +tail: List<&2, Nat>) -> Bool:
  match xs:
    case Nil{}:
      True{}
    case Con{+x, rest}:
      grids_ending(grid_sizes(), x <> tail) && grids_of_two(rest, tail)

def every_small_grid() -> Bool:
  grids_ending(grid_sizes(), []) && grids_of_two(grid_sizes(), [])

law grid_down_then_up:
  {every_small_grid() == True{} : Bool}

def visible(d: E.Doc) -> List<&2, E.Ch>:
  match d:
    case E.Doc{b, m, a}:
      List.append(&2, E.Ch, m, b)

def expect_resolved(r: Maybe<&2, Nat>, +q: List<&2, E.Ch>, b: List<&2, E.Ch>) -> List<&2, E.Ch>:
  match r:
    case Some{e}:
      E.Emo{e} <> b
    case None{}:
      E.Colon{} <> List.append(&2, E.Ch, E.snoc(q), b)

def expect_close(dict: List<&2, E.Entry>, q: List<&2, E.Ch>, b: List<&2, E.Ch>) -> List<&2, E.Ch>:
  match q:
    case Nil{}:
      E.Colon{} <> List.append(&2, E.Ch, E.snoc([]), b)
    case Con{+h, +t}:
      expect_resolved(E.resolve(dict, h <> t), h <> t, b)

def expect_comp(dict: List<&2, E.Entry>, +q: List<&2, E.Ch>, c: E.Ch, b: List<&2, E.Ch>) -> List<&2, E.Ch>:
  match c:
    case E.Colon{}:
      expect_close(dict, q, b)
    case c:
      c <> List.append(&2, E.Ch, E.snoc(q), b)

def expect_typed(dict: List<&2, E.Entry>, m: E.Mode, c: E.Ch, b: List<&2, E.Ch>) -> List<&2, E.Ch>:
  match m:
    case E.Idle{last}:
      c <> b
    case E.Comp{q}:
      expect_comp(dict, q, c, b)

law typed_character_kept:
  for conv: Bool
  for +dict: List<&2, E.Entry>
  for +m: E.Mode
  for +c: E.Ch
  for ctx: E.Ctx
  for sel: Maybe<&2, Nat>
  for has: Bool
  for +b: List<&2, E.Ch>
  for a: List<&2, E.Ch>
  {visible(E.feed(E.Doc{b, E.marked(m), a}, E.step(conv, dict, m, E.KChar{c}, ctx, sel, has), E.KChar{c})) == expect_typed(dict, m, c, b) : List<&2, E.Ch>}

law typed_text_kept:
  for conv: Bool
  for dict: List<&2, E.Entry>
  for +m: E.Mode
  for +s: List<&2, E.Ch>
  for ctx: E.Ctx
  for sel: Maybe<&2, Nat>
  for has: Bool
  for +b: List<&2, E.Ch>
  for a: List<&2, E.Ch>
  {visible(E.feed(E.Doc{b, E.marked(m), a}, E.step(conv, dict, m, E.KText{s}, ctx, sel, has), E.KText{s})) == List.append(&2, E.Ch, s, visible(E.Doc{b, E.marked(m), a})) : List<&2, E.Ch>}

law pasted_text_kept:
  for conv: Bool
  for dict: List<&2, E.Entry>
  for +m: E.Mode
  for +s: List<&2, E.Ch>
  for ctx: E.Ctx
  for sel: Maybe<&2, Nat>
  for has: Bool
  for +b: List<&2, E.Ch>
  for a: List<&2, E.Ch>
  {visible(E.feed(E.Doc{b, E.marked(m), a}, E.step(conv, dict, m, E.KPaste{s}, ctx, sel, has), E.KPaste{s})) == List.append(&2, E.Ch, s, visible(E.Doc{b, E.marked(m), a})) : List<&2, E.Ch>}

def is_colon_key(k: E.Key) -> Bool:
  match k:
    case E.KChar{E.Colon{}}:
      True{}
    case k:
      False{}

law idle_passes_keys:
  for conv: Bool
  for last: Maybe<&2, E.Ch>
  for +k: E.Key
  for ctx: E.Ctx
  {implies(Bool.not(is_colon_key(k)), out_pass(E.idle(conv, last, k, ctx))) == True{} : Bool}
