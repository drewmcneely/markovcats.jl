macro markov(block)
    @assert block.head == :block "Expected a begin...end block"

    stmts = filter(x -> !(x isa LineNumberNode), block.args)

    ob_pairs = Expr[]
    hom_pairs = Expr[]
    equation_stmts = Expr[]
    model_expr = :nothing

    for stmt in stmts
        if stmt isa Expr && stmt.head == :macrocall && stmt.args[1] == Symbol("@vars")
            # @vars x0::ℝ(2) x1::ℝ(2) y1::ℝ(1)
            var_args = filter(x -> !(x isa LineNumberNode), stmt.args[2:end])
            for arg in var_args
                @assert arg isa Expr && arg.head == :(::) "@vars entries must be var::Type(dim)"
                name = arg.args[1]
                type_expr = arg.args[2]
                push!(ob_pairs, :($(QuoteNode(name)) => $(esc(type_expr))))
            end

        elseif stmt isa Expr && stmt.head == :macrocall && stmt.args[1] == Symbol("@kernel")
            # @kernel f(x1|x0) = f_val
            inner_args = filter(x -> !(x isa LineNumberNode), stmt.args[2:end])
            @assert length(inner_args) == 1 "@kernel expects a single assignment"
            assignment = inner_args[1]
            @assert assignment isa Expr && assignment.head == :(=) "@kernel expects name(sig) = value"
            kernel_call = assignment.args[1]
            kernel_name = kernel_call.args[1]
            rhs = assignment.args[2]
            push!(hom_pairs, :($(QuoteNode(kernel_name)) => $(esc(rhs))))

        elseif stmt isa Expr && stmt.head == :macrocall && stmt.args[1] == Symbol("@model")
            model_args = filter(x -> !(x isa LineNumberNode), stmt.args[2:end])
            @assert length(model_args) == 1 "@kernel expects a single assignment"
            model_expr = esc(model_args[1])

        else
            push!(equation_stmts, stmt)
        end
    end

    eq_block = Expr(:block, equation_stmts...)

    quote
        local _ob_gens = Dict($(ob_pairs...))
        local _hom_gens = Dict($(hom_pairs...))
        local _ObType = typeof(first(values(_ob_gens)))
        local _HomType = typeof(first(values(_hom_gens)))
        local _result = run_markov_program(
            _ObType, _HomType,
            $(QuoteNode(eq_block)),
            Dict{Symbol, _HomType}(k => v for (k, v) in _hom_gens),
            Dict{Symbol, _ObType}(k => v for (k, v) in _ob_gens);
            model=$(model_expr)
        )
        (; _result...)
    end
end
