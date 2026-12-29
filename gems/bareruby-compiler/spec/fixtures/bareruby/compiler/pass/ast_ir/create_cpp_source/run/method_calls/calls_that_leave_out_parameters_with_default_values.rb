class BasicObject
end
class Object < BasicObject
end
def id(n) = n
def area(width, height = id(width), scale:, depth: height) = depth
def middle(a, b = 5, c) = b
def last(n = nil, m = id(n)) = n
area(2, scale: 1.5)
area(2, 3, depth: 4, scale: 1.5)
middle(6, 7)
last
last(nil, 8)
last(9)
