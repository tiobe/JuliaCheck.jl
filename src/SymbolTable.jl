module SymbolTable

import DataStructures: Stack

using JuliaSyntax: SyntaxNode, @K_str, children, head, kind, sourcetext, @KSet_str
using ..Properties: find_lhs_of_kind, get_func_name, get_assignee,
    get_flattened_fn_arg_nodes,
    get_module_name, get_var_from_assignment, haschildren, is_assignment, is_function,
    is_macro,
    is_global_decl, is_module, opens_scope, is_mod_toplevel, get_parameter_nodes,
    is_broadcasting
using ..SyntaxNodeHelpers: ancestors, find_descendants, get_all_assignees, assigned_names
using ..TypeHelpers: get_variable_type_from_node, is_different_type, TypeSpecifier

export enter_main_module!
export exit_main_module!
export get_initial_type_of_node
export is_global
export Module
export SymbolTableItem
export SymbolTableStruct
export type_has_changed_from_init
export update_symbol_table_on_node_enter!
export update_symbol_table_on_node_leave!

struct SymbolTableItem
    # The first node that gives this symbol a value, if one does
    declaration_node::SyntaxNode
    # Keep a set of all nodes that we encounter for this symbol
    all_nodes::Vector{SyntaxNode}
    initial_type::TypeSpecifier
    is_assigned::Bool # `false` as long as the symbol is only named, as in `global x`
end

function SymbolTableItem(node, type, is_assigned::Bool)::SymbolTableItem
    return SymbolTableItem(node, Vector{SyntaxNode}([node]), type, is_assigned)
end

#=
A scope is represented by a vector (because we would like to keep the ordering!)
of symbols (for now, each stored symbol is a SyntaxNode, directly).
Scopes are stacked, as they are nested, with the global
scope always at the base of that stack, and the current scope at the top.

Each module introduces a new global scope, and modules can be nested, like
scopes (but with names), so nested modules can be represented by a stack, too.

When searching for a symbol, we scan the stack of scopes of the current module,
top to bottom. Symbols from other modules have to be qualified, or entered into
the current module's global scope with a `using` declaration.
=#
const Scope = Dict{String, SymbolTableItem}

const NestedScopes = Stack{Scope}

"""
A module containing an identifier and a stack of scopes.

The top of the scopes stack is the current scope, and the bottom is the global
scope for this module. There is a stack of scopes to reflect the fact that there are
multiple nested scopes within a module (eg. various constructs within the module itself -
a function with a for loop in it, with another let construct in there)
"""
struct Module
    mod_name::String
    nested_scopes::NestedScopes
end

Module(identifier::String) = Module(identifier, [Scope()])  # Start with global scope

"""
A symbol table structure currently containing the basic stack of scopes.

Keeps it extendable in the case there are rules that contain more.

Visual representation of the SymbolTableStruct for convenience:

SymbolTableStruct
 |--Module (name)
 | >--NestedScopes
 |    >--Scope
 |       >--variable a: (all_nodes)
 |          node (declaration of variable a)
 |          node (mutation of variable a)
 |       >--variable b: (all_nodes)
 |          node (declaration of variable b)
 |    >--Scope
 |       >--variable c: (all_nodes)
 |          node (declaration of variable c)
 |       >--variable a: (all_nodes)
 |          node (local declaration of variable a)
 |          node (local mutation of variable a)
 |--Module (name2)
 ...

"""
struct SymbolTableStruct
    stack::Stack{Module}
    # For a scope, the names that it declares with `global` (`true`) or `local` (`false`).
    declared::IdDict{Scope, Dict{String, Bool}}

    SymbolTableStruct() = new(Stack{Module}(), IdDict{Scope, Dict{String, Bool}}())
end

## Functions

"""
Module 'Main' is always there, at the bottom of the stack of modules.

This function makes sure to reflect that situation.
"""
function enter_main_module!(table::SymbolTableStruct)::Nothing
    _enter_module!(table, "Main")
    return nothing
end

"""
Push a new module (with its identifier) on top of the stack.

This introduces a new global scope (thus, a new stack of scopes).
"""
function _enter_module!(table::SymbolTableStruct, modjule::SyntaxNode)::Nothing
    id_node, name = get_module_name(modjule)
    # A computed name is not known, so the module goes by the code that gives it.
    return _enter_module!(table, something(name, sourcetext(id_node)))
end
# Call the next method with the name (string) of the [module] node.

function _enter_module!(table::SymbolTableStruct, name::AbstractString)::Nothing
    new_sym_table = NestedScopes()
    push!(new_sym_table, Scope())
    push!(table.stack, Module(name, new_sym_table))
    return nothing
end

"""
Leaving the 'Main' module happens only at the end of all processing: before
this, all other scopes and modules must be gone, and afterwards, everything
must be empty.
"""
function exit_main_module!(table::SymbolTableStruct)::Nothing
    exit_module!(table)
    return nothing
end

"""
Leave a module, thus popping it from the stack.
"""
function exit_module!(table::SymbolTableStruct)::Nothing
    pop!(table.stack)
    return nothing
end

"""
Return the symbols table for the current module.

The current module is the one at the peak of the stack of modules.
"""
function scopes_within_module(table::SymbolTableStruct)::NestedScopes
    return _current_module(table).nested_scopes
end

_current_module(table::SymbolTableStruct)::Module = first(table.stack)

#=
TODO: a file can be `include`d into another, thus into another
module and, what is most important from the point of view of the
symbols table and declarations: something can be declared outside
the file under analysis, and we will surely get confused about its
scope.
=#

function _enter_scope!(table::SymbolTableStruct)::Nothing
    push!(scopes_within_module(table), Scope())
    return nothing
end

function _exit_scope!(table::SymbolTableStruct)::Nothing
    delete!(table.declared, pop!(scopes_within_module(table)))
    return nothing
end

_global_scope(table::SymbolTableStruct)::Scope = last(scopes_within_module(table))
_current_scope(table::SymbolTableStruct)::Scope = first(scopes_within_module(table))

"""
Check if an item (the identifier in the node) is declared in any scope in the
current module.
"""
function is_declared(table::SymbolTableStruct, node::SyntaxNode)::Bool
    return !isempty(table.stack) &&
        any(scp -> _node_is_in_scope(node, scp), scopes_within_module(table))
end

"""
Check if `node` is the declaration (ie. the first assignment) of a global of the current
module. It can be in a function, as in `global x = 1`. A check can use this to treat the
declaration different from the later assignments.
"""
function node_is_declaration_of_global(table::SymbolTableStruct, node::SyntaxNode)::Bool
    name = _get_symbol_id(node)
    scp = _global_scope(table)
    return haskey(scp, name) && scp[name].declaration_node === node
end

function _is_declared_in_current_scope(table::SymbolTableStruct, node::SyntaxNode)::Bool
    return _node_is_in_scope(node, _current_scope(table))
end

function is_global(table::SymbolTableStruct, node::SyntaxNode)::Bool
    return _node_is_in_scope(node, _global_scope(table))
end

function _node_is_in_scope(node::SyntaxNode, scp::Scope)::Bool
    symbol_id = _get_symbol_id(node)
    if haskey(scp, symbol_id)
        return node in scp[symbol_id].all_nodes
    end
    return false
end

"""
Register an identifier.
"""
function _declare!(table::SymbolTableStruct, symbol::SyntaxNode)
    return _declare_on_scope!(_current_scope(table), symbol, nothing)
end

function _declare_on_scope!(
        scp::Scope, node::SyntaxNode, type_spec::TypeSpecifier; is_assigned::Bool=true
    )::Nothing
    symbol_id = _get_symbol_id(node)
    item = get(scp, symbol_id, nothing)
    if isnothing(item)
        scp[symbol_id] = SymbolTableItem(node, type_spec, is_assigned)
    else
        push!(item.all_nodes, node)
        if is_assigned && !item.is_assigned
            # The first value of a symbol that was only named until now.
            scp[symbol_id] = SymbolTableItem(node, item.all_nodes, type_spec, true)
        end
    end
    return nothing
end

"""
Register a (change to a) global identifier.

Global identifiers have their own convenience method. Special checks exist on global
variables, and potentially global identifiers / variables might also be changed in a way
that crosses through the scope they are changed in.
"""
function _declare_global!(table::SymbolTableStruct, symbol::SyntaxNode)::Nothing
    return _declare_on_scope!(_global_scope(table), symbol, nothing; is_assigned=false)
end

"Record that the current scope declares `names` with `global` or with `local`."
function _declare_names!(
        table::SymbolTableStruct, names::Vector{SyntaxNode}; is_global::Bool
    )::Nothing
    if !isempty(names)
        declared = get!(Dict{String, Bool}, table.declared, _current_scope(table))
        foreach(name -> declared[_get_symbol_id(name)] = is_global, names)
    end
    return nothing
end

"The names that a `global` or `local` statement, or a binding of a `let`, declares."
function _names_of_declaration(node::SyntaxNode)::Vector{SyntaxNode}
    if kind(node) in KSet"global local const"
        return mapreduce(_names_of_declaration, vcat, children(node); init=SyntaxNode[])
    elseif kind(node) in KSet"= op="
        return assigned_names(first(children(node)))
    elseif kind(node) in KSet"Identifier :: tuple"
        return assigned_names(node)
    end
    # As in `global function f(x) ... end`, where the names in the function are its own.
    return SyntaxNode[]
end

"""
The scope that `name` belongs to, as seen from the current scope: the global one, if the
closest scope that says something about the name declares it `global`, and `default` else.
"""
function _scope_of(table::SymbolTableStruct, name::String, default::Scope)::Scope
    for scp in scopes_within_module(table)
        declared = get(table.declared, scp, nothing)
        if !isnothing(declared) && haskey(declared, name)
            return declared[name] ? _global_scope(table) : default
        elseif haskey(scp, name)
            return default
        end
    end
    return default
end

_get_symbol_id(node::SyntaxNode)::String = string(node)

"""
Handles symbol table updates when a new node is entered.

The idea is that this function slots into the DFS used to walk through
the abstract syntax tree. When a node is hit, this ensures that the
syntax tree is updated as expected.

The reason why this cannot easily be done as a part of other functionality
(for example, also making this use predicate behavior like the rules do)
is that there is also a necessity to have this work on _exiting_ a node
while preserving the state in between.

Currently logs new modules, functions, and (global) variables.
"""
function update_symbol_table_on_node_enter!(
    table::SymbolTableStruct, node::SyntaxNode
)::Nothing
    if is_module(node)
        _enter_module!(table, node)
    elseif is_function(node) || is_macro(node)
        _process_function!(table, node)
    elseif is_global_decl(node)
        _process_global!(table, node)
    elseif is_assignment(node) && !is_broadcasting(node)
        # A broadcast, `x .= v`, fills what `x` already is, and declares nothing.
        is_assignment_to_global = _is_in_global_statement(node) ||
            is_mod_toplevel(node.parent) # Top-level assignment defines a global variable
        scope = is_assignment_to_global ? _global_scope(table) : _current_scope(table)
        _process_assignment!(table, scope, node)
    elseif kind(node) == K"->"
        _process_lambda!(table, node)
    elseif kind(node) == K"local"
        _declare_names!(table, _names_of_declaration(node); is_global=false)
    elseif opens_scope(node)
        _enter_scope!(table)
        if kind(node) == K"let"
            bindings = children(first(children(node)))
            names = mapreduce(_names_of_declaration, vcat, bindings; init=SyntaxNode[])
            _declare_names!(table, names; is_global=false)
        end
    end
    return nothing
end

function _process_function!(table::SymbolTableStruct, node::SyntaxNode)::Nothing
    fname = get_func_name(node)
    if !isnothing(fname)
        if kind(fname) == K"Identifier"
            _declare!(table, fname)
        end
    end
    _enter_scope!(table)
    foreach(
        argument -> _process_argument!(table, argument), get_flattened_fn_arg_nodes(node)
    )
    return nothing
end

"Enter the scope of `x -> ...`, and declare its parameters in it."
function _process_lambda!(table::SymbolTableStruct, node::SyntaxNode)::Nothing
    _enter_scope!(table)
    foreach(parameter -> _process_argument!(table, parameter), get_parameter_nodes(node))
    return nothing
end

"""
The assignments that the statement `node` itself makes: `node`, if it is one, those of a
`global` or `const`, and the ones that are chained to them, as in `global a = b = 1`. An
assignment that is inside a value, as the one to `y` in `global x = (y = 1; y)`, makes no
global in a function.
"""
function _assignments_of_statement(node::SyntaxNode)::Vector{SyntaxNode}
    if kind(node) in KSet"global const"
        return mapreduce(_assignments_of_statement, vcat, children(node); init=SyntaxNode[])
    elseif !is_assignment(node)
        return SyntaxNode[]
    end
    return [node; _assignments_of_statement(last(children(node)))]
end

"Whether the search for the `global` of `node` goes on above `parent`."
function _leads_to_statement(node::SyntaxNode, parent::SyntaxNode)::Bool
    return kind(parent) == K"const" ||
        (kind(parent) == K"=" && last(children(parent)) === node)
end

"""
Whether `node` is one of the assignments of a `global` statement, see
`_assignments_of_statement`.
"""
function _is_in_global_statement(node::SyntaxNode)::Bool
    parent = node.parent
    while !isnothing(parent) && _leads_to_statement(node, parent)
        node, parent = parent, parent.parent
    end
    return !isnothing(parent) && kind(parent) == K"global"
end

function _process_global!(table::SymbolTableStruct, node::SyntaxNode)::Nothing
    # Handle statements like `global x, y = 1, 2`
    # We need to handle assignment here and cannot wait until the descendant 'assignment'
    # expression is encountered in `update_symbol_table_on_node_enter!`, because the check
    # might listen to `is_global_decl` event.
    assignments = _assignments_of_statement(node)
    for assignment in assignments
        _process_assignment!(table, _global_scope(table), assignment)
        _declare_changed_globals!(table, first(children(assignment)))
    end

    # Handle statements like `global x += 1`: the variable that is changed is global.
    # An operator is not an `is_assignment`, so it is not one of the assignments above.
    changes = filter(c -> kind(c) == K"op=", something(node.children, SyntaxNode[]))
    for change in changes
        variable = first(children(change))
        if kind(variable) == K"Identifier"
            _declare_global!(table, variable)
        end
    end

    # The later assignments in this scope are to the global too, as in `global x; x = 1`.
    if kind(node) == K"global"
        _declare_names!(table, _names_of_declaration(node); is_global=true)
    end

    # Handle statements like 'global x, y'
    if length(assignments) == 0
        for c in setdiff(something(node.children, SyntaxNode[]), changes)
            _declare_global!(table, c)
        end
    end
    return nothing
end

"""
Declare `x` as global for a target like `x.a` or `x[1]` of a `global` statement: it is not
assigned to, but the statement says that it is the global variable that is changed.
"""
function _declare_changed_globals!(table::SymbolTableStruct, target::SyntaxNode)::Nothing
    if kind(target) == K"tuple"
        foreach(part -> _declare_changed_globals!(table, part), children(target))
    elseif kind(target) in KSet". ref"
        variable = find_lhs_of_kind(K"Identifier", target)
        if !isnothing(variable)
            _declare_global!(table, variable)
        end
    end
    return nothing
end

function _process_argument!(table::SymbolTableStruct, node::SyntaxNode)::Nothing
    arg = find_lhs_of_kind(K"Identifier", node)
    if ! isnothing(arg)
        _declare!(table, arg)
    end
    return nothing
end

function _process_assignment!(
        table::SymbolTableStruct, default::Scope, node::SyntaxNode
    )::Nothing
    @assert kind(node) == K"=" "Expected a [=] node, got [$(kind(node))]."
    assignees = get_all_assignees(node)
    if length(assignees) == 1
        # For now, we can only infer the type for statements with only one assignee
        var_node = first(assignees)
        type_of_node = get_variable_type_from_node(node)
        scope = _scope_of(table, _get_symbol_id(var_node), default)
        _declare_on_scope!(scope, var_node, type_of_node)
    else
        # In case of multiple assignees, we register the variables, without a type for now
        for var_node in assignees
            scope = _scope_of(table, _get_symbol_id(var_node), default)
            _declare_on_scope!(scope, var_node, nothing)
        end
    end
    return nothing
end

"""
Handles symbol table updates when a node is exited.

When a module or a scope-opening function is left, this is then
used to exit scopes and move back to the table below it (so scoped
variables within the current scope are no longer present then).
"""
function update_symbol_table_on_node_leave!(
    table::SymbolTableStruct, node::SyntaxNode
)::Nothing
    if is_module(node)
        exit_module!(table)
    elseif opens_scope(node)
        _exit_scope!(table)
    end
    return nothing
end

function get_initial_type_of_node(
    table::SymbolTableStruct, assignment_node::SyntaxNode
)::TypeSpecifier
    var_node = get_var_from_assignment(assignment_node)
    if isnothing(var_node)
        return nothing
    end
    scp = _scope_of(table, var_node, _current_scope(table))
    if haskey(scp, var_node)
        return scp[var_node].initial_type
    end
    return nothing
end

function type_has_changed_from_init(
    table::SymbolTableStruct, assignment_node::SyntaxNode
)::Bool
    var_node = get_var_from_assignment(assignment_node)
    if isnothing(var_node)
        return false
    end
    scp = _scope_of(table, var_node, _current_scope(table))
    if haskey(scp, var_node)
        current_type = get_variable_type_from_node(assignment_node)
        return is_different_type(scp[var_node].initial_type, current_type)
    end
    return false
end

end # module SymbolTable
