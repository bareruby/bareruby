# frozen_string_literal: true

require "tmpdir"
require_relative "../../../../../../support/cpp_compiler"

RSpec.describe BareRuby::Compiler::Pass::ASTIR::CreateCppSource do
  include CppCompiler

  describe "#run" do
    subject(:output) { program_output({ **files, "native.cpp" => native_text, "holder.cpp" => holder_text }) }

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
      end
      class Proc
        def call(...) = Primitive.proc_call(...)
      end
      class Array
        def [](index) = Primitive.array_element(index)
      end
      class Integer
        Primitive.native_def :+, function: :plus, returns: Int, parameters: { self: Int, other: Int }
        Primitive.native_def :<, function: :less, returns: Bool, parameters: { self: Int, other: Int }
      end
      class Holder
        Primitive.native_def :state, function: :state, returns: Int, parameters: { self: Holder }
      end
    RUBY
    let(:native_text) { <<~CPP }
      #include "main.native.hpp"
      #include <cstdio>
      void BareRuby::Object::show(int32_t value) { std::printf("%d\\n", value); }
      int32_t BareRuby::Integer::plus(int32_t value, int32_t other) { return value + other; }
      bool BareRuby::Integer::less(int32_t value, int32_t other) { return value < other; }
    CPP

    context "with an instance variable that keeps a lambda" do
      let(:program_text) { <<~RUBY }
        class Holder
          def initialize(action) = @action = action
          def run(number) = @action ? @action.call(number) : 0
        end
        holder = Holder.new(->(number) { number + 1 })
        show(holder.run(3))
        show(holder.state)
      RUBY
      let(:holder_text) { <<~CPP }
        #include "objects.hpp"
        namespace BareRuby::Holder {
        int32_t state(BareRuby::aot::Holder* self) { return self->action.literal != 0 ? 20 : 10; }
        }
      CPP

      let(:expected_objects) { <<~CPP }
        #pragma once
        #include <cstdint>
        #include "nilable.hpp"
        #include "proc.hpp"

        namespace BareRuby::aot {
        struct Holder {
          ::BareRuby::Proc action{};
        };
        }
      CPP

      it { is_expected.to eq("4\n20\n") }
      it { expect(files.fetch("objects.hpp")).to eq(expected_objects) }
    end

    context "with a block that captures a variable and is stored after a call of the native method" do
      let(:program_text) { <<~RUBY }
        class Holder
          def store(&action) = @action = action
          def run(number) = @action ? @action.call(number) : 0
        end
        holder = Holder.new
        show(holder.state)
        total = 5
        holder.store { |number| total += number }
        show(holder.run(3))
        show(total)
        show(holder.state)
      RUBY
      let(:holder_text) { <<~CPP }
        #include "objects.hpp"
        namespace BareRuby::Holder {
        int32_t state(BareRuby::aot::Holder* self) { return self->action.environment != nullptr ? 20 : 10; }
        }
      CPP

      it { is_expected.to eq("10\n8\n8\n20\n") }
    end

    context "with an assignment of a lambda that never runs" do
      let(:program_text) { <<~RUBY }
        class Holder
          def store(number)
            return number
            @action = -> { number }
          end
        end
        holder = Holder.new
        show(holder.store(3))
        show(holder.state)
      RUBY
      let(:holder_text) { <<~CPP }
        #include "objects.hpp"
        namespace BareRuby::Holder {
        int32_t state(BareRuby::aot::Holder* self) { return self->action.literal != 0 ? 20 : 10; }
        }
      CPP

      it { is_expected.to eq("3\n10\n") }
    end

    context "with an instance variable that keeps an array of arrays of lambdas" do
      let(:program_text) { <<~RUBY }
        class Holder
          def initialize(actions) = @actions = actions
          def run(row, column) = @actions ? @actions[row][column].call : 0
        end
        holder = Holder.new([[-> { 1 }, -> { 2 }], [-> { 3 }, -> { 4 }]])
        show(holder.run(0, 1))
        show(holder.run(1, 0))
        show(holder.state)
      RUBY
      let(:holder_text) { <<~CPP }
        #include "objects.hpp"
        namespace BareRuby::Holder {
        int32_t state(BareRuby::aot::Holder* self) {
          return self->actions->elements[1]->elements[0].literal != 0 ? 20 : 10;
        }
        }
      CPP

      it { is_expected.to eq("2\n3\n20\n") }
    end

    context "with a native class that keeps an instance of another one that keeps a lambda" do
      let(:program_text) { <<~RUBY }
        class Action
          Primitive.native_def :ready, function: :ready, returns: Bool, parameters: { self: Action }
          def initialize(body) = @body = body
          def run = @body ? @body.call : 0
        end
        class Holder
          def initialize(action) = @action = action
          def run = @action ? @action.run : 0
        end
        action = Action.new(-> { 6 })
        holder = Holder.new(action)
        show(holder.run)
        show(holder.state)
        show(action.ready ? 7 : 8)
      RUBY
      let(:holder_text) { <<~CPP }
        #include "objects.hpp"
        namespace BareRuby::Action {
        bool ready(BareRuby::aot::Action* self) { return self->body.literal != 0; }
        }
        namespace BareRuby::Holder {
        int32_t state(BareRuby::aot::Holder* self) { return self->action->body.literal != 0 ? 20 : 10; }
        }
      CPP

      it { is_expected.to eq("6\n20\n7\n") }
    end

    context "with a loop that moves the last object it creates and the variables that its lambda captures" do
      let(:program_text) { <<~RUBY }
        class Holder
          def initialize(action) = @action = action
          def run = @action ? @action.call : 0
        end
        def last(number)
          holder = nil
          while number < 5
            number += 1
            kept = number
            holder = Holder.new(-> { kept + 1 })
          end
          holder
        end
        holder = last(2)
        show(holder.run) if holder
        show(holder.state) if holder
      RUBY
      let(:holder_text) { <<~CPP }
        #include "objects.hpp"
        namespace BareRuby::Holder {
        int32_t state(BareRuby::aot::Holder* self) { return self->action.environment != nullptr ? 20 : 10; }
        }
      CPP

      it { is_expected.to eq("6\n20\n") }
    end
  end
end
