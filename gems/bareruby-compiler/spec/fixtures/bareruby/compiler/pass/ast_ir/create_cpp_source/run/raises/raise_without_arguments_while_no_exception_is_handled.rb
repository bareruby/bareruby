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
class RuntimeError < StandardError
end
class Boom < StandardError
end
def again = Primitive.raise_exception
def after
  begin
    Primitive.raise_exception(Boom)
  rescue Boom
    show(3)
  end
  again
end
x = begin
  after
rescue RuntimeError
  4
end
show(x)
