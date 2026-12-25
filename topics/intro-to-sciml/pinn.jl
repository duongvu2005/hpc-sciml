# Physics-informed neural network (PINN) for an ODE.
# Solve u'(t) = f(u, t), u(0) = u0 with the trial solution g(t) = u0 + t * NN(t),
# which satisfies the initial condition for any weights. Training minimizes
# the ODE residual: mean over t of (dg/dt - f(g(t), t))^2.
# Example problem: u' = cos(2πt), u(0) = 1, exact solution u = 1 + sin(2πt) / 2π.
using Flux, Statistics, Plots

f(u, t) = cos(2f0π * t)
exact(t) = 1 + sin(2π * t) / 2π

trial(nn, u0) = t -> u0 + t * nn(t)

# central difference; sqrt(eps) worked better here than the textbook cbrt(eps)
central_diff(g, t; ϵ=sqrt(eps(Float32))) = (g(t + ϵ) - g(t - ϵ)) / (2ϵ)

function residual_loss(nn, u0, ts)
    g = trial(nn, u0)
    return mean(abs2(central_diff(g, t) - f(g(t), t)) for t in ts)
end

function main()
    u0 = 1f0
    ts = 0:1f-2:1f0
    nn = Chain(x -> [x], Dense(1 => 32, tanh), Dense(32 => 1), first)

    opt = Flux.setup(Adam(0.01), nn)
    Flux.train!(m -> residual_loss(m, u0, ts), nn, Iterators.repeated((), 5000), opt)

    g = trial(nn, u0)
    t_plot = 0:1f-3:1f0
    println("max error vs exact: ", maximum(abs.(g.(t_plot) .- exact.(t_plot))))

    p = plot(t_plot, g.(t_plot); label="NN")
    plot!(p, t_plot, exact.(t_plot); label="True Solution", linestyle=:dash)
    savefig(p, joinpath(@__DIR__, "pinn.png"))
end

if abspath(PROGRAM_FILE) == @__FILE__
    main()
end
