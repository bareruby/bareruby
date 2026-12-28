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
end
