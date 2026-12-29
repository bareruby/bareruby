class BasicObject
end
class Object < BasicObject
end
def y6 = yield(1, k: 2)
q = y6 { |x, k: 1| k }
r = y6 { |x| 1 }
s = y6 { |x, j: 1| 1 }
