class BasicObject
end
class Object < BasicObject
end
module M
end
$a = 6
$a = class Foo
  3
  include M
end
$b = 7
$b = module Util
  3
  extend M
end
$c = 8
$c = class << Foo
  3
  include M
end
d = if class Foo; true; extend M; end then 1 else 2 end
