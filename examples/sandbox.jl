using Pkg
Pkg.activate(joinpath(@__DIR__, ".."))

using MarkovCats
using MarkovCats:MarkovEnv
using MarkovCats:splice_conds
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

# for (name, entry) in markov_env.dict
#     result = evaluate_markov_expr(GaussStateSpace,
#                                   GaussianKernel,
#                                   entry.morphism,
#                                   hom_generators,
#                                   ob_generators)
#     println(name, ": ",  result)
# end

results = run_markov_program(GaussStateSpace,
                             GaussianKernel,
                             ex,
                             hom_generators,
                             ob_generators)
