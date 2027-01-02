# frozen_string_literal: true

class Integer
  Primitive.native_def :reverse_bits, function: :reverse_bits, returns: Int, parameters: {}
end
