class BasicObject
end
class Object < BasicObject
end
def y1 = yield(1, k: 2.5)
a = y1 { |x, k:| k }
def y2 = yield(1)
b = y2 { |x, k: 2| k }
