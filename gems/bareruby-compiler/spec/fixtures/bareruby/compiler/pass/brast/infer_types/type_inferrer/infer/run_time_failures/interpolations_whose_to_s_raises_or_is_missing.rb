class BasicObject
  def initialize; end
end
class Object < BasicObject
end
class NilClass
  def to_s = Primitive.raise_exception(Bar)
end
class Exception
end
class StandardError < Exception
end
class Bar < StandardError
end
class NameError < StandardError
end
class NoMethodError < NameError
end
c = true
y = c ? 1 : nil
begin
  "#{y}"
rescue => e
  e; nil
end
begin
  "#{2}"
rescue => e
  e; nil
end
