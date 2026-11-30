# Shen to Joy

Joy is useful here because concatenative programs expose stack effects and
make many variable operations compile-time rearrangements.  For example:

```shen
(defun square+1 (X) (+ (* X X) 1))
```

has the Joy-shaped body:

```joy
dup * 1 +
```

That is attractive for a small CPU or FPGA: `dup` can be a register rename,
and a later native backend can keep the intermediate value off memory.

Full Joy is not the target language.  Full Joy treats quotations as ordinary
list data and provides higher-order combinators that can construct and inspect
them dynamically.  Implementing those semantics would reintroduce much of
the allocation, closure, and garbage-collection machinery this project is
trying to bound.

Instead, quotations in the embedded profile are immutable code addresses.
The `quote` instruction creates a tagged code reference and `i` invokes it.
Image validation proves that quotation targets are instruction boundaries.
Future combinators such as `ifte`, `dip`, and `map` will use static quotation
references and explicit continuation records.

## Why not bracket abstraction everywhere?

Arbitrary lambda terms can be translated to S/K/B/C combinators, but naive
bracket abstraction can greatly expand code and execution count.  Deep stack
shuffling has similar costs.  The host compiler therefore uses a hybrid IR:

- stack values and Joy operations where effects are clear;
- indexed locals at control-flow joins or where values have distant uses;
- static calls after lambda lifting;
- explicit environments only for closures that survive specialization.

SSA provides a useful internal representation for deciding which values stay
on the stack, become locals, or are captured.  It is a compiler tool, not part
of the device image.

## Initial Shen subset

- fixnum and boolean constants;
- first-order functions with known arities;
- `if`, sequencing, and tail recursion;
- arithmetic and comparisons;
- static quotations introduced by the compiler;
- no runtime `eval`, symbol rebinding, reader, or interactive definitions.

Bounded lists/vectors and device primitives are selectable capabilities.
Restricted closures and traps remain explicit future capabilities.

## Kernel baseline: ShenOSKernel 43.7 and 43.4

The subset is defined relative to the community ShenOSKernel 43.7
(`Shen-Language/shen-sources` tag `shen-43.7`, the default) and 43.4 (tag
`shen-43.4`), with the same bounds on both; see
[PROVENANCE.md](../PROVENANCE.md). The Tarver S42.0 lineage is not used.
shen-joy runs no kernel code, so it has no native overrides of kernel
functions. A kernel change matters here only if it changes the KLambda that a
host lowerer receives for subset programs, or the meaning of the operations
the subset keeps.

| Kernel change | Status in shen-joy | Reason |
|---|---|---|
| 42.0 `update-lambda-table` invalidates a stale `lambda-form` on redefinition with zero or unknown arity | Excluded (not applicable) | The device has no function table, `fn`, partial application or dynamic application. The host compiler rejects a second definition of a name (`duplicate function`), so redefinition cannot occur. |
| 42.0 factoriser groups more repeated selectors | Excluded | `*factorise?*` is off by default in 43.4. Unfactorised definitions in the subset compile to the same `cond`/`if` KLambda as on 41.2. With `(factorise +)`, the kernel emits `(let GoToN (freeze E) ... (thaw GoToN))` continuations. `freeze`/`thaw` are closures, so a lowerer must reject them. Lowering that specific shape to a join point is possible future host-side work; the device needs no change. |
| 41.3 `input+` became a macro | Excluded | Streams and input are outside the subset. |
| 42.1 source-form handlers, `shen.macroexpand-h` 4th argument, `shen.try-parse` returning parsed forms | Excluded | They run in the Shen reader and macro expander on the host, before KLambda exists. shen-joy contains no Shen reader. The device never reads source (see AGENTS.md). |
| 42.1 `read`/`lineread` EOF fix | Excluded from the device; the host analogue holds | The device has no reader. shen-joy's own `.sjk` reader accepts a final form that has no trailing newline (verified when this baseline was adopted). |
| 42.1 `namespaces` and `type-annotations` extensions; 42.2 `externals`/`with-externals` evaluation | Excluded | Symbols, packages and evaluated symbol lists are not values in the subset. The normalized form has no package syntax. |
| 43.2 `shen.by-hypothesis` / `shen.search-user-datatypes` guard an empty list via new helpers `shen.by-hypothesis-h` / `shen.search-user-datatypes-h` | Excluded | They are in the type checker, which runs on the host and never on the device. The KLambda a lowerer receives for subset programs is unchanged apart from gensym numbering. |
| 43.3 factoriser keeps the `condition failure` error for an explicit `cond` with no `true` clause | Excluded | It applies only with `(factorise +)`, which is off by default, and factorised output is rejected for its `freeze`/`thaw` continuations (see the 42.0 row). Unfactorised `cond` KLambda is unchanged. |
| 43.3/43.4 `expand-dynamic` extension; stlib type declarations (`shen.declare-with-signature`) and arity registrations (`shen.update-lambda-table/precompiled`) pre-expanded | Excluded | They change how the host kernel and standard library initialise, not the KLambda emitted for subset programs. No standard library runs on the device. |
| 43.1 public stream metadata (`char-stream?`, `read-unit-string`, `write-string`) | Host integration only | These names are part of the port-facing kernel contract and are recorded in the provenance. shen-joy has no stream device, reader, or writer; normalized input and the bounded VM therefore reject stream operations outside the declared host boundary. |
| 41.1 precompiled `stlib.kl` | Excluded | No standard library runs on the device. A call to an StLib function is an unknown name and is rejected. |
| 43.5 right-associated macros (`let`, `do`, `@p`, `@v`, `append`, `and`, `or`, `+`, `*`) expand in one pass | In scope; no effect | The expansion is the same. Shaken user KLambda using n-ary `and`, `or`, `+`, `*`, `let` and `do` matches between 43.4 and 43.7 apart from gensym numbers. |
| 43.5 portable dictionary: new `shen.dict-index`, bucket choice and iteration order | Excluded | Dictionaries are outside the subset and shen-joy has no native dictionary or property store. |
| 43.5 namespace `export`/`import`/`shadow` and syntax annotators | Excluded | Packages and symbols are host-side only. |
| 43.6 list patterns inside custom patterns | Excluded | A host pattern-compiler extension. Plain list patterns lower to the same KLambda. |
| 43.7 StLib export registration; new `read-data` / `eval-data` | Excluded | No standard library, reader or `eval` on the device. |
| Other changed 43.5 to 43.7 defuns (type checker, writer, tracker, toplevel, launcher, `expand-dynamic`, initialisation) | Excluded | They run on the host or are outside the subset. `core.kl`, which compiles Shen to KLambda, and `sys.kl` have no changed defun. |

Between the `klambda/` directories of 43.4 and 43.7, 34 defuns are added, one
is removed (`shen.x.namespaces.import-name`) and 109 differ (comparing parsed
bodies, ignoring generated variable numbers).

**Subset semantics are unchanged.** None of the changes above affects
first-order fixnum/boolean code, `let`, `if`/`cond`, `do`, tail calls, or the
list and absvector primitives that the `arena` profile models. With default
settings, the user KLambda that 43.4 and 43.7 emit for Yggdrasil's
`tests/joy-sum.shen` and for programs with the shapes of the differential
fixtures, plus a program covering n-ary operators, guards and list patterns,
is the same apart from gensym numbers. The differential programs give `92` and
`51` on both references. The existing differences from full Shen still apply:
signed 30-bit fixnums instead of Shen numbers, scalar-only `=`, and a bounded
arena. They are not kernel-version dependent.

The supported boundary is therefore a small, first-order slice of either full
kernel: arithmetic and comparisons, conditionals and sequencing, known arity
direct and tail calls, static quotations, and the bounded list/vector profile.
The full kernel's reader, dictionaries, symbols/packages, dynamic evaluation,
streams, foreign calls, concurrency, Prolog, type-system extensions, and
unrestricted closures remain outside the device image and are host-side or
explicit capability rejects. No kernel test suite is run or claimed.

Yggdrasil owns the `joy` lowerer. It must keep rejecting factorised
`freeze`/`thaw` continuations. The pattern compiler also emits `and` tests for
multi-column patterns, for example `(and (cons? V) (= 1 W))`; the lowerer must
lower these or reject them with capability status 3. This is not new in 43.7.
