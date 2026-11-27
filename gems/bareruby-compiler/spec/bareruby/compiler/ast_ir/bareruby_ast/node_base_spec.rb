# frozen_string_literal: true

RSpec.describe BareRuby::Compiler::ASTIR::BareRubyAST::NodeBase do
  let(:coordinates) { { start_offset: 0, end_offset: 1, start_line: 1, end_line: 1, start_column: 0, end_column: 1 } }
  let(:span) { BareRuby::Compiler::ASTIR::BareRubyAST::Span.new(path: "main.rb", **coordinates) }

  describe ".new" do
    subject(:node) { described_class.new(span:) }

    it { expect(node.span).to equal(span) }
    it { expect(node.parent).to be_nil }
    it { expect(node.sub_code_block_name).to be_nil }
    it { expect(node.before).to be_nil }
    it { expect(node.after).to be_nil }
    it { expect(node.sub_code_blocks).to be_empty }
  end
end
