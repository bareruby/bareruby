# frozen_string_literal: true

class Switch
  Primitive.native_def :on?, function: :on_p, returns: Bool, parameters: {}
end
