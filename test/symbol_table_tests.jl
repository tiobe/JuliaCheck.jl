@testitem "Symbols Table tests" begin
    using JuliaSyntax: GreenNode, Kind, @K_str, SyntaxNode, parsestmt,
        JuliaSyntax as JS
    include("../src/Properties.jl")
    include("../src/TypeHelpers.jl")
    include("../src/SyntaxNodeHelpers.jl")
    include("../src/SymbolTable.jl"); using .SymbolTable: _is_declared_in_current_scope,
        _declare!, _enter_module!, enter_main_module!, _enter_scope!,
        exit_module!, exit_main_module!, _exit_scope!, is_declared, is_global, SymbolTableStruct

    make_node(input::String)::SyntaxNode = parsestmt(SyntaxNode, input)

    # Ensure we always start from a clean symbol table.
    # If run multiple times, contents of the symbol table are not as expected.
    table = SymbolTableStruct()

    # Add some identifiers to Main module, global scope
    enter_main_module!(table)
    x = make_node("x")
    y = make_node("y")
    _declare!(table, x)
    _declare!(table, y)

    # Push a new scope in Main module
    # State expectations:
    # Symbol Table State:
    #    Module stack (1 modules):
    #        [1] Module: Main <- current
    #            Scope stack (2 scopes):
    #                [1] Scope: {z, x} <- current
    #                [2] Scope (global): {y, x}
    _enter_scope!(table)
    z = make_node("z")
    _declare!(table, z)
    _declare!(table, x)

    @test is_declared(table, x)
    @test is_declared(table, y)
    @test is_declared(table, z)
    @test ! is_declared(table, make_node("w"))
    @test is_global(table, x)  # This might not be valid in the future, since 'x' is shadowed
    @test is_global(table, y)
    @test ! is_global(table, z)

    # Push a new module, declare two more identifiers. These should be global to this module.
    # State expectations:
    # Symbol Table State:
    #    Module stack (2 modules):
    #        [1] Module: MyModule
    #            Scope stack (1 scopes):
    #                [1] Scope (global): {a, b} <- current
    #        [2] Module: Main <- current
    #            Scope stack (2 scopes):
    #                [1] Scope: {z, x} <- current
    #                [2] Scope (global): {y, x}

    _enter_module!(table, "MyModule")
    a = make_node("a")
    b = make_node("b")
    _declare!(table, a)
    _declare!(table, b)

    @test is_declared(table, a)
    @test is_declared(table, b)

    @test _is_declared_in_current_scope(table, a)
    @test _is_declared_in_current_scope(table, b)

    @test !_is_declared_in_current_scope(table, x)
    @test !_is_declared_in_current_scope(table, y)
    @test !_is_declared_in_current_scope(table, z)

    @test is_global(table, a)
    @test is_global(table, b)

    # Pop module
    # State expectations:
    # Symbol Table State:
    #    Module stack (1 modules):
    #        [1] Module: Main <- current
    #            Scope stack (2 scopes):
    #                [1] Scope: {z, x} <- current
    #                [2] Scope (global): {y, x}

    exit_module!(table)
    @test !is_declared(table, a)
    @test !is_declared(table, b)
    @test _is_declared_in_current_scope(table, x)
    @test is_declared(table, y)
    @test !_is_declared_in_current_scope(table, y)
    @test _is_declared_in_current_scope(table, z)

    # Pop scope in Main module, then exit the module itself.
    # State expectations:
    # Symbol Table State:
    #    Module stack (1 modules):
    #        [1] Module: Main <- current
    #            Scope stack (1 scopes):
    #                [1] Scope (global): {y, x} <- current

    _exit_scope!(table)
    @test is_declared(table, x)
    @test is_declared(table, y)
    @test !is_declared(table, z)

    # Finally, exit the main module, and nothing should be declared here anymore.
    exit_main_module!(table)
    @test !is_declared(table, x)
    @test !is_declared(table, y)
end

@testitem "Numbers" begin
    using JuliaSyntax: SyntaxNode, parsestmt
    include("../src/Properties.jl"); using .Properties: get_number

    make_node(input::String)::SyntaxNode = parsestmt(SyntaxNode, input)
    @test get_number(make_node("4.493_775_893_684_088e16")) == 4.493775893684088e16
end

@testitem "Symbol table: global statements" begin
    using JuliaSyntax: SyntaxNode, parsestmt, kind, @K_str
    include("../src/Properties.jl")
    include("../src/TypeHelpers.jl")
    include("../src/SyntaxNodeHelpers.jl")
    include("../src/SymbolTable.jl"); using .SymbolTable: enter_main_module!, is_global,
        SymbolTableStruct, update_symbol_table_on_node_enter!
    using .SyntaxNodeHelpers: find_descendants

    """
    Whether the identifier `name` of the statement `code` is a global variable, after the
    symbol table has seen the statement. The name must be in the statement.
    """
    function is_global_after(code::String, name::String)::Bool
        table = SymbolTableStruct()
        enter_main_module!(table)
        statement = parsestmt(SyntaxNode, code)
        update_symbol_table_on_node_enter!(table, statement)
        identifiers = find_descendants(n -> kind(n) == K"Identifier" && string(n) == name,
                                       statement)
        @assert !isempty(identifiers) "There is no identifier `$name` in `$code`."
        return all(identifier -> is_global(table, identifier), identifiers)
    end

    @testset "the variables of a global statement are global" begin
        @test is_global_after("global x", "x")
        @test is_global_after("global x, y", "y")
        @test is_global_after("global x = 1", "x")
        @test is_global_after("global x::Int = 1", "x")
        @test is_global_after("global x, y = 1, 2", "y")
    end

    @testset "so is the variable that an operator changes" begin
        @test is_global_after("global x += 1", "x")
        @test is_global_after("global x -= 1", "x")
        @test is_global_after("global x *= 2", "x")
        @test is_global_after("global x ÷= 2", "x")
        @test is_global_after("global x |= y", "x")
    end

    @testset "and nothing else is" begin
        @test !is_global_after("global x += y", "y")
        @test !is_global_after("global x = y", "y")
        @test !is_global_after("x += 1", "x")
    end
end
