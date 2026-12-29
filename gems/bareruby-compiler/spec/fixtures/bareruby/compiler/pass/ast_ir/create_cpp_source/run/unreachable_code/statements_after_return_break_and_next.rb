class BasicObject
end
class Object < BasicObject
end
def unused = 1
def pick(c)
  if c
    return 1
  else
    return 2
  end
  missing
end
def early(n)
  return n
  unused
  x = missing
end
def loops(c)
  while c
    break
    missing
  end
  until c
    c = true
    next
    missing
  end
  3
end
def choose(c)
  case
  when c then return 1
  else return 2
  end
  missing
end
pick(true)
early(4)
loops(true)
choose(true)
