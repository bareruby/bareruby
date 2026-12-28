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
end
