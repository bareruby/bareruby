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
def failed = Primitive.raise_exception(Boom)
e = nil
begin
  failed
rescue Boom => e
  show(e.code)
end
