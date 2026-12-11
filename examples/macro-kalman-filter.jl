using Pkg
Pkg.activate(joinpath(@__DIR__, ".."))

using MarkovCats

f_val = GaussianKernel([0 -1; 1 0], [0, 0], [0.1 0; 0 0.1])
g_val = GaussianKernel(Matrix{Float64}([1 0]), Vector{Float64}([0]), [0.2;;])
initial_est = 𝓝([1, 0], [1 0; 0 1])

m1 = state(0.1)
m2 = state(-1.2)

results = @markov begin
    @vars x₀::ℝ(2)  x₁::ℝ(2)  y₁::ℝ(1)  x₂::ℝ(2)  y₂::ℝ(1)

    @kernel f₁(x₁|x₀) = f_val
    @kernel f₂(x₂|x₁) = f_val
    @kernel posterior₀(x₀) = initial_est
    @kernel g₁(y₁|x₁) = g_val
    @kernel g₂(y₂|x₂) = g_val
    @kernel meas₁(y₁) = m1
    @kernel meas₂(y₂) = m2

    prior₁(x₁)      = ∑(x₀)( f₁(x₁|x₀) * posterior₀(x₀) )
    joint₁(x₁, y₁)  = g₁(y₁|x₁) * prior₁(x₁)
    bayes₁(x₁ | y₁) = joint₁(x₁, y₁) / ∑(x₁)( joint₁(x₁, y₁) )
    posterior₁(x₁)   = ∑(y₁)( bayes₁(x₁ | y₁) * meas₁(y₁) )

    prior₂(x₂)      = ∑(x₁)( f₂(x₂|x₁) * posterior₁(x₁) )
    joint₂(x₂, y₂)  = g₂(y₂|x₂) * prior₂(x₂)
    bayes₂(x₂ | y₂) = joint₂(x₂, y₂) / ∑(x₂)( joint₂(x₂, y₂) )
    posterior₂(x₂)   = ∑(y₂)( bayes₂(x₂ | y₂) * meas₂(y₂) )
end

println(results.posterior₁)
println(results.posterior₂)
