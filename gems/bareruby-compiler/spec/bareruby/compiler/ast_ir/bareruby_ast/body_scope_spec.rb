# frozen_string_literal: true

RSpec.describe BareRuby::Compiler::ASTIR::BareRubyAST do
  let(:coordinates) { { start_offset: 0, end_offset: 1, start_line: 1, end_line: 1, start_column: 0, end_column: 1 } }
  let(:span) { described_class::Span.new(path: "main.rb", **coordinates) }
  let(:scope) { described_class::ScopeNode.new(span:) }

  describe "#body_scope" do
    subject { node.body_scope }

    before { node.body.insert_before(scope) }

    context "with a MethodDefinitionNode" do
      let(:names) { { name: :m, kind: :def, function: nil, namespace: nil } }
      let(:node) { described_class::MethodDefinitionNode.new(span:, **names, forwarding: false, return_variable: nil) }

      it { is_expected.to equal(scope) }
    end

    context "with a ClassNode" do
      let(:node) { described_class::ClassNode.new(span:) }

      it { is_expected.to equal(scope) }
    end

    context "with a ModuleNode" do
      let(:node) { described_class::ModuleNode.new(span:) }

      it { is_expected.to equal(scope) }
    end

    context "with a SingletonClassNode" do
      let(:node) { described_class::SingletonClassNode.new(span:) }

      it { is_expected.to equal(scope) }
    end

    context "with a BlockNode" do
      let(:node) { described_class::BlockNode.new(span:, trailing_comma: false, return_variable: nil) }

      it { is_expected.to equal(scope) }
    end

    context "with a LambdaNode" do
      let(:node) { described_class::LambdaNode.new(span:, return_variable: nil) }

      it { is_expected.to equal(scope) }
    end
  end
end
