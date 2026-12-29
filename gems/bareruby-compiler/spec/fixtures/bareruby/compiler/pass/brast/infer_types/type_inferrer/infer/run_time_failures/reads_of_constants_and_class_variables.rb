class BasicObject
  def initialize = nil
end
class Object < BasicObject
end
class Exception
end
class StandardError < Exception
end
class NameError < StandardError
end
class RuntimeError < StandardError
end
X = 1
class A
  @@v = 1
  def self.read = @@v
end
class B < A
  @@v = 2
  def self.read = @@v
end
begin
  X
  A
rescue => e
  e; nil
end
begin
  X &&= 2
rescue => e
  e; nil
end
begin
  A.read
rescue => e
  e; nil
end
begin
  B.read
rescue => e
  e; nil
end
begin
  Y &&= 2
rescue => e
  e; nil
end
