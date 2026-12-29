class BasicObject
  def initialize = nil
end
class Object < BasicObject
  Primitive.native_def :show, function: :show, returns: nil, parameters: { value: Int }
end
class Class
  def new(...) = Primitive.new_instance(...)
end
class Exception
end
class StandardError < Exception
end
class Boom < StandardError
end
class Stop < StandardError
end
def raise_created(stop) = Primitive.raise_exception(stop)
x = begin
  stop = Stop.new
  begin
    Primitive.raise_exception(Boom)
  rescue Boom
    show(1)
    raise_created(stop)
  end
rescue Stop
  2
end
show(x)
