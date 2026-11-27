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

    let(:one) { described_class::IntegerNode.new(span:, value: 1) }
    let(:two) { described_class::IntegerNode.new(span:, value: 2) }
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

    context "with a nil literal" do
      let(:statements) { [described_class::NilNode.new(span:)] }

      let(:expected_text) { <<~TEXT }
        #{source_header}
                nil @1
      TEXT

      it { is_expected.to eq(expected_text) }
    end

    context "with a true literal" do
      let(:statements) { [described_class::TrueNode.new(span:)] }

      let(:expected_text) { <<~TEXT }
        #{source_header}
                true @1
      TEXT

      it { is_expected.to eq(expected_text) }
    end

    context "with a false literal" do
      let(:statements) { [described_class::FalseNode.new(span:)] }

      let(:expected_text) { <<~TEXT }
        #{source_header}
                false @1
      TEXT

      it { is_expected.to eq(expected_text) }
    end

    context "with an integer literal" do
      let(:statements) { [one] }

      let(:expected_text) { <<~TEXT }
        #{source_header}
                integer value=1 @1
      TEXT

      it { is_expected.to eq(expected_text) }
    end

    context "with a float literal" do
      let(:statements) { [described_class::FloatNode.new(span:, value: "1.5")] }

      let(:expected_text) { <<~TEXT }
        #{source_header}
                float value="1.5" @1
      TEXT

      it { is_expected.to eq(expected_text) }
    end

    context "with a string literal" do
      let(:statements) { [described_class::StringNode.new(span:, value: "a".b.freeze)] }

      let(:expected_text) { <<~TEXT }
        #{source_header}
                string value="a" @1
      TEXT

      it { is_expected.to eq(expected_text) }
    end

    context "with a symbol literal" do
      let(:statements) { [described_class::SymbolNode.new(span:, value: :a)] }

      let(:expected_text) { <<~TEXT }
        #{source_header}
                symbol value=a @1
      TEXT

      it { is_expected.to eq(expected_text) }
    end

    context "with an interpolated string" do
      let(:text) { described_class::StringNode.new(span:, value: "a".b.freeze) }
      let(:statements) { [with_children(described_class::InterpolatedStringNode.new(span:), parts: [text, one])] }

      let(:expected_text) { <<~TEXT }
        #{source_header}
                interpolated_string @1
                  parts
                    string value="a" @1
                    integer value=1 @1
      TEXT

      it { is_expected.to eq(expected_text) }
    end

    context "with an array literal" do
      let(:statements) { [with_children(described_class::ArrayNode.new(span:), elements: [one, two])] }

      let(:expected_text) { <<~TEXT }
        #{source_header}
                array @1
                  elements
                    integer value=1 @1
                    integer value=2 @1
      TEXT

      it { is_expected.to eq(expected_text) }
    end

    context "with a range literal" do
      let(:range) { described_class::RangeNode.new(span:, exclude_end: false) }
      let(:statements) { [with_children(range, left: [one], right: [two])] }

      let(:expected_text) { <<~TEXT }
        #{source_header}
                range exclude_end=false @1
                  left
                    integer value=1 @1
                  right
                    integer value=2 @1
      TEXT

      it { is_expected.to eq(expected_text) }
    end

    context "with an endless range literal that excludes its end" do
      let(:range) { described_class::RangeNode.new(span:, exclude_end: true) }
      let(:statements) { [with_children(range, left: [one])] }

      let(:expected_text) { <<~TEXT }
        #{source_header}
                range exclude_end=true @1
                  left
                    integer value=1 @1
      TEXT

      it { is_expected.to eq(expected_text) }
    end
  end
end
