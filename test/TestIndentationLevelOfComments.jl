#=
This test is separate from the goldenfile tests because it uses in-code strings as input
instead of files. The lines are written one by one, so that the indentation of each of them,
which is what the rule is about, is not changed by the indentation of the test itself.
=#
@testitem "IndentationLevelOfComments.jl" begin
    using .JuliaCheck.Analysis
    using JuliaSyntax: SourceFile
    using .JuliaCheck.Analysis.IndentationLevelOfComments: Check, BLOCK_KEYWORDS, CLOSERS

    "The lines joined with a line break after each of them, as the text of a file."
    code(lines...) = join(lines, "\n") * "\n"

    "The violations in `text`, with the options of the check."
    function violations(text; options...)
        source = SourceFile(text; filename="test_file.jl")
        return Analysis.run_analysis(source, Analysis.AbstractCheck[Check(; options...)])
    end
    "The numbers of the lines that are reported."
    reported(text; options...) = [v.linepos[1] for v in violations(text; options...)]

    @testset "the rule" begin
        @test Analysis.id(Check()) == "indentation-level-of-comments"
        @test Analysis.severity(Check()) == 9
        @test Analysis.synopsis(Check()) == "Indent comments like the surrounding code"
    end

    @testset "a comment is indented like the code that follows it" begin
        shallow = code(
            "function foo()::Nothing",
            "# This comment is not indented like",
            "# code on this line would be.",
            "    return nothing",
            "end",
        )
        @test reported(shallow) == [2, 3]

        deep = code(
            "function bar()::Nothing",
            "        # This comment is not indented like",
            "        # code on this line would be.",
            "    return nothing",
            "end",
        )
        @test reported(deep) == [2, 3]

        good = code(
            "function bar()::Nothing",
            "    # This comment is indented just like code",
            "    # on this line would be.",
            "    return nothing",
            "end",
        )
        @test isempty(violations(good))
    end

    @testset "where and what is reported" begin
        text = code("f()", "    # deep", "g()")
        violation = only(violations(text))
        @test violation.linepos == (2, 5)
        @test violation.msg == "Comment is indented 4 columns instead of 0."
        @test text[violation.bufferrange] == "# deep"

        # The violation of a comment that is not indented at all covers the comment.
        text = code("function f()", "# shallow  ", "    return 1", "end")
        violation = only(violations(text))
        @test violation.linepos == (2, 1)
        @test violation.msg == "Comment is indented 0 columns instead of 4."
        @test text[violation.bufferrange] == "# shallow"

        text = code("function f()", " # one", "    return 1", "end")
        @test only(violations(text)).msg == "Comment is indented 1 column instead of 4."
    end

    @testset "only the code that follows counts, not the code before" begin
        # The comment is indented like the line before it, but that line does not matter.
        @test reported(code("x = foo(", "    1)", "    # c", "y = 2")) == [3]
        @test reported(code("x = foo(", "    1)", "# c", "y = 2")) == []
        # Blank lines and other comments are skipped to find the code.
        text = code(
            "function f()",
            "# a",
            "",
            "    # b",
            "   ",
            "    return 1",
            "end",
        )
        @test reported(text) == [2]
        # A comment aligned with the continuation line that follows it.
        text = code("x = foo(1,", "        # aligned with the arguments", "        2)")
        @test isempty(violations(text))
        text = code("result =", "    # aligned with the value", "    bar(1)")
        @test isempty(violations(text))
        text = code("result =", "# not aligned with the value", "    bar(1)")
        @test reported(text) == [2]
        # The indentation of the code is what counts, whatever it is.
        @test isempty(violations(code("function f()", "  # c", "  return 1", "end")))
        # A comment at the start of the file.
        @test isempty(violations(code("# top", "x = 1")))
        @test reported(code("  # top", "x = 1")) == [1]
    end

    @testset "the body of a module is not indented" begin
        text = code(
            "module M",
            "# comment",
            "x = 1",
            "# another",
            "",
            "function f()",
            "    # in the body",
            "    return x",
            "end",
            "end",
        )
        @test isempty(violations(text))
    end

    @testset "a comment before a closer follows the closer or the code before" begin
        # Each case: the closer, and the lines of code with `{}` where the comment goes.
        blocks = [
            ("end", ["function f()", "    x = 1", "{}", "end"]),
            ("else", ["if a", "    x = 1", "{}", "else", "    y = 2", "end"]),
            ("elseif", ["if a", "    x = 1", "{}", "elseif b", "    y = 2", "end"]),
            ("catch", ["try", "    x = 1", "{}", "catch e", "    y = 2", "end"]),
            ("finally", ["try", "    x = 1", "{}", "finally", "    y = 2", "end"]),
            (")", ["f(", "    a", "{}", ")"]),
            ("]", ["x = [", "    1", "{}", "]"]),
            ("}", ["x = Foo{", "    A", "{}", "}"]),
        ]
        for (closer, lines) in blocks
            @testset "$closer" begin
                text(indentation) = code(replace(lines, "{}" => " "^indentation * "# c")...)
                @test isempty(violations(text(0)))  # Like the closer.
                @test isempty(violations(text(4)))  # Like the code before.
                @test reported(text(2)) == [3]
                @test reported(text(8)) == [3]
            end
        end

        # Each comment of a block of comments is checked.
        text = code("function f()", "    x = 1", "    # a", "# b", "      # c", "end")
        @test reported(text) == [5]
        # The line of the opening bracket is indented like the closer, so the body is one
        # level deeper.
        @test isempty(violations(code("x = [", "# c", "]")))
        @test isempty(violations(code("x = [", "    # c", "]")))
        @test reported(code("x = [", "  # c", "]")) == [2]
        @test reported(code("x = [", "        # c", "]")) == [2]
        # A comment before another statement is not before a closer.
        @test reported(code("if a", "    x", "    # c", "    y", "end")) == []
        @test reported(code(
            "function f()",
            "    if a",
            "        x",
            "    end",
            "# c",
            "    y",
            "end",
        )) == [5]
    end

    @testset "a block that holds nothing but comments" begin
        # The body is one level deeper than the closer, as the code would be.
        blocks = [
            ["if a", "    x", "else", "{}", "end"],
            ["if a", "{}", "else", "    y", "end"],
            ["if a", "    x", "elseif b", "{}", "end"],
            ["try", "{}", "catch e", "    y", "end"],
            ["try", "    x", "catch e", "{}", "end"],
            ["try", "    x", "finally", "{}", "end"],
            ["function f()", "{}", "end"],
            ["foreach(xs) do x", "{}", "end"],
            ["begin", "{}", "end"],
            ["for x in xs", "{}", "end"],
            ["f(", "{}", ")"],
            ["module M", "{}", "end"],
        ]
        for lines in blocks
            comment(indentation) = " "^indentation * "# nothing to do"
            text(indentation) = code(replace(lines, "{}" => comment(indentation))...)
            line = findfirst(contains("{}"), lines)
            @test isempty(violations(text(4)))
            @test isempty(violations(text(0)))
            @test reported(text(2)) == [line]
            @test reported(text(8)) == [line]
        end
        # Nested, so that the body of the inner block is at 8.
        text = code("function f()", "    if a", "        # nothing to do", "    end", "end")
        @test isempty(violations(text))
        @test reported(code(
            "function f()",
            "    if a",
            "    # nothing to do",
            "    end",
            "end",
        )) == []
        @test reported(code(
            "function f()",
            "    if a",
            "  # nothing to do",
            "    end",
            "end",
        )) == [3]
    end

    @testset "the option body_indentation" begin
        # The body of a block that holds only a comment is `body_indentation` columns deeper
        # than the closer: the default is 4, and the code may be indented by another width.
        two = code("function f()", "  if a", "{}", "  end", "end")
        comment(indentation) = " "^indentation * "# nothing to do"
        text(indentation) = replace(two, "{}" => comment(indentation))
        @test reported(text(2)) == []
        @test reported(text(4); body_indentation=2) == []
        @test reported(text(2); body_indentation=2) == []
        @test reported(text(4)) == [3]
        @test reported(text(6)) == []
        @test reported(text(6); body_indentation=2) == [3]
        @test reported(text(3); body_indentation=2) == [3]
        # The other widths do not change.
        full = code("function f()", "  x = 1", "  # c", "end")
        @test reported(full; body_indentation=8) == []
        before = code("function f()", "  # c", "  x = 1", "end")
        @test reported(before; body_indentation=8) == []
        shallow = code("function f()", "# c", "  x = 1", "end")
        @test reported(shallow; body_indentation=8) == [2]
        # The default, and what is not a width.
        @test Analysis.options(Check) == (body_indentation=Int,)
        @test Check().body_indentation == 4
        @test Check(body_indentation=2).body_indentation == 2
        @test_throws ArgumentError Check(body_indentation=0)
        @test_throws ArgumentError Check(body_indentation=-4)
    end

    @testset "a comment after a statement that takes several lines" begin
        # The last line of the statement is deeper than the body, but the body is where the
        # comment belongs, as it does before the closer.
        text = code("function f()", "    x = foo(1,", "            2)", "    # c", "end")
        @test isempty(violations(text))
        text = code(
            "function f()",
            "    x = foo(1,",
            "            2)",
            "            # c",
            "end",
        )
        @test isempty(violations(text))
        text = code(
            "function f()",
            "    x = foo(1,",
            "            2)",
            "        # c",
            "end",
        )
        @test reported(text) == [4]
    end

    @testset "a comment that goes on under a comment after code" begin
        # The comment of several lines after code is aligned under its first line.
        text = code(
            "function f()",
            "    x = 1  # A comment after code",
            "           # that goes on",
            "           # and on",
            "    return x",
            "end",
        )
        @test isempty(violations(text))
        # In another column, after a blank line, or after a comment on a line of its own, it
        # is not.
        text = code(
            "function f()",
            "    x = 1  # A comment",
            "            # in another column",
            "    return x",
            "end",
        )
        @test reported(text) == [3]
        text = code(
            "function f()",
            "    x = 1  # A comment",
            "",
            "           # after a blank line",
            "    return x",
            "end",
        )
        @test reported(text) == [4]
        text = code(
            "function f()",
            "    x = 1",
            "    # A comment on a line of its own",
            "                  # aligned with nothing",
            "    return x",
            "end",
        )
        @test reported(text) == [4]
        # The comment on the first line of the chain has to be after code.
        text = code(
            "function f()",
            "    # A comment on a line of its own",
            "    # and another",
            "    return x",
            "end",
        )
        @test isempty(violations(text))
        # The same before a closer, and at the end of the file.
        text = code(
            "function f()",
            "    x = foo(1)  # A comment",
            "                # that goes on",
            "end",
        )
        @test isempty(violations(text))
        text = code("x = 1  # A comment", "       # that goes on")
        @test isempty(violations(text))
    end

    @testset "a blank line ends the chain of comments under a comment after code" begin
        # A blank line in the middle of the chain ends it: the comment after the blank line
        # is not a continuation, and the comments aligned under that one are not either.
        text = code("x = 1  # a", "       # b", "", "       # c", "       # d", "y = 2")
        @test reported(text) == [4, 5]
        # The comment before the blank line is still a continuation.
        text = code("x = 1  # a", "       # b", "       # c", "", "# d", "y = 2")
        @test isempty(violations(text))
        # A blank line right after the comment that starts the chain.
        text = code("x = 1  # a", "", "       # b", "y = 2")
        @test reported(text) == [3]
        # Whitespace on the line that is blank does not matter.
        text = code("x = 1  # a", "       # b", "    ", "       # c", "y = 2")
        @test reported(text) == [4]
    end

    @testset "a comment between #= and =# after code starts a chain too" begin
        # The comment under it is aligned with the start of the comment, `#=`.
        text = code("x = 1  #= a =#", "       # b", "       # c", "y = 2")
        @test isempty(violations(text))
        # A comment that takes more than one line: the next line is aligned with its start.
        text = code("x = 1  #= a", "   more =#", "       # b", "y = 2")
        @test isempty(violations(text))
        # The comment is followed by code on the next line, as in an argument list.
        text = code("x = foo(1,  #= a =#", "            # b", "    2)")
        @test isempty(violations(text))
        # In another column, or after a blank line, it is not a continuation.
        text = code("x = 1  #= a =#", "     # b", "y = 2")
        @test reported(text) == [2]
        text = code("x = 1  #= a =#", "       # b", "", "       # c", "y = 2")
        @test reported(text) == [4]
    end

    @testset "a comment after a closer is a label, and nothing goes on under it" begin
        # `end` and a space take four columns, so a comment under the comment of `end` is
        # where a comment indented by a level is. It is not a continuation.
        text = code(
            "function f()",
            "    x = 1",
            "end # trailing",
            "    # c",
        )
        @test reported(text) == [4]
        # The same with the other closers.
        text = code("if a", "    x = 1", "else # trailing", "     # c", "    y = 2", "end")
        @test reported(text) == [4]
        # A `catch` that has no variable is followed by a leaf without text, then the
        # comment.
        text = code("try", "    x = 1", "catch # trailing", "      # c", "    y = 2", "end")
        @test reported(text) == [4]
        text = code(
            "try", "    x = 1", "catch e # trailing", "        # c", "    y = 2", "end",
        )
        @test reported(text) == [4]
        text = code("f(", "    1", ") # trailing", "  # c", "y = 2")
        @test reported(text) == [4]
        text = code("x = [", "    1", "] # trailing", "  # c", "y = 2")
        @test reported(text) == [4]
        text = code("x = Tuple{", "    Int", "} # trailing", "  # c", "y = 2")
        @test reported(text) == [4]
        # In a block that is indented.
        text = code(
            "module M",
            "function f()",
            "    if x",
            "        y = 1",
            "    end # if",
            "        # c",
            "    return y",
            "end",
            "end",
        )
        @test reported(text) == [6]
        # A comment that is indented like the code that follows is fine, as it is anyway.
        text = code("function f()", "    x = 1", "end # trailing", "# c")
        @test isempty(violations(text))
        # The line of the comment has to start with a closer, or its code has to end with a
        # keyword that ends a block. A bracket that ends a call is part of code that goes
        # on, and the comment under its comment goes on with it.
        text = code(
            "function f()",
            "    x = foo(1)  # A comment",
            "                # that goes on",
            "    return x",
            "end",
        )
        @test isempty(violations(text))
        text = code(
            "x = foo(1,",
            "    2)  # A comment",
            "        # that goes on",
            "y = 3",
        )
        @test isempty(violations(text))
        # A string that takes several lines and ends with a word that is a closer.
        text = code(
            "x = \"\"\"",
            "text",
            "end\"\"\" # A comment",
            "       # that goes on",
            "y = 3",
        )
        @test isempty(violations(text))
        # A word that is a closer is not one where it is not a keyword.
        for last in ("a[end]", "a[1:end]", ":end", "a.end", "\"end\"", "@end")
            text = code(
                "function f(a)",
                "    x = $last  # A comment",
                "    " * " "^length("x = $last  ") * "# that goes on",
                "    return x",
                "end",
            )
            @test isempty(violations(text))
        end
        # Nothing but a comment follows a closer, it is a label whatever is under it.
        text = code("begin", "    x = 1", "end # a", "    # b", "    # c")
        @test reported(text) == [4, 5]
    end

    @testset "a comment after code that ends with a keyword of a block is a label" begin
        # The `end` is not at the start of the line, and the comment labels it as well. The
        # comment under it is in the column of the `#`, which is not a continuation.
        text = code(
            "function f(a)",
            "    x = 0",
            "    if a",
            "        x = 1; end # trailing",
            "                   # aligned",
            "    return x",
            "end",
        )
        @test reported(text) == [5]
        text = code(
            "function f(a)",
            "    map(a) do y",
            "        y + 1 end # trailing",
            "                  # aligned",
            "    return a",
            "end",
        )
        @test reported(text) == [4]
        # The comments that go on under it are not continuations either.
        text = code(
            "function f(a)",
            "    x = 0",
            "    if a",
            "        x = 1; end # trailing",
            "                   # aligned",
            "                   # and another",
            "    return x",
            "end",
        )
        @test reported(text) == [5, 6]
        # The other keywords of a block.
        for (opening, keyword) in (
            ("if a; x = 1 ", "else"), ("try; x = 1 ", "catch"), ("try; x = 1 ", "finally"),
        )
            text = code(
                "function f(a)",
                "    " * opening * keyword * " # trailing",
                " "^(length(opening) + length(keyword) + 5) * "# aligned",
                "        y = 2",
                "    end",
                "end",
            )
            @test reported(text) == [3]
        end
        # A comment that is indented like the code is fine, as it is anyway.
        text = code(
            "function f(a)",
            "    x = 0",
            "    if a",
            "        x = 1; end # trailing",
            "    # c",
            "    return x",
            "end",
        )
        @test isempty(violations(text))
        # With tabs, a tab counts for four columns.
        text = code(
            "function f(a)",
            "\tif a",
            "\t\tx = 1; end # trailing",
            " "^19 * "# aligned",
            "end",
        )
        @test reported(text) == [4]
        # The block keywords are some of the closers, the others are the brackets.
        @test all(keyword -> keyword in CLOSERS, BLOCK_KEYWORDS)
        @test length(CLOSERS) == length(BLOCK_KEYWORDS) + 3
    end

    @testset "a construct that is complete on its line has no end to label" begin
        # The comment under the comment after such a line goes on with it, as after any
        # code. The lines of the file, with the second comment aligned under the
        # `# A comment` of `line`.
        function aligned(head, line, tail=())
            column = first(findfirst("# A comment", line))
            return code(head..., line, " "^(column - 1) * "# that goes on", tail...)
        end
        for line in (
            "abstract type Foo end # A comment",
            "struct Empty end # A comment",
            "mutable struct Empty end # A comment",
            "function f end # A comment",
            "function foo() end # A comment",
            "module M end # A comment",
        )
            @test isempty(violations(aligned((), line)))
        end
        for line in (
            "    if a return end # A comment",
            "    if a x = 1 end # A comment",
            "    x = begin 1 end # A comment",
            "    map(a) do y y end # A comment",
            "    while a break end # A comment",
            "    for i in a continue end # A comment",
        )
            text = aligned(("function f(a)",), line, ("    return a", "end"))
            @test isempty(violations(text))
        end
        # A block that is complete on the line, in a call that takes several lines.
        text = aligned(
            ("function f(a)", "    map(a,"), "        a) do y y end # A comment",
            ("    return a", "end"),
        )
        @test isempty(violations(text))
        # With a tab: the `if` and its `end` are on the same line.
        text = code(
            "function f(a)",
            "\tif a return end # A comment",
            " "^20 * "# that goes on",
            "\treturn a",
            "end",
        )
        @test isempty(violations(text))
        # The same keyword ends a block that starts on an earlier line: it is a label.
        for (head, line, tail) in (
            (("function f(a)", "    x = begin"), "        1 end # A comment",
                ("    return x", "end")),
            (("struct S", "    x::Int"), "    y::Int end # A comment", ()),
            (("function f(a)", "    let b = a"), "        b + 1 end # A comment",
                ("    return a", "end")),
            (("function f(a)", "    try", "        f(a)", "    catch"),
                "        nothing end # A comment", ("    return a", "end")),
            (("function f(a)", "    if a"), "        if a return end; end # A comment",
                ("    return 1", "end")),
            (("function f(a)", "    if a", "        if a return end"),
                "    end # A comment", ("    return 1", "end")),
        )
            @test length(violations(aligned(head, line, tail))) == 1
        end
    end

    @testset "labels and complete constructs, with characters of several bytes" begin
        # The columns of the rule are counted in characters and the positions of the leaves
        # in bytes, and the file may end its lines with either terminator. The second
        # comment is aligned under the `# A comment` of `line`, by characters.
        function aligned_lines(head, line, tail=())
            column = length(first(split(line, "# A comment"))) + 1
            return (head..., line, " "^(column - 1) * "# that goes on", tail...)
        end
        "The lines as the text of a file that ends each of them with `eol`."
        text_of(lines, eol) = join(line * eol for line in lines)
        "The lines as the text of a file with both terminators: the odd lines end in CRLF."
        function mixed_text_of(lines)
            terminators = ("\n", "\r\n")
            return join(line * terminators[1 + isodd(i)] for (i, line) in enumerate(lines))
        end
        # A character of 1, 2, 3 and 4 bytes, in a string before and on the line.
        for word in ("e", "é", "日", "🙂")
            # The comment labels the end of a block that starts on an earlier line: the
            # comment under it is not a continuation, and it is reported, at its own line.
            labels = (
                (("function f(a)", "    if a", "        s = \"$word\""),
                    "        x = \"$word\"; end # A comment", ("    return a", "end")),
                (("map(a) do y",), "    \"$word\" end # A comment", ("z = 1",)),
                (("try", "    x = \"$word\""), "catch # A comment", ("    y = 2", "end")),
                (("if a", "    x = \"$word\""), "else # A comment", ("    y = 2", "end")),
                (("function f()", "    x = \"$word\""), "end # A comment", ()),
            )
            # Complete on their line, or ending in a bracket: the comment goes on.
            goes_on = (
                (("function f(a)", "    s = \"$word\""),
                    "    x = \"$word\"; y = foo(1) # A comment", ("    return a", "end")),
                (("function f(a)", "    s = \"$word\""),
                    "    if a return \"$word\" end # A comment", ("    return a", "end")),
                (("s = \"$word\"",), "abstract type Foo end # A comment", ()),
                (("s = \"$word\"",), "function f end # A comment", ()),
                (("function f(a)", "    s = \"$word\""),
                    "    x = begin \"$word\" end # A comment", ("    return a", "end")),
            )
            for (head, line, tail) in labels
                lines = aligned_lines(head, line, tail)
                for eol in ("\n", "\r\n")
                    text = text_of(lines, eol)
                    @test reported(text) == [length(head) + 2]
                    @test [text[v.bufferrange] for v in violations(text)] ==
                        ["# that goes on"]
                end
                # A file that has both terminators.
                @test reported(mixed_text_of(lines)) == [length(head) + 2]
            end
            for (head, line, tail) in goes_on
                lines = aligned_lines(head, line, tail)
                for eol in ("\n", "\r\n")
                    @test isempty(violations(text_of(lines, eol)))
                end
                @test isempty(violations(mixed_text_of(lines)))
            end
        end
    end

    @testset "a comment with no code after it" begin
        # At the start of the line, or like the last line of code.
        @test isempty(violations(code("function f()", "    x = 1", "end", "# c")))
        @test isempty(violations(code("x = foo(1,", "    2)", "    # c")))
        @test reported(code("x = foo(1,", "    2)", "  # c")) == [3]
        @test reported(code("function f()", "    x = 1", "end", "    # c")) == [4]
        # More comments after it are no code.
        @test reported(code("x = 1", "# a", "  # b", "# c")) == [3]
        # Only comments in the file.
        @test isempty(violations(code("# a", "# b")))
        @test reported(code("# a", "  # b")) == [2]
        @test isempty(violations(""))
    end

    @testset "comments after code are not on a line of their own" begin
        text = code(
            "function f()",
            "    x = 1 # trailing",
            "end # after end",
            "#= a =# y = 2",
            "    z = 3 #= c =#",
            "w = 4 #= multiple",
            "         lines =#",
        )
        @test isempty(violations(text))
        # A comment between `#=` and `=#` that is followed by code is not a line of its own
        # either.
        text = code("function f()", "#= a", "  b =# x = 1", "end")
        @test isempty(violations(text))
    end

    @testset "every line of a comment between #= and =#" begin
        text = code(
            "function f()",
            "    #= first",
            "  second",
            "",
            "        third",
            "    =#",
            "    return 1",
            "end",
        )
        @test reported(text) == [3, 5]
        # The lines that are only whitespace are not reported.
        text = code(
            "function f()",
            "    #= first",
            "      ",
            "    =#",
            "    return 1",
            "end",
        )
        @test isempty(violations(text))
        # The end of the comment, on its own line, is a line of the comment.
        text = code("function f()", "    #= first", "second =#", "    return 1", "end")
        @test reported(text) == [3]
        # Before a closer, either indentation is accepted for each line of the comment.
        text = code("function f()", "    x = 1", "#= a", "    b =#", "end")
        @test isempty(violations(text))
        text = code("function f()", "    x = 1", "#= a", "  b =#", "end")
        @test reported(text) == [4]
        # The comment is one line, as `#= ... =#` can be.
        @test reported(code("function f()", "#= a =#", "    return 1", "end")) == [2]
        # A character of several bytes at the end of a line of the comment.
        text = code("function f()", "    #= é", "  é =#", "    return 1", "end")
        @test reported(text) == [3]
    end

    @testset "what looks like a comment but is not one" begin
        text = code(
            "x = \"# not a comment\"",
            "y = \"\"\"",
            "# neither",
            "      # nor this",
            "\"\"\"",
            "z = '#'",
            "\"\"\"",
            "      # a docstring",
            "\"\"\"",
            "function f() end",
        )
        @test isempty(violations(text))
    end

    @testset "tabs count for four columns" begin
        @test isempty(violations(code("function f()", "\t# c", "\treturn 1", "end")))
        @test isempty(violations(code("function f()", "\t# c", "    return 1", "end")))
        @test isempty(violations(code("function f()", "    # c", "\treturn 1", "end")))
        text = code("function f()", "\t\t# c", "    return 1", "end")
        @test only(violations(text)).msg == "Comment is indented 8 columns instead of 4."
    end

    @testset "tabs count for four columns where a comment goes on under a comment" begin
        # The `#` of `# A` is in column 11 when the tab takes four, and in column 8 when it
        # takes one. The comment under it is aligned with ten spaces, with a tab and six
        # spaces, and with two tabs and two spaces.
        for alignment in (" "^10, "\t" * " "^6, "\t\t" * "  ")
            text = code("function f()", "\tx = 1 # A", alignment * "# B", "end")
            @test isempty(violations(text))
        end
        # It is not in the column that it has when a tab counts for one, or in another.
        for alignment in (" "^7, " "^9, " "^11, "\t" * " "^3, "\t" * " "^5, "\t" * " "^7)
            text = code("function f()", "\tx = 1 # A", alignment * "# B", "end")
            @test reported(text) == [3]
        end
        # The chain goes on in the same column.
        text = code("function f()", "\tx = 1 # A", "\t      # B", " "^10 * "# C", "end")
        @test isempty(violations(text))
        text = code("function f()", "\tx = 1 # A", "\t      # B", " "^7 * "# C", "end")
        @test reported(text) == [4]
        # A tab after code counts for four columns too: the `#` of `# A` is in column 14.
        text = code("function f()", "    x = 1\t# A", " "^13 * "# B", "end")
        @test isempty(violations(text))
        text = code("function f()", "    x = 1\t# A", " "^9 * "# B", "end")
        @test reported(text) == [3]
        # Spaces only.
        text = code("function f()", "    x = 1 # A", " "^10 * "# B", "end")
        @test isempty(violations(text))
        text = code("function f()", "    x = 1 # A", " "^9 * "# B", "end")
        @test reported(text) == [3]
    end

    @testset "a comment that ends in a character of more than one byte" begin
        # The range of the violation is the text of the line, with its last character and
        # without the line terminator, whichever terminator the file has.
        for eol in ("\n", "\r\n"), last_character in ("e", "é", "日", "🙂")
            text = replace(code("x = 1", "  # caf$last_character", "y = 2"), "\n" => eol)
            violation = only(violations(text))
            @test violation.linepos == (2, 3)
            @test text[violation.bufferrange] == "# caf$last_character"
        end
        # And the lines of a comment between `#=` and `=#`.
        for eol in ("\n", "\r\n"), last_character in ("é", "日", "🙂")
            lines = (
                "function f()",
                "    #= first $last_character",
                "  second $last_character",
                "",
                "        third $last_character",
                "    =#",
                "    return 1",
                "end",
            )
            text = replace(code(lines...), "\n" => eol)
            @test reported(text) == [3, 5]
            @test [text[v.bufferrange] for v in violations(text)] ==
                ["second $last_character", "third $last_character"]
        end
        # A file that has both terminators.
        mixed = join(
            ["function f()\n", "    #= first é\r\n", "  second é\n", "        third 日\r\n",
             "    =#\n", "    return 1\n", "end\n"],
        )
        @test reported(mixed) == [3, 4]
        @test [mixed[v.bufferrange] for v in violations(mixed)] == ["second é", "third 日"]
    end

    @testset "line terminators" begin
        text = code("function f()", "# c", "    # d", "    return 1", "end")
        for eol in ("\n", "\r\n")
            crlf = replace(text, "\n" => eol)
            @test [v.linepos for v in violations(crlf)] == [(2, 1)]
            violation = only(violations(crlf))
            @test crlf[violation.bufferrange] == "# c"
        end
        # Every line of a comment between `#=` and `=#` is checked, with either terminator,
        # and the range of the violation is the text of the line, without the terminator.
        text = code(
            "function f()",
            "    #= first",
            "  second",
            "",
            "        third",
            "    =#",
            "    return 1",
            "end",
        )
        for eol in ("\n", "\r\n")
            crlf = replace(text, "\n" => eol)
            @test reported(crlf) == [3, 5]
            @test [crlf[v.bufferrange] for v in violations(crlf)] == ["second", "third"]
            @test [v.msg for v in violations(crlf)] == [
                "Comment is indented 2 columns instead of 4.",
                "Comment is indented 8 columns instead of 4.",
            ]
        end
        # A file that has both of them.
        mixed = join(
            ["function f()\n", "    #= first\r\n", "  second\n", "   third\r\n", "    =#\n",
             "    return 1\n", "end\n"],
        )
        @test reported(mixed) == [3, 4]
        # The comments that go on under a comment after code, and the one after a closer.
        chain = code("x = 1  # a", "       # b", "       # c", "y = 2")
        label = code("function f()", "    x = 1", "end # trailing", "    # c")
        blank = code("x = 1  # a", "       # b", "", "       # c", "y = 2")
        for eol in ("\n", "\r\n")
            @test isempty(violations(replace(chain, "\n" => eol)))
            @test reported(replace(label, "\n" => eol)) == [4]
            @test reported(replace(blank, "\n" => eol)) == [4]
        end
        # The last line may lack a line terminator.
        @test reported("x = foo(1,\n    2)\n  # c") == [3]
        @test isempty(violations("x = foo(1,\n    2)\n    # c"))
    end
end
