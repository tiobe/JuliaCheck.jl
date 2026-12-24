module Analysis

using ..AnnotationHelpers: annotation_problems, silenced_rules
import InteractiveUtils: subtypes

using JuliaSyntax
import JuliaSyntax: SyntaxNode, GreenNode, kind, sourcetext, source_location

# Here to keep Properties importable as ..Properties by SymbolTable.
# Mainly to ensure that it's imported in the same way by both
# production code and tests.
using ..Properties
using ..SymbolTable
using ..TypeAliasHelpers: known_type_names

export AbstractCheck
export AnalysisContext
export dfs_traversal
export find_greenleaf
export find_syntaxnode_at_position
export GreenLeaf
export id
export init
export kind
export known_types
export options
export path_options
export register_syntaxnode_action
export report_violation
export run_analysis
export severity
export source_location
export sourcetext
export synopsis
export Violation

"The abstract base type for all checks."
abstract type AbstractCheck end
id(this::AbstractCheck)::String = error("id() not implemented for this check")
synopsis(this::AbstractCheck)::String = error("synopsis() not implemented for this check")
severity(this::AbstractCheck)::Int = error("severity() not implemented for this check")
init(this::AbstractCheck, ctxt) = error("init() not implemented for this check")

"""
The options of a type of check: a `NamedTuple` with the name and the type of the value of
each option, `(max_line_length=Int,)`. A check without options gives an empty one.

A check that has options has a keyword constructor with a keyword for each of them, where
the default is what the rule needs without any setting, so `Check()` is the check with the
default of every option. `--option rule-id:name=value` sets an option from the command line,
and so does `--enable rule-id:name=value`, which also limits the rules that run to the ones
that it lists, see `RuleOptions`.

The name of an option is the name of a keyword of the constructor and of the field of the
check that holds it, and the type is the type of that field. The constructor refuses a value
that the check cannot use, with an `ArgumentError`: the command line creates each check once
before it reads the first file, which is how a wrong setting is reported at the start, and
not for the first file that the check reaches.
"""
options(::Type{<:AbstractCheck}) = NamedTuple()

"""
The names of the options of a type of check whose value is the path of a file. A relative
path in the configuration file is relative to the folder of that file, and one on the
command line is relative to the current folder.
"""
path_options(::Type{<:AbstractCheck}) = ()

"""
The options that a type of check takes from another rule, as `name=rule-id`: the check has a
keyword `name` in its constructor, which gets the value that the option `name` of the rule
`rule-id` is set to, also if that rule does not run. It is not an option of the check
itself, so it is not set for it. The documentation of the rule has to say which rule to set.
"""
shared_options(::Type{<:AbstractCheck}) = NamedTuple()

struct Violation
    check::AbstractCheck
    sourcefile::SourceFile
    linepos::Tuple{Int, Int} # The line and column of the violation
    # The byte range in the source code. It ends on the last byte of the text, as the range
    # of a syntax node does, or on the first byte of the last character, as the range of a
    # green leaf does, which is the same unless that character takes more than one byte.
    bufferrange::UnitRange{Int}
    msg::String
end

struct GreenLeaf
    sourcefile::SourceFile
    node::GreenNode
    # The byte range in the source code. It ends on the first byte of the last character, so
    # it is a valid index range: `sourcefile.code[range]` is the text of the leaf.
    range::UnitRange{Int}
end

"Returns the source code for the GreenLeaf."
sourcetext(gl::GreenLeaf)::String = gl.sourcefile.code[gl.range]
"Returns the kind of the GreenNode inside the GreenLeaf."
kind(gl::GreenLeaf) = kind(gl.node)
source_location(gl::GreenLeaf) = source_location(gl.sourcefile, gl.range.start)

const NullableGreenLeaf = Union{GreenLeaf, Nothing}

"The names of the types of a file, or nothing before they are collected."
const NullableTypeNames = Union{Set{String}, Nothing}

struct CheckRegistration
    # A predicate function that determines if the action applies to a SyntaxNode
    predicate::Function
    action::Function # The action to be performed on SyntaxNode when the predicate applies
end

struct AnalysisContext
    root_node::SyntaxNode
    greenleaves::Vector{GreenLeaf}
    registrations::Vector{CheckRegistration} # Holds registrations of syntax node actions.
    violations::Vector{Violation}
    symboltable::SymbolTableStruct
    # The names of the types of the file, filled the first time that a check asks for them.
    known_type_names::Ref{NullableTypeNames}

    function AnalysisContext(node::SyntaxNode, greenleaves::Vector{GreenLeaf})
        return new(
            node, greenleaves, CheckRegistration[], Violation[], SymbolTableStruct(),
            Ref{NullableTypeNames}(nothing)
        )
    end
end

"""
The names that are known to be types in the file of `ctxt`, see `known_type_names`. The
tree is walked the first time that a check asks, and the checks that analyze the file after
that share the result.
"""
function known_types(ctxt::AnalysisContext)::Set{String}
    known = ctxt.known_type_names[]
    if isnothing(known)
        known = known_type_names(ctxt.root_node)
        ctxt.known_type_names[] = known
    end
    return known
end

"Finds GreenLeaf containing given position."
function find_greenleaf(ctxt::AnalysisContext, pos::Int)::NullableGreenLeaf
    return _find_greenleaf(ctxt.greenleaves, pos)
end

"Performs a binary search to find the GreenLeaf containing given position."
function _find_greenleaf(leaves::Vector{GreenLeaf}, pos::Int)::NullableGreenLeaf
    low = 1
    high = length(leaves)
    while low <= high
        mid_idx = low + div(high - low, 2)
        mid_leaf = leaves[mid_idx]
        mid_range = mid_leaf.range

        if pos in mid_range
            return mid_leaf
        elseif pos < mid_range.start
            high = mid_idx - 1
        else # pos > mid_range.stop
            low = mid_idx + 1
        end
    end
    return nothing
end

function _get_green_leaves!(
    list::Vector{GreenLeaf}, sf::SourceFile, node::GreenNode, pos::Int
)::Nothing
    cs = children(node)
    if isnothing(cs)
        rng = range(pos, prevind(sf.code, pos + node.span))
        push!(list, GreenLeaf(sf, node, rng))
        return nothing
    end

    p = pos
    for child in cs
        _get_green_leaves!(list, sf, child, p)
        p += child.span
    end
    return nothing
end

function _get_green_leaves(node::SyntaxNode)::Vector{GreenLeaf}
    list::Vector{GreenLeaf} = Vector()
    _get_green_leaves!(list, node.source, node.raw, node.data.position)
    return list
end

"""
    find_syntaxnode_at_position(node::SyntaxNode, pos::Integer)::NullableSyntaxNode

Finds the most specific SyntaxNode that spans the byte position `pos` of the source code.
"""
function find_syntaxnode_at_position(node::SyntaxNode, pos::Integer)::NullableSyntaxNode
    # Check if the current node's range contains the position.
    if ! (pos in JuliaSyntax.byte_range(node))
        return nothing
    end

    # Iterate through children to find a more specific node.
    for child in something(children(node), [])
        found_child = find_syntaxnode_at_position(child, pos)
        if ! isnothing(found_child)
            return found_child
        end
    end

    # If no child contains the position, this node is the most specific node
    return node
end

"""
    find_syntaxnode_at_position(ctxt::AnalysisContext, pos::Integer)::NullableSyntaxNode

Finds the most specific SyntaxNode that spans the byte position `pos` of the source code.
"""
function find_syntaxnode_at_position(
    ctxt::AnalysisContext, pos::Integer
)::NullableSyntaxNode
    return find_syntaxnode_at_position(ctxt.root_node, pos)
end

"Should be called by checks in their init function to register actions."
function register_syntaxnode_action(
    ctxt::AnalysisContext, predicate::Function, func::Function
)::Nothing
    push!(ctxt.registrations, CheckRegistration(predicate, func))
    return nothing
end

"""
    Reports a violation for a check in the analysis context.

    Use `offsetspan` to specify the range of the violation relative to the node's position.
 """
function report_violation(
    ctxt::AnalysisContext, check::AbstractCheck, node::SyntaxNode, msg::String;
    offsetspan::Union{Nothing, Tuple{Int, Int}}=nothing
    )::Nothing
    linepos = JuliaSyntax.source_location(node)
    bufferrange = JuliaSyntax.byte_range(node)

    if ! isnothing(offsetspan)
        bufferrange = range(bufferrange.start + offsetspan[1], length=offsetspan[2])
    end

    source = ctxt.root_node.source
    push!(ctxt.violations, Violation(check, source, linepos, bufferrange, msg))
    return nothing
end

"""
Reports a violation on location `linepos` and range `bufferrange` in the current context.
"""
function report_violation(ctxt::AnalysisContext, check::AbstractCheck,
    linepos::Tuple{Int, Int},
    bufferrange::UnitRange{Int},
    msg::String
    )::Nothing
    source = ctxt.root_node.source
    push!(ctxt.violations, Violation(check, source, linepos, bufferrange, msg))
    return nothing
end

"""
Report on `bufferrange` in the current file.
Note that this assumes `ctxt.root_node.source` points to the current file.
"""
function report_violation(ctxt::AnalysisContext, check::AbstractCheck,
    bufferrange::UnitRange{Int},
    msg::String
    )::Nothing
    source = ctxt.root_node.source
    linepos = JuliaSyntax.source_location(source, bufferrange.start)
    push!(ctxt.violations, Violation(check, source, linepos, bufferrange, msg))
    return nothing
end

function dfs_traversal(
    ctxt::AnalysisContext, node::SyntaxNode, visitor_func::Function
)::Nothing
    # 1. Update the symbol table before running on the node.
    update_symbol_table_on_node_enter!(ctxt.symboltable, node)

    # 2. Process the current node (Pre-order: process before children)
    visitor_func(node)

    # 3. Recursively visit children, except those of quoted code.
    if !is_quoted_code(node)
        for child_node in something(JuliaSyntax.children(node), ())
            dfs_traversal(ctxt, child_node, visitor_func)
        end
    end

    # 4. Update the symbol table when leaving a node.
    #    Needs to be done here, in the DFS - because
    #    a node needs to be processed inside its scope.
    #    Every node that is entered is left, also when its children are not visited.
    update_symbol_table_on_node_leave!(ctxt.symboltable, node)
    return nothing
end

"Load all check modules in checks directory."
function discover_checks()::Nothing
    checks_path = joinpath(@__DIR__, "..", "checks")
    include_dependency(checks_path) # Mark directory contents as precompilation dependency
    for file in filter(f -> endswith(f, ".jl"), readdir(checks_path, join=true))
        try
            include(file)
            include_dependency(file)
        catch exception
            @warn "Failed to load check '$(basename(file))':" exception
        end
    end
    return nothing
end

function _invoke_checks(ctxt::AnalysisContext, node::SyntaxNode)::Nothing
    visitor(n::SyntaxNode)::Nothing = begin
        for reg in ctxt.registrations
            if reg.predicate(n)
                reg.action(n)
            end
        end
        return nothing
    end

    # TODO: Is the enter and exit on the main level really necessary?
    enter_main_module!(ctxt.symboltable)
    dfs_traversal(ctxt, node, visitor)
    exit_main_module!(ctxt.symboltable)
    return nothing
end

function run_analysis(sourcefile::SourceFile, checks::Vector{AbstractCheck};
        print_ast::Bool=false,
        print_llt::Bool=false,
    )::Vector{Violation}

    if length(checks) >= 1
        @debug "Enabled rules:\n" * join(map(id, checks), "\n")
    else
        throw(ArgumentError("No rules to check"))
    end

    # A warning of the parser, such as parentheses that are not needed, is about code that
    # can be checked like any other. Errors still throw.
    syntaxNode = JuliaSyntax.parseall(
        SyntaxNode, sourcefile.code; filename=sourcefile.filename, ignore_warnings=true)
    ctxt = AnalysisContext(syntaxNode, _get_green_leaves(syntaxNode))
    for check in checks
        init(check, ctxt)
    end

    if print_ast
        println("Showing AST:")
        show(stdout, MIME"text/plain"(), syntaxNode)
    end

    if print_llt
        println("Showing green tree:")
        show(stdout, MIME"text/plain"(), syntaxNode.raw, sourcefile.code)
    end

    _invoke_checks(ctxt, syntaxNode)
    _warn_about_annotations(sourcefile)
    return _without_silenced(ctxt.violations, silenced_rules(sourcefile.code))
end

"""
Warns about the annotations of a file that do not do what they say. The ids of all rules are
known, so an annotation for a rule that does not run is not a mistake.
"""
function _warn_about_annotations(sourcefile::SourceFile)::Nothing
    known_ids = String[id(check()) for check in subtypes(AbstractCheck)]
    for (line, problem) in annotation_problems(sourcefile.code, known_ids)
        @warn "$(sourcefile.filename):$line: $problem"
    end
    return nothing
end

"The violations that no comment silences on the line where they start."
function _without_silenced(
    violations::Vector{Violation}, silenced::Dict{Int, Set{String}}
)::Vector{Violation}
    return filter(violations) do violation
        line = first(violation.linepos)
        return !haskey(silenced, line) || !(id(violation.check) in silenced[line])
    end
end

end # module Analysis
