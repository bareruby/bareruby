# frozen_string_literal: true

require "tmpdir"
require_relative "../../../../../../support/cpp_compiler"

RSpec.describe BareRuby::Compiler::Pass::ASTIR::CreateCppSource do
  include CppCompiler

  describe "#run" do
    subject(:main_source) { files.fetch("main.cpp") }

    around { |example| Dir.mktmpdir { |directory| Dir.chdir(directory) { example.run } } }

    before { File.write("main.rb", source) }

    let(:fixtures_path) { "../../../../../../fixtures/bareruby/compiler/pass/ast_ir/create_cpp_source/run" }
    let(:fixtures) { File.expand_path("#{fixtures_path}/method_calls", __dir__) }
    let(:source) { File.read(File.join(fixtures, "#{fixture}.rb")) }
    let(:expected_source) { File.read(File.join(fixtures, "#{fixture}.cpp")) }
    let(:created_ast) { BareRuby::Compiler::Pass::ASTIR::CreateBareRubyAST.new(compile_context("main.rb")).run.result }
    let(:desugared_ast) { BareRuby::Compiler::Pass::BRAST::DesugarBareRubyAST.new(created_ast).run.result }
    let(:typed_ast) { BareRuby::Compiler::Pass::BRAST::InferTypes.new(desugared_ast).run.result }
    let(:inlined_ast) { BareRuby::Compiler::Pass::BRAST::InlineBlocks.new(typed_ast).run.result }
    let(:converted_ast) { BareRuby::Compiler::Pass::BRAST::ConvertSymbolsToIDs.new(inlined_ast).run.result }
    let(:traced_ast) { BareRuby::Compiler::Pass::BRAST::TraceReachableCode.new(converted_ast).run.result }
    let(:bareruby_ast) { BareRuby::Compiler::Pass::BRAST::PlaceObjects.new(traced_ast).run.result }
    let(:files) { described_class.new(bareruby_ast).run.result }

    context "with the definitions of BasicObject and Object" do
      let(:fixture) { "definitions_of_basic_object_and_object" }

      it { is_expected.to eq(expected_source) }
      it { expect(gxx_errors(files)).to be_empty }
    end

    context "with methods that take positional arguments and return the value of the last statement" do
      let(:fixture) { "methods_that_take_positional_arguments" }

      it { is_expected.to eq(expected_source) }
      it { expect(gxx_errors(files)).to be_empty }
    end

    context "with a method that two type tuples specialize and that calls a method defined after it" do
      let(:fixture) { "method_that_two_type_tuples_specialize" }

      it { is_expected.to eq(expected_source) }
      it { expect(gxx_errors(files)).to be_empty }
    end

    context "with methods that return with and without a value" do
      let(:fixture) { "methods_that_return_with_and_without_value" }

      it { is_expected.to eq(expected_source) }
      it { expect(gxx_errors(files)).to be_empty }
    end

    context "with calls that write self as the receiver" do
      let(:fixture) { "calls_that_write_self_as_receiver" }

      it { is_expected.to eq(expected_source) }
      it { expect(gxx_errors(files)).to be_empty }
    end

    context "with calls whose receiver and arguments are evaluated in the order they are written" do
      let(:fixture) { "calls_evaluated_in_order_they_are_written" }

      it { is_expected.to eq(expected_source) }
      it { expect(gxx_errors(files)).to be_empty }
    end

    context "with calls that pass keyword arguments in an order different from the parameters" do
      let(:fixture) { "keyword_arguments_in_different_order" }

      it { is_expected.to eq(expected_source) }
      it { expect(gxx_errors(files)).to be_empty }
    end

    context "with calls that leave out positional and keyword parameters that have default values" do
      let(:fixture) { "calls_that_leave_out_parameters_with_default_values" }

      it { is_expected.to eq(expected_source) }
      it { expect(gxx_errors(files)).to be_empty }
    end

    context "with a default value that passes a block to a method" do
      let(:fixture) { "default_value_that_passes_block_to_method" }

      it { is_expected.to eq(expected_source) }
      it { expect(gxx_errors(files)).to be_empty }
    end

    context "with a default value that calls a method of the receiver before a yield" do
      let(:source) { <<~RUBY }
        class BasicObject
          def initialize = nil
        end
        class Object < BasicObject
          Primitive.native_def :show, function: :show, returns: nil, parameters: { value: Int }
        end
        class Class
          def new(...) = Primitive.new_instance(...)
        end
        class Counter
          def count = 7
          def each_from(a = count) = yield(a)
        end
        Counter.new.each_from { |v| show(v) }
      RUBY

      let(:native_text) { <<~CPP }
        #include "main.native.hpp"
        #include <cstdio>
        void BareRuby::Object::show(int32_t value) { std::printf("%d\\n", value); }
      CPP

      it { expect(program_output({ **files, "native.cpp" => native_text })).to eq("7\n") }
    end

    context "with default values that return from the method" do
      let(:fixture) { "default_values_that_return_from_method" }

      it { is_expected.to eq(expected_source) }
      it { expect(gxx_errors(files)).to be_empty }
    end

    context "with default values that read parameters before their values" do
      let(:source) { <<~RUBY }
        class BasicObject
        end
        class Object < BasicObject
          Primitive.native_def :show, function: :show, returns: nil, parameters: { value: Int }
          Primitive.native_def :show, function: :show_nil, returns: nil, parameters: { value: nil }
          def pick(a, x = 7, y = 8) = y
          def unused(x) = x
        end
        class Integer
          def pick(a, x = super, y = 5) = x
          def unused(x = super(x)) = 6
        end
        def own(x = x) = x
        def keyword(k: k) = k
        def before(x = (y = x; 3)) = y
        def after(x = (y = x; 3)) = x
        def chosen(x = (x || 4)) = x
        show(own)
        show(own(1))
        show(keyword)
        show(before)
        show(before(2))
        show(after)
        show(chosen)
        show(5.pick(1))
        show(5.unused)
      RUBY

      let(:native_text) { <<~CPP }
        #include "main.native.hpp"
        #include <cstdio>
        void BareRuby::Object::show(int32_t value) { std::printf("%d\\n", value); }
        void BareRuby::Object::show_nil() { std::printf("nil\\n"); }
      CPP

      let(:expected_text) { "nil\n1\nnil\nnil\nnil\n3\n4\nnil\n6\n" }

      it { expect(program_output({ **files, "native.cpp" => native_text })).to eq(expected_text) }
    end

    context "with supers in default values that pass keyword parameters whose default values are literals" do
      let(:source) { <<~RUBY }
        class BasicObject
        end
        class Object < BasicObject
          Primitive.native_def :show, function: :show, returns: nil, parameters: { value: Int }
          Primitive.native_def :show, function: :show_float, returns: nil, parameters: { value: Float }
          Primitive.native_def :show, function: :show_bool, returns: nil, parameters: { value: Bool }
          Primitive.native_def :show, function: :show_symbol, returns: nil, parameters: { value: Symbol }
          Primitive.native_def :show, function: :show_nil, returns: nil, parameters: { value: nil }
          def count(a, x = 7, n: 0, m: 0) = n
          def rate(a, x = 7, n: 0.5) = n
          def on(a, x = 7, n: false) = n
          def off(a, x = 7, n: true) = n
          def word(a, x = 7, n: :b) = n
          def none(a, x = 7, n: 1) = n
          def after(j: 0, n: 0) = n
          def early(a, x = 7, n: 0) = n
        end
        class Integer
          def count(a, x = super, n: 3, m: 4) = x
          def rate(a, x = super, n: 1.5) = x
          def on(a, x = super, n: true) = x
          def off(a, x = super, n: false) = x
          def word(a, x = super, n: :a) = x
          def none(a, x = super, n: nil) = x
          def after(j: super, n: 8) = j
          def early(a, x = (while true; return super; end), n: 6) = x
        end
        show(5.count(1))
        show(5.count(1, n: 9))
        show(5.count(1, m: 9))
        show(5.rate(1))
        show(5.on(1))
        show(5.off(1))
        show(5.word(1))
        show(5.none(1))
        show(5.after)
        show(5.early(1))
      RUBY

      let(:native_text) { <<~CPP }
        #include "main.native.hpp"
        #include "symbol_table.hpp"
        #include <cstdio>
        void BareRuby::Object::show(int32_t value) { std::printf("%d\\n", value); }
        void BareRuby::Object::show_float(float value) { std::printf("%.1f\\n", value); }
        void BareRuby::Object::show_bool(bool value) { std::puts(value ? "true" : "false"); }
        void BareRuby::Object::show_symbol(uint32_t value) { std::printf("%s\\n", BareRuby::symbol_names[value].bytes); }
        void BareRuby::Object::show_nil() { std::printf("nil\\n"); }
      CPP

      let(:expected_text) { "3\n9\n3\n1.5\ntrue\nfalse\na\nnil\n8\n6\n" }

      it { expect(program_output({ **files, "native.cpp" => native_text })).to eq(expected_text) }
    end

    context "with supers in default values that pass parameters whose default values are not assigned first" do
      let(:source) { <<~RUBY }
        class BasicObject
        end
        class Object < BasicObject
          Primitive.native_def :show, function: :show, returns: nil, parameters: { value: Int }
          Primitive.native_def :show, function: :show_nil, returns: nil, parameters: { value: nil }
          def optional(x = 7, y = 8) = y
          def constant(x = 7, n: 8) = n
          def text(x = 7, n: 8) = n
        end
        ONE = 1
        class Integer
          def optional(x = super, y = 1) = x
          def constant(x = super, n: ONE) = x
          def text(x = super, n: "a") = x
        end
        show(5.optional)
        show(5.constant)
        show(5.text)
      RUBY

      let(:native_text) { <<~CPP }
        #include "main.native.hpp"
        #include <cstdio>
        void BareRuby::Object::show(int32_t value) { std::printf("%d\\n", value); }
        void BareRuby::Object::show_nil() { std::printf("nil\\n"); }
      CPP

      it { expect(program_output({ **files, "native.cpp" => native_text })).to eq("nil\nnil\nnil\n") }
    end

    context "with a block that reads its parameter in the default value before the value" do
      let(:source) { <<~RUBY }
        class BasicObject
        end
        class Object < BasicObject
          Primitive.native_def :show, function: :show, returns: nil, parameters: { value: Int }
          Primitive.native_def :show, function: :show_nil, returns: nil, parameters: { value: nil }
        end
        def both
          yield
          yield(1)
        end
        both do |x = (y = x; z = 2; 3)|
          show(x)
          show(y)
          show(z)
        end
      RUBY

      let(:native_text) { <<~CPP }
        #include "main.native.hpp"
        #include <cstdio>
        void BareRuby::Object::show(int32_t value) { std::printf("%d\\n", value); }
        void BareRuby::Object::show_nil() { std::printf("nil\\n"); }
      CPP

      it { expect(program_output({ **files, "native.cpp" => native_text })).to eq("3\nnil\n2\n1\nnil\nnil\n") }
    end

    context "with calls in a loop that assign parameters in a branch before their default values" do
      let(:source) { <<~RUBY }
        class BasicObject
        end
        class Object < BasicObject
          Primitive.native_def :show, function: :show, returns: nil, parameters: { value: Int }
          Primitive.native_def :show, function: :show_nil, returns: nil, parameters: { value: nil }
        end
        def m(c, x = (x = 1 if c; y = x; 5)) = yield(y)
        def go(c) = yield(1, c)
        first = true
        again = true
        while again
          again = first
          m(first) { |value| show(value) }
          go(first) { |a, c, x = (x = a if c; y = x; 5)| show(y) }
          first = false
        end
      RUBY

      let(:native_text) { <<~CPP }
        #include "main.native.hpp"
        #include <cstdio>
        void BareRuby::Object::show(int32_t value) { std::printf("%d\\n", value); }
        void BareRuby::Object::show_nil() { std::printf("nil\\n"); }
      CPP

      it { expect(program_output({ **files, "native.cpp" => native_text })).to eq("1\n1\nnil\nnil\n") }
    end

    context "with methods that forward positional and keyword arguments" do
      let(:fixture) { "methods_that_forward_positional_and_keyword_arguments" }

      it { is_expected.to eq(expected_source) }
      it { expect(gxx_errors(files)).to be_empty }
    end

    context "with an if that returns in a keyword argument between other keyword arguments" do
      let(:fixture) { "if_that_returns_in_keyword_argument" }

      it { is_expected.to eq(expected_source) }
      it { expect(gxx_errors(files)).to be_empty }
    end

    context "with calls that pass the same keyword twice" do
      let(:fixture) { "calls_that_pass_same_keyword_twice" }

      it { is_expected.to eq(expected_source) }
      it { expect(gxx_errors(files)).to be_empty }
    end
  end
end
