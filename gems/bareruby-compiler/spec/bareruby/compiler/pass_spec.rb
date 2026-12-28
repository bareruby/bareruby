# frozen_string_literal: true

RSpec.describe BareRuby::Compiler::Pass do
  describe "::AST" do
    subject { described_class::AST }

    it { is_expected.to equal(BareRuby::Compiler::ASTIR::BareRubyAST) }
  end
end
