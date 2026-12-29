class BasicObject
end
class Object < BasicObject
end

def id(x) = x
a = id(1)
b = id(1.0)
c = id(true)
