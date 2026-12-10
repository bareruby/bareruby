# frozen_string_literal: true

RSpec.describe BareRuby::Compiler::ASTIR::BareRubyAST::SubCodeBlockTerminalNode do
  let(:coordinates) { { start_offset: 0, end_offset: 1, start_line: 1, end_line: 1, start_column: 0, end_column: 1 } }
  let(:span) { BareRuby::Compiler::ASTIR::BareRubyAST::Span.new(path: "main.rb", **coordinates) }
  let(:parent) { BareRuby::Compiler::ASTIR::BareRubyAST::NodeBase.new(span:) }

  describe ".new" do
    subject(:terminal_node) { described_class.new(parent, :body) }

    it { expect(terminal_node.parent).to equal(parent) }
    it { expect(terminal_node.sub_code_block_name).to eq(:body) }
    it { expect(terminal_node.before).to equal(terminal_node) }
    it { expect(terminal_node.after).to equal(terminal_node) }
    it { expect(terminal_node.span).to be_nil }
    it { expect(terminal_node.sub_code_blocks).to be_empty }
    it { expect(terminal_node.reachable).to be_nil }
  end

  describe "#reachable=" do
    subject(:terminal_node) { described_class.new(parent, :body).tap { it.reachable = false } }

    it { expect(terminal_node.reachable).to be(false) }
  end

  describe "#terminal?" do
    subject { described_class.new(parent, :body).terminal? }

    it { is_expected.to be(true) }
  end
end
