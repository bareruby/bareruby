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
def created(a) = a ? Boom.new : nil
def chosen(a) = a ? Boom : nil
def instance(a)
  Primitive.raise_exception(created(a))
rescue Boom => e
  e.code
rescue TypeError
  7
end
def class_value(a)
  Primitive.raise_exception(chosen(a))
rescue Boom => e
  e.code
rescue TypeError
  7
end
show(instance(true))
show(instance(false))
show(class_value(true))
show(class_value(false))
