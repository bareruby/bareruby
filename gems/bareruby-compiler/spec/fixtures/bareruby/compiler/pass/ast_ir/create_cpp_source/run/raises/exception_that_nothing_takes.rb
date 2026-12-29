class BasicObject
end
class Object < BasicObject
  Primitive.native_def :show, function: :show, returns: nil, parameters: { value: Int }
end
class Exception
  def initialize = nil
end
class StandardError < Exception
end
class Boom < StandardError
end
show(1)
Primitive.raise_exception(Boom)
