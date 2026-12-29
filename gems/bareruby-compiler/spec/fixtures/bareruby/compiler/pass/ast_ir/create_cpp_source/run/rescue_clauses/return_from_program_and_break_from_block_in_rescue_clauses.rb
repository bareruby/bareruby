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
def twice
  yield
  yield
end
x = twice do
  begin
    Primitive.raise_exception(Boom)
  rescue Boom => e
    break e.code
  end
end
show(x || 0)
begin
  Primitive.raise_exception(Boom)
rescue Boom
  show(5)
  return
end
show(6)
