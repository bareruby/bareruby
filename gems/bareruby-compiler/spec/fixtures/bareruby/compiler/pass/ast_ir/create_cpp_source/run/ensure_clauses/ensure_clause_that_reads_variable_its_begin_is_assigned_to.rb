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
  1
end
def run(a)
  x = 0
  x = begin
    fail_with(a)
  ensure
    show(x)
  end
  x
end
show(run(false))
begin
  run(true)
rescue Boom
  show(2)
end
show(3)
