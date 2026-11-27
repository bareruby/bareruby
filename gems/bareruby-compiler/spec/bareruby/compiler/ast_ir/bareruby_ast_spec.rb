# frozen_string_literal: true

RSpec.describe BareRuby::Compiler::ASTIR::BareRubyAST do
  let(:brast) { described_class.new }
  let(:path) { "main.rb" }
  let(:coordinates) { { start_offset: 0, end_offset: 1, start_line: 1, end_line: 1, start_column: 0, end_column: 1 } }
  let(:span) { described_class::Span.new(path:, **coordinates) }
  let(:first_program) { described_class::ProgramNode.new(span:, path: "a.rb") }
  let(:second_program) { described_class::ProgramNode.new(span:, path: "b.rb") }

  def with_children(node, **sub_code_blocks)
    sub_code_blocks.each { |name, children| children.each { node.sub_code_blocks.fetch(name).insert_before(it) } }
    node
  end

  describe "#root" do
    subject(:root) { brast.root }

    it { is_expected.to be_a(described_class::RootNode) }
    it { expect(root.span).to be_nil }
    it { expect(root.parent).to be_nil }
    it { expect(root.sub_code_blocks).to match(programs: root.programs) }
    it { expect(root.programs.parent).to equal(root) }
    it { expect(root.programs.sub_code_block_name).to eq(:programs) }

    context "when two programs are inserted before the terminal node of programs" do
      before { [first_program, second_program].each { brast.root.programs.insert_before(it) } }

      it { expect(root.programs.before).to equal(second_program) }
      it { expect(second_program.before).to equal(first_program) }
      it { expect(first_program.before).to equal(root.programs) }
    end
  end

  describe "#inspect_text" do
    subject { brast.inspect_text }

    let(:program) { with_children(described_class::ProgramNode.new(span:, path:), statements:) }
    let(:programs) { [program] }

    before { programs.each { brast.root.programs.insert_before(it) } }

    let(:source_header) { <<~TEXT.chomp }
      root
        programs
          program path="main.rb" @1
            statements
    TEXT

    context "without programs" do
      let(:programs) { [] }

      let(:expected_text) { <<~TEXT }
        root
      TEXT

      it { is_expected.to eq(expected_text) }
    end

    context "with two programs without statements" do
      let(:programs) { [first_program, second_program] }

      let(:expected_text) { <<~TEXT }
        root
          programs
            program path="a.rb" @1
            program path="b.rb" @1
      TEXT

      it { is_expected.to eq(expected_text) }
    end

    context "with nodes that start on line 2 and end on line 3" do
      let(:span) { super().with(start_line: 2, end_line: 3) }
      let(:statements) { [described_class::StatementsNode.new(span:)] }

      let(:expected_text) { <<~TEXT }
        root
          programs
            program path="main.rb" @2
              statements
                statements @2
      TEXT

      it { is_expected.to eq(expected_text) }
    end

    context "with statements in statements" do
      let(:inner_statements) { described_class::StatementsNode.new(span:) }
      let(:statements) { [with_children(described_class::StatementsNode.new(span:), body: [inner_statements])] }

      let(:expected_text) { <<~TEXT }
        #{source_header}
                statements @1
                  body
                    statements @1
      TEXT

      it { is_expected.to eq(expected_text) }
    end
  end
end
