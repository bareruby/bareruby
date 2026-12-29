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
class NoMethodError < StandardError
end
class TypeError < StandardError
end
class ArgumentError < StandardError
end
class Boom < StandardError
  def initialize
    @code = 4
  end
  def code = @code || 0
end
class NilClass
  def one = 1
end
def called
  nil.two(Primitive.raise_exception(Boom))
rescue Boom
  3
end
show(called)
