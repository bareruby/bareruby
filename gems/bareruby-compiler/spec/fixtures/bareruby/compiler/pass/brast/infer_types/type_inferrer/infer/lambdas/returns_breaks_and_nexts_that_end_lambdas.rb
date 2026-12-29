class BasicObject
end
class Object < BasicObject
end
class Object
  Primitive.builtin_def :lambda, returns: Proc, parameters: {}
end
class Proc
  def call(...) = Primitive.proc_call(...)
end
def once = yield
def r1 = (l = lambda { return 1.5 }; l.call; 7)
s = r1
t = -> { break 2 }.call
u = lambda { next 3 }.call
w = -> { return 2.5 }.call
v = lambda { once { return nil }; 1 }
