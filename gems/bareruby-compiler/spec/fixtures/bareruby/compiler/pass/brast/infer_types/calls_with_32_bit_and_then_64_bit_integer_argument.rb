class BasicObject
end
class Object < BasicObject
end

def id(x) = x
a = id(1)
b = id(3_000_000_000)
