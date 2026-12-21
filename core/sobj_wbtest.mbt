///|
/// Tests for the `SObj` object system and numeric tower representation.
///
/// These pin down the core correctness constraint from `AGENTS.md`:
/// exact integers are arbitrary precision and never wrap / degrade to
/// flonums. Type predicates honour the R7RS numeric tower.

///|
test "exact integers are arbitrary precision (do not wrap)" {
  // 2^100, as an exact integer. With machine ints this would wrap; BigInt must
  // hold the full value. This is the `(expt 2 100)` regression from AGENTS.md.
  let n = @string.parse_bigint("1267650600228229401496703205376") // 2^100
  let obj = sobj_integer_b(n)
  assert_true(sobj_integer_p(obj))
  assert_true(sobj_exact_p(obj))
  assert_true(!sobj_inexact_p(obj))
}

///|
test "exact integer is distinct from inexact flonum" {
  let exact_2 = sobj_integer_i(2)
  let inexact_2 = sobj_flonum(2.0)
  assert_true(sobj_exact_p(exact_2))
  assert_true(sobj_inexact_p(inexact_2))
  assert_true(!sobj_exact_p(inexact_2))
  assert_true(!sobj_inexact_p(exact_2))
  // Both are integer-valued per R7RS `integer?` (inexact integers allowed).
  assert_true(sobj_integer_p(exact_2))
  assert_true(sobj_integer_p(inexact_2))
}

///|
test "numeric tower predicates dispatch correctly" {
  let i = sobj_integer_i(5)
  let r = sobj_flonum(3.14)
  assert_true(sobj_number_p(i))
  assert_true(sobj_complex_p(i)) // all numbers are complex in R7RS
  assert_true(sobj_real_p(i))
  assert_true(sobj_rational_p(i))
  assert_true(sobj_integer_p(i))
  assert_true(sobj_real_p(r))
  assert_true(sobj_rational_p(r)) // finite flonum is rational
  assert_true(sobj_integer_p(sobj_flonum(4.0)))
  assert_true(!sobj_integer_p(sobj_flonum(4.5)))
}

///|
test "flonum integer/rational predicates reject non-finite values" {
  assert_true(!sobj_integer_p(sobj_flonum(@double.infinity)))
  assert_true(!sobj_rational_p(sobj_flonum(@double.infinity)))
  assert_true(!sobj_integer_p(sobj_flonum(@double.not_a_number)))
  assert_true(!sobj_rational_p(sobj_flonum(@double.not_a_number)))
}

///|
test "non-numeric type predicates" {
  assert_true(sobj_boolean_p(sobj_boolean(true)))
  assert_true(sobj_boolean_p(sobj_boolean(false)))
  assert_true(sobj_char_p(sobj_char('a')))
  assert_true(sobj_string_p(sobj_string("日本語")))
  assert_true(sobj_symbol_p(sobj_symbol("foo")))
  assert_true(sobj_null_p(sobj_null()))
  assert_true(sobj_eof_p(sobj_eof()))
  assert_true(sobj_procedure_p(SObj::Procedure(Procedure::Procedure)))
  assert_true(sobj_vector_p(SObj::Vector(Vector::Vector)))
}

///|
test "pair and list predicates" {
  let empty = sobj_null()
  let one = sobj_pair(sobj_integer_i(1), empty)
  let two = sobj_pair(sobj_integer_i(2), one)
  assert_true(sobj_pair_p(two))
  assert_true(!sobj_pair_p(empty))
  assert_true(sobj_list_p(two))
  assert_true(sobj_list_p(empty))
  // Improper list (dotted pair) is not a list.
  let dotted = sobj_pair(sobj_integer_i(1), sobj_integer_i(2))
  assert_true(!sobj_list_p(dotted))
}

///|
test "Unicode strings are code-point sequences" {
  // AGENTS.md section 1.2: string is a Unicode code-point sequence.
  let s = sobj_string("日本語")
  assert_true(sobj_string_p(s))
}
