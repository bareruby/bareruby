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

  describe "#inspect" do
    subject { terminal_node.inspect }

    context "with a parent that has a start line" do
      let(:terminal_node) { BareRuby::Compiler::ASTIR::BareRubyAST::IfNode.new(span:).statements }

      it { is_expected.to eq("#<BareRubyAST::SubCodeBlockTerminalNode statements of IfNode line 1>") }
    end

    context "with a parent that has no start line" do
      let(:terminal_node) { BareRuby::Compiler::ASTIR::BareRubyAST::RootNode.new(span: nil).programs }

      it { is_expected.to eq("#<BareRubyAST::SubCodeBlockTerminalNode programs of RootNode>") }
    end

    context "without a parent" do
      let(:terminal_node) { described_class.new(nil, :body) }

      it { is_expected.to eq("#<BareRubyAST::SubCodeBlockTerminalNode>") }
    end
  end

  describe "#each" do
    subject(:returned) { terminal_node.each(&block) }

    let(:terminal_node) { described_class.new(parent, :body) }
    let(:first_node) { BareRuby::Compiler::ASTIR::BareRubyAST::NodeBase.new(span:) }
    let(:second_node) { BareRuby::Compiler::ASTIR::BareRubyAST::NodeBase.new(span:) }

    before { [first_node, second_node].each { terminal_node.insert_before(it) } }

    context "with a block" do
      let(:block) { :itself.to_proc }

      it { is_expected.to equal(terminal_node) }
    end

    context "without a block" do
      let(:block) { nil }

      it { is_expected.to be_an(Enumerator) }
      it { expect(returned.to_a).to match([first_node, second_node]) }
    end
  end

  describe "#map" do
    subject { terminal_node.map(&block) }

    let(:terminal_node) { described_class.new(parent, :body) }
    let(:first_node) { BareRuby::Compiler::ASTIR::BareRubyAST::NodeBase.new(span:) }
    let(:second_node) { BareRuby::Compiler::ASTIR::BareRubyAST::NodeBase.new(span:) }
    let(:nodes) { [first_node, second_node] }

    before { nodes.each { terminal_node.insert_before(it) } }

    context "with two nodes" do
      let(:block) { :itself.to_proc }

      it { is_expected.to match([first_node, second_node]) }
    end

    context "without nodes" do
      let(:nodes) { [] }
      let(:block) { :itself.to_proc }

      it { is_expected.to be_empty }
    end

    context "when the block detaches the node" do
      let(:block) { :detach.to_proc }

      it { is_expected.to match([first_node, second_node]) }
    end

    context "when the block replaces the node" do
      let(:block) { ->(node) { node.replace(BareRuby::Compiler::ASTIR::BareRubyAST::NodeBase.new(span:)) } }

      it { is_expected.to match([first_node, second_node]) }
    end
  end

  describe "#empty?" do
    subject { terminal_node.empty? }

    let(:terminal_node) { described_class.new(parent, :body) }

    before { nodes.each { terminal_node.insert_before(it) } }

    context "without nodes" do
      let(:nodes) { [] }

      it { is_expected.to be(true) }
    end

    context "with a node" do
      let(:nodes) { [BareRuby::Compiler::ASTIR::BareRubyAST::NodeBase.new(span:)] }

      it { is_expected.to be(false) }
    end
  end

  describe "#last" do
    subject { terminal_node.last }

    let(:terminal_node) { described_class.new(parent, :body) }
    let(:first_node) { BareRuby::Compiler::ASTIR::BareRubyAST::NodeBase.new(span:) }
    let(:second_node) { BareRuby::Compiler::ASTIR::BareRubyAST::NodeBase.new(span:) }

    before { nodes.each { terminal_node.insert_before(it) } }

    context "without nodes" do
      let(:nodes) { [] }

      it { is_expected.to be_nil }
    end

    context "with two nodes" do
      let(:nodes) { [first_node, second_node] }

      it { is_expected.to equal(second_node) }
    end
  end

  describe "#each_descendant" do
    subject(:returned) { terminal_node.each_descendant(&block) }

    let(:terminal_node) { described_class.new(parent, :body) }
    let(:child_terminal_node) { described_class.new(first_node, :body) }
    let(:first_node) { BareRuby::Compiler::ASTIR::BareRubyAST::NodeBase.new(span:) }
    let(:second_node) { BareRuby::Compiler::ASTIR::BareRubyAST::NodeBase.new(span:) }
    let(:child_node) { BareRuby::Compiler::ASTIR::BareRubyAST::NodeBase.new(span:) }

    before do
      first_node.sub_code_blocks[:body] = child_terminal_node
      child_terminal_node.insert_before(child_node)
      [first_node, second_node].each { terminal_node.insert_before(it) }
    end

    context "without a block" do
      let(:block) { nil }

      it { is_expected.to be_an(Enumerator) }
      it { expect(returned.to_a).to match([first_node, child_node, second_node]) }
    end

    context "with a block" do
      let(:block) { :itself.to_proc }

      it { is_expected.to equal(terminal_node) }
    end
  end
end
