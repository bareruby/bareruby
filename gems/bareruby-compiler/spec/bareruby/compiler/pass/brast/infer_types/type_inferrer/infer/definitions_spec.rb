# frozen_string_literal: true

require "tmpdir"
require_relative "../../../../../../../support/brast_tree"

# Long examples keep all checks for one input together so the compiler runs once per input.
RSpec.describe BareRuby::Compiler::Pass::BRAST::InferTypes::TypeInferrer do
  include BrastTree

  describe "#infer" do
    subject(:tree) { bareruby_ast.to_tree }

    around { |example| Dir.mktmpdir { |directory| Dir.chdir(directory) { example.run } } }

    before { File.write("main.rb", source) }
    before { described_class.new(root, definitions).infer }

    let(:created_ast) { BareRuby::Compiler::Pass::ASTIR::CreateBareRubyAST.new("main.rb").run.result }
    let(:bareruby_ast) { BareRuby::Compiler::Pass::BRAST::DesugarBareRubyAST.new(created_ast).run.result }
    let(:root) { bareruby_ast.root }
    let(:definitions) { BareRuby::Compiler::Pass::BRAST::InferTypes::DefinitionCollector.new(root).collect }

    let(:program) { children(tree, :programs).fetch(0) }
    let(:scope) { children(program, :scope).fetch(0) }
    let(:statements) { children(scope, :body) }
    let(:variable_definitions) { children(scope, :variables) }
    let(:self_definition) { variable_definitions.fetch(0) }

    context "with an assignment in the body of a class" do
      let(:source) { <<~RUBY }
        class A
          x = 1
        end
      RUBY

      let(:a_class) { statements.fetch(0) }
      let(:a_class_scope) { children(a_class, :body).fetch(0) }
      let(:x_definition) { children(a_class_scope, :variables).fetch(1) }
      let(:constant_read_node) { children(a_class, :constant_path).fetch(0) }
      let(:variable_definition_node) { children(a_class_scope, :variables).fetch(0) }
      let(:write_node) { children(a_class_scope, :body).fetch(0) }
      let(:local_variable_target_node) { children(write_node, :target).fetch(0) }
      let(:integer_node) { children(write_node, :value).fetch(0) }

      it do # rubocop:disable Metrics/BlockLength
        expect(variable_definitions.size).to eq(1)

        expect(self_definition[:kind]).to eq(:variable_definition)
        expect(self_definition[:line]).to be_nil
        expect(self_definition[:fields].compact.size).to eq(2)
        expect(self_definition[:fields].fetch(:name)).to eq(:self)
        expect(self_definition[:fields].fetch(:type)).to eq(:Object)
        expect(populated_blocks(self_definition)).to be_empty
        expect(statements.size).to eq(1)

        expect(a_class[:kind]).to eq(:class)
        expect(a_class[:line]).to eql(1)
        expect(a_class[:fields].compact.size).to eq(2)
        expect(a_class[:fields].fetch(:type)).to eq(:Int32)
        expect(a_class[:fields].fetch(:ancestors)).to eq(%i[A Object])
        expect(populated_blocks(a_class).keys).to contain_exactly(:constant_path, :body)
        expect(a_class[:blocks][:constant_path][:reachable]).to be_nil
        expect(children(a_class, :constant_path).size).to eq(1)

        expect(constant_read_node[:kind]).to eq(:constant_read)
        expect(constant_read_node[:line]).to eql(1)
        expect(constant_read_node[:fields].compact.size).to eq(2)
        expect(constant_read_node[:fields].fetch(:name)).to eq(:A)
        expect(constant_read_node[:fields].fetch(:qualified)).to be(false)
        expect(populated_blocks(constant_read_node)).to be_empty
        expect(a_class[:blocks][:body][:reachable]).to be_nil
        expect(children(a_class, :body).size).to eq(1)

        expect(a_class_scope[:kind]).to eq(:scope)
        expect(a_class_scope[:line]).to eql(1)
        expect(a_class_scope[:fields].compact).to be_empty
        expect(populated_blocks(a_class_scope).keys).to contain_exactly(:variables, :body)
        expect(a_class_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(a_class_scope, :variables).size).to eq(2)

        expect(variable_definition_node[:kind]).to eq(:variable_definition)
        expect(variable_definition_node[:line]).to be_nil
        expect(variable_definition_node[:fields].compact.size).to eq(2)
        expect(variable_definition_node[:fields].fetch(:name)).to eq(:self)
        expect(variable_definition_node[:fields].fetch(:type)).to eq(:"#<Class:A>")
        expect(populated_blocks(variable_definition_node)).to be_empty

        expect(x_definition[:kind]).to eq(:variable_definition)
        expect(x_definition[:line]).to be_nil
        expect(x_definition[:fields].compact.size).to eq(2)
        expect(x_definition[:fields].fetch(:name)).to eq(:x)
        expect(x_definition[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(x_definition)).to be_empty
        expect(a_class_scope[:blocks][:body][:reachable]).to be_nil
        expect(children(a_class_scope, :body).size).to eq(1)

        expect(write_node[:kind]).to eq(:write)
        expect(write_node[:line]).to eql(2)
        expect(write_node[:fields].compact).to be_empty
        expect(populated_blocks(write_node).keys).to contain_exactly(:target, :value)
        expect(write_node[:blocks][:target][:reachable]).to be_nil
        expect(children(write_node, :target).size).to eq(1)

        expect(local_variable_target_node[:kind]).to eq(:local_variable_target)
        expect(local_variable_target_node[:line]).to eql(2)
        expect(local_variable_target_node[:fields].compact.size).to eq(1)
        expect(local_variable_target_node[:fields].fetch(:variable)).to eql(x_definition.fetch(:id))
        expect(populated_blocks(local_variable_target_node)).to be_empty
        expect(write_node[:blocks][:value][:reachable]).to be_nil
        expect(children(write_node, :value).size).to eq(1)

        expect(integer_node[:kind]).to eq(:integer)
        expect(integer_node[:line]).to eql(2)
        expect(integer_node[:fields].compact.size).to eq(1)
        expect(integer_node[:fields].fetch(:value)).to eql(1)
        expect(populated_blocks(integer_node)).to be_empty
      end
    end

    context "with assignments of class, module and singleton class definitions" do
      let(:source) { <<~RUBY }
        class A
        end
        a = class A
          true
          1
        end
        b = module B
          2.5
        end
        c = class << A
          true
        end
        d = class A
        end
      RUBY

      let(:values) { statements.drop(1).map { children(it, :value).fetch(0) } }
      let(:types) { [%i[class Int32], %i[module Float], %i[singleton_class Bool], %i[class nil]] }

      it { expect(values.map { [it[:kind], it[:fields][:type]] }).to eq(types) }
    end

    context "with assignments of definitions whose bodies end with an include or an extend" do
      let(:source) { <<~RUBY }
        module M
        end
        module N
        end
        a = class A
          3
          include M
        end
        b = class A
          3
          extend M
        end
        c = class A
          3
          include M, N
        end
        d = module B
          3
          include M
        end
        e = module B
          3
          extend M
        end
        f = class << A
          3
          include M
        end
        g = class << A
          3
          extend M
        end
      RUBY

      let(:values) { statements.drop(2).map { children(it, :value).fetch(0) } }

      it { expect(values.map { it[:fields][:type] }).to eq(%i[nil nil nil nil nil nil nil]) }
      it { expect(variable_definitions.drop(1).map { it[:fields][:type] }).to eq(%i[nil nil nil nil nil nil nil]) }
    end

    context "with assignments of definitions with an include or an extend before the last statement" do
      let(:source) { <<~RUBY }
        module M
        end
        a = class A
          include M
          3
        end
        b = module B
          extend M
          2.5
        end
      RUBY

      let(:values) { statements.drop(1).map { children(it, :value).fetch(0) } }

      it { expect(values.map { it[:fields][:type] }).to eq(%i[Int32 Float]) }
    end
  end
end
