using Revise

using Ark
import BeforeIT as Bit
using Mooncake, DifferentiationInterface

model = Bit.Model(Bit.AUSTRIA2010Q1)

# Every number in the components plus the resources in `Bit._DIFF_RESOURCES`.
# `start` is a snapshot of `model`, so stepping `model` later doesn't affect `re`.
start = deepcopy(model)
v = Bit.model_to_array(start)
re = x -> Bit.array_to_model(x, start)

p, ic = Bit.get_params_and_initial_conditions(Bit.ITALY_CALIBRATION, DateTime(2010, 03, 31); scale = 1.0e-6)
model = Bit.Model(p, ic)

function step_and_reduce(v, re)
    m = re(v)
    Bit.step!(m)
    _, r = Bit.single(Ark.Query(m.world, (Bit.NominalInterestRate,); with = (Bit.CentralBank,)))
    return r.rate
end

backend = AutoMooncake()
@time prep = prepare_gradient(x -> step_and_reduce(x, re), backend, v)
@time val, grad = value_and_gradient(x -> step_and_reduce(x, re), prep, backend, v)

# 371.307439 seconds (441.74 M allocations: 26.085 GiB, 30.29% gc time, 30.25% compilation time: <1% of which was recompilation)
