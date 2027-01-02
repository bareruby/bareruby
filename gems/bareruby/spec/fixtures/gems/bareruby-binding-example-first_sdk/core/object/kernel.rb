# frozen_string_literal: true

module Kernel
  Primitive.native_def :sleep_ms, function: :sleep_ms, returns: Int, parameters: { ms: Int }
end
