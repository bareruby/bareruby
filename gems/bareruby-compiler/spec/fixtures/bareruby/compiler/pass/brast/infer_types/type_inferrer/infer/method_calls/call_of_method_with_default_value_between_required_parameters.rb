class BasicObject
end
class Object < BasicObject
end
def m(a, b = 1.0, c) = b
r = m(1, 2)
