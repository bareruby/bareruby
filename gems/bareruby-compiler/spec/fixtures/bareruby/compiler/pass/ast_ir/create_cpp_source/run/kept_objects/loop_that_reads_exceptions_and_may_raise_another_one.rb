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
  attr_reader :code, :older
  def initialize(message = nil)
    @code = $kept ? 5 : 3
    @older = $kept
    $kept = self
  end
end
class NilClass
  def +(other, step) = other
end
class Integer
  Primitive.native_def :+, function: :plus, returns: Int, parameters: { self: Int, other: Int }
end
def maybe(flag) = flag ? 3 : nil
def try
  show(maybe(false) + 1)
rescue ArgumentError
  0
end
show(maybe(true) + 1)
$kept = nil
try
begin
  show(maybe(false) + 1)
rescue ArgumentError
  show(1)
end
kept = $kept
while kept
  show(kept.code || 0)
  kept = kept.older
  maybe(true) + 1
end
