module Properties

import JuliaSyntax: Kind, GreenNode, SyntaxNode, SourceFile, @K_str, @KSet_str,
    MUTABLE_FLAG, has_flags, head, is_dotted, is_leaf, kind, numchildren, sourcetext, span,
    untokenize, JuliaSyntax as JS

export AnyTree
export call_style
export children
export expr_depth
export expr_size
export find_lhs_of_kind
export first_child
export get_assignee
export get_call_name_from_call_node
export get_field_name
export get_flattened_fn_arg_nodes
export get_func_arguments
export get_func_body
export get_func_name
export get_imported_pkg
export get_macro_name
export get_module_name
export get_number
export get_parameter_nodes
export get_string_arg
export get_string_fn_args
export get_struct_field_names
export get_struct_fields
export get_struct_members
export get_struct_name
export get_var_from_assignment
export haschildren
export infix_operator_name
export inside
export is_abstract
export is_anonymous_function
export is_array_assignment
export is_array_indx
export is_assignment
export is_base_name
export is_boolean_operator
export is_broadcasting
export is_broadcasting_assignment
export is_call
export is_constant
export is_dot
export is_dot_macro_call
export is_dotted_by_macro
export is_eq_neq_comparison
export is_equality_comparison
export is_eval_call
export is_export
export is_fat_snake_case
export is_field_assignment
export is_flow_cntrl
export is_function
export is_function_call
export is_function_like
export is_global_decl
export is_import
export is_in_const_statement
export is_include
export is_infix_operator
export is_interpolated
export is_keyword_argument
export is_literal_number
export is_loop
export is_lower_snake
export is_macro
export is_mod_toplevel
export is_module
export is_mutable_struct
export is_mutating_call
export is_name_value_pair
export is_named_union
export is_operator
export is_parametric_alias
export is_parenthesized
export is_public
export is_qualified_name
export is_quoted_code
export is_range
export is_root_node
export is_separate_code
export is_stop_point
export is_struct
export is_toplevel
export is_type_op
export is_union_decl
export is_upper_camel_case
export is_vect
export MACROS_WITHOUT_SCOPE
export MAX_LINE_LENGTH
export module_body
export NullableNode
export NullableString
export NullableSyntaxNode
export opens_scope
export unqualified_name

## Types
const AnyTree = Union{SyntaxNode, GreenNode}
const NullableString = Union{String, Nothing}
const NullableNode = Union{AnyTree, Nothing}
const NullableSyntaxNode = Union{SyntaxNode, Nothing}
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
    if isempty(s)
        return true
    end

    # Two capitals in a row, a space or an underscore.
    return isuppercase(first(s)) && !occursin(r"[[:upper:]][[:upper:]]|[ _]", s)
end

function is_fat_snake_case(s::AbstractString)::Bool
    m = match(r"[[:upper:]_[:digit:]]+", s)
    return !isnothing(m) && length(m.match) == length(s)
end

is_toplevel(node::AnyTree)::Bool = kind(node) == K"toplevel"
is_module(node::AnyTree)::Bool = kind(node) == K"module"

"The block that is the body of the module `node`; its first child is the name."
function module_body(node::SyntaxNode)::SyntaxNode
    @assert is_module(node) "Expected a [module] node, got [$(kind(node))]."
    @assert numchildren(node) == 2 "This module has a weird shape: " * string(node)
    body = node.children[2]
    @assert kind(body) == K"block" "The second child of a [module] node is not a [block]!"
    return body
end

"""
Whether `node` is an assignment, like `a = 1`. These are not assignments:
- The bare `=` token, as in `:(=)`: it is a leaf, without a left and a right side.
- A keyword argument, as in `f(a = 1)` and `f(; a = 1)`, and the default of a parameter in a
  signature. See `is_keyword_argument`.
- A field of a named tuple, as in `(a = 1, b = 2)` and `(; a = 1)`.
"""
function is_assignment(node::AnyTree)::Bool
    if kind(node) != K"=" || !haschildren(node)
        return false
    end

    return !(kind(node.parent) in KSet"parameters tuple") && !is_keyword_argument(node)
end

"""
Whether `node` is the `name = value` of a keyword argument in a call: `f(name = value)` and
`f(; name = value)`, also in a broadcast, `f.(x; name = value)`.

The parameters in the signature of a function are the same nodes, so
`function f(; name = value)` and `f(name = value) = ...` count too, and so does a default of
a parameter that is not a keyword, `function f(name = value)`.

A `name = value` that is the value of another, as in `f(a = (b = 1))`, is not one, and
neither is a field of a named tuple.

Only a call written as `f(...)` has keyword arguments. In an operator call, as in
`(a = 1) + 2`, `-(a = 1)` and `(a = 1)'`, the `=` is an operand, and in `(a = f)(2)` it is
the function that is called.
"""
function is_keyword_argument(node::SyntaxNode)::Bool
    if kind(node) != K"=" || !haschildren(node) || isnothing(node.parent)
        return false
    end

    holder = node.parent
    if kind(holder) == K"parameters" && !isnothing(holder.parent)
        holder = holder.parent
    end

    is_call = kind(holder) in KSet"call dotcall"
    return is_call && JS.is_prefix_call(holder) && first(children(holder)) !== node
end

"""
Whether `node` is written between parentheses of its own, as the `a = 1` of `f((a = 1))`.

The syntax tree has no parentheses: JuliaSyntax drops the `parens` node of the green tree
and keeps its content, so `f((a = 1))` and `f(a = 1)` have the same syntax tree. The green
node of `node` is a child of the green node of its parent only when nothing was dropped
between them. A node without a parent, like the root, is not parenthesized.
"""
function is_parenthesized(node::SyntaxNode)::Bool
    if isnothing(node.parent)
        return false
    end
    siblings = something(children(node.parent.raw), GreenNode[])
    return !any(green -> green === node.raw, siblings)
end

"""
Whether `node` is a `name = value` that names something instead of assigning a variable, and
that the style writes without spaces around the `=`: the keyword argument of a call, as in
`f(a, name = value)`, the default value of a parameter, as in `function f(name = value)`,
a field of a named tuple, as in `(name = value, other = 1)`, and anything after a `;`, as in
`f(; name = value)` and `(; name = value)`.

An assignment between parentheses of its own, `f((name = value))`, is not one, although its
syntax tree is the one of a keyword argument: see `is_parenthesized`. The keyword argument
of a broadcast call, `f.(name = value)`, is not one either, as the rule that asks for no
spaces does not check broadcast calls. The arguments of a macro call are not looked at.
"""
function is_name_value_pair(node::SyntaxNode)::Bool
    if kind(node) != K"=" || !haschildren(node) || isnothing(node.parent)
        return false
    elseif kind(node.parent) == K"parameters"
        return true
    elseif is_parenthesized(node)
        return false
    elseif kind(node.parent) == K"tuple"
        return has_flags(head(node.parent), JS.PARENS_FLAG)
    end
    return kind(node.parent) == K"call" && is_keyword_argument(node)
end

is_dot(node::AnyTree)::Bool = kind(node) == K"."
is_function(node::AnyTree)::Bool = kind(node) == K"function"
is_macro(node::AnyTree)::Bool = kind(node) == K"macro"

"""
Whether `node` is an anonymous function: `(x; k = 1) -> x` or `function (x; k = 1) ... end`.
The long form can have a `where` clause or a return type too, as in
`function (x = 1) where {T} ... end` and `function (x = 1)::Int ... end`.
Note that `is_function` is true for the long form too, as it is also a `function` node.
"""
function is_anonymous_function(node::AnyTree)::Bool
    if kind(node) == K"->"
        return true
    end
    is_long_form = kind(node) == K"function" && haschildren(node)
    return is_long_form && kind(_function_signature(node)) == K"tuple"
end

"""
The signature of a `function` node, without the `where` clause and the return type.
It is a `call` for a named function and a `tuple` for an anonymous function.
"""
function _function_signature(function_node::AnyTree)::AnyTree
    signature = first(children(function_node))
    while kind(signature) in KSet":: where" && haschildren(signature)
        signature = first(children(signature))
    end
    return signature
end

is_struct(node::AnyTree)::Bool = kind(node) == K"struct"

"""
Whether `node` is a `mutable struct`.

Examples:
* `mutable struct Counter; n::Int; end` is mutable.
* `struct Point; x::Int; end` is not, and neither is `abstract type Shape end`.
"""
function is_mutable_struct(node::AnyTree)::Bool
    return is_struct(node) && has_flags(head(node), MUTABLE_FLAG)
end

is_abstract(node::AnyTree)::Bool = kind(node) == K"abstract"
is_array_indx(node::AnyTree)::Bool = kind(node) == K"ref"
is_vect(node::AnyTree)::Bool = kind(node) == K"vect"
is_call(node::AnyTree)::Bool = kind(node) == K"call"

is_loop(node::AnyTree)::Bool = kind(node) in KSet"while for"
is_flow_cntrl(node::AnyTree)::Bool = kind(node) in KSet"if for while try"
is_literal_number(node::AnyTree)::Bool = kind(node) in KSet"Float Integer"

"""
Whether the assignment `node` broadcasts: `X .= v` and `X .+= v`, and also `X = v` and
`X += v` in the code of the macro `@.`, which writes the dots, see `is_dotted_by_macro`.

It takes a `SyntaxNode`, as the macro is looked for in the parents of the node, and a
`GreenNode` has none.
"""
is_broadcasting(node::SyntaxNode)::Bool = is_dotted(node) || is_dotted_by_macro(node)

is_broadcasting_assignment(n::SyntaxNode)::Bool = is_assignment(n) && is_broadcasting(n)

function is_field_assignment(n::SyntaxNode)::Bool
    return is_assignment(n) && is_dot(first(children(n)))
end

function is_array_assignment(n::SyntaxNode)::Bool
    return is_array_indx(n) && is_assignment(n.parent) && _is_first_child(n)
end

# When searching for a parent node of a certain kind, we stop at these nodes:
is_stop_point(node::AnyTree)::Bool =
    kind(node) in KSet"function module do -> let toplevel macro"

function is_root_node(node::AnyTree)::Bool
    return isnothing(node.parent)
end

"The modules whose names can be written with and without them, see `is_base_name`."
const BASE_MODULES = ("Base", "Core")

"""
The node of the name in `node`, without the modules that qualify it: `c` of `a.b.c`, and
also the name in `Base.:(==)`, which is quoted, and in `var"c"`. A quoted name without a
module, `:c`, is a symbol and not a name, so it is kept as it is.
"""
function _without_qualification(node::AnyTree)::AnyTree
    while kind(node) == K"." && numchildren(node) == 2
        node = last(children(node))
        if kind(node) == K"quote" && numchildren(node) == 1
            node = first(children(node))
        end
    end
    return kind(node) == K"var" && numchildren(node) == 1 ? first(children(node)) : node
end

"""
The name that `node` is, without the modules that qualify it, or `nothing` if it is not a
name.

Examples:
* `f`, `M.f` and `A.B.f` give `"f"`.
* `Base.:+` and `Base.:(==)` give `"+"` and `"=="`.
* `f(x)` and `:f` give `nothing`.
"""
function unqualified_name(node::AnyTree)::NullableString
    name = _without_qualification(node)
    return kind(name) == K"Identifier" ? string(name) : nothing
end

"""
Whether `node` is one of the `names` of `Base` or `Core`: written on its own, or qualified
with one of the two. The name after another qualifier, as in `obj.eval`, may be anything.
"""
function is_base_name(node::AnyTree, names)::Bool
    if kind(node) == K"." && numchildren(node) == 2
        module_name = unqualified_name(first(children(node)))
        if kind(first(children(node))) == K"." || !(module_name in BASE_MODULES)
            return false
        end
    end
    return unqualified_name(node) in names
end

"""
The name of the macro that a macro call invokes, as written after the last dot: it is the
same with and without the module that qualifies it. It is `nothing` for a node that is not a
macro call.

Examples:
* `@eval f()` and `Base.@eval f()` both give `"@eval"`.
* `@atomic count::Int` and `Base.@atomic count::Int` both give `"@atomic"`.
* `Base.Threads.@spawn work()` gives `"@spawn"`.
* `f(x)` gives `nothing`: it is a function call.
"""
function get_macro_name(node::AnyTree)::NullableString
    if kind(node) != K"macrocall" || !haschildren(node)
        return nothing
    end
    return string(_without_qualification(first(children(node))))
end

"""
The names of the macro that writes the dots of a broadcast: `@.` is short for `@__dot__`.
"""
const DOT_MACRO_NAMES = ("@.", "@__dot__")

"""
Whether `node` calls the macro `@.`, or `@__dot__`, which is the same macro, qualified or
not.

Examples:
* `@. y = a * b + c`, `Base.@. a + b` and `@__dot__ a + b` are calls of the macro.
* `@eval f()` is a call of another macro, and `y .= a .* b` has no macro.
"""
is_dot_macro_call(node::AnyTree)::Bool = get_macro_name(node) in DOT_MACRO_NAMES

"""
Whether the macro `@.` makes `node`, an assignment, broadcast: `@. y = a * b` is
`y .= a .* b`, and `@. y += 1` is `y .+= 1`. Nothing in the tree has a dot then, so the
code has to be asked. The macro dots every assignment in its code, except:
* what the macro does not dot, which is what is spliced in with `\$`, as in
  `@. y = a + \$(z = 1)`;
* the bindings of a `let`, as in `@. let t = a + b; y = t end`: `t` is not broadcast, and
  `y` is.

Examples:
* The `=` of `@. y = a * b` and of `@. begin y = a; z = b end`, and the `+=` of `@. y += 1`.
* Not the `=` of `y = a * b`, which is not in the macro, nor `z = 1` in
  `@. y = a + \$(z = 1)`.

It takes a `SyntaxNode`: the macro is looked for in the parents of `node`, and a `GreenNode`
has none.
"""
function is_dotted_by_macro(node::SyntaxNode)::Bool
    if _is_let_binding(node)
        return false
    end
    ancestor = node.parent
    while !isnothing(ancestor)
        if kind(ancestor) == K"$"
            return false
        elseif is_dot_macro_call(ancestor)
            return true
        end
        ancestor = ancestor.parent
    end
    return false
end

"""
Whether `node` is a binding of a `let`: `x = 1` in `let x = 1; ... end`, in its first block,
and not in the body of the `let`.
"""
function _is_let_binding(node::SyntaxNode)::Bool
    block = node.parent
    let_node = isnothing(block) ? nothing : block.parent
    if isnothing(let_node) || kind(let_node) != K"let"
        return false
    end
    return kind(block) == K"block" && first(children(let_node)) === block
end

"""
Whether `node` calls the macro `@eval`, qualified or not.

Examples:
* `@eval struct Point end`, `Base.@eval struct Point end` and `Core.@eval f()` are eval
  calls.
* `@evalpoly x 1 2` and `eval(:(x + 1))` are not: another macro, and a function.
"""
function is_eval_call(node::AnyTree)::Bool
    return get_macro_name(node) == "@eval"
end

"""
Code in `quote` and `@eval` is a template, not code that runs where it is written.

Examples:
* `quote ... end` and `:(x + 1)` are quoted code.
* `@eval struct Point end` and `Base.@eval struct Point end` are quoted code.
* `begin ... end` and `@inbounds x[1] = 2` are not.
"""
function is_quoted_code(node::AnyTree)::Bool
    return kind(node) == K"quote" || is_eval_call(node)
end

function is_mod_toplevel(node::AnyTree)::Bool
    return is_toplevel(node) ||
            (kind(node) == K"block" && is_module(node.parent))
end

"""
Whether `node` declares a global: a `global` or `const`, or an assignment or `::` at the top
level of a module or file. An assignment to fields and elements only, like `x.a = 1` or
`x[1] = 2`, changes what is in a variable and declares none.
"""
function is_global_decl(node::AnyTree)::Bool
    if kind(node) in KSet"global const"
        return true
    elseif !(kind(node) in KSet"= ::") || !is_mod_toplevel(node.parent) || is_dotted(node)
        # A broadcast, `X .= v`, fills what `X` already is, and declares nothing.
        return false
    end
    return !_is_member_target(kind(node) == K"=" ? first(children(node)) : node)
end

"Whether everything that the left-hand side `node` names is a field or an element."
function _is_member_target(node::AnyTree)::Bool
    if kind(node) in KSet". ref"
        return true
    elseif kind(node) == K"::"
        return numchildren(node) == 2 && _is_member_target(first(children(node)))
    end
    return kind(node) == K"tuple" && haschildren(node) &&
        all(_is_member_target, children(node))
end

"""
Whether `node` declares a constant: a `const`, a `global const`, or a parametric type alias,
see `is_parametric_alias`, also with `global` in front of it.
"""
function is_constant(node::AnyTree)::Bool
    if kind(node) == K"global"
        return haschildren(node) && (kind(children(node)[1]) == K"const" ||
            is_parametric_alias(children(node)[1]))
    end
    return kind(node) == K"const" || is_parametric_alias(node)
end

"""
Whether the assignment `node` is that of a `const` statement: `const A = 1`,
`global const A = 1` and `const global A = 1`.
"""
function is_in_const_statement(node::AnyTree)::Bool
    parent = node.parent
    if isnothing(parent)
        return false
    end

    if is_constant(parent)
        return true
    end

    return kind(parent) == K"global" && !isnothing(parent.parent) &&
        is_constant(parent.parent)
end

"""
Whether `node` is the assignment of a name with parameters, `A{T} = Vector{T}`. Julia makes
such a name a constant type alias, without the keyword `const`.
"""
function is_parametric_alias(node::AnyTree)::Bool
    if kind(node) != K"=" || numchildren(node) != 2
        return false
    end
    target = children(node)[1]
    if kind(target) == K"::" && numchildren(target) == 2
        target = children(target)[1]
    end
    return kind(target) == K"curly"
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
Only a single name is recognized: a tuple of names, as in `const A, B = Union{...}`, is not,
and neither is a left side without a name, as in the malformed `const 1 = Union{...}`. Hence
`get_assignee` always finds the name of a named union.
"""
function is_named_union(node::SyntaxNode)::Bool
    # The parser gives an `=` with children a left and a right side, also in malformed code.
    # The right side is read by index below, so check it here instead of relying on the
    # parser.
    if !is_assignment(node) || numchildren(node) != 2
        return false
    end
    # Julia accepts `const 1 = ...` and `const ((),) = ...` when it parses, and rejects or
    # fails on them later. Neither has a name to check, and a tuple has several of them.
    target = first(children(node))
    if kind(target) == K"tuple" || isnothing(find_lhs_of_kind(K"Identifier", target))
        return false
    end
    value = children(node)[2]
    # Each `where` clause wraps the union in a node of its own, like
    # `(where (where U T) S)`.
    while kind(value) == K"where"
        value = first(children(value))
    end
    return is_in_const_statement(node) && is_union_decl(value)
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
    is_infix_call = kind(node) in KSet"call dotcall" && JS.is_infix_op_call(node)
    if is_infix_call && numchildren(node) == 3
        return string(children(node)[2])
    end
    return nothing
end

is_type_op(node::AnyTree)::Bool = kind(node) in KSet":: <: >:"

"Whether `node` is a short-circuit boolean operator expression: `a && b` or `a || b`."
is_boolean_operator(node::AnyTree)::Bool = kind(node) in KSet"&& ||"

"""
The functions that are also written as an operator: `isa(a, T)` is `a isa T`, and `in(a, b)`
is `a in b`.
"""
const OPERATOR_FUNCTIONS = ("isa", "in")

"""
How the call `node` is written: `:infix` for `a + b` and `a isa T`, `:prefix` for `-a` and
`!a`, `:postfix` for `a'`, and `:call` for `f(a)`, `f.(a)` and `+(a, b)`. It is `nothing`
for a node that is not a `call` or a `dotcall`.
"""
function call_style(node::AnyTree)::Union{Symbol, Nothing}
    if !(kind(node) in KSet"call dotcall")
        return nothing
    elseif JS.is_infix_op_call(node)
        return :infix
    elseif JS.is_prefix_op_call(node)
        return :prefix
    elseif JS.is_postfix_op_call(node)
        return :postfix
    end
    return :call
end

"""
Whether `node` is a call of a function, like `f(a)`, `Base.f(a)`, `T{Int}(a)` or `f.(a)`. An
operator is not: `a + b`, `a == b`, `a .> b`, `!a`, `-a`, `a'`, `a isa T` and `a in b` are
calls in the syntax tree, but they are written as operators. The call of a function that has
an operator spelling, `isa(a, T)` and `in(a, b)`, is not either, when the name is not
qualified: `a.in(b)` is the call of a method.
"""
function is_function_call(node::SyntaxNode)::Bool
    if call_style(node) != :call
        return false
    end
    name = kind(node) == K"call" ? get_call_name_from_call_node(node) : nothing
    return !(name in OPERATOR_FUNCTIONS)
end

function is_eq_neq_comparison(node::AnyTree)::Bool
    return kind(node) == K"call" &&
            infix_operator_name(node) in ["==", "===", "≡", "!=", "≠", "!==", "≢"]
end

"The operators that compare for equality: `!=` and `≠` are the same operator."
const EQUALITY_OPERATORS = ("==", "!=", "≠")

"""
Whether `node` is a comparison of two operands with `==` or `!=`, like `x == 0.5`. Unlike
`is_eq_neq_comparison`, it is not true for `===` and `!==`, which compare identity.

A chain of comparisons, like `x == 0.5 == y`, is not one: JuliaSyntax reads it as a node of
its own, a `comparison` and not a `call`.
"""
is_equality_comparison(node::AnyTree)::Bool =
    kind(node) == K"call" && infix_operator_name(node) in EQUALITY_OPERATORS

function _is_identifier(node::SyntaxNode, name::String)::Bool
    return kind(node) == K"Identifier" && string(node) == name
end

function is_range(node::SyntaxNode)::Bool
    if kind(node) == K"call" && numchildren(node) >= 2
        kids = children(node)
        return _is_identifier(kids[1], "range") || _is_identifier(kids[2], ":")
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

function is_import(node::AnyTree)::Bool
    return kind(node) in KSet"import using" || is_include(node)
end

is_export(node::AnyTree)::Bool = kind(node) == K"export"
is_public(node::AnyTree)::Bool = kind(node) == K"public"

"""
Whether an ancestor of `node` satisfies `predicate`. The node itself is not tested.

Examples:
* With `is_function` as predicate, `x` is inside in `function f() x end`, but not in `x = 1`
  at the top level of a file.
* With `n -> kind(n) == K"quote"` as predicate, `x` is inside in `quote x end`, and the
  `quote` node itself is not.
"""
function inside(node::SyntaxNode, predicate::Function)::Bool
    return !isnothing(node.parent) && (     # if we reach the top, return false
        predicate(node.parent) ||           # test the node's parent
        inside(node.parent, predicate)      # if false, keep going up
    )
end

"""
Whether `node` is part of an interpolation, `\$name` or `\$(expression)`. The code is then a
template: the interpolated value is not known where it is written.

Examples:
* The `T` of `struct \$T end` is interpolated, and so is the `Symbol` of
  `struct \$(Symbol(prefix, "Point")) end`.
* The `Point` of `struct Point end` is not.
"""
function is_interpolated(node::SyntaxNode)::Bool
    return inside(node, n -> kind(n) == K"$")
end

"""
The macros that are known to leave a variable in the scope that they are called in: the ones
that run their code as it is, maybe with a condition, a measurement or an annotation around
it.
"""
const MACROS_WITHOUT_SCOPE = (
    # Run code.
    "@static", "@inbounds", "@boundscheck", "@fastmath", "@simd", "@views", "@atomic",
    "@show",
    # Measure code.
    "@time", "@timev", "@timed", "@elapsed", "@allocated", "@allocations",
    # Annotate definitions.
    "@doc", "@kwdef", "@inline", "@noinline", "@propagate_inbounds", "@generated", "@pure",
    "@constprop", "@assume_effects", "@nospecializeinfer",
    DOT_MACRO_NAMES...,
)

"""
Whether `node` is a construct with a scope of its own: a variable that is assigned in it
is not a variable of what is around it.

A macro call opens a scope, as many macros, like `@testset`, wrap their code in one, and it
cannot be seen from the call whether a macro does. Only the macros in `MACROS_WITHOUT_SCOPE`
are known not to, qualified or not.
"""
function opens_scope(node::AnyTree)::Bool
    if kind(node) == K"macrocall"
        return !(get_macro_name(node) in MACROS_WITHOUT_SCOPE)
    end
    return is_function(node) ||
            kind(node) in KSet"for while try do let macro generator struct ->"
end

"""
Whether the code of `node` runs when it is called, and not where it is written: a function,
named or anonymous (`x -> x`), a `do` block or a macro.
"""
function is_function_like(node::AnyTree)::Bool
    return is_function(node) || is_macro(node) || kind(node) in KSet"-> do"
end

"""
Whether what is assigned in `node` belongs to it, and not to the code around it: it is
function-like, see `is_function_like`, a type or a module.

This is narrower than `opens_scope`: loops, `let`, generators and macro calls are not in it.
"""
function is_separate_code(node::AnyTree)::Bool
    return is_function_like(node) || kind(node) in KSet"struct module"
end

"""
Return the node carrying the function's name, or `nothing` when it has none.

A method of a callable object, `(::Foo)(x)`, `(f::Foo)(x)`, and a method that makes an
object of a type that is a parameter, `(::Type{T})(x)`, have no name: what comes first in
the signature is a type or the variable that holds the object, and not the name of a
function.

An anonymous function in the long form, `function (x) ... end`, has no name either: what
comes first in the signature is its first parameter.
"""
function get_func_name(node::SyntaxNode)::NullableNode
    found = kind(node)
    @assert(is_function(node) || is_macro(node),
        "Expected a [function] or [macro] node, got [$found].")
    if _is_callable_object_method(node) || is_anonymous_function(node)
        return nothing
    end
    fname = find_lhs_of_kind(K"Identifier", node)
    if isnothing(fname)
        # We give it one more chance to find the function's name: it will return
        # the name of the operator being redefined, or `nothing`.
        return _is_exception_op_redef(children(node)[1])
    end

    if kind(fname.parent) == K"."  # In this case, what was found is a module name
        # With several modules, `A.B.f` is `(. (. A B) f)`: the name is last in the
        # outermost `.`
        dot = fname.parent
        while kind(dot.parent) == K"."
            dot = dot.parent
        end
        fname = last(children(dot))
    end

    if kind(fname) == K"quote"  # Overloading an operator, which comes next
        fname = children(fname)[1]
    end
    return fname
end

"""
Whether `name`, the node of the name of a function, is qualified with a module: `show` of
`Base.show`, and `==` of `Base.:(==)`, which is quoted.
"""
function is_qualified_name(name::SyntaxNode)::Bool
    parent = name.parent
    while !isnothing(parent) && kind(parent) in KSet"quote parens"
        parent = parent.parent
    end
    return !isnothing(parent) && kind(parent) == K"."
end

# Whether what is called in the signature is a `::`, as in `function (f::Foo)(x)`: the
# object of the type is called, instead of a function of a name.
function _is_callable_object_method(node::SyntaxNode)::Bool
    call = find_lhs_of_kind(K"call", children(node)[1])
    return !isnothing(call) && kind(children(call)[1]) == K"::"
end

function _is_exception_op_redef(node::SyntaxNode)::NullableNode
    if kind(node) == K"call"
        fname = children(node)[1]
        if kind(fname) in KSet"$ & :"
            return fname

        elseif kind(fname) == K"quote"
            fname = children(fname)[1]
            if kind(fname) == K"::" return fname end
        end
    end
    return nothing
end

"""
Return a list of nodes representing the arguments of a function or a macro.
This does not cover anonymous functions, as they have no `call` node: use
`get_parameter_nodes` for those.
"""
function get_func_arguments(node::SyntaxNode)::Vector{SyntaxNode}
    found = kind(node)
    @assert(is_function(node) || is_macro(node),
        "Expected a [function] or [macro] node, got [$found].")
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
    return children(call)[2:end] # discard the function's name (1st identifier in this list)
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
        error("No identifier found in assignment!")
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

Examples, as source text of the declarations that are returned:
* `struct Point; x::Int; const y; end` gives `x::Int` and `const y`.
* `struct Sensor; "The serial number."; serial::Int; end` gives `serial::Int`: the docstring
  is dropped.
* `mutable struct Account; balance::Int; Account() = new(0); end` gives `balance::Int`: the
  inner constructor is not a field.
* `struct Token end` gives nothing.
"""
function get_struct_fields(node::SyntaxNode)::Vector{SyntaxNode}
    members = map(m -> kind(m) == K"doc" ? last(children(m)) : m, get_struct_members(node))
    return filter(m -> kind(m) != K"function", members)
end

"""
The names of the fields of a struct, in the order of declaration.

Examples:
* `struct Point; x::Int; y::Int; end` gives `["x", "y"]`.
* `mutable struct Counter; const id::Int; @atomic hits::Int; end` gives `["id", "hits"]`.
* `Base.@kwdef struct Options; retries::Int = 3; end` gives `["retries"]`.
* `struct Odd; var"odd name"::Int; end` gives `["odd name"]`.
* `struct Token end` gives `[]`.
"""
function get_struct_field_names(node::SyntaxNode)::Vector{String}
    names = filter(!isnothing, map(get_field_name, get_struct_fields(node)))
    return map(string, names)
end

"""
The `Identifier` node with the name of a field, given its declaration as returned by
`get_struct_fields`. `nothing` if the declaration has no name, such as a lone macro call.

Examples, with the declaration as source text and the name that the returned node holds:
* `x`, `x::Int`, `const x::Int`, `@atomic x::Int` and, with `@kwdef`, `x = 1` all give `x`.
* `var"odd name"::Int` gives `odd name`: `var"..."` writes a name that is not an identifier.
* `@atomic` alone, a macro call without a field after it, gives `nothing`, and so does a
  function, as in an inner constructor.
"""
function get_field_name(declaration::SyntaxNode)::NullableNode
    if kind(declaration) == K"Identifier"
        return declaration
    elseif kind(declaration) == K"var" && numchildren(declaration) == 1
        # `var"odd name"` wraps the name in a node of its own.
        return get_field_name(first(children(declaration)))
    elseif kind(declaration) == K"macrocall"
        # The declaration comes after the macro name (`@atomic`).
        return get_field_name(last(children(declaration)))
    elseif kind(declaration) in KSet"const = ::"
        # The name comes before the type annotation or the default value (`@kwdef`).
        return get_field_name(first(children(declaration)))
    end
    return nothing
end

"""
The node of the name of the module `node`, and the name. For `module var"odd name"` it is
`odd name`. It is `nothing` when the name is computed, as in `module \$name`.
"""
function get_module_name(node::SyntaxNode)::NodeAndString
    @assert kind(node) == K"module" "Expected a [module] node, got [$(kind(node))]."
    @assert haschildren(node) "An empty module with no name? That can't be valid!"
    id_node = children(node)[1]
    name_node = id_node
    if kind(name_node) == K"var" && haschildren(name_node)
        name_node = first(children(name_node))
    end
    name = kind(name_node) == K"Identifier" ? string(name_node) : nothing
    return (id_node, name)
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
            location = JS.source_location(node)
            @debug "No file name found in an [include] node $location" node
            return ""
        end
        str = string(pkg)
        if startswith(str, '"') && endswith(str, ".jl\"")
            str = basename(str[2:end-4])
        else
            location = JS.source_location(node)
            @debug("File name of submodule is not double-quotted and/or does not end " *
                "with '.jl'! $location", str)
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
    if numchildren(included) < 2  # an `include` without a file
        return nothing
    end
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
    return _flatten_parameters(get_func_arguments(function_node))
end

"""
Gets a flat representation of the parameter nodes of a function, a macro or an anonymous
function, with the positional and the keyword parameters together.

Unlike `get_flattened_fn_arg_nodes`, this finds the parameters of an anonymous function,
`(x; k = 1) -> x` and `function (x; k = 1) ... end`, as well.
"""
function get_parameter_nodes(node::SyntaxNode)::Vector{SyntaxNode}
    if !is_anonymous_function(node)
        return get_flattened_fn_arg_nodes(node)
    end
    parameter_list = is_function(node) ? _function_signature(node) : first(children(node))
    if kind(parameter_list) != K"tuple"
        return _flatten_parameters([parameter_list])
    end
    arguments = haschildren(parameter_list) ? children(parameter_list) : []
    return _flatten_parameters(arguments)
end

"Replace the `parameters` node with the keyword parameters that it holds."
function _flatten_parameters(arguments::AbstractVector)::Vector{SyntaxNode}
    func_arg_nodes = Vector{SyntaxNode}()
    for arg in arguments
        # Parameters signifies keyword (also known as named) arguments.
        # All named arguments are then reported in subnodes. For now, we don't
        # treat them differently from positional arguments. This is underspecified.
        if kind(arg) == K"parameters"
            if ! haschildren(arg)
                location = JS.source_location(arg)
                @debug "Odd case of childless [parameters] node $location:" arg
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

The name of the function can be written with its module, as in `Base.push!(a, b)`, and the
argument can be any expression, as in `push!(s.items, b)`.

Naïve implementation. Does not recurse. Assumption is that we can trust
whether a function has been marked as mutating (so has the !).

This call check explicitly excludes operators. Mutating calls and mutating operators
are marked via different paths in the check on mutating functions, as they both look for
different markers in the call resp. operator.

The signature of a method, like `push!(s::Stack, x)` in a definition, is not a call.
"""
function is_mutating_call(node::SyntaxNode)::Bool
    # `setup!()` has no argument, nothing to mutate.
    if !is_call(node) || numchildren(node) < 2
        return false
    elseif is_operator(node) || !_call_name_has_exclamation(node)
        return false
    end

    return !_is_method_signature(node)
end

"Whether `node` is what a definition says of its method: the `f!(x)` of `f!(x)::Int = 1`."
function _is_method_signature(node::SyntaxNode)::Bool
    current = node
    parent = current.parent
    while !isnothing(parent) && current === first(children(parent))
        if kind(parent) == K"function"
            return true
        elseif !(kind(parent) in KSet":: where")
            break
        end
        current = parent
        parent = current.parent
    end
    return false
end

function _call_name_has_exclamation(call_node::SyntaxNode)::Bool
    name = unqualified_name(first(children(call_node)))
    # `Base.:!(x)` is a call of the operator `!`, which changes nothing.
    return !isnothing(name) && name != "!" && endswith(name, "!")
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

end # module Properties
