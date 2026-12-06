using Pkg
Pkg.activate(joinpath(@__DIR__, ".."))

using MarkovCats
using Symbolics

# TODO: Convert these concrete computations to symbolic linear algebra.
# May require a rewrite of some constructors in gauss.jl

ex = :(begin
            prior₁( x₁ )      = ∑(x₀)( f₁(x₁|x₀) * posterior₀(x₀) )
            joint₁( x₁ , y₁ ) = g₁(y₁|x₁) * prior₁( x₁ )
            bayes₁( x₁ | y₁ ) = joint₁(x₁, y₁) / ∑(x₁)( joint₁(x₁, y₁) )
            posterior₁( x₁ )  = ∑(y₁)( bayes₁(x₁ | y₁) * meas₁(y₁) )

            prior₂( x₂ )      = ∑(x₁)( f₂(x₂|x₁) * posterior₁(x₁) )
            joint₂( x₂ , y₂ ) = g₂(y₂|x₂) * prior₂( x₂ )
            bayes₂( x₂ | y₂ ) = joint₂(x₂, y₂) / ∑(x₂)( joint₂(x₂, y₂) )
            posterior₂( x₂ )  = ∑(y₂)( bayes₂(x₂ | y₂) * meas₂(y₂) )
       end)

initial_estimate = 𝓝([1, 0], [1 0; 0 1])
f  = GaussianKernel([0 -1; 1 0], [0, 0], [0.1 0; 0 0.1])
g  = GaussianKernel(Matrix{Float64}([1 0]), Vector{Float64}([0]), [0.2;;])
meas1 = state(0.1)
meas2 = state(-1.2)

hom_generators = Dict(:posterior₀ => initial_estimate,
                      :f₁ => f,
                      :g₁ => g,
                      :f₂ => f,
                      :g₂ => g,
                      :meas₁ => meas1,
                      :meas₂ => meas2)

ob_generators = Dict(:x₀ => ℝ(2),
                     :x₁ => ℝ(2),
                     :y₁ => ℝ(1),
                     :x₂ => ℝ(2),
                     :y₂ => ℝ(1))

results = run_markov_program(GaussStateSpace,
                             GaussianKernel,
                             ex,
                             hom_generators,
                             ob_generators)
