class BasicObject
end
class Object < BasicObject
end
class Integer
  Primitive.native_def :read, function: :read_int, returns: Int, parameters: { self: Int, size: Int }, raises: [ReadError]
  Primitive.native_def :read, function: :read_nil, returns: Int, parameters: { self: Int, size: nil }, raises: [Io::TimeoutError]
  Primitive.native_def :peek, function: :peek, returns: Int, parameters: { self: Int }
end
class Exception
end
class StandardError < Exception
end
class ReadError < StandardError
end
module Io
  class TimeoutError < StandardError
  end
end
c = true
x = c ? 2 : nil
begin
  1.peek
  1.read(x)
rescue => e
  e; nil
end
