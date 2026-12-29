class BasicObject
end
class Object < BasicObject
end
def y3 = yield(1)
c = y3 { |x, k:| x }
def y4 = yield(1, j: 2)
d = y4 { |x, k: 1| x }
def y5 = yield(1, k: 2)
e = y5 { |x| x }
