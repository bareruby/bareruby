class BasicObject
end
class Object < BasicObject
end
def m(v = (nil || (return 1); 2)) = v
r = m
