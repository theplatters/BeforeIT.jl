module BeforeITMooncake

import BeforeIT as Bit
import Ark
import Mooncake
import Random

# Ark's world lock is a counter that, with the default THREAD_SAFE_LOCK = "true",
# is updated with `@atomic :monotonic lock._counter += 1`. On Julia 1.12 that
# lowers to an `:invoke_modify` expression that Mooncake can't handle. The lock
# only guards against structural changes while a query is running and carries
# no derivative, so treat it as a constant.
Mooncake.@zero_derivative Mooncake.MinimalCtx Tuple{typeof(Ark._lock), Ark._Lock}
Mooncake.@zero_derivative Mooncake.MinimalCtx Tuple{typeof(Ark._unlock), Ark._Lock}
Mooncake.@zero_derivative Mooncake.MinimalCtx Tuple{typeof(Ark._is_locked), Ark._Lock}

# The seller samplers (`FixedSizeWeightVector`s) carry no derivative, so neither do
# drawing a seller from one nor setting a seller's weight. Without these rules
# Mooncake records every draw of the goods markets on its tape.
Mooncake.@zero_derivative Mooncake.MinimalCtx Tuple{
    typeof(Bit.WeightVectors._rand), Random.AbstractRNG, Memory{UInt64},
}
Mooncake.@zero_derivative Mooncake.MinimalCtx Tuple{
    typeof(Bit.WeightVectors._setindex!), Memory{UInt64}, Float64, Int,
}

end
