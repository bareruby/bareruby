class BasicObject
end
class Object < BasicObject
end
def pair = yield([1, 2])
def maybe = yield(([3] if false))
def two = yield([1, 2], 3)
a = pair { |p, q| q }
b = pair { |p| p }
c = pair { |p,| p }
d = pair { |p, q = 9| q }
e = pair { |p = 5| p }
f = pair { |p, k: 1| p }
g = maybe { |p, q| p }
h = two { |p, q| p }
