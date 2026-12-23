module IndentationOfModules

using ...IndentationHelpers: INDENT_WIDTH
using JuliaSyntax: sourcetext, view
using ...Properties: is_module, get_module_name, module_body
using ...SyntaxNodeHelpers: ancestors
using ...WhitespaceHelpers: normalized_green_child_range

include("_common.jl")

struct Check <: Analysis.AbstractCheck end
Analysis.id(::Check) = "indentation-of-modules"
Analysis.severity(::Check) = 7
Analysis.synopsis(::Check) = "Do not indent top level module body, do indent submodules"

function Analysis.init(this::Check, ctxt::AnalysisContext)::Nothing
    register_syntaxnode_action(ctxt, is_module, n -> _check(this, ctxt, n))
    return nothing
end

function _check(this::Check, ctxt::AnalysisContext, module_node::SyntaxNode)::Nothing
    module_nest_level = count(is_module, ancestors(module_node; include_self=false))
    exp_indent = INDENT_WIDTH * module_nest_level
    (id_node, name) = get_module_name(module_node)
    module_name = something(name, sourcetext(id_node))

    mod_contents_node = module_body(module_node)
    green_children = children(mod_contents_node.raw)
    green_ranges = [
        normalized_green_child_range(mod_contents_node, i)
        for i in eachindex(green_children)
    ]
    for content_node in children(mod_contents_node)
        # Match by position: green nodes with the same kind and length compare equal, and a
        # statement in parentheses is inside a `parens` node that the syntax tree does not
        # have.
        green_idx = findfirst(r -> content_node.position in r, green_ranges)

        prev_i = prevind(green_children, green_idx)
        is_child = checkbounds(Bool, green_children, prev_i)
        prev_sibling = is_child ? green_children[prev_i] : nothing

        # Previous node is indent
        if !isnothing(prev_sibling) && kind(prev_sibling) == K"NewlineWs"
            ws_range = normalized_green_child_range(mod_contents_node, prev_i)
            # Only report on indent on current line (not newlines)
            whitespace = view(module_node.source, ws_range)
            actual_indent = length(strip(whitespace, ['\r', '\n']))

            if exp_indent != actual_indent
                nudged_range = range(; stop=ws_range.stop, length=actual_indent)
                report_violation(ctxt, this, nudged_range,
                    "Contents of module '$module_name' should have an " *
                    "indentation of width $exp_indent, but found $actual_indent")
            end
        end
    end
    return nothing
end

end # module IndentationOfModules
