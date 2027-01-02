# frozen_string_literal: true

require "tmpdir"
require_relative "../../../../support/brast_tree"

RSpec.describe BareRuby::Compiler::Pass::BRAST::ConvertSymbolsToIDs do
  include BrastTree

  describe "#run" do
    subject(:pass) { described_class.new(bareruby_ast).run }

    around { |example| Dir.mktmpdir { |directory| Dir.chdir(directory) { example.run } } }

    before { File.write("main.rb", source) }

    let(:created_ast) { BareRuby::Compiler::Pass::ASTIR::CreateBareRubyAST.new(compile_context("main.rb")).run.result }
    let(:desugared_ast) { BareRuby::Compiler::Pass::BRAST::DesugarBareRubyAST.new(created_ast).run.result }
    let(:inferred_ast) { BareRuby::Compiler::Pass::BRAST::InferTypes.new(desugared_ast).run.result }
    let(:bareruby_ast) { BareRuby::Compiler::Pass::BRAST::InlineBlocks.new(inferred_ast).run.result }
    let(:prelude) { "class BasicObject\nend\nclass Object < BasicObject\nend\n" }

    let(:symbols) { nodes_of_kind(pass.result.to_tree, :symbol) }
    let(:ids) { symbols.map { it[:fields].fetch(:id) } }
    let(:ready_ids) { symbols.select { it[:fields].fetch(:value) == :ready }.map { it[:fields].fetch(:id) } }

    context "with symbols of three names in a class body, a method body, a block and the top level" do
      let(:source) { <<~RUBY }
        #{prelude}class C
          :ready
        end
        def m = :ready
        def y = yield
        y { :"ready" }
        %s(ready)
        :go
        :stop
        :go
      RUBY

      it { expect(ready_ids).to eq(Array.new(4, ready_ids.first)) }
      it { expect(ids.uniq.size).to eq(3) }
      it { expect(ids).to all(be_positive) }
    end
  end
end
