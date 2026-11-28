import Base

type Row is Data:
  Row{start: Nat, extra: Nat}

type Pos is Data:
  Pos{row: Nat, col: Nat}

type Dir is Data:
  Left{}
  Right{}
  Up{}
  Down{}

def chunk(s: Nat, +o: Nat) -> List<&2, Row>:
  match s:
    case 0n:
      []
    case 1n:
      [Row{o, 0n}]
    case 2n:
      [Row{o, 1n}]
    case 3n:
      [Row{o, 2n}]
    case 4n:
      [Row{o, 3n}]
    case 5n:
      [Row{o, 4n}]
    case 6n:
      [Row{o, 5n}]
    case 7n:
      [Row{o, 6n}]
    case 8n:
      [Row{o, 7n}]
    case 9n:
      [Row{o, 8n}]
    case 10n+p:
      Row{o, 8n} <> chunk(1n+p, Nat.add(o, 9n))

def rows_of(sections: List<&2, Nat>, +o: Nat) -> List<&2, Row>:
  match sections:
    case Nil{}:
      []
    case Con{+s, rest}:
      List.append(&2, Row, chunk(s, o), rows_of(rest, Nat.add(o, s)))

def total(sections: List<&2, Nat>) -> Nat:
  match sections:
    case Nil{}:
      0n
    case Con{s, rest}:
      Nat.add(s, total(rest))

def find_hit(hit: Bool, r: Nat, c: Nat, rest: Maybe<&2, Pos>) -> Maybe<&2, Pos>:
  match hit:
    case True{}:
      Some{Pos{r, c}}
    case False{}:
      rest

def find(rows: List<&2, Row>, +i: Nat, +r: Nat) -> Maybe<&2, Pos>:
  match rows:
    case Nil{}:
      None{}
    case Con{Row{+st, e}, rest}:
      find_hit(Nat.is_le(st, i) && Nat.is_lt(i, Nat.add(st, 1n+e)), r, Nat.sub(i, st), find(rest, i, 1n+r))

def nth(rows: List<&2, Row>, t: Nat) -> Maybe<&2, Row>:
  match rows t:
    case Nil{} _:
      None{}
    case Con{h, rest} 0n:
      Some{h}
    case Con{h, rest} 1n+p:
      nth(rest, p)

def target(up: Bool, r: Nat) -> Maybe<&2, Nat>:
  match up r:
    case True{} 0n:
      None{}
    case True{} 1n+p:
      Some{p}
    case False{} r:
      Some{1n+r}

def vert_row(m: Maybe<&2, Row>, sel: Nat, c: Nat) -> Nat:
  match m:
    case None{}:
      sel
    case Some{Row{st, e}}:
      Nat.add(st, Nat.min(c, e))

def vert_to(t: Maybe<&2, Nat>, rows: List<&2, Row>, sel: Nat, c: Nat) -> Nat:
  match t:
    case None{}:
      sel
    case Some{t}:
      vert_row(nth(rows, t), sel, c)

def vert_found(f: Maybe<&2, Pos>, rows: List<&2, Row>, sel: Nat, up: Bool) -> Nat:
  match f:
    case None{}:
      sel
    case Some{Pos{r, c}}:
      vert_to(target(up, r), rows, sel, c)

def vert(+rows: List<&2, Row>, +sel: Nat, up: Bool) -> Nat:
  vert_found(find(rows, sel, 0n), rows, sel, up)

def move(+rows: List<&2, Row>, count: Nat, +sel: Nat, d: Dir) -> Nat:
  match count:
    case 0n:
      sel
    case 1n+p:
      match d:
        case Left{}:
          Nat.sub(sel, 1n)
        case Right{}:
          Nat.min(p, 1n+sel)
        case Up{}:
          vert(rows, sel, True{})
        case Down{}:
          vert(rows, sel, False{})

def row_ok(r: Row, +n: Nat) -> Bool:
  match r:
    case Row{st, e}:
      Nat.is_le(Nat.add(st, 1n+e), n)

def rows_ok(rows: List<&2, Row>, +n: Nat) -> Bool:
  match rows:
    case Nil{}:
      True{}
    case Con{h, t}:
      row_ok(h, n) && rows_ok(t, n)

def below_has_row(m: Maybe<&2, Row>, c: Nat) -> Bool:
  match m:
    case None{}:
      False{}
    case Some{Row{st, e}}:
      Nat.is_le(c, e)

def below_has(f: Maybe<&2, Pos>, rows: List<&2, Row>) -> Bool:
  match f:
    case None{}:
      False{}
    case Some{Pos{r, c}}:
      below_has_row(nth(rows, 1n+r), c)

