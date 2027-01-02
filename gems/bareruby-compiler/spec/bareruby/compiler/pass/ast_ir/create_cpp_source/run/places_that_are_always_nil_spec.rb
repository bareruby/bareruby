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

    let(:core_text) { <<~'RUBY' }
      class BasicObject
        def initialize = nil
      end
      class Object < BasicObject
        Primitive.native_def :show, function: :show, returns: nil, parameters: { text: String }
      end
      class Class
        def new(...) = Primitive.new_instance(...)
      end
      class NilClass
      end
      class String
      end
      class Integer
        Primitive.native_def :to_s, function: :digit, returns: String, parameters: { self: Int }
        Primitive.native_def :+, function: :plus, returns: Int, parameters: { self: Int, other: Int }
        Primitive.native_def :<, function: :less, returns: Bool, parameters: { self: Int, other: Int }
      end
      class Array
        def [](index) = Primitive.array_element(index)
      end
      class Range
        def begin = @begin
        def end = @end
      end
      class Label
        attr_accessor :text
      end
      class Box
        attr_accessor :item
        def initialize(item) = @item = item
      end
      def name(n) = "m#{n}"
      $label = Label.new
      text = $label.text
      text = nil
    RUBY
    let(:native_text) { <<~CPP }
      #include "main.native.hpp"
      #include <cstdio>
      void BareRuby::Object::show(BareRuby::String* text) {
        std::fwrite(text->bytes, 1, text->length, stdout);
        std::printf("\\n");
      }
      BareRuby::String* BareRuby::Integer::digit(int32_t value) {
        static const char digits[] = "0123456789";
        static BareRuby::String texts[10];
        texts[value] = {digits + value, 1};
        return &texts[value];
      }
      int32_t BareRuby::Integer::plus(int32_t value, int32_t other) { return value + other; }
      bool BareRuby::Integer::less(int32_t value, int32_t other) { return value < other; }
    CPP

    context "with an instance variable that is always nil" do
      let(:program_text) { <<~RUBY }
        box = Box.new(text)
        i = 0
        while i < 3
          i = i + 1
          earlier = $label.text
          $label.text = name(i)
          show(earlier || "none")
          show(box.item || "nil")
        end
      RUBY

      it { is_expected.to eq("none\nnil\nm1\nnil\nm2\nnil\n") }
    end

    context "with an instance variable that leads through another one that is always nil" do
      let(:program_text) { <<~RUBY }
        class Outer
          attr_reader :box
          def initialize(box) = @box = box
        end
        box = Box.new($label.text)
        box = nil
        outer = Outer.new(box)
        i = 0
        while i < 3
          i = i + 1
          earlier = $label.text
          $label.text = name(i)
          show(earlier || "none")
          show(outer.box ? "box" : "nil")
        end
      RUBY

      it { is_expected.to eq("none\nnil\nm1\nnil\nm2\nnil\n") }
    end

    context "with an instance variable of the main object that is always nil" do
      let(:program_text) { <<~RUBY }
        @kept = text
        i = 0
        while i < 3
          i = i + 1
          earlier = $label.text
          $label.text = name(i)
          show(earlier || "none")
          show(@kept || "nil")
        end
      RUBY

      it { is_expected.to eq("none\nnil\nm1\nnil\nm2\nnil\n") }
    end

    context "with an instance variable of a class that is always nil" do
      let(:program_text) { <<~RUBY }
        class Keeper
          def self.keep(text) = @kept = text
          def self.kept = @kept
        end
        Keeper.keep(text)
        i = 0
        while i < 3
          i = i + 1
          earlier = $label.text
          $label.text = name(i)
          show(earlier || "none")
          show(Keeper.kept || "nil")
        end
      RUBY

      it { is_expected.to eq("none\nnil\nm1\nnil\nm2\nnil\n") }
    end

    context "with a class variable that is always nil" do
      let(:program_text) { <<~RUBY }
        class Keeper
          @@kept = nil
          def self.keep(text) = @@kept = text
          def self.kept = @@kept
        end
        Keeper.keep(text)
        i = 0
        while i < 3
          i = i + 1
          earlier = $label.text
          $label.text = name(i)
          show(earlier || "none")
          show(Keeper.kept || "nil")
        end
      RUBY

      it { is_expected.to eq("none\nnil\nm1\nnil\nm2\nnil\n") }
    end

    context "with a global variable that is always nil" do
      let(:program_text) { <<~RUBY }
        box = Box.new($label.text)
        box = nil
        $kept = box
        i = 0
        while i < 3
          i = i + 1
          earlier = $label.text
          $label.text = name(i)
          show(earlier || "none")
          show($kept ? "box" : "nil")
        end
      RUBY

      it { is_expected.to eq("none\nnil\nm1\nnil\nm2\nnil\n") }
    end

    context "with a constant that is always nil" do
      let(:program_text) { <<~RUBY }
        KEPT = text
        i = 0
        while i < 3
          i = i + 1
          earlier = $label.text
          $label.text = name(i)
          show(earlier || "none")
          show(KEPT || "nil")
        end
      RUBY

      it { is_expected.to eq("none\nnil\nm1\nnil\nm2\nnil\n") }
    end

    context "with a local variable that is always nil" do
      let(:program_text) { <<~RUBY }
        kept = text
        i = 0
        while i < 3
          i = i + 1
          earlier = $label.text
          $label.text = name(i)
          show(earlier || "none")
          show(kept || "nil")
        end
      RUBY

      it { is_expected.to eq("none\nnil\nm1\nnil\nm2\nnil\n") }
    end

    context "with an element of an array that is always nil" do
      let(:program_text) { <<~RUBY }
        $kept = [text]
        i = 0
        while i < 3
          i = i + 1
          earlier = $label.text
          $label.text = name(i)
          show(earlier || "none")
          show($kept[0] || "nil")
        end
      RUBY

      it { is_expected.to eq("none\nnil\nm1\nnil\nm2\nnil\n") }
    end

    context "with the beginning of a range that is always nil" do
      let(:program_text) { <<~RUBY }
        $kept = (text..2)
        i = 0
        while i < 3
          i = i + 1
          earlier = $label.text
          $label.text = name(i)
          show(earlier || "none")
          show($kept.begin || "nil")
        end
      RUBY

      it { is_expected.to eq("none\nnil\nm1\nnil\nm2\nnil\n") }
    end

    context "with the end of a range that is always nil" do
      let(:program_text) { <<~RUBY }
        $kept = (1..text)
        i = 0
        while i < 3
          i = i + 1
          earlier = $label.text
          $label.text = name(i)
          show(earlier || "none")
          show($kept.end || "nil")
        end
      RUBY

      it { is_expected.to eq("none\nnil\nm1\nnil\nm2\nnil\n") }
    end

    context "with the self of a method of nil that a receiver that can be nil calls" do
      let(:program_text) { <<~RUBY }
        class Label
          def replace = nil
        end
        class NilClass
          def replace
            i = 0
            while i < 3
              i = i + 1
              earlier = $label.text
              $label.text = name(i)
              show(earlier || "none")
              show(self ? "label" : "nil")
            end
          end
        end
        receiver = 1 < 0 ? $label : nil
        receiver.replace
      RUBY

      it { is_expected.to eq("none\nnil\nm1\nnil\nm2\nnil\n") }
    end
  end
end
