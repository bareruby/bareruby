class BasicObject
end
class Object < BasicObject
end
def pick(a, b) = b
def none
end
def take(n) = 1
def both(a, b) = pick(a, b)
a = 1
x = pick(a, b = 2.5)
y = pick(1, pick(2, 3.5))
z = take(none)
v = both(a, 2.5)
