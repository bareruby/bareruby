class BasicObject
end
class Object < BasicObject
end
def take(n) = n
def call_on(c, a) = (c ? (return 1) : self).take(a)
call_on(true, 1)
