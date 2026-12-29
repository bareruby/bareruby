# frozen_string_literal: true

RSpec.describe BareRuby::Compiler::ASTIR::BareRubyAST::NodeFields do
  let(:node_base) { BareRuby::Compiler::ASTIR::BareRubyAST::NodeBase }
  let(:declaring_class) { Class.new(node_base) }

  before do
    declaring_class.sub_code_blocks(:receiver, :arguments)
    declaring_class.value(:name)
    declaring_class.reference(:callee, keyword: false)
    declaring_class.reference(:target, writer: true)
    declaring_class.value(:stored, keyword: false, default: false)
  end

  describe ".kind_name" do
    subject { node_class.kind_name }

    context "with a class named with one word" do
      let(:node_class) { BareRuby::Compiler::ASTIR::BareRubyAST::IfNode }

      it { is_expected.to eq("if") }
    end

    context "with a class named with several words" do
      let(:node_class) { BareRuby::Compiler::ASTIR::BareRubyAST::LocalVariableReadNode }

      it { is_expected.to eq("local_variable_read") }
    end

    context "with the class of the nil literal" do
      let(:node_class) { BareRuby::Compiler::ASTIR::BareRubyAST::NilNode }

      it { is_expected.to eq("nil") }
    end
  end

  describe ".field_names" do
    subject { node_class.field_names }

    context "with declarations" do
      let(:node_class) { declaring_class }

      it { is_expected.to match(%i[name callee target stored]) }
    end

    context "without a declaration" do
      let(:node_class) { Class.new(node_base) }

      it { is_expected.to be_empty }
    end
  end

  describe ".reference_names" do
    subject { node_class.reference_names }

    context "with declarations" do
      let(:node_class) { declaring_class }

      it { is_expected.to match(%i[callee target]) }
    end

    context "without a declaration" do
      let(:node_class) { Class.new(node_base) }

      it { is_expected.to be_empty }
    end
  end

  describe ".keyword_names" do
    subject { node_class.keyword_names }

    context "with declarations" do
      let(:node_class) { declaring_class }

      it { is_expected.to match(%i[name target]) }
    end

    context "without a declaration" do
      let(:node_class) { Class.new(node_base) }

      it { is_expected.to be_empty }
    end
  end

  describe ".sub_code_block_names" do
    subject { node_class.sub_code_block_names }

    context "with declarations" do
      let(:node_class) { declaring_class }

      it { is_expected.to match(%i[receiver arguments]) }
    end

    context "without a declaration" do
      let(:node_class) { Class.new(node_base) }

      it { is_expected.to be_empty }
    end
  end

  describe "#references" do
    subject { node.references }

    let(:node) { declaring_class.new(span: nil, name: first_node, target:) }
    let(:first_node) { node_base.new(span: nil) }
    let(:second_node) { node_base.new(span: nil) }
    let(:third_node) { node_base.new(span: nil) }

    before { node.callee = callee }

    context "with a node in each reference" do
      let(:callee) { second_node }
      let(:target) { third_node }

      it { is_expected.to match([second_node, third_node]) }
    end

    context "with an Array of nodes in a reference" do
      let(:callee) { [first_node, second_node] }
      let(:target) { third_node }

      it { is_expected.to match([first_node, second_node, third_node]) }
    end

    context "with nil in a reference" do
      let(:callee) { nil }
      let(:target) { third_node }

      it { is_expected.to match([third_node]) }
    end
  end
end
