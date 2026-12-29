class BasicObject
  def initialize = nil
end
class Object < BasicObject
  Primitive.native_def :risky, function: :risky, returns: Int, raises: [Boom], parameters: { value: Int }
end
class Exception
end
class StandardError < Exception
end
class Boom < StandardError
end
a = begin
  risky(1)
rescue Boom
  2
end
