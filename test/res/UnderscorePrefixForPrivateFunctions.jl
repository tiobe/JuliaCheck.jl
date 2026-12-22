module IAmAnExportTestModule

export i_am_exported_without_underscore, _i_am_exported_with_underscore


function i_am_exported_without_underscore()::Bool
    return false
end

function i_am_not_exported_without_underscore()::Bool
    return false
end

function _i_am_exported_with_underscore()::Bool
    return false
end

function _i_am_not_exported_with_underscore()::Bool
    return false
end

export second_export_is_also_flagged, _even_if_underscored

function second_export_is_also_flagged()::Bool
    return false
end

function _even_if_underscored()::Bool
    return false
end

end


module SubModule

module AnotherModule

function not_exported_in_submodule()::Bool
    return true
end

end

function Base.extension_method_should_be_ignored()::Bool # Good: extension of a method in another module
    return true
end

end

module CallableObjects

struct Printer end

# Good: a method of a callable object has no name, so it needs no underscore.
function (::Printer)(x)
    return x
end
(Receiver::Printer)(x, y) = x + y
function (::Type{T})(x::Printer) where {T<:Number}
    return T(1)
end

function not_prefixed_after_a_callable_object()::Bool # Bad: still reported
    return true
end

# Good: an anonymous function has no name, so it needs no underscore.
function (Standalone, other)
    return Standalone + other
end

function not_prefixed_after_an_anonymous_function()::Bool # Bad: still reported
    return true
end

# Good: a name declared `public` is part of the interface, though it is not exported.
public declared_public, _declared_public_with_underscore

function declared_public()::Bool
    return true
end

function _declared_public_with_underscore()::Bool # Bad
    return true
end

end
