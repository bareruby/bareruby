class BasicObject
end
class Object < BasicObject
end
def helper(n) = n
def twice
  helper(3)
  yield 1
  yield 2
end
def last = yield
def run(n)
  twice { |m| helper(m) }
  x = last { helper(n); 4 }
  return last { x }
end
def inner(c) = last { c }
run(5)
inner(true)
twice { |m| helper(m) }
