class BasicObject
end
class Object < BasicObject
end
def m(a, b = 2) = a
c = m(1)
d = m(1.5, 2, 3)
e = m
f = m(1, 2, 3) { break 2 }
