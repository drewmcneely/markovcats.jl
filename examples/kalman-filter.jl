using Pkg
Pkg.activate(joinpath(@__DIR__, ".."))

using MarkovCats

# The following program computes two time iterations of a classical 
# Kalman filter. As this is in early development, iteration, for-loops,
# and recursion are not supported yet, and neither is variable reassignment.
#
# Notice that the syntax for this language is that of discrete probability:
# that is, a map x → y is written as p(y|x).
# Further, the Chapman-Kolmogorov equation denotes function composition.
# Maps have their own namespace, however. Instead of writing all probabilities
# as p(y|x) and p(z|y), etc, we give each of these maps its own name.
#
# Once the program is written in discrete probability syntax, we transform each
# map into a Gaussian normal distribution or Gaussian kernel.
# This process of converting discrete-probability code into Gaussain computation
# results in the Kalman filter in the case of this code here.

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
