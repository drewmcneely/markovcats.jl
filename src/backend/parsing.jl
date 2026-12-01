"""Evaluate a FreeMarkovCategory.HomExpr using GATLab's built-in functor() semantic evaluator.
generators is a dict that maps the symbolic name of a HomExpr generator to its concrete implementation.
This function acts as a wrapper for functor(): functor()'s generators term requires access to
the actual HomExpr{:generator}. This function allows access to just the Symbol names of each generator.
"""
function evaluate_markov_expr(::Type{ObType}, ::Type{HomType},
        markov_expr, hom_generators::Dict{Symbol, HomType}, ob_generators) where {ObType, HomType}
    terms = Dict([:Hom => expr -> hom_generators[nameof(expr)], :Ob => expr -> ob_generators[nameof(expr)]])
    functor((ObType, HomType), markov_expr; terms=terms)
end
