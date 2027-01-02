# frozen_string_literal: true

module Kernel
  Primitive.native_def :ticks_ms, function: :ticks_ms, returns: Int, parameters: {}
end
