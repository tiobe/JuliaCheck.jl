module ModuleSingleExportLine

include("_common.jl")
using ...OrderingHelpers: first_out_of_order
using ...Properties: is_export, is_module

using JuliaSyntax: byte_range

struct Check<:Analysis.Check end
Analysis.id(::Check) = "module-single-export-line"
Analysis.severity(::Check) = 9

"The synopsis of the rule."
const SYNOPSIS =
    "The list of exports should contain one identifier per line, in alphabetical order"

function Analysis.init(this::Check, ctxt::AnalysisContext)::Nothing
    register_syntaxnode_action(ctxt, is_module, n -> _check(this, ctxt, n))
    return nothing
end

"""
Check the `export` statements of one module. As in `module-single-import-line`, the
statements of a module form a single list: the order is checked across them, and a nested
module has a list of its own.
"""
function _check(this::Check, ctxt::AnalysisContext, module_node::SyntaxNode)::Nothing
    @assert kind(module_node) == K"module" "Expected a [module] node, got [$(kind(module_node))]."
    @assert numchildren(module_node) == 2 "This module has a weird shape: " * string(module_node)
    @assert kind(children(module_node)[2]) == K"block" "The second child of a [module] node is not a [block]!"

    exports = filter(is_export, children(children(module_node)[2]))
    identifiers = reduce(vcat, children.(exports); init=SyntaxNode[])

    _check_one_identifier_per_line(this, ctxt, identifiers)
    _check_ordering(this, ctxt, identifiers)
    return nothing
end

"""
Report, for every line that holds more than one identifier, the identifiers that follow
the first one: those are the ones to move to a line of their own. `identifiers` are those
of all the `export` statements of the module, in the order they are written, so
`export a; export b` is reported as well as `export a, b`.
"""
function _check_one_identifier_per_line(
    this::Check,
    ctxt::AnalysisContext,
    identifiers::Vector{SyntaxNode}
)::Nothing
    first_on_line = 1
    while first_on_line <= length(identifiers)
        line = first(source_location(identifiers[first_on_line]))

        last_on_line = first_on_line
        while last_on_line < length(identifiers) &&
                first(source_location(identifiers[last_on_line + 1])) == line
            last_on_line += 1
        end

        if last_on_line > first_on_line
            _report(this, ctxt, identifiers[first_on_line + 1], identifiers[last_on_line],
                "Export only one identifier per line.")
        end
        first_on_line = last_on_line + 1
    end
    return nothing
end

"""
Report the first identifier that is not in alphabetical order, ignoring case and accents.
`identifiers` are those of all the `export` statements of the module, in the order they
are written. Only one violation is reported per module, as `module-single-import-line` does.

Entries without a name (see `_name`) are left out of the order.
"""
function _check_ordering(
    this::Check,
    ctxt::AnalysisContext,
    identifiers::Vector{SyntaxNode}
)::Nothing
    named = filter(identifier -> !isnothing(_name(identifier)), identifiers)
    first_unordered = first_out_of_order(_name(identifier) for identifier in named)
    if !isnothing(first_unordered)
        identifier = named[first_unordered]
        _report(this, ctxt, identifier, identifier, "Exported identifiers should be in alphabetical order.")
    end
    return nothing
end

"""
The name an exported entry is ordered by, or `nothing` if the source does not tell it.

- A macro is ordered by its name, without the `@`: `@time` goes among the names starting
  with `t`.
- `var"a b"` is ordered by what is between the quotes.
- Anything else has no name: an interpolation (`\$name`), whose value is only known when
  the code runs, and an error node, which a file that parses does not have.
"""
function _name(identifier::SyntaxNode)::Union{AbstractString, Nothing}
    if kind(identifier) in KSet"Identifier MacroName"
        return sourcetext(identifier)
    elseif kind(identifier) == K"var"
        return sourcetext(only(children(identifier)))
    end
    return nothing
end

"""
Report the text from the start of `first_node` to the end of `last_node`.

The node of a macro name leaves out its `@`, which is part of what the user wrote, so
the reported range is moved one position to the left to include it.
"""
function _report(
    this::Check,
    ctxt::AnalysisContext,
    first_node::SyntaxNode,
    last_node::SyntaxNode,
    message::String
)::Nothing
    line, column = source_location(first_node)
    at_sign = kind(first_node) == K"MacroName" ? 1 : 0
    range = (first(byte_range(first_node)) - at_sign):last(byte_range(last_node))
    report_violation(ctxt, this, (line, column - at_sign), range, message)
    return nothing
end

end # module ModuleSingleExportLine
