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

    let(:classes) { nodes_of_kind(tree, :rescue).map { it.fetch(:fields).fetch(:exception_class) }.compact }

    let(:core_text) { <<~RUBY }
      class BasicObject
        def initialize = nil
      end
      class Object < BasicObject
      end
      class Exception
      end
      class RuntimeError < Exception
      end
      class FirstError < Exception
      end
      class SecondError < Exception
      end
    RUBY

    context "with a return in a rescue clause and an exception in the outer ensure clause" do
      let(:program_text) { <<~RUBY }
        def run
          begin
            begin
              Primitive.raise_exception(FirstError)
            rescue FirstError
              return 1
            end
          ensure
            begin
              Primitive.raise_exception(SecondError)
            rescue SecondError
              2
            end
          end
        end
        run
      RUBY

      it { expect(classes).to eq(%i[FirstError SecondError]) }
    end

    context "with a return of a block that a rescue clause runs and an exception in the outer ensure clause" do
      let(:program_text) { <<~RUBY }
        def guarded
          begin
            begin
              Primitive.raise_exception(FirstError)
            rescue FirstError
              yield
            end
          ensure
            begin
              Primitive.raise_exception(SecondError)
            rescue SecondError
              2
            end
          end
        end
        def run = guarded { return 1 }
        run
      RUBY

      it { expect(classes).to eq(%i[FirstError SecondError]) }
    end

    context "with a return in an ensure clause that ends an exception and an exception in the outer ensure clause" do
      let(:program_text) { <<~RUBY }
        def run
          begin
            begin
              Primitive.raise_exception(FirstError)
            ensure
              return 1
            end
          ensure
            begin
              Primitive.raise_exception(SecondError)
            rescue SecondError
              2
            end
          end
        end
        run
      RUBY

      it { expect(classes).to eq(%i[SecondError]) }
    end

    context "with a return in a rescue clause and a raise without arguments in the outer ensure clause" do
      let(:program_text) { <<~RUBY }
        def run
          begin
            begin
              Primitive.raise_exception(FirstError)
            rescue FirstError
              return 1
            end
          ensure
            begin
              Primitive.raise_exception
            rescue Exception
              2
            end
          end
        end
        run
      RUBY

      it { expect(classes).to eq(%i[FirstError RuntimeError FirstError]) }
    end

    context "with a return in a rescue clause and a raise without arguments in the ensure clause of the same begin" do
      let(:program_text) { <<~RUBY }
        def run
          begin
            Primitive.raise_exception(FirstError)
          rescue FirstError
            return 1
          ensure
            begin
              Primitive.raise_exception
            rescue Exception
              2
            end
          end
        end
        run
      RUBY

      it { expect(classes).to eq(%i[FirstError]) }
    end

    context "with a rescue clause that raises its exception again and an exception in the outer ensure clause" do
      let(:program_text) { <<~RUBY }
        def run
          begin
            begin
              Primitive.raise_exception(FirstError)
            rescue FirstError
              Primitive.raise_exception
            end
          ensure
            begin
              Primitive.raise_exception(SecondError)
            rescue SecondError
              2
            end
          end
        end
        run
      RUBY

      it { expect(classes).to eq(%i[FirstError]) }
    end

    context "with a return in a nested rescue clause and an exception in the ensure clause around it" do
      let(:program_text) { <<~RUBY }
        def run
          begin
            Primitive.raise_exception(FirstError)
          rescue FirstError
            begin
              begin
                Primitive.raise_exception
              rescue FirstError
                return 1
              end
            ensure
              begin
                Primitive.raise_exception(SecondError)
              rescue SecondError
                2
              end
            end
          end
        end
        run
      RUBY

      it { expect(classes).to eq(%i[FirstError FirstError]) }
    end
  end
end
