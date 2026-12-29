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
class Pin
  def self.each
    yield(1)
    2
  end
end
def chosen(a) = a ? Pin : nil
def called(a)
  chosen(a).each { |value| show(value) }
rescue NoMethodError
  5
end
show(called(true))
show(called(false))
