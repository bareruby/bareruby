class BasicObject
end
class Object < BasicObject
end
def take(n) = n
def flag(b) = b
def drop(v) = nil
def pick(c) = take(case when c then return 1 else 2 end)
def deny(c) = flag(c && (return false))
def allow(c, d) = flag(c || (return d))
def skip(c) = drop(c ? (return) : nil)
pick(true)
deny(true)
allow(true, false)
skip(true)
