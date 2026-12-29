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
def returned(a)
  x = 1
  begin
    begin
      return x if a
      show(2)
    ensure
      x = 3
      show(x)
    end
    show(4)
  ensure
    show(5)
  end
  x
end
show(returned(true))
show(returned(false))
