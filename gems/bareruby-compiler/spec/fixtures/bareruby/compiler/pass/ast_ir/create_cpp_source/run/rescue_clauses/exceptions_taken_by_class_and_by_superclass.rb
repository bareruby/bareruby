class BasicObject
  def initialize = nil
end
class Object < BasicObject
  Primitive.native_def :show, function: :show, returns: nil, parameters: { value: Int }
end
class Exception
end
class StandardError < Exception
end
class Boom < StandardError
  def initialize
    @code = 4
  end
  def code = @code || 0
end
class Stop < StandardError
end
def risky(a, b)
  Primitive.raise_exception(Boom) if a
  Primitive.raise_exception(Stop) if b
  3
end
def kind(a, b)
  risky(a, b)
rescue Stop
  5
rescue StandardError => e
  e.code
end
show(kind(false, false))
show(kind(true, false))
show(kind(false, true))
