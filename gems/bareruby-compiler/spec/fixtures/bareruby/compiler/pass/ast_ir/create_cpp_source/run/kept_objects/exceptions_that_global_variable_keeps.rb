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
class ArgumentError < StandardError
  attr_reader :code
  def initialize(message = nil)
    @code = 5
    $failed = self
  end
end
class KeepError < StandardError
  attr_reader :code
  def initialize
    @code = 3 unless $kept
    $kept = self
  end
end
class NilClass
  def next(step) = step
end
class Integer
  Primitive.native_def :+, function: :plus, returns: Int, parameters: { self: Int, other: Int }
  Primitive.native_def :<, function: :less, returns: Bool, parameters: { self: Int, other: Int }
  def next = self + 1
end
def maybe(flag) = flag ? 3 : nil
def handle
  Primitive.raise_exception(KeepError)
rescue KeepError
  0
end
def count(flag)
  show(maybe(flag).next)
rescue ArgumentError
  0
end
i = 0
while i < 3
  handle
  kept = $kept
  show(kept ? kept.code || 0 : 1)
  i += 1
end
count(true)
count(false)
handle
failed = $failed
show(failed.code || 0) if failed
