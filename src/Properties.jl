module Properties

import JuliaSyntax: Kind, GreenNode, SyntaxNode, SourceFile, @K_str, @KSet_str,
    MUTABLE_FLAG, has_flags, head, is_dotted, is_leaf, kind, numchildren, sourcetext, span,
    untokenize, JuliaSyntax as JS

export AnyTree, NullableNode, MAX_LINE_LENGTH,

    children, closes_module, closes_scope, expr_depth, expr_size,

    fake_green_node, find_lhs_of_kind, first_child,

    get_assignee, get_call_name_from_call_node, get_flattened_fn_arg_nodes,
    get_func_arguments, get_func_body, get_func_name,
    get_imported_pkg, get_iteration_parts, get_module_name, get_number,
    get_string_arg, get_string_fn_args, get_struct_field_names, get_struct_fields,
    get_struct_members, get_struct_name, get_var_from_assignment,

    haschildren, increase_counters, infix_operator_name,
    is_abstract, is_array_assignment, is_array_indx, is_assignment, is_boolean_operator,
    is_broadcasting_assignment, is_constant, is_dot, is_eq_neq_comparison, is_eval_call, is_export,
    is_fat_snake_case, is_field_assignment, is_flow_cntrl, is_function, is_global_decl,
    is_import, is_include, is_infix_operator, is_literal_number, is_loop, is_lower_snake, is_macro,
    is_module, is_mutable_struct, is_mutating_call, is_named_union, is_operator,
    is_quoted_code, is_range, is_root_node, is_separator, is_stop_point,
    is_struct, is_toplevel, is_type_op, is_union_decl, is_upper_camel_case, is_vect,
    is_call, is_mod_toplevel, inside,

    lines_count, opens_scope,
    source_column, source_index, source_text


## Types
const AnyTree = Union{SyntaxNode, GreenNode}
const NullableString = Union{String, Nothing}
const NullableNode = Union{AnyTree, Nothing}
const NodeAndString = Tuple{AnyTree, NullableString}

## Global definitions
""" Maximum allowed length of a source line. """
const MAX_LINE_LENGTH = 92

## Functions

function is_lower_snake(s::AbstractString)::Bool
    return isnothing(match(r"[[:upper:]]", s))
end

"""
    Returns whether the given string is in Upper Camel Case (also known as Pascal Case).

A string is considered upper camel case when it starts with a capital letter,
does not have two consecutive capital letters, and does not have any underscores or spaces.

An empty string is also considered upper camel case.
"""
function is_upper_camel_case(s::AbstractString)::Bool
    return isempty(s) || (isuppercase(first(s)) &&
        !occursin(r"[[:upper:]][[:upper:]]", s) &&
        !occursin(r"[ _]", s)
        )
end

function is_fat_snake_case(s::AbstractString)::Bool
    m = match(r"[[:upper:]_[:digit:]]+", s)
    return !isnothing(m) && length(m.match) == length(s)
end


is_toplevel(node::AnyTree)::Bool = kind(node) == K"toplevel"
is_module(node::AnyTree)::Bool = kind(node) == K"module"
"""
Whether `node` is an assignment, like `a = 1`. The bare `=` token, as in `:(=)`, is not: it is a
leaf, without a left and a right side. Keyword arguments are not assignments either.
"""
is_assignment(node::AnyTree)::Bool = kind(node) == K"=" && haschildren(node) &&
    kind(node.parent) ∉ KSet"parameters tuple"
is_dot(node::AnyTree)::Bool = kind(node) == K"."
is_function(node::AnyTree)::Bool = kind(node) == K"function"
is_macro(node::AnyTree)::Bool = kind(node) == K"macro"
is_struct(node::AnyTree)::Bool = kind(node) == K"struct"
function is_mutable_struct(node::AnyTree)::Bool
    return is_struct(node) && has_flags(head(node), MUTABLE_FLAG)
end
is_abstract(node::AnyTree)::Bool = kind(node) == K"abstract"
is_array_indx(node::AnyTree)::Bool = kind(node) == K"ref"
is_vect(node::AnyTree)::Bool = kind(node) == K"vect"
is_call(node::AnyTree)::Bool = kind(node) == K"call"

is_loop(node::AnyTree)::Bool = kind(node) in KSet"while for"
is_separator(node::AnyTree)::Bool = kind(node) in KSet", ;"
is_flow_cntrl(node::AnyTree)::Bool = kind(node) in KSet"if for while try"
is_literal_number(node::AnyTree)::Bool = kind(node) in KSet"Float Integer"

is_broadcasting_assignment(n::SyntaxNode)::Bool = is_assignment(n) && is_dotted(n)
is_field_assignment(n::SyntaxNode)::Bool = is_assignment(n) && is_dot(first(children(n)))
is_array_assignment(n::SyntaxNode)::Bool = is_array_indx(n) && is_assignment(n.parent) && _is_first_child(n)

# When searching for a parent node of a certain kind, we stop at these nodes:
is_stop_point(node::AnyTree)::Bool =
    kind(node) ∈ KSet"function module do let toplevel macro"

function is_root_node(node::AnyTree)::Bool
    return isnothing(node.parent)
end

function is_eval_call(node::AnyTree)::Bool
    return kind(node) == K"macrocall" &&
            haschildren(node) &&
            string(children(node)[1]) == "@eval"
end

"Code in `quote` and `@eval` is a template, not code that runs where it is written."
function is_quoted_code(node::AnyTree)::Bool
    return kind(node) == K"quote" || is_eval_call(node)
end

function is_mod_toplevel(node::AnyTree)::Bool
    return is_toplevel(node) ||
            (kind(node) == K"block" && is_module(node.parent))
end
function is_global_decl(node::AnyTree)::Bool
    return kind(node) ∈ KSet"global const" ||
            # An assignment or base declaration at the (module's) top-level
            # declares a global variable
            (kind(node) ∈ KSet"= ::" && is_mod_toplevel(node.parent))
end
function is_constant(node::AnyTree)::Bool
    return kind(node) == K"const" ||
            (kind(node) == K"global" && haschildren(node) &&
            kind(children(node)[1]) == K"const")
end

function is_union_decl(node::SyntaxNode)::Bool
    if kind(node) == K"curly" && haschildren(node)
        first_child = children(node)[1]
        return kind(first_child) == K"Identifier" && string(first_child) == "Union"
    end
    return false
end

"""
Whether `node` declares a named union: a `const` assignment of a `Union{...}`, like
`const MyUnion = Union{Int64, Missing}` or `const Optional{T} = Union{T, Nothing}`. The
forms `global const` and `const global` count as well, and so does a union with `where`
clauses, like `const Optional = Union{T, Nothing} where T`.
Only a single name is recognized: a tuple of names, as in `const A, B = Union{...}`, is not, and
neither is a left side without a name, as in the malformed `const 1 = Union{...}`. Hence
`get_assignee` always finds the name of a named union.
"""
function is_named_union(node::SyntaxNode)::Bool
    # The parser gives an `=` with children a left and a right side, also in malformed code. The
    # right side is read by index below, so check it here instead of relying on the parser.
    if !is_assignment(node) || numchildren(node) != 2
        return false
    end
    # Julia accepts `const 1 = ...` and `const ((),) = ...` when it parses, and rejects or fails on
    # them later. Neither has a name to check, and a tuple has several of them.
    target = first(children(node))
    if kind(target) == K"tuple" || isnothing(find_lhs_of_kind(K"Identifier", target))
        return false
    end
    parent = node.parent
    is_const = is_constant(parent) || (kind(parent) == K"global" && is_constant(parent.parent))
    value = children(node)[2]
    # Each `where` clause wraps the union in a node of its own, as in `(where (where U T) S)`.
    while kind(value) == K"where"
        value = first(children(value))
    end
    return is_const && is_union_decl(value)
end

function is_operator(node::AnyTree)::Bool
    return  JS.is_prefix_op_call(node) ||
            is_infix_operator(node) ||
            JS.is_postfix_op_call(node)
end
function is_infix_operator(node::AnyTree)::Bool
    return JS.is_infix_op_call(node) || JS.is_operator(node)
end

"""
The name of the operator of an infix operator call, like `a + b`, `a .+ b` or `a |> f`,
which are `"+"`, `"+"` and `"|>"`. It is `nothing` for any other node, so the result can be
compared safely with a list of names.
Broadcasting is not part of the name: tell `a .+ b` from `a + b` by the kind of the node
(`dotcall` instead of `call`).
"""
function infix_operator_name(node::AnyTree)::NullableString
    is_infix_call = kind(node) ∈ KSet"call dotcall" && JS.is_infix_op_call(node)
    if is_infix_call && numchildren(node) == 3
        return string(children(node)[2])
    end
    return nothing
end

is_type_op(node::AnyTree)::Bool = kind(node) in KSet":: <: >:"

"Whether `node` is a short-circuit boolean operator expression: `a && b` or `a || b`."
is_boolean_operator(node::AnyTree)::Bool = kind(node) in KSet"&& ||"

function is_eq_neq_comparison(node::AnyTree)::Bool
    return kind(node) == K"call" &&
            infix_operator_name(node) ∈ ["==", "===", "≡", "!=", "≠", "!==", "≢"]
end

function is_range(node::SyntaxNode)::Bool
    if kind(node) == K"call" && numchildren(node) >= 2
        kids = children(node)
        return (
            (kind(kids[1]) == K"Identifier" && string(kids[1]) == "range")
            ||
            (kind(kids[2]) == K"Identifier" && string(kids[2]) == ":")
            )
    end
    return false
end

function is_include(node::AnyTree)::Bool
    if kind(node) == K"call" && haschildren(node)
        id = children(node)[1]
        return kind(id) == K"Identifier" && string(id) == "include"
    end
    return false
end
is_import(node::AnyTree)::Bool = kind(node) in KSet"import using" || is_include(node)
is_export(node::AnyTree)::Bool = kind(node) == K"export"


function inside(node::SyntaxNode, predicate::Function)::Bool
    return !isnothing(node.parent) && (     # if we reach the top, return false
        predicate(node.parent) ||           # test the node's parent
        inside(node.parent, predicate)      # if false, keep going up
    )
end

function opens_scope(node::SyntaxNode)
    return is_function(node) ||
            kind(node) ∈ KSet"for while try do let macro generator struct"
end
function closes_scope(node::SyntaxNode)
    return kind(node) == K"end" && opens_scope(node.parent)
end
function closes_module(node::SyntaxNode)
    return kind(node) == K"end" && is_module(node.parent)
end

"""
Return the node carrying the function's name.
"""
function get_func_name(node::SyntaxNode)::NullableNode
    @assert (is_function(node) || is_macro(node)) "Expected a [function] or [macro] node, got [$(kind(node))]."
    fname = find_lhs_of_kind(K"Identifier", node)
    if isnothing(fname)
        # We give it one more chance to find the function's name: it will return
        # the name of the operator being redefined, or `nothing`.
        return _is_exception_op_redef(children(node)[1])
    end
    if kind(fname.parent) == K"."  # In this case, the 1st child is a module name
        fname = children(fname.parent)[2]
    end
    if kind(fname) == K"quote"  # Overloading an operator, which comes next
        fname = children(fname)[1]
    end
    return fname
end

function _is_exception_op_redef(node::SyntaxNode)::NullableNode
    if kind(node) == K"call"
        fname = children(node)[1]
        if kind(fname) ∈ KSet"$ & :"
            return fname

        elseif kind(fname) == K"quote"
            fname = children(fname)[1]
            if kind(fname) == K"::" return fname end
        end
    end
    return nothing
end

"""
Return a list of nodes representing the arguments of a function.
"""
function get_func_arguments(node::SyntaxNode)::Vector{SyntaxNode}
    @assert (is_function(node) || is_macro(node)) "Expected a [function] or [macro] node, got [$(kind(node))]."
    call = find_lhs_of_kind(K"call", children(node)[1])
    if isnothing(call)
        # Probably a function "stub", which declares a function name but no methods.
        return []
    end
    #=
    This returns all the arguments without any further processing.
    As such, this may contain:
    - only positional arguments (direct children)
    - only keyword arguments    (grandchildren, children of a parameters node)
    - both                      (combination of children and parameters->grandchildren)
    =#
    return children(call)[2:end]    # discard the function's name (1st identifier in this list)
end

function get_func_body(node::SyntaxNode)::NullableNode
    @assert is_function(node) "Expected a [function] node, got [$(kind(node))]."
    if ! haschildren(node) || length(children(node)) < 2
        # Probably a function "stub", which declares a function name but no methods.
        return nothing
    end
    return children(node)[2]
end


function get_assignee(node::SyntaxNode)::NodeAndString
    @assert kind(node) == K"=" "Expected a [=] node, got [$(kind(node))]."
    assignee = find_lhs_of_kind(K"Identifier", node)
    # FIXME In case of field access (`my_struct.some_field = value`), this may
    # not be what we want. Perhaps other cases as well?
    # Yes, also in redefinition of operators like `&`, `$` or `:`
    if isnothing(assignee)
        @debug "No identifier found in assignment $(JS.source_location(node))" node
        throw("No identifier found in assignment!")
    end
    return (assignee, string(assignee))
end

function get_struct_name(node::SyntaxNode)::NullableNode
    @assert kind(node) == K"struct" "Expected a [struct] node, got [$(kind(node))]."
    return find_lhs_of_kind(K"Identifier", node)
end

function get_struct_members(node::SyntaxNode)::Vector{SyntaxNode}
    @assert kind(node) == K"struct" "Expected a [struct] node, got [$(kind(node))]."
    if length(children(node)) < 2 || kind(children(node)[2]) != K"block"
        @debug "[block] not found where expected $(JS.source_location(node))." node
        return []
    end
    # Return the children of that [block] node:
    return children(children(node)[2])
end

"""
The declarations of the fields of a struct, as written but without their docstrings:
`a::Int`, `const b`, `@atomic c::Int` or, with `@kwdef`, `d = 1`. Inner constructors are
not fields and are left out.
"""
function get_struct_fields(node::SyntaxNode)::Vector{SyntaxNode}
    members = map(m -> kind(m) == K"doc" ? last(children(m)) : m, get_struct_members(node))
    return filter(m -> kind(m) != K"function", members)
end

"The names of the fields of a struct, in the order of declaration."
function get_struct_field_names(node::SyntaxNode)::Vector{String}
    names = filter(!isnothing, map(_get_field_name, get_struct_fields(node)))
    return convert(Vector{String}, names)
end

function _get_field_name(declaration::SyntaxNode)::NullableString
    if kind(declaration) == K"Identifier"
        return string(declaration)
    elseif kind(declaration) == K"macrocall"
        # The declaration comes after the macro name (`@atomic`).
        return _get_field_name(last(children(declaration)))
    elseif kind(declaration) in KSet"const = ::"
        # The name comes before the type annotation or the default value (`@kwdef`).
        return _get_field_name(first(children(declaration)))
    end
    return nothing
end

function get_module_name(node::SyntaxNode)::NodeAndString
    @assert kind(node) == K"module" "Expected a [module] node, got [$(kind(node))]."
    @assert haschildren(node) "An empty module with no name? That can't be valid!"
    id_node = children(node)[1]
    @assert kind(id_node) == K"Identifier" """
        The first child of a [module] node is not its identifier!
    """
    return (id_node, string(id_node))
end

"""
    get_imported_pkg(node)

Return the first identifier of an imported package.

Given an `import`, `using` or `include` node, it returns the first `Identifier`
node found. Actually, it returns a tuple with that node and its textual
representation, which would be:
  * In case of an `include("path/to/Package.jl")`, it would be `Package`.
  * In case of an `import` or `using` with a `..SubModule`, the text returned by
    this function would be `SubModule`.

If there are multiple packages being imported/used, only the first one is returned.
"""
function get_imported_pkg(node::SyntaxNode)::String
    @assert is_import(node) "Expected a package import declaration, got [$(kind(node))]."
    @assert haschildren(node) "How can an [import] or [using] have nothing behind?"
    if is_include(node)
        pkg = _extract_included_file(node)
        if isnothing(pkg)
            @debug "No file name found in an [include] node $(JS.source_location(node))" node
            return ""
        end
        str = string(pkg)
        if startswith(str, '"') && endswith(str, ".jl\"")
            str = basename(str[2:end-4])
        else
            @debug "File name of submodule is not double-quotted and/or does not end with '.jl'! $(JS.source_location(node))" str
        end
    else
        pkg = children(node)[1]
        if kind(pkg) == K":" || # importing/using items from a package
            kind(pkg) == K"as" # import with an alias
            pkg = children(pkg)[1]
        end
        @assert kind(pkg) == K"importpath"
        pkg = last(children(pkg))
        str = string(pkg)
    end
    return str
end

function _extract_included_file(included::SyntaxNode)::NullableNode
    file = children(included)[2]
    if kind(file) == K"string" return first_child(file)

    elseif kind(file) == K"call"
        ch1 = first_child(file)
        if kind(ch1) == K"Identifier" && string(ch1) == "joinpath"
            # Return the last string given to `joinpath` (the actual string is
            # the first child of that last node)
            return first_child(last(children(file)))
        end
    end
    @debug "Can't parse an 'include' $(JS.source_location(included)):" included
    return nothing
end


haschildren(node::AnyTree)::Bool = numchildren(node) > 0
children(node::AnyTree)::Vector{AnyTree} = isnothing(node.children) ?
                                                AnyTree[] : node.children
first_child(node::AnyTree)::NullableNode = haschildren(node) ?
                                                children(node)[1] : nothing
_is_first_child(node::AnyTree)::Bool = node === first(children(node.parent))

"""
Return the first left-hand side node of the given kind, going down the left-most
sub-tree in each level from the given node.
"""
function find_lhs_of_kind(node_kind::Kind, node::AnyTree)::NullableNode
    return kind(node) == node_kind ? node :
                haschildren(node) ? find_lhs_of_kind(node_kind, children(node)[1]) :
                    nothing
end

expr_depth(node::SyntaxNode)::Int = (! haschildren(node)) ? 1 :
                                        (1 + maximum(expr_depth.(children(node))))
expr_size(node::SyntaxNode)::Int = (! haschildren(node)) ? 1 :
                                        (1 + sum(expr_size.(children(node))))

"""
Gets a flat representation of the function argument nodes.

In particular, this is used to ensure that we get just the nodes without needing to think
of whether there are still named arguments in there.
"""
function get_flattened_fn_arg_nodes(function_node::SyntaxNode)::Vector{SyntaxNode}
    func_arguments = get_func_arguments(function_node)
    func_arg_nodes = Vector{SyntaxNode}()
    for arg in func_arguments
        # Parameters signifies keyword (also known as named) arguments.
        # All named arguments are then reported in subnodes. For now, we don't
        # treat them differently from positional arguments. This is underspecified.
        if kind(arg) == K"parameters"
            if ! haschildren(arg)
                continue
            end
            for child_arg in children(arg)
                push!(func_arg_nodes, child_arg)
            end
        else
            push!(func_arg_nodes, arg)
        end
    end
    return func_arg_nodes
end

"""
Gets string representations of all the arguments passed to a function node.
Returns these strings in the order it finds them.
"""
function get_string_fn_args(function_node::SyntaxNode)::Vector{String}
    return [get_string_arg(node) for node in get_flattened_fn_arg_nodes(function_node)]
end

"""
Gets a string representation of a single argument node.
Can be both:
* a node with leaves. Then it's likely type-annotated, and looks like (:: a Int64).
* a leaf node. Then it's an untyped argument and should be stringified to its own value.
"""
function get_string_arg(arg_node::SyntaxNode)::String
    if !is_leaf(arg_node)
        return string(first(children(arg_node)))
    else
        return string(arg_node)
    end
end

"""
Gets a string representation of the variable used within an assignment.
"""
function get_var_from_assignment(node::SyntaxNode)::NullableString
    if !is_assignment(node)
        return nothing
    end
    lhs = first(children(node))
    return string(lhs.data.val)
end

"""
Given a node, checks whether it's a mutating call. For instance:

push!(a, b) returns true.
length(a) returns false.

Naïve implementation. Does not recurse. Assumption is that we can trust
whether a function has been marked as mutating (so has the !).

This call check explicitly excludes operators. Mutating calls and mutating operators
are marked via different paths in the check on mutating functions, as they both look for
different markers in the call resp. operator.

Furthermore, the second child should be an identifier - otherwise we might
be checking against the actual function definition itself rather than its invocation.
"""
function is_mutating_call(node::SyntaxNode)::Bool
    return is_call(node) &&
            numchildren(node) >= 2 &&  # `setup!()` has no second child, nothing to mutate
            !is_operator(node) &&
            _call_name_has_exclamation(node) &&
            kind(children(node)[2]) == K"Identifier"
end

function _call_name_has_exclamation(call_node::SyntaxNode)::Bool
    call_name = get_call_name_from_call_node(call_node)
    # anonymous functions never have an exclamation point in front of them
    if isnothing(call_name)
        return false
    end
    return endswith(call_name, "!")
end

"""
Extracts the name of a call from the call node.

For instance, take the following node: push!(a, 1)
This is parsed as call (push! a 1). So to find the call,
"""
function get_call_name_from_call_node(call_node::SyntaxNode)::String
    call_type_node = first(children(call_node))
    call_name = string(call_type_node)
    return call_name
end

"""
    get_number(node::SyntaxNode)::Union{Number, Nothing}

Get the number from a literal node, or `nothing` if it cannot be parsed.
"""
function get_number(node::SyntaxNode)::Union{Number, Nothing}
    n = Meta.parse(sourcetext(node); raise=false)
    if typeof(n) == Expr
        if n.head == :error
            @debug "Couldn't parse number from node $(node): $(n.args[1].msg)"
        else
            @debug "Expected a number, got an expression: $n"
        end
        return nothing
    end
    return n
end

"""
    get_iteration_parts(for_loop::SyntaxNode)::Tuple{NullableNode, NullableNode}

Given a [for] node, return a pair where the first part is the loop variable (it
might be a tuple, if using `enumerate`, for instance), and the second part is the
iteration expression, which can be a collection object, a call to a function like
`eachindex`, a range, etc.

If the given node is not a [for] loop, or it has an unexpected shape, then both
returned parts are `nothing` (but it is still a pair).
"""
function get_iteration_parts(for_loop::SyntaxNode)::Tuple{NullableNode, NullableNode}
    if kind(for_loop) == K"for"
        if !(haschildren(for_loop) &&
                kind(first_child(for_loop)) == K"iteration"
            )
            @debug "for loop does not have an [iteration]" for_loop
            return nothing, nothing
        end
        node = first_child(for_loop)
        if !(haschildren(node) && kind(first_child(node)) == K"in")
            @debug "for loop does not have an [iteration]/[in] sequence:" for_loop
            return nothing, nothing
        end
        node = first_child(node)
        if numchildren(node) != 2
            @debug "for loop [iteration/in] does not have exactly two children:" for_loop
            return nothing, nothing
        end
        var, expr = children(node)
        return var, expr
    end
end

end # module Properties
