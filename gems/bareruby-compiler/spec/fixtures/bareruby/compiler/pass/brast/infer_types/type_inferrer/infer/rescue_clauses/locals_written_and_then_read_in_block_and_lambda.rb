class BasicObject
end
class Object < BasicObject
end
def run = yield
begin
  1
rescue
  a = 1
  run { a }
  b = 1
  -> { b }
end
