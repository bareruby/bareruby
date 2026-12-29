class BasicObject
end
class Object < BasicObject
end
def m(t)
  x = 1
  t && (return 0; x = nil)
  y = x
end
m(true)
