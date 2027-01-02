# frozen_string_literal: true

require "tmpdir"
require_relative "../../../../../../../support/brast_tree"

RSpec.describe BareRuby::Compiler::Pass::BRAST::InferTypes::TypeInferrer do
  include BrastTree

  describe "#infer" do
    subject(:tree) { bareruby_ast.to_tree }

    around { |example| Dir.mktmpdir { |directory| Dir.chdir(directory) { example.run } } }

    before { File.write("main.rb", "#{core_text}#{program_text}") }
    before { described_class.new(root, definitions).infer }

    let(:created_ast) { BareRuby::Compiler::Pass::ASTIR::CreateBareRubyAST.new(compile_context("main.rb")).run.result }
    let(:bareruby_ast) { BareRuby::Compiler::Pass::BRAST::DesugarBareRubyAST.new(created_ast).run.result }
    let(:root) { bareruby_ast.root }
    let(:definitions) { BareRuby::Compiler::Pass::BRAST::InferTypes::DefinitionCollector.new(root).collect }

    let(:core_text) { <<~RUBY }
      class BasicObject
      end
      module Kernel
        def raise(...) = Primitive.raise_exception(...)
      end
      class Object < BasicObject
        include Kernel
      end
      class Class
        def new(...) = Primitive.new_instance(...)
      end
      class Exception
        def initialize = nil
      end
      class StandardError < Exception
      end
      class Boom < StandardError
      end
      def boom = raise(Boom)
    RUBY
    let(:variables) { nodes_of_kind(tree, :variable_definition) }
    let(:types) { variables.select { it[:fields][:name] == :b }.map { it[:fields][:type] } }

    context "with a return of a block that the method drops after an assignment" do
      let(:program_text) { <<~RUBY }
        def swallow
          yield
        ensure
          return 1
        end
        def run
          a = 4
          swallow { a = nil; return 7 }
          b = a
          5
        end
        run
      RUBY

      it { expect(types.uniq).to eq([:Int32?]) }
    end

    context "with an exception of a block that the method rescues after an assignment" do
      let(:program_text) { <<~RUBY }
        def swallow
          yield
        rescue Boom
          1
        end
        def run
          a = 4
          swallow { a = nil; boom }
          b = a
          5
        end
        run
      RUBY

      it { expect(types.uniq).to eq([:Int32?]) }
    end

    context "with an exception of a block that the caller rescues after an assignment" do
      let(:program_text) { <<~RUBY }
        def pass = yield
        def run
          a = 4
          begin
            pass { a = nil; boom }
          rescue Boom
            b = a
          end
          5
        end
        run
      RUBY

      it { expect(types.uniq).to eq([:Int32?]) }
    end

    context "with a return of a block that no method drops after an assignment" do
      let(:program_text) { <<~RUBY }
        def pass = yield
        def run(c)
          a = 4
          pass { if c; a = nil; return 7; end }
          b = a
          5
        end
        run(true)
      RUBY

      it { expect(types.uniq).to eq([:Int32]) }
    end

    context "with a return of a block that a method drops only after an exception" do
      let(:program_text) { <<~RUBY }
        def pass
          yield
        ensure
          boom
        end
        def run(c)
          a = 4
          pass { a = nil; return 7 } if c
          b = a
          5
        end
        run(true)
      RUBY

      it { expect(types.uniq).to eq([:Int32]) }
    end

    context "with an unreachable return of a block after an assignment" do
      let(:program_text) { <<~RUBY }
        def swallow
          yield
        ensure
          return 1
        end
        def run
          a = 4
          swallow { return 7; a = nil; return 8 }
          b = a
          5
        end
        run
      RUBY

      it { expect(types.uniq).to eq([:Int32]) }
    end

    context "with a method that drops the returns of two blocks that assign different variables" do
      let(:program_text) { <<~RUBY }
        def swallow
          yield
        ensure
          return 1
        end
        def run
          a = 4
          c = 4
          swallow { c = nil; return 7 }
          swallow { return 8 }
          b = a
          5
        end
        run
      RUBY

      it { expect(types.uniq).to eq([:Int32]) }
    end

    context "with a block that assigns a variable again after an exception that the method rescues" do
      let(:program_text) { <<~RUBY }
        def again
          yield true
        rescue Boom
          yield false
        end
        def run
          a = 4
          again { |first| if first; a = nil; boom; end; a = 6 }
          b = a
          5
        end
        run
      RUBY

      it { expect(types.uniq).to eq([:Int32]) }
    end

    context "with a recursive method whose block returns from the run that gave it" do
      let(:program_text) { <<~RUBY }
        def outer(depth)
          a = 4
          if depth
            outer(false) { a = nil; return 7 }
          else
            yield
          end
          b = a
          5
        end
        outer(true) { 6 }
      RUBY

      it { expect(types.uniq).to eq([:Int32]) }
    end
  end
end
