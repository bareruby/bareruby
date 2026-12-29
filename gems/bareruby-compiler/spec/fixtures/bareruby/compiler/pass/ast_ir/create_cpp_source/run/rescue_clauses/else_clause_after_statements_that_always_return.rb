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
def failed(a)
  Primitive.raise_exception(Boom) if a
  3
end
def tried(a)
  begin
    return failed(a)
  rescue Boom
    4
  else
    show(5)
  end
end
show(tried(false))
show(tried(true))
