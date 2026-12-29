class BasicObject
end
class Object < BasicObject
end
def m = (return (nil || (return 1); 2))
r = m
