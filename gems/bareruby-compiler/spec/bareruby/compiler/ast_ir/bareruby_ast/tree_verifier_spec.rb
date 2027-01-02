# frozen_string_literal: true

require "tmpdir"
require "bareruby/compiler/ast_ir/bareruby_ast/tree_verifier"
require_relative "../../../../support/verified_passes"

RSpec.describe BareRuby::Compiler::ASTIR::BareRubyAST::TreeVerifier do
  let(:ast) { BareRuby::Compiler::ASTIR::BareRubyAST }

  describe "#verify" do
    subject(:verify) { described_class.new(root).verify }

    context "with the tree that the passes made for a program" do
      around { |example| Dir.mktmpdir { |directory| Dir.chdir(directory) { example.run } } }

      before { File.write("main.rb", source) }

      let(:passes) { BareRuby::Compiler::Pipeline::PASSES - [BareRuby::Compiler::Pass::ASTIR::CreateCppSource] }
      let(:root) { passes.reduce(compile_context("main.rb")) { |input, pass| pass.new(input).run.result }.root }
      let(:source) { <<~RUBY }
        class BasicObject
        end
        class Object < BasicObject
        end
        class Proc
          def call(...) = Primitive.proc_call(...)
        end
        def twice
          yield 1
          yield 2
        end
        total = 0
        twice { |n| total = n }
        same = ->(n) { return n }
        same.call(total)
        while true
          break
        end
      RUBY

      it { is_expected.to be_nil }
    end

    context "with a scope that has two variables and one read" do
      let(:coordinates) { { start_offset: 0, end_offset: 1, start_column: 0, end_column: 1 } }
      let(:span) { ast::Span.new(path: "main.rb", start_line: 1, end_line: 1, **coordinates) }
      let(:read_span) { span.with(start_line: 3, end_line: 3) }
      let(:root) { ast::RootNode.new(span: nil) }
      let(:program) { ast::ProgramNode.new(span:, path: "main.rb") }
      let(:scope) { ast::ScopeNode.new(span:) }
      let(:first_variable) { ast::VariableDefinitionNode.new(span:, name: :x) }
      let(:second_variable) { ast::VariableDefinitionNode.new(span:, name: :y) }
      let(:read) { ast::LocalVariableReadNode.new(span: read_span, variable:) }

      before do
        root.programs.insert_before(program)
        program.scope.insert_before(scope)
        [first_variable, second_variable].each { scope.variables.insert_before(it) }
        scope.body.insert_before(read)
      end

      context "when the read refers to a variable of the scope" do
        let(:variable) { second_variable }

        it { is_expected.to be_nil }
      end

      context "when the read refers to the root" do
        let(:variable) { root }

        it { is_expected.to be_nil }
      end

      context "when a variable has another parent" do
        let(:variable) { first_variable }

        before { second_variable.send(:parent=, program) }

        let(:message) { <<~TEXT.chomp }
          V1: VariableDefinitionNode at line 1 in variables of ScopeNode at line 1 points to another parent
        TEXT

        it { expect { verify }.to raise_error(described_class::Error, message) }
      end

      context "when a variable has the name of another sub code block" do
        let(:variable) { first_variable }

        before { second_variable.send(:sub_code_block_name=, :body) }

        let(:message) { <<~TEXT.chomp }
          V1: VariableDefinitionNode at line 1 in variables of ScopeNode at line 1 has the name of another sub code block
        TEXT

        it { expect { verify }.to raise_error(described_class::Error, message) }
      end

      context "when the terminal node of the variables has another parent" do
        let(:variable) { first_variable }

        before { scope.variables.send(:parent=, program) }

        let(:message) { <<~TEXT.chomp }
          V1: SubCodeBlockTerminalNode in variables of ScopeNode at line 1 points to another parent
        TEXT

        it { expect { verify }.to raise_error(described_class::Error, message) }
      end

      context "when a variable does not point back to the node before it" do
        let(:variable) { first_variable }

        before { second_variable.send(:before=, scope.variables) }

        let(:message) { <<~TEXT.chomp }
          V1: VariableDefinitionNode at line 1 in variables of ScopeNode at line 1 is followed by a node that does not point back
        TEXT

        it { expect { verify }.to raise_error(described_class::Error, message) }
      end

      context "when the last variable is followed by the first one" do
        let(:variable) { first_variable }

        before do
          second_variable.send(:after=, first_variable)
          first_variable.send(:before=, second_variable)
        end

        let(:message) { <<~TEXT.chomp }
          V1: the chain in variables of ScopeNode at line 1 does not return to its terminal node
        TEXT

        it { expect { verify }.to raise_error(described_class::Error, message) }
      end

      context "when no node follows the last variable" do
        let(:variable) { first_variable }

        before { second_variable.send(:after=, nil) }

        let(:message) { <<~TEXT.chomp }
          V1: the chain in variables of ScopeNode at line 1 does not return to its terminal node
        TEXT

        it { expect { verify }.to raise_error(described_class::Error, message) }
      end

      context "when the read refers to a variable deleted from the scope" do
        let(:variable) { second_variable }

        before { second_variable.delete }

        let(:message) { <<~TEXT.chomp }
          V2: variable of LocalVariableReadNode at line 3 points to VariableDefinitionNode at line 1 outside the tree
        TEXT

        it { expect { verify }.to raise_error(described_class::Error, message) }
      end

      context "when one of the callees of a yield is deleted from the scope" do
        let(:variable) { first_variable }
        let(:yield_node) { ast::YieldNode.new(span: read_span, block_parameter: nil) }

        before do
          yield_node.callees = [first_variable, second_variable]
          scope.body.insert_before(yield_node)
          second_variable.delete
        end

        let(:message) { <<~TEXT.chomp }
          V2: callees of YieldNode at line 3 points to VariableDefinitionNode at line 1 outside the tree
        TEXT

        it { expect { verify }.to raise_error(described_class::Error, message) }
      end
    end
  end
end

RSpec.describe VerifiedPasses do
  let(:ast) { BareRuby::Compiler::ASTIR::BareRubyAST }

  describe "#run" do
    subject(:run) { pass.run }

    let(:pass_class) { Struct.new(:result, :dropped_nodes) { def run = dropped_nodes.each(&:delete) && self } }
    let(:pass) { pass_class.new(result, dropped_nodes) }
    let(:bareruby_ast) { ast.new }
    let(:program) { ast::ProgramNode.new(span: nil, path: "main.rb") }
    let(:jump) { ast::BreakNode.new(span: nil, target: program) }

    before do
      pass_class.prepend(described_class)
      [program, jump].each { bareruby_ast.root.programs.insert_before(it) }
    end

    context "with a pass that leaves a reference to a node that it deleted" do
      let(:result) { bareruby_ast }
      let(:dropped_nodes) { [program] }

      it { expect { run }.to raise_error(ast::TreeVerifier::Error) }
    end

    context "with a pass that deletes the node with the reference" do
      let(:result) { bareruby_ast }
      let(:dropped_nodes) { [jump] }

      it { expect(run.equal?(pass)).to be(true) }
    end

    context "with a pass whose result is not BRAST" do
      let(:result) { { "main.cpp" => "" } }
      let(:dropped_nodes) { [program] }

      it { expect(run.equal?(pass)).to be(true) }
    end
  end

  describe "the passes of the pipeline" do
    subject { BareRuby::Compiler::Pipeline::PASSES }

    it { is_expected.to all(be < described_class) }
  end
end
