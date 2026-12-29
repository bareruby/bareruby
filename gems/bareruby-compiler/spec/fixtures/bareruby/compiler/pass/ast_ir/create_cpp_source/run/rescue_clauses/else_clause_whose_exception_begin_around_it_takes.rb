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
def fail_with(a)
  Primitive.raise_exception(Boom) if a
  2
end
def outer
  begin
    fail_with(false)
  rescue Boom
    8
  else
    show(1)
    fail_with(true)
  end
rescue Boom
  9
end
show(outer)
