import Base
import ./Engine.bend as E

type TraceKey is Data:
  KeyPress{k: E.Key}
  ConvToggle{}

def name(c: Nat) -> E.Ch:
  E.Name{c}

def dict() -> List<&2, E.Entry>:
  [ E.Entry{[name(121n), name(111n), name(106n)], 0n}
  , E.Entry{[name(111n), name(106n)], 1n}
  , E.Entry{[name(101n), name(114n), name(105n), name(102n)], 2n}
  , E.Entry{[name(49n), name(43n)], 3n}
  ]

def emoji(id: Nat) -> String:
  match id:
    case 0n:
      "😂"
    case 1n:
      "🕹️"
    case 2n:
      "🔥"
    case 3n:
      "👍"
    case 1n+1n+1n+1n+p:
      "?"

def code(n: Nat) -> String:
  SCon{Chr{U32.from_nat(n)}, SNil{}}

def show_ch(c: E.Ch) -> String:
  match c:
    case E.Colon{}:
      ":"
    case E.Space{}:
      " "
    case E.Open{n}:
      code(n)
    case E.Apos{}:
      "'"
    case E.Name{n}:
      code(n)
    case E.Plain{n}:
      code(n)
    case E.Emo{n}:
      emoji(n)

def show_rev(xs: List<&2, E.Ch>, acc: String) -> String:
  match xs:
    case Nil{}:
      acc
    case h <> t:
      show_rev(t, show_ch(h) ++ acc)

def alphabet() -> List<&2, TraceKey>:
  [ KeyPress{E.KChar{E.Colon{}}}
  , KeyPress{E.KChar{name(106n)}}
  , KeyPress{E.KChar{name(111n)}}
  , KeyPress{E.KChar{name(121n)}}
  , KeyPress{E.KChar{name(120n)}}
  , KeyPress{E.KChar{E.Space{}}}
  , KeyPress{E.KBack{}}
  , ConvToggle{}
  ]

def key_label(k: TraceKey) -> String:
  match k:
    case KeyPress{E.KChar{c}}:
      show_ch(c)
    case KeyPress{E.KBack{}}:
      "<"
    case ConvToggle{}:
      "!"
    case _:
      "?"

def acts_of(o: E.Out) -> List<&2, E.Act>:
  match o:
    case E.Out{acts, p, m}:
      acts

def mode_of(o: E.Out) -> E.Mode:
  match o:
    case E.Out{acts, p, m}:
      m

def before_text(d: E.Doc) -> String:
  match d:
    case E.Doc{b, mk, af}:
      show_rev(b, "")

def final_text(m: E.Mode, d: E.Doc) -> String:
  before_text(E.apply(acts_of(E.end_session(m)), d))

def line(keys: String, m: E.Mode, d: E.Doc) -> String:
  keys ++ "\t" ++ final_text(m, d) ++ "\n"

def out_of(+conv: Bool, +m: E.Mode, +d: E.Doc, +k: E.Key) -> E.Out:
  E.step(conv, dict(), m, k, E.context(d), None{}, False{})

def next_conv(+conv: Bool, k: TraceKey) -> Bool:
  match k:
    case KeyPress{key}:
      conv
    case ConvToggle{}:
      Bool.not(conv)

def next_mode(+conv: Bool, +m: E.Mode, +d: E.Doc, k: TraceKey) -> E.Mode:
  match k:
    case KeyPress{+key}:
      mode_of(out_of(conv, m, d, key))
    case ConvToggle{}:
      m

def next_doc(+conv: Bool, +m: E.Mode, +d: E.Doc, k: TraceKey) -> E.Doc:
  match k:
    case KeyPress{+key}:
      E.feed(d, out_of(conv, m, d, key), key)
    case ConvToggle{}:
      d

def level(+fuel: Nat, ks: List<&2, TraceKey>, +keys: String, +conv: Bool, +m: E.Mode, +d: E.Doc, acc: String) -> String:
  match fuel ks:
    case _ Nil{}:
      acc
    case 0n Con{+k, rest}:
      line(keys ++ key_label(k), next_mode(conv, m, d, k), next_doc(conv, m, d, k)) ++ level(fuel, rest, keys, conv, m, d, acc)
    case 1n+p Con{+k, rest}:
      +conv2 = next_conv(conv, k)
      +m2 = next_mode(conv, m, d, k)
      +d2 = next_doc(conv, m, d, k)
      +keys2 = keys ++ key_label(k)
      line(keys2, m2, d2) ++ level(p, alphabet(), keys2, conv2, m2, d2, level(fuel, rest, keys, conv, m, d, acc))

def start() -> E.Doc:
  E.Doc{[E.Space{}, name(98n), name(97n)], [], [E.Space{}, name(99n), name(100n)]}

def main() -> IO(Unit):
  do IO<Unit>:
    IO.write(line("", E.Idle{None{}}, start()) ++ level(5n, alphabet(), "", True{}, E.Idle{None{}}, start(), ""))
