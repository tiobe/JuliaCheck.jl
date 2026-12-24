# JuliaCheck

JuliaCheck is a code checker for the Julia language. It checks input files against a dynamic set of rules (loaded from folder `checks`), parsing those files with [JuliaSyntax](https://github.com/JuliaLang/JuliaSyntax.jl).

## Installation
```
using Pkg
Pkg.add("JuliaCheck")
```

Alternatively, install directly from the source repository:
```
using Pkg
Pkg.add(url="https://github.com/tiobe/JuliaCheck.jl")
```

## Usage

JuliaCheck supports the following arguments:
```
usage: julia -m JuliaCheck [--enable RULES [RULES...]]
                 [--disable DISABLED [DISABLED...]]
                 [--option OPTIONS [OPTIONS...]] [--config CONFIG]
                 [--no-config] [-v] [--ast] [--llt]
                 [--output OUTPUT] [--outputfile OUTPUTFILE]
                 [--diff DIFF] [--version] [-h] infiles...

Code checker for Julia programming language.

positional arguments:
  infiles               One or more Julia files or directories to
                        check with available rules.

optional arguments:
  --enable RULES [RULES...]
                        List of rules to check on the given files. A
                        rule can be followed by settings, as in
                        rule-id:option=value,option=value.
  --disable DISABLED [DISABLED...]
                        List of rules not to check, also not when the
                        configuration file enables them.
  --option OPTIONS [OPTIONS...]
                        Settings of rules, as in
                        rule-id:option=value,option=value. It does not
                        select the rules that are checked, see
                        --enable.
  --config CONFIG       Read the rules and their options from this
                        TOML file, and not from the one in the home
                        folder.
  --no-config           Do not read any configuration file.
  -v, --verbose         Print debugging information.
  --ast                 Print syntax tree for each input file.
  --llt                 Print lossless tree for each input file.
  --output OUTPUT       Select output type. Allowed types:
                        gh, highlighting, json, simple. (default:
                        "highlighting")
  --outputfile OUTPUTFILE
                        Write output to the given file. If left empty,
                        this will write to command line.
  --diff DIFF           Report only the findings on the lines that
                        this diff adds or changes, as written by 'git
                        diff --unified=0'.
  --version             show version information and exit
  -h, --help            show this help message and exit
```

Write the files to be checked first, and the flags after them, as in the examples below:
```
julia -m JuliaCheck file_to_check.jl --enable module-name-casing
```

> **Important: the order matters.** `--enable`, `--disable` and `--option` take a list of values, so files that come after them are read as part of that list and not as files to check. The run then fails with `required argument infiles was not provided`, or with an unknown rule or setting if other files come before. If you write the files after one of these flags, separate them with `--`, which ends the list: `julia -m JuliaCheck --enable module-name-casing -- file_to_check.jl`. With the files first, `--` is not needed.

If the `--enable` option is not provided, all rules are checked, unless a [configuration file](#configuration-file) says otherwise. `--disable` leaves rules out, as in `julia -m JuliaCheck file_to_check.jl --disable use-american-english`.

A rule can have options. An option is set with `rule-id:option=value`, either in the list of `--enable`, which selects the rule, or in the list of `--option`, which does not. The two calls below set the same option of the same rule, and check only that rule:
```
julia -m JuliaCheck file_to_check.jl --enable line-length-limit:max_line_length=100
julia -m JuliaCheck file_to_check.jl --enable line-length-limit --option line-length-limit:max_line_length=100
```
`--option` is the way to set an option and check all rules: without `--enable`, every rule is checked, and the rule with the option gets it.
```
julia -m JuliaCheck file_to_check.jl --option line-length-limit:max_line_length=100
```
- Several options of a rule are separated by commas, `rule-id:option=value,other=value`, and so a value cannot have a comma in it. A flag can have more than one value, as in `--option rule-id:a=1 other-rule:b=2`, and can be given more than once, as in `--enable rule-id --enable other-rule`: the values of all of them count. Keep the files before the flags, or separate them from the last flag with `--`, see the note above.
- A rule that is in the list without a setting uses the default of its options, and so does a rule that is checked because there is no `--enable`. The page of a rule in `docs/rules` tells if it has options.
- A rule that has no such option, a value of another type than the option's, an option that is given twice (also once in `--enable` and once in `--option`), a setting of `--option` for a rule that is not in the list of `--enable` (when there is one, and no rule in it uses that setting, see below), or an `--option` that is not `rule-id:option=value`, is an error, which is reported before any file is checked.
- **A rule can use the option of another rule.** [`short-hand-function-too-complicated`](docs/rules/short-hand-function-too-complicated.md) has no option of its own: it uses `line-length-limit:max_line_length`, also when `line-length-limit` is not checked. The page of the rule says so.
- An option can be a list. On the command line its values are separated by `+`, as in `rule-id:option=first+second`, without spaces and without empty values, and `rule-id:option=` is the empty list. In the [configuration file](#configuration-file) it is an array of text, `option = ["first", "second"]`. A list of the command line replaces the one of the file.
- A number is written with decimal digits, and a sign if it needs one, without spaces around it: `max_line_length=100`, not `0x64` or ` 100`.

Example:
```
julia -e 'import Pkg; Pkg.add("JuliaCheck")'
julia -m JuliaCheck file_to_check.jl --enable module-name-casing single-module-file
```

A file that cannot be parsed is reported as an error and is not checked. The other files are still checked, and `julia -m JuliaCheck` then exits with status 1. From the REPL, `main` returns 1 in that case, and `nothing` otherwise.

The equivalent call from Julia's REPL would be:
```
import JuliaCheck
JuliaCheck.main(["file_to_check.jl", "--enable", "module-name-casing", "single-module-file"])
```

## GitHub annotations

`--output gh` writes a GitHub workflow command (`::error`, `::warning` or `::notice`) for each finding, which GitHub shows on the line of the finding. Severity 1 to 3 is an error, 4 to 6 a warning and 7 to 9 a notice. GitHub shows at most 10 annotations of each level per step, so only the most severe are written. When `GITHUB_STEP_SUMMARY` is set, as it is in a GitHub job, a table of all the findings is appended to that file. It links each rule to its page at the release tag of the JuliaCheck that runs.

`--diff` keeps the findings that start on a line that a pull request adds or changes. It works with every output type:
```
git diff --unified=0 "$BASE_SHA" HEAD -- '*.jl' > changes.diff
julia -m JuliaCheck src --output gh --diff changes.diff
```
The paths of a diff are relative to the root of the repository: run JuliaCheck there, or set `GITHUB_WORKSPACE` to it, which a GitHub job does.

## Configuration file

The rules that run and their options can be set in a [TOML](https://toml.io) file, see [the example](docs/juliacheck.example.toml), which lists every rule, commented out, so that its line can be copied:

```toml
[rules]
enable  = []                          # empty or missing: every rule, minus `disable`
disable = ["use-american-english", "do-not-comment-out-code"]

[options.line-length-limit]
max_line_length = 100
```

JuliaCheck reads one file at most, the first of these:

1. No file at all with `--no-config`, which cannot be given together with `--config`. Use it where the result must not depend on the machine, as in CI.
2. The file of `--config PATH`.
3. `juliacheck/config.toml` in `$XDG_CONFIG_HOME`, if that variable is set and not empty, and in `~/.config` otherwise, if the file exists.

With `enable` not empty, the rules of `enable` that are not in `disable` run. With `enable` empty, all rules that are not in `disable` run. A rule that is in both does not run, and JuliaCheck says so.

The command line wins over the file:

- `--enable` replaces the `enable` list of the file, and its rules run also when the file disables them.
- `--disable` adds to the `disable` list of the file.
- An option has the value of the command line, then of the file, then the default of the rule. An option can be in both places.

A value of the file has the type of its option: `max_line_length = 100`, not `"100"`. A relative path, as of `company_file`, is relative to the folder of the file, not to where JuliaCheck is run.

The whole file is checked before the first Julia file is read. A table or key that is not one of the above, an unknown rule, an unknown option or a value of the wrong type is an error, also for a rule that does not run.

## Silencing a report on one line

A comment that names rules removes their reports from one line:

```julia
x = compute()  # juliacheck: ignore avoid-global-variables

# juliacheck: ignore avoid-global-variables global-variables-upper-snake-case
y = compute()
```

- A comment at the end of a line of code is about that line. A comment on a line of its own is about every line down to the next one that has code, and that one, so it also silences reports on the comment lines in between.
- Only the named rules are silenced. Their ids are separated by spaces.
- A reason can follow the ids, after `--` or `#`: `# juliacheck: ignore rule-id -- why`.
- A report belongs to the line where it starts. A rule that reports a whole function, for example, is silenced on the first line of the function.
- An unknown rule id or a comment that starts with `juliacheck:` and cannot be read gives a warning, and the run goes on.
- `line-length-limit` counts the comment as part of the line. If the comment would make the line too long, put it on the line above.

To silence a rule everywhere, use the [configuration file](#configuration-file) or `--disable`.

## Available rules

Each rule has its own page, with its goal, what it reports, and examples of bad and good style.
Follow the link of a rule to read it.

| Rule ID | Description |
|------|-------------|
|[`avoid-complicated-boolean-expressions`](docs/rules/avoid-complicated-boolean-expressions.md)|Limit the number of boolean operators to two per boolean expression|
|[`avoid-containers-with-abstract-types`](docs/rules/avoid-containers-with-abstract-types.md)|Avoid containers with abstract types|
|[`avoid-extraneous-whitespace-between-open-and-close-characters`](docs/rules/avoid-extraneous-whitespace-between-open-and-close-characters.md)|Avoid extraneous whitespace inside parentheses, square brackets or braces|
|[`avoid-global-variables`](docs/rules/avoid-global-variables.md)|Avoid global variables when possible|
|[`avoid-hard-coded-numbers`](docs/rules/avoid-hard-coded-numbers.md)|Avoid hard-coded numbers|
|[`avoid-manual-index-counters`](docs/rules/avoid-manual-index-counters.md)|Do not implement your own index counter|
|[`avoid-metaprogramming`](docs/rules/avoid-metaprogramming.md)|Reading and writing macros is tricky. Avoid writing macros|
|[`avoid-non-ascii-characters`](docs/rules/avoid-non-ascii-characters.md)|Avoid non-ascii characters such as ∈, ∉, ≈, ≠, ≤, ≥|
|[`avoid-resizing-arrays-and-vectors-after-initialization`](docs/rules/avoid-resizing-arrays-and-vectors-after-initialization.md)|Avoid resizing arrays and vectors after initialization|
|[`blank-lines-near-selected-reserved-words`](docs/rules/blank-lines-near-selected-reserved-words.md)|Insert one empty line around a multiline block|
|[`consistent-line-endings`](docs/rules/consistent-line-endings.md)|Make sure that the line endings are consistent within a file|
|[`do-not-change-generated-indices`](docs/rules/do-not-change-generated-indices.md)|Do not change generated indices|
|[`do-not-change-non-container-consts`](docs/rules/do-not-change-non-container-consts.md)|Do not change non-container constants|
|[`do-not-comment-out-code`](docs/rules/do-not-comment-out-code.md)|Do not comment out code|
|[`do-not-create-global-variables-in-functions`](docs/rules/do-not-create-global-variables-in-functions.md)|Create global variables at the module level|
|[`do-not-nest-multiline-comments`](docs/rules/do-not-nest-multiline-comments.md)|Don't nest multiline comments|
|[`do-not-redefine-structs`](docs/rules/do-not-redefine-structs.md)|Do not redefine structs|
|[`do-not-set-variables-to-inf`](docs/rules/do-not-set-variables-to-inf.md)|Do not set variables to Inf, Inf16, Inf32 or Inf64|
|[`do-not-set-variables-to-nan`](docs/rules/do-not-set-variables-to-nan.md)|Do not set variables to NaN, NaN16, NaN32 or NaN64|
|[`do-not-type-annotate-values`](docs/rules/do-not-type-annotate-values.md)|Do not type annotate values|
|[`document-constants`](docs/rules/document-constants.md)|Constants must have a docstring|
|[`exclamation-mark-in-function-identifier-if-mutating`](docs/rules/exclamation-mark-in-function-identifier-if-mutating.md)|Only functions postfixed with an exclamation mark can mutate an argument|
|[`function-arguments-lower-snake-case`](docs/rules/function-arguments-lower-snake-case.md)|Function arguments must be written in "lower_snake_case"|
|[`function-identifiers-in-lower-snake-case`](docs/rules/function-identifiers-in-lower-snake-case.md)|Function name should be written in "lower_snake_case"|
|[`functions-in-boolean-expressions`](docs/rules/functions-in-boolean-expressions.md)|Only one boolean operator is allowed if the expression calls one or more functions|
|[`functions-mutate-only-zero-or-one-arguments`](docs/rules/functions-mutate-only-zero-or-one-arguments.md)|Functions should change only one or zero argument(s)|
|[`global-non-const-variables-should-have-type-annotations`](docs/rules/global-non-const-variables-should-have-type-annotations.md)|Global non-const variables should have type annotations|
|[`global-variables-upper-snake-case`](docs/rules/global-variables-upper-snake-case.md)|Casing of globals|
|[`immutable-global-containers`](docs/rules/immutable-global-containers.md)|Global container variables should be immutable|
|[`implement-unions-as-consts`](docs/rules/implement-unions-as-consts.md)|Implement Unions as const|
|[`indentation-level-of-comments`](docs/rules/indentation-level-of-comments.md)|Indent comments like the surrounding code|
|[`indentation-levels-are-four-spaces`](docs/rules/indentation-levels-are-four-spaces.md)|Indentation should be a multiple of four spaces|
|[`indentation-of-modules`](docs/rules/indentation-of-modules.md)|Do not indent top level module body, do indent submodules|
|[`infinite-while-loop`](docs/rules/infinite-while-loop.md)|Do not use while true|
|[`leading-and-trailing-digits`](docs/rules/leading-and-trailing-digits.md)|Floating-point numbers should always have one digit before the decimal point and at least one after|
|[`limit-nesting-of-open-and-close-characters`](docs/rules/limit-nesting-of-open-and-close-characters.md)|Limit the number of paired characters like (), [], "" and {}|
|[`line-length-limit`](docs/rules/line-length-limit.md)|A line of Julia code contains 92 characters or less|
|[`location-of-global-variables`](docs/rules/location-of-global-variables.md)|Global variables should be placed at the top of a module or file|
|[`long-form-functions-have-a-terminating-return-statement`](docs/rules/long-form-functions-have-a-terminating-return-statement.md)|Long form functions should end with an explicit return statement|
|[`missing-copyright-notice`](docs/rules/missing-copyright-notice.md)|Missing copyright notice|
|[`module-end-comment`](docs/rules/module-end-comment.md)|The end statement of a module should have a comment with the module name|
|[`module-export-location`](docs/rules/module-export-location.md)|Exports should be implemented after the include instructions|
|[`module-import-location`](docs/rules/module-import-location.md)|Packages should be imported after the module keyword|
|[`module-include-location`](docs/rules/module-include-location.md)|The list of included files should be after the list of imported packages|
|[`module-name-casing`](docs/rules/module-name-casing.md)|Package names and module names should be written in UpperCamelCase|
|[`module-single-export-line`](docs/rules/module-single-export-line.md)|The list of exports should contain one identifier per line, in alphabetical order|
|[`module-single-import-line`](docs/rules/module-single-import-line.md)|The list of packages should be in alphabetical order|
|[`multiline-comments-for-many-lines`](docs/rules/multiline-comments-for-many-lines.md)|Use multiline comments for large blocks|
|[`nesting-of-conditional-statements`](docs/rules/nesting-of-conditional-statements.md)|Avoid deep nesting of conditional statements|
|[`newline-at-file-end`](docs/rules/newline-at-file-end.md)|Single newline at the end of file|
|[`no-global-in-functions-unless-changed`](docs/rules/no-global-in-functions-unless-changed.md)|Use the global keyword only in functions changing a global, non-const variable|
|[`no-global-keyword-in-global-scope`](docs/rules/no-global-keyword-in-global-scope.md)|The keyword 'global' should not be used in global scope|
|[`no-whitespace-around-type-operators`](docs/rules/no-whitespace-around-type-operators.md)|Do not add whitespace around type operators|
|[`omit-trailing-white-space`](docs/rules/omit-trailing-white-space.md)|Omit white space at the end of a line|
|[`one-expression-per-line`](docs/rules/one-expression-per-line.md)|The number of expressions per line is limited to one|
|[`piping-limit-exceeded`](docs/rules/piping-limit-exceeded.md)|Limit the number of function chaining operators to two per expression|
|[`prefer-const-variables-over-non-const-global-variables`](docs/rules/prefer-const-variables-over-non-const-global-variables.md)|Prefer const variables over non-const global variables|
|[`prefer-immutable-structs`](docs/rules/prefer-immutable-structs.md)|Immutable structs are preferred over mutable structs|
|[`prefix-of-abstract-type-names`](docs/rules/prefix-of-abstract-type-names.md)|Abstract type names should be prefixed by "Abstract"|
|[`short-hand-function-too-complicated`](docs/rules/short-hand-function-too-complicated.md)|Short-hand notation with concise functions|
|[`single-module-file`](docs/rules/single-module-file.md)|Single module per file|
|[`single-space-after-commas-and-semicolons`](docs/rules/single-space-after-commas-and-semicolons.md)|Commas and semicolons are followed, but not preceded, by a space|
|[`space-around-binary-infix-operators`](docs/rules/space-around-binary-infix-operators.md)|Selected binary infix operators and the = character are followed and preceded by a single space|
|[`struct-members-are-in-lower-snake-case`](docs/rules/struct-members-are-in-lower-snake-case.md)|Struct members should be in "lower_snake_case"|
|[`too-complicated-list-comprehension`](docs/rules/too-complicated-list-comprehension.md)|Use another loop for this complicated list comprehension|
|[`too-many-types-in-unions`](docs/rules/too-many-types-in-unions.md)|Too many types in Unions|
|[`type-names-upper-camel-case`](docs/rules/type-names-upper-camel-case.md)|Type names should be in "UpperCamelCase"|
|[`underscore-prefix-for-private-functions`](docs/rules/underscore-prefix-for-private-functions.md)|Private functions are prefixed with one underscore _ character|
|[`unions-upper-camel-case`](docs/rules/unions-upper-camel-case.md)|Unions should be implemented in UpperCamelCase|
|[`use-american-english`](docs/rules/use-american-english.md)|Comments should be in the American-English language|
|[`use-dot-macro-for-complicated-broadcasts`](docs/rules/use-dot-macro-for-complicated-broadcasts.md)|Use the @. macro for complicated broadcasting|
|[`use-eachindex-to-iterate-indices`](docs/rules/use-eachindex-to-iterate-indices.md)|Use eachindex() instead of a constructed range for iteration over a collection|
|[`use-enumerate-only-if-using-element-and-index`](docs/rules/use-enumerate-only-if-using-element-and-index.md)|Use enumerate only if the element and its index are used|
|[`use-isapprox-for-comparing-floating-point-values`](docs/rules/use-isapprox-for-comparing-floating-point-values.md)|Use isapprox for comparing floating point values|
|[`use-isinf-to-check-for-infinite`](docs/rules/use-isinf-to-check-for-infinite.md)|Use isinf to check for infinite values|
|[`use-ismissing-to-check-for-missing-values`](docs/rules/use-ismissing-to-check-for-missing-values.md)|Use ismissing to check for missing values|
|[`use-isnan-to-check-for-nan`](docs/rules/use-isnan-to-check-for-nan.md)|Use isnan to check for not-a-number values|
|[`use-isnothing-to-check-for-nothing-values`](docs/rules/use-isnothing-to-check-for-nothing-values.md)|Use isnothing to check variables for nothing|
|[`use-parentheses-in-compound-boolean-expressions`](docs/rules/use-parentheses-in-compound-boolean-expressions.md)|Use parentheses to clarify boolean expressions|
|[`use-spaces-instead-of-tabs`](docs/rules/use-spaces-instead-of-tabs.md)|Use spaces instead of tabs for indentation|
|[`variables-containing-types-must-be-const`](docs/rules/variables-containing-types-must-be-const.md)|Implement variables that contain types as consts|
|[`variables-have-fixed-types`](docs/rules/variables-have-fixed-types.md)|Types of variables should not change|
|[`whitespace-around-subtype-operator`](docs/rules/whitespace-around-subtype-operator.md)|Incorrect spacing around <:, the subtype operator|
