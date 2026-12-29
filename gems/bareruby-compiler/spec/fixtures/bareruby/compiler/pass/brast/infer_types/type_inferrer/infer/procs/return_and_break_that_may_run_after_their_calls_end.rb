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
class LocalJumpError < StandardError
end
def keep(&b) = b
def each1 = yield
def f = proc { return nil }
begin
  f.call
rescue LocalJumpError => e
  e; nil
end
begin
  keep { break nil }.call
rescue LocalJumpError => e
  e; nil
end
begin
  each1 { break nil }
  -> { return nil }.call
rescue LocalJumpError => e
  e; nil
end
