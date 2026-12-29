module Board
  class Led
    Primitive.native_def :on, function: :on, returns: nil, parameters: { level: Int }
    Primitive.native_def :off, function: :off, namespace: "BareRuby::Board", returns: nil, parameters: {}
    Primitive.namespace = "BareRuby::Pwm"
    Primitive.native_def :dim, function: :dim, returns: Bool?, parameters: { level: Byte, state: nil }
    def on(level) = level
  end
end
Primitive.native_def :tick, function: :tick, returns: nil, parameters: {}
tick
