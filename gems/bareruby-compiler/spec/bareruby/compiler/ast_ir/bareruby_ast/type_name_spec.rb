# frozen_string_literal: true

RSpec.describe BareRuby::Compiler::ASTIR::BareRubyAST::TypeName do
  describe ".nilable?" do
    subject { types.map { described_class.nilable?(it) } }

    context "with the name of a type that includes nil" do
      let(:types) { %i[Int32?] }

      it { is_expected.to match([true]) }
    end

    context "with the names of types that do not end with a question mark" do
      let(:types) { %i[Int32 nil Array[Int32?]] }

      it { is_expected.to match([false, false, false]) }
    end
  end

  describe ".non_nil" do
    subject { types.map { described_class.non_nil(it) } }

    context "with the names of types that include nil" do
      let(:types) { %i[Int32? Array[Int32?]?] }

      it { is_expected.to match(%i[Int32 Array[Int32?]]) }
    end

    context "with the names of types that do not end with a question mark" do
      let(:types) { %i[Int32 nil] }

      it { is_expected.to match(%i[Int32 nil]) }
    end
  end

  describe ".nilable" do
    subject { types.map { described_class.nilable(it) } }

    context "with the names of a type, a type that includes nil, and nil" do
      let(:types) { %i[Int32 Int32? nil] }

      it { is_expected.to match(%i[Int32? Int32? nil]) }
    end
  end

  describe ".integer?" do
    subject { types.map { described_class.integer?(it) } }

    context "with the names of the integer types" do
      let(:types) { %i[Int8 Int16 Int32 Int64 UInt8 UInt16 UInt32 UInt64] }

      it { is_expected.to match([true, true, true, true, true, true, true, true]) }
    end

    context "with the names of other types" do
      let(:types) { %i[Int32? Integer Float] }

      it { is_expected.to match([false, false, false]) }
    end
  end

  describe ".singleton?" do
    subject { types.map { described_class.singleton?(it) } }

    context "with the names of singleton classes" do
      let(:types) { %i[#<Class:Foo> #<Class:Foo>? #<Class:#<Class:Foo>>] }

      it { is_expected.to match([true, true, true]) }
    end

    context "with the name of a class" do
      let(:types) { %i[Foo] }

      it { is_expected.to match([false]) }
    end
  end

  describe ".singleton_of" do
    subject { class_names.map { described_class.singleton_of(it) } }

    context "with the names of a class, a nested class, and a singleton class" do
      let(:class_names) { %i[Foo Foo::Bar #<Class:Foo>] }

      it { is_expected.to match(%i[#<Class:Foo> #<Class:Foo::Bar> #<Class:#<Class:Foo>>]) }
    end
  end

  describe ".class_of_singleton" do
    subject { types.map { described_class.class_of_singleton(it) } }

    context "with the names of a singleton class with and without nil" do
      let(:types) { %i[#<Class:Foo> #<Class:Foo>?] }

      it { is_expected.to match(%i[Foo Foo]) }
    end

    context "with the name of the singleton class of a singleton class" do
      let(:types) { [:"#<Class:#<Class:Foo>>"] }

      it { is_expected.to match([:"#<Class:Foo>"]) }
    end

    context "with the names of a class with and without nil" do
      let(:types) { %i[Foo Foo?] }

      it { is_expected.to match(%i[Foo Foo]) }
    end
  end

  describe ".array?" do
    subject { types.map { described_class.array?(it) } }

    context "with the names of an array type with and without nil" do
      let(:types) { %i[Array[Int32] Array[Int32]?] }

      it { is_expected.to match([true, true]) }
    end

    context "with the names of other types" do
      let(:types) { [:Int32, :"#<Class:Array>", :"Range[Array[Int32], nil]"] }

      it { is_expected.to match([false, false, false]) }
    end
  end

  describe ".element" do
    subject { types.map { described_class.element(it) } }

    context "with the names of an array type, an array type that includes nil, and an array type of arrays" do
      let(:types) { [:"Array[Int32?]", :"Array[Int32?]?", :"Array[Array[Float]]"] }

      it { is_expected.to match(%i[Int32? Int32? Array[Float]]) }
    end
  end

  describe ".range?" do
    subject { types.map { described_class.range?(it) } }

    context "with the names of a range type with and without nil" do
      let(:types) { [:"Range[Int32, Float]", :"Range[Int32, Float]?"] }

      it { is_expected.to match([true, true]) }
    end

    context "with the names of other types" do
      let(:types) { [:Int32, :"#<Class:Range>", :"Array[Range[Int32, Float]]"] }

      it { is_expected.to match([false, false, false]) }
    end
  end

  describe ".ends" do
    subject { described_class.ends(type) }

    context "with the name of a range type" do
      let(:type) { :"Range[Int32, Float]" }

      it { is_expected.to match(%i[Int32 Float]) }
    end

    context "with the name of a range type that includes nil and has nil in its ends" do
      let(:type) { :"Range[Int32?, nil]?" }

      it { is_expected.to match(%i[Int32? nil]) }
    end

    context "with the name of a range type that has a comma inside the type of its right end" do
      let(:type) { :"Range[Array[Int32], Proc[(Int32, Float) -> Bool]]" }

      it { is_expected.to match([:"Array[Int32]", :"Proc[(Int32, Float) -> Bool]"]) }
    end

    context "with the name of a range type that has a comma inside the type of its left end" do
      let(:type) { :"Range[Proc[(Int32, Float) -> Bool], Int32]" }

      it { is_expected.to match([:"Proc[(Int32, Float) -> Bool]", :Int32]) }
    end
  end

  describe ".proc?" do
    subject { types.map { described_class.proc?(it) } }

    context "with the names of a Proc type, a Proc type without a signature, and a Proc type that includes nil" do
      let(:types) { [:"Proc[(Int32) -> Bool]", :"Proc[]", :"Proc[(Int32) -> Bool]?"] }

      it { is_expected.to match([true, true, true]) }
    end

    context "with the names of other types" do
      let(:types) { [:Int32, :"#<Class:Proc>", :"Array[Proc[(Int32) -> Bool]]"] }

      it { is_expected.to match([false, false, false]) }
    end
  end

  describe ".enclosing" do
    subject { types.map { described_class.enclosing(it) } }

    context "with the names of a nested class and a class at the top level" do
      let(:types) { %i[A::B::C A] }

      it { is_expected.to match([%i[A A::B], []]) }
    end
  end
end
