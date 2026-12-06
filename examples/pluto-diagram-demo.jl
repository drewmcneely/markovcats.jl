### A Pluto.jl notebook ###
# v1.1.0

using Markdown
using InteractiveUtils

# ╔═╡ 8a26f2e8-5100-44f2-89bd-ab02f937dac8
begin
	import Pkg
	Pkg.activate("..")
	using MarkovCats
end

# ╔═╡ bd4e6d45-d326-40e5-9966-cf8472f36775
f_val = GaussianKernel([0 -1; 1 0], [0,0], 0.1*[1 0; 0 1])

# ╔═╡ 18af5831-ed1c-48f0-a730-b389ffa03c63
println(f_val)

# ╔═╡ Cell order:
# ╠═8a26f2e8-5100-44f2-89bd-ab02f937dac8
# ╠═bd4e6d45-d326-40e5-9966-cf8472f36775
# ╟─18af5831-ed1c-48f0-a730-b389ffa03c63
