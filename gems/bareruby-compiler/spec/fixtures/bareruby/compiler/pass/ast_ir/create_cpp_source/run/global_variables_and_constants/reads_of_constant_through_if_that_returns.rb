class BasicObject
end
class Object < BasicObject
end
module Config
  RATE = 2
end
def rate(c)
  x = (c ? (return 1) : Config)::RATE
  x
end
a = rate(true)
b = rate(false)
