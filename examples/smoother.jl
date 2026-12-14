include("kalman-filter.jl")

println("\nSmoothing")

smootheds = Array{GaussianKernel}([posteriors[end]])

for k in reverse(1:length(zs))

    results = @markov begin
        @vars xₖ::ℝ(2) xₖ₊₁::ℝ(2)

        @kernel posterior(xₖ) = posteriors[k]
        @kernel f(xₖ₊₁ | xₖ) = dynamics_models[k]
        @kernel smoothedₖ₊₁(xₖ₊₁) = smootheds[end]

        joint(xₖ, xₖ₊₁) = posterior(xₖ) * f(xₖ₊₁ | xₖ)
        cond(xₖ | xₖ₊₁) = joint(xₖ, xₖ₊₁) / ∑(xₖ)( joint(xₖ, xₖ₊₁) )
        smoothedₖ(xₖ) = ∑(xₖ₊₁)( cond(xₖ | xₖ₊₁) * smoothedₖ₊₁(xₖ₊₁) )
    end
    push!(smootheds, results.smoothedₖ)
    println("k=$k  mean=$(results.smoothedₖ.mean)  cov=$(diag(results.smoothedₖ.covariance))")
end
