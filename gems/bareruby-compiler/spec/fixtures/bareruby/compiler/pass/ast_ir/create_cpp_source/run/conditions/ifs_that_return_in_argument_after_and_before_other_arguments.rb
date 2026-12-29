class BasicObject
end
class Object < BasicObject
end
def pick(a, b, d) = b
def take(n) = n
def first(c, a) = pick(a, c ? (return 1.5) : 2.5, a)
def only(c) = take(c ? (return 1) : 2)
first(true, 1)
only(true)
