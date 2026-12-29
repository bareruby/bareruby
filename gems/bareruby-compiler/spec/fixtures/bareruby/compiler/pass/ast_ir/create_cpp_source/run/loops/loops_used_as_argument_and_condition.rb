class BasicObject
end
class Object < BasicObject
end
def take(n) = n
def pass(c) = take(while c do break 4 end)
def test(c)
  if (while c do break true end) then 1 else 2 end
end
def both(c) = (while c do break 1 end) && 3
def nested(c)
  x = y = until c do break 6 end
  take(x)
  y
end
def alone(c) = take(until c do c = true end)
def skipped(c)
  (while c do c = false end) && take(1)
  c
end
def stopped(c)
  while true
    (break if c) && take(2)
    c = true
  end
  c
end
pass(true)
test(true)
both(true)
nested(false)
alone(false)
skipped(true)
stopped(false)
