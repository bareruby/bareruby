# frozen_string_literal: true

require "tmpdir"
require_relative "../../../../../../support/cpp_compiler"

RSpec.describe BareRuby::Compiler::Pass::ASTIR::CreateCppSource do
  include CppCompiler

  describe "#run" do
    subject(:output) { program_output({ **files, "native.cpp" => native_text }) }

    around { |example| Dir.mktmpdir { |directory| Dir.chdir(directory) { example.run } } }

    before { File.write("main.rb", "#{core_text}#{program_text}") }

    let(:created_ast) { BareRuby::Compiler::Pass::ASTIR::CreateBareRubyAST.new(compile_context("main.rb")).run.result }
    let(:desugared_ast) { BareRuby::Compiler::Pass::BRAST::DesugarBareRubyAST.new(created_ast).run.result }
    let(:typed_ast) { BareRuby::Compiler::Pass::BRAST::InferTypes.new(desugared_ast).run.result }
    let(:inlined_ast) { BareRuby::Compiler::Pass::BRAST::InlineBlocks.new(typed_ast).run.result }
    let(:converted_ast) { BareRuby::Compiler::Pass::BRAST::ConvertSymbolsToIDs.new(inlined_ast).run.result }
    let(:traced_ast) { BareRuby::Compiler::Pass::BRAST::TraceReachableCode.new(converted_ast).run.result }
    let(:bareruby_ast) { BareRuby::Compiler::Pass::BRAST::PlaceObjects.new(traced_ast).run.result }
    let(:files) { described_class.new(bareruby_ast).run.result }

    let(:core_text) { <<~RUBY }
      class BasicObject
        def initialize = nil
      end
      class Object < BasicObject
        Primitive.native_def :show, function: :show, returns: nil, parameters: { value: Int }
      end
      class Class
        def new(...) = Primitive.new_instance(...)
      end
      class NilClass
        def value = 0
      end
      class Integer
        Primitive.native_def :+, function: :plus, returns: Int, parameters: { self: Int, other: Int }
        Primitive.native_def :<, function: :less, returns: Bool, parameters: { self: Int, other: Int }
      end
      class Node
        attr_accessor :value, :rest
        def initialize(value)
          @value = value
        end
      end
    RUBY
    let(:native_text) { <<~CPP }
      #include "main.native.hpp"
      #include <cstdio>
      void BareRuby::Object::show(int32_t value) { std::printf("%d\\n", value); }
      int32_t BareRuby::Integer::plus(int32_t value, int32_t other) { return value + other; }
      bool BareRuby::Integer::less(int32_t value, int32_t other) { return value < other; }
    CPP

    context "with a method that nothing calls and that assigns self to a global variable" do
      let(:program_text) { <<~RUBY }
        $kept = Node.new(0)
        i = 0
        while i < 3
          i = i + 1
          earlier = $kept.rest
          $kept.rest = Node.new(i)
          show(earlier.value)
        end
        show($kept.rest.value)
        class Node
          def keep = $kept = self
        end
      RUBY

      it { is_expected.to eq("0\n1\n2\n3\n") }
    end

    context "with a method that nothing calls and that assigns its parameter to a class variable" do
      let(:program_text) { <<~RUBY }
        class Keeper
          @@kept = Node.new(0)
          def replace(value)
            earlier = @@kept.rest
            @@kept.rest = Node.new(value)
            show(earlier.value)
            nil
          end
          def last = @@kept.rest.value
          def keep(node) = @@kept = node
        end
        keeper = Keeper.new
        i = 0
        while i < 3
          i = i + 1
          keeper.replace(i)
        end
        show(keeper.last)
      RUBY

      it { is_expected.to eq("0\n1\n2\n3\n") }
    end
  end
end
