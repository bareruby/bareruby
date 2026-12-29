class BasicObject
end
class Object < BasicObject
end
def f
  r = ((nil || (return 1))..2)
  3
end
a = f
