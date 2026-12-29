class Grand
end
class Parent < Grand
end
class Child < Parent
end
class Integer
  Primitive.native_def :child, function: :child, returns: Child, parameters: {}
  Primitive.native_def :take, function: :take_parent, returns: Int, parameters: { value: Parent }
  Primitive.native_def :take, function: :take_grand, returns: Float, parameters: { value: Grand }
end
a = 1.take(1.child)
