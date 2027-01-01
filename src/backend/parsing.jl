using GATlab.Syntax.TheoryInterface: invoke_term
using GATlab.SymbolicModels: constructor_name, syntax_module

"""Evaluate a FreeMarkovCategory.HomExpr using GATLab's built-in functor() semantic evaluator.
generators is a dict that maps the symbolic name of a HomExpr generator to its concrete implementation.
This function acts as a wrapper for functor(): functor()'s generators term requires access to
the actual HomExpr{:generator}. This function allows access to just the Symbol names of each generator.
"""
function evaluate_markov_expr(::Type{ObType}, ::Type{HomType},
                              markov_expr,
                              hom_generators::Dict{Symbol, HomType},
                              ob_generators;
                              model=nothing) where {ObType, HomType}
    terms = Dict([:Hom => expr -> hom_generators[nameof(expr)],
                  :Ob => expr -> ob_generators[nameof(expr)]])
    model_functor((ObType, HomType), markov_expr; terms=terms, model=model)
end

# Functors
##########

""" Functor from GAT expression to GAT instance.

Strictly speaking, we should call these "structure-preserving functors" or,
better, "model homomorphisms of GATs". But this is a category theory library,
so we'll go with the simpler "functor".

A functor is completely determined by its action on the generators. There are
several ways to specify this mapping:

  1. Specify a Julia instance type for each GAT type, using the required `types`
     tuple. For this to work, the generator constructors must be defined for the
     instance types.

  2. Explicitly map each generator term to an instance value, using the
     `generators` dictionary.

  3. For each GAT type (e.g., object and morphism), specify a function mapping
     generator terms of that type to an instance value, using the `terms`
     dictionary.

The `terms` dictionary can also be used for special handling of non-generator
expressions. One use case for this capability is defining forgetful functors,
which map non-generators to generators.

FIXME
"""
function model_functor(types::Tuple, expr::GATExpr;
                       generators::AbstractDict=Dict(),
                       terms::AbstractDict=Dict(),
                       model=nothing)
  # Special case: look up a specific generator.
  if head(expr) == :generator && haskey(generators, expr)
    return generators[expr]
  end

  # Special case: look up by type of term (usually a generator).
  name = constructor_name(expr)
  if haskey(terms, name)
    return terms[name](expr)
  end

  # Otherwise, we need to call a term constructor (possibly for a generator).
  # Recursively evalute the arguments.
  term_args = []
  for arg in args(expr)
    if isa(arg, GATExpr)
      arg = model_functor(types, arg;
                          generators=generators, terms=terms, model=model)
    end
    push!(term_args, arg)
  end

  # Invoke the constructor in the codomain category!
  theory_module = syntax_module(expr).Meta.theory_module
  invoke_term(theory_module, types, name, term_args; model=model)
end
