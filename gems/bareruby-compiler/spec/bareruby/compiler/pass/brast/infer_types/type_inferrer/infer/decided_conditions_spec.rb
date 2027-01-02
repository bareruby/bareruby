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
        Primitive.native_def :zero?, function: :zero, returns: Bool, parameters: { self: Int }
      end
    RUBY
    let(:program) { children(tree, :programs).fetch(0) }
    let(:scope) { children(program, :scope).fetch(0) }
    let(:if_node) { children(scope, :body).last }
    let(:true_side) { if_node[:blocks][:statements] }
    let(:false_side) { if_node[:blocks][:subsequent] }
    let(:loop_body) { children(scope, :body).last[:blocks][:statements] }
    let(:right_side) { children(scope, :body).last[:blocks][:right] }

    context "with an if whose condition calls a method whose body is true" do
      let(:program_text) { <<~RUBY }
        x = nil
        if x.nil? then 1 else 2 end
      RUBY

      it { expect(true_side[:reachable]).to be(true) }
      it { expect(false_side[:reachable]).to be(false) }
    end

    context "with an if whose condition calls a method whose body is false" do
      let(:program_text) { <<~RUBY }
        x = 1
        if x.nil? then 1 else 2 end
      RUBY

      it { expect(true_side[:reachable]).to be(false) }
      it { expect(false_side[:reachable]).to be(true) }
    end

    context "with an if whose condition calls a method whose body is false for a value and true for nil" do
      let(:program_text) { <<~RUBY }
        t = true
        x = (t ? 1 : nil)
        if x.nil? then 1 else 2 end
      RUBY

      it { expect(true_side[:reachable]).to be(true) }
      it { expect(false_side[:reachable]).to be(true) }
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
        x = (t ? 1 : nil)
        if x.object? then 1 else 2 end
      RUBY

      it { expect(true_side[:reachable]).to be(true) }
      it { expect(false_side[:reachable]).to be(false) }
    end

    context "with an if whose condition ends with a call of a method whose body is true" do
      let(:program_text) { <<~RUBY }
        x = nil
        if (1; x.nil?) then 1 else 2 end
      RUBY

      it { expect(true_side[:reachable]).to be(true) }
      it { expect(false_side[:reachable]).to be(false) }
    end

    context "with an if whose condition calls a method whose body calls another method" do
      let(:program_text) { <<~RUBY }
        class NilClass
          def blank? = nil?
        end
        x = nil
        if x.blank? then 1 else 2 end
      RUBY

      it { expect(true_side[:reachable]).to be(true) }
      it { expect(false_side[:reachable]).to be(true) }
    end

    context "with an if whose condition calls a method whose body is true and that only nil has" do
      let(:program_text) { <<~RUBY }
        class NilClass
          def none? = true
        end
        t = true
        x = (t ? 1 : nil)
        if x.none? then 1 else 2 end
      RUBY

      it { expect(true_side[:reachable]).to be(true) }
      it { expect(false_side[:reachable]).to be(true) }
    end

    context "with an if whose condition calls a native method" do
      let(:program_text) { <<~RUBY }
        x = 1
        if x.zero? then 1 else 2 end
      RUBY

      it { expect(true_side[:reachable]).to be(true) }
      it { expect(false_side[:reachable]).to be(true) }
    end

    context "with an if whose condition passes an argument to a method whose body is true" do
      let(:program_text) { <<~RUBY }
        class NilClass
          def same?(other) = true
        end
        x = nil
        if x.same?(1) then 1 else 2 end
      RUBY

      it { expect(true_side[:reachable]).to be(true) }
      it { expect(false_side[:reachable]).to be(true) }
    end

    context "with an if whose condition passes a block to a method whose body is true" do
      let(:program_text) { <<~RUBY }
        x = nil
        if x.nil? { 1 } then 1 else 2 end
      RUBY

      it { expect(true_side[:reachable]).to be(true) }
      it { expect(false_side[:reachable]).to be(true) }
    end

    context "with an if whose condition calls a method whose body is false with a safe navigation" do
      let(:program_text) { <<~RUBY }
        x = 1
        if x&.nil? then 1 else 2 end
      RUBY

      it { expect(true_side[:reachable]).to be(true) }
      it { expect(false_side[:reachable]).to be(true) }
    end

    context "with an if whose condition calls a method whose body is false without a receiver" do
      let(:program_text) { <<~RUBY }
        if nil? then 1 else 2 end
      RUBY

      it { expect(true_side[:reachable]).to be(true) }
      it { expect(false_side[:reachable]).to be(true) }
    end

    context "with an if whose condition calls a method whose body negates self on a receiver that is always falsy" do
      let(:program_text) { <<~RUBY }
        x = nil
        if !x then 1 else 2 end
      RUBY

      it { expect(true_side[:reachable]).to be(true) }
      it { expect(false_side[:reachable]).to be(false) }
    end

    context "with an if whose condition calls a method whose body negates self on a receiver that is always truthy" do
      let(:program_text) { <<~RUBY }
        x = 1
        if !x then 1 else 2 end
      RUBY

      it { expect(true_side[:reachable]).to be(false) }
      it { expect(false_side[:reachable]).to be(true) }
    end

    context "with an if whose condition calls a method whose body negates self on a receiver that may be nil" do
      let(:program_text) { <<~RUBY }
        t = true
        x = (t ? 1 : nil)
        if !x then 1 else 2 end
      RUBY

      it { expect(true_side[:reachable]).to be(true) }
      it { expect(false_side[:reachable]).to be(true) }
    end

    context "with an if whose condition negates a call of a method whose body is true" do
      let(:program_text) { <<~RUBY }
        x = nil
        if !x.nil? then 1 else 2 end
      RUBY

      it { expect(true_side[:reachable]).to be(false) }
      it { expect(false_side[:reachable]).to be(true) }
    end

    context "with an if whose condition negates a negation of a receiver that is always falsy" do
      let(:program_text) { <<~RUBY }
        x = nil
        if !!x then 1 else 2 end
      RUBY

      it { expect(true_side[:reachable]).to be(false) }
      it { expect(false_side[:reachable]).to be(true) }
    end

    context "with an if whose condition negates statements that end with a call of a method whose body is true" do
      let(:program_text) { <<~RUBY }
        x = nil
        if !(1; x.nil?) then 1 else 2 end
      RUBY

      it { expect(true_side[:reachable]).to be(false) }
      it { expect(false_side[:reachable]).to be(true) }
    end

    context "with an if whose condition calls a method of another name whose body negates self" do
      let(:program_text) { <<~RUBY }
        class BasicObject
          def none? = self ? false : true
        end
        x = nil
        if x.none? then 1 else 2 end
      RUBY

      it { expect(true_side[:reachable]).to be(true) }
      it { expect(false_side[:reachable]).to be(false) }
    end

    context "with an if whose condition calls ! on a receiver whose class defines it with the body false" do
      let(:program_text) { <<~RUBY }
        class NilClass
          def ! = false
        end
        x = nil
        if !x then 1 else 2 end
      RUBY

      it { expect(true_side[:reachable]).to be(false) }
      it { expect(false_side[:reachable]).to be(true) }
    end

    context "with an if whose condition calls a method whose body gives true for a truthy self" do
      let(:program_text) { <<~RUBY }
        class BasicObject
          def some? = self ? true : false
        end
        x = nil
        if x.some? then 1 else 2 end
      RUBY

      it { expect(true_side[:reachable]).to be(true) }
      it { expect(false_side[:reachable]).to be(true) }
    end

    context "with an if whose condition calls a method whose body negates self for a value and is true for nil" do
      let(:program_text) { <<~RUBY }
        class NilClass
          def ! = true
        end
        t = true
        x = (t ? 1 : nil)
        if !x then 1 else 2 end
      RUBY

      it { expect(true_side[:reachable]).to be(true) }
      it { expect(false_side[:reachable]).to be(true) }
    end

    context "with an if whose condition is an && of two calls that are always true" do
      let(:program_text) { <<~RUBY }
        x = nil
        y = nil
        if x.nil? && y.nil? then 1 else 2 end
      RUBY

      it { expect(true_side[:reachable]).to be(true) }
      it { expect(false_side[:reachable]).to be(false) }
    end

    context "with an if whose condition is an && of a call that is always true and one that is always false" do
      let(:program_text) { <<~RUBY }
        x = nil
        y = 1
        if x.nil? && y.nil? then 1 else 2 end
      RUBY

      it { expect(true_side[:reachable]).to be(false) }
      it { expect(false_side[:reachable]).to be(true) }
    end

    context "with an if whose condition is an && of a call that is always false and one that is always true" do
      let(:program_text) { <<~RUBY }
        x = 1
        y = nil
        if x.nil? && y.nil? then 1 else 2 end
      RUBY

      it { expect(true_side[:reachable]).to be(false) }
      it { expect(false_side[:reachable]).to be(true) }
    end

    context "with an if whose condition is an && of a call that is true or false and one that is always true" do
      let(:program_text) { <<~RUBY }
        t = true
        x = (t ? 1 : nil)
        y = nil
        if x.nil? && y.nil? then 1 else 2 end
      RUBY

      it { expect(true_side[:reachable]).to be(true) }
      it { expect(false_side[:reachable]).to be(true) }
    end

    context "with an if whose condition is an && of a variable that is always nil and an integer" do
      let(:program_text) { <<~RUBY }
        x = nil
        y = 1
        if x && y then 1 else 2 end
      RUBY

      it { expect(true_side[:reachable]).to be(false) }
      it { expect(false_side[:reachable]).to be(true) }
    end

    context "with an if whose condition is an && of an integer and a variable that is always nil" do
      let(:program_text) { <<~RUBY }
        x = 1
        y = nil
        if x && y then 1 else 2 end
      RUBY

      it { expect(true_side[:reachable]).to be(false) }
      it { expect(false_side[:reachable]).to be(true) }
    end

    context "with an if whose condition is an && of a variable that may be nil and a return" do
      let(:program_text) { <<~RUBY }
        t = true
        x = (t ? 1 : nil)
        if x && (return) then 1 else 2 end
      RUBY

      it { expect(true_side[:reachable]).to be(false) }
      it { expect(false_side[:reachable]).to be(true) }
    end

    context "with an if whose condition is an || of two calls that are always true" do
      let(:program_text) { <<~RUBY }
        x = nil
        y = nil
        if x.nil? || y.nil? then 1 else 2 end
      RUBY

      it { expect(true_side[:reachable]).to be(true) }
      it { expect(false_side[:reachable]).to be(false) }
    end

    context "with an if whose condition is an || of two calls that are always false" do
      let(:program_text) { <<~RUBY }
        x = 1
        y = 1
        if x.nil? || y.nil? then 1 else 2 end
      RUBY

      it { expect(true_side[:reachable]).to be(false) }
      it { expect(false_side[:reachable]).to be(true) }
    end

    context "with an if whose condition is an || of a call that is always false and one that is always true" do
      let(:program_text) { <<~RUBY }
        x = 1
        y = nil
        if x.nil? || y.nil? then 1 else 2 end
      RUBY

      it { expect(true_side[:reachable]).to be(true) }
      it { expect(false_side[:reachable]).to be(false) }
    end

    context "with an if whose condition is an || of a call that is true or false and one that is always false" do
      let(:program_text) { <<~RUBY }
        t = true
        x = (t ? 1 : nil)
        y = 1
        if x.nil? || y.nil? then 1 else 2 end
      RUBY

      it { expect(true_side[:reachable]).to be(true) }
      it { expect(false_side[:reachable]).to be(true) }
    end

    context "with an if whose condition is an || of a variable that is always nil and an integer" do
      let(:program_text) { <<~RUBY }
        x = nil
        y = 1
        if x || y then 1 else 2 end
      RUBY

      it { expect(true_side[:reachable]).to be(true) }
      it { expect(false_side[:reachable]).to be(false) }
    end

    context "with an if whose condition is an || of an integer and a variable that is always nil" do
      let(:program_text) { <<~RUBY }
        x = 1
        y = nil
        if x || y then 1 else 2 end
      RUBY

      it { expect(true_side[:reachable]).to be(true) }
      it { expect(false_side[:reachable]).to be(false) }
    end

    context "with an if whose condition is an && of a call that is always true and an || that is always true" do
      let(:program_text) { <<~RUBY }
        x = nil
        y = 1
        z = nil
        if x.nil? && (y.nil? || z.nil?) then 1 else 2 end
      RUBY

      it { expect(true_side[:reachable]).to be(true) }
      it { expect(false_side[:reachable]).to be(false) }
    end

    context "with an if whose condition is a negation of an && of a variable that is always nil and an integer" do
      let(:program_text) { <<~RUBY }
        x = nil
        y = 1
        if !(x && y) then 1 else 2 end
      RUBY

      it { expect(true_side[:reachable]).to be(true) }
      it { expect(false_side[:reachable]).to be(false) }
    end

    context "with a while whose condition calls a method whose body is false" do
      let(:program_text) { <<~RUBY }
        x = 1
        while x.nil? do 1 end
      RUBY

      it { expect(loop_body[:reachable]).to be(false) }
    end

    context "with a while whose condition calls a method whose body is true" do
      let(:program_text) { <<~RUBY }
        x = nil
        while x.nil? do break end
      RUBY

      it { expect(loop_body[:reachable]).to be(true) }
    end

    context "with a while whose condition is an && of a variable that is always nil and an integer" do
      let(:program_text) { <<~RUBY }
        x = nil
        y = 1
        while x && y do 1 end
      RUBY

      it { expect(loop_body[:reachable]).to be(false) }
    end

    context "with an until whose condition calls a method whose body is true" do
      let(:program_text) { <<~RUBY }
        x = nil
        until x.nil? do 1 end
      RUBY

      it { expect(loop_body[:reachable]).to be(false) }
    end

    context "with an until whose condition calls a method whose body is false" do
      let(:program_text) { <<~RUBY }
        x = 1
        until x.nil? do break end
      RUBY

      it { expect(loop_body[:reachable]).to be(true) }
    end

    context "with an until whose condition is an || of an integer and a variable that is always nil" do
      let(:program_text) { <<~RUBY }
        x = 1
        y = nil
        until x || y do 1 end
      RUBY

      it { expect(loop_body[:reachable]).to be(false) }
    end

    context "with an && whose left side calls a method whose body is true" do
      let(:program_text) { <<~RUBY }
        x = nil
        y = nil
        x.nil? && y.nil?
      RUBY

      it { expect(right_side[:reachable]).to be(true) }
    end

    context "with an && whose left side calls a method whose body is false" do
      let(:program_text) { <<~RUBY }
        x = 1
        y = nil
        x.nil? && y.nil?
      RUBY

      it { expect(right_side[:reachable]).to be(false) }
    end

    context "with an && whose left side is an && of a variable that is always nil and an integer" do
      let(:program_text) { <<~RUBY }
        x = nil
        y = 1
        z = 2
        (x && y) && z
      RUBY

      it { expect(right_side[:reachable]).to be(false) }
    end

    context "with an || whose left side calls a method whose body is false" do
      let(:program_text) { <<~RUBY }
        x = 1
        y = nil
        x.nil? || y.nil?
      RUBY

      it { expect(right_side[:reachable]).to be(true) }
    end

    context "with an || whose left side calls a method whose body is true" do
      let(:program_text) { <<~RUBY }
        x = nil
        y = nil
        x.nil? || y.nil?
      RUBY

      it { expect(right_side[:reachable]).to be(false) }
    end

    context "with an || whose left side is an || of an integer and a variable that is always nil" do
      let(:program_text) { <<~RUBY }
        x = 1
        y = nil
        z = 2
        (x || y) || z
      RUBY

      it { expect(right_side[:reachable]).to be(false) }
    end
  end
end
