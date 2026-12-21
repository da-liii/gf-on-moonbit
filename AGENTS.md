# AGENTS.md — gf-on-moonbit

本项目目标：**用 MoonBit 重新实现一个 R7RS-small Scheme 解释器**。

参考 Goldfish Scheme 的 R7RS 语义，但不沿用其 C/C++ 技术栈，也不用其 `(liii ...)` Python 风格标准库、SRFI、cmark、tools 等扩展。本仓库的范围严格限定为：R7RS-small 语言本体（reader / evaluator / writer / 宏 / 模块）与 R7RS-small 附录 A 定义的 `(scheme ...)` 系列库。R7RS-small 之外的任何扩展一律不在本项目目标内。

### 关键纠正：默认内置完整 numeric tower

Goldfish Scheme 默认模式下整数运算会溢出（如 `(expt 2 100)` 得到浮点近似值、大数阶乘发生回绕为负数），只有显式 `--mode r7rs+bignum` 才开启 bignum，且其 bignum 实现仍存在与 Chez Scheme 的格式差异。这是一个严重的可用性缺陷：**大部分 Scheme 实现都直接支持 bignum**，R7RS-small 也明确要求完整的 numeric tower（exact integer / rational / complex + inexact）。

本项目**默认即内置完整 numeric tower**，不做「带 bignum 的特殊模式」与「不带 bignum 的默认模式」之分：

- exact integer 一律为任意精度（bignum），不回绕、不退化为浮点。
- 完整支持 rational（精确分数）与 complex（精确/非精确复数）。
- inexact 数（flonum）与 exact 数严格区分，运算遵循 R7RS 数值塔规则。
- numeric tower 的实现直接复用 MoonBit 标准库的 `bigint`，并据此构建 rational/complex；不依赖参考实现的 `bignum.c`/`s7` 数值代码。

此约束是本项目相对 goldfish 的核心改进之一，必须在对象系统与 reader/evaluator 设计中自始贯彻，并在 `tests/` 中以 numeric tower 一致性测试固化。

## 1. 参考代码

本仓库有三个本地参考代码，分别承担不同角色：

| 路径 | 语言 | 用途 |
| --- | --- | --- |
| `~/git/goldfish` | C/C++ | **R7RS 语义基准**。基于 S7 Scheme，已实现 R7RS-small 附录 A 的 16 个库。对照 R7RS 行为差异时以此为准；其 `r7rs/` 板块与 `AGENTS.md` 是架构约束的直接来源。注意：只参考其 R7RS 部分，`(liii ...)`/SRFI/cmark/tools 不在本项目范围。 |
| `~/git/chibi-scheme` | C | **Scheme 解释器实现参考**。极简、无外部依赖的 VM-based 实现，默认 REPL 语言即 R7RS-small（`(scheme small)`）。含完整 numeric tower、无缝 Unicode、卫生宏、可扩展模块系统、每 VM 独立堆、轻量线程。`eval.c`（~2.8k 行）+ `vm.c`（~2.4k 行）+ `gc.c`（~760 行）是核心。适合参考 reader/evaluator/gc/模块系统的整体结构。 |
| `~/git/moonbit-scheme` | MoonBit | **MoonBit 落地范本**。ocamlscheme 的 MoonBit 移植，展示了如何在 MoonBit 中组织 reader/parser、compile、eval、runtime、builtins、print、macro。结构轻量（约 887 行），是本项目 MoonBit 代码组织与惯用法的直接模板。 |

使用原则：
- **R7RS 语义与库范围** → 看 `~/git/goldfish` 的 R7RS 板块 + R7RS-small 规范文本。
- **解释器实现细节与边界情况** → 看 `~/git/chibi-scheme`（其 `tests/r7rs-tests.scm` 可作验收集）。
- **MoonBit 代码组织、类型建模、错误处理** → 看 `~/git/moonbit-scheme`（`ocamlscheme/` 目录）。

### 1.1 目标范围：R7RS-small

**R7RS-small 是本项目唯一规范来源，不得擅自扩大或缩小语义。** 附录 A 定义的库共 16 个：

| 库 | 职责 |
| --- | --- |
| `(scheme base)` | 基础库：绑定、谓词、数值、字符、列表、向量、字符串、输入输出、异常。**必须完整提供。** |
| `(scheme case-lambda)` | `case-lambda` 变参过程构造 |
| `(scheme char)` | 字符分类与转换 |
| `(scheme complex)` | 复数构造与运算 |
| `(scheme cxr)` | `caar` … `cdddr` 组合子 |
| `(scheme eval)` | `eval` 与 `environment` |
| `(scheme file)` | 文件输入输出 |
| `(scheme inexact)` | 精确/非精确数值转换 |
| `(scheme lazy)` | `delay` / `delay-force` / `force` / `make-promise` / `promise?` |
| `(scheme load)` | `load` |
| `(scheme process-context)` | `command-line` / `exit` / `get-environment-variable` |
| `(scheme read)` | `read` |
| `(scheme repl)` | `interaction-environment` |
| `(scheme r5rs)` | R5RS 兼容层：`exact->inexact` / `inexact->exact` / `null-environment` / `scheme-report-environment` 等 |
| `(scheme time)` | `current-second` / `current-jiffy` / `jiffies-per-second` |
| `(scheme write)` | `write` / `write-shared` / `write-simple` |

约束：
- `(scheme base)` 必须完整提供。
- 其余库可选实现，**一旦实现就必须完整，且不得额外导出 R7RS-small 之外的绑定**。
- 对规范的任何行为偏差与历史兼容处理，必须在 `tests/` 中以一致性测试固化，并在源码注释中说明依据。
- R7RS-small 之外的可选库（`(scheme mutable-pairs)` 等 R6RS 遗留库）不属于本项目。
- `(liii ...)`、SRFI、cmark、tools 等 Goldfish 扩展**不在本项目范围**。

### 1.2 字符与字符串的 Unicode 设计

本项目的 char/string 语义与 **Chez Scheme、chibi-scheme 对齐**，默认即按 Unicode 码点处理，**不采用** goldfish 的「string 按字节字符计数」模型（goldfish 的 `string-length`/`string-ref` 按字节字符计数，astral 字符展开为多个字节字符）。语义具体化为：

- **char 层完整支持 Unicode 码点**：`#\x10F700` 等 astral 字符可直接构造，`char->integer` / `integer->char` / `char=?` 与 BMP 字符一致。
- **string 层按码点计数**：string 是 Unicode 字符序列（内部以 UTF-8 存储与读写外部数据），`string-length` 返回码点数、`string-ref`/`string-set!` 按码点索引访问、`string->list`/`list->string` 按码点拆装。例如 `(string-length "日本語")` => `3`，`(string-ref "Русский" 0)` => `#\Р`，与 chibi `tests/unicode-tests.scm`、`tests/r7rs-tests.scm` 的期望一致。
- **文本端口同理**：`read-char` / `peek-char` 按码点读取，`write-char` 写入完整码点；文本端口的字节 I/O 经 UTF-8 编解码与 string 的码点语义衔接。二进制端口与 `bytevector` 仍按字节操作，与文本端口严格区分。
- **与 MoonBit 的契合**：MoonBit 标准库 `String` 本身即按码点语义（`s.get_char(i)` 返回 `Char?`，迭代 `for c in s` 按码点），可直接承载本语义，无需额外的字节字符中间层。注意 MoonBit `String` 内部为 UTF-16，做 O(1) 随机访问时需按码点索引实现（必要时维护码点偏移或采用线性/分块索引），与 chibi 的 index/cursor 双层体系类似。

## 2. 参考代码结构速览

### 2.1 goldfish（C/C++，R7RS 语义基准）

核心：`src/s7.c`（~81k 行，S7 内核）+ `src/goldfish.hpp`/`goldfish.cpp`（Goldfish 封装）。R7RS 库以 `.scm` 形式组织在 `goldfish/` 与 `r7rs/`（规划）。其 `AGENTS.md` 中 R7RS 板块的描述是本项目范围约束的直接来源。只参考 R7RS 部分。

### 2.2 chibi-scheme（C，解释器实现参考）

- `eval.c`：reader、编译器、模块系统、宏展开。
- `vm.c`：字节码虚拟机、apply、call/cc、异常。
- `gc.c`：每 VM 独立堆的精确/保守混合 GC。
- `bignum.c`：完整 numeric tower（bignum/rational/complex）。
- `main.c`：REPL 与 CLI 入口。
- `tests/r7rs-tests.scm`：R7RS 一致性测试，可作验收集。

### 2.3 moonbit-scheme（MoonBit，落地范本）

`ocamlscheme/` 包是 ocamlscheme 的 MoonBit 移植，约 887 行，单包结构：

| 文件 | 职责 |
| --- | --- |
| `spec.mbt` | 类型定义（`LispExpr`、`LispCode`、`Symbol`、`BuiltinFn`、`ParseError`/`EvalError`）与 `#declaration_only` 公开函数声明 |
| `parser.mbt` | `Reader` 状态机 + `read_expr`/`read_list`/`parse_program` |
| `compiler.mbt` | S-expr → `LispCode` 编译器 + `CompileEnv` |
| `macro.mbt` | `macroexpand` |
| `eval.mbt` | `eval_all` / `apply_value` / `env_get` / `env_prepend` |
| `builtins.mbt` | `apply_builtin` 分发 |
| `runtime.mbt` | `Runtime`（symbol interning、全局绑定、安装内建函数） |
| `print.mbt` | `expr_to_string` |
| `program.mbt` | `eval_program` / `eval_program_all` 顶层入口 |
| `helpers.mbt` | `is_nil` 等小工具 |

惯用法要点：
- 用 `pub(all) enum` + `pub(all) struct` 建模对象系统；`suberror` 建模 `ParseError`/`EvalError`。
- `#declaration_only` + `spec.mbt` 做 spec-driven 开发：先声明接口、写测试，再在不同文件实现。
- `Runtime` 持有 symbol 表与全局绑定；`intern` 复用 symbol。
- `Env = Array[Array[LispExpr]]` 用 depth/index 二维索引做词法作用域。
- 顶层 `///|` 分块，按 block 生成/替换代码。

## 3. 工具链与命令行

本仓库自带一个 `bin/moon` 包装脚本，转发到 `~/.moon/bin/moon`，因此无需把 moon 加入 `PATH`：

```bash
./bin/moon new . --user <user> --name gf-on-moonbit   # 初始化模块（首次执行）
./bin/moon build                                       # 构建
./bin/moon check                                        # 类型检查，不生成目标文件
./bin/moon run                                          # 运行 main 包
./bin/moon test                                         # 运行测试
./bin/moon test -p <pkg>                                # 运行指定包的测试
./bin/moon fmt                                          # 格式化源码
./bin/moon doc                                          # 生成文档
./bin/moon info                                         # 生成 .mbti 公开接口文件
./bin/moon bench                                        # 跑基准
./bin/moon add <user>/<name>                            # 添加依赖
```

开发过程中优先运行与本次修改直接相关的测试（`./bin/moon test -p <pkg>`），不要在本地长时间跑全量测试；提交 PR 后让 CI 跑全量。

MoonBit 语言/工具链要点：
- 模块根目录由 `moon.mod.json` 描述，包由各目录下的 `moon.pkg.json` 描述。
- 一个 MoonBit 包 = 一个目录，包内 `.mbt` 文件共享作用域。
- 入口包需要 `main` 函数；库包只导出公开类型与函数。
- 测试以 `test "name" { ... }` 形式写在 `.mbt` 中，或置于 `*_test.mbt`。

## 4. 目录结构（规划）

未初始化前仓库仅含 `bin/moon`。初始化模块后，按 R7RS-small 的分层组织 MoonBit 包，目录名与 Scheme import 库名解耦：

```text
gf-on-moonbit/
├── AGENTS.md
├── moon.mod.json
├── bin/moon                # MoonBit CLI 包装
├── core/                   # 语言本体：reader/evaluator/writer、对象系统、运行时、宏、模块系统
│   └── ...
├── r7rs/                   # R7RS-small：(scheme ...) 系列库实现
│   ├── scheme/
│   │   ├── base/           # (scheme base) — 必须完整
│   │   ├── case_lambda/    # (scheme case-lambda)
│   │   ├── char/           # (scheme char)
│   │   └── ...             # 其余 (scheme ...) 库
│   └── tests/              # R7RS 一致性测试（对照 chibi-scheme tests/r7rs-tests.scm）
└── cli/                    # REPL 与命令行入口（main 包）
    └── main/
```

- `core/` 是语言本体，承载 R7RS-small 所需的最小语义底座（reader/eval/writer/宏/模块），不依赖 `r7rs/`。
- `r7rs/scheme/<lib>/` 实现各 `(scheme <lib>)` 库，依赖 `core/`。
- `cli/` 是入口二进制，依赖 `core/` 与 `r7rs/`。
- 单元测试放在对应代码目录下的 `tests/` 或 `*_test.mbt` 中，测试路径尽量与被测库的 import 路径一致（例如 `r7rs/tests/scheme/base-test.mbt`）。

## 5. 实现路线

按自底向上的顺序推进，每一步都先有测试再合入：

1. **数据类型与对象系统**：用 MoonBit 的 `pub(all) enum`/`struct` 表示 Scheme 对象（`SObj`）：fixnum、flonum、bignum、rational、complex、char、string（Unicode 码点序列）、symbol、pair/list、vector、bytevector、record（R7RS record）、procedure（含 closure/c primitive/continuation）、promise、port、eof-object、`#<unspecified>` 等。moonbit-scheme 的 `LispExpr`/`Symbol` 是起步骨架；goldfish 的 `src/s7.h`/`s7_internal.h` 提供完整对象布局；chibi-scheme 的 `vm.c` 提供精确 GC 下的对象编码参考。**numeric tower 自始内置**：exact integer 用 MoonBit 标准库 `bigint`，据此实现 rational（分子/分母为 `bigint`）与 complex（实/虚部分别为 exact 或 inexact）；chibi `bignum.c` 仅作 rational/complex 算术与化简（GCD、通分、规范化）的算法参考，不再借用其定点溢出语义。
2. **Reader**：`read` / datum 注释 `#;` / block comment / line comment / 字面量（number/char/string/symbol/boolean）/ quote quasiquote unquote / `.` 点对 / vector/bytevector 字面量。起步参考 moonbit-scheme `parser.mbt` 的 `Reader` 状态机；完整语义参考 chibi-scheme `eval.c` 的 reader 与 R7RS 规范第 6 章。
3. **Evaluator**：`eval`、`apply`、尾调用优化、`call/cc`/continuation、`dynamic-wind`、异常（`with-exception-handler` / `raise` / `guard` / `error-object`）、`define`/`set!`/`lambda`/`let`/`let*`/`letrec`/`letrec*`/`named let`/`cond`/`case`/`when`/`unless`/`do`、卫生宏（`syntax-rules`，`define-syntax`/`let-syntax`/`letrec-syntax`）。起步参考 moonbit-scheme `eval.mbt`/`compiler.mbt`/`builtins.mbt` 的 compile-then-eval 流水线；VM/尾调用/call/cc 细节参考 chibi-scheme `vm.c`；卫生宏参考 chibi-scheme `eval.c` 与 R7RS 规范第 5 章。
4. **Writer**：`write` / `write-shared` / `write-simple` / `display`，与 1.2 节码点/Unicode 语义一致。起步参考 moonbit-scheme `print.mbt`。
5. **模块系统**：`import`、`define-library`、`export`、库导出/导入、`cond-expand`。参考 chibi-scheme `eval.c` 的模块系统与 R7RS 规范第 6 章。
6. **R7RS-small 库**：从 `(scheme base)` 开始逐个实现（清单见 1.1 节），每个库配套 `tests/` 一致性测试；可借鉴 chibi-scheme `tests/r7rs-tests.scm` 作为验收集。
7. **REPL 与 CLI**：`-e CODE` 求值、REPL 交互、加载 `.scm` 文件、`--version`。用 MoonBit 实现 CLI 入口；CLI 结构参考 chibi-scheme `main.c`。

## 6. 代码规范

- **目录与 import 库名解耦**：迁移/调整实现时不改变公开库名和行为，只调整 MoonBit 包路径。
- **最小化导出边界**：仅模块内部使用的辅助函数以私有 `fn` 保留，不公开；需跨模块共享的底层原语用 `%` 前缀命名，仅供同库兄弟模块导入，不对最终用户开放。
- **公开入口与内部隔离**：不期望用户直接导入的底层实现放在 `internal/` 子包。
- **numeric tower 不可退让**：exact integer 必须任意精度，整数运算不得溢出回绕、不得静默退化为 flonum；这是相对 goldfish 的核心纠正，违反即视为 bug。相关回归测试必须覆盖大数阶乘、`(expt 2 100)`、`(* most-positive-fixnum 2)`、有理数运算化简、复数运算等。
- **R7RS 偏差**：对规范的任何行为偏差与历史兼容处理，必须在 `tests/` 中以一致性测试固化，并在源码注释中说明依据。
- **不超出 R7RS-small 范围**：任何绑定一旦进入 `(scheme ...)` 库的导出，必须属于 R7RS-small 定义；私有扩展只能放在 `core/` 内部，不对外导出为 `(scheme ...)` 绑定。
- **遵循 MoonBit 风格**：用 `./bin/moon fmt` 格式化；提交前 `./bin/moon check` 通过；公开 API 配套 `*_test.mbt`。
- **测试先于合入**：每个特性/库都配套回归测试；R7RS 一致性以 chibi-scheme `tests/r7rs-tests.scm` 与 R7RS 规范为验收基准。

## 7. 工作流

1. 先 `./bin/moon new` 初始化模块（若尚未初始化），再按第 4 节创建包目录与 `moon.pkg.json`。
2. 选定一个最小可验证切片（例如 reader + 一个 `read`/`eval`/`write` 闭环），先跑通 `./bin/moon test`。
3. 增量推进 R7RS-small 库，每步配测试。
4. 与参考实现对照行为，差异需在测试与注释中固化依据。
5. 提交前：`./bin/moon fmt`、`./bin/moon check`、相关包 `./bin/moon test -p <pkg>` 全绿。
6. PR 让 CI 跑全量测试。

## 8. 当前状态

仓库刚起步，仅含 `bin/moon` 包装脚本，尚无 `moon.mod.json` 与任何 `.mbt` 源码。第一步是初始化 MoonBit 模块并搭建 reader/evaluator/writer 的最小骨架。
