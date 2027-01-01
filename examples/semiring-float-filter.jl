using LinearAlgebra
using MarkovCats
using MarkovCats
using Catlab.Theories: compose

@enum CandyLand gumdropMountains lollipopWoods peppermintForest
@enum Weather rainy sunny snowy
R = ProbFloat
model = SemiringMonadModel{R}()

initial = RKernel{R}(Tuple{}, CandyLand,
  _ -> RDistribution(Dict(gumdropMountains => ProbFloat(1/2),
                          lollipopWoods => ProbFloat(1/4),
                          peppermintForest => ProbFloat(1/4))))

transition = RKernel{R}(CandyLand, CandyLand,
    function(x)
        x == gumdropMountains ?
        RDistribution(Dict(gumdropMountains => ProbFloat(7/10),
                           lollipopWoods    => ProbFloat(1/10),
                           peppermintForest => ProbFloat(2/10))) :
        x == lollipopWoods ?
        RDistribution(Dict(gumdropMountains => ProbFloat(0.25),
                           lollipopWoods    => ProbFloat(0.25),
                           peppermintForest => ProbFloat(0.5))) :
        RDistribution(Dict(gumdropMountains => ProbFloat(2/3),
                           lollipopWoods    => ProbFloat(0),
                           peppermintForest => ProbFloat(1/3)))
        end
    )

measurement_model = RKernel{R}(CandyLand, Weather,
    function(x)
        x == gumdropMountains ?
        RDistribution(Dict(sunny => ProbFloat(1/4),
                           snowy => ProbFloat(1/2),
                           rainy => ProbFloat(1/4))) :
        x == lollipopWoods ?
        RDistribution(Dict(sunny => ProbFloat(1/3),
                           snowy => ProbFloat(1/3),
                           rainy => ProbFloat(1/3))) :
        RDistribution(Dict(sunny => ProbFloat(1/10),
                           snowy => ProbFloat(0),
                           rainy => ProbFloat(9/10)))
        end
    )

tweets = [sunny, rainy, sunny, snowy, snowy, rainy, sunny, sunny, rainy, rainy, snowy, sunny, rainy, snowy, sunny, rainy, rainy, snowy, sunny, snowy]

measurements = [semiringstate(R, tweet) for tweet in tweets]

posteriors = [initial]

for k in 1:length(measurements)

    results = @markov begin
        @model SemiringMonadModel{R}()
        @vars xₖ::CandyLand  xₖ₊₁::CandyLand yₖ₊₁::Weather
        @kernel f(xₖ₊₁ | xₖ) = transition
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
    println(results[:posterior].kernel(()).dist)
end
