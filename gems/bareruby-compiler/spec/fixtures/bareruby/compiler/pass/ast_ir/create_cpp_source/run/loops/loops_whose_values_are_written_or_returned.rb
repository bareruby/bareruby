class BasicObject
end
class Object < BasicObject
end
def flag(b) = b
def assigned(c)
  x = while c
    y = x
    break 5 if flag(c)
    c = false
  end
  x
end
def returned(c)
  return (until c do break true end)
end
def last(c)
  until c
    c = flag(true)
    break 2.5 if c
    break
  end
end
def ended(c)
  x = while c do c = false end
  x
end
assigned(true)
returned(false)
last(false)
ended(true)
