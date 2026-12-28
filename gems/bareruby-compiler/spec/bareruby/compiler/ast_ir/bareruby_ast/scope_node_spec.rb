# frozen_string_literal: true

RSpec.describe BareRuby::Compiler::ASTIR::BareRubyAST::ScopeNode do
  let(:ast) { BareRuby::Compiler::ASTIR::BareRubyAST }
  let(:coordinates) { { start_offset: 0, end_offset: 1, start_line: 1, end_line: 1, start_column: 0, end_column: 1 } }
  let(:span) { ast::Span.new(path: "main.rb", **coordinates) }

  describe "#self_variable" do
    subject { scope.self_variable }

    let(:scope) { described_class.new(span:) }
    let(:self_variable) { ast::VariableDefinitionNode.new(span:, name: :self) }
    let(:local_variable) { ast::VariableDefinitionNode.new(span:, name: :x) }

    before { variables.each { scope.variables.insert_before(it) } }

    context "with self before a local variable" do
      let(:variables) { [self_variable, local_variable] }

      it { is_expected.to equal(self_variable) }
    end

    context "with a local variable alone" do
      let(:variables) { [local_variable] }

      it { is_expected.to be_nil }
    end

    context "without variables" do
      let(:variables) { [] }

      it { is_expected.to be_nil }
    end
  end
end
