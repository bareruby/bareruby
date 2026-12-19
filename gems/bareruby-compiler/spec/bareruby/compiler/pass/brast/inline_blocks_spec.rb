# frozen_string_literal: true

require "tmpdir"
require_relative "../../../../support/brast_tree"

# Long examples keep all checks for one input together so the compiler runs once per input.
RSpec.describe BareRuby::Compiler::Pass::BRAST::InlineBlocks do
  include BrastTree

  describe "#run" do
    subject(:pass) { described_class.new(bareruby_ast).run }

    around { |example| Dir.mktmpdir { |directory| Dir.chdir(directory) { example.run } } }

    before { File.write("main.rb", source) }

    let(:created_ast) { BareRuby::Compiler::Pass::ASTIR::CreateBareRubyAST.new("main.rb").run.result }
    let(:desugared_ast) { BareRuby::Compiler::Pass::BRAST::DesugarBareRubyAST.new(created_ast).run.result }
    let(:bareruby_ast) { BareRuby::Compiler::Pass::BRAST::InferTypes.new(desugared_ast).run.result }
    let(:prelude) { "class BasicObject\nend\nclass Object < BasicObject\nend\n" }

    let(:tree) { pass.result.to_tree }
    let(:program) { children(tree, :programs).fetch(0) }
    let(:scope) { children(program, :scope).fetch(0) }
    let(:statements) { children(scope, :body) }
    let(:variable_definitions) { children(scope, :variables) }
    let(:self_definition) { variable_definitions.fetch(0) }

    context "with a call that passes a block to a method that only yields" do
      let(:source) { <<~RUBY }
        #{prelude}def m = yield
        m { 1 }
      RUBY

      let(:method_definition) { statements.fetch(2) }
      let(:method_scope) { children(method_definition, :body).fetch(0) }
      let(:yield_node) { children(method_scope, :body).fetch(0) }
      let(:inlined) { statements.fetch(3) }
      let(:self_write) { children(inlined, :body).fetch(0) }
      let(:self_target) { children(self_write, :target).fetch(0) }
      let(:self_read) { children(self_write, :value).fetch(0) }
      let(:block_body) { children(inlined, :body).fetch(1) }
      let(:integer_node) { children(block_body, :body).fetch(0) }
      let(:inlined_self_definition) { variable_definitions.fetch(1) }

      it do # rubocop:disable Metrics/BlockLength
        expect(statements.size).to eq(4)
        expect(yield_node[:kind]).to eq(:yield)
        expect(yield_node[:fields].fetch(:callees)).to be_empty

        expect(inlined[:kind]).to eq(:statements)
        expect(inlined[:line]).to eql(6)
        expect(inlined[:fields].compact).to be_empty
        expect(populated_blocks(inlined).keys).to contain_exactly(:body)
        expect(children(inlined, :body).size).to eq(2)

        expect(self_write[:kind]).to eq(:write)
        expect(self_write[:line]).to eql(6)
        expect(populated_blocks(self_write).keys).to contain_exactly(:target, :value)
        expect(children(self_write, :target).size).to eq(1)
        expect(children(self_write, :value).size).to eq(1)

        expect(self_target[:kind]).to eq(:local_variable_target)
        expect(self_target[:line]).to eql(6)
        expect(self_target[:fields].fetch(:variable)).to eql(inlined_self_definition.fetch(:id))

        expect(self_read[:kind]).to eq(:local_variable_read)
        expect(self_read[:line]).to eql(6)
        expect(self_read[:fields].fetch(:variable)).to eql(self_definition.fetch(:id))
        expect(self_read[:fields].fetch(:type)).to eq(:Object)

        expect(block_body[:kind]).to eq(:statements)
        expect(block_body[:line]).to eql(6)
        expect(children(block_body, :body).size).to eq(1)
        expect(integer_node[:kind]).to eq(:integer)
        expect(integer_node[:fields].fetch(:value)).to eq(1)

        expect(variable_definitions.size).to eq(2)
        expect(inlined_self_definition[:kind]).to eq(:variable_definition)
        expect(inlined_self_definition[:fields].fetch(:name)).to eq(:self)
        expect(inlined_self_definition[:fields].fetch(:type)).to eq(:Object)
      end
    end
  end
end
