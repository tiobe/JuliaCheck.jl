# `module-name-casing`

Package names and module names should be written in UpperCamelCase.

Severity: 5

## Goal

Julia code names modules and packages in UpperCamelCase, like `LinearAlgebra`. One style lets a reader tell a module from a variable or a function at a glance.

## What is reported

- A module whose name does not start with a capital letter, has an underscore or a space, or has two capital letters in a row. The report is on the name.

## Examples

**Bad style:**

```julia
module shape_tools
end # module shape_tools

module Shape_Tools
end # module Shape_Tools
```

**Good style:**

```julia
module ShapeTools
end # module ShapeTools
```

## Notes

- Names with an acronym, like `HTTPClient`, have two capital letters in a row. Write them as `HttpClient`.
