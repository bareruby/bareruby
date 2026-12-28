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

    let(:prelude) { "class BasicObject\nend\nclass Object < BasicObject\nend\n" }
    let(:program) { children(tree, :programs).fetch(0) }
    let(:scope) { children(program, :scope).fetch(0) }
    let(:statements) { children(scope, :body) }
    let(:variable_definitions) { children(scope, :variables) }
    let(:self_definition) { variable_definitions.fetch(0) }

    let(:true_kind) { true.to_s.to_sym }
    let(:false_kind) { false.to_s.to_sym }

    context "with an integer literal of the largest 32-bit value" do
      let(:source) { "a = 2_147_483_647\n" }
      let(:a_definition) { variable_definitions.fetch(1) }

      let(:write_node) { statements.fetch(0) }
      let(:local_variable_target_node) { children(write_node, :target).fetch(0) }
      let(:integer_node) { children(write_node, :value).fetch(0) }

      it do # rubocop:disable Metrics/BlockLength
        expect(tree[:kind]).to eq(:root)
        expect(tree[:line]).to be_nil
        expect(tree[:fields].compact).to be_empty
        expect(children(tree, :programs).size).to eq(1)

        expect(program[:kind]).to eq(:program)
        expect(program[:line]).to eql(1)
        expect(program[:fields].compact.size).to eq(1)
        expect(program[:fields].fetch(:path)).to eq("main.rb")
        expect(children(program, :scope).size).to eq(1)

        expect(scope[:kind]).to eq(:scope)
        expect(scope[:line]).to eql(1)
        expect(scope[:fields].compact).to be_empty
        expect(variable_definitions.size).to eq(2)

        expect(self_definition[:kind]).to eq(:variable_definition)
        expect(self_definition[:line]).to be_nil
        expect(self_definition[:fields].compact.size).to eq(2)
        expect(self_definition[:fields].fetch(:name)).to eq(:self)
        expect(self_definition[:fields].fetch(:type)).to eq(:Object)
        expect(populated_blocks(self_definition)).to be_empty

        expect(a_definition[:kind]).to eq(:variable_definition)
        expect(a_definition[:line]).to be_nil
        expect(a_definition[:fields].compact.size).to eq(2)
        expect(a_definition[:fields].fetch(:name)).to eq(:a)
        expect(a_definition[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(a_definition)).to be_empty
        expect(statements.size).to eq(1)

        expect(write_node[:kind]).to eq(:write)
        expect(write_node[:line]).to eql(1)
        expect(write_node[:fields].compact).to be_empty
        expect(populated_blocks(write_node).keys).to contain_exactly(:target, :value)
        expect(write_node[:blocks][:target][:reachable]).to be_nil
        expect(children(write_node, :target).size).to eq(1)

        expect(local_variable_target_node[:kind]).to eq(:local_variable_target)
        expect(local_variable_target_node[:line]).to eql(1)
        expect(local_variable_target_node[:fields].compact.size).to eq(1)
        expect(local_variable_target_node[:fields].fetch(:variable)).to eql(a_definition.fetch(:id))
        expect(populated_blocks(local_variable_target_node)).to be_empty
        expect(write_node[:blocks][:value][:reachable]).to be_nil
        expect(children(write_node, :value).size).to eq(1)

        expect(integer_node[:kind]).to eq(:integer)
        expect(integer_node[:line]).to eql(1)
        expect(integer_node[:fields].compact.size).to eq(1)
        expect(integer_node[:fields].fetch(:value)).to eql(2_147_483_647)
        expect(populated_blocks(integer_node)).to be_empty
      end
    end

    context "with an integer literal of the smallest 32-bit value" do
      let(:source) { "a = -2_147_483_648\n" }
      let(:a_definition) { variable_definitions.fetch(1) }

      let(:write_node) { statements.fetch(0) }
      let(:local_variable_target_node) { children(write_node, :target).fetch(0) }
      let(:integer_node) { children(write_node, :value).fetch(0) }

      it do # rubocop:disable Metrics/BlockLength
        expect(variable_definitions.size).to eq(2)

        expect(self_definition[:kind]).to eq(:variable_definition)
        expect(self_definition[:line]).to be_nil
        expect(self_definition[:fields].compact.size).to eq(2)
        expect(self_definition[:fields].fetch(:name)).to eq(:self)
        expect(self_definition[:fields].fetch(:type)).to eq(:Object)
        expect(populated_blocks(self_definition)).to be_empty

        expect(a_definition[:kind]).to eq(:variable_definition)
        expect(a_definition[:line]).to be_nil
        expect(a_definition[:fields].compact.size).to eq(2)
        expect(a_definition[:fields].fetch(:name)).to eq(:a)
        expect(a_definition[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(a_definition)).to be_empty
        expect(statements.size).to eq(1)

        expect(write_node[:kind]).to eq(:write)
        expect(write_node[:line]).to eql(1)
        expect(write_node[:fields].compact).to be_empty
        expect(populated_blocks(write_node).keys).to contain_exactly(:target, :value)
        expect(write_node[:blocks][:target][:reachable]).to be_nil
        expect(children(write_node, :target).size).to eq(1)

        expect(local_variable_target_node[:kind]).to eq(:local_variable_target)
        expect(local_variable_target_node[:line]).to eql(1)
        expect(local_variable_target_node[:fields].compact.size).to eq(1)
        expect(local_variable_target_node[:fields].fetch(:variable)).to eql(a_definition.fetch(:id))
        expect(populated_blocks(local_variable_target_node)).to be_empty
        expect(write_node[:blocks][:value][:reachable]).to be_nil
        expect(children(write_node, :value).size).to eq(1)

        expect(integer_node[:kind]).to eq(:integer)
        expect(integer_node[:line]).to eql(1)
        expect(integer_node[:fields].compact.size).to eq(1)
        expect(integer_node[:fields].fetch(:value)).to eql(-2_147_483_648)
        expect(populated_blocks(integer_node)).to be_empty
      end
    end

    context "with an integer literal beyond 32 bits" do
      let(:source) { "a = 2_147_483_648\n" }
      let(:a_definition) { variable_definitions.fetch(1) }

      let(:write_node) { statements.fetch(0) }
      let(:local_variable_target_node) { children(write_node, :target).fetch(0) }
      let(:integer_node) { children(write_node, :value).fetch(0) }

      it do # rubocop:disable Metrics/BlockLength
        expect(variable_definitions.size).to eq(2)

        expect(self_definition[:kind]).to eq(:variable_definition)
        expect(self_definition[:line]).to be_nil
        expect(self_definition[:fields].compact.size).to eq(2)
        expect(self_definition[:fields].fetch(:name)).to eq(:self)
        expect(self_definition[:fields].fetch(:type)).to eq(:Object)
        expect(populated_blocks(self_definition)).to be_empty

        expect(a_definition[:kind]).to eq(:variable_definition)
        expect(a_definition[:line]).to be_nil
        expect(a_definition[:fields].compact.size).to eq(2)
        expect(a_definition[:fields].fetch(:name)).to eq(:a)
        expect(a_definition[:fields].fetch(:type)).to eq(:Int64)
        expect(populated_blocks(a_definition)).to be_empty
        expect(statements.size).to eq(1)

        expect(write_node[:kind]).to eq(:write)
        expect(write_node[:line]).to eql(1)
        expect(write_node[:fields].compact).to be_empty
        expect(populated_blocks(write_node).keys).to contain_exactly(:target, :value)
        expect(write_node[:blocks][:target][:reachable]).to be_nil
        expect(children(write_node, :target).size).to eq(1)

        expect(local_variable_target_node[:kind]).to eq(:local_variable_target)
        expect(local_variable_target_node[:line]).to eql(1)
        expect(local_variable_target_node[:fields].compact.size).to eq(1)
        expect(local_variable_target_node[:fields].fetch(:variable)).to eql(a_definition.fetch(:id))
        expect(populated_blocks(local_variable_target_node)).to be_empty
        expect(write_node[:blocks][:value][:reachable]).to be_nil
        expect(children(write_node, :value).size).to eq(1)

        expect(integer_node[:kind]).to eq(:integer)
        expect(integer_node[:line]).to eql(1)
        expect(integer_node[:fields].compact.size).to eq(1)
        expect(integer_node[:fields].fetch(:value)).to eql(2_147_483_648)
        expect(populated_blocks(integer_node)).to be_empty
      end
    end

    context "with a float literal" do
      let(:source) { "a = 1.5\n" }
      let(:a_definition) { variable_definitions.fetch(1) }

      let(:write_node) { statements.fetch(0) }
      let(:local_variable_target_node) { children(write_node, :target).fetch(0) }
      let(:float_node) { children(write_node, :value).fetch(0) }

      it do # rubocop:disable Metrics/BlockLength
        expect(variable_definitions.size).to eq(2)

        expect(self_definition[:kind]).to eq(:variable_definition)
        expect(self_definition[:line]).to be_nil
        expect(self_definition[:fields].compact.size).to eq(2)
        expect(self_definition[:fields].fetch(:name)).to eq(:self)
        expect(self_definition[:fields].fetch(:type)).to eq(:Object)
        expect(populated_blocks(self_definition)).to be_empty

        expect(a_definition[:kind]).to eq(:variable_definition)
        expect(a_definition[:line]).to be_nil
        expect(a_definition[:fields].compact.size).to eq(2)
        expect(a_definition[:fields].fetch(:name)).to eq(:a)
        expect(a_definition[:fields].fetch(:type)).to eq(:Float)
        expect(populated_blocks(a_definition)).to be_empty
        expect(statements.size).to eq(1)

        expect(write_node[:kind]).to eq(:write)
        expect(write_node[:line]).to eql(1)
        expect(write_node[:fields].compact).to be_empty
        expect(populated_blocks(write_node).keys).to contain_exactly(:target, :value)
        expect(write_node[:blocks][:target][:reachable]).to be_nil
        expect(children(write_node, :target).size).to eq(1)

        expect(local_variable_target_node[:kind]).to eq(:local_variable_target)
        expect(local_variable_target_node[:line]).to eql(1)
        expect(local_variable_target_node[:fields].compact.size).to eq(1)
        expect(local_variable_target_node[:fields].fetch(:variable)).to eql(a_definition.fetch(:id))
        expect(populated_blocks(local_variable_target_node)).to be_empty
        expect(write_node[:blocks][:value][:reachable]).to be_nil
        expect(children(write_node, :value).size).to eq(1)

        expect(float_node[:kind]).to eq(:float)
        expect(float_node[:line]).to eql(1)
        expect(float_node[:fields].compact.size).to eq(1)
        expect(float_node[:fields].fetch(:value)).to eq("1.5")
        expect(populated_blocks(float_node)).to be_empty
      end
    end

    context "with true" do
      let(:source) { "a = true\n" }
      let(:a_definition) { variable_definitions.fetch(1) }

      let(:write_node) { statements.fetch(0) }
      let(:local_variable_target_node) { children(write_node, :target).fetch(0) }
      let(:true_kind_node) { children(write_node, :value).fetch(0) }

      it do # rubocop:disable Metrics/BlockLength
        expect(variable_definitions.size).to eq(2)

        expect(self_definition[:kind]).to eq(:variable_definition)
        expect(self_definition[:line]).to be_nil
        expect(self_definition[:fields].compact.size).to eq(2)
        expect(self_definition[:fields].fetch(:name)).to eq(:self)
        expect(self_definition[:fields].fetch(:type)).to eq(:Object)
        expect(populated_blocks(self_definition)).to be_empty

        expect(a_definition[:kind]).to eq(:variable_definition)
        expect(a_definition[:line]).to be_nil
        expect(a_definition[:fields].compact.size).to eq(2)
        expect(a_definition[:fields].fetch(:name)).to eq(:a)
        expect(a_definition[:fields].fetch(:type)).to eq(:Bool)
        expect(populated_blocks(a_definition)).to be_empty
        expect(statements.size).to eq(1)

        expect(write_node[:kind]).to eq(:write)
        expect(write_node[:line]).to eql(1)
        expect(write_node[:fields].compact).to be_empty
        expect(populated_blocks(write_node).keys).to contain_exactly(:target, :value)
        expect(write_node[:blocks][:target][:reachable]).to be_nil
        expect(children(write_node, :target).size).to eq(1)

        expect(local_variable_target_node[:kind]).to eq(:local_variable_target)
        expect(local_variable_target_node[:line]).to eql(1)
        expect(local_variable_target_node[:fields].compact.size).to eq(1)
        expect(local_variable_target_node[:fields].fetch(:variable)).to eql(a_definition.fetch(:id))
        expect(populated_blocks(local_variable_target_node)).to be_empty
        expect(write_node[:blocks][:value][:reachable]).to be_nil
        expect(children(write_node, :value).size).to eq(1)

        expect(true_kind_node[:kind]).to eq(true_kind)
        expect(true_kind_node[:line]).to eql(1)
        expect(true_kind_node[:fields].compact).to be_empty
        expect(populated_blocks(true_kind_node)).to be_empty
      end
    end

    context "with false" do
      let(:source) { "a = false\n" }
      let(:a_definition) { variable_definitions.fetch(1) }

      let(:write_node) { statements.fetch(0) }
      let(:local_variable_target_node) { children(write_node, :target).fetch(0) }
      let(:false_kind_node) { children(write_node, :value).fetch(0) }

      it do # rubocop:disable Metrics/BlockLength
        expect(variable_definitions.size).to eq(2)

        expect(self_definition[:kind]).to eq(:variable_definition)
        expect(self_definition[:line]).to be_nil
        expect(self_definition[:fields].compact.size).to eq(2)
        expect(self_definition[:fields].fetch(:name)).to eq(:self)
        expect(self_definition[:fields].fetch(:type)).to eq(:Object)
        expect(populated_blocks(self_definition)).to be_empty

        expect(a_definition[:kind]).to eq(:variable_definition)
        expect(a_definition[:line]).to be_nil
        expect(a_definition[:fields].compact.size).to eq(2)
        expect(a_definition[:fields].fetch(:name)).to eq(:a)
        expect(a_definition[:fields].fetch(:type)).to eq(:Bool)
        expect(populated_blocks(a_definition)).to be_empty
        expect(statements.size).to eq(1)

        expect(write_node[:kind]).to eq(:write)
        expect(write_node[:line]).to eql(1)
        expect(write_node[:fields].compact).to be_empty
        expect(populated_blocks(write_node).keys).to contain_exactly(:target, :value)
        expect(write_node[:blocks][:target][:reachable]).to be_nil
        expect(children(write_node, :target).size).to eq(1)

        expect(local_variable_target_node[:kind]).to eq(:local_variable_target)
        expect(local_variable_target_node[:line]).to eql(1)
        expect(local_variable_target_node[:fields].compact.size).to eq(1)
        expect(local_variable_target_node[:fields].fetch(:variable)).to eql(a_definition.fetch(:id))
        expect(populated_blocks(local_variable_target_node)).to be_empty
        expect(write_node[:blocks][:value][:reachable]).to be_nil
        expect(children(write_node, :value).size).to eq(1)

        expect(false_kind_node[:kind]).to eq(false_kind)
        expect(false_kind_node[:line]).to eql(1)
        expect(false_kind_node[:fields].compact).to be_empty
        expect(populated_blocks(false_kind_node)).to be_empty
      end
    end

    context "with nil" do
      let(:source) { "a = nil\n" }
      let(:a_definition) { variable_definitions.fetch(1) }

      let(:write_node) { statements.fetch(0) }
      let(:local_variable_target_node) { children(write_node, :target).fetch(0) }
      let(:nil_node) { children(write_node, :value).fetch(0) }

      it do # rubocop:disable Metrics/BlockLength
        expect(variable_definitions.size).to eq(2)

        expect(self_definition[:kind]).to eq(:variable_definition)
        expect(self_definition[:line]).to be_nil
        expect(self_definition[:fields].compact.size).to eq(2)
        expect(self_definition[:fields].fetch(:name)).to eq(:self)
        expect(self_definition[:fields].fetch(:type)).to eq(:Object)
        expect(populated_blocks(self_definition)).to be_empty

        expect(a_definition[:kind]).to eq(:variable_definition)
        expect(a_definition[:line]).to be_nil
        expect(a_definition[:fields].compact.size).to eq(2)
        expect(a_definition[:fields].fetch(:name)).to eq(:a)
        expect(a_definition[:fields].fetch(:type)).to eq(:nil)
        expect(populated_blocks(a_definition)).to be_empty
        expect(statements.size).to eq(1)

        expect(write_node[:kind]).to eq(:write)
        expect(write_node[:line]).to eql(1)
        expect(write_node[:fields].compact).to be_empty
        expect(populated_blocks(write_node).keys).to contain_exactly(:target, :value)
        expect(write_node[:blocks][:target][:reachable]).to be_nil
        expect(children(write_node, :target).size).to eq(1)

        expect(local_variable_target_node[:kind]).to eq(:local_variable_target)
        expect(local_variable_target_node[:line]).to eql(1)
        expect(local_variable_target_node[:fields].compact.size).to eq(1)
        expect(local_variable_target_node[:fields].fetch(:variable)).to eql(a_definition.fetch(:id))
        expect(populated_blocks(local_variable_target_node)).to be_empty
        expect(write_node[:blocks][:value][:reachable]).to be_nil
        expect(children(write_node, :value).size).to eq(1)

        expect(nil_node[:kind]).to eq(:nil)
        expect(nil_node[:line]).to eql(1)
        expect(nil_node[:fields].compact).to be_empty
        expect(populated_blocks(nil_node)).to be_empty
      end
    end

    context "with string and symbol literals" do
      let(:source) { <<~RUBY }
        a = "x"
        b = ?c
        c = :s
        d = :"q r"
      RUBY

      let(:a_definition) { variable_definitions.fetch(1) }
      let(:b_definition) { variable_definitions.fetch(2) }
      let(:c_definition) { variable_definitions.fetch(3) }
      let(:d_definition) { variable_definitions.fetch(4) }
      let(:write_a) { statements.fetch(0) }
      let(:write_b) { statements.fetch(1) }
      let(:write_c) { statements.fetch(2) }
      let(:write_d) { statements.fetch(3) }
      let(:local_variable_target_node) { children(write_a, :target).fetch(0) }
      let(:string_node) { children(write_a, :value).fetch(0) }
      let(:local_variable_target_node2) { children(write_b, :target).fetch(0) }
      let(:string_node2) { children(write_b, :value).fetch(0) }
      let(:local_variable_target_node3) { children(write_c, :target).fetch(0) }
      let(:symbol_node) { children(write_c, :value).fetch(0) }
      let(:local_variable_target_node4) { children(write_d, :target).fetch(0) }
      let(:symbol_node2) { children(write_d, :value).fetch(0) }

      it do # rubocop:disable Metrics/BlockLength
        expect(variable_definitions.size).to eq(5)

        expect(self_definition[:kind]).to eq(:variable_definition)
        expect(self_definition[:line]).to be_nil
        expect(self_definition[:fields].compact.size).to eq(2)
        expect(self_definition[:fields].fetch(:name)).to eq(:self)
        expect(self_definition[:fields].fetch(:type)).to eq(:Object)
        expect(populated_blocks(self_definition)).to be_empty

        expect(a_definition[:kind]).to eq(:variable_definition)
        expect(a_definition[:line]).to be_nil
        expect(a_definition[:fields].compact.size).to eq(2)
        expect(a_definition[:fields].fetch(:name)).to eq(:a)
        expect(a_definition[:fields].fetch(:type)).to eq(:String)
        expect(populated_blocks(a_definition)).to be_empty

        expect(b_definition[:kind]).to eq(:variable_definition)
        expect(b_definition[:line]).to be_nil
        expect(b_definition[:fields].compact.size).to eq(2)
        expect(b_definition[:fields].fetch(:name)).to eq(:b)
        expect(b_definition[:fields].fetch(:type)).to eq(:String)
        expect(populated_blocks(b_definition)).to be_empty

        expect(c_definition[:kind]).to eq(:variable_definition)
        expect(c_definition[:line]).to be_nil
        expect(c_definition[:fields].compact.size).to eq(2)
        expect(c_definition[:fields].fetch(:name)).to eq(:c)
        expect(c_definition[:fields].fetch(:type)).to eq(:Symbol)
        expect(populated_blocks(c_definition)).to be_empty

        expect(d_definition[:kind]).to eq(:variable_definition)
        expect(d_definition[:line]).to be_nil
        expect(d_definition[:fields].compact.size).to eq(2)
        expect(d_definition[:fields].fetch(:name)).to eq(:d)
        expect(d_definition[:fields].fetch(:type)).to eq(:Symbol)
        expect(populated_blocks(d_definition)).to be_empty
        expect(statements.size).to eq(4)

        expect(write_a[:kind]).to eq(:write)
        expect(write_a[:line]).to eql(1)
        expect(write_a[:fields].compact).to be_empty
        expect(populated_blocks(write_a).keys).to contain_exactly(:target, :value)
        expect(write_a[:blocks][:target][:reachable]).to be_nil
        expect(children(write_a, :target).size).to eq(1)

        expect(local_variable_target_node[:kind]).to eq(:local_variable_target)
        expect(local_variable_target_node[:line]).to eql(1)
        expect(local_variable_target_node[:fields].compact.size).to eq(1)
        expect(local_variable_target_node[:fields].fetch(:variable)).to eql(a_definition.fetch(:id))
        expect(populated_blocks(local_variable_target_node)).to be_empty
        expect(write_a[:blocks][:value][:reachable]).to be_nil
        expect(children(write_a, :value).size).to eq(1)

        expect(string_node[:kind]).to eq(:string)
        expect(string_node[:line]).to eql(1)
        expect(string_node[:fields].compact.size).to eq(1)
        expect(string_node[:fields].fetch(:value)).to eq("x")
        expect(populated_blocks(string_node)).to be_empty

        expect(write_b[:kind]).to eq(:write)
        expect(write_b[:line]).to eql(2)
        expect(write_b[:fields].compact).to be_empty
        expect(populated_blocks(write_b).keys).to contain_exactly(:target, :value)
        expect(write_b[:blocks][:target][:reachable]).to be_nil
        expect(children(write_b, :target).size).to eq(1)

        expect(local_variable_target_node2[:kind]).to eq(:local_variable_target)
        expect(local_variable_target_node2[:line]).to eql(2)
        expect(local_variable_target_node2[:fields].compact.size).to eq(1)
        expect(local_variable_target_node2[:fields].fetch(:variable)).to eql(b_definition.fetch(:id))
        expect(populated_blocks(local_variable_target_node2)).to be_empty
        expect(write_b[:blocks][:value][:reachable]).to be_nil
        expect(children(write_b, :value).size).to eq(1)

        expect(string_node2[:kind]).to eq(:string)
        expect(string_node2[:line]).to eql(2)
        expect(string_node2[:fields].compact.size).to eq(1)
        expect(string_node2[:fields].fetch(:value)).to eq("c")
        expect(populated_blocks(string_node2)).to be_empty

        expect(write_c[:kind]).to eq(:write)
        expect(write_c[:line]).to eql(3)
        expect(write_c[:fields].compact).to be_empty
        expect(populated_blocks(write_c).keys).to contain_exactly(:target, :value)
        expect(write_c[:blocks][:target][:reachable]).to be_nil
        expect(children(write_c, :target).size).to eq(1)

        expect(local_variable_target_node3[:kind]).to eq(:local_variable_target)
        expect(local_variable_target_node3[:line]).to eql(3)
        expect(local_variable_target_node3[:fields].compact.size).to eq(1)
        expect(local_variable_target_node3[:fields].fetch(:variable)).to eql(c_definition.fetch(:id))
        expect(populated_blocks(local_variable_target_node3)).to be_empty
        expect(write_c[:blocks][:value][:reachable]).to be_nil
        expect(children(write_c, :value).size).to eq(1)

        expect(symbol_node[:kind]).to eq(:symbol)
        expect(symbol_node[:line]).to eql(3)
        expect(symbol_node[:fields].compact.size).to eq(1)
        expect(symbol_node[:fields].fetch(:value)).to eq(:s)
        expect(populated_blocks(symbol_node)).to be_empty

        expect(write_d[:kind]).to eq(:write)
        expect(write_d[:line]).to eql(4)
        expect(write_d[:fields].compact).to be_empty
        expect(populated_blocks(write_d).keys).to contain_exactly(:target, :value)
        expect(write_d[:blocks][:target][:reachable]).to be_nil
        expect(children(write_d, :target).size).to eq(1)

        expect(local_variable_target_node4[:kind]).to eq(:local_variable_target)
        expect(local_variable_target_node4[:line]).to eql(4)
        expect(local_variable_target_node4[:fields].compact.size).to eq(1)
        expect(local_variable_target_node4[:fields].fetch(:variable)).to eql(d_definition.fetch(:id))
        expect(populated_blocks(local_variable_target_node4)).to be_empty
        expect(write_d[:blocks][:value][:reachable]).to be_nil
        expect(children(write_d, :value).size).to eq(1)

        expect(symbol_node2[:kind]).to eq(:symbol)
        expect(symbol_node2[:line]).to eql(4)
        expect(symbol_node2[:fields].compact.size).to eq(1)
        expect(symbol_node2[:fields].fetch(:value)).to eq(:"q r")
        expect(populated_blocks(symbol_node2)).to be_empty
      end
    end

    context "with an interpolated string of an integer, a string, values that may be nil and empty statements" do
      let(:source) { <<~'RUBY' }
        class Integer
          def to_s = "i"
        end
        class NilClass
          def to_s = "n"
        end
        x = 1
        s = "t"
        y = (2 if x)
        z = ("u" if x)
        e = "#{x}#{s}#{y}#{z}#{}"
      RUBY

      let(:integer_class) { statements.fetch(0) }
      let(:integer_class_scope) { children(integer_class, :body).fetch(0) }
      let(:integer_to_s) { children(integer_class_scope, :body).fetch(0) }
      let(:integer_to_s_scope) { children(integer_to_s, :body).fetch(0) }
      let(:return_value) { children(integer_to_s_scope, :variables).fetch(1) }
      let(:nil_class) { statements.fetch(1) }
      let(:nil_class_scope) { children(nil_class, :body).fetch(0) }
      let(:nil_to_s) { children(nil_class_scope, :body).fetch(0) }
      let(:nil_to_s_scope) { children(nil_to_s, :body).fetch(0) }
      let(:return_value2) { children(nil_to_s_scope, :variables).fetch(1) }
      let(:x_definition) { variable_definitions.fetch(1) }
      let(:s_definition) { variable_definitions.fetch(2) }
      let(:y_definition) { variable_definitions.fetch(3) }
      let(:z_definition) { variable_definitions.fetch(4) }
      let(:e_definition) { variable_definitions.fetch(5) }
      let(:write_x) { statements.fetch(2) }
      let(:write_s) { statements.fetch(3) }
      let(:write_y) { statements.fetch(4) }
      let(:write_z) { statements.fetch(5) }
      let(:write_e) { statements.fetch(6) }
      let(:interpolated_string_node) { children(write_e, :value).fetch(0) }
      let(:parts) { children(interpolated_string_node, :parts) }
      let(:constant_read_node) { children(integer_class, :constant_path).fetch(0) }
      let(:variable_definition_node) { children(integer_class_scope, :variables).fetch(0) }
      let(:variable_definition_node2) { children(integer_to_s_scope, :variables).fetch(0) }
      let(:string_node) { children(integer_to_s_scope, :body).fetch(0) }
      let(:constant_read_node2) { children(nil_class, :constant_path).fetch(0) }
      let(:variable_definition_node3) { children(nil_class_scope, :variables).fetch(0) }
      let(:variable_definition_node4) { children(nil_to_s_scope, :variables).fetch(0) }
      let(:string_node2) { children(nil_to_s_scope, :body).fetch(0) }
      let(:local_variable_target_node) { children(write_x, :target).fetch(0) }
      let(:integer_node) { children(write_x, :value).fetch(0) }
      let(:local_variable_target_node2) { children(write_s, :target).fetch(0) }
      let(:string_node3) { children(write_s, :value).fetch(0) }
      let(:local_variable_target_node3) { children(write_y, :target).fetch(0) }
      let(:if_node) { children(write_y, :value).fetch(0) }
      let(:local_variable_read_node) { children(if_node, :predicate).fetch(0) }
      let(:integer_node2) { children(if_node, :statements).fetch(0) }
      let(:local_variable_target_node4) { children(write_z, :target).fetch(0) }
      let(:if_node2) { children(write_z, :value).fetch(0) }
      let(:local_variable_read_node2) { children(if_node2, :predicate).fetch(0) }
      let(:string_node4) { children(if_node2, :statements).fetch(0) }
      let(:local_variable_target_node5) { children(write_e, :target).fetch(0) }
      let(:part_node) { parts.fetch(0) }
      let(:local_variable_read_node3) { children(part_node, :body).fetch(0) }
      let(:part_node2) { parts.fetch(1) }
      let(:local_variable_read_node4) { children(part_node2, :body).fetch(0) }
      let(:part_node3) { parts.fetch(2) }
      let(:local_variable_read_node5) { children(part_node3, :body).fetch(0) }
      let(:part_node4) { parts.fetch(3) }
      let(:local_variable_read_node6) { children(part_node4, :body).fetch(0) }
      let(:part_node5) { parts.fetch(4) }

      it do # rubocop:disable Metrics/BlockLength
        expect(variable_definitions.size).to eq(6)

        expect(self_definition[:kind]).to eq(:variable_definition)
        expect(self_definition[:line]).to be_nil
        expect(self_definition[:fields].compact.size).to eq(2)
        expect(self_definition[:fields].fetch(:name)).to eq(:self)
        expect(self_definition[:fields].fetch(:type)).to eq(:Object)
        expect(populated_blocks(self_definition)).to be_empty

        expect(x_definition[:kind]).to eq(:variable_definition)
        expect(x_definition[:line]).to be_nil
        expect(x_definition[:fields].compact.size).to eq(2)
        expect(x_definition[:fields].fetch(:name)).to eq(:x)
        expect(x_definition[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(x_definition)).to be_empty

        expect(s_definition[:kind]).to eq(:variable_definition)
        expect(s_definition[:line]).to be_nil
        expect(s_definition[:fields].compact.size).to eq(2)
        expect(s_definition[:fields].fetch(:name)).to eq(:s)
        expect(s_definition[:fields].fetch(:type)).to eq(:String)
        expect(populated_blocks(s_definition)).to be_empty

        expect(y_definition[:kind]).to eq(:variable_definition)
        expect(y_definition[:line]).to be_nil
        expect(y_definition[:fields].compact.size).to eq(2)
        expect(y_definition[:fields].fetch(:name)).to eq(:y)
        expect(y_definition[:fields].fetch(:type)).to eq(:Int32?)
        expect(populated_blocks(y_definition)).to be_empty

        expect(z_definition[:kind]).to eq(:variable_definition)
        expect(z_definition[:line]).to be_nil
        expect(z_definition[:fields].compact.size).to eq(2)
        expect(z_definition[:fields].fetch(:name)).to eq(:z)
        expect(z_definition[:fields].fetch(:type)).to eq(:String?)
        expect(populated_blocks(z_definition)).to be_empty

        expect(e_definition[:kind]).to eq(:variable_definition)
        expect(e_definition[:line]).to be_nil
        expect(e_definition[:fields].compact.size).to eq(2)
        expect(e_definition[:fields].fetch(:name)).to eq(:e)
        expect(e_definition[:fields].fetch(:type)).to eq(:String)
        expect(populated_blocks(e_definition)).to be_empty
        expect(statements.size).to eq(7)

        expect(integer_class[:kind]).to eq(:class)
        expect(integer_class[:line]).to eql(1)
        expect(integer_class[:fields].compact.size).to eq(1)
        expect(integer_class[:fields].fetch(:ancestors)).to eq(%i[Integer Object])
        expect(populated_blocks(integer_class).keys).to contain_exactly(:constant_path, :body)
        expect(integer_class[:blocks][:constant_path][:reachable]).to be_nil
        expect(children(integer_class, :constant_path).size).to eq(1)

        expect(constant_read_node[:kind]).to eq(:constant_read)
        expect(constant_read_node[:line]).to eql(1)
        expect(constant_read_node[:fields].compact.size).to eq(2)
        expect(constant_read_node[:fields].fetch(:name)).to eq(:Integer)
        expect(constant_read_node[:fields].fetch(:qualified)).to be(false)
        expect(populated_blocks(constant_read_node)).to be_empty
        expect(children(integer_class, :body).size).to eq(1)

        expect(integer_class_scope[:kind]).to eq(:scope)
        expect(integer_class_scope[:line]).to eql(1)
        expect(integer_class_scope[:fields].compact).to be_empty
        expect(populated_blocks(integer_class_scope).keys).to contain_exactly(:variables, :body)
        expect(integer_class_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(integer_class_scope, :variables).size).to eq(1)

        expect(variable_definition_node[:kind]).to eq(:variable_definition)
        expect(variable_definition_node[:line]).to be_nil
        expect(variable_definition_node[:fields].compact.size).to eq(2)
        expect(variable_definition_node[:fields].fetch(:name)).to eq(:self)
        expect(variable_definition_node[:fields].fetch(:type)).to eq(:"#<Class:Integer>")
        expect(populated_blocks(variable_definition_node)).to be_empty
        expect(integer_class_scope[:blocks][:body][:reachable]).to be_nil
        expect(children(integer_class_scope, :body).size).to eq(1)

        expect(integer_to_s[:kind]).to eq(:method_definition)
        expect(integer_to_s[:line]).to eql(2)
        expect(integer_to_s[:fields].compact.size).to eq(4)
        expect(integer_to_s[:fields].fetch(:name)).to eq(:to_s)
        expect(integer_to_s[:fields].fetch(:kind)).to eq(:def)
        expect(integer_to_s[:fields].fetch(:forwarding)).to be(false)
        expect(integer_to_s[:fields].fetch(:return_variable)).to eql(return_value.fetch(:id))
        expect(populated_blocks(integer_to_s).keys).to contain_exactly(:body)
        expect(integer_to_s[:blocks][:body][:reachable]).to be_nil
        expect(children(integer_to_s, :body).size).to eq(1)

        expect(integer_to_s_scope[:kind]).to eq(:scope)
        expect(integer_to_s_scope[:line]).to eql(2)
        expect(integer_to_s_scope[:fields].compact).to be_empty
        expect(populated_blocks(integer_to_s_scope).keys).to contain_exactly(:variables, :body)
        expect(integer_to_s_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(integer_to_s_scope, :variables).size).to eq(2)

        expect(variable_definition_node2[:kind]).to eq(:variable_definition)
        expect(variable_definition_node2[:line]).to be_nil
        expect(variable_definition_node2[:fields].compact.size).to eq(2)
        expect(variable_definition_node2[:fields].fetch(:name)).to eq(:self)
        expect(variable_definition_node2[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(variable_definition_node2)).to be_empty

        expect(return_value[:kind]).to eq(:variable_definition)
        expect(return_value[:line]).to be_nil
        expect(return_value[:fields].compact.size).to eq(1)
        expect(return_value[:fields].fetch(:type)).to eq(:String)
        expect(populated_blocks(return_value)).to be_empty
        expect(integer_to_s_scope[:blocks][:body][:reachable]).to be_nil
        expect(children(integer_to_s_scope, :body).size).to eq(1)

        expect(string_node[:kind]).to eq(:string)
        expect(string_node[:line]).to eql(2)
        expect(string_node[:fields].compact.size).to eq(1)
        expect(string_node[:fields].fetch(:value)).to eq("i")
        expect(populated_blocks(string_node)).to be_empty

        expect(nil_class[:kind]).to eq(:class)
        expect(nil_class[:line]).to eql(4)
        expect(nil_class[:fields].compact.size).to eq(1)
        expect(nil_class[:fields].fetch(:ancestors)).to eq(%i[NilClass Object])
        expect(populated_blocks(nil_class).keys).to contain_exactly(:constant_path, :body)
        expect(nil_class[:blocks][:constant_path][:reachable]).to be_nil
        expect(children(nil_class, :constant_path).size).to eq(1)

        expect(constant_read_node2[:kind]).to eq(:constant_read)
        expect(constant_read_node2[:line]).to eql(4)
        expect(constant_read_node2[:fields].compact.size).to eq(2)
        expect(constant_read_node2[:fields].fetch(:name)).to eq(:NilClass)
        expect(constant_read_node2[:fields].fetch(:qualified)).to be(false)
        expect(populated_blocks(constant_read_node2)).to be_empty
        expect(children(nil_class, :body).size).to eq(1)

        expect(nil_class_scope[:kind]).to eq(:scope)
        expect(nil_class_scope[:line]).to eql(4)
        expect(nil_class_scope[:fields].compact).to be_empty
        expect(populated_blocks(nil_class_scope).keys).to contain_exactly(:variables, :body)
        expect(nil_class_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(nil_class_scope, :variables).size).to eq(1)

        expect(variable_definition_node3[:kind]).to eq(:variable_definition)
        expect(variable_definition_node3[:line]).to be_nil
        expect(variable_definition_node3[:fields].compact.size).to eq(2)
        expect(variable_definition_node3[:fields].fetch(:name)).to eq(:self)
        expect(variable_definition_node3[:fields].fetch(:type)).to eq(:"#<Class:NilClass>")
        expect(populated_blocks(variable_definition_node3)).to be_empty
        expect(nil_class_scope[:blocks][:body][:reachable]).to be_nil
        expect(children(nil_class_scope, :body).size).to eq(1)

        expect(nil_to_s[:kind]).to eq(:method_definition)
        expect(nil_to_s[:line]).to eql(5)
        expect(nil_to_s[:fields].compact.size).to eq(4)
        expect(nil_to_s[:fields].fetch(:name)).to eq(:to_s)
        expect(nil_to_s[:fields].fetch(:kind)).to eq(:def)
        expect(nil_to_s[:fields].fetch(:forwarding)).to be(false)
        expect(nil_to_s[:fields].fetch(:return_variable)).to eql(return_value2.fetch(:id))
        expect(populated_blocks(nil_to_s).keys).to contain_exactly(:body)
        expect(nil_to_s[:blocks][:body][:reachable]).to be_nil
        expect(children(nil_to_s, :body).size).to eq(1)

        expect(nil_to_s_scope[:kind]).to eq(:scope)
        expect(nil_to_s_scope[:line]).to eql(5)
        expect(nil_to_s_scope[:fields].compact).to be_empty
        expect(populated_blocks(nil_to_s_scope).keys).to contain_exactly(:variables, :body)
        expect(nil_to_s_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(nil_to_s_scope, :variables).size).to eq(2)

        expect(variable_definition_node4[:kind]).to eq(:variable_definition)
        expect(variable_definition_node4[:line]).to be_nil
        expect(variable_definition_node4[:fields].compact.size).to eq(2)
        expect(variable_definition_node4[:fields].fetch(:name)).to eq(:self)
        expect(variable_definition_node4[:fields].fetch(:type)).to eq(:nil)
        expect(populated_blocks(variable_definition_node4)).to be_empty

        expect(return_value2[:kind]).to eq(:variable_definition)
        expect(return_value2[:line]).to be_nil
        expect(return_value2[:fields].compact.size).to eq(1)
        expect(return_value2[:fields].fetch(:type)).to eq(:String)
        expect(populated_blocks(return_value2)).to be_empty
        expect(nil_to_s_scope[:blocks][:body][:reachable]).to be_nil
        expect(children(nil_to_s_scope, :body).size).to eq(1)

        expect(string_node2[:kind]).to eq(:string)
        expect(string_node2[:line]).to eql(5)
        expect(string_node2[:fields].compact.size).to eq(1)
        expect(string_node2[:fields].fetch(:value)).to eq("n")
        expect(populated_blocks(string_node2)).to be_empty

        expect(write_x[:kind]).to eq(:write)
        expect(write_x[:line]).to eql(7)
        expect(write_x[:fields].compact).to be_empty
        expect(populated_blocks(write_x).keys).to contain_exactly(:target, :value)
        expect(write_x[:blocks][:target][:reachable]).to be_nil
        expect(children(write_x, :target).size).to eq(1)

        expect(local_variable_target_node[:kind]).to eq(:local_variable_target)
        expect(local_variable_target_node[:line]).to eql(7)
        expect(local_variable_target_node[:fields].compact.size).to eq(1)
        expect(local_variable_target_node[:fields].fetch(:variable)).to eql(x_definition.fetch(:id))
        expect(populated_blocks(local_variable_target_node)).to be_empty
        expect(write_x[:blocks][:value][:reachable]).to be_nil
        expect(children(write_x, :value).size).to eq(1)

        expect(integer_node[:kind]).to eq(:integer)
        expect(integer_node[:line]).to eql(7)
        expect(integer_node[:fields].compact.size).to eq(1)
        expect(integer_node[:fields].fetch(:value)).to eql(1)
        expect(populated_blocks(integer_node)).to be_empty

        expect(write_s[:kind]).to eq(:write)
        expect(write_s[:line]).to eql(8)
        expect(write_s[:fields].compact).to be_empty
        expect(populated_blocks(write_s).keys).to contain_exactly(:target, :value)
        expect(write_s[:blocks][:target][:reachable]).to be_nil
        expect(children(write_s, :target).size).to eq(1)

        expect(local_variable_target_node2[:kind]).to eq(:local_variable_target)
        expect(local_variable_target_node2[:line]).to eql(8)
        expect(local_variable_target_node2[:fields].compact.size).to eq(1)
        expect(local_variable_target_node2[:fields].fetch(:variable)).to eql(s_definition.fetch(:id))
        expect(populated_blocks(local_variable_target_node2)).to be_empty
        expect(write_s[:blocks][:value][:reachable]).to be_nil
        expect(children(write_s, :value).size).to eq(1)

        expect(string_node3[:kind]).to eq(:string)
        expect(string_node3[:line]).to eql(8)
        expect(string_node3[:fields].compact.size).to eq(1)
        expect(string_node3[:fields].fetch(:value)).to eq("t")
        expect(populated_blocks(string_node3)).to be_empty

        expect(write_y[:kind]).to eq(:write)
        expect(write_y[:line]).to eql(9)
        expect(write_y[:fields].compact).to be_empty
        expect(populated_blocks(write_y).keys).to contain_exactly(:target, :value)
        expect(write_y[:blocks][:target][:reachable]).to be_nil
        expect(children(write_y, :target).size).to eq(1)

        expect(local_variable_target_node3[:kind]).to eq(:local_variable_target)
        expect(local_variable_target_node3[:line]).to eql(9)
        expect(local_variable_target_node3[:fields].compact.size).to eq(1)
        expect(local_variable_target_node3[:fields].fetch(:variable)).to eql(y_definition.fetch(:id))
        expect(populated_blocks(local_variable_target_node3)).to be_empty
        expect(write_y[:blocks][:value][:reachable]).to be_nil
        expect(children(write_y, :value).size).to eq(1)

        expect(if_node[:kind]).to eq(:if)
        expect(if_node[:line]).to eql(9)
        expect(if_node[:fields].compact.size).to eq(1)
        expect(if_node[:fields].fetch(:type)).to eq(:Int32?)
        expect(populated_blocks(if_node).keys).to contain_exactly(:predicate, :statements, :subsequent)
        expect(if_node[:blocks][:predicate][:reachable]).to be_nil
        expect(children(if_node, :predicate).size).to eq(1)

        expect(local_variable_read_node[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node[:line]).to eql(9)
        expect(local_variable_read_node[:fields].compact.size).to eq(2)
        expect(local_variable_read_node[:fields].fetch(:variable)).to eql(x_definition.fetch(:id))
        expect(local_variable_read_node[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(local_variable_read_node)).to be_empty
        expect(if_node[:blocks][:statements][:reachable]).to be(true)
        expect(children(if_node, :statements).size).to eq(1)

        expect(integer_node2[:kind]).to eq(:integer)
        expect(integer_node2[:line]).to eql(9)
        expect(integer_node2[:fields].compact.size).to eq(1)
        expect(integer_node2[:fields].fetch(:value)).to eql(2)
        expect(populated_blocks(integer_node2)).to be_empty
        expect(if_node[:blocks][:subsequent][:reachable]).to be(false)
        expect(children(if_node, :subsequent).size).to eq(0)

        expect(write_z[:kind]).to eq(:write)
        expect(write_z[:line]).to eql(10)
        expect(write_z[:fields].compact).to be_empty
        expect(populated_blocks(write_z).keys).to contain_exactly(:target, :value)
        expect(write_z[:blocks][:target][:reachable]).to be_nil
        expect(children(write_z, :target).size).to eq(1)

        expect(local_variable_target_node4[:kind]).to eq(:local_variable_target)
        expect(local_variable_target_node4[:line]).to eql(10)
        expect(local_variable_target_node4[:fields].compact.size).to eq(1)
        expect(local_variable_target_node4[:fields].fetch(:variable)).to eql(z_definition.fetch(:id))
        expect(populated_blocks(local_variable_target_node4)).to be_empty
        expect(write_z[:blocks][:value][:reachable]).to be_nil
        expect(children(write_z, :value).size).to eq(1)

        expect(if_node2[:kind]).to eq(:if)
        expect(if_node2[:line]).to eql(10)
        expect(if_node2[:fields].compact.size).to eq(1)
        expect(if_node2[:fields].fetch(:type)).to eq(:String?)
        expect(populated_blocks(if_node2).keys).to contain_exactly(:predicate, :statements, :subsequent)
        expect(if_node2[:blocks][:predicate][:reachable]).to be_nil
        expect(children(if_node2, :predicate).size).to eq(1)

        expect(local_variable_read_node2[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node2[:line]).to eql(10)
        expect(local_variable_read_node2[:fields].compact.size).to eq(2)
        expect(local_variable_read_node2[:fields].fetch(:variable)).to eql(x_definition.fetch(:id))
        expect(local_variable_read_node2[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(local_variable_read_node2)).to be_empty
        expect(if_node2[:blocks][:statements][:reachable]).to be(true)
        expect(children(if_node2, :statements).size).to eq(1)

        expect(string_node4[:kind]).to eq(:string)
        expect(string_node4[:line]).to eql(10)
        expect(string_node4[:fields].compact.size).to eq(1)
        expect(string_node4[:fields].fetch(:value)).to eq("u")
        expect(populated_blocks(string_node4)).to be_empty
        expect(if_node2[:blocks][:subsequent][:reachable]).to be(false)
        expect(children(if_node2, :subsequent).size).to eq(0)

        expect(write_e[:kind]).to eq(:write)
        expect(write_e[:line]).to eql(11)
        expect(write_e[:fields].compact).to be_empty
        expect(populated_blocks(write_e).keys).to contain_exactly(:target, :value)
        expect(write_e[:blocks][:target][:reachable]).to be_nil
        expect(children(write_e, :target).size).to eq(1)

        expect(local_variable_target_node5[:kind]).to eq(:local_variable_target)
        expect(local_variable_target_node5[:line]).to eql(11)
        expect(local_variable_target_node5[:fields].compact.size).to eq(1)
        expect(local_variable_target_node5[:fields].fetch(:variable)).to eql(e_definition.fetch(:id))
        expect(populated_blocks(local_variable_target_node5)).to be_empty
        expect(children(write_e, :value).size).to eq(1)

        expect(interpolated_string_node[:kind]).to eq(:interpolated_string)
        expect(interpolated_string_node[:line]).to eql(11)
        expect(interpolated_string_node[:fields].compact).to be_empty
        expect(populated_blocks(interpolated_string_node).keys).to contain_exactly(:parts)
        expect(parts.size).to eq(5)
        expect(parts.fetch(0)[:kind]).to eq(:embedded_statements)
        expect(parts.fetch(1)[:kind]).to eq(:embedded_statements)
        expect(parts.fetch(2)[:kind]).to eq(:embedded_statements)
        expect(parts.fetch(3)[:kind]).to eq(:embedded_statements)
        expect(parts.fetch(4)[:kind]).to eq(:embedded_statements)
        expect(parts.fetch(0)[:line]).to eql(11)
        expect(parts.fetch(1)[:line]).to eql(11)
        expect(parts.fetch(2)[:line]).to eql(11)
        expect(parts.fetch(3)[:line]).to eql(11)
        expect(parts.fetch(4)[:line]).to eql(11)
        expect(parts[0][:fields].fetch(:type)).to eq(:Int32)
        expect(parts[0][:fields].fetch(:callee)).to eql(integer_to_s.fetch(:id))
        expect(parts[0][:fields].fetch(:nil_callee)).to be_nil
        expect(parts[1][:fields].fetch(:type)).to eq(:String)
        expect(parts[1][:fields].fetch(:callee)).to be_nil
        expect(parts[1][:fields].fetch(:nil_callee)).to be_nil
        expect(parts[2][:fields].fetch(:type)).to eq(:Int32?)
        expect(parts[2][:fields].fetch(:callee)).to eql(integer_to_s.fetch(:id))
        expect(parts[2][:fields].fetch(:nil_callee)).to eql(nil_to_s.fetch(:id))
        expect(parts[3][:fields].fetch(:type)).to eq(:String?)
        expect(parts[3][:fields].fetch(:callee)).to be_nil
        expect(parts[3][:fields].fetch(:nil_callee)).to eql(nil_to_s.fetch(:id))
        expect(parts[4][:fields].fetch(:type)).to eq(:nil)
        expect(parts[4][:fields].fetch(:callee)).to eql(nil_to_s.fetch(:id))
        expect(parts[4][:fields].fetch(:nil_callee)).to be_nil
        expect(populated_blocks(part_node).keys).to contain_exactly(:body)
        expect(part_node[:blocks][:body][:reachable]).to be_nil
        expect(children(part_node, :body).size).to eq(1)

        expect(local_variable_read_node3[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node3[:line]).to eql(11)
        expect(local_variable_read_node3[:fields].compact.size).to eq(2)
        expect(local_variable_read_node3[:fields].fetch(:variable)).to eql(x_definition.fetch(:id))
        expect(local_variable_read_node3[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(local_variable_read_node3)).to be_empty
        expect(populated_blocks(part_node2).keys).to contain_exactly(:body)
        expect(part_node2[:blocks][:body][:reachable]).to be_nil
        expect(children(part_node2, :body).size).to eq(1)

        expect(local_variable_read_node4[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node4[:line]).to eql(11)
        expect(local_variable_read_node4[:fields].compact.size).to eq(2)
        expect(local_variable_read_node4[:fields].fetch(:variable)).to eql(s_definition.fetch(:id))
        expect(local_variable_read_node4[:fields].fetch(:type)).to eq(:String)
        expect(populated_blocks(local_variable_read_node4)).to be_empty
        expect(populated_blocks(part_node3).keys).to contain_exactly(:body)
        expect(part_node3[:blocks][:body][:reachable]).to be_nil
        expect(children(part_node3, :body).size).to eq(1)

        expect(local_variable_read_node5[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node5[:line]).to eql(11)
        expect(local_variable_read_node5[:fields].compact.size).to eq(2)
        expect(local_variable_read_node5[:fields].fetch(:variable)).to eql(y_definition.fetch(:id))
        expect(local_variable_read_node5[:fields].fetch(:type)).to eq(:Int32?)
        expect(populated_blocks(local_variable_read_node5)).to be_empty
        expect(populated_blocks(part_node4).keys).to contain_exactly(:body)
        expect(part_node4[:blocks][:body][:reachable]).to be_nil
        expect(children(part_node4, :body).size).to eq(1)

        expect(local_variable_read_node6[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node6[:line]).to eql(11)
        expect(local_variable_read_node6[:fields].compact.size).to eq(2)
        expect(local_variable_read_node6[:fields].fetch(:variable)).to eql(z_definition.fetch(:id))
        expect(local_variable_read_node6[:fields].fetch(:type)).to eq(:String?)
        expect(populated_blocks(local_variable_read_node6)).to be_empty
        expect(populated_blocks(part_node5)).to be_empty
      end
    end

    context "with an interpolated string of a value of a child class of String" do
      let(:source) { <<~'RUBY' }
        class BasicObject
          def initialize; end
        end
        class Object < BasicObject
        end
        class Class
          def new(...)
            Primitive.new_instance(...)
          end
        end
        class String
        end
        class MyStr < String
          def to_s = "y"
        end
        m = MyStr.new
        e = "#{m}"
      RUBY

      let(:basic_object_class) { statements.fetch(0) }
      let(:basic_object_class_scope) { children(basic_object_class, :body).fetch(0) }
      let(:initialize_method) { children(basic_object_class_scope, :body).fetch(0) }
      let(:initialize_method_scope) { children(initialize_method, :body).fetch(0) }
      let(:return_value) { children(initialize_method_scope, :variables).fetch(1) }
      let(:class_class) { statements.fetch(2) }
      let(:class_class_scope) { children(class_class, :body).fetch(0) }
      let(:new_method) { children(class_class_scope, :body).fetch(0) }
      let(:new_method_scope) { children(new_method, :body).fetch(0) }
      let(:return_value2) { children(new_method_scope, :variables).fetch(1) }
      let(:my_str_class) { statements.fetch(4) }
      let(:my_str_class_scope) { children(my_str_class, :body).fetch(0) }
      let(:to_s_method) { children(my_str_class_scope, :body).fetch(0) }
      let(:to_s_method_scope) { children(to_s_method, :body).fetch(0) }
      let(:return_value3) { children(to_s_method_scope, :variables).fetch(1) }
      let(:m_definition) { variable_definitions.fetch(1) }
      let(:e_definition) { variable_definitions.fetch(2) }
      let(:object_class) { statements.fetch(1) }
      let(:string_class) { statements.fetch(3) }
      let(:write_m) { statements.fetch(5) }
      let(:write_e) { statements.fetch(6) }
      let(:constant_read_node) { children(basic_object_class, :constant_path).fetch(0) }
      let(:variable_definition_node) { children(basic_object_class_scope, :variables).fetch(0) }
      let(:variable_definition_node2) { children(initialize_method_scope, :variables).fetch(0) }
      let(:constant_read_node2) { children(object_class, :constant_path).fetch(0) }
      let(:scope_node) { children(object_class, :body).fetch(0) }
      let(:variable_definition_node3) { children(scope_node, :variables).fetch(0) }
      let(:constant_read_node3) { children(class_class, :constant_path).fetch(0) }
      let(:variable_definition_node4) { children(class_class_scope, :variables).fetch(0) }
      let(:variable_definition_node5) { children(new_method_scope, :variables).fetch(0) }
      let(:new_instance_node) { children(new_method_scope, :body).fetch(0) }
      let(:new_block_parameter) { children(new_method, :block_parameter).fetch(0) }
      let(:new_block_definition) { children(new_method_scope, :variables).fetch(2) }
      let(:new_block_argument) { children(new_instance_node, :block).fetch(0) }
      let(:new_block_read) { children(new_block_argument, :expression).fetch(0) }
      let(:constant_read_node4) { children(string_class, :constant_path).fetch(0) }
      let(:scope_node2) { children(string_class, :body).fetch(0) }
      let(:variable_definition_node6) { children(scope_node2, :variables).fetch(0) }
      let(:constant_read_node5) { children(my_str_class, :constant_path).fetch(0) }
      let(:variable_definition_node7) { children(my_str_class_scope, :variables).fetch(0) }
      let(:variable_definition_node8) { children(to_s_method_scope, :variables).fetch(0) }
      let(:string_node) { children(to_s_method_scope, :body).fetch(0) }
      let(:local_variable_target_node) { children(write_m, :target).fetch(0) }
      let(:call_node) { children(write_m, :value).fetch(0) }
      let(:constant_read_node6) { children(call_node, :receiver).fetch(0) }
      let(:local_variable_target_node2) { children(write_e, :target).fetch(0) }
      let(:interpolated_string_node) { children(write_e, :value).fetch(0) }
      let(:embedded_statements_node) { children(interpolated_string_node, :parts).fetch(0) }
      let(:local_variable_read_node) { children(embedded_statements_node, :body).fetch(0) }

      it do # rubocop:disable Metrics/BlockLength
        expect(variable_definitions.size).to eq(3)

        expect(self_definition[:kind]).to eq(:variable_definition)
        expect(self_definition[:line]).to be_nil
        expect(self_definition[:fields].compact.size).to eq(2)
        expect(self_definition[:fields].fetch(:name)).to eq(:self)
        expect(self_definition[:fields].fetch(:type)).to eq(:Object)
        expect(populated_blocks(self_definition)).to be_empty

        expect(m_definition[:kind]).to eq(:variable_definition)
        expect(m_definition[:line]).to be_nil
        expect(m_definition[:fields].compact.size).to eq(2)
        expect(m_definition[:fields].fetch(:name)).to eq(:m)
        expect(m_definition[:fields].fetch(:type)).to eq(:MyStr)
        expect(populated_blocks(m_definition)).to be_empty

        expect(e_definition[:kind]).to eq(:variable_definition)
        expect(e_definition[:line]).to be_nil
        expect(e_definition[:fields].compact.size).to eq(2)
        expect(e_definition[:fields].fetch(:name)).to eq(:e)
        expect(e_definition[:fields].fetch(:type)).to eq(:String)
        expect(populated_blocks(e_definition)).to be_empty
        expect(statements.size).to eq(7)

        expect(basic_object_class[:kind]).to eq(:class)
        expect(basic_object_class[:line]).to eql(1)
        expect(basic_object_class[:fields].compact.size).to eq(1)
        expect(basic_object_class[:fields].fetch(:ancestors)).to eq(%i[BasicObject])
        expect(populated_blocks(basic_object_class).keys).to contain_exactly(:constant_path, :body)
        expect(basic_object_class[:blocks][:constant_path][:reachable]).to be_nil
        expect(children(basic_object_class, :constant_path).size).to eq(1)

        expect(constant_read_node[:kind]).to eq(:constant_read)
        expect(constant_read_node[:line]).to eql(1)
        expect(constant_read_node[:fields].compact.size).to eq(2)
        expect(constant_read_node[:fields].fetch(:name)).to eq(:BasicObject)
        expect(constant_read_node[:fields].fetch(:qualified)).to be(false)
        expect(populated_blocks(constant_read_node)).to be_empty
        expect(children(basic_object_class, :body).size).to eq(1)

        expect(basic_object_class_scope[:kind]).to eq(:scope)
        expect(basic_object_class_scope[:line]).to eql(1)
        expect(basic_object_class_scope[:fields].compact).to be_empty
        expect(populated_blocks(basic_object_class_scope).keys).to contain_exactly(:variables, :body)
        expect(basic_object_class_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(basic_object_class_scope, :variables).size).to eq(1)

        expect(variable_definition_node[:kind]).to eq(:variable_definition)
        expect(variable_definition_node[:line]).to be_nil
        expect(variable_definition_node[:fields].compact.size).to eq(2)
        expect(variable_definition_node[:fields].fetch(:name)).to eq(:self)
        expect(variable_definition_node[:fields].fetch(:type)).to eq(:"#<Class:BasicObject>")
        expect(populated_blocks(variable_definition_node)).to be_empty
        expect(basic_object_class_scope[:blocks][:body][:reachable]).to be_nil
        expect(children(basic_object_class_scope, :body).size).to eq(1)

        expect(initialize_method[:kind]).to eq(:method_definition)
        expect(initialize_method[:line]).to eql(2)
        expect(initialize_method[:fields].compact.size).to eq(4)
        expect(initialize_method[:fields].fetch(:name)).to eq(:initialize)
        expect(initialize_method[:fields].fetch(:kind)).to eq(:def)
        expect(initialize_method[:fields].fetch(:forwarding)).to be(false)
        expect(initialize_method[:fields].fetch(:return_variable)).to eql(return_value.fetch(:id))
        expect(populated_blocks(initialize_method).keys).to contain_exactly(:body)
        expect(initialize_method[:blocks][:body][:reachable]).to be_nil
        expect(children(initialize_method, :body).size).to eq(1)

        expect(initialize_method_scope[:kind]).to eq(:scope)
        expect(initialize_method_scope[:line]).to eql(2)
        expect(initialize_method_scope[:fields].compact).to be_empty
        expect(populated_blocks(initialize_method_scope).keys).to contain_exactly(:variables)
        expect(initialize_method_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(initialize_method_scope, :variables).size).to eq(2)

        expect(variable_definition_node2[:kind]).to eq(:variable_definition)
        expect(variable_definition_node2[:line]).to be_nil
        expect(variable_definition_node2[:fields].compact.size).to eq(2)
        expect(variable_definition_node2[:fields].fetch(:name)).to eq(:self)
        expect(variable_definition_node2[:fields].fetch(:type)).to eq(:MyStr)
        expect(populated_blocks(variable_definition_node2)).to be_empty

        expect(return_value[:kind]).to eq(:variable_definition)
        expect(return_value[:line]).to be_nil
        expect(return_value[:fields].compact.size).to eq(1)
        expect(return_value[:fields].fetch(:type)).to eq(:nil)
        expect(populated_blocks(return_value)).to be_empty

        expect(object_class[:kind]).to eq(:class)
        expect(object_class[:line]).to eql(4)
        expect(object_class[:fields].compact.size).to eq(2)
        expect(object_class[:fields].fetch(:type)).to eq(:nil)
        expect(object_class[:fields].fetch(:ancestors)).to eq(%i[Object BasicObject])
        expect(populated_blocks(object_class).keys).to contain_exactly(:constant_path, :body)
        expect(object_class[:blocks][:constant_path][:reachable]).to be_nil
        expect(children(object_class, :constant_path).size).to eq(1)

        expect(constant_read_node2[:kind]).to eq(:constant_read)
        expect(constant_read_node2[:line]).to eql(4)
        expect(constant_read_node2[:fields].compact.size).to eq(2)
        expect(constant_read_node2[:fields].fetch(:name)).to eq(:Object)
        expect(constant_read_node2[:fields].fetch(:qualified)).to be(false)
        expect(populated_blocks(constant_read_node2)).to be_empty
        expect(object_class[:blocks][:body][:reachable]).to be_nil
        expect(children(object_class, :body).size).to eq(1)

        expect(scope_node[:kind]).to eq(:scope)
        expect(scope_node[:line]).to eql(4)
        expect(scope_node[:fields].compact).to be_empty
        expect(populated_blocks(scope_node).keys).to contain_exactly(:variables)
        expect(scope_node[:blocks][:variables][:reachable]).to be_nil
        expect(children(scope_node, :variables).size).to eq(1)

        expect(variable_definition_node3[:kind]).to eq(:variable_definition)
        expect(variable_definition_node3[:line]).to be_nil
        expect(variable_definition_node3[:fields].compact.size).to eq(2)
        expect(variable_definition_node3[:fields].fetch(:name)).to eq(:self)
        expect(variable_definition_node3[:fields].fetch(:type)).to eq(:"#<Class:Object>")
        expect(populated_blocks(variable_definition_node3)).to be_empty

        expect(class_class[:kind]).to eq(:class)
        expect(class_class[:line]).to eql(6)
        expect(class_class[:fields].compact.size).to eq(1)
        expect(class_class[:fields].fetch(:ancestors)).to eq(%i[Class Object BasicObject])
        expect(populated_blocks(class_class).keys).to contain_exactly(:constant_path, :body)
        expect(class_class[:blocks][:constant_path][:reachable]).to be_nil
        expect(children(class_class, :constant_path).size).to eq(1)

        expect(constant_read_node3[:kind]).to eq(:constant_read)
        expect(constant_read_node3[:line]).to eql(6)
        expect(constant_read_node3[:fields].compact.size).to eq(2)
        expect(constant_read_node3[:fields].fetch(:name)).to eq(:Class)
        expect(constant_read_node3[:fields].fetch(:qualified)).to be(false)
        expect(populated_blocks(constant_read_node3)).to be_empty
        expect(children(class_class, :body).size).to eq(1)

        expect(class_class_scope[:kind]).to eq(:scope)
        expect(class_class_scope[:line]).to eql(6)
        expect(class_class_scope[:fields].compact).to be_empty
        expect(populated_blocks(class_class_scope).keys).to contain_exactly(:variables, :body)
        expect(class_class_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(class_class_scope, :variables).size).to eq(1)

        expect(variable_definition_node4[:kind]).to eq(:variable_definition)
        expect(variable_definition_node4[:line]).to be_nil
        expect(variable_definition_node4[:fields].compact.size).to eq(2)
        expect(variable_definition_node4[:fields].fetch(:name)).to eq(:self)
        expect(variable_definition_node4[:fields].fetch(:type)).to eq(:"#<Class:Class>")
        expect(populated_blocks(variable_definition_node4)).to be_empty
        expect(children(class_class_scope, :body).size).to eq(1)

        expect(new_method[:kind]).to eq(:method_definition)
        expect(new_method[:line]).to eql(7)
        expect(new_method[:fields].compact.size).to eq(4)
        expect(new_method[:fields].fetch(:name)).to eq(:new)
        expect(new_method[:fields].fetch(:kind)).to eq(:def)
        expect(new_method[:fields].fetch(:forwarding)).to be(true)
        expect(new_method[:fields].fetch(:return_variable)).to eql(return_value2.fetch(:id))
        expect(populated_blocks(new_method).keys).to contain_exactly(:block_parameter, :body)
        expect(new_method[:blocks][:block_parameter][:reachable]).to be_nil
        expect(children(new_method, :block_parameter).size).to eq(1)

        expect(new_block_parameter[:kind]).to eq(:parameter)
        expect(new_block_parameter[:line]).to be_nil
        expect(new_block_parameter[:fields].compact.size).to eq(1)
        expect(new_block_parameter[:fields].fetch(:variable)).to eql(new_block_definition.fetch(:id))
        expect(populated_blocks(new_block_parameter)).to be_empty
        expect(new_method[:blocks][:body][:reachable]).to be_nil
        expect(children(new_method, :body).size).to eq(1)

        expect(new_method_scope[:kind]).to eq(:scope)
        expect(new_method_scope[:line]).to eql(7)
        expect(new_method_scope[:fields].compact).to be_empty
        expect(populated_blocks(new_method_scope).keys).to contain_exactly(:variables, :body)
        expect(new_method_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(new_method_scope, :variables).size).to eq(3)

        expect(variable_definition_node5[:kind]).to eq(:variable_definition)
        expect(variable_definition_node5[:line]).to be_nil
        expect(variable_definition_node5[:fields].compact.size).to eq(2)
        expect(variable_definition_node5[:fields].fetch(:name)).to eq(:self)
        expect(variable_definition_node5[:fields].fetch(:type)).to eq(:"#<Class:MyStr>")
        expect(populated_blocks(variable_definition_node5)).to be_empty

        expect(return_value2[:kind]).to eq(:variable_definition)
        expect(return_value2[:line]).to be_nil
        expect(return_value2[:fields].compact.size).to eq(1)
        expect(return_value2[:fields].fetch(:type)).to eq(:MyStr)
        expect(populated_blocks(return_value2)).to be_empty

        expect(new_block_definition[:kind]).to eq(:variable_definition)
        expect(new_block_definition[:line]).to be_nil
        expect(new_block_definition[:fields].compact.size).to eq(1)
        expect(new_block_definition[:fields].fetch(:type)).to eq(:nil)
        expect(populated_blocks(new_block_definition)).to be_empty
        expect(new_method_scope[:blocks][:body][:reachable]).to be_nil
        expect(children(new_method_scope, :body).size).to eq(1)

        expect(new_instance_node[:kind]).to eq(:new_instance)
        expect(new_instance_node[:line]).to eql(8)
        expect(new_instance_node[:fields].compact.size).to eq(2)
        expect(new_instance_node[:fields].fetch(:forwarding)).to be(true)
        expect(new_instance_node[:fields].fetch(:callee)).to eql(initialize_method.fetch(:id))
        expect(populated_blocks(new_instance_node).keys).to contain_exactly(:block)
        expect(new_instance_node[:blocks][:block][:reachable]).to be_nil
        expect(children(new_instance_node, :block).size).to eq(1)

        expect(new_block_argument[:kind]).to eq(:block_argument)
        expect(new_block_argument[:line]).to eql(8)
        expect(new_block_argument[:fields].compact).to be_empty
        expect(populated_blocks(new_block_argument).keys).to contain_exactly(:expression)
        expect(new_block_argument[:blocks][:expression][:reachable]).to be_nil
        expect(children(new_block_argument, :expression).size).to eq(1)

        expect(new_block_read[:kind]).to eq(:local_variable_read)
        expect(new_block_read[:line]).to eql(8)
        expect(new_block_read[:fields].compact.size).to eq(2)
        expect(new_block_read[:fields].fetch(:type)).to eq(:nil)
        expect(new_block_read[:fields].fetch(:variable)).to eql(new_block_definition.fetch(:id))
        expect(populated_blocks(new_block_read)).to be_empty

        expect(string_class[:kind]).to eq(:class)
        expect(string_class[:line]).to eql(11)
        expect(string_class[:fields].compact.size).to eq(2)
        expect(string_class[:fields].fetch(:type)).to eq(:nil)
        expect(string_class[:fields].fetch(:ancestors)).to eq(%i[String Object BasicObject])
        expect(populated_blocks(string_class).keys).to contain_exactly(:constant_path, :body)
        expect(string_class[:blocks][:constant_path][:reachable]).to be_nil
        expect(children(string_class, :constant_path).size).to eq(1)

        expect(constant_read_node4[:kind]).to eq(:constant_read)
        expect(constant_read_node4[:line]).to eql(11)
        expect(constant_read_node4[:fields].compact.size).to eq(2)
        expect(constant_read_node4[:fields].fetch(:name)).to eq(:String)
        expect(constant_read_node4[:fields].fetch(:qualified)).to be(false)
        expect(populated_blocks(constant_read_node4)).to be_empty
        expect(string_class[:blocks][:body][:reachable]).to be_nil
        expect(children(string_class, :body).size).to eq(1)

        expect(scope_node2[:kind]).to eq(:scope)
        expect(scope_node2[:line]).to eql(11)
        expect(scope_node2[:fields].compact).to be_empty
        expect(populated_blocks(scope_node2).keys).to contain_exactly(:variables)
        expect(scope_node2[:blocks][:variables][:reachable]).to be_nil
        expect(children(scope_node2, :variables).size).to eq(1)

        expect(variable_definition_node6[:kind]).to eq(:variable_definition)
        expect(variable_definition_node6[:line]).to be_nil
        expect(variable_definition_node6[:fields].compact.size).to eq(2)
        expect(variable_definition_node6[:fields].fetch(:name)).to eq(:self)
        expect(variable_definition_node6[:fields].fetch(:type)).to eq(:"#<Class:String>")
        expect(populated_blocks(variable_definition_node6)).to be_empty

        expect(my_str_class[:kind]).to eq(:class)
        expect(my_str_class[:line]).to eql(13)
        expect(my_str_class[:fields].compact.size).to eq(1)
        expect(my_str_class[:fields].fetch(:ancestors)).to eq(%i[MyStr String Object BasicObject])
        expect(populated_blocks(my_str_class).keys).to contain_exactly(:constant_path, :body)
        expect(my_str_class[:blocks][:constant_path][:reachable]).to be_nil
        expect(children(my_str_class, :constant_path).size).to eq(1)

        expect(constant_read_node5[:kind]).to eq(:constant_read)
        expect(constant_read_node5[:line]).to eql(13)
        expect(constant_read_node5[:fields].compact.size).to eq(2)
        expect(constant_read_node5[:fields].fetch(:name)).to eq(:MyStr)
        expect(constant_read_node5[:fields].fetch(:qualified)).to be(false)
        expect(populated_blocks(constant_read_node5)).to be_empty
        expect(children(my_str_class, :body).size).to eq(1)

        expect(my_str_class_scope[:kind]).to eq(:scope)
        expect(my_str_class_scope[:line]).to eql(13)
        expect(my_str_class_scope[:fields].compact).to be_empty
        expect(populated_blocks(my_str_class_scope).keys).to contain_exactly(:variables, :body)
        expect(my_str_class_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(my_str_class_scope, :variables).size).to eq(1)

        expect(variable_definition_node7[:kind]).to eq(:variable_definition)
        expect(variable_definition_node7[:line]).to be_nil
        expect(variable_definition_node7[:fields].compact.size).to eq(2)
        expect(variable_definition_node7[:fields].fetch(:name)).to eq(:self)
        expect(variable_definition_node7[:fields].fetch(:type)).to eq(:"#<Class:MyStr>")
        expect(populated_blocks(variable_definition_node7)).to be_empty
        expect(my_str_class_scope[:blocks][:body][:reachable]).to be_nil
        expect(children(my_str_class_scope, :body).size).to eq(1)

        expect(to_s_method[:kind]).to eq(:method_definition)
        expect(to_s_method[:line]).to eql(14)
        expect(to_s_method[:fields].compact.size).to eq(4)
        expect(to_s_method[:fields].fetch(:name)).to eq(:to_s)
        expect(to_s_method[:fields].fetch(:kind)).to eq(:def)
        expect(to_s_method[:fields].fetch(:forwarding)).to be(false)
        expect(to_s_method[:fields].fetch(:return_variable)).to eql(return_value3.fetch(:id))
        expect(populated_blocks(to_s_method).keys).to contain_exactly(:body)
        expect(to_s_method[:blocks][:body][:reachable]).to be_nil
        expect(children(to_s_method, :body).size).to eq(1)

        expect(to_s_method_scope[:kind]).to eq(:scope)
        expect(to_s_method_scope[:line]).to eql(14)
        expect(to_s_method_scope[:fields].compact).to be_empty
        expect(populated_blocks(to_s_method_scope).keys).to contain_exactly(:variables, :body)
        expect(to_s_method_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(to_s_method_scope, :variables).size).to eq(2)

        expect(variable_definition_node8[:kind]).to eq(:variable_definition)
        expect(variable_definition_node8[:line]).to be_nil
        expect(variable_definition_node8[:fields].compact.size).to eq(1)
        expect(variable_definition_node8[:fields].fetch(:name)).to eq(:self)
        expect(populated_blocks(variable_definition_node8)).to be_empty

        expect(return_value3[:kind]).to eq(:variable_definition)
        expect(return_value3[:line]).to be_nil
        expect(return_value3[:fields].compact).to be_empty
        expect(populated_blocks(return_value3)).to be_empty
        expect(to_s_method_scope[:blocks][:body][:reachable]).to be_nil
        expect(children(to_s_method_scope, :body).size).to eq(1)

        expect(string_node[:kind]).to eq(:string)
        expect(string_node[:line]).to eql(14)
        expect(string_node[:fields].compact.size).to eq(1)
        expect(string_node[:fields].fetch(:value)).to eq("y")
        expect(populated_blocks(string_node)).to be_empty

        expect(write_m[:kind]).to eq(:write)
        expect(write_m[:line]).to eql(16)
        expect(write_m[:fields].compact).to be_empty
        expect(populated_blocks(write_m).keys).to contain_exactly(:target, :value)
        expect(write_m[:blocks][:target][:reachable]).to be_nil
        expect(children(write_m, :target).size).to eq(1)

        expect(local_variable_target_node[:kind]).to eq(:local_variable_target)
        expect(local_variable_target_node[:line]).to eql(16)
        expect(local_variable_target_node[:fields].compact.size).to eq(1)
        expect(local_variable_target_node[:fields].fetch(:variable)).to eql(m_definition.fetch(:id))
        expect(populated_blocks(local_variable_target_node)).to be_empty
        expect(children(write_m, :value).size).to eq(1)

        expect(call_node[:kind]).to eq(:call)
        expect(call_node[:line]).to eql(16)
        expect(call_node[:fields].compact.size).to eq(6)
        expect(call_node[:fields].fetch(:name)).to eq(:new)
        expect(call_node[:fields].fetch(:safe_navigation)).to be(false)
        expect(call_node[:fields].fetch(:forwarding)).to be(false)
        expect(call_node[:fields].fetch(:attribute_write)).to be(false)
        expect(call_node[:fields].fetch(:callee)).to eql(new_method.fetch(:id))
        expect(call_node[:fields].fetch(:type)).to eq(:MyStr)
        expect(populated_blocks(call_node).keys).to contain_exactly(:receiver)
        expect(call_node[:blocks][:receiver][:reachable]).to be_nil
        expect(children(call_node, :receiver).size).to eq(1)

        expect(constant_read_node6[:kind]).to eq(:constant_read)
        expect(constant_read_node6[:line]).to eql(16)
        expect(constant_read_node6[:fields].compact.size).to eq(4)
        expect(constant_read_node6[:fields].fetch(:name)).to eq(:MyStr)
        expect(constant_read_node6[:fields].fetch(:qualified)).to be(false)
        expect(constant_read_node6[:fields].fetch(:type)).to eq(:"#<Class:MyStr>")
        expect(constant_read_node6[:fields].fetch(:owners)).to match([:Object])
        expect(populated_blocks(constant_read_node6)).to be_empty

        expect(write_e[:kind]).to eq(:write)
        expect(write_e[:line]).to eql(17)
        expect(write_e[:fields].compact).to be_empty
        expect(populated_blocks(write_e).keys).to contain_exactly(:target, :value)
        expect(write_e[:blocks][:target][:reachable]).to be_nil
        expect(children(write_e, :target).size).to eq(1)

        expect(local_variable_target_node2[:kind]).to eq(:local_variable_target)
        expect(local_variable_target_node2[:line]).to eql(17)
        expect(local_variable_target_node2[:fields].compact.size).to eq(1)
        expect(local_variable_target_node2[:fields].fetch(:variable)).to eql(e_definition.fetch(:id))
        expect(populated_blocks(local_variable_target_node2)).to be_empty
        expect(write_e[:blocks][:value][:reachable]).to be_nil
        expect(children(write_e, :value).size).to eq(1)

        expect(interpolated_string_node[:kind]).to eq(:interpolated_string)
        expect(interpolated_string_node[:line]).to eql(17)
        expect(interpolated_string_node[:fields].compact).to be_empty
        expect(populated_blocks(interpolated_string_node).keys).to contain_exactly(:parts)
        expect(interpolated_string_node[:blocks][:parts][:reachable]).to be_nil
        expect(children(interpolated_string_node, :parts).size).to eq(1)

        expect(embedded_statements_node[:kind]).to eq(:embedded_statements)
        expect(embedded_statements_node[:line]).to eql(17)
        expect(embedded_statements_node[:fields].compact.size).to eq(1)
        expect(embedded_statements_node[:fields].fetch(:type)).to eq(:MyStr)
        expect(populated_blocks(embedded_statements_node).keys).to contain_exactly(:body)
        expect(embedded_statements_node[:blocks][:body][:reachable]).to be_nil
        expect(children(embedded_statements_node, :body).size).to eq(1)

        expect(local_variable_read_node[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node[:line]).to eql(17)
        expect(local_variable_read_node[:fields].compact.size).to eq(2)
        expect(local_variable_read_node[:fields].fetch(:variable)).to eql(m_definition.fetch(:id))
        expect(local_variable_read_node[:fields].fetch(:type)).to eq(:MyStr)
        expect(populated_blocks(local_variable_read_node)).to be_empty
      end
    end

    context "with range literals with both ends, without an end, without a beginning and with a call on a range" do
      let(:source) { <<~RUBY }
        class Range
          def first_end = 1
        end
        a = 1..2.5
        b = (1...)
        c = ..3
        e = (1..2).first_end
      RUBY

      let(:range_class) { statements.fetch(0) }
      let(:range_class_scope) { children(range_class, :body).fetch(0) }
      let(:first_end_method) { children(range_class_scope, :body).fetch(0) }
      let(:first_end_method_scope) { children(first_end_method, :body).fetch(0) }
      let(:return_value) { children(first_end_method_scope, :variables).fetch(1) }
      let(:a_definition) { variable_definitions.fetch(1) }
      let(:b_definition) { variable_definitions.fetch(2) }
      let(:c_definition) { variable_definitions.fetch(3) }
      let(:e_definition) { variable_definitions.fetch(4) }
      let(:write_a) { statements.fetch(1) }
      let(:write_b) { statements.fetch(2) }
      let(:write_c) { statements.fetch(3) }
      let(:write_e) { statements.fetch(4) }
      let(:constant_read_node) { children(range_class, :constant_path).fetch(0) }
      let(:variable_definition_node) { children(range_class_scope, :variables).fetch(0) }
      let(:variable_definition_node2) { children(first_end_method_scope, :variables).fetch(0) }
      let(:integer_node) { children(first_end_method_scope, :body).fetch(0) }
      let(:local_variable_target_node) { children(write_a, :target).fetch(0) }
      let(:range_node) { children(write_a, :value).fetch(0) }
      let(:integer_node2) { children(range_node, :left).fetch(0) }
      let(:float_node) { children(range_node, :right).fetch(0) }
      let(:local_variable_target_node2) { children(write_b, :target).fetch(0) }
      let(:range_node2) { children(write_b, :value).fetch(0) }
      let(:integer_node3) { children(range_node2, :left).fetch(0) }
      let(:local_variable_target_node3) { children(write_c, :target).fetch(0) }
      let(:range_node3) { children(write_c, :value).fetch(0) }
      let(:integer_node4) { children(range_node3, :right).fetch(0) }
      let(:local_variable_target_node4) { children(write_e, :target).fetch(0) }
      let(:call_node) { children(write_e, :value).fetch(0) }
      let(:range_node4) { children(call_node, :receiver).fetch(0) }
      let(:integer_node5) { children(range_node4, :left).fetch(0) }
      let(:integer_node6) { children(range_node4, :right).fetch(0) }

      it do # rubocop:disable Metrics/BlockLength
        expect(variable_definitions.size).to eq(5)

        expect(self_definition[:kind]).to eq(:variable_definition)
        expect(self_definition[:line]).to be_nil
        expect(self_definition[:fields].compact.size).to eq(2)
        expect(self_definition[:fields].fetch(:name)).to eq(:self)
        expect(self_definition[:fields].fetch(:type)).to eq(:Object)
        expect(populated_blocks(self_definition)).to be_empty

        expect(a_definition[:kind]).to eq(:variable_definition)
        expect(a_definition[:line]).to be_nil
        expect(a_definition[:fields].compact.size).to eq(2)
        expect(a_definition[:fields].fetch(:name)).to eq(:a)
        expect(a_definition[:fields].fetch(:type)).to eq(:"Range[Int32, Float]")
        expect(populated_blocks(a_definition)).to be_empty

        expect(b_definition[:kind]).to eq(:variable_definition)
        expect(b_definition[:line]).to be_nil
        expect(b_definition[:fields].compact.size).to eq(2)
        expect(b_definition[:fields].fetch(:name)).to eq(:b)
        expect(b_definition[:fields].fetch(:type)).to eq(:"Range[Int32, nil]")
        expect(populated_blocks(b_definition)).to be_empty

        expect(c_definition[:kind]).to eq(:variable_definition)
        expect(c_definition[:line]).to be_nil
        expect(c_definition[:fields].compact.size).to eq(2)
        expect(c_definition[:fields].fetch(:name)).to eq(:c)
        expect(c_definition[:fields].fetch(:type)).to eq(:"Range[nil, Int32]")
        expect(populated_blocks(c_definition)).to be_empty

        expect(e_definition[:kind]).to eq(:variable_definition)
        expect(e_definition[:line]).to be_nil
        expect(e_definition[:fields].compact.size).to eq(2)
        expect(e_definition[:fields].fetch(:name)).to eq(:e)
        expect(e_definition[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(e_definition)).to be_empty
        expect(statements.size).to eq(5)

        expect(range_class[:kind]).to eq(:class)
        expect(range_class[:line]).to eql(1)
        expect(range_class[:fields].compact.size).to eq(1)
        expect(range_class[:fields].fetch(:ancestors)).to eq(%i[Range Object])
        expect(populated_blocks(range_class).keys).to contain_exactly(:constant_path, :body)
        expect(range_class[:blocks][:constant_path][:reachable]).to be_nil
        expect(children(range_class, :constant_path).size).to eq(1)

        expect(constant_read_node[:kind]).to eq(:constant_read)
        expect(constant_read_node[:line]).to eql(1)
        expect(constant_read_node[:fields].compact.size).to eq(2)
        expect(constant_read_node[:fields].fetch(:name)).to eq(:Range)
        expect(constant_read_node[:fields].fetch(:qualified)).to be(false)
        expect(populated_blocks(constant_read_node)).to be_empty
        expect(children(range_class, :body).size).to eq(1)

        expect(range_class_scope[:kind]).to eq(:scope)
        expect(range_class_scope[:line]).to eql(1)
        expect(range_class_scope[:fields].compact).to be_empty
        expect(populated_blocks(range_class_scope).keys).to contain_exactly(:variables, :body)
        expect(range_class_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(range_class_scope, :variables).size).to eq(1)

        expect(variable_definition_node[:kind]).to eq(:variable_definition)
        expect(variable_definition_node[:line]).to be_nil
        expect(variable_definition_node[:fields].compact.size).to eq(2)
        expect(variable_definition_node[:fields].fetch(:name)).to eq(:self)
        expect(variable_definition_node[:fields].fetch(:type)).to eq(:"#<Class:Range>")
        expect(populated_blocks(variable_definition_node)).to be_empty
        expect(range_class_scope[:blocks][:body][:reachable]).to be_nil
        expect(children(range_class_scope, :body).size).to eq(1)

        expect(first_end_method[:kind]).to eq(:method_definition)
        expect(first_end_method[:line]).to eql(2)
        expect(first_end_method[:fields].compact.size).to eq(4)
        expect(first_end_method[:fields].fetch(:name)).to eq(:first_end)
        expect(first_end_method[:fields].fetch(:kind)).to eq(:def)
        expect(first_end_method[:fields].fetch(:forwarding)).to be(false)
        expect(first_end_method[:fields].fetch(:return_variable)).to eql(return_value.fetch(:id))
        expect(populated_blocks(first_end_method).keys).to contain_exactly(:body)
        expect(first_end_method[:blocks][:body][:reachable]).to be_nil
        expect(children(first_end_method, :body).size).to eq(1)

        expect(first_end_method_scope[:kind]).to eq(:scope)
        expect(first_end_method_scope[:line]).to eql(2)
        expect(first_end_method_scope[:fields].compact).to be_empty
        expect(populated_blocks(first_end_method_scope).keys).to contain_exactly(:variables, :body)
        expect(first_end_method_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(first_end_method_scope, :variables).size).to eq(2)

        expect(variable_definition_node2[:kind]).to eq(:variable_definition)
        expect(variable_definition_node2[:line]).to be_nil
        expect(variable_definition_node2[:fields].compact.size).to eq(2)
        expect(variable_definition_node2[:fields].fetch(:name)).to eq(:self)
        expect(variable_definition_node2[:fields].fetch(:type)).to eq(:"Range[Int32, Int32]")
        expect(populated_blocks(variable_definition_node2)).to be_empty

        expect(return_value[:kind]).to eq(:variable_definition)
        expect(return_value[:line]).to be_nil
        expect(return_value[:fields].compact.size).to eq(1)
        expect(return_value[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(return_value)).to be_empty
        expect(first_end_method_scope[:blocks][:body][:reachable]).to be_nil
        expect(children(first_end_method_scope, :body).size).to eq(1)

        expect(integer_node[:kind]).to eq(:integer)
        expect(integer_node[:line]).to eql(2)
        expect(integer_node[:fields].compact.size).to eq(1)
        expect(integer_node[:fields].fetch(:value)).to eql(1)
        expect(populated_blocks(integer_node)).to be_empty

        expect(write_a[:kind]).to eq(:write)
        expect(write_a[:line]).to eql(4)
        expect(write_a[:fields].compact).to be_empty
        expect(populated_blocks(write_a).keys).to contain_exactly(:target, :value)
        expect(write_a[:blocks][:target][:reachable]).to be_nil
        expect(children(write_a, :target).size).to eq(1)

        expect(local_variable_target_node[:kind]).to eq(:local_variable_target)
        expect(local_variable_target_node[:line]).to eql(4)
        expect(local_variable_target_node[:fields].compact.size).to eq(1)
        expect(local_variable_target_node[:fields].fetch(:variable)).to eql(a_definition.fetch(:id))
        expect(populated_blocks(local_variable_target_node)).to be_empty
        expect(write_a[:blocks][:value][:reachable]).to be_nil
        expect(children(write_a, :value).size).to eq(1)

        expect(range_node[:kind]).to eq(:range)
        expect(range_node[:line]).to eql(4)
        expect(range_node[:fields].compact.size).to eq(2)
        expect(range_node[:fields].fetch(:type)).to eq(:"Range[Int32, Float]")
        expect(range_node[:fields].fetch(:exclude_end)).to be(false)
        expect(populated_blocks(range_node).keys).to contain_exactly(:left, :right)
        expect(range_node[:blocks][:left][:reachable]).to be_nil
        expect(children(range_node, :left).size).to eq(1)

        expect(integer_node2[:kind]).to eq(:integer)
        expect(integer_node2[:line]).to eql(4)
        expect(integer_node2[:fields].compact.size).to eq(1)
        expect(integer_node2[:fields].fetch(:value)).to eql(1)
        expect(populated_blocks(integer_node2)).to be_empty
        expect(range_node[:blocks][:right][:reachable]).to be_nil
        expect(children(range_node, :right).size).to eq(1)

        expect(float_node[:kind]).to eq(:float)
        expect(float_node[:line]).to eql(4)
        expect(float_node[:fields].compact.size).to eq(1)
        expect(float_node[:fields].fetch(:value)).to eq("2.5")
        expect(populated_blocks(float_node)).to be_empty

        expect(write_b[:kind]).to eq(:write)
        expect(write_b[:line]).to eql(5)
        expect(write_b[:fields].compact).to be_empty
        expect(populated_blocks(write_b).keys).to contain_exactly(:target, :value)
        expect(write_b[:blocks][:target][:reachable]).to be_nil
        expect(children(write_b, :target).size).to eq(1)

        expect(local_variable_target_node2[:kind]).to eq(:local_variable_target)
        expect(local_variable_target_node2[:line]).to eql(5)
        expect(local_variable_target_node2[:fields].compact.size).to eq(1)
        expect(local_variable_target_node2[:fields].fetch(:variable)).to eql(b_definition.fetch(:id))
        expect(populated_blocks(local_variable_target_node2)).to be_empty
        expect(write_b[:blocks][:value][:reachable]).to be_nil
        expect(children(write_b, :value).size).to eq(1)

        expect(range_node2[:kind]).to eq(:range)
        expect(range_node2[:line]).to eql(5)
        expect(range_node2[:fields].compact.size).to eq(2)
        expect(range_node2[:fields].fetch(:type)).to eq(:"Range[Int32, nil]")
        expect(range_node2[:fields].fetch(:exclude_end)).to be(true)
        expect(populated_blocks(range_node2).keys).to contain_exactly(:left)
        expect(range_node2[:blocks][:left][:reachable]).to be_nil
        expect(children(range_node2, :left).size).to eq(1)

        expect(integer_node3[:kind]).to eq(:integer)
        expect(integer_node3[:line]).to eql(5)
        expect(integer_node3[:fields].compact.size).to eq(1)
        expect(integer_node3[:fields].fetch(:value)).to eql(1)
        expect(populated_blocks(integer_node3)).to be_empty

        expect(write_c[:kind]).to eq(:write)
        expect(write_c[:line]).to eql(6)
        expect(write_c[:fields].compact).to be_empty
        expect(populated_blocks(write_c).keys).to contain_exactly(:target, :value)
        expect(write_c[:blocks][:target][:reachable]).to be_nil
        expect(children(write_c, :target).size).to eq(1)

        expect(local_variable_target_node3[:kind]).to eq(:local_variable_target)
        expect(local_variable_target_node3[:line]).to eql(6)
        expect(local_variable_target_node3[:fields].compact.size).to eq(1)
        expect(local_variable_target_node3[:fields].fetch(:variable)).to eql(c_definition.fetch(:id))
        expect(populated_blocks(local_variable_target_node3)).to be_empty
        expect(write_c[:blocks][:value][:reachable]).to be_nil
        expect(children(write_c, :value).size).to eq(1)

        expect(range_node3[:kind]).to eq(:range)
        expect(range_node3[:line]).to eql(6)
        expect(range_node3[:fields].compact.size).to eq(2)
        expect(range_node3[:fields].fetch(:type)).to eq(:"Range[nil, Int32]")
        expect(range_node3[:fields].fetch(:exclude_end)).to be(false)
        expect(populated_blocks(range_node3).keys).to contain_exactly(:right)
        expect(range_node3[:blocks][:right][:reachable]).to be_nil
        expect(children(range_node3, :right).size).to eq(1)

        expect(integer_node4[:kind]).to eq(:integer)
        expect(integer_node4[:line]).to eql(6)
        expect(integer_node4[:fields].compact.size).to eq(1)
        expect(integer_node4[:fields].fetch(:value)).to eql(3)
        expect(populated_blocks(integer_node4)).to be_empty

        expect(write_e[:kind]).to eq(:write)
        expect(write_e[:line]).to eql(7)
        expect(write_e[:fields].compact).to be_empty
        expect(populated_blocks(write_e).keys).to contain_exactly(:target, :value)
        expect(write_e[:blocks][:target][:reachable]).to be_nil
        expect(children(write_e, :target).size).to eq(1)

        expect(local_variable_target_node4[:kind]).to eq(:local_variable_target)
        expect(local_variable_target_node4[:line]).to eql(7)
        expect(local_variable_target_node4[:fields].compact.size).to eq(1)
        expect(local_variable_target_node4[:fields].fetch(:variable)).to eql(e_definition.fetch(:id))
        expect(populated_blocks(local_variable_target_node4)).to be_empty
        expect(children(write_e, :value).size).to eq(1)

        expect(call_node[:kind]).to eq(:call)
        expect(call_node[:line]).to eql(7)
        expect(call_node[:fields].compact.size).to eq(6)
        expect(call_node[:fields].fetch(:name)).to eq(:first_end)
        expect(call_node[:fields].fetch(:safe_navigation)).to be(false)
        expect(call_node[:fields].fetch(:forwarding)).to be(false)
        expect(call_node[:fields].fetch(:attribute_write)).to be(false)
        expect(call_node[:fields].fetch(:callee)).to eql(first_end_method.fetch(:id))
        expect(call_node[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(call_node).keys).to contain_exactly(:receiver)
        expect(call_node[:blocks][:receiver][:reachable]).to be_nil
        expect(children(call_node, :receiver).size).to eq(1)

        expect(range_node4[:kind]).to eq(:range)
        expect(range_node4[:line]).to eql(7)
        expect(range_node4[:fields].compact.size).to eq(2)
        expect(range_node4[:fields].fetch(:type)).to eq(:"Range[Int32, Int32]")
        expect(range_node4[:fields].fetch(:exclude_end)).to be(false)
        expect(populated_blocks(range_node4).keys).to contain_exactly(:left, :right)
        expect(range_node4[:blocks][:left][:reachable]).to be_nil
        expect(children(range_node4, :left).size).to eq(1)

        expect(integer_node5[:kind]).to eq(:integer)
        expect(integer_node5[:line]).to eql(7)
        expect(integer_node5[:fields].compact.size).to eq(1)
        expect(integer_node5[:fields].fetch(:value)).to eql(1)
        expect(populated_blocks(integer_node5)).to be_empty
        expect(range_node4[:blocks][:right][:reachable]).to be_nil
        expect(children(range_node4, :right).size).to eq(1)

        expect(integer_node6[:kind]).to eq(:integer)
        expect(integer_node6[:line]).to eql(7)
        expect(integer_node6[:fields].compact.size).to eq(1)
        expect(integer_node6[:fields].fetch(:value)).to eql(2)
        expect(populated_blocks(integer_node6)).to be_empty
      end
    end

    context "with a range literal whose beginning returns from the method" do
      let(:source) { <<~RUBY }
        #{prelude}def f
          r = ((nil || (return 1))..2)
          3
        end
        a = f
      RUBY

      let(:f_method) { statements.fetch(2) }
      let(:f_method_scope) { children(f_method, :body).fetch(0) }
      let(:return_value) { children(f_method_scope, :variables).fetch(2) }
      let(:r_definition) { children(f_method_scope, :variables).fetch(1) }
      let(:a_definition) { variable_definitions.fetch(1) }
      let(:basic_object_class) { statements.fetch(0) }
      let(:object_class) { statements.fetch(1) }
      let(:write_r) { children(f_method_scope, :body).fetch(0) }
      let(:integer_node) { children(f_method_scope, :body).fetch(1) }
      let(:write_a) { statements.fetch(3) }
      let(:constant_read_node) { children(basic_object_class, :constant_path).fetch(0) }
      let(:scope_node) { children(basic_object_class, :body).fetch(0) }
      let(:variable_definition_node) { children(scope_node, :variables).fetch(0) }
      let(:constant_read_node2) { children(object_class, :constant_path).fetch(0) }
      let(:scope_node2) { children(object_class, :body).fetch(0) }
      let(:variable_definition_node2) { children(scope_node2, :variables).fetch(0) }
      let(:variable_definition_node3) { children(f_method_scope, :variables).fetch(0) }
      let(:local_variable_target_node) { children(write_r, :target).fetch(0) }
      let(:range_node) { children(write_r, :value).fetch(0) }
      let(:or_node) { children(range_node, :left).fetch(0) }
      let(:nil_node) { children(or_node, :left).fetch(0) }
      let(:return_node) { children(or_node, :right).fetch(0) }
      let(:integer_node2) { children(return_node, :value).fetch(0) }
      let(:integer_node3) { children(range_node, :right).fetch(0) }
      let(:local_variable_target_node2) { children(write_a, :target).fetch(0) }
      let(:call_node) { children(write_a, :value).fetch(0) }

      it do # rubocop:disable Metrics/BlockLength
        expect(variable_definitions.size).to eq(2)

        expect(self_definition[:kind]).to eq(:variable_definition)
        expect(self_definition[:line]).to be_nil
        expect(self_definition[:fields].compact.size).to eq(2)
        expect(self_definition[:fields].fetch(:name)).to eq(:self)
        expect(self_definition[:fields].fetch(:type)).to eq(:Object)
        expect(populated_blocks(self_definition)).to be_empty

        expect(a_definition[:kind]).to eq(:variable_definition)
        expect(a_definition[:line]).to be_nil
        expect(a_definition[:fields].compact.size).to eq(2)
        expect(a_definition[:fields].fetch(:name)).to eq(:a)
        expect(a_definition[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(a_definition)).to be_empty
        expect(statements.size).to eq(4)

        expect(basic_object_class[:kind]).to eq(:class)
        expect(basic_object_class[:line]).to eql(1)
        expect(basic_object_class[:fields].compact.size).to eq(2)
        expect(basic_object_class[:fields].fetch(:type)).to eq(:nil)
        expect(basic_object_class[:fields].fetch(:ancestors)).to eq(%i[BasicObject])
        expect(populated_blocks(basic_object_class).keys).to contain_exactly(:constant_path, :body)
        expect(basic_object_class[:blocks][:constant_path][:reachable]).to be_nil
        expect(children(basic_object_class, :constant_path).size).to eq(1)

        expect(constant_read_node[:kind]).to eq(:constant_read)
        expect(constant_read_node[:line]).to eql(1)
        expect(constant_read_node[:fields].compact.size).to eq(2)
        expect(constant_read_node[:fields].fetch(:name)).to eq(:BasicObject)
        expect(constant_read_node[:fields].fetch(:qualified)).to be(false)
        expect(populated_blocks(constant_read_node)).to be_empty
        expect(basic_object_class[:blocks][:body][:reachable]).to be_nil
        expect(children(basic_object_class, :body).size).to eq(1)

        expect(scope_node[:kind]).to eq(:scope)
        expect(scope_node[:line]).to eql(1)
        expect(scope_node[:fields].compact).to be_empty
        expect(populated_blocks(scope_node).keys).to contain_exactly(:variables)
        expect(scope_node[:blocks][:variables][:reachable]).to be_nil
        expect(children(scope_node, :variables).size).to eq(1)

        expect(variable_definition_node[:kind]).to eq(:variable_definition)
        expect(variable_definition_node[:line]).to be_nil
        expect(variable_definition_node[:fields].compact.size).to eq(2)
        expect(variable_definition_node[:fields].fetch(:name)).to eq(:self)
        expect(variable_definition_node[:fields].fetch(:type)).to eq(:"#<Class:BasicObject>")
        expect(populated_blocks(variable_definition_node)).to be_empty

        expect(object_class[:kind]).to eq(:class)
        expect(object_class[:line]).to eql(3)
        expect(object_class[:fields].compact.size).to eq(2)
        expect(object_class[:fields].fetch(:type)).to eq(:nil)
        expect(object_class[:fields].fetch(:ancestors)).to eq(%i[Object BasicObject])
        expect(populated_blocks(object_class).keys).to contain_exactly(:constant_path, :body)
        expect(object_class[:blocks][:constant_path][:reachable]).to be_nil
        expect(children(object_class, :constant_path).size).to eq(1)

        expect(constant_read_node2[:kind]).to eq(:constant_read)
        expect(constant_read_node2[:line]).to eql(3)
        expect(constant_read_node2[:fields].compact.size).to eq(2)
        expect(constant_read_node2[:fields].fetch(:name)).to eq(:Object)
        expect(constant_read_node2[:fields].fetch(:qualified)).to be(false)
        expect(populated_blocks(constant_read_node2)).to be_empty
        expect(object_class[:blocks][:body][:reachable]).to be_nil
        expect(children(object_class, :body).size).to eq(1)

        expect(scope_node2[:kind]).to eq(:scope)
        expect(scope_node2[:line]).to eql(3)
        expect(scope_node2[:fields].compact).to be_empty
        expect(populated_blocks(scope_node2).keys).to contain_exactly(:variables)
        expect(scope_node2[:blocks][:variables][:reachable]).to be_nil
        expect(children(scope_node2, :variables).size).to eq(1)

        expect(variable_definition_node2[:kind]).to eq(:variable_definition)
        expect(variable_definition_node2[:line]).to be_nil
        expect(variable_definition_node2[:fields].compact.size).to eq(2)
        expect(variable_definition_node2[:fields].fetch(:name)).to eq(:self)
        expect(variable_definition_node2[:fields].fetch(:type)).to eq(:"#<Class:Object>")
        expect(populated_blocks(variable_definition_node2)).to be_empty

        expect(f_method[:kind]).to eq(:method_definition)
        expect(f_method[:line]).to eql(5)
        expect(f_method[:fields].compact.size).to eq(4)
        expect(f_method[:fields].fetch(:name)).to eq(:f)
        expect(f_method[:fields].fetch(:kind)).to eq(:def)
        expect(f_method[:fields].fetch(:forwarding)).to be(false)
        expect(f_method[:fields].fetch(:return_variable)).to eql(return_value.fetch(:id))
        expect(populated_blocks(f_method).keys).to contain_exactly(:body)
        expect(children(f_method, :body).size).to eq(1)

        expect(f_method_scope[:kind]).to eq(:scope)
        expect(f_method_scope[:line]).to eql(5)
        expect(f_method_scope[:fields].compact).to be_empty
        expect(populated_blocks(f_method_scope).keys).to contain_exactly(:variables, :body)
        expect(f_method_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(f_method_scope, :variables).size).to eq(3)

        expect(variable_definition_node3[:kind]).to eq(:variable_definition)
        expect(variable_definition_node3[:line]).to be_nil
        expect(variable_definition_node3[:fields].compact.size).to eq(2)
        expect(variable_definition_node3[:fields].fetch(:name)).to eq(:self)
        expect(variable_definition_node3[:fields].fetch(:type)).to eq(:Object)
        expect(populated_blocks(variable_definition_node3)).to be_empty

        expect(r_definition[:kind]).to eq(:variable_definition)
        expect(r_definition[:line]).to be_nil
        expect(r_definition[:fields].compact.size).to eq(2)
        expect(r_definition[:fields].fetch(:name)).to eq(:r)
        expect(r_definition[:fields].fetch(:type)).to eq(:"Range[nil, Int32]")
        expect(populated_blocks(r_definition)).to be_empty

        expect(return_value[:kind]).to eq(:variable_definition)
        expect(return_value[:line]).to be_nil
        expect(return_value[:fields].compact.size).to eq(1)
        expect(return_value[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(return_value)).to be_empty
        expect(children(f_method_scope, :body).size).to eq(2)

        expect(write_r[:kind]).to eq(:write)
        expect(write_r[:line]).to eql(6)
        expect(write_r[:fields].compact).to be_empty
        expect(populated_blocks(write_r).keys).to contain_exactly(:target, :value)
        expect(write_r[:blocks][:target][:reachable]).to be_nil
        expect(children(write_r, :target).size).to eq(1)

        expect(local_variable_target_node[:kind]).to eq(:local_variable_target)
        expect(local_variable_target_node[:line]).to eql(6)
        expect(local_variable_target_node[:fields].compact.size).to eq(1)
        expect(local_variable_target_node[:fields].fetch(:variable)).to eql(r_definition.fetch(:id))
        expect(populated_blocks(local_variable_target_node)).to be_empty
        expect(write_r[:blocks][:value][:reachable]).to be_nil
        expect(children(write_r, :value).size).to eq(1)

        expect(range_node[:kind]).to eq(:range)
        expect(range_node[:line]).to eql(6)
        expect(range_node[:fields].compact.size).to eq(2)
        expect(range_node[:fields].fetch(:type)).to eq(:"Range[nil, Int32]")
        expect(range_node[:fields].fetch(:exclude_end)).to be(false)
        expect(populated_blocks(range_node).keys).to contain_exactly(:left, :right)
        expect(range_node[:blocks][:left][:reachable]).to be_nil
        expect(children(range_node, :left).size).to eq(1)

        expect(or_node[:kind]).to eq(:or)
        expect(or_node[:line]).to eql(6)
        expect(or_node[:fields].compact.size).to eq(1)
        expect(or_node[:fields].fetch(:type)).to eq(:never)
        expect(populated_blocks(or_node).keys).to contain_exactly(:left, :right)
        expect(or_node[:blocks][:left][:reachable]).to be_nil
        expect(children(or_node, :left).size).to eq(1)

        expect(nil_node[:kind]).to eq(:nil)
        expect(nil_node[:line]).to eql(6)
        expect(nil_node[:fields].compact).to be_empty
        expect(populated_blocks(nil_node)).to be_empty
        expect(or_node[:blocks][:right][:reachable]).to be(true)
        expect(children(or_node, :right).size).to eq(1)

        expect(return_node[:kind]).to eq(:return)
        expect(return_node[:line]).to eql(6)
        expect(return_node[:fields].compact.size).to eq(1)
        expect(return_node[:fields].fetch(:target)).to eql(f_method.fetch(:id))
        expect(populated_blocks(return_node).keys).to contain_exactly(:value)
        expect(return_node[:blocks][:value][:reachable]).to be_nil
        expect(children(return_node, :value).size).to eq(1)

        expect(integer_node2[:kind]).to eq(:integer)
        expect(integer_node2[:line]).to eql(6)
        expect(integer_node2[:fields].compact.size).to eq(1)
        expect(integer_node2[:fields].fetch(:value)).to eql(1)
        expect(populated_blocks(integer_node2)).to be_empty
        expect(range_node[:blocks][:right][:reachable]).to be_nil
        expect(children(range_node, :right).size).to eq(1)

        expect(integer_node3[:kind]).to eq(:integer)
        expect(integer_node3[:line]).to eql(6)
        expect(integer_node3[:fields].compact.size).to eq(1)
        expect(integer_node3[:fields].fetch(:value)).to eql(2)
        expect(populated_blocks(integer_node3)).to be_empty

        expect(integer_node[:kind]).to eq(:integer)
        expect(integer_node[:line]).to eql(7)
        expect(integer_node[:fields].compact.size).to eq(1)
        expect(integer_node[:fields].fetch(:value)).to eql(3)
        expect(populated_blocks(integer_node)).to be_empty

        expect(write_a[:kind]).to eq(:write)
        expect(write_a[:line]).to eql(9)
        expect(write_a[:fields].compact).to be_empty
        expect(populated_blocks(write_a).keys).to contain_exactly(:target, :value)
        expect(write_a[:blocks][:target][:reachable]).to be_nil
        expect(children(write_a, :target).size).to eq(1)

        expect(local_variable_target_node2[:kind]).to eq(:local_variable_target)
        expect(local_variable_target_node2[:line]).to eql(9)
        expect(local_variable_target_node2[:fields].compact.size).to eq(1)
        expect(local_variable_target_node2[:fields].fetch(:variable)).to eql(a_definition.fetch(:id))
        expect(populated_blocks(local_variable_target_node2)).to be_empty
        expect(write_a[:blocks][:value][:reachable]).to be_nil
        expect(children(write_a, :value).size).to eq(1)

        expect(call_node[:kind]).to eq(:call)
        expect(call_node[:line]).to eql(9)
        expect(call_node[:fields].compact.size).to eq(6)
        expect(call_node[:fields].fetch(:name)).to eq(:f)
        expect(call_node[:fields].fetch(:safe_navigation)).to be(false)
        expect(call_node[:fields].fetch(:forwarding)).to be(false)
        expect(call_node[:fields].fetch(:attribute_write)).to be(false)
        expect(call_node[:fields].fetch(:callee)).to eql(f_method.fetch(:id))
        expect(call_node[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(call_node)).to be_empty
      end
    end
  end
end
