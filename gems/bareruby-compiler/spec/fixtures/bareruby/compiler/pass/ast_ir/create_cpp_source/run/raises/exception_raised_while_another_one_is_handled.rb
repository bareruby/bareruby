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
end
class Stop < StandardError
end
def stop = Primitive.raise_exception(Stop)
x = begin
  begin
    Primitive.raise_exception(Boom)
  rescue Boom
    show(1)
    stop
  end
rescue Stop
  2
end
show(x)
