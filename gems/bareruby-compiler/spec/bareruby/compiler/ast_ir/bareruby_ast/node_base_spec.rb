# frozen_string_literal: true

RSpec.describe BareRuby::Compiler::ASTIR::BareRubyAST::NodeBase do
  let(:coordinates) { { start_offset: 0, end_offset: 1, start_line: 1, end_line: 1, start_column: 0, end_column: 1 } }
  let(:span) { BareRuby::Compiler::ASTIR::BareRubyAST::Span.new(path: "main.rb", **coordinates) }
  let(:parent) { described_class.new(span:) }
  let(:terminal_node) { BareRuby::Compiler::ASTIR::BareRubyAST::SubCodeBlockTerminalNode.new(parent, :body) }
  let(:first_node) { described_class.new(span:) }
  let(:second_node) { described_class.new(span:) }
  let(:third_node) { described_class.new(span:) }
  let(:new_node) { described_class.new(span:) }

  before { parent.sub_code_blocks[:body] = terminal_node }

  def chain_by_after(terminal_node)
    nodes = []
    node = terminal_node.after
    until node.equal?(terminal_node)
      nodes << node
      node = node.after
    end
    nodes
  end

  def chain_by_before(terminal_node)
    nodes = []
    node = terminal_node.before
    until node.equal?(terminal_node)
      nodes.unshift(node)
      node = node.before
    end
    nodes
  end

  describe ".new" do
    subject(:node) { described_class.new(span:) }

    it { expect(node.span).to equal(span) }
    it { expect(node.parent).to be_nil }
    it { expect(node.sub_code_block_name).to be_nil }
    it { expect(node.before).to be_nil }
    it { expect(node.after).to be_nil }
    it { expect(node.sub_code_blocks).to be_empty }
  end

  describe "#terminal?" do
    subject { new_node.terminal? }

    it { is_expected.to be(false) }
  end

  describe "#insert_after" do
    context "when the receiver is the terminal node of an empty sub code block" do
      before { terminal_node.insert_after(new_node) }

      it { expect(chain_by_after(terminal_node)).to match([new_node]) }
      it { expect(chain_by_before(terminal_node)).to match([new_node]) }
      it { expect(new_node.parent).to equal(parent) }
      it { expect(new_node.sub_code_block_name).to eq(:body) }
      it { expect(parent.sub_code_blocks).to match(body: terminal_node) }
    end

    context "when the receiver is the terminal node of a sub code block with a node" do
      before do
        terminal_node.insert_after(first_node)
        terminal_node.insert_after(new_node)
      end

      it { expect(chain_by_after(terminal_node)).to match([new_node, first_node]) }
      it { expect(chain_by_before(terminal_node)).to match([new_node, first_node]) }
      it { expect(parent.sub_code_blocks).to match(body: terminal_node) }
    end

    context "when the receiver is a node followed by another node" do
      before do
        terminal_node.insert_before(first_node)
        terminal_node.insert_before(second_node)
        first_node.insert_after(new_node)
      end

      it { expect(chain_by_after(terminal_node)).to match([first_node, new_node, second_node]) }
      it { expect(chain_by_before(terminal_node)).to match([first_node, new_node, second_node]) }
      it { expect(new_node.parent).to equal(parent) }
      it { expect(new_node.sub_code_block_name).to eq(:body) }
    end
  end

  describe "#insert_before" do
    context "when the receiver is the terminal node of an empty sub code block" do
      before { terminal_node.insert_before(new_node) }

      it { expect(chain_by_after(terminal_node)).to match([new_node]) }
      it { expect(chain_by_before(terminal_node)).to match([new_node]) }
      it { expect(new_node.parent).to equal(parent) }
      it { expect(new_node.sub_code_block_name).to eq(:body) }
      it { expect(parent.sub_code_blocks).to match(body: terminal_node) }
    end

    context "when the receiver is the terminal node of a sub code block with a node" do
      before do
        terminal_node.insert_before(first_node)
        terminal_node.insert_before(new_node)
      end

      it { expect(chain_by_after(terminal_node)).to match([first_node, new_node]) }
      it { expect(chain_by_before(terminal_node)).to match([first_node, new_node]) }
      it { expect(parent.sub_code_blocks).to match(body: terminal_node) }
    end

    context "when the receiver is a node preceded by another node" do
      before do
        terminal_node.insert_before(first_node)
        terminal_node.insert_before(second_node)
        second_node.insert_before(new_node)
      end

      it { expect(chain_by_after(terminal_node)).to match([first_node, new_node, second_node]) }
      it { expect(chain_by_before(terminal_node)).to match([first_node, new_node, second_node]) }
      it { expect(new_node.parent).to equal(parent) }
      it { expect(new_node.sub_code_block_name).to eq(:body) }
    end
  end

  describe "#detach" do
    subject { second_node.detach }

    before { [first_node, second_node, third_node].each { terminal_node.insert_before(it) } }

    it { is_expected.to equal(second_node) }

    context "when the middle node of three is detached" do
      before { second_node.detach }

      it { expect(chain_by_after(terminal_node)).to match([first_node, third_node]) }
      it { expect(chain_by_before(terminal_node)).to match([first_node, third_node]) }
      it { expect(second_node.parent).to be_nil }
      it { expect(second_node.sub_code_block_name).to be_nil }
      it { expect(second_node.before).to be_nil }
      it { expect(second_node.after).to be_nil }
    end

    context "when the detached node is inserted into another sub code block" do
      let(:other_parent) { described_class.new(span:) }
      let(:other_terminal_node) { BareRuby::Compiler::ASTIR::BareRubyAST::SubCodeBlockTerminalNode.new(other_parent, :value) }

      before { other_terminal_node.insert_before(second_node.detach) }

      it { expect(chain_by_after(other_terminal_node)).to match([second_node]) }
      it { expect(chain_by_before(other_terminal_node)).to match([second_node]) }
      it { expect(second_node.parent).to equal(other_parent) }
      it { expect(second_node.sub_code_block_name).to eq(:value) }
    end
  end

  describe "#delete" do
    subject { second_node.delete }

    before { [first_node, second_node, third_node].each { terminal_node.insert_before(it) } }

    it { is_expected.to be_nil }

    context "when the middle node of three is deleted" do
      before { second_node.delete }

      it { expect(chain_by_after(terminal_node)).to match([first_node, third_node]) }
      it { expect(chain_by_before(terminal_node)).to match([first_node, third_node]) }
      it { expect(second_node.parent).to be_nil }
      it { expect(second_node.sub_code_block_name).to be_nil }
      it { expect(second_node.before).to be_nil }
      it { expect(second_node.after).to be_nil }
    end
  end

  describe "#replace" do
    before do
      [first_node, second_node, third_node].each { terminal_node.insert_before(it) }
      second_node.replace(new_node)
    end

    it { expect(chain_by_after(terminal_node)).to match([first_node, new_node, third_node]) }
    it { expect(chain_by_before(terminal_node)).to match([first_node, new_node, third_node]) }
    it { expect(new_node.parent).to equal(parent) }
    it { expect(new_node.sub_code_block_name).to eq(:body) }
    it { expect(second_node.parent).to be_nil }
    it { expect(second_node.sub_code_block_name).to be_nil }
    it { expect(second_node.before).to be_nil }
    it { expect(second_node.after).to be_nil }
  end
end
