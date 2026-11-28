import Base

type Ch is Data:
  Colon{}
  Space{}
  Open{code: Nat}
  Apos{}
  Name{code: Nat}
  Plain{code: Nat}
  Emo{id: Nat}

type Dir is Data:
  Left{}
  Right{}
  Up{}
  Down{}

type Key is Data:
  KChar{c: Ch}
  KText{s: List<&2, Ch>}
  KPaste{s: List<&2, Ch>}
  KBack{}
  KDelWord{}
  KDelLine{}
  KEnter{}
  KTab{}
  KEsc{}
  KArrow{d: Dir}
  KOther{}

type Ctx is Data:
  CChar{c: Ch}
  CStart{}
  CUnknown{}

type Mode is Data:
  Idle{last: Maybe<&2, Ch>}
  Comp{query: List<&2, Ch>}

type Act is Data:
  Mark{text: List<&2, Ch>}
  Ins{text: List<&2, Ch>}

type Out is Data:
  Out{acts: List<&2, Act>, pass: Bool, mode: Mode}

type Entry is Data:
  Entry{name: List<&2, Ch>, emoji: Nat}

type Doc is Data:
  Doc{before: List<&2, Ch>, marked: List<&2, Ch>, after: List<&2, Ch>}

def snoc(xs: List<&2, Ch>) -> List<&2, Ch>:
  List.append(&2, Ch, xs, [Colon{}])

def marked(m: Mode) -> List<&2, Ch>:
  match m:
    case Idle{last}:
      []
    case Comp{q}:
      snoc(q)

def is_idle(m: Mode) -> Bool:
  match m:
    case Idle{last}:
      True{}
    case Comp{q}:
      False{}

def is_name(c: Ch) -> Bool:
  match c:
    case Colon{}:
      False{}
    case Space{}:
      False{}
    case Open{n}:
      False{}
    case Apos{}:
      True{}
    case Name{n}:
      True{}
    case Plain{n}:
      False{}
    case Emo{n}:
      False{}

def boundary(c: Ch) -> Bool:
  match c:
    case Colon{}:
      True{}
    case Space{}:
      True{}
    case Open{n}:
      True{}
    case Apos{}:
      True{}
    case Name{n}:
      False{}
    case Plain{n}:
      False{}
    case Emo{n}:
      True{}

def can_start(m: Maybe<&2, Ch>) -> Bool:
  match m:
    case None{}:
      True{}
    case Some{c}:
      boundary(c)

def before_caret(ctx: Ctx, last: Maybe<&2, Ch>) -> Maybe<&2, Ch>:
  match ctx:
    case CChar{c}:
      Some{c}
    case CStart{}:
      None{}
    case CUnknown{}:
      last

def last_or(s: List<&2, Ch>, last: Maybe<&2, Ch>) -> Maybe<&2, Ch>:
  match s:
    case Nil{}:
      last
    case h <> t:
      Some{h}

def query_last(q: List<&2, Ch>) -> Maybe<&2, Ch>:
  match q:
    case Nil{}:
      Some{Colon{}}
    case h <> t:
      Some{h}

def Ch.eq(a: Ch, b: Ch) -> Bool:
  match a b:
    case Colon{} Colon{}:
      True{}
    case Space{} Space{}:
      True{}
    case Open{x} Open{y}:
      Nat.is_eq(x, y)
    case Apos{} Apos{}:
      True{}
    case Name{x} Name{y}:
      Nat.is_eq(x, y)
    case Plain{x} Plain{y}:
      Nat.is_eq(x, y)
    case Emo{x} Emo{y}:
      Nat.is_eq(x, y)
    case _ _:
      False{}

def text_eq(a: List<&2, Ch>, b: List<&2, Ch>) -> Bool:
  match a b:
    case Nil{} Nil{}:
      True{}
    case x <> xs y <> ys:
      Ch.eq(x, y) && text_eq(xs, ys)
    case _ _:
      False{}

def lookup_hit(hit: Bool, e: Nat, rest: Maybe<&2, Nat>) -> Maybe<&2, Nat>:
  match hit:
    case True{}:
      Some{e}
    case False{}:
      rest

def resolve(dict: List<&2, Entry>, +q: List<&2, Ch>) -> Maybe<&2, Nat>:
  match dict:
    case Nil{}:
      None{}
    case Entry{k, e} <> rest:
      lookup_hit(text_eq(k, q), e, resolve(rest, q))

def start_if(ok: Bool) -> Out:
  match ok:
    case True{}:
      Out{[Mark{[Colon{}]}], False{}, Comp{[]}}
    case False{}:
      Out{[], True{}, Idle{Some{Colon{}}}}

def idle_char(conv: Bool, c: Ch, last: Maybe<&2, Ch>, ctx: Ctx) -> Out:
  match c:
    case Colon{}:
      start_if(conv && can_start(before_caret(ctx, last)))
    case Space{}:
      Out{[], True{}, Idle{Some{Space{}}}}
    case Open{n}:
      Out{[], True{}, Idle{Some{Open{n}}}}
    case Apos{}:
      Out{[], True{}, Idle{Some{Apos{}}}}
    case Name{n}:
      Out{[], True{}, Idle{Some{Name{n}}}}
    case Plain{n}:
      Out{[], True{}, Idle{Some{Plain{n}}}}
    case Emo{n}:
      Out{[], True{}, Idle{Some{Emo{n}}}}

def idle(conv: Bool, last: Maybe<&2, Ch>, k: Key, ctx: Ctx) -> Out:
  match k:
    case KChar{c}:
      idle_char(conv, c, last, ctx)
    case KText{s}:
      Out{[], True{}, Idle{last_or(s, last)}}
    case KPaste{s}:
      Out{[], True{}, Idle{None{}}}
    case KBack{}:
      Out{[], True{}, Idle{None{}}}
    case KDelWord{}:
      Out{[], True{}, Idle{None{}}}
    case KDelLine{}:
      Out{[], True{}, Idle{None{}}}
    case KEnter{}:
      Out{[], True{}, Idle{Some{Space{}}}}
    case KTab{}:
      Out{[], True{}, Idle{Some{Space{}}}}
    case KEsc{}:
      Out{[], True{}, Idle{None{}}}
    case KArrow{d}:
      Out{[], True{}, Idle{None{}}}
    case KOther{}:
      Out{[], True{}, Idle{None{}}}

def end_session(m: Mode) -> Out:
  match m:
    case Idle{last}:
      Out{[], False{}, Idle{last}}
    case Comp{+q}:
      Out{[Ins{snoc(q)}], False{}, Idle{query_last(q)}}

def prepend_pass(a: Act, o: Out) -> Out:
  match o:
    case Out{acts, p, m}:
      Out{a <> acts, p, m}

def commit_pass(conv: Bool, +q: List<&2, Ch>, k: Key) -> Out:
  prepend_pass(Ins{snoc(q)}, idle(conv, query_last(q), k, CUnknown{}))

def choose(+e: Nat) -> Out:
  Out{[Ins{[Emo{e}]}], False{}, Idle{Some{Emo{e}}}}

def close_with(r: Maybe<&2, Nat>, q: List<&2, Ch>) -> Out:
  match r:
    case Some{e}:
      choose(e)
    case None{}:
      Out{[Ins{Colon{} <> snoc(q)}], False{}, Idle{Some{Colon{}}}}

def close_shortcode(conv: Bool, dict: List<&2, Entry>, q: List<&2, Ch>) -> Out:
  match q:
    case Nil{}:
      prepend_pass(Ins{[Colon{}]}, idle(conv, Some{Colon{}}, KChar{Colon{}}, CChar{Colon{}}))
    case Con{+h, +t}:
      close_with(resolve(dict, h <> t), h <> t)

def comp_char(conv: Bool, dict: List<&2, Entry>, +q: List<&2, Ch>, c: Ch) -> Out:
  match c:
    case Colon{}:
      close_shortcode(conv, dict, q)
    case Space{}:
      commit_pass(conv, q, KChar{Space{}})
    case Open{n}:
      commit_pass(conv, q, KChar{Open{n}})
    case Apos{}:
      Out{[Mark{snoc(Apos{} <> q)}], False{}, Comp{Apos{} <> q}}
    case Name{+n}:
      Out{[Mark{snoc(Name{n} <> q)}], False{}, Comp{Name{n} <> q}}
    case Plain{n}:
      commit_pass(conv, q, KChar{Plain{n}})
    case Emo{n}:
      commit_pass(conv, q, KChar{Emo{n}})

def comp_back(q: List<&2, Ch>) -> Out:
  match q:
    case Nil{}:
      Out{[Ins{[]}], False{}, Idle{None{}}}
    case Con{h, +t}:
      Out{[Mark{snoc(t)}], False{}, Comp{t}}

def comp_enter(conv: Bool, sel: Maybe<&2, Nat>, +q: List<&2, Ch>) -> Out:
  match sel q:
    case Some{e} h <> t:
      choose(e)
    case _ _:
      commit_pass(conv, q, KEnter{})

def comp_move(conv: Bool, has: Bool, +q: List<&2, Ch>, k: Key) -> Out:
  match has q:
    case True{} h <> t:
      Out{[], False{}, Comp{q}}
    case _ _:
      commit_pass(conv, q, k)

def comp(conv: Bool, dict: List<&2, Entry>, +q: List<&2, Ch>, k: Key, sel: Maybe<&2, Nat>, has: Bool) -> Out:
  match k:
    case KChar{c}:
      comp_char(conv, dict, q, c)
    case KText{s}:
      commit_pass(conv, q, KText{s})
    case KPaste{s}:
      commit_pass(conv, q, KPaste{s})
    case KBack{}:
      comp_back(q)
    case KDelWord{}:
      Out{[Ins{[]}], False{}, Idle{None{}}}
    case KDelLine{}:
      Out{[Ins{[]}], False{}, Idle{None{}}}
    case KEnter{}:
      comp_enter(conv, sel, q)
    case KTab{}:
      comp_move(conv, has, q, KTab{})
    case KArrow{d}:
      comp_move(conv, has, q, KArrow{d})
    case KEsc{}:
      end_session(Comp{q})
    case KOther{}:
      commit_pass(conv, q, KOther{})

def step(conv: Bool, dict: List<&2, Entry>, m: Mode, k: Key, ctx: Ctx, sel: Maybe<&2, Nat>, has: Bool) -> Out:
  match m:
    case Idle{last}:
      idle(conv, last, k, ctx)
    case Comp{q}:
      comp(conv, dict, q, k, sel, has)

def apply_act(d: Doc, a: Act) -> Doc:
  match d a:
    case Doc{b, m, af} Mark{s}:
      Doc{b, s, af}
    case Doc{b, m, af} Ins{s}:
      Doc{List.append(&2, Ch, s, b), [], af}

def apply(acts: List<&2, Act>, d: Doc) -> Doc:
  match acts:
    case Nil{}:
      d
    case a <> rest:
      apply(rest, apply_act(d, a))

def del_rest(b: List<&2, Ch>) -> List<&2, Ch>:
  match b:
    case Nil{}:
      []
    case Con{Space{}, t}:
      Space{} <> t
    case Con{h, t}:
      del_rest(t)

def del_word(b: List<&2, Ch>) -> List<&2, Ch>:
  match b:
    case Nil{}:
      []
    case Con{Space{}, t}:
      del_word(t)
    case Con{h, t}:
      del_rest(t)

def tail(b: List<&2, Ch>) -> List<&2, Ch>:
  match b:
    case Nil{}:
      []
    case h <> t:
      t

def pass_key(d: Doc, k: Key) -> Doc:
  match d k:
    case Doc{b, m, af} KChar{c}:
      Doc{c <> b, m, af}
    case Doc{b, m, af} KText{s}:
      Doc{List.append(&2, Ch, s, b), m, af}
    case Doc{b, m, af} KPaste{s}:
      Doc{List.append(&2, Ch, s, b), m, af}
    case Doc{b, m, af} KBack{}:
      Doc{tail(b), m, af}
    case Doc{b, m, af} KDelWord{}:
      Doc{del_word(b), m, af}
    case Doc{b, m, af} KDelLine{}:
      Doc{[], m, af}
    case Doc{b, m, af} KEnter{}:
      Doc{Space{} <> b, m, af}
    case Doc{b, m, af} KTab{}:
      Doc{Space{} <> b, m, af}
    case Doc{b, m, af} _:
      Doc{b, m, af}

def feed_pass(p: Bool, d: Doc, k: Key) -> Doc:
  match p:
    case True{}:
      pass_key(d, k)
    case False{}:
      d

def feed(d: Doc, o: Out, k: Key) -> Doc:
  match o:
    case Out{acts, p, m}:
      feed_pass(p, apply(acts, d), k)

def context_of(b: List<&2, Ch>) -> Ctx:
  match b:
    case Nil{}:
      CStart{}
    case h <> t:
      CChar{h}

def context(d: Doc) -> Ctx:
  match d:
    case Doc{b, m, af}:
      context_of(b)
