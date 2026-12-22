module SingleSpaceAfterCommasAndSemicolons

include("_common.jl")

using ...Properties: is_root_node
using ...SyntaxNodeHelpers

"""
The kinds of token in which a `,` or `;` is text and not punctuation. No identifier has one,
except a name that is written as a string, like `var"a,b"`.
"""
const TEXT_KINDS = KSet"Char Comment String CmdString Identifier"

struct Check <: Analysis.Check end
Analysis.id(::Check) = "single-space-after-commas-and-semicolons"
Analysis.severity(::Check) = 7
Analysis.synopsis(::Check) = "Commas and semicolons are followed, but not preceded, by a space"

function Analysis.init(this::Check, ctxt::AnalysisContext)::Nothing
    register_syntaxnode_action(ctxt, is_root_node, node -> begin
        code = node.source.code
        report_if_space(pos::Integer, func::Function, shouldhave::Integer, msg::String)::Nothing = begin
            range = func(code, pos)
            if length(range) != shouldhave && !contains(code[range], '\n') # skip check if range contains a newline
                report_violation(ctxt, this,
                    source_location(node.source, range.start),
                    range,
                    msg
                    )
            end
            return nothing
        end
        for m in eachmatch(r"[;,]", code) # Find each occurrence in code
            pos = m.offset
            leaf = find_greenleaf(ctxt, pos) # Find the GreenLeaf containing the character
            if kind(leaf.node) ∉ TEXT_KINDS
                report_if_space(pos, _find_whitespace_func(false), 0, "Unexpected whitespace")
                report_if_space(pos, _find_whitespace_func(true), 1, "Expected single whitespace")
            end
        end
    end)
    return nothing
end

function _find_whitespace_func(forward::Bool)::Function
    find = forward ? nextind : prevind
    return (s::AbstractString, start::Integer) -> begin
        p = find(s, start)
        first_find = p
        last_find = nothing
        while p >= firstindex(s) && p <= lastindex(s) && isspace(s[p])
            last_find = p
            p = find(s, p)
        end
        if isnothing(last_find)
            return range(first_find, length=0)
        elseif forward
            return first_find:last_find
        else # backward
            return last_find:first_find
        end
    end
end

end # module SingleSpaceAfterCommasAndSemicolons
