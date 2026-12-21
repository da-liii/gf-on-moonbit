///|
/// Scheme object system for gf-on-moonbit.
///
/// Per `AGENTS.md`: a **full numeric tower is built in by default**, with no
/// "bignum mode" toggle. Exact integers are arbitrary precision and never
/// wrap around or silently degrade to flonums. This is the core correctness
/// constraint relative to goldfish, and it is encoded here from the first line
/// of the object system.
///
/// The numeric tower is layered (R7RS 6.2.4):
///
///   number ── complex ── real ── rational ── integer
///
/// Modelled as a MoonBit enum where each non-integer layer may hold an inner
/// value of a "more real" layer:
///
///   Integer(BigInt)               -- exact, arbitrary precision
///   Rational { num, den : BigInt } -- exact, den > 0, num/den in lowest terms
///   Flonum(Double)                -- inexact real
///   Complex { real, imag : Real } -- exact or inexact complex (imag != 0)
///
/// `Real` and `Number` are kept as the public entry types so that the layering
/// is explicit and the tower rules (exact+exact=exact, mixing with inexact
/// lifts to inexact) have a natural home. Arithmetic and simplification land
/// in later commits; this commit only fixes the representation and the
/// R7RS type predicates.

///|
/// Exact integer, represented as an arbitrary-precision `BigInt`.
/// Never wraps; `(expt 2 100)` stays exact.
pub(all) enum Integer {
  Integer(BigInt)
}

///|
/// Exact rational, in canonical form: `den > 0` and `num`/`den` coprime.
pub(all) struct Rational {
  num : BigInt
  den : BigInt
}

///|
/// Inexact real (IEEE-754 double). Distinct from exact rationals/integers.
pub(all) enum Flonum {
  Flonum(Double)
}

///|
/// A real number: one layer down the tower from `number`.
/// `integer?` / `rational?` / `real?` dispatch on this.
pub(all) enum Real {
  RInteger(Integer)
  RRational(Rational)
  RFlonum(Flonum)
}

///|
/// A (possibly complex) number. When `imag` is zero the value is real and is
/// stored as a `Real` instead, so `Complex` always has a non-zero imaginary
/// part. This keeps the tower canonical: `complex?` rejects reals.
pub(all) struct Complex {
  real : Real
  imag : Real // never a zero real number
}

///|
/// The top of the numeric tower.
pub(all) enum Number {
  NReal(Real)
  NComplex(Complex)
}

///|
/// Scheme procedure. Placeholder; closure / primitive / continuation
/// distinctions land in the evaluator commit.
pub(all) enum Procedure {
  Procedure // opaque placeholder
}

///|
/// Scheme port (input/output, text/binary). Placeholder.
pub(all) enum Port {
  Port // opaque placeholder
}

///|
/// Scheme promise (`delay`/`force`). Placeholder.
pub(all) enum Promise {
  Promise // opaque placeholder
}

///|
/// Scheme record (R7RS records). Placeholder.
pub(all) enum Record {
  Record // opaque placeholder
}

///|
/// Mutable Scheme vector. Placeholder; the evaluator will fill the backing
/// store.
pub(all) enum Vector {
  Vector // opaque placeholder
}

///|
/// Immutable bytevector. Placeholder.
pub(all) enum Bytevector {
  Bytevector // opaque placeholder
}

///|
/// A Scheme object.
///
/// Strings are Unicode code-point sequences (MoonBit `String`); char is a full
/// Unicode code point. See `AGENTS.md` section 1.2.
pub(all) enum SObj {
  // --- numeric tower (top first) ---
  Number(Number)
  // --- atoms ---
  Boolean(Bool)
  Char(Char)
  String(String)
  Symbol(String)
  // --- pairs & lists ---
  Null
  Pair(SObj, SObj)
  // --- aggregates (placeholders) ---
  Vector(Vector)
  Bytevector(Bytevector)
  // --- procedures & state (placeholders) ---
  Procedure(Procedure)
  Port(Port)
  Promise(Promise)
  Record(Record)
  // --- sentinel objects ---
  Eof
  Unspecified
}

// ---------------------------------------------------------------------------
// Constructors for the common atoms, kept tiny and explicit.
// ---------------------------------------------------------------------------

///|
pub fn sobj_boolean(b : Bool) -> SObj {
  Boolean(b)
}

///|
pub fn sobj_char(c : Char) -> SObj {
  Char(c)
}

///|
pub fn sobj_string(s : String) -> SObj {
  String(s)
}

///|
pub fn sobj_symbol(s : String) -> SObj {
  Symbol(s)
}

///|
pub fn sobj_null() -> SObj {
  Null
}

///|
pub fn sobj_eof() -> SObj {
  Eof
}

///|
pub fn sobj_unspecified() -> SObj {
  Unspecified
}

///|
pub fn sobj_pair(car : SObj, cdr : SObj) -> SObj {
  Pair(car, cdr)
}

///|
/// Construct an exact integer from a machine `Int`.
pub fn sobj_integer_i(i : Int32) -> SObj {
  Number(NReal(RInteger(Integer(BigInt::from_int(i)))))
}

///|
/// Construct an exact integer from a `BigInt`.
pub fn sobj_integer_b(b : BigInt) -> SObj {
  Number(NReal(RInteger(Integer(b))))
}

///|
/// Construct an inexact real (flonum).
pub fn sobj_flonum(d : Double) -> SObj {
  Number(NReal(RFlonum(Flonum(d))))
}

// ---------------------------------------------------------------------------
// R7RS type predicates (6.2 / 6.3 / 6.4). Number predicates honour the tower.
// ---------------------------------------------------------------------------

///|
/// `number?`
pub fn sobj_number_p(obj : SObj) -> Bool {
  match obj {
    Number(_) => true
    _ => false
  }
}

///|
/// `integer?` (any number whose value is an integer, exact or inexact).
pub fn sobj_integer_p(obj : SObj) -> Bool {
  match obj {
    Number(NReal(RInteger(_))) => true
    Number(NReal(RRational(r))) => rational_is_integer(r)
    Number(NReal(RFlonum(Flonum(d)))) => flonum_is_integer(d)
    Number(NComplex(_)) => false
    _ => false
  }
}

///|
/// `rational?`
pub fn sobj_rational_p(obj : SObj) -> Bool {
  match obj {
    Number(NReal(RInteger(_))) => true
    Number(NReal(RRational(_))) => true
    Number(NReal(RFlonum(Flonum(d)))) => flonum_is_rational(d) // finite => rational
    Number(NComplex(_)) => false
    _ => false
  }
}

///|
/// `real?`
pub fn sobj_real_p(obj : SObj) -> Bool {
  match obj {
    Number(NReal(_)) => true
    Number(NComplex(_)) => false
    _ => false
  }
}

///|
/// `complex?` (all numbers in R7RS are complex, but `complex?` is just `number?`).
pub fn sobj_complex_p(obj : SObj) -> Bool {
  sobj_number_p(obj)
}

///|
/// `exact?` -- the number has no inexact component.
pub fn sobj_exact_p(obj : SObj) -> Bool {
  match obj {
    Number(NReal(RInteger(_))) => true
    Number(NReal(RRational(_))) => true
    Number(NReal(RFlonum(_))) => false
    Number(NComplex(c)) => real_exact_p(c.real) && real_exact_p(c.imag)
    _ => false
  }
}

///|
/// `inexact?`
pub fn sobj_inexact_p(obj : SObj) -> Bool {
  match obj {
    Number(_) => !sobj_exact_p(obj)
    _ => false
  }
}

///|
/// `real?` restricted to exact reals.
fn real_exact_p(r : Real) -> Bool {
  match r {
    RInteger(_) => true
    RRational(_) => true
    RFlonum(_) => false
  }
}

// ---------------------------------------------------------------------------
// Small numeric helpers used by the predicates. Full arithmetic + GCD-based
// rational canonicalisation land in the next commit; here only what the type
// predicates need.
// ---------------------------------------------------------------------------

///|
/// A rational is an integer iff its (canonical, positive) denominator is 1.
fn rational_is_integer(r : Rational) -> Bool {
  r.den.equal_int(1)
}

///|
/// A flonum is an integer value iff it is finite and `floor == x`.
fn flonum_is_integer(d : Double) -> Bool {
  if flonum_is_nan(d) || flonum_is_infinite(d) {
    false
  } else if @double.floor(d) == d {
    true
  } else {
    false
  }
}

///| A flonum is a rational iff it is finite (IEEE finite doubles are always

///|
/// rational, being dyadic fractions).
fn flonum_is_rational(d : Double) -> Bool {
  !flonum_is_nan(d) && !flonum_is_infinite(d)
}

///|
/// NaN test via the canonical NaN constant (MoonBit core has no `is_nan`).
fn flonum_is_nan(d : Double) -> Bool {
  !(d == d) // NaN is the only double unequal to itself
}

///|
/// Infinity test via the canonical constants.
fn flonum_is_infinite(d : Double) -> Bool {
  d == @double.infinity || d == @double.neg_infinity
}

// ---------------------------------------------------------------------------
// Non-numeric type predicates.
// ---------------------------------------------------------------------------

///|
/// `boolean?`
pub fn sobj_boolean_p(obj : SObj) -> Bool {
  match obj {
    Boolean(_) => true
    _ => false
  }
}

///|
/// `char?`
pub fn sobj_char_p(obj : SObj) -> Bool {
  match obj {
    Char(_) => true
    _ => false
  }
}

///|
/// `string?`
pub fn sobj_string_p(obj : SObj) -> Bool {
  match obj {
    String(_) => true
    _ => false
  }
}

///|
/// `symbol?`
pub fn sobj_symbol_p(obj : SObj) -> Bool {
  match obj {
    Symbol(_) => true
    _ => false
  }
}

///|
/// `null?`
pub fn sobj_null_p(obj : SObj) -> Bool {
  match obj {
    Null => true
    _ => false
  }
}

///|
/// `pair?`
pub fn sobj_pair_p(obj : SObj) -> Bool {
  match obj {
    Pair(_) => true
    _ => false
  }
}

///|
/// `list?` -- a proper list is `()` or a chain of pairs ending in `()`.
pub fn sobj_list_p(obj : SObj) -> Bool {
  // Naive proper-list check; safe against finite input. Cycles (only
  // constructible via mutation, not yet implemented) are out of scope.
  let mut cur = obj
  let mut count = 0
  let limit = 1 << 20 // generous bound; real evaluator uses a tortoise/hare cycle check
  while true {
    match cur {
      Null => return true
      Pair(_, cdr) => {
        count = count + 1
        if count > limit {
          return false
        }
        cur = cdr
      }
      _ => return false
    }
  }
  false
}

///|
/// `procedure?`
pub fn sobj_procedure_p(obj : SObj) -> Bool {
  match obj {
    Procedure(_) => true
    _ => false
  }
}

///|
/// `vector?`
pub fn sobj_vector_p(obj : SObj) -> Bool {
  match obj {
    Vector(_) => true
    _ => false
  }
}

///|
/// `bytevector?`
pub fn sobj_bytevector_p(obj : SObj) -> Bool {
  match obj {
    Bytevector(_) => true
    _ => false
  }
}

///|
/// `eof-object?`
pub fn sobj_eof_p(obj : SObj) -> Bool {
  match obj {
    Eof => true
    _ => false
  }
}
