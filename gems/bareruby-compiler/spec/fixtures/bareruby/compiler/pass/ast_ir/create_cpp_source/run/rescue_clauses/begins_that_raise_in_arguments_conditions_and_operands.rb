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
def pair(a, b)
  show(a)
  show(b)
end
pair(fail_with(false), begin
  fail_with(true)
rescue Boom => e
  e.code
end)
if (begin; fail_with(true); false; rescue Boom; true; end)
  show(5)
end
y = nil
y ||= begin
  fail_with(true)
rescue Boom
  6
end
show(y || 0)
show((begin; fail_with(true); rescue Boom; 4; end) || 5)
