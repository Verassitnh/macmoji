import Base
import ./Engine.bend as E
import ./Grid.bend as G
import ./LAWS.bend as Laws

law apply_keeps_after:
  for acts: List<&2, E.Act>
  for d: E.Doc
  {Laws.doc_after(E.apply(acts, d)) == Laws.doc_after(d) : List<&2, E.Ch>}

def apply_keeps_after(acts, d):
  match acts d:
    case Nil{} _:
      {==}
    case Con{E.Mark{s}, rest} E.Doc{b, m, af}:
      apply_keeps_after(rest, E.Doc{b, s, af})
    case Con{E.Ins{s}, rest} E.Doc{b, m, af}:
      apply_keeps_after(rest, E.Doc{List.append(&2, E.Ch, s, b), [], af})

law pass_keeps_after:
  for d: E.Doc
  for k: E.Key
  {Laws.doc_after(E.pass_key(d, k)) == Laws.doc_after(d) : List<&2, E.Ch>}

def pass_keeps_after(d, k):
  match d k:
    case E.Doc{b, m, af} E.KChar{c}:
      {==}
    case E.Doc{b, m, af} E.KText{s}:
      {==}
    case E.Doc{b, m, af} E.KPaste{s}:
      {==}
    case E.Doc{b, m, af} E.KBack{}:
      {==}
    case E.Doc{b, m, af} E.KDelWord{}:
      {==}
    case E.Doc{b, m, af} E.KDelLine{}:
      {==}
    case E.Doc{b, m, af} E.KEnter{}:
      {==}
    case E.Doc{b, m, af} E.KTab{}:
      {==}
    case E.Doc{b, m, af} E.KEsc{}:
      {==}
    case E.Doc{b, m, af} E.KArrow{dir}:
      {==}
    case E.Doc{b, m, af} E.KOther{}:
      {==}

def Laws.after_caret_untouched(d, o, k):
  match o:
    case E.Out{+acts, p, m}:
      match p:
        case False{}:
          apply_keeps_after(acts, d)
        case True{}:
          Equal.trans(List<&2, E.Ch>, Laws.doc_after(E.pass_key(E.apply(acts, d), k)), Laws.doc_after(E.apply(acts, d)), Laws.doc_after(d), pass_keeps_after(E.apply(acts, d), k), apply_keeps_after(acts, d))

def Laws.end_session_commits_marked(m, b, a):
  match m:
    case E.Idle{last}:
      {==}
    case E.Comp{q}:
      {==}

def Laws.end_session_idles(m):
  match m:
    case E.Idle{last}:
      {==}
    case E.Comp{q}:
      {==}

def ok1(+o: E.Out) -> Bool:
  Laws.implies(Laws.out_pass(o), E.is_idle(Laws.out_mode(o)))

law p1_start:
  for b: Bool
  {ok1(E.start_if(b)) == True{} : Bool}

def p1_start(b):
  match b:
    case True{}:
      {==}
    case False{}:
      {==}

law p1_idle:
  for conv: Bool
  for last: Maybe<&2, E.Ch>
  for k: E.Key
  for ctx: E.Ctx
  {ok1(E.idle(conv, last, k, ctx)) == True{} : Bool}

def p1_idle(conv, last, k, ctx):
  match k:
    case E.KChar{c}:
      match c:
        case E.Colon{}:
          p1_start(conv && E.can_start(E.before_caret(ctx, last)))
        case E.Space{}:
          {==}
        case E.Open{n}:
          {==}
        case E.Apos{}:
          {==}
        case E.Name{n}:
          {==}
        case E.Plain{n}:
          {==}
        case E.Emo{n}:
          {==}
    case E.KText{s}:
      {==}
    case E.KPaste{s}:
      {==}
    case E.KBack{}:
      {==}
    case E.KDelWord{}:
      {==}
    case E.KDelLine{}:
      {==}
    case E.KEnter{}:
      {==}
    case E.KTab{}:
      {==}
    case E.KEsc{}:
      {==}
    case E.KArrow{dir}:
      {==}
    case E.KOther{}:
      {==}

law p1_prepend_pass:
  for a: E.Act
  for o: E.Out
  {ok1(o) == True{} : Bool} -> {ok1(E.prepend_pass(a, o)) == True{} : Bool}

def p1_prepend_pass(a, o):
  match o:
    case E.Out{acts, p, m}:
      h => h

law p1_commit:
  for +conv: Bool
  for +q: List<&2, E.Ch>
  for +k: E.Key
  {ok1(E.commit_pass(conv, q, k)) == True{} : Bool}

def p1_commit(conv, q, k):
  p1_prepend_pass(E.Ins{E.snoc(q)}, E.idle(conv, E.query_last(q), k, E.CUnknown{}))(p1_idle(conv, E.query_last(q), k, E.CUnknown{}))

law p1_close_with:
  for r: Maybe<&2, Nat>
  for q: List<&2, E.Ch>
  {ok1(E.close_with(r, q)) == True{} : Bool}

def p1_close_with(r, q):
  match r:
    case Some{e}:
      {==}
    case None{}:
      {==}

law p1_close_shortcode:
  for +conv: Bool
  for dict: List<&2, E.Entry>
  for q: List<&2, E.Ch>
  {ok1(E.close_shortcode(conv, dict, q)) == True{} : Bool}

def p1_close_shortcode(conv, dict, q):
  match q:
    case Nil{}:
      p1_prepend_pass(E.Ins{[E.Colon{}]}, E.idle(conv, Some{E.Colon{}}, E.KChar{E.Colon{}}, E.CChar{E.Colon{}}))(p1_idle(conv, Some{E.Colon{}}, E.KChar{E.Colon{}}, E.CChar{E.Colon{}}))
    case Con{+h, +t}:
      p1_close_with(E.resolve(dict, h <> t), h <> t)

law p1_comp_char:
  for conv: Bool
  for dict: List<&2, E.Entry>
  for +q: List<&2, E.Ch>
  for c: E.Ch
  {ok1(E.comp_char(conv, dict, q, c)) == True{} : Bool}

def p1_comp_char(conv, dict, q, c):
  match c:
    case E.Colon{}:
      p1_close_shortcode(conv, dict, q)
    case E.Space{}:
      p1_commit(conv, q, E.KChar{E.Space{}})
    case E.Open{n}:
      p1_commit(conv, q, E.KChar{E.Open{n}})
    case E.Apos{}:
      {==}
    case E.Name{n}:
      {==}
    case E.Plain{n}:
      p1_commit(conv, q, E.KChar{E.Plain{n}})
    case E.Emo{n}:
      p1_commit(conv, q, E.KChar{E.Emo{n}})

law p1_comp_back:
  for q: List<&2, E.Ch>
  {ok1(E.comp_back(q)) == True{} : Bool}

def p1_comp_back(q):
  match q:
    case Nil{}:
      {==}
    case Con{h, t}:
      {==}

law p1_comp_enter:
  for conv: Bool
  for sel: Maybe<&2, Nat>
  for +q: List<&2, E.Ch>
  {ok1(E.comp_enter(conv, sel, q)) == True{} : Bool}

def p1_comp_enter(conv, sel, q):
  match sel q:
    case Some{e} Con{h, t}:
      {==}
    case Some{e} Nil{}:
      p1_commit(conv, [], E.KEnter{})
    case None{} Nil{}:
      p1_commit(conv, [], E.KEnter{})
    case None{} Con{+h, +t}:
      p1_commit(conv, h <> t, E.KEnter{})

law p1_comp_move:
  for conv: Bool
  for has: Bool
  for +q: List<&2, E.Ch>
  for +k: E.Key
  {ok1(E.comp_move(conv, has, q, k)) == True{} : Bool}

def p1_comp_move(conv, has, q, k):
  match has q:
    case True{} Con{h, t}:
      {==}
    case True{} Nil{}:
      p1_commit(conv, [], k)
    case False{} Nil{}:
      p1_commit(conv, [], k)
    case False{} Con{+h, +t}:
      p1_commit(conv, h <> t, k)

law p1_comp:
  for conv: Bool
  for dict: List<&2, E.Entry>
  for +q: List<&2, E.Ch>
  for k: E.Key
  for sel: Maybe<&2, Nat>
  for has: Bool
  {ok1(E.comp(conv, dict, q, k, sel, has)) == True{} : Bool}

def p1_comp(conv, dict, q, k, sel, has):
  match k:
    case E.KChar{c}:
      p1_comp_char(conv, dict, q, c)
    case E.KText{s}:
      p1_commit(conv, q, E.KText{s})
    case E.KPaste{s}:
      p1_commit(conv, q, E.KPaste{s})
    case E.KBack{}:
      p1_comp_back(q)
    case E.KDelWord{}:
      {==}
    case E.KDelLine{}:
      {==}
    case E.KEnter{}:
      p1_comp_enter(conv, sel, q)
    case E.KTab{}:
      p1_comp_move(conv, has, q, E.KTab{})
    case E.KArrow{dir}:
      p1_comp_move(conv, has, q, E.KArrow{dir})
    case E.KEsc{}:
      {==}
    case E.KOther{}:
      p1_commit(conv, q, E.KOther{})

def Laws.pass_only_when_idle(conv, dict, m, k, ctx, sel, has):
  match m:
    case E.Idle{last}:
      p1_idle(conv, last, k, ctx)
    case E.Comp{q}:
      p1_comp(conv, dict, q, k, sel, has)

def Synced(o: E.Out, d: E.Doc) -> Type:
  {Laws.doc_marked(E.apply(Laws.out_acts(o), d)) == E.marked(Laws.out_mode(o)) : List<&2, E.Ch>}

law q2_start:
  for b: Bool
  for bf: List<&2, E.Ch>
  for a: List<&2, E.Ch>
  Synced(E.start_if(b), E.Doc{bf, [], a})

def q2_start(b, bf, a):
  match b:
    case True{}:
      {==}
    case False{}:
      {==}

law q2_idle:
  for conv: Bool
  for last: Maybe<&2, E.Ch>
  for k: E.Key
  for ctx: E.Ctx
  for bf: List<&2, E.Ch>
  for a: List<&2, E.Ch>
  Synced(E.idle(conv, last, k, ctx), E.Doc{bf, [], a})

def q2_idle(conv, last, k, ctx, bf, a):
  match k:
    case E.KChar{c}:
      match c:
        case E.Colon{}:
          q2_start(conv && E.can_start(E.before_caret(ctx, last)), bf, a)
        case E.Space{}:
          {==}
        case E.Open{n}:
          {==}
        case E.Apos{}:
          {==}
        case E.Name{n}:
          {==}
        case E.Plain{n}:
          {==}
        case E.Emo{n}:
          {==}
    case E.KText{s}:
      {==}
    case E.KPaste{s}:
      {==}
    case E.KBack{}:
      {==}
    case E.KDelWord{}:
      {==}
    case E.KDelLine{}:
      {==}
    case E.KEnter{}:
      {==}
    case E.KTab{}:
      {==}
    case E.KEsc{}:
      {==}
    case E.KArrow{dir}:
      {==}
    case E.KOther{}:
      {==}

law q2_prepend_pass:
  for s: List<&2, E.Ch>
  for o: E.Out
  for bf: List<&2, E.Ch>
  for mk: List<&2, E.Ch>
  for a: List<&2, E.Ch>
  Synced(o, E.Doc{List.append(&2, E.Ch, s, bf), [], a}) -> Synced(E.prepend_pass(E.Ins{s}, o), E.Doc{bf, mk, a})

def q2_prepend_pass(s, o, bf, mk, a):
  match o:
    case E.Out{acts, p, m}:
      h => h

law q2_commit:
  for +conv: Bool
  for +q: List<&2, E.Ch>
  for +k: E.Key
  for +bf: List<&2, E.Ch>
  for +a: List<&2, E.Ch>
  Synced(E.commit_pass(conv, q, k), E.Doc{bf, E.snoc(q), a})

def q2_commit(conv, q, k, bf, a):
  q2_prepend_pass(E.snoc(q), E.idle(conv, E.query_last(q), k, E.CUnknown{}), bf, E.snoc(q), a)(q2_idle(conv, E.query_last(q), k, E.CUnknown{}, List.append(&2, E.Ch, E.snoc(q), bf), a))

law q2_close_with:
  for r: Maybe<&2, Nat>
  for q: List<&2, E.Ch>
  for bf: List<&2, E.Ch>
  for a: List<&2, E.Ch>
  Synced(E.close_with(r, q), E.Doc{bf, E.snoc(q), a})

def q2_close_with(r, q, bf, a):
  match r:
    case Some{e}:
      {==}
    case None{}:
      {==}

law q2_close_shortcode:
  for +conv: Bool
  for dict: List<&2, E.Entry>
  for q: List<&2, E.Ch>
  for +bf: List<&2, E.Ch>
  for +a: List<&2, E.Ch>
  Synced(E.close_shortcode(conv, dict, q), E.Doc{bf, E.snoc(q), a})

def q2_close_shortcode(conv, dict, q, bf, a):
  match q:
    case Nil{}:
      q2_prepend_pass([E.Colon{}], E.idle(conv, Some{E.Colon{}}, E.KChar{E.Colon{}}, E.CChar{E.Colon{}}), bf, [E.Colon{}], a)(q2_idle(conv, Some{E.Colon{}}, E.KChar{E.Colon{}}, E.CChar{E.Colon{}}, List.append(&2, E.Ch, [E.Colon{}], bf), a))
    case Con{+h, +t}:
      q2_close_with(E.resolve(dict, h <> t), h <> t, bf, a)

law q2_comp_char:
  for conv: Bool
  for dict: List<&2, E.Entry>
  for +q: List<&2, E.Ch>
  for c: E.Ch
  for bf: List<&2, E.Ch>
  for a: List<&2, E.Ch>
  Synced(E.comp_char(conv, dict, q, c), E.Doc{bf, E.snoc(q), a})

def q2_comp_char(conv, dict, q, c, bf, a):
  match c:
    case E.Colon{}:
      q2_close_shortcode(conv, dict, q, bf, a)
    case E.Space{}:
      q2_commit(conv, q, E.KChar{E.Space{}}, bf, a)
    case E.Open{n}:
      q2_commit(conv, q, E.KChar{E.Open{n}}, bf, a)
    case E.Apos{}:
      {==}
    case E.Name{n}:
      {==}
    case E.Plain{n}:
      q2_commit(conv, q, E.KChar{E.Plain{n}}, bf, a)
    case E.Emo{n}:
      q2_commit(conv, q, E.KChar{E.Emo{n}}, bf, a)

law q2_comp_back:
  for q: List<&2, E.Ch>
  for bf: List<&2, E.Ch>
  for a: List<&2, E.Ch>
  Synced(E.comp_back(q), E.Doc{bf, E.snoc(q), a})

def q2_comp_back(q, bf, a):
  match q:
    case Nil{}:
      {==}
    case Con{h, t}:
      {==}

law q2_comp_enter:
  for conv: Bool
  for sel: Maybe<&2, Nat>
  for +q: List<&2, E.Ch>
  for bf: List<&2, E.Ch>
  for a: List<&2, E.Ch>
  Synced(E.comp_enter(conv, sel, q), E.Doc{bf, E.snoc(q), a})

def q2_comp_enter(conv, sel, q, bf, a):
  match sel q:
    case Some{e} Con{h, t}:
      {==}
    case Some{e} Nil{}:
      q2_commit(conv, [], E.KEnter{}, bf, a)
    case None{} Nil{}:
      q2_commit(conv, [], E.KEnter{}, bf, a)
    case None{} Con{+h, +t}:
      q2_commit(conv, h <> t, E.KEnter{}, bf, a)

law q2_comp_move:
  for conv: Bool
  for has: Bool
  for +q: List<&2, E.Ch>
  for +k: E.Key
  for bf: List<&2, E.Ch>
  for a: List<&2, E.Ch>
  Synced(E.comp_move(conv, has, q, k), E.Doc{bf, E.snoc(q), a})

def q2_comp_move(conv, has, q, k, bf, a):
  match has q:
    case True{} Con{h, t}:
      {==}
    case True{} Nil{}:
      q2_commit(conv, [], k, bf, a)
    case False{} Nil{}:
      q2_commit(conv, [], k, bf, a)
    case False{} Con{+h, +t}:
      q2_commit(conv, h <> t, k, bf, a)

law q2_comp:
  for conv: Bool
  for dict: List<&2, E.Entry>
  for +q: List<&2, E.Ch>
  for k: E.Key
  for sel: Maybe<&2, Nat>
  for has: Bool
  for bf: List<&2, E.Ch>
  for a: List<&2, E.Ch>
  Synced(E.comp(conv, dict, q, k, sel, has), E.Doc{bf, E.snoc(q), a})

def q2_comp(conv, dict, q, k, sel, has, bf, a):
  match k:
    case E.KChar{c}:
      q2_comp_char(conv, dict, q, c, bf, a)
    case E.KText{s}:
      q2_commit(conv, q, E.KText{s}, bf, a)
    case E.KPaste{s}:
      q2_commit(conv, q, E.KPaste{s}, bf, a)
    case E.KBack{}:
      q2_comp_back(q, bf, a)
    case E.KDelWord{}:
      {==}
    case E.KDelLine{}:
      {==}
    case E.KEnter{}:
      q2_comp_enter(conv, sel, q, bf, a)
    case E.KTab{}:
      q2_comp_move(conv, has, q, E.KTab{}, bf, a)
    case E.KArrow{dir}:
      q2_comp_move(conv, has, q, E.KArrow{dir}, bf, a)
    case E.KEsc{}:
      {==}
    case E.KOther{}:
      q2_commit(conv, q, E.KOther{}, bf, a)

def Laws.marked_in_sync(conv, dict, m, k, ctx, sel, has, b, a):
  match m:
    case E.Idle{last}:
      q2_idle(conv, last, k, ctx, b, a)
    case E.Comp{q}:
      q2_comp(conv, dict, q, k, sel, has, b, a)

def disc(b: Bool) -> Type:
  match b:
    case False{}:
      Unit
    case True{}:
      Empty

law false_true:
  for e: {False{} == True{} : Bool}
  Empty

def false_true(e):
  %e : disc(_)
  Unit{}

law implies_intro:
  for p: Bool
  for -x: Bool
  ({p == True{} : Bool} -> {x == True{} : Bool}) -> {Laws.implies(p, x) == True{} : Bool}

def implies_intro(p, x):
  match p:
    case True{}:
      f => f({==})
    case False{}:
      f => {==}

law and_true:
  for x: Bool
  for -y: Bool
  {x == True{} : Bool} -> {y == True{} : Bool} -> {x && y == True{} : Bool}

def and_true(x, y):
  match x:
    case True{}:
      hx => hy => hy
    case False{}:
      hx => hy => Empty.absurd({False{} == True{} : Bool}, false_true(hx))

law raw_open_snoc:
  for t: List<&2, E.Ch>
  {Laws.all_names(t) == True{} : Bool} -> {Laws.raw_open(E.snoc(t)) == True{} : Bool}

def raw_open_snoc(t):
  match t:
    case Nil{}:
      h => {==}
    case Con{E.Name{n}, r}:
      h => raw_open_snoc(r)(h)
    case Con{E.Apos{}, r}:
      h => raw_open_snoc(r)(h)
    case Con{E.Colon{}, r}:
      h => Empty.absurd({Laws.raw_open(E.snoc(E.Colon{} <> r)) == True{} : Bool}, false_true(h))
    case Con{E.Space{}, r}:
      h => Empty.absurd({Laws.raw_open(E.snoc(E.Space{} <> r)) == True{} : Bool}, false_true(h))
    case Con{E.Open{n}, r}:
      h => Empty.absurd({Laws.raw_open(E.snoc(E.Open{n} <> r)) == True{} : Bool}, false_true(h))
    case Con{E.Plain{n}, r}:
      h => Empty.absurd({Laws.raw_open(E.snoc(E.Plain{n} <> r)) == True{} : Bool}, false_true(h))
    case Con{E.Emo{n}, r}:
      h => Empty.absurd({Laws.raw_open(E.snoc(E.Emo{n} <> r)) == True{} : Bool}, false_true(h))

law allowed_snoc:
  for q: List<&2, E.Ch>
  {Laws.all_names(q) == True{} : Bool} -> {Laws.allowed(E.snoc(q)) == True{} : Bool}

def allowed_snoc(q):
  match q:
    case Nil{}:
      h => {==}
    case Con{E.Name{n}, r}:
      h => raw_open_snoc(r)(h)
    case Con{E.Apos{}, r}:
      h => raw_open_snoc(r)(h)
    case Con{E.Colon{}, r}:
      h => Empty.absurd({Laws.allowed(E.snoc(E.Colon{} <> r)) == True{} : Bool}, false_true(h))
    case Con{E.Space{}, r}:
      h => Empty.absurd({Laws.allowed(E.snoc(E.Space{} <> r)) == True{} : Bool}, false_true(h))
    case Con{E.Open{n}, r}:
      h => Empty.absurd({Laws.allowed(E.snoc(E.Open{n} <> r)) == True{} : Bool}, false_true(h))
    case Con{E.Plain{n}, r}:
      h => Empty.absurd({Laws.allowed(E.snoc(E.Plain{n} <> r)) == True{} : Bool}, false_true(h))
    case Con{E.Emo{n}, r}:
      h => Empty.absurd({Laws.allowed(E.snoc(E.Emo{n} <> r)) == True{} : Bool}, false_true(h))

law r3_start:
  for b: Bool
  {Laws.all_allowed(Laws.out_acts(E.start_if(b))) == True{} : Bool}

def r3_start(b):
  match b:
    case True{}:
      {==}
    case False{}:
      {==}

law r3_idle:
  for conv: Bool
  for last: Maybe<&2, E.Ch>
  for k: E.Key
  for ctx: E.Ctx
  {Laws.all_allowed(Laws.out_acts(E.idle(conv, last, k, ctx))) == True{} : Bool}

def r3_idle(conv, last, k, ctx):
  match k:
    case E.KChar{c}:
      match c:
        case E.Colon{}:
          r3_start(conv && E.can_start(E.before_caret(ctx, last)))
        case E.Space{}:
          {==}
        case E.Open{n}:
          {==}
        case E.Apos{}:
          {==}
        case E.Name{n}:
          {==}
        case E.Plain{n}:
          {==}
        case E.Emo{n}:
          {==}
    case E.KText{s}:
      {==}
    case E.KPaste{s}:
      {==}
    case E.KBack{}:
      {==}
    case E.KDelWord{}:
      {==}
    case E.KDelLine{}:
      {==}
    case E.KEnter{}:
      {==}
    case E.KTab{}:
      {==}
    case E.KEsc{}:
      {==}
    case E.KArrow{dir}:
      {==}
    case E.KOther{}:
      {==}

law r3_prepend_pass:
  for +s: List<&2, E.Ch>
  for o: E.Out
  {Laws.allowed(s) == True{} : Bool} -> {Laws.all_allowed(Laws.out_acts(o)) == True{} : Bool} -> {Laws.all_allowed(Laws.out_acts(E.prepend_pass(E.Ins{s}, o))) == True{} : Bool}

def r3_prepend_pass(s, o):
  match o:
    case E.Out{+acts, p, m}:
      hs => ho => and_true(Laws.allowed(s), Laws.all_allowed(acts))(hs)(ho)

law r3_commit:
  for +conv: Bool
  for +q: List<&2, E.Ch>
  for +k: E.Key
  {Laws.all_names(q) == True{} : Bool} -> {Laws.all_allowed(Laws.out_acts(E.commit_pass(conv, q, k))) == True{} : Bool}

def r3_commit(conv, q, k):
  h => r3_prepend_pass(E.snoc(q), E.idle(conv, E.query_last(q), k, E.CUnknown{}))(allowed_snoc(q)(h))(r3_idle(conv, E.query_last(q), k, E.CUnknown{}))

law r3_prepend_colon:
  for o: E.Out
  {Laws.all_allowed(Laws.out_acts(o)) == True{} : Bool} -> {Laws.all_allowed(Laws.out_acts(E.prepend_pass(E.Ins{[E.Colon{}]}, o))) == True{} : Bool}

def r3_prepend_colon(o):
  match o:
    case E.Out{acts, p, m}:
      h => h

law r3_close_with:
  for r: Maybe<&2, Nat>
  for +h: E.Ch
  for +t: List<&2, E.Ch>
  {Laws.all_names(h <> t) == True{} : Bool} -> {Laws.all_allowed(Laws.out_acts(E.close_with(r, h <> t))) == True{} : Bool}

def r3_close_with(r, h, t):
  match r:
    case Some{e}:
      hq => {==}
    case None{}:
      hq => and_true(Laws.allowed(E.Colon{} <> E.snoc(h <> t)), True{})(raw_open_snoc(h <> t)(hq))({==})

law r3_close_shortcode:
  for +conv: Bool
  for dict: List<&2, E.Entry>
  for q: List<&2, E.Ch>
  {Laws.all_names(q) == True{} : Bool} -> {Laws.all_allowed(Laws.out_acts(E.close_shortcode(conv, dict, q))) == True{} : Bool}

def r3_close_shortcode(conv, dict, q):
  match q:
    case Nil{}:
      hq => r3_prepend_colon(E.idle(conv, Some{E.Colon{}}, E.KChar{E.Colon{}}, E.CChar{E.Colon{}}))(r3_idle(conv, Some{E.Colon{}}, E.KChar{E.Colon{}}, E.CChar{E.Colon{}}))
    case Con{+h, +t}:
      hq => r3_close_with(E.resolve(dict, h <> t), h, t)(hq)

law r3_back:
  for q: List<&2, E.Ch>
  {Laws.all_names(q) == True{} : Bool} -> {Laws.all_allowed(Laws.out_acts(E.comp_back(q))) == True{} : Bool}

def r3_back(q):
  match q:
    case Nil{}:
      hq => {==}
    case Con{h, t}:
      hq => {==}

law r3_enter:
  for conv: Bool
  for sel: Maybe<&2, Nat>
  for +q: List<&2, E.Ch>
  {Laws.all_names(q) == True{} : Bool} -> {Laws.all_allowed(Laws.out_acts(E.comp_enter(conv, sel, q))) == True{} : Bool}

def r3_enter(conv, sel, q):
  match sel q:
    case Some{e} Con{h, t}:
      hq => {==}
    case Some{e} Nil{}:
      r3_commit(conv, [], E.KEnter{})
    case None{} Nil{}:
      r3_commit(conv, [], E.KEnter{})
    case None{} Con{+h, +t}:
      r3_commit(conv, h <> t, E.KEnter{})

law r3_move:
  for conv: Bool
  for has: Bool
  for +q: List<&2, E.Ch>
  for +k: E.Key
  {Laws.all_names(q) == True{} : Bool} -> {Laws.all_allowed(Laws.out_acts(E.comp_move(conv, has, q, k))) == True{} : Bool}

def r3_move(conv, has, q, k):
  match has q:
    case True{} Con{h, t}:
      hq => {==}
    case True{} Nil{}:
      r3_commit(conv, [], k)
    case False{} Nil{}:
      r3_commit(conv, [], k)
    case False{} Con{+h, +t}:
      r3_commit(conv, h <> t, k)

law r3_comp:
  for conv: Bool
  for dict: List<&2, E.Entry>
  for +q: List<&2, E.Ch>
  for k: E.Key
  for sel: Maybe<&2, Nat>
  for has: Bool
  {Laws.all_names(q) == True{} : Bool} -> {Laws.all_allowed(Laws.out_acts(E.comp(conv, dict, q, k, sel, has))) == True{} : Bool}

def r3_comp(conv, dict, q, k, sel, has):
  match k:
    case E.KChar{c}:
      match c:
        case E.Colon{}:
          r3_close_shortcode(conv, dict, q)
        case E.Space{}:
          r3_commit(conv, q, E.KChar{E.Space{}})
        case E.Open{n}:
          r3_commit(conv, q, E.KChar{E.Open{n}})
        case E.Apos{}:
          hq => {==}
        case E.Name{n}:
          hq => {==}
        case E.Plain{n}:
          r3_commit(conv, q, E.KChar{E.Plain{n}})
        case E.Emo{n}:
          r3_commit(conv, q, E.KChar{E.Emo{n}})
    case E.KText{s}:
      r3_commit(conv, q, E.KText{s})
    case E.KPaste{s}:
      r3_commit(conv, q, E.KPaste{s})
    case E.KBack{}:
      r3_back(q)
    case E.KDelWord{}:
      hq => {==}
    case E.KDelLine{}:
      hq => {==}
    case E.KEnter{}:
      r3_enter(conv, sel, q)
    case E.KTab{}:
      r3_move(conv, has, q, E.KTab{})
    case E.KArrow{dir}:
      r3_move(conv, has, q, E.KArrow{dir})
    case E.KEsc{}:
      hq => and_true(Laws.allowed(E.snoc(q)), True{})(allowed_snoc(q)(hq))({==})
    case E.KOther{}:
      r3_commit(conv, q, E.KOther{})

def Laws.inserts_allowed(conv, dict, m, k, ctx, sel, has):
  match m:
    case E.Idle{last}:
      r3_idle(conv, last, k, ctx)
    case E.Comp{+q}:
      implies_intro(Laws.all_names(q), Laws.all_allowed(Laws.out_acts(E.comp(conv, dict, q, k, sel, has))))(r3_comp(conv, dict, q, k, sel, has))

law w_start:
  for b: Bool
  {Laws.wf(Laws.out_mode(E.start_if(b))) == True{} : Bool}

def w_start(b):
  match b:
    case True{}:
      {==}
    case False{}:
      {==}

law w_idle:
  for conv: Bool
  for last: Maybe<&2, E.Ch>
  for k: E.Key
  for ctx: E.Ctx
  {Laws.wf(Laws.out_mode(E.idle(conv, last, k, ctx))) == True{} : Bool}

def w_idle(conv, last, k, ctx):
  match k:
    case E.KChar{c}:
      match c:
        case E.Colon{}:
          w_start(conv && E.can_start(E.before_caret(ctx, last)))
        case E.Space{}:
          {==}
        case E.Open{n}:
          {==}
        case E.Apos{}:
          {==}
        case E.Name{n}:
          {==}
        case E.Plain{n}:
          {==}
        case E.Emo{n}:
          {==}
    case E.KText{s}:
      {==}
    case E.KPaste{s}:
      {==}
    case E.KBack{}:
      {==}
    case E.KDelWord{}:
      {==}
    case E.KDelLine{}:
      {==}
    case E.KEnter{}:
      {==}
    case E.KTab{}:
      {==}
    case E.KEsc{}:
      {==}
    case E.KArrow{dir}:
      {==}
    case E.KOther{}:
      {==}

law w_prepend_pass:
  for a: E.Act
  for o: E.Out
  {Laws.wf(Laws.out_mode(o)) == True{} : Bool} -> {Laws.wf(Laws.out_mode(E.prepend_pass(a, o))) == True{} : Bool}

def w_prepend_pass(a, o):
  match o:
    case E.Out{acts, p, m}:
      h => h

law w_commit:
  for +conv: Bool
  for +q: List<&2, E.Ch>
  for +k: E.Key
  {Laws.wf(Laws.out_mode(E.commit_pass(conv, q, k))) == True{} : Bool}

def w_commit(conv, q, k):
  w_prepend_pass(E.Ins{E.snoc(q)}, E.idle(conv, E.query_last(q), k, E.CUnknown{}))(w_idle(conv, E.query_last(q), k, E.CUnknown{}))

law w_close_with:
  for r: Maybe<&2, Nat>
  for q: List<&2, E.Ch>
  {Laws.wf(Laws.out_mode(E.close_with(r, q))) == True{} : Bool}

def w_close_with(r, q):
  match r:
    case Some{e}:
      {==}
    case None{}:
      {==}

law w_close_shortcode:
  for +conv: Bool
  for dict: List<&2, E.Entry>
  for q: List<&2, E.Ch>
  {Laws.wf(Laws.out_mode(E.close_shortcode(conv, dict, q))) == True{} : Bool}

def w_close_shortcode(conv, dict, q):
  match q:
    case Nil{}:
      w_prepend_pass(E.Ins{[E.Colon{}]}, E.idle(conv, Some{E.Colon{}}, E.KChar{E.Colon{}}, E.CChar{E.Colon{}}))(w_idle(conv, Some{E.Colon{}}, E.KChar{E.Colon{}}, E.CChar{E.Colon{}}))
    case Con{+h, +t}:
      w_close_with(E.resolve(dict, h <> t), h <> t)

law w_back:
  for q: List<&2, E.Ch>
  {Laws.all_names(q) == True{} : Bool} -> {Laws.wf(Laws.out_mode(E.comp_back(q))) == True{} : Bool}

def w_back(q):
  match q:
    case Nil{}:
      h => {==}
    case Con{E.Name{n}, t}:
      h => h
    case Con{E.Apos{}, t}:
      h => h
    case Con{E.Colon{}, t}:
      h => Empty.absurd({Laws.all_names(t) == True{} : Bool}, false_true(h))
    case Con{E.Space{}, t}:
      h => Empty.absurd({Laws.all_names(t) == True{} : Bool}, false_true(h))
    case Con{E.Open{n}, t}:
      h => Empty.absurd({Laws.all_names(t) == True{} : Bool}, false_true(h))
    case Con{E.Plain{n}, t}:
      h => Empty.absurd({Laws.all_names(t) == True{} : Bool}, false_true(h))
    case Con{E.Emo{n}, t}:
      h => Empty.absurd({Laws.all_names(t) == True{} : Bool}, false_true(h))

law w_enter:
  for conv: Bool
  for sel: Maybe<&2, Nat>
  for +q: List<&2, E.Ch>
  {Laws.all_names(q) == True{} : Bool} -> {Laws.wf(Laws.out_mode(E.comp_enter(conv, sel, q))) == True{} : Bool}

def w_enter(conv, sel, q):
  match sel q:
    case Some{e} Con{h, t}:
      hq => {==}
    case Some{e} Nil{}:
      hq => w_commit(conv, [], E.KEnter{})
    case None{} Nil{}:
      hq => w_commit(conv, [], E.KEnter{})
    case None{} Con{+h, +t}:
      hq => w_commit(conv, h <> t, E.KEnter{})

law w_move:
  for conv: Bool
  for has: Bool
  for +q: List<&2, E.Ch>
  for +k: E.Key
  {Laws.all_names(q) == True{} : Bool} -> {Laws.wf(Laws.out_mode(E.comp_move(conv, has, q, k))) == True{} : Bool}

def w_move(conv, has, q, k):
  match has q:
    case True{} Con{h, t}:
      hq => hq
    case True{} Nil{}:
      hq => w_commit(conv, [], k)
    case False{} Nil{}:
      hq => w_commit(conv, [], k)
    case False{} Con{+h, +t}:
      hq => w_commit(conv, h <> t, k)

law w_comp:
  for conv: Bool
  for dict: List<&2, E.Entry>
  for +q: List<&2, E.Ch>
  for k: E.Key
  for sel: Maybe<&2, Nat>
  for has: Bool
  {Laws.all_names(q) == True{} : Bool} -> {Laws.wf(Laws.out_mode(E.comp(conv, dict, q, k, sel, has))) == True{} : Bool}

def w_comp(conv, dict, q, k, sel, has):
  match k:
    case E.KChar{c}:
      match c:
        case E.Colon{}:
          hq => w_close_shortcode(conv, dict, q)
        case E.Space{}:
          hq => w_commit(conv, q, E.KChar{E.Space{}})
        case E.Open{n}:
          hq => w_commit(conv, q, E.KChar{E.Open{n}})
        case E.Apos{}:
          hq => hq
        case E.Name{n}:
          hq => hq
        case E.Plain{n}:
          hq => w_commit(conv, q, E.KChar{E.Plain{n}})
        case E.Emo{n}:
          hq => w_commit(conv, q, E.KChar{E.Emo{n}})
    case E.KText{s}:
      hq => w_commit(conv, q, E.KText{s})
    case E.KPaste{s}:
      hq => w_commit(conv, q, E.KPaste{s})
    case E.KBack{}:
      w_back(q)
    case E.KDelWord{}:
      hq => {==}
    case E.KDelLine{}:
      hq => {==}
    case E.KEnter{}:
      w_enter(conv, sel, q)
    case E.KTab{}:
      w_move(conv, has, q, E.KTab{})
    case E.KArrow{dir}:
      w_move(conv, has, q, E.KArrow{dir})
    case E.KEsc{}:
      hq => {==}
    case E.KOther{}:
      hq => w_commit(conv, q, E.KOther{})

def Laws.query_stays_names(conv, dict, m, k, ctx, sel, has):
  match m:
    case E.Idle{last}:
      w_idle(conv, last, k, ctx)
    case E.Comp{+q}:
      implies_intro(Laws.all_names(q), Laws.wf(Laws.out_mode(E.comp(conv, dict, q, k, sel, has))))(w_comp(conv, dict, q, k, sel, has))

type St is Data:
  SIdle{last: Maybe<&2, E.Ch>, b: List<&2, E.Ch>}
  SComp{q: List<&2, E.Ch>, b: List<&2, E.Ch>}

def eng_mode(s: St) -> E.Mode:
  match s:
    case SIdle{last, b}:
      E.Idle{last}
    case SComp{q, b}:
      E.Comp{q}

def eng_doc(s: St, a: List<&2, E.Ch>) -> E.Doc:
  match s:
    case SIdle{last, b}:
      E.Doc{b, [], a}
    case SComp{+q, b}:
      E.Doc{b, E.snoc(q), a}

def ref_of(s: St) -> Laws.Ref:
  match s:
    case SIdle{last, b}:
      Laws.Ref{b, None{}}
    case SComp{+q, b}:
      Laws.Ref{List.append(&2, E.Ch, E.snoc(q), b), Some{List.length(&2, E.Ch, q)}}

def st_wf(s: St) -> Bool:
  match s:
    case SIdle{last, b}:
      True{}
    case SComp{q, b}:
      Laws.all_names(q)

def next_start(ok: Bool, b: List<&2, E.Ch>) -> St:
  match ok:
    case True{}:
      SComp{[], b}
    case False{}:
      SIdle{Some{E.Colon{}}, E.Colon{} <> b}

def next_idle_char(c: E.Ch, +b: List<&2, E.Ch>) -> St:
  match c:
    case E.Colon{}:
      next_start(E.can_start(Laws.head_of(b)), b)
    case E.Space{}:
      SIdle{Some{E.Space{}}, E.Space{} <> b}
    case E.Open{+n}:
      SIdle{Some{E.Open{n}}, E.Open{n} <> b}
    case E.Apos{}:
      SIdle{Some{E.Apos{}}, E.Apos{} <> b}
    case E.Name{+n}:
      SIdle{Some{E.Name{n}}, E.Name{n} <> b}
    case E.Plain{+n}:
      SIdle{Some{E.Plain{n}}, E.Plain{n} <> b}
    case E.Emo{+n}:
      SIdle{Some{E.Emo{n}}, E.Emo{n} <> b}

def next_resolved(r: Maybe<&2, Nat>, +q: List<&2, E.Ch>, b: List<&2, E.Ch>) -> St:
  match r:
    case Some{+e}:
      SIdle{Some{E.Emo{e}}, E.Emo{e} <> b}
    case None{}:
      SIdle{Some{E.Colon{}}, E.Colon{} <> List.append(&2, E.Ch, E.snoc(q), b)}

def next_close(dict: List<&2, E.Entry>, q: List<&2, E.Ch>, b: List<&2, E.Ch>) -> St:
  match q:
    case Nil{}:
      SComp{[], E.Colon{} <> b}
    case Con{+h, +t}:
      next_resolved(E.resolve(dict, h <> t), h <> t, b)

def next_comp_char(dict: List<&2, E.Entry>, +q: List<&2, E.Ch>, +b: List<&2, E.Ch>, c: E.Ch) -> St:
  match c:
    case E.Colon{}:
      next_close(dict, q, b)
    case E.Space{}:
      SIdle{Some{E.Space{}}, E.Space{} <> List.append(&2, E.Ch, E.snoc(q), b)}
    case E.Open{+n}:
      SIdle{Some{E.Open{n}}, E.Open{n} <> List.append(&2, E.Ch, E.snoc(q), b)}
    case E.Apos{}:
      SComp{E.Apos{} <> q, b}
    case E.Name{n}:
      SComp{E.Name{n} <> q, b}
    case E.Plain{+n}:
      SIdle{Some{E.Plain{n}}, E.Plain{n} <> List.append(&2, E.Ch, E.snoc(q), b)}
    case E.Emo{+n}:
      SIdle{Some{E.Emo{n}}, E.Emo{n} <> List.append(&2, E.Ch, E.snoc(q), b)}

def next_comp_back(q: List<&2, E.Ch>, b: List<&2, E.Ch>) -> St:
  match q:
    case Nil{}:
      SIdle{None{}, b}
    case Con{h, t}:
      SComp{t, b}

def next(dict: List<&2, E.Entry>, s: St, k: Laws.TKey) -> St:
  match s k:
    case SIdle{last, b} Laws.TChar{c}:
      next_idle_char(c, b)
    case SIdle{last, b} Laws.TBack{}:
      SIdle{None{}, E.tail(b)}
    case SComp{q, b} Laws.TChar{c}:
      next_comp_char(dict, q, b, c)
    case SComp{q, b} Laws.TBack{}:
      next_comp_back(q, b)

def O_of(+dict: List<&2, E.Entry>, +s: St, +k: Laws.TKey, +a: List<&2, E.Ch>) -> E.Out:
  E.step(True{}, dict, eng_mode(s), Laws.to_key(k), E.context(eng_doc(s, a)), None{}, False{})

law take_snoc:
  for t: List<&2, E.Ch>
  for +b: List<&2, E.Ch>
  {List.take(&2, E.Ch, List.append(&2, E.Ch, E.snoc(t), b), List.length(&2, E.Ch, t)) == t : List<&2, E.Ch>}

def take_snoc(t, b):
  match t:
    case Nil{}:
      {==}
    case Con{+x, +r}:
      %take_snoc(r, b) : {x <> List.take(&2, E.Ch, List.append(&2, E.Ch, E.snoc(r), b), List.length(&2, E.Ch, r)) == x <> _ : List<&2, E.Ch>}
      {==}

law drop_snoc:
  for t: List<&2, E.Ch>
  for b: List<&2, E.Ch>
  {List.drop(&2, E.Ch, List.append(&2, E.Ch, E.snoc(t), b), 1n+List.length(&2, E.Ch, t)) == b : List<&2, E.Ch>}

def drop_snoc(t, b):
  match t b:
    case Nil{} Nil{}:
      {==}
    case Nil{} Con{x, r}:
      {==}
    case Con{x, r} b:
      drop_snoc(r, b)

law s1_start:
  for x: Bool
  for b: List<&2, E.Ch>
  {Laws.out_mode(E.start_if(x)) == eng_mode(next_start(x, b)) : E.Mode}

def s1_start(x, b):
  match x:
    case True{}:
      {==}
    case False{}:
      {==}

law s2_start:
  for x: Bool
  for b: List<&2, E.Ch>
  for a: List<&2, E.Ch>
  {E.feed(E.Doc{b, [], a}, E.start_if(x), E.KChar{E.Colon{}}) == eng_doc(next_start(x, b), a) : E.Doc}

def s2_start(x, b, a):
  match x:
    case True{}:
      {==}
    case False{}:
      {==}

law s3_start:
  for x: Bool
  for b: List<&2, E.Ch>
  {Laws.ref_open(x, b) == ref_of(next_start(x, b)) : Laws.Ref}

def s3_start(x, b):
  match x:
    case True{}:
      {==}
    case False{}:
      {==}

law s1_res:
  for r: Maybe<&2, Nat>
  for q: List<&2, E.Ch>
  for b: List<&2, E.Ch>
  {Laws.out_mode(E.close_with(r, q)) == eng_mode(next_resolved(r, q, b)) : E.Mode}

def s1_res(r, q, b):
  match r:
    case Some{e}:
      {==}
    case None{}:
      {==}

law s2_res:
  for r: Maybe<&2, Nat>
  for q: List<&2, E.Ch>
  for b: List<&2, E.Ch>
  for a: List<&2, E.Ch>
  {E.feed(E.Doc{b, E.snoc(q), a}, E.close_with(r, q), E.KChar{E.Colon{}}) == eng_doc(next_resolved(r, q, b), a) : E.Doc}

def s2_res(r, q, b, a):
  match r:
    case Some{e}:
      {==}
    case None{}:
      {==}

law s3_res:
  for r: Maybe<&2, Nat>
  for +h: E.Ch
  for +t: List<&2, E.Ch>
  for +b: List<&2, E.Ch>
  {Laws.ref_resolved(r, 1n+List.length(&2, E.Ch, t), h <> List.append(&2, E.Ch, E.snoc(t), b)) == ref_of(next_resolved(r, h <> t, b)) : Laws.Ref}

def s3_res(r, h, t, b):
  match r:
    case Some{+e}:
      %drop_snoc(t, b) : {Laws.Ref{E.Emo{e} <> List.drop(&2, E.Ch, List.append(&2, E.Ch, E.snoc(t), b), 1n+List.length(&2, E.Ch, t)), None{}} == Laws.Ref{E.Emo{e} <> _, None{}} : Laws.Ref}
      {==}
    case None{}:
      {==}

law s1_idle_colon:
  for +dict: List<&2, E.Entry>
  for +last: Maybe<&2, E.Ch>
  for b: List<&2, E.Ch>
  for +a: List<&2, E.Ch>
  {Laws.out_mode(O_of(dict, SIdle{last, b}, Laws.TChar{E.Colon{}}, a)) == eng_mode(next(dict, SIdle{last, b}, Laws.TChar{E.Colon{}})) : E.Mode}

def s1_idle_colon(dict, last, b, a):
  match b:
    case Nil{}:
      {==}
    case Con{+x, +r}:
      s1_start(E.can_start(Some{x}), x <> r)

law s2_idle_colon:
  for +dict: List<&2, E.Entry>
  for +last: Maybe<&2, E.Ch>
  for b: List<&2, E.Ch>
  for +a: List<&2, E.Ch>
  {E.feed(eng_doc(SIdle{last, b}, a), O_of(dict, SIdle{last, b}, Laws.TChar{E.Colon{}}, a), E.KChar{E.Colon{}}) == eng_doc(next(dict, SIdle{last, b}, Laws.TChar{E.Colon{}}), a) : E.Doc}

def s2_idle_colon(dict, last, b, a):
  match b:
    case Nil{}:
      {==}
    case Con{+x, +r}:
      s2_start(E.can_start(Some{x}), x <> r, a)

law s1_comp_colon:
  for +dict: List<&2, E.Entry>
  for q: List<&2, E.Ch>
  for +b: List<&2, E.Ch>
  for +a: List<&2, E.Ch>
  {Laws.out_mode(O_of(dict, SComp{q, b}, Laws.TChar{E.Colon{}}, a)) == eng_mode(next(dict, SComp{q, b}, Laws.TChar{E.Colon{}})) : E.Mode}

def s1_comp_colon(dict, q, b, a):
  match q:
    case Nil{}:
      {==}
    case Con{+h, +t}:
      s1_res(E.resolve(dict, h <> t), h <> t, b)

law s2_comp_colon:
  for +dict: List<&2, E.Entry>
  for q: List<&2, E.Ch>
  for +b: List<&2, E.Ch>
  for +a: List<&2, E.Ch>
  {E.feed(eng_doc(SComp{q, b}, a), O_of(dict, SComp{q, b}, Laws.TChar{E.Colon{}}, a), E.KChar{E.Colon{}}) == eng_doc(next(dict, SComp{q, b}, Laws.TChar{E.Colon{}}), a) : E.Doc}

def s2_comp_colon(dict, q, b, a):
  match q:
    case Nil{}:
      {==}
    case Con{+h, +t}:
      s2_res(E.resolve(dict, h <> t), h <> t, b, a)

law s3_comp_colon:
  for +dict: List<&2, E.Entry>
  for q: List<&2, E.Ch>
  for +b: List<&2, E.Ch>
  {Laws.ref_type(dict, ref_of(SComp{q, b}), Laws.TChar{E.Colon{}}) == ref_of(next(dict, SComp{q, b}, Laws.TChar{E.Colon{}})) : Laws.Ref}

def s3_comp_colon(dict, q, b):
  match q:
    case Nil{}:
      {==}
    case Con{+h, +t}:
      %Equal.sym(List<&2, E.Ch>, List.take(&2, E.Ch, List.append(&2, E.Ch, E.snoc(t), b), List.length(&2, E.Ch, t)), t, take_snoc(t, b)) : {Laws.ref_resolved(E.resolve(dict, h <> _), 1n+List.length(&2, E.Ch, t), h <> List.append(&2, E.Ch, E.snoc(t), b)) == ref_of(next_resolved(E.resolve(dict, h <> t), h <> t, b)) : Laws.Ref}
      s3_res(E.resolve(dict, h <> t), h, t, b)

law s1_comp_back:
  for +dict: List<&2, E.Entry>
  for q: List<&2, E.Ch>
  for +b: List<&2, E.Ch>
  for +a: List<&2, E.Ch>
  {Laws.out_mode(O_of(dict, SComp{q, b}, Laws.TBack{}, a)) == eng_mode(next(dict, SComp{q, b}, Laws.TBack{})) : E.Mode}

def s1_comp_back(dict, q, b, a):
  match q:
    case Nil{}:
      {==}
    case Con{h, t}:
      {==}

law s2_comp_back:
  for +dict: List<&2, E.Entry>
  for q: List<&2, E.Ch>
  for +b: List<&2, E.Ch>
  for +a: List<&2, E.Ch>
  {E.feed(eng_doc(SComp{q, b}, a), O_of(dict, SComp{q, b}, Laws.TBack{}, a), E.KBack{}) == eng_doc(next(dict, SComp{q, b}, Laws.TBack{}), a) : E.Doc}

def s2_comp_back(dict, q, b, a):
  match q:
    case Nil{}:
      {==}
    case Con{h, t}:
      {==}

law s3_comp_back:
  for +dict: List<&2, E.Entry>
  for q: List<&2, E.Ch>
  for +b: List<&2, E.Ch>
  {Laws.ref_type(dict, ref_of(SComp{q, b}), Laws.TBack{}) == ref_of(next(dict, SComp{q, b}, Laws.TBack{})) : Laws.Ref}

def s3_comp_back(dict, q, b):
  match q:
    case Nil{}:
      {==}
    case Con{h, t}:
      {==}

law idle_back_ref:
  for +dict: List<&2, E.Entry>
  for +last: Maybe<&2, E.Ch>
  for b: List<&2, E.Ch>
  {Laws.ref_type(dict, ref_of(SIdle{last, b}), Laws.TBack{}) == ref_of(next(dict, SIdle{last, b}, Laws.TBack{})) : Laws.Ref}

def idle_back_ref(dict, last, b):
  match b:
    case Nil{}:
      {==}
    case Con{x, r}:
      {==}

law s1:
  for +dict: List<&2, E.Entry>
  for s: St
  for k: Laws.TKey
  for +a: List<&2, E.Ch>
  {Laws.out_mode(O_of(dict, s, k, a)) == eng_mode(next(dict, s, k)) : E.Mode}

def s1(dict, s, k, a):
  match s k:
    case SIdle{+last, +b} Laws.TChar{c}:
      match c:
        case E.Colon{}:
          s1_idle_colon(dict, last, b, a)
        case E.Space{}:
          {==}
        case E.Open{n}:
          {==}
        case E.Apos{}:
          {==}
        case E.Name{n}:
          {==}
        case E.Plain{n}:
          {==}
        case E.Emo{n}:
          {==}
    case SIdle{last, b} Laws.TBack{}:
      {==}
    case SComp{+q, +b} Laws.TChar{c}:
      match c:
        case E.Colon{}:
          s1_comp_colon(dict, q, b, a)
        case E.Space{}:
          {==}
        case E.Open{n}:
          {==}
        case E.Apos{}:
          {==}
        case E.Name{n}:
          {==}
        case E.Plain{n}:
          {==}
        case E.Emo{n}:
          {==}
    case SComp{q, b} Laws.TBack{}:
      s1_comp_back(dict, q, b, a)

law s2:
  for +dict: List<&2, E.Entry>
  for s: St
  for k: Laws.TKey
  for +a: List<&2, E.Ch>
  {E.feed(eng_doc(s, a), O_of(dict, s, k, a), Laws.to_key(k)) == eng_doc(next(dict, s, k), a) : E.Doc}

def s2(dict, s, k, a):
  match s k:
    case SIdle{+last, +b} Laws.TChar{c}:
      match c:
        case E.Colon{}:
          s2_idle_colon(dict, last, b, a)
        case E.Space{}:
          {==}
        case E.Open{n}:
          {==}
        case E.Apos{}:
          {==}
        case E.Name{n}:
          {==}
        case E.Plain{n}:
          {==}
        case E.Emo{n}:
          {==}
    case SIdle{last, b} Laws.TBack{}:
      {==}
    case SComp{+q, +b} Laws.TChar{c}:
      match c:
        case E.Colon{}:
          s2_comp_colon(dict, q, b, a)
        case E.Space{}:
          {==}
        case E.Open{n}:
          {==}
        case E.Apos{}:
          {==}
        case E.Name{n}:
          {==}
        case E.Plain{n}:
          {==}
        case E.Emo{n}:
          {==}
    case SComp{q, b} Laws.TBack{}:
      s2_comp_back(dict, q, b, a)

law s3:
  for +dict: List<&2, E.Entry>
  for s: St
  for k: Laws.TKey
  {Laws.ref_type(dict, ref_of(s), k) == ref_of(next(dict, s, k)) : Laws.Ref}

def s3(dict, s, k):
  match s k:
    case SIdle{last, +b} Laws.TChar{c}:
      match c:
        case E.Colon{}:
          s3_start(E.can_start(Laws.head_of(b)), b)
        case E.Space{}:
          {==}
        case E.Open{n}:
          {==}
        case E.Apos{}:
          {==}
        case E.Name{n}:
          {==}
        case E.Plain{n}:
          {==}
        case E.Emo{n}:
          {==}
    case SIdle{last, b} Laws.TBack{}:
      idle_back_ref(dict, last, b)
    case SComp{+q, +b} Laws.TChar{c}:
      match c:
        case E.Colon{}:
          s3_comp_colon(dict, q, b)
        case E.Space{}:
          {==}
        case E.Open{n}:
          {==}
        case E.Apos{}:
          {==}
        case E.Name{n}:
          {==}
        case E.Plain{n}:
          {==}
        case E.Emo{n}:
          {==}
    case SComp{q, b} Laws.TBack{}:
      s3_comp_back(dict, q, b)

law s4_start:
  for x: Bool
  for b: List<&2, E.Ch>
  {st_wf(next_start(x, b)) == True{} : Bool}

def s4_start(x, b):
  match x:
    case True{}:
      {==}
    case False{}:
      {==}

law s4_res:
  for r: Maybe<&2, Nat>
  for q: List<&2, E.Ch>
  for b: List<&2, E.Ch>
  {st_wf(next_resolved(r, q, b)) == True{} : Bool}

def s4_res(r, q, b):
  match r:
    case Some{e}:
      {==}
    case None{}:
      {==}

law s4_close:
  for dict: List<&2, E.Entry>
  for q: List<&2, E.Ch>
  for b: List<&2, E.Ch>
  {st_wf(next_close(dict, q, b)) == True{} : Bool}

def s4_close(dict, q, b):
  match q:
    case Nil{}:
      {==}
    case Con{+h, +t}:
      s4_res(E.resolve(dict, h <> t), h <> t, b)

law s4_back:
  for q: List<&2, E.Ch>
  for b: List<&2, E.Ch>
  {Laws.all_names(q) == True{} : Bool} -> {st_wf(next_comp_back(q, b)) == True{} : Bool}

def s4_back(q, b):
  match q:
    case Nil{}:
      h => {==}
    case Con{E.Name{n}, t}:
      h => h
    case Con{E.Apos{}, t}:
      h => h
    case Con{E.Colon{}, t}:
      h => Empty.absurd({Laws.all_names(t) == True{} : Bool}, false_true(h))
    case Con{E.Space{}, t}:
      h => Empty.absurd({Laws.all_names(t) == True{} : Bool}, false_true(h))
    case Con{E.Open{n}, t}:
      h => Empty.absurd({Laws.all_names(t) == True{} : Bool}, false_true(h))
    case Con{E.Plain{n}, t}:
      h => Empty.absurd({Laws.all_names(t) == True{} : Bool}, false_true(h))
    case Con{E.Emo{n}, t}:
      h => Empty.absurd({Laws.all_names(t) == True{} : Bool}, false_true(h))

law s4:
  for dict: List<&2, E.Entry>
  for s: St
  for k: Laws.TKey
  {st_wf(s) == True{} : Bool} -> {st_wf(next(dict, s, k)) == True{} : Bool}

def s4(dict, s, k):
  match s k:
    case SIdle{last, +b} Laws.TChar{c}:
      match c:
        case E.Colon{}:
          h => s4_start(E.can_start(Laws.head_of(b)), b)
        case E.Space{}:
          h => {==}
        case E.Open{n}:
          h => {==}
        case E.Apos{}:
          h => {==}
        case E.Name{n}:
          h => {==}
        case E.Plain{n}:
          h => {==}
        case E.Emo{n}:
          h => {==}
    case SIdle{last, b} Laws.TBack{}:
      h => {==}
    case SComp{q, b} Laws.TChar{c}:
      match c:
        case E.Colon{}:
          h => s4_close(dict, q, b)
        case E.Space{}:
          h => {==}
        case E.Open{n}:
          h => {==}
        case E.Apos{}:
          h => h
        case E.Name{n}:
          h => h
        case E.Plain{n}:
          h => {==}
        case E.Emo{n}:
          h => {==}
    case SComp{q, b} Laws.TBack{}:
      s4_back(q, b)

law run_rel:
  for keys: List<&2, Laws.TKey>
  for +dict: List<&2, E.Entry>
  for +s: St
  for +a: List<&2, E.Ch>
  for h: {st_wf(s) == True{} : Bool}
  {Laws.doc_before(Laws.engine_run(keys, dict, eng_mode(s), eng_doc(s, a))) == Laws.ref_run(keys, dict, ref_of(s)) : List<&2, E.Ch>}

def run_rel(keys, dict, s, a, h):
  match keys:
    case Nil{}:
      match s:
        case SIdle{last, b}:
          {==}
        case SComp{q, b}:
          {==}
    case Con{+k, rest}:
      %Equal.sym(E.Mode, Laws.out_mode(O_of(dict, s, k, a)), eng_mode(next(dict, s, k)), s1(dict, s, k, a)) : {Laws.doc_before(Laws.engine_run(rest, dict, _, E.feed(eng_doc(s, a), O_of(dict, s, k, a), Laws.to_key(k)))) == Laws.ref_run(rest, dict, Laws.ref_type(dict, ref_of(s), k)) : List<&2, E.Ch>}
      %Equal.sym(E.Doc, E.feed(eng_doc(s, a), O_of(dict, s, k, a), Laws.to_key(k)), eng_doc(next(dict, s, k), a), s2(dict, s, k, a)) : {Laws.doc_before(Laws.engine_run(rest, dict, eng_mode(next(dict, s, k)), _)) == Laws.ref_run(rest, dict, Laws.ref_type(dict, ref_of(s), k)) : List<&2, E.Ch>}
      %Equal.sym(Laws.Ref, Laws.ref_type(dict, ref_of(s), k), ref_of(next(dict, s, k)), s3(dict, s, k)) : {Laws.doc_before(Laws.engine_run(rest, dict, eng_mode(next(dict, s, k)), eng_doc(next(dict, s, k), a))) == Laws.ref_run(rest, dict, _) : List<&2, E.Ch>}
      run_rel(rest, dict, next(dict, s, k), a, s4(dict, s, k)(h))

def Laws.matches_reference_editor(keys, dict, b, a):
  run_rel(keys, dict, SIdle{None{}, b}, a, {==})

law and_left:
  for x: Bool
  for -y: Bool
  {x && y == True{} : Bool} -> {x == True{} : Bool}

def and_left(x, y):
  match x:
    case True{}:
      h => {==}
    case False{}:
      h => Empty.absurd({False{} == True{} : Bool}, false_true(h))

law and_right:
  for x: Bool
  for -y: Bool
  {x && y == True{} : Bool} -> {y == True{} : Bool}

def and_right(x, y):
  match x:
    case True{}:
      h => h
    case False{}:
      h => Empty.absurd({y == True{} : Bool}, false_true(h))

law le_refl:
  for x: Nat
  {Nat.is_le(x, x) == True{} : Bool}

def le_refl(x):
  match x:
    case 0n:
      {==}
    case 1n+p:
      le_refl(p)

law le_zero:
  for x: Nat
  {Nat.is_le(0n, x) == True{} : Bool}

def le_zero(x):
  match x:
    case 0n:
      {==}
    case 1n+p:
      {==}

law le_trans:
  for a: Nat
  for b: Nat
  for c: Nat
  {Nat.is_le(a, b) == True{} : Bool} -> {Nat.is_le(b, c) == True{} : Bool} -> {Nat.is_le(a, c) == True{} : Bool}

def le_trans(a, b, c):
  match a b c:
    case 0n b c:
      hab => hbc => le_zero(c)
    case 1n+ap 0n c:
      hab => hbc => Empty.absurd({Nat.is_le(1n+ap, c) == True{} : Bool}, false_true(hab))
    case 1n+ap 1n+bp 0n:
      hab => hbc => Empty.absurd({Nat.is_le(1n+ap, 0n) == True{} : Bool}, false_true(hbc))
    case 1n+ap 1n+bp 1n+cp:
      le_trans(ap, bp, cp)

law lt_le_trans:
  for a: Nat
  for b: Nat
  for c: Nat
  {Nat.is_lt(a, b) == True{} : Bool} -> {Nat.is_le(b, c) == True{} : Bool} -> {Nat.is_lt(a, c) == True{} : Bool}

def lt_le_trans(a, b, c):
  match a b c:
    case a 0n c:
      hab => hbc => Empty.absurd({Nat.is_lt(a, c) == True{} : Bool}, false_true(hab))
    case a 1n+bp 0n:
      hab => hbc => Empty.absurd({Nat.is_lt(a, 0n) == True{} : Bool}, false_true(hbc))
    case 0n 1n+bp 1n+cp:
      hab => hbc => {==}
    case 1n+ap 1n+bp 1n+cp:
      lt_le_trans(ap, bp, cp)

law lt_succ_of_le:
  for x: Nat
  for e: Nat
  {Nat.is_le(x, e) == True{} : Bool} -> {Nat.is_lt(x, 1n+e) == True{} : Bool}

def lt_succ_of_le(x, e):
  match x e:
    case 0n e:
      h => {==}
    case 1n+xp 0n:
      h => Empty.absurd({Nat.is_lt(1n+xp, 1n) == True{} : Bool}, false_true(h))
    case 1n+xp 1n+ep:
      lt_succ_of_le(xp, ep)

law lt_pred:
  for x: Nat
  for n: Nat
  {Nat.is_lt(1n+x, n) == True{} : Bool} -> {Nat.is_lt(x, n) == True{} : Bool}

def lt_pred(x, n):
  match x n:
    case x 0n:
      h => Empty.absurd({Nat.is_lt(x, 0n) == True{} : Bool}, false_true(h))
    case 0n 1n+np:
      h => {==}
    case 1n+xp 1n+np:
      lt_pred(xp, np)

law sub1_lt:
  for sel: Nat
  for n: Nat
  {Nat.is_lt(sel, n) == True{} : Bool} -> {Nat.is_lt(Nat.sub(sel, 1n), n) == True{} : Bool}

def sub1_lt(sel, n):
  match sel:
    case 0n:
      h => h
    case 1n:
      lt_pred(0n, n)
    case 2n+p:
      lt_pred(1n+p, n)

law min_le:
  for c: Nat
  for e: Nat
  {Nat.is_le(Nat.min(c, e), e) == True{} : Bool}

def min_le(c, e):
  match c e:
    case 0n e:
      le_zero(e)
    case 1n+cp 0n:
      {==}
    case 1n+cp 1n+ep:
      min_le(cp, ep)

law min_lt_succ:
  for p: Nat
  for y: Nat
  {Nat.is_lt(Nat.min(p, y), 1n+p) == True{} : Bool}

def min_lt_succ(p, y):
  match p y:
    case 0n y:
      {==}
    case 1n+pp 0n:
      {==}
    case 1n+pp 1n+yp:
      min_lt_succ(pp, yp)

law add_lt:
  for st: Nat
  for x: Nat
  for e: Nat
  {Nat.is_le(x, e) == True{} : Bool} -> {Nat.is_lt(Nat.add(st, x), Nat.add(st, 1n+e)) == True{} : Bool}

def add_lt(st, x, e):
  match st:
    case 0n:
      lt_succ_of_le(x, e)
    case 1n+p:
      add_lt(p, x, e)

law le_add_l:
  for o: Nat
  for a: Nat
  for b: Nat
  {Nat.is_le(a, b) == True{} : Bool} -> {Nat.is_le(Nat.add(o, a), Nat.add(o, b)) == True{} : Bool}

def le_add_l(o, a, b):
  match o:
    case 0n:
      h => h
    case 1n+p:
      le_add_l(p, a, b)

law le_add_r:
  for s: Nat
  for t: Nat
  {Nat.is_le(s, Nat.add(s, t)) == True{} : Bool}

def le_add_r(s, t):
  match s:
    case 0n:
      le_zero(t)
    case 1n+p:
      le_add_r(p, t)

law add_assoc:
  for a: Nat
  for +b: Nat
  for +c: Nat
  {Nat.add(Nat.add(a, b), c) == Nat.add(a, Nat.add(b, c)) : Nat}

def add_assoc(a, b, c):
  match a:
    case 0n:
      {==}
    case 1n+p:
      %add_assoc(p, b, c) : {1n+Nat.add(Nat.add(p, b), c) == 1n+_ : Nat}
      {==}

def opt_ok(m: Maybe<&2, G.Row>, +n: Nat) -> Bool:
  match m:
    case None{}:
      True{}
    case Some{r}:
      G.row_ok(r, n)

law nth_ok:
  for rows: List<&2, G.Row>
  for t: Nat
  for +n: Nat
  {G.rows_ok(rows, n) == True{} : Bool} -> {opt_ok(G.nth(rows, t), n) == True{} : Bool}

def nth_ok(rows, t, n):
  match rows t:
    case Nil{} t:
      h => {==}
    case Con{+r, rest} 0n:
      h => and_left(G.row_ok(r, n), G.rows_ok(rest, n))(h)
    case Con{+r, +rest} 1n+p:
      h => nth_ok(rest, p, n)(and_right(G.row_ok(r, n), G.rows_ok(rest, n))(h))

law vert_row_ok:
  for m: Maybe<&2, G.Row>
  for sel: Nat
  for +c: Nat
  for +n: Nat
  {opt_ok(m, n) == True{} : Bool} -> {Nat.is_lt(sel, n) == True{} : Bool} -> {Nat.is_lt(G.vert_row(m, sel, c), n) == True{} : Bool}

def vert_row_ok(m, sel, c, n):
  match m:
    case None{}:
      hm => hs => hs
    case Some{G.Row{+st, +e}}:
      hm => hs => lt_le_trans(Nat.add(st, Nat.min(c, e)), Nat.add(st, 1n+e), n)(add_lt(st, Nat.min(c, e), e)(min_le(c, e)))(hm)

law vert_to_ok:
  for t: Maybe<&2, Nat>
  for +rows: List<&2, G.Row>
  for +sel: Nat
  for +c: Nat
  for +n: Nat
  {G.rows_ok(rows, n) == True{} : Bool} -> {Nat.is_lt(sel, n) == True{} : Bool} -> {Nat.is_lt(G.vert_to(t, rows, sel, c), n) == True{} : Bool}

def vert_to_ok(t, rows, sel, c, n):
  match t:
    case None{}:
      hr => hs => hs
    case Some{+i}:
      hr => hs => vert_row_ok(G.nth(rows, i), sel, c, n)(nth_ok(rows, i, n)(hr))(hs)

law vert_found_ok:
  for f: Maybe<&2, G.Pos>
  for +rows: List<&2, G.Row>
  for +sel: Nat
  for up: Bool
  for +n: Nat
  {G.rows_ok(rows, n) == True{} : Bool} -> {Nat.is_lt(sel, n) == True{} : Bool} -> {Nat.is_lt(G.vert_found(f, rows, sel, up), n) == True{} : Bool}

def vert_found_ok(f, rows, sel, up, n):
  match f:
    case None{}:
      hr => hs => hs
    case Some{G.Pos{r, c}}:
      vert_to_ok(G.target(up, r), rows, sel, c, n)

law move_ok:
  for +rows: List<&2, G.Row>
  for n: Nat
  for +sel: Nat
  for d: G.Dir
  {G.rows_ok(rows, n) == True{} : Bool} -> {Nat.is_lt(sel, n) == True{} : Bool} -> {Nat.is_lt(G.move(rows, n, sel, d), n) == True{} : Bool}

def move_ok(rows, n, sel, d):
  match n:
    case 0n:
      hr => hs => hs
    case 1n+p:
      match d:
        case G.Left{}:
          hr => sub1_lt(sel, 1n+p)
        case G.Right{}:
          hr => hs => min_lt_succ(p, 1n+sel)
        case G.Up{}:
          vert_found_ok(G.find(rows, sel, 0n), rows, sel, True{}, 1n+p)
        case G.Down{}:
          vert_found_ok(G.find(rows, sel, 0n), rows, sel, False{}, 1n+p)

law append_ok:
  for xs: List<&2, G.Row>
  for ys: List<&2, G.Row>
  for +n: Nat
  {G.rows_ok(xs, n) == True{} : Bool} -> {G.rows_ok(ys, n) == True{} : Bool} -> {G.rows_ok(List.append(&2, G.Row, xs, ys), n) == True{} : Bool}

def append_ok(xs, ys, n):
  match xs:
    case Nil{}:
      hx => hy => hy
    case Con{+r, +rest}:
      +hx => hy => and_true(G.row_ok(r, n), G.rows_ok(List.append(&2, G.Row, rest, ys), n))(and_left(G.row_ok(r, n), G.rows_ok(rest, n))(hx))(append_ok(rest, ys, n)(and_right(G.row_ok(r, n), G.rows_ok(rest, n))(hx))(hy))

law weaken_ok:
  for xs: List<&2, G.Row>
  for +n: Nat
  for +m: Nat
  {G.rows_ok(xs, n) == True{} : Bool} -> {Nat.is_le(n, m) == True{} : Bool} -> {G.rows_ok(xs, m) == True{} : Bool}

def weaken_ok(xs, n, m):
  match xs:
    case Nil{}:
      hx => hnm => {==}
    case Con{G.Row{+st, +e}, +rest}:
      +hx => +hnm => and_true(Nat.is_le(Nat.add(st, 1n+e), m), G.rows_ok(rest, m))(le_trans(Nat.add(st, 1n+e), n, m)(and_left(Nat.is_le(Nat.add(st, 1n+e), n), G.rows_ok(rest, n))(hx))(hnm))(weaken_ok(rest, n, m)(and_right(Nat.is_le(Nat.add(st, 1n+e), n), G.rows_ok(rest, n))(hx))(hnm))

law chunk_ok:
  for +s: Nat
  for +o: Nat
  {G.rows_ok(G.chunk(s, o), Nat.add(o, s)) == True{} : Bool}

def chunk_ok(s, o):
  match s:
    case 0n:
      {==}
    case 1n:
      and_true(Nat.is_le(Nat.add(o, 1n), Nat.add(o, 1n)), True{})(le_refl(Nat.add(o, 1n)))({==})
    case 2n:
      and_true(Nat.is_le(Nat.add(o, 2n), Nat.add(o, 2n)), True{})(le_refl(Nat.add(o, 2n)))({==})
    case 3n:
      and_true(Nat.is_le(Nat.add(o, 3n), Nat.add(o, 3n)), True{})(le_refl(Nat.add(o, 3n)))({==})
    case 4n:
      and_true(Nat.is_le(Nat.add(o, 4n), Nat.add(o, 4n)), True{})(le_refl(Nat.add(o, 4n)))({==})
    case 5n:
      and_true(Nat.is_le(Nat.add(o, 5n), Nat.add(o, 5n)), True{})(le_refl(Nat.add(o, 5n)))({==})
    case 6n:
      and_true(Nat.is_le(Nat.add(o, 6n), Nat.add(o, 6n)), True{})(le_refl(Nat.add(o, 6n)))({==})
    case 7n:
      and_true(Nat.is_le(Nat.add(o, 7n), Nat.add(o, 7n)), True{})(le_refl(Nat.add(o, 7n)))({==})
    case 8n:
      and_true(Nat.is_le(Nat.add(o, 8n), Nat.add(o, 8n)), True{})(le_refl(Nat.add(o, 8n)))({==})
    case 9n:
      and_true(Nat.is_le(Nat.add(o, 9n), Nat.add(o, 9n)), True{})(le_refl(Nat.add(o, 9n)))({==})
    case 10n+p:
      %add_assoc(o, 9n, 1n+p) : {Nat.is_le(Nat.add(o, 9n), Nat.add(o, 10n+p)) && G.rows_ok(G.chunk(1n+p, Nat.add(o, 9n)), _) == True{} : Bool}
      and_true(Nat.is_le(Nat.add(o, 9n), Nat.add(o, 10n+p)), G.rows_ok(G.chunk(1n+p, Nat.add(o, 9n)), Nat.add(Nat.add(o, 9n), 1n+p)))(le_add_l(o, 9n, 10n+p)({==}))(chunk_ok(1n+p, Nat.add(o, 9n)))

law build_ok:
  for sections: List<&2, Nat>
  for +o: Nat
  {G.rows_ok(G.rows_of(sections, o), Nat.add(o, G.total(sections))) == True{} : Bool}

def build_ok(sections, o):
  match sections:
    case Nil{}:
      {==}
    case Con{+s, +rest}:
      %add_assoc(o, s, G.total(rest)) : {G.rows_ok(List.append(&2, G.Row, G.chunk(s, o), G.rows_of(rest, Nat.add(o, s))), _) == True{} : Bool}
      append_ok(G.chunk(s, o), G.rows_of(rest, Nat.add(o, s)), Nat.add(Nat.add(o, s), G.total(rest)))(weaken_ok(G.chunk(s, o), Nat.add(o, s), Nat.add(Nat.add(o, s), G.total(rest)))(chunk_ok(s, o))(le_add_r(Nat.add(o, s), G.total(rest))))(build_ok(rest, Nat.add(o, s)))

def Laws.grid_selection_in_bounds(sections, sel, d):
  move_ok(G.rows_of(sections, 0n), G.total(sections), sel, d)(build_ok(sections, 0n))

def Laws.grid_down_then_up():
  {==}

law k_start:
  for x: Bool
  for b: List<&2, E.Ch>
  for a: List<&2, E.Ch>
  {Laws.visible(E.feed(E.Doc{b, [], a}, E.start_if(x), E.KChar{E.Colon{}})) == E.Colon{} <> b : List<&2, E.Ch>}

def k_start(x, b, a):
  match x:
    case True{}:
      {==}
    case False{}:
      {==}

law k_res:
  for r: Maybe<&2, Nat>
  for q: List<&2, E.Ch>
  for b: List<&2, E.Ch>
  for a: List<&2, E.Ch>
  {Laws.visible(E.feed(E.Doc{b, E.snoc(q), a}, E.close_with(r, q), E.KChar{E.Colon{}})) == Laws.expect_resolved(r, q, b) : List<&2, E.Ch>}

def k_res(r, q, b, a):
  match r:
    case Some{e}:
      {==}
    case None{}:
      {==}

law k_close:
  for conv: Bool
  for dict: List<&2, E.Entry>
  for q: List<&2, E.Ch>
  for +b: List<&2, E.Ch>
  for a: List<&2, E.Ch>
  {Laws.visible(E.feed(E.Doc{b, E.snoc(q), a}, E.close_shortcode(conv, dict, q), E.KChar{E.Colon{}})) == Laws.expect_close(dict, q, b) : List<&2, E.Ch>}

def k_close(conv, dict, q, b, a):
  match conv q:
    case True{} Nil{}:
      {==}
    case False{} Nil{}:
      {==}
    case conv Con{+h, +t}:
      k_res(E.resolve(dict, h <> t), h <> t, b, a)

def Laws.typed_character_kept(conv, dict, m, c, ctx, sel, has, b, a):
  match m:
    case E.Idle{last}:
      match c:
        case E.Colon{}:
          k_start(conv && E.can_start(E.before_caret(ctx, last)), b, a)
        case E.Space{}:
          {==}
        case E.Open{n}:
          {==}
        case E.Apos{}:
          {==}
        case E.Name{n}:
          {==}
        case E.Plain{n}:
          {==}
        case E.Emo{n}:
          {==}
    case E.Comp{+q}:
      match c:
        case E.Colon{}:
          k_close(conv, dict, q, b, a)
        case E.Space{}:
          {==}
        case E.Open{n}:
          {==}
        case E.Apos{}:
          {==}
        case E.Name{n}:
          {==}
        case E.Plain{n}:
          {==}
        case E.Emo{n}:
          {==}

def Laws.typed_text_kept(conv, dict, m, s, ctx, sel, has, b, a):
  match m:
    case E.Idle{last}:
      {==}
    case E.Comp{q}:
      {==}

def Laws.pasted_text_kept(conv, dict, m, s, ctx, sel, has, b, a):
  match m:
    case E.Idle{last}:
      {==}
    case E.Comp{q}:
      {==}

def Laws.idle_passes_keys(conv, last, k, ctx):
  match k:
    case E.KChar{c}:
      match c:
        case E.Colon{}:
          {==}
        case E.Space{}:
          {==}
        case E.Open{n}:
          {==}
        case E.Apos{}:
          {==}
        case E.Name{n}:
          {==}
        case E.Plain{n}:
          {==}
        case E.Emo{n}:
          {==}
    case E.KText{s}:
      {==}
    case E.KPaste{s}:
      {==}
    case E.KBack{}:
      {==}
    case E.KDelWord{}:
      {==}
    case E.KDelLine{}:
      {==}
    case E.KEnter{}:
      {==}
    case E.KTab{}:
      {==}
    case E.KEsc{}:
      {==}
    case E.KArrow{dir}:
      {==}
    case E.KOther{}:
      {==}
