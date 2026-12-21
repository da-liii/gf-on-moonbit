///|
/// Placeholder entry for the language core package.
///
/// The real object system (`SObj`), reader, evaluator, writer, runtime, macro
/// expander and module system will be filled in incrementally per the roadmap
/// in `AGENTS.md` section 5. For now this keeps the package compilable so the
/// toolchain (`moon check` / `moon test`) is wired up.
pub fn core_ready() -> String {
  "gf-on-moonbit core package initialized"
}
