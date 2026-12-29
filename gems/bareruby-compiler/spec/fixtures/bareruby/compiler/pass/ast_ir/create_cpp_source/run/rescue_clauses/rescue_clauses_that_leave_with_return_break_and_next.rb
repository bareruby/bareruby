class BasicObject
  def initialize = nil
end
class Object < BasicObject
  Primitive.native_def :show, function: :show, returns: nil, parameters: { value: Int }
end
class Exception
end
class StandardError < Exception
end
class Boom < StandardError
  def initialize
    @code = 4
  end
  def code = @code || 0
end
def fail_with(a)
  Primitive.raise_exception(Boom) if a
  1
end
def returned
  begin
    fail_with(true)
  rescue Boom => e
    return e.code
  end
  2
end
def broken
  while true
    begin
      fail_with(true)
    rescue Boom => e
      break e.code
    end
  end
end
def repeated
  first = true
  while true
    begin
      fail_with(first)
    rescue Boom
      first = false
      next
    end
    break
  end
  8
end
def nested
  begin
    fail_with(true)
  rescue Boom
    begin
      fail_with(false)
      return 9
    rescue Boom
      3
    end
  end
end
show(returned)
show(broken || 0)
show(repeated)
show(nested)
