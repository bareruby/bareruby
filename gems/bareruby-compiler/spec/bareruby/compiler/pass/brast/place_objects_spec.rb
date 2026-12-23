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
  end
end
