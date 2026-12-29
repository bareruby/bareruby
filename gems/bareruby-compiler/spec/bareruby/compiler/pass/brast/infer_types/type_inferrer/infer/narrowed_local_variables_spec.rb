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

    let(:created_ast) { BareRuby::Compiler::Pass::ASTIR::CreateBareRubyAST.new("main.rb").run.result }
    let(:bareruby_ast) { BareRuby::Compiler::Pass::BRAST::DesugarBareRubyAST.new(created_ast).run.result }
    let(:root) { bareruby_ast.root }
    let(:definitions) { BareRuby::Compiler::Pass::BRAST::InferTypes::DefinitionCollector.new(root).collect }

    let(:core_text) { <<~RUBY }
      class BasicObject
        def ! = self ? false : true
      end
      module Kernel
        def nil? = false
      end
      class Object < BasicObject
        include Kernel
      end
      class NilClass
        def nil? = true
      end
      class Bool
      end
      class Integer
        Primitive.native_def :+, function: :plus, returns: Int, parameters: { self: Int, other: Int }
      end
      class Proc
        def call = Primitive.proc_call
      end
    RUBY
    let(:program) { children(tree, :programs).fetch(0) }
    let(:scope) { children(program, :scope).fetch(0) }
    let(:variable_types) { children(scope, :variables).to_h { [it[:fields][:name], it[:fields][:type]] } }

    context "with an if whose condition reads a variable that may be nil" do
      let(:program_text) { <<~RUBY }
        t = true
        a = (t ? 1 : nil)
        if a
          b = a
        else
          c = a
        end
        d = a
      RUBY

      it { expect(variable_types[:b]).to eq(:Int32) }
      it { expect(variable_types[:c]).to eq(:nil) }
      it { expect(variable_types[:d]).to eq(:Int32?) }
    end

    context "with an unless whose condition reads a variable that may be nil" do
      let(:program_text) { <<~RUBY }
        t = true
        a = (t ? 1 : nil)
        unless a
          b = a
        else
          c = a
        end
      RUBY

      it { expect(variable_types[:b]).to eq(:nil) }
      it { expect(variable_types[:c]).to eq(:Int32) }
    end

    context "with a conditional operator whose condition reads a variable that may be nil" do
      let(:program_text) { <<~RUBY }
        t = true
        a = (t ? 1 : nil)
        b = a ? a : 0
      RUBY

      it { expect(variable_types[:b]).to eq(:Int32) }
    end

    context "with a method that returns unless its parameter that may be nil is truthy" do
      let(:program_text) { <<~RUBY }
        def value(a)
          return 0 unless a
          a
        end
        t = true
        b = value(t ? 1 : nil)
      RUBY

      it { expect(variable_types[:b]).to eq(:Int32) }
    end

    context "with an if whose condition ends with a read of a variable that may be nil" do
      let(:program_text) { <<~RUBY }
        t = true
        a = (t ? 1 : nil)
        if (1; a)
          b = a
        else
          c = a
        end
      RUBY

      it { expect(variable_types[:b]).to eq(:Int32) }
      it { expect(variable_types[:c]).to eq(:nil) }
    end

    context "with an if whose condition reads a variable that may be true, false or nil" do
      let(:program_text) { <<~RUBY }
        t = true
        a = (t ? true : nil)
        if a
          b = a
        else
          c = a
        end
      RUBY

      it { expect(variable_types[:b]).to eq(:Bool) }
      it { expect(variable_types[:c]).to eq(:Bool?) }
    end

    context "with an if whose condition reads a variable that is never nil" do
      let(:program_text) { <<~RUBY }
        a = 1
        if a
          b = a
        else
          c = a
        end
      RUBY

      it { expect(variable_types[:b]).to eq(:Int32) }
      it { expect(variable_types[:c]).to eq(:Int32) }
    end

    context "with an if whose condition reads a variable that a lambda assigns nil to" do
      let(:program_text) { <<~RUBY }
        t = true
        a = (t ? 1 : nil)
        clear = -> { a = nil }
        if a
          clear.call
          b = a
        end
      RUBY

      it { expect(variable_types[:b]).to eq(:Int32?) }
    end

    context "with a call on a variable that may be nil in the truthy side of an if that reads it" do
      let(:program_text) { <<~RUBY }
        t = true
        a = (t ? 1 : nil)
        b = a + 1 if a
      RUBY

      let(:addition) { nodes_of_kind(scope, :call).find { it[:fields][:name] == :+ } }

      it { expect(addition[:fields][:nil_failure_class]).to be_nil }
    end

    context "with a while whose condition reads a variable that may be nil" do
      let(:program_text) { <<~RUBY }
        t = true
        a = (t ? 1 : nil)
        while a
          b = a
          a = nil
        end
        c = a
      RUBY

      it { expect(variable_types[:b]).to eq(:Int32) }
      it { expect(variable_types[:c]).to eq(:nil) }
    end

    context "with an until whose condition reads a variable that may be nil" do
      let(:program_text) { <<~RUBY }
        t = true
        a = (t ? 1 : nil)
        until a
          b = a
          a = 1
        end
        c = a
      RUBY

      it { expect(variable_types[:b]).to eq(:nil) }
      it { expect(variable_types[:c]).to eq(:Int32) }
    end

    context "with a while whose condition reads a variable that may be nil and whose body breaks" do
      let(:program_text) { <<~RUBY }
        t = true
        a = (t ? 1 : nil)
        while a
          break if t
          a = nil
        end
        c = a
      RUBY

      it { expect(variable_types[:c]).to eq(:Int32?) }
    end

    context "with an && whose left side reads a variable that may be nil" do
      let(:program_text) { <<~RUBY }
        t = true
        a = (t ? 1 : nil)
        a && (b = a)
      RUBY

      it { expect(variable_types[:b]).to eq(:Int32) }
    end

    context "with an || whose left side reads a variable that may be nil" do
      let(:program_text) { <<~RUBY }
        t = true
        a = (t ? 1 : nil)
        a || (b = a)
      RUBY

      it { expect(variable_types[:b]).to eq(:nil) }
    end

    context "with an if whose condition is an && of two variables that may be nil" do
      let(:program_text) { <<~RUBY }
        t = true
        a = (t ? 1 : nil)
        b = (t ? 2 : nil)
        if a && b
          c = a
          d = b
        else
          e = a
          f = b
        end
      RUBY

      it { expect(variable_types[:c]).to eq(:Int32) }
      it { expect(variable_types[:d]).to eq(:Int32) }
      it { expect(variable_types[:e]).to eq(:Int32?) }
      it { expect(variable_types[:f]).to eq(:Int32?) }
    end

    context "with an if whose condition is an || of two variables that may be nil" do
      let(:program_text) { <<~RUBY }
        t = true
        a = (t ? 1 : nil)
        b = (t ? 2 : nil)
        if a || b
          c = a
          d = b
        else
          e = a
          f = b
        end
      RUBY

      it { expect(variable_types[:c]).to eq(:Int32?) }
      it { expect(variable_types[:d]).to eq(:Int32?) }
      it { expect(variable_types[:e]).to eq(:nil) }
      it { expect(variable_types[:f]).to eq(:nil) }
    end

    context "with an or-assignment to a variable that may be nil" do
      let(:program_text) { <<~RUBY }
        t = true
        a = (t ? 1 : nil)
        a ||= 2
        b = a
      RUBY

      it { expect(variable_types[:b]).to eq(:Int32) }
    end

    context "with an || whose left side reads a variable that may be nil and whose right side returns" do
      let(:program_text) { <<~RUBY }
        t = true
        a = (t ? 1 : nil)
        a || (return)
        b = a
      RUBY

      it { expect(variable_types[:b]).to eq(:Int32) }
    end

    context "with an && whose left side reads a variable that may be nil and whose right side returns" do
      let(:program_text) { <<~RUBY }
        t = true
        a = (t ? 1 : nil)
        a && (return)
        b = a
      RUBY

      it { expect(variable_types[:b]).to eq(:nil) }
    end

    context "with an or-assignment to a variable that nothing assigned before" do
      let(:program_text) { <<~RUBY }
        a ||= 1
        b = a
      RUBY

      it { expect(variable_types[:b]).to eq(:Int32) }
    end

    context "with an and-assignment of nil to a variable that is never nil" do
      let(:program_text) { <<~RUBY }
        a = 1
        a &&= nil
        b = a
      RUBY

      it { expect(variable_types[:b]).to eq(:nil) }
    end

    context "with an if whose condition is an or-assignment of a value that may be nil" do
      let(:program_text) { <<~RUBY }
        t = true
        a = (t ? 1 : nil)
        if a ||= (t ? 2 : nil)
          b = a
        else
          c = a
        end
      RUBY

      it { expect(variable_types[:b]).to eq(:Int32) }
      it { expect(variable_types[:c]).to eq(:nil) }
    end

    context "with an || whose right side assigns to another variable than its left side reads" do
      let(:program_text) { <<~RUBY }
        a = nil
        a || (b = 1)
        c = b
      RUBY

      it { expect(variable_types[:c]).to eq(:Int32?) }
    end

    context "with an if whose condition assigns a value that may be nil to a variable" do
      let(:program_text) { <<~RUBY }
        t = true
        if (a = (t ? 1 : nil))
          b = a
        else
          c = a
        end
      RUBY

      it { expect(variable_types[:b]).to eq(:Int32) }
      it { expect(variable_types[:c]).to eq(:nil) }
    end

    context "with a while whose condition assigns a value that may be nil to a variable" do
      let(:program_text) { <<~RUBY }
        def take(c) = c ? 1 : nil
        t = true
        while (a = take(t))
          b = a
          t = false
        end
        c = a
      RUBY

      it { expect(variable_types[:b]).to eq(:Int32) }
      it { expect(variable_types[:c]).to eq(:nil) }
    end

    context "with an if whose condition is an && of two assignments of values that may be nil" do
      let(:program_text) { <<~RUBY }
        t = true
        if (a = (t ? 1 : nil)) && (b = (t ? 2 : nil))
          c = a
          d = b
        end
      RUBY

      it { expect(variable_types[:c]).to eq(:Int32) }
      it { expect(variable_types[:d]).to eq(:Int32) }
    end

    context "with an if whose condition assigns a value that may be nil to a global variable" do
      let(:program_text) { <<~RUBY }
        t = true
        if ($a = (t ? 1 : nil))
          b = $a
        end
      RUBY

      it { expect(variable_types[:b]).to eq(:Int32?) }
    end

    context "with an if whose condition calls a method whose body is false for a value and true for nil" do
      let(:program_text) { <<~RUBY }
        t = true
        a = (t ? 1 : nil)
        if a.nil?
          b = a
        else
          c = a
        end
      RUBY

      it { expect(variable_types[:b]).to eq(:nil) }
      it { expect(variable_types[:c]).to eq(:Int32) }
    end

    context "with an if whose condition calls such a method on a variable that may be true, false or nil" do
      let(:program_text) { <<~RUBY }
        t = true
        a = (t ? true : nil)
        if a.nil?
          b = a
        else
          c = a
        end
      RUBY

      it { expect(variable_types[:b]).to eq(:nil) }
      it { expect(variable_types[:c]).to eq(:Bool) }
    end

    context "with an if whose condition calls a method whose body is true for a value and false for nil" do
      let(:program_text) { <<~RUBY }
        module Kernel
          def present? = true
        end
        class NilClass
          def present? = false
        end
        t = true
        a = (t ? 1 : nil)
        if a.present?
          b = a
        else
          c = a
        end
      RUBY

      it { expect(variable_types[:b]).to eq(:Int32) }
      it { expect(variable_types[:c]).to eq(:nil) }
    end

    context "with an if whose condition calls nil? where a program defines it with the body true for an integer" do
      let(:program_text) { <<~RUBY }
        class Integer
          def nil? = true
        end
        class NilClass
          def nil? = false
        end
        t = true
        a = (t ? 1 : nil)
        if a.nil?
          b = a
        else
          c = a
        end
      RUBY

      it { expect(variable_types[:b]).to eq(:Int32) }
      it { expect(variable_types[:c]).to eq(:nil) }
    end

    context "with an if whose condition calls a method whose body for nil calls another method" do
      let(:program_text) { <<~RUBY }
        module Kernel
          def blank? = false
        end
        class NilClass
          def blank? = nil?
        end
        t = true
        a = (t ? 1 : nil)
        if a.blank?
          b = a
        else
          c = a
        end
      RUBY

      it { expect(variable_types[:b]).to eq(:Int32?) }
      it { expect(variable_types[:c]).to eq(:Int32?) }
    end

    context "with an if whose condition calls a method whose body is true for a value and for nil" do
      let(:program_text) { <<~RUBY }
        module Kernel
          def object? = true
        end
        class NilClass
          def object? = true
        end
        t = true
        a = (t ? 1 : nil)
        if a.object?
          b = a
        else
          c = a
        end
      RUBY

      it { expect(variable_types[:b]).to eq(:Int32?) }
      it { expect(variable_types[:c]).to eq(:Int32?) }
    end

    context "with an if whose condition calls a method whose body is true for nil on a global variable" do
      let(:program_text) { <<~RUBY }
        t = true
        $a = (t ? 1 : nil)
        if $a.nil?
          b = $a
        else
          c = $a
        end
      RUBY

      it { expect(variable_types[:b]).to eq(:Int32?) }
      it { expect(variable_types[:c]).to eq(:Int32?) }
    end

    context "with an if whose condition negates a variable that may be nil" do
      let(:program_text) { <<~RUBY }
        t = true
        a = (t ? 1 : nil)
        if !a
          b = a
        else
          c = a
        end
      RUBY

      it { expect(variable_types[:b]).to eq(:nil) }
      it { expect(variable_types[:c]).to eq(:Int32) }
    end

    context "with an if whose condition negates a call of nil? on a variable that may be nil" do
      let(:program_text) { <<~RUBY }
        t = true
        a = (t ? 1 : nil)
        if !a.nil?
          b = a
        else
          c = a
        end
      RUBY

      it { expect(variable_types[:b]).to eq(:Int32) }
      it { expect(variable_types[:c]).to eq(:nil) }
    end

    context "with an if whose condition negates a negation of a variable that may be nil" do
      let(:program_text) { <<~RUBY }
        t = true
        a = (t ? 1 : nil)
        if !!a
          b = a
        else
          c = a
        end
      RUBY

      it { expect(variable_types[:b]).to eq(:Int32) }
      it { expect(variable_types[:c]).to eq(:nil) }
    end

    context "with an if whose condition negates statements that end with a variable that may be nil" do
      let(:program_text) { <<~RUBY }
        t = true
        a = (t ? 1 : nil)
        if !(1; a)
          b = a
        else
          c = a
        end
      RUBY

      it { expect(variable_types[:b]).to eq(:nil) }
      it { expect(variable_types[:c]).to eq(:Int32) }
    end

    context "with an if whose condition negates an && of two variables that may be nil" do
      let(:program_text) { <<~RUBY }
        t = true
        a = (t ? 1 : nil)
        b = (t ? 2 : nil)
        if !(a && b)
          c = a
          d = b
        else
          e = a
          f = b
        end
      RUBY

      it { expect(variable_types[:c]).to eq(:Int32?) }
      it { expect(variable_types[:d]).to eq(:Int32?) }
      it { expect(variable_types[:e]).to eq(:Int32) }
      it { expect(variable_types[:f]).to eq(:Int32) }
    end

    context "with a return under a negation of a variable that may be nil" do
      let(:program_text) { <<~RUBY }
        t = true
        a = (t ? 1 : nil)
        return if !a
        b = a
      RUBY

      it { expect(variable_types[:b]).to eq(:Int32) }
    end

    context "with a while whose condition negates a call of nil? on a variable that may be nil" do
      let(:program_text) { <<~RUBY }
        t = true
        a = (t ? 1 : nil)
        while !a.nil?
          b = a
          a = nil
        end
        c = a
      RUBY

      it { expect(variable_types[:b]).to eq(:Int32) }
      it { expect(variable_types[:c]).to eq(:nil) }
    end

    context "with an if whose condition calls a method of another name whose body negates self" do
      let(:program_text) { <<~RUBY }
        class BasicObject
          def none? = self ? false : true
        end
        t = true
        a = (t ? 1 : nil)
        if a.none?
          b = a
        else
          c = a
        end
      RUBY

      it { expect(variable_types[:b]).to eq(:nil) }
      it { expect(variable_types[:c]).to eq(:Int32) }
    end

    context "with an if whose condition calls ! where a program defines it with the body true for nil" do
      let(:program_text) { <<~RUBY }
        class NilClass
          def ! = true
        end
        t = true
        a = (t ? 1 : nil)
        if !a
          b = a
        else
          c = a
        end
      RUBY

      it { expect(variable_types[:b]).to eq(:Int32?) }
      it { expect(variable_types[:c]).to eq(:Int32?) }
    end
  end
end
