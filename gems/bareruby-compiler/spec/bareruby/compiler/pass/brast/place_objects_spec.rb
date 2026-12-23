# frozen_string_literal: true

require "tmpdir"
require_relative "../../../../support/brast_tree"

RSpec.describe BareRuby::Compiler::Pass::BRAST::PlaceObjects do
  include BrastTree

  def region_declarations(node, name)
    children(node, name).take_while { it.fetch(:kind) == :variable_definition }
  end

  def region_of(site)
    include(id: site.fetch(:fields).fetch(:region), fields: { name: nil, type: :Rect })
  end

  describe "#run" do
    subject(:pass) { described_class.new(bareruby_ast).run }

    around { |example| Dir.mktmpdir { |directory| Dir.chdir(directory) { example.run } } }

    before { File.write("main.rb", source) }

    let(:created_ast) { BareRuby::Compiler::Pass::ASTIR::CreateBareRubyAST.new("main.rb").run.result }
    let(:desugared_ast) { BareRuby::Compiler::Pass::BRAST::DesugarBareRubyAST.new(created_ast).run.result }
    let(:inferred_ast) { BareRuby::Compiler::Pass::BRAST::InferTypes.new(desugared_ast).run.result }
    let(:inlined_ast) { BareRuby::Compiler::Pass::BRAST::InlineBlocks.new(inferred_ast).run.result }
    let(:bareruby_ast) { BareRuby::Compiler::Pass::BRAST::ConvertSymbolsToIDs.new(inlined_ast).run.result }
    let(:prelude) { <<~RUBY }
      class BasicObject
      end
      class Object < BasicObject
      end
      class Class
        def new(...) = Primitive.new_instance(...)
      end
      class Rect
        def initialize(w, h)
          @w = w
          @h = h
        end
        def w = @w
        def wide? = true
      end
      def take(value) = true
    RUBY

    let(:tree) { pass.result.to_tree }
    let(:calls) { nodes_of_kind(tree, :call) }
    let(:sites) { calls.select { it.fetch(:fields).fetch(:name) == :new } }
    let(:program_scope) { children(children(tree, :programs).fetch(0), :scope).fetch(0) }

    context "with an object read in the whole method and one read only in the body of an if" do
      let(:source) { <<~RUBY }
        #{prelude}def area
          r = Rect.new(2, 3)
          if r.wide?
            s = Rect.new(4, 1)
            s.w
          end
          r.w
        end
        area
      RUBY

      let(:area) { nodes_of_kind(tree, :method_definition).find { it.fetch(:fields).fetch(:name) == :area } }
      let(:area_scope) { children(area, :body).fetch(0) }
      let(:if_node) { nodes_of_kind(tree, :if).fetch(0) }

      it { expect(region_declarations(area_scope, :body)).to match([region_of(sites.fetch(0))]) }
      it { expect(region_declarations(if_node, :statements)).to match([region_of(sites.fetch(1))]) }
      it { expect((calls - sites).map { it.fetch(:fields).fetch(:region) }).to all(be_nil) }
    end

    context "with two objects read in the same chain" do
      let(:source) { <<~RUBY }
        #{prelude}r = Rect.new(2, 3)
        s = Rect.new(4, 1)
        r.w
        s.w
      RUBY

      it { expect(region_declarations(program_scope, :body)).to match(sites.map { region_of(it) }) }
    end

    context "with an object that a second variable also refers to" do
      let(:source) { <<~RUBY }
        #{prelude}s = nil
        if true
          r = Rect.new(2, 3)
          s = r
        end
        s
        nil
      RUBY

      it { expect(region_declarations(program_scope, :body)).to match([region_of(sites.fetch(0))]) }
    end

    context "with an object that is only the receiver of a call in an argument" do
      let(:source) { <<~RUBY }
        #{prelude}take(Rect.new(1, 2).w)
      RUBY

      let(:take) { calls.find { it.fetch(:fields).fetch(:name) == :take } }
      let(:argument) { children(take, :arguments).fetch(0) }

      it { expect(region_declarations(argument, :value)).to match([region_of(sites.fetch(0))]) }
    end

    context "with an object discarded before the last statement of a branch" do
      let(:source) { <<~RUBY }
        #{prelude}flag = true
        if flag
          Rect.new(1, 2)
          nil
        end
      RUBY

      let(:if_node) { nodes_of_kind(tree, :if).fetch(0) }

      it { expect(region_declarations(if_node, :statements)).to match([region_of(sites.fetch(0))]) }
    end

    context "with an object at the end of the body of each kind of conditional loop" do
      let(:source) { <<~RUBY }
        #{prelude}flag = true
        while flag
          Rect.new(1, 2)
        end
        until flag
          Rect.new(3, 4)
        end
      RUBY

      let(:loops) { %i[while until].map { nodes_of_kind(tree, it).fetch(0) } }
      let(:declarations) { loops.flat_map { region_declarations(it, :statements) } }

      it { expect(declarations).to match(sites.map { region_of(it) }) }
    end

    context "with an object as the condition of an if whose value a variable takes" do
      let(:source) { <<~RUBY }
        #{prelude}x = if Rect.new(1, 2) then 1 else 2 end
        x
      RUBY

      let(:write) { nodes_of_kind(program_scope, :write).last }

      it { expect(region_declarations(write, :value)).to match([region_of(sites.fetch(0))]) }
    end

    context "with an object as the condition of each kind of conditional loop whose value a variable takes" do
      let(:source) { <<~RUBY }
        #{prelude}flag = true
        x = while Rect.new(1, 2)
          break 1 if flag
        end
        y = until Rect.new(3, 4)
          break 1 if flag
        end
        x
        y
      RUBY

      let(:writes) { nodes_of_kind(program_scope, :write).last(2) }
      let(:declarations) { writes.flat_map { region_declarations(it, :value) } }

      it { expect(declarations).to match(sites.map { region_of(it) }) }
    end

    context "with an object as the subject of a case whose value a variable takes" do
      let(:source) { <<~RUBY }
        #{prelude}x = case Rect.new(1, 2) when nil then 1 else 2 end
        x
      RUBY

      let(:write) { nodes_of_kind(program_scope, :write).last }

      it { expect(region_declarations(write, :value)).to match([region_of(sites.fetch(0))]) }
    end

    context "with objects as the conditions of a case without a subject whose value a variable takes" do
      let(:source) { <<~RUBY }
        #{prelude}x = case when Rect.new(1, 2), Rect.new(3, 4) then 1 else 2 end
        x
      RUBY

      let(:case_node) { nodes_of_kind(tree, :case).fetch(0) }

      it { expect(region_declarations(case_node, :conditions)).to match(sites.map { region_of(it) }) }
    end

    context "with an object in each branch of an if whose value a variable takes" do
      let(:source) { <<~RUBY }
        #{prelude}flag = true
        r = if flag then Rect.new(1, 2) else Rect.new(3, 4) end
        r.w
      RUBY

      it { expect(region_declarations(program_scope, :body)).to match(sites.map { region_of(it) }) }
    end

    context "with an object in each branch of a case whose value a variable takes" do
      let(:source) { <<~RUBY }
        #{prelude}flag = true
        r = case
            when flag then Rect.new(1, 2)
            when nil then Rect.new(3, 4)
            else Rect.new(5, 6)
            end
        r.w
      RUBY

      it { expect(region_declarations(program_scope, :body)).to match(sites.map { region_of(it) }) }
    end

    context "with an object in each rescue clause of a begin whose value a variable takes" do
      let(:source) { <<~RUBY }
        #{prelude}class Exception
          def initialize(message = nil) = nil
        end
        class StandardError < Exception
        end
        class FirstError < StandardError
        end
        class Object
          def raise(...) = Primitive.raise_exception(...)
        end
        flag = true
        r = begin
          raise FirstError if flag
          raise StandardError
        rescue FirstError
          Rect.new(1, 2)
        rescue StandardError
          Rect.new(3, 4)
        end
        r.w
      RUBY

      it { expect(region_declarations(program_scope, :body)).to match(sites.map { region_of(it) }) }
    end

    context "with objects as the elements of an array that a variable takes" do
      let(:source) { <<~RUBY }
        #{prelude}rects = [Rect.new(1, 2), Rect.new(3, 4)]
        rects
      RUBY

      it { expect(region_declarations(program_scope, :body)).to match(sites.map { region_of(it) }) }
    end

    context "with an object that break passes to the variable that takes the value of a loop" do
      let(:source) { <<~RUBY }
        #{prelude}flag = true
        r = while flag
          break Rect.new(1, 2)
        end
        r
        nil
      RUBY

      it { expect(region_declarations(program_scope, :body)).to match([region_of(sites.fetch(0))]) }
    end

    context "with an object that next passes to a loop" do
      let(:source) { <<~RUBY }
        #{prelude}flag = true
        x = while flag
          next Rect.new(1, 2)
        end
        x
        nil
      RUBY

      let(:next_node) { nodes_of_kind(tree, :next).fetch(0) }

      it { expect(region_declarations(next_node, :value)).to match([region_of(sites.fetch(0))]) }
    end

    context "with an object that next passes out of an inlined block" do
      let(:source) { <<~RUBY }
        #{prelude}def run = yield
        flag = true
        r = run do
          next Rect.new(1, 2) if flag
          Rect.new(3, 4)
        end
        r.w
      RUBY

      it { expect(region_declarations(program_scope, :body)).to match(sites.map { region_of(it) }) }
    end
  end
end
