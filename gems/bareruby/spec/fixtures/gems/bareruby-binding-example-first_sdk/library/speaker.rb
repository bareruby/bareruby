# frozen_string_literal: true

class Speaker
  Primitive.native_def :beep, function: :beep, returns: nil, parameters: { ms: Int }
end
