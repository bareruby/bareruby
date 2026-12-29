class BasicObject
end
class Object < BasicObject
end

def g(a, b, k:) = b
def f(a, ...) = g(a, ...)
x = f(1, 2.0, k: true)
