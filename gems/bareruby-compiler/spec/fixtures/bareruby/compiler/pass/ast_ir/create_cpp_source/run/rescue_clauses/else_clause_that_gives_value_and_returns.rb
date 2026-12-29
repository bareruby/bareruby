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
def value(a, b)
  x = begin
    risky(a, b)
  rescue Boom => e
    e.code
  rescue Stop => e
    7
  else
    6
  end
  x
end
show(value(false, false))
show(value(true, false))
show(value(false, true))
