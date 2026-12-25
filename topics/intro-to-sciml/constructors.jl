using Flux

# dense layer
struct MyDense{F, M<:AbstractMatrix, B}
    weight::M
    bias::B
    σ::F
    
    # inner constructor
    function MyDense(weight::M, bias=true, σ::F=identity) where {M<:AbstractMatrix, F}
        bias = Flux.create_bias(weight, bias, size(weight, 1))
        return new{F, M, typeof(bias)}(weight, bias, σ) 
    end
end

# outer constructor
function MyDense((in, out)::Pair{<:Integer, <:Integer}, σ=identity; init=Flux.glorot_uniform, bias=true)
    return MyDense(init(out, in), bias, σ)
end

Flux.@layer MyDense

# define call method for type MyDense
(a::MyDense)(x) = a.σ.(a.weight * x .+ a.bias)

# chain them together
struct MyChain{T<:Tuple}
    layers::T
end

# collect the layers into a Tuple
MyChain(layers...) = MyChain(layers)

Flux.@layer MyChain

# apply the layers in order
applychain(::Tuple{}, x) = x
applychain(layers::Tuple, x) = applychain(Base.tail(layers), first(layers)(x))

(c::MyChain)(x) = applychain(c.layers, x)

# note that writing
```
for i in 1:length(c.layers)
    x = c.layers[i](x)
end
```
# would be slow because i is not known at compile time (and hence the type of 
# layers[i] is not known at compile time)
