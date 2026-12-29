class BasicObject
end
class Object < BasicObject
end
def id(n) = n
def early(c, n = (return 7 if c; 3)) = n
def nested(c, n: id(c ? (return 8) : 4)) = n
early(true)
early(true, 1)
nested(false)
