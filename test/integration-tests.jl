using LinearAlgebra
@testset "Gaussian Chapman-Kolmogorov Integration Test" begin

    expr_block = :(begin
                       py(y) = Σ(x)( f(y|x) * px(x) )
                       pz(z) = Σ(y)( g(z|y) * py(y) )
                   end)

    px_concrete = 𝓝([1, 2], [1 1; 1 2])
    f_concrete  = GaussianKernel([2 0; 0 2], [2, 3], [4 5; 5 6])
    g_concrete  = GaussianKernel([1 2; 3 4], [2, 3], [2 0; 0 2])

    hom_generators = Dict(:px => px_concrete, :f => f_concrete, :g => g_concrete)
    ob_generators = Dict(:x => ℝ(2), :y => ℝ(2), :z => ℝ(2))
    result = run_markov_program(GaussStateSpace,
                                GaussianKernel,
                                expr_block,
                                hom_generators,
                                ob_generators)

    expected_result = Dict(:pz => GaussianKernel(Matrix{Float64}(undef, 2, 0), [20.0, 43.0], [102.0 226.0; 226.0 514.0]),
                           :py => GaussianKernel(Matrix{Float64}(undef, 2, 0), [4.0, 7.0], [8.0 9.0; 9.0 14.0]))

    r = result[:pz]
    e = expected_result[:pz]
    @test r.map == e.map
    @test r.mean == e.mean
    @test r.covariance == e.covariance

end

@testset "Kalman Filter Integration Test" begin
    ex = :(begin
                prior₁( x₁ )      = ∑(x₀)( f₁(x₁|x₀) * posterior₀(x₀) )
                joint₁( x₁ , y₁ ) = g₁(y₁|x₁) * prior₁( x₁ )
                bayes₁( x₁ | y₁ ) = joint₁(x₁, y₁) / ∑(x₁)( joint₁(x₁, y₁) )
                posterior₁( x₁ )  = ∑(y₁)( bayes₁(x₁ | y₁) * meas₁(y₁) )
           end)

    xhat₀ = [1, 0]
    P = [1 0; 0 1]

    F = [0 -1; 1 0]
    Q = [0.1 0; 0 0.1]

    H = Matrix{Float64}([1 0])
    R = [0.2;;]

    z₁ = 0.1
    z₂ = -1.2

    # Classic KF code
    xhat_prior = F*xhat₀
    P_prior = F*P*F' + Q

    ytilde₁ = [z₁] - H*xhat_prior
    S₁ = H*P_prior*H' + R
    K₁ = P_prior*H'*pinv(S₁)
    
    xhat_posterior = xhat_prior + K₁*ytilde₁
    P_posterior = (I - K₁*H)*P_prior


    initial_estimate = 𝓝(xhat₀, P)
    f  = GaussianKernel(F, [0, 0], Q)
    g  = GaussianKernel(H, Vector{Float64}([0]), R)

    meas1 = state(z₁)
    meas2 = state(z₂)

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

    xhat_posterior_dsl = results[:posterior₁].mean
    P_posterior_dsl = results[:posterior₁].covariance

    @test xhat_posterior_dsl ≈ xhat_posterior
    @test P_posterior_dsl ≈ P_posterior
end
