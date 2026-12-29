class BasicObject
  def initialize; end
end
class Object < BasicObject
  Primitive.builtin_def :proc, returns: Proc, parameters: {}
end
class Proc
  def call(...) = Primitive.proc_call(...)
end
class Exception
end
class StandardError < Exception
end
class Bar < StandardError
end
class Baz < StandardError
end
class ArgumentError < StandardError
end
class LocalJumpError < StandardError
end
c = true
f = c ? ->(a, k: 1) { Primitive.raise_exception(Bar) } : ->(a, k:) { Primitive.raise_exception(Baz) }
begin
  f.call(1)
rescue => e
  e; nil
end
def y = yield(1)
g = c ? proc { |a| a } : nil
begin
  y(&g)
rescue => e
  e; nil
end
begin
  proc(&g)
rescue => e
  e; nil
end
