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
    let(:fixtures) { File.expand_path("#{fixtures_path}/raises", __dir__) }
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

    context "with a raise of a value that is not an exception" do
      let(:source) { <<~RUBY }
        class BasicObject
        end
        class Object < BasicObject
        end
        class Exception
          def initialize = nil
        end
        class StandardError < Exception
        end
        class Foo < StandardError
        end
        class Two < StandardError
          def initialize(a, b) = nil
        end
        Primitive.raise_exception(1)
      RUBY

      it { expect { files }.to raise_error(BareRuby::Compiler::Error, "main.rb:15: exception class/object expected") }
    end

    context "with a raise of an integer or nil" do
      let(:source) { <<~RUBY }
        class BasicObject
        end
        class Object < BasicObject
        end
        class Exception
          def initialize = nil
        end
        class StandardError < Exception
        end
        class Foo < StandardError
        end
        class Two < StandardError
          def initialize(a, b) = nil
        end
        c = true
        Primitive.raise_exception(c ? 1 : nil)
      RUBY

      it { expect { files }.to raise_error(BareRuby::Compiler::Error, "main.rb:16: exception class/object expected") }
    end

    context "with a raise with a message that initialize does not take" do
      let(:source) { <<~RUBY }
        class BasicObject
        end
        class Object < BasicObject
        end
        class Exception
          def initialize = nil
        end
        class StandardError < Exception
        end
        class Foo < StandardError
        end
        class Two < StandardError
          def initialize(a, b) = nil
        end
        Primitive.raise_exception(Foo, "m")
      RUBY

      it { expect { files }.to raise_error(BareRuby::Compiler::Error, "main.rb:15: wrong number of arguments (given 1, expected 0)") }
    end

    context "with a raise of a class whose initialize takes two arguments" do
      let(:source) { <<~RUBY }
        class BasicObject
        end
        class Object < BasicObject
        end
        class Exception
          def initialize = nil
        end
        class StandardError < Exception
        end
        class Foo < StandardError
        end
        class Two < StandardError
          def initialize(a, b) = nil
        end
        Primitive.raise_exception(Two)
      RUBY

      it { expect { files }.to raise_error(BareRuby::Compiler::Error, "main.rb:15: wrong number of arguments (given 0, expected 2)") }
    end

    context "with a raise with a string that a native initialize does not take" do
      let(:source) { <<~RUBY }
        class BasicObject
        end
        class Object < BasicObject
        end
        class Exception
          def initialize = nil
        end
        class StandardError < Exception
        end
        class Code < StandardError
          Primitive.native_def :initialize, function: :initialize, returns: nil, parameters: { value: Int }
        end
        Primitive.raise_exception(Code, "a")
      RUBY

      it { expect { files }.to raise_error(BareRuby::Compiler::Error, "main.rb:13: no definition of 'initialize' accepts this call") }
    end

    context "with a raise with nil that a native initialize does not take" do
      let(:source) { <<~RUBY }
        class BasicObject
        end
        class Object < BasicObject
        end
        class Exception
          def initialize = nil
        end
        class StandardError < Exception
        end
        class Code < StandardError
          Primitive.native_def :initialize, function: :initialize, returns: nil, parameters: { value: Int }
        end
        Primitive.raise_exception(Code, nil)
      RUBY

      it { expect { files }.to raise_error(BareRuby::Compiler::Error, "main.rb:13: no definition of 'initialize' accepts this call") }
    end

    context "with a raise with a message that may be nil and that a native initialize does not take" do
      let(:source) { <<~RUBY }
        class BasicObject
        end
        class Object < BasicObject
        end
        class Exception
          def initialize = nil
        end
        class StandardError < Exception
        end
        class Code < StandardError
          Primitive.native_def :initialize, function: :initialize, returns: nil, parameters: { value: Int }
        end
        c = true
        Primitive.raise_exception(Code, c ? "a" : nil)
      RUBY

      it { expect { files }.to raise_error(BareRuby::Compiler::Error, "main.rb:14: no definition of 'initialize' accepts this call") }
    end

    context "with a raise of a class that may be nil with a string that a native initialize does not take" do
      let(:source) { <<~RUBY }
        class BasicObject
        end
        class Object < BasicObject
        end
        class Exception
          def initialize = nil
        end
        class StandardError < Exception
        end
        class Code < StandardError
          Primitive.native_def :initialize, function: :initialize, returns: nil, parameters: { value: Int }
        end
        c = true
        Primitive.raise_exception(c ? Code : nil, "a")
      RUBY

      it { expect { files }.to raise_error(BareRuby::Compiler::Error, "main.rb:14: no definition of 'initialize' accepts this call") }
    end

    context "with a raise of a string that the native initialize of RuntimeError does not take" do
      let(:source) { <<~RUBY }
        class BasicObject
        end
        class Object < BasicObject
        end
        class Exception
          def initialize = nil
        end
        class StandardError < Exception
        end
        class Code < StandardError
          Primitive.native_def :initialize, function: :initialize, returns: nil, parameters: { value: Int }
        end
        class RuntimeError < Code
        end
        Primitive.raise_exception("a")
      RUBY

      it { expect { files }.to raise_error(BareRuby::Compiler::Error, "main.rb:15: no definition of 'initialize' accepts this call") }
    end

    context "with a raise of a class that undefines initialize" do
      let(:source) { <<~RUBY }
        class BasicObject
        end
        class Object < BasicObject
        end
        class Exception
          def initialize = nil
        end
        class StandardError < Exception
        end
        class Foo < StandardError
          undef_method :initialize
        end
        Primitive.raise_exception(Foo)
      RUBY

      it { expect { files }.to raise_error(BareRuby::Compiler::Error, "main.rb:13: no definition of 'initialize' accepts this call") }
    end

    context "with a raise with a message of a class that undefines initialize" do
      let(:source) { <<~RUBY }
        class BasicObject
        end
        class Object < BasicObject
        end
        class Exception
          def initialize = nil
        end
        class StandardError < Exception
        end
        class Foo < StandardError
          undef_method :initialize
        end
        Primitive.raise_exception(Foo, "a")
      RUBY

      it { expect { files }.to raise_error(BareRuby::Compiler::Error, "main.rb:13: no definition of 'initialize' accepts this call") }
    end

    context "with a raise of a class whose superclass undefines initialize" do
      let(:source) { <<~RUBY }
        class BasicObject
        end
        class Object < BasicObject
        end
        class Exception
          def initialize = nil
        end
        class StandardError < Exception
        end
        class Foo < StandardError
          undef_method :initialize
        end
        class Bar < Foo
        end
        Primitive.raise_exception(Bar)
      RUBY

      it { expect { files }.to raise_error(BareRuby::Compiler::Error, "main.rb:15: no definition of 'initialize' accepts this call") }
    end

    context "with a raise of a class that may be nil and that undefines initialize" do
      let(:source) { <<~RUBY }
        class BasicObject
        end
        class Object < BasicObject
        end
        class Exception
          def initialize = nil
        end
        class StandardError < Exception
        end
        class Foo < StandardError
          undef_method :initialize
        end
        c = true
        Primitive.raise_exception(c ? Foo : nil)
      RUBY

      it { expect { files }.to raise_error(BareRuby::Compiler::Error, "main.rb:14: no definition of 'initialize' accepts this call") }
    end

    context "with a raise of a string in a program whose RuntimeError undefines initialize" do
      let(:source) { <<~RUBY }
        class BasicObject
        end
        class Object < BasicObject
        end
        class Exception
          def initialize = nil
        end
        class StandardError < Exception
        end
        class RuntimeError < StandardError
          undef_method :initialize
        end
        Primitive.raise_exception("a")
      RUBY

      it { expect { files }.to raise_error(BareRuby::Compiler::Error, "main.rb:13: no definition of 'initialize' accepts this call") }
    end

    context "with a raise of a class that has no initialize" do
      let(:source) { <<~RUBY }
        class BasicObject
        end
        class Object < BasicObject
        end
        class Exception
        end
        class StandardError < Exception
        end
        Primitive.raise_exception(StandardError)
      RUBY

      it { expect { files }.to raise_error(BareRuby::Compiler::Error, "main.rb:9: no definition of 'initialize' accepts this call") }
    end

    context "with an exception that nothing takes" do
      let(:fixture) { "exception_that_nothing_takes" }

      let(:native_text) { <<~CPP }
        #include "main.native.hpp"
        #include "exception.hpp"
        #include <cstdio>
        void BareRuby::Object::show(int32_t value) {
          std::printf("%d %zu\\n", value, BareRuby::exception_top);
          std::fflush(stdout);
        }
      CPP

      let(:expected_output) { <<~TEXT }
        1 1
        terminate called after throwing an instance of 'BareRuby::aot::Boom_1*'
      TEXT

      it { is_expected.to eq(expected_source) }
      it { expect(program_output({ **files, "native.cpp" => native_text })).to eq(expected_output) }
    end

    context "with an exception that a native method raises" do
      let(:fixture) { "exception_that_native_method_raises" }

      it { is_expected.to eq(expected_source) }
      it { expect(gxx_errors(files)).to be_empty }
    end

    context "with exceptions that are raised again by name and without a name" do
      let(:fixture) { "exceptions_that_are_raised_again_by_name_and_without_name" }

      let(:native_text) { <<~CPP }
        #include "main.native.hpp"
        #include "exception.hpp"
        #include <cstdio>
        void BareRuby::Object::show(int32_t value) {
          std::printf("%d %zu\\n", value, BareRuby::exception_top);
          std::fflush(stdout);
        }
      CPP

      it { is_expected.to eq(expected_source) }
      it { expect(gxx_errors(files)).to be_empty }
      it { expect(program_output({ **files, "native.cpp" => native_text })).to eq("4 4\n5 4\n6 4\n7 0\n5 0\n") }
    end

    context "with a raise without arguments while no exception is handled" do
      let(:fixture) { "raise_without_arguments_while_no_exception_is_handled" }

      let(:native_text) { <<~CPP }
        #include "main.native.hpp"
        #include "exception.hpp"
        #include <cstdio>
        void BareRuby::Object::show(int32_t value) {
          std::printf("%d %zu\\n", value, BareRuby::exception_top);
          std::fflush(stdout);
        }
      CPP

      it { is_expected.to eq(expected_source) }
      it { expect(program_output({ **files, "native.cpp" => native_text })).to eq("3 1\n4 0\n") }
    end

    context "with a raise without arguments in a program without RuntimeError" do
      let(:fixture) { "raise_without_arguments_in_program_without_runtime_error" }

      let(:native_text) { <<~CPP }
        #include "main.native.hpp"
        #include "exception.hpp"
        #include <cstdio>
        void BareRuby::Object::show(int32_t value) {
          std::printf("%d %zu\\n", value, BareRuby::exception_top);
          std::fflush(stdout);
        }
      CPP

      let(:expected_output) { <<~TEXT }
        1 0
        terminate called without an active exception
      TEXT

      it { is_expected.to eq(expected_source) }
      it { expect(program_output({ **files, "native.cpp" => native_text })).to eq(expected_output) }
    end

    context "with a raise without arguments in an ensure clause after its rescue clause" do
      let(:source) { <<~RUBY }
        class BasicObject
          def initialize = nil
        end
        class Object < BasicObject
          Primitive.native_def :show, function: :show, returns: nil, parameters: { value: Int }
        end
        class Exception
        end
        class StandardError < Exception
        end
        class Boom < StandardError
          def initialize
            @code = 4
          end
          def code = @code || 0
        end
        def again = Primitive.raise_exception
        def run(a, b)
          begin
            Primitive.raise_exception(Boom)
          rescue Boom
            show(1)
            Primitive.raise_exception if a
          ensure
            show(2)
            again if b
          end
        rescue Boom
          show(3)
        end
        run(true, true)
        run(false, false)
        run(false, true)
        show(4)
      RUBY

      let(:native_text) { <<~CPP }
        #include "main.native.hpp"
        #include "exception.hpp"
        #include <cstdio>
        void BareRuby::Object::show(int32_t value) {
          std::printf("%d %zu\\n", value, BareRuby::exception_top);
          std::fflush(stdout);
        }
      CPP

      let(:expected_output) { <<~TEXT }
        1 4
        2 4
        3 4
        1 4
        2 4
        1 4
        2 4
        terminate called after throwing an instance of 'BareRuby::aot::Boom_1*'
      TEXT

      it { expect(program_output({ **files, "native.cpp" => native_text })).to eq(expected_output) }
    end

    context "with an exception raised while another one is handled" do
      let(:fixture) { "exception_raised_while_another_one_is_handled" }

      let(:native_text) { <<~CPP }
        #include "main.native.hpp"
        #include "exception.hpp"
        #include <cstdio>
        void BareRuby::Object::show(int32_t value) {
          std::printf("%d %zu\\n", value, BareRuby::exception_top);
          std::fflush(stdout);
        }
      CPP

      let(:expected_output) { <<~TEXT }
        1 1
        terminate called after throwing an instance of 'BareRuby::aot::Boom_2*'
      TEXT

      it { is_expected.to eq(expected_source) }
      it { expect(program_output({ **files, "native.cpp" => native_text })).to eq(expected_output) }
    end

    context "with an exception created earlier that is raised while another one is handled" do
      let(:fixture) { "exception_created_earlier_and_raised_while_another_one_is_handled" }

      let(:native_text) { <<~CPP }
        #include "main.native.hpp"
        #include "exception.hpp"
        #include <cstdio>
        void BareRuby::Object::show(int32_t value) {
          std::printf("%d %zu\\n", value, BareRuby::exception_top);
          std::fflush(stdout);
        }
      CPP

      let(:expected_output) { <<~TEXT }
        1 1
        terminate called after throwing an instance of 'BareRuby::aot::Boom_2*'
      TEXT

      it { is_expected.to eq(expected_source) }
      it { expect(program_output({ **files, "native.cpp" => native_text })).to eq(expected_output) }
    end

    context "with exceptions that hold an array and a range of the method they leave" do
      let(:fixture) { "exceptions_that_hold_array_and_range_of_method_they_leave" }

      let(:native_text) { <<~CPP }
        #include "main.native.hpp"
        #include "exception.hpp"
        #include <cstdio>
        void BareRuby::Object::show(int32_t value) {
          std::printf("%d %zu\\n", value, BareRuby::exception_top);
          std::fflush(stdout);
        }
      CPP

      it { is_expected.to eq(expected_source) }
      it { expect(program_output({ **files, "native.cpp" => native_text })).to eq("5 0\n3 0\n") }
    end

    context "with a raise whose argument raises" do
      let(:fixture) { "raise_whose_argument_raises" }

      let(:native_text) { <<~CPP }
        #include "main.native.hpp"
        #include "exception.hpp"
        #include <cstdio>
        void BareRuby::Object::show(int32_t value) {
          std::printf("%d %zu\\n", value, BareRuby::exception_top);
          std::fflush(stdout);
        }
      CPP

      it { is_expected.to eq(expected_source) }
      it { expect(program_output({ **files, "native.cpp" => native_text })).to eq("4 0\n") }
    end
  end
end
