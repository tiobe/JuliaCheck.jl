@testitem "The printed symbol table marks the current module" begin
    using JuliaSyntax: SyntaxNode, parsestmt
    using JuliaCheck: SymbolTable

    table = SymbolTable.SymbolTableStruct()
    SymbolTable.enter_main_module!(table)
    node = parsestmt(SyntaxNode, "module Inner end")
    SymbolTable.update_symbol_table_on_node_enter!(table, node)

    state = SymbolTable.print_state(table)
    @test occursin("Module: Inner <- current", state)
    @test !occursin("Module: Main <- current", state)
end
