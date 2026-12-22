# `missing-copyright-notice`

Missing copyright notice.

Severity: 2

## Goal

The most important comment in source code is the copyright statement. It should be at the start of every file, and it should name the owner of the code. Without it, the owner may not be able to prove that the code is theirs, and then anybody is free to copy it. The owner is not the same for every project, and a company can be renamed or taken over, so the rule does not know any name: the names that it accepts are the ones that you give it.

> Rationale: legal issues.

## What is reported

- A file that does not start with a comment, so there is no copyright notice before the first code. A docstring is not a comment, and a notice after the first line of code is too late.
- A file whose comments at the start have no copyright notice: it needs `©`, `(C)` or `Copyright`, in upper or lower case, in the comments before the first line of code.
- A file whose copyright notice does not name one of the accepted owners.
- The report is on the first line of the first comment, or of the code if there is no comment. If a notice is there but names another owner, it is on the line of the comment that has the notice.

What counts:

- A notice is in the comments before the first code of the file, all of them taken together. It can be one comment, `#= ... =#`, or several lines, `#`, and it can be after other comments, like a shebang line. The word and the name can be on different lines, but a name must be on one line.
- The owner is accepted if its name is somewhere in these comments, whatever the case: `Foobar Systems B.V.` is in `# Copyright (c) 2025, Foobar Systems B.V.`.
- The year does not matter: it can be anything, or be left out.

Not reported:

- A file that has no code and no comment, only white space. It has nothing to protect.
- Any file, if no name is given: see the options.

## Options

The rule is silent until it is told who the owner is, because it is not for JuliaCheck to say who that is. Give it one name, a file with many names, or both:

- `company`: one name, as in `--option missing-copyright-notice:company="Foobar Systems B.V."`. Because a comma separates the settings of a rule, the name cannot have a comma in it; put such a name in a file.
- `company_file`: the path of a text file with one name on each line, as in `--option missing-copyright-notice:company_file=owners.txt`. A relative path is relative to where JuliaCheck is run, or, in a [configuration file](../../README.md#configuration-file), to the folder of that file. White space around a name and empty lines are ignored. A company can have more than one name, because it has been renamed or taken over, and every name in the file is accepted.

Both can also be set in the configuration file, in the table `[options.missing-copyright-notice]`.

If both are given, a name is accepted if it is the `company` or one of the names in the file. Set the options with `--option`, which keeps all the rules, or with `--enable` and the same settings, which checks only this rule:

```
julia -m JuliaCheck file.jl --enable missing-copyright-notice:company="Foobar Systems B.V."
julia -m JuliaCheck file.jl --option missing-copyright-notice:company=ACME,company_file=owners.txt
```

A file that does not exist or cannot be read, an empty file, and a `company` that is only white space are errors, and they are reported before any file is checked. A file with no names would otherwise silence the rule without notice.

## Examples

**Bad style:** <!-- options: company=Foobar Systems B.V. -->

```julia
module Example

f(x) = x + 1

end # module Example
```

**Bad style:** <!-- options: company=Foobar Systems B.V. -->

```julia
# This module has helpers for the examples.

module Example

f(x) = x + 1

end # module Example
```

**Bad style:** <!-- options: company=Foobar Systems B.V. -->

```julia
# Copyright (c) 2025, Somebody Else

module Example

f(x) = x + 1

end # module Example
```

**Good style:** <!-- options: company=Foobar Systems B.V. -->

```julia
#=-----------------------------------------------------------------------------
|
|                  Copyright (c) 2025, Foobar Systems B.V.
|
|----------------------------------------------------------------------------=#

module Example

f(x) = x + 1

end # module Example
```

A file that was created in 2022 and changed in 2023 and 2024 can keep the years that it has:

**Good style:** <!-- options: company=Foobar Systems B.V. -->

```julia
# Copyright (c) 2022-2024 Foobar Systems B.V.

module Example

f(x) = x + 1

end # module Example
```
