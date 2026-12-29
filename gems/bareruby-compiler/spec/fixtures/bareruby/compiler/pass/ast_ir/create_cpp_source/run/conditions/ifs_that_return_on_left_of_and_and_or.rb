class BasicObject
end
class Object < BasicObject
end
def flag(b) = b
def both(c, d) = flag((c ? (return true) : d) && d)
def either(c, d)
  x = (c ? (return false) : d) || d
  x
end
def drop(c, d)
  (c ? (return 1) : d) && flag(d)
  2
end
both(true, false)
either(true, false)
drop(true, false)
