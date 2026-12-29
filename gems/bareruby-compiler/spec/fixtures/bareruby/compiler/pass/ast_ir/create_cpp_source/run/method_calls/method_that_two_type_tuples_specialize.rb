class BasicObject
end
class Object < BasicObject
end
def outer(a) = inner(a)
def inner(x) = x
p = outer(1)
q = outer(2.5)
