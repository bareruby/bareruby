# frozen_string_literal: true

class OnboardLED
  Primitive.native_def :write, function: :write, returns: nil, parameters: { level: Bool }
end
