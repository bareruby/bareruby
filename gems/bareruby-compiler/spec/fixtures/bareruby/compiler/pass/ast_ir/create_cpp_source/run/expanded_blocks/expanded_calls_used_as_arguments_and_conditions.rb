class BasicObject
end
class Object < BasicObject
end
def flag(b) = b
def last = yield
def pair(a, b) = b
def group(c) = pair((flag(c); 1), 2)
def passed(c) = pair(1, last { flag(c); 8 })
def tested(c) = last { c } ? 1 : 2
def held(c) = pair(c, last { next 6 if c; 9 })
def left(c) = last { next false if c; true } && c
def looped(c) = pair(c, last { c = false while c; 5 })
def empty(c) = pair(c, last { flag(c); nil })
group(true)
passed(true)
tested(false)
held(true)
left(true)
looped(true)
empty(true)
