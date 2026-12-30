class BasicObject
end
class Object < BasicObject
  Primitive.native_def :show, function: :show, returns: nil, parameters: { value: Int }
end
class Exception
end
class StandardError < Exception
end
class ArgumentError < StandardError
  attr_reader :code
  def initialize(message = nil)
    $count = $count + 1
    @code = $count
    $kept = self unless $count == 2
  end
end
class NilClass
  def +(other, step) = other
end
class Integer
  Primitive.native_def :+, function: :plus, returns: Int, parameters: { self: Int, other: Int }
  Primitive.native_def :<, function: :less, returns: Bool, parameters: { self: Int, other: Int }
  Primitive.native_def :==, function: :same, returns: Bool, parameters: { self: Int, other: Int }
end
def maybe(flag) = flag ? 3 : nil
$count = 0
$kept = nil
i = 0
while i < 4
  begin
    show(maybe(i == 0) + 1)
  rescue ArgumentError
    kept = $kept
    show(kept ? kept.code || 0 : 0)
  end
  i += 1
end
