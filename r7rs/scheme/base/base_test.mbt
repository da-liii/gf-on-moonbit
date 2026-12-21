///|
test "(scheme base) package is initialized" {
  assert_eq(
    @base.scheme_base_ready(),
    "gf-on-moonbit (scheme base) package initialized",
  )
}
