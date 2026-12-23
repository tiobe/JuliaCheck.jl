import JuliaCheck

"Converts camel case to kebab notation, e.g. 'AvoidGlobals' to 'avoid-globals'"
function camel_to_kebab(s::String)
    return lowercase(replace(s, r"(?<!^)([A-Z])" => s"-\1"))
end

"""
Runs JuliaCheck for a given rule on the testfile of that rule.
The testfile shares the basename with the check, but is in the /test/ directory instead of
the /checks/ directory. The rule shares the same name as the specified file, which is
expected to be a check with corresponding rule id (Same as filename, with '-' instead of
'_'). This is used for debugging purposes in VSCode (to enable pressing F5 to debug when
editing a check).
"""
function debug_check(filename::String)
    dir = basename(dirname(filename))
    if startswith(dir, "checks") || startswith(dir, "test")
        test_dir = joinpath(dirname(filename), "..", "test", "res")
        testfile = realpath(joinpath(test_dir, basename(filename)))
        rulename = camel_to_kebab(splitext(basename(filename))[1])
        JuliaCheck.main(
            ["--no-config", "--verbose", "--llt", "--enable", rulename, "--", testfile]
        )
    else
        include(filename)
    end
    return nothing
end

debug_check(ARGS[1]) # This will be set by the launch.json configuration in VSCode
