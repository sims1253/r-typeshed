# Stub schema

Each JSON file describes one R package. Validate stubs with `ry typeshed validate`; the serde definitions and loader in ry's `crates/ry-typeshed/src/lib.rs` are the normative machine-readable schema.

The required header fields are `schema_version`, `package`, and `version`. `functions` is also required; `partial`, `provenance`, `exports_complete`, `globals`, `datasets`, `s3_methods`, `standard_packages`, and [`attaches`](#attached-packages) are optional. Schema version 2 extends version 1 with declarative predicate, assertion, conditional scope, return-length, and return-mode semantics. ry versions that support only version 1 must reject version 2 instead of ignoring its semantic fields.

`partial` defaults to `false`. Set `"partial": true` on hand-authored stubs that describe only a subset of a package's exports (for example, NSE or injection metadata for a handful of functions). Consumers treat a partial stub as an open namespace: listed entries keep their full signature, return, and evaluation contracts, while unlisted symbols remain resolvable instead of triggering unbound-symbol warnings. Complete export inventories leave `partial` absent or `false`.

## Functions

[Parameters](#parameters) · [Return types](#return-types) ·
[Return lengths](#return-length-rules) · [Return modes](#return-mode-rules) ·
[Evaluation](#evaluation-and-result-schemas) · [Scope changes](#scope-changes) ·
[Predicates and assertions](#predicates-and-assertions) ·
[Callbacks](#callbacks) · [Injected bindings](#injected-bindings) ·
[Tidy-evaluation injection](#tidy-evaluation-injection)

Function names map to signatures. A signature requires `params`, an ordered array of parameters, and `return`.

Optional signature fields are `aliases`, `eval`, `data_mask_source`, `force`, `no_return`, `schema_effect`, `scope_effect`, `conditional_scope_effect`, `predicate`, `assertion`, `return_length`, `return_mode`, `higher_order`, `injects`, `injection`, `source_relative_path_arg`, `provenance`, and `complete_params`. The `source_relative_path_arg` field is the zero-based index of a literal argument containing a path relative to the current source file. `no_return` defaults to false and marks a function that never returns to its caller. `provenance` records either a single tier string (`"authored"`, `"formals-audited"`, or `"audited"`) or a claim-specific object (`{"return": <tier>, "params": <tier>}` with at least one key) describing how the stub's claims were established; omitted entries inherit the file-level `provenance` (default `"authored"`).

### Parameters

A parameter may be a bare name string or an object. A bare string means an
untyped, optional parameter. Parameter objects have these fields:

| Field | Meaning |
| --- | --- |
| `name` | Required parameter name. |
| `type` | Optional [R type object](#return-types). If absent, the checker does not check the parameter's type. |
| `required` | Whether the call must bind the parameter. Defaults to `false`. |
| `default` | Records whether the R formal has a default. Informational only. |

The variadic `...` parameter may be a string or `{"name": "..."}`, but cannot
be typed or required.

Legacy all-string `params` arrays remain inference-only because older stubs may contain abbreviated formal lists. To opt a signature into unknown-argument checking, add `required`, `default`, or `type` metadata to at least one parameter and list the complete public formal sequence, including `...` and formals after it. The checker then uses the list for exact, partial, and positional argument matching.

### Return types

`return` is either the bare string `"arg0"` or `"concat_of_args"`, or an R type object. An R type requires `mode` and `length`; it may also contain `na`, a descriptive `note`, an S3 `class` vector, and recursive named `columns`. `note` is documentation metadata retained from the source corpus and ignored by current consumers.

`na` is an NA-capability claim on an R type object: `true` declares the value may be `NA`, `false` declares it never is, and an absent field declares neither way — absence is not a non-NA guarantee. Opaque entries with unknown missingness record `na: true` uniformly so inventories stay shape-consistent and the claim stays a conservative upper bound (as in the ggplot2, grid, vctrs, set6, and dictionar6 inventories); `na: false` is reserved for values known never to be `NA`, such as the htmltools/shiny `tags` lists.

The supported modes are `arg0`, `arg2`, `character`, `complex`, `double`, `function`, `integer`, `list`, `logical`, `null`, `opaque`, `raw`, `union`, and `yes_or_no`. Concrete modes mirror R values. `opaque` is unknown. The remaining values are checker-resolved symbolic modes derived from arguments or call behavior. A `union` type also requires a non-empty `members` array of concrete mode names; for example `{"mode": "union", "length": "unknown", "members": ["logical", "integer", "double"]}` describes numeric-like values accepted through R's ordinary coercion ladder.

Lengths may be a decimal string from the curated vocabulary accepted by `ry typeshed validate`. Symbolic lengths are `arg0`, `arg1`, `arg2`, `longest_arg`, `longest_arg_or_zero`, `n_args`, `test`, and `unknown`; the checker resolves these from call arguments or operation semantics. `longest_arg_or_zero` is the recycling rule whose result is empty when any argument is empty (`file.path`, per ?file.path: a path for every element only when every argument has positive length, unlike `paste`).

### Return-length rules

`return_length` records a named, reusable exact-length rule. It is not an interval or upper-bound language: consumers whose length domain cannot retain a fact must yield `unknown`, never turn a bound into an exact length. `{"kind": "zero_if_any_param_zero", "params": ["x", "y"]}` requires at least one formal name, without duplicates, and returns exact zero when any listed, bound parameter is known to have exact length zero; in every other case it yields unknown. This captures the only exact length fact supplied by a set-operation bound such as `intersect()` without falsely claiming that its result has the shorter input's length. `{"kind": "zero_if_all_params_zero", "params": ["x", "y"]}` has the same requirements and returns exact zero only when every listed parameter is bound and known to have exact length zero (`union()`). `{"kind": "same_emptiness", "param": "x"}` returns exact zero when the bound parameter is known to be empty and a nonempty result when it is known to be nonempty (`unique()`); otherwise unknown. The named parameter must exist.

With `return: "arg0"`, a `return_length` rule replaces only the length: the result keeps the first argument's mode and class but re-counts its elements, as `head()`, `unique()`, `na.omit()`, and the set operations do. Facts about the whole value, such as its exact values, no longer hold, except that a selection proven nonempty from a fully known, NA-free constant vector still holds that value. A data frame keeps its columns, and therefore its length, while the selection changes its row count; any other record loses its element schema.

`{"kind": "recycled_values", ...}` describes vector recycling without treating controls as values. `value_params` must not be empty. `control_params` is optional (defaulting to empty); when present, it and `value_params` contain disjoint, individually unique formal-parameter names, resolved with R's normal exact, partial, and positional argument matching. A `...` value parameter denotes every argument captured by that formal; it does not include arguments bound to a named control. All non-`...` value parameters and every control must be explicit, so a consumer can determine the value set without relying on an argument's source position. `collapse.param` and `recycle0.param` must each be a member of `control_params`. Top-level `all_values_zero: "zero"` preserves the all-empty result (as in `paste`/`paste0`), whereas `any_value_zero: "zero"` unconditionally empties the result when any bound value parameter has length zero (as in `round`, `signif`, `log`, `startsWith`, and `endsWith`). `all_values_zero` and `any_value_zero` are mutually exclusive. `collapse` requires `when: "non_null"` and `length: "1"`, and `recycle0` requires `when: "true"` and `any_value_zero: "zero"`. Each control rejects fields belonging to the other. This models both `paste`/`paste0` (with `collapse` and `recycle0`) and recycled math/string functions without special-casing function names.

`return_length: {"kind": "param_value", "param": "length", "default_length": 0}` uses a numeric parameter's value as the result length. Numeric sizes truncate towards zero. Dynamic or invalid sizes remain unknown. The named parameter must exist. This differs from `return.length: "arg0"`, which copies the length of the argument itself.

### Return-mode rules

`return_mode` records a named, reusable result-mode rule keyed on argument facts — the mode-dimension analog of the `return_length` rules above, and used the same way in place of a plain `return` mode join. `{"kind": "test_template", "test": "test", "values": ["yes", "no"]}` describes a function that seeds its result from the `test` argument's own storage and only overwrites the positions the test selects (`base::ifelse`, per ?ifelse). The result mode is `logical` whenever the test is zero-length or entirely `NA` — nothing is overwritten — and otherwise the mode join of `values`; a merely mixed test coerces back to the branch mode. `test` and every member of `values` must be formal names in the signature, `values` must be non-empty, and `test` must not also appear in `values`.

`{"kind": "input_mode", "params": ["..."], "modes": {"logical": "integer", "integer": "integer", "double": "double", "complex": "complex"}}` describes a result whose mode follows the mode of its data arguments (`sum`, `abs`, `max`). The data are the arguments bound to the listed formals; a listed `...` denotes every argument it captures, and arguments bound to `drop_controls` (defaulting to `["na.rm"]`) are never data. The data modes join on R's coercion ladder (logical < integer < double < complex < character), so `max(TRUE, "a")` joins to character, and `modes` maps the joined mode to a single concrete result mode or a non-empty array of concrete result modes (for example `["integer", "double"]` for `sum()` on integer input, which overflows to double above `INT_MAX`). Keys and values are `logical`, `integer`, `double`, `complex`, or `character`; array values must not contain duplicates. A joined mode absent from `modes`, because R errors or the result depends on values, and data of any other mode leave the result unknown. The optional `empty` mode replaces an `integer` result when the data supply no element, as `max(integer(0))` is double (`-Inf`); data that may be empty, or any formal listed in `drop_controls` that may be `TRUE` (such as `na.rm` or `range`'s `finite`) and so may drop every element, allow both modes. `drop_controls` entries must be unique formal names in the signature disjoint from `params`. `params` must be non-empty formal names without duplicates, and `modes` must be non-empty. Use `"mode": "opaque"` in `return`, so a consumer without the rule claims nothing.

### Evaluation and result schemas

The `eval` map assigns parameter names one of `normal`, `quoted_symbol`, `quoted_expression`, `captures_promise`, `data_mask`, or `tidy_select`. These describe R's non-standard evaluation behavior. `captures_promise` records a promise captured without evaluation, including a variadic `...` promise capture.

`data_mask_source` names the formal parameter that supplies the data frame for `data_mask` and `tidy_select` arguments (for example, `"data_mask_source": "data"` on `stats::lm`, `stats::glm`, or `survival` model helpers). When `data_mask_source` is omitted, consumers use the first formal parameter when it is unmasked. For `data_mask`, omitting an explicitly declared source argument leaves evaluation in the caller's scope.

`force: {"kind": "sole_argument", "param": "x", "allow_named": true}`
records a reviewed guarantee for calls with exactly one supplied, non-missing
argument. That argument must be unnamed, or use the exact formal name when
`allow_named` is true. The call starts evaluating this argument before it can
alter caller bindings, run other user code, return, signal, or dispatch. This
is an entry guarantee, not merely forcing on normal return.
It does not describe multiple arguments, forwarded `...`, partial names, or
later evaluation of captured code. `eval: "normal"` alone makes no forcing
guarantee, and an absent `force` contract means unknown.

`param` must identify the first formal. Other formals must not be required.
The selected formal must use normal evaluation (explicitly or by default), and
`allow_named` must be false for `...`. Consumers must preserve lazy behavior
inside the argument expression and require known callee provenance. Audit each
contract against the installed package; the schema cannot prove runtime forcing.

`schema_effect` describes how a data-aware function computes its result schema after evaluating arguments. `preserve` returns the first argument unchanged; `add_named_args` adds named arguments as columns; `select` keeps selected columns; `aggregate` creates a fresh data frame from named arguments; and `expression_value` returns the second argument's inferred type. `group_by` adds named arguments as columns and marks the result grouped when a grouping column is supplied, treating `.add` and `.drop` as controls; `transmute` keeps only the bare column names and named arguments; `rename` renames each `new = old` selection in place and keeps the other columns; and `relocate` moves the selected columns to the front, renaming named selections, with `.before` and `.after` as position controls. The `join` and `pivot` values dispatch to the checker's join-union and pivot implementations while keeping the triggering function names in stub data.

### Scope changes

`scope_effect` describes changes to name resolution caused by a call and is independent of `schema_effect`. Its supported value, `unknown_bindings`, means the call can introduce bindings whose names cannot be determined statically; later unresolved names in the same scope are therefore treated as uncertain. `conditional_scope_effect` makes that effect precise when a loader's target scope depends on the call: it has `effect: "unknown_bindings"`, `current_scope_when: {"param": "local", "equals": true}`, and `default_current_scope: "top_level"`. `current_scope_when.equals` must be `true` in the current schema. `base::source` uses this form: `local = TRUE` affects the caller frame; its default `.GlobalEnv` affects the current scope only at top level.

### Predicates and assertions

`predicate` declares that a scalar logical result tests `subject_param` against an R type `target`, allowing normal branch narrowing from ordinary call resolution rather than a name table. `subject_param` is a formal name, not a call-argument index: consumers must first bind actual arguments under R's exact, partial, and positional matching rules, and narrow only when the bound actual is a simple variable reference. `rlang::is_null` is the canonical null-predicate example.

`assertion` declares an assertion-style helper that, when it returns normally, proves `target` for `subject_param`. `subject_param`, `allow_null_param`, `allow_na_param`, `collect_param`, `length_param`, `allow_missing_param`, `ptype_param`, and `choices_param` are formal names with the same R argument-binding requirement as predicates; a control weakens or refines the fact only when its actual has been bound to that formal. To avoid claiming semantics for conventional helper names, assertions are accepted only with explicit `provenance`: `kind` must be `"standalone_types_check"` (with `fingerprint_params: ["arg", "call"]`), `"checkmate_assert"` (e.g. `fingerprint_params: ["add"]`), or `"vctrs_assert"` (e.g. `fingerprint_params: ["arg", "call"]`), and every listed fingerprint parameter must exist in the signature.

### Callbacks

`higher_order` declares callback invocation and result semantics. `callback_param` and zero-based `callback_position` must identify the same formal parameter in `params`. `callback_args` may contain `element_of_arg0`, `element_of_arg1`, `unknown`, or `accumulator_and_element`; `elements_after_callback` represents variadic `Map`-style calls. Result kinds are `list_of_callback_return`, `vector_of`, `same_as_arg0`, `callback_return`, `first_arg`, `simplify`, `fun_value_template`, and `callback_identity`. For `vector_of`, `mode: "opaque"` means the complete result is unknown: it promises neither an atomic vector nor a known length, class, missingness, or element schema. Callback invocation metadata remains independent of this result uncertainty. A result may additionally name its vector `mode`, a `length_arg`, a returned `source_arg`, the `template_position`, whether its length becomes unknown, and whether a list result retains callback element schema. These optional properties preserve package-specific call shapes without encoding function names in the checker. For folds (`accumulator_and_element`), `callback_return` describes the repeated update, not an unconditional final return. Consumers must keep the result unknown unless they can prove the iteration count, initializer behavior, and accumulation mode. They must not borrow the input type, initializer type, or one callback invocation’s type as the final result: zero or singleton inputs can bypass the callback, and later accumulators can change shape.

`higher_order.callback_return_mode` optionally requires each callback result to be one logical, integer, double, or character value. It is independent of the result vector's length and mode. Consumers must allow potentially valid numeric conversions and avoid checking callbacks for known-empty inputs. `callback_args: ["elements_of_arg0"]` supplies one element from each component of the first argument, as in `pmap()`.

### Injected bindings

`injects` declares bindings visible while selected arguments are inferred. It is an array of objects with a required `into` array of parameter names. `strings_from` names source parameters whose string literals (including literals inside `c(...)`) become opaque bindings, while `names` lists fixed opaque bindings. Named call arguments are matched first and unnamed arguments fall back to the declared parameter order. Fixed names apply to function literals nested anywhere inside an `into` argument. For example:

```json
"injects": [
  {"into": ["code"], "strings_from": ["new"]},
  {"into": ["public", "private", "active"], "names": ["self", "private", "super"]}
]
```

### Tidy-evaluation injection

`injection` maps formal names to `"full"` (tidy-evaluation `!!` and `!!!`) or `"splice"` (dynamic dots accepting `!!!` for values and `!!` on the left of `:=`). For example, `rlang::list2()` declares `{"...": "splice"}`. It uses ordinary argument matching, including `...`. Data masking alone does not imply injection: base `with()` evaluates `!!x` as two negations. Known ordinary arguments retain R negation semantics. When a callable has no available evaluation contract, a consumer must allow for argument capture rather than assume repeated negation executes.

## Datasets and S3 methods

`datasets` maps typed package values to R type objects. Despite the legacy
field name, entries may be exported constants as well as conventional package
datasets; consumers resolve them as non-callable values under ordinary
namespace/import provenance. In the `base` stub the entries are inventoried
from the default search path: some name base's own namespace constants
(`letters`, `pi`), while the conventional datasets (`mtcars`, `state.name`)
are provided by the attached `datasets` package rather than by base itself.
`s3_methods` is an array whose entries add
required `generic` and `class` strings to all function signature fields.
Registrations count even when their method function is unexported: the base
inventory generator harvests `S3methods` from installed base/recommended
namespaces and emits conservative signatures for them. Function and R type
objects are closed: unrecognized fields are rejected.

## Global checker semantics

The optional top-level `globals` object contains package data used while resolving ordinary R names and S3 methods. `ambient` lists non-function names available without a local binding, `ambient_functions` lists untyped functions available without a local binding, `s3_generics` lists generic prefixes recognized when splitting `<generic>.<class>` method names, and `s3_split_denylist` lists dotted names that must never be split as S3 methods. Each field is an optional array of strings and defaults to empty.

These values normally belong to the `base` stub. A user-supplied `base` stub replaces the embedded base stub wholesale, so it also controls all four global tables.

Run `Rscript --vanilla scripts/gen_standard_globals.R` to refresh the base
stub's ambient globals, mechanically inventoried base/recommended datasets,
S3 method registrations, and per-package `standard_packages` ownership index
(`exports`, `lazydata`, and `internals` across `base`, `datasets`, `grDevices`,
`graphics`, `methods`, `stats`, and `utils`). Generated datasets are unioned
with the existing map, and existing curated entries are never replaced. Pass
`--check` to verify that all generated inventories are current without writing
the file.

## Attached packages

The optional top-level `attaches` array lists the packages that attaching this package also attaches, in attach order. A meta-package such as tidyverse declares its core packages here, so `library(tidyverse)` makes their stubs resolvable exactly as if each had been attached. Entries must name other packages, each once; they need not have stubs, and a consumer treats an attached package without one as able to supply any name.

## Versioning and consumer compatibility

`schema_version` changes only for structural format changes that an older schema-2 consumer cannot reject reliably on parse. Within schema version 2, objects are closed (`deny_unknown_fields`) and vocabulary values are checked by `ry typeshed validate`, so additive fields, new enum variants, and retired vocabulary entries (such as replacing `double_or_int` with `input_mode`) stay on `"schema_version": "2"` and are coordinated with ry via the consumer pin in `.github/ry-consumer`:

1. New or changed schema vocabulary lands in ry first, with parser, validator, and checker support.
2. `r-typeshed` advances `.github/ry-consumer` to that ry commit and adopts the vocabulary in stubs and inference fixtures.
3. `r-typeshed` cuts a tagged release (`vX.Y.Z`) before ry vendors it. Downstream consumers must vendor tagged releases paired with a compatible ry version rather than mixing an older tag with a newer ry loader.

Package `version` describes the individual stub file's data revision.
