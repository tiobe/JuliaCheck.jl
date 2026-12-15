# `multiline-comments-for-many-lines`

Use multiline comments for large blocks.

Severity: 9

## Goal

A long explanation written as a row of `#` lines is hard to edit and to move. A multiline comment `#= ... =#` keeps the text together, and it can be commented out or moved as a unit.

## What is reported

- Five or more consecutive comment lines, with nothing but whitespace between them. The report covers the whole block.
- A docstring is not a comment and is not reported.

## Examples

**Bad style:**

```julia
# This function reads the settings of the user.
# The settings are stored in a file in the home directory.
# If the file does not exist, a default file is created.
# The default values come from the global configuration.
# Errors are logged and not thrown.
function read_settings()::Nothing
    return nothing
end
```

**Good style:**

```julia
#=
This function reads the settings of the user.
The settings are stored in a file in the home directory.
If the file does not exist, a default file is created.
The default values come from the global configuration.
Errors are logged and not thrown.
=#
function read_settings()::Nothing
    return nothing
end
```
