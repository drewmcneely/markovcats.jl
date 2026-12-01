using Pkg
Pkg.activate(joinpath(@__DIR__, ".."))

# using Catlab.WiringDiagramExpressions
using MarkovCats
# using GATlab.SymbolicModels
# using Debugger
using MarkovCats:MarkovEnv, normalize_diagram, to_markov_expr
using MarkovCats:obj_from_syms, wrap_cond, substitute_cond, leafnames, conditional_dependency_graph, topological_sort, splice_conds
using MarkovCats.ThMarkovCategoryWithConditionals
using MarkovCats.FreeMarkovCategory
using Catlab.WiringDiagrams.DirectedWiringDiagrams
using MarkovCats:evaluate_markov_expr

ex = :(begin
            pbar₁( x₁ )       = ∑(x₀)( f₁(x₁|x₀) * p₀(x₀) )
            joint₁( x₁ , y₁ ) = g₁(y₁|x₁) * pbar₁( x₁ )
            bayes₁( x₁ | y₁ ) = joint₁(x₁, y₁) / ∑(x₁)( joint₁(x₁, y₁) )
            p₁( x₁ )          = ∑(y₁)( bayes₁(x₁ | y₁) * meas₁(y₁) )

            pbar₂( x₂ )       = ∑(x₁)( f₂(x₂|x₁) * p₁(x₁) )
            joint₂( x₂ , y₂ ) = g₂(y₂|x₂) * pbar₂( x₂ )
            bayes₂( x₂ | y₂ ) = joint₂(x₂, y₂) / ∑(x₂)( joint₂(x₂, y₂) )
            p₂( x₂ )          = ∑(y₂)( bayes₂(x₂ | y₂) * meas₂(y₂) )
       end)

markov_env = ex |> parse_expr |> MarkovEnv{WiringDiagram} |> to_homexpr_env |> splice_conds

p0 = 𝓝([1, 0], [1 0; 0 1])
f  = GaussianKernel([0 -1; 1 0], [0, 0], [0.1 0; 0 0.1])
g  = GaussianKernel(Matrix{Float64}([1 0]), Vector{Float64}([0]), [0.2;;])
meas1 = 𝓝([0.1], [0;;])
meas2 = 𝓝([-1.2], [0;;])

hom_generators = Dict(:p₀ => p0,
                      :f₁ => f,
                      :g₁ => g,
                      :f₂ => f,
                      :g₂ => g,
                      :meas₁ => meas1,
                      :meas₂ => meas2)

ob_generators = Dict( :x₀ => GaussStateSpace(2),
                      :x₁ => GaussStateSpace(2),
                      :y₁ => GaussStateSpace(1),
                      :x₂ => GaussStateSpace(2),
                      :y₂ => GaussStateSpace(1))

for (name, entry) in markov_env.dict
    result = evaluate_markov_expr(GaussStateSpace,
                                  GaussianKernel,
                                  entry.morphism,
                                  hom_generators,
                                  ob_generators)
    println(name, ": ",  result)
end

# depgraph = conditional_dependency_graph(markov_env)
# sort = topological_sort(depgraph)

# p1exp = markov_env[:p₁].morphism
# condname = p1exp.args[2].args[1]
# cond_exp = wrap_cond(markov_env[condname])

# p1exp
# markov_env[condname].innards
# substitute_cond(p1exp, cond_exp, condname)
