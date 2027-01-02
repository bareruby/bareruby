# frozen_string_literal: true

require "tmpdir"

RSpec.describe BareRuby::Compiler::Pass::BRAST::InferTypes::TypeInferrer do
  describe "#infer" do
    subject(:clauses) { ensure_nodes.map { [it.kind, it.source.inside?(root), it.target&.inside?(root)] } }

    around { |example| Dir.mktmpdir { |directory| Dir.chdir(directory) { example.run } } }

    before { File.write("main.rb", "#{core_text}#{program_text}") }
    before { described_class.new(root, definitions).infer }

    let(:created_ast) { BareRuby::Compiler::Pass::ASTIR::CreateBareRubyAST.new(compile_context("main.rb")).run.result }
    let(:bareruby_ast) { BareRuby::Compiler::Pass::BRAST::DesugarBareRubyAST.new(created_ast).run.result }
    let(:root) { bareruby_ast.root }
    let(:definitions) { BareRuby::Compiler::Pass::BRAST::InferTypes::DefinitionCollector.new(root).collect }
    let(:ensure_nodes) { root.each_descendant.grep(BareRuby::Compiler::ASTIR::BareRubyAST::EnsureNode) }

    let(:core_text) { <<~RUBY }
      class BasicObject
        def initialize = nil
      end
      class Object < BasicObject
        Primitive.builtin_def :lambda, returns: Proc, parameters: {}
      end
      class Class
        def new(...) = Primitive.new_instance(...)
      end
      class Proc
        def call(...) = Primitive.proc_call(...)
      end
      class Integer
        Primitive.native_def :+, function: :plus, returns: Int, parameters: { self: Int, other: Int }
        Primitive.native_def :<, function: :less, returns: Bool, parameters: { self: Int, other: Int }
      end
      class Exception
      end
      class Boom < Exception
      end
      def boom = Primitive.raise_exception(Boom)
    RUBY

    context "with a return from a method that has a removed copy" do
      let(:program_text) { <<~RUBY }
        def held(n)
          yield(n)
        ensure
          $last = n
        end
        def run(n)
          held(n) { return 5 if n < 1 }
          yield(n)
        end
        run(0) { |v| v + 20 }
        run(1) { |v| v + 20 }
      RUBY

      it { is_expected.to eq([[:normal, true, nil], [:return, true, true]]) }
    end

    context "with a break from a block in a removed copy" do
      let(:program_text) { <<~RUBY }
        def held(n)
          yield(n)
        ensure
          $last = n
        end
        def run(n)
          held(n) { break if n < 1 }
          yield(n)
        end
        run(0) { |v| v + 20 }
        run(1) { |v| v + 20 }
      RUBY

      it { is_expected.to eq([[:normal, true, nil], [:break, true, true]]) }
    end

    context "with a return from a lambda in a removed copy" do
      let(:program_text) { <<~RUBY }
        def held(n)
          yield(n)
        ensure
          $last = n
        end
        def run(n)
          lambda { held(n) { return 5 if n < 1 } }.call
          yield(n)
        end
        run(0) { |v| v + 20 }
        run(1) { |v| v + 20 }
      RUBY

      it { is_expected.to eq([[:normal, true, nil], [:return, true, true]]) }
    end

    context "with a method that calls itself with a block that breaks" do
      let(:program_text) { <<~RUBY }
        def visit(n)
          yield(n)
          visit(n + 1) { break } if n < 1
        ensure
          $last = n
        end
        visit(0) { |v| v + 20 }
      RUBY

      it { is_expected.to eq([[:normal, true, nil], [:break, true, true], [:break, true, true]]) }
    end

    context "with a break from a block in a removed clause" do
      let(:program_text) { <<~RUBY }
        def held(n)
          yield(n)
        ensure
          $last = n
        end
        def outer(n)
          yield(n)
        ensure
          held(n) { break if n < 1 }
        end
        def run(n)
          outer(n) { return 5 if n < 1 }
          yield(n)
        end
        run(0) { |v| v + 20 }
        run(1) { |v| v + 20 }
      RUBY

      it do
        expect(clauses).to eq(
          [[:normal, true, nil], [:break, true, true], [:break, true, true], [:normal, true, nil],
           [:return, true, true]]
        )
      end
    end

    context "with an exception raised in a removed clause" do
      let(:program_text) { <<~RUBY }
        def raising(n)
          begin
            yield(n)
          ensure
            boom if 0 < n
          end
        ensure
          $last = n
        end
        def run(n)
          raising(n) { return 5 if n < 1 }
          yield(n)
        end
        run(0) { |v| v + 20 }
        run(1) { |v| v + 20 }
      RUBY

      it do
        expect(clauses).to eq(
          [[:normal, true, nil], [:return, true, true], [:exception, true, nil], [:normal, true, nil],
           [:return, true, true]]
        )
      end
    end
  end
end
