using LinearAlgebra
using MarkovCats

println("Kalman Filter Example 10")
println("Filtering")

# Implementation of `Example 10 - rocket altitude estimation`
# from `https://www.kalmanfilter.net/multiExamples.html`
# 
# This is a multi-dimensional example of the Kalman filter with control input.
# Setup — free-falling object tracked by radar (kalmanfilter.net example)
g_accel = -9.8
dt = 0.25

F = [1.0 dt;
     0.0 1.0]

G = [0.5 * dt^2; dt]
H = Matrix{Float64}([1.0 0.0])            # 1x2 matrix

x = [0.0, 0.0]
P = 500.0 * Matrix{Float64}(I, 2, 2)
Q = G * G' * 0.01
R = [400.0;;]               # 1x1 matrix

zs = [-32.4, -11.1, 18.0, 22.9, 19.5,
       28.5, 46.5, 68.9, 48.2, 56.1,
       90.5, 104.9, 140.9, 148.0, 187.6,
       209.2, 244.6, 276.4, 323.5, 357.3,
       357.4, 398.3, 446.7, 465.1, 529.4,
       570.4, 636.8, 693.3, 707.3, 748.5]

us = [39.72, 40.02, 39.97, 39.81, 39.75,
      39.6, 39.77, 39.83, 39.73, 39.87,
      39.81, 39.92, 39.78, 39.98, 39.76,
      39.86, 39.61, 39.86, 39.74, 39.87,
      39.63, 39.67, 39.96, 39.8, 39.89,
      39.85, 39.9, 39.81, 39.81, 39.68]

# Initial state estimate
posteriors = Array{GaussianKernel}([𝓝(x, P)])

# Dynamics kernel: xₖ₊₁ = F*xₖ + G*uₖ + noise(0, Q)
dynamics_models = (u -> GaussianKernel(F, G*u, Q)).(us)

# Measurement kernel: y = H * x + noise(0, R)
measurement_model = GaussianKernel(H, [0.0], R)

# Measurement: a delta (zero-covariance state) at the observed value
measurements = (z -> state(z)).(zs)

for k in 1:length(zs)

    results = @markov begin
        @vars xₖ::ℝ(2)  xₖ₊₁::ℝ(2)  yₖ₊₁::ℝ(1)

        @kernel f(xₖ₊₁ | xₖ) = dynamics_models[k]
        @kernel former(xₖ) = posteriors[end]
        @kernel g(yₖ₊₁|xₖ₊₁) = measurement_model
        @kernel meas(yₖ₊₁) = measurements[k]

        prior(xₖ₊₁)      = ∑(xₖ)( f(xₖ₊₁|xₖ) * former(xₖ) )
        joint(xₖ₊₁, yₖ₊₁)  = g(yₖ₊₁|xₖ₊₁) * prior(xₖ₊₁)
        bayes(xₖ₊₁ | yₖ₊₁) = joint(xₖ₊₁, yₖ₊₁) / ∑(xₖ₊₁)( joint(xₖ₊₁, yₖ₊₁) )
        posterior(xₖ₊₁)   = ∑(yₖ₊₁)( bayes(xₖ₊₁ | yₖ₊₁) * meas(yₖ₊₁) )
    end

    # Feed the posterior back as the next step's prior
    push!(posteriors, results.posterior)
    println("k=$k  mean=$(results.posterior.mean)  cov=$(diag(results.posterior.covariance))")
end
