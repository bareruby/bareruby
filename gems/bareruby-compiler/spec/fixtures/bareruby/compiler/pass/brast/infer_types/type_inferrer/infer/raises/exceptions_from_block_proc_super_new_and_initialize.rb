class BasicObject
  def initialize; end
end
class Object < BasicObject
end
class Class
  def new(...)
    Primitive.new_instance(...)
  end
end
class Proc
  def call(...) = Primitive.proc_call(...)
end
class Exception
end
class StandardError < Exception
end
class E1 < StandardError
end
class E2 < StandardError
end
class E3 < StandardError
end
class E4 < StandardError
end
class E5 < StandardError
  def initialize = Primitive.raise_exception(E1)
end
class Base
  def m = Primitive.raise_exception(E3)
end
class Sub < Base
  def m = super
end
class Maker
  def initialize = Primitive.raise_exception(E4)
end
def each_one = yield
def keep(&block) = block
c = true
begin
  if c
    each_one { Primitive.raise_exception(E1) }
  elsif c
    keep { Primitive.raise_exception(E2) }.call
  elsif c
    Sub.new.m
  elsif c
    Maker.new
  else
    Primitive.raise_exception(E5)
  end
rescue E1 => e
  e; nil
rescue E2 => e
  e; nil
rescue E3 => e
  e; nil
rescue E4 => e
  e; nil
rescue E5 => e
  e; nil
end
