class BasicObject
end
class Object < BasicObject
end
def g(b = 0) = b
def f(a, ...) = g(...)
u = f(1, 2)
v = f(1)
w = f
