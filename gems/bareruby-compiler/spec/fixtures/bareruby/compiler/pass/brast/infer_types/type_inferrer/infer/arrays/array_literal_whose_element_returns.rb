class BasicObject
end
class Object < BasicObject
end
def f
  r = [(nil || (return 1))]
  3
end
a = f
