# frozen_string_literal: true

module Kernel
  Primitive.native_def :sleep_ms, function: :sleep_ms, returns: Int, parameters: { ms: Int }
  Primitive.native_def :asleep, function: :asleep, returns: nil, parameters: { sec: Int }
  Primitive.native_def :asleep_ms, function: :asleep_ms, returns: nil, parameters: { ms: Int }
  Primitive.native_def :asleep_us, function: :asleep_us, returns: nil, parameters: { us: Int }
  Primitive.native_def :ticks_ms, function: :ticks_ms, returns: Int, parameters: {}
end
