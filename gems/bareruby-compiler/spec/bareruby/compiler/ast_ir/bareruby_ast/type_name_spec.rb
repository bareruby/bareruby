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
end
