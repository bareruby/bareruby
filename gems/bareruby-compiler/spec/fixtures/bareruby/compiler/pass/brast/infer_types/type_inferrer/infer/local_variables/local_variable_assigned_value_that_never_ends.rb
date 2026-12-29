class BasicObject
end
class Object < BasicObject
end
def m
  y = (nil || (return 1); 2)
  z = y
end
r = m
