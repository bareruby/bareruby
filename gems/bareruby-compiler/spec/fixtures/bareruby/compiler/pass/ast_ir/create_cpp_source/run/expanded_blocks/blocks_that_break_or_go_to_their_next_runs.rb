class BasicObject
end
class Object < BasicObject
end
def flag(b) = b
def last = yield
def twice
  yield 1
  yield 2
end
def forever
  while true
    yield
  end
end
def skip(c)
  twice { |n| next flag(c) if c; flag(false) }
  x = last { next 3 if c; 4 }
  x
end
def stop(c)
  forever { flag(c) ? break : (c = true) }
  y = forever { break 7 if c; c = flag(true) }
  y
end
def direct(c)
  forever { break 1 if c; c = true }
end
def leave(c)
  forever { return 2 if c; c = true }
  3
end
def ended(c)
  last { next if c; flag(c); nil }
end
skip(true)
stop(false)
direct(false)
leave(false)
ended(true)
