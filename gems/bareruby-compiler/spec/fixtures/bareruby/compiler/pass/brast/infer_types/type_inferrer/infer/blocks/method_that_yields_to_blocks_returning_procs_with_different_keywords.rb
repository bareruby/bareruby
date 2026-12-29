class BasicObject
end
class Object < BasicObject
end
class Object
  Primitive.builtin_def :proc, returns: Proc, parameters: {}
end
class Proc
  def call(...) = Primitive.proc_call(...)
end
def y7 = yield
t = y7 { proc { |k: 1| k } }
u = y7 { proc { |j: 1| j } }
t.call
u.call
