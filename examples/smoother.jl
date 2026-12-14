using Pkg
Pkg.activate(joinpath(@__DIR__, ".."))

using LinearAlgebra
using MarkovCats

## Setup — free-falling object tracked by radar (kalmanfilter.net example)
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
posterior = 𝓝(x, P)

for k in 1:length(zs)
    # Control input enters as bias (mean) in the transition kernel:
    #   x_{k} = F * x_{k-1} + G * u_k    (deterministic part)
    # so the kernel is  N(F * x + G*u, Q)  which is  GaussianKernel(F, G*u, Q)
    control_bias = G * us[k]
    f_val = GaussianKernel(F, control_bias, Q)

    # Measurement kernel: y = H * x + noise(0, R)
    g_val = GaussianKernel(H, [0.0], R)

    # Measurement: a delta (zero-covariance state) at the observed value
    meas = state(zs[k])

    results = @markov begin
        @vars x₀::ℝ(2)  x₁::ℝ(2)  y₁::ℝ(1)

        @kernel f₁(x₁|x₀) = f_val
        @kernel posterior₀(x₀) = posterior
        @kernel g₁(y₁|x₁) = g_val
        @kernel meas₁(y₁) = meas

        prior₁(x₁)      = ∑(x₀)( f₁(x₁|x₀) * posterior₀(x₀) )
        joint₁(x₁, y₁)  = g₁(y₁|x₁) * prior₁(x₁)
        bayes₁(x₁ | y₁) = joint₁(x₁, y₁) / ∑(x₁)( joint₁(x₁, y₁) )
        posterior₁(x₁)   = ∑(y₁)( bayes₁(x₁ | y₁) * meas₁(y₁) )
    end

    # Feed the posterior back as the next step's prior
    global posterior = results.posterior₁
    println("k=$k  mean=$(posterior.mean)  cov=$(diag(posterior.covariance))")
end

@markov begin
    joint(xₖ, xₙ) = ibf(xₖ) * f(xₙ | xₖ)
    cond(xₖ | xₙ) = joint(xₖ, xₙ) / ∑(xₖ)( joint(xₖ, xₙ) )
    ibsₖ(xₖ) = ∑(xₙ)( cond(xₖ | xₙ) * ibsₙ(xₙ) )
end
