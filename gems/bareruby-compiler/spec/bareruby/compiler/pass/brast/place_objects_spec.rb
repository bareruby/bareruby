# frozen_string_literal: true

require "tmpdir"
require_relative "../../../../support/brast_tree"

RSpec.describe BareRuby::Compiler::Pass::BRAST::PlaceObjects do
  include BrastTree

  def region_declarations(node, name)
    children(node, name).take_while { %i[variable_definition exception_region].include?(it.fetch(:kind)) }
  end

  def region_of(site, type = :Rect) = regions_of(site, type).fetch(0)

  def literal_region(literal, type)
    include(id: literal.fetch(:fields).fetch(:region), fields: { name: nil, type: })
  end

  def regions_of(site, *types)
    region_arguments = children(site, :region_arguments)
    types.each_with_index.map do |type, index|
      include(id: region_arguments.fetch(index).fetch(:fields).fetch(:region), fields: { name: nil, type: })
    end
  end

  def received_region_of(call)
    include(id: call.fetch(:fields).fetch(:received_region), fields: { name: nil, type: nil })
  end

  def region_choices_of(site, *types)
    ids = children(site, :region_arguments).map { it.fetch(:fields).fetch(:region) }
    ids.each_with_index.map { |id, index| include(id:, fields: { name: nil, type: types.fetch(index, :Rect) }) }
  end

  def holders_of(site)
    children(site, :region_holders).map do |holder|
      base = children(holder, :base).fetch(0).fetch(:fields)
      [base.fetch(:variable) { base.fetch(:name) }, *holder.fetch(:fields).fetch(:path)]
    end
  end

  def moves_of(node)
    children(node, :moved_regions).map { it.fetch(:fields).values_at(:region, :destinations) }
  end

  def stale_variables_of(node)
    children(node, :moved_regions).map { it.fetch(:fields).values_at(:region, :stale_variables) }
  end

  def region_ids(node, name) = region_declarations(node, name).map { it.fetch(:id) }

  def passed_regions(call) = children(call, :region_arguments).map { it.fetch(:fields).fetch(:region) }

  def region_ids_of_parameters(definition) = children(definition, :region_parameters).map { it.fetch(:id) }

  def variable_id(scope, name)
    children(scope, :variables).find { it.fetch(:fields).fetch(:name) == name }.fetch(:id)
  end

  def received_exception_region_of(node)
    include(id: node.fetch(:fields).fetch(:received_region), kind: :exception_region, fields: { type: nil })
  end

  def exception_regions_of(site, *types)
    region_arguments = children(site, :region_arguments)
    types.each_with_index.map do |type, index|
      region = region_arguments.fetch(index).fetch(:fields).fetch(:region)
      include(id: region, kind: :exception_region, fields: { type: })
    end
  end

  def created_exception_region_of(raise_node, type)
    include(id: raise_node.fetch(:fields).fetch(:region), kind: :exception_region, fields: { type: })
  end

  def raised_region_of(raise_node, type)
    include(id: raise_node.fetch(:fields).fetch(:region), kind: :variable_definition, fields: { name: nil, type: })
  end

  def records_holder(node) = node.fetch(:fields).fetch(:records_holder)

  def restores_stack_position?(node, name) = node.fetch(:blocks).fetch(name).fetch(:restores_stack_position, false)

  def keeps_exception_region?(node, name) = node.fetch(:blocks).fetch(name).fetch(:keeps_exception_region, false)

  describe "#run" do
    subject(:pass) { described_class.new(bareruby_ast).run }

    around { |example| Dir.mktmpdir { |directory| Dir.chdir(directory) { example.run } } }

    before { File.write("main.rb", source) }

    let(:created_ast) { BareRuby::Compiler::Pass::ASTIR::CreateBareRubyAST.new(compile_context("main.rb")).run.result }
    let(:desugared_ast) { BareRuby::Compiler::Pass::BRAST::DesugarBareRubyAST.new(created_ast).run.result }
    let(:inferred_ast) { BareRuby::Compiler::Pass::BRAST::InferTypes.new(desugared_ast).run.result }
    let(:inlined_ast) { BareRuby::Compiler::Pass::BRAST::InlineBlocks.new(inferred_ast).run.result }
    let(:converted_ast) { BareRuby::Compiler::Pass::BRAST::ConvertSymbolsToIDs.new(inlined_ast).run.result }
    let(:bareruby_ast) { BareRuby::Compiler::Pass::BRAST::TraceReachableCode.new(converted_ast).run.result }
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
    let(:arrays) { nodes_of_kind(tree, :array) }
    let(:program) { children(tree, :programs).find { it.fetch(:kind) == :program } }
    let(:program_scope) { children(program, :scope).fetch(0) }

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
      it { expect((calls - sites).map { children(it, :region_arguments) }).to all(be_empty) }
    end

    context "with a call to new" do
      let(:source) { <<~RUBY }
        #{prelude}r = Rect.new(2, 3)
        r.w
      RUBY

      let(:new_methods) { nodes_of_kind(tree, :method_definition).select { it.fetch(:fields).fetch(:name) == :new } }
      let(:new_method) { new_methods.find { it.fetch(:id) == sites.fetch(0).fetch(:fields).fetch(:callee) } }
      let(:region_parameters) { children(new_method, :region_parameters) }
      let(:region_arguments) { children(sites.fetch(0), :region_arguments) }
      let(:new_instance_region) { nodes_of_kind(new_method, :new_instance).fetch(0).fetch(:fields).fetch(:region) }

      it { expect(region_parameters).to match([include(fields: { name: nil, type: :Rect })]) }
      it { expect(region_arguments).to match([include(fields: include(parameter: new_instance_region))]) }
      it { expect(region_parameters.fetch(0).fetch(:id)).to eq(new_instance_region) }
    end

    context "with a call to new whose initialize always raises" do
      let(:source) { <<~RUBY }
        #{prelude}class Exception
          def initialize = nil
        end
        class Broken
          def initialize = Primitive.raise_exception(Exception)
        end
        Broken.new
      RUBY

      let(:new_method) { nodes_of_kind(tree, :method_definition).find { it.fetch(:fields).fetch(:name) == :new } }

      it { expect(children(new_method, :region_parameters)).to match([include(fields: { name: nil, type: :Broken })]) }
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
        #{prelude}class NilClass
          def ===(other) = false
        end
        x = case Rect.new(1, 2) when nil then 1 else 2 end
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

    context "with an object at the end of the body of each kind of definition whose value a variable takes" do
      let(:source) { <<~RUBY }
        #{prelude}class Integer
          def +(other) = other
        end
        module M
        end
        r = class A
          Rect.new(2, 3)
        end
        s = module M
          t = Rect.new(4, 1)
          t
        end
        u = class << A
          class B
            Rect.new(5, 6)
          end
        end
        r.w + s.w + u.w
      RUBY

      it { expect(region_declarations(program_scope, :body)).to match(sites.map { region_of(it) }) }
    end

    context "with an object read only in the body of a class" do
      let(:source) { <<~RUBY }
        #{prelude}r = class A
          s = Rect.new(2, 3)
          s.w
        end
        r
      RUBY

      let(:a_class) { nodes_of_kind(tree, :class).last }
      let(:a_class_scope) { children(a_class, :body).fetch(0) }

      it { expect(region_declarations(a_class_scope, :body)).to match([region_of(sites.fetch(0))]) }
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

      let(:array_region) { literal_region(arrays.fetch(0), :"Array[Rect]") }

      it { expect(region_declarations(program_scope, :body)).to match([array_region, *sites.map { region_of(it) }]) }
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

    context "with an object passed to a method that does not return the parameter" do
      let(:source) { <<~RUBY }
        #{prelude}x = take(Rect.new(1, 2))
        x
      RUBY

      let(:write) { nodes_of_kind(program_scope, :write).last }

      it { expect(region_declarations(write, :value)).to match([region_of(sites.fetch(0))]) }
    end

    context "with an object passed to each method that returns the parameter" do
      let(:source) { <<~RUBY }
        #{prelude}def positional(value) = value
        def keyword(value:) = value
        def early(value)
          return value if value.wide?
          nil
        end
        def through_local(value)
          local = value
          local
        end
        def through_default(value, other = value) = other
        def through_later(value) = later(value)
        def later(value) = value
        a = positional(Rect.new(1, 2))
        b = keyword(value: Rect.new(1, 2))
        c = early(Rect.new(1, 2))
        d = through_local(Rect.new(1, 2))
        e = through_default(Rect.new(1, 2))
        f = through_later(Rect.new(1, 2))
        [a, b, c, d, e, f]
        nil
      RUBY

      let(:array_region) { literal_region(arrays.fetch(0), :"Array[Rect?]") }

      it { expect(region_declarations(program_scope, :body)).to match([*sites.map { region_of(it) }, array_region]) }
    end

    context "with an object passed to a method that returns the parameter only through a recursive call" do
      let(:source) { <<~RUBY }
        #{prelude}def first(value, flag) = second(value, flag)
        def second(value, flag) = flag ? value : first(value, true)
        r = first(Rect.new(1, 2), false)
        r
        nil
      RUBY

      it { expect(region_declarations(program_scope, :body)).to match([region_of(sites.fetch(0))]) }
    end

    context "with an object that receives a call to each method that returns self" do
      let(:source) { <<~RUBY }
        #{prelude}class Rect
          def itself = self
          def through_implicit_receiver = itself
        end
        a = Rect.new(1, 2).itself
        b = Rect.new(1, 2).through_implicit_receiver
        [a, b]
        nil
      RUBY

      let(:array_region) { literal_region(arrays.fetch(0), :"Array[Rect]") }

      it { expect(region_declarations(program_scope, :body)).to match([*sites.map { region_of(it) }, array_region]) }
    end

    context "with an object that receives a call to a method that returns self through super" do
      let(:source) { <<~RUBY }
        #{prelude}class Base
          def itself = self
        end
        class Rect < Base
          def itself = super
        end
        r = Rect.new(1, 2).itself
        r
        nil
      RUBY

      it { expect(region_declarations(program_scope, :body)).to match([region_of(sites.fetch(0))]) }
    end

    context "with an object passed to super that returns the parameter" do
      let(:source) { <<~RUBY }
        #{prelude}class Base
          def initialize = nil
          def pick(value) = value
        end
        class Picker < Base
          def pick(value) = super
        end
        r = Picker.new.pick(Rect.new(1, 2))
        r
        nil
      RUBY

      let(:rect_site) { sites.fetch(1) }

      it { expect(region_declarations(program_scope, :body)).to include(region_of(rect_site)) }
    end

    context "with an object assigned to an attribute whose assignment a variable takes" do
      let(:source) { <<~RUBY }
        #{prelude}class Rect
          def other=(value)
            self
          end
        end
        r = (Rect.new(1, 2).other = Rect.new(3, 4))
        r
        nil
      RUBY

      it { expect(region_declarations(program_scope, :body)).to match([region_of(sites.fetch(1))]) }
    end

    context "with an object passed to a method of NilClass that returns the parameter when the receiver may be nil" do
      let(:source) { <<~RUBY }
        #{prelude}class NilClass
          def pick(value) = value
        end
        class Rect
          def pick(value) = nil
        end
        flag = true
        receiver = nil
        receiver = Rect.new(1, 2) if flag
        r = receiver.pick(Rect.new(3, 4))
        r
        nil
      RUBY

      it { expect(region_declarations(program_scope, :body)).to match(sites.map { region_of(it) }) }
    end

    context "with an object that yield passes to a block that returns it" do
      let(:source) { <<~RUBY }
        #{prelude}def run
          r = yield(Rect.new(1, 2))
          r
          nil
        end
        run { |value| value }
      RUBY

      let(:run) { nodes_of_kind(tree, :method_definition).find { it.fetch(:fields).fetch(:name) == :run } }
      let(:run_scope) { children(run, :body).fetch(0) }
      let(:run_site) { nodes_of_kind(run_scope, :call).fetch(0) }

      it { expect(region_declarations(run_scope, :body)).to match([region_of(run_site)]) }
    end

    context "with an object that a call passes to new" do
      let(:source) { <<~RUBY }
        #{prelude}class Frame
          def initialize(rect)
            @width = rect.w
          end
        end
        frame = Frame.new(Rect.new(1, 2))
        frame
        nil
      RUBY

      let(:write) { nodes_of_kind(program_scope, :write).last }

      it { expect(region_declarations(write, :value)).to match([region_of(sites.fetch(1))]) }
    end

    context "with objects stored in instance variables" do
      let(:holder_prelude) { <<~RUBY }
        #{prelude}class Holder
          attr_accessor :rect
          def initialize(rect = nil)
            @rect = rect
          end
        end
        flag = true
      RUBY
      let(:if_node) { nodes_of_kind(tree, :if).fetch(0) }

      context "with an object that initialize stores in an object read in an outer chain" do
        let(:source) { <<~RUBY }
          #{holder_prelude}holder = nil
          if flag
            rect = Rect.new(1, 2)
            holder = Holder.new(rect)
          end
          holder
          nil
        RUBY

        let(:expected_regions) { [region_of(sites.fetch(0)), region_of(sites.fetch(1), :Holder)] }

        it { expect(region_declarations(program_scope, :body)).to match(expected_regions) }
      end

      context "with an object assigned to an attribute of an object in an outer chain" do
        let(:source) { <<~RUBY }
          #{holder_prelude}holder = Holder.new
          if flag
            holder.rect = Rect.new(1, 2)
            nil
          end
          holder.rect
          nil
        RUBY

        let(:expected_regions) { [region_of(sites.fetch(0), :Holder), region_of(sites.fetch(1))] }

        it { expect(region_declarations(program_scope, :body)).to match(expected_regions) }
      end

      context "with an object assigned to an attribute through a second variable" do
        let(:source) { <<~RUBY }
          #{holder_prelude}holder = Holder.new
          if flag
            same = holder
            same.rect = Rect.new(1, 2)
            nil
          end
          holder.rect
          nil
        RUBY

        let(:expected_regions) { [region_of(sites.fetch(0), :Holder), region_of(sites.fetch(1))] }

        it { expect(region_declarations(program_scope, :body)).to match(expected_regions) }
      end

      context "with an object that a method stores in another parameter" do
        let(:source) { <<~RUBY }
          #{holder_prelude}def attach(holder, rect)
            holder.rect = rect
            nil
          end
          holder = Holder.new
          if flag
            attach(holder, Rect.new(1, 2))
          end
          holder.rect
          nil
        RUBY

        let(:expected_regions) { [region_of(sites.fetch(0), :Holder), region_of(sites.fetch(1))] }

        it { expect(region_declarations(program_scope, :body)).to match(expected_regions) }
      end

      context "with an attribute assigned again after its object is read" do
        let(:source) { <<~RUBY }
          #{holder_prelude}old = nil
          if flag
            holder = Holder.new(Rect.new(1, 2))
            old = holder.rect
            holder.rect = Rect.new(3, 4)
            nil
          end
          old
          nil
        RUBY

        let(:rect_sites) { sites.select { it.fetch(:fields).fetch(:type) == :Rect } }

        it { expect(region_declarations(program_scope, :body)).to include(*rect_sites.map { region_of(it) }) }
      end

      context "with an attribute read after the last read of the object that stores it" do
        let(:source) { <<~RUBY }
          #{holder_prelude}rect = nil
          if flag
            holder = Holder.new(Rect.new(1, 2))
            rect = holder.rect
          end
          rect
          nil
        RUBY

        let(:expected_regions) { [region_of(sites.fetch(0), :Holder), region_of(sites.fetch(1))] }

        it { expect(region_declarations(program_scope, :body)).to match(expected_regions) }
      end

      context "with an object that stores itself" do
        let(:source) { <<~RUBY }
          #{holder_prelude}class Rect
            def store_self
              @own = self
              nil
            end
          end
          if flag
            rect = Rect.new(1, 2)
            rect.store_self
          end
        RUBY

        it { expect(region_declarations(if_node, :statements)).to match([region_of(sites.fetch(0))]) }
      end

      context "with two objects that store each other" do
        let(:source) { <<~RUBY }
          #{holder_prelude}class Pair
            attr_accessor :other
          end
          class Object
            def initialize = nil
          end
          second = nil
          if flag
            first = Pair.new
            second = Pair.new
            first.other = second
            second.other = first
            nil
          end
          second
          nil
        RUBY

        it { expect(region_declarations(program_scope, :body)).to match(sites.map { region_of(it, :Pair) }) }
      end
    end

    context "with objects stored in the elements of an array" do
      let(:array_prelude) { <<~RUBY }
        #{prelude}class Array
          def [](index) = Primitive.array_element(index)
          def []=(index, value)
            Primitive.array_store(index, value)
          end
        end
        flag = true
      RUBY

      context "with an object assigned to an element of an array in an outer chain" do
        let(:source) { <<~RUBY }
          #{array_prelude}rects = [Rect.new(1, 2)]
          if flag
            rects[0] = Rect.new(3, 4)
            nil
          end
          rects[0]
          nil
        RUBY

        let(:array_region) { literal_region(arrays.fetch(0), :"Array[Rect]") }

        it { expect(region_declarations(program_scope, :body)).to match([array_region, *sites.map { region_of(it) }]) }
      end

      context "with an object assigned to an element through a second variable" do
        let(:source) { <<~RUBY }
          #{array_prelude}rects = [nil]
          if flag
            same = rects
            same[0] = Rect.new(1, 2)
            nil
          end
          rects[0]
          nil
        RUBY

        let(:array_region) { literal_region(arrays.fetch(0), :"Array[Rect?]") }

        it { expect(region_declarations(program_scope, :body)).to match([array_region, region_of(sites.fetch(0))]) }
      end

      context "with an element read after the last read of the array" do
        let(:source) { <<~RUBY }
          #{array_prelude}rect = nil
          if flag
            rects = [Rect.new(1, 2)]
            rect = rects[0]
          end
          rect
          nil
        RUBY

        let(:array_region) { literal_region(arrays.fetch(0), :"Array[Rect]") }

        it { expect(region_declarations(program_scope, :body)).to match([array_region, region_of(sites.fetch(0))]) }
      end

      context "with a number read out of an array after the last read of an object" do
        let(:source) { <<~RUBY }
          #{array_prelude}width = nil
          if flag
            widths = [Rect.new(1, 2).w]
            width = widths[0]
          end
          width
          nil
        RUBY

        let(:array) { nodes_of_kind(nodes_of_kind(tree, :if).fetch(0), :array).fetch(0) }

        it { expect(region_declarations(array, :elements)).to match([region_of(sites.fetch(0))]) }
      end
    end

    context "with array and range literals" do
      let(:array_prelude) { <<~RUBY }
        #{prelude}class Object
          def initialize = nil
        end
        class Array
          def length = Primitive.array_length
          def [](index) = Primitive.array_element(index)
        end
        flag = true
      RUBY
      let(:ranges) { nodes_of_kind(tree, :range) }
      let(:program_body) { region_declarations(program_scope, :body) }
      let(:method_definitions) { nodes_of_kind(tree, :method_definition) }

      context "with an array and a range read after the if that creates them and ones read only in the if" do
        let(:source) { <<~RUBY }
          #{array_prelude}outer = nil
          range = nil
          if flag
            outer = [1, 2]
            range = 1..2.5
            inner = [1.5]
            inner.length
            (3..)
            nil
          end
          [outer, nil]
          range
          nil
        RUBY

        let(:if_node) { nodes_of_kind(tree, :if).fetch(0) }
        let(:outer_region) { literal_region(arrays.fetch(0), :"Array[Int32]") }
        let(:inner_region) { literal_region(arrays.fetch(1), :"Array[Float]") }
        let(:last_region) { literal_region(arrays.fetch(2), :"Array[Array[Int32]?]") }
        let(:range_region) { literal_region(ranges.fetch(0), :"Range[Int32, Float]") }
        let(:inner_range_region) { literal_region(ranges.fetch(1), :"Range[Int32, nil]") }

        it { expect(program_body).to match([outer_region, range_region, last_region]) }
        it { expect(region_declarations(if_node, :statements)).to match([inner_region, inner_range_region]) }
      end

      context "with an array in an array whose element a variable takes" do
        let(:source) { <<~RUBY }
          #{array_prelude}inner = nil
          if flag
            outer = [[1]]
            inner = outer[0]
          end
          inner
          nil
        RUBY

        let(:outer_region) { literal_region(arrays.fetch(0), :"Array[Array[Int32]]") }
        let(:inner_region) { literal_region(arrays.fetch(1), :"Array[Int32]") }

        it { expect(program_body).to match([outer_region, inner_region]) }
      end

      context "with an array and a range that initialize stores" do
        let(:source) { <<~RUBY }
          #{array_prelude}class Holder
            def initialize
              @list = [1, 2]
              @range = 1..2
            end
          end
          holder = Holder.new
          holder
          nil
        RUBY

        let(:holder_initialize) { method_definitions.find { nodes_of_kind(it, :array).any? } }
        let(:list_region) { literal_region(arrays.fetch(0), :"Array[Int32]") }
        let(:range_region) { literal_region(ranges.fetch(0), :"Range[Int32, Int32]") }
        let(:holder_regions) { regions_of(sites.last, :Holder, :"Array[Int32]", :"Range[Int32, Int32]") }

        it { expect(children(holder_initialize, :region_parameters)).to match([list_region, range_region]) }
        it { expect(program_body).to match(holder_regions) }
      end

      context "with an array and a range that a method assigns to global variables" do
        let(:source) { <<~RUBY }
          #{array_prelude}def keep
            $list = [1, 2]
            $range = 1..2
            nil
          end
          keep
        RUBY

        let(:keep_call) { calls.last }
        let(:kept_regions) { regions_of(keep_call, :"Array[Int32]", :"Range[Int32, Int32]") }

        it { expect(region_declarations(tree, :programs)).to match(kept_regions) }
      end

      context "with an array and a range in a method that nothing calls" do
        let(:source) { <<~RUBY }
          #{array_prelude}def unused
            [1, 2]
            1..2
          end
        RUBY

        it { expect([*arrays, *ranges].map { it.fetch(:fields).fetch(:region) }).to match([nil, nil]) }
      end

      context "with an array and a range that a method returns through another method" do
        let(:source) { <<~RUBY }
          #{array_prelude}def make = [1, 2]
          def span
            range = 1..2
            range
          end
          def pick = make
          a = pick
          b = pick
          c = span
          nil
        RUBY

        let(:make) { method_definitions.find { it.fetch(:fields).fetch(:name) == :make } }
        let(:span) { method_definitions.find { it.fetch(:fields).fetch(:name) == :span } }
        let(:pick) { method_definitions.find { it.fetch(:fields).fetch(:name) == :pick } }
        let(:pick_call) { nodes_of_kind(pick, :call).fetch(0) }
        let(:program_calls) { calls - method_definitions.flat_map { nodes_of_kind(it, :call) } }
        let(:list_region) { literal_region(arrays.fetch(0), :"Array[Int32]") }
        let(:range_region) { literal_region(ranges.fetch(0), :"Range[Int32, Int32]") }
        let(:pick_regions) { program_calls.first(2).map { region_of(it, :"Array[Int32]") } }
        let(:span_region) { region_of(program_calls.fetch(2), :"Range[Int32, Int32]") }

        it { expect(children(make, :region_parameters)).to match([list_region]) }
        it { expect(children(span, :region_parameters)).to match([range_region]) }
        it { expect(children(pick, :region_parameters)).to match([region_of(pick_call, :"Array[Int32]")]) }
        it { expect(program_body).to match([*pick_regions, span_region]) }
      end

      context "with arrays that a method returns inside another array" do
        let(:source) { <<~RUBY }
          #{array_prelude}def row(n) = [n]
          def table = [row(1), row(2)]
          a = table
          nil
        RUBY

        let(:table) { method_definitions.find { it.fetch(:fields).fetch(:name) == :table } }
        let(:row_regions) { nodes_of_kind(table, :call).map { region_of(it, :"Array[Int32]") } }
        let(:table_region) { literal_region(arrays.fetch(1), :"Array[Array[Int32]]") }

        it { expect(children(table, :region_parameters)).to match([table_region, *row_regions]) }
      end

      context "with a recursive method that returns an array only from its last call" do
        let(:source) { <<~RUBY }
          #{array_prelude}def make(done)
            return [1, 2] if done
            make(true)
          end
          a = make(false)
          nil
        RUBY

        let(:make) { method_definitions.find { it.fetch(:fields).fetch(:name) == :make } }
        let(:make_call) { nodes_of_kind(make, :call).fetch(0) }
        let(:list_region) { literal_region(arrays.fetch(0), :"Array[Int32]") }

        it { expect(children(make, :region_parameters)).to match([list_region]) }
        it { expect(children(make, :region_parameters)).to match([region_of(make_call, :"Array[Int32]")]) }
        it { expect(children(make, :moved_regions)).to be_empty }
      end

      context "with a recursive method that returns an array of its own after another call of itself" do
        let(:source) { <<~RUBY }
          #{array_prelude}def make(list, done)
            return list if done
            make([1], true)
            [2]
          end
          a = make([3], false)
          nil
        RUBY

        let(:make) { method_definitions.find { it.fetch(:fields).fetch(:name) == :make } }
        let(:make_call) { nodes_of_kind(make, :call).fetch(0) }
        let(:own_region) { literal_region(arrays.fetch(1), :"Array[Int32]") }
        let(:passed_region) { children(make_call, :region_arguments).fetch(0).fetch(:fields).fetch(:region) }

        it { expect(children(make, :region_parameters)).to match([own_region]) }
        it { expect(children(make, :moved_regions)).to be_empty }
        it { expect(passed_region).not_to eq(arrays.fetch(1).fetch(:fields).fetch(:region)) }
      end

      context "with a recursive method that returns the array of each call inside the one before it" do
        let(:source) { <<~RUBY }
          #{array_prelude}class Node
            attr_accessor :child, :list
          end
          def build(done)
            node = Node.new
            node.list = [1, 2]
            node.child = build(true) unless done
            node
          end
          a = build(false)
          nil
        RUBY

        let(:build) { method_definitions.find { it.fetch(:fields).fetch(:name) == :build } }
        let(:build_scope) { children(build, :body).fetch(0) }
        let(:list_region) { literal_region(arrays.fetch(0), :"Array[Int32]") }

        it { expect(region_declarations(build_scope, :body)).to include(list_region) }
        it { expect(children(build, :region_parameters)).to be_empty }
        it { expect(children(build, :moved_regions).size).to eq(3) }
      end

      context "with a recursive method that stores an array in a parameter in each call" do
        let(:source) { <<~RUBY }
          #{array_prelude}class Node
            attr_accessor :list
          end
          def fill(node, done)
            node.list = [1, 2]
            fill(node, true) unless done
            nil
          end
          node = Node.new
          fill(node, false)
          nil
        RUBY

        let(:fill) { method_definitions.find { it.fetch(:fields).fetch(:name) == :fill } }
        let(:fill_scope) { children(fill, :body).fetch(0) }
        let(:fill_calls) { calls.select { it.fetch(:fields).fetch(:name) == :fill } }
        let(:recursive_call) { fill_calls.find { nodes_of_kind(fill, :call).include?(it) } }
        let(:program_call) { (fill_calls - [recursive_call]).fetch(0) }
        let(:received_region) { received_region_of(recursive_call) }
        let(:list_region) { literal_region(arrays.fetch(0), :"Array[Int32]") }
        let(:destinations) { children(fill, :moved_regions).map { it.fetch(:fields).fetch(:destinations) } }

        it { expect(region_declarations(fill_scope, :body)).to match([list_region, received_region]) }
        it { expect(destinations).to match([[], []]) }
        it { expect(program_body).to include(received_region_of(program_call)) }
      end

      context "with an array and a range that a loop creates again after the last read of the ones before them" do
        let(:source) { <<~RUBY }
          #{array_prelude}list = [1, 2]
          range = 1..2
          while flag
            list = [list[1], list[0]]
            range = 3..4
          end
          list
          range
          nil
        RUBY

        let(:while_node) { nodes_of_kind(tree, :while).fetch(0) }
        let(:list_regions) { arrays.map { literal_region(it, :"Array[Int32?]") } }
        let(:range_regions) { ranges.map { literal_region(it, :"Range[Int32, Int32]") } }

        it { expect(program_body).to contain_exactly(*list_regions, *range_regions) }
        it { expect(moves_of(while_node)).to be_empty }
      end

      context "with an array and a range that variables keep while a loop creates the next ones" do
        let(:source) { <<~RUBY }
          #{array_prelude}list = nil
          range = nil
          while flag
            last_list = list
            last_range = range
            list = [1, 2]
            range = 1..2
            last_list
            last_range
          end
        RUBY

        let(:while_node) { nodes_of_kind(tree, :while).fetch(0) }
        let(:list_region) { literal_region(arrays.fetch(0), :"Array[Int32]") }
        let(:range_region) { literal_region(ranges.fetch(0), :"Range[Int32, Int32]") }
        let(:kept) { %i[list range].map { [variable_id(program_scope, it)] } }

        it { expect(region_declarations(while_node, :statements)).to match([list_region, range_region]) }
        it { expect(moves_of(while_node).drop(1).map(&:last)).to eq(kept) }
      end

      context "with an array that a block stores in a variable outside it" do
        let(:source) { <<~RUBY }
          #{array_prelude}class Runner
            def run
              @running = true
              yield
            end
          end
          list = nil
          Runner.new.run do
            list = [1, 2]
            nil
          end
          list
          nil
        RUBY

        let(:block) { nodes_of_kind(tree, :block).fetch(0) }
        let(:block_scope) { children(block, :body).fetch(0) }
        let(:list_region) { literal_region(arrays.fetch(0), :"Array[Int32]") }

        it { expect(region_declarations(block_scope, :body)).to match([list_region]) }
        it { expect(moves_of(block)).to eq([[arrays.fetch(0).fetch(:fields).fetch(:region), []]]) }
      end
    end

    context "with objects that a called method stores" do
      let(:body_prelude) { <<~RUBY }
        #{prelude}class Object
          def initialize = nil
        end
        class Body
          attr_accessor :rect
          def fill
            @rect = Rect.new(1, 2)
            nil
          end
        end
        flag = true
      RUBY
      let(:method_definitions) { nodes_of_kind(tree, :method_definition) }
      let(:method_calls) { method_definitions.flat_map { nodes_of_kind(it, :call) } }
      let(:program_calls) { nodes_of_kind(program_scope, :call) - method_calls }
      let(:program_sites) { program_calls.select { it.fetch(:fields).fetch(:name) == :new } }
      let(:fill_calls) { program_calls.select { it.fetch(:fields).fetch(:name) == :fill } }
      let(:if_node) { (nodes_of_kind(tree, :if) - method_definitions.flat_map { nodes_of_kind(it, :if) }).fetch(0) }

      context "with an object that initialize creates" do
        let(:source) { <<~RUBY }
          #{body_prelude}class Holder
            attr_reader :rect
            def initialize
              @rect = Rect.new(1, 2)
            end
          end
          holder = Holder.new
          holder.rect
          nil
        RUBY

        let(:holder_definitions) { method_definitions.select { nodes_of_kind(it, :call).any? } }
        let(:holder_initialize) { holder_definitions.find { it.fetch(:fields).fetch(:name) == :initialize } }
        let(:region_parameters) { children(holder_initialize, :region_parameters) }
        let(:rect_site) { nodes_of_kind(holder_initialize, :call).fetch(0) }
        let(:holder_site) { program_sites.fetch(0) }
        let(:holder_new) { method_definitions.find { it.fetch(:id) == holder_site.fetch(:fields).fetch(:callee) } }
        let(:new_instance) { nodes_of_kind(holder_new, :new_instance).fetch(0) }
        let(:rect_region) { children(holder_new, :region_parameters).fetch(1).fetch(:id) }
        let(:rect_region_argument) { { parameter: region_parameters.fetch(0).fetch(:id), region: rect_region } }

        it { expect(region_parameters).to match([region_of(rect_site)]) }
        it { expect(children(new_instance, :region_arguments)).to match([include(fields: rect_region_argument)]) }
        it { expect(region_declarations(program_scope, :body)).to match(regions_of(holder_site, :Holder, :Rect)) }
      end

      context "with an object that initialize of a stored object creates" do
        let(:source) { <<~RUBY }
          #{body_prelude}class Holder
            attr_reader :rect
            def initialize
              @rect = Rect.new(1, 2)
            end
          end
          class Case
            attr_reader :holder
            def initialize
              @holder = Holder.new
            end
          end
          case_object = Case.new
          case_object.holder.rect
          nil
        RUBY

        let(:expected_regions) { regions_of(program_sites.fetch(0), :Case, :Holder, :Rect) }

        it { expect(region_declarations(program_scope, :body)).to match(expected_regions) }
      end

      context "with an object that initialize of the superclass creates" do
        let(:source) { <<~RUBY }
          #{body_prelude}class Holder
            attr_reader :rect
            def initialize(width)
              @rect = Rect.new(width, 2)
            end
          end
          class SmallHolder < Holder
            def initialize(width)
              super
            end
          end
          holder = SmallHolder.new(1)
          holder.rect
          nil
        RUBY

        let(:expected_regions) { regions_of(program_sites.fetch(0), :SmallHolder, :Rect) }

        it { expect(region_declarations(program_scope, :body)).to match(expected_regions) }
      end

      context "with an object that its initialize stores in an argument" do
        let(:source) { <<~RUBY }
          #{body_prelude}class Part
            def initialize(owner)
              owner.part = self
            end
          end
          class Owner
            attr_accessor :part
          end
          owner = Owner.new
          if flag
            Part.new(owner)
            nil
          end
          owner.part
          nil
        RUBY

        let(:expected_regions) { [region_of(program_sites.fetch(0), :Owner), region_of(program_sites.fetch(1), :Part)] }

        it { expect(region_declarations(program_scope, :body)).to match(expected_regions) }
      end

      context "with an object that a method stores in its receiver" do
        let(:source) { <<~RUBY }
          #{body_prelude}body = Body.new
          if flag
            body.fill
          end
          body.rect
          nil
        RUBY

        let(:expected_regions) { [region_of(program_sites.fetch(0), :Body), region_of(fill_calls.fetch(0))] }

        it { expect(region_declarations(program_scope, :body)).to match(expected_regions) }
      end

      context "with an object that a method stores in a parameter" do
        let(:source) { <<~RUBY }
          #{body_prelude}def fill(body)
            body.rect = Rect.new(3, 4)
            nil
          end
          body = Body.new
          if flag
            fill(body)
          end
          body.rect
          nil
        RUBY

        let(:expected_regions) { [region_of(program_sites.fetch(0), :Body), region_of(fill_calls.fetch(0))] }

        it { expect(region_declarations(program_scope, :body)).to match(expected_regions) }
      end

      context "with an object that a method stores through another method" do
        let(:source) { <<~RUBY }
          #{body_prelude}def fill(body)
            body.fill
          end
          body = Body.new
          if flag
            fill(body)
          end
          body.rect
          nil
        RUBY

        let(:expected_regions) { [region_of(program_sites.fetch(0), :Body), region_of(fill_calls.fetch(0))] }

        it { expect(region_declarations(program_scope, :body)).to match(expected_regions) }
      end

      context "with an object that a method stores and returns" do
        let(:source) { <<~RUBY }
          #{body_prelude}class Body
            def fill = @rect = Rect.new(1, 2)
          end
          rect = nil
          if flag
            body = Body.new
            rect = body.fill
          end
          rect
          nil
        RUBY

        it { expect(region_declarations(program_scope, :body)).to include(region_of(fill_calls.fetch(0))) }
      end

      context "with two calls to a method that stores an object" do
        let(:source) { <<~RUBY }
          #{body_prelude}outer = Body.new
          outer.fill
          if flag
            inner = Body.new
            inner.fill
            inner.rect
            nil
          end
          outer.rect
          nil
        RUBY

        let(:outer_regions) { [region_of(program_sites.fetch(0), :Body), region_of(fill_calls.fetch(0))] }
        let(:inner_regions) { [region_of(program_sites.fetch(1), :Body), region_of(fill_calls.fetch(1))] }

        it { expect(region_declarations(program_scope, :body)).to match(outer_regions) }
        it { expect(region_declarations(if_node, :statements)).to match(inner_regions) }
      end

      context "with an object that a recursive method stores" do
        let(:source) { <<~RUBY }
          #{body_prelude}class Body
            def fill_again(again)
              @rect = Rect.new(1, 2)
              fill_again(false) if again
              nil
            end
          end
          body = Body.new
          body.fill_again(true)
          body.rect
          nil
        RUBY

        let(:fill_again) { method_definitions.find { it.fetch(:fields).fetch(:name) == :fill_again } }
        let(:fill_again_scope) { children(fill_again, :body).fetch(0) }
        let(:fill_again_calls) { nodes_of_kind(fill_again, :call) }
        let(:expected_regions) { [region_of(fill_again_calls.first), received_region_of(fill_again_calls.last)] }

        it { expect(region_declarations(fill_again_scope, :body)).to match(expected_regions) }
        it { expect(region_declarations(program_scope, :body).size).to eq(2) }
      end

      context "with an object stored in an object that the method creates" do
        let(:source) { <<~RUBY }
          #{body_prelude}def measure
            body = Body.new
            body.rect = Rect.new(1, 2)
            body.rect.w
          end
          measure
        RUBY

        let(:measure) { method_definitions.find { it.fetch(:fields).fetch(:name) == :measure } }

        it { expect(children(measure, :region_parameters)).to be_empty }
      end
    end

    context "with an object that a case passes to ===" do
      let(:case_prelude) { <<~RUBY }
        #{prelude}class Object
          def initialize = nil
        end
        class Small
          def ===(rect) = rect.w < 3
        end
        class Integer
          Primitive.native_def :<, function: :less, returns: Bool, parameters: { self: Int, other: Int }
        end
        class Keeper
          attr_reader :rect
          def ===(rect)
            @rect = rect
            false
          end
        end
        class Frame
          attr_accessor :rect
        end
        class Filler
          def ===(frame)
            frame.rect = Rect.new(1, 2)
            true
          end
        end
        flag = true
      RUBY
      let(:program_calls) { calls - nodes_of_kind(tree, :method_definition).flat_map { nodes_of_kind(it, :call) } }
      let(:check_call) { program_calls.find { it.fetch(:fields).fetch(:name) == :check } }
      let(:rect_sites) { sites.select { it.fetch(:fields).fetch(:type) == :Rect } }
      let(:site) { rect_sites.last }
      let(:program_regions) { region_declarations(program_scope, :body) }
      let(:if_node) { nodes_of_kind(program_scope, :if).fetch(0) }

      context "with an === that stores it in an instance variable" do
        let(:source) { <<~RUBY }
          #{case_prelude}def check(keeper)
            case Rect.new(1, 2)
            when keeper then nil
            end
          end
          keeper = Keeper.new
          check(keeper)
          keeper.rect
        RUBY

        it { expect(program_regions).to include(region_of(check_call)) }
      end

      context "with an === of the last condition that stores it" do
        let(:source) { <<~RUBY }
          #{case_prelude}keeper = Keeper.new
          if flag
            case Rect.new(1, 2)
            when Small.new then nil
            when Small.new, keeper then nil
            end
          end
          keeper.rect
        RUBY

        it { expect(program_regions).to include(region_of(site)) }
      end

      context "with an === that stores it in a global variable" do
        let(:source) { <<~RUBY }
          #{case_prelude}class Publisher
            def ===(rect)
              $rect = rect
              false
            end
          end
          if flag
            case Rect.new(1, 2)
            when Publisher.new then nil
            end
          end
        RUBY

        it { expect(region_declarations(tree, :programs)).to match([region_of(site)]) }
      end

      context "with an === that stores another object in it" do
        let(:source) { <<~RUBY }
          #{case_prelude}def check(frame)
            case frame
            when Filler.new then nil
            end
          end
          frame = Frame.new
          check(frame)
          frame.rect
        RUBY

        it { expect(program_regions).to include(region_of(check_call)) }
      end

      context "with a case as the value of another case" do
        let(:source) { <<~RUBY }
          #{case_prelude}keeper = Keeper.new
          if flag
            case (case Rect.new(1, 2) when Small.new then Rect.new(3, 4) else Rect.new(5, 6) end)
            when keeper then nil
            end
          end
          keeper.rect
        RUBY

        it { expect(program_regions).to include(*rect_sites.last(2).map { region_of(it) }) }
      end

      context "with a case that has another case as its condition" do
        let(:source) { <<~RUBY }
          #{case_prelude}keeper = Keeper.new
          if flag
            case Rect.new(1, 2)
            when (case Rect.new(3, 4) when Small.new then keeper else keeper end) then nil
            end
          end
          keeper.rect
        RUBY

        let(:kept_site) { rect_sites.fetch(-2) }
        let(:read_site) { rect_sites.last }

        it { expect(program_regions).to include(region_of(kept_site)) }
        it { expect(program_regions).not_to include(region_of(read_site)) }
      end

      context "with an === that stores it in a loop" do
        let(:source) { <<~RUBY }
          #{case_prelude}keeper = Keeper.new
          while flag
            keeper.rect
            case Rect.new(1, 2)
            when keeper then nil
            end
          end
        RUBY

        let(:keeper) { variable_id(program_scope, :keeper) }

        it { expect(program_regions.drop(1)).to match(region_choices_of(site)) }
        it { expect(holders_of(site)).to eq([[keeper, :@rect]]) }
      end

      context "with an === that only reads it" do
        let(:source) { <<~RUBY }
          #{case_prelude}if flag
            case Rect.new(1, 2)
            when Small.new then nil
            end
          end
        RUBY

        it { expect(region_declarations(if_node, :statements)).to include(region_of(site)) }
      end
    end

    context "with an object that takes a value and that a second object stores" do
      let(:value_prelude) { <<~RUBY }
        #{prelude}class Detail
          def initialize(value)
            @value = value
          end
        end
        class Holder
          def initialize(detail)
            @detail = detail
          end
        end
      RUBY
      let(:measure) { nodes_of_kind(tree, :method_definition).find { it.fetch(:fields).fetch(:name) == :measure } }
      let(:measure_scope) { children(measure, :body).fetch(0) }
      let(:measure_sites) { nodes_of_kind(measure_scope, :call).select { it.fetch(:fields).fetch(:name) == :new } }
      let(:holder_region) { region_of(measure_sites.fetch(0), :Holder) }
      let(:detail_region) { region_of(measure_sites.fetch(1), :Detail) }

      context "with a number that a parameter gives" do
        let(:source) { <<~RUBY }
          #{value_prelude}def measure(value)
            Holder.new(Detail.new(value))
            nil
          end
          measure(3)
        RUBY

        it { expect(region_declarations(measure_scope, :body)).to match([holder_region, detail_region]) }
      end

      context "with a number or nil that a parameter gives" do
        let(:source) { <<~RUBY }
          #{value_prelude}def measure(value)
            Holder.new(Detail.new(value))
            nil
          end
          flag = true
          value = nil
          value = 3 if flag
          measure(value)
        RUBY

        it { expect(region_declarations(measure_scope, :body)).to match([holder_region, detail_region]) }
      end

      context "with a number that a parameter of a recursive method gives" do
        let(:source) { <<~RUBY }
          #{value_prelude}def measure(value, again)
            Holder.new(Detail.new(value))
            measure(value, false) if again
            nil
          end
          measure(3, true)
        RUBY

        it { expect(children(measure, :moved_regions)).to be_empty }
      end

      context "with a number that self gives" do
        let(:source) { <<~RUBY }
          #{value_prelude}class Integer
            def measure
              Holder.new(Detail.new(self))
              nil
            end
          end
          3.measure
        RUBY

        it { expect(region_declarations(measure_scope, :body)).to match([holder_region, detail_region]) }
      end

      context "with a number that && gives after it reads an object that a parameter gives" do
        let(:source) { <<~RUBY }
          #{value_prelude}def measure(rect)
            Holder.new(Detail.new(rect && 3))
            nil
          end
          measure(Rect.new(1, 2))
        RUBY

        it { expect(region_declarations(measure_scope, :body)).to match([holder_region, detail_region]) }
      end

      context "with a number that a global variable gives" do
        let(:source) { <<~RUBY }
          #{value_prelude}$value = 3
          def measure
            Holder.new(Detail.new($value))
            nil
          end
          measure
        RUBY

        it { expect(region_declarations(measure_scope, :body)).to match([holder_region, detail_region]) }
      end

      context "with a number that a constant gives" do
        let(:source) { <<~RUBY }
          #{value_prelude}VALUE = 3
          def measure
            Holder.new(Detail.new(VALUE))
            nil
          end
          measure
        RUBY

        it { expect(region_declarations(measure_scope, :body)).to match([holder_region, detail_region]) }
      end

      context "with a number that a class variable gives" do
        let(:source) { <<~RUBY }
          #{value_prelude}class Rect
            @@value = 3
            def measure
              Holder.new(Detail.new(@@value))
              nil
            end
          end
          Rect.new(1, 2).measure
        RUBY

        it { expect(region_declarations(measure_scope, :body)).to match([holder_region, detail_region]) }
      end
    end

    context "with objects stored until the program ends" do
      let(:kept_prelude) { <<~RUBY }
        #{prelude}class Object
          def initialize = nil
        end
        class Body
          attr_accessor :rect
        end
        class Keeper
          @@rect = nil
          def self.keep
            @rect = Rect.new(1, 2)
            nil
          end
          def keep
            @@rect = Rect.new(1, 2)
            nil
          end
          def keep_first
            @@rect ||= Rect.new(1, 2)
            nil
          end
        end
        flag = true
      RUBY
      let(:method_calls) { nodes_of_kind(tree, :method_definition).flat_map { nodes_of_kind(it, :call) } }
      let(:program_calls) { calls - method_calls }

      context "with an object assigned to a global variable" do
        let(:source) { <<~RUBY }
          #{kept_prelude}if flag
            $rect = Rect.new(1, 2)
            nil
          end
        RUBY

        it { expect(region_declarations(tree, :programs)).to match([region_of(sites.last)]) }
      end

      context "with an object assigned to a constant" do
        let(:source) { <<~RUBY }
          #{kept_prelude}RECT = Rect.new(1, 2)
          nil
        RUBY

        it { expect(region_declarations(tree, :programs)).to match([region_of(sites.last)]) }
      end

      context "with an object assigned to an instance variable of the program" do
        let(:source) { <<~RUBY }
          #{kept_prelude}if flag
            @rect = Rect.new(1, 2)
            nil
          end
        RUBY

        it { expect(region_declarations(tree, :programs)).to match([region_of(sites.last)]) }
      end

      context "with an object assigned to an instance variable in the body of a class" do
        let(:source) { <<~RUBY }
          #{kept_prelude}class Keeper
            @rect = Rect.new(1, 2)
          end
          nil
        RUBY

        it { expect(region_declarations(tree, :programs)).to match([region_of(sites.last)]) }
      end

      context "with an object that a singleton method assigns to an instance variable of a class" do
        let(:source) { <<~RUBY }
          #{kept_prelude}Keeper.keep
        RUBY

        it { expect(region_declarations(tree, :programs)).to match([region_of(calls.last)]) }
      end

      context "with an object that a method assigns to a class variable" do
        let(:source) { <<~RUBY }
          #{kept_prelude}keeper = Keeper.new
          keeper.keep
        RUBY

        it { expect(region_declarations(tree, :programs)).to match([region_of(calls.last)]) }
      end

      context "with an object that a method assigns to a class variable that has no object" do
        let(:source) { <<~RUBY }
          #{kept_prelude}keeper = Keeper.new
          keeper.keep_first
        RUBY

        it { expect(region_declarations(tree, :programs)).to match([region_of(calls.last)]) }
      end

      context "with an object stored in an object that a global variable gives" do
        let(:source) { <<~RUBY }
          #{kept_prelude}$body = Body.new
          if flag
            $body.rect = Rect.new(1, 2)
            nil
          end
        RUBY

        let(:program_sites) { program_calls.select { it.fetch(:fields).fetch(:name) == :new } }

        it { expect(region_declarations(tree, :programs).size).to eq(2) }
        it { expect(region_declarations(tree, :programs)).to include(region_of(program_sites.last)) }
      end

      context "with an object stored in an object that a constant gives" do
        let(:source) { <<~RUBY }
          #{kept_prelude}BODY = Body.new
          if flag
            BODY.rect = Rect.new(1, 2)
            nil
          end
        RUBY

        it { expect(region_declarations(tree, :programs)).to include(region_of(sites.last)) }
      end

      context "with an object passed to a method that assigns it to a global variable" do
        let(:source) { <<~RUBY }
          #{kept_prelude}def keep(rect)
            $rect = rect
            nil
          end
          if flag
            keep(Rect.new(1, 2))
          end
        RUBY

        it { expect(region_declarations(tree, :programs)).to match([region_of(sites.last)]) }
      end

      context "with an object stored in an object that a method reads out of a global variable" do
        let(:source) { <<~RUBY }
          #{kept_prelude}$body = Body.new
          def body = $body
          if flag
            body.rect = Rect.new(1, 2)
            nil
          end
        RUBY

        it { expect(region_declarations(tree, :programs)).to include(region_of(sites.last)) }
      end
    end

    context "with objects that the called method stores before it gives them" do
      let(:storing_prelude) { <<~RUBY }
        #{prelude}class Object
          def initialize = nil
        end
        class Item
          attr_accessor :rect
        end
        class Box
          attr_accessor :item, :rect
          def initialize(item)
            @item = item
          end
        end
        class GlobalItem < Item
          def initialize
            $kept = self
          end
        end
        class BoxedItem < Item
          def initialize(box)
            box.item = self
          end
        end
      RUBY
      let(:definitions) { nodes_of_kind(tree, :method_definition) }
      let(:run) { definitions.find { it.fetch(:fields).fetch(:name) == :run } }
      let(:run_scope) { children(run, :body).fetch(0) }
      let(:run_calls) { nodes_of_kind(run, :call) }
      let(:rect_site) { run_calls.select { it.fetch(:fields).fetch(:name) == :new }.last }

      context "with an object that initialize assigns to a global variable" do
        let(:source) { <<~RUBY }
          #{storing_prelude}def run
            item = GlobalItem.new
            item.rect = Rect.new(1, 2)
            nil
          end
          run
        RUBY

        let(:run_call) { calls.find { it.fetch(:fields).fetch(:name) == :run } }
        let(:program_regions) { regions_of(run_call, :GlobalItem, :Rect) }

        it { expect(children(run, :region_parameters)).to include(region_of(rect_site)) }
        it { expect(region_declarations(run_scope, :body)).to be_empty }
        it { expect(region_declarations(tree, :programs)).to match(program_regions) }
      end

      context "with an object that initialize stores in an argument" do
        let(:source) { <<~RUBY }
          #{storing_prelude}def run(box)
            item = BoxedItem.new(box)
            item.rect = Rect.new(1, 2)
            nil
          end
          run(Box.new(nil))
        RUBY

        it { expect(children(run, :region_parameters)).to include(region_of(rect_site)) }
      end

      context "with an object that a method assigns to a global variable and returns" do
        let(:source) { <<~RUBY }
          #{storing_prelude}def make
            item = Item.new
            $kept = item
            item
          end
          def run
            item = make
            item.rect = Rect.new(1, 2)
            nil
          end
          run
        RUBY

        it { expect(children(run, :region_parameters)).to include(region_of(rect_site)) }
      end

      context "with a stored object that another method passes on" do
        let(:source) { <<~RUBY }
          #{storing_prelude}def make = GlobalItem.new
          def pass_on = make
          def run
            item = pass_on
            item.rect = Rect.new(1, 2)
            nil
          end
          run
        RUBY

        it { expect(children(run, :region_parameters)).to include(region_of(rect_site)) }
      end

      context "with a stored object read out of the object that a method returns" do
        let(:source) { <<~RUBY }
          #{storing_prelude}def make = Box.new(GlobalItem.new)
          def run
            box = make
            box.item.rect = Rect.new(1, 2)
            nil
          end
          run
        RUBY

        it { expect(children(run, :region_parameters)).to include(region_of(rect_site)) }
      end

      context "with a store in the object that only refers to a stored object" do
        let(:source) { <<~RUBY }
          #{storing_prelude}def make = Box.new(GlobalItem.new)
          def run
            box = make
            box.rect = Rect.new(1, 2)
            nil
          end
          run
        RUBY

        it { expect(region_declarations(run_scope, :body)).to include(region_of(rect_site)) }
      end

      context "with a stored object passed to a method that stores in it" do
        let(:source) { <<~RUBY }
          #{storing_prelude}def put(item)
            item.rect = Rect.new(1, 2)
            nil
          end
          def run
            put(GlobalItem.new)
            nil
          end
          run
        RUBY

        let(:put_call) { run_calls.find { it.fetch(:fields).fetch(:name) == :put } }

        it { expect(children(run, :region_parameters)).to include(region_of(put_call)) }
      end

      context "with a stored object that a method yields" do
        let(:source) { <<~RUBY }
          #{storing_prelude}def give
            yield GlobalItem.new
            nil
          end
          def run
            give { |item| item.rect = Rect.new(1, 2) }
            nil
          end
          run
        RUBY

        it { expect(children(run, :region_parameters)).to include(region_of(rect_site)) }
      end

      context "with a stored object that a Proc returns" do
        let(:source) { <<~RUBY }
          #{storing_prelude}class Proc
            def call(...) = Primitive.proc_call(...)
          end
          def run
            maker = -> { GlobalItem.new }
            item = maker.call
            item.rect = Rect.new(1, 2)
            nil
          end
          run
        RUBY

        it { expect(children(run, :region_parameters)).to include(region_of(rect_site)) }
      end

      context "with a stored object returned after a store through what keeps it" do
        let(:source) { <<~RUBY }
          #{storing_prelude}def run
            box = Box.new(nil)
            item = BoxedItem.new(box)
            box.item.rect = Rect.new(1, 2)
            item
          end
          run.rect
        RUBY

        it { expect(children(run, :region_parameters)).to include(region_of(rect_site)) }
      end

      context "with an object that initialize stores in an object that its argument only leads to" do
        let(:framing_prelude) { <<~RUBY }
          #{storing_prelude}class Frame
            attr_accessor :box
          end
          class FramedItem < Item
            def initialize(frame)
              frame.box.item = self
            end
          end
        RUBY

        context "with a store in the object that new returns" do
          let(:source) { <<~RUBY }
            #{framing_prelude}def run(kept)
              frame = Frame.new
              frame.box = kept.box
              item = FramedItem.new(frame)
              item.rect = Rect.new(1, 2)
              nil
            end
            kept = Frame.new
            kept.box = Box.new(nil)
            run(kept)
          RUBY

          it { expect(children(run, :region_parameters)).to include(region_of(rect_site)) }
        end

        context "with a store in the object that another method passes on" do
          let(:source) { <<~RUBY }
            #{framing_prelude}def make(kept)
              frame = Frame.new
              frame.box = kept.box
              FramedItem.new(frame)
            end
            def run(kept)
              item = make(kept)
              item.rect = Rect.new(1, 2)
              nil
            end
            kept = Frame.new
            kept.box = Box.new(nil)
            run(kept)
          RUBY

          it { expect(children(run, :region_parameters)).to include(region_of(rect_site)) }
        end

        context "with a store through a variable before the method returns the object" do
          let(:source) { <<~RUBY }
            #{framing_prelude}def run
              kept = Frame.new
              kept.box = Box.new(nil)
              frame = Frame.new
              frame.box = kept.box
              item = FramedItem.new(frame)
              kept.box.item.rect = Rect.new(1, 2)
              item
            end
            run.rect
          RUBY

          it { expect(children(run, :region_parameters)).to include(region_of(rect_site)) }
        end
      end
    end

    context "with a method that stores in an object that its argument only leads to" do
      let(:holding_prelude) { <<~RUBY }
        #{prelude}class Object
          def initialize = nil
        end
        class Item
          attr_accessor :rect
        end
        class Holder
          attr_accessor :item, :holder, :rect
        end
        def put(holder)
          holder.item.rect = Rect.new(1, 2)
          nil
        end
      RUBY
      let(:definitions) { nodes_of_kind(tree, :method_definition) }
      let(:run) { definitions.find { it.fetch(:fields).fetch(:name) == :run } }
      let(:run_scope) { children(run, :body).fetch(0) }
      let(:run_calls) { nodes_of_kind(run, :call) }
      let(:put_call) { run_calls.find { it.fetch(:fields).fetch(:name) == :put } }

      context "with an object read from a parameter" do
        let(:source) { <<~RUBY }
          #{holding_prelude}def run(kept)
            holder = Holder.new
            holder.item = kept.item
            put(holder)
            nil
          end
          kept = Holder.new
          kept.item = Item.new
          run(kept)
          kept.item.rect
        RUBY

        let(:run_call) { calls.find { it.fetch(:fields).fetch(:name) == :run } }

        it { expect(children(run, :region_parameters)).to match([region_of(put_call)]) }
        it { expect(region_declarations(program_scope, :body)).to include(region_of(run_call)) }
      end

      context "with an object read from self" do
        let(:source) { <<~RUBY }
          #{holding_prelude}class Holder
            def run
              holder = Holder.new
              holder.item = @item
              put(holder)
              nil
            end
          end
          kept = Holder.new
          kept.item = Item.new
          kept.run
          kept.item.rect
        RUBY

        it { expect(children(run, :region_parameters)).to match([region_of(put_call)]) }
      end

      context "with an object read from a global variable" do
        let(:source) { <<~RUBY }
          #{holding_prelude}def run
            holder = Holder.new
            holder.item = $kept.item
            put(holder)
            nil
          end
          $kept = Holder.new
          $kept.item = Item.new
          run
        RUBY

        let(:run_call) { calls.find { it.fetch(:fields).fetch(:name) == :run } }

        it { expect(children(run, :region_parameters)).to match([region_of(put_call)]) }
        it { expect(region_declarations(tree, :programs)).to include(region_of(run_call)) }
      end

      context "with an object that the caller creates and stores in a parameter" do
        let(:source) { <<~RUBY }
          #{holding_prelude}def run(kept)
            item = Item.new
            holder = Holder.new
            holder.item = item
            kept.item = item
            put(holder)
            nil
          end
          kept = Holder.new
          run(kept)
          kept.item
        RUBY

        it { expect(children(run, :region_parameters)).to include(region_of(put_call)) }
      end

      context "with an object that a variable declared outside an if also leads to" do
        let(:source) { <<~RUBY }
          #{holding_prelude}def run(flag)
            kept = Holder.new
            kept.item = Item.new
            if flag
              holder = Holder.new
              holder.item = kept.item
              put(holder)
            end
            kept.item.rect
            nil
          end
          run(true)
        RUBY

        it { expect(region_declarations(run_scope, :body)).to include(region_of(put_call)) }
      end

      context "with a method that passes its parameter on" do
        let(:source) { <<~RUBY }
          #{holding_prelude}def pass_on(holder) = put(holder)
          def run(kept)
            holder = Holder.new
            holder.item = kept.item
            pass_on(holder)
            nil
          end
          kept = Holder.new
          kept.item = Item.new
          run(kept)
        RUBY

        let(:pass_on_call) { run_calls.find { it.fetch(:fields).fetch(:name) == :pass_on } }

        it { expect(children(run, :region_parameters)).to match([region_of(pass_on_call)]) }
      end

      context "with a method that calls itself with what its parameter keeps" do
        let(:source) { <<~RUBY }
          #{holding_prelude}def append(holder)
            if holder.holder
              append(holder.holder)
            else
              holder.holder = Holder.new
            end
            nil
          end
          def run(kept)
            holder = Holder.new
            holder.holder = kept.holder
            append(holder)
            nil
          end
          kept = Holder.new
          kept.holder = Holder.new
          run(kept)
        RUBY

        let(:append_call) { run_calls.find { it.fetch(:fields).fetch(:name) == :append } }

        it { expect(children(run, :region_parameters)).to match([region_of(append_call, :Holder)]) }
      end

      context "with an argument that the method stores there" do
        let(:source) { <<~RUBY }
          #{holding_prelude}def put_rect(holder, rect)
            holder.item.rect = rect
            nil
          end
          def run(kept)
            holder = Holder.new
            holder.item = kept.item
            put_rect(holder, Rect.new(1, 2))
            nil
          end
          kept = Holder.new
          kept.item = Item.new
          run(kept)
        RUBY

        let(:rect_site) { run_calls.select { it.fetch(:fields).fetch(:name) == :new }.last }

        it { expect(children(run, :region_parameters)).to match([region_of(rect_site)]) }
      end

      context "with a lambda that passes a captured variable to the method" do
        let(:source) { <<~RUBY }
          #{holding_prelude}class Proc
            def call(...) = Primitive.proc_call(...)
          end
          def run(kept)
            holder = Holder.new
            holder.item = kept.item
            putter = -> { put(holder) }
            putter.call
            nil
          end
          kept = Holder.new
          kept.item = Item.new
          run(kept)
        RUBY

        let(:run_call) { calls.find { it.fetch(:fields).fetch(:name) == :run } }

        it { expect(region_declarations(program_scope, :body)).to include(received_region_of(run_call)) }
      end

      context "with a method that stores in the argument itself" do
        let(:source) { <<~RUBY }
          #{holding_prelude}def put_here(holder)
            holder.rect = Rect.new(1, 2)
            nil
          end
          def run(kept)
            holder = Holder.new
            holder.item = kept.item
            put_here(holder)
            nil
          end
          kept = Holder.new
          kept.item = Item.new
          run(kept)
        RUBY

        let(:put_here_call) { run_calls.find { it.fetch(:fields).fetch(:name) == :put_here } }

        it { expect(children(run, :region_parameters)).to be_empty }
        it { expect(region_declarations(run_scope, :body)).to include(region_of(put_here_call)) }
      end

      context "with an argument that also keeps the object of a parameter" do
        let(:source) { <<~RUBY }
          #{holding_prelude}def run(kept)
            holder = Holder.new
            holder.item = Item.new
            holder.holder = kept
            put(holder)
            nil
          end
          run(Holder.new)
        RUBY

        it { expect(children(run, :region_parameters)).to be_empty }
        it { expect(region_declarations(run_scope, :body)).to include(region_of(put_call)) }
      end
    end

    context "with objects that a called method returns" do
      let(:returning_prelude) { <<~RUBY }
        #{prelude}class Object
          def initialize = nil
        end
        class Body
          attr_accessor :rect
        end
        def make = Rect.new(1, 2)
        flag = true
      RUBY
      let(:method_definitions) { nodes_of_kind(tree, :method_definition) }
      let(:program_calls) { calls - method_definitions.flat_map { nodes_of_kind(it, :call) } }
      let(:make_calls) { program_calls.select { it.fetch(:fields).fetch(:name) == :make } }

      context "with an object that the method creates" do
        let(:source) { <<~RUBY }
          #{returning_prelude}rect = make
          rect.w
        RUBY

        let(:make) { method_definitions.find { it.fetch(:fields).fetch(:name) == :make } }

        it { expect(children(make, :region_parameters)).to match([region_of(nodes_of_kind(make, :call).fetch(0))]) }
        it { expect(region_declarations(program_scope, :body)).to match([region_of(make_calls.fetch(0))]) }
      end

      context "with two calls to the method" do
        let(:source) { <<~RUBY }
          #{returning_prelude}first = make
          second = make
          first.w
          second.w
        RUBY

        it { expect(region_declarations(program_scope, :body)).to match(make_calls.map { region_of(it) }) }
      end

      context "with an object read only in the body of an if" do
        let(:source) { <<~RUBY }
          #{returning_prelude}if flag
            rect = make
            rect.w
          end
        RUBY

        let(:if_node) { nodes_of_kind(tree, :if).fetch(0) }

        it { expect(region_declarations(if_node, :statements)).to match([region_of(make_calls.fetch(0))]) }
      end

      context "with a method that returns either its parameter or an object that it creates" do
        let(:source) { <<~RUBY }
          #{returning_prelude}def pick(rect, given)
            return rect if given
            Rect.new(3, 4)
          end
          rect = pick(Rect.new(1, 2), true)
          rect.w
        RUBY

        let(:pick_call) { program_calls.find { it.fetch(:fields).fetch(:name) == :pick } }
        let(:new_call) { program_calls.find { it.fetch(:fields).fetch(:name) == :new } }

        it { expect(region_declarations(program_scope, :body)).to match([region_of(pick_call), region_of(new_call)]) }
      end

      context "with an object that return passes out of the method" do
        let(:source) { <<~RUBY }
          #{returning_prelude}def early(flag)
            return Rect.new(1, 2) if flag
            nil
          end
          early(flag)
          nil
        RUBY

        let(:early_call) { program_calls.find { it.fetch(:fields).fetch(:name) == :early } }

        it { expect(region_declarations(program_scope, :body)).to match([region_of(early_call)]) }
      end

      context "with an object that another method returns" do
        let(:source) { <<~RUBY }
          #{returning_prelude}def make_through
            rect = make
            rect
          end
          rect = make_through
          rect.w
        RUBY

        let(:through_call) { program_calls.find { it.fetch(:fields).fetch(:name) == :make_through } }

        it { expect(region_declarations(program_scope, :body)).to match([region_of(through_call)]) }
      end

      context "with an object that the caller stores in an object in an outer chain" do
        let(:source) { <<~RUBY }
          #{returning_prelude}body = Body.new
          if flag
            body.rect = make
            nil
          end
          body.rect
          nil
        RUBY

        let(:body_site) { program_calls.find { it.fetch(:fields).fetch(:name) == :new } }
        let(:expected_regions) { [region_of(body_site, :Body), region_of(make_calls.fetch(0))] }

        it { expect(region_declarations(program_scope, :body)).to match(expected_regions) }
      end

      context "with an object that the caller assigns to a global variable" do
        let(:source) { <<~RUBY }
          #{returning_prelude}$rect = make
          nil
        RUBY

        it { expect(region_declarations(tree, :programs)).to match([region_of(make_calls.fetch(0))]) }
      end

      context "with an object stored in the object that the method returns" do
        let(:source) { <<~RUBY }
          #{returning_prelude}def make_body
            body = Body.new
            body.rect = Rect.new(1, 2)
            body
          end
          body = make_body
          body.rect
          nil
        RUBY

        let(:make_body_call) { program_calls.find { it.fetch(:fields).fetch(:name) == :make_body } }

        it { expect(region_declarations(program_scope, :body)).to match(regions_of(make_body_call, :Body, :Rect)) }
      end

      context "with an object that initialize creates as its value" do
        let(:source) { <<~RUBY }
          #{returning_prelude}class Holder
            def initialize
              Rect.new(1, 2)
            end
          end
          Holder.new
          nil
        RUBY

        let(:holder_site) { program_calls.find { it.fetch(:fields).fetch(:name) == :new } }

        it { expect(region_declarations(program_scope, :body)).to match([region_of(holder_site, :Holder)]) }
      end

      context "with an object that an attribute writer creates as its value" do
        let(:source) { <<~RUBY }
          #{returning_prelude}class Holder
            def width=(value)
              Rect.new(value, 2)
            end
          end
          holder = Holder.new
          width = (holder.width = 1)
          width
        RUBY

        let(:write) { nodes_of_kind(program_scope, :write).last }
        let(:writer_call) { program_calls.find { it.fetch(:fields).fetch(:name) == :width= } }

        it { expect(region_declarations(write, :value)).to match([region_of(writer_call)]) }
      end
    end

    context "with a singleton method that creates an object through super" do
      let(:square_prelude) { <<~RUBY }
        #{prelude}class Square < Rect
          def self.new(w) = super(w, w)
        end
      RUBY
      let(:program_call) { calls.last }

      context "with an object that the method returns" do
        let(:source) { <<~RUBY }
          #{square_prelude}Square.new(1)
          nil
        RUBY

        let(:method_definitions) { nodes_of_kind(tree, :method_definition) }
        let(:square_new) { method_definitions.find { nodes_of_kind(it, :super).any? } }
        let(:super_node) { nodes_of_kind(square_new, :super).fetch(0) }

        it { expect(children(square_new, :region_parameters)).to match([region_of(super_node, :Square)]) }
        it { expect(region_declarations(program_scope, :body)).to match([region_of(program_call, :Square)]) }
      end

      context "with an object that the method does not return" do
        let(:source) { <<~RUBY }
          #{square_prelude}class Square
            def self.new(w)
              square = super(w, w)
              square.w
            end
          end
          Square.new(1)
        RUBY

        let(:super_node) { nodes_of_kind(tree, :super).last }
        let(:method_scope) { nodes_of_kind(tree, :scope).select { nodes_of_kind(it, :super).any? }.last }

        it { expect(region_declarations(method_scope, :body)).to match([region_of(super_node, :Square)]) }
        it { expect(children(program_call, :region_arguments)).to be_empty }
      end
    end

    context "with a block that a super without a block hands on" do
      let(:super_prelude) { <<~RUBY }
        #{prelude}class Object
          def initialize = nil
          Primitive.builtin_def :proc, returns: Proc, parameters: {}
        end
        class Proc
          def call(...) = Primitive.proc_call(...)
        end
        class Base
          def pick = yield
        end
        class Picker < Base
          def pick = super
        end
      RUBY
      let(:definitions) { nodes_of_kind(tree, :method_definition) }
      let(:measure) { definitions.find { it.fetch(:fields).fetch(:name) == :measure } }
      let(:site) { nodes_of_kind(measure, :call).find { it.fetch(:fields).fetch(:name) == :new } }

      context "with an object that return in the block gives" do
        let(:source) { <<~RUBY }
          #{super_prelude}def measure(picker)
            picker.pick { return Rect.new(1, 2) }
          end
          measure(Picker.new).w
        RUBY

        it { expect(children(measure, :region_parameters)).to match([include(fields: { name: nil, type: :Rect })]) }
      end

      context "with an object that is the last value of the block" do
        let(:source) { <<~RUBY }
          #{super_prelude}def measure(picker)
            rect = Rect.new(1, 2)
            picker.pick { rect }
          end
          measure(Picker.new).w
        RUBY

        it { expect(children(measure, :region_parameters)).to include(region_of(site)) }
      end

      context "with an argument of super that the block stores in a variable around it" do
        let(:source) { <<~RUBY }
          #{super_prelude}class Base
            def give(rect) = yield(rect)
          end
          class Picker
            def give = super(Rect.new(1, 2))
          end
          def measure(picker)
            kept = nil
            picker.give { |rect| kept = rect; nil }
            take(kept)
          end
          measure(Picker.new)
        RUBY

        let(:give) { definitions.find { nodes_of_kind(it, :super).any? { |node| children(node, :arguments).any? } } }

        it { expect(children(give, :region_parameters)).to match([include(fields: { name: nil, type: :Rect })]) }
      end

      context "with a block that the method of the superclass keeps" do
        let(:source) { <<~RUBY }
          #{super_prelude}class Base
            def pick(&block)
              @block = block
              nil
            end
            def run = @block.call
          end
          def measure(picker)
            rect = Rect.new(1, 2)
            picker.pick { rect.w }
          end
          picker = Picker.new
          measure(picker)
          picker.run
        RUBY

        it { expect(children(measure, :region_parameters)).to include(region_of(site)) }
      end

      context "with a super that calls the builtin proc" do
        let(:source) { <<~RUBY }
          #{super_prelude}class Picker
            def proc(&block) = super
          end
          def measure(picker)
            rect = Rect.new(1, 2)
            picker.proc { rect.w }
          end
          measure(Picker.new).call
        RUBY

        it { expect(children(measure, :region_parameters)).to include(region_of(site)) }
      end

      context "with a Proc that the method assigns to the variable of its block" do
        let(:source) { <<~RUBY }
          #{super_prelude}class Base
            def pick(&block)
              @block = block
              nil
            end
            def run = @block.call
          end
          class Picker
            def pick(&block)
              rect = Rect.new(1, 2)
              block = proc { rect.w }
              block.call
              super
            end
          end
          picker = Picker.new
          picker.pick { 1 }
          picker.run
        RUBY

        let(:pick) { definitions.rfind { nodes_of_kind(it, :super).any? } }

        it { expect(children(pick, :region_parameters)).to be_empty }
      end

      context "with an object that a block given to super returns in place of the block of the method" do
        let(:source) { <<~RUBY }
          #{super_prelude}class Picker
            def pick(&block) = super { nil }
          end
          def measure(picker)
            rect = Rect.new(1, 2)
            picker.pick { rect }
          end
          measure(Picker.new)
        RUBY

        it { expect(children(measure, :region_parameters)).to be_empty }
      end

      context "with a block that creates its value from a variable around it" do
        let(:source) { <<~RUBY }
          #{super_prelude}def measure(picker, width)
            picker.pick { Rect.new(width, 2) }
          end
          measure(Picker.new, 1).w
        RUBY

        it { expect(children(measure, :region_parameters)).to match([include(fields: { name: nil, type: :Rect })]) }
      end

      context "with a block that creates its value from a variable around it and that super passes with &" do
        let(:source) { <<~RUBY }
          #{super_prelude}class Picker
            def pick(&block) = super(&block)
          end
          def measure(picker, width)
            picker.pick { Rect.new(width, 2) }
          end
          measure(Picker.new, 1).w
        RUBY

        it { expect(children(measure, :region_parameters)).to match([include(fields: { name: nil, type: :Rect })]) }
      end

      context "with an object that the block reads and does not give" do
        let(:source) { <<~RUBY }
          #{super_prelude}def measure(picker)
            rect = Rect.new(1, 2)
            picker.pick { Rect.new(rect.w, 2) }
          end
          measure(Picker.new).w
        RUBY

        it { expect(children(measure, :region_parameters)).not_to include(region_of(site)) }
      end

      context "with an object that the block stores in a variable around it and does not give" do
        let(:source) { <<~RUBY }
          #{super_prelude}def measure(picker)
            kept = Rect.new(1, 2)
            rect = picker.pick { kept = Rect.new(3, 4); Rect.new(5, 6) }
            take(kept)
            rect
          end
          measure(Picker.new).w
        RUBY

        it { expect(children(measure, :region_parameters)).to match([include(fields: { name: nil, type: :Rect })]) }
      end

      context "with an object that a Proc reads when the Proc is the value of the block" do
        let(:source) { <<~RUBY }
          #{super_prelude}def measure(picker)
            rect = Rect.new(1, 2)
            picker.pick { proc { rect.w } }
          end
          measure(Picker.new).call
        RUBY

        it { expect(children(measure, :region_parameters)).to include(region_of(site)) }
      end

      context "with an object that a block inside the block gives" do
        let(:source) { <<~RUBY }
          #{super_prelude}def measure(picker)
            rect = Rect.new(1, 2)
            picker.pick { picker.pick { rect } }
          end
          measure(Picker.new).w
        RUBY

        it { expect(children(measure, :region_parameters)).to include(region_of(site)) }
      end

      context "with an object passed to a method whose Proc gives the parameter" do
        let(:source) { <<~RUBY }
          #{super_prelude}def wrap(rect) = proc { rect }
          def measure
            rect = Rect.new(1, 2)
            wrap(rect).call
          end
          measure.w
        RUBY

        it { expect(children(measure, :region_parameters)).to include(region_of(site)) }
      end

      context "with an object that the receiver keeps and that a Proc of a method of the receiver gives" do
        let(:source) { <<~RUBY }
          #{super_prelude}class Base
            def keep(rect) = @rect = rect
            def reader = proc { @rect }
          end
          def measure(picker)
            rect = Rect.new(1, 2)
            picker.keep(rect)
            picker.reader.call
          end
          measure(Picker.new).w
        RUBY

        it { expect(children(measure, :region_parameters)).to include(region_of(site)) }
      end

      context "with an object that an object created in the method keeps and that a Proc of its method gives" do
        let(:source) { <<~RUBY }
          #{super_prelude}class Base
            def keep(rect) = @rect = rect
            def reader = proc { @rect }
          end
          def measure
            picker = Picker.new
            picker.keep(Rect.new(1, 2))
            picker.reader.call
          end
          measure.w
        RUBY

        let(:site) { nodes_of_kind(measure, :call).select { it.fetch(:fields).fetch(:name) == :new }.fetch(1) }

        it { expect(children(measure, :region_parameters)).to include(region_of(site)) }
      end

      context "with an object passed through a second method to a method whose Proc gives the parameter" do
        let(:source) { <<~RUBY }
          #{super_prelude}def wrap(rect) = proc { rect }
          def hand(rect) = wrap(rect)
          def measure
            rect = Rect.new(1, 2)
            reader = hand(rect)
            reader.call
          end
          measure.w
        RUBY

        it { expect(children(measure, :region_parameters)).to include(region_of(site)) }
      end

      context "with an object that the called method creates and that the Proc it returns gives" do
        let(:source) { <<~RUBY }
          #{super_prelude}def make
            rect = Rect.new(1, 2)
            proc { rect }
          end
          def measure
            reader = make
            reader.call
          end
          measure.w
        RUBY

        it { expect(children(measure, :region_parameters)).to match([include(fields: { name: nil, type: :Rect })]) }
      end
    end

    context "with an object that the default value of a parameter creates" do
      let(:method_definitions) { nodes_of_kind(tree, :method_definition) }
      let(:measure) { method_definitions.find { it.fetch(:fields).fetch(:name) == :measure } }
      let(:measure_scope) { children(measure, :body).fetch(0) }
      let(:measure_call) { calls.last }
      let(:default_site) { nodes_of_kind(measure, :call).find { it.fetch(:fields).fetch(:name) == :new } }

      context "with a positional parameter" do
        let(:source) { <<~RUBY }
          #{prelude}def measure(rect = Rect.new(1, 2)) = rect.w
          measure
        RUBY

        it { expect(region_declarations(measure_scope, :body)).to match([region_of(default_site)]) }
        it { expect(children(measure, :region_parameters)).to be_empty }
      end

      context "with a keyword parameter" do
        let(:source) { <<~RUBY }
          #{prelude}def measure(rect: Rect.new(1, 2)) = rect.w
          measure
        RUBY

        it { expect(region_declarations(measure_scope, :body)).to match([region_of(default_site)]) }
      end

      context "with an object read only in the default value" do
        let(:source) { <<~RUBY }
          #{prelude}def measure(width = Rect.new(1, 2).w) = width
          measure
        RUBY

        it { expect(region_declarations(measure_scope, :body)).to match([region_of(default_site)]) }
      end

      context "with a method that returns the parameter" do
        let(:source) { <<~RUBY }
          #{prelude}def measure(rect = Rect.new(1, 2)) = rect
          measure
          nil
        RUBY

        it { expect(children(measure, :region_parameters)).to match([region_of(default_site)]) }
        it { expect(region_declarations(program_scope, :body)).to match([region_of(measure_call)]) }
      end
    end

    context "with an object that a part of the default value of a method creates apart from the rest" do
      let(:literal_prelude) { <<~RUBY }
        #{prelude}class Object
          Primitive.builtin_def :proc, returns: Proc, parameters: {}
        end
        class Proc
          def call(...) = Primitive.proc_call(...)
        end
        class String
        end
        class Exception
          def initialize = nil
        end
      RUBY
      let(:measure) { nodes_of_kind(tree, :method_definition).find { it.fetch(:fields).fetch(:name) == :measure } }
      let(:measure_scope) { children(measure, :body).fetch(0) }
      let(:default_site) { nodes_of_kind(measure, :call).find { it.fetch(:fields).fetch(:name) == :new } }

      context "with a block" do
        let(:source) { <<~RUBY }
          #{literal_prelude}def measure(width = proc { Rect.new(1, 2).w }.call) = width
          measure
        RUBY

        let(:block_scope) { children(nodes_of_kind(measure, :block).fetch(0), :body).fetch(0) }

        it { expect(region_declarations(block_scope, :body)).to match([region_of(default_site)]) }
        it { expect(region_declarations(measure_scope, :body)).to be_empty }
      end

      context "with a lambda that raises" do
        let(:source) { <<~RUBY }
          #{literal_prelude}def measure(width = ->(w) { w ? 1 : Primitive.raise_exception(Exception) }.call(true)) = width
          measure
        RUBY

        it { expect(region_declarations(measure_scope, :body)).to be_empty }
      end

      context "with a loop that reads the object in the same run" do
        let(:source) { <<~RUBY }
          #{literal_prelude}def measure(again, width = (while again; again = false; take(Rect.new(1, 2)); end; 1)) = width
          measure(true)
        RUBY

        let(:while_node) { nodes_of_kind(measure, :while).fetch(0) }

        it { expect(region_declarations(while_node, :statements)).to match([region_of(default_site)]) }
      end

      context "with a loop that keeps the object of its last run for the body of the method" do
        let(:source) { <<~RUBY }
          #{literal_prelude}def measure(again, rect = (while again; again = false; r = Rect.new("\#{"a"}b", 2); end; r)) = take(rect)
          measure(true)
        RUBY

        let(:while_node) { nodes_of_kind(measure, :while).fetch(0) }

        it { expect(region_declarations(measure_scope, :body)).to include(received_region_of(while_node)) }
      end

      context "with statements that retry runs again" do
        let(:source) { <<~RUBY }
          #{literal_prelude}def fail = Primitive.raise_exception(Exception)
          def measure(again, width = begin
            take(Rect.new(1, 2))
            again ? fail : 2
          rescue Exception
            again = false
            retry
          end) = width
          measure(true)
        RUBY

        let(:begin_node) { nodes_of_kind(measure, :begin).fetch(0) }

        it { expect(region_declarations(begin_node, :statements)).to match([region_of(default_site)]) }
      end

      context "with a string that retry makes again when the call passes the argument" do
        let(:source) { <<~RUBY }
          #{literal_prelude}def fail = Primitive.raise_exception(Exception)
          def measure(again, width = begin
            take("\#{"a"}b")
            again ? fail : 2
          rescue Exception
            again = false
            retry
          end) = width
          measure(true, 3)
        RUBY

        it { expect(region_declarations(measure_scope, :body)).to be_empty }
      end

      context "with a condition" do
        let(:source) { <<~RUBY }
          #{literal_prelude}def measure(flag, width = (flag ? Rect.new(1, 2).w : 1)) = width
          measure(true)
        RUBY

        it { expect(region_declarations(measure_scope, :body)).to match([region_of(default_site)]) }
      end

      context "with statements that no retry runs again" do
        let(:source) { <<~RUBY }
          #{literal_prelude}def fail = Primitive.raise_exception(Exception)
          def measure(flag, width = begin
            take(Rect.new(1, 2))
            flag ? fail : 2
          rescue Exception
            3
          end) = width
          measure(true)
        RUBY

        it { expect(region_declarations(measure_scope, :body)).to include(region_of(default_site)) }
      end
    end

    context "with an object that the default value of a parameter of a block or a lambda creates" do
      let(:closure_prelude) { <<~RUBY }
        #{prelude}class Object
          Primitive.builtin_def :proc, returns: Proc, parameters: {}
        end
        class Proc
          def call(...) = Primitive.proc_call(...)
        end
      RUBY
      let(:literal) { [*nodes_of_kind(tree, :block), *nodes_of_kind(tree, :lambda)].fetch(0) }
      let(:literal_scope) { children(literal, :body).fetch(0) }
      let(:default_site) { nodes_of_kind(literal, :call).find { it.fetch(:fields).fetch(:name) == :new } }

      context "with a block whose body reads the parameter" do
        let(:source) { <<~RUBY }
          #{closure_prelude}proc { |rect = Rect.new(1, 2)| rect.w }.call
        RUBY

        it { expect(region_declarations(literal_scope, :body)).to match([region_of(default_site)]) }
      end

      context "with a block whose next default value reads the parameter" do
        let(:source) { <<~RUBY }
          #{closure_prelude}proc { |rect = Rect.new(1, 2), width = rect.w| width }.call
        RUBY

        it { expect(region_declarations(literal_scope, :body)).to match([region_of(default_site)]) }
      end

      context "with a lambda whose body reads the keyword parameter" do
        let(:source) { <<~RUBY }
          #{closure_prelude}->(rect: Rect.new(1, 2)) { rect.w }.call
        RUBY

        it { expect(region_declarations(literal_scope, :body)).to match([region_of(default_site)]) }
      end

      context "with a closure that the default value calls" do
        let(:source) { <<~RUBY }
          #{closure_prelude}proc { |width, height = proc { width }.call| height }.call(1)
        RUBY

        let(:environment) { nodes_of_kind(tree, :environment).fetch(0) }
        let(:region) { environment.fetch(:fields).fetch(:regions).fetch(0) }

        it { expect(region_ids(literal_scope, :body)).to eq([region]) }
      end

      context "with an object read only in the default value" do
        let(:source) { <<~RUBY }
          #{closure_prelude}proc { |width = Rect.new(1, 2).w| width }.call
        RUBY

        let(:parameter) { children(literal, :positional_parameters).fetch(0) }

        it { expect(region_declarations(parameter, :value)).to match([region_of(default_site)]) }
      end
    end

    context "with a recursive method that creates at most one object that outlives it" do
      let(:recursive_prelude) { <<~RUBY }
        #{prelude}class Object
          def initialize = nil
        end
        class Body
          attr_accessor :rect, :other
        end
        flag = true
      RUBY
      let(:method_definitions) { nodes_of_kind(tree, :method_definition) }
      let(:program_calls) { calls - method_definitions.flat_map { nodes_of_kind(it, :call) } }

      context "with a call as the value of the method" do
        let(:source) { <<~RUBY }
          #{recursive_prelude}def make(done)
            return Rect.new(1, 2) if done
            make(true)
          end
          make(false)
          nil
        RUBY

        let(:make) { method_definitions.find { it.fetch(:fields).fetch(:name) == :make } }
        let(:make_calls) { nodes_of_kind(make, :call) }

        it { expect(children(make, :region_parameters)).to match([region_of(make_calls.fetch(0))]) }
        it { expect(children(make, :region_parameters)).to match([region_of(make_calls.fetch(1))]) }
        it { expect(region_declarations(program_scope, :body)).to match([region_of(program_calls.last)]) }
      end

      context "with an object that one branch stores in a parameter and a call in the other branch" do
        let(:source) { <<~RUBY }
          #{recursive_prelude}def fill(body, done)
            if done
              body.rect = Rect.new(1, 2)
            else
              fill(body, true)
            end
            nil
          end
          body = Body.new
          fill(body, false)
          body.rect
          nil
        RUBY

        let(:fill) { method_definitions.find { it.fetch(:fields).fetch(:name) == :fill } }
        let(:fill_call) { nodes_of_kind(fill, :call).last }

        it { expect(children(fill, :region_parameters)).to match([region_of(fill_call)]) }
      end

      context "with a call to a second method that calls the method in each branch" do
        let(:source) { <<~RUBY }
          #{recursive_prelude}def make(done)
            return Rect.new(1, 2) if done
            make_through(done)
          end
          def make_through(done)
            if done
              make(done)
            else
              make(true)
            end
          end
          make(false)
          nil
        RUBY

        let(:make_through) { method_definitions.find { it.fetch(:fields).fetch(:name) == :make_through } }
        let(:make_calls) { nodes_of_kind(make_through, :call) }

        it { expect(children(make_through, :region_parameters)).to match([region_of(make_calls.fetch(0))]) }
        it { expect(children(make_through, :region_parameters)).to match([region_of(make_calls.fetch(1))]) }
      end

      context "with a method that calls the recursive method twice" do
        let(:source) { <<~RUBY }
          #{recursive_prelude}def make(done)
            return Rect.new(1, 2) if done
            make(true)
          end
          def fill(body)
            body.rect = make(false)
            body.other = make(false)
            nil
          end
          body = Body.new
          fill(body)
          body.rect
          nil
        RUBY

        let(:fill) { method_definitions.find { it.fetch(:fields).fetch(:name) == :fill } }
        let(:make_calls) { nodes_of_kind(fill, :call).select { it.fetch(:fields).fetch(:name) == :make } }

        it { expect(children(fill, :region_parameters)).to match(make_calls.map { region_of(it) }) }
      end
    end

    context "with a recursive method that creates objects that outlive it in each call" do
      let(:node_prelude) { <<~RUBY }
        #{prelude}class Object
          def initialize = nil
        end
        class Node
          attr_accessor :child, :other
        end
        flag = true
      RUBY
      let(:method_definitions) { nodes_of_kind(tree, :method_definition) }
      let(:program_calls) { calls - method_definitions.flat_map { nodes_of_kind(it, :call) } }
      let(:definition) { method_definitions.select { it.fetch(:fields).fetch(:name) == method_name }.last }
      let(:definition_scope) { children(definition, :body).fetch(0) }
      let(:definition_calls) { nodes_of_kind(definition, :call) }
      let(:definition_sites) { definition_calls.select { it.fetch(:fields).fetch(:name) == :new } }
      let(:recursive_calls) { definition_calls.select { it.fetch(:fields).fetch(:name) == method_name } }
      let(:moved_regions) { children(definition, :moved_regions).map { it.fetch(:fields) } }

      context "with a list that the method returns" do
        let(:source) { <<~RUBY }
          #{node_prelude}def build(done)
            node = Node.new
            node.child = build(true) unless done
            node
          end
          list = build(false)
          list.child
          nil
        RUBY

        let(:method_name) { :build }
        let(:site_region) { region_of(definition_sites.fetch(0), :Node) }
        let(:expected_regions) { [site_region, received_region_of(recursive_calls.fetch(0))] }
        let(:declared_regions) { region_declarations(definition_scope, :body) }
        let(:expected_moves) { declared_regions.map { include(region: it.fetch(:id), destinations: []) } }

        it { expect(declared_regions).to match(expected_regions) }
        it { expect(moved_regions).to match(expected_moves) }
        it { expect(children(definition, :region_parameters)).to be_empty }
        it { expect(region_declarations(program_scope, :body)).to match([received_region_of(program_calls.fetch(0))]) }
      end

      context "with a tree that the method returns" do
        let(:source) { <<~RUBY }
          #{node_prelude}def build(done)
            return nil if done
            left = build(true)
            right = build(true)
            node = Node.new
            node.child = left
            node.other = right
            node
          end
          build(false)
          nil
        RUBY

        let(:method_name) { :build }
        let(:received_regions) { recursive_calls.map { received_region_of(it) } }
        let(:expected_regions) { [*received_regions, region_of(definition_sites.fetch(0), :Node)] }

        it { expect(region_declarations(definition_scope, :body)).to match(expected_regions) }
        it { expect(moved_regions.size).to eq(3) }
      end

      context "with either of two objects that the method returns" do
        let(:source) { <<~RUBY }
          #{node_prelude}def best(done)
            node = Node.new
            return node if done
            other = best(true)
            done ? node : other
          end
          best(false)
          nil
        RUBY

        let(:method_name) { :best }
        let(:site_region) { region_of(definition_sites.fetch(0), :Node) }
        let(:expected_regions) { [site_region, received_region_of(recursive_calls.fetch(0))] }

        it { expect(region_declarations(definition_scope, :body)).to match(expected_regions) }
      end

      context "with a call in the body of an if after the object" do
        let(:source) { <<~RUBY }
          #{node_prelude}def build(done)
            if done
              Node.new
            else
              node = Node.new
              node.child = build(true)
              node
            end
          end
          build(false)
          nil
        RUBY

        let(:method_name) { :build }

        it { expect(region_declarations(definition_scope, :body).size).to eq(2) }
        it { expect(moved_regions.size).to eq(2) }
      end

      context "with two methods that call each other" do
        let(:source) { <<~RUBY }
          #{node_prelude}def build(done)
            node = Node.new
            node.child = build_child(done)
            node
          end
          def build_child(done)
            return nil if done
            build(true)
          end
          build(false)
          nil
        RUBY

        let(:method_name) { :build_child }
        let(:build_call) { definition_calls.fetch(0) }

        it { expect(children(definition, :region_parameters)).to be_empty }
        it { expect(region_declarations(definition_scope, :body)).to match([received_region_of(build_call)]) }
        it { expect(moved_regions.size).to eq(1) }
      end
    end

    context "with a recursive method whose paths evaluate the object and the call in each kind of structure" do
      let(:path_prelude) { <<~RUBY }
        #{prelude}class Object
          def initialize = nil
          def raise(...) = Primitive.raise_exception(...)
        end
        class Exception
          def initialize(message = nil) = nil
        end
        class StandardError < Exception
        end
        class Node
          attr_accessor :child
        end
        flag = true
      RUBY
      let(:method_definitions) { nodes_of_kind(tree, :method_definition) }
      let(:definition) { method_definitions.select { %i[build fill].include?(it.fetch(:fields).fetch(:name)) }.last }
      let(:moved_regions) { children(definition, :moved_regions) }

      context "with a branch of a case for each" do
        let(:source) { <<~RUBY }
          #{path_prelude}def build(done)
            case
            when done then Node.new
            else build(true)
            end
          end
          build(false)
          nil
        RUBY

        it { expect(moved_regions).to be_empty }
      end

      context "with a branch of an unless for each" do
        let(:source) { <<~RUBY }
          #{path_prelude}def build(done)
            unless done
              build(true)
            else
              Node.new
            end
          end
          build(false)
          nil
        RUBY

        it { expect(moved_regions).to be_empty }
      end

      context "with the object in the body of an if before the call" do
        let(:source) { <<~RUBY }
          #{path_prelude}def fill(node, done)
            if flag?
              node.child = Node.new
            end
            fill(node, true) unless done
            nil
          end
          def flag? = true
          node = Node.new
          fill(node, false)
          node.child
          nil
        RUBY

        it { expect(moved_regions.size).to eq(2) }
      end

      context "with a loop that only return leaves before the call" do
        let(:source) { <<~RUBY }
          #{path_prelude}def build(done)
            while done
              return Node.new
            end
            build(true)
          end
          build(false)
          nil
        RUBY

        it { expect(moved_regions).to be_empty }
      end

      context "with a loop that break leaves before the call" do
        let(:source) { <<~RUBY }
          #{path_prelude}def fill(node, done)
            while flag?
              node.child = Node.new
              break
            end
            fill(node, true) unless done
            nil
          end
          def flag? = true
          node = Node.new
          fill(node, false)
          node.child
          nil
        RUBY

        it { expect(moved_regions.size).to eq(2) }
      end

      context "with the call in a rescue clause" do
        let(:source) { <<~RUBY }
          #{path_prelude}def build(done)
            begin
              node = Node.new
              raise StandardError unless done
              node
            rescue StandardError
              build(true)
            end
          end
          build(false)
          nil
        RUBY

        it { expect(moved_regions.size).to eq(2) }
      end

      context "with the object and the call in two rescue clauses" do
        let(:source) { <<~RUBY }
          #{path_prelude}class FirstError < StandardError
          end
          def build(done)
            begin
              raise FirstError if done
              raise StandardError
            rescue FirstError
              Node.new
            rescue StandardError
              build(true)
            end
          end
          build(false)
          nil
        RUBY

        it { expect(moved_regions).to be_empty }
      end

      context "with the call in an ensure clause after return" do
        let(:source) { <<~RUBY }
          #{path_prelude}def fill(node, done)
            begin
              return node.child = Node.new
            ensure
              fill(node, true) unless done
            end
          end
          node = Node.new
          fill(node, false)
          node.child
          nil
        RUBY

        it { expect(moved_regions.size).to eq(2) }
      end

      context "with the call on the right side of an and" do
        let(:source) { <<~RUBY }
          #{path_prelude}def fill(node, more)
            node.child = Node.new
            more && fill(node, false)
            nil
          end
          node = Node.new
          fill(node, true)
          node.child
          nil
        RUBY

        it { expect(moved_regions.size).to eq(2) }
      end

      context "with the object in the default value of a parameter" do
        let(:source) { <<~RUBY }
          #{path_prelude}def build(done, node = Node.new)
            node.child = build(true) unless done
            node
          end
          build(false)
          nil
        RUBY

        it { expect(moved_regions.size).to eq(2) }
      end
    end

    context "with a recursive method that stores an object in each call" do
      let(:storing_prelude) { <<~RUBY }
        #{prelude}class Object
          def initialize = nil
        end
        class Node
          attr_accessor :child
        end
      RUBY
      let(:method_definitions) { nodes_of_kind(tree, :method_definition) }
      let(:program_calls) { calls - method_definitions.flat_map { nodes_of_kind(it, :call) } }
      let(:definition) { method_definitions.select { it.fetch(:fields).fetch(:name) == method_name }.last }
      let(:definition_scope) { children(definition, :body).fetch(0) }
      let(:definition_calls) { nodes_of_kind(definition, :call) }
      let(:moved_regions) { children(definition, :moved_regions).map { it.fetch(:fields) } }
      let(:destinations) { moved_regions.map { it.fetch(:destinations) } }

      context "with a parameter that the objects are stored in" do
        let(:source) { <<~RUBY }
          #{storing_prelude}def fill(done, node)
            node.child = Node.new
            fill(true, node) unless done
            nil
          end
          node = Node.new
          fill(false, node)
          node.child
          nil
        RUBY

        let(:method_name) { :fill }
        let(:fill_call) { program_calls.find { it.fetch(:fields).fetch(:name) == :fill } }

        it { expect(destinations).to match([[], []]) }
        it { expect(region_declarations(program_scope, :body)).to include(received_region_of(fill_call)) }
      end

      context "with self that the objects are stored in" do
        let(:source) { <<~RUBY }
          #{storing_prelude}class Node
            def fill(done)
              @child = Node.new
              fill(true) unless done
              nil
            end
          end
          node = Node.new
          node.fill(false)
          node.child
          nil
        RUBY

        let(:method_name) { :fill }

        it { expect(destinations).to match([[], []]) }
      end

      context "with a global variable that the objects are stored in" do
        let(:source) { <<~RUBY }
          #{storing_prelude}def keep(done)
            $node = Node.new
            keep(true) unless done
            nil
          end
          keep(false)
          nil
        RUBY

        let(:method_name) { :keep }

        it { expect(destinations).to match([[tree.fetch(:id)], [tree.fetch(:id)]]) }
        it { expect(region_declarations(tree, :programs)).to match([received_region_of(program_calls.fetch(0))]) }
      end

      context "with a caller that returns only the nil that the method gives" do
        let(:source) { <<~RUBY }
          #{storing_prelude}def fill(done, node)
            node.child = Node.new
            fill(true, node) unless done
            nil
          end
          def measure
            fill(false, Node.new)
          end
          measure
        RUBY

        let(:method_name) { :measure }

        it { expect(moved_regions).to be_empty }
      end

      context "with initialize that creates an object of the same class" do
        let(:source) { <<~RUBY }
          #{storing_prelude}class Node
            def initialize(done)
              @child = Node.new(true) unless done
            end
          end
          node = Node.new(false)
          node.child
          nil
        RUBY

        let(:method_name) { :initialize }
        let(:site) { definition_calls.fetch(0) }
        let(:expected_regions) { [region_of(site, :Node), received_region_of(site)] }
        let(:node_new) { method_definitions.find { it.fetch(:id) == site.fetch(:fields).fetch(:callee) } }
        let(:new_scope) { children(node_new, :body).fetch(0) }
        let(:new_instance) { nodes_of_kind(node_new, :new_instance).fetch(0) }
        let(:program_site) { program_calls.find { it.fetch(:fields).fetch(:name) == :new } }
        let(:program_regions) { [region_of(program_site, :Node), received_region_of(program_site)] }
        let(:received_region) { new_instance.fetch(:fields).fetch(:received_region) }
        let(:new_moved_regions) { children(node_new, :moved_regions).map { it.fetch(:fields) } }

        it { expect(region_declarations(definition_scope, :body)).to match(expected_regions) }
        it { expect(destinations).to match([[], []]) }
        it { expect(children(node_new, :region_parameters)).to match([include(fields: { name: nil, type: :Node })]) }
        it { expect(region_declarations(new_scope, :body)).to match([received_region_of(new_instance)]) }
        it { expect(new_moved_regions).to match([include(region: received_region, destinations: [])]) }
        it { expect(region_declarations(program_scope, :body)).to match(program_regions) }
      end
    end

    context "with a method that receives the objects of a recursion" do
      let(:receiving_prelude) { <<~RUBY }
        #{prelude}class Object
          def initialize = nil
        end
        class Node
          attr_accessor :child
        end
        def build(done)
          node = Node.new
          node.child = build(true) unless done
          node
        end
      RUBY
      let(:method_definitions) { nodes_of_kind(tree, :method_definition) }
      let(:program_calls) { calls - method_definitions.flat_map { nodes_of_kind(it, :call) } }
      let(:receive) { method_definitions.find { it.fetch(:fields).fetch(:name) == :receive } }
      let(:receive_scope) { children(receive, :body).fetch(0) }
      let(:build_call) { nodes_of_kind(receive, :call).find { it.fetch(:fields).fetch(:name) == :build } }
      let(:receive_call) { program_calls.find { it.fetch(:fields).fetch(:name) == :receive } }
      let(:received_region) { build_call.fetch(:fields).fetch(:received_region) }
      let(:moved_regions) { children(receive, :moved_regions).map { it.fetch(:fields) } }

      context "with a method that returns them" do
        let(:source) { <<~RUBY }
          #{receiving_prelude}def receive = build(false)
          node = receive
          node.child
          nil
        RUBY

        it { expect(region_declarations(receive_scope, :body)).to match([received_region_of(build_call)]) }
        it { expect(moved_regions).to match([include(region: received_region, destinations: [])]) }
        it { expect(region_declarations(program_scope, :body)).to match([received_region_of(receive_call)]) }
      end

      context "with a method that stores them in a parameter" do
        let(:source) { <<~RUBY }
          #{receiving_prelude}def receive(node)
            node.child = build(false)
            nil
          end
          node = Node.new
          receive(node)
          node.child
          nil
        RUBY

        it { expect(moved_regions).to match([include(region: received_region, destinations: [])]) }
      end

      context "with a method that reads them only in the body of an if" do
        let(:source) { <<~RUBY }
          #{receiving_prelude}def receive(flag)
            if flag
              node = build(false)
              node.child
              nil
            end
          end
          receive(true)
        RUBY

        let(:if_node) { nodes_of_kind(receive, :if).fetch(0) }

        it { expect(region_declarations(if_node, :statements)).to match([received_region_of(build_call)]) }
        it { expect(moved_regions).to be_empty }
        it { expect(receive_call.fetch(:fields).fetch(:received_region)).to be_nil }
      end
    end

    context "with a node that stores an object" do
      let(:holding_prelude) { <<~RUBY }
        #{prelude}class Object
          def initialize = nil
        end
        class Array
          def []=(index, value)
            Primitive.array_store(index, value)
          end
        end
        class Node
          attr_accessor :child
        end
        class Holder
          attr_accessor :kept
        end
        def chain(done)
          node = Node.new
          node.child = chain(true) unless done
          node
        end
        flag = true
      RUBY
      let(:targets) { nodes_of_kind(tree, :instance_variable_target) }
      let(:target) { targets.find { it.fetch(:fields).fetch(:name) == target_name } }
      let(:primitive_calls) { nodes_of_kind(tree, :primitive_call) }
      let(:range) { nodes_of_kind(tree, :range).fetch(0) }
      let(:array_store) { primitive_calls.find { it.fetch(:fields).fetch(:name) == :array_store } }

      context "with an instance variable that takes an object of the recursion" do
        let(:source) { <<~RUBY }
          #{holding_prelude}holder = Holder.new
          holder.kept = chain(false)
          holder.kept
          nil
        RUBY

        let(:target_name) { :@child }

        it { expect(records_holder(target)).to be(true) }
      end

      context "with an instance variable that takes an object in a region of the caller" do
        let(:source) { <<~RUBY }
          #{holding_prelude}holder = Holder.new
          holder.kept = Rect.new(1, 2)
          holder.kept
          nil
        RUBY

        let(:target_name) { :@kept }

        it { expect(records_holder(target)).to be(false) }
      end

      context "with an instance variable that takes an object that only a loop moves" do
        let(:source) { <<~RUBY }
          #{holding_prelude}head = nil
          while flag
            holder = Holder.new
            holder.kept = head
            head = holder
          end
          head
          nil
        RUBY

        let(:target_name) { :@kept }

        it { expect(records_holder(target)).to be(false) }
      end

      context "with an element of an array that takes an object of the recursion" do
        let(:source) { <<~RUBY }
          #{holding_prelude}list = [nil]
          list[0] = chain(false)
          nil
        RUBY

        it { expect(records_holder(array_store)).to be(true) }
      end

      context "with an element of an array that takes an object in a region of the caller" do
        let(:source) { <<~RUBY }
          #{holding_prelude}list = [nil]
          list[0] = Rect.new(1, 2)
          nil
        RUBY

        it { expect(records_holder(array_store)).to be(false) }
      end

      context "with an array literal that takes an object of the recursion" do
        let(:source) { <<~RUBY }
          #{holding_prelude}[chain(false)]
          nil
        RUBY

        it { expect(records_holder(arrays.fetch(0))).to be(true) }
      end

      context "with an array literal that takes an object in a region of the caller" do
        let(:source) { <<~RUBY }
          #{holding_prelude}[Rect.new(1, 2)]
          nil
        RUBY

        it { expect(records_holder(arrays.fetch(0))).to be(false) }
      end

      context "with a range literal that takes an object of the recursion as its end" do
        let(:source) { <<~RUBY }
          #{holding_prelude}(nil..chain(false))
          nil
        RUBY

        it { expect(records_holder(range)).to be(true) }
      end

      context "with a range literal that takes an object in a region of the caller as its end" do
        let(:source) { <<~RUBY }
          #{holding_prelude}(nil..Rect.new(1, 2))
          nil
        RUBY

        it { expect(records_holder(range)).to be(false) }
      end

      context "with variables that closures capture" do
        let(:closure_prelude) { <<~RUBY }
          #{holding_prelude}class Object
            Primitive.builtin_def :proc, returns: Proc, parameters: {}
          end
          class Runner
            def run
              @running = true
              yield 1
            end
          end
        RUBY
        let(:environments) { nodes_of_kind(tree, :environment) }
        let(:environment) { environments.fetch(0) }
        let(:node_variable) { variable_id(program_scope, :node) }
        let(:local_targets) { nodes_of_kind(tree, :local_variable_target) }
        let(:node_targets) { local_targets.select { it.fetch(:fields).fetch(:variable) == node_variable } }

        context "with a captured variable that takes an object of the recursion" do
          let(:source) { <<~RUBY }
            #{closure_prelude}node = nil
            reader = proc { node }
            node = chain(false)
            reader
            nil
          RUBY

          it { expect(node_targets.map { records_holder(it) }).to eq([false, true]) }
          it { expect(records_holder(environment)).to be(false) }
        end

        context "with a variable that no closure captures" do
          let(:source) { <<~RUBY }
            #{closure_prelude}node = chain(false)
            node
            nil
          RUBY

          it { expect(records_holder(node_targets.fetch(0))).to be_nil }
        end

        context "with a captured parameter that takes an object of the recursion" do
          let(:source) { <<~RUBY }
            #{closure_prelude}def keep(node) = proc { node }
            keep(chain(false))
            nil
          RUBY

          it { expect(records_holder(environment)).to be(true) }
        end

        context "with a captured parameter that takes an object in a region of the caller" do
          let(:source) { <<~RUBY }
            #{closure_prelude}def keep(node) = proc { node }
            keep(Rect.new(1, 2))
            nil
          RUBY

          it { expect(records_holder(environment)).to be(false) }
        end

        context "with a captured self that is an object of the recursion" do
          let(:source) { <<~RUBY }
            #{closure_prelude}class Node
              def reader = proc { @child }
            end
            chain(false).reader
            nil
          RUBY

          it { expect(records_holder(environment)).to be(true) }
        end

        context "with a Proc of the recursion that a super to the builtin proc makes" do
          let(:source) { <<~RUBY }
            #{closure_prelude}class Maker
              def proc(&block) = super
              def chain(done)
                holder = Holder.new
                holder.kept = chain(true) unless done
                proc { holder }
              end
            end
            Maker.new.chain(false)
            nil
          RUBY

          let(:target_name) { :@kept }

          it { expect(records_holder(target)).to be(true) }
        end

        context "with a Proc of the recursion as the block of a method that calls super" do
          let(:handing_prelude) { <<~RUBY }
            #{closure_prelude}class Maker
              def chain(done)
                holder = Holder.new
                holder.kept = chain(true) unless done
                proc { holder }
              end
            end
            class Keeper
              def keep(&block)
                @block = block
                nil
              end
            end
          RUBY
          let(:target_name) { :@block }

          context "with a super without a block" do
            let(:source) { <<~RUBY }
              #{handing_prelude}class SmallKeeper < Keeper
                def keep(&block) = super
              end
              SmallKeeper.new.keep(&Maker.new.chain(false))
              nil
            RUBY

            it { expect(records_holder(target)).to be(true) }
          end

          context "with a super that has its own block" do
            let(:source) { <<~RUBY }
              #{handing_prelude}class SmallKeeper < Keeper
                def keep(&block) = super { 1 }
              end
              SmallKeeper.new.keep(&Maker.new.chain(false))
              nil
            RUBY

            it { expect(records_holder(target)).to be(false) }
          end
        end

        context "with an environment around it that a recursion creates" do
          let(:source) { <<~RUBY }
            #{closure_prelude}def nest(width, done)
              inner = nil
              inner = nest(width, true) unless done
              Runner.new.run do |height|
                proc do
                  inner
                  width
                  height
                end
              end
            end
            nest(1, false)
            nil
          RUBY

          let(:inner) { environments.find { it.fetch(:fields).fetch(:outer) } }

          it { expect(records_holder(inner)).to be(true) }
        end
      end

      context "with interpolated strings" do
        let(:string_prelude) { <<~RUBY }
          #{holding_prelude}class String
            def size = 1
          end
          class Holder
            def rename(name)
              @name = "label \#{name}"
              nil
            end
            def name = @name
          end
        RUBY

        context "with a string that a method makes and stores in self" do
          let(:source) { <<~RUBY }
            #{string_prelude}holder = Holder.new
            holder.rename("a")
            holder.name
            nil
          RUBY

          let(:target_name) { :@name }

          it { expect(records_holder(target)).to be(true) }
        end

        context "with a string that stays in the frame that makes it" do
          let(:source) { <<~RUBY }
            #{string_prelude}class Integer
              def to_s = "1"
            end
            holder = Holder.new
            holder.kept = "label \#{"a".size}"
            holder.kept
            nil
          RUBY

          let(:target_name) { :@kept }

          it { expect(records_holder(target)).to be(false) }
        end
      end
    end

    context "with exceptions" do
      let(:error_prelude) { <<~RUBY }
        #{prelude}class Exception
          def initialize = nil
        end
        class StandardError < Exception
        end
        class FirstError < StandardError
        end
        class SecondError < StandardError
        end
        class RectError < StandardError
          attr_accessor :rect
          def initialize(rect)
            @rect = rect
          end
        end
        flag = true
      RUBY
      let(:failing_call_prelude) { <<~RUBY }
        #{error_prelude}class NilClass
          def half(rest) = rest
        end
        class Integer
          def half = 1
        end
      RUBY
      let(:run) { nodes_of_kind(tree, :method_definition).find { it.fetch(:fields).fetch(:name) == :run } }
      let(:run_scope) { children(run, :body).fetch(0) }
      let(:run_sites) { nodes_of_kind(run, :call).select { it.fetch(:fields).fetch(:name) == :new } }
      let(:raises) { nodes_of_kind(tree, :raise_exception) }

      context "with a raise that creates the exception" do
        let(:source) { <<~RUBY }
          #{error_prelude}def run
            Primitive.raise_exception(FirstError)
          end
          begin
            run
          rescue FirstError
            nil
          end
        RUBY

        let(:expected_region) { created_exception_region_of(raises.fetch(0), :FirstError) }

        it { expect(region_declarations(run_scope, :body)).to match([expected_region]) }
      end

      context "with a raise in an if that creates the exception" do
        let(:source) { <<~RUBY }
          #{error_prelude}def run(flag)
            if flag
              Primitive.raise_exception(FirstError)
            end
          end
          begin
            run(flag)
          rescue FirstError
            nil
          end
        RUBY

        let(:expected_region) { created_exception_region_of(raises.fetch(0), :FirstError) }

        it { expect(region_declarations(nodes_of_kind(run, :if).fetch(0), :statements)).to match([expected_region]) }
      end

      context "with an ensure clause that raises an exception into the variable of the rescue clause before it" do
        let(:source) { <<~RUBY }
          #{error_prelude}class Holder
            attr_accessor :rect
            def initialize(rect)
              @rect = rect
            end
          end
          def run(holder, flag)
            begin
              Primitive.raise_exception(RectError.new(holder.rect)) if flag
            rescue RectError => e
              rect = e.rect
              take(rect)
            ensure
              begin
                made = Rect.new(1, 2)
                Primitive.raise_exception(RectError.new(made)) if flag
              rescue RectError => e
                rect = e.rect
                holder.rect = made
              end
            end
            nil
          end
          run(Holder.new(nil), flag)
        RUBY

        let(:begin_node) { nodes_of_kind(run, :begin).fetch(0) }
        let(:clause) { children(begin_node, :rescue_clauses).find { it.fetch(:kind) == :rescue } }
        let(:clause_sites) { nodes_of_kind(clause, :call).select { it.fetch(:fields).fetch(:name) == :new } }
        let(:expected_region) { region_of(clause_sites.fetch(1), :RectError) }

        it { expect(region_declarations(begin_node, :rescue_clauses)).to match([expected_region]) }
      end

      context "with a raise whose initialize creates an object" do
        let(:source) { <<~RUBY }
          #{error_prelude}class WideError < StandardError
            attr_reader :rect
            def initialize
              @rect = Rect.new(1, 2)
            end
          end
          def run
            Primitive.raise_exception(WideError)
          end
          begin
            run
          rescue WideError
            nil
          end
        RUBY

        let(:created_region) { created_exception_region_of(raises.fetch(0), :WideError) }
        let(:expected_regions) { [created_region, *exception_regions_of(raises.fetch(0), :Rect)] }

        it { expect(region_declarations(run_scope, :body)).to match(expected_regions) }
      end

      context "with an array and a range that an exception takes out of the method" do
        let(:source) { <<~RUBY }
          #{error_prelude}class ListError < StandardError
            attr_reader :list
            def initialize(list)
              @list = list
              @range = 1..2
            end
          end
          def run
            Primitive.raise_exception(ListError.new([1, 2]))
          end
          begin
            run
          rescue ListError
            nil
          end
        RUBY

        let(:list_region) { arrays.fetch(0).fetch(:fields).fetch(:region) }
        let(:exception_regions) { nodes_of_kind(run, :exception_region).map { it.values_at(:id, :fields) } }
        let(:types) { exception_regions.map { it.fetch(1).fetch(:type) } }

        it { expect(exception_regions).to include([list_region, { type: :"Array[Int32]" }]) }
        it { expect(types).to contain_exactly(:"Array[Int32]", :ListError, :"Range[Int32, Int32]") }
      end

      context "with an array that an exception holds only until its own method rescues it" do
        let(:source) { <<~RUBY }
          #{error_prelude}class ListError < StandardError
            def initialize(list)
              @list = list
            end
          end
          def run
            begin
              Primitive.raise_exception(ListError.new([1, 2]))
            rescue ListError
              nil
            end
          end
          run
        RUBY

        let(:list_region) { literal_region(arrays.fetch(0), :"Array[Int32]") }

        it { expect(region_declarations(run_scope, :body)).to include(list_region) }
        it { expect(children(run, :region_parameters)).to be_empty }
      end

      context "with failures whose exceptions create objects" do
        let(:source) { <<~RUBY }
          #{failing_call_prelude}class ArgumentError < StandardError
            attr_reader :rect
            def initialize(message = nil)
              @rect = Rect.new(1, 2)
              $last = Rect.new(3, 4)
            end
          end
          $limit = 1
          def run = $limit.half
          begin
            run
          rescue ArgumentError => e
            e.rect.w
          end
        RUBY

        let(:definition) { children(tree, :failures).fetch(0) }
        let(:definition_scope) { children(definition, :body).fetch(0) }
        let(:failure) { nodes_of_kind(definition, :raise_exception).fetch(0) }
        let(:held_region) { exception_regions_of(failure, :Rect).fetch(0) }
        let(:kept_region) { passed_regions(failure).fetch(1) }
        let(:expected_regions) { [created_exception_region_of(failure, :ArgumentError), held_region] }

        it { expect(region_declarations(definition_scope, :body)).to match(expected_regions) }
        it { expect(region_ids_of_parameters(definition)).to match([kept_region]) }
        it { expect(region_declarations(tree, :programs).size).to eq(1) }
      end

      context "with a raise whose initialize assigns the exception to a global variable" do
        let(:source) { <<~RUBY }
          #{error_prelude}class KeepError < StandardError
            def initialize
              $kept = self
            end
          end
          begin
            Primitive.raise_exception(KeepError)
          rescue KeepError
            nil
          end
          $kept
        RUBY

        it { expect(region_declarations(tree, :programs)).to match([raised_region_of(raises.fetch(0), :KeepError)]) }
      end

      context "with a raise in a method whose initialize assigns the exception to a global variable" do
        let(:source) { <<~RUBY }
          #{error_prelude}class KeepError < StandardError
            def initialize
              @rect = Rect.new(1, 2)
              $kept = self
            end
          end
          def run
            Primitive.raise_exception(KeepError)
          end
          begin
            run
          rescue KeepError
            nil
          end
          $kept
        RUBY

        let(:run_call) { calls.find { it.fetch(:fields).fetch(:name) == :run } }
        let(:error_region) { raised_region_of(raises.fetch(0), :KeepError) }
        let(:rect_region) { region_of(raises.fetch(0)) }
        let(:program_regions) { regions_of(run_call, :KeepError, :Rect) }

        it { expect(children(run, :region_parameters)).to contain_exactly(error_region, rect_region) }
        it { expect(region_declarations(run_scope, :body)).to be_empty }
        it { expect(region_declarations(tree, :programs)).to contain_exactly(*program_regions) }
      end

      context "with a raise whose initialize stores the exception in its message" do
        let(:source) { <<~RUBY }
          class String
            attr_accessor :error
          end
          #{error_prelude}class KeepError < StandardError
            def initialize(message)
              message.error = self
            end
          end
          def run
            message = "m"
            begin
              Primitive.raise_exception(KeepError, message)
            rescue KeepError
              nil
            end
            message.error
            nil
          end
          run
        RUBY

        it { expect(region_declarations(run_scope, :body)).to match([raised_region_of(raises.fetch(0), :KeepError)]) }
      end

      context "with a raise whose initialize stores the exception in the exception itself" do
        let(:source) { <<~RUBY }
          #{error_prelude}class LoopError < StandardError
            def initialize
              @me = self
            end
          end
          def run
            Primitive.raise_exception(LoopError)
          end
          begin
            run
          rescue LoopError
            nil
          end
        RUBY

        let(:expected_region) { created_exception_region_of(raises.fetch(0), :LoopError) }

        it { expect(region_declarations(run_scope, :body)).to match([expected_region]) }
      end

      context "with a failure whose initialize assigns the exception to a global variable" do
        let(:source) { <<~RUBY }
          #{failing_call_prelude}class ArgumentError < StandardError
            def initialize(message = nil)
              $kept = self
            end
          end
          $limit = 1
          def run = $limit.half
          begin
            run
          rescue ArgumentError
            nil
          end
          $kept
        RUBY

        let(:definition) { children(tree, :failures).fetch(0) }
        let(:raised_region) { raises.fetch(0).fetch(:fields).fetch(:region) }

        it { expect(region_ids_of_parameters(definition)).to match([raised_region]) }
      end

      context "with a store in a rescued exception that the raising method stored" do
        let(:storing_prelude) { <<~RUBY }
          #{error_prelude}class Box
            attr_accessor :error
          end
          class ItemError < StandardError
            attr_accessor :rect
          end
          class GlobalError < ItemError
            def initialize
              $kept = self
            end
          end
          class BoxedError < ItemError
            def initialize(box)
              box.error = self
            end
          end
        RUBY
        let(:rect_site) { run_sites.last }

        context "with a raise of a class whose initialize assigns the exception to a global variable" do
          let(:source) { <<~RUBY }
            #{storing_prelude}def run
              Primitive.raise_exception(GlobalError)
            rescue GlobalError => e
              e.rect = Rect.new(1, 2)
              nil
            end
            run
          RUBY

          let(:run_call) { calls.find { it.fetch(:fields).fetch(:name) == :run } }
          let(:program_regions) { regions_of(run_call, :GlobalError, :Rect) }

          it { expect(children(run, :region_parameters)).to include(region_of(rect_site)) }
          it { expect(region_declarations(tree, :programs)).to match(program_regions) }
        end

        context "with an exception that initialize stores in an argument of another method" do
          let(:source) { <<~RUBY }
            #{storing_prelude}class Box
              def initialize = nil
            end
            def fail_with(box)
              Primitive.raise_exception(BoxedError.new(box))
            end
            def run(box)
              fail_with(box)
            rescue BoxedError => e
              e.rect = Rect.new(1, 2)
              nil
            end
            run(Box.new)
          RUBY

          it { expect(children(run, :region_parameters)).to include(region_of(rect_site)) }
        end

        context "with an exception that initialize stores in an object that its argument only leads to" do
          let(:framing_prelude) { <<~RUBY }
            #{storing_prelude}class Frame
              def initialize = nil
              attr_accessor :box
            end
            class FramedError < ItemError
              def initialize(frame)
                frame.box.error = self
              end
            end
            def fail_with(frame)
              Primitive.raise_exception(FramedError.new(frame))
            end
          RUBY

          context "with the argument that the method of the rescue clause gives" do
            let(:source) { <<~RUBY }
              #{framing_prelude}class Box
                def initialize = nil
              end
              def run(kept)
                frame = Frame.new
                frame.box = kept.box
                fail_with(frame)
              rescue FramedError => e
                e.rect = Rect.new(1, 2)
                nil
              end
              kept = Frame.new
              kept.box = Box.new
              run(kept)
            RUBY

            it { expect(children(run, :region_parameters)).to include(region_of(rect_site)) }
          end

          context "with the argument that a method between the two gives" do
            let(:source) { <<~RUBY }
              #{framing_prelude}class Box
                def initialize = nil
              end
              def pass_on(kept)
                frame = Frame.new
                frame.box = kept.box
                fail_with(frame)
              end
              def run(kept)
                pass_on(kept)
              rescue FramedError => e
                e.rect = Rect.new(1, 2)
                nil
              end
              kept = Frame.new
              kept.box = Box.new
              run(kept)
            RUBY

            it { expect(children(run, :region_parameters)).to include(region_of(rect_site)) }
          end
        end

        context "with an exception that another method assigns to a global variable before it raises the exception" do
          let(:source) { <<~RUBY }
            #{storing_prelude}def fail_after_store
              error = ItemError.new
              $kept = error
              Primitive.raise_exception(error)
            end
            def run
              fail_after_store
            rescue ItemError => e
              e.rect = Rect.new(1, 2)
              nil
            end
            run
          RUBY

          it { expect(children(run, :region_parameters)).to include(region_of(rect_site)) }
        end

        context "with a stored exception that another clause raises again" do
          let(:source) { <<~RUBY }
            #{storing_prelude}class Box
              def initialize = nil
            end
            def pass_on(box)
              Primitive.raise_exception(BoxedError.new(box))
            rescue BoxedError
              Primitive.raise_exception
            end
            def run(box)
              pass_on(box)
            rescue BoxedError => e
              e.rect = Rect.new(1, 2)
              nil
            end
            run(Box.new)
          RUBY

          it { expect(children(run, :region_parameters)).to include(region_of(rect_site)) }
        end

        context "with a failure whose initialize assigns the exception to a global variable" do
          let(:source) { <<~RUBY }
            #{storing_prelude}class NilClass
              def half(rest) = rest
            end
            class Integer
              def half = 1
            end
            class ArgumentError < GlobalError
              def initialize(message = nil)
                super()
              end
            end
            $limit = 1
            def run
              $limit.half
            rescue ArgumentError => e
              e.rect = Rect.new(1, 2)
              nil
            end
            run
          RUBY

          it { expect(children(run, :region_parameters)).to include(region_of(rect_site)) }
        end

        context "with a clause that rescues an exception that nothing stored" do
          let(:source) { <<~RUBY }
            #{storing_prelude}def run
              Primitive.raise_exception(ItemError)
            rescue GlobalError
              nil
            rescue ItemError => e
              e.rect = Rect.new(1, 2)
              nil
            end
            run
          RUBY

          it { expect(children(run, :region_parameters)).not_to include(region_of(rect_site)) }
        end
      end

      context "with a call for nil that raises an exception whose initialize stores an object in a global variable" do
        let(:failing_prelude) { <<~RUBY }
          #{failing_call_prelude}class Node
            def initialize(rest)
              @rest = rest
            end
          end
          class ArgumentError < StandardError
            def initialize(message = nil)
              $last = #{created}
            end
          end
        RUBY
        let(:failures) { nodes_of_kind(tree, :failure) }
        let(:failure_regions) { failures.map { passed_regions(it) } }

        context "when a method has two of the calls and the program calls the method twice" do
          let(:created) { "Rect.new(1, 2)" }
          let(:source) { <<~RUBY }
            #{failing_prelude}def run
              begin
                $limit.half
              rescue ArgumentError
                nil
              end
              $limit.half
            rescue ArgumentError
              nil
            end
            run
            run
            $limit = 1
          RUBY

          let(:run_calls) { calls.select { it.fetch(:fields).fetch(:name) == :run } }

          it { expect(failure_regions).to match(region_ids_of_parameters(run).map { [it] }) }
          it { expect(run_calls.flat_map { passed_regions(it) }).to match(region_ids(tree, :programs)) }
          it { expect(region_ids(tree, :programs).size).to eq(4) }
        end

        context "when a loop runs the call again" do
          let(:created) { "Rect.new(1, 2)" }
          let(:source) { <<~RUBY }
            #{failing_prelude}while flag
              begin
                $limit.half
              rescue ArgumentError
                nil
              end
            end
            $limit = 1
          RUBY

          it { expect(failure_regions).to match([region_ids(tree, :programs)]) }
          it { expect(region_ids(tree, :programs).size).to eq(2) }
          it { expect(holders_of(failures.fetch(0))).to eq([[:$last]]) }
        end

        context "when a loop runs the call again and each object refers to the one before it" do
          let(:created) { "Node.new($last)" }
          let(:source) { <<~RUBY }
            #{failing_prelude}def run(flag)
              while flag
                begin
                  $limit.half
                rescue ArgumentError
                  nil
                end
              end
            end
            run(true)
            $limit = 1
          RUBY

          let(:while_node) { nodes_of_kind(run, :while).fetch(0) }

          it { expect(moves_of(while_node).map(&:first)).to include(*failure_regions.flatten) }
          it { expect(moves_of(run).map(&:first)).to eq([while_node.fetch(:fields).fetch(:received_region)]) }
        end

        context "when a recursive method runs the call each time" do
          let(:created) { "Rect.new(1, 2)" }
          let(:source) { <<~RUBY }
            #{failing_prelude}def run(flag)
              begin
                $limit.half
              rescue ArgumentError
                nil
              end
              run(false) if flag
              nil
            end
            run(true)
            $limit = 1
          RUBY

          let(:recursive_call) { nodes_of_kind(run, :call).find { it.fetch(:fields).fetch(:name) == :run } }
          let(:moved_ids) { [*failure_regions.flatten, recursive_call.fetch(:fields).fetch(:received_region)] }

          it { expect(moves_of(run).map(&:first)).to match(moved_ids) }
          it { expect(children(run, :region_parameters)).to be_empty }
        end
      end

      context "with an exception that leaves the method that creates it" do
        let(:source) { <<~RUBY }
          #{error_prelude}def run(flag)
            error = RectError.new(Rect.new(1, 2))
            return if flag
            Primitive.raise_exception(error)
          end
          begin
            run(flag)
          rescue RectError => e
            e.rect.w
          end
        RUBY

        let(:error_region) { exception_regions_of(run_sites.fetch(0), :RectError) }
        let(:rect_region) { exception_regions_of(run_sites.fetch(1), :Rect) }

        it { expect(region_declarations(run_scope, :body)).to match([*error_region, *rect_region]) }
      end

      context "with an object assigned to an attribute of an exception that leaves the method" do
        let(:source) { <<~RUBY }
          #{error_prelude}def run(flag)
            error = RectError.new(nil)
            if flag
              error.rect = Rect.new(1, 2)
              nil
            end
            Primitive.raise_exception(error)
          end
          begin
            run(flag)
          rescue RectError => e
            nil
          end
        RUBY

        let(:error_region) { exception_regions_of(run_sites.fetch(0), :RectError) }
        let(:rect_region) { exception_regions_of(run_sites.fetch(1), :Rect) }

        it { expect(region_declarations(run_scope, :body)).to match([*error_region, *rect_region]) }
      end

      context "with an exception raised in an inner chain of the method that creates it" do
        let(:source) { <<~RUBY }
          #{error_prelude}def run(flag)
            if flag
              error = RectError.new(nil)
              Primitive.raise_exception(error)
            end
          end
          begin
            run(flag)
          rescue RectError
            nil
          end
        RUBY

        let(:if_statements) { region_declarations(nodes_of_kind(run, :if).fetch(0), :statements) }

        it { expect(if_statements).to match(exception_regions_of(run_sites.fetch(0), :RectError)) }
      end

      context "with an exception that a method creates without raising it" do
        let(:source) { <<~RUBY }
          #{error_prelude}def run
            error = RectError.new(nil)
            error.rect
            nil
          end
          run
        RUBY

        it { expect(region_declarations(run_scope, :body)).to match([region_of(run_sites.fetch(0), :RectError)]) }
      end

      context "with an exception that a begin around its creation rescues" do
        let(:source) { <<~RUBY }
          #{error_prelude}def run
            begin
              Primitive.raise_exception(RectError.new(Rect.new(1, 2)))
            rescue RectError => e
              e.rect.w
            end
          end
          run
        RUBY

        let(:error_region) { region_of(run_sites.fetch(0), :RectError) }
        let(:rect_region) { region_of(run_sites.fetch(1)) }

        it { expect(region_declarations(run_scope, :body)).to match([error_region, rect_region]) }
      end

      context "with an exception that the second rescue clause of a begin rescues" do
        let(:source) { <<~RUBY }
          #{error_prelude}def run(flag)
            begin
              Primitive.raise_exception(FirstError) if flag
              Primitive.raise_exception(RectError.new(nil))
            rescue FirstError
              nil
            rescue StandardError => e
              nil
            end
          end
          run(flag)
        RUBY

        it { expect(region_declarations(run_scope, :body)).to match([region_of(run_sites.fetch(0), :RectError)]) }
      end

      context "with an exception that a begin around its creation does not rescue" do
        let(:source) { <<~RUBY }
          #{error_prelude}def run
            begin
              Primitive.raise_exception(RectError.new(nil))
            rescue FirstError
              nil
            end
          end
          begin
            run
          rescue RectError
            nil
          end
        RUBY

        let(:begin_node) { nodes_of_kind(run, :begin).fetch(0) }
        let(:expected_regions) { exception_regions_of(run_sites.fetch(0), :RectError) }

        it { expect(region_declarations(begin_node, :statements)).to match(expected_regions) }
      end

      context "with an exception raised in a rescue clause of the begin that has a clause for it" do
        let(:source) { <<~RUBY }
          #{error_prelude}def run
            begin
              Primitive.raise_exception(FirstError)
            rescue FirstError
              Primitive.raise_exception(RectError.new(nil))
            rescue RectError
              nil
            end
          end
          begin
            run
          rescue RectError
            nil
          end
        RUBY

        let(:rescue_clause) { nodes_of_kind(run, :rescue).fetch(0) }
        let(:expected_regions) { exception_regions_of(run_sites.fetch(0), :RectError) }

        it { expect(region_declarations(rescue_clause, :statements)).to match(expected_regions) }
      end

      context "with an exception that no rescue clause of the program rescues" do
        let(:source) { <<~RUBY }
          #{error_prelude}if flag
            Primitive.raise_exception(RectError.new(Rect.new(1, 2)))
          end
        RUBY

        let(:expected_regions) { [region_of(sites.fetch(0), :RectError), region_of(sites.fetch(1))] }

        it { expect(region_declarations(tree, :programs)).to match(expected_regions) }
      end

      context "with an object that a rescue clause stores in an exception created around the begin" do
        let(:source) { <<~RUBY }
          #{error_prelude}def run(flag)
            begin
              Primitive.raise_exception(RectError.new(nil))
            rescue RectError => e
              if flag
                e.rect = Rect.new(1, 2)
                nil
              end
              e.rect
              nil
            end
          end
          run(flag)
        RUBY

        let(:expected_regions) { [region_of(run_sites.fetch(0), :RectError), region_of(run_sites.fetch(1))] }

        it { expect(region_declarations(run_scope, :body)).to match(expected_regions) }
      end

      context "with an object that a rescue clause stores in an exception of another method" do
        let(:source) { <<~RUBY }
          #{error_prelude}def fail_with_rect
            Primitive.raise_exception(RectError.new(nil))
          end
          def run(flag)
            begin
              fail_with_rect
            rescue RectError => e
              if flag
                e.rect = Rect.new(1, 2)
                nil
              end
              e.rect
              nil
            end
          end
          run(flag)
        RUBY

        let(:rescue_clause) { nodes_of_kind(run, :rescue).fetch(0) }

        it { expect(region_declarations(rescue_clause, :statements)).to match([region_of(run_sites.fetch(0))]) }
      end

      context "with an exception that a called method raises" do
        let(:raising_prelude) { <<~RUBY }
          #{error_prelude}class RectError < StandardError
            def fail_with_self = Primitive.raise_exception(self)
          end
          class Holder
            attr_accessor :rect, :error
            def initialize(error = nil)
              @error = error
            end
            def fail_with_error = Primitive.raise_exception(@error)
          end
          class Object
            def fail_with(error) = Primitive.raise_exception(error)
          end
        RUBY

        context "with self that a begin around the call rescues" do
          let(:source) { <<~RUBY }
            #{raising_prelude}def run
              begin
                RectError.new(nil).fail_with_self
              rescue RectError
                nil
              end
            end
            run
          RUBY

          it { expect(region_declarations(run_scope, :body)).to match([region_of(run_sites.fetch(0), :RectError)]) }
        end

        context "with an argument that leaves the calling method" do
          let(:source) { <<~RUBY }
            #{raising_prelude}def run
              fail_with(RectError.new(nil))
              nil
            end
            begin
              run
            rescue RectError
              nil
            end
          RUBY

          let(:expected_regions) { exception_regions_of(run_sites.fetch(0), :RectError) }

          it { expect(region_declarations(run_scope, :body)).to match(expected_regions) }
        end

        context "with an object that the called method also stores in an argument" do
          let(:source) { <<~RUBY }
            #{raising_prelude}def store_and_fail(holder)
              rect = Rect.new(1, 2)
              holder.rect = rect
              Primitive.raise_exception(RectError.new(rect))
            end
            def run
              begin
                holder = Holder.new
                store_and_fail(holder)
              rescue RectError => e
                e.rect.w
              end
            end
            run
          RUBY

          let(:begin_node) { nodes_of_kind(run, :begin).fetch(0) }
          let(:storing_call) { calls.find { it.fetch(:fields).fetch(:name) == :store_and_fail } }

          it { expect(region_declarations(run_scope, :body)).to match([region_of(storing_call)]) }
          it { expect(region_declarations(begin_node, :statements)).to match([region_of(run_sites.fetch(0), :Holder)]) }
        end

        context "with an object that a rescue clause stores in an exception held by an argument" do
          let(:source) { <<~RUBY }
            #{raising_prelude}def run(flag)
              holder = Holder.new(RectError.new(nil))
              begin
                holder.fail_with_error
              rescue RectError => e
                e.rect = Rect.new(1, 2)
                nil
              end
              holder.error.rect
              nil
            end
            run(flag)
          RUBY

          it { expect(region_declarations(run_scope, :body)).to include(region_of(run_sites.fetch(2))) }
        end

        context "with an object that a rescue clause stores in an exception of a global variable" do
          let(:source) { <<~RUBY }
            #{raising_prelude}$error = RectError.new(nil)
            def fail_with_global = Primitive.raise_exception($error)
            def run
              begin
                fail_with_global
              rescue RectError => e
                e.rect = Rect.new(1, 2)
                nil
              end
            end
            run
          RUBY

          let(:run_call) { calls.find { it.fetch(:fields).fetch(:name) == :run } }

          it { expect(region_declarations(tree, :programs)).to include(region_of(run_call)) }
        end
      end

      context "with a raise without an argument" do
        let(:raising_prelude) { <<~RUBY }
          #{error_prelude}class Object
            def raise_again = Primitive.raise_exception
          end
        RUBY
        let(:rescue_clause) { nodes_of_kind(run, :rescue).fetch(0) }

        context "with a rescue clause that raises its exception out of the method" do
          let(:source) { <<~RUBY }
            #{raising_prelude}def run
              begin
                Primitive.raise_exception(RectError.new(nil))
              rescue RectError
                Primitive.raise_exception
              end
            end
            begin
              run
            rescue RectError
              nil
            end
          RUBY

          let(:expected_regions) { exception_regions_of(run_sites.fetch(0), :RectError) }

          it { expect(region_declarations(run_scope, :body)).to match(expected_regions) }
        end

        context "with a rescue clause that calls a method that raises the exception again" do
          let(:source) { <<~RUBY }
            #{raising_prelude}def run
              begin
                Primitive.raise_exception(RectError.new(nil))
              rescue RectError
                raise_again
              end
            end
            begin
              run
            rescue RectError
              nil
            end
          RUBY

          let(:expected_regions) { exception_regions_of(run_sites.fetch(0), :RectError) }

          it { expect(region_declarations(run_scope, :body)).to match(expected_regions) }
        end

        context "with an object stored in the exception that the rescue clause raises again" do
          let(:source) { <<~RUBY }
            #{raising_prelude}def fail_with_rect
              Primitive.raise_exception(RectError.new(nil))
            end
            def run
              begin
                fail_with_rect
              rescue RectError => e
                e.rect = Rect.new(1, 2)
                Primitive.raise_exception
              end
            end
            begin
              run
            rescue RectError => e
              e.rect.w
            end
          RUBY

          let(:expected_regions) { exception_regions_of(run_sites.fetch(0), :Rect) }

          it { expect(region_declarations(rescue_clause, :statements)).to match(expected_regions) }
        end

        context "with a rescue clause that no exception reaches" do
          let(:source) { <<~RUBY }
            #{raising_prelude}def run
              begin
                nil
              rescue RectError => e
                Primitive.raise_exception
              end
            end
            run
          RUBY

          it { expect(region_declarations(run_scope, :body)).to be_empty }
        end

        context "with an object stored in the exception that the first of two clauses with one variable raises again" do
          let(:source) { <<~RUBY }
            #{raising_prelude}def fail_with_rect
              Primitive.raise_exception(RectError.new(nil))
            end
            def run
              begin
                fail_with_rect
              rescue RectError => e
                e.rect = Rect.new(1, 2)
                Primitive.raise_exception
              end
              begin
                fail_with_rect
              rescue RectError => e
                nil
              end
              e = nil
              e
              nil
            end
            begin
              run
            rescue RectError
              nil
            end
          RUBY

          let(:expected_regions) { exception_regions_of(run_sites.fetch(0), :Rect) }

          it { expect(region_declarations(run_scope, :body)).to match(expected_regions) }
        end

        context "with an object stored in the exception by a method that raises it again and rescues it" do
          let(:source) { <<~RUBY }
            #{raising_prelude}def run
              begin
                raise_again
              rescue RectError => e
                e.rect = Rect.new(1, 2)
                nil
              end
            end
            begin
              Primitive.raise_exception(RectError.new(nil))
            rescue RectError => e
              run
              e.rect.w
            end
          RUBY

          let(:run_call) { calls.find { it.fetch(:fields).fetch(:name) == :run } }

          it { expect(region_declarations(tree, :programs)).to include(region_of(run_call)) }
        end
      end

      context "with the objects of a recursion" do
        let(:recursion_prelude) { <<~RUBY }
          #{error_prelude}class Node
            attr_accessor :child
            def initialize = nil
          end
          class NodeError < StandardError
            attr_reader :node
            def initialize(node)
              @node = node
            end
          end
          def build(done)
            node = Node.new
            node.child = build(true) unless done
            node
          end
        RUBY

        context "with a raise that takes an exception that holds them" do
          let(:source) { <<~RUBY }
            #{recursion_prelude}def run
              Primitive.raise_exception(NodeError.new(build(false)))
              nil
            end
            begin
              run
            rescue NodeError
              nil
            end
          RUBY

          let(:build_call) { nodes_of_kind(run, :call).find { it.fetch(:fields).fetch(:name) == :build } }
          let(:error_regions) { exception_regions_of(run_sites.fetch(0), :NodeError) }
          let(:expected_regions) { [*error_regions, received_exception_region_of(build_call)] }

          it { expect(region_declarations(run_scope, :body)).to match(expected_regions) }
        end

        context "with a raise that creates an exception whose initialize receives them" do
          let(:source) { <<~RUBY }
            #{recursion_prelude}class BuildError < StandardError
              attr_reader :node
              def initialize
                @node = build(false)
              end
            end
            def run
              Primitive.raise_exception(BuildError)
            end
            begin
              run
            rescue BuildError
              nil
            end
          RUBY

          let(:raise_node) { nodes_of_kind(run, :raise_exception).fetch(0) }
          let(:created_region) { created_exception_region_of(raise_node, :BuildError) }
          let(:expected_regions) { [created_region, received_exception_region_of(raise_node)] }

          it { expect(region_declarations(run_scope, :body)).to match(expected_regions) }
        end

        context "with a recursion that raises an object that it also returns" do
          let(:source) { <<~RUBY }
            #{recursion_prelude}def run(done)
              node = Node.new
              Primitive.raise_exception(NodeError.new(node)) if done
              node.child = run(true)
              node
            end
            begin
              run(false)
            rescue NodeError
              nil
            end
          RUBY

          let(:node_regions) { exception_regions_of(run_sites.fetch(0), :Node) }
          let(:node_region) { children(run_sites.fetch(0), :region_arguments).fetch(0).fetch(:fields).fetch(:region) }
          let(:moved_regions) { children(run, :moved_regions).map { it.fetch(:fields).fetch(:region) } }

          it { expect(region_declarations(run_scope, :body)).to include(*node_regions) }
          it { expect(moved_regions).to include(node_region) }
        end
      end

      context "with an exception that the program uses after its rescue clause" do
        let(:export_prelude) { <<~RUBY }
          #{error_prelude}class Object
            def initialize = nil
            def fail_with_rect = Primitive.raise_exception(RectError.new(Rect.new(1, 2)))
            def raise_error(error) = Primitive.raise_exception(error)
            def width_of(error) = error.rect.w
            def same(error) = error
            def repeat(flag) = (yield while flag)
          end
          class RectError < StandardError
            attr_accessor :other
          end
          class Holder
            attr_accessor :error
          end
          class Array
            def []=(index, value)
              Primitive.array_store(index, value)
            end
          end
        RUBY

        context "with an exception that the method returns" do
          let(:source) { <<~RUBY }
            #{export_prelude}def run(flag, holder)
              begin
                fail_with_rect
              rescue RectError => e
                return e
              end
              nil
            end
            begin
              run(true, Holder.new)
            rescue RectError
              nil
            end
          RUBY

          let(:message) { "main.rb:56: the exception rescued at line 55 is used after its rescue clause" }

          it { expect { subject }.to raise_error(BareRuby::Compiler::Error, message) }
        end

        context "with an exception stored in an object that initialize assigns to a global variable" do
          let(:source) { <<~RUBY }
            #{export_prelude}class GlobalHolder < Holder
              def initialize
                $kept = self
              end
            end
            def run
              fail_with_rect
            rescue RectError => e
              holder = GlobalHolder.new
              holder.error = e
              nil
            end
            run
          RUBY

          let(:message) { "main.rb:61: the exception rescued at line 59 is used after its rescue clause" }

          it { expect { subject }.to raise_error(BareRuby::Compiler::Error, message) }
        end

        context "with an exception that a method stores in an object that its argument only leads to" do
          let(:source) { <<~RUBY }
            #{export_prelude}class Shelf
              attr_accessor :holder
            end
            def keep(shelf, error)
              shelf.holder.error = error
              nil
            end
            def run(kept)
              fail_with_rect
            rescue RectError => e
              shelf = Shelf.new
              shelf.holder = kept.holder
              keep(shelf, e)
            end
            kept = Shelf.new
            kept.holder = Holder.new
            run(kept)
          RUBY

          let(:message) { "main.rb:64: the exception rescued at line 61 is used after its rescue clause" }

          it { expect { subject }.to raise_error(BareRuby::Compiler::Error, message) }
        end

        context "with an object of an exception that the method returns" do
          let(:source) { <<~RUBY }
            #{export_prelude}def run(flag, holder)
              begin
                fail_with_rect
              rescue RectError => e
                return e.rect
              end
              nil
            end
            begin
              run(true, Holder.new)
            rescue RectError
              nil
            end
          RUBY

          let(:message) { "main.rb:56: the exception rescued at line 55 is used after its rescue clause" }

          it { expect { subject }.to raise_error(BareRuby::Compiler::Error, message) }
        end

        context "with an exception that is the value of the method" do
          let(:source) { <<~RUBY }
            #{export_prelude}def run(flag, holder)
              begin
                fail_with_rect
              rescue RectError => e
                e
              end
            end
            begin
              run(true, Holder.new)
            rescue RectError
              nil
            end
          RUBY

          let(:message) { "main.rb:56: the exception rescued at line 55 is used after its rescue clause" }

          it { expect { subject }.to raise_error(BareRuby::Compiler::Error, message) }
        end

        context "with an exception that an outer variable keeps" do
          let(:source) { <<~RUBY }
            #{export_prelude}def run(flag, holder)
              kept = nil
              begin
                fail_with_rect
              rescue RectError => e
                kept = e
              end
              kept
              nil
            end
            begin
              run(true, Holder.new)
            rescue RectError
              nil
            end
          RUBY

          let(:message) { "main.rb:59: the exception rescued at line 56 is used after its rescue clause" }

          it { expect { subject }.to raise_error(BareRuby::Compiler::Error, message) }
        end

        context "with an object of an exception that an outer variable keeps" do
          let(:source) { <<~RUBY }
            #{export_prelude}def run(flag, holder)
              kept = nil
              begin
                fail_with_rect
              rescue RectError => e
                kept = e.rect
              end
              kept.w
              nil
            end
            begin
              run(true, Holder.new)
            rescue RectError
              nil
            end
          RUBY

          let(:message) { "main.rb:59: the exception rescued at line 56 is used after its rescue clause" }

          it { expect { subject }.to raise_error(BareRuby::Compiler::Error, message) }
        end

        context "with an exception that its variable keeps after the begin" do
          let(:source) { <<~RUBY }
            #{export_prelude}def run(flag, holder)
              begin
                fail_with_rect
              rescue RectError => e
                nil
              end
              e
              nil
            end
            begin
              run(true, Holder.new)
            rescue RectError
              nil
            end
          RUBY

          let(:message) { "main.rb:58: the exception rescued at line 55 is used after its rescue clause" }

          it { expect { subject }.to raise_error(BareRuby::Compiler::Error, message) }
        end

        context "with an exception that a variable takes as the value of the begin" do
          let(:source) { <<~RUBY }
            #{export_prelude}def run(flag, holder)
              kept = begin
                fail_with_rect
                nil
              rescue RectError => e
                e
              end
              kept
              nil
            end
            begin
              run(true, Holder.new)
            rescue RectError
              nil
            end
          RUBY

          let(:message) { "main.rb:59: the exception rescued at line 56 is used after its rescue clause" }

          it { expect { subject }.to raise_error(BareRuby::Compiler::Error, message) }
        end

        context "with an exception that a called method returns" do
          let(:source) { <<~RUBY }
            #{export_prelude}def run(flag, holder)
              kept = nil
              begin
                fail_with_rect
              rescue RectError => e
                kept = same(e)
              end
              kept
              nil
            end
            begin
              run(true, Holder.new)
            rescue RectError
              nil
            end
          RUBY

          let(:message) { "main.rb:59: the exception rescued at line 56 is used after its rescue clause" }

          it { expect { subject }.to raise_error(BareRuby::Compiler::Error, message) }
        end

        context "with an object of an exception that the next iteration of a loop reads" do
          let(:source) { <<~RUBY }
            #{export_prelude}def run(flag, holder)
              kept = nil
              while flag
                kept.w if kept
                begin
                  fail_with_rect
                rescue RectError => e
                  kept = e.rect
                end
              end
              nil
            end
            begin
              run(true, Holder.new)
            rescue RectError
              nil
            end
          RUBY

          let(:message) { "main.rb:55: the exception rescued at line 58 is used after its rescue clause" }

          it { expect { subject }.to raise_error(BareRuby::Compiler::Error, message) }
        end

        context "with an object of an exception that the begin reads after a retry" do
          let(:source) { <<~RUBY }
            #{export_prelude}def run(flag, holder)
              kept = nil
              begin
                kept.w if kept
                fail_with_rect
              rescue RectError => e
                kept = e.rect
                retry
              end
              nil
            end
            begin
              run(true, Holder.new)
            rescue RectError
              nil
            end
          RUBY

          let(:message) { "main.rb:55: the exception rescued at line 57 is used after its rescue clause" }

          it { expect { subject }.to raise_error(BareRuby::Compiler::Error, message) }
        end

        context "with an exception stored in an argument" do
          let(:source) { <<~RUBY }
            #{export_prelude}def run(flag, holder)
              begin
                fail_with_rect
              rescue RectError => e
                holder.error = e
              end
              nil
            end
            begin
              run(true, Holder.new)
            rescue RectError
              nil
            end
          RUBY

          let(:message) { "main.rb:56: the exception rescued at line 55 is used after its rescue clause" }

          it { expect { subject }.to raise_error(BareRuby::Compiler::Error, message) }
        end

        context "with an exception stored in an object created before the begin" do
          let(:source) { <<~RUBY }
            #{export_prelude}def run(flag, holder)
              local = Holder.new
              begin
                fail_with_rect
              rescue RectError => e
                local.error = e
                nil
              end
              nil
            end
            begin
              run(true, Holder.new)
            rescue RectError
              nil
            end
          RUBY

          let(:message) { "main.rb:57: the exception rescued at line 56 is used after its rescue clause" }

          it { expect { subject }.to raise_error(BareRuby::Compiler::Error, message) }
        end

        context "with an exception stored in a global variable" do
          let(:source) { <<~RUBY }
            #{export_prelude}def run(flag, holder)
              begin
                fail_with_rect
              rescue RectError => e
                $kept = e
              end
              nil
            end
            begin
              run(true, Holder.new)
            rescue RectError
              nil
            end
          RUBY

          let(:message) { "main.rb:56: the exception rescued at line 55 is used after its rescue clause" }

          it { expect { subject }.to raise_error(BareRuby::Compiler::Error, message) }
        end

        context "with an exception stored in an array created before the begin" do
          let(:source) { <<~RUBY }
            #{export_prelude}def run(flag, holder)
              errors = [nil]
              begin
                fail_with_rect
              rescue RectError => e
                errors[0] = e
                nil
              end
              errors
              nil
            end
            begin
              run(true, Holder.new)
            rescue RectError
              nil
            end
          RUBY

          let(:message) { "main.rb:60: the exception rescued at line 56 is used after its rescue clause" }

          it { expect { subject }.to raise_error(BareRuby::Compiler::Error, message) }
        end

        context "with a second variable of the clause that reads the exception" do
          let(:source) { <<~RUBY }
            #{export_prelude}def run(flag, holder)
              begin
                fail_with_rect
              rescue RectError => e
                same = e
                same.rect.w
              end
              nil
            end
            begin
              run(true, Holder.new)
            rescue RectError
              nil
            end
          RUBY

          it { expect { subject }.not_to raise_error }
        end

        context "with a called method that reads the exception" do
          let(:source) { <<~RUBY }
            #{export_prelude}def run(flag, holder)
              begin
                fail_with_rect
              rescue RectError => e
                width_of(e)
              end
              nil
            end
            begin
              run(true, Holder.new)
            rescue RectError
              nil
            end
          RUBY

          it { expect { subject }.not_to raise_error }
        end

        context "with a number read out of the exception and used after the begin" do
          let(:source) { <<~RUBY }
            #{export_prelude}def run(flag, holder)
              width = 0
              begin
                fail_with_rect
              rescue RectError => e
                width = e.rect.w
              end
              width
            end
            begin
              run(true, Holder.new)
            rescue RectError
              nil
            end
          RUBY

          it { expect { subject }.not_to raise_error }
        end

        context "with the variable set to nil and read after the begin" do
          let(:source) { <<~RUBY }
            #{export_prelude}def run(flag, holder)
              begin
                fail_with_rect
              rescue RectError => e
                e.rect.w
              end
              e = nil
              e
              nil
            end
            begin
              run(true, Holder.new)
            rescue RectError
              nil
            end
          RUBY

          it { expect { subject }.not_to raise_error }
        end

        context "with the ensure clause of the begin that reads the exception" do
          let(:source) { <<~RUBY }
            #{export_prelude}def run(flag, holder)
              begin
                fail_with_rect
              rescue RectError => e
                nil
              ensure
                e.rect.w if e
              end
              nil
            end
            begin
              run(true, Holder.new)
            rescue RectError
              nil
            end
          RUBY

          it { expect { subject }.not_to raise_error }
        end

        context "with a raise that takes the exception" do
          let(:source) { <<~RUBY }
            #{export_prelude}def run(flag, holder)
              begin
                fail_with_rect
              rescue RectError => e
                Primitive.raise_exception(e)
              end
              nil
            end
            begin
              run(true, Holder.new)
            rescue RectError
              nil
            end
          RUBY

          it { expect { subject }.not_to raise_error }
        end

        context "with a called method that raises the exception" do
          let(:source) { <<~RUBY }
            #{export_prelude}def run(flag, holder)
              begin
                fail_with_rect
              rescue RectError => e
                raise_error(e)
              end
              nil
            end
            begin
              run(true, Holder.new)
            rescue RectError
              nil
            end
          RUBY

          it { expect { subject }.not_to raise_error }
        end

        context "with the exception stored in itself" do
          let(:source) { <<~RUBY }
            #{export_prelude}def run(flag, holder)
              begin
                Primitive.raise_exception(RectError.new(nil))
              rescue RectError => e
                e.other = e
                nil
              end
              nil
            end
            begin
              run(true, Holder.new)
            rescue RectError
              nil
            end
          RUBY

          it { expect { subject }.not_to raise_error }
        end

        context "with the exception stored in an object created in the clause" do
          let(:source) { <<~RUBY }
            #{export_prelude}def run(flag, holder)
              begin
                fail_with_rect
              rescue RectError => e
                local = Holder.new
                local.error = e
                local.error.rect.w
              end
              nil
            end
            begin
              run(true, Holder.new)
            rescue RectError
              nil
            end
          RUBY

          it { expect { subject }.not_to raise_error }
        end

        context "with the exception as a value that an if discards" do
          let(:source) { <<~RUBY }
            #{export_prelude}def run(flag, holder)
              if flag
                begin
                  fail_with_rect
                rescue RectError => e
                  e
                end
              end
              nil
            end
            begin
              run(true, Holder.new)
            rescue RectError
              nil
            end
          RUBY

          it { expect { subject }.not_to raise_error }
        end

        context "with an object with the same name as the variable read before the begin" do
          let(:source) { <<~RUBY }
            #{export_prelude}def run(flag, holder)
              e = RectError.new(nil)
              e.rect
              begin
                fail_with_rect
              rescue RectError => e
                e.rect.w
              end
              nil
            end
            begin
              run(true, Holder.new)
            rescue RectError
              nil
            end
          RUBY

          it { expect { subject }.not_to raise_error }
        end

        context "with an earlier variable that reads the raised object after the begin" do
          let(:source) { <<~RUBY }
            #{export_prelude}def run(flag, holder)
              error = RectError.new(Rect.new(1, 2))
              begin
                Primitive.raise_exception(error)
              rescue RectError => e
                e.rect.w
              end
              error.rect.w
              nil
            end
            begin
              run(true, Holder.new)
            rescue RectError
              nil
            end
          RUBY

          it { expect { subject }.not_to raise_error }
        end

        context "with two clauses that share one variable" do
          let(:source) { <<~RUBY }
            #{export_prelude}def run(flag, holder)
              begin
                fail_with_rect
              rescue RectError => e
                e.rect.w
              end
              begin
                fail_with_rect
              rescue RectError => e
                e.rect.w
              end
              e = nil
              e
              nil
            end
            begin
              run(true, Holder.new)
            rescue RectError
              nil
            end
          RUBY

          it { expect { subject }.not_to raise_error }
        end

        context "with a rescue clause at the end of a class body whose value nothing uses" do
          let(:source) { <<~RUBY }
            #{export_prelude}class Reader
              begin
                Primitive.raise_exception(RectError.new(Rect.new(1, 2)))
              rescue RectError => e
                e
              end
            end
            nil
          RUBY

          it { expect { subject }.not_to raise_error }
        end

        context "with an ensure clause that reads the exception of the round before a retry" do
          let(:source) { <<~RUBY }
            #{export_prelude}def run(flag, holder)
              begin
                fail_with_rect if flag
              rescue RectError => e
                retry
              ensure
                e.rect.w if e
              end
              nil
            end
            begin
              run(true, Holder.new)
            rescue RectError
              nil
            end
          RUBY

          let(:message) { "main.rb:58: the exception rescued at line 55 is used after its rescue clause" }

          it { expect { subject }.to raise_error(BareRuby::Compiler::Error, message) }
        end

        context "with an ensure clause that reads the exception of the previous iteration" do
          let(:source) { <<~RUBY }
            #{export_prelude}def run(flag, holder)
              while flag
                begin
                  fail_with_rect if flag
                rescue RectError => e
                  nil
                ensure
                  e.rect.w if e
                end
              end
              nil
            end
            begin
              run(true, Holder.new)
            rescue RectError
              nil
            end
          RUBY

          let(:message) { "main.rb:59: the exception rescued at line 56 is used after its rescue clause" }

          it { expect { subject }.to raise_error(BareRuby::Compiler::Error, message) }
        end

        context "with a rescue clause that reads the exception of the previous iteration" do
          let(:source) { <<~RUBY }
            #{export_prelude}def run(flag, holder)
              kept = nil
              while flag
                begin
                  fail_with_rect
                rescue RectError => e
                  kept.rect.w if kept
                  kept = e
                end
              end
              nil
            end
            begin
              run(true, Holder.new)
            rescue RectError
              nil
            end
          RUBY

          let(:message) { "main.rb:58: the exception rescued at line 57 is used after its rescue clause" }

          it { expect { subject }.to raise_error(BareRuby::Compiler::Error, message) }
        end

        context "with a rescue clause in a loop that assigns the exception to a variable before it reads it" do
          let(:source) { <<~RUBY }
            #{export_prelude}def run(flag, holder)
              while flag
                begin
                  fail_with_rect
                rescue RectError => e
                  same = e
                  same.rect.w
                end
              end
              nil
            end
            begin
              run(true, Holder.new)
            rescue RectError
              nil
            end
          RUBY

          it { expect { subject }.not_to raise_error }
        end

        context "with an ensure clause in a block that a loop calls" do
          let(:source) { <<~RUBY }
            #{export_prelude}def run(flag, holder)
              repeat(flag) do
                begin
                  fail_with_rect if flag
                rescue RectError => e
                  nil
                ensure
                  e.rect.w if e
                end
              end
              nil
            end
            begin
              run(true, Holder.new)
            rescue RectError
              nil
            end
          RUBY

          it { expect { subject }.not_to raise_error }
        end

        context "with an ensure clause in a lambda" do
          let(:source) { <<~RUBY }
            #{export_prelude}class Proc
              def call(...) = Primitive.proc_call(...)
            end
            def run(flag, holder)
              look = -> do
                begin
                  fail_with_rect if flag
                  nil
                rescue RectError => e
                  nil
                ensure
                  e.rect.w if e
                end
              end
              look.call
              nil
            end
            begin
              run(true, Holder.new)
            rescue RectError
              nil
            end
          RUBY

          it { expect { subject }.not_to raise_error }
        end

        context "with a read after an inner rescue clause that takes its exception in the variable of the same name" do
          let(:source) { <<~RUBY }
            #{export_prelude}def run(flag, holder)
              begin
                fail_with_rect
              rescue RectError => e
                begin
                  fail_with_rect if flag
                rescue RectError => e
                  nil
                end
                e.rect.w
              end
              nil
            end
            begin
              run(true, Holder.new)
            rescue RectError
              nil
            end
          RUBY

          let(:message) { "main.rb:61: the exception rescued at line 58 is used after its rescue clause" }

          it { expect { subject }.to raise_error(BareRuby::Compiler::Error, message) }
        end

        context "with an ensure clause that reads a variable after an inner rescue clause takes its exception in it" do
          let(:source) { <<~RUBY }
            #{export_prelude}def run(flag, holder)
              begin
                fail_with_rect if flag
              rescue RectError => e
                begin
                  fail_with_rect if flag
                rescue RectError => e
                  nil
                end
              ensure
                e.rect.w if e
              end
              nil
            end
            begin
              run(true, Holder.new)
            rescue RectError
              nil
            end
          RUBY

          let(:message) { "main.rb:62: the exception rescued at line 58 is used after its rescue clause" }

          it { expect { subject }.to raise_error(BareRuby::Compiler::Error, message) }
        end

        context "with a read after an inner rescue clause that takes its exception in another variable" do
          let(:source) { <<~RUBY }
            #{export_prelude}def run(flag, holder)
              begin
                fail_with_rect
              rescue RectError => e
                begin
                  fail_with_rect if flag
                rescue RectError => other
                  other.rect.w
                end
                e.rect.w
              end
              nil
            end
            begin
              run(true, Holder.new)
            rescue RectError
              nil
            end
          RUBY

          it { expect { subject }.not_to raise_error }
        end

        context "with a read before an inner rescue clause that takes its exception in the variable of the same name" do
          let(:source) { <<~RUBY }
            #{export_prelude}def run(flag, holder)
              begin
                fail_with_rect
              rescue RectError => e
                e.rect.w
                begin
                  fail_with_rect if flag
                rescue RectError => e
                  e.rect.w
                end
              end
              nil
            end
            begin
              run(true, Holder.new)
            rescue RectError
              nil
            end
          RUBY

          it { expect { subject }.not_to raise_error }
        end

        context "with an ensure clause that reads the object of the exception that it took in the previous iteration" do
          let(:source) { <<~RUBY }
            #{export_prelude}def run(flag, holder)
              rect = Rect.new(3, 4)
              while flag
                begin
                  Primitive.raise_exception(FirstError) if flag
                rescue FirstError
                  flag = false
                ensure
                  rect.w
                  begin
                    fail_with_rect
                  rescue RectError => e
                    rect = e.rect
                  end
                end
              end
              nil
            end
            begin
              run(true, Holder.new)
            rescue RectError
              nil
            end
          RUBY

          let(:message) { "main.rb:60: the exception rescued at line 63 is used after its rescue clause" }

          it { expect { subject }.to raise_error(BareRuby::Compiler::Error, message) }
        end

        context "with an ensure clause that reads the object of the exception that it took before an outer retry" do
          let(:source) { <<~RUBY }
            #{export_prelude}def run(flag, holder)
              rect = Rect.new(3, 4)
              begin
                begin
                  Primitive.raise_exception(FirstError) if flag
                rescue FirstError
                  flag = false
                ensure
                  rect.w
                  begin
                    fail_with_rect
                  rescue RectError => e
                    rect = e.rect
                  end
                end
                Primitive.raise_exception(SecondError) if flag
              rescue SecondError
                retry
              end
              nil
            end
            begin
              run(true, Holder.new)
            rescue RectError
              nil
            end
          RUBY

          let(:message) { "main.rb:60: the exception rescued at line 63 is used after its rescue clause" }

          it { expect { subject }.to raise_error(BareRuby::Compiler::Error, message) }
        end

        context "with an ensure clause that reads the object of the exception that it took in the previous call" do
          let(:source) { <<~RUBY }
            #{export_prelude}class Proc
              def call(...) = Primitive.proc_call(...)
            end
            def run(flag, holder)
              rect = Rect.new(3, 4)
              look = -> do
                begin
                  Primitive.raise_exception(FirstError) if flag
                rescue FirstError
                  flag = false
                ensure
                  rect.w
                  begin
                    fail_with_rect
                  rescue RectError => e
                    rect = e.rect
                  end
                end
                nil
              end
              look.call
              look.call
              nil
            end
            begin
              run(true, Holder.new)
            rescue RectError
              nil
            end
          RUBY

          let(:message) { "main.rb:63: the exception rescued at line 66 is used after its rescue clause" }

          it { expect { subject }.to raise_error(BareRuby::Compiler::Error, message) }
        end

        context "with a read after an ensure clause that takes an exception" do
          let(:source) { <<~RUBY }
            #{export_prelude}def run(flag, holder)
              rect = Rect.new(3, 4)
              begin
                Primitive.raise_exception(FirstError) if flag
              rescue FirstError
                nil
              ensure
                begin
                  fail_with_rect
                rescue RectError => e
                  rect = e.rect
                end
              end
              rect.w
            end
            begin
              run(true, Holder.new)
            rescue RectError
              nil
            end
          RUBY

          let(:message) { "main.rb:65: the exception rescued at line 61 is used after its rescue clause" }

          it { expect { subject }.to raise_error(BareRuby::Compiler::Error, message) }
        end

        context "with a read in an ensure clause after the ensure clause of an inner begin takes an exception" do
          let(:source) { <<~RUBY }
            #{export_prelude}def run(flag, holder)
              rect = Rect.new(3, 4)
              begin
                Primitive.raise_exception(FirstError) if flag
              rescue FirstError
                nil
              ensure
                begin
                  flag = false
                ensure
                  begin
                    fail_with_rect
                  rescue RectError => e
                    rect = e.rect
                  end
                end
                rect.w
              end
              nil
            end
            begin
              run(true, Holder.new)
            rescue RectError
              nil
            end
          RUBY

          let(:message) { "main.rb:68: the exception rescued at line 64 is used after its rescue clause" }

          it { expect { subject }.to raise_error(BareRuby::Compiler::Error, message) }
        end

        context "with a rescue clause that reads the object of the exception that another clause took before a retry" do
          let(:source) { <<~RUBY }
            #{export_prelude}def run(flag, holder)
              rect = Rect.new(3, 4)
              begin
                fail_with_rect if flag
                Primitive.raise_exception(FirstError)
              rescue RectError
                begin
                  Primitive.raise_exception
                rescue RectError => e
                  rect = e.rect
                end
                flag = false
                retry
              rescue FirstError
                rect.w
              end
              nil
            end
            begin
              run(true, Holder.new)
            rescue RectError
              nil
            end
          RUBY

          let(:message) { "main.rb:66: the exception rescued at line 60 is used after its rescue clause" }

          it { expect { subject }.to raise_error(BareRuby::Compiler::Error, message) }
        end

        context "with a block in an ensure clause that reads the exception of the previous iteration" do
          let(:source) { <<~RUBY }
            #{export_prelude}class Proc
              def call(...) = Primitive.proc_call(...)
            end
            def keep(&block) = block.call
            def run(flag, holder)
              rect = Rect.new(3, 4)
              while flag
                begin
                  Primitive.raise_exception(FirstError) if flag
                rescue FirstError
                  flag = false
                ensure
                  keep { rect.w }
                  begin
                    fail_with_rect
                  rescue RectError => e
                    rect = e.rect
                  end
                end
              end
              nil
            end
            begin
              run(true, Holder.new)
            rescue RectError
              nil
            end
          RUBY

          let(:message) { "main.rb:64: the exception rescued at line 67 is used after its rescue clause" }

          it { expect { subject }.to raise_error(BareRuby::Compiler::Error, message) }
        end

        context "with a branch after the begin that gives another object to the variable" do
          let(:source) { <<~RUBY }
            #{export_prelude}def run(flag, holder)
              begin
                fail_with_rect
              rescue RectError => e
                rect = e.rect
              end
              rect = Rect.new(3, 4) if flag
              rect.w
              nil
            end
            begin
              run(true, Holder.new)
            rescue RectError
              nil
            end
          RUBY

          let(:message) { "main.rb:59: the exception rescued at line 55 is used after its rescue clause" }

          it { expect { subject }.to raise_error(BareRuby::Compiler::Error, message) }
        end

        context "with a branch in the clause that gives another object to the variable" do
          let(:source) { <<~RUBY }
            #{export_prelude}def run(flag, holder)
              begin
                fail_with_rect
              rescue RectError => e
                rect = e.rect
                rect = Rect.new(3, 4) if flag
              end
              rect.w
              nil
            end
            begin
              run(true, Holder.new)
            rescue RectError
              nil
            end
          RUBY

          let(:message) { "main.rb:59: the exception rescued at line 55 is used after its rescue clause" }

          it { expect { subject }.to raise_error(BareRuby::Compiler::Error, message) }
        end

        context "with a loop without a round that gives another object to the variable" do
          let(:source) { <<~RUBY }
            #{export_prelude}def run(flag, holder)
              begin
                fail_with_rect
              rescue RectError => e
                rect = e.rect
              end
              while flag
                rect = Rect.new(3, 4)
              end
              rect.w
              nil
            end
            begin
              run(true, Holder.new)
            rescue RectError
              nil
            end
          RUBY

          let(:message) { "main.rb:61: the exception rescued at line 55 is used after its rescue clause" }

          it { expect { subject }.to raise_error(BareRuby::Compiler::Error, message) }
        end

        context "with a later condition of a case that gives another object to the variable" do
          let(:source) { <<~RUBY }
            #{export_prelude}def run(flag, holder)
              begin
                fail_with_rect
              rescue RectError => e
                rect = e.rect
              end
              case
              when flag, (rect = Rect.new(3, 4))
                rect.w
              end
              nil
            end
            begin
              run(true, Holder.new)
            rescue RectError
              nil
            end
          RUBY

          let(:message) { "main.rb:60: the exception rescued at line 55 is used after its rescue clause" }

          it { expect { subject }.to raise_error(BareRuby::Compiler::Error, message) }
        end

        context "with an assignment of another object in the class of a rescue clause, which no program evaluates" do
          let(:source) { <<~RUBY }
            #{export_prelude}def run(flag, holder)
              begin
                fail_with_rect
              rescue RectError => e
                rect = e.rect
              end
              begin
                Primitive.raise_exception(FirstError)
              rescue (rect = Rect.new(3, 4); FirstError)
                rect.w
              end
              nil
            end
            begin
              run(true, Holder.new)
            rescue RectError
              nil
            end
          RUBY

          let(:message) { "main.rb:61: the exception rescued at line 55 is used after its rescue clause" }

          it { expect { subject }.to raise_error(BareRuby::Compiler::Error, message) }
        end

        context "with a default value that gives another object to the variable" do
          let(:source) { <<~RUBY }
            #{export_prelude}def run(flag, holder, kept: begin
              fail_with_rect
            rescue RectError => e
              rect = e.rect
              1
            end, made: (rect = Rect.new(3, 4)))
              rect.w
              nil
            end
            begin
              run(true, Holder.new)
            rescue RectError
              nil
            end
          RUBY

          let(:message) { "main.rb:58: the exception rescued at line 54 is used after its rescue clause" }

          it { expect { subject }.to raise_error(BareRuby::Compiler::Error, message) }
        end

        context "with an assignment of another object whose value raises an exception" do
          let(:source) { <<~RUBY }
            #{export_prelude}def run(flag, holder)
              begin
                begin
                  fail_with_rect
                rescue RectError => e
                  rect = e.rect
                end
                rect = Rect.new(fail_with_rect, 4)
                nil
              rescue RectError
                rect.w
              end
              nil
            end
            begin
              run(true, Holder.new)
            rescue RectError
              nil
            end
          RUBY

          let(:message) { "main.rb:62: the exception rescued at line 56 is used after its rescue clause" }

          it { expect { subject }.to raise_error(BareRuby::Compiler::Error, message) }
        end

        context "with another variable that takes the object before the variable takes another object" do
          let(:source) { <<~RUBY }
            #{export_prelude}def run(flag, holder)
              begin
                fail_with_rect
              rescue RectError => e
                rect = e.rect
              end
              other = rect
              rect = Rect.new(3, 4)
              other.w
              nil
            end
            begin
              run(true, Holder.new)
            rescue RectError
              nil
            end
          RUBY

          let(:message) { "main.rb:58: the exception rescued at line 55 is used after its rescue clause" }

          it { expect { subject }.to raise_error(BareRuby::Compiler::Error, message) }
        end

        context "with a return before the variable takes another object and an ensure clause that reads the variable" do
          let(:source) { <<~RUBY }
            #{export_prelude}def run(flag, holder)
              begin
                begin
                  fail_with_rect
                rescue RectError => e
                  rect = e.rect
                  return nil if flag
                end
                rect = Rect.new(3, 4)
              ensure
                rect.w
              end
              nil
            end
            begin
              run(true, Holder.new)
            rescue RectError
              nil
            end
          RUBY

          let(:message) { "main.rb:62: the exception rescued at line 56 is used after its rescue clause" }

          it { expect { subject }.to raise_error(BareRuby::Compiler::Error, message) }
        end

        context "with a break before the variable takes another object and a read after the loop" do
          let(:source) { <<~RUBY }
            #{export_prelude}def run(flag, holder)
              while flag
                begin
                  fail_with_rect
                rescue RectError => e
                  rect = e.rect
                  break
                end
                rect = Rect.new(3, 4)
              end
              rect.w if rect
              nil
            end
            begin
              run(true, Holder.new)
            rescue RectError
              nil
            end
          RUBY

          let(:message) { "main.rb:62: the exception rescued at line 56 is used after its rescue clause" }

          it { expect { subject }.to raise_error(BareRuby::Compiler::Error, message) }
        end

        context "with a next before the variable takes another object and a read in the next round" do
          let(:source) { <<~RUBY }
            #{export_prelude}def run(flag, holder)
              rect = Rect.new(5, 6)
              while flag
                rect.w
                begin
                  fail_with_rect
                rescue RectError => e
                  rect = e.rect
                  next
                end
                rect = Rect.new(3, 4)
              end
              nil
            end
            begin
              run(true, Holder.new)
            rescue RectError
              nil
            end
          RUBY

          let(:message) { "main.rb:55: the exception rescued at line 58 is used after its rescue clause" }

          it { expect { subject }.to raise_error(BareRuby::Compiler::Error, message) }
        end

        context "with a lambda that reads the variable before the variable takes another object" do
          let(:source) { <<~RUBY }
            #{export_prelude}class Proc
              def call(...) = Primitive.proc_call(...)
            end
            def run(flag, holder)
              rect = Rect.new(5, 6)
              look = -> { rect.w }
              begin
                fail_with_rect
              rescue RectError => e
                rect = e.rect
              end
              look.call
              rect = Rect.new(3, 4)
              look.call
              nil
            end
            begin
              run(true, Holder.new)
            rescue RectError
              nil
            end
          RUBY

          let(:message) { "main.rb:63: the exception rescued at line 60 is used after its rescue clause" }

          it { expect { subject }.to raise_error(BareRuby::Compiler::Error, message) }
        end

        context "with a lambda that gives another object to the variable after a read" do
          let(:source) { <<~RUBY }
            #{export_prelude}class Proc
              def call(...) = Primitive.proc_call(...)
            end
            def run(flag, holder)
              begin
                fail_with_rect
              rescue RectError => e
                rect = e.rect
              end
              change = -> { rect = Rect.new(3, 4) }
              rect.w
              change.call
              nil
            end
            begin
              run(true, Holder.new)
            rescue RectError
              nil
            end
          RUBY

          let(:message) { "main.rb:61: the exception rescued at line 58 is used after its rescue clause" }

          it { expect { subject }.to raise_error(BareRuby::Compiler::Error, message) }
        end

        context "with a method that keeps its argument before its parameter takes another object" do
          let(:source) { <<~RUBY }
            #{export_prelude}def first(rect, other)
              kept = rect
              rect = other
              rect.w
              kept
            end
            def run(flag, holder)
              begin
                fail_with_rect
              rescue RectError => e
                rect = first(e.rect, Rect.new(3, 4))
              end
              rect.w
              nil
            end
            begin
              run(true, Holder.new)
            rescue RectError
              nil
            end
          RUBY

          let(:message) { "main.rb:64: the exception rescued at line 61 is used after its rescue clause" }

          it { expect { subject }.to raise_error(BareRuby::Compiler::Error, message) }
        end

        context "with a later rescue clause that takes an exception on one path and reads the variable" do
          let(:source) { <<~RUBY }
            #{export_prelude}def run(flag, holder)
              begin
                fail_with_rect
              rescue RectError => e
                rect = e.rect
              end
              begin
                Primitive.raise_exception(FirstError) if flag
              rescue FirstError
                rect.w
              end
              nil
            end
            begin
              run(true, Holder.new)
            rescue RectError
              nil
            end
          RUBY

          let(:message) { "main.rb:61: the exception rescued at line 55 is used after its rescue clause" }

          it { expect { subject }.to raise_error(BareRuby::Compiler::Error, message) }
        end

        context "with a later rescue clause that takes an exception raised again and reads the variable" do
          let(:source) { <<~RUBY }
            #{export_prelude}def run(flag, holder)
              begin
                fail_with_rect
              rescue RectError => e
                rect = e.rect
              end
              begin
                begin
                  Primitive.raise_exception(FirstError)
                rescue FirstError
                  Primitive.raise_exception
                end
              rescue FirstError
                rect.w
              end
              nil
            end
            begin
              run(true, Holder.new)
            rescue RectError
              nil
            end
          RUBY

          let(:message) { "main.rb:65: the exception rescued at line 55 is used after its rescue clause" }

          it { expect { subject }.to raise_error(BareRuby::Compiler::Error, message) }
        end

        context "with a rescue clause that never takes an exception and gives another object to the variable" do
          let(:source) { <<~RUBY }
            #{export_prelude}def run(flag, holder)
              begin
                fail_with_rect
              rescue RectError => e
                rect = e.rect
              end
              begin
                Rect.new(5, 6)
              rescue FirstError
                rect = Rect.new(3, 4)
              end
              rect.w
              nil
            end
            begin
              run(true, Holder.new)
            rescue RectError
              nil
            end
          RUBY

          let(:message) { "main.rb:63: the exception rescued at line 55 is used after its rescue clause" }

          it { expect { subject }.to raise_error(BareRuby::Compiler::Error, message) }
        end

        context "with a read in the else clause beside a rescue clause that never takes an exception" do
          let(:source) { <<~RUBY }
            #{export_prelude}def run(flag, holder)
              begin
                fail_with_rect
              rescue RectError => e
                rect = e.rect
              end
              begin
                Rect.new(5, 6)
              rescue FirstError
                nil
              else
                rect.w
              end
              nil
            end
            begin
              run(true, Holder.new)
            rescue RectError
              nil
            end
          RUBY

          let(:message) { "main.rb:63: the exception rescued at line 55 is used after its rescue clause" }

          it { expect { subject }.to raise_error(BareRuby::Compiler::Error, message) }
        end

        context "with a rescue clause that never takes an exception before the first read that runs" do
          let(:source) { <<~RUBY }
            #{export_prelude}def run(flag, holder)
              begin
                fail_with_rect
              rescue RectError => e
                rect = e.rect
              end
              begin
                Rect.new(5, 6)
              rescue FirstError
                rect.w
              end
              rect.w
              nil
            end
            begin
              run(true, Holder.new)
            rescue RectError
              nil
            end
          RUBY

          let(:message) { "main.rb:63: the exception rescued at line 55 is used after its rescue clause" }

          it { expect { subject }.to raise_error(BareRuby::Compiler::Error, message) }
        end

        context "with an ensure clause that keeps the object in another variable before it overwrites the first one" do
          let(:source) { <<~RUBY }
            #{export_prelude}def run(flag, holder)
              begin
                fail_with_rect
              rescue RectError => e
                rect = e.rect
              ensure
                other = rect
                rect = Rect.new(3, 4)
              end
              other.w
              nil
            end
            begin
              run(true, Holder.new)
            rescue RectError
              nil
            end
          RUBY

          let(:message) { "main.rb:61: the exception rescued at line 55 is used after its rescue clause" }

          it { expect { subject }.to raise_error(BareRuby::Compiler::Error, message) }
        end

        context "with an ensure clause that gives another object to the variable under a condition" do
          let(:source) { <<~RUBY }
            #{export_prelude}def run(flag, holder)
              begin
                fail_with_rect
              rescue RectError => e
                rect = e.rect
              ensure
                rect = Rect.new(3, 4) if flag
              end
              rect.w
              nil
            end
            begin
              run(true, Holder.new)
            rescue RectError
              nil
            end
          RUBY

          let(:message) { "main.rb:60: the exception rescued at line 55 is used after its rescue clause" }

          it { expect { subject }.to raise_error(BareRuby::Compiler::Error, message) }
        end

        context "with a break in the rescue clause that skips the assignment of another object after the begin" do
          let(:source) { <<~RUBY }
            #{export_prelude}def run(flag, holder)
              while flag
                begin
                  fail_with_rect
                rescue RectError => e
                  rect = e.rect
                  break
                ensure
                  Rect.new(3, 4)
                end
                rect = Rect.new(5, 6)
              end
              rect.w
              nil
            end
            begin
              run(true, Holder.new)
            rescue RectError
              nil
            end
          RUBY

          let(:message) { "main.rb:64: the exception rescued at line 56 is used after its rescue clause" }

          it { expect { subject }.to raise_error(BareRuby::Compiler::Error, message) }
        end

        context "with a break in an ensure clause before the assignment of another object" do
          let(:source) { <<~RUBY }
            #{export_prelude}def run(flag, holder)
              while flag
                begin
                  fail_with_rect
                rescue RectError => e
                  rect = e.rect
                ensure
                  break if flag
                  rect = Rect.new(3, 4)
                end
                break
              end
              rect.w
              nil
            end
            begin
              run(true, Holder.new)
            rescue RectError
              nil
            end
          RUBY

          let(:message) { "main.rb:64: the exception rescued at line 56 is used after its rescue clause" }

          it { expect { subject }.to raise_error(BareRuby::Compiler::Error, message) }
        end

        context "with a next in an ensure clause before the assignment of another object" do
          let(:source) { <<~RUBY }
            #{export_prelude}def run(flag, holder)
              rect = Rect.new(5, 6)
              while flag
                rect.w
                begin
                  fail_with_rect
                rescue RectError => e
                  rect = e.rect
                ensure
                  next if flag
                  rect = Rect.new(3, 4)
                end
              end
              nil
            end
            begin
              run(true, Holder.new)
            rescue RectError
              nil
            end
          RUBY

          let(:message) { "main.rb:55: the exception rescued at line 58 is used after its rescue clause" }

          it { expect { subject }.to raise_error(BareRuby::Compiler::Error, message) }
        end

        context "with a retry that skips the ensure clause that gives another object to the variable" do
          let(:source) { <<~RUBY }
            #{export_prelude}def run(flag, holder)
              rect = Rect.new(5, 6)
              begin
                rect.w
                fail_with_rect if flag
              rescue RectError => e
                rect = e.rect
                retry
              ensure
                rect = Rect.new(3, 4)
              end
              nil
            end
            begin
              run(true, Holder.new)
            rescue RectError
              nil
            end
          RUBY

          let(:message) { "main.rb:55: the exception rescued at line 57 is used after its rescue clause" }

          it { expect { subject }.to raise_error(BareRuby::Compiler::Error, message) }
        end

        context "with a return in an ensure clause before the assignment and a read in an outer ensure clause" do
          let(:source) { <<~RUBY }
            #{export_prelude}def run(flag, holder)
              begin
                begin
                  fail_with_rect
                rescue RectError => e
                  rect = e.rect
                ensure
                  return nil if flag
                  rect = Rect.new(3, 4)
                end
              ensure
                rect.w
              end
              nil
            end
            begin
              run(true, Holder.new)
            rescue RectError
              nil
            end
          RUBY

          let(:message) { "main.rb:63: the exception rescued at line 56 is used after its rescue clause" }

          it { expect { subject }.to raise_error(BareRuby::Compiler::Error, message) }
        end

        context "with a rescue clause that reads the object that it took under a condition in an earlier round" do
          let(:source) { <<~RUBY }
            #{export_prelude}def run(flag, holder)
              rect = Rect.new(5, 6)
              while flag
                begin
                  fail_with_rect
                rescue RectError => e
                  rect = e.rect if flag
                  rect.w
                end
              end
              nil
            end
            begin
              run(true, Holder.new)
            rescue RectError
              nil
            end
          RUBY

          let(:message) { "main.rb:59: the exception rescued at line 57 is used after its rescue clause" }

          it { expect { subject }.to raise_error(BareRuby::Compiler::Error, message) }
        end

        context "with a rescue clause in a loop that gives another object to the variable under a condition" do
          let(:source) { <<~RUBY }
            #{export_prelude}def run(flag, holder)
              rect = Rect.new(5, 6)
              while flag
                begin
                  fail_with_rect
                rescue RectError => e
                  rect = e.rect if flag
                  rect.w
                end
                rect = Rect.new(3, 4) if flag
              end
              nil
            end
            begin
              run(true, Holder.new)
            rescue RectError
              nil
            end
          RUBY

          let(:message) { "main.rb:59: the exception rescued at line 57 is used after its rescue clause" }

          it { expect { subject }.to raise_error(BareRuby::Compiler::Error, message) }
        end

        context "with a next in the rescue clause that reads the variable before the variable takes another object" do
          let(:source) { <<~RUBY }
            #{export_prelude}def run(flag, holder)
              rect = Rect.new(5, 6)
              while flag
                begin
                  fail_with_rect
                rescue RectError => e
                  rect = e.rect if flag
                  rect.w
                  next if flag
                end
                rect = Rect.new(3, 4)
              end
              nil
            end
            begin
              run(true, Holder.new)
            rescue RectError
              nil
            end
          RUBY

          let(:message) { "main.rb:59: the exception rescued at line 57 is used after its rescue clause" }

          it { expect { subject }.to raise_error(BareRuby::Compiler::Error, message) }
        end

        context "with a retry in the rescue clause that reads the variable and an ensure clause that the retry skips" do
          let(:source) { <<~RUBY }
            #{export_prelude}def run(flag, holder)
              rect = Rect.new(5, 6)
              begin
                fail_with_rect if flag
              rescue RectError => e
                rect = e.rect if flag
                rect.w
                retry
              ensure
                rect = Rect.new(3, 4)
              end
              nil
            end
            begin
              run(true, Holder.new)
            rescue RectError
              nil
            end
          RUBY

          let(:message) { "main.rb:58: the exception rescued at line 56 is used after its rescue clause" }

          it { expect { subject }.to raise_error(BareRuby::Compiler::Error, message) }
        end

        context "with a rescue clause that reads another variable that took the object in an earlier round" do
          let(:source) { <<~RUBY }
            #{export_prelude}def run(flag, holder)
              rect = Rect.new(5, 6)
              kept = rect
              while flag
                begin
                  fail_with_rect
                rescue RectError => e
                  rect = e.rect
                  kept.w
                  kept = rect
                end
                rect = Rect.new(3, 4)
              end
              nil
            end
            begin
              run(true, Holder.new)
            rescue RectError
              nil
            end
          RUBY

          let(:message) { "main.rb:60: the exception rescued at line 58 is used after its rescue clause" }

          it { expect { subject }.to raise_error(BareRuby::Compiler::Error, message) }
        end

        context "with a rescue clause that reads the value that the begin gave in an earlier round" do
          let(:source) { <<~RUBY }
            #{export_prelude}def run(flag, holder)
              rect = Rect.new(5, 6)
              while flag
                rect = begin
                  fail_with_rect
                rescue RectError => e
                  rect.w
                  e.rect
                end
              end
              nil
            end
            begin
              run(true, Holder.new)
            rescue RectError
              nil
            end
          RUBY

          let(:message) { "main.rb:58: the exception rescued at line 57 is used after its rescue clause" }

          it { expect { subject }.to raise_error(BareRuby::Compiler::Error, message) }
        end

        context "with a break of an inner loop in the rescue clause that reads the variable" do
          let(:source) { <<~RUBY }
            #{export_prelude}def run(flag, holder)
              rect = Rect.new(5, 6)
              while flag
                while flag
                  begin
                    fail_with_rect
                  rescue RectError => e
                    rect = e.rect if flag
                    rect.w
                    break
                  end
                  rect = Rect.new(3, 4)
                end
              end
              nil
            end
            begin
              run(true, Holder.new)
            rescue RectError
              nil
            end
          RUBY

          let(:message) { "main.rb:60: the exception rescued at line 58 is used after its rescue clause" }

          it { expect { subject }.to raise_error(BareRuby::Compiler::Error, message) }
        end

        context "with a rescue clause in a lambda that reads the object that it took in an earlier call" do
          let(:source) { <<~RUBY }
            #{export_prelude}class Proc
              def call(...) = Primitive.proc_call(...)
            end
            def run(flag, holder)
              rect = Rect.new(5, 6)
              look = -> do
                begin
                  fail_with_rect
                rescue RectError => e
                  rect.w
                  rect = e.rect
                end
                nil
              end
              look.call
              look.call
              nil
            end
            begin
              run(true, Holder.new)
            rescue RectError
              nil
            end
          RUBY

          let(:message) { "main.rb:61: the exception rescued at line 60 is used after its rescue clause" }

          it { expect { subject }.to raise_error(BareRuby::Compiler::Error, message) }
        end
      end
    end

    context "with an object that a variable keeps until the next run of the body of a loop" do
      let(:loop_prelude) { <<~RUBY }
        #{prelude}class NilClass
          def w = 0
        end
        flag = true
        r = nil
      RUBY

      context "with a read before the assignment in the body of a while" do
        let(:source) { <<~RUBY }
          #{loop_prelude}while flag
            r.w
            r = Rect.new(1, 2)
          end
        RUBY

        it { expect(region_declarations(program_scope, :body)).to match([region_of(sites.fetch(0))]) }
      end

      context "with a read before the assignment in the body of an until" do
        let(:source) { <<~RUBY }
          #{loop_prelude}until flag
            r.w
            r = Rect.new(1, 2)
          end
        RUBY

        it { expect(region_declarations(program_scope, :body)).to match([region_of(sites.fetch(0))]) }
      end

      context "with a read before the assignment in a block that a loop of the called method runs" do
        let(:source) { <<~RUBY }
          #{loop_prelude}def run(flag)
            while flag
              yield
            end
          end
          run(true) do
            r.w
            r = Rect.new(1, 2)
          end
        RUBY

        let(:expansion) { nodes_of_kind(program_scope, :statements).fetch(0) }

        it { expect(region_declarations(expansion, :body)).to match([region_of(sites.fetch(0))]) }
        it { expect(nodes_of_kind(expansion, :while).map { region_declarations(it, :statements) }).to eq([[]]) }
      end

      context "with a read before the assignment in the body of a begin that retry runs again" do
        let(:source) { <<~RUBY }
          #{loop_prelude}class Exception
            def initialize = nil
          end
          class StandardError < Exception
          end
          class Object
            def raise(...) = Primitive.raise_exception(...)
          end
          def check(value) = raise(StandardError)
          begin
            r.w
            r = Rect.new(1, 2)
            check(1)
          rescue StandardError
            retry
          end
        RUBY

        it { expect(region_declarations(program_scope, :body)).to match(region_choices_of(sites.fetch(0))) }
      end

      context "with a read in the condition of the loop" do
        let(:source) { <<~RUBY }
          #{loop_prelude}class Integer
            def <(other) = false
          end
          while r.w < 1
            r = Rect.new(1, 2)
          end
        RUBY

        it { expect(region_declarations(program_scope, :body)).to match([region_of(sites.fetch(0))]) }
      end

      context "with an assignment that only some runs of the body evaluate" do
        let(:source) { <<~RUBY }
          #{loop_prelude}while flag
            r = Rect.new(1, 2) if flag
            r.w
          end
        RUBY

        it { expect(region_declarations(program_scope, :body)).to match([region_of(sites.fetch(0))]) }
      end

      context "with a next before the assignment of every run" do
        let(:source) { <<~RUBY }
          #{loop_prelude}while flag
            s = r
            next if flag
            r = Rect.new(1, 2)
            s.w
          end
        RUBY

        it { expect(region_declarations(program_scope, :body)).to match(region_choices_of(sites.fetch(0))) }
      end

      context "with an inner loop that keeps the object and an outer loop that does not" do
        let(:source) { <<~RUBY }
          #{loop_prelude}while flag
            r = nil
            until flag
              r.w
              r = Rect.new(1, 2)
            end
          end
        RUBY

        let(:outer) { nodes_of_kind(tree, :while).fetch(0) }

        it { expect(region_declarations(outer, :statements)).to match([region_of(sites.fetch(0))]) }
      end

      context "with an object that stores the object" do
        let(:source) { <<~RUBY }
          #{loop_prelude}class Holder
            def initialize = nil
            attr_accessor :rect
          end
          holder = Holder.new
          while flag
            holder.rect.w
            holder.rect = Rect.new(1, 2)
          end
        RUBY

        let(:declarations) { [region_of(sites.fetch(0), :Holder), *region_choices_of(sites.fetch(1))] }

        it { expect(region_declarations(program_scope, :body)).to match(declarations) }
      end
    end

    context "with an object that a variable keeps only in one run of the body of a loop" do
      let(:source) { <<~RUBY }
        #{prelude}flag = true
        while flag
          r = Rect.new(1, 2)
          r.w
          r = nil if flag
        end
      RUBY

      let(:while_node) { nodes_of_kind(tree, :while).fetch(0) }

      it { expect(region_declarations(while_node, :statements)).to match([region_of(sites.fetch(0))]) }
    end

    context "with an object that a variable keeps while a loop creates the next one" do
      let(:loop_prelude) { <<~RUBY }
        #{prelude}class NilClass
          def w = 0
        end
        flag = true
      RUBY
      let(:error_prelude) { <<~RUBY }
        #{loop_prelude}class Proc
          def call(...) = Primitive.proc_call(...)
        end
        class Exception
        end
        class StandardError < Exception
        end
        class ReadError < StandardError
        end
      RUBY
      let(:site) { sites.fetch(0) }

      context "with a variable that some runs of the body assign" do
        let(:source) { <<~RUBY }
          #{loop_prelude}max = nil
          while flag
            r = Rect.new(1, 2)
            max = r if flag
          end
          max.w
        RUBY

        it { expect(region_choices_of(site).size).to eq(2) }
        it { expect(region_declarations(program_scope, :body)).to match(region_choices_of(site)) }
        it { expect(holders_of(site)).to eq([[variable_id(program_scope, :max)]]) }
      end

      context "with a variable that only a rescue clause that never runs reads" do
        let(:source) { <<~RUBY }
          #{error_prelude}max = nil
          while flag
            begin
              true
            rescue ReadError
              max.w
            end
            r = Rect.new(1, 2)
            max = r if flag
          end
        RUBY

        it { expect(region_choices_of(site).size).to eq(1) }
        it { expect(holders_of(site)).to be_empty }
      end

      context "with a variable that only a lambda in a rescue clause that never runs captures" do
        let(:source) { <<~RUBY }
          #{error_prelude}while flag
            max = nil
            while flag
              begin
                true
              rescue ReadError
                look = -> { max.w }
                look.call
              end
              max = Rect.new(1, 2)
            end
          end
        RUBY

        it { expect(region_choices_of(site).size).to eq(1) }
        it { expect(holders_of(site)).to be_empty }
      end

      context "with a variable that takes the object of the last run" do
        let(:source) { <<~RUBY }
          #{loop_prelude}current = nil
          while flag
            previous = current
            current = Rect.new(1, 2)
            previous.w
          end
        RUBY

        it { expect(region_choices_of(site).size).to eq(2) }
        it { expect(region_declarations(program_scope, :body)).to match(region_choices_of(site)) }
        it { expect(holders_of(site)).to eq([[variable_id(program_scope, :previous)]]) }
      end

      context "with two variables that take the objects of the last two runs" do
        let(:source) { <<~RUBY }
          #{loop_prelude}second = nil
          third = nil
          while flag
            first = second
            second = third
            third = Rect.new(1, 2)
            first.w
          end
        RUBY

        let(:holders) { %i[second first].map { [variable_id(program_scope, it)] } }

        it { expect(region_choices_of(site).size).to eq(3) }
        it { expect(region_declarations(program_scope, :body)).to match(region_choices_of(site)) }
        it { expect(holders_of(site)).to match_array(holders) }
      end

      context "with a variable read only after the loop" do
        let(:source) { <<~RUBY }
          #{loop_prelude}r = nil
          while flag
            r = Rect.new(1, 2)
          end
          r.w
        RUBY

        it { expect(region_declarations(program_scope, :body)).to match([region_of(site)]) }
        it { expect(region_choices_of(site).size).to eq(1) }
        it { expect(holders_of(site)).to be_empty }
      end

      context "with a variable read as an earlier argument of the call that takes the object" do
        let(:source) { <<~RUBY }
          #{loop_prelude}def pick(a, b, flag) = flag ? a : b
          r = Rect.new(3, 4)
          while flag
            r = pick(r, Rect.new(1, 2), flag)
          end
        RUBY

        let(:site) { sites.fetch(1) }

        it { expect(region_choices_of(site).size).to eq(2) }
        it { expect(holders_of(site)).to eq([[variable_id(program_scope, :r)]]) }
      end

      context "with an earlier argument that a method makes from the variable" do
        let(:source) { <<~RUBY }
          #{loop_prelude}def same(value) = value
          def pick(a, b, flag) = flag ? a : b
          r = Rect.new(3, 4)
          while flag
            r = pick(same(r), Rect.new(1, 2), flag)
          end
        RUBY

        let(:site) { sites.fetch(1) }

        it { expect(region_choices_of(site).size).to eq(2) }
        it { expect(holders_of(site)).to eq([[variable_id(program_scope, :r)]]) }
      end

      context "with a receiver that the call replaces" do
        let(:source) { <<~RUBY }
          #{loop_prelude}class Rect
            def scaled = Rect.new(w, 2)
          end
          r = Rect.new(3, 4)
          while flag
            r = r.scaled
          end
        RUBY

        let(:site) { calls.find { it.fetch(:fields).fetch(:name) == :scaled } }

        it { expect(region_choices_of(site).size).to eq(2) }
        it { expect(holders_of(site)).to eq([[variable_id(program_scope, :r)]]) }
      end

      context "with a loop that break leaves in the first run" do
        let(:source) { <<~RUBY }
          #{loop_prelude}max = nil
          while flag
            max = Rect.new(1, 2)
            max.w
            break
          end
          max.w
        RUBY

        it { expect(region_declarations(program_scope, :body)).to match([region_of(site)]) }
        it { expect(region_choices_of(site).size).to eq(1) }
      end

      context "with a method that creates the object" do
        let(:source) { <<~RUBY }
          #{loop_prelude}def make = Rect.new(1, 2)
          max = nil
          while flag
            r = make
            max = r if flag
          end
          max.w
        RUBY

        let(:site) { nodes_of_kind(program_scope, :while).flat_map { nodes_of_kind(it, :call) }.fetch(0) }

        it { expect(region_choices_of(site).size).to eq(2) }
        it { expect(region_declarations(program_scope, :body)).to match(region_choices_of(site)) }
        it { expect(holders_of(site)).to eq([[variable_id(program_scope, :max)]]) }
      end

      context "with a method that returns the object after the loop" do
        let(:source) { <<~RUBY }
          #{loop_prelude}def largest(flag)
            max = nil
            while flag
              r = Rect.new(1, 2)
              max = r if flag
            end
            max
          end
          largest(flag).w
        RUBY

        let(:method_name) { ->(node) { node.fetch(:fields).fetch(:name) } }
        let(:largest) { nodes_of_kind(tree, :method_definition).find { method_name.call(it) == :largest } }
        let(:largest_call) { calls.find { method_name.call(it) == :largest } }

        it { expect(children(largest, :region_parameters)).to match(region_choices_of(site)) }
        it { expect(region_choices_of(site).size).to eq(2) }
        it { expect(region_declarations(program_scope, :body)).to match(region_choices_of(largest_call)) }
        it { expect(region_choices_of(largest_call).size).to eq(2) }
      end

      context "with an object that every run of the body stops reading" do
        let(:source) { <<~RUBY }
          #{loop_prelude}while flag
            r = Rect.new(1, 2)
            s = r
            s.w
          end
        RUBY

        let(:while_node) { nodes_of_kind(tree, :while).fetch(0) }

        it { expect(region_declarations(while_node, :statements)).to match([region_of(site)]) }
        it { expect(holders_of(site)).to be_empty }
      end
    end

    context "with an object that another object keeps while a loop creates the next one" do
      let(:keeping_prelude) { <<~RUBY }
        #{prelude}class NilClass
          def w = 0
        end
        class Object
          def initialize = nil
        end
        class Holder
          attr_accessor :rect
          def replace(flag)
            while flag
              @rect.w
              @rect = Rect.new(1, 2)
            end
          end
        end
        class Array
          def [](index) = Primitive.array_element(index)
          def []=(index, value)
            Primitive.array_store(index, value)
          end
        end
        flag = true
      RUBY
      let(:method_name) { ->(node) { node.fetch(:fields).fetch(:name) } }
      let(:while_node) { nodes_of_kind(tree, :while).last }
      let(:site) { nodes_of_kind(while_node, :call).find { method_name.call(it) == :new } }

      context "with an instance variable of self" do
        let(:source) { <<~RUBY }
          #{keeping_prelude}Holder.new.replace(flag)
        RUBY

        let(:replace) { nodes_of_kind(tree, :method_definition).find { method_name.call(it) == :replace } }
        let(:replace_call) { calls.find { method_name.call(it) == :replace } }
        let(:self_id) { variable_id(children(replace, :body).fetch(0), :self) }
        let(:site) { nodes_of_kind(replace, :call).find { method_name.call(it) == :new } }

        it { expect(region_choices_of(site).size).to eq(2) }
        it { expect(children(replace, :region_parameters)).to match(region_choices_of(site)) }
        it { expect(holders_of(site)).to eq([[self_id, :@rect]]) }
        it { expect(region_choices_of(replace_call).size).to eq(2) }
      end

      context "with an instance variable of an object that a variable refers to" do
        let(:source) { <<~RUBY }
          #{keeping_prelude}holder = Holder.new
          while flag
            holder.rect.w
            holder.rect = Rect.new(1, 2)
          end
        RUBY

        it { expect(region_choices_of(site).size).to eq(2) }
        it { expect(region_declarations(program_scope, :body).drop(1)).to match(region_choices_of(site)) }
        it { expect(holders_of(site)).to eq([[variable_id(program_scope, :holder), :@rect]]) }
      end

      context "with an instance variable that a second instance variable leads to" do
        let(:source) { <<~RUBY }
          #{keeping_prelude}class Frame
            attr_reader :holder
            def initialize(holder)
              @holder = holder
            end
          end
          frame = Frame.new(Holder.new)
          while flag
            frame.holder.rect.w
            frame.holder.rect = Rect.new(1, 2)
          end
        RUBY

        it { expect(region_choices_of(site).size).to eq(2) }
        it { expect(holders_of(site)).to eq([[variable_id(program_scope, :frame), :@holder, :@rect]]) }
      end

      context "with the elements of an array" do
        let(:source) { <<~RUBY }
          #{keeping_prelude}rects = [Rect.new(1, 2), Rect.new(3, 4)]
          while flag
            rects[0].w
            rects[0] = Rect.new(5, 6)
          end
        RUBY

        let(:holders) { [0, 1].map { [variable_id(program_scope, :rects), it] } }

        it { expect(region_choices_of(site).size).to eq(3) }
        it { expect(holders_of(site)).to match_array(holders) }
      end

      context "with a global variable" do
        let(:source) { <<~RUBY }
          #{keeping_prelude}$rect = nil
          while flag
            $rect.w
            $rect = Rect.new(1, 2)
          end
        RUBY

        it { expect(region_declarations(tree, :programs)).to match(region_choices_of(site)) }
        it { expect(region_choices_of(site).size).to eq(2) }
        it { expect(holders_of(site)).to eq([[:$rect]]) }
      end

      context "with a global variable that an uncalled method also assigns" do
        let(:source) { <<~RUBY }
          #{keeping_prelude}$holder = Holder.new
          while flag
            rect = $holder.rect
            $holder.rect = Rect.new(1, 2)
            rect.w
          end
          class Holder
            def keep = $holder = self
          end
        RUBY

        let(:holder) { children(site, :region_holders).find { it.fetch(:fields).fetch(:path) == [:@rect] } }

        it { expect(children(holder, :base)).to match([include(fields: include(name: :$holder, type: :Holder?))]) }
      end

      context "with an instance variable of an object that a constant refers to" do
        let(:source) { <<~RUBY }
          #{keeping_prelude}HOLDER = Holder.new
          while flag
            HOLDER.rect.w
            HOLDER.rect = Rect.new(1, 2)
          end
        RUBY

        it { expect(region_choices_of(site).size).to eq(2) }
        it { expect(holders_of(site)).to eq([%i[HOLDER @rect]]) }
      end

      context "with constants of the same name in two classes" do
        let(:source) { <<~RUBY }
          #{keeping_prelude}HOLDER = Holder.new
          class Keeper
            HOLDER ||= Holder.new
            def holder = HOLDER
          end
          keeper = Keeper.new
          while flag
            HOLDER.rect.w
            HOLDER.rect = Rect.new(1, 2)
            keeper.holder.rect = HOLDER.rect
          end
        RUBY

        let(:bases) { children(site, :region_holders).flat_map { children(it, :base) } }

        it { expect(bases.map { it.fetch(:fields).fetch(:owners) }).to contain_exactly([:Object], [:Keeper]) }
      end

      context "with a class variable" do
        let(:source) { <<~RUBY }
          #{keeping_prelude}class Keeper
            @@rect = nil
            def keep
              @@rect = Rect.new(1, 2)
              nil
            end
          end
          keeper = Keeper.new
          while flag
            keeper.keep
          end
        RUBY

        let(:site) { nodes_of_kind(while_node, :call).find { method_name.call(it) == :keep } }

        it { expect(region_declarations(tree, :programs)).to match(region_choices_of(site)) }
        it { expect(region_choices_of(site).size).to eq(2) }
        it { expect(holders_of(site)).to eq([[:@@rect]]) }
      end

      context "with an instance variable of a class" do
        let(:source) { <<~RUBY }
          #{keeping_prelude}class Keeper
            def self.keep
              @rect = Rect.new(1, 2)
              nil
            end
          end
          while flag
            Keeper.keep
          end
        RUBY

        let(:site) { nodes_of_kind(while_node, :call).find { method_name.call(it) == :keep } }

        it { expect(region_choices_of(site).size).to eq(2) }
        it { expect(holders_of(site)).to eq([%i[Keeper @rect]]) }
      end

      context "with an instance variable of a class whose constant can hold nil" do
        let(:source) { <<~RUBY }
          #{keeping_prelude}class Keeper
            @holder = Holder.new
            def self.holder = @holder
          end
          Keeper = nil if flag
          while flag
            Keeper.holder.rect.w
            Keeper.holder.rect = Rect.new(1, 2)
          end
        RUBY

        it { expect(region_choices_of(site).size).to eq(2) }
        it { expect(holders_of(site)).to eq([%i[Keeper @holder @rect]]) }
      end

      context "with a place that takes nil from a variable that referred to an object before" do
        let(:nil_prelude) { <<~RUBY }
          #{keeping_prelude}class Box
            def initialize(item) = @item = item
          end
          $holder = Holder.new
          rect = $holder.rect
          rect = nil
        RUBY

        context "with a local variable that is always nil" do
          let(:source) { <<~RUBY }
            #{nil_prelude}kept = rect
            while flag
              $holder.rect.w
              $holder.rect = Rect.new(1, 2)
              kept
            end
          RUBY

          it { expect(region_choices_of(site).size).to eq(2) }
          it { expect(holders_of(site)).to eq([%i[$holder @rect]]) }
        end

        context "with an instance variable that is always nil" do
          let(:source) { <<~RUBY }
            #{nil_prelude}$box = Box.new(rect)
            while flag
              $holder.rect.w
              $holder.rect = Rect.new(1, 2)
            end
          RUBY

          it { expect(region_choices_of(site).size).to eq(2) }
          it { expect(holders_of(site)).to eq([%i[$holder @rect]]) }
        end

        context "with an element of an array that is always nil" do
          let(:source) { <<~RUBY }
            #{nil_prelude}$kept = [rect]
            while flag
              $holder.rect.w
              $holder.rect = Rect.new(1, 2)
            end
          RUBY

          it { expect(region_choices_of(site).size).to eq(2) }
          it { expect(holders_of(site)).to eq([%i[$holder @rect]]) }
        end

        context "with the beginning of a range that is always nil" do
          let(:source) { <<~RUBY }
            #{nil_prelude}$kept = (rect..1)
            while flag
              $holder.rect.w
              $holder.rect = Rect.new(1, 2)
            end
          RUBY

          it { expect(region_choices_of(site).size).to eq(2) }
          it { expect(holders_of(site)).to eq([%i[$holder @rect]]) }
        end

        context "with the end of a range that is always nil" do
          let(:source) { <<~RUBY }
            #{nil_prelude}$kept = (1..rect)
            while flag
              $holder.rect.w
              $holder.rect = Rect.new(1, 2)
            end
          RUBY

          it { expect(region_choices_of(site).size).to eq(2) }
          it { expect(holders_of(site)).to eq([%i[$holder @rect]]) }
        end

        context "with a parameter that the loop assigns after an instance variable of its object that is always nil" do
          let(:source) { <<~RUBY }
            #{nil_prelude}def replace(box, flag)
              while flag
                $holder.rect.w
                rect = $holder.rect
                $holder.rect = Rect.new(1, 2)
                rect = nil
                box = Box.new(rect)
              end
            end
            replace(Box.new(nil), flag)
          RUBY

          let(:site) { nodes_of_kind(while_node, :call).find { method_name.call(it) == :new } }

          it { expect(moves_of(while_node)).to be_empty }
          it { expect(holders_of(site)).to eq([%i[$holder @rect]]) }
        end
      end

      context "with a method that creates an object and an object that it keeps" do
        let(:source) { <<~RUBY }
          #{keeping_prelude}def make
            holder = Holder.new
            holder.rect = Rect.new(1, 2)
            holder
          end
          kept = nil
          while flag
            holder = make
            kept = holder if flag
          end
          kept
          nil
        RUBY

        let(:site) { nodes_of_kind(while_node, :call).find { method_name.call(it) == :make } }
        let(:types) { [*[:Holder] * 3, *[:Rect] * 3] }
        let(:kept_id) { variable_id(program_scope, :kept) }

        it { expect(region_declarations(program_scope, :body)).to match(region_choices_of(site, *types)) }
        it { expect(holders_of(site)).to match_array([[kept_id], [kept_id, :@rect]]) }
      end
    end

    context "with an object that a captured variable of an expanded block refers to in a loop" do
      let(:capture_prelude) { <<~RUBY }
        #{prelude}class Object
          def initialize = nil
          Primitive.builtin_def :lambda, returns: Proc, parameters: {}
        end
        class NilClass
          def w = 0
          def link = nil
        end
        class Proc
          def call(...) = Primitive.proc_call(...)
        end
        class Node
          attr_reader :link
          def initialize(link)
            @link = link
          end
        end
        class Runner
          def run
            @running = true
            yield
            nil
          end
        end
        def once = yield
        flag = true
      RUBY
      let(:while_node) { nodes_of_kind(tree, :while).fetch(0) }
      let(:site) { nodes_of_kind(while_node, :call).find { it.fetch(:fields).fetch(:name) == :new } }
      let(:rect) { variable_id(program_scope, :rect) }
      let(:destinations) { moves_of(while_node).map(&:last).uniq }

      context "with a call that creates the next object after the expanded block" do
        let(:source) { <<~RUBY }
          #{capture_prelude}while flag
            once do
              rect = $kept
              Runner.new.run { rect.w }
            end
            $kept = Rect.new(1, 2)
          end
        RUBY

        let(:site) { nodes_of_kind(while_node, :call).select { it.fetch(:fields).fetch(:name) == :new }.last }

        it { expect(region_choices_of(site).size).to eq(2) }
        it { expect(holders_of(site)).to eq([[:$kept]]) }
      end

      context "with a call that creates the next object before the expanded block" do
        let(:source) { <<~RUBY }
          #{capture_prelude}while flag
            $kept = Rect.new(1, 2)
            once do
              rect = $kept
              Runner.new.run { rect.w }
            end
          end
        RUBY

        it { expect(region_choices_of(site).size).to eq(2) }
        it { expect(holders_of(site)).to eq([[:$kept]]) }
      end

      context "with a call that creates the next object in the expanded block" do
        let(:source) { <<~RUBY }
          #{capture_prelude}while flag
            once do
              rect = $kept
              $kept = Rect.new(1, 2)
              Runner.new.run { rect.w }
            end
          end
        RUBY

        it { expect(region_choices_of(site).size).to eq(3) }
        it { expect(holders_of(site)).to contain_exactly([rect], [:$kept]) }
      end

      context "with a lambda that a part of the run calls after the expanded block" do
        let(:source) { <<~RUBY }
          #{capture_prelude}while flag
            if flag
              read = nil
              once do
                rect = $kept
                read = lambda { rect.w }
              end
              read.call
            end
            $kept = Rect.new(1, 2)
          end
        RUBY

        it { expect(holders_of(site)).to eq([[:$kept]]) }
      end

      context "with a loop that adds an object to a list" do
        let(:source) { <<~RUBY }
          #{capture_prelude}list = nil
          while flag
            once do
              node = list
              Runner.new.run { node.link }
            end
            list = Node.new(list)
          end
          list.link
        RUBY

        let(:list) { variable_id(program_scope, :list) }

        it { expect(destinations).to eq([[list]]) }
      end

      context "with a lambda that a global variable keeps after the expanded block" do
        let(:source) { <<~RUBY }
          #{capture_prelude}while flag
            $kept = Rect.new(1, 2)
            once do
              rect = $kept
              $read = lambda { rect.w }
            end
          end
          $read.call
        RUBY

        it { expect(destinations).to eq([[tree.fetch(:id)]]) }
      end

      context "with an expanded block after a loop that packs its objects" do
        let(:source) { <<~RUBY }
          #{capture_prelude}while flag
            $kept = Rect.new(1, 2)
          end
          once do
            rect = $kept
            $read = lambda { rect.w }
          end
          $read.call
        RUBY

        it { expect(destinations).to eq([[tree.fetch(:id)]]) }
      end
    end

    context "with objects that no fixed number of places keeps in a loop" do
      let(:list_prelude) { <<~RUBY }
        #{prelude}class Object
          def initialize = nil
        end
        class NilClass
          def w = 0
          def link = nil
        end
        class Node
          attr_accessor :link, :rect
          def initialize(link)
            @link = link
          end
        end
        flag = true
      RUBY
      let(:loops) { nodes_of_kind(tree, :while) }
      let(:loop_node) { loops.last }
      let(:received_region) { loop_node.fetch(:fields).fetch(:received_region) }
      let(:head) { variable_id(program_scope, :head) }

      context "with a list that takes one object in every run" do
        let(:source) { <<~RUBY }
          #{list_prelude}head = nil
          while flag
            head = Node.new(head)
          end
          head.link
        RUBY

        let(:created_region) { region_ids(loop_node, :statements).fetch(0) }

        it { expect(region_declarations(loop_node, :statements)).to match([region_of(sites.last, :Node)]) }
        it { expect(region_ids(program_scope, :body)).to eq([received_region]) }
        it { expect(moves_of(loop_node)).to eq([[received_region, [head]], [created_region, [head]]]) }
        it { expect(holders_of(sites.last)).to be_empty }
      end

      context "with an object that the condition creates" do
        let(:source) { <<~RUBY }
          #{list_prelude}head = nil
          until (head = Node.new(head)).link.link
          end
          head.link
        RUBY

        let(:loop_node) { nodes_of_kind(tree, :until).fetch(0) }
        let(:created_region) { region_ids(loop_node, :predicate).fetch(0) }

        it { expect(region_ids(program_scope, :body)).to eq([received_region]) }
        it { expect(moves_of(loop_node)).to eq([[received_region, [head]], [created_region, [head]]]) }
      end

      context "with a loop in the body of a loop" do
        let(:source) { <<~RUBY }
          #{list_prelude}head = nil
          while flag
            while flag
              head = Node.new(head)
            end
          end
          head.link
        RUBY

        let(:outer) { loops.fetch(0) }
        let(:outer_region) { outer.fetch(:fields).fetch(:received_region) }

        it { expect(region_ids(outer, :statements)).to eq([received_region]) }
        it { expect(region_ids(program_scope, :body)).to eq([outer_region]) }
        it { expect(moves_of(outer)).to eq([[outer_region, [head]], [received_region, [head]]]) }
      end

      context "with a list that one run of the outer loop makes and reads" do
        let(:source) { <<~RUBY }
          #{list_prelude}while flag
            head = nil
            while flag
              head = Node.new(head)
            end
            head.link
          end
        RUBY

        let(:outer) { loops.fetch(0) }

        it { expect(region_ids(outer, :statements)).to eq([received_region]) }
        it { expect(moves_of(outer)).to be_empty }
        it { expect(region_declarations(program_scope, :body)).to be_empty }
      end

      context "with a method that returns the list" do
        let(:source) { <<~RUBY }
          #{list_prelude}def make(flag)
            head = nil
            while flag
              head = Node.new(head)
            end
            head
          end
          make(flag).link
        RUBY

        let(:make) { nodes_of_kind(tree, :method_definition).find { it.fetch(:fields).fetch(:name) == :make } }
        let(:make_call) { calls.find { it.fetch(:fields).fetch(:name) == :make } }

        it { expect(region_ids(children(make, :body).fetch(0), :body)).to eq([received_region]) }
        it { expect(moves_of(make)).to eq([[received_region, []]]) }
        it { expect(region_declarations(program_scope, :body)).to match([received_region_of(make_call)]) }
      end

      context "with a call that receives the objects that a recursive method moves" do
        let(:source) { <<~RUBY }
          #{list_prelude}def make(done) = done ? Node.new(nil) : Node.new(make(true))
          head = nil
          while flag
            list = make(false)
            head = list if flag
          end
          head.link
        RUBY

        let(:make_call) { nodes_of_kind(loop_node, :call).find { it.fetch(:fields).fetch(:name) == :make } }
        let(:declarations) { [region_of(make_call, :Node), received_region_of(make_call)] }
        let(:moved_regions) { [received_region, *region_ids(loop_node, :statements)] }

        it { expect(region_declarations(loop_node, :statements)).to match(declarations) }
        it { expect(region_ids(program_scope, :body)).to eq([received_region]) }
        it { expect(moves_of(loop_node)).to eq(moved_regions.map { [it, [head]] }) }
      end

      context "with a recursive call whose region the method around it takes" do
        let(:source) { <<~RUBY }
          #{list_prelude}def fill(flag, done)
            if done
              $rect = Rect.new(1, 2)
            else
              while flag
                fill(flag, true)
              end
            end
            nil
          end
          fill(flag, false)
          $rect.w
        RUBY

        let(:fill) { nodes_of_kind(tree, :method_definition).find { it.fetch(:fields).fetch(:name) == :fill } }
        let(:fill_call) { nodes_of_kind(loop_node, :call).fetch(0) }
        let(:call_regions) { [*passed_regions(fill_call), fill_call.fetch(:fields).fetch(:received_region)] }

        it { expect(region_ids_of_parameters(fill).size).to eq(1) }
        it { expect(region_ids(loop_node, :statements)).to eq(call_regions) }
        it { expect(moves_of(loop_node).map(&:first)).to eq([received_region, *call_regions]) }
        it { expect(moves_of(fill).map(&:first)).to eq([received_region]) }
        it { expect(holders_of(fill_call)).to be_empty }
      end

      context "with two methods that call each other in loops" do
        let(:source) { <<~RUBY }
          #{list_prelude}def fill(flag, done)
            if done
              $rect = Rect.new(1, 2)
            else
              while flag
                refill(flag)
              end
            end
            nil
          end
          def refill(flag)
            while flag
              fill(flag, true)
            end
          end
          fill(flag, false)
          $rect.w
        RUBY

        let(:loop_calls) { loops.map { nodes_of_kind(it, :call).fetch(0) } }
        let(:received_ids) { loop_calls.map { it.fetch(:fields).fetch(:received_region) } }
        let(:call_regions) { loop_calls.zip(received_ids).map { |call, id| [*passed_regions(call), id] } }

        it { expect(loops.map { region_ids(it, :statements) }).to eq(call_regions) }
        it { expect(loop_calls.map { holders_of(it) }).to all(be_empty) }
      end

      context "with the statements that retry runs again" do
        let(:source) { <<~RUBY }
          #{list_prelude}class Exception
          end
          class StandardError < Exception
          end
          class Object
            def raise(...) = Primitive.raise_exception(...)
          end
          def check(value) = raise(StandardError)
          head = nil
          begin
            head = Node.new(head)
            check(1)
          rescue StandardError
            retry
          end
          head.link
        RUBY

        let(:loop_node) { nodes_of_kind(tree, :begin).fetch(0) }
        let(:created_region) { region_ids(loop_node, :statements).fetch(0) }

        it { expect(region_ids(program_scope, :body)).to eq([received_region]) }
        it { expect(moves_of(loop_node)).to eq([[received_region, [head]], [created_region, [head]]]) }
      end

      context "with a parameter that the loop moves along a list" do
        let(:source) { <<~RUBY }
          #{list_prelude}def fill(node)
            while node
              node.rect = Rect.new(1, 2)
              node = node.link
            end
          end
          head = Node.new(Node.new(nil))
          fill(head)
          head.rect.w
        RUBY

        let(:fill) { nodes_of_kind(tree, :method_definition).find { it.fetch(:fields).fetch(:name) == :fill } }
        let(:node_id) { variable_id(children(fill, :body).fetch(0), :node) }

        it { expect(region_ids(children(fill, :body).fetch(0), :body)).to eq([received_region]) }
        it { expect(moves_of(fill)).to eq([[received_region, []]]) }
        it { expect(moves_of(loop_node).map(&:last)).to eq([[node_id], [node_id]]) }
      end

      context "with a value that no place keeps when the call creates the next object" do
        let(:source) { <<~RUBY }
          #{list_prelude}class Node
            def take
              rect = @rect
              @rect = nil
              rect
            end
          end
          def pick(a, b, flag) = flag ? a : b
          node = Node.new(nil)
          while flag
            node.rect = pick(node.take, Rect.new(1, 2), flag)
          end
          node.rect.w
        RUBY

        let(:node_id) { variable_id(program_scope, :node) }

        it { expect(region_declarations(loop_node, :statements)).to match([region_of(sites.last)]) }
        it { expect(moves_of(loop_node).map(&:last)).to eq([[node_id], [node_id]]) }
      end

      context "with a method that takes the first object of a list out of what keeps it" do
        let(:taking_prelude) { <<~RUBY }
          #{list_prelude}class NilClass
            def link=(link)
            end
          end
          class Box
            attr_accessor :node
            def initialize(node)
              @node = node
            end
          end
        RUBY
        let(:put) { nodes_of_kind(tree, :method_definition).find { it.fetch(:fields).fetch(:name) == :put } }
        let(:put_scope) { children(put, :body).fetch(0) }
        let(:node_id) { variable_id(put_scope, :node) }

        context "with a parameter that the loop reads no more" do
          let(:source) { <<~RUBY }
            #{taking_prelude}def put(box, flag)
              node = box.node
              box.node = nil
              while flag
                node.link = Node.new(node.link)
              end
              nil
            end
            first = Node.new(nil)
            put(Box.new(first), flag)
            first.link
          RUBY

          it { expect(moves_of(put)).to eq([[received_region, []]]) }
          it { expect(moves_of(loop_node).map(&:last)).to eq([[node_id], [node_id]]) }
        end

        context "with a variable that every run of the loop assigns" do
          let(:source) { <<~RUBY }
            #{taking_prelude}def put(box, flag)
              while flag
                node = box.node
                box.node = nil
                node.link = Node.new(node.link)
                box.node = node
              end
              nil
            end
            first = Node.new(nil)
            put(Box.new(first), flag)
            first.link
          RUBY

          let(:box_id) { variable_id(put_scope, :box) }

          it { expect(moves_of(loop_node).map(&:last)).to eq([[box_id], [box_id]]) }
        end

        context "with self" do
          let(:source) { <<~RUBY }
            #{taking_prelude}class Box
              def put(flag)
                node = @node
                @node = nil
                while flag
                  node.link = Node.new(node.link)
                end
                nil
              end
            end
            first = Node.new(nil)
            Box.new(first).put(flag)
            first.link
          RUBY

          it { expect(moves_of(put)).to eq([[received_region, []]]) }
        end

        context "with a global variable" do
          let(:source) { <<~RUBY }
            #{taking_prelude}def put(flag)
              node = $node
              $node = nil
              while flag
                node.link = Node.new(node.link)
              end
              nil
            end
            first = Node.new(nil)
            $node = first
            put(flag)
            first.link
          RUBY

          it { expect(moves_of(put)).to eq([[received_region, [tree.fetch(:id)]]]) }
        end

        context "with a method that calls itself" do
          let(:source) { <<~RUBY }
            #{taking_prelude}def put(box, flag)
              node = box.node
              box.node = nil
              node.link = Node.new(node.link)
              box.node = node
              put(box, false) if flag
              box.node = nil
              nil
            end
            first = Node.new(nil)
            put(Box.new(first), flag)
            first.link
          RUBY

          it { expect(moves_of(put).map(&:last)).to all(be_empty) }
        end

        context "with another object that one branch of a loop gives to a variable" do
          let(:source) { <<~RUBY }
            #{taking_prelude}def put(box, flag)
              while flag
                while flag
                  first = box.node
                  first.link = Node.new(first.link)
                end
                if flag
                  node = box.node
                else
                  node = Node.new(nil)
                  node.link
                end
              end
              nil
            end
            first = Node.new(nil)
            put(Box.new(first), flag)
            first.link
          RUBY

          let(:put_sites) { nodes_of_kind(put, :call).select { it.fetch(:fields).fetch(:name) == :new } }

          it { expect(region_declarations(loops.fetch(0), :statements)).to include(region_of(put_sites.last, :Node)) }
        end

        context "with the objects of a call that an argument gives to a variable" do
          let(:source) { <<~RUBY }
            #{taking_prelude}def fill(box, flag)
              node = box.node
              while flag
                node.link = Node.new(node.link)
              end
              nil
            end
            def put(box, flag)
              node = flag ? Node.new(nil) : box.node
              if flag
                fill(Box.new(node), flag)
              end
              first = box.node
              while flag
                first.link = Node.new(first.link)
              end
              nil
            end
            first = Node.new(nil)
            put(Box.new(first), flag)
            first.link
          RUBY

          let(:fill_call) { nodes_of_kind(put, :call).find { it.fetch(:fields).fetch(:name) == :fill } }

          it { expect(region_declarations(put_scope, :body)).to include(received_region_of(fill_call)) }
        end
      end
    end

    context "with the environment of a closure" do
      let(:closure_prelude) { <<~RUBY }
        #{prelude}class Object
          def initialize = nil
          Primitive.builtin_def :proc, returns: Proc, parameters: {}
          def store(&block)
            @block = block
            nil
          end
        end
        class NilClass
          def call = nil
        end
        class Proc
          def call(...) = Primitive.proc_call(...)
        end
        class Runner
          def run
            @running = true
            yield
          end
        end
      RUBY
      let(:environments) { nodes_of_kind(tree, :environment) }
      let(:environment) { environments.fetch(0) }
      let(:environment_types) { environments.map { :"Environment{#{it.fetch(:fields).fetch(:number)}}" } }
      let(:regions) { environment.fetch(:fields).fetch(:regions) }
      let(:literals) { nodes_of_kind(tree, :block) + nodes_of_kind(tree, :lambda) }
      let(:literal_environments) { literals.map { it.fetch(:fields).fetch(:environment) } }
      let(:make) { nodes_of_kind(tree, :method_definition).find { it.fetch(:fields).fetch(:name) == :make } }
      let(:make_scope) { children(make, :body).fetch(0) }
      let(:make_call) { calls.find { it.fetch(:fields).fetch(:name) == :make } }

      context "with a block that the called method does not keep" do
        let(:source) { <<~RUBY }
          #{closure_prelude}x = 1
          Runner.new.run { x = 2 }
        RUBY

        let(:declarations) { [include(id: regions.fetch(0), fields: { name: nil, type: :"Environment{1}" })] }

        it { expect(environment.fetch(:fields)).to include(number: 1, variables: [variable_id(program_scope, :x)]) }
        it { expect(region_declarations(program_scope, :body)).to include(*declarations) }
        it { expect(literal_environments).to eq([environment.fetch(:id)]) }
      end

      context "with a lambda that the method returns" do
        let(:source) { <<~RUBY }
          #{closure_prelude}def make
            count = 0
            -> { count = 1 }
          end
          make.call
        RUBY

        let(:choices) { region_choices_of(make_call, :"Environment{1}") }

        it { expect(region_ids_of_parameters(make)).to eq(regions) }
        it { expect(region_declarations(program_scope, :body)).to match(choices) }
        it { expect(environment.fetch(:fields).fetch(:variables)).to eq([variable_id(make_scope, :count)]) }
      end

      context "with a block that the called method stores in self" do
        let(:source) { <<~RUBY }
          #{closure_prelude}def make
            count = 0
            store { count = 1 }
          end
          make
        RUBY

        it { expect(region_ids_of_parameters(make)).to eq(regions) }
        it { expect(region_declarations(tree, :programs)).to match(region_choices_of(make_call, :"Environment{1}")) }
      end

      context "with a block that initialize stores in the object that the method returns" do
        let(:source) { <<~RUBY }
          #{closure_prelude}class Handler
            def initialize(&block)
              @block = block
            end
            def block = @block
          end
          def make
            count = 0
            Handler.new { count = 1 }
          end
          make.block.call
        RUBY

        let(:types) { %i[Environment{1} Handler] }

        it { expect(children(make, :region_parameters).map { it.fetch(:fields).fetch(:type) }).to match_array(types) }
        it { expect(region_ids_of_parameters(make)).to include(*regions) }
      end

      context "with a block that initialize calls and does not store" do
        let(:source) { <<~RUBY }
          #{closure_prelude}class Count
            def initialize
              @value = yield
            end
          end
          def make
            count = 1
            Count.new { count }
          end
          make
        RUBY

        it { expect(children(make, :region_parameters).map { it.fetch(:fields).fetch(:type) }).to eq(%i[Count]) }
        it { expect(region_ids(make_scope, :body)).to eq(regions) }
      end

      context "with a loop that keeps a block that initialize stores and that reads an object of the loop" do
        let(:source) { <<~RUBY }
          #{closure_prelude}class Handler
            def initialize(&block)
              @block = block
            end
            def block = @block
          end
          def make(flag)
            kept = nil
            while flag
              last = Rect.new(1, 2)
              handler = Handler.new { last.w }
              kept = handler.block if flag
            end
            kept.call
          end
          make(true)
        RUBY

        let(:while_node) { nodes_of_kind(make, :while).fetch(0) }
        let(:rect_region) { passed_regions(nodes_of_kind(while_node, :call).fetch(0)).fetch(0) }
        let(:kept) { variable_id(make_scope, :kept) }

        it { expect(moves_of(while_node).to_h.fetch(rect_region, [])).to include(kept) }
      end

      context "with a block that a lambda returns to the method that passes it" do
        let(:source) { <<~RUBY }
          #{closure_prelude}def make
            count = 0
            same = ->(&block) { block }
            same.call { count = 1 }
          end
          make.call
        RUBY

        let(:choices) { region_choices_of(make_call, :"Environment{1}") }

        it { expect(region_ids_of_parameters(make)).to eq(regions) }
        it { expect(region_declarations(program_scope, :body)).to match(choices) }
      end

      context "with a block that a lambda calls and does not store" do
        let(:source) { <<~RUBY }
          #{closure_prelude}def make
            count = 0
            run = ->(&block) { block.call }
            run.call { count = 1 }
          end
          make
        RUBY

        it { expect(region_ids_of_parameters(make)).to be_empty }
        it { expect(region_ids(make_scope, :body)).to eq(regions) }
      end

      context "with an object that the returned lambda reads" do
        let(:source) { <<~RUBY }
          #{closure_prelude}def make
            r = Rect.new(1, 2)
            -> { r.w }
          end
          make.call
        RUBY

        let(:types) { %i[Environment{1} Rect] }

        it { expect(children(make, :region_parameters).map { it.fetch(:fields).fetch(:type) }).to match_array(types) }
      end

      context "with two lambdas that one run of the method makes" do
        let(:source) { <<~RUBY }
          #{closure_prelude}def make
            count = 0
            other = -> { count }
            other.call
            -> { count = 1 }
          end
          make.call
        RUBY

        it { expect(literal_environments).to eq([environment.fetch(:id)] * 2) }
        it { expect(environments.size).to eq(1) }
      end

      context "with a lambda that captures the variables of a lambda and of the method" do
        let(:source) { <<~RUBY }
          #{closure_prelude}def make
            first = 1
            -> do
              second = 2
              inner = -> { second = first }
              inner.call
            end
          end
          make.call
        RUBY

        let(:ids) { environments.map { it.fetch(:id) } }

        it { expect(literal_environments).to eq(ids) }
        it { expect(environments.map { it.fetch(:fields).fetch(:outer) }).to eq([nil, ids.fetch(0)]) }
        it { expect(environments.map { it.fetch(:fields).fetch(:number) }).to eq([1, 2]) }
      end

      context "with a lambda that reads an instance variable" do
        let(:source) { <<~RUBY }
          #{closure_prelude}def make = -> { @value }
          make.call
        RUBY

        it { expect(environment.fetch(:fields).fetch(:variables)).to eq([variable_id(make_scope, :self)]) }
      end

      context "with a lambda that calls the block of the method" do
        let(:source) { <<~RUBY }
          #{closure_prelude}def make
            run = -> { yield }
            run.call
          end
          make { 1 }
        RUBY

        let(:block_variable) { children(make, :block_parameter).fetch(0).fetch(:fields).fetch(:variable) }

        it { expect(environment.fetch(:fields).fetch(:variables)).to eq([block_variable]) }
      end

      context "with lambdas in which a super hands on the block of the method or gives another one" do
        let(:source) { <<~RUBY }
          #{closure_prelude}class Base
            def make = yield
            def other = yield
          end
          class Sub < Base
            def make
              run = -> { super() }
              run.call
            end
            def other
              run = -> { super() { 2 } }
              run.call
            end
          end
          Sub.new.make { 1 }
          Sub.new.other { 1 }
        RUBY

        let(:definitions) { nodes_of_kind(tree, :method_definition) }
        let(:methods) { environments.map { |node| definitions.find { nodes_of_kind(it, :environment).any?(node) } } }
        let(:self_variables) { methods.map { variable_id(children(it, :body).fetch(0), :self) } }
        let(:block_variable) { children(methods.fetch(0), :block_parameter).fetch(0).fetch(:fields).fetch(:variable) }
        let(:variables) { environments.map { it.fetch(:fields).fetch(:variables) } }

        it { expect(variables).to eq([[self_variables.fetch(0), block_variable], [self_variables.fetch(1)]]) }
      end

      context "with a block that returns from the method" do
        let(:source) { <<~RUBY }
          #{closure_prelude}def make
            Runner.new.run { return 1 }
            2
          end
          make
        RUBY

        let(:running) { variable_id(make_scope, :running) }

        it { expect(environment.fetch(:fields).fetch(:variables)).to eq([running]) }
        it { expect(nodes_of_kind(tree, :return).map { it.fetch(:fields).fetch(:running_variable) }).to eq([running]) }
      end

      context "with a block that ends the call that takes it" do
        let(:source) { <<~RUBY }
          #{closure_prelude}def make
            Runner.new.run { break 1 }
          end
          make
        RUBY

        let(:running) { variable_id(make_scope, :running) }

        it { expect(environment.fetch(:fields).fetch(:variables)).to eq([running]) }
        it { expect(nodes_of_kind(tree, :break).map { it.fetch(:fields).fetch(:running_variable) }).to eq([running]) }
      end

      context "with a block that may run after the call that takes it" do
        let(:source) { <<~RUBY }
          #{closure_prelude}class LocalJumpError
          end
          def make
            store { break }
            nil
          end
          make
          @block.call
        RUBY

        let(:steps) { nodes_of_kind(make, :statements).map { |node| children(node, :body).map { it.fetch(:kind) } } }

        it { expect(steps).to include(%i[environment call]) }
      end

      context "with a break in the default value of a parameter" do
        let(:variables) { environment.fetch(:fields).fetch(:variables) }

        context "with a method" do
          let(:source) { <<~RUBY }
            #{closure_prelude}def make(value = Runner.new.run { break 1 }) = value
            make
          RUBY

          it { expect(variables).to eq([variable_id(make_scope, :running)]) }
        end

        context "with a lambda" do
          let(:source) { <<~RUBY }
            #{closure_prelude}def make = ->(value = Runner.new.run { break 1 }) { value }.call
            make
          RUBY

          let(:lambda_scope) { children(nodes_of_kind(tree, :lambda).fetch(0), :body).fetch(0) }

          it { expect(variables).to eq([variable_id(lambda_scope, :running)]) }
        end

        context "with a keyword of a block" do
          let(:source) { <<~RUBY }
            #{closure_prelude}def make = proc { |first, value: Runner.new.run { break 1 }| value }.call(1)
            make
          RUBY

          let(:block_scope) { children(nodes_of_kind(tree, :block).fetch(0), :body).fetch(0) }

          it { expect(variables).to eq([variable_id(block_scope, :running)]) }
        end

        context "with a lambda in the default value of a method" do
          let(:source) { <<~RUBY }
            #{closure_prelude}def make(value = ->(inner = Runner.new.run { break 1 }) { inner }.call) = value
            make
          RUBY

          let(:lambda_scope) { children(nodes_of_kind(tree, :lambda).fetch(0), :body).fetch(0) }

          it { expect(variables).to eq([variable_id(lambda_scope, :running)]) }
        end

        context "with a call whose block may run after it" do
          let(:source) { <<~RUBY }
            #{closure_prelude}class LocalJumpError
            end
            def make = proc { |value = Runner.new.store { break }| value }.call
            make
            Runner.new.store { nil }
          RUBY

          it { expect(literal_environments.first(2)).to eq([nil, environment.fetch(:id)]) }
        end
      end

      context "with a block that returns from the program" do
        let(:source) { <<~RUBY }
          #{closure_prelude}Runner.new.run { return }
        RUBY

        it { expect(environment.fetch(:fields).fetch(:variables)).to eq([variable_id(program_scope, :running)]) }
      end

      context "with a lambda that captures nothing" do
        let(:source) { <<~RUBY }
          #{closure_prelude}def make = -> { 1 }
          make.call
        RUBY

        it { expect(environments).to be_empty }
        it { expect(literal_environments).to eq([nil]) }
      end

      context "with a closure that captures a variable of an expanded block" do
        let(:source) { <<~RUBY }
          #{closure_prelude}def each_to(flag)
            while flag
              yield 1
            end
          end
          $last = nil
          $last.call
          each_to(true) do |k|
            t = k
            $last = proc { t }
          end
        RUBY

        it { expect(region_ids(tree, :programs)).to eq(regions) }
        it { expect(regions.size).to eq(2) }
        it { expect(holders_of(environment)).to eq([[:$last]]) }
        it { expect(literal_environments.last).to eq(environment.fetch(:id)) }
      end

      context "with a closure of an earlier run of a loop that a variable keeps" do
        let(:source) { <<~RUBY }
          #{closure_prelude}def make
            count = 0
            -> { count = 1 }
          end
          flag = true
          last = nil
          while flag
            closure = make
            last = closure if flag
          end
          last.call
        RUBY

        it { expect(region_choices_of(make_call).size).to eq(2) }
        it { expect(holders_of(make_call)).to eq([[variable_id(program_scope, :last)]]) }
      end
    end

    context "with an object that a variable takes from what keeps the object" do
      let(:definitions) { nodes_of_kind(tree, :variable_definition) }
      let(:rect) { definitions.find { it.fetch(:fields).fetch(:name) == :rect } }
      let(:site) { calls.select { it.fetch(:fields).fetch(:name) == :new }.last }

      context "with a global variable" do
        let(:source) { <<~RUBY }
          #{prelude}flag = true
          $rect = nil
          rect = nil
          while flag
            rect
            $rect = Rect.new(1, 2)
            rect = $rect if flag
          end
        RUBY

        it { expect(holders_of(site)).to contain_exactly([rect.fetch(:id)], [:$rect]) }
      end

      context "with another parameter that refers to the same object" do
        let(:source) { <<~RUBY }
          #{prelude}class Holder
            def initialize = nil
            attr_accessor :rect
          end
          class Object
            def replace(first, second, flag)
              rect = nil
              while flag
                rect
                first.rect = Rect.new(1, 2)
                rect = second.rect if flag
              end
              nil
            end
          end
          holder = Holder.new
          replace(holder, holder, flag = true)
          holder.rect
        RUBY

        let(:site) { calls.find { it.fetch(:fields).slice(:name, :type) == { name: :new, type: :Rect } } }
        let(:first) { definitions.find { it.fetch(:fields).fetch(:name) == :first } }
        let(:holders) { [[rect.fetch(:id)], [first.fetch(:id), :@rect]] }

        it { expect(holders_of(site)).to include(*holders) }
      end
    end

    context "with an object kept by an object that a loop replaces" do
      let(:replacing_prelude) { <<~RUBY }
        #{prelude}class Object
          def initialize = nil
        end
        class Holder
          attr_accessor :rect
        end
        class Frame
          attr_accessor :holder
          def initialize(holder)
            @holder = holder
          end
        end
        flag = true
        holder = Holder.new
        frame = Frame.new(holder)
      RUBY
      let(:rect_sites) { sites.select { it.fetch(:fields).fetch(:type) == :Rect } }
      let(:site) { rect_sites.fetch(0) }
      let(:loop_node) { nodes_of_kind(tree, :while).fetch(0) }

      context "with an instance variable of a parameter" do
        let(:source) { <<~RUBY }
          #{replacing_prelude}def draw(frame, flag)
            while flag
              frame.holder.rect = Rect.new(1, 2)
              frame.holder = Holder.new
            end
            nil
          end
          draw(frame, flag)
          holder.rect
        RUBY

        let(:moved_regions) { moves_of(loop_node).map(&:first) }

        it { expect(region_ids(loop_node, :statements)).to eq(passed_regions(site)) }
        it { expect(moved_regions).to eq([loop_node.fetch(:fields).fetch(:received_region), *passed_regions(site)]) }
        it { expect(holders_of(site)).to be_empty }
      end

      context "with an instance variable of self" do
        let(:source) { <<~RUBY }
          #{replacing_prelude}class Frame
            def draw(flag)
              while flag
                @holder.rect = Rect.new(1, 2)
                @holder = Holder.new
              end
              nil
            end
          end
          frame.draw(flag)
          holder.rect
        RUBY

        it { expect(region_ids(loop_node, :statements)).to eq(passed_regions(site)) }
      end

      context "with a method that replaces the keeper" do
        let(:source) { <<~RUBY }
          #{replacing_prelude}def replace(frame)
            frame.holder = Holder.new
            nil
          end
          def draw(frame, flag)
            while flag
              frame.holder.rect = Rect.new(1, 2)
              replace(frame)
            end
            nil
          end
          draw(frame, flag)
          holder.rect
        RUBY

        it { expect(region_ids(loop_node, :statements)).to eq(passed_regions(site)) }
      end

      context "with a loop around the call of the method that creates the object" do
        let(:source) { <<~RUBY }
          #{replacing_prelude}def draw(frame)
            frame.holder.rect = Rect.new(1, 2)
            nil
          end
          def repeat(frame, flag)
            while flag
              draw(frame)
              frame.holder = Holder.new
            end
            nil
          end
          repeat(frame, flag)
          holder.rect
        RUBY

        let(:draw_call) { calls.find { it.fetch(:fields).fetch(:name) == :draw } }

        it { expect(region_ids(loop_node, :statements)).to eq(passed_regions(draw_call)) }
      end

      context "with a local variable that takes the keeper from a parameter" do
        let(:source) { <<~RUBY }
          #{replacing_prelude}def draw(frame, flag)
            kept = frame.holder
            frame.holder = Holder.new
            while flag
              kept.rect = Rect.new(1, 2)
              kept = Holder.new
            end
            nil
          end
          draw(frame, flag)
          holder.rect
        RUBY

        it { expect(region_ids(loop_node, :statements)).to eq(passed_regions(site)) }
      end

      context "with a global variable" do
        let(:source) { <<~RUBY }
          #{replacing_prelude}$holder = holder
          def draw(flag)
            while flag
              $holder.rect = Rect.new(1, 2)
              $holder = Holder.new
            end
            nil
          end
          draw(flag)
          holder.rect
        RUBY

        it { expect(region_ids(loop_node, :statements)).to eq(passed_regions(site)) }
      end

      context "with a class variable" do
        let(:source) { <<~RUBY }
          #{replacing_prelude}class Keeper
            @@holder = nil
            def keep(holder) = @@holder = holder
            def draw(flag)
              while flag
                @@holder.rect = Rect.new(1, 2)
                @@holder = Holder.new
              end
              nil
            end
          end
          keeper = Keeper.new
          keeper.keep(holder)
          keeper.draw(flag)
          holder.rect
        RUBY

        it { expect(region_ids(loop_node, :statements)).to eq(passed_regions(site)) }
      end

      context "with an instance variable of a class" do
        let(:source) { <<~RUBY }
          #{replacing_prelude}class Keeper
            def self.keep(holder) = @holder = holder
            def self.draw(flag)
              while flag
                @holder.rect = Rect.new(1, 2)
                @holder = Holder.new
              end
              nil
            end
          end
          Keeper.keep(holder)
          Keeper.draw(flag)
          holder.rect
        RUBY

        it { expect(region_ids(loop_node, :statements)).to eq(passed_regions(site)) }
      end

      context "with an element of an array" do
        let(:source) { <<~RUBY }
          #{replacing_prelude}class Array
            def [](index) = Primitive.array_element(index)
            def []=(index, value)
              Primitive.array_store(index, value)
            end
          end
          def draw(holders, flag)
            while flag
              holders[0].rect = Rect.new(1, 2)
              holders[0] = Holder.new
            end
            nil
          end
          draw([holder], flag)
          holder.rect
        RUBY

        it { expect(region_ids(loop_node, :statements)).to eq(passed_regions(site)) }
      end

      context "with the statements that retry runs again" do
        let(:source) { <<~RUBY }
          #{replacing_prelude}class Exception
          end
          class StandardError < Exception
          end
          class Object
            def raise(...) = Primitive.raise_exception(...)
          end
          def check(value) = raise(StandardError)
          def draw(frame)
            begin
              frame.holder.rect = Rect.new(1, 2)
              frame.holder = Holder.new
              check(1)
            rescue StandardError
              retry
            end
            nil
          end
          draw(frame)
          holder.rect
        RUBY

        let(:loop_node) { nodes_of_kind(tree, :begin).fetch(0) }

        it { expect(region_ids(loop_node, :statements)).to eq(passed_regions(site)) }
      end

      context "with an outer loop that replaces the keeper" do
        let(:source) { <<~RUBY }
          #{replacing_prelude}def draw(frame, flag)
            while flag
              while flag
                frame.holder.rect = Rect.new(1, 2)
              end
              frame.holder = Holder.new
            end
            nil
          end
          draw(frame, flag)
          holder.rect
        RUBY

        it { expect(holders_of(site)).to be_empty }
      end

      context "with a method of nil that replaces the keeper" do
        let(:source) { <<~RUBY }
          #{replacing_prelude}class NilClass
            def replace
              $holder = Holder.new
              nil
            end
          end
          class Rect
            def replace = nil
          end
          $holder = holder
          def draw(rect, flag)
            while flag
              $holder.rect = Rect.new(1, 2)
              rect.replace
            end
            nil
          end
          draw(flag ? nil : Rect.new(3, 4), flag)
          holder.rect
        RUBY

        let(:site) { rect_sites.fetch(-2) }

        it { expect(region_ids(loop_node, :statements)).to eq(passed_regions(site)) }
      end

      context "with a keeper that an earlier call of the method created" do
        let(:nil_prelude) { <<~RUBY }
          #{prelude}class Object
            def initialize = nil
          end
          class NilClass
            def rect = nil
            def rect=(rect)
              nil
            end
          end
          class Holder
            attr_accessor :rect
          end
          class Frame
            attr_accessor :holder
          end
          flag = true
          frame = Frame.new
        RUBY

        context "with an instance variable of a parameter that keeps it" do
          let(:source) { <<~RUBY }
            #{nil_prelude}def draw(frame, flag)
              while flag
                frame.holder.rect = Rect.new(1, 2)
                frame.holder = Holder.new
              end
              nil
            end
            draw(frame, flag)
            kept = frame.holder
            draw(frame, flag)
            kept.rect
          RUBY

          it { expect(region_ids(loop_node, :statements)).to eq(passed_regions(site)) }
        end

        context "with an instance variable of self that keeps it" do
          let(:source) { <<~RUBY }
            #{nil_prelude}class Frame
              def draw(flag)
                while flag
                  @holder.rect = Rect.new(1, 2)
                  @holder = Holder.new
                end
                nil
              end
            end
            frame.draw(flag)
            kept = frame.holder
            frame.draw(flag)
            kept.rect
          RUBY

          it { expect(region_ids(loop_node, :statements)).to eq(passed_regions(site)) }
        end

        context "with a global variable that keeps it" do
          let(:source) { <<~RUBY }
            #{nil_prelude}$holder = nil
            def draw(flag)
              while flag
                $holder.rect = Rect.new(1, 2)
                $holder = Holder.new
              end
              nil
            end
            draw(flag)
            kept = $holder
            draw(flag)
            kept.rect
          RUBY

          it { expect(region_ids(loop_node, :statements)).to eq(passed_regions(site)) }
        end
      end

      context "with a block" do
        let(:block_prelude) { <<~RUBY }
          #{replacing_prelude}class Runner
            def run(flag)
              @running = true
              while flag
                yield 1
              end
              nil
            end
          end
        RUBY
        let(:block) { nodes_of_kind(tree, :block).last }
        let(:block_scope) { children(block, :body).fetch(0) }

        context "with a block that creates the object" do
          let(:source) { <<~RUBY }
            #{block_prelude}class Frame
              def draw(runner, flag)
                runner.run(flag) do |v|
                  @holder.rect = Rect.new(v, 2)
                  @holder = Holder.new
                end
                nil
              end
            end
            frame.draw(Runner.new, flag)
            holder.rect
          RUBY

          it { expect(region_ids(block_scope, :body)).to include(*passed_regions(site)) }
          it { expect(holders_of(site)).to be_empty }
        end

        context "with a loop that yields to a block that creates the object" do
          let(:source) { <<~RUBY }
            #{block_prelude}$holder = holder
            Runner.new.run(flag) do |v|
              $holder.rect = Rect.new(v, 2)
              $holder = Holder.new
            end
            holder.rect
          RUBY

          let(:yield_node) { nodes_of_kind(loop_node, :yield).fetch(0) }

          it { expect(region_ids(loop_node, :statements)).to include(*passed_regions(yield_node)) }
          it { expect(holders_of(yield_node)).to be_empty }
        end

        context "with a loop in a block that takes the object that keeps the keeper" do
          let(:source) { <<~RUBY }
            #{block_prelude}class Runner
              def give(frame)
                @running = true
                yield frame
                nil
              end
            end
            Runner.new.give(frame) do |given|
              while flag
                given.holder.rect = Rect.new(1, 2)
                given.holder = Holder.new
              end
            end
            holder.rect
          RUBY

          let(:loop_node) { nodes_of_kind(block, :while).fetch(0) }

          it { expect(region_ids(loop_node, :statements)).to eq(passed_regions(site)) }
        end
      end
    end

    context "with an object kept by an object that a loop does not take from a caller" do
      let(:keeping_prelude) { <<~RUBY }
        #{prelude}class Object
          def initialize = nil
        end
        class Holder
          attr_accessor :rect
        end
        flag = true
      RUBY
      let(:rect_sites) { sites.select { it.fetch(:fields).fetch(:type) == :Rect } }
      let(:site) { rect_sites.fetch(0) }
      let(:loop_node) { nodes_of_kind(tree, :while).fetch(0) }
      let(:loop_scope) { children(definitions.fetch(0), :body).fetch(0) }
      let(:definitions) { nodes_of_kind(tree, :method_definition).select { nodes_of_kind(it, :while).any? } }

      context "with initialize that stores an object in the object that it creates" do
        let(:source) { <<~RUBY }
          #{keeping_prelude}class Reading
            attr_reader :rect
            def initialize
              @rect = Rect.new(1, 2)
            end
          end
          class Sensor
            attr_reader :last
            def read(flag)
              while flag
                @last = Reading.new
              end
              nil
            end
          end
          sensor = Sensor.new
          sensor.read(flag)
          sensor.last
        RUBY

        let(:site) { sites.find { it.fetch(:fields).fetch(:type) == :Reading } }
        let(:self_id) { variable_id(loop_scope, :self) }

        it { expect(holders_of(site)).to contain_exactly([self_id, :@last], [self_id, :@last, :@rect]) }
      end

      context "with initialize that stores an object through another method and super" do
        let(:source) { <<~RUBY }
          #{keeping_prelude}class Reading
            attr_reader :rect
            def initialize
              @rect = Rect.new(1, 2)
            end
          end
          class Sample < Reading
            attr_reader :size
            def initialize
              super
              measure
            end
            def measure
              @size = Rect.new(3, 4)
              nil
            end
          end
          class Sensor
            attr_reader :last
            def read(flag)
              while flag
                @last = Sample.new
              end
              nil
            end
          end
          sensor = Sensor.new
          sensor.read(flag)
          sensor.last
        RUBY

        let(:site) { sites.find { it.fetch(:fields).fetch(:type) == :Sample } }
        let(:last) { [variable_id(loop_scope, :self), :@last] }

        it { expect(holders_of(site)).to contain_exactly(last, [*last, :@rect], [*last, :@size]) }
      end

      context "with an assignment by ||=" do
        let(:source) { <<~RUBY }
          #{keeping_prelude}class Log
            attr_reader :holder
            def write(flag)
              while flag
                @holder ||= Holder.new
                @holder.rect = Rect.new(1, 2)
              end
              nil
            end
          end
          log = Log.new
          log.write(flag)
          log.holder.rect
        RUBY

        it { expect(holders_of(site)).to eq([[variable_id(loop_scope, :self), :@holder, :@rect]]) }
      end

      context "with an object that the method creates" do
        let(:source) { <<~RUBY }
          #{keeping_prelude}class Frame
            attr_accessor :holder
          end
          def draw(flag)
            frame = Frame.new
            frame.holder = Holder.new
            while flag
              frame.holder.rect = Rect.new(1, 2)
              frame.holder = Holder.new
            end
            frame.holder.rect
          end
          draw(flag)
        RUBY

        it { expect(holders_of(site)).to eq([[variable_id(loop_scope, :frame), :@holder, :@rect]]) }
      end

      context "with a method that creates the object that keeps it" do
        let(:source) { <<~RUBY }
          #{keeping_prelude}def build = Holder.new
          def draw(flag)
            kept = build
            while flag
              kept.rect = Rect.new(1, 2)
              kept = build
            end
            kept.rect
          end
          draw(flag)
        RUBY

        it { expect(holders_of(site)).to eq([[variable_id(loop_scope, :kept), :@rect]]) }
      end

      context "with an assignment before the loop" do
        let(:source) { <<~RUBY }
          #{keeping_prelude}class Frame
            attr_accessor :holder
          end
          def draw(frame, flag)
            frame.holder = Holder.new
            while flag
              frame.holder.rect = Rect.new(1, 2)
            end
            nil
          end
          frame = Frame.new
          draw(frame, flag)
          frame.holder.rect
        RUBY

        it { expect(holders_of(site)).to eq([[variable_id(loop_scope, :frame), :@holder, :@rect]]) }
      end

      context "with a block of the program" do
        let(:source) { <<~RUBY }
          #{keeping_prelude}class Runner
            def run(flag)
              @running = true
              while flag
                yield 1
              end
              nil
            end
          end
          @holder = Holder.new
          Runner.new.run(flag) do |v|
            @holder.rect = Rect.new(v, 2)
            @holder = Holder.new
            nil
          end
          @holder.rect
        RUBY

        it { expect(holders_of(site)).to eq([[variable_id(program_scope, :self), :@holder, :@rect]]) }
      end
    end

    context "with an object that the body of a closure creates" do
      let(:body_prelude) { <<~RUBY }
        #{prelude}class Object
          def initialize = nil
          Primitive.builtin_def :proc, returns: Proc, parameters: {}
        end
        class NilClass
          def w = 0
          def link = nil
        end
        class Proc
          def call(...) = Primitive.proc_call(...)
        end
        class Node
          attr_reader :link
          def initialize(link)
            @link = link
          end
        end
        class Runner
          def run
            @running = true
            yield 1
            nil
          end
          def result
            @running = true
            yield 1
          end
          def keep
            @kept = yield 1
            nil
          end
          def kept = @kept
          def give
            @running = true
            yield Rect.new(1, 2)
            nil
          end
          def hold(value)
            @running = true
            yield 1
            value.w
          end
        end
      RUBY
      let(:definition_named) { ->(name) { definitions.find { it.fetch(:fields).fetch(:name) == name } } }
      let(:definitions) { nodes_of_kind(tree, :method_definition) }
      let(:call_named) { ->(name) { calls.rfind { it.fetch(:fields).fetch(:name) == name } } }
      let(:block) { nodes_of_kind(tree, :block).last }
      let(:site) { nodes_of_kind(block, :call).find { it.fetch(:fields).fetch(:name) == :new } }
      let(:site_regions) { children(site, :region_arguments).map { it.fetch(:fields).fetch(:region) } }
      let(:environment) { nodes_of_kind(tree, :environment).last }
      let(:yield_in) { ->(name) { nodes_of_kind(definition_named.call(name), :yield).fetch(0) } }

      context "with a captured variable that keeps the object" do
        let(:source) { <<~RUBY }
          #{body_prelude}def last_of(runner)
            last = nil
            runner.run { |v| last = Rect.new(v, 2) }
            last.w
          end
          last_of(Runner.new)
        RUBY

        let(:scope) { children(definition_named.call(:last_of), :body).fetch(0) }
        let(:last) { variable_id(scope, :last) }

        it { expect(region_declarations(scope, :body)).to include(*region_choices_of(site)) }
        it { expect(region_choices_of(site).size).to eq(2) }
        it { expect(holders_of(site)).to eq([[last]]) }
        it { expect(environment.fetch(:fields).fetch(:variables)).to eq([last, *site_regions]) }
        it { expect(children(block, :region_parameters)).to be_empty }
      end

      context "with self that keeps the object" do
        let(:source) { <<~RUBY }
          #{body_prelude}class Watcher
            def watch(runner)
              runner.run { |v| @last = Rect.new(v, 2) }
            end
          end
          Watcher.new.watch(Runner.new)
        RUBY

        let(:watch) { definition_named.call(:watch) }
        let(:self_id) { variable_id(children(watch, :body).fetch(0), :self) }

        it { expect(region_ids_of_parameters(watch)).to eq(site_regions) }
        it { expect(holders_of(site)).to eq([[self_id, :@last]]) }
        it { expect(environment.fetch(:fields).fetch(:variables)).to eq([self_id, *site_regions]) }
        it { expect(region_declarations(program_scope, :body)).to include(*region_choices_of(call_named.call(:watch))) }
      end

      context "with a call that creates an object for a captured variable and one for a global variable" do
        let(:source) { <<~RUBY }
          #{body_prelude}def make(v)
            $rect = Rect.new(v, 1)
            Rect.new(v, 2)
          end
          def last_of(runner)
            last = nil
            runner.run { |v| last = make(v) }
            last.w
          end
          last_of(Runner.new)
          $rect.w
        RUBY

        let(:site) { nodes_of_kind(block, :call).fetch(0) }
        let(:scope) { children(definition_named.call(:last_of), :body).fetch(0) }
        let(:self_id) { variable_id(scope, :self) }
        let(:last) { variable_id(scope, :last) }
        let(:captured_regions) { site_regions.drop(1) }

        it { expect(region_ids_of_parameters(block)).to eq(site_regions.first(1)) }
        it { expect(environment.fetch(:fields).fetch(:variables)).to eq([self_id, last, *captured_regions]) }
        it { expect(holders_of(site)).to eq([[last]]) }
      end

      context "with a call that creates an object for self and one that only the block reads" do
        let(:source) { <<~RUBY }
          #{body_prelude}class Watcher
            def make(v)
              @last = Rect.new(v, 1)
              Rect.new(v, 2)
            end
            def watch(runner)
              runner.run { |v| make(v).w }
            end
          end
          Watcher.new.watch(Runner.new)
        RUBY

        let(:site) { nodes_of_kind(block, :call).find { it.fetch(:fields).fetch(:name) == :make } }
        let(:watch) { definition_named.call(:watch) }
        let(:self_id) { variable_id(children(watch, :body).fetch(0), :self) }
        let(:block_scope) { children(block, :body).fetch(0) }

        it { expect(region_ids_of_parameters(watch)).to eq(site_regions.first(2)) }
        it { expect(region_ids(block_scope, :body)).to eq(site_regions.drop(2)) }
        it { expect(holders_of(site)).to eq([[self_id, :@last]]) }
      end

      context "with a call that stores one object in a captured parameter and one in a global variable" do
        let(:source) { <<~RUBY }
          #{body_prelude}class Holder
            attr_accessor :rect
          end
          def put(holder, v)
            holder.rect = Rect.new(v, 1)
            $rect = Rect.new(v, 2)
            nil
          end
          def fill(runner, holder)
            runner.run { |v| put(holder, v) }
          end
          fill(Runner.new, Holder.new)
          $rect.w
        RUBY

        let(:site) { nodes_of_kind(block, :call).fetch(0) }
        let(:block_scope) { children(block, :body).fetch(0) }

        it { expect(region_ids(block_scope, :body)).to eq(site_regions) }
        it { expect(moves_of(block)).to eq(site_regions.zip([[], [tree.fetch(:id)]])) }
        it { expect(holders_of(site)).to be_empty }
      end

      context "with a value of the block that the caller of the method reads" do
        let(:source) { <<~RUBY }
          #{body_prelude}Runner.new.result { |v| Rect.new(v, 2) }.w
        RUBY

        let(:result) { definition_named.call(:result) }
        let(:passed) { children(yield_in.call(:result), :region_arguments).map { it.fetch(:fields) } }
        let(:block_regions) { region_ids_of_parameters(block) }

        it { expect(block_regions).to eq(site_regions) }
        it { expect(passed.map { it.fetch(:parameter) }).to eq(block_regions) }
        it { expect(passed.map { it.fetch(:region) }).to eq(region_ids_of_parameters(result)) }
        it { expect(region_declarations(program_scope, :body)).to include(region_of(call_named.call(:result))) }
      end

      context "with a value of the block that the called method stores" do
        let(:source) { <<~RUBY }
          #{body_prelude}runner = Runner.new
          runner.keep { |v| Rect.new(v, 2) }
          runner.kept.w
        RUBY

        it { expect(region_ids_of_parameters(block)).to eq(site_regions) }
        it { expect(region_declarations(program_scope, :body)).to include(region_of(call_named.call(:keep))) }
      end

      context "with a value of a Proc that its call reads" do
        let(:source) { <<~RUBY }
          #{body_prelude}maker = proc { Rect.new(1, 2) }
          maker.call.w
        RUBY

        let(:proc_call) { nodes_of_kind(tree, :proc_call).fetch(0) }
        let(:passed) { children(proc_call, :region_arguments).map { it.fetch(:fields).fetch(:parameter) } }

        it { expect(region_ids_of_parameters(block)).to eq(site_regions) }
        it { expect(passed).to eq(site_regions) }
        it { expect(region_declarations(program_scope, :body)).to include(region_of(call_named.call(:call))) }
      end

      context "with an object that only the block reads" do
        let(:source) { <<~RUBY }
          #{body_prelude}Runner.new.run { |v| Rect.new(v, 2).w }
        RUBY

        let(:block_scope) { children(block, :body).fetch(0) }

        it { expect(region_declarations(block_scope, :body)).to match([region_of(site)]) }
        it { expect(region_ids_of_parameters(block)).to be_empty }
      end

      context "with an object that the called method gives to the block" do
        let(:source) { <<~RUBY }
          #{body_prelude}last = nil
          Runner.new.give { |r| last = r }
          last.w
        RUBY

        let(:give_call) { call_named.call(:give) }

        it { expect(children(definition_named.call(:give), :region_parameters).size).to eq(1) }
        it { expect(region_declarations(program_scope, :body)).to include(region_of(give_call)) }
      end

      context "with a value of break" do
        let(:source) { <<~RUBY }
          #{body_prelude}Runner.new.run { |v| break Rect.new(v, 2) }.w
        RUBY

        it { expect(region_ids_of_parameters(block)).to eq(site_regions) }
        it { expect(region_ids_of_parameters(definition_named.call(:run)).size).to eq(1) }
        it { expect(region_declarations(program_scope, :body)).to include(region_of(call_named.call(:run))) }
      end

      context "with a list that every run of the block makes longer" do
        let(:source) { <<~RUBY }
          #{body_prelude}head = nil
          Runner.new.run { head = Node.new(head) }
          head.link
        RUBY

        let(:run) { definition_named.call(:run) }
        let(:run_call) { call_named.call(:run) }
        let(:yield_region) { yield_in.call(:run).fetch(:fields).fetch(:received_region) }
        let(:block_scope) { children(block, :body).fetch(0) }

        it { expect(region_ids(block_scope, :body)).to eq(site_regions) }
        it { expect(moves_of(block)).to eq([[site_regions.fetch(0), []]]) }
        it { expect(moves_of(run)).to eq([[yield_region, []]]) }
        it { expect(region_declarations(program_scope, :body)).to include(received_region_of(run_call)) }
      end

      context "with an object that the called method keeps while the block replaces it" do
        let(:source) { <<~RUBY }
          #{body_prelude}last = Rect.new(3, 4)
          Runner.new.hold(last) { last = Rect.new(1, 2) }
          last.w
        RUBY

        it { expect(moves_of(block)).to eq([[site_regions.fetch(0), []]]) }
      end

      context "with a captured variable of an expanded block that every run of a loop makes again" do
        let(:source) { <<~RUBY }
          #{body_prelude}def each_to(flag)
            while flag
              yield
            end
          end
          each_to(true) do
            rect = nil
            $change = proc { rect = Rect.new(1, 2) }
          end
          $change.call
        RUBY

        it { expect(moves_of(block)).to eq([[site_regions.fetch(0), [tree.fetch(:id)]]]) }
      end

      context "with a captured variable of a method whose caller moves the environment" do
        let(:source) { <<~RUBY }
          #{body_prelude}class Entry
            def initialize(change, rest)
              @change = change
              @rest = rest
            end
          end
          def changer(v)
            rect = Rect.new(v, 1)
            proc { rect = Rect.new(v, 2) }
          end
          flag = true
          entry = nil
          while flag
            change = changer(1)
            change.call
            entry = Entry.new(change, entry)
          end
        RUBY

        it { expect(region_ids(children(block, :body).fetch(0), :body)).to eq(site_regions) }
        it { expect(moves_of(block)).to eq([[site_regions.fetch(0), []]]) }
      end

      context "with the environment of a closure in the body of a closure that calls itself" do
        let(:source) { <<~RUBY }
          #{body_prelude}flag = true
          again = nil
          read = nil
          again = proc do
            value = 1
            read = proc { value }
            again.call if flag
            read.call
          end
          again.call
        RUBY

        let(:block) { nodes_of_kind(tree, :block).fetch(0) }
        let(:regions) { nodes_of_kind(tree, :environment).last.fetch(:fields).fetch(:regions) }

        it { expect(moves_of(block)).to include([regions.fetch(0), []]) }
      end

      context "with a method that calls itself in the block that it passes" do
        let(:recursion) { definition_named.call(:nest) }
        let(:nested_call) { nodes_of_kind(block, :call).find { it.fetch(:fields).fetch(:name) == :nest } }
        let(:call) { call_named.call(:nest) }

        context "with one object on every path" do
          let(:source) { <<~RUBY }
            #{body_prelude}def nest(runner, flag)
              runner.run { nest(runner, false) } if flag
              Rect.new(1, 2)
            end
            nest(Runner.new, true).w
          RUBY

          let(:passed) { children(nested_call, :region_arguments).map { it.fetch(:fields).fetch(:region) } }

          it { expect(region_ids_of_parameters(recursion).size).to eq(1) }
          it { expect(region_ids(children(block, :body).fetch(0), :body)).to eq(passed) }
        end

        context "with a captured variable that keeps an object of every call" do
          let(:source) { <<~RUBY }
            #{body_prelude}def nest(runner, flag)
              node = Node.new(nil)
              runner.run { node = Node.new(nest(runner, false)) } if flag
              node
            end
            nest(Runner.new, true).link
          RUBY

          let(:destinations) { moves_of(recursion).map(&:last) }

          it { expect(region_ids_of_parameters(recursion)).to be_empty }
          it { expect(destinations).not_to be_empty }
          it { expect(region_declarations(program_scope, :body)).to include(received_region_of(call)) }
        end
      end

      context "with the environment of a closure that a captured variable keeps" do
        let(:source) { <<~RUBY }
          #{body_prelude}kept = nil
          Runner.new.run do |v|
            kept = proc { v }
          end
          kept.call
        RUBY

        let(:environments) { nodes_of_kind(tree, :environment).map { it.fetch(:fields) } }
        let(:regions) { environments.fetch(1).fetch(:regions) }

        it { expect(region_ids(program_scope, :body)).to include(*regions) }
        it { expect(environments.fetch(0).fetch(:variables)).to include(*regions) }
      end

      context "with a captured variable that can refer to the object of a global variable" do
        let(:source) { <<~RUBY }
          #{body_prelude}class Node
            attr_writer :link
          end
          def attach(first, second)
            $node = second
            store = proc { first.link = Node.new(nil) }
            first = store.call
            nil
          end
          a = Node.new(nil)
          b = Node.new(nil)
          attach(a, b)
          attach(b, a)
          $node.link
        RUBY

        let(:body) { children(block, :body).fetch(0) }

        it { expect(region_declarations(body, :body)).to match([region_of(site, :Node)]) }
        it { expect(moves_of(block)).to eq([[site_regions.fetch(0), [tree.fetch(:id)]]]) }
      end
    end

    context "with an exception in a loop" do
      let(:raising_prelude) { <<~RUBY }
        #{prelude}class Object
          def initialize = nil
          def raise_error(error) = Primitive.raise_exception(error)
        end
        class NilClass
          def w = 0
          def link = nil
        end
        class Exception
        end
        class StandardError < Exception
        end
        class FirstError < StandardError
        end
        class LinkError < StandardError
          attr_accessor :link
          def initialize(link)
            @link = link
          end
        end
        class KeepError < StandardError
          attr_accessor :rect
          def initialize
            @rect = nil
          end
        end
        class Node
          attr_reader :link
          def initialize(link)
            @link = link
          end
        end
        flag = true
      RUBY
      let(:begin_node) { nodes_of_kind(tree, :begin).fetch(0) }
      let(:clause) { children(begin_node, :rescue_clauses).fetch(0) }
      let(:clause_site) { nodes_of_kind(clause, :call).find { it.fetch(:fields).fetch(:name) == :new } }

      context "with an object that a rescue clause creates before retry" do
        let(:source) { <<~RUBY }
          #{raising_prelude}rect = nil
          begin
            rect.w
            Primitive.raise_exception(FirstError)
          rescue FirstError
            last = rect
            rect = Rect.new(1, 2)
            last.w
            retry
          end
        RUBY

        let(:last) { nodes_of_kind(tree, :variable_definition).find { it.fetch(:fields).fetch(:name) == :last } }

        it { expect(region_declarations(program_scope, :body)).to match(region_choices_of(clause_site)) }
        it { expect(holders_of(clause_site)).to eq([[last.fetch(:id)]]) }
      end

      context "with an object that an ensure clause creates after retry" do
        let(:source) { <<~RUBY }
          #{raising_prelude}rect = nil
          begin
            rect.w
            Primitive.raise_exception(FirstError)
          rescue FirstError
            retry if flag
          ensure
            last = rect
            rect = Rect.new(1, 2)
            last.w
          end
          rect.w
        RUBY

        it { expect(region_declarations(program_scope, :body)).to match([region_of(clause_site)]) }
        it { expect(holders_of(clause_site)).to be_empty }
      end

      context "with a list that an ensure clause makes longer after retry" do
        let(:source) { <<~RUBY }
          #{raising_prelude}head = nil
          begin
            head.link
            Primitive.raise_exception(FirstError)
          rescue FirstError
            retry if flag
          ensure
            head = Node.new(head)
          end
          head.link
        RUBY

        it { expect(region_declarations(program_scope, :body)).to match([region_of(clause_site, :Node)]) }
        it { expect(moves_of(begin_node)).to be_empty }
      end

      context "with a list that a rescue clause makes longer before retry" do
        let(:source) { <<~RUBY }
          #{raising_prelude}head = nil
          begin
            head.link
            Primitive.raise_exception(FirstError)
          rescue FirstError
            head = Node.new(head)
            retry
          end
        RUBY

        let(:head) { variable_id(program_scope, :head) }
        let(:received_region) { begin_node.fetch(:fields).fetch(:received_region) }
        let(:created_region) { region_ids(clause, :statements).fetch(0) }

        it { expect(region_declarations(clause, :statements)).to match([region_of(clause_site, :Node)]) }
        it { expect(moves_of(begin_node)).to eq([[received_region, [head]], [created_region, [head]]]) }
      end

      context "with an exception that takes the objects of a loop out of it" do
        let(:source) { <<~RUBY }
          #{raising_prelude}error = nil
          begin
            while flag
              error = LinkError.new(error)
              raise_error(error) if flag
            end
          rescue LinkError => e
            e.link
          end
        RUBY

        let(:while_node) { nodes_of_kind(tree, :while).fetch(0) }
        let(:expected_regions) { exception_regions_of(sites.last, :LinkError) }

        it { expect(region_declarations(while_node, :statements)).to match(expected_regions) }
      end

      context "with an exception that a loop in a method also keeps in a global variable" do
        let(:source) { <<~RUBY }
          #{raising_prelude}def run(flag)
            while flag
              $error = LinkError.new($error)
              raise_error($error) if flag
            end
          end
          $error = nil
          begin
            run(flag)
          rescue LinkError => e
            e.link
          end
        RUBY

        let(:run) { nodes_of_kind(tree, :method_definition).find { it.fetch(:fields).fetch(:name) == :run } }
        let(:run_scope) { children(run, :body).fetch(0) }
        let(:while_node) { nodes_of_kind(run, :while).fetch(0) }
        let(:expected_regions) { exception_regions_of(sites.last, :LinkError) }

        it { expect(region_declarations(run_scope, :body)).to match([received_exception_region_of(while_node)]) }
        it { expect(region_declarations(while_node, :statements)).to match(expected_regions) }
      end

      context "with a raise whose initialize assigns the exception to a global variable" do
        let(:source) { <<~RUBY }
          #{raising_prelude}class SavedError < StandardError
            def initialize
              $kept = self
            end
          end
          while flag
            begin
              Primitive.raise_exception(SavedError)
            rescue SavedError
              nil
            end
          end
          $kept
        RUBY

        let(:while_node) { nodes_of_kind(tree, :while).fetch(0) }
        let(:raise_node) { nodes_of_kind(while_node, :raise_exception).fetch(0) }
        let(:created_region) { raise_node.fetch(:fields).fetch(:region) }

        it { expect(region_ids(while_node, :statements)).to eq([created_region]) }
        it { expect(moves_of(while_node).map(&:first)).to include(created_region) }
      end

      context "with an object that a rescue clause stores in an exception that a global variable also keeps" do
        let(:source) { <<~RUBY }
          #{raising_prelude}def run
            raise_error($error)
          end
          def keep
            run
          rescue KeepError => e
            e.rect = Rect.new(1, 2)
            nil
          end
          $error = KeepError.new
          keep
          $error.rect
        RUBY

        it { expect(region_declarations(tree, :programs)).to include(region_of(calls.last(2).fetch(0))) }
      end

      context "with an object that the exception made by raise keeps while a loop creates the next one" do
        let(:source) { <<~RUBY }
          #{raising_prelude}begin
            Primitive.raise_exception(KeepError)
          rescue KeepError => e
            while flag
              e.rect.w
              e.rect = Rect.new(1, 2)
            end
          end
        RUBY

        let(:error) { nodes_of_kind(clause, :variable_definition).find { it.fetch(:fields).fetch(:name) == :e } }

        it { expect(holders_of(clause_site)).to eq([[error.fetch(:id), :@rect]]) }
      end
    end

    context "with a block that captures the variable of a rescue clause" do
      let(:capturing_prelude) { <<~RUBY }
        #{prelude}class Object
          def initialize = nil
          Primitive.builtin_def :proc, returns: Proc, parameters: {}
        end
        class NilClass
          def w = 0
          def call = nil
        end
        class Proc
          def call(...) = Primitive.proc_call(...)
        end
        class Exception
        end
        class StandardError < Exception
        end
        class RectError < StandardError
          attr_reader :rect
          def initialize(rect)
            @rect = rect
          end
        end
        class Runner
          def run
            @running = true
            yield
          end
        end
        flag = true
        runner = Runner.new
        later = nil
      RUBY
      let(:clause) { nodes_of_kind(tree, :rescue).fetch(0) }
      let(:environment) { nodes_of_kind(clause, :environment).fetch(0) }

      context "with a block that reads the exception in the clause" do
        let(:source) { <<~RUBY }
          #{capturing_prelude}while flag
            begin
              Primitive.raise_exception(RectError.new(Rect.new(1, 2)))
            rescue RectError => e
              runner.run { e.rect.w }
            end
          end
        RUBY

        let(:error) { nodes_of_kind(clause, :variable_definition).find { it.fetch(:fields).fetch(:name) == :e } }
        let(:while_node) { nodes_of_kind(tree, :while).fetch(0) }
        let(:raising_sites) { nodes_of_kind(while_node, :call).select { it.fetch(:fields).fetch(:name) == :new } }

        it { expect(environment.fetch(:fields).fetch(:variables)).to eq([error.fetch(:id)]) }
        it { expect(region_ids(while_node, :statements)).to include(*environment.fetch(:fields).fetch(:regions)) }
        it { expect(raising_sites.map { holders_of(it) }).to all(be_empty) }
      end

      context "with a Proc that reads the exception after the clause" do
        let(:source) { <<~RUBY }
          #{capturing_prelude}begin
            Primitive.raise_exception(RectError.new(Rect.new(1, 2)))
          rescue RectError => e
            later = proc { e.rect.w }
          end
          later.call
        RUBY

        let(:message) { "main.rb:52: the exception rescued at line 49 is used after its rescue clause" }

        it { expect { subject }.to raise_error(BareRuby::Compiler::Error, message) }
      end

      context "with a block that gives an object of the exception" do
        let(:source) { <<~RUBY }
          #{capturing_prelude}begin
            Primitive.raise_exception(RectError.new(Rect.new(1, 2)))
          rescue RectError => e
            later = runner.run { e.rect }
          end
          later.w
        RUBY

        let(:message) { "main.rb:52: the exception rescued at line 49 is used after its rescue clause" }

        it { expect { subject }.to raise_error(BareRuby::Compiler::Error, message) }
      end

      context "with a block that reads the exception and gives another object" do
        let(:source) { <<~RUBY }
          #{capturing_prelude}begin
            Primitive.raise_exception(RectError.new(Rect.new(1, 2)))
          rescue RectError => e
            later = runner.run do
              e.rect.w
              Rect.new(3, 4)
            end
          end
          later.w
        RUBY

        it { expect { subject }.not_to raise_error }
      end
    end

    context "with interpolated strings" do
      let(:string_prelude) { <<~RUBY }
        #{prelude}class String
          def size = 1
        end
        class Label
          def initialize = nil
          def rename(name)
            @name = "label \#{name}"
            nil
          end
          def name = @name
        end
        def label(name) = "label \#{name}"
        flag = true
      RUBY
      let(:method_definitions) { nodes_of_kind(tree, :method_definition) }
      let(:strings) { nodes_of_kind(tree, :interpolated_string) }
      let(:program_strings) { strings - method_strings }
      let(:method_strings) { method_definitions.flat_map { nodes_of_kind(it, :interpolated_string) } }
      let(:program_calls) { calls - method_definitions.flat_map { nodes_of_kind(it, :call) } }
      let(:if_node) { nodes_of_kind(tree, :if).fetch(0) }

      context "with a string read in the whole program and one read only in the body of an if" do
        let(:source) { <<~RUBY }
          #{string_prelude}class Integer
            def to_s = "1"
          end
          first = "first \#{"a".size}"
          if flag
            second = "second \#{"b".size}"
            second.size
          end
          first.size
        RUBY

        let(:first_region) { literal_region(program_strings.fetch(0), :String) }
        let(:second_region) { literal_region(program_strings.fetch(1), :String) }

        it { expect(region_declarations(program_scope, :body)).to match([first_region]) }
        it { expect(region_declarations(if_node, :statements)).to match([second_region]) }
      end

      context "with a string that a called method returns" do
        let(:source) { <<~RUBY }
          #{string_prelude}label("a").size
        RUBY

        let(:label) { method_definitions.find { it.fetch(:fields).fetch(:name) == :label } }
        let(:label_string) { nodes_of_kind(label, :interpolated_string).fetch(0) }
        let(:label_call) { program_calls.find { it.fetch(:fields).fetch(:name) == :label } }

        it { expect(children(label, :region_parameters)).to match([literal_region(label_string, :String)]) }
        it { expect(region_declarations(program_scope, :body)).to match([region_of(label_call, :String)]) }
      end

      context "with a string that a called method stores in its receiver" do
        let(:source) { <<~RUBY }
          #{string_prelude}label = Label.new
          if flag
            label.rename("a")
          end
          label.name
          nil
        RUBY

        let(:rename) { method_definitions.find { it.fetch(:fields).fetch(:name) == :rename } }
        let(:rename_string) { nodes_of_kind(rename, :interpolated_string).fetch(0) }
        let(:rename_call) { program_calls.find { it.fetch(:fields).fetch(:name) == :rename } }
        let(:new_call) { program_calls.find { it.fetch(:fields).fetch(:name) == :new } }
        let(:expected_regions) { [region_of(new_call, :Label), region_of(rename_call, :String)] }

        it { expect(children(rename, :region_parameters)).to match([literal_region(rename_string, :String)]) }
        it { expect(region_declarations(program_scope, :body)).to match(expected_regions) }
      end

      context "with a string assigned to a global variable" do
        let(:source) { <<~RUBY }
          #{string_prelude}class Integer
            def to_s = "1"
          end
          if flag
            $name = "global \#{"a".size}"
            nil
          end
        RUBY

        let(:string) { program_strings.fetch(0) }

        it { expect(region_declarations(tree, :programs)).to match([literal_region(string, :String)]) }
      end

      context "with a string that a recursive method stores in each call" do
        let(:source) { <<~RUBY }
          #{string_prelude}class Label
            def rename_again(name, again)
              @name = "again \#{name}"
              rename_again(name, false) if again
              nil
            end
          end
          label = Label.new
          label.rename_again("a", true)
        RUBY

        let(:rename_again) { method_definitions.find { it.fetch(:fields).fetch(:name) == :rename_again } }
        let(:rename_scope) { children(rename_again, :body).fetch(0) }
        let(:rename_string) { nodes_of_kind(rename_again, :interpolated_string).fetch(0) }
        let(:rename_call) { nodes_of_kind(rename_again, :call).fetch(0) }
        let(:expected_regions) { [literal_region(rename_string, :String), received_region_of(rename_call)] }

        it { expect(children(rename_again, :region_parameters)).to be_empty }
        it { expect(region_declarations(rename_scope, :body)).to match(expected_regions) }
      end

      context "with a string that an exception carries out of its method" do
        let(:source) { <<~RUBY }
          #{string_prelude}class Integer
            def to_s = "1"
          end
          class Exception
            def initialize(message = nil)
              @message = message
            end
          end
          class StandardError < Exception
          end
          def fail_with_size
            Primitive.raise_exception(StandardError, "failure \#{"a".size}")
          end
          begin
            fail_with_size
          rescue StandardError
            nil
          end
        RUBY

        let(:string_region) { strings.last.fetch(:fields).fetch(:region) }
        let(:exception_regions) { nodes_of_kind(tree, :exception_region) }

        it { expect(exception_regions).to include(include(id: string_region, fields: { type: :String })) }
      end

      context "with a string that a variable takes from a global variable in the body of a loop" do
        let(:source) { <<~RUBY }
          #{string_prelude}class Integer
            def to_s = "1"
          end
          $name = nil
          name = nil
          while flag
            name
            $name = "a \#{"a".size}"
            name = $name if flag
          end
        RUBY

        let(:loop_node) { nodes_of_kind(tree, :while).fetch(0) }
        let(:string_region) { program_strings.fetch(0).fetch(:fields).fetch(:region) }
        let(:received_region) { loop_node.fetch(:fields).fetch(:received_region) }
        let(:destinations) { [tree.fetch(:id), variable_id(program_scope, :name)] }

        it { expect(region_ids(loop_node, :statements)).to eq([string_region]) }
        it { expect(moves_of(loop_node)).to eq([[received_region, destinations], [string_region, destinations]]) }
      end

      context "with an object that a part of a string creates" do
        let(:source) { <<~RUBY }
          #{string_prelude}class Rect
            def to_s = "rect"
          end
          if flag
            text = "a \#{Rect.new(1, 2)}"
            text.size
          end
        RUBY

        let(:write) { nodes_of_kind(if_node, :write).fetch(0) }

        it { expect(region_declarations(write, :value)).to match([region_of(sites.fetch(0))]) }
      end

      context "with an object in a string that outlives it" do
        let(:source) { <<~RUBY }
          #{string_prelude}class Rect
            def to_s = "rect"
          end
          text = nil
          if flag
            rect = Rect.new(1, 2)
            text = "a \#{rect}"
          end
          text
          nil
        RUBY

        it { expect(region_declarations(if_node, :statements)).to match([region_of(sites.fetch(0))]) }
        it { expect(region_ids(program_scope, :body)).to eq([program_strings.fetch(0).fetch(:fields).fetch(:region)]) }
      end

      context "with a string that to_s creates for a part" do
        let(:source) { <<~RUBY }
          #{string_prelude}class Integer
            def to_s = "1"
          end
          class Rect
            def to_s = "rect \#{"a".size}"
          end
          rect = Rect.new(1, 2)
          text = "a \#{rect}"
          text.size
        RUBY

        let(:write) { nodes_of_kind(program_scope, :write).last }
        let(:part) { nodes_of_kind(write, :embedded_statements).fetch(0) }

        it { expect(region_declarations(write, :value)).to match([region_of(part, :String)]) }
      end

      context "with an object that to_s stores in its receiver" do
        let(:source) { <<~RUBY }
          #{string_prelude}class Label
            def to_s
              @rect = Rect.new(1, 2)
              "label"
            end
            def rect = @rect
          end
          label = Label.new
          if flag
            text = "a \#{label}"
            text.size
          end
          label.rect
          nil
        RUBY

        let(:part) { nodes_of_kind(program_strings.fetch(0), :embedded_statements).fetch(0) }

        it { expect(region_declarations(program_scope, :body)).to include(region_of(part, :Rect)) }
      end

      context "with a part that may be nil" do
        let(:source) { <<~RUBY }
          #{string_prelude}class Integer
            def to_s = "1"
          end
          class NilClass
            def to_s = "nil \#{"a".size}"
          end
          class Rect
            def to_s = "rect \#{"a".size}"
          end
          rect = nil
          rect = Rect.new(1, 2) if flag
          text = "a \#{rect}"
          text.size
        RUBY

        let(:write) { nodes_of_kind(program_scope, :write).last }
        let(:part) { nodes_of_kind(write, :embedded_statements).fetch(0) }

        it { expect(region_declarations(write, :value)).to match(regions_of(part, :String, :String)) }
      end

      context "with a part whose to_s stores an object in each call of a recursion" do
        let(:source) { <<~RUBY }
          #{string_prelude}class Label
            def fill(again)
              @rect = Rect.new(1, 2)
              fill(false) if again
              nil
            end
            def to_s
              fill(true)
              "label"
            end
          end
          label = Label.new
          text = "a \#{label}"
          text.size
        RUBY

        let(:part) { nodes_of_kind(program_strings.fetch(0), :embedded_statements).fetch(0) }

        it { expect(region_declarations(program_scope, :body)).to include(received_region_of(part)) }
      end

      context "with a parameter in a string that an exception carries out of its method" do
        let(:source) { <<~RUBY }
          #{string_prelude}class Exception
            def initialize(message = nil)
              @message = message
            end
          end
          class StandardError < Exception
          end
          def fail_with(name)
            Primitive.raise_exception(StandardError, "failure \#{name}")
          end
          begin
            fail_with("a")
          rescue StandardError
            nil
          end
        RUBY

        let(:string_region) { strings.last.fetch(:fields).fetch(:region) }
        let(:exception_regions) { nodes_of_kind(tree, :exception_region) }

        it { expect(exception_regions).to include(include(id: string_region, fields: { type: :String })) }
      end

      context "with an object that to_s stores in its receiver in the body of a loop" do
        let(:source) { <<~RUBY }
          #{string_prelude}class NilClass
            def w = 0
          end
          class Label
            def initialize
              @rect = nil
            end
            def to_s
              @rect = Rect.new(1, 2)
              "label"
            end
            def rect = @rect
          end
          label = Label.new
          while flag
            rect = label.rect
            "a \#{label}".size
            rect.w
          end
        RUBY

        let(:loop_node) { nodes_of_kind(tree, :while).fetch(0) }
        let(:part) { nodes_of_kind(program_strings.fetch(0), :embedded_statements).fetch(0) }
        let(:part_region) { children(part, :region_arguments).fetch(0).fetch(:fields).fetch(:region) }

        it { expect(region_ids(loop_node, :statements)).to include(part_region) }
        it { expect(moves_of(loop_node).map(&:first)).to include(part_region) }
      end

      context "with a value of to_s that a later part of the string replaces twice" do
        let(:source) { <<~RUBY }
          #{string_prelude}class Integer
            def to_s = "1"
          end
          class Label
            def to_s = @name
            def replace(name)
              @name = "label \#{name}"
              1
            end
          end
          label = Label.new
          label.rename("a")
          while flag
            "\#{label} \#{label.replace("b")} \#{label.replace("c")}".size
          end
        RUBY

        let(:replacements) { program_calls.select { it.fetch(:fields).fetch(:name) == :replace } }

        it { expect(replacements.map { holders_of(it) }).to all(be_empty) }
      end

      context "with a string that waits while to_s replaces it" do
        let(:source) { <<~RUBY }
          #{string_prelude}class Label
            def to_s
              @name = "text"
              "label"
            end
          end
          def take_all(name, text, renamed) = name.size
          label = Label.new
          label.rename("a")
          while flag
            take_all(label.name, "a \#{label}", label.rename("b"))
          end
        RUBY

        let(:rename_call) { program_calls.select { it.fetch(:fields).fetch(:name) == :rename }.last }

        it { expect(holders_of(rename_call)).to be_empty }
      end

      context "with an object that a method keeps while to_s runs a block that replaces it" do
        let(:source) { <<~RUBY }
          #{string_prelude}class Object
            Primitive.builtin_def :proc, returns: Proc, parameters: {}
          end
          class NilClass
            def w = 0
          end
          class Proc
            def call(...) = Primitive.proc_call(...)
          end
          class Runner
            def initialize(block)
              @block = block
            end
            def to_s
              @block.call
              "runner"
            end
          end
          def hold(rect, runner)
            "a \#{runner}".size
            rect.w
          end
          def last_of
            last = nil
            runner = Runner.new(proc { last = Rect.new(1, 2) })
            hold(last, runner)
            hold(last, runner)
          end
          last_of
        RUBY

        let(:block) { nodes_of_kind(tree, :block).last }
        let(:site) { nodes_of_kind(block, :call).find { it.fetch(:fields).fetch(:name) == :new } }

        it { expect(holders_of(site)).to be_empty }
      end

      context "with to_s that stores an object in the default value of its parameter" do
        let(:source) { <<~RUBY }
          #{string_prelude}class Rect
            attr_accessor :inner
          end
          class Label
            def to_s(rect = Rect.new(1, 2))
              rect.inner = Rect.new(3, 4)
              "label"
            end
          end
          label = Label.new
          "a \#{label}".size
        RUBY

        let(:part) { nodes_of_kind(program_strings.fetch(0), :embedded_statements).fetch(0) }

        it { expect(region_declarations(program_strings.fetch(0), :parts)).to match([region_of(part)]) }
      end

      context "with a string that a method returns through another method" do
        let(:source) { <<~RUBY }
          #{string_prelude}def outer_label(name) = label(name)
          outer_label("a").size
        RUBY

        let(:names) { %i[label outer_label] }
        let(:definitions) { method_definitions.select { names.include?(it.fetch(:fields).fetch(:name)) } }
        let(:moved_regions) { definitions.map { children(it, :moved_regions) } }
        let(:region_parameters) { definitions.map { children(it, :region_parameters).fetch(0).fetch(:id) } }
        let(:expected_regions) { region_parameters.map { [include(fields: include(region: it, destinations: []))] } }

        it { expect(moved_regions).to match(expected_regions) }
      end

      context "with a string that a method only stores in its receiver" do
        let(:source) { <<~RUBY }
          #{string_prelude}label = Label.new
          label.rename("a")
          label.name
          nil
        RUBY

        let(:rename) { method_definitions.find { it.fetch(:fields).fetch(:name) == :rename } }
        let(:region) { children(rename, :region_parameters).fetch(0).fetch(:id) }

        it { expect(children(rename, :moved_regions)).to match([include(fields: include(region:, destinations: []))]) }
      end

      context "with a string that initialize stores" do
        let(:source) { <<~RUBY }
          #{string_prelude}class Tag
            def initialize(name)
              @name = "tag \#{name}"
            end
          end
          Tag.new("a")
          nil
        RUBY

        let(:tag_call) { program_calls.find { it.fetch(:fields).fetch(:name) == :new } }
        let(:new_method) { method_definitions.find { it.fetch(:id) == tag_call.fetch(:fields).fetch(:callee) } }
        let(:region) { children(new_method, :region_parameters).fetch(1).fetch(:id) }
        let(:moved_regions) { children(new_method, :moved_regions) }

        it { expect(moved_regions).to match([include(fields: include(region:, destinations: []))]) }
      end

      context "with a method that returns an object of a fixed size" do
        let(:source) { <<~RUBY }
          #{string_prelude}def make = Rect.new(1, 2)
          make.w
        RUBY

        let(:make) { method_definitions.find { it.fetch(:fields).fetch(:name) == :make } }

        it { expect(children(make, :moved_regions)).to be_empty }
      end

      context "with the strings of a block" do
        let(:block_prelude) { <<~RUBY }
          #{string_prelude}class NilClass
            def size = 0
          end
          class Runner
            def initialize = nil
            def run
              @running = true
              yield 1
              nil
            end
            def result
              @running = true
              yield 1
            end
          end
        RUBY
        let(:block) { nodes_of_kind(tree, :block).last }
        let(:string) { nodes_of_kind(block, :interpolated_string).fetch(0) }
        let(:string_region) { string.fetch(:fields).fetch(:region) }
        let(:block_scope) { children(block, :body).fetch(0) }

        context "with a string that is the value of the block" do
          let(:source) { <<~RUBY }
            #{block_prelude}class Integer
              def size = 1
              def to_s = "1"
            end
            Runner.new.result { |v| "a \#{v.size}" }.size
          RUBY

          it { expect(region_ids_of_parameters(block)).to eq([string_region]) }
          it { expect(moves_of(block)).to eq([[string_region, []]]) }
        end

        context "with a string that a captured variable keeps" do
          let(:source) { <<~RUBY }
            #{block_prelude}class Integer
              def size = 1
              def to_s = "1"
            end
            last = nil
            Runner.new.run { |v| last = "a \#{v.size}" }
            last.size
          RUBY

          let(:yield_node) { nodes_of_kind(tree, :yield).fetch(0) }

          it { expect(region_ids(block_scope, :body)).to eq([string_region]) }
          it { expect(moves_of(block)).to eq([[string_region, []]]) }
          it { expect(yield_node.fetch(:fields).fetch(:received_region)).not_to be_nil }
        end

        context "with a string that a called method makes for a captured variable" do
          let(:source) { <<~RUBY }
            #{block_prelude}last = nil
            Runner.new.run { |v| last = label("a") }
            last.size
          RUBY

          let(:label_call) { nodes_of_kind(block, :call).find { it.fetch(:fields).fetch(:name) == :label } }

          it { expect(region_declarations(block_scope, :body)).to match([region_of(label_call, :String)]) }
          it { expect(moves_of(block).map(&:last)).to eq([[]]) }
        end
      end

      context "with a string read only in the body of an if" do
        let(:source) { <<~RUBY }
          #{string_prelude}class Integer
            def to_s = "1"
          end
          if flag
            text = "a \#{"a".size}"
            text.size
          end
        RUBY

        it { expect(restores_stack_position?(if_node, :statements)).to be(true) }
      end

      context "with a string that outlives the body of an if where another string ends" do
        let(:source) { <<~RUBY }
          #{string_prelude}class Integer
            def to_s = "1"
          end
          text = nil
          if flag
            text = "a \#{"a".size}"
            other = "b \#{"b".size}"
            other.size
          end
          text
          nil
        RUBY

        it { expect(restores_stack_position?(if_node, :statements)).to be(false) }
      end

      context "with a string that a call in the body of an if returns" do
        let(:source) { <<~RUBY }
          #{string_prelude}if flag
            text = label("a")
            text.size
          end
        RUBY

        it { expect(restores_stack_position?(if_node, :statements)).to be(true) }
      end

      context "with a call in the body of an if that stores a string in an object that outlives the body" do
        let(:source) { <<~RUBY }
          #{string_prelude}class Integer
            def to_s = "1"
          end
          label = Label.new
          if flag
            label.rename("a")
            text = "b \#{"b".size}"
            text.size
          end
          label.name
          nil
        RUBY

        it { expect(restores_stack_position?(if_node, :statements)).to be(false) }
      end

      context "with a call in the body of an if that receives the objects of a recursion" do
        let(:source) { <<~RUBY }
          #{string_prelude}class Label
            attr_accessor :child
          end
          def build(again)
            label = Label.new
            label.child = build(false) if again
            label
          end
          if flag
            built = build(true)
            built.name
            nil
          end
        RUBY

        let(:program_if) { nodes_of_kind(tree, :if).last }

        it { expect(restores_stack_position?(program_if, :statements)).to be(true) }
      end

      context "with a string read only in the body of a method" do
        let(:source) { <<~RUBY }
          #{string_prelude}def measure(name)
            text = "a \#{name}"
            text.size
          end
          measure("a")
        RUBY

        let(:measure) { method_definitions.find { it.fetch(:fields).fetch(:name) == :measure } }
        let(:measure_scope) { children(measure, :body).fetch(0) }

        it { expect(restores_stack_position?(measure_scope, :body)).to be(false) }
      end

      context "with a string that the program keeps until it ends" do
        let(:source) { <<~RUBY }
          #{string_prelude}class Integer
            def to_s = "1"
          end
          $name = "a \#{"a".size}"
          nil
        RUBY

        it { expect(restores_stack_position?(tree, :programs)).to be(false) }
      end

      context "with a string that an exception takes out of the body of an if" do
        let(:source) { <<~RUBY }
          #{string_prelude}class Exception
            def initialize(message = nil)
              @message = message
            end
          end
          class StandardError < Exception
          end
          def fail_with(name)
            if flag?
              Primitive.raise_exception(StandardError, "failure \#{name}")
            end
          end
          def flag? = true
          begin
            fail_with("a")
          rescue StandardError
            nil
          end
        RUBY

        it { expect(restores_stack_position?(if_node, :statements)).to be(false) }
      end

      context "with a string read only in the program that defines a method that returns a string" do
        let(:source) { <<~RUBY }
          #{string_prelude}text = label("a")
          text.size
        RUBY

        it { expect(restores_stack_position?(program_scope, :body)).to be(true) }
      end

      context "with the objects that a loop in the body of an if packs" do
        let(:source) { <<~RUBY }
          #{string_prelude}class Integer
            def to_s = "1"
          end
          class NilClass
            def link = nil
          end
          class Node
            attr_reader :link
            def initialize(link)
              @link = link
            end
          end
          if flag
            head = nil
            while flag
              text = "a \#{"a".size}"
              text.size
              head = Node.new(head)
            end
            head.link
            nil
          end
        RUBY

        let(:loop_node) { nodes_of_kind(tree, :while).fetch(0) }

        it { expect(restores_stack_position?(if_node, :statements)).to be(true) }
        it { expect(restores_stack_position?(loop_node, :statements)).to be(false) }
      end

      context "with a string that a loop in the body of an if packs" do
        let(:source) { <<~RUBY }
          #{string_prelude}class Integer
            def to_s = "1"
          end
          class NilClass
            def size = 0
          end
          last = nil
          while flag
            previous = last
            if flag
              last = "a \#{"a".size}"
            end
            previous.size
          end
        RUBY

        let(:loop_node) { nodes_of_kind(tree, :while).fetch(0) }

        it { expect(restores_stack_position?(loop_node, :statements)).to be(false) }
        it { expect(restores_stack_position?(if_node, :statements)).to be(false) }
      end

      context "with a string read only in one run of the body of a loop" do
        let(:source) { <<~RUBY }
          #{string_prelude}class Integer
            def to_s = "1"
          end
          while flag
            text = "a \#{"a".size}"
            text.size
          end
        RUBY

        let(:loop_node) { nodes_of_kind(tree, :while).fetch(0) }

        it { expect(restores_stack_position?(loop_node, :statements)).to be(true) }
      end

      context "with a string read only in the body of a lambda in the body of an if" do
        let(:source) { <<~RUBY }
          #{string_prelude}class Proc
            def call(...) = Primitive.proc_call(...)
          end
          if flag
            measure = ->(name) { "a \#{name}".size }
            measure.call("a")
          end
        RUBY

        let(:lambda_scope) { children(nodes_of_kind(tree, :lambda).fetch(0), :body).fetch(0) }

        it { expect(restores_stack_position?(lambda_scope, :body)).to be(false) }
        it { expect(restores_stack_position?(if_node, :statements)).to be(false) }
      end

      context "with strings that a loop makes" do
        let(:loop_prelude) { <<~RUBY }
          #{string_prelude}class NilClass
            def size = 0
          end
        RUBY
        let(:loops) { nodes_of_kind(tree, :while) }
        let(:loop_node) { loops.last }
        let(:string_region) { program_strings.fetch(0).fetch(:fields).fetch(:region) }

        context "with a string that every run makes from the string of the run before" do
          let(:source) { <<~RUBY }
            #{loop_prelude}s = "a"
            while flag
              s = "\#{s}x"
            end
            s.size
          RUBY

          it { expect(region_ids(program_scope, :body)).to eq([string_region]) }
          it { expect(moves_of(loop_node)).to eq([[string_region, [variable_id(program_scope, :s)]]]) }
          it { expect(loop_node.fetch(:fields).fetch(:received_region)).to be_nil }
        end

        context "with a string that a called method makes" do
          let(:source) { <<~RUBY }
            #{loop_prelude}s = "a"
            while flag
              s = label(s)
            end
            s.size
          RUBY

          let(:label_call) { program_calls.find { it.fetch(:fields).fetch(:name) == :label } }
          let(:regions) { children(label_call, :region_arguments).map { it.fetch(:fields).fetch(:region) } }
          let(:variable) { variable_id(program_scope, :s) }

          it { expect(holders_of(label_call)).to eq([[variable]]) }
          it { expect(moves_of(loop_node)).to eq(regions.map { [it, [variable]] }) }
        end

        context "with a string that a loop in the body of a loop makes" do
          let(:source) { <<~RUBY }
            #{loop_prelude}s = "a"
            while flag
              while flag
                s = "\#{s}x"
              end
            end
            s.size
          RUBY

          let(:expected_moves) { [[string_region, [variable_id(program_scope, :s)]]] }

          it { expect(loops.map { moves_of(it) }).to eq([expected_moves, expected_moves]) }
        end

        context "with a string that a loop in the body of a loop makes for one run of the outer loop" do
          let(:source) { <<~RUBY }
            #{loop_prelude}while flag
              s = "a"
              while flag
                s = "\#{s}x"
              end
              s.size
            end
          RUBY

          it { expect(moves_of(loops.fetch(0))).to be_empty }
          it { expect(moves_of(loop_node)).to eq([[string_region, [variable_id(program_scope, :s)]]]) }
          it { expect(restores_stack_position?(loops.fetch(0), :statements)).to be(true) }
        end

        context "with a string that a loop of a method stores in its receiver" do
          let(:source) { <<~RUBY }
            #{loop_prelude}class Label
              def rename_all(flag)
                while flag
                  rename("a")
                end
                nil
              end
            end
            label = Label.new
            label.rename_all(flag)
            label.name.size
          RUBY

          let(:rename_all) { method_definitions.find { it.fetch(:fields).fetch(:name) == :rename_all } }
          let(:regions) { region_ids_of_parameters(rename_all) }

          it { expect(moves_of(loop_node)).to eq(regions.map { [it, []] }) }
        end

        context "with a string that the next run reads after the loop makes another" do
          let(:source) { <<~RUBY }
            #{loop_prelude}class Integer
              def to_s = "1"
            end
            current = nil
            while flag
              previous = current
              current = "a \#{"a".size}"
              previous.size
            end
          RUBY

          let(:received_region) { loop_node.fetch(:fields).fetch(:received_region) }

          it { expect(region_ids(loop_node, :statements)).to eq([string_region]) }
          it { expect(moves_of(loop_node).map(&:first)).to eq([received_region, string_region]) }
        end

        context "with loops that assign strings to one variable" do
          let(:loops_prelude) { <<~RUBY }
            #{loop_prelude}class Integer
              def to_s = "1"
            end
            s = "a"
            $text = s
          RUBY
          let(:received_region) { loop_node.fetch(:fields).fetch(:received_region) }
          let(:created_region) { region_ids(loop_node, :statements).fetch(0) }

          context "with a condition of the outer loop that writes the variable before the next read" do
            let(:source) { <<~RUBY }
              #{loops_prelude}until (s = "b \#{"b".size}"; flag)
                while flag
                  s = "c \#{"c".size}"
                end
              end
              s.size
            RUBY

            let(:stale_variables) { [[received_region, []], [created_region, [variable_id(program_scope, :s)]]] }

            it { expect(stale_variables_of(loop_node)).to eq(stale_variables) }
          end

          context "with a read after the inner loop" do
            let(:source) { <<~RUBY }
              #{loops_prelude}until (s = "b \#{"b".size}"; flag)
                while flag
                  s = "c \#{"c".size}"
                end
                s.size
              end
              s.size
            RUBY

            it { expect(stale_variables_of(loop_node)).to eq([[received_region, []], [created_region, []]]) }
          end

          context "without a read after the outer loop" do
            let(:source) { <<~RUBY }
              #{loops_prelude}until (s = "b \#{"b".size}"; flag)
                while flag
                  s = "c \#{"c".size}"
                end
              end
            RUBY

            it { expect(stale_variables_of(loop_node)).to eq([[received_region, []], [created_region, []]]) }
          end
        end

        context "with a string that retry makes again" do
          let(:source) { <<~RUBY }
            #{loop_prelude}class Exception
              def initialize(message = nil)
                @message = message
              end
            end
            class StandardError < Exception
            end
            s = "a"
            begin
              s = label(s)
              Primitive.raise_exception(StandardError) if flag
            rescue StandardError
              retry
            end
            s.size
          RUBY

          let(:begin_node) { nodes_of_kind(tree, :begin).fetch(0) }

          let(:label_call) { program_calls.find { it.fetch(:fields).fetch(:name) == :label } }
          let(:regions) { children(label_call, :region_arguments).map { it.fetch(:fields).fetch(:region) } }

          it { expect(moves_of(begin_node)).to eq(regions.map { [it, [variable_id(program_scope, :s)]] }) }
        end
      end
    end

    context "with interpolated strings and exceptions" do
      let(:error_prelude) { <<~RUBY }
        #{prelude}class String
          def size = 1
        end
        class NilClass
          def size = 0
        end
        class Exception
          def initialize(message = nil)
            @message = message
          end
          def message = @message
        end
        class StandardError < Exception
        end
        class SensorError < StandardError
          def detail=(detail)
            @detail = detail
          end
          def detail = @detail
        end
        class OtherError < StandardError
        end
        class Label
          def initialize = nil
          def name = @name
          def rename_and_fail(name)
            @name = "label \#{name}"
            Primitive.raise_exception(SensorError)
          end
        end
        def label(name) = "label \#{name}"
        def check = Primitive.raise_exception(OtherError)
        flag = true
      RUBY
      let(:method_definitions) { nodes_of_kind(tree, :method_definition) }
      let(:read) { method_definitions.find { it.fetch(:fields).fetch(:name) == :read } }
      let(:read_scope) { children(read, :body).fetch(0) }
      let(:read_strings) { nodes_of_kind(read, :interpolated_string) }
      let(:string_region) { read_strings.last.fetch(:fields).fetch(:region) }
      let(:begin_node) { nodes_of_kind(tree, :begin).fetch(0) }
      let(:clause) { children(begin_node, :rescue_clauses).fetch(0) }
      let(:if_node) { nodes_of_kind(tree, :if).fetch(0) }

      context "with a string that a begin stores in an exception raised after it" do
        let(:source) { <<~RUBY }
          #{error_prelude}def read(name)
            error = SensorError.new
            begin
              error.detail = "detail \#{name}"
              check
            rescue OtherError
              nil
            end
            Primitive.raise_exception(error)
          end
          begin
            read("a")
          rescue SensorError => e
            e.detail.size
          end
        RUBY

        it { expect(keeps_exception_region?(begin_node, :statements)).to be(true) }
        it { expect(keeps_exception_region?(begin_node, :rescue_clauses)).to be(false) }
        it { expect(keeps_exception_region?(read_scope, :body)).to be(false) }
      end

      context "with a string that a rescue clause stores in an exception raised after it" do
        let(:source) { <<~RUBY }
          #{error_prelude}def read(name)
            error = SensorError.new
            begin
              check
            rescue OtherError
              error.detail = "detail \#{name}"
            end
            Primitive.raise_exception(error)
          end
          begin
            read("a")
          rescue SensorError => e
            e.detail.size
          end
        RUBY

        it { expect(keeps_exception_region?(clause, :statements)).to be(true) }
        it { expect(keeps_exception_region?(begin_node, :rescue_clauses)).to be(true) }
        it { expect(keeps_exception_region?(begin_node, :statements)).to be(false) }
      end

      context "with the body of an if that stores a string in an exception and makes another exception" do
        let(:source) { <<~RUBY }
          #{error_prelude}def read(name, flag)
            error = SensorError.new
            if flag
              error.detail = "detail \#{name}"
              Primitive.raise_exception(SensorError, "other \#{name}") if flag
            end
            Primitive.raise_exception(error)
          end
          begin
            read("a", flag)
          rescue SensorError => e
            e.detail.size
          end
        RUBY

        it { expect(keeps_exception_region?(if_node, :statements)).to be(true) }
      end

      context "with a call that returns a string for an exception" do
        let(:source) { <<~RUBY }
          #{error_prelude}def read(name, flag)
            message = nil
            if flag
              message = label(name)
            end
            Primitive.raise_exception(SensorError, message)
          end
          begin
            read("a", flag)
          rescue SensorError => e
            e.message.size
          end
        RUBY

        it { expect(keeps_exception_region?(if_node, :statements)).to be(true) }
      end

      context "with an exception whose string ends in the body of an if" do
        let(:source) { <<~RUBY }
          #{error_prelude}def read(name, flag)
            if flag
              Primitive.raise_exception(SensorError, "detail \#{name}")
            end
          end
          begin
            read("a", flag)
          rescue SensorError => e
            e.message.size
          end
        RUBY

        it { expect(keeps_exception_region?(if_node, :statements)).to be(false) }
      end

      context "with a string that every run of a loop makes longer for an exception" do
        let(:source) { <<~RUBY }
          #{error_prelude}def read(message, flag)
            while flag
              message = "\#{message}x"
            end
            Primitive.raise_exception(SensorError, message)
          end
          begin
            read("a", flag)
          rescue SensorError => e
            e.message.size
          end
        RUBY

        let(:loop_node) { nodes_of_kind(read, :while).fetch(0) }

        it { expect(moves_of(loop_node)).to eq([[string_region, [variable_id(read_scope, :message)]]]) }
        it { expect(keeps_exception_region?(loop_node, :statements)).to be(true) }
      end

      context "with a string that every run of a loop stores in an exception" do
        let(:source) { <<~RUBY }
          #{error_prelude}def read(name, flag)
            error = SensorError.new
            while flag
              error.detail = "detail \#{name}"
            end
            Primitive.raise_exception(error)
          end
          begin
            read("a", flag)
          rescue SensorError => e
            e.detail.size
          end
        RUBY

        let(:loop_node) { nodes_of_kind(read, :while).fetch(0) }

        it { expect(region_declarations(read_scope, :body)).to include(received_exception_region_of(loop_node)) }
        it { expect(moves_of(loop_node).map(&:first)).to include(string_region) }
        it { expect(keeps_exception_region?(loop_node, :statements)).to be(true) }
      end

      context "with a string of an exception that ends in one run of a loop" do
        let(:source) { <<~RUBY }
          #{error_prelude}def read(name, flag)
            while flag
              Primitive.raise_exception(SensorError, "detail \#{name}") if flag
            end
          end
          begin
            read("a", flag)
          rescue SensorError => e
            e.message.size
          end
        RUBY

        let(:loop_node) { nodes_of_kind(read, :while).fetch(0) }

        it { expect(moves_of(loop_node)).to be_empty }
        it { expect(keeps_exception_region?(loop_node, :statements)).to be(false) }
      end

      context "with a string that an exception leaves in the body of an if" do
        let(:source) { <<~RUBY }
          #{error_prelude}class Integer
            def to_s = "1"
          end
          begin
            if flag
              text = "a \#{"a".size}"
              text.size
              check
            end
          rescue OtherError
            nil
          end
        RUBY

        it { expect(restores_stack_position?(begin_node, :statements)).to be(true) }
        it { expect(restores_stack_position?(begin_node, :rescue_clauses)).to be(false) }
      end

      context "with a string read after the begin that makes it" do
        let(:source) { <<~RUBY }
          #{error_prelude}class Integer
            def to_s = "1"
          end
          kept = nil
          begin
            kept = "kept \#{"a".size}"
            if flag
              text = "a \#{"a".size}"
              text.size
              check
            end
          rescue OtherError
            nil
          end
          kept.size
        RUBY

        it { expect(restores_stack_position?(begin_node, :statements)).to be(false) }
      end

      context "with a string that an exception leaves in a begin in the body of a method" do
        let(:source) { <<~RUBY }
          #{error_prelude}def read(name, flag)
            begin
              if flag
                text = "a \#{name}"
                text.size
                check
              end
            rescue OtherError
              nil
            end
          end
          read("a", flag)
        RUBY

        it { expect(restores_stack_position?(begin_node, :statements)).to be(true) }
      end

      context "with a string that an exception leaves before clauses that assign strings to one variable" do
        let(:source) { <<~RUBY }
          #{error_prelude}def read(name, flag)
            begin
              if flag
                text = "a \#{name}"
                text.size
                check
              end
            rescue OtherError
              kept = "b \#{name}"
              kept.size
            ensure
              kept = "c \#{name}"
              kept.size
            end
            nil
          end
          read("a", flag)
        RUBY

        let(:clause_regions) { region_declarations(begin_node, :rescue_clauses) }
        let(:clause_node) { children(begin_node, :rescue_clauses).find { it.fetch(:kind) == :rescue } }
        let(:clause_strings) { nodes_of_kind(clause_node, :interpolated_string) }
        let(:expected_regions) { clause_strings.map { literal_region(it, :String) } }

        it { expect(clause_regions).to match(expected_regions) }
        it { expect(restores_stack_position?(begin_node, :statements)).to be(true) }
      end

      context "with an ensure clause that ends the run of a loop" do
        let(:source) { <<~RUBY }
          #{error_prelude}class Integer
            def to_s = "1"
          end
          while flag
            begin
              if flag
                text = "a \#{"a".size}"
                text.size
                check
              end
            ensure
              next
            end
          end
        RUBY

        it { expect(restores_stack_position?(begin_node, :statements)).to be(true) }
      end

      context "with an ensure clause that ends the run of a loop after a rescue clause raises again" do
        let(:source) { <<~RUBY }
          #{error_prelude}class Integer
            def to_s = "1"
          end
          while flag
            begin
              check
            rescue OtherError
              if flag
                text = "a \#{"a".size}"
                text.size
                Primitive.raise_exception
              end
            ensure
              next
            end
          end
        RUBY

        it { expect(restores_stack_position?(clause, :statements)).to be(true) }
      end

      context "with an ensure clause that ends the run of a loop after an else clause fails" do
        let(:source) { <<~RUBY }
          #{error_prelude}class Integer
            def to_s = "1"
          end
          while flag
            begin
              flag
            rescue OtherError
              nil
            else
              if flag
                text = "a \#{"a".size}"
                text.size
                check
              end
            ensure
              next
            end
          end
        RUBY

        it { expect(restores_stack_position?(begin_node, :else_clause)).to be(true) }
      end

      context "with an ensure clause that lets the exception go on" do
        let(:source) { <<~RUBY }
          #{error_prelude}class Integer
            def to_s = "1"
          end
          begin
            if flag
              text = "a \#{"a".size}"
              text.size
              check
            end
          ensure
            while flag
              break
            end
          end
        RUBY

        it { expect(restores_stack_position?(begin_node, :statements)).to be(false) }
      end

      context "with a string that a method stores in its receiver before it fails" do
        let(:source) { <<~RUBY }
          #{error_prelude}label = Label.new
          begin
            label.rename_and_fail("a")
          rescue SensorError
            nil
          end
          label.name.size
        RUBY

        let(:rename) { method_definitions.find { it.fetch(:fields).fetch(:name) == :rename_and_fail } }
        let(:rename_call) { calls.find { it.fetch(:fields).fetch(:name) == :rename_and_fail } }

        it { expect(moves_of(rename)).to eq([[region_ids_of_parameters(rename).fetch(0), []]]) }
        it { expect(region_declarations(program_scope, :body)).to include(regions_of(rename_call, :String).fetch(0)) }
        it { expect(restores_stack_position?(begin_node, :statements)).to be(false) }
      end

      context "with a string that a method returns to the arguments of raise" do
        let(:source) { <<~RUBY }
          #{error_prelude}def read(name)
            Primitive.raise_exception(SensorError, label(name))
          end
          begin
            read("a")
          rescue SensorError => e
            e.message.size
          end
        RUBY

        let(:label_method) { method_definitions.find { it.fetch(:fields).fetch(:name) == :label } }
        let(:label_call) { calls.find { it.fetch(:fields).fetch(:name) == :label } }
        let(:label_region) { exception_regions_of(label_call, :String).fetch(0) }

        it { expect(moves_of(label_method)).to eq([[region_ids_of_parameters(label_method).fetch(0), []]]) }
        it { expect(region_declarations(read_scope, :body)).to include(label_region) }
      end
    end

    context "with raises that never run" do
      let(:raise_prelude) { <<~RUBY }
        #{prelude}class String
          def size = 1
        end
        class Integer
          def to_s = "1"
        end
        class NilClass
          def size = 0
        end
        class Exception
          def initialize(message = nil)
            @message = message
          end
          def message = @message
        end
        class StandardError < Exception
        end
        class SensorError < StandardError
        end
        class TypeError < StandardError
        end
        class Label
          def initialize = nil
          def name=(name)
            @name = name
          end
          def name = @name
        end
        flag = true
        $label = Label.new
      RUBY
      let(:loop_text) { <<~RUBY }
        while flag
          $label.name.size
          $label.name = "label \#{"a".size}"
        end
      RUBY
      let(:loop_node) { nodes_of_kind(program, :while).fetch(0) }
      let(:string) { nodes_of_kind(loop_node, :interpolated_string).fetch(0) }
      let(:read) { nodes_of_kind(tree, :method_definition).find { it.fetch(:fields).fetch(:name) == :read } }
      let(:read_scope) { children(read, :body).fetch(0) }

      context "with a raise in a method that nothing calls" do
        let(:source) { <<~RUBY }
          #{raise_prelude}def fail_to_read = Primitive.raise_exception(SensorError, "error")
          #{loop_text}
        RUBY

        it { expect(region_declarations(loop_node, :statements)).to include(raised_region_of(string, :String)) }
      end

      context "with a raise after a return" do
        let(:source) { <<~RUBY }
          #{raise_prelude}$error = SensorError.new("error")
          def read
            return nil
            Primitive.raise_exception($error)
          end
          read
          #{loop_text}
        RUBY

        it { expect(region_declarations(loop_node, :statements)).to include(raised_region_of(string, :String)) }
      end

      context "with a call that never runs and whose exception keeps the object of the strings" do
        let(:source) { <<~RUBY }
          #{raise_prelude}class Object
            Primitive.native_def :show, function: :show, returns: nil, parameters: { text: String }
          end
          class TypeError
            def initialize = @label = $label
          end
          def read
            return nil
            show($label.name)
          end
          read
          #{loop_text}
        RUBY

        it { expect(region_declarations(loop_node, :statements)).to include(raised_region_of(string, :String)) }
      end

      context "with a raise that never runs and that takes a string of its method" do
        let(:source) { <<~RUBY }
          #{raise_prelude}def read(name)
            text = "text \#{name.size}"
            text.size
            return nil
            Primitive.raise_exception(SensorError, text)
          end
          read("a")
        RUBY

        let(:string) { nodes_of_kind(read, :interpolated_string).fetch(0) }

        it { expect(region_declarations(read_scope, :body)).to include(raised_region_of(string, :String)) }
      end

      context "with another raise that runs" do
        let(:source) { <<~RUBY }
          #{raise_prelude}def fail_to_read = Primitive.raise_exception(SensorError, "error")
          begin
            Primitive.raise_exception(SensorError, "a")
          rescue SensorError => e
            e.message.size
          end
          #{loop_text}
        RUBY

        it { expect(region_declarations(loop_node, :statements)).to include(raised_region_of(string, :String)) }
      end
    end

    context "with a block that gives an object" do
      let(:text_prelude) { <<~RUBY }
        #{prelude}class Object
          Primitive.builtin_def :lambda, returns: Proc, parameters: {}
          Primitive.builtin_def :proc, returns: Proc, parameters: {}
        end
        class String
          def size = 1
        end
        class Integer
          def to_s = "1"
        end
        class Proc
          def call(...) = Primitive.proc_call(...)
        end
        def pass(n, &block) = block.call(n)
        def keep(n, &block)
          pass(n, &block)
          nil
        end
      RUBY
      let(:block) { nodes_of_kind(tree, :block).fetch(0) }
      let(:block_scope) { children(block, :body).fetch(0) }
      let(:return_variable) { nodes_of_kind(block, :variable_definition).find { it.fetch(:id) == return_id } }
      let(:return_id) { block.fetch(:fields).fetch(:return_variable) }
      let(:last_kind) { children(block_scope, :body).last.fetch(:kind) }

      context "with a call on the way that moves the string of a return" do
        let(:source) { <<~RUBY }
          #{text_prelude}def read(n)
            keep(n) do |x|
              return "return \#{x}" if take(x)
              next "next \#{x}" if take(x)
              "text \#{x}"
            end
            "end"
          end
          read(1).size
        RUBY

        let(:next_node) { nodes_of_kind(block, :next).fetch(0) }
        let(:return_node) { nodes_of_kind(block, :return).fetch(0) }

        it { expect(return_variable.fetch(:fields)).to include(type: :String?) }
        it { expect(last_kind).to eq(:nil) }
        it { expect(children(next_node, :value).last.fetch(:kind)).to eq(:nil) }
        it { expect(children(return_node, :value).last.fetch(:kind)).to eq(:interpolated_string) }
      end

      context "without a call that moves an object" do
        let(:source) { <<~RUBY }
          #{text_prelude}def made(n)
            return "return \#{n}" if take(n)
            "made \#{n}"
          end
          made(1).size
          keep(1) { |x| "text \#{x}" }
        RUBY

        it { expect(return_variable.fetch(:fields)).to include(type: :String) }
        it { expect(last_kind).to eq(:interpolated_string) }
      end

      context "with a call that uses the string" do
        let(:source) { <<~RUBY }
          #{text_prelude}def read(n)
            text = pass(n) do |x|
              return "return \#{x}" if take(x)
              "text \#{x}"
            end
            text.size
            "end"
          end
          read(1).size
        RUBY

        it { expect(return_variable.fetch(:fields)).to include(type: :String) }
        it { expect(last_kind).to eq(:interpolated_string) }
      end

      context "with an object that no move visits" do
        let(:source) { <<~RUBY }
          #{text_prelude}def read(n)
            keep(n) do |x|
              return "return \#{x}" if take(x)
              Rect.new(x, 1)
            end
            "end"
          end
          read(1).size
        RUBY

        it { expect(last_kind).to eq(:call) }
      end

      context "with an object that keeps a string" do
        let(:source) { <<~RUBY }
          #{text_prelude}def read(n)
            keep(n) do |x|
              return "return \#{x}" if take(x)
              Rect.new("text \#{x}", 1)
            end
            "end"
          end
          read(1).size
        RUBY

        it { expect(last_kind).to eq(:nil) }
      end

      context "with a string that may be nil" do
        let(:source) { <<~RUBY }
          #{text_prelude}def read(n)
            keep(n) do |x|
              return "return \#{x}" if take(x)
              take(n) ? "text \#{x}" : nil
            end
            "end"
          end
          read(1).size
        RUBY

        it { expect(last_kind).to eq(:nil) }
      end

      context "with an array of strings" do
        let(:source) { <<~RUBY }
          #{text_prelude}def read(n)
            keep(n) do |x|
              return "return \#{x}" if take(x)
              ["text \#{x}"]
            end
            "end"
          end
          read(1).size
        RUBY

        it { expect(last_kind).to eq(:nil) }
      end

      context "with a range of strings" do
        let(:source) { <<~RUBY }
          #{text_prelude}def read(n)
            keep(n) do |x|
              return "return \#{x}" if take(x)
              ("a \#{x}".."b \#{x}")
            end
            "end"
          end
          read(1).size
        RUBY

        it { expect(last_kind).to eq(:nil) }
      end

      context "with a proc that keeps a string" do
        let(:source) { <<~RUBY }
          #{text_prelude}def read(n)
            keep(n) do |x|
              return "return \#{x}" if take(x)
              text = "text \#{x}"
              proc { text }
            end
            "end"
          end
          read(1).size
        RUBY

        it { expect(last_kind).to eq(:nil) }
      end

      context "with an initialize that moves its own string" do
        let(:source) { <<~RUBY }
          #{text_prelude}class Reader
            def initialize(n)
              @name = "name \#{n}"
              yield n
            end
            def name = @name
          end
          def read(n)
            reader = Reader.new(n) { |x| "text \#{x}" }
            reader.name
          end
          read(1).size
        RUBY

        it { expect(last_kind).to eq(:nil) }
      end

      context "with a block around it that gives the string on" do
        let(:source) { <<~RUBY }
          #{text_prelude}def read(n)
            keep(n) do |x|
              return "return \#{x}" if take(x)
              pass(x) { |y| "text \#{y}" }
            end
            "end"
          end
          read(1).size
        RUBY

        let(:block) { nodes_of_kind(tree, :block).fetch(1) }

        it { expect(last_kind).to eq(:nil) }
      end

      context "with a value that a variable outside the block keeps" do
        let(:source) { <<~RUBY }
          #{text_prelude}def read(n)
            name = "name \#{n}"
            keep(n) do |x|
              return "return \#{x}" if take(x)
              text = "text \#{x}"
              text.size
              name
            end
            name
          end
          read(1).size
        RUBY

        it { expect(last_kind).to eq(:local_variable_read) }
      end

      context "with a string that the block stores in a variable outside it" do
        let(:source) { <<~RUBY }
          #{text_prelude}def read(n)
            name = "name \#{n}"
            keep(n) do |x|
              return "return \#{x}" if take(x)
              name = "text \#{x}"
            end
            name
          end
          read(1).size
        RUBY

        it { expect(last_kind).to eq(:write) }
      end

      context "with a return at the end of the block" do
        let(:source) { <<~RUBY }
          #{text_prelude}def read(n)
            keep(n) do |x|
              next "next \#{x}" if take(x)
              return "return \#{x}"
            end
            "end"
          end
          read(1).size
        RUBY

        let(:next_node) { nodes_of_kind(block, :next).fetch(0) }

        it { expect(last_kind).to eq(:return) }
        it { expect(children(next_node, :value).last.fetch(:kind)).to eq(:nil) }
      end

      context "with a lambda that ends with a break" do
        let(:source) { <<~RUBY }
          #{text_prelude}def read(n)
            text = "read \#{n}"
            look = lambda do |x|
              break "break \#{x}" if take(x)
              "text \#{x}"
            end
            look.call(n)
            text
          end
          read(1).size
        RUBY

        let(:break_node) { nodes_of_kind(block, :break).fetch(0) }

        it { expect(children(break_node, :value).last.fetch(:kind)).to eq(:nil) }
      end
    end

    context "with a jump that an ensure clause ends" do
      let(:closing_prelude) { <<~RUBY }
        #{prelude}class Exception
          def initialize = nil
        end
        class Proc
          def call(...) = Primitive.proc_call(...)
        end
        class Object
          Primitive.builtin_def :lambda, returns: Proc, parameters: {}
          Primitive.native_def :chosen?, function: :chosen, returns: Bool, parameters: { n: Int }
        end
        def fail = Primitive.raise_exception(Exception)
        def pass(n, &block) = block.call(n)
        def read(n, &block)
          pass(n, &block)
          Rect.new(n, 2)
        ensure
          return Rect.new(n, 3)
        end
      RUBY

      let(:measure) { nodes_of_kind(tree, :method_definition).find { it.fetch(:fields).fetch(:name) == :measure } }
      let(:value) { nodes_of_kind(jump, :call).find { it.fetch(:fields).fetch(:name) == :new } }

      context "with a break from a block" do
        let(:source) { <<~RUBY }
          #{closing_prelude}def measure(n) = read(n) { |x| break Rect.new(x, 1) }
          measure(1).w
        RUBY

        let(:jump) { nodes_of_kind(measure, :break).fetch(0) }

        it { expect(region_declarations(jump, :value)).to match([region_of(value)]) }
      end

      context "with a return from a block" do
        let(:source) { <<~RUBY }
          #{closing_prelude}def measure(n)
            read(n) { |x| return Rect.new(x, 1) }
          end
          measure(1).w
        RUBY

        let(:jump) { nodes_of_kind(measure, :return).fetch(0) }

        it { expect(region_declarations(jump, :value)).to match([region_of(value)]) }
      end

      context "with a return from the method of the clause" do
        let(:source) { <<~RUBY }
          #{closing_prelude}def measure(n)
            return Rect.new(n, 1)
          ensure
            return Rect.new(n, 2)
          end
          measure(1).w
        RUBY

        let(:jump) { nodes_of_kind(measure, :return).fetch(0) }

        it { expect(region_declarations(jump, :value)).to match([region_of(value)]) }
      end

      context "with a next from a lambda" do
        let(:source) { <<~RUBY }
          #{closing_prelude}def measure(n)
            look = lambda do |x|
              next Rect.new(x, 1)
            ensure
              next Rect.new(x, 2)
            end
            look.call(n)
          end
          measure(1).w
        RUBY

        let(:jump) { nodes_of_kind(measure, :next).fetch(0) }

        it { expect(region_declarations(jump, :value)).to match([region_of(value)]) }
      end

      context "with a return from a rescue clause" do
        let(:source) { <<~RUBY }
          #{closing_prelude}def measure(n)
            fail
            Rect.new(n, 3)
          rescue Exception
            return Rect.new(n, 1)
          ensure
            return Rect.new(n, 2)
          end
          measure(1).w
        RUBY

        let(:jump) { nodes_of_kind(nodes_of_kind(measure, :rescue).fetch(0), :return).fetch(0) }

        it { expect(region_declarations(jump, :value)).to match([region_of(value)]) }
      end

      context "with a clause that always raises" do
        let(:source) { <<~RUBY }
          #{closing_prelude}def measure(n)
            return Rect.new(n, 2) if chosen?(n)
            begin
              return Rect.new(n, 1)
            ensure
              fail
            end
          end
          measure(1).w
        RUBY

        let(:jump) { nodes_of_kind(nodes_of_kind(measure, :begin).fetch(0), :return).fetch(0) }

        it { expect(region_declarations(jump, :value)).to match([region_of(value)]) }
      end

      context "with a clause around it that goes on to the next statement" do
        let(:source) { <<~RUBY }
          #{closing_prelude}def measure(n)
            begin
              return Rect.new(n, 1)
            ensure
              Rect.new(n, 3).wide?
            end
          ensure
            return Rect.new(n, 2)
          end
          measure(1).w
        RUBY

        let(:jump) { nodes_of_kind(measure, :return).fetch(0) }

        it { expect(region_declarations(jump, :value)).to match([region_of(value)]) }
      end

      context "with a break from a lambda in a method that calls itself" do
        let(:source) { <<~RUBY }
          #{closing_prelude}def measure(n)
            look = lambda do |x|
              break Rect.new(x, 1)
            ensure
              break Rect.new(x, 2)
            end
            measure(n) if chosen?(n)
            look.call(n).w
          end
          measure(1)
        RUBY

        let(:jump) { nodes_of_kind(measure, :break).fetch(0) }

        it { expect(region_declarations(jump, :value)).to match([region_of(value)]) }
      end

      context "with a break from a loop in a method that a method that calls itself calls" do
        let(:source) { <<~RUBY }
          #{closing_prelude}def measure(n)
            rect = while true
              begin
                break Rect.new(n, 1)
              ensure
                break Rect.new(n, 2)
              end
            end
            rect.w
          end
          def walk(n)
            walk(n) if chosen?(n)
            measure(n)
          end
          walk(1)
        RUBY

        let(:jump) { nodes_of_kind(measure, :break).fetch(0) }

        it { expect(region_declarations(jump, :value)).to match([region_of(value)]) }
      end

      context "with a return of the exception that a rescue clause takes" do
        let(:source) { <<~RUBY }
          #{closing_prelude}def measure
            fail
            Exception.new
          rescue Exception => e
            return e
          ensure
            return Exception.new
          end
          measure
        RUBY

        it { expect { subject }.not_to raise_error }
      end

      context "with a clause that ends it only in one branch" do
        let(:source) { <<~RUBY }
          #{closing_prelude}def measure(n)
            return Rect.new(n, 1)
          ensure
            return Rect.new(n, 2) if chosen?(n)
          end
          measure(1).w
        RUBY

        let(:jump) { nodes_of_kind(measure, :return).fetch(0) }

        it { expect(region_ids_of_parameters(measure)).to include(*passed_regions(value)) }
      end

      context "with a call of the block that no clause is around" do
        let(:source) { <<~RUBY }
          #{closing_prelude}def read_twice(n, &block)
            read(n, &block)
            block.call(n)
          end
          def measure(n) = read_twice(n) { |x| break Rect.new(x, 1) }
          measure(1).w
        RUBY

        let(:block) { nodes_of_kind(measure, :block).fetch(0) }
        let(:jump) { nodes_of_kind(measure, :break).fetch(0) }

        it { expect(region_ids_of_parameters(block)).to match(passed_regions(value)) }
      end

      context "with a method that calls itself" do
        let(:source) { <<~RUBY }
          #{closing_prelude}def measure(n)
            return measure(n) if chosen?(n)
            return Rect.new(n, 1)
          ensure
            return Rect.new(n, 2)
          end
          measure(1).w
        RUBY

        let(:jump) { nodes_of_kind(measure, :return).fetch(1) }

        it { expect(region_ids_of_parameters(measure)).to include(*passed_regions(value)) }
      end

      context "with a method that calls itself between the block and the clause" do
        let(:source) { <<~RUBY }
          #{closing_prelude}def walk(n, &block)
            walk(n, &block) if chosen?(n)
            block.call(n)
          end
          def measure(n)
            walk(n) { |x| return Rect.new(x, 1) }
          ensure
            return Rect.new(n, 2)
          end
          measure(1).w
        RUBY

        let(:block) { nodes_of_kind(measure, :block).fetch(0) }
        let(:jump) { nodes_of_kind(measure, :return).fetch(0) }

        it { expect(region_ids_of_parameters(block)).to match(passed_regions(value)) }
      end
    end

    context "with a call that CreateCppSource reports as an error" do
      let(:source) { <<~RUBY }
        #{prelude}class Exception
          def initialize(message) = @message = message
        end
        class NoMethodError < Exception
        end
        class SensorError < Exception
        end
        class Integer
          def to_s = "1"
        end
        def fail_to_read(n) = Primitive.raise_exception(SensorError, "error \#{n}")
        fail_to_read(1) if Rect.new(1, 2).wide?
        1.unknown
      RUBY

      let(:string) { nodes_of_kind(tree, :interpolated_string).fetch(0) }
      let(:exception_regions) { nodes_of_kind(tree, :exception_region) }

      it { expect(exception_regions).to include(created_exception_region_of(string, :String)) }
    end
  end
end
