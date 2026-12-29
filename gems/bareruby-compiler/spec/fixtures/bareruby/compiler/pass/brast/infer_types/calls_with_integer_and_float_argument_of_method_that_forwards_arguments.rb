class BasicObject
end
class Object < BasicObject
end

def id(x) = x
def fw(...) = id(...)
a = fw(1)
b = fw(1.0)
