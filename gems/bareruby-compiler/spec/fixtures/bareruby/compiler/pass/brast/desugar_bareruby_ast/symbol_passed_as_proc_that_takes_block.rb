class Proc
  def call(...) = Primitive.proc_call(...)
end
class Integer
  def give = yield(self)
end
proc(&:give).call(3) { 4 }
