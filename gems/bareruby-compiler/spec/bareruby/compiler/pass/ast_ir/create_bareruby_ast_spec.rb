# frozen_string_literal: true

require "tmpdir"
require_relative "../../../../support/brast_tree"

# Long examples keep all checks for one input together so the compiler runs once per input.
RSpec.describe BareRuby::Compiler::Pass::ASTIR::CreateBareRubyAST do
  include BrastTree

  describe "#run" do
    subject(:tree) { described_class.new("main.rb").run.result.to_tree }

    around { |example| Dir.mktmpdir { |directory| Dir.chdir(directory) { example.run } } }

    before { File.write("main.rb", source) }

    let(:program) { children(tree, :programs).fetch(0) }
    let(:scope) { children(program, :scope).fetch(0) }
    let(:statements) { children(scope, :body) }
    let(:variable_definitions) { children(scope, :variables) }
    let(:self_definition) { variable_definitions.fetch(0) }

    let(:true_kind) { true.to_s.to_sym }
    let(:false_kind) { false.to_s.to_sym }

    context "with an empty source" do
      let(:source) { "" }

      it do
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
        expect(variable_definitions.size).to eq(1)

        expect(self_definition[:kind]).to eq(:variable_definition)
        expect(self_definition[:line]).to be_nil
        expect(self_definition[:fields].compact.size).to eq(1)
        expect(self_definition[:fields].fetch(:name)).to eq(:self)
        expect(populated_blocks(self_definition)).to be_empty
        expect(statements).to be_empty
      end
    end

    context "with nil" do
      let(:source) { "nil" }
      let(:nil_node) { statements.fetch(0) }

      it do
        expect(variable_definitions.size).to eq(1)

        expect(self_definition[:kind]).to eq(:variable_definition)
        expect(self_definition[:line]).to be_nil
        expect(self_definition[:fields].compact.size).to eq(1)
        expect(self_definition[:fields].fetch(:name)).to eq(:self)
        expect(populated_blocks(self_definition)).to be_empty
        expect(statements.size).to eq(1)

        expect(nil_node[:kind]).to eq(:nil)
        expect(nil_node[:line]).to eql(1)
        expect(nil_node[:fields].compact).to be_empty
        expect(populated_blocks(nil_node)).to be_empty
      end
    end

    context "with true" do
      let(:source) { "true" }
      let(:true_kind_node) { statements.fetch(0) }

      it do
        expect(variable_definitions.size).to eq(1)

        expect(self_definition[:kind]).to eq(:variable_definition)
        expect(self_definition[:line]).to be_nil
        expect(self_definition[:fields].compact.size).to eq(1)
        expect(self_definition[:fields].fetch(:name)).to eq(:self)
        expect(populated_blocks(self_definition)).to be_empty
        expect(statements.size).to eq(1)

        expect(true_kind_node[:kind]).to eq(true_kind)
        expect(true_kind_node[:line]).to eql(1)
        expect(true_kind_node[:fields].compact).to be_empty
        expect(populated_blocks(true_kind_node)).to be_empty
      end
    end

    context "with false" do
      let(:source) { "false" }
      let(:false_kind_node) { statements.fetch(0) }

      it do
        expect(variable_definitions.size).to eq(1)

        expect(self_definition[:kind]).to eq(:variable_definition)
        expect(self_definition[:line]).to be_nil
        expect(self_definition[:fields].compact.size).to eq(1)
        expect(self_definition[:fields].fetch(:name)).to eq(:self)
        expect(populated_blocks(self_definition)).to be_empty
        expect(statements.size).to eq(1)

        expect(false_kind_node[:kind]).to eq(false_kind)
        expect(false_kind_node[:line]).to eql(1)
        expect(false_kind_node[:fields].compact).to be_empty
        expect(populated_blocks(false_kind_node)).to be_empty
      end
    end

    context "with an integer literal" do
      let(:source) { "1_000" }
      let(:integer_node) { statements.fetch(0) }

      it do
        expect(variable_definitions.size).to eq(1)

        expect(self_definition[:kind]).to eq(:variable_definition)
        expect(self_definition[:line]).to be_nil
        expect(self_definition[:fields].compact.size).to eq(1)
        expect(self_definition[:fields].fetch(:name)).to eq(:self)
        expect(populated_blocks(self_definition)).to be_empty
        expect(statements.size).to eq(1)

        expect(integer_node[:kind]).to eq(:integer)
        expect(integer_node[:line]).to eql(1)
        expect(integer_node[:fields].compact.size).to eq(1)
        expect(integer_node[:fields].fetch(:value)).to eql(1_000)
        expect(populated_blocks(integer_node)).to be_empty
      end
    end

    context "with a float literal" do
      let(:source) { "1_000.5" }
      let(:float_node) { statements.fetch(0) }

      it do
        expect(variable_definitions.size).to eq(1)

        expect(self_definition[:kind]).to eq(:variable_definition)
        expect(self_definition[:line]).to be_nil
        expect(self_definition[:fields].compact.size).to eq(1)
        expect(self_definition[:fields].fetch(:name)).to eq(:self)
        expect(populated_blocks(self_definition)).to be_empty
        expect(statements.size).to eq(1)

        expect(float_node[:kind]).to eq(:float)
        expect(float_node[:line]).to eql(1)
        expect(float_node[:fields].compact.size).to eq(1)
        expect(float_node[:fields].fetch(:value)).to eq("1000.5")
        expect(populated_blocks(float_node)).to be_empty
      end
    end

    context "with a string literal" do
      let(:source) { '"a\n"' }
      let(:string_node) { statements.fetch(0) }

      it do
        expect(variable_definitions.size).to eq(1)

        expect(self_definition[:kind]).to eq(:variable_definition)
        expect(self_definition[:line]).to be_nil
        expect(self_definition[:fields].compact.size).to eq(1)
        expect(self_definition[:fields].fetch(:name)).to eq(:self)
        expect(populated_blocks(self_definition)).to be_empty
        expect(statements.size).to eq(1)

        expect(string_node[:kind]).to eq(:string)
        expect(string_node[:line]).to eql(1)
        expect(string_node[:fields].compact.size).to eq(1)
        expect(string_node[:fields].fetch(:value)).to eq("a\n")
        expect(populated_blocks(string_node)).to be_empty
      end
    end

    context "with a symbol literal" do
      let(:source) { ":a" }
      let(:symbol_node) { statements.fetch(0) }

      it do
        expect(variable_definitions.size).to eq(1)

        expect(self_definition[:kind]).to eq(:variable_definition)
        expect(self_definition[:line]).to be_nil
        expect(self_definition[:fields].compact.size).to eq(1)
        expect(self_definition[:fields].fetch(:name)).to eq(:self)
        expect(populated_blocks(self_definition)).to be_empty
        expect(statements.size).to eq(1)

        expect(symbol_node[:kind]).to eq(:symbol)
        expect(symbol_node[:line]).to eql(1)
        expect(symbol_node[:fields].compact.size).to eq(1)
        expect(symbol_node[:fields].fetch(:value)).to eq(:a)
        expect(populated_blocks(symbol_node)).to be_empty
      end
    end

    context "with statements on two lines" do
      let(:source) { <<~RUBY }
        1
        2
      RUBY

      let(:integer_node) { statements.fetch(0) }
      let(:integer_node2) { statements.fetch(1) }

      it do
        expect(variable_definitions.size).to eq(1)

        expect(self_definition[:kind]).to eq(:variable_definition)
        expect(self_definition[:line]).to be_nil
        expect(self_definition[:fields].compact.size).to eq(1)
        expect(self_definition[:fields].fetch(:name)).to eq(:self)
        expect(populated_blocks(self_definition)).to be_empty
        expect(statements.size).to eq(2)

        expect(integer_node[:kind]).to eq(:integer)
        expect(integer_node[:line]).to eql(1)
        expect(integer_node[:fields].compact.size).to eq(1)
        expect(integer_node[:fields].fetch(:value)).to eql(1)
        expect(populated_blocks(integer_node)).to be_empty

        expect(integer_node2[:kind]).to eq(:integer)
        expect(integer_node2[:line]).to eql(2)
        expect(integer_node2[:fields].compact.size).to eq(1)
        expect(integer_node2[:fields].fetch(:value)).to eql(2)
        expect(populated_blocks(integer_node2)).to be_empty
      end
    end

    context "with an assignment to a local variable and a read of it" do
      let(:source) { <<~RUBY }
        x = 1
        x
      RUBY

      let(:x_definition) { variable_definitions.fetch(1) }
      let(:write_node) { statements.fetch(0) }
      let(:local_variable_target_node) { children(write_node, :target).fetch(0) }
      let(:integer_node) { children(write_node, :value).fetch(0) }
      let(:local_variable_read_node) { statements.fetch(1) }

      it do # rubocop:disable Metrics/BlockLength
        expect(variable_definitions.size).to eq(2)

        expect(self_definition[:kind]).to eq(:variable_definition)
        expect(self_definition[:line]).to be_nil
        expect(self_definition[:fields].compact.size).to eq(1)
        expect(self_definition[:fields].fetch(:name)).to eq(:self)
        expect(populated_blocks(self_definition)).to be_empty

        expect(x_definition[:kind]).to eq(:variable_definition)
        expect(x_definition[:line]).to be_nil
        expect(x_definition[:fields].compact.size).to eq(1)
        expect(x_definition[:fields].fetch(:name)).to eq(:x)
        expect(populated_blocks(x_definition)).to be_empty
        expect(statements.size).to eq(2)

        expect(write_node[:kind]).to eq(:write)
        expect(write_node[:line]).to eql(1)
        expect(write_node[:fields].compact).to be_empty
        expect(populated_blocks(write_node).keys).to contain_exactly(:target, :value)
        expect(write_node[:blocks][:target][:reachable]).to be_nil
        expect(children(write_node, :target).size).to eq(1)

        expect(local_variable_target_node[:kind]).to eq(:local_variable_target)
        expect(local_variable_target_node[:line]).to eql(1)
        expect(local_variable_target_node[:fields].compact.size).to eq(1)
        expect(local_variable_target_node[:fields].fetch(:variable)).to eql(x_definition.fetch(:id))
        expect(populated_blocks(local_variable_target_node)).to be_empty
        expect(write_node[:blocks][:value][:reachable]).to be_nil
        expect(children(write_node, :value).size).to eq(1)

        expect(integer_node[:kind]).to eq(:integer)
        expect(integer_node[:line]).to eql(1)
        expect(integer_node[:fields].compact.size).to eq(1)
        expect(integer_node[:fields].fetch(:value)).to eql(1)
        expect(populated_blocks(integer_node)).to be_empty

        expect(local_variable_read_node[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node[:line]).to eql(2)
        expect(local_variable_read_node[:fields].compact.size).to eq(1)
        expect(local_variable_read_node[:fields].fetch(:variable)).to eql(x_definition.fetch(:id))
        expect(populated_blocks(local_variable_read_node)).to be_empty
      end
    end

    context "with assignments to two local variables" do
      let(:source) { <<~RUBY }
        x = 1
        y = x
      RUBY

      let(:x_definition) { variable_definitions.fetch(1) }
      let(:y_definition) { variable_definitions.fetch(2) }
      let(:write_node) { statements.fetch(0) }
      let(:local_variable_target_node) { children(write_node, :target).fetch(0) }
      let(:integer_node) { children(write_node, :value).fetch(0) }
      let(:write_node2) { statements.fetch(1) }
      let(:local_variable_target_node2) { children(write_node2, :target).fetch(0) }
      let(:local_variable_read_node) { children(write_node2, :value).fetch(0) }

      it do # rubocop:disable Metrics/BlockLength
        expect(variable_definitions.size).to eq(3)

        expect(self_definition[:kind]).to eq(:variable_definition)
        expect(self_definition[:line]).to be_nil
        expect(self_definition[:fields].compact.size).to eq(1)
        expect(self_definition[:fields].fetch(:name)).to eq(:self)
        expect(populated_blocks(self_definition)).to be_empty

        expect(x_definition[:kind]).to eq(:variable_definition)
        expect(x_definition[:line]).to be_nil
        expect(x_definition[:fields].compact.size).to eq(1)
        expect(x_definition[:fields].fetch(:name)).to eq(:x)
        expect(populated_blocks(x_definition)).to be_empty

        expect(y_definition[:kind]).to eq(:variable_definition)
        expect(y_definition[:line]).to be_nil
        expect(y_definition[:fields].compact.size).to eq(1)
        expect(y_definition[:fields].fetch(:name)).to eq(:y)
        expect(populated_blocks(y_definition)).to be_empty
        expect(statements.size).to eq(2)

        expect(write_node[:kind]).to eq(:write)
        expect(write_node[:line]).to eql(1)
        expect(write_node[:fields].compact).to be_empty
        expect(populated_blocks(write_node).keys).to contain_exactly(:target, :value)
        expect(write_node[:blocks][:target][:reachable]).to be_nil
        expect(children(write_node, :target).size).to eq(1)

        expect(local_variable_target_node[:kind]).to eq(:local_variable_target)
        expect(local_variable_target_node[:line]).to eql(1)
        expect(local_variable_target_node[:fields].compact.size).to eq(1)
        expect(local_variable_target_node[:fields].fetch(:variable)).to eql(x_definition.fetch(:id))
        expect(populated_blocks(local_variable_target_node)).to be_empty
        expect(write_node[:blocks][:value][:reachable]).to be_nil
        expect(children(write_node, :value).size).to eq(1)

        expect(integer_node[:kind]).to eq(:integer)
        expect(integer_node[:line]).to eql(1)
        expect(integer_node[:fields].compact.size).to eq(1)
        expect(integer_node[:fields].fetch(:value)).to eql(1)
        expect(populated_blocks(integer_node)).to be_empty

        expect(write_node2[:kind]).to eq(:write)
        expect(write_node2[:line]).to eql(2)
        expect(write_node2[:fields].compact).to be_empty
        expect(populated_blocks(write_node2).keys).to contain_exactly(:target, :value)
        expect(write_node2[:blocks][:target][:reachable]).to be_nil
        expect(children(write_node2, :target).size).to eq(1)

        expect(local_variable_target_node2[:kind]).to eq(:local_variable_target)
        expect(local_variable_target_node2[:line]).to eql(2)
        expect(local_variable_target_node2[:fields].compact.size).to eq(1)
        expect(local_variable_target_node2[:fields].fetch(:variable)).to eql(y_definition.fetch(:id))
        expect(populated_blocks(local_variable_target_node2)).to be_empty
        expect(write_node2[:blocks][:value][:reachable]).to be_nil
        expect(children(write_node2, :value).size).to eq(1)

        expect(local_variable_read_node[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node[:line]).to eql(2)
        expect(local_variable_read_node[:fields].compact.size).to eq(1)
        expect(local_variable_read_node[:fields].fetch(:variable)).to eql(x_definition.fetch(:id))
        expect(populated_blocks(local_variable_read_node)).to be_empty
      end
    end

    context "with an operator assignment to a local variable" do
      let(:source) { "x += 1" }
      let(:x_definition) { variable_definitions.fetch(1) }

      let(:operator_write_node) { statements.fetch(0) }
      let(:local_variable_target_node) { children(operator_write_node, :target).fetch(0) }
      let(:integer_node) { children(operator_write_node, :value).fetch(0) }

      it do # rubocop:disable Metrics/BlockLength
        expect(variable_definitions.size).to eq(2)

        expect(self_definition[:kind]).to eq(:variable_definition)
        expect(self_definition[:line]).to be_nil
        expect(self_definition[:fields].compact.size).to eq(1)
        expect(self_definition[:fields].fetch(:name)).to eq(:self)
        expect(populated_blocks(self_definition)).to be_empty

        expect(x_definition[:kind]).to eq(:variable_definition)
        expect(x_definition[:line]).to be_nil
        expect(x_definition[:fields].compact.size).to eq(1)
        expect(x_definition[:fields].fetch(:name)).to eq(:x)
        expect(populated_blocks(x_definition)).to be_empty
        expect(statements.size).to eq(1)

        expect(operator_write_node[:kind]).to eq(:operator_write)
        expect(operator_write_node[:line]).to eql(1)
        expect(operator_write_node[:fields].compact.size).to eq(1)
        expect(operator_write_node[:fields].fetch(:binary_operator)).to eq(:+)
        expect(populated_blocks(operator_write_node).keys).to contain_exactly(:target, :value)
        expect(operator_write_node[:blocks][:target][:reachable]).to be_nil
        expect(children(operator_write_node, :target).size).to eq(1)

        expect(local_variable_target_node[:kind]).to eq(:local_variable_target)
        expect(local_variable_target_node[:line]).to eql(1)
        expect(local_variable_target_node[:fields].compact.size).to eq(1)
        expect(local_variable_target_node[:fields].fetch(:variable)).to eql(x_definition.fetch(:id))
        expect(populated_blocks(local_variable_target_node)).to be_empty
        expect(operator_write_node[:blocks][:value][:reachable]).to be_nil
        expect(children(operator_write_node, :value).size).to eq(1)

        expect(integer_node[:kind]).to eq(:integer)
        expect(integer_node[:line]).to eql(1)
        expect(integer_node[:fields].compact.size).to eq(1)
        expect(integer_node[:fields].fetch(:value)).to eql(1)
        expect(populated_blocks(integer_node)).to be_empty
      end
    end

    context "with an or-assignment to a local variable" do
      let(:source) { "x ||= 1" }
      let(:x_definition) { variable_definitions.fetch(1) }

      let(:or_write_node) { statements.fetch(0) }
      let(:local_variable_target_node) { children(or_write_node, :target).fetch(0) }
      let(:integer_node) { children(or_write_node, :value).fetch(0) }

      it do # rubocop:disable Metrics/BlockLength
        expect(variable_definitions.size).to eq(2)

        expect(self_definition[:kind]).to eq(:variable_definition)
        expect(self_definition[:line]).to be_nil
        expect(self_definition[:fields].compact.size).to eq(1)
        expect(self_definition[:fields].fetch(:name)).to eq(:self)
        expect(populated_blocks(self_definition)).to be_empty

        expect(x_definition[:kind]).to eq(:variable_definition)
        expect(x_definition[:line]).to be_nil
        expect(x_definition[:fields].compact.size).to eq(1)
        expect(x_definition[:fields].fetch(:name)).to eq(:x)
        expect(populated_blocks(x_definition)).to be_empty
        expect(statements.size).to eq(1)

        expect(or_write_node[:kind]).to eq(:or_write)
        expect(or_write_node[:line]).to eql(1)
        expect(or_write_node[:fields].compact).to be_empty
        expect(populated_blocks(or_write_node).keys).to contain_exactly(:target, :value)
        expect(or_write_node[:blocks][:target][:reachable]).to be_nil
        expect(children(or_write_node, :target).size).to eq(1)

        expect(local_variable_target_node[:kind]).to eq(:local_variable_target)
        expect(local_variable_target_node[:line]).to eql(1)
        expect(local_variable_target_node[:fields].compact.size).to eq(1)
        expect(local_variable_target_node[:fields].fetch(:variable)).to eql(x_definition.fetch(:id))
        expect(populated_blocks(local_variable_target_node)).to be_empty
        expect(or_write_node[:blocks][:value][:reachable]).to be_nil
        expect(children(or_write_node, :value).size).to eq(1)

        expect(integer_node[:kind]).to eq(:integer)
        expect(integer_node[:line]).to eql(1)
        expect(integer_node[:fields].compact.size).to eq(1)
        expect(integer_node[:fields].fetch(:value)).to eql(1)
        expect(populated_blocks(integer_node)).to be_empty
      end
    end

    context "with an and-assignment to a local variable" do
      let(:source) { "x &&= 1" }
      let(:x_definition) { variable_definitions.fetch(1) }

      let(:and_write_node) { statements.fetch(0) }
      let(:local_variable_target_node) { children(and_write_node, :target).fetch(0) }
      let(:integer_node) { children(and_write_node, :value).fetch(0) }

      it do # rubocop:disable Metrics/BlockLength
        expect(variable_definitions.size).to eq(2)

        expect(self_definition[:kind]).to eq(:variable_definition)
        expect(self_definition[:line]).to be_nil
        expect(self_definition[:fields].compact.size).to eq(1)
        expect(self_definition[:fields].fetch(:name)).to eq(:self)
        expect(populated_blocks(self_definition)).to be_empty

        expect(x_definition[:kind]).to eq(:variable_definition)
        expect(x_definition[:line]).to be_nil
        expect(x_definition[:fields].compact.size).to eq(1)
        expect(x_definition[:fields].fetch(:name)).to eq(:x)
        expect(populated_blocks(x_definition)).to be_empty
        expect(statements.size).to eq(1)

        expect(and_write_node[:kind]).to eq(:and_write)
        expect(and_write_node[:line]).to eql(1)
        expect(and_write_node[:fields].compact).to be_empty
        expect(populated_blocks(and_write_node).keys).to contain_exactly(:target, :value)
        expect(and_write_node[:blocks][:target][:reachable]).to be_nil
        expect(children(and_write_node, :target).size).to eq(1)

        expect(local_variable_target_node[:kind]).to eq(:local_variable_target)
        expect(local_variable_target_node[:line]).to eql(1)
        expect(local_variable_target_node[:fields].compact.size).to eq(1)
        expect(local_variable_target_node[:fields].fetch(:variable)).to eql(x_definition.fetch(:id))
        expect(populated_blocks(local_variable_target_node)).to be_empty
        expect(and_write_node[:blocks][:value][:reachable]).to be_nil
        expect(children(and_write_node, :value).size).to eq(1)

        expect(integer_node[:kind]).to eq(:integer)
        expect(integer_node[:line]).to eql(1)
        expect(integer_node[:fields].compact.size).to eq(1)
        expect(integer_node[:fields].fetch(:value)).to eql(1)
        expect(populated_blocks(integer_node)).to be_empty
      end
    end

    context "with a call without a receiver or arguments" do
      let(:source) { "m" }
      let(:call_node) { statements.fetch(0) }

      it do
        expect(variable_definitions.size).to eq(1)

        expect(self_definition[:kind]).to eq(:variable_definition)
        expect(self_definition[:line]).to be_nil
        expect(self_definition[:fields].compact.size).to eq(1)
        expect(self_definition[:fields].fetch(:name)).to eq(:self)
        expect(populated_blocks(self_definition)).to be_empty
        expect(statements.size).to eq(1)

        expect(call_node[:kind]).to eq(:call)
        expect(call_node[:line]).to eql(1)
        expect(call_node[:fields].compact.size).to eq(4)
        expect(call_node[:fields].fetch(:name)).to eq(:m)
        expect(call_node[:fields].fetch(:safe_navigation)).to be(false)
        expect(call_node[:fields].fetch(:forwarding)).to be(false)
        expect(call_node[:fields].fetch(:attribute_write)).to be(false)
        expect(populated_blocks(call_node)).to be_empty
      end
    end

    context "with a call with positional arguments" do
      let(:source) { "m 1, 2" }
      let(:call_node) { statements.fetch(0) }
      let(:argument_node) { children(call_node, :arguments).fetch(0) }
      let(:integer_node) { children(argument_node, :value).fetch(0) }
      let(:argument_node2) { children(call_node, :arguments).fetch(1) }
      let(:integer_node2) { children(argument_node2, :value).fetch(0) }

      it do # rubocop:disable Metrics/BlockLength
        expect(variable_definitions.size).to eq(1)

        expect(self_definition[:kind]).to eq(:variable_definition)
        expect(self_definition[:line]).to be_nil
        expect(self_definition[:fields].compact.size).to eq(1)
        expect(self_definition[:fields].fetch(:name)).to eq(:self)
        expect(populated_blocks(self_definition)).to be_empty
        expect(statements.size).to eq(1)

        expect(call_node[:kind]).to eq(:call)
        expect(call_node[:line]).to eql(1)
        expect(call_node[:fields].compact.size).to eq(4)
        expect(call_node[:fields].fetch(:name)).to eq(:m)
        expect(call_node[:fields].fetch(:safe_navigation)).to be(false)
        expect(call_node[:fields].fetch(:forwarding)).to be(false)
        expect(call_node[:fields].fetch(:attribute_write)).to be(false)
        expect(populated_blocks(call_node).keys).to contain_exactly(:arguments)
        expect(call_node[:blocks][:arguments][:reachable]).to be_nil
        expect(children(call_node, :arguments).size).to eq(2)

        expect(argument_node[:kind]).to eq(:argument)
        expect(argument_node[:line]).to eql(1)
        expect(argument_node[:fields].compact).to be_empty
        expect(populated_blocks(argument_node).keys).to contain_exactly(:value)
        expect(argument_node[:blocks][:value][:reachable]).to be_nil
        expect(children(argument_node, :value).size).to eq(1)

        expect(integer_node[:kind]).to eq(:integer)
        expect(integer_node[:line]).to eql(1)
        expect(integer_node[:fields].compact.size).to eq(1)
        expect(integer_node[:fields].fetch(:value)).to eql(1)
        expect(populated_blocks(integer_node)).to be_empty

        expect(argument_node2[:kind]).to eq(:argument)
        expect(argument_node2[:line]).to eql(1)
        expect(argument_node2[:fields].compact).to be_empty
        expect(populated_blocks(argument_node2).keys).to contain_exactly(:value)
        expect(argument_node2[:blocks][:value][:reachable]).to be_nil
        expect(children(argument_node2, :value).size).to eq(1)

        expect(integer_node2[:kind]).to eq(:integer)
        expect(integer_node2[:line]).to eql(1)
        expect(integer_node2[:fields].compact.size).to eq(1)
        expect(integer_node2[:fields].fetch(:value)).to eql(2)
        expect(populated_blocks(integer_node2)).to be_empty
      end
    end

    context "with a call with a receiver" do
      let(:source) { "1.m(2)" }
      let(:call_node) { statements.fetch(0) }
      let(:integer_node) { children(call_node, :receiver).fetch(0) }
      let(:argument_node) { children(call_node, :arguments).fetch(0) }
      let(:integer_node2) { children(argument_node, :value).fetch(0) }

      it do # rubocop:disable Metrics/BlockLength
        expect(variable_definitions.size).to eq(1)

        expect(self_definition[:kind]).to eq(:variable_definition)
        expect(self_definition[:line]).to be_nil
        expect(self_definition[:fields].compact.size).to eq(1)
        expect(self_definition[:fields].fetch(:name)).to eq(:self)
        expect(populated_blocks(self_definition)).to be_empty
        expect(statements.size).to eq(1)

        expect(call_node[:kind]).to eq(:call)
        expect(call_node[:line]).to eql(1)
        expect(call_node[:fields].compact.size).to eq(4)
        expect(call_node[:fields].fetch(:name)).to eq(:m)
        expect(call_node[:fields].fetch(:safe_navigation)).to be(false)
        expect(call_node[:fields].fetch(:forwarding)).to be(false)
        expect(call_node[:fields].fetch(:attribute_write)).to be(false)
        expect(populated_blocks(call_node).keys).to contain_exactly(:receiver, :arguments)
        expect(call_node[:blocks][:receiver][:reachable]).to be_nil
        expect(children(call_node, :receiver).size).to eq(1)

        expect(integer_node[:kind]).to eq(:integer)
        expect(integer_node[:line]).to eql(1)
        expect(integer_node[:fields].compact.size).to eq(1)
        expect(integer_node[:fields].fetch(:value)).to eql(1)
        expect(populated_blocks(integer_node)).to be_empty
        expect(call_node[:blocks][:arguments][:reachable]).to be_nil
        expect(children(call_node, :arguments).size).to eq(1)

        expect(argument_node[:kind]).to eq(:argument)
        expect(argument_node[:line]).to eql(1)
        expect(argument_node[:fields].compact).to be_empty
        expect(populated_blocks(argument_node).keys).to contain_exactly(:value)
        expect(argument_node[:blocks][:value][:reachable]).to be_nil
        expect(children(argument_node, :value).size).to eq(1)

        expect(integer_node2[:kind]).to eq(:integer)
        expect(integer_node2[:line]).to eql(1)
        expect(integer_node2[:fields].compact.size).to eq(1)
        expect(integer_node2[:fields].fetch(:value)).to eql(2)
        expect(populated_blocks(integer_node2)).to be_empty
      end
    end

    context "with a binary operator" do
      let(:source) { "1 + 2" }
      let(:call_node) { statements.fetch(0) }
      let(:integer_node) { children(call_node, :receiver).fetch(0) }
      let(:argument_node) { children(call_node, :arguments).fetch(0) }
      let(:integer_node2) { children(argument_node, :value).fetch(0) }

      it do # rubocop:disable Metrics/BlockLength
        expect(variable_definitions.size).to eq(1)

        expect(self_definition[:kind]).to eq(:variable_definition)
        expect(self_definition[:line]).to be_nil
        expect(self_definition[:fields].compact.size).to eq(1)
        expect(self_definition[:fields].fetch(:name)).to eq(:self)
        expect(populated_blocks(self_definition)).to be_empty
        expect(statements.size).to eq(1)

        expect(call_node[:kind]).to eq(:call)
        expect(call_node[:line]).to eql(1)
        expect(call_node[:fields].compact.size).to eq(4)
        expect(call_node[:fields].fetch(:name)).to eq(:+)
        expect(call_node[:fields].fetch(:safe_navigation)).to be(false)
        expect(call_node[:fields].fetch(:forwarding)).to be(false)
        expect(call_node[:fields].fetch(:attribute_write)).to be(false)
        expect(populated_blocks(call_node).keys).to contain_exactly(:receiver, :arguments)
        expect(call_node[:blocks][:receiver][:reachable]).to be_nil
        expect(children(call_node, :receiver).size).to eq(1)

        expect(integer_node[:kind]).to eq(:integer)
        expect(integer_node[:line]).to eql(1)
        expect(integer_node[:fields].compact.size).to eq(1)
        expect(integer_node[:fields].fetch(:value)).to eql(1)
        expect(populated_blocks(integer_node)).to be_empty
        expect(call_node[:blocks][:arguments][:reachable]).to be_nil
        expect(children(call_node, :arguments).size).to eq(1)

        expect(argument_node[:kind]).to eq(:argument)
        expect(argument_node[:line]).to eql(1)
        expect(argument_node[:fields].compact).to be_empty
        expect(populated_blocks(argument_node).keys).to contain_exactly(:value)
        expect(argument_node[:blocks][:value][:reachable]).to be_nil
        expect(children(argument_node, :value).size).to eq(1)

        expect(integer_node2[:kind]).to eq(:integer)
        expect(integer_node2[:line]).to eql(1)
        expect(integer_node2[:fields].compact.size).to eq(1)
        expect(integer_node2[:fields].fetch(:value)).to eql(2)
        expect(populated_blocks(integer_node2)).to be_empty
      end
    end

    context "with a safe navigation call" do
      let(:source) { "1&.m" }
      let(:call_node) { statements.fetch(0) }
      let(:integer_node) { children(call_node, :receiver).fetch(0) }

      it do
        expect(variable_definitions.size).to eq(1)

        expect(self_definition[:kind]).to eq(:variable_definition)
        expect(self_definition[:line]).to be_nil
        expect(self_definition[:fields].compact.size).to eq(1)
        expect(self_definition[:fields].fetch(:name)).to eq(:self)
        expect(populated_blocks(self_definition)).to be_empty
        expect(statements.size).to eq(1)

        expect(call_node[:kind]).to eq(:call)
        expect(call_node[:line]).to eql(1)
        expect(call_node[:fields].compact.size).to eq(4)
        expect(call_node[:fields].fetch(:name)).to eq(:m)
        expect(call_node[:fields].fetch(:safe_navigation)).to be(true)
        expect(call_node[:fields].fetch(:forwarding)).to be(false)
        expect(call_node[:fields].fetch(:attribute_write)).to be(false)
        expect(populated_blocks(call_node).keys).to contain_exactly(:receiver)
        expect(call_node[:blocks][:receiver][:reachable]).to be_nil
        expect(children(call_node, :receiver).size).to eq(1)

        expect(integer_node[:kind]).to eq(:integer)
        expect(integer_node[:line]).to eql(1)
        expect(integer_node[:fields].compact.size).to eq(1)
        expect(integer_node[:fields].fetch(:value)).to eql(1)
        expect(populated_blocks(integer_node)).to be_empty
      end
    end

    context "with a call with a positional and a keyword argument" do
      let(:source) { "m(1, a: 2)" }
      let(:call_node) { statements.fetch(0) }
      let(:argument_node) { children(call_node, :arguments).fetch(0) }
      let(:integer_node) { children(argument_node, :value).fetch(0) }
      let(:argument_node2) { children(call_node, :arguments).fetch(1) }
      let(:integer_node2) { children(argument_node2, :value).fetch(0) }

      it do # rubocop:disable Metrics/BlockLength
        expect(variable_definitions.size).to eq(1)

        expect(self_definition[:kind]).to eq(:variable_definition)
        expect(self_definition[:line]).to be_nil
        expect(self_definition[:fields].compact.size).to eq(1)
        expect(self_definition[:fields].fetch(:name)).to eq(:self)
        expect(populated_blocks(self_definition)).to be_empty
        expect(statements.size).to eq(1)

        expect(call_node[:kind]).to eq(:call)
        expect(call_node[:line]).to eql(1)
        expect(call_node[:fields].compact.size).to eq(4)
        expect(call_node[:fields].fetch(:name)).to eq(:m)
        expect(call_node[:fields].fetch(:safe_navigation)).to be(false)
        expect(call_node[:fields].fetch(:forwarding)).to be(false)
        expect(call_node[:fields].fetch(:attribute_write)).to be(false)
        expect(populated_blocks(call_node).keys).to contain_exactly(:arguments)
        expect(call_node[:blocks][:arguments][:reachable]).to be_nil
        expect(children(call_node, :arguments).size).to eq(2)

        expect(argument_node[:kind]).to eq(:argument)
        expect(argument_node[:line]).to eql(1)
        expect(argument_node[:fields].compact).to be_empty
        expect(populated_blocks(argument_node).keys).to contain_exactly(:value)
        expect(argument_node[:blocks][:value][:reachable]).to be_nil
        expect(children(argument_node, :value).size).to eq(1)

        expect(integer_node[:kind]).to eq(:integer)
        expect(integer_node[:line]).to eql(1)
        expect(integer_node[:fields].compact.size).to eq(1)
        expect(integer_node[:fields].fetch(:value)).to eql(1)
        expect(populated_blocks(integer_node)).to be_empty

        expect(argument_node2[:kind]).to eq(:argument)
        expect(argument_node2[:line]).to eql(1)
        expect(argument_node2[:fields].compact.size).to eq(1)
        expect(argument_node2[:fields].fetch(:name)).to eq(:a)
        expect(populated_blocks(argument_node2).keys).to contain_exactly(:value)
        expect(argument_node2[:blocks][:value][:reachable]).to be_nil
        expect(children(argument_node2, :value).size).to eq(1)

        expect(integer_node2[:kind]).to eq(:integer)
        expect(integer_node2[:line]).to eql(1)
        expect(integer_node2[:fields].compact.size).to eq(1)
        expect(integer_node2[:fields].fetch(:value)).to eql(2)
        expect(populated_blocks(integer_node2)).to be_empty
      end
    end
    context "with a string with interpolated statements and an instance variable" do
      let(:source) { <<~'RUBY' }
        "a#{1}b#@x"
      RUBY

      let(:interpolated_string_node) { statements.fetch(0) }
      let(:string_node) { children(interpolated_string_node, :parts).fetch(0) }
      let(:embedded_statements_node) { children(interpolated_string_node, :parts).fetch(1) }
      let(:integer_node) { children(embedded_statements_node, :body).fetch(0) }
      let(:string_node2) { children(interpolated_string_node, :parts).fetch(2) }
      let(:instance_variable_read_node) { children(interpolated_string_node, :parts).fetch(3) }

      it do # rubocop:disable Metrics/BlockLength
        expect(variable_definitions.size).to eq(1)

        expect(self_definition[:kind]).to eq(:variable_definition)
        expect(self_definition[:line]).to be_nil
        expect(self_definition[:fields].compact.size).to eq(1)
        expect(self_definition[:fields].fetch(:name)).to eq(:self)
        expect(populated_blocks(self_definition)).to be_empty
        expect(statements.size).to eq(1)

        expect(interpolated_string_node[:kind]).to eq(:interpolated_string)
        expect(interpolated_string_node[:line]).to eql(1)
        expect(interpolated_string_node[:fields].compact).to be_empty
        expect(populated_blocks(interpolated_string_node).keys).to contain_exactly(:parts)
        expect(interpolated_string_node[:blocks][:parts][:reachable]).to be_nil
        expect(children(interpolated_string_node, :parts).size).to eq(4)

        expect(string_node[:kind]).to eq(:string)
        expect(string_node[:line]).to eql(1)
        expect(string_node[:fields].compact.size).to eq(1)
        expect(string_node[:fields].fetch(:value)).to eq("a")
        expect(populated_blocks(string_node)).to be_empty

        expect(embedded_statements_node[:kind]).to eq(:embedded_statements)
        expect(embedded_statements_node[:line]).to eql(1)
        expect(embedded_statements_node[:fields].compact).to be_empty
        expect(populated_blocks(embedded_statements_node).keys).to contain_exactly(:body)
        expect(embedded_statements_node[:blocks][:body][:reachable]).to be_nil
        expect(children(embedded_statements_node, :body).size).to eq(1)

        expect(integer_node[:kind]).to eq(:integer)
        expect(integer_node[:line]).to eql(1)
        expect(integer_node[:fields].compact.size).to eq(1)
        expect(integer_node[:fields].fetch(:value)).to eql(1)
        expect(populated_blocks(integer_node)).to be_empty

        expect(string_node2[:kind]).to eq(:string)
        expect(string_node2[:line]).to eql(1)
        expect(string_node2[:fields].compact.size).to eq(1)
        expect(string_node2[:fields].fetch(:value)).to eq("b")
        expect(populated_blocks(string_node2)).to be_empty

        expect(instance_variable_read_node[:kind]).to eq(:instance_variable_read)
        expect(instance_variable_read_node[:line]).to eql(1)
        expect(instance_variable_read_node[:fields].compact.size).to eq(1)
        expect(instance_variable_read_node[:fields].fetch(:name)).to eq(:@x)
        expect(populated_blocks(instance_variable_read_node)).to be_empty
      end
    end

    context "with adjacent string literals" do
      let(:source) { <<~RUBY }
        "a" "b"
      RUBY

      let(:string_node) { statements.fetch(0) }

      it do
        expect(variable_definitions.size).to eq(1)

        expect(self_definition[:kind]).to eq(:variable_definition)
        expect(self_definition[:line]).to be_nil
        expect(self_definition[:fields].compact.size).to eq(1)
        expect(self_definition[:fields].fetch(:name)).to eq(:self)
        expect(populated_blocks(self_definition)).to be_empty
        expect(statements.size).to eq(1)

        expect(string_node[:kind]).to eq(:string)
        expect(string_node[:line]).to eql(1)
        expect(string_node[:fields].compact.size).to eq(1)
        expect(string_node[:fields].fetch(:value)).to eq("ab")
        expect(populated_blocks(string_node)).to be_empty
      end
    end

    context "with adjacent string literals with interpolation" do
      let(:source) { <<~'RUBY' }
        "a" "#{1}"
      RUBY

      let(:interpolated_string_node) { statements.fetch(0) }
      let(:string_node) { children(interpolated_string_node, :parts).fetch(0) }
      let(:embedded_statements_node) { children(interpolated_string_node, :parts).fetch(1) }
      let(:integer_node) { children(embedded_statements_node, :body).fetch(0) }

      it do # rubocop:disable Metrics/BlockLength
        expect(variable_definitions.size).to eq(1)

        expect(self_definition[:kind]).to eq(:variable_definition)
        expect(self_definition[:line]).to be_nil
        expect(self_definition[:fields].compact.size).to eq(1)
        expect(self_definition[:fields].fetch(:name)).to eq(:self)
        expect(populated_blocks(self_definition)).to be_empty
        expect(statements.size).to eq(1)

        expect(interpolated_string_node[:kind]).to eq(:interpolated_string)
        expect(interpolated_string_node[:line]).to eql(1)
        expect(interpolated_string_node[:fields].compact).to be_empty
        expect(populated_blocks(interpolated_string_node).keys).to contain_exactly(:parts)
        expect(interpolated_string_node[:blocks][:parts][:reachable]).to be_nil
        expect(children(interpolated_string_node, :parts).size).to eq(2)

        expect(string_node[:kind]).to eq(:string)
        expect(string_node[:line]).to eql(1)
        expect(string_node[:fields].compact.size).to eq(1)
        expect(string_node[:fields].fetch(:value)).to eq("a")
        expect(populated_blocks(string_node)).to be_empty

        expect(embedded_statements_node[:kind]).to eq(:embedded_statements)
        expect(embedded_statements_node[:line]).to eql(1)
        expect(embedded_statements_node[:fields].compact).to be_empty
        expect(populated_blocks(embedded_statements_node).keys).to contain_exactly(:body)
        expect(embedded_statements_node[:blocks][:body][:reachable]).to be_nil
        expect(children(embedded_statements_node, :body).size).to eq(1)

        expect(integer_node[:kind]).to eq(:integer)
        expect(integer_node[:line]).to eql(1)
        expect(integer_node[:fields].compact.size).to eq(1)
        expect(integer_node[:fields].fetch(:value)).to eql(1)
        expect(populated_blocks(integer_node)).to be_empty
      end
    end

    context "with an array literal" do
      let(:source) { "[1, 2]" }
      let(:array_node) { statements.fetch(0) }
      let(:integer_node) { children(array_node, :elements).fetch(0) }
      let(:integer_node2) { children(array_node, :elements).fetch(1) }

      it do
        expect(variable_definitions.size).to eq(1)

        expect(self_definition[:kind]).to eq(:variable_definition)
        expect(self_definition[:line]).to be_nil
        expect(self_definition[:fields].compact.size).to eq(1)
        expect(self_definition[:fields].fetch(:name)).to eq(:self)
        expect(populated_blocks(self_definition)).to be_empty
        expect(statements.size).to eq(1)

        expect(array_node[:kind]).to eq(:array)
        expect(array_node[:line]).to eql(1)
        expect(array_node[:fields].compact).to be_empty
        expect(populated_blocks(array_node).keys).to contain_exactly(:elements)
        expect(array_node[:blocks][:elements][:reachable]).to be_nil
        expect(children(array_node, :elements).size).to eq(2)

        expect(integer_node[:kind]).to eq(:integer)
        expect(integer_node[:line]).to eql(1)
        expect(integer_node[:fields].compact.size).to eq(1)
        expect(integer_node[:fields].fetch(:value)).to eql(1)
        expect(populated_blocks(integer_node)).to be_empty

        expect(integer_node2[:kind]).to eq(:integer)
        expect(integer_node2[:line]).to eql(1)
        expect(integer_node2[:fields].compact.size).to eq(1)
        expect(integer_node2[:fields].fetch(:value)).to eql(2)
        expect(populated_blocks(integer_node2)).to be_empty
      end
    end

    context "with a range literal" do
      let(:source) { "1..2" }
      let(:range_node) { statements.fetch(0) }
      let(:integer_node) { children(range_node, :left).fetch(0) }
      let(:integer_node2) { children(range_node, :right).fetch(0) }

      it do # rubocop:disable Metrics/BlockLength
        expect(variable_definitions.size).to eq(1)

        expect(self_definition[:kind]).to eq(:variable_definition)
        expect(self_definition[:line]).to be_nil
        expect(self_definition[:fields].compact.size).to eq(1)
        expect(self_definition[:fields].fetch(:name)).to eq(:self)
        expect(populated_blocks(self_definition)).to be_empty
        expect(statements.size).to eq(1)

        expect(range_node[:kind]).to eq(:range)
        expect(range_node[:line]).to eql(1)
        expect(range_node[:fields].compact.size).to eq(1)
        expect(range_node[:fields].fetch(:exclude_end)).to be(false)
        expect(populated_blocks(range_node).keys).to contain_exactly(:left, :right)
        expect(range_node[:blocks][:left][:reachable]).to be_nil
        expect(children(range_node, :left).size).to eq(1)

        expect(integer_node[:kind]).to eq(:integer)
        expect(integer_node[:line]).to eql(1)
        expect(integer_node[:fields].compact.size).to eq(1)
        expect(integer_node[:fields].fetch(:value)).to eql(1)
        expect(populated_blocks(integer_node)).to be_empty
        expect(range_node[:blocks][:right][:reachable]).to be_nil
        expect(children(range_node, :right).size).to eq(1)

        expect(integer_node2[:kind]).to eq(:integer)
        expect(integer_node2[:line]).to eql(1)
        expect(integer_node2[:fields].compact.size).to eq(1)
        expect(integer_node2[:fields].fetch(:value)).to eql(2)
        expect(populated_blocks(integer_node2)).to be_empty
      end
    end

    context "with an endless range literal that excludes its end" do
      let(:source) { "1..." }
      let(:range_node) { statements.fetch(0) }
      let(:integer_node) { children(range_node, :left).fetch(0) }

      it do
        expect(variable_definitions.size).to eq(1)

        expect(self_definition[:kind]).to eq(:variable_definition)
        expect(self_definition[:line]).to be_nil
        expect(self_definition[:fields].compact.size).to eq(1)
        expect(self_definition[:fields].fetch(:name)).to eq(:self)
        expect(populated_blocks(self_definition)).to be_empty
        expect(statements.size).to eq(1)

        expect(range_node[:kind]).to eq(:range)
        expect(range_node[:line]).to eql(1)
        expect(range_node[:fields].compact.size).to eq(1)
        expect(range_node[:fields].fetch(:exclude_end)).to be(true)
        expect(populated_blocks(range_node).keys).to contain_exactly(:left)
        expect(range_node[:blocks][:left][:reachable]).to be_nil
        expect(children(range_node, :left).size).to eq(1)

        expect(integer_node[:kind]).to eq(:integer)
        expect(integer_node[:line]).to eql(1)
        expect(integer_node[:fields].compact.size).to eq(1)
        expect(integer_node[:fields].fetch(:value)).to eql(1)
        expect(populated_blocks(integer_node)).to be_empty
      end
    end

    context "with reads of an instance variable, a class variable and a global variable" do
      let(:source) { <<~RUBY }
        @a
        @@b
        $c
      RUBY

      let(:instance_variable_read_node) { statements.fetch(0) }
      let(:class_variable_read_node) { statements.fetch(1) }
      let(:global_variable_read_node) { statements.fetch(2) }

      it do
        expect(variable_definitions.size).to eq(1)

        expect(self_definition[:kind]).to eq(:variable_definition)
        expect(self_definition[:line]).to be_nil
        expect(self_definition[:fields].compact.size).to eq(1)
        expect(self_definition[:fields].fetch(:name)).to eq(:self)
        expect(populated_blocks(self_definition)).to be_empty
        expect(statements.size).to eq(3)

        expect(instance_variable_read_node[:kind]).to eq(:instance_variable_read)
        expect(instance_variable_read_node[:line]).to eql(1)
        expect(instance_variable_read_node[:fields].compact.size).to eq(1)
        expect(instance_variable_read_node[:fields].fetch(:name)).to eq(:@a)
        expect(populated_blocks(instance_variable_read_node)).to be_empty

        expect(class_variable_read_node[:kind]).to eq(:class_variable_read)
        expect(class_variable_read_node[:line]).to eql(2)
        expect(class_variable_read_node[:fields].compact.size).to eq(1)
        expect(class_variable_read_node[:fields].fetch(:name)).to eq(:@@b)
        expect(populated_blocks(class_variable_read_node)).to be_empty

        expect(global_variable_read_node[:kind]).to eq(:global_variable_read)
        expect(global_variable_read_node[:line]).to eql(3)
        expect(global_variable_read_node[:fields].compact.size).to eq(1)
        expect(global_variable_read_node[:fields].fetch(:name)).to eq(:$c)
        expect(populated_blocks(global_variable_read_node)).to be_empty
      end
    end

    context "with reads of a constant, a qualified constant and a constant from the top level" do
      let(:source) { <<~RUBY }
        A
        A::B
        ::C
      RUBY

      let(:constant_read_node) { statements.fetch(0) }
      let(:constant_read_node2) { statements.fetch(1) }
      let(:constant_read_node3) { children(constant_read_node2, :receiver).fetch(0) }
      let(:constant_read_node4) { statements.fetch(2) }

      it do # rubocop:disable Metrics/BlockLength
        expect(variable_definitions.size).to eq(1)

        expect(self_definition[:kind]).to eq(:variable_definition)
        expect(self_definition[:line]).to be_nil
        expect(self_definition[:fields].compact.size).to eq(1)
        expect(self_definition[:fields].fetch(:name)).to eq(:self)
        expect(populated_blocks(self_definition)).to be_empty
        expect(statements.size).to eq(3)

        expect(constant_read_node[:kind]).to eq(:constant_read)
        expect(constant_read_node[:line]).to eql(1)
        expect(constant_read_node[:fields].compact.size).to eq(2)
        expect(constant_read_node[:fields].fetch(:name)).to eq(:A)
        expect(constant_read_node[:fields].fetch(:qualified)).to be(false)
        expect(populated_blocks(constant_read_node)).to be_empty

        expect(constant_read_node2[:kind]).to eq(:constant_read)
        expect(constant_read_node2[:line]).to eql(2)
        expect(constant_read_node2[:fields].compact.size).to eq(2)
        expect(constant_read_node2[:fields].fetch(:name)).to eq(:B)
        expect(constant_read_node2[:fields].fetch(:qualified)).to be(true)
        expect(populated_blocks(constant_read_node2).keys).to contain_exactly(:receiver)
        expect(constant_read_node2[:blocks][:receiver][:reachable]).to be_nil
        expect(children(constant_read_node2, :receiver).size).to eq(1)

        expect(constant_read_node3[:kind]).to eq(:constant_read)
        expect(constant_read_node3[:line]).to eql(2)
        expect(constant_read_node3[:fields].compact.size).to eq(2)
        expect(constant_read_node3[:fields].fetch(:name)).to eq(:A)
        expect(constant_read_node3[:fields].fetch(:qualified)).to be(false)
        expect(populated_blocks(constant_read_node3)).to be_empty

        expect(constant_read_node4[:kind]).to eq(:constant_read)
        expect(constant_read_node4[:line]).to eql(3)
        expect(constant_read_node4[:fields].compact.size).to eq(2)
        expect(constant_read_node4[:fields].fetch(:name)).to eq(:C)
        expect(constant_read_node4[:fields].fetch(:qualified)).to be(true)
        expect(populated_blocks(constant_read_node4)).to be_empty
      end
    end

    context "with assignments to an instance variable, a class variable and a global variable" do
      let(:source) { <<~RUBY }
        @a = 1
        @@b = 1
        $c = 1
      RUBY

      let(:write_node) { statements.fetch(0) }
      let(:instance_variable_target_node) { children(write_node, :target).fetch(0) }
      let(:integer_node) { children(write_node, :value).fetch(0) }
      let(:write_node2) { statements.fetch(1) }
      let(:class_variable_target_node) { children(write_node2, :target).fetch(0) }
      let(:integer_node2) { children(write_node2, :value).fetch(0) }
      let(:write_node3) { statements.fetch(2) }
      let(:global_variable_target_node) { children(write_node3, :target).fetch(0) }
      let(:integer_node3) { children(write_node3, :value).fetch(0) }

      it do # rubocop:disable Metrics/BlockLength
        expect(variable_definitions.size).to eq(1)

        expect(self_definition[:kind]).to eq(:variable_definition)
        expect(self_definition[:line]).to be_nil
        expect(self_definition[:fields].compact.size).to eq(1)
        expect(self_definition[:fields].fetch(:name)).to eq(:self)
        expect(populated_blocks(self_definition)).to be_empty
        expect(statements.size).to eq(3)

        expect(write_node[:kind]).to eq(:write)
        expect(write_node[:line]).to eql(1)
        expect(write_node[:fields].compact).to be_empty
        expect(populated_blocks(write_node).keys).to contain_exactly(:target, :value)
        expect(write_node[:blocks][:target][:reachable]).to be_nil
        expect(children(write_node, :target).size).to eq(1)

        expect(instance_variable_target_node[:kind]).to eq(:instance_variable_target)
        expect(instance_variable_target_node[:line]).to eql(1)
        expect(instance_variable_target_node[:fields].compact.size).to eq(1)
        expect(instance_variable_target_node[:fields].fetch(:name)).to eq(:@a)
        expect(populated_blocks(instance_variable_target_node)).to be_empty
        expect(write_node[:blocks][:value][:reachable]).to be_nil
        expect(children(write_node, :value).size).to eq(1)

        expect(integer_node[:kind]).to eq(:integer)
        expect(integer_node[:line]).to eql(1)
        expect(integer_node[:fields].compact.size).to eq(1)
        expect(integer_node[:fields].fetch(:value)).to eql(1)
        expect(populated_blocks(integer_node)).to be_empty

        expect(write_node2[:kind]).to eq(:write)
        expect(write_node2[:line]).to eql(2)
        expect(write_node2[:fields].compact).to be_empty
        expect(populated_blocks(write_node2).keys).to contain_exactly(:target, :value)
        expect(write_node2[:blocks][:target][:reachable]).to be_nil
        expect(children(write_node2, :target).size).to eq(1)

        expect(class_variable_target_node[:kind]).to eq(:class_variable_target)
        expect(class_variable_target_node[:line]).to eql(2)
        expect(class_variable_target_node[:fields].compact.size).to eq(1)
        expect(class_variable_target_node[:fields].fetch(:name)).to eq(:@@b)
        expect(populated_blocks(class_variable_target_node)).to be_empty
        expect(write_node2[:blocks][:value][:reachable]).to be_nil
        expect(children(write_node2, :value).size).to eq(1)

        expect(integer_node2[:kind]).to eq(:integer)
        expect(integer_node2[:line]).to eql(2)
        expect(integer_node2[:fields].compact.size).to eq(1)
        expect(integer_node2[:fields].fetch(:value)).to eql(1)
        expect(populated_blocks(integer_node2)).to be_empty

        expect(write_node3[:kind]).to eq(:write)
        expect(write_node3[:line]).to eql(3)
        expect(write_node3[:fields].compact).to be_empty
        expect(populated_blocks(write_node3).keys).to contain_exactly(:target, :value)
        expect(write_node3[:blocks][:target][:reachable]).to be_nil
        expect(children(write_node3, :target).size).to eq(1)

        expect(global_variable_target_node[:kind]).to eq(:global_variable_target)
        expect(global_variable_target_node[:line]).to eql(3)
        expect(global_variable_target_node[:fields].compact.size).to eq(1)
        expect(global_variable_target_node[:fields].fetch(:name)).to eq(:$c)
        expect(populated_blocks(global_variable_target_node)).to be_empty
        expect(write_node3[:blocks][:value][:reachable]).to be_nil
        expect(children(write_node3, :value).size).to eq(1)

        expect(integer_node3[:kind]).to eq(:integer)
        expect(integer_node3[:line]).to eql(3)
        expect(integer_node3[:fields].compact.size).to eq(1)
        expect(integer_node3[:fields].fetch(:value)).to eql(1)
        expect(populated_blocks(integer_node3)).to be_empty
      end
    end

    context "with operator assignments to an instance variable, a class variable and a global variable" do
      let(:source) { <<~RUBY }
        @a += 1
        @@b -= 1
        $c *= 1
      RUBY

      let(:operator_write_node) { statements.fetch(0) }
      let(:operator_write_node2) { statements.fetch(1) }
      let(:operator_write_node3) { statements.fetch(2) }
      let(:instance_variable_target_node) { children(operator_write_node, :target).fetch(0) }
      let(:integer_node) { children(operator_write_node, :value).fetch(0) }
      let(:class_variable_target_node) { children(operator_write_node2, :target).fetch(0) }
      let(:integer_node2) { children(operator_write_node2, :value).fetch(0) }
      let(:global_variable_target_node) { children(operator_write_node3, :target).fetch(0) }
      let(:integer_node3) { children(operator_write_node3, :value).fetch(0) }

      it do # rubocop:disable Metrics/BlockLength
        expect(variable_definitions.size).to eq(1)

        expect(self_definition[:kind]).to eq(:variable_definition)
        expect(self_definition[:line]).to be_nil
        expect(self_definition[:fields].compact.size).to eq(1)
        expect(self_definition[:fields].fetch(:name)).to eq(:self)
        expect(populated_blocks(self_definition)).to be_empty
        expect(statements.size).to eq(3)

        expect(operator_write_node[:kind]).to eq(:operator_write)
        expect(operator_write_node[:line]).to eql(1)
        expect(operator_write_node[:fields].compact.size).to eq(1)
        expect(operator_write_node[:fields].fetch(:binary_operator)).to eq(:+)
        expect(populated_blocks(operator_write_node).keys).to contain_exactly(:target, :value)
        expect(operator_write_node[:blocks][:target][:reachable]).to be_nil
        expect(children(operator_write_node, :target).size).to eq(1)

        expect(instance_variable_target_node[:kind]).to eq(:instance_variable_target)
        expect(instance_variable_target_node[:line]).to eql(1)
        expect(instance_variable_target_node[:fields].compact.size).to eq(1)
        expect(instance_variable_target_node[:fields].fetch(:name)).to eq(:@a)
        expect(populated_blocks(instance_variable_target_node)).to be_empty
        expect(operator_write_node[:blocks][:value][:reachable]).to be_nil
        expect(children(operator_write_node, :value).size).to eq(1)

        expect(integer_node[:kind]).to eq(:integer)
        expect(integer_node[:line]).to eql(1)
        expect(integer_node[:fields].compact.size).to eq(1)
        expect(integer_node[:fields].fetch(:value)).to eql(1)
        expect(populated_blocks(integer_node)).to be_empty

        expect(operator_write_node2[:kind]).to eq(:operator_write)
        expect(operator_write_node2[:line]).to eql(2)
        expect(operator_write_node2[:fields].compact.size).to eq(1)
        expect(operator_write_node2[:fields].fetch(:binary_operator)).to eq(:-)
        expect(populated_blocks(operator_write_node2).keys).to contain_exactly(:target, :value)
        expect(operator_write_node2[:blocks][:target][:reachable]).to be_nil
        expect(children(operator_write_node2, :target).size).to eq(1)

        expect(class_variable_target_node[:kind]).to eq(:class_variable_target)
        expect(class_variable_target_node[:line]).to eql(2)
        expect(class_variable_target_node[:fields].compact.size).to eq(1)
        expect(class_variable_target_node[:fields].fetch(:name)).to eq(:@@b)
        expect(populated_blocks(class_variable_target_node)).to be_empty
        expect(operator_write_node2[:blocks][:value][:reachable]).to be_nil
        expect(children(operator_write_node2, :value).size).to eq(1)

        expect(integer_node2[:kind]).to eq(:integer)
        expect(integer_node2[:line]).to eql(2)
        expect(integer_node2[:fields].compact.size).to eq(1)
        expect(integer_node2[:fields].fetch(:value)).to eql(1)
        expect(populated_blocks(integer_node2)).to be_empty

        expect(operator_write_node3[:kind]).to eq(:operator_write)
        expect(operator_write_node3[:line]).to eql(3)
        expect(operator_write_node3[:fields].compact.size).to eq(1)
        expect(operator_write_node3[:fields].fetch(:binary_operator)).to eq(:*)
        expect(populated_blocks(operator_write_node3).keys).to contain_exactly(:target, :value)
        expect(operator_write_node3[:blocks][:target][:reachable]).to be_nil
        expect(children(operator_write_node3, :target).size).to eq(1)

        expect(global_variable_target_node[:kind]).to eq(:global_variable_target)
        expect(global_variable_target_node[:line]).to eql(3)
        expect(global_variable_target_node[:fields].compact.size).to eq(1)
        expect(global_variable_target_node[:fields].fetch(:name)).to eq(:$c)
        expect(populated_blocks(global_variable_target_node)).to be_empty
        expect(operator_write_node3[:blocks][:value][:reachable]).to be_nil
        expect(children(operator_write_node3, :value).size).to eq(1)

        expect(integer_node3[:kind]).to eq(:integer)
        expect(integer_node3[:line]).to eql(3)
        expect(integer_node3[:fields].compact.size).to eq(1)
        expect(integer_node3[:fields].fetch(:value)).to eql(1)
        expect(populated_blocks(integer_node3)).to be_empty
      end
    end

    context "with or-assignments to an instance variable, a class variable and a global variable" do
      let(:source) { <<~RUBY }
        @a ||= 1
        @@b ||= 1
        $c ||= 1
      RUBY

      let(:or_write_node) { statements.fetch(0) }
      let(:instance_variable_target_node) { children(or_write_node, :target).fetch(0) }
      let(:integer_node) { children(or_write_node, :value).fetch(0) }
      let(:or_write_node2) { statements.fetch(1) }
      let(:class_variable_target_node) { children(or_write_node2, :target).fetch(0) }
      let(:integer_node2) { children(or_write_node2, :value).fetch(0) }
      let(:or_write_node3) { statements.fetch(2) }
      let(:global_variable_target_node) { children(or_write_node3, :target).fetch(0) }
      let(:integer_node3) { children(or_write_node3, :value).fetch(0) }

      it do # rubocop:disable Metrics/BlockLength
        expect(variable_definitions.size).to eq(1)

        expect(self_definition[:kind]).to eq(:variable_definition)
        expect(self_definition[:line]).to be_nil
        expect(self_definition[:fields].compact.size).to eq(1)
        expect(self_definition[:fields].fetch(:name)).to eq(:self)
        expect(populated_blocks(self_definition)).to be_empty
        expect(statements.size).to eq(3)

        expect(or_write_node[:kind]).to eq(:or_write)
        expect(or_write_node[:line]).to eql(1)
        expect(or_write_node[:fields].compact).to be_empty
        expect(populated_blocks(or_write_node).keys).to contain_exactly(:target, :value)
        expect(or_write_node[:blocks][:target][:reachable]).to be_nil
        expect(children(or_write_node, :target).size).to eq(1)

        expect(instance_variable_target_node[:kind]).to eq(:instance_variable_target)
        expect(instance_variable_target_node[:line]).to eql(1)
        expect(instance_variable_target_node[:fields].compact.size).to eq(1)
        expect(instance_variable_target_node[:fields].fetch(:name)).to eq(:@a)
        expect(populated_blocks(instance_variable_target_node)).to be_empty
        expect(or_write_node[:blocks][:value][:reachable]).to be_nil
        expect(children(or_write_node, :value).size).to eq(1)

        expect(integer_node[:kind]).to eq(:integer)
        expect(integer_node[:line]).to eql(1)
        expect(integer_node[:fields].compact.size).to eq(1)
        expect(integer_node[:fields].fetch(:value)).to eql(1)
        expect(populated_blocks(integer_node)).to be_empty

        expect(or_write_node2[:kind]).to eq(:or_write)
        expect(or_write_node2[:line]).to eql(2)
        expect(or_write_node2[:fields].compact).to be_empty
        expect(populated_blocks(or_write_node2).keys).to contain_exactly(:target, :value)
        expect(or_write_node2[:blocks][:target][:reachable]).to be_nil
        expect(children(or_write_node2, :target).size).to eq(1)

        expect(class_variable_target_node[:kind]).to eq(:class_variable_target)
        expect(class_variable_target_node[:line]).to eql(2)
        expect(class_variable_target_node[:fields].compact.size).to eq(1)
        expect(class_variable_target_node[:fields].fetch(:name)).to eq(:@@b)
        expect(populated_blocks(class_variable_target_node)).to be_empty
        expect(or_write_node2[:blocks][:value][:reachable]).to be_nil
        expect(children(or_write_node2, :value).size).to eq(1)

        expect(integer_node2[:kind]).to eq(:integer)
        expect(integer_node2[:line]).to eql(2)
        expect(integer_node2[:fields].compact.size).to eq(1)
        expect(integer_node2[:fields].fetch(:value)).to eql(1)
        expect(populated_blocks(integer_node2)).to be_empty

        expect(or_write_node3[:kind]).to eq(:or_write)
        expect(or_write_node3[:line]).to eql(3)
        expect(or_write_node3[:fields].compact).to be_empty
        expect(populated_blocks(or_write_node3).keys).to contain_exactly(:target, :value)
        expect(or_write_node3[:blocks][:target][:reachable]).to be_nil
        expect(children(or_write_node3, :target).size).to eq(1)

        expect(global_variable_target_node[:kind]).to eq(:global_variable_target)
        expect(global_variable_target_node[:line]).to eql(3)
        expect(global_variable_target_node[:fields].compact.size).to eq(1)
        expect(global_variable_target_node[:fields].fetch(:name)).to eq(:$c)
        expect(populated_blocks(global_variable_target_node)).to be_empty
        expect(or_write_node3[:blocks][:value][:reachable]).to be_nil
        expect(children(or_write_node3, :value).size).to eq(1)

        expect(integer_node3[:kind]).to eq(:integer)
        expect(integer_node3[:line]).to eql(3)
        expect(integer_node3[:fields].compact.size).to eq(1)
        expect(integer_node3[:fields].fetch(:value)).to eql(1)
        expect(populated_blocks(integer_node3)).to be_empty
      end
    end

    context "with and-assignments to an instance variable, a class variable and a global variable" do
      let(:source) { <<~RUBY }
        @a &&= 1
        @@b &&= 1
        $c &&= 1
      RUBY

      let(:and_write_node) { statements.fetch(0) }
      let(:instance_variable_target_node) { children(and_write_node, :target).fetch(0) }
      let(:integer_node) { children(and_write_node, :value).fetch(0) }
      let(:and_write_node2) { statements.fetch(1) }
      let(:class_variable_target_node) { children(and_write_node2, :target).fetch(0) }
      let(:integer_node2) { children(and_write_node2, :value).fetch(0) }
      let(:and_write_node3) { statements.fetch(2) }
      let(:global_variable_target_node) { children(and_write_node3, :target).fetch(0) }
      let(:integer_node3) { children(and_write_node3, :value).fetch(0) }

      it do # rubocop:disable Metrics/BlockLength
        expect(variable_definitions.size).to eq(1)

        expect(self_definition[:kind]).to eq(:variable_definition)
        expect(self_definition[:line]).to be_nil
        expect(self_definition[:fields].compact.size).to eq(1)
        expect(self_definition[:fields].fetch(:name)).to eq(:self)
        expect(populated_blocks(self_definition)).to be_empty
        expect(statements.size).to eq(3)

        expect(and_write_node[:kind]).to eq(:and_write)
        expect(and_write_node[:line]).to eql(1)
        expect(and_write_node[:fields].compact).to be_empty
        expect(populated_blocks(and_write_node).keys).to contain_exactly(:target, :value)
        expect(and_write_node[:blocks][:target][:reachable]).to be_nil
        expect(children(and_write_node, :target).size).to eq(1)

        expect(instance_variable_target_node[:kind]).to eq(:instance_variable_target)
        expect(instance_variable_target_node[:line]).to eql(1)
        expect(instance_variable_target_node[:fields].compact.size).to eq(1)
        expect(instance_variable_target_node[:fields].fetch(:name)).to eq(:@a)
        expect(populated_blocks(instance_variable_target_node)).to be_empty
        expect(and_write_node[:blocks][:value][:reachable]).to be_nil
        expect(children(and_write_node, :value).size).to eq(1)

        expect(integer_node[:kind]).to eq(:integer)
        expect(integer_node[:line]).to eql(1)
        expect(integer_node[:fields].compact.size).to eq(1)
        expect(integer_node[:fields].fetch(:value)).to eql(1)
        expect(populated_blocks(integer_node)).to be_empty

        expect(and_write_node2[:kind]).to eq(:and_write)
        expect(and_write_node2[:line]).to eql(2)
        expect(and_write_node2[:fields].compact).to be_empty
        expect(populated_blocks(and_write_node2).keys).to contain_exactly(:target, :value)
        expect(and_write_node2[:blocks][:target][:reachable]).to be_nil
        expect(children(and_write_node2, :target).size).to eq(1)

        expect(class_variable_target_node[:kind]).to eq(:class_variable_target)
        expect(class_variable_target_node[:line]).to eql(2)
        expect(class_variable_target_node[:fields].compact.size).to eq(1)
        expect(class_variable_target_node[:fields].fetch(:name)).to eq(:@@b)
        expect(populated_blocks(class_variable_target_node)).to be_empty
        expect(and_write_node2[:blocks][:value][:reachable]).to be_nil
        expect(children(and_write_node2, :value).size).to eq(1)

        expect(integer_node2[:kind]).to eq(:integer)
        expect(integer_node2[:line]).to eql(2)
        expect(integer_node2[:fields].compact.size).to eq(1)
        expect(integer_node2[:fields].fetch(:value)).to eql(1)
        expect(populated_blocks(integer_node2)).to be_empty

        expect(and_write_node3[:kind]).to eq(:and_write)
        expect(and_write_node3[:line]).to eql(3)
        expect(and_write_node3[:fields].compact).to be_empty
        expect(populated_blocks(and_write_node3).keys).to contain_exactly(:target, :value)
        expect(and_write_node3[:blocks][:target][:reachable]).to be_nil
        expect(children(and_write_node3, :target).size).to eq(1)

        expect(global_variable_target_node[:kind]).to eq(:global_variable_target)
        expect(global_variable_target_node[:line]).to eql(3)
        expect(global_variable_target_node[:fields].compact.size).to eq(1)
        expect(global_variable_target_node[:fields].fetch(:name)).to eq(:$c)
        expect(populated_blocks(global_variable_target_node)).to be_empty
        expect(and_write_node3[:blocks][:value][:reachable]).to be_nil
        expect(children(and_write_node3, :value).size).to eq(1)

        expect(integer_node3[:kind]).to eq(:integer)
        expect(integer_node3[:line]).to eql(3)
        expect(integer_node3[:fields].compact.size).to eq(1)
        expect(integer_node3[:fields].fetch(:value)).to eql(1)
        expect(populated_blocks(integer_node3)).to be_empty
      end
    end

    context "with assignments to a constant, a qualified constant and a constant from the top level" do
      let(:source) { <<~RUBY }
        A = 1
        A::B = 1
        ::C = 1
      RUBY

      let(:write_node) { statements.fetch(0) }
      let(:constant_target_node) { children(write_node, :target).fetch(0) }
      let(:integer_node) { children(write_node, :value).fetch(0) }
      let(:write_node2) { statements.fetch(1) }
      let(:constant_target_node2) { children(write_node2, :target).fetch(0) }
      let(:constant_read_node) { children(constant_target_node2, :receiver).fetch(0) }
      let(:integer_node2) { children(write_node2, :value).fetch(0) }
      let(:write_node3) { statements.fetch(2) }
      let(:constant_target_node3) { children(write_node3, :target).fetch(0) }
      let(:integer_node3) { children(write_node3, :value).fetch(0) }

      it do # rubocop:disable Metrics/BlockLength
        expect(variable_definitions.size).to eq(1)

        expect(self_definition[:kind]).to eq(:variable_definition)
        expect(self_definition[:line]).to be_nil
        expect(self_definition[:fields].compact.size).to eq(1)
        expect(self_definition[:fields].fetch(:name)).to eq(:self)
        expect(populated_blocks(self_definition)).to be_empty
        expect(statements.size).to eq(3)

        expect(write_node[:kind]).to eq(:write)
        expect(write_node[:line]).to eql(1)
        expect(write_node[:fields].compact).to be_empty
        expect(populated_blocks(write_node).keys).to contain_exactly(:target, :value)
        expect(write_node[:blocks][:target][:reachable]).to be_nil
        expect(children(write_node, :target).size).to eq(1)

        expect(constant_target_node[:kind]).to eq(:constant_target)
        expect(constant_target_node[:line]).to eql(1)
        expect(constant_target_node[:fields].compact.size).to eq(2)
        expect(constant_target_node[:fields].fetch(:name)).to eq(:A)
        expect(constant_target_node[:fields].fetch(:qualified)).to be(false)
        expect(populated_blocks(constant_target_node)).to be_empty
        expect(write_node[:blocks][:value][:reachable]).to be_nil
        expect(children(write_node, :value).size).to eq(1)

        expect(integer_node[:kind]).to eq(:integer)
        expect(integer_node[:line]).to eql(1)
        expect(integer_node[:fields].compact.size).to eq(1)
        expect(integer_node[:fields].fetch(:value)).to eql(1)
        expect(populated_blocks(integer_node)).to be_empty

        expect(write_node2[:kind]).to eq(:write)
        expect(write_node2[:line]).to eql(2)
        expect(write_node2[:fields].compact).to be_empty
        expect(populated_blocks(write_node2).keys).to contain_exactly(:target, :value)
        expect(write_node2[:blocks][:target][:reachable]).to be_nil
        expect(children(write_node2, :target).size).to eq(1)

        expect(constant_target_node2[:kind]).to eq(:constant_target)
        expect(constant_target_node2[:line]).to eql(2)
        expect(constant_target_node2[:fields].compact.size).to eq(2)
        expect(constant_target_node2[:fields].fetch(:name)).to eq(:B)
        expect(constant_target_node2[:fields].fetch(:qualified)).to be(true)
        expect(populated_blocks(constant_target_node2).keys).to contain_exactly(:receiver)
        expect(constant_target_node2[:blocks][:receiver][:reachable]).to be_nil
        expect(children(constant_target_node2, :receiver).size).to eq(1)

        expect(constant_read_node[:kind]).to eq(:constant_read)
        expect(constant_read_node[:line]).to eql(2)
        expect(constant_read_node[:fields].compact.size).to eq(2)
        expect(constant_read_node[:fields].fetch(:name)).to eq(:A)
        expect(constant_read_node[:fields].fetch(:qualified)).to be(false)
        expect(populated_blocks(constant_read_node)).to be_empty
        expect(write_node2[:blocks][:value][:reachable]).to be_nil
        expect(children(write_node2, :value).size).to eq(1)

        expect(integer_node2[:kind]).to eq(:integer)
        expect(integer_node2[:line]).to eql(2)
        expect(integer_node2[:fields].compact.size).to eq(1)
        expect(integer_node2[:fields].fetch(:value)).to eql(1)
        expect(populated_blocks(integer_node2)).to be_empty

        expect(write_node3[:kind]).to eq(:write)
        expect(write_node3[:line]).to eql(3)
        expect(write_node3[:fields].compact).to be_empty
        expect(populated_blocks(write_node3).keys).to contain_exactly(:target, :value)
        expect(write_node3[:blocks][:target][:reachable]).to be_nil
        expect(children(write_node3, :target).size).to eq(1)

        expect(constant_target_node3[:kind]).to eq(:constant_target)
        expect(constant_target_node3[:line]).to eql(3)
        expect(constant_target_node3[:fields].compact.size).to eq(2)
        expect(constant_target_node3[:fields].fetch(:name)).to eq(:C)
        expect(constant_target_node3[:fields].fetch(:qualified)).to be(true)
        expect(populated_blocks(constant_target_node3)).to be_empty
        expect(write_node3[:blocks][:value][:reachable]).to be_nil
        expect(children(write_node3, :value).size).to eq(1)

        expect(integer_node3[:kind]).to eq(:integer)
        expect(integer_node3[:line]).to eql(3)
        expect(integer_node3[:fields].compact.size).to eq(1)
        expect(integer_node3[:fields].fetch(:value)).to eql(1)
        expect(populated_blocks(integer_node3)).to be_empty
      end
    end

    context "with operator assignments to a constant, a qualified constant and a constant from the top level" do
      let(:source) { <<~RUBY }
        A += 1
        A::B -= 1
        ::C *= 1
      RUBY

      let(:operator_write_node) { statements.fetch(0) }
      let(:operator_write_node2) { statements.fetch(1) }
      let(:operator_write_node3) { statements.fetch(2) }
      let(:constant_target_node) { children(operator_write_node, :target).fetch(0) }
      let(:integer_node) { children(operator_write_node, :value).fetch(0) }
      let(:constant_target_node2) { children(operator_write_node2, :target).fetch(0) }
      let(:constant_read_node) { children(constant_target_node2, :receiver).fetch(0) }
      let(:integer_node2) { children(operator_write_node2, :value).fetch(0) }
      let(:constant_target_node3) { children(operator_write_node3, :target).fetch(0) }
      let(:integer_node3) { children(operator_write_node3, :value).fetch(0) }

      it do # rubocop:disable Metrics/BlockLength
        expect(variable_definitions.size).to eq(1)

        expect(self_definition[:kind]).to eq(:variable_definition)
        expect(self_definition[:line]).to be_nil
        expect(self_definition[:fields].compact.size).to eq(1)
        expect(self_definition[:fields].fetch(:name)).to eq(:self)
        expect(populated_blocks(self_definition)).to be_empty
        expect(statements.size).to eq(3)

        expect(operator_write_node[:kind]).to eq(:operator_write)
        expect(operator_write_node[:line]).to eql(1)
        expect(operator_write_node[:fields].compact.size).to eq(1)
        expect(operator_write_node[:fields].fetch(:binary_operator)).to eq(:+)
        expect(populated_blocks(operator_write_node).keys).to contain_exactly(:target, :value)
        expect(operator_write_node[:blocks][:target][:reachable]).to be_nil
        expect(children(operator_write_node, :target).size).to eq(1)

        expect(constant_target_node[:kind]).to eq(:constant_target)
        expect(constant_target_node[:line]).to eql(1)
        expect(constant_target_node[:fields].compact.size).to eq(2)
        expect(constant_target_node[:fields].fetch(:name)).to eq(:A)
        expect(constant_target_node[:fields].fetch(:qualified)).to be(false)
        expect(populated_blocks(constant_target_node)).to be_empty
        expect(operator_write_node[:blocks][:value][:reachable]).to be_nil
        expect(children(operator_write_node, :value).size).to eq(1)

        expect(integer_node[:kind]).to eq(:integer)
        expect(integer_node[:line]).to eql(1)
        expect(integer_node[:fields].compact.size).to eq(1)
        expect(integer_node[:fields].fetch(:value)).to eql(1)
        expect(populated_blocks(integer_node)).to be_empty

        expect(operator_write_node2[:kind]).to eq(:operator_write)
        expect(operator_write_node2[:line]).to eql(2)
        expect(operator_write_node2[:fields].compact.size).to eq(1)
        expect(operator_write_node2[:fields].fetch(:binary_operator)).to eq(:-)
        expect(populated_blocks(operator_write_node2).keys).to contain_exactly(:target, :value)
        expect(operator_write_node2[:blocks][:target][:reachable]).to be_nil
        expect(children(operator_write_node2, :target).size).to eq(1)

        expect(constant_target_node2[:kind]).to eq(:constant_target)
        expect(constant_target_node2[:line]).to eql(2)
        expect(constant_target_node2[:fields].compact.size).to eq(2)
        expect(constant_target_node2[:fields].fetch(:name)).to eq(:B)
        expect(constant_target_node2[:fields].fetch(:qualified)).to be(true)
        expect(populated_blocks(constant_target_node2).keys).to contain_exactly(:receiver)
        expect(constant_target_node2[:blocks][:receiver][:reachable]).to be_nil
        expect(children(constant_target_node2, :receiver).size).to eq(1)

        expect(constant_read_node[:kind]).to eq(:constant_read)
        expect(constant_read_node[:line]).to eql(2)
        expect(constant_read_node[:fields].compact.size).to eq(2)
        expect(constant_read_node[:fields].fetch(:name)).to eq(:A)
        expect(constant_read_node[:fields].fetch(:qualified)).to be(false)
        expect(populated_blocks(constant_read_node)).to be_empty
        expect(operator_write_node2[:blocks][:value][:reachable]).to be_nil
        expect(children(operator_write_node2, :value).size).to eq(1)

        expect(integer_node2[:kind]).to eq(:integer)
        expect(integer_node2[:line]).to eql(2)
        expect(integer_node2[:fields].compact.size).to eq(1)
        expect(integer_node2[:fields].fetch(:value)).to eql(1)
        expect(populated_blocks(integer_node2)).to be_empty

        expect(operator_write_node3[:kind]).to eq(:operator_write)
        expect(operator_write_node3[:line]).to eql(3)
        expect(operator_write_node3[:fields].compact.size).to eq(1)
        expect(operator_write_node3[:fields].fetch(:binary_operator)).to eq(:*)
        expect(populated_blocks(operator_write_node3).keys).to contain_exactly(:target, :value)
        expect(operator_write_node3[:blocks][:target][:reachable]).to be_nil
        expect(children(operator_write_node3, :target).size).to eq(1)

        expect(constant_target_node3[:kind]).to eq(:constant_target)
        expect(constant_target_node3[:line]).to eql(3)
        expect(constant_target_node3[:fields].compact.size).to eq(2)
        expect(constant_target_node3[:fields].fetch(:name)).to eq(:C)
        expect(constant_target_node3[:fields].fetch(:qualified)).to be(true)
        expect(populated_blocks(constant_target_node3)).to be_empty
        expect(operator_write_node3[:blocks][:value][:reachable]).to be_nil
        expect(children(operator_write_node3, :value).size).to eq(1)

        expect(integer_node3[:kind]).to eq(:integer)
        expect(integer_node3[:line]).to eql(3)
        expect(integer_node3[:fields].compact.size).to eq(1)
        expect(integer_node3[:fields].fetch(:value)).to eql(1)
        expect(populated_blocks(integer_node3)).to be_empty
      end
    end

    context "with or-assignments to a constant, a qualified constant and a constant from the top level" do
      let(:source) { <<~RUBY }
        A ||= 1
        A::B ||= 1
        ::C ||= 1
      RUBY

      let(:or_write_node) { statements.fetch(0) }
      let(:constant_target_node) { children(or_write_node, :target).fetch(0) }
      let(:integer_node) { children(or_write_node, :value).fetch(0) }
      let(:or_write_node2) { statements.fetch(1) }
      let(:constant_target_node2) { children(or_write_node2, :target).fetch(0) }
      let(:constant_read_node) { children(constant_target_node2, :receiver).fetch(0) }
      let(:integer_node2) { children(or_write_node2, :value).fetch(0) }
      let(:or_write_node3) { statements.fetch(2) }
      let(:constant_target_node3) { children(or_write_node3, :target).fetch(0) }
      let(:integer_node3) { children(or_write_node3, :value).fetch(0) }

      it do # rubocop:disable Metrics/BlockLength
        expect(variable_definitions.size).to eq(1)

        expect(self_definition[:kind]).to eq(:variable_definition)
        expect(self_definition[:line]).to be_nil
        expect(self_definition[:fields].compact.size).to eq(1)
        expect(self_definition[:fields].fetch(:name)).to eq(:self)
        expect(populated_blocks(self_definition)).to be_empty
        expect(statements.size).to eq(3)

        expect(or_write_node[:kind]).to eq(:or_write)
        expect(or_write_node[:line]).to eql(1)
        expect(or_write_node[:fields].compact).to be_empty
        expect(populated_blocks(or_write_node).keys).to contain_exactly(:target, :value)
        expect(or_write_node[:blocks][:target][:reachable]).to be_nil
        expect(children(or_write_node, :target).size).to eq(1)

        expect(constant_target_node[:kind]).to eq(:constant_target)
        expect(constant_target_node[:line]).to eql(1)
        expect(constant_target_node[:fields].compact.size).to eq(2)
        expect(constant_target_node[:fields].fetch(:name)).to eq(:A)
        expect(constant_target_node[:fields].fetch(:qualified)).to be(false)
        expect(populated_blocks(constant_target_node)).to be_empty
        expect(or_write_node[:blocks][:value][:reachable]).to be_nil
        expect(children(or_write_node, :value).size).to eq(1)

        expect(integer_node[:kind]).to eq(:integer)
        expect(integer_node[:line]).to eql(1)
        expect(integer_node[:fields].compact.size).to eq(1)
        expect(integer_node[:fields].fetch(:value)).to eql(1)
        expect(populated_blocks(integer_node)).to be_empty

        expect(or_write_node2[:kind]).to eq(:or_write)
        expect(or_write_node2[:line]).to eql(2)
        expect(or_write_node2[:fields].compact).to be_empty
        expect(populated_blocks(or_write_node2).keys).to contain_exactly(:target, :value)
        expect(or_write_node2[:blocks][:target][:reachable]).to be_nil
        expect(children(or_write_node2, :target).size).to eq(1)

        expect(constant_target_node2[:kind]).to eq(:constant_target)
        expect(constant_target_node2[:line]).to eql(2)
        expect(constant_target_node2[:fields].compact.size).to eq(2)
        expect(constant_target_node2[:fields].fetch(:name)).to eq(:B)
        expect(constant_target_node2[:fields].fetch(:qualified)).to be(true)
        expect(populated_blocks(constant_target_node2).keys).to contain_exactly(:receiver)
        expect(constant_target_node2[:blocks][:receiver][:reachable]).to be_nil
        expect(children(constant_target_node2, :receiver).size).to eq(1)

        expect(constant_read_node[:kind]).to eq(:constant_read)
        expect(constant_read_node[:line]).to eql(2)
        expect(constant_read_node[:fields].compact.size).to eq(2)
        expect(constant_read_node[:fields].fetch(:name)).to eq(:A)
        expect(constant_read_node[:fields].fetch(:qualified)).to be(false)
        expect(populated_blocks(constant_read_node)).to be_empty
        expect(or_write_node2[:blocks][:value][:reachable]).to be_nil
        expect(children(or_write_node2, :value).size).to eq(1)

        expect(integer_node2[:kind]).to eq(:integer)
        expect(integer_node2[:line]).to eql(2)
        expect(integer_node2[:fields].compact.size).to eq(1)
        expect(integer_node2[:fields].fetch(:value)).to eql(1)
        expect(populated_blocks(integer_node2)).to be_empty

        expect(or_write_node3[:kind]).to eq(:or_write)
        expect(or_write_node3[:line]).to eql(3)
        expect(or_write_node3[:fields].compact).to be_empty
        expect(populated_blocks(or_write_node3).keys).to contain_exactly(:target, :value)
        expect(or_write_node3[:blocks][:target][:reachable]).to be_nil
        expect(children(or_write_node3, :target).size).to eq(1)

        expect(constant_target_node3[:kind]).to eq(:constant_target)
        expect(constant_target_node3[:line]).to eql(3)
        expect(constant_target_node3[:fields].compact.size).to eq(2)
        expect(constant_target_node3[:fields].fetch(:name)).to eq(:C)
        expect(constant_target_node3[:fields].fetch(:qualified)).to be(true)
        expect(populated_blocks(constant_target_node3)).to be_empty
        expect(or_write_node3[:blocks][:value][:reachable]).to be_nil
        expect(children(or_write_node3, :value).size).to eq(1)

        expect(integer_node3[:kind]).to eq(:integer)
        expect(integer_node3[:line]).to eql(3)
        expect(integer_node3[:fields].compact.size).to eq(1)
        expect(integer_node3[:fields].fetch(:value)).to eql(1)
        expect(populated_blocks(integer_node3)).to be_empty
      end
    end

    context "with and-assignments to a constant, a qualified constant and a constant from the top level" do
      let(:source) { <<~RUBY }
        A &&= 1
        A::B &&= 1
        ::C &&= 1
      RUBY

      let(:and_write_node) { statements.fetch(0) }
      let(:constant_target_node) { children(and_write_node, :target).fetch(0) }
      let(:integer_node) { children(and_write_node, :value).fetch(0) }
      let(:and_write_node2) { statements.fetch(1) }
      let(:constant_target_node2) { children(and_write_node2, :target).fetch(0) }
      let(:constant_read_node) { children(constant_target_node2, :receiver).fetch(0) }
      let(:integer_node2) { children(and_write_node2, :value).fetch(0) }
      let(:and_write_node3) { statements.fetch(2) }
      let(:constant_target_node3) { children(and_write_node3, :target).fetch(0) }
      let(:integer_node3) { children(and_write_node3, :value).fetch(0) }

      it do # rubocop:disable Metrics/BlockLength
        expect(variable_definitions.size).to eq(1)

        expect(self_definition[:kind]).to eq(:variable_definition)
        expect(self_definition[:line]).to be_nil
        expect(self_definition[:fields].compact.size).to eq(1)
        expect(self_definition[:fields].fetch(:name)).to eq(:self)
        expect(populated_blocks(self_definition)).to be_empty
        expect(statements.size).to eq(3)

        expect(and_write_node[:kind]).to eq(:and_write)
        expect(and_write_node[:line]).to eql(1)
        expect(and_write_node[:fields].compact).to be_empty
        expect(populated_blocks(and_write_node).keys).to contain_exactly(:target, :value)
        expect(and_write_node[:blocks][:target][:reachable]).to be_nil
        expect(children(and_write_node, :target).size).to eq(1)

        expect(constant_target_node[:kind]).to eq(:constant_target)
        expect(constant_target_node[:line]).to eql(1)
        expect(constant_target_node[:fields].compact.size).to eq(2)
        expect(constant_target_node[:fields].fetch(:name)).to eq(:A)
        expect(constant_target_node[:fields].fetch(:qualified)).to be(false)
        expect(populated_blocks(constant_target_node)).to be_empty
        expect(and_write_node[:blocks][:value][:reachable]).to be_nil
        expect(children(and_write_node, :value).size).to eq(1)

        expect(integer_node[:kind]).to eq(:integer)
        expect(integer_node[:line]).to eql(1)
        expect(integer_node[:fields].compact.size).to eq(1)
        expect(integer_node[:fields].fetch(:value)).to eql(1)
        expect(populated_blocks(integer_node)).to be_empty

        expect(and_write_node2[:kind]).to eq(:and_write)
        expect(and_write_node2[:line]).to eql(2)
        expect(and_write_node2[:fields].compact).to be_empty
        expect(populated_blocks(and_write_node2).keys).to contain_exactly(:target, :value)
        expect(and_write_node2[:blocks][:target][:reachable]).to be_nil
        expect(children(and_write_node2, :target).size).to eq(1)

        expect(constant_target_node2[:kind]).to eq(:constant_target)
        expect(constant_target_node2[:line]).to eql(2)
        expect(constant_target_node2[:fields].compact.size).to eq(2)
        expect(constant_target_node2[:fields].fetch(:name)).to eq(:B)
        expect(constant_target_node2[:fields].fetch(:qualified)).to be(true)
        expect(populated_blocks(constant_target_node2).keys).to contain_exactly(:receiver)
        expect(constant_target_node2[:blocks][:receiver][:reachable]).to be_nil
        expect(children(constant_target_node2, :receiver).size).to eq(1)

        expect(constant_read_node[:kind]).to eq(:constant_read)
        expect(constant_read_node[:line]).to eql(2)
        expect(constant_read_node[:fields].compact.size).to eq(2)
        expect(constant_read_node[:fields].fetch(:name)).to eq(:A)
        expect(constant_read_node[:fields].fetch(:qualified)).to be(false)
        expect(populated_blocks(constant_read_node)).to be_empty
        expect(and_write_node2[:blocks][:value][:reachable]).to be_nil
        expect(children(and_write_node2, :value).size).to eq(1)

        expect(integer_node2[:kind]).to eq(:integer)
        expect(integer_node2[:line]).to eql(2)
        expect(integer_node2[:fields].compact.size).to eq(1)
        expect(integer_node2[:fields].fetch(:value)).to eql(1)
        expect(populated_blocks(integer_node2)).to be_empty

        expect(and_write_node3[:kind]).to eq(:and_write)
        expect(and_write_node3[:line]).to eql(3)
        expect(and_write_node3[:fields].compact).to be_empty
        expect(populated_blocks(and_write_node3).keys).to contain_exactly(:target, :value)
        expect(and_write_node3[:blocks][:target][:reachable]).to be_nil
        expect(children(and_write_node3, :target).size).to eq(1)

        expect(constant_target_node3[:kind]).to eq(:constant_target)
        expect(constant_target_node3[:line]).to eql(3)
        expect(constant_target_node3[:fields].compact.size).to eq(2)
        expect(constant_target_node3[:fields].fetch(:name)).to eq(:C)
        expect(constant_target_node3[:fields].fetch(:qualified)).to be(true)
        expect(populated_blocks(constant_target_node3)).to be_empty
        expect(and_write_node3[:blocks][:value][:reachable]).to be_nil
        expect(children(and_write_node3, :value).size).to eq(1)

        expect(integer_node3[:kind]).to eq(:integer)
        expect(integer_node3[:line]).to eql(3)
        expect(integer_node3[:fields].compact.size).to eq(1)
        expect(integer_node3[:fields].fetch(:value)).to eql(1)
        expect(populated_blocks(integer_node3)).to be_empty
      end
    end

    context "with assignments to an attribute and an index" do
      let(:source) { <<~RUBY }
        self.a = 1
        self&.b = 1
        self[1] = 3
      RUBY

      let(:self_definition2) { variable_definitions.fetch(0) }
      let(:assignment) { statements.fetch(0) }
      let(:assignment2) { statements.fetch(1) }
      let(:assignment3) { statements.fetch(2) }
      let(:attribute_target_node) { children(assignment, :target).fetch(0) }
      let(:local_variable_read_node) { children(attribute_target_node, :receiver).fetch(0) }
      let(:integer_node) { children(assignment, :value).fetch(0) }
      let(:attribute_target_node2) { children(assignment2, :target).fetch(0) }
      let(:local_variable_read_node2) { children(attribute_target_node2, :receiver).fetch(0) }
      let(:integer_node2) { children(assignment2, :value).fetch(0) }
      let(:index_target_node) { children(assignment3, :target).fetch(0) }
      let(:local_variable_read_node3) { children(index_target_node, :receiver).fetch(0) }
      let(:argument_node) { children(index_target_node, :arguments).fetch(0) }
      let(:integer_node3) { children(argument_node, :value).fetch(0) }
      let(:integer_node4) { children(assignment3, :value).fetch(0) }

      it do # rubocop:disable Metrics/BlockLength
        expect(variable_definitions.size).to eq(1)

        expect(self_definition[:kind]).to eq(:variable_definition)
        expect(self_definition[:line]).to be_nil
        expect(self_definition[:fields].compact.size).to eq(1)
        expect(self_definition[:fields].fetch(:name)).to eq(:self)
        expect(populated_blocks(self_definition)).to be_empty
        expect(statements.size).to eq(3)

        expect(assignment[:kind]).to eq(:write)
        expect(assignment[:line]).to eql(1)
        expect(assignment[:fields].compact).to be_empty
        expect(populated_blocks(assignment).keys).to contain_exactly(:target, :value)
        expect(assignment[:blocks][:target][:reachable]).to be_nil
        expect(children(assignment, :target).size).to eq(1)

        expect(attribute_target_node[:kind]).to eq(:attribute_target)
        expect(attribute_target_node[:line]).to eql(1)
        expect(attribute_target_node[:fields].compact.size).to eq(2)
        expect(attribute_target_node[:fields].fetch(:name)).to eq(:a)
        expect(attribute_target_node[:fields].fetch(:safe_navigation)).to be(false)
        expect(populated_blocks(attribute_target_node).keys).to contain_exactly(:receiver)
        expect(attribute_target_node[:blocks][:receiver][:reachable]).to be_nil
        expect(children(attribute_target_node, :receiver).size).to eq(1)

        expect(local_variable_read_node[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node[:line]).to eql(1)
        expect(local_variable_read_node[:fields].compact.size).to eq(1)
        expect(local_variable_read_node[:fields].fetch(:variable)).to eql(self_definition2.fetch(:id))
        expect(populated_blocks(local_variable_read_node)).to be_empty
        expect(assignment[:blocks][:value][:reachable]).to be_nil
        expect(children(assignment, :value).size).to eq(1)

        expect(integer_node[:kind]).to eq(:integer)
        expect(integer_node[:line]).to eql(1)
        expect(integer_node[:fields].compact.size).to eq(1)
        expect(integer_node[:fields].fetch(:value)).to eql(1)
        expect(populated_blocks(integer_node)).to be_empty

        expect(assignment2[:kind]).to eq(:write)
        expect(assignment2[:line]).to eql(2)
        expect(assignment2[:fields].compact).to be_empty
        expect(populated_blocks(assignment2).keys).to contain_exactly(:target, :value)
        expect(assignment2[:blocks][:target][:reachable]).to be_nil
        expect(children(assignment2, :target).size).to eq(1)

        expect(attribute_target_node2[:kind]).to eq(:attribute_target)
        expect(attribute_target_node2[:line]).to eql(2)
        expect(attribute_target_node2[:fields].compact.size).to eq(2)
        expect(attribute_target_node2[:fields].fetch(:name)).to eq(:b)
        expect(attribute_target_node2[:fields].fetch(:safe_navigation)).to be(true)
        expect(populated_blocks(attribute_target_node2).keys).to contain_exactly(:receiver)
        expect(attribute_target_node2[:blocks][:receiver][:reachable]).to be_nil
        expect(children(attribute_target_node2, :receiver).size).to eq(1)

        expect(local_variable_read_node2[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node2[:line]).to eql(2)
        expect(local_variable_read_node2[:fields].compact.size).to eq(1)
        expect(local_variable_read_node2[:fields].fetch(:variable)).to eql(self_definition2.fetch(:id))
        expect(populated_blocks(local_variable_read_node2)).to be_empty
        expect(assignment2[:blocks][:value][:reachable]).to be_nil
        expect(children(assignment2, :value).size).to eq(1)

        expect(integer_node2[:kind]).to eq(:integer)
        expect(integer_node2[:line]).to eql(2)
        expect(integer_node2[:fields].compact.size).to eq(1)
        expect(integer_node2[:fields].fetch(:value)).to eql(1)
        expect(populated_blocks(integer_node2)).to be_empty

        expect(assignment3[:kind]).to eq(:write)
        expect(assignment3[:line]).to eql(3)
        expect(assignment3[:fields].compact).to be_empty
        expect(populated_blocks(assignment3).keys).to contain_exactly(:target, :value)
        expect(assignment3[:blocks][:target][:reachable]).to be_nil
        expect(children(assignment3, :target).size).to eq(1)

        expect(index_target_node[:kind]).to eq(:index_target)
        expect(index_target_node[:line]).to eql(3)
        expect(index_target_node[:fields].compact).to be_empty
        expect(populated_blocks(index_target_node).keys).to contain_exactly(:receiver, :arguments)
        expect(index_target_node[:blocks][:receiver][:reachable]).to be_nil
        expect(children(index_target_node, :receiver).size).to eq(1)

        expect(local_variable_read_node3[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node3[:line]).to eql(3)
        expect(local_variable_read_node3[:fields].compact.size).to eq(1)
        expect(local_variable_read_node3[:fields].fetch(:variable)).to eql(self_definition2.fetch(:id))
        expect(populated_blocks(local_variable_read_node3)).to be_empty
        expect(index_target_node[:blocks][:arguments][:reachable]).to be_nil
        expect(children(index_target_node, :arguments).size).to eq(1)

        expect(argument_node[:kind]).to eq(:argument)
        expect(argument_node[:line]).to eql(3)
        expect(argument_node[:fields].compact).to be_empty
        expect(populated_blocks(argument_node).keys).to contain_exactly(:value)
        expect(argument_node[:blocks][:value][:reachable]).to be_nil
        expect(children(argument_node, :value).size).to eq(1)

        expect(integer_node3[:kind]).to eq(:integer)
        expect(integer_node3[:line]).to eql(3)
        expect(integer_node3[:fields].compact.size).to eq(1)
        expect(integer_node3[:fields].fetch(:value)).to eql(1)
        expect(populated_blocks(integer_node3)).to be_empty
        expect(assignment3[:blocks][:value][:reachable]).to be_nil
        expect(children(assignment3, :value).size).to eq(1)

        expect(integer_node4[:kind]).to eq(:integer)
        expect(integer_node4[:line]).to eql(3)
        expect(integer_node4[:fields].compact.size).to eq(1)
        expect(integer_node4[:fields].fetch(:value)).to eql(3)
        expect(populated_blocks(integer_node4)).to be_empty
      end
    end

    context "with operator, or- and and-assignments to an attribute" do
      let(:source) { <<~RUBY }
        self.a += 1
        self.b ||= 1
        self.c &&= 1
      RUBY

      let(:self_definition2) { variable_definitions.fetch(0) }
      let(:operator_write_node) { statements.fetch(0) }
      let(:or_write_node) { statements.fetch(1) }
      let(:and_write_node) { statements.fetch(2) }
      let(:attribute_target_node) { children(operator_write_node, :target).fetch(0) }
      let(:local_variable_read_node) { children(attribute_target_node, :receiver).fetch(0) }
      let(:integer_node) { children(operator_write_node, :value).fetch(0) }
      let(:attribute_target_node2) { children(or_write_node, :target).fetch(0) }
      let(:local_variable_read_node2) { children(attribute_target_node2, :receiver).fetch(0) }
      let(:integer_node2) { children(or_write_node, :value).fetch(0) }
      let(:attribute_target_node3) { children(and_write_node, :target).fetch(0) }
      let(:local_variable_read_node3) { children(attribute_target_node3, :receiver).fetch(0) }
      let(:integer_node3) { children(and_write_node, :value).fetch(0) }

      it do # rubocop:disable Metrics/BlockLength
        expect(variable_definitions.size).to eq(1)

        expect(self_definition[:kind]).to eq(:variable_definition)
        expect(self_definition[:line]).to be_nil
        expect(self_definition[:fields].compact.size).to eq(1)
        expect(self_definition[:fields].fetch(:name)).to eq(:self)
        expect(populated_blocks(self_definition)).to be_empty
        expect(statements.size).to eq(3)

        expect(operator_write_node[:kind]).to eq(:operator_write)
        expect(operator_write_node[:line]).to eql(1)
        expect(operator_write_node[:fields].compact.size).to eq(1)
        expect(operator_write_node[:fields].fetch(:binary_operator)).to eq(:+)
        expect(populated_blocks(operator_write_node).keys).to contain_exactly(:target, :value)
        expect(operator_write_node[:blocks][:target][:reachable]).to be_nil
        expect(children(operator_write_node, :target).size).to eq(1)

        expect(attribute_target_node[:kind]).to eq(:attribute_target)
        expect(attribute_target_node[:line]).to eql(1)
        expect(attribute_target_node[:fields].compact.size).to eq(2)
        expect(attribute_target_node[:fields].fetch(:name)).to eq(:a)
        expect(attribute_target_node[:fields].fetch(:safe_navigation)).to be(false)
        expect(populated_blocks(attribute_target_node).keys).to contain_exactly(:receiver)
        expect(attribute_target_node[:blocks][:receiver][:reachable]).to be_nil
        expect(children(attribute_target_node, :receiver).size).to eq(1)

        expect(local_variable_read_node[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node[:line]).to eql(1)
        expect(local_variable_read_node[:fields].compact.size).to eq(1)
        expect(local_variable_read_node[:fields].fetch(:variable)).to eql(self_definition2.fetch(:id))
        expect(populated_blocks(local_variable_read_node)).to be_empty
        expect(operator_write_node[:blocks][:value][:reachable]).to be_nil
        expect(children(operator_write_node, :value).size).to eq(1)

        expect(integer_node[:kind]).to eq(:integer)
        expect(integer_node[:line]).to eql(1)
        expect(integer_node[:fields].compact.size).to eq(1)
        expect(integer_node[:fields].fetch(:value)).to eql(1)
        expect(populated_blocks(integer_node)).to be_empty

        expect(or_write_node[:kind]).to eq(:or_write)
        expect(or_write_node[:line]).to eql(2)
        expect(or_write_node[:fields].compact).to be_empty
        expect(populated_blocks(or_write_node).keys).to contain_exactly(:target, :value)
        expect(or_write_node[:blocks][:target][:reachable]).to be_nil
        expect(children(or_write_node, :target).size).to eq(1)

        expect(attribute_target_node2[:kind]).to eq(:attribute_target)
        expect(attribute_target_node2[:line]).to eql(2)
        expect(attribute_target_node2[:fields].compact.size).to eq(2)
        expect(attribute_target_node2[:fields].fetch(:name)).to eq(:b)
        expect(attribute_target_node2[:fields].fetch(:safe_navigation)).to be(false)
        expect(populated_blocks(attribute_target_node2).keys).to contain_exactly(:receiver)
        expect(attribute_target_node2[:blocks][:receiver][:reachable]).to be_nil
        expect(children(attribute_target_node2, :receiver).size).to eq(1)

        expect(local_variable_read_node2[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node2[:line]).to eql(2)
        expect(local_variable_read_node2[:fields].compact.size).to eq(1)
        expect(local_variable_read_node2[:fields].fetch(:variable)).to eql(self_definition2.fetch(:id))
        expect(populated_blocks(local_variable_read_node2)).to be_empty
        expect(or_write_node[:blocks][:value][:reachable]).to be_nil
        expect(children(or_write_node, :value).size).to eq(1)

        expect(integer_node2[:kind]).to eq(:integer)
        expect(integer_node2[:line]).to eql(2)
        expect(integer_node2[:fields].compact.size).to eq(1)
        expect(integer_node2[:fields].fetch(:value)).to eql(1)
        expect(populated_blocks(integer_node2)).to be_empty

        expect(and_write_node[:kind]).to eq(:and_write)
        expect(and_write_node[:line]).to eql(3)
        expect(and_write_node[:fields].compact).to be_empty
        expect(populated_blocks(and_write_node).keys).to contain_exactly(:target, :value)
        expect(and_write_node[:blocks][:target][:reachable]).to be_nil
        expect(children(and_write_node, :target).size).to eq(1)

        expect(attribute_target_node3[:kind]).to eq(:attribute_target)
        expect(attribute_target_node3[:line]).to eql(3)
        expect(attribute_target_node3[:fields].compact.size).to eq(2)
        expect(attribute_target_node3[:fields].fetch(:name)).to eq(:c)
        expect(attribute_target_node3[:fields].fetch(:safe_navigation)).to be(false)
        expect(populated_blocks(attribute_target_node3).keys).to contain_exactly(:receiver)
        expect(attribute_target_node3[:blocks][:receiver][:reachable]).to be_nil
        expect(children(attribute_target_node3, :receiver).size).to eq(1)

        expect(local_variable_read_node3[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node3[:line]).to eql(3)
        expect(local_variable_read_node3[:fields].compact.size).to eq(1)
        expect(local_variable_read_node3[:fields].fetch(:variable)).to eql(self_definition2.fetch(:id))
        expect(populated_blocks(local_variable_read_node3)).to be_empty
        expect(and_write_node[:blocks][:value][:reachable]).to be_nil
        expect(children(and_write_node, :value).size).to eq(1)

        expect(integer_node3[:kind]).to eq(:integer)
        expect(integer_node3[:line]).to eql(3)
        expect(integer_node3[:fields].compact.size).to eq(1)
        expect(integer_node3[:fields].fetch(:value)).to eql(1)
        expect(populated_blocks(integer_node3)).to be_empty
      end
    end

    context "with operator, or- and and-assignments to an index" do
      let(:source) { <<~RUBY }
        self[1] += 2
        self[1] ||= 2
        self[1] &&= 2
      RUBY

      let(:self_definition2) { variable_definitions.fetch(0) }
      let(:operator_write_node) { statements.fetch(0) }
      let(:or_write_node) { statements.fetch(1) }
      let(:and_write_node) { statements.fetch(2) }
      let(:index_target_node) { children(operator_write_node, :target).fetch(0) }
      let(:local_variable_read_node) { children(index_target_node, :receiver).fetch(0) }
      let(:argument_node) { children(index_target_node, :arguments).fetch(0) }
      let(:integer_node) { children(argument_node, :value).fetch(0) }
      let(:integer_node2) { children(operator_write_node, :value).fetch(0) }
      let(:index_target_node2) { children(or_write_node, :target).fetch(0) }
      let(:local_variable_read_node2) { children(index_target_node2, :receiver).fetch(0) }
      let(:argument_node2) { children(index_target_node2, :arguments).fetch(0) }
      let(:integer_node3) { children(argument_node2, :value).fetch(0) }
      let(:integer_node4) { children(or_write_node, :value).fetch(0) }
      let(:index_target_node3) { children(and_write_node, :target).fetch(0) }
      let(:local_variable_read_node3) { children(index_target_node3, :receiver).fetch(0) }
      let(:argument_node3) { children(index_target_node3, :arguments).fetch(0) }
      let(:integer_node5) { children(argument_node3, :value).fetch(0) }
      let(:integer_node6) { children(and_write_node, :value).fetch(0) }

      it do # rubocop:disable Metrics/BlockLength
        expect(variable_definitions.size).to eq(1)

        expect(self_definition[:kind]).to eq(:variable_definition)
        expect(self_definition[:line]).to be_nil
        expect(self_definition[:fields].compact.size).to eq(1)
        expect(self_definition[:fields].fetch(:name)).to eq(:self)
        expect(populated_blocks(self_definition)).to be_empty
        expect(statements.size).to eq(3)

        expect(operator_write_node[:kind]).to eq(:operator_write)
        expect(operator_write_node[:line]).to eql(1)
        expect(operator_write_node[:fields].compact.size).to eq(1)
        expect(operator_write_node[:fields].fetch(:binary_operator)).to eq(:+)
        expect(populated_blocks(operator_write_node).keys).to contain_exactly(:target, :value)
        expect(operator_write_node[:blocks][:target][:reachable]).to be_nil
        expect(children(operator_write_node, :target).size).to eq(1)

        expect(index_target_node[:kind]).to eq(:index_target)
        expect(index_target_node[:line]).to eql(1)
        expect(index_target_node[:fields].compact).to be_empty
        expect(populated_blocks(index_target_node).keys).to contain_exactly(:receiver, :arguments)
        expect(index_target_node[:blocks][:receiver][:reachable]).to be_nil
        expect(children(index_target_node, :receiver).size).to eq(1)

        expect(local_variable_read_node[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node[:line]).to eql(1)
        expect(local_variable_read_node[:fields].compact.size).to eq(1)
        expect(local_variable_read_node[:fields].fetch(:variable)).to eql(self_definition2.fetch(:id))
        expect(populated_blocks(local_variable_read_node)).to be_empty
        expect(index_target_node[:blocks][:arguments][:reachable]).to be_nil
        expect(children(index_target_node, :arguments).size).to eq(1)

        expect(argument_node[:kind]).to eq(:argument)
        expect(argument_node[:line]).to eql(1)
        expect(argument_node[:fields].compact).to be_empty
        expect(populated_blocks(argument_node).keys).to contain_exactly(:value)
        expect(argument_node[:blocks][:value][:reachable]).to be_nil
        expect(children(argument_node, :value).size).to eq(1)

        expect(integer_node[:kind]).to eq(:integer)
        expect(integer_node[:line]).to eql(1)
        expect(integer_node[:fields].compact.size).to eq(1)
        expect(integer_node[:fields].fetch(:value)).to eql(1)
        expect(populated_blocks(integer_node)).to be_empty
        expect(operator_write_node[:blocks][:value][:reachable]).to be_nil
        expect(children(operator_write_node, :value).size).to eq(1)

        expect(integer_node2[:kind]).to eq(:integer)
        expect(integer_node2[:line]).to eql(1)
        expect(integer_node2[:fields].compact.size).to eq(1)
        expect(integer_node2[:fields].fetch(:value)).to eql(2)
        expect(populated_blocks(integer_node2)).to be_empty

        expect(or_write_node[:kind]).to eq(:or_write)
        expect(or_write_node[:line]).to eql(2)
        expect(or_write_node[:fields].compact).to be_empty
        expect(populated_blocks(or_write_node).keys).to contain_exactly(:target, :value)
        expect(or_write_node[:blocks][:target][:reachable]).to be_nil
        expect(children(or_write_node, :target).size).to eq(1)

        expect(index_target_node2[:kind]).to eq(:index_target)
        expect(index_target_node2[:line]).to eql(2)
        expect(index_target_node2[:fields].compact).to be_empty
        expect(populated_blocks(index_target_node2).keys).to contain_exactly(:receiver, :arguments)
        expect(index_target_node2[:blocks][:receiver][:reachable]).to be_nil
        expect(children(index_target_node2, :receiver).size).to eq(1)

        expect(local_variable_read_node2[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node2[:line]).to eql(2)
        expect(local_variable_read_node2[:fields].compact.size).to eq(1)
        expect(local_variable_read_node2[:fields].fetch(:variable)).to eql(self_definition2.fetch(:id))
        expect(populated_blocks(local_variable_read_node2)).to be_empty
        expect(index_target_node2[:blocks][:arguments][:reachable]).to be_nil
        expect(children(index_target_node2, :arguments).size).to eq(1)

        expect(argument_node2[:kind]).to eq(:argument)
        expect(argument_node2[:line]).to eql(2)
        expect(argument_node2[:fields].compact).to be_empty
        expect(populated_blocks(argument_node2).keys).to contain_exactly(:value)
        expect(argument_node2[:blocks][:value][:reachable]).to be_nil
        expect(children(argument_node2, :value).size).to eq(1)

        expect(integer_node3[:kind]).to eq(:integer)
        expect(integer_node3[:line]).to eql(2)
        expect(integer_node3[:fields].compact.size).to eq(1)
        expect(integer_node3[:fields].fetch(:value)).to eql(1)
        expect(populated_blocks(integer_node3)).to be_empty
        expect(or_write_node[:blocks][:value][:reachable]).to be_nil
        expect(children(or_write_node, :value).size).to eq(1)

        expect(integer_node4[:kind]).to eq(:integer)
        expect(integer_node4[:line]).to eql(2)
        expect(integer_node4[:fields].compact.size).to eq(1)
        expect(integer_node4[:fields].fetch(:value)).to eql(2)
        expect(populated_blocks(integer_node4)).to be_empty

        expect(and_write_node[:kind]).to eq(:and_write)
        expect(and_write_node[:line]).to eql(3)
        expect(and_write_node[:fields].compact).to be_empty
        expect(populated_blocks(and_write_node).keys).to contain_exactly(:target, :value)
        expect(and_write_node[:blocks][:target][:reachable]).to be_nil
        expect(children(and_write_node, :target).size).to eq(1)

        expect(index_target_node3[:kind]).to eq(:index_target)
        expect(index_target_node3[:line]).to eql(3)
        expect(index_target_node3[:fields].compact).to be_empty
        expect(populated_blocks(index_target_node3).keys).to contain_exactly(:receiver, :arguments)
        expect(index_target_node3[:blocks][:receiver][:reachable]).to be_nil
        expect(children(index_target_node3, :receiver).size).to eq(1)

        expect(local_variable_read_node3[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node3[:line]).to eql(3)
        expect(local_variable_read_node3[:fields].compact.size).to eq(1)
        expect(local_variable_read_node3[:fields].fetch(:variable)).to eql(self_definition2.fetch(:id))
        expect(populated_blocks(local_variable_read_node3)).to be_empty
        expect(index_target_node3[:blocks][:arguments][:reachable]).to be_nil
        expect(children(index_target_node3, :arguments).size).to eq(1)

        expect(argument_node3[:kind]).to eq(:argument)
        expect(argument_node3[:line]).to eql(3)
        expect(argument_node3[:fields].compact).to be_empty
        expect(populated_blocks(argument_node3).keys).to contain_exactly(:value)
        expect(argument_node3[:blocks][:value][:reachable]).to be_nil
        expect(children(argument_node3, :value).size).to eq(1)

        expect(integer_node5[:kind]).to eq(:integer)
        expect(integer_node5[:line]).to eql(3)
        expect(integer_node5[:fields].compact.size).to eq(1)
        expect(integer_node5[:fields].fetch(:value)).to eql(1)
        expect(populated_blocks(integer_node5)).to be_empty
        expect(and_write_node[:blocks][:value][:reachable]).to be_nil
        expect(children(and_write_node, :value).size).to eq(1)

        expect(integer_node6[:kind]).to eq(:integer)
        expect(integer_node6[:line]).to eql(3)
        expect(integer_node6[:fields].compact.size).to eq(1)
        expect(integer_node6[:fields].fetch(:value)).to eql(2)
        expect(populated_blocks(integer_node6)).to be_empty
      end
    end
    context "with a class with a superclass whose body reads a constant" do
      let(:source) { <<~RUBY }
        class A < B
          C
        end
      RUBY

      let(:class_node) { statements.fetch(0) }
      let(:constant_read_node) { children(class_node, :constant_path).fetch(0) }
      let(:constant_read_node2) { children(class_node, :superclass).fetch(0) }
      let(:scope_node) { children(class_node, :body).fetch(0) }
      let(:variable_definition_node) { children(scope_node, :variables).fetch(0) }
      let(:constant_read_node3) { children(scope_node, :body).fetch(0) }

      it do # rubocop:disable Metrics/BlockLength
        expect(variable_definitions.size).to eq(1)

        expect(self_definition[:kind]).to eq(:variable_definition)
        expect(self_definition[:line]).to be_nil
        expect(self_definition[:fields].compact.size).to eq(1)
        expect(self_definition[:fields].fetch(:name)).to eq(:self)
        expect(populated_blocks(self_definition)).to be_empty
        expect(statements.size).to eq(1)

        expect(class_node[:kind]).to eq(:class)
        expect(class_node[:line]).to eql(1)
        expect(class_node[:fields].compact).to be_empty
        expect(populated_blocks(class_node).keys).to contain_exactly(:constant_path, :superclass, :body)
        expect(class_node[:blocks][:constant_path][:reachable]).to be_nil
        expect(children(class_node, :constant_path).size).to eq(1)

        expect(constant_read_node[:kind]).to eq(:constant_read)
        expect(constant_read_node[:line]).to eql(1)
        expect(constant_read_node[:fields].compact.size).to eq(2)
        expect(constant_read_node[:fields].fetch(:name)).to eq(:A)
        expect(constant_read_node[:fields].fetch(:qualified)).to be(false)
        expect(populated_blocks(constant_read_node)).to be_empty
        expect(class_node[:blocks][:superclass][:reachable]).to be_nil
        expect(children(class_node, :superclass).size).to eq(1)

        expect(constant_read_node2[:kind]).to eq(:constant_read)
        expect(constant_read_node2[:line]).to eql(1)
        expect(constant_read_node2[:fields].compact.size).to eq(2)
        expect(constant_read_node2[:fields].fetch(:name)).to eq(:B)
        expect(constant_read_node2[:fields].fetch(:qualified)).to be(false)
        expect(populated_blocks(constant_read_node2)).to be_empty
        expect(class_node[:blocks][:body][:reachable]).to be_nil
        expect(children(class_node, :body).size).to eq(1)

        expect(scope_node[:kind]).to eq(:scope)
        expect(scope_node[:line]).to eql(1)
        expect(scope_node[:fields].compact).to be_empty
        expect(populated_blocks(scope_node).keys).to contain_exactly(:variables, :body)
        expect(scope_node[:blocks][:variables][:reachable]).to be_nil
        expect(children(scope_node, :variables).size).to eq(1)

        expect(variable_definition_node[:kind]).to eq(:variable_definition)
        expect(variable_definition_node[:line]).to be_nil
        expect(variable_definition_node[:fields].compact.size).to eq(1)
        expect(variable_definition_node[:fields].fetch(:name)).to eq(:self)
        expect(populated_blocks(variable_definition_node)).to be_empty
        expect(scope_node[:blocks][:body][:reachable]).to be_nil
        expect(children(scope_node, :body).size).to eq(1)

        expect(constant_read_node3[:kind]).to eq(:constant_read)
        expect(constant_read_node3[:line]).to eql(2)
        expect(constant_read_node3[:fields].compact.size).to eq(2)
        expect(constant_read_node3[:fields].fetch(:name)).to eq(:C)
        expect(constant_read_node3[:fields].fetch(:qualified)).to be(false)
        expect(populated_blocks(constant_read_node3)).to be_empty
      end
    end

    context "with a class whose name is qualified" do
      let(:source) { <<~RUBY }
        class A::B
        end
      RUBY

      let(:class_node) { statements.fetch(0) }
      let(:constant_read_node) { children(class_node, :constant_path).fetch(0) }
      let(:constant_read_node2) { children(constant_read_node, :receiver).fetch(0) }
      let(:scope_node) { children(class_node, :body).fetch(0) }
      let(:variable_definition_node) { children(scope_node, :variables).fetch(0) }

      it do # rubocop:disable Metrics/BlockLength
        expect(variable_definitions.size).to eq(1)

        expect(self_definition[:kind]).to eq(:variable_definition)
        expect(self_definition[:line]).to be_nil
        expect(self_definition[:fields].compact.size).to eq(1)
        expect(self_definition[:fields].fetch(:name)).to eq(:self)
        expect(populated_blocks(self_definition)).to be_empty
        expect(statements.size).to eq(1)

        expect(class_node[:kind]).to eq(:class)
        expect(class_node[:line]).to eql(1)
        expect(class_node[:fields].compact).to be_empty
        expect(populated_blocks(class_node).keys).to contain_exactly(:constant_path, :body)
        expect(class_node[:blocks][:constant_path][:reachable]).to be_nil
        expect(children(class_node, :constant_path).size).to eq(1)

        expect(constant_read_node[:kind]).to eq(:constant_read)
        expect(constant_read_node[:line]).to eql(1)
        expect(constant_read_node[:fields].compact.size).to eq(2)
        expect(constant_read_node[:fields].fetch(:name)).to eq(:B)
        expect(constant_read_node[:fields].fetch(:qualified)).to be(true)
        expect(populated_blocks(constant_read_node).keys).to contain_exactly(:receiver)
        expect(constant_read_node[:blocks][:receiver][:reachable]).to be_nil
        expect(children(constant_read_node, :receiver).size).to eq(1)

        expect(constant_read_node2[:kind]).to eq(:constant_read)
        expect(constant_read_node2[:line]).to eql(1)
        expect(constant_read_node2[:fields].compact.size).to eq(2)
        expect(constant_read_node2[:fields].fetch(:name)).to eq(:A)
        expect(constant_read_node2[:fields].fetch(:qualified)).to be(false)
        expect(populated_blocks(constant_read_node2)).to be_empty
        expect(class_node[:blocks][:body][:reachable]).to be_nil
        expect(children(class_node, :body).size).to eq(1)

        expect(scope_node[:kind]).to eq(:scope)
        expect(scope_node[:line]).to eql(1)
        expect(scope_node[:fields].compact).to be_empty
        expect(populated_blocks(scope_node).keys).to contain_exactly(:variables)
        expect(scope_node[:blocks][:variables][:reachable]).to be_nil
        expect(children(scope_node, :variables).size).to eq(1)

        expect(variable_definition_node[:kind]).to eq(:variable_definition)
        expect(variable_definition_node[:line]).to be_nil
        expect(variable_definition_node[:fields].compact.size).to eq(1)
        expect(variable_definition_node[:fields].fetch(:name)).to eq(:self)
        expect(populated_blocks(variable_definition_node)).to be_empty
      end
    end

    context "with a module whose body reads a constant" do
      let(:source) { <<~RUBY }
        module M
          C
        end
      RUBY

      let(:module_node) { statements.fetch(0) }
      let(:constant_read_node) { children(module_node, :constant_path).fetch(0) }
      let(:scope_node) { children(module_node, :body).fetch(0) }
      let(:variable_definition_node) { children(scope_node, :variables).fetch(0) }
      let(:constant_read_node2) { children(scope_node, :body).fetch(0) }

      it do # rubocop:disable Metrics/BlockLength
        expect(variable_definitions.size).to eq(1)

        expect(self_definition[:kind]).to eq(:variable_definition)
        expect(self_definition[:line]).to be_nil
        expect(self_definition[:fields].compact.size).to eq(1)
        expect(self_definition[:fields].fetch(:name)).to eq(:self)
        expect(populated_blocks(self_definition)).to be_empty
        expect(statements.size).to eq(1)

        expect(module_node[:kind]).to eq(:module)
        expect(module_node[:line]).to eql(1)
        expect(module_node[:fields].compact).to be_empty
        expect(populated_blocks(module_node).keys).to contain_exactly(:constant_path, :body)
        expect(module_node[:blocks][:constant_path][:reachable]).to be_nil
        expect(children(module_node, :constant_path).size).to eq(1)

        expect(constant_read_node[:kind]).to eq(:constant_read)
        expect(constant_read_node[:line]).to eql(1)
        expect(constant_read_node[:fields].compact.size).to eq(2)
        expect(constant_read_node[:fields].fetch(:name)).to eq(:M)
        expect(constant_read_node[:fields].fetch(:qualified)).to be(false)
        expect(populated_blocks(constant_read_node)).to be_empty
        expect(module_node[:blocks][:body][:reachable]).to be_nil
        expect(children(module_node, :body).size).to eq(1)

        expect(scope_node[:kind]).to eq(:scope)
        expect(scope_node[:line]).to eql(1)
        expect(scope_node[:fields].compact).to be_empty
        expect(populated_blocks(scope_node).keys).to contain_exactly(:variables, :body)
        expect(scope_node[:blocks][:variables][:reachable]).to be_nil
        expect(children(scope_node, :variables).size).to eq(1)

        expect(variable_definition_node[:kind]).to eq(:variable_definition)
        expect(variable_definition_node[:line]).to be_nil
        expect(variable_definition_node[:fields].compact.size).to eq(1)
        expect(variable_definition_node[:fields].fetch(:name)).to eq(:self)
        expect(populated_blocks(variable_definition_node)).to be_empty
        expect(scope_node[:blocks][:body][:reachable]).to be_nil
        expect(children(scope_node, :body).size).to eq(1)

        expect(constant_read_node2[:kind]).to eq(:constant_read)
        expect(constant_read_node2[:line]).to eql(2)
        expect(constant_read_node2[:fields].compact.size).to eq(2)
        expect(constant_read_node2[:fields].fetch(:name)).to eq(:C)
        expect(constant_read_node2[:fields].fetch(:qualified)).to be(false)
        expect(populated_blocks(constant_read_node2)).to be_empty
      end
    end

    context "with the singleton class of self whose body reads a constant" do
      let(:source) { <<~RUBY }
        class << self
          C
        end
      RUBY

      let(:self_definition2) { variable_definitions.fetch(0) }
      let(:singleton_class_node) { statements.fetch(0) }
      let(:local_variable_read_node) { children(singleton_class_node, :expression).fetch(0) }
      let(:scope_node) { children(singleton_class_node, :body).fetch(0) }
      let(:variable_definition_node) { children(scope_node, :variables).fetch(0) }
      let(:constant_read_node) { children(scope_node, :body).fetch(0) }

      it do # rubocop:disable Metrics/BlockLength
        expect(variable_definitions.size).to eq(1)

        expect(self_definition[:kind]).to eq(:variable_definition)
        expect(self_definition[:line]).to be_nil
        expect(self_definition[:fields].compact.size).to eq(1)
        expect(self_definition[:fields].fetch(:name)).to eq(:self)
        expect(populated_blocks(self_definition)).to be_empty
        expect(statements.size).to eq(1)

        expect(singleton_class_node[:kind]).to eq(:singleton_class)
        expect(singleton_class_node[:line]).to eql(1)
        expect(singleton_class_node[:fields].compact).to be_empty
        expect(populated_blocks(singleton_class_node).keys).to contain_exactly(:expression, :body)
        expect(singleton_class_node[:blocks][:expression][:reachable]).to be_nil
        expect(children(singleton_class_node, :expression).size).to eq(1)

        expect(local_variable_read_node[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node[:line]).to eql(1)
        expect(local_variable_read_node[:fields].compact.size).to eq(1)
        expect(local_variable_read_node[:fields].fetch(:variable)).to eql(self_definition2.fetch(:id))
        expect(populated_blocks(local_variable_read_node)).to be_empty
        expect(singleton_class_node[:blocks][:body][:reachable]).to be_nil
        expect(children(singleton_class_node, :body).size).to eq(1)

        expect(scope_node[:kind]).to eq(:scope)
        expect(scope_node[:line]).to eql(1)
        expect(scope_node[:fields].compact).to be_empty
        expect(populated_blocks(scope_node).keys).to contain_exactly(:variables, :body)
        expect(scope_node[:blocks][:variables][:reachable]).to be_nil
        expect(children(scope_node, :variables).size).to eq(1)

        expect(variable_definition_node[:kind]).to eq(:variable_definition)
        expect(variable_definition_node[:line]).to be_nil
        expect(variable_definition_node[:fields].compact.size).to eq(1)
        expect(variable_definition_node[:fields].fetch(:name)).to eq(:self)
        expect(populated_blocks(variable_definition_node)).to be_empty
        expect(scope_node[:blocks][:body][:reachable]).to be_nil
        expect(children(scope_node, :body).size).to eq(1)

        expect(constant_read_node[:kind]).to eq(:constant_read)
        expect(constant_read_node[:line]).to eql(2)
        expect(constant_read_node[:fields].compact.size).to eq(2)
        expect(constant_read_node[:fields].fetch(:name)).to eq(:C)
        expect(constant_read_node[:fields].fetch(:qualified)).to be(false)
        expect(populated_blocks(constant_read_node)).to be_empty
      end
    end

    context "with a method with required, optional, keyword and block parameters" do
      let(:source) { <<~RUBY }
        def m(a, b = C, c, d:, e: 2, &f)
          a
        end
      RUBY

      let(:m_method) { statements.fetch(0) }
      let(:m_method_scope) { children(m_method, :body).fetch(0) }
      let(:return_value) { children(m_method_scope, :variables).fetch(7) }
      let(:a_definition) { children(m_method_scope, :variables).fetch(1) }
      let(:b_definition) { children(m_method_scope, :variables).fetch(2) }
      let(:c_definition) { children(m_method_scope, :variables).fetch(3) }
      let(:d_definition) { children(m_method_scope, :variables).fetch(4) }
      let(:e_definition) { children(m_method_scope, :variables).fetch(5) }
      let(:f_definition) { children(m_method_scope, :variables).fetch(6) }

      let(:m_method_block_names) { %i[keyword_parameters block_parameter body positional_parameters] }
      let(:parameter_node) { children(m_method, :keyword_parameters).fetch(0) }
      let(:parameter_node2) { children(m_method, :keyword_parameters).fetch(1) }
      let(:integer_node) { children(parameter_node2, :value).fetch(0) }
      let(:parameter_node3) { children(m_method, :block_parameter).fetch(0) }
      let(:variable_definition_node) { children(m_method_scope, :variables).fetch(0) }
      let(:local_variable_read_node) { children(m_method_scope, :body).fetch(0) }
      let(:parameter_node4) { children(m_method, :positional_parameters).fetch(0) }
      let(:parameter_node5) { children(m_method, :positional_parameters).fetch(1) }
      let(:constant_read_node) { children(parameter_node5, :value).fetch(0) }
      let(:parameter_node6) { children(m_method, :positional_parameters).fetch(2) }

      it do # rubocop:disable Metrics/BlockLength
        expect(variable_definitions.size).to eq(1)

        expect(self_definition[:kind]).to eq(:variable_definition)
        expect(self_definition[:line]).to be_nil
        expect(self_definition[:fields].compact.size).to eq(1)
        expect(self_definition[:fields].fetch(:name)).to eq(:self)
        expect(populated_blocks(self_definition)).to be_empty
        expect(statements.size).to eq(1)

        expect(m_method[:kind]).to eq(:method_definition)
        expect(m_method[:line]).to eql(1)
        expect(m_method[:fields].compact.size).to eq(4)
        expect(m_method[:fields].fetch(:name)).to eq(:m)
        expect(m_method[:fields].fetch(:kind)).to eq(:def)
        expect(m_method[:fields].fetch(:forwarding)).to be(false)
        expect(m_method[:fields].fetch(:return_variable)).to eql(return_value.fetch(:id))
        expect(populated_blocks(m_method).keys).to contain_exactly(*m_method_block_names)
        expect(m_method[:blocks][:keyword_parameters][:reachable]).to be_nil
        expect(children(m_method, :keyword_parameters).size).to eq(2)

        expect(parameter_node[:kind]).to eq(:parameter)
        expect(parameter_node[:line]).to eql(1)
        expect(parameter_node[:fields].compact.size).to eq(1)
        expect(parameter_node[:fields].fetch(:variable)).to eql(d_definition.fetch(:id))
        expect(populated_blocks(parameter_node)).to be_empty

        expect(parameter_node2[:kind]).to eq(:parameter)
        expect(parameter_node2[:line]).to eql(1)
        expect(parameter_node2[:fields].compact.size).to eq(1)
        expect(parameter_node2[:fields].fetch(:variable)).to eql(e_definition.fetch(:id))
        expect(populated_blocks(parameter_node2).keys).to contain_exactly(:value)
        expect(parameter_node2[:blocks][:value][:reachable]).to be_nil
        expect(children(parameter_node2, :value).size).to eq(1)

        expect(integer_node[:kind]).to eq(:integer)
        expect(integer_node[:line]).to eql(1)
        expect(integer_node[:fields].compact.size).to eq(1)
        expect(integer_node[:fields].fetch(:value)).to eql(2)
        expect(populated_blocks(integer_node)).to be_empty
        expect(m_method[:blocks][:block_parameter][:reachable]).to be_nil
        expect(children(m_method, :block_parameter).size).to eq(1)

        expect(parameter_node3[:kind]).to eq(:parameter)
        expect(parameter_node3[:line]).to eql(1)
        expect(parameter_node3[:fields].compact.size).to eq(1)
        expect(parameter_node3[:fields].fetch(:variable)).to eql(f_definition.fetch(:id))
        expect(populated_blocks(parameter_node3)).to be_empty
        expect(children(m_method, :body).size).to eq(1)

        expect(m_method_scope[:kind]).to eq(:scope)
        expect(m_method_scope[:line]).to eql(1)
        expect(m_method_scope[:fields].compact).to be_empty
        expect(populated_blocks(m_method_scope).keys).to contain_exactly(:variables, :body)
        expect(m_method_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(m_method_scope, :variables).size).to eq(8)

        expect(variable_definition_node[:kind]).to eq(:variable_definition)
        expect(variable_definition_node[:line]).to be_nil
        expect(variable_definition_node[:fields].compact.size).to eq(1)
        expect(variable_definition_node[:fields].fetch(:name)).to eq(:self)
        expect(populated_blocks(variable_definition_node)).to be_empty

        expect(a_definition[:kind]).to eq(:variable_definition)
        expect(a_definition[:line]).to be_nil
        expect(a_definition[:fields].compact.size).to eq(1)
        expect(a_definition[:fields].fetch(:name)).to eq(:a)
        expect(populated_blocks(a_definition)).to be_empty

        expect(b_definition[:kind]).to eq(:variable_definition)
        expect(b_definition[:line]).to be_nil
        expect(b_definition[:fields].compact.size).to eq(1)
        expect(b_definition[:fields].fetch(:name)).to eq(:b)
        expect(populated_blocks(b_definition)).to be_empty

        expect(c_definition[:kind]).to eq(:variable_definition)
        expect(c_definition[:line]).to be_nil
        expect(c_definition[:fields].compact.size).to eq(1)
        expect(c_definition[:fields].fetch(:name)).to eq(:c)
        expect(populated_blocks(c_definition)).to be_empty

        expect(d_definition[:kind]).to eq(:variable_definition)
        expect(d_definition[:line]).to be_nil
        expect(d_definition[:fields].compact.size).to eq(1)
        expect(d_definition[:fields].fetch(:name)).to eq(:d)
        expect(populated_blocks(d_definition)).to be_empty

        expect(e_definition[:kind]).to eq(:variable_definition)
        expect(e_definition[:line]).to be_nil
        expect(e_definition[:fields].compact.size).to eq(1)
        expect(e_definition[:fields].fetch(:name)).to eq(:e)
        expect(populated_blocks(e_definition)).to be_empty

        expect(f_definition[:kind]).to eq(:variable_definition)
        expect(f_definition[:line]).to be_nil
        expect(f_definition[:fields].compact.size).to eq(1)
        expect(f_definition[:fields].fetch(:name)).to eq(:f)
        expect(populated_blocks(f_definition)).to be_empty

        expect(return_value[:kind]).to eq(:variable_definition)
        expect(return_value[:line]).to be_nil
        expect(return_value[:fields].compact).to be_empty
        expect(populated_blocks(return_value)).to be_empty
        expect(m_method_scope[:blocks][:body][:reachable]).to be_nil
        expect(children(m_method_scope, :body).size).to eq(1)

        expect(local_variable_read_node[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node[:line]).to eql(2)
        expect(local_variable_read_node[:fields].compact.size).to eq(1)
        expect(local_variable_read_node[:fields].fetch(:variable)).to eql(a_definition.fetch(:id))
        expect(populated_blocks(local_variable_read_node)).to be_empty
        expect(children(m_method, :positional_parameters).size).to eq(3)

        expect(parameter_node4[:kind]).to eq(:parameter)
        expect(parameter_node4[:line]).to eql(1)
        expect(parameter_node4[:fields].compact.size).to eq(1)
        expect(parameter_node4[:fields].fetch(:variable)).to eql(a_definition.fetch(:id))
        expect(populated_blocks(parameter_node4)).to be_empty

        expect(parameter_node5[:kind]).to eq(:parameter)
        expect(parameter_node5[:line]).to eql(1)
        expect(parameter_node5[:fields].compact.size).to eq(1)
        expect(parameter_node5[:fields].fetch(:variable)).to eql(b_definition.fetch(:id))
        expect(populated_blocks(parameter_node5).keys).to contain_exactly(:value)
        expect(parameter_node5[:blocks][:value][:reachable]).to be_nil
        expect(children(parameter_node5, :value).size).to eq(1)

        expect(constant_read_node[:kind]).to eq(:constant_read)
        expect(constant_read_node[:line]).to eql(1)
        expect(constant_read_node[:fields].compact.size).to eq(2)
        expect(constant_read_node[:fields].fetch(:name)).to eq(:C)
        expect(constant_read_node[:fields].fetch(:qualified)).to be(false)
        expect(populated_blocks(constant_read_node)).to be_empty

        expect(parameter_node6[:kind]).to eq(:parameter)
        expect(parameter_node6[:line]).to eql(1)
        expect(parameter_node6[:fields].compact.size).to eq(1)
        expect(parameter_node6[:fields].fetch(:variable)).to eql(c_definition.fetch(:id))
        expect(populated_blocks(parameter_node6)).to be_empty
      end
    end

    context "with a method on self" do
      let(:source) { <<~RUBY }
        def self.m
        end
      RUBY

      let(:m_method) { statements.fetch(0) }
      let(:m_method_scope) { children(m_method, :body).fetch(0) }
      let(:return_value) { children(m_method_scope, :variables).fetch(1) }
      let(:self_definition2) { variable_definitions.fetch(0) }
      let(:local_variable_read_node) { children(m_method, :receiver).fetch(0) }
      let(:variable_definition_node) { children(m_method_scope, :variables).fetch(0) }

      it do # rubocop:disable Metrics/BlockLength
        expect(variable_definitions.size).to eq(1)

        expect(self_definition[:kind]).to eq(:variable_definition)
        expect(self_definition[:line]).to be_nil
        expect(self_definition[:fields].compact.size).to eq(1)
        expect(self_definition[:fields].fetch(:name)).to eq(:self)
        expect(populated_blocks(self_definition)).to be_empty
        expect(statements.size).to eq(1)

        expect(m_method[:kind]).to eq(:method_definition)
        expect(m_method[:line]).to eql(1)
        expect(m_method[:fields].compact.size).to eq(4)
        expect(m_method[:fields].fetch(:name)).to eq(:m)
        expect(m_method[:fields].fetch(:kind)).to eq(:def)
        expect(m_method[:fields].fetch(:forwarding)).to be(false)
        expect(m_method[:fields].fetch(:return_variable)).to eql(return_value.fetch(:id))
        expect(populated_blocks(m_method).keys).to contain_exactly(:receiver, :body)
        expect(m_method[:blocks][:receiver][:reachable]).to be_nil
        expect(children(m_method, :receiver).size).to eq(1)

        expect(local_variable_read_node[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node[:line]).to eql(1)
        expect(local_variable_read_node[:fields].compact.size).to eq(1)
        expect(local_variable_read_node[:fields].fetch(:variable)).to eql(self_definition2.fetch(:id))
        expect(populated_blocks(local_variable_read_node)).to be_empty
        expect(m_method[:blocks][:body][:reachable]).to be_nil
        expect(children(m_method, :body).size).to eq(1)

        expect(m_method_scope[:kind]).to eq(:scope)
        expect(m_method_scope[:line]).to eql(1)
        expect(m_method_scope[:fields].compact).to be_empty
        expect(populated_blocks(m_method_scope).keys).to contain_exactly(:variables)
        expect(m_method_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(m_method_scope, :variables).size).to eq(2)

        expect(variable_definition_node[:kind]).to eq(:variable_definition)
        expect(variable_definition_node[:line]).to be_nil
        expect(variable_definition_node[:fields].compact.size).to eq(1)
        expect(variable_definition_node[:fields].fetch(:name)).to eq(:self)
        expect(populated_blocks(variable_definition_node)).to be_empty

        expect(return_value[:kind]).to eq(:variable_definition)
        expect(return_value[:line]).to be_nil
        expect(return_value[:fields].compact).to be_empty
        expect(populated_blocks(return_value)).to be_empty
      end
    end

    context "with a method that forwards its arguments with ..." do
      let(:source) { <<~RUBY }
        def m(...)
        end
      RUBY

      let(:m_method) { statements.fetch(0) }
      let(:m_method_scope) { children(m_method, :body).fetch(0) }
      let(:return_value) { children(m_method_scope, :variables).fetch(1) }
      let(:variable_definition_node) { children(m_method_scope, :variables).fetch(0) }

      it do # rubocop:disable Metrics/BlockLength
        expect(variable_definitions.size).to eq(1)

        expect(self_definition[:kind]).to eq(:variable_definition)
        expect(self_definition[:line]).to be_nil
        expect(self_definition[:fields].compact.size).to eq(1)
        expect(self_definition[:fields].fetch(:name)).to eq(:self)
        expect(populated_blocks(self_definition)).to be_empty
        expect(statements.size).to eq(1)

        expect(m_method[:kind]).to eq(:method_definition)
        expect(m_method[:line]).to eql(1)
        expect(m_method[:fields].compact.size).to eq(4)
        expect(m_method[:fields].fetch(:name)).to eq(:m)
        expect(m_method[:fields].fetch(:kind)).to eq(:def)
        expect(m_method[:fields].fetch(:forwarding)).to be(true)
        expect(m_method[:fields].fetch(:return_variable)).to eql(return_value.fetch(:id))
        expect(populated_blocks(m_method).keys).to contain_exactly(:body)
        expect(m_method[:blocks][:body][:reachable]).to be_nil
        expect(children(m_method, :body).size).to eq(1)

        expect(m_method_scope[:kind]).to eq(:scope)
        expect(m_method_scope[:line]).to eql(1)
        expect(m_method_scope[:fields].compact).to be_empty
        expect(populated_blocks(m_method_scope).keys).to contain_exactly(:variables)
        expect(m_method_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(m_method_scope, :variables).size).to eq(2)

        expect(variable_definition_node[:kind]).to eq(:variable_definition)
        expect(variable_definition_node[:line]).to be_nil
        expect(variable_definition_node[:fields].compact.size).to eq(1)
        expect(variable_definition_node[:fields].fetch(:name)).to eq(:self)
        expect(populated_blocks(variable_definition_node)).to be_empty

        expect(return_value[:kind]).to eq(:variable_definition)
        expect(return_value[:line]).to be_nil
        expect(return_value[:fields].compact).to be_empty
        expect(populated_blocks(return_value)).to be_empty
      end
    end

    context "with a native method definition with the type of self" do
      let(:source) { <<~RUBY }
        Primitive.native_def :<=>, function: :cmp, returns: Int?, parameters: { self: Int, other: Float }
      RUBY

      let(:operator_method) { statements.fetch(0) }
      let(:operator_method_scope) { children(operator_method, :body).fetch(0) }
      let(:return_value) { children(operator_method_scope, :variables).fetch(2) }
      let(:other_definition) { children(operator_method_scope, :variables).fetch(1) }
      let(:parameter_node) { children(operator_method, :positional_parameters).fetch(0) }
      let(:variable_definition_node) { children(operator_method_scope, :variables).fetch(0) }

      it do # rubocop:disable Metrics/BlockLength
        expect(variable_definitions.size).to eq(1)

        expect(self_definition[:kind]).to eq(:variable_definition)
        expect(self_definition[:line]).to be_nil
        expect(self_definition[:fields].compact.size).to eq(1)
        expect(self_definition[:fields].fetch(:name)).to eq(:self)
        expect(populated_blocks(self_definition)).to be_empty
        expect(statements.size).to eq(1)

        expect(operator_method[:kind]).to eq(:method_definition)
        expect(operator_method[:line]).to eql(1)
        expect(operator_method[:fields].compact.size).to eq(5)
        expect(operator_method[:fields].fetch(:name)).to eq(:<=>)
        expect(operator_method[:fields].fetch(:kind)).to eq(:native_def)
        expect(operator_method[:fields].fetch(:function)).to eq(:cmp)
        expect(operator_method[:fields].fetch(:forwarding)).to be(false)
        expect(operator_method[:fields].fetch(:return_variable)).to eql(return_value.fetch(:id))
        expect(populated_blocks(operator_method).keys).to contain_exactly(:positional_parameters, :body)
        expect(operator_method[:blocks][:positional_parameters][:reachable]).to be_nil
        expect(children(operator_method, :positional_parameters).size).to eq(1)

        expect(parameter_node[:kind]).to eq(:parameter)
        expect(parameter_node[:line]).to eql(1)
        expect(parameter_node[:fields].compact.size).to eq(1)
        expect(parameter_node[:fields].fetch(:variable)).to eql(other_definition.fetch(:id))
        expect(populated_blocks(parameter_node)).to be_empty
        expect(operator_method[:blocks][:body][:reachable]).to be_nil
        expect(children(operator_method, :body).size).to eq(1)

        expect(operator_method_scope[:kind]).to eq(:scope)
        expect(operator_method_scope[:line]).to eql(1)
        expect(operator_method_scope[:fields].compact).to be_empty
        expect(populated_blocks(operator_method_scope).keys).to contain_exactly(:variables)
        expect(operator_method_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(operator_method_scope, :variables).size).to eq(3)

        expect(variable_definition_node[:kind]).to eq(:variable_definition)
        expect(variable_definition_node[:line]).to be_nil
        expect(variable_definition_node[:fields].compact.size).to eq(2)
        expect(variable_definition_node[:fields].fetch(:name)).to eq(:self)
        expect(variable_definition_node[:fields].fetch(:type)).to eq(:Int)
        expect(populated_blocks(variable_definition_node)).to be_empty

        expect(other_definition[:kind]).to eq(:variable_definition)
        expect(other_definition[:line]).to be_nil
        expect(other_definition[:fields].compact.size).to eq(2)
        expect(other_definition[:fields].fetch(:name)).to eq(:other)
        expect(other_definition[:fields].fetch(:type)).to eq(:Float)
        expect(populated_blocks(other_definition)).to be_empty

        expect(return_value[:kind]).to eq(:variable_definition)
        expect(return_value[:line]).to be_nil
        expect(return_value[:fields].compact.size).to eq(1)
        expect(return_value[:fields].fetch(:type)).to eq(:Int?)
        expect(populated_blocks(return_value)).to be_empty
      end
    end

    context "with a native method definition whose types are paths of constants" do
      let(:source) { <<~RUBY }
        Primitive.native_def :swap, function: :swap, returns: ::Led, parameters: { self: Board::Led, other: ::Board::Led }
      RUBY

      let(:scope_node) { children(statements.fetch(0), :body).fetch(0) }
      let(:types) { children(scope_node, :variables).to_h { [it[:fields].fetch(:name), it[:fields].fetch(:type)] } }

      it { expect(types).to eq({ self: :"Board::Led", other: :"::Board::Led", nil => :"::Led" }) }
    end

    context "with native method definitions before and after Primitive.namespace = and with namespace:" do
      let(:source) { <<~RUBY }
        class Led
          Primitive.native_def :on, function: :on, returns: nil, parameters: {}
          Primitive.namespace = "Board::Led"
          Primitive.native_def :off, function: :off, returns: nil, parameters: {}
          Primitive.native_def :flip, function: :flip, namespace: "Board::Flip", returns: nil, parameters: {}
          Primitive.native_def :dim, function: :dim, returns: nil, parameters: {}
          Primitive.builtin_def :fade, returns: nil, parameters: {}
          def blink = nil
        end
      RUBY

      let(:led_scope) { children(statements.fetch(0), :body).fetch(0) }
      let(:definitions) { children(led_scope, :body) }
      let(:namespaces) { definitions.to_h { [it[:fields].fetch(:name), it[:fields].fetch(:namespace)] } }

      let(:row_namespaces) { { on: nil, off: "Board::Led", flip: "Board::Flip", dim: "Board::Led" } }
      let(:expected_namespaces) { { **row_namespaces, fade: nil, blink: nil } }

      it { expect(namespaces).to eq(expected_namespaces) }
    end

    context "with native method definitions in a nested class and a reopened class after Primitive.namespace =" do
      let(:source) { <<~RUBY }
        class Led
          Primitive.namespace = "Board::Led"
          class Color
            Primitive.native_def :red, function: :red, returns: nil, parameters: {}
          end
          Primitive.native_def :on, function: :on, returns: nil, parameters: {}
        end
        class Led
          Primitive.native_def :off, function: :off, returns: nil, parameters: {}
        end
      RUBY

      let(:definitions) { nodes_of_kind(tree, :method_definition) }
      let(:namespaces) { definitions.to_h { [it[:fields].fetch(:name), it[:fields].fetch(:namespace)] } }

      it { expect(namespaces).to eq({ red: nil, on: "Board::Led", off: nil }) }
    end

    context "with a native method definition that returns nil without the type of self" do
      let(:source) { <<~RUBY }
        Primitive.native_def :puts, function: :puts_int, returns: nil, parameters: { value: Int }
      RUBY

      let(:puts_method) { statements.fetch(0) }
      let(:puts_method_scope) { children(puts_method, :body).fetch(0) }
      let(:return_value) { children(puts_method_scope, :variables).fetch(2) }
      let(:value_definition) { children(puts_method_scope, :variables).fetch(1) }
      let(:parameter_node) { children(puts_method, :positional_parameters).fetch(0) }
      let(:variable_definition_node) { children(puts_method_scope, :variables).fetch(0) }

      it do # rubocop:disable Metrics/BlockLength
        expect(variable_definitions.size).to eq(1)

        expect(self_definition[:kind]).to eq(:variable_definition)
        expect(self_definition[:line]).to be_nil
        expect(self_definition[:fields].compact.size).to eq(1)
        expect(self_definition[:fields].fetch(:name)).to eq(:self)
        expect(populated_blocks(self_definition)).to be_empty
        expect(statements.size).to eq(1)

        expect(puts_method[:kind]).to eq(:method_definition)
        expect(puts_method[:line]).to eql(1)
        expect(puts_method[:fields].compact.size).to eq(5)
        expect(puts_method[:fields].fetch(:name)).to eq(:puts)
        expect(puts_method[:fields].fetch(:kind)).to eq(:native_def)
        expect(puts_method[:fields].fetch(:function)).to eq(:puts_int)
        expect(puts_method[:fields].fetch(:forwarding)).to be(false)
        expect(puts_method[:fields].fetch(:return_variable)).to eql(return_value.fetch(:id))
        expect(populated_blocks(puts_method).keys).to contain_exactly(:positional_parameters, :body)
        expect(puts_method[:blocks][:positional_parameters][:reachable]).to be_nil
        expect(children(puts_method, :positional_parameters).size).to eq(1)

        expect(parameter_node[:kind]).to eq(:parameter)
        expect(parameter_node[:line]).to eql(1)
        expect(parameter_node[:fields].compact.size).to eq(1)
        expect(parameter_node[:fields].fetch(:variable)).to eql(value_definition.fetch(:id))
        expect(populated_blocks(parameter_node)).to be_empty
        expect(puts_method[:blocks][:body][:reachable]).to be_nil
        expect(children(puts_method, :body).size).to eq(1)

        expect(puts_method_scope[:kind]).to eq(:scope)
        expect(puts_method_scope[:line]).to eql(1)
        expect(puts_method_scope[:fields].compact).to be_empty
        expect(populated_blocks(puts_method_scope).keys).to contain_exactly(:variables)
        expect(puts_method_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(puts_method_scope, :variables).size).to eq(3)

        expect(variable_definition_node[:kind]).to eq(:variable_definition)
        expect(variable_definition_node[:line]).to be_nil
        expect(variable_definition_node[:fields].compact.size).to eq(1)
        expect(variable_definition_node[:fields].fetch(:name)).to eq(:self)
        expect(populated_blocks(variable_definition_node)).to be_empty

        expect(value_definition[:kind]).to eq(:variable_definition)
        expect(value_definition[:line]).to be_nil
        expect(value_definition[:fields].compact.size).to eq(2)
        expect(value_definition[:fields].fetch(:name)).to eq(:value)
        expect(value_definition[:fields].fetch(:type)).to eq(:Int)
        expect(populated_blocks(value_definition)).to be_empty

        expect(return_value[:kind]).to eq(:variable_definition)
        expect(return_value[:line]).to be_nil
        expect(return_value[:fields].compact.size).to eq(1)
        expect(return_value[:fields].fetch(:type)).to eq(:nil)
        expect(populated_blocks(return_value)).to be_empty
      end
    end

    context "with a native method definition that declares the exceptions it raises" do
      let(:source) { <<~RUBY }
        Primitive.native_def :read, function: :read, returns: Int, parameters: {}, raises: [ReadError, Io::TimeoutError]
      RUBY

      let(:read_method) { statements.fetch(0) }
      let(:read_method_scope) { children(read_method, :body).fetch(0) }
      let(:return_value) { children(read_method_scope, :variables).fetch(1) }
      let(:constant_read_node) { children(read_method, :raises).fetch(0) }
      let(:constant_read_node2) { children(read_method, :raises).fetch(1) }
      let(:constant_read_node3) { children(constant_read_node2, :receiver).fetch(0) }
      let(:variable_definition_node) { children(read_method_scope, :variables).fetch(0) }

      it do # rubocop:disable Metrics/BlockLength
        expect(variable_definitions.size).to eq(1)

        expect(self_definition[:kind]).to eq(:variable_definition)
        expect(self_definition[:line]).to be_nil
        expect(self_definition[:fields].compact.size).to eq(1)
        expect(self_definition[:fields].fetch(:name)).to eq(:self)
        expect(populated_blocks(self_definition)).to be_empty
        expect(statements.size).to eq(1)

        expect(read_method[:kind]).to eq(:method_definition)
        expect(read_method[:line]).to eql(1)
        expect(read_method[:fields].compact.size).to eq(5)
        expect(read_method[:fields].fetch(:name)).to eq(:read)
        expect(read_method[:fields].fetch(:kind)).to eq(:native_def)
        expect(read_method[:fields].fetch(:function)).to eq(:read)
        expect(read_method[:fields].fetch(:forwarding)).to be(false)
        expect(read_method[:fields].fetch(:return_variable)).to eql(return_value.fetch(:id))
        expect(populated_blocks(read_method).keys).to contain_exactly(:raises, :body)
        expect(read_method[:blocks][:raises][:reachable]).to be_nil
        expect(children(read_method, :raises).size).to eq(2)

        expect(constant_read_node[:kind]).to eq(:constant_read)
        expect(constant_read_node[:line]).to eql(1)
        expect(constant_read_node[:fields].compact.size).to eq(2)
        expect(constant_read_node[:fields].fetch(:name)).to eq(:ReadError)
        expect(constant_read_node[:fields].fetch(:qualified)).to be(false)
        expect(populated_blocks(constant_read_node)).to be_empty

        expect(constant_read_node2[:kind]).to eq(:constant_read)
        expect(constant_read_node2[:line]).to eql(1)
        expect(constant_read_node2[:fields].compact.size).to eq(2)
        expect(constant_read_node2[:fields].fetch(:name)).to eq(:TimeoutError)
        expect(constant_read_node2[:fields].fetch(:qualified)).to be(true)
        expect(populated_blocks(constant_read_node2).keys).to contain_exactly(:receiver)
        expect(constant_read_node2[:blocks][:receiver][:reachable]).to be_nil
        expect(children(constant_read_node2, :receiver).size).to eq(1)

        expect(constant_read_node3[:kind]).to eq(:constant_read)
        expect(constant_read_node3[:line]).to eql(1)
        expect(constant_read_node3[:fields].compact.size).to eq(2)
        expect(constant_read_node3[:fields].fetch(:name)).to eq(:Io)
        expect(constant_read_node3[:fields].fetch(:qualified)).to be(false)
        expect(populated_blocks(constant_read_node3)).to be_empty
        expect(read_method[:blocks][:body][:reachable]).to be_nil
        expect(children(read_method, :body).size).to eq(1)

        expect(read_method_scope[:kind]).to eq(:scope)
        expect(read_method_scope[:line]).to eql(1)
        expect(read_method_scope[:fields].compact).to be_empty
        expect(populated_blocks(read_method_scope).keys).to contain_exactly(:variables)
        expect(read_method_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(read_method_scope, :variables).size).to eq(2)

        expect(variable_definition_node[:kind]).to eq(:variable_definition)
        expect(variable_definition_node[:line]).to be_nil
        expect(variable_definition_node[:fields].compact.size).to eq(1)
        expect(variable_definition_node[:fields].fetch(:name)).to eq(:self)
        expect(populated_blocks(variable_definition_node)).to be_empty

        expect(return_value[:kind]).to eq(:variable_definition)
        expect(return_value[:line]).to be_nil
        expect(return_value[:fields].compact.size).to eq(1)
        expect(return_value[:fields].fetch(:type)).to eq(:Int)
        expect(populated_blocks(return_value)).to be_empty
      end
    end

    context "with a built-in method definition" do
      let(:source) { <<~RUBY }
        Primitive.builtin_def :proc, returns: Proc, parameters: {}
      RUBY

      let(:proc_method) { statements.fetch(0) }
      let(:proc_method_scope) { children(proc_method, :body).fetch(0) }
      let(:return_value) { children(proc_method_scope, :variables).fetch(1) }
      let(:variable_definition_node) { children(proc_method_scope, :variables).fetch(0) }

      it do # rubocop:disable Metrics/BlockLength
        expect(variable_definitions.size).to eq(1)

        expect(self_definition[:kind]).to eq(:variable_definition)
        expect(self_definition[:line]).to be_nil
        expect(self_definition[:fields].compact.size).to eq(1)
        expect(self_definition[:fields].fetch(:name)).to eq(:self)
        expect(populated_blocks(self_definition)).to be_empty
        expect(statements.size).to eq(1)

        expect(proc_method[:kind]).to eq(:method_definition)
        expect(proc_method[:line]).to eql(1)
        expect(proc_method[:fields].compact.size).to eq(4)
        expect(proc_method[:fields].fetch(:name)).to eq(:proc)
        expect(proc_method[:fields].fetch(:kind)).to eq(:builtin_def)
        expect(proc_method[:fields].fetch(:forwarding)).to be(false)
        expect(proc_method[:fields].fetch(:return_variable)).to eql(return_value.fetch(:id))
        expect(populated_blocks(proc_method).keys).to contain_exactly(:body)
        expect(proc_method[:blocks][:body][:reachable]).to be_nil
        expect(children(proc_method, :body).size).to eq(1)

        expect(proc_method_scope[:kind]).to eq(:scope)
        expect(proc_method_scope[:line]).to eql(1)
        expect(proc_method_scope[:fields].compact).to be_empty
        expect(populated_blocks(proc_method_scope).keys).to contain_exactly(:variables)
        expect(proc_method_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(proc_method_scope, :variables).size).to eq(2)

        expect(variable_definition_node[:kind]).to eq(:variable_definition)
        expect(variable_definition_node[:line]).to be_nil
        expect(variable_definition_node[:fields].compact.size).to eq(1)
        expect(variable_definition_node[:fields].fetch(:name)).to eq(:self)
        expect(populated_blocks(variable_definition_node)).to be_empty

        expect(return_value[:kind]).to eq(:variable_definition)
        expect(return_value[:line]).to be_nil
        expect(return_value[:fields].compact.size).to eq(1)
        expect(return_value[:fields].fetch(:type)).to eq(:Proc)
        expect(populated_blocks(return_value)).to be_empty
      end
    end

    context "with a primitive call" do
      let(:source) { "Primitive.array_store(1, 2)" }
      let(:primitive_call_node) { statements.fetch(0) }
      let(:argument_node) { children(primitive_call_node, :arguments).fetch(0) }
      let(:integer_node) { children(argument_node, :value).fetch(0) }
      let(:argument_node2) { children(primitive_call_node, :arguments).fetch(1) }
      let(:integer_node2) { children(argument_node2, :value).fetch(0) }

      it do # rubocop:disable Metrics/BlockLength
        expect(variable_definitions.size).to eq(1)

        expect(self_definition[:kind]).to eq(:variable_definition)
        expect(self_definition[:line]).to be_nil
        expect(self_definition[:fields].compact.size).to eq(1)
        expect(self_definition[:fields].fetch(:name)).to eq(:self)
        expect(populated_blocks(self_definition)).to be_empty
        expect(statements.size).to eq(1)

        expect(primitive_call_node[:kind]).to eq(:primitive_call)
        expect(primitive_call_node[:line]).to eql(1)
        expect(primitive_call_node[:fields].compact.size).to eq(1)
        expect(primitive_call_node[:fields].fetch(:name)).to eq(:array_store)
        expect(populated_blocks(primitive_call_node).keys).to contain_exactly(:arguments)
        expect(primitive_call_node[:blocks][:arguments][:reachable]).to be_nil
        expect(children(primitive_call_node, :arguments).size).to eq(2)

        expect(argument_node[:kind]).to eq(:argument)
        expect(argument_node[:line]).to eql(1)
        expect(argument_node[:fields].compact).to be_empty
        expect(populated_blocks(argument_node).keys).to contain_exactly(:value)
        expect(argument_node[:blocks][:value][:reachable]).to be_nil
        expect(children(argument_node, :value).size).to eq(1)

        expect(integer_node[:kind]).to eq(:integer)
        expect(integer_node[:line]).to eql(1)
        expect(integer_node[:fields].compact.size).to eq(1)
        expect(integer_node[:fields].fetch(:value)).to eql(1)
        expect(populated_blocks(integer_node)).to be_empty

        expect(argument_node2[:kind]).to eq(:argument)
        expect(argument_node2[:line]).to eql(1)
        expect(argument_node2[:fields].compact).to be_empty
        expect(populated_blocks(argument_node2).keys).to contain_exactly(:value)
        expect(argument_node2[:blocks][:value][:reachable]).to be_nil
        expect(children(argument_node2, :value).size).to eq(1)

        expect(integer_node2[:kind]).to eq(:integer)
        expect(integer_node2[:line]).to eql(1)
        expect(integer_node2[:fields].compact.size).to eq(1)
        expect(integer_node2[:fields].fetch(:value)).to eql(2)
        expect(populated_blocks(integer_node2)).to be_empty
      end
    end

    context "with a proc call that forwards the arguments of its method with ..." do
      let(:source) { <<~RUBY }
        def call(...)
          Primitive.proc_call(...)
        end
      RUBY

      let(:call_method) { statements.fetch(0) }
      let(:call_method_scope) { children(call_method, :body).fetch(0) }
      let(:return_value) { children(call_method_scope, :variables).fetch(1) }
      let(:variable_definition_node) { children(call_method_scope, :variables).fetch(0) }
      let(:proc_call_node) { children(call_method_scope, :body).fetch(0) }
      let(:call_block_parameter) { children(call_method, :block_parameter).fetch(0) }
      let(:call_block_definition) { children(call_method_scope, :variables).fetch(2) }
      let(:call_block_argument) { children(proc_call_node, :block).fetch(0) }
      let(:call_block_read) { children(call_block_argument, :expression).fetch(0) }

      it do # rubocop:disable Metrics/BlockLength
        expect(variable_definitions.size).to eq(1)

        expect(self_definition[:kind]).to eq(:variable_definition)
        expect(self_definition[:line]).to be_nil
        expect(self_definition[:fields].compact.size).to eq(1)
        expect(self_definition[:fields].fetch(:name)).to eq(:self)
        expect(populated_blocks(self_definition)).to be_empty
        expect(statements.size).to eq(1)

        expect(call_method[:kind]).to eq(:method_definition)
        expect(call_method[:line]).to eql(1)
        expect(call_method[:fields].compact.size).to eq(4)
        expect(call_method[:fields].fetch(:name)).to eq(:call)
        expect(call_method[:fields].fetch(:kind)).to eq(:def)
        expect(call_method[:fields].fetch(:forwarding)).to be(true)
        expect(call_method[:fields].fetch(:return_variable)).to eql(return_value.fetch(:id))
        expect(populated_blocks(call_method).keys).to contain_exactly(:block_parameter, :body)
        expect(call_method[:blocks][:block_parameter][:reachable]).to be_nil
        expect(children(call_method, :block_parameter).size).to eq(1)

        expect(call_block_parameter[:kind]).to eq(:parameter)
        expect(call_block_parameter[:line]).to be_nil
        expect(call_block_parameter[:fields].compact.size).to eq(1)
        expect(call_block_parameter[:fields].fetch(:variable)).to eql(call_block_definition.fetch(:id))
        expect(populated_blocks(call_block_parameter)).to be_empty
        expect(call_method[:blocks][:body][:reachable]).to be_nil
        expect(children(call_method, :body).size).to eq(1)

        expect(call_method_scope[:kind]).to eq(:scope)
        expect(call_method_scope[:line]).to eql(1)
        expect(call_method_scope[:fields].compact).to be_empty
        expect(populated_blocks(call_method_scope).keys).to contain_exactly(:variables, :body)
        expect(call_method_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(call_method_scope, :variables).size).to eq(3)

        expect(variable_definition_node[:kind]).to eq(:variable_definition)
        expect(variable_definition_node[:line]).to be_nil
        expect(variable_definition_node[:fields].compact.size).to eq(1)
        expect(variable_definition_node[:fields].fetch(:name)).to eq(:self)
        expect(populated_blocks(variable_definition_node)).to be_empty

        expect(return_value[:kind]).to eq(:variable_definition)
        expect(return_value[:line]).to be_nil
        expect(return_value[:fields].compact).to be_empty
        expect(populated_blocks(return_value)).to be_empty

        expect(call_block_definition[:kind]).to eq(:variable_definition)
        expect(call_block_definition[:line]).to be_nil
        expect(call_block_definition[:fields].compact).to be_empty
        expect(populated_blocks(call_block_definition)).to be_empty
        expect(call_method_scope[:blocks][:body][:reachable]).to be_nil
        expect(children(call_method_scope, :body).size).to eq(1)

        expect(proc_call_node[:kind]).to eq(:proc_call)
        expect(proc_call_node[:line]).to eql(2)
        expect(proc_call_node[:fields].compact.size).to eq(1)
        expect(proc_call_node[:fields].fetch(:forwarding)).to be(true)
        expect(populated_blocks(proc_call_node).keys).to contain_exactly(:block)
        expect(proc_call_node[:blocks][:block][:reachable]).to be_nil
        expect(children(proc_call_node, :block).size).to eq(1)

        expect(call_block_argument[:kind]).to eq(:block_argument)
        expect(call_block_argument[:line]).to eql(2)
        expect(call_block_argument[:fields].compact).to be_empty
        expect(populated_blocks(call_block_argument).keys).to contain_exactly(:expression)
        expect(call_block_argument[:blocks][:expression][:reachable]).to be_nil
        expect(children(call_block_argument, :expression).size).to eq(1)

        expect(call_block_read[:kind]).to eq(:local_variable_read)
        expect(call_block_read[:line]).to eql(2)
        expect(call_block_read[:fields].compact.size).to eq(1)
        expect(call_block_read[:fields].fetch(:variable)).to eql(call_block_definition.fetch(:id))
        expect(populated_blocks(call_block_read)).to be_empty
      end
    end

    context "with a new instance that forwards the arguments of its method with ..." do
      let(:source) { <<~RUBY }
        def new(...)
          Primitive.new_instance(...)
        end
      RUBY

      let(:new_method) { statements.fetch(0) }
      let(:new_method_scope) { children(new_method, :body).fetch(0) }
      let(:return_value) { children(new_method_scope, :variables).fetch(1) }
      let(:variable_definition_node) { children(new_method_scope, :variables).fetch(0) }
      let(:new_instance_node) { children(new_method_scope, :body).fetch(0) }
      let(:new_block_parameter) { children(new_method, :block_parameter).fetch(0) }
      let(:new_block_definition) { children(new_method_scope, :variables).fetch(2) }
      let(:new_block_argument) { children(new_instance_node, :block).fetch(0) }
      let(:new_block_read) { children(new_block_argument, :expression).fetch(0) }

      it do # rubocop:disable Metrics/BlockLength
        expect(variable_definitions.size).to eq(1)

        expect(self_definition[:kind]).to eq(:variable_definition)
        expect(self_definition[:line]).to be_nil
        expect(self_definition[:fields].compact.size).to eq(1)
        expect(self_definition[:fields].fetch(:name)).to eq(:self)
        expect(populated_blocks(self_definition)).to be_empty
        expect(statements.size).to eq(1)

        expect(new_method[:kind]).to eq(:method_definition)
        expect(new_method[:line]).to eql(1)
        expect(new_method[:fields].compact.size).to eq(4)
        expect(new_method[:fields].fetch(:name)).to eq(:new)
        expect(new_method[:fields].fetch(:kind)).to eq(:def)
        expect(new_method[:fields].fetch(:forwarding)).to be(true)
        expect(new_method[:fields].fetch(:return_variable)).to eql(return_value.fetch(:id))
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
        expect(new_method_scope[:line]).to eql(1)
        expect(new_method_scope[:fields].compact).to be_empty
        expect(populated_blocks(new_method_scope).keys).to contain_exactly(:variables, :body)
        expect(new_method_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(new_method_scope, :variables).size).to eq(3)

        expect(variable_definition_node[:kind]).to eq(:variable_definition)
        expect(variable_definition_node[:line]).to be_nil
        expect(variable_definition_node[:fields].compact.size).to eq(1)
        expect(variable_definition_node[:fields].fetch(:name)).to eq(:self)
        expect(populated_blocks(variable_definition_node)).to be_empty

        expect(return_value[:kind]).to eq(:variable_definition)
        expect(return_value[:line]).to be_nil
        expect(return_value[:fields].compact).to be_empty
        expect(populated_blocks(return_value)).to be_empty

        expect(new_block_definition[:kind]).to eq(:variable_definition)
        expect(new_block_definition[:line]).to be_nil
        expect(new_block_definition[:fields].compact).to be_empty
        expect(populated_blocks(new_block_definition)).to be_empty
        expect(new_method_scope[:blocks][:body][:reachable]).to be_nil
        expect(children(new_method_scope, :body).size).to eq(1)

        expect(new_instance_node[:kind]).to eq(:new_instance)
        expect(new_instance_node[:line]).to eql(2)
        expect(new_instance_node[:fields].compact.size).to eq(1)
        expect(new_instance_node[:fields].fetch(:forwarding)).to be(true)
        expect(populated_blocks(new_instance_node).keys).to contain_exactly(:block)
        expect(new_instance_node[:blocks][:block][:reachable]).to be_nil
        expect(children(new_instance_node, :block).size).to eq(1)

        expect(new_block_argument[:kind]).to eq(:block_argument)
        expect(new_block_argument[:line]).to eql(2)
        expect(new_block_argument[:fields].compact).to be_empty
        expect(populated_blocks(new_block_argument).keys).to contain_exactly(:expression)
        expect(new_block_argument[:blocks][:expression][:reachable]).to be_nil
        expect(children(new_block_argument, :expression).size).to eq(1)

        expect(new_block_read[:kind]).to eq(:local_variable_read)
        expect(new_block_read[:line]).to eql(2)
        expect(new_block_read[:fields].compact.size).to eq(1)
        expect(new_block_read[:fields].fetch(:variable)).to eql(new_block_definition.fetch(:id))
        expect(populated_blocks(new_block_read)).to be_empty
      end
    end

    context "with a raise exception that forwards the arguments of its method with ..." do
      let(:source) { <<~RUBY }
        def raise(...)
          Primitive.raise_exception(...)
        end
      RUBY

      let(:raise_method) { statements.fetch(0) }
      let(:raise_method_scope) { children(raise_method, :body).fetch(0) }
      let(:return_value) { children(raise_method_scope, :variables).fetch(1) }
      let(:variable_definition_node) { children(raise_method_scope, :variables).fetch(0) }
      let(:raise_exception_node) { children(raise_method_scope, :body).fetch(0) }

      it do # rubocop:disable Metrics/BlockLength
        expect(variable_definitions.size).to eq(1)

        expect(self_definition[:kind]).to eq(:variable_definition)
        expect(self_definition[:line]).to be_nil
        expect(self_definition[:fields].compact.size).to eq(1)
        expect(self_definition[:fields].fetch(:name)).to eq(:self)
        expect(populated_blocks(self_definition)).to be_empty
        expect(statements.size).to eq(1)

        expect(raise_method[:kind]).to eq(:method_definition)
        expect(raise_method[:line]).to eql(1)
        expect(raise_method[:fields].compact.size).to eq(4)
        expect(raise_method[:fields].fetch(:name)).to eq(:raise)
        expect(raise_method[:fields].fetch(:kind)).to eq(:def)
        expect(raise_method[:fields].fetch(:forwarding)).to be(true)
        expect(raise_method[:fields].fetch(:return_variable)).to eql(return_value.fetch(:id))
        expect(populated_blocks(raise_method).keys).to contain_exactly(:body)
        expect(raise_method[:blocks][:body][:reachable]).to be_nil
        expect(children(raise_method, :body).size).to eq(1)

        expect(raise_method_scope[:kind]).to eq(:scope)
        expect(raise_method_scope[:line]).to eql(1)
        expect(raise_method_scope[:fields].compact).to be_empty
        expect(populated_blocks(raise_method_scope).keys).to contain_exactly(:variables, :body)
        expect(raise_method_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(raise_method_scope, :variables).size).to eq(2)

        expect(variable_definition_node[:kind]).to eq(:variable_definition)
        expect(variable_definition_node[:line]).to be_nil
        expect(variable_definition_node[:fields].compact.size).to eq(1)
        expect(variable_definition_node[:fields].fetch(:name)).to eq(:self)
        expect(populated_blocks(variable_definition_node)).to be_empty

        expect(return_value[:kind]).to eq(:variable_definition)
        expect(return_value[:line]).to be_nil
        expect(return_value[:fields].compact).to be_empty
        expect(populated_blocks(return_value)).to be_empty
        expect(raise_method_scope[:blocks][:body][:reachable]).to be_nil
        expect(children(raise_method_scope, :body).size).to eq(1)

        expect(raise_exception_node[:kind]).to eq(:raise_exception)
        expect(raise_exception_node[:line]).to eql(2)
        expect(raise_exception_node[:fields].compact.size).to eq(1)
        expect(raise_exception_node[:fields].fetch(:forwarding)).to be(true)
        expect(populated_blocks(raise_exception_node)).to be_empty
      end
    end

    context "with a raise exception that passes an argument" do
      let(:source) { "Primitive.raise_exception(1)\n" }
      let(:raise_exception_node) { statements.fetch(0) }
      let(:argument_node) { children(raise_exception_node, :arguments).fetch(0) }
      let(:integer_node) { children(argument_node, :value).fetch(0) }

      it do
        expect(variable_definitions.size).to eq(1)

        expect(self_definition[:kind]).to eq(:variable_definition)
        expect(self_definition[:line]).to be_nil
        expect(self_definition[:fields].compact.size).to eq(1)
        expect(self_definition[:fields].fetch(:name)).to eq(:self)
        expect(populated_blocks(self_definition)).to be_empty
        expect(statements.size).to eq(1)

        expect(raise_exception_node[:kind]).to eq(:raise_exception)
        expect(raise_exception_node[:line]).to eql(1)
        expect(raise_exception_node[:fields].compact.size).to eq(1)
        expect(raise_exception_node[:fields].fetch(:forwarding)).to be(false)
        expect(populated_blocks(raise_exception_node).keys).to contain_exactly(:arguments)
        expect(raise_exception_node[:blocks][:arguments][:reachable]).to be_nil
        expect(children(raise_exception_node, :arguments).size).to eq(1)

        expect(argument_node[:kind]).to eq(:argument)
        expect(argument_node[:line]).to eql(1)
        expect(argument_node[:fields].compact).to be_empty
        expect(populated_blocks(argument_node).keys).to contain_exactly(:value)
        expect(argument_node[:blocks][:value][:reachable]).to be_nil
        expect(children(argument_node, :value).size).to eq(1)

        expect(integer_node[:kind]).to eq(:integer)
        expect(integer_node[:line]).to eql(1)
        expect(integer_node[:fields].compact.size).to eq(1)
        expect(integer_node[:fields].fetch(:value)).to eql(1)
        expect(populated_blocks(integer_node)).to be_empty
      end
    end

    context "with an if with elsif and else" do
      let(:source) { <<~RUBY }
        if A
          1
        elsif B
          2
        else
          3
        end
      RUBY

      let(:if_node) { statements.fetch(0) }
      let(:constant_read_node) { children(if_node, :predicate).fetch(0) }
      let(:integer_node) { children(if_node, :statements).fetch(0) }
      let(:if_node2) { children(if_node, :subsequent).fetch(0) }
      let(:constant_read_node2) { children(if_node2, :predicate).fetch(0) }
      let(:integer_node2) { children(if_node2, :statements).fetch(0) }
      let(:integer_node3) { children(if_node2, :subsequent).fetch(0) }

      it do # rubocop:disable Metrics/BlockLength
        expect(variable_definitions.size).to eq(1)

        expect(self_definition[:kind]).to eq(:variable_definition)
        expect(self_definition[:line]).to be_nil
        expect(self_definition[:fields].compact.size).to eq(1)
        expect(self_definition[:fields].fetch(:name)).to eq(:self)
        expect(populated_blocks(self_definition)).to be_empty
        expect(statements.size).to eq(1)

        expect(if_node[:kind]).to eq(:if)
        expect(if_node[:line]).to eql(1)
        expect(if_node[:fields].compact).to be_empty
        expect(populated_blocks(if_node).keys).to contain_exactly(:predicate, :statements, :subsequent)
        expect(if_node[:blocks][:predicate][:reachable]).to be_nil
        expect(children(if_node, :predicate).size).to eq(1)

        expect(constant_read_node[:kind]).to eq(:constant_read)
        expect(constant_read_node[:line]).to eql(1)
        expect(constant_read_node[:fields].compact.size).to eq(2)
        expect(constant_read_node[:fields].fetch(:name)).to eq(:A)
        expect(constant_read_node[:fields].fetch(:qualified)).to be(false)
        expect(populated_blocks(constant_read_node)).to be_empty
        expect(if_node[:blocks][:statements][:reachable]).to be_nil
        expect(children(if_node, :statements).size).to eq(1)

        expect(integer_node[:kind]).to eq(:integer)
        expect(integer_node[:line]).to eql(2)
        expect(integer_node[:fields].compact.size).to eq(1)
        expect(integer_node[:fields].fetch(:value)).to eql(1)
        expect(populated_blocks(integer_node)).to be_empty
        expect(if_node[:blocks][:subsequent][:reachable]).to be_nil
        expect(children(if_node, :subsequent).size).to eq(1)

        expect(if_node2[:kind]).to eq(:if)
        expect(if_node2[:line]).to eql(3)
        expect(if_node2[:fields].compact).to be_empty
        expect(populated_blocks(if_node2).keys).to contain_exactly(:predicate, :statements, :subsequent)
        expect(if_node2[:blocks][:predicate][:reachable]).to be_nil
        expect(children(if_node2, :predicate).size).to eq(1)

        expect(constant_read_node2[:kind]).to eq(:constant_read)
        expect(constant_read_node2[:line]).to eql(3)
        expect(constant_read_node2[:fields].compact.size).to eq(2)
        expect(constant_read_node2[:fields].fetch(:name)).to eq(:B)
        expect(constant_read_node2[:fields].fetch(:qualified)).to be(false)
        expect(populated_blocks(constant_read_node2)).to be_empty
        expect(if_node2[:blocks][:statements][:reachable]).to be_nil
        expect(children(if_node2, :statements).size).to eq(1)

        expect(integer_node2[:kind]).to eq(:integer)
        expect(integer_node2[:line]).to eql(4)
        expect(integer_node2[:fields].compact.size).to eq(1)
        expect(integer_node2[:fields].fetch(:value)).to eql(2)
        expect(populated_blocks(integer_node2)).to be_empty
        expect(if_node2[:blocks][:subsequent][:reachable]).to be_nil
        expect(children(if_node2, :subsequent).size).to eq(1)

        expect(integer_node3[:kind]).to eq(:integer)
        expect(integer_node3[:line]).to eql(6)
        expect(integer_node3[:fields].compact.size).to eq(1)
        expect(integer_node3[:fields].fetch(:value)).to eql(3)
        expect(populated_blocks(integer_node3)).to be_empty
      end
    end

    context "with a modifier if" do
      let(:source) { "1 if A" }
      let(:if_node) { statements.fetch(0) }
      let(:constant_read_node) { children(if_node, :predicate).fetch(0) }
      let(:integer_node) { children(if_node, :statements).fetch(0) }

      it do # rubocop:disable Metrics/BlockLength
        expect(variable_definitions.size).to eq(1)

        expect(self_definition[:kind]).to eq(:variable_definition)
        expect(self_definition[:line]).to be_nil
        expect(self_definition[:fields].compact.size).to eq(1)
        expect(self_definition[:fields].fetch(:name)).to eq(:self)
        expect(populated_blocks(self_definition)).to be_empty
        expect(statements.size).to eq(1)

        expect(if_node[:kind]).to eq(:if)
        expect(if_node[:line]).to eql(1)
        expect(if_node[:fields].compact).to be_empty
        expect(populated_blocks(if_node).keys).to contain_exactly(:predicate, :statements)
        expect(if_node[:blocks][:predicate][:reachable]).to be_nil
        expect(children(if_node, :predicate).size).to eq(1)

        expect(constant_read_node[:kind]).to eq(:constant_read)
        expect(constant_read_node[:line]).to eql(1)
        expect(constant_read_node[:fields].compact.size).to eq(2)
        expect(constant_read_node[:fields].fetch(:name)).to eq(:A)
        expect(constant_read_node[:fields].fetch(:qualified)).to be(false)
        expect(populated_blocks(constant_read_node)).to be_empty
        expect(if_node[:blocks][:statements][:reachable]).to be_nil
        expect(children(if_node, :statements).size).to eq(1)

        expect(integer_node[:kind]).to eq(:integer)
        expect(integer_node[:line]).to eql(1)
        expect(integer_node[:fields].compact.size).to eq(1)
        expect(integer_node[:fields].fetch(:value)).to eql(1)
        expect(populated_blocks(integer_node)).to be_empty
      end
    end

    context "with a conditional operator" do
      let(:source) { "A ? 1 : 2" }
      let(:if_node) { statements.fetch(0) }
      let(:constant_read_node) { children(if_node, :predicate).fetch(0) }
      let(:integer_node) { children(if_node, :statements).fetch(0) }
      let(:integer_node2) { children(if_node, :subsequent).fetch(0) }

      it do # rubocop:disable Metrics/BlockLength
        expect(variable_definitions.size).to eq(1)

        expect(self_definition[:kind]).to eq(:variable_definition)
        expect(self_definition[:line]).to be_nil
        expect(self_definition[:fields].compact.size).to eq(1)
        expect(self_definition[:fields].fetch(:name)).to eq(:self)
        expect(populated_blocks(self_definition)).to be_empty
        expect(statements.size).to eq(1)

        expect(if_node[:kind]).to eq(:if)
        expect(if_node[:line]).to eql(1)
        expect(if_node[:fields].compact).to be_empty
        expect(populated_blocks(if_node).keys).to contain_exactly(:predicate, :statements, :subsequent)
        expect(if_node[:blocks][:predicate][:reachable]).to be_nil
        expect(children(if_node, :predicate).size).to eq(1)

        expect(constant_read_node[:kind]).to eq(:constant_read)
        expect(constant_read_node[:line]).to eql(1)
        expect(constant_read_node[:fields].compact.size).to eq(2)
        expect(constant_read_node[:fields].fetch(:name)).to eq(:A)
        expect(constant_read_node[:fields].fetch(:qualified)).to be(false)
        expect(populated_blocks(constant_read_node)).to be_empty
        expect(if_node[:blocks][:statements][:reachable]).to be_nil
        expect(children(if_node, :statements).size).to eq(1)

        expect(integer_node[:kind]).to eq(:integer)
        expect(integer_node[:line]).to eql(1)
        expect(integer_node[:fields].compact.size).to eq(1)
        expect(integer_node[:fields].fetch(:value)).to eql(1)
        expect(populated_blocks(integer_node)).to be_empty
        expect(if_node[:blocks][:subsequent][:reachable]).to be_nil
        expect(children(if_node, :subsequent).size).to eq(1)

        expect(integer_node2[:kind]).to eq(:integer)
        expect(integer_node2[:line]).to eql(1)
        expect(integer_node2[:fields].compact.size).to eq(1)
        expect(integer_node2[:fields].fetch(:value)).to eql(2)
        expect(populated_blocks(integer_node2)).to be_empty
      end
    end

    context "with an unless with else" do
      let(:source) { <<~RUBY }
        unless A
          1
        else
          2
        end
      RUBY

      let(:unless_node) { statements.fetch(0) }
      let(:constant_read_node) { children(unless_node, :predicate).fetch(0) }
      let(:integer_node) { children(unless_node, :statements).fetch(0) }
      let(:integer_node2) { children(unless_node, :else_clause).fetch(0) }

      it do # rubocop:disable Metrics/BlockLength
        expect(variable_definitions.size).to eq(1)

        expect(self_definition[:kind]).to eq(:variable_definition)
        expect(self_definition[:line]).to be_nil
        expect(self_definition[:fields].compact.size).to eq(1)
        expect(self_definition[:fields].fetch(:name)).to eq(:self)
        expect(populated_blocks(self_definition)).to be_empty
        expect(statements.size).to eq(1)

        expect(unless_node[:kind]).to eq(:unless)
        expect(unless_node[:line]).to eql(1)
        expect(unless_node[:fields].compact).to be_empty
        expect(populated_blocks(unless_node).keys).to contain_exactly(:predicate, :statements, :else_clause)
        expect(unless_node[:blocks][:predicate][:reachable]).to be_nil
        expect(children(unless_node, :predicate).size).to eq(1)

        expect(constant_read_node[:kind]).to eq(:constant_read)
        expect(constant_read_node[:line]).to eql(1)
        expect(constant_read_node[:fields].compact.size).to eq(2)
        expect(constant_read_node[:fields].fetch(:name)).to eq(:A)
        expect(constant_read_node[:fields].fetch(:qualified)).to be(false)
        expect(populated_blocks(constant_read_node)).to be_empty
        expect(unless_node[:blocks][:statements][:reachable]).to be_nil
        expect(children(unless_node, :statements).size).to eq(1)

        expect(integer_node[:kind]).to eq(:integer)
        expect(integer_node[:line]).to eql(2)
        expect(integer_node[:fields].compact.size).to eq(1)
        expect(integer_node[:fields].fetch(:value)).to eql(1)
        expect(populated_blocks(integer_node)).to be_empty
        expect(unless_node[:blocks][:else_clause][:reachable]).to be_nil
        expect(children(unless_node, :else_clause).size).to eq(1)

        expect(integer_node2[:kind]).to eq(:integer)
        expect(integer_node2[:line]).to eql(4)
        expect(integer_node2[:fields].compact.size).to eq(1)
        expect(integer_node2[:fields].fetch(:value)).to eql(2)
        expect(populated_blocks(integer_node2)).to be_empty
      end
    end

    context "with a case with a value, a when clause with two conditions and else" do
      let(:source) { <<~RUBY }
        case A
        when 1, 2
          3
        else
          4
        end
      RUBY

      let(:case_node) { statements.fetch(0) }
      let(:when_node) { children(case_node, :conditions).fetch(0) }
      let(:constant_read_node) { children(case_node, :predicate).fetch(0) }
      let(:integer_node) { children(case_node, :else_clause).fetch(0) }
      let(:integer_node2) { children(when_node, :statements).fetch(0) }
      let(:call_node) { children(when_node, :conditions).fetch(0) }
      let(:integer_node3) { children(call_node, :receiver).fetch(0) }
      let(:argument_node) { children(call_node, :arguments).fetch(0) }
      let(:case_subject_node) { children(argument_node, :value).fetch(0) }
      let(:call_node2) { children(when_node, :conditions).fetch(1) }
      let(:integer_node4) { children(call_node2, :receiver).fetch(0) }
      let(:argument_node2) { children(call_node2, :arguments).fetch(0) }
      let(:case_subject_node2) { children(argument_node2, :value).fetch(0) }

      it do # rubocop:disable Metrics/BlockLength
        expect(variable_definitions.size).to eq(1)

        expect(self_definition[:kind]).to eq(:variable_definition)
        expect(self_definition[:line]).to be_nil
        expect(self_definition[:fields].compact.size).to eq(1)
        expect(self_definition[:fields].fetch(:name)).to eq(:self)
        expect(populated_blocks(self_definition)).to be_empty
        expect(statements.size).to eq(1)

        expect(case_node[:kind]).to eq(:case)
        expect(case_node[:line]).to eql(1)
        expect(case_node[:fields].compact).to be_empty
        expect(populated_blocks(case_node).keys).to contain_exactly(:predicate, :else_clause, :conditions)
        expect(case_node[:blocks][:predicate][:reachable]).to be_nil
        expect(children(case_node, :predicate).size).to eq(1)

        expect(constant_read_node[:kind]).to eq(:constant_read)
        expect(constant_read_node[:line]).to eql(1)
        expect(constant_read_node[:fields].compact.size).to eq(2)
        expect(constant_read_node[:fields].fetch(:name)).to eq(:A)
        expect(constant_read_node[:fields].fetch(:qualified)).to be(false)
        expect(populated_blocks(constant_read_node)).to be_empty
        expect(case_node[:blocks][:else_clause][:reachable]).to be_nil
        expect(children(case_node, :else_clause).size).to eq(1)

        expect(integer_node[:kind]).to eq(:integer)
        expect(integer_node[:line]).to eql(5)
        expect(integer_node[:fields].compact.size).to eq(1)
        expect(integer_node[:fields].fetch(:value)).to eql(4)
        expect(populated_blocks(integer_node)).to be_empty
        expect(children(case_node, :conditions).size).to eq(1)

        expect(when_node[:kind]).to eq(:when)
        expect(when_node[:line]).to eql(2)
        expect(when_node[:fields].compact).to be_empty
        expect(populated_blocks(when_node).keys).to contain_exactly(:statements, :conditions)
        expect(when_node[:blocks][:statements][:reachable]).to be_nil
        expect(children(when_node, :statements).size).to eq(1)

        expect(integer_node2[:kind]).to eq(:integer)
        expect(integer_node2[:line]).to eql(3)
        expect(integer_node2[:fields].compact.size).to eq(1)
        expect(integer_node2[:fields].fetch(:value)).to eql(3)
        expect(populated_blocks(integer_node2)).to be_empty
        expect(children(when_node, :conditions).size).to eq(2)

        expect(call_node[:kind]).to eq(:call)
        expect(call_node[:line]).to eql(2)
        expect(call_node[:fields].compact.size).to eq(4)
        expect(call_node[:fields].fetch(:name)).to eq(:===)
        expect(call_node[:fields].fetch(:safe_navigation)).to be(false)
        expect(call_node[:fields].fetch(:forwarding)).to be(false)
        expect(call_node[:fields].fetch(:attribute_write)).to be(false)
        expect(populated_blocks(call_node).keys).to contain_exactly(:receiver, :arguments)
        expect(call_node[:blocks][:receiver][:reachable]).to be_nil
        expect(children(call_node, :receiver).size).to eq(1)

        expect(integer_node3[:kind]).to eq(:integer)
        expect(integer_node3[:line]).to eql(2)
        expect(integer_node3[:fields].compact.size).to eq(1)
        expect(integer_node3[:fields].fetch(:value)).to eql(1)
        expect(populated_blocks(integer_node3)).to be_empty
        expect(call_node[:blocks][:arguments][:reachable]).to be_nil
        expect(children(call_node, :arguments).size).to eq(1)

        expect(argument_node[:kind]).to eq(:argument)
        expect(argument_node[:line]).to eql(2)
        expect(argument_node[:fields].compact).to be_empty
        expect(populated_blocks(argument_node).keys).to contain_exactly(:value)
        expect(argument_node[:blocks][:value][:reachable]).to be_nil
        expect(children(argument_node, :value).size).to eq(1)

        expect(case_subject_node[:kind]).to eq(:case_subject)
        expect(case_subject_node[:line]).to eql(2)
        expect(case_subject_node[:fields].compact).to be_empty
        expect(populated_blocks(case_subject_node)).to be_empty

        expect(call_node2[:kind]).to eq(:call)
        expect(call_node2[:line]).to eql(2)
        expect(call_node2[:fields].compact.size).to eq(4)
        expect(call_node2[:fields].fetch(:name)).to eq(:===)
        expect(call_node2[:fields].fetch(:safe_navigation)).to be(false)
        expect(call_node2[:fields].fetch(:forwarding)).to be(false)
        expect(call_node2[:fields].fetch(:attribute_write)).to be(false)
        expect(populated_blocks(call_node2).keys).to contain_exactly(:receiver, :arguments)
        expect(call_node2[:blocks][:receiver][:reachable]).to be_nil
        expect(children(call_node2, :receiver).size).to eq(1)

        expect(integer_node4[:kind]).to eq(:integer)
        expect(integer_node4[:line]).to eql(2)
        expect(integer_node4[:fields].compact.size).to eq(1)
        expect(integer_node4[:fields].fetch(:value)).to eql(2)
        expect(populated_blocks(integer_node4)).to be_empty
        expect(call_node2[:blocks][:arguments][:reachable]).to be_nil
        expect(children(call_node2, :arguments).size).to eq(1)

        expect(argument_node2[:kind]).to eq(:argument)
        expect(argument_node2[:line]).to eql(2)
        expect(argument_node2[:fields].compact).to be_empty
        expect(populated_blocks(argument_node2).keys).to contain_exactly(:value)
        expect(argument_node2[:blocks][:value][:reachable]).to be_nil
        expect(children(argument_node2, :value).size).to eq(1)

        expect(case_subject_node2[:kind]).to eq(:case_subject)
        expect(case_subject_node2[:line]).to eql(2)
        expect(case_subject_node2[:fields].compact).to be_empty
        expect(populated_blocks(case_subject_node2)).to be_empty
      end
    end

    context "with a case without a value" do
      let(:source) { <<~RUBY }
        case
        when A then 1
        end
      RUBY

      let(:case_node) { statements.fetch(0) }
      let(:when_node) { children(case_node, :conditions).fetch(0) }
      let(:constant_read_node) { children(when_node, :conditions).fetch(0) }
      let(:integer_node) { children(when_node, :statements).fetch(0) }

      it do # rubocop:disable Metrics/BlockLength
        expect(variable_definitions.size).to eq(1)

        expect(self_definition[:kind]).to eq(:variable_definition)
        expect(self_definition[:line]).to be_nil
        expect(self_definition[:fields].compact.size).to eq(1)
        expect(self_definition[:fields].fetch(:name)).to eq(:self)
        expect(populated_blocks(self_definition)).to be_empty
        expect(statements.size).to eq(1)

        expect(case_node[:kind]).to eq(:case)
        expect(case_node[:line]).to eql(1)
        expect(case_node[:fields].compact).to be_empty
        expect(populated_blocks(case_node).keys).to contain_exactly(:conditions)
        expect(case_node[:blocks][:conditions][:reachable]).to be_nil
        expect(children(case_node, :conditions).size).to eq(1)

        expect(when_node[:kind]).to eq(:when)
        expect(when_node[:line]).to eql(2)
        expect(when_node[:fields].compact).to be_empty
        expect(populated_blocks(when_node).keys).to contain_exactly(:conditions, :statements)
        expect(when_node[:blocks][:conditions][:reachable]).to be_nil
        expect(children(when_node, :conditions).size).to eq(1)

        expect(constant_read_node[:kind]).to eq(:constant_read)
        expect(constant_read_node[:line]).to eql(2)
        expect(constant_read_node[:fields].compact.size).to eq(2)
        expect(constant_read_node[:fields].fetch(:name)).to eq(:A)
        expect(constant_read_node[:fields].fetch(:qualified)).to be(false)
        expect(populated_blocks(constant_read_node)).to be_empty
        expect(when_node[:blocks][:statements][:reachable]).to be_nil
        expect(children(when_node, :statements).size).to eq(1)

        expect(integer_node[:kind]).to eq(:integer)
        expect(integer_node[:line]).to eql(2)
        expect(integer_node[:fields].compact.size).to eq(1)
        expect(integer_node[:fields].fetch(:value)).to eql(1)
        expect(populated_blocks(integer_node)).to be_empty
      end
    end

    context "with short-circuit operators" do
      let(:source) { "A && B || C" }
      let(:or_node) { statements.fetch(0) }
      let(:and_node) { children(or_node, :left).fetch(0) }
      let(:constant_read_node) { children(and_node, :left).fetch(0) }
      let(:constant_read_node2) { children(and_node, :right).fetch(0) }
      let(:constant_read_node3) { children(or_node, :right).fetch(0) }

      it do # rubocop:disable Metrics/BlockLength
        expect(variable_definitions.size).to eq(1)

        expect(self_definition[:kind]).to eq(:variable_definition)
        expect(self_definition[:line]).to be_nil
        expect(self_definition[:fields].compact.size).to eq(1)
        expect(self_definition[:fields].fetch(:name)).to eq(:self)
        expect(populated_blocks(self_definition)).to be_empty
        expect(statements.size).to eq(1)

        expect(or_node[:kind]).to eq(:or)
        expect(or_node[:line]).to eql(1)
        expect(or_node[:fields].compact).to be_empty
        expect(populated_blocks(or_node).keys).to contain_exactly(:left, :right)
        expect(or_node[:blocks][:left][:reachable]).to be_nil
        expect(children(or_node, :left).size).to eq(1)

        expect(and_node[:kind]).to eq(:and)
        expect(and_node[:line]).to eql(1)
        expect(and_node[:fields].compact).to be_empty
        expect(populated_blocks(and_node).keys).to contain_exactly(:left, :right)
        expect(and_node[:blocks][:left][:reachable]).to be_nil
        expect(children(and_node, :left).size).to eq(1)

        expect(constant_read_node[:kind]).to eq(:constant_read)
        expect(constant_read_node[:line]).to eql(1)
        expect(constant_read_node[:fields].compact.size).to eq(2)
        expect(constant_read_node[:fields].fetch(:name)).to eq(:A)
        expect(constant_read_node[:fields].fetch(:qualified)).to be(false)
        expect(populated_blocks(constant_read_node)).to be_empty
        expect(and_node[:blocks][:right][:reachable]).to be_nil
        expect(children(and_node, :right).size).to eq(1)

        expect(constant_read_node2[:kind]).to eq(:constant_read)
        expect(constant_read_node2[:line]).to eql(1)
        expect(constant_read_node2[:fields].compact.size).to eq(2)
        expect(constant_read_node2[:fields].fetch(:name)).to eq(:B)
        expect(constant_read_node2[:fields].fetch(:qualified)).to be(false)
        expect(populated_blocks(constant_read_node2)).to be_empty
        expect(or_node[:blocks][:right][:reachable]).to be_nil
        expect(children(or_node, :right).size).to eq(1)

        expect(constant_read_node3[:kind]).to eq(:constant_read)
        expect(constant_read_node3[:line]).to eql(1)
        expect(constant_read_node3[:fields].compact.size).to eq(2)
        expect(constant_read_node3[:fields].fetch(:name)).to eq(:C)
        expect(constant_read_node3[:fields].fetch(:qualified)).to be(false)
        expect(populated_blocks(constant_read_node3)).to be_empty
      end
    end

    context "with a while loop" do
      let(:source) { <<~RUBY }
        while A
          1
        end
      RUBY

      let(:while_node) { statements.fetch(0) }
      let(:constant_read_node) { children(while_node, :predicate).fetch(0) }
      let(:integer_node) { children(while_node, :statements).fetch(0) }

      it do # rubocop:disable Metrics/BlockLength
        expect(variable_definitions.size).to eq(1)

        expect(self_definition[:kind]).to eq(:variable_definition)
        expect(self_definition[:line]).to be_nil
        expect(self_definition[:fields].compact.size).to eq(1)
        expect(self_definition[:fields].fetch(:name)).to eq(:self)
        expect(populated_blocks(self_definition)).to be_empty
        expect(statements.size).to eq(1)

        expect(while_node[:kind]).to eq(:while)
        expect(while_node[:line]).to eql(1)
        expect(while_node[:fields].compact.size).to eq(1)
        expect(while_node[:fields].fetch(:begin_modifier)).to be(false)
        expect(populated_blocks(while_node).keys).to contain_exactly(:predicate, :statements)
        expect(while_node[:blocks][:predicate][:reachable]).to be_nil
        expect(children(while_node, :predicate).size).to eq(1)

        expect(constant_read_node[:kind]).to eq(:constant_read)
        expect(constant_read_node[:line]).to eql(1)
        expect(constant_read_node[:fields].compact.size).to eq(2)
        expect(constant_read_node[:fields].fetch(:name)).to eq(:A)
        expect(constant_read_node[:fields].fetch(:qualified)).to be(false)
        expect(populated_blocks(constant_read_node)).to be_empty
        expect(while_node[:blocks][:statements][:reachable]).to be_nil
        expect(children(while_node, :statements).size).to eq(1)

        expect(integer_node[:kind]).to eq(:integer)
        expect(integer_node[:line]).to eql(2)
        expect(integer_node[:fields].compact.size).to eq(1)
        expect(integer_node[:fields].fetch(:value)).to eql(1)
        expect(populated_blocks(integer_node)).to be_empty
      end
    end

    context "with an until loop" do
      let(:source) { <<~RUBY }
        until A
          1
        end
      RUBY

      let(:until_node) { statements.fetch(0) }
      let(:constant_read_node) { children(until_node, :predicate).fetch(0) }
      let(:integer_node) { children(until_node, :statements).fetch(0) }

      it do # rubocop:disable Metrics/BlockLength
        expect(variable_definitions.size).to eq(1)

        expect(self_definition[:kind]).to eq(:variable_definition)
        expect(self_definition[:line]).to be_nil
        expect(self_definition[:fields].compact.size).to eq(1)
        expect(self_definition[:fields].fetch(:name)).to eq(:self)
        expect(populated_blocks(self_definition)).to be_empty
        expect(statements.size).to eq(1)

        expect(until_node[:kind]).to eq(:until)
        expect(until_node[:line]).to eql(1)
        expect(until_node[:fields].compact.size).to eq(1)
        expect(until_node[:fields].fetch(:begin_modifier)).to be(false)
        expect(populated_blocks(until_node).keys).to contain_exactly(:predicate, :statements)
        expect(until_node[:blocks][:predicate][:reachable]).to be_nil
        expect(children(until_node, :predicate).size).to eq(1)

        expect(constant_read_node[:kind]).to eq(:constant_read)
        expect(constant_read_node[:line]).to eql(1)
        expect(constant_read_node[:fields].compact.size).to eq(2)
        expect(constant_read_node[:fields].fetch(:name)).to eq(:A)
        expect(constant_read_node[:fields].fetch(:qualified)).to be(false)
        expect(populated_blocks(constant_read_node)).to be_empty
        expect(until_node[:blocks][:statements][:reachable]).to be_nil
        expect(children(until_node, :statements).size).to eq(1)

        expect(integer_node[:kind]).to eq(:integer)
        expect(integer_node[:line]).to eql(2)
        expect(integer_node[:fields].compact.size).to eq(1)
        expect(integer_node[:fields].fetch(:value)).to eql(1)
        expect(populated_blocks(integer_node)).to be_empty
      end
    end

    context "with a for loop" do
      let(:source) { <<~RUBY }
        for x in [1]
          x
        end
      RUBY

      let(:x_definition) { variable_definitions.fetch(1) }
      let(:for_node) { statements.fetch(0) }
      let(:array_node) { children(for_node, :collection).fetch(0) }
      let(:integer_node) { children(array_node, :elements).fetch(0) }
      let(:local_variable_read_node) { children(for_node, :statements).fetch(0) }

      it do # rubocop:disable Metrics/BlockLength
        expect(variable_definitions.size).to eq(2)

        expect(self_definition[:kind]).to eq(:variable_definition)
        expect(self_definition[:line]).to be_nil
        expect(self_definition[:fields].compact.size).to eq(1)
        expect(self_definition[:fields].fetch(:name)).to eq(:self)
        expect(populated_blocks(self_definition)).to be_empty

        expect(x_definition[:kind]).to eq(:variable_definition)
        expect(x_definition[:line]).to be_nil
        expect(x_definition[:fields].compact.size).to eq(1)
        expect(x_definition[:fields].fetch(:name)).to eq(:x)
        expect(populated_blocks(x_definition)).to be_empty
        expect(statements.size).to eq(1)

        expect(for_node[:kind]).to eq(:for)
        expect(for_node[:line]).to eql(1)
        expect(for_node[:fields].compact.size).to eq(1)
        expect(for_node[:fields].fetch(:variable)).to eql(x_definition.fetch(:id))
        expect(populated_blocks(for_node).keys).to contain_exactly(:collection, :statements)
        expect(for_node[:blocks][:collection][:reachable]).to be_nil
        expect(children(for_node, :collection).size).to eq(1)

        expect(array_node[:kind]).to eq(:array)
        expect(array_node[:line]).to eql(1)
        expect(array_node[:fields].compact).to be_empty
        expect(populated_blocks(array_node).keys).to contain_exactly(:elements)
        expect(array_node[:blocks][:elements][:reachable]).to be_nil
        expect(children(array_node, :elements).size).to eq(1)

        expect(integer_node[:kind]).to eq(:integer)
        expect(integer_node[:line]).to eql(1)
        expect(integer_node[:fields].compact.size).to eq(1)
        expect(integer_node[:fields].fetch(:value)).to eql(1)
        expect(populated_blocks(integer_node)).to be_empty
        expect(for_node[:blocks][:statements][:reachable]).to be_nil
        expect(children(for_node, :statements).size).to eq(1)

        expect(local_variable_read_node[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node[:line]).to eql(2)
        expect(local_variable_read_node[:fields].compact.size).to eq(1)
        expect(local_variable_read_node[:fields].fetch(:variable)).to eql(x_definition.fetch(:id))
        expect(populated_blocks(local_variable_read_node)).to be_empty
      end
    end

    context "with a call with a block with parameters and a block local variable" do
      let(:source) { <<~RUBY }
        m do |x, y; z|
          x
        end
      RUBY

      let(:m_call) { statements.fetch(0) }
      let(:block_node) { children(m_call, :block).fetch(0) }
      let(:block_scope) { children(block_node, :body).fetch(0) }
      let(:return_value) { children(block_scope, :variables).fetch(3) }
      let(:x_definition) { children(block_scope, :variables).fetch(0) }
      let(:y_definition) { children(block_scope, :variables).fetch(1) }
      let(:parameter_node) { children(block_node, :positional_parameters).fetch(0) }
      let(:parameter_node2) { children(block_node, :positional_parameters).fetch(1) }
      let(:variable_definition_node) { children(block_scope, :variables).fetch(2) }
      let(:local_variable_read_node) { children(block_scope, :body).fetch(0) }

      it do # rubocop:disable Metrics/BlockLength
        expect(variable_definitions.size).to eq(1)

        expect(self_definition[:kind]).to eq(:variable_definition)
        expect(self_definition[:line]).to be_nil
        expect(self_definition[:fields].compact.size).to eq(1)
        expect(self_definition[:fields].fetch(:name)).to eq(:self)
        expect(populated_blocks(self_definition)).to be_empty
        expect(statements.size).to eq(1)

        expect(m_call[:kind]).to eq(:call)
        expect(m_call[:line]).to eql(1)
        expect(m_call[:fields].compact.size).to eq(4)
        expect(m_call[:fields].fetch(:name)).to eq(:m)
        expect(m_call[:fields].fetch(:safe_navigation)).to be(false)
        expect(m_call[:fields].fetch(:forwarding)).to be(false)
        expect(m_call[:fields].fetch(:attribute_write)).to be(false)
        expect(populated_blocks(m_call).keys).to contain_exactly(:block)
        expect(children(m_call, :block).size).to eq(1)

        expect(block_node[:kind]).to eq(:block)
        expect(block_node[:line]).to eql(1)
        expect(block_node[:fields].compact.size).to eq(2)
        expect(block_node[:fields].fetch(:trailing_comma)).to be(false)
        expect(block_node[:fields].fetch(:return_variable)).to eql(return_value.fetch(:id))
        expect(populated_blocks(block_node).keys).to contain_exactly(:positional_parameters, :body)
        expect(block_node[:blocks][:positional_parameters][:reachable]).to be_nil
        expect(children(block_node, :positional_parameters).size).to eq(2)

        expect(parameter_node[:kind]).to eq(:parameter)
        expect(parameter_node[:line]).to eql(1)
        expect(parameter_node[:fields].compact.size).to eq(1)
        expect(parameter_node[:fields].fetch(:variable)).to eql(x_definition.fetch(:id))
        expect(populated_blocks(parameter_node)).to be_empty

        expect(parameter_node2[:kind]).to eq(:parameter)
        expect(parameter_node2[:line]).to eql(1)
        expect(parameter_node2[:fields].compact.size).to eq(1)
        expect(parameter_node2[:fields].fetch(:variable)).to eql(y_definition.fetch(:id))
        expect(populated_blocks(parameter_node2)).to be_empty
        expect(block_node[:blocks][:body][:reachable]).to be_nil
        expect(children(block_node, :body).size).to eq(1)

        expect(block_scope[:kind]).to eq(:scope)
        expect(block_scope[:line]).to eql(1)
        expect(block_scope[:fields].compact).to be_empty
        expect(populated_blocks(block_scope).keys).to contain_exactly(:variables, :body)
        expect(block_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(block_scope, :variables).size).to eq(4)

        expect(x_definition[:kind]).to eq(:variable_definition)
        expect(x_definition[:line]).to be_nil
        expect(x_definition[:fields].compact.size).to eq(1)
        expect(x_definition[:fields].fetch(:name)).to eq(:x)
        expect(populated_blocks(x_definition)).to be_empty

        expect(y_definition[:kind]).to eq(:variable_definition)
        expect(y_definition[:line]).to be_nil
        expect(y_definition[:fields].compact.size).to eq(1)
        expect(y_definition[:fields].fetch(:name)).to eq(:y)
        expect(populated_blocks(y_definition)).to be_empty

        expect(variable_definition_node[:kind]).to eq(:variable_definition)
        expect(variable_definition_node[:line]).to be_nil
        expect(variable_definition_node[:fields].compact.size).to eq(1)
        expect(variable_definition_node[:fields].fetch(:name)).to eq(:z)
        expect(populated_blocks(variable_definition_node)).to be_empty

        expect(return_value[:kind]).to eq(:variable_definition)
        expect(return_value[:line]).to be_nil
        expect(return_value[:fields].compact).to be_empty
        expect(populated_blocks(return_value)).to be_empty
        expect(block_scope[:blocks][:body][:reachable]).to be_nil
        expect(children(block_scope, :body).size).to eq(1)

        expect(local_variable_read_node[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node[:line]).to eql(2)
        expect(local_variable_read_node[:fields].compact.size).to eq(1)
        expect(local_variable_read_node[:fields].fetch(:variable)).to eql(x_definition.fetch(:id))
        expect(populated_blocks(local_variable_read_node)).to be_empty
      end
    end

    context "with a call with a block with a trailing comma after its parameter" do
      let(:source) { "m { |x,| x }" }
      let(:m_call) { statements.fetch(0) }
      let(:block_node) { children(m_call, :block).fetch(0) }
      let(:block_scope) { children(block_node, :body).fetch(0) }
      let(:return_value) { children(block_scope, :variables).fetch(1) }
      let(:x_definition) { children(block_scope, :variables).fetch(0) }
      let(:parameter_node) { children(block_node, :positional_parameters).fetch(0) }
      let(:local_variable_read_node) { children(block_scope, :body).fetch(0) }

      it do # rubocop:disable Metrics/BlockLength
        expect(variable_definitions.size).to eq(1)

        expect(self_definition[:kind]).to eq(:variable_definition)
        expect(self_definition[:line]).to be_nil
        expect(self_definition[:fields].compact.size).to eq(1)
        expect(self_definition[:fields].fetch(:name)).to eq(:self)
        expect(populated_blocks(self_definition)).to be_empty
        expect(statements.size).to eq(1)

        expect(m_call[:kind]).to eq(:call)
        expect(m_call[:line]).to eql(1)
        expect(m_call[:fields].compact.size).to eq(4)
        expect(m_call[:fields].fetch(:name)).to eq(:m)
        expect(m_call[:fields].fetch(:safe_navigation)).to be(false)
        expect(m_call[:fields].fetch(:forwarding)).to be(false)
        expect(m_call[:fields].fetch(:attribute_write)).to be(false)
        expect(populated_blocks(m_call).keys).to contain_exactly(:block)
        expect(m_call[:blocks][:block][:reachable]).to be_nil
        expect(children(m_call, :block).size).to eq(1)

        expect(block_node[:kind]).to eq(:block)
        expect(block_node[:line]).to eql(1)
        expect(block_node[:fields].compact.size).to eq(2)
        expect(block_node[:fields].fetch(:trailing_comma)).to be(true)
        expect(block_node[:fields].fetch(:return_variable)).to eql(return_value.fetch(:id))
        expect(populated_blocks(block_node).keys).to contain_exactly(:positional_parameters, :body)
        expect(block_node[:blocks][:positional_parameters][:reachable]).to be_nil
        expect(children(block_node, :positional_parameters).size).to eq(1)

        expect(parameter_node[:kind]).to eq(:parameter)
        expect(parameter_node[:line]).to eql(1)
        expect(parameter_node[:fields].compact.size).to eq(1)
        expect(parameter_node[:fields].fetch(:variable)).to eql(x_definition.fetch(:id))
        expect(populated_blocks(parameter_node)).to be_empty
        expect(block_node[:blocks][:body][:reachable]).to be_nil
        expect(children(block_node, :body).size).to eq(1)

        expect(block_scope[:kind]).to eq(:scope)
        expect(block_scope[:line]).to eql(1)
        expect(block_scope[:fields].compact).to be_empty
        expect(populated_blocks(block_scope).keys).to contain_exactly(:variables, :body)
        expect(block_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(block_scope, :variables).size).to eq(2)

        expect(x_definition[:kind]).to eq(:variable_definition)
        expect(x_definition[:line]).to be_nil
        expect(x_definition[:fields].compact.size).to eq(1)
        expect(x_definition[:fields].fetch(:name)).to eq(:x)
        expect(populated_blocks(x_definition)).to be_empty

        expect(return_value[:kind]).to eq(:variable_definition)
        expect(return_value[:line]).to be_nil
        expect(return_value[:fields].compact).to be_empty
        expect(populated_blocks(return_value)).to be_empty
        expect(block_scope[:blocks][:body][:reachable]).to be_nil
        expect(children(block_scope, :body).size).to eq(1)

        expect(local_variable_read_node[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node[:line]).to eql(1)
        expect(local_variable_read_node[:fields].compact.size).to eq(1)
        expect(local_variable_read_node[:fields].fetch(:variable)).to eql(x_definition.fetch(:id))
        expect(populated_blocks(local_variable_read_node)).to be_empty
      end
    end

    context "with a block that reads a local variable and a constant from outside it" do
      let(:source) { <<~RUBY }
        a = 1
        m { a + C }
      RUBY

      let(:a_definition) { variable_definitions.fetch(1) }
      let(:m_call) { statements.fetch(1) }
      let(:block_node) { children(m_call, :block).fetch(0) }
      let(:block_scope) { children(block_node, :body).fetch(0) }
      let(:return_value) { children(block_scope, :variables).fetch(0) }
      let(:write_a) { statements.fetch(0) }
      let(:local_variable_target_node) { children(write_a, :target).fetch(0) }
      let(:integer_node) { children(write_a, :value).fetch(0) }
      let(:call_node) { children(block_scope, :body).fetch(0) }
      let(:local_variable_read_node) { children(call_node, :receiver).fetch(0) }
      let(:argument_node) { children(call_node, :arguments).fetch(0) }
      let(:constant_read_node) { children(argument_node, :value).fetch(0) }

      it do # rubocop:disable Metrics/BlockLength
        expect(variable_definitions.size).to eq(2)

        expect(self_definition[:kind]).to eq(:variable_definition)
        expect(self_definition[:line]).to be_nil
        expect(self_definition[:fields].compact.size).to eq(1)
        expect(self_definition[:fields].fetch(:name)).to eq(:self)
        expect(populated_blocks(self_definition)).to be_empty

        expect(a_definition[:kind]).to eq(:variable_definition)
        expect(a_definition[:line]).to be_nil
        expect(a_definition[:fields].compact.size).to eq(1)
        expect(a_definition[:fields].fetch(:name)).to eq(:a)
        expect(populated_blocks(a_definition)).to be_empty
        expect(statements.size).to eq(2)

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

        expect(integer_node[:kind]).to eq(:integer)
        expect(integer_node[:line]).to eql(1)
        expect(integer_node[:fields].compact.size).to eq(1)
        expect(integer_node[:fields].fetch(:value)).to eql(1)
        expect(populated_blocks(integer_node)).to be_empty

        expect(m_call[:kind]).to eq(:call)
        expect(m_call[:line]).to eql(2)
        expect(m_call[:fields].compact.size).to eq(4)
        expect(m_call[:fields].fetch(:name)).to eq(:m)
        expect(m_call[:fields].fetch(:safe_navigation)).to be(false)
        expect(m_call[:fields].fetch(:forwarding)).to be(false)
        expect(m_call[:fields].fetch(:attribute_write)).to be(false)
        expect(populated_blocks(m_call).keys).to contain_exactly(:block)
        expect(children(m_call, :block).size).to eq(1)

        expect(block_node[:kind]).to eq(:block)
        expect(block_node[:line]).to eql(2)
        expect(block_node[:fields].compact.size).to eq(2)
        expect(block_node[:fields].fetch(:trailing_comma)).to be(false)
        expect(block_node[:fields].fetch(:return_variable)).to eql(return_value.fetch(:id))
        expect(populated_blocks(block_node).keys).to contain_exactly(:body)
        expect(block_node[:blocks][:body][:reachable]).to be_nil
        expect(children(block_node, :body).size).to eq(1)

        expect(block_scope[:kind]).to eq(:scope)
        expect(block_scope[:line]).to eql(2)
        expect(block_scope[:fields].compact).to be_empty
        expect(populated_blocks(block_scope).keys).to contain_exactly(:variables, :body)
        expect(block_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(block_scope, :variables).size).to eq(1)

        expect(return_value[:kind]).to eq(:variable_definition)
        expect(return_value[:line]).to be_nil
        expect(return_value[:fields].compact).to be_empty
        expect(populated_blocks(return_value)).to be_empty
        expect(block_scope[:blocks][:body][:reachable]).to be_nil
        expect(children(block_scope, :body).size).to eq(1)

        expect(call_node[:kind]).to eq(:call)
        expect(call_node[:line]).to eql(2)
        expect(call_node[:fields].compact.size).to eq(4)
        expect(call_node[:fields].fetch(:name)).to eq(:+)
        expect(call_node[:fields].fetch(:safe_navigation)).to be(false)
        expect(call_node[:fields].fetch(:forwarding)).to be(false)
        expect(call_node[:fields].fetch(:attribute_write)).to be(false)
        expect(populated_blocks(call_node).keys).to contain_exactly(:receiver, :arguments)
        expect(call_node[:blocks][:receiver][:reachable]).to be_nil
        expect(children(call_node, :receiver).size).to eq(1)

        expect(local_variable_read_node[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node[:line]).to eql(2)
        expect(local_variable_read_node[:fields].compact.size).to eq(1)
        expect(local_variable_read_node[:fields].fetch(:variable)).to eql(a_definition.fetch(:id))
        expect(populated_blocks(local_variable_read_node)).to be_empty
        expect(call_node[:blocks][:arguments][:reachable]).to be_nil
        expect(children(call_node, :arguments).size).to eq(1)

        expect(argument_node[:kind]).to eq(:argument)
        expect(argument_node[:line]).to eql(2)
        expect(argument_node[:fields].compact).to be_empty
        expect(populated_blocks(argument_node).keys).to contain_exactly(:value)
        expect(argument_node[:blocks][:value][:reachable]).to be_nil
        expect(children(argument_node, :value).size).to eq(1)

        expect(constant_read_node[:kind]).to eq(:constant_read)
        expect(constant_read_node[:line]).to eql(2)
        expect(constant_read_node[:fields].compact.size).to eq(2)
        expect(constant_read_node[:fields].fetch(:name)).to eq(:C)
        expect(constant_read_node[:fields].fetch(:qualified)).to be(false)
        expect(populated_blocks(constant_read_node)).to be_empty
      end
    end

    context "with a call with a block argument" do
      let(:source) { "m(&:x)" }
      let(:call_node) { statements.fetch(0) }
      let(:block_argument_node) { children(call_node, :block).fetch(0) }
      let(:symbol_node) { children(block_argument_node, :expression).fetch(0) }

      it do # rubocop:disable Metrics/BlockLength
        expect(variable_definitions.size).to eq(1)

        expect(self_definition[:kind]).to eq(:variable_definition)
        expect(self_definition[:line]).to be_nil
        expect(self_definition[:fields].compact.size).to eq(1)
        expect(self_definition[:fields].fetch(:name)).to eq(:self)
        expect(populated_blocks(self_definition)).to be_empty
        expect(statements.size).to eq(1)

        expect(call_node[:kind]).to eq(:call)
        expect(call_node[:line]).to eql(1)
        expect(call_node[:fields].compact.size).to eq(4)
        expect(call_node[:fields].fetch(:name)).to eq(:m)
        expect(call_node[:fields].fetch(:safe_navigation)).to be(false)
        expect(call_node[:fields].fetch(:forwarding)).to be(false)
        expect(call_node[:fields].fetch(:attribute_write)).to be(false)
        expect(populated_blocks(call_node).keys).to contain_exactly(:block)
        expect(call_node[:blocks][:block][:reachable]).to be_nil
        expect(children(call_node, :block).size).to eq(1)

        expect(block_argument_node[:kind]).to eq(:block_argument)
        expect(block_argument_node[:line]).to eql(1)
        expect(block_argument_node[:fields].compact).to be_empty
        expect(populated_blocks(block_argument_node).keys).to contain_exactly(:expression)
        expect(block_argument_node[:blocks][:expression][:reachable]).to be_nil
        expect(children(block_argument_node, :expression).size).to eq(1)

        expect(symbol_node[:kind]).to eq(:symbol)
        expect(symbol_node[:line]).to eql(1)
        expect(symbol_node[:fields].compact.size).to eq(1)
        expect(symbol_node[:fields].fetch(:value)).to eq(:x)
        expect(populated_blocks(symbol_node)).to be_empty
      end
    end

    context "with a lambda" do
      let(:source) { "-> (x) { x }" }
      let(:lambda_node) { statements.fetch(0) }
      let(:lambda_scope) { children(lambda_node, :body).fetch(0) }
      let(:return_value) { children(lambda_scope, :variables).fetch(1) }
      let(:x_definition) { children(lambda_scope, :variables).fetch(0) }
      let(:parameter_node) { children(lambda_node, :positional_parameters).fetch(0) }
      let(:local_variable_read_node) { children(lambda_scope, :body).fetch(0) }

      it do # rubocop:disable Metrics/BlockLength
        expect(variable_definitions.size).to eq(1)

        expect(self_definition[:kind]).to eq(:variable_definition)
        expect(self_definition[:line]).to be_nil
        expect(self_definition[:fields].compact.size).to eq(1)
        expect(self_definition[:fields].fetch(:name)).to eq(:self)
        expect(populated_blocks(self_definition)).to be_empty
        expect(statements.size).to eq(1)

        expect(lambda_node[:kind]).to eq(:lambda)
        expect(lambda_node[:line]).to eql(1)
        expect(lambda_node[:fields].compact.size).to eq(1)
        expect(lambda_node[:fields].fetch(:return_variable)).to eql(return_value.fetch(:id))
        expect(populated_blocks(lambda_node).keys).to contain_exactly(:positional_parameters, :body)
        expect(lambda_node[:blocks][:positional_parameters][:reachable]).to be_nil
        expect(children(lambda_node, :positional_parameters).size).to eq(1)

        expect(parameter_node[:kind]).to eq(:parameter)
        expect(parameter_node[:line]).to eql(1)
        expect(parameter_node[:fields].compact.size).to eq(1)
        expect(parameter_node[:fields].fetch(:variable)).to eql(x_definition.fetch(:id))
        expect(populated_blocks(parameter_node)).to be_empty
        expect(lambda_node[:blocks][:body][:reachable]).to be_nil
        expect(children(lambda_node, :body).size).to eq(1)

        expect(lambda_scope[:kind]).to eq(:scope)
        expect(lambda_scope[:line]).to eql(1)
        expect(lambda_scope[:fields].compact).to be_empty
        expect(populated_blocks(lambda_scope).keys).to contain_exactly(:variables, :body)
        expect(lambda_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(lambda_scope, :variables).size).to eq(2)

        expect(x_definition[:kind]).to eq(:variable_definition)
        expect(x_definition[:line]).to be_nil
        expect(x_definition[:fields].compact.size).to eq(1)
        expect(x_definition[:fields].fetch(:name)).to eq(:x)
        expect(populated_blocks(x_definition)).to be_empty

        expect(return_value[:kind]).to eq(:variable_definition)
        expect(return_value[:line]).to be_nil
        expect(return_value[:fields].compact).to be_empty
        expect(populated_blocks(return_value)).to be_empty
        expect(lambda_scope[:blocks][:body][:reachable]).to be_nil
        expect(children(lambda_scope, :body).size).to eq(1)

        expect(local_variable_read_node[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node[:line]).to eql(1)
        expect(local_variable_read_node[:fields].compact.size).to eq(1)
        expect(local_variable_read_node[:fields].fetch(:variable)).to eql(x_definition.fetch(:id))
        expect(populated_blocks(local_variable_read_node)).to be_empty
      end
    end

    context "with super with a positional, a keyword and a block argument" do
      let(:source) { "super(1, a: 2, &:x)" }
      let(:super_node) { statements.fetch(0) }
      let(:argument_node) { children(super_node, :arguments).fetch(0) }
      let(:integer_node) { children(argument_node, :value).fetch(0) }
      let(:argument_node2) { children(super_node, :arguments).fetch(1) }
      let(:integer_node2) { children(argument_node2, :value).fetch(0) }
      let(:block_argument_node) { children(super_node, :block).fetch(0) }
      let(:symbol_node) { children(block_argument_node, :expression).fetch(0) }

      it do # rubocop:disable Metrics/BlockLength
        expect(variable_definitions.size).to eq(1)

        expect(self_definition[:kind]).to eq(:variable_definition)
        expect(self_definition[:line]).to be_nil
        expect(self_definition[:fields].compact.size).to eq(1)
        expect(self_definition[:fields].fetch(:name)).to eq(:self)
        expect(populated_blocks(self_definition)).to be_empty
        expect(statements.size).to eq(1)

        expect(super_node[:kind]).to eq(:super)
        expect(super_node[:line]).to eql(1)
        expect(super_node[:fields].compact.size).to eq(1)
        expect(super_node[:fields].fetch(:forwarding)).to be(false)
        expect(populated_blocks(super_node).keys).to contain_exactly(:arguments, :block)
        expect(super_node[:blocks][:arguments][:reachable]).to be_nil
        expect(children(super_node, :arguments).size).to eq(2)

        expect(argument_node[:kind]).to eq(:argument)
        expect(argument_node[:line]).to eql(1)
        expect(argument_node[:fields].compact).to be_empty
        expect(populated_blocks(argument_node).keys).to contain_exactly(:value)
        expect(argument_node[:blocks][:value][:reachable]).to be_nil
        expect(children(argument_node, :value).size).to eq(1)

        expect(integer_node[:kind]).to eq(:integer)
        expect(integer_node[:line]).to eql(1)
        expect(integer_node[:fields].compact.size).to eq(1)
        expect(integer_node[:fields].fetch(:value)).to eql(1)
        expect(populated_blocks(integer_node)).to be_empty

        expect(argument_node2[:kind]).to eq(:argument)
        expect(argument_node2[:line]).to eql(1)
        expect(argument_node2[:fields].compact.size).to eq(1)
        expect(argument_node2[:fields].fetch(:name)).to eq(:a)
        expect(populated_blocks(argument_node2).keys).to contain_exactly(:value)
        expect(argument_node2[:blocks][:value][:reachable]).to be_nil
        expect(children(argument_node2, :value).size).to eq(1)

        expect(integer_node2[:kind]).to eq(:integer)
        expect(integer_node2[:line]).to eql(1)
        expect(integer_node2[:fields].compact.size).to eq(1)
        expect(integer_node2[:fields].fetch(:value)).to eql(2)
        expect(populated_blocks(integer_node2)).to be_empty
        expect(super_node[:blocks][:block][:reachable]).to be_nil
        expect(children(super_node, :block).size).to eq(1)

        expect(block_argument_node[:kind]).to eq(:block_argument)
        expect(block_argument_node[:line]).to eql(1)
        expect(block_argument_node[:fields].compact).to be_empty
        expect(populated_blocks(block_argument_node).keys).to contain_exactly(:expression)
        expect(block_argument_node[:blocks][:expression][:reachable]).to be_nil
        expect(children(block_argument_node, :expression).size).to eq(1)

        expect(symbol_node[:kind]).to eq(:symbol)
        expect(symbol_node[:line]).to eql(1)
        expect(symbol_node[:fields].compact.size).to eq(1)
        expect(symbol_node[:fields].fetch(:value)).to eq(:x)
        expect(populated_blocks(symbol_node)).to be_empty
      end
    end

    context "with super without arguments and parentheses with a block in a method with parameters" do
      let(:source) { <<~RUBY }
        def m(a, b = 1, c:, &d)
          super { 1 }
        end
      RUBY

      let(:m_method) { statements.fetch(0) }
      let(:m_method_scope) { children(m_method, :body).fetch(0) }
      let(:return_value) { children(m_method_scope, :variables).fetch(5) }
      let(:a_definition) { children(m_method_scope, :variables).fetch(1) }
      let(:b_definition) { children(m_method_scope, :variables).fetch(2) }
      let(:c_definition) { children(m_method_scope, :variables).fetch(3) }
      let(:d_definition) { children(m_method_scope, :variables).fetch(4) }
      let(:super_node) { children(m_method_scope, :body).fetch(0) }
      let(:block_node) { children(super_node, :block).fetch(0) }
      let(:block_scope) { children(block_node, :body).fetch(0) }
      let(:return_value2) { children(block_scope, :variables).fetch(0) }

      let(:m_method_block_names) { %i[positional_parameters keyword_parameters block_parameter body] }
      let(:parameter_node) { children(m_method, :positional_parameters).fetch(0) }
      let(:parameter_node2) { children(m_method, :positional_parameters).fetch(1) }
      let(:integer_node) { children(parameter_node2, :value).fetch(0) }
      let(:parameter_node3) { children(m_method, :keyword_parameters).fetch(0) }
      let(:parameter_node4) { children(m_method, :block_parameter).fetch(0) }
      let(:variable_definition_node) { children(m_method_scope, :variables).fetch(0) }
      let(:integer_node2) { children(block_scope, :body).fetch(0) }
      let(:argument_node) { children(super_node, :arguments).fetch(0) }
      let(:local_variable_read_node) { children(argument_node, :value).fetch(0) }
      let(:argument_node2) { children(super_node, :arguments).fetch(1) }
      let(:local_variable_read_node2) { children(argument_node2, :value).fetch(0) }
      let(:argument_node3) { children(super_node, :arguments).fetch(2) }
      let(:local_variable_read_node3) { children(argument_node3, :value).fetch(0) }

      it do # rubocop:disable Metrics/BlockLength
        expect(variable_definitions.size).to eq(1)

        expect(self_definition[:kind]).to eq(:variable_definition)
        expect(self_definition[:line]).to be_nil
        expect(self_definition[:fields].compact.size).to eq(1)
        expect(self_definition[:fields].fetch(:name)).to eq(:self)
        expect(populated_blocks(self_definition)).to be_empty
        expect(statements.size).to eq(1)

        expect(m_method[:kind]).to eq(:method_definition)
        expect(m_method[:line]).to eql(1)
        expect(m_method[:fields].compact.size).to eq(4)
        expect(m_method[:fields].fetch(:name)).to eq(:m)
        expect(m_method[:fields].fetch(:kind)).to eq(:def)
        expect(m_method[:fields].fetch(:forwarding)).to be(false)
        expect(m_method[:fields].fetch(:return_variable)).to eql(return_value.fetch(:id))
        expect(populated_blocks(m_method).keys).to contain_exactly(*m_method_block_names)
        expect(m_method[:blocks][:positional_parameters][:reachable]).to be_nil
        expect(children(m_method, :positional_parameters).size).to eq(2)

        expect(parameter_node[:kind]).to eq(:parameter)
        expect(parameter_node[:line]).to eql(1)
        expect(parameter_node[:fields].compact.size).to eq(1)
        expect(parameter_node[:fields].fetch(:variable)).to eql(a_definition.fetch(:id))
        expect(populated_blocks(parameter_node)).to be_empty

        expect(parameter_node2[:kind]).to eq(:parameter)
        expect(parameter_node2[:line]).to eql(1)
        expect(parameter_node2[:fields].compact.size).to eq(1)
        expect(parameter_node2[:fields].fetch(:variable)).to eql(b_definition.fetch(:id))
        expect(populated_blocks(parameter_node2).keys).to contain_exactly(:value)
        expect(parameter_node2[:blocks][:value][:reachable]).to be_nil
        expect(children(parameter_node2, :value).size).to eq(1)

        expect(integer_node[:kind]).to eq(:integer)
        expect(integer_node[:line]).to eql(1)
        expect(integer_node[:fields].compact.size).to eq(1)
        expect(integer_node[:fields].fetch(:value)).to eql(1)
        expect(populated_blocks(integer_node)).to be_empty
        expect(m_method[:blocks][:keyword_parameters][:reachable]).to be_nil
        expect(children(m_method, :keyword_parameters).size).to eq(1)

        expect(parameter_node3[:kind]).to eq(:parameter)
        expect(parameter_node3[:line]).to eql(1)
        expect(parameter_node3[:fields].compact.size).to eq(1)
        expect(parameter_node3[:fields].fetch(:variable)).to eql(c_definition.fetch(:id))
        expect(populated_blocks(parameter_node3)).to be_empty
        expect(m_method[:blocks][:block_parameter][:reachable]).to be_nil
        expect(children(m_method, :block_parameter).size).to eq(1)

        expect(parameter_node4[:kind]).to eq(:parameter)
        expect(parameter_node4[:line]).to eql(1)
        expect(parameter_node4[:fields].compact.size).to eq(1)
        expect(parameter_node4[:fields].fetch(:variable)).to eql(d_definition.fetch(:id))
        expect(populated_blocks(parameter_node4)).to be_empty
        expect(children(m_method, :body).size).to eq(1)

        expect(m_method_scope[:kind]).to eq(:scope)
        expect(m_method_scope[:line]).to eql(1)
        expect(m_method_scope[:fields].compact).to be_empty
        expect(populated_blocks(m_method_scope).keys).to contain_exactly(:variables, :body)
        expect(m_method_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(m_method_scope, :variables).size).to eq(6)

        expect(variable_definition_node[:kind]).to eq(:variable_definition)
        expect(variable_definition_node[:line]).to be_nil
        expect(variable_definition_node[:fields].compact.size).to eq(1)
        expect(variable_definition_node[:fields].fetch(:name)).to eq(:self)
        expect(populated_blocks(variable_definition_node)).to be_empty

        expect(a_definition[:kind]).to eq(:variable_definition)
        expect(a_definition[:line]).to be_nil
        expect(a_definition[:fields].compact.size).to eq(1)
        expect(a_definition[:fields].fetch(:name)).to eq(:a)
        expect(populated_blocks(a_definition)).to be_empty

        expect(b_definition[:kind]).to eq(:variable_definition)
        expect(b_definition[:line]).to be_nil
        expect(b_definition[:fields].compact.size).to eq(1)
        expect(b_definition[:fields].fetch(:name)).to eq(:b)
        expect(populated_blocks(b_definition)).to be_empty

        expect(c_definition[:kind]).to eq(:variable_definition)
        expect(c_definition[:line]).to be_nil
        expect(c_definition[:fields].compact.size).to eq(1)
        expect(c_definition[:fields].fetch(:name)).to eq(:c)
        expect(populated_blocks(c_definition)).to be_empty

        expect(d_definition[:kind]).to eq(:variable_definition)
        expect(d_definition[:line]).to be_nil
        expect(d_definition[:fields].compact.size).to eq(1)
        expect(d_definition[:fields].fetch(:name)).to eq(:d)
        expect(populated_blocks(d_definition)).to be_empty

        expect(return_value[:kind]).to eq(:variable_definition)
        expect(return_value[:line]).to be_nil
        expect(return_value[:fields].compact).to be_empty
        expect(populated_blocks(return_value)).to be_empty
        expect(children(m_method_scope, :body).size).to eq(1)

        expect(super_node[:kind]).to eq(:super)
        expect(super_node[:line]).to eql(2)
        expect(super_node[:fields].compact.size).to eq(1)
        expect(super_node[:fields].fetch(:forwarding)).to be(false)
        expect(populated_blocks(super_node).keys).to contain_exactly(:block, :arguments)
        expect(super_node[:blocks][:block][:reachable]).to be_nil
        expect(children(super_node, :block).size).to eq(1)

        expect(block_node[:kind]).to eq(:block)
        expect(block_node[:line]).to eql(2)
        expect(block_node[:fields].compact.size).to eq(2)
        expect(block_node[:fields].fetch(:trailing_comma)).to be(false)
        expect(block_node[:fields].fetch(:return_variable)).to eql(return_value2.fetch(:id))
        expect(populated_blocks(block_node).keys).to contain_exactly(:body)
        expect(block_node[:blocks][:body][:reachable]).to be_nil
        expect(children(block_node, :body).size).to eq(1)

        expect(block_scope[:kind]).to eq(:scope)
        expect(block_scope[:line]).to eql(2)
        expect(block_scope[:fields].compact).to be_empty
        expect(populated_blocks(block_scope).keys).to contain_exactly(:variables, :body)
        expect(block_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(block_scope, :variables).size).to eq(1)

        expect(return_value2[:kind]).to eq(:variable_definition)
        expect(return_value2[:line]).to be_nil
        expect(return_value2[:fields].compact).to be_empty
        expect(populated_blocks(return_value2)).to be_empty
        expect(block_scope[:blocks][:body][:reachable]).to be_nil
        expect(children(block_scope, :body).size).to eq(1)

        expect(integer_node2[:kind]).to eq(:integer)
        expect(integer_node2[:line]).to eql(2)
        expect(integer_node2[:fields].compact.size).to eq(1)
        expect(integer_node2[:fields].fetch(:value)).to eql(1)
        expect(populated_blocks(integer_node2)).to be_empty
        expect(children(super_node, :arguments).size).to eq(3)

        expect(argument_node[:kind]).to eq(:argument)
        expect(argument_node[:line]).to eql(2)
        expect(argument_node[:fields].compact).to be_empty
        expect(populated_blocks(argument_node).keys).to contain_exactly(:value)
        expect(argument_node[:blocks][:value][:reachable]).to be_nil
        expect(children(argument_node, :value).size).to eq(1)

        expect(local_variable_read_node[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node[:line]).to eql(2)
        expect(local_variable_read_node[:fields].compact.size).to eq(1)
        expect(local_variable_read_node[:fields].fetch(:variable)).to eql(a_definition.fetch(:id))
        expect(populated_blocks(local_variable_read_node)).to be_empty

        expect(argument_node2[:kind]).to eq(:argument)
        expect(argument_node2[:line]).to eql(2)
        expect(argument_node2[:fields].compact).to be_empty
        expect(populated_blocks(argument_node2).keys).to contain_exactly(:value)
        expect(argument_node2[:blocks][:value][:reachable]).to be_nil
        expect(children(argument_node2, :value).size).to eq(1)

        expect(local_variable_read_node2[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node2[:line]).to eql(2)
        expect(local_variable_read_node2[:fields].compact.size).to eq(1)
        expect(local_variable_read_node2[:fields].fetch(:variable)).to eql(b_definition.fetch(:id))
        expect(populated_blocks(local_variable_read_node2)).to be_empty

        expect(argument_node3[:kind]).to eq(:argument)
        expect(argument_node3[:line]).to eql(2)
        expect(argument_node3[:fields].compact.size).to eq(1)
        expect(argument_node3[:fields].fetch(:name)).to eq(:c)
        expect(populated_blocks(argument_node3).keys).to contain_exactly(:value)
        expect(argument_node3[:blocks][:value][:reachable]).to be_nil
        expect(children(argument_node3, :value).size).to eq(1)

        expect(local_variable_read_node3[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node3[:line]).to eql(2)
        expect(local_variable_read_node3[:fields].compact.size).to eq(1)
        expect(local_variable_read_node3[:fields].fetch(:variable)).to eql(c_definition.fetch(:id))
        expect(populated_blocks(local_variable_read_node3)).to be_empty
      end
    end

    context "with super without arguments and parentheses in a method that forwards its arguments with ..." do
      let(:source) { <<~RUBY }
        def m(...)
          super
        end
      RUBY

      let(:m_method) { statements.fetch(0) }
      let(:m_method_scope) { children(m_method, :body).fetch(0) }
      let(:return_value) { children(m_method_scope, :variables).fetch(1) }
      let(:return_value2) { children(m_method_scope, :variables).fetch(2) }
      let(:parameter_node) { children(m_method, :block_parameter).fetch(0) }
      let(:variable_definition_node) { children(m_method_scope, :variables).fetch(0) }
      let(:super_node) { children(m_method_scope, :body).fetch(0) }

      it do # rubocop:disable Metrics/BlockLength
        expect(variable_definitions.size).to eq(1)

        expect(self_definition[:kind]).to eq(:variable_definition)
        expect(self_definition[:line]).to be_nil
        expect(self_definition[:fields].compact.size).to eq(1)
        expect(self_definition[:fields].fetch(:name)).to eq(:self)
        expect(populated_blocks(self_definition)).to be_empty
        expect(statements.size).to eq(1)

        expect(m_method[:kind]).to eq(:method_definition)
        expect(m_method[:line]).to eql(1)
        expect(m_method[:fields].compact.size).to eq(4)
        expect(m_method[:fields].fetch(:name)).to eq(:m)
        expect(m_method[:fields].fetch(:kind)).to eq(:def)
        expect(m_method[:fields].fetch(:forwarding)).to be(true)
        expect(m_method[:fields].fetch(:return_variable)).to eql(return_value.fetch(:id))
        expect(populated_blocks(m_method).keys).to contain_exactly(:block_parameter, :body)
        expect(m_method[:blocks][:block_parameter][:reachable]).to be_nil
        expect(children(m_method, :block_parameter).size).to eq(1)

        expect(parameter_node[:kind]).to eq(:parameter)
        expect(parameter_node[:line]).to be_nil
        expect(parameter_node[:fields].compact.size).to eq(1)
        expect(parameter_node[:fields].fetch(:variable)).to eql(return_value2.fetch(:id))
        expect(populated_blocks(parameter_node)).to be_empty
        expect(m_method[:blocks][:body][:reachable]).to be_nil
        expect(children(m_method, :body).size).to eq(1)

        expect(m_method_scope[:kind]).to eq(:scope)
        expect(m_method_scope[:line]).to eql(1)
        expect(m_method_scope[:fields].compact).to be_empty
        expect(populated_blocks(m_method_scope).keys).to contain_exactly(:variables, :body)
        expect(m_method_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(m_method_scope, :variables).size).to eq(3)

        expect(variable_definition_node[:kind]).to eq(:variable_definition)
        expect(variable_definition_node[:line]).to be_nil
        expect(variable_definition_node[:fields].compact.size).to eq(1)
        expect(variable_definition_node[:fields].fetch(:name)).to eq(:self)
        expect(populated_blocks(variable_definition_node)).to be_empty

        expect(return_value[:kind]).to eq(:variable_definition)
        expect(return_value[:line]).to be_nil
        expect(return_value[:fields].compact).to be_empty
        expect(populated_blocks(return_value)).to be_empty

        expect(return_value2[:kind]).to eq(:variable_definition)
        expect(return_value2[:line]).to be_nil
        expect(return_value2[:fields].compact).to be_empty
        expect(populated_blocks(return_value2)).to be_empty
        expect(m_method_scope[:blocks][:body][:reachable]).to be_nil
        expect(children(m_method_scope, :body).size).to eq(1)

        expect(super_node[:kind]).to eq(:super)
        expect(super_node[:line]).to eql(2)
        expect(super_node[:fields].compact.size).to eq(1)
        expect(super_node[:fields].fetch(:forwarding)).to be(true)
        expect(populated_blocks(super_node)).to be_empty
      end
    end

    context "with super without arguments and parentheses at the top level and in the body of a class" do
      let(:source) { <<~RUBY }
        super
        class X
          super
        end
      RUBY

      let(:super_node) { statements.fetch(0) }
      let(:class_node) { statements.fetch(1) }
      let(:constant_read_node) { children(class_node, :constant_path).fetch(0) }
      let(:scope_node) { children(class_node, :body).fetch(0) }
      let(:variable_definition_node) { children(scope_node, :variables).fetch(0) }
      let(:super_node2) { children(scope_node, :body).fetch(0) }

      it do # rubocop:disable Metrics/BlockLength
        expect(variable_definitions.size).to eq(1)

        expect(self_definition[:kind]).to eq(:variable_definition)
        expect(self_definition[:line]).to be_nil
        expect(self_definition[:fields].compact.size).to eq(1)
        expect(self_definition[:fields].fetch(:name)).to eq(:self)
        expect(populated_blocks(self_definition)).to be_empty
        expect(statements.size).to eq(2)

        expect(super_node[:kind]).to eq(:super)
        expect(super_node[:line]).to eql(1)
        expect(super_node[:fields].compact.size).to eq(1)
        expect(super_node[:fields].fetch(:forwarding)).to be(false)
        expect(populated_blocks(super_node)).to be_empty

        expect(class_node[:kind]).to eq(:class)
        expect(class_node[:line]).to eql(2)
        expect(class_node[:fields].compact).to be_empty
        expect(populated_blocks(class_node).keys).to contain_exactly(:constant_path, :body)
        expect(class_node[:blocks][:constant_path][:reachable]).to be_nil
        expect(children(class_node, :constant_path).size).to eq(1)

        expect(constant_read_node[:kind]).to eq(:constant_read)
        expect(constant_read_node[:line]).to eql(2)
        expect(constant_read_node[:fields].compact.size).to eq(2)
        expect(constant_read_node[:fields].fetch(:name)).to eq(:X)
        expect(constant_read_node[:fields].fetch(:qualified)).to be(false)
        expect(populated_blocks(constant_read_node)).to be_empty
        expect(class_node[:blocks][:body][:reachable]).to be_nil
        expect(children(class_node, :body).size).to eq(1)

        expect(scope_node[:kind]).to eq(:scope)
        expect(scope_node[:line]).to eql(2)
        expect(scope_node[:fields].compact).to be_empty
        expect(populated_blocks(scope_node).keys).to contain_exactly(:variables, :body)
        expect(scope_node[:blocks][:variables][:reachable]).to be_nil
        expect(children(scope_node, :variables).size).to eq(1)

        expect(variable_definition_node[:kind]).to eq(:variable_definition)
        expect(variable_definition_node[:line]).to be_nil
        expect(variable_definition_node[:fields].compact.size).to eq(1)
        expect(variable_definition_node[:fields].fetch(:name)).to eq(:self)
        expect(populated_blocks(variable_definition_node)).to be_empty
        expect(scope_node[:blocks][:body][:reachable]).to be_nil
        expect(children(scope_node, :body).size).to eq(1)

        expect(super_node2[:kind]).to eq(:super)
        expect(super_node2[:line]).to eql(3)
        expect(super_node2[:fields].compact.size).to eq(1)
        expect(super_node2[:fields].fetch(:forwarding)).to be(false)
        expect(populated_blocks(super_node2)).to be_empty
      end
    end

    context "with super with and without a block in methods with and without a block parameter" do
      let(:source) { <<~RUBY }
        def m = super
        def n(&b) = super()
        def o = super(1)
        def p = super(&nil)
        def q = super { 1 }
      RUBY

      let(:m_method) { statements.fetch(0) }
      let(:m_method_scope) { children(m_method, :body).fetch(0) }
      let(:return_value) { children(m_method_scope, :variables).fetch(1) }
      let(:return_value2) { children(m_method_scope, :variables).fetch(2) }
      let(:n_method) { statements.fetch(1) }
      let(:n_method_scope) { children(n_method, :body).fetch(0) }
      let(:return_value3) { children(n_method_scope, :variables).fetch(2) }
      let(:b_definition) { children(n_method_scope, :variables).fetch(1) }
      let(:o_method) { statements.fetch(2) }
      let(:o_method_scope) { children(o_method, :body).fetch(0) }
      let(:return_value4) { children(o_method_scope, :variables).fetch(1) }
      let(:return_value5) { children(o_method_scope, :variables).fetch(2) }
      let(:p_method) { statements.fetch(3) }
      let(:p_method_scope) { children(p_method, :body).fetch(0) }
      let(:return_value6) { children(p_method_scope, :variables).fetch(1) }
      let(:q_method) { statements.fetch(4) }
      let(:q_method_scope) { children(q_method, :body).fetch(0) }
      let(:return_value7) { children(q_method_scope, :variables).fetch(1) }
      let(:super_node) { children(q_method_scope, :body).fetch(0) }
      let(:block_node) { children(super_node, :block).fetch(0) }
      let(:block_scope) { children(block_node, :body).fetch(0) }
      let(:return_value8) { children(block_scope, :variables).fetch(0) }
      let(:parameter_node) { children(m_method, :block_parameter).fetch(0) }
      let(:variable_definition_node) { children(m_method_scope, :variables).fetch(0) }
      let(:super_node2) { children(m_method_scope, :body).fetch(0) }
      let(:parameter_node2) { children(n_method, :block_parameter).fetch(0) }
      let(:variable_definition_node2) { children(n_method_scope, :variables).fetch(0) }
      let(:super_node3) { children(n_method_scope, :body).fetch(0) }
      let(:parameter_node3) { children(o_method, :block_parameter).fetch(0) }
      let(:variable_definition_node3) { children(o_method_scope, :variables).fetch(0) }
      let(:super_node4) { children(o_method_scope, :body).fetch(0) }
      let(:argument_node) { children(super_node4, :arguments).fetch(0) }
      let(:integer_node) { children(argument_node, :value).fetch(0) }
      let(:variable_definition_node4) { children(p_method_scope, :variables).fetch(0) }
      let(:super_node5) { children(p_method_scope, :body).fetch(0) }
      let(:block_argument_node) { children(super_node5, :block).fetch(0) }
      let(:nil_node) { children(block_argument_node, :expression).fetch(0) }
      let(:variable_definition_node5) { children(q_method_scope, :variables).fetch(0) }
      let(:integer_node2) { children(block_scope, :body).fetch(0) }

      it do # rubocop:disable Metrics/BlockLength
        expect(variable_definitions.size).to eq(1)

        expect(self_definition[:kind]).to eq(:variable_definition)
        expect(self_definition[:line]).to be_nil
        expect(self_definition[:fields].compact.size).to eq(1)
        expect(self_definition[:fields].fetch(:name)).to eq(:self)
        expect(populated_blocks(self_definition)).to be_empty
        expect(statements.size).to eq(5)

        expect(m_method[:kind]).to eq(:method_definition)
        expect(m_method[:line]).to eql(1)
        expect(m_method[:fields].compact.size).to eq(4)
        expect(m_method[:fields].fetch(:name)).to eq(:m)
        expect(m_method[:fields].fetch(:kind)).to eq(:def)
        expect(m_method[:fields].fetch(:forwarding)).to be(false)
        expect(m_method[:fields].fetch(:return_variable)).to eql(return_value.fetch(:id))
        expect(populated_blocks(m_method).keys).to contain_exactly(:block_parameter, :body)
        expect(m_method[:blocks][:block_parameter][:reachable]).to be_nil
        expect(children(m_method, :block_parameter).size).to eq(1)

        expect(parameter_node[:kind]).to eq(:parameter)
        expect(parameter_node[:line]).to be_nil
        expect(parameter_node[:fields].compact.size).to eq(1)
        expect(parameter_node[:fields].fetch(:variable)).to eql(return_value2.fetch(:id))
        expect(populated_blocks(parameter_node)).to be_empty
        expect(m_method[:blocks][:body][:reachable]).to be_nil
        expect(children(m_method, :body).size).to eq(1)

        expect(m_method_scope[:kind]).to eq(:scope)
        expect(m_method_scope[:line]).to eql(1)
        expect(m_method_scope[:fields].compact).to be_empty
        expect(populated_blocks(m_method_scope).keys).to contain_exactly(:variables, :body)
        expect(m_method_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(m_method_scope, :variables).size).to eq(3)

        expect(variable_definition_node[:kind]).to eq(:variable_definition)
        expect(variable_definition_node[:line]).to be_nil
        expect(variable_definition_node[:fields].compact.size).to eq(1)
        expect(variable_definition_node[:fields].fetch(:name)).to eq(:self)
        expect(populated_blocks(variable_definition_node)).to be_empty

        expect(return_value[:kind]).to eq(:variable_definition)
        expect(return_value[:line]).to be_nil
        expect(return_value[:fields].compact).to be_empty
        expect(populated_blocks(return_value)).to be_empty

        expect(return_value2[:kind]).to eq(:variable_definition)
        expect(return_value2[:line]).to be_nil
        expect(return_value2[:fields].compact).to be_empty
        expect(populated_blocks(return_value2)).to be_empty
        expect(m_method_scope[:blocks][:body][:reachable]).to be_nil
        expect(children(m_method_scope, :body).size).to eq(1)

        expect(super_node2[:kind]).to eq(:super)
        expect(super_node2[:line]).to eql(1)
        expect(super_node2[:fields].compact.size).to eq(1)
        expect(super_node2[:fields].fetch(:forwarding)).to be(false)
        expect(populated_blocks(super_node2)).to be_empty

        expect(n_method[:kind]).to eq(:method_definition)
        expect(n_method[:line]).to eql(2)
        expect(n_method[:fields].compact.size).to eq(4)
        expect(n_method[:fields].fetch(:name)).to eq(:n)
        expect(n_method[:fields].fetch(:kind)).to eq(:def)
        expect(n_method[:fields].fetch(:forwarding)).to be(false)
        expect(n_method[:fields].fetch(:return_variable)).to eql(return_value3.fetch(:id))
        expect(populated_blocks(n_method).keys).to contain_exactly(:block_parameter, :body)
        expect(n_method[:blocks][:block_parameter][:reachable]).to be_nil
        expect(children(n_method, :block_parameter).size).to eq(1)

        expect(parameter_node2[:kind]).to eq(:parameter)
        expect(parameter_node2[:line]).to eql(2)
        expect(parameter_node2[:fields].compact.size).to eq(1)
        expect(parameter_node2[:fields].fetch(:variable)).to eql(b_definition.fetch(:id))
        expect(populated_blocks(parameter_node2)).to be_empty
        expect(n_method[:blocks][:body][:reachable]).to be_nil
        expect(children(n_method, :body).size).to eq(1)

        expect(n_method_scope[:kind]).to eq(:scope)
        expect(n_method_scope[:line]).to eql(2)
        expect(n_method_scope[:fields].compact).to be_empty
        expect(populated_blocks(n_method_scope).keys).to contain_exactly(:variables, :body)
        expect(n_method_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(n_method_scope, :variables).size).to eq(3)

        expect(variable_definition_node2[:kind]).to eq(:variable_definition)
        expect(variable_definition_node2[:line]).to be_nil
        expect(variable_definition_node2[:fields].compact.size).to eq(1)
        expect(variable_definition_node2[:fields].fetch(:name)).to eq(:self)
        expect(populated_blocks(variable_definition_node2)).to be_empty

        expect(b_definition[:kind]).to eq(:variable_definition)
        expect(b_definition[:line]).to be_nil
        expect(b_definition[:fields].compact.size).to eq(1)
        expect(b_definition[:fields].fetch(:name)).to eq(:b)
        expect(populated_blocks(b_definition)).to be_empty

        expect(return_value3[:kind]).to eq(:variable_definition)
        expect(return_value3[:line]).to be_nil
        expect(return_value3[:fields].compact).to be_empty
        expect(populated_blocks(return_value3)).to be_empty
        expect(n_method_scope[:blocks][:body][:reachable]).to be_nil
        expect(children(n_method_scope, :body).size).to eq(1)

        expect(super_node3[:kind]).to eq(:super)
        expect(super_node3[:line]).to eql(2)
        expect(super_node3[:fields].compact.size).to eq(1)
        expect(super_node3[:fields].fetch(:forwarding)).to be(false)
        expect(populated_blocks(super_node3)).to be_empty

        expect(o_method[:kind]).to eq(:method_definition)
        expect(o_method[:line]).to eql(3)
        expect(o_method[:fields].compact.size).to eq(4)
        expect(o_method[:fields].fetch(:name)).to eq(:o)
        expect(o_method[:fields].fetch(:kind)).to eq(:def)
        expect(o_method[:fields].fetch(:forwarding)).to be(false)
        expect(o_method[:fields].fetch(:return_variable)).to eql(return_value4.fetch(:id))
        expect(populated_blocks(o_method).keys).to contain_exactly(:block_parameter, :body)
        expect(o_method[:blocks][:block_parameter][:reachable]).to be_nil
        expect(children(o_method, :block_parameter).size).to eq(1)

        expect(parameter_node3[:kind]).to eq(:parameter)
        expect(parameter_node3[:line]).to be_nil
        expect(parameter_node3[:fields].compact.size).to eq(1)
        expect(parameter_node3[:fields].fetch(:variable)).to eql(return_value5.fetch(:id))
        expect(populated_blocks(parameter_node3)).to be_empty
        expect(children(o_method, :body).size).to eq(1)

        expect(o_method_scope[:kind]).to eq(:scope)
        expect(o_method_scope[:line]).to eql(3)
        expect(o_method_scope[:fields].compact).to be_empty
        expect(populated_blocks(o_method_scope).keys).to contain_exactly(:variables, :body)
        expect(o_method_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(o_method_scope, :variables).size).to eq(3)

        expect(variable_definition_node3[:kind]).to eq(:variable_definition)
        expect(variable_definition_node3[:line]).to be_nil
        expect(variable_definition_node3[:fields].compact.size).to eq(1)
        expect(variable_definition_node3[:fields].fetch(:name)).to eq(:self)
        expect(populated_blocks(variable_definition_node3)).to be_empty

        expect(return_value4[:kind]).to eq(:variable_definition)
        expect(return_value4[:line]).to be_nil
        expect(return_value4[:fields].compact).to be_empty
        expect(populated_blocks(return_value4)).to be_empty

        expect(return_value5[:kind]).to eq(:variable_definition)
        expect(return_value5[:line]).to be_nil
        expect(return_value5[:fields].compact).to be_empty
        expect(populated_blocks(return_value5)).to be_empty
        expect(o_method_scope[:blocks][:body][:reachable]).to be_nil
        expect(children(o_method_scope, :body).size).to eq(1)

        expect(super_node4[:kind]).to eq(:super)
        expect(super_node4[:line]).to eql(3)
        expect(super_node4[:fields].compact.size).to eq(1)
        expect(super_node4[:fields].fetch(:forwarding)).to be(false)
        expect(populated_blocks(super_node4).keys).to contain_exactly(:arguments)
        expect(super_node4[:blocks][:arguments][:reachable]).to be_nil
        expect(children(super_node4, :arguments).size).to eq(1)

        expect(argument_node[:kind]).to eq(:argument)
        expect(argument_node[:line]).to eql(3)
        expect(argument_node[:fields].compact).to be_empty
        expect(populated_blocks(argument_node).keys).to contain_exactly(:value)
        expect(argument_node[:blocks][:value][:reachable]).to be_nil
        expect(children(argument_node, :value).size).to eq(1)

        expect(integer_node[:kind]).to eq(:integer)
        expect(integer_node[:line]).to eql(3)
        expect(integer_node[:fields].compact.size).to eq(1)
        expect(integer_node[:fields].fetch(:value)).to eql(1)
        expect(populated_blocks(integer_node)).to be_empty

        expect(p_method[:kind]).to eq(:method_definition)
        expect(p_method[:line]).to eql(4)
        expect(p_method[:fields].compact.size).to eq(4)
        expect(p_method[:fields].fetch(:name)).to eq(:p)
        expect(p_method[:fields].fetch(:kind)).to eq(:def)
        expect(p_method[:fields].fetch(:forwarding)).to be(false)
        expect(p_method[:fields].fetch(:return_variable)).to eql(return_value6.fetch(:id))
        expect(populated_blocks(p_method).keys).to contain_exactly(:body)
        expect(p_method[:blocks][:body][:reachable]).to be_nil
        expect(children(p_method, :body).size).to eq(1)

        expect(p_method_scope[:kind]).to eq(:scope)
        expect(p_method_scope[:line]).to eql(4)
        expect(p_method_scope[:fields].compact).to be_empty
        expect(populated_blocks(p_method_scope).keys).to contain_exactly(:variables, :body)
        expect(p_method_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(p_method_scope, :variables).size).to eq(2)

        expect(variable_definition_node4[:kind]).to eq(:variable_definition)
        expect(variable_definition_node4[:line]).to be_nil
        expect(variable_definition_node4[:fields].compact.size).to eq(1)
        expect(variable_definition_node4[:fields].fetch(:name)).to eq(:self)
        expect(populated_blocks(variable_definition_node4)).to be_empty

        expect(return_value6[:kind]).to eq(:variable_definition)
        expect(return_value6[:line]).to be_nil
        expect(return_value6[:fields].compact).to be_empty
        expect(populated_blocks(return_value6)).to be_empty
        expect(p_method_scope[:blocks][:body][:reachable]).to be_nil
        expect(children(p_method_scope, :body).size).to eq(1)

        expect(super_node5[:kind]).to eq(:super)
        expect(super_node5[:line]).to eql(4)
        expect(super_node5[:fields].compact.size).to eq(1)
        expect(super_node5[:fields].fetch(:forwarding)).to be(false)
        expect(populated_blocks(super_node5).keys).to contain_exactly(:block)
        expect(super_node5[:blocks][:block][:reachable]).to be_nil
        expect(children(super_node5, :block).size).to eq(1)

        expect(block_argument_node[:kind]).to eq(:block_argument)
        expect(block_argument_node[:line]).to eql(4)
        expect(block_argument_node[:fields].compact).to be_empty
        expect(populated_blocks(block_argument_node).keys).to contain_exactly(:expression)
        expect(block_argument_node[:blocks][:expression][:reachable]).to be_nil
        expect(children(block_argument_node, :expression).size).to eq(1)

        expect(nil_node[:kind]).to eq(:nil)
        expect(nil_node[:line]).to eql(4)
        expect(nil_node[:fields].compact).to be_empty
        expect(populated_blocks(nil_node)).to be_empty

        expect(q_method[:kind]).to eq(:method_definition)
        expect(q_method[:line]).to eql(5)
        expect(q_method[:fields].compact.size).to eq(4)
        expect(q_method[:fields].fetch(:name)).to eq(:q)
        expect(q_method[:fields].fetch(:kind)).to eq(:def)
        expect(q_method[:fields].fetch(:forwarding)).to be(false)
        expect(q_method[:fields].fetch(:return_variable)).to eql(return_value7.fetch(:id))
        expect(populated_blocks(q_method).keys).to contain_exactly(:body)
        expect(children(q_method, :body).size).to eq(1)

        expect(q_method_scope[:kind]).to eq(:scope)
        expect(q_method_scope[:line]).to eql(5)
        expect(q_method_scope[:fields].compact).to be_empty
        expect(populated_blocks(q_method_scope).keys).to contain_exactly(:variables, :body)
        expect(q_method_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(q_method_scope, :variables).size).to eq(2)

        expect(variable_definition_node5[:kind]).to eq(:variable_definition)
        expect(variable_definition_node5[:line]).to be_nil
        expect(variable_definition_node5[:fields].compact.size).to eq(1)
        expect(variable_definition_node5[:fields].fetch(:name)).to eq(:self)
        expect(populated_blocks(variable_definition_node5)).to be_empty

        expect(return_value7[:kind]).to eq(:variable_definition)
        expect(return_value7[:line]).to be_nil
        expect(return_value7[:fields].compact).to be_empty
        expect(populated_blocks(return_value7)).to be_empty
        expect(q_method_scope[:blocks][:body][:reachable]).to be_nil
        expect(children(q_method_scope, :body).size).to eq(1)

        expect(super_node[:kind]).to eq(:super)
        expect(super_node[:line]).to eql(5)
        expect(super_node[:fields].compact.size).to eq(1)
        expect(super_node[:fields].fetch(:forwarding)).to be(false)
        expect(populated_blocks(super_node).keys).to contain_exactly(:block)
        expect(super_node[:blocks][:block][:reachable]).to be_nil
        expect(children(super_node, :block).size).to eq(1)

        expect(block_node[:kind]).to eq(:block)
        expect(block_node[:line]).to eql(5)
        expect(block_node[:fields].compact.size).to eq(2)
        expect(block_node[:fields].fetch(:trailing_comma)).to be(false)
        expect(block_node[:fields].fetch(:return_variable)).to eql(return_value8.fetch(:id))
        expect(populated_blocks(block_node).keys).to contain_exactly(:body)
        expect(block_node[:blocks][:body][:reachable]).to be_nil
        expect(children(block_node, :body).size).to eq(1)

        expect(block_scope[:kind]).to eq(:scope)
        expect(block_scope[:line]).to eql(5)
        expect(block_scope[:fields].compact).to be_empty
        expect(populated_blocks(block_scope).keys).to contain_exactly(:variables, :body)
        expect(block_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(block_scope, :variables).size).to eq(1)

        expect(return_value8[:kind]).to eq(:variable_definition)
        expect(return_value8[:line]).to be_nil
        expect(return_value8[:fields].compact).to be_empty
        expect(populated_blocks(return_value8)).to be_empty
        expect(block_scope[:blocks][:body][:reachable]).to be_nil
        expect(children(block_scope, :body).size).to eq(1)

        expect(integer_node2[:kind]).to eq(:integer)
        expect(integer_node2[:line]).to eql(5)
        expect(integer_node2[:fields].compact.size).to eq(1)
        expect(integer_node2[:fields].fetch(:value)).to eql(1)
        expect(populated_blocks(integer_node2)).to be_empty
      end
    end

    context "with yield with a positional and a keyword argument in a method without a block parameter" do
      let(:source) { <<~RUBY }
        def m
          yield 1, a: 2
        end
      RUBY

      let(:m_method) { statements.fetch(0) }
      let(:m_method_scope) { children(m_method, :body).fetch(0) }
      let(:return_value) { children(m_method_scope, :variables).fetch(1) }
      let(:return_value2) { children(m_method_scope, :variables).fetch(2) }
      let(:parameter_node) { children(m_method, :block_parameter).fetch(0) }
      let(:variable_definition_node) { children(m_method_scope, :variables).fetch(0) }
      let(:yield_node) { children(m_method_scope, :body).fetch(0) }
      let(:argument_node) { children(yield_node, :arguments).fetch(0) }
      let(:integer_node) { children(argument_node, :value).fetch(0) }
      let(:argument_node2) { children(yield_node, :arguments).fetch(1) }
      let(:integer_node2) { children(argument_node2, :value).fetch(0) }

      it do # rubocop:disable Metrics/BlockLength
        expect(variable_definitions.size).to eq(1)

        expect(self_definition[:kind]).to eq(:variable_definition)
        expect(self_definition[:line]).to be_nil
        expect(self_definition[:fields].compact.size).to eq(1)
        expect(self_definition[:fields].fetch(:name)).to eq(:self)
        expect(populated_blocks(self_definition)).to be_empty
        expect(statements.size).to eq(1)

        expect(m_method[:kind]).to eq(:method_definition)
        expect(m_method[:line]).to eql(1)
        expect(m_method[:fields].compact.size).to eq(4)
        expect(m_method[:fields].fetch(:name)).to eq(:m)
        expect(m_method[:fields].fetch(:kind)).to eq(:def)
        expect(m_method[:fields].fetch(:forwarding)).to be(false)
        expect(m_method[:fields].fetch(:return_variable)).to eql(return_value.fetch(:id))
        expect(populated_blocks(m_method).keys).to contain_exactly(:block_parameter, :body)
        expect(m_method[:blocks][:block_parameter][:reachable]).to be_nil
        expect(children(m_method, :block_parameter).size).to eq(1)

        expect(parameter_node[:kind]).to eq(:parameter)
        expect(parameter_node[:line]).to be_nil
        expect(parameter_node[:fields].compact.size).to eq(1)
        expect(parameter_node[:fields].fetch(:variable)).to eql(return_value2.fetch(:id))
        expect(populated_blocks(parameter_node)).to be_empty
        expect(children(m_method, :body).size).to eq(1)

        expect(m_method_scope[:kind]).to eq(:scope)
        expect(m_method_scope[:line]).to eql(1)
        expect(m_method_scope[:fields].compact).to be_empty
        expect(populated_blocks(m_method_scope).keys).to contain_exactly(:variables, :body)
        expect(m_method_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(m_method_scope, :variables).size).to eq(3)

        expect(variable_definition_node[:kind]).to eq(:variable_definition)
        expect(variable_definition_node[:line]).to be_nil
        expect(variable_definition_node[:fields].compact.size).to eq(1)
        expect(variable_definition_node[:fields].fetch(:name)).to eq(:self)
        expect(populated_blocks(variable_definition_node)).to be_empty

        expect(return_value[:kind]).to eq(:variable_definition)
        expect(return_value[:line]).to be_nil
        expect(return_value[:fields].compact).to be_empty
        expect(populated_blocks(return_value)).to be_empty

        expect(return_value2[:kind]).to eq(:variable_definition)
        expect(return_value2[:line]).to be_nil
        expect(return_value2[:fields].compact).to be_empty
        expect(populated_blocks(return_value2)).to be_empty
        expect(m_method_scope[:blocks][:body][:reachable]).to be_nil
        expect(children(m_method_scope, :body).size).to eq(1)

        expect(yield_node[:kind]).to eq(:yield)
        expect(yield_node[:line]).to eql(2)
        expect(yield_node[:fields].compact.size).to eq(1)
        expect(yield_node[:fields].fetch(:block_parameter)).to eql(return_value2.fetch(:id))
        expect(populated_blocks(yield_node).keys).to contain_exactly(:arguments)
        expect(yield_node[:blocks][:arguments][:reachable]).to be_nil
        expect(children(yield_node, :arguments).size).to eq(2)

        expect(argument_node[:kind]).to eq(:argument)
        expect(argument_node[:line]).to eql(2)
        expect(argument_node[:fields].compact).to be_empty
        expect(populated_blocks(argument_node).keys).to contain_exactly(:value)
        expect(argument_node[:blocks][:value][:reachable]).to be_nil
        expect(children(argument_node, :value).size).to eq(1)

        expect(integer_node[:kind]).to eq(:integer)
        expect(integer_node[:line]).to eql(2)
        expect(integer_node[:fields].compact.size).to eq(1)
        expect(integer_node[:fields].fetch(:value)).to eql(1)
        expect(populated_blocks(integer_node)).to be_empty

        expect(argument_node2[:kind]).to eq(:argument)
        expect(argument_node2[:line]).to eql(2)
        expect(argument_node2[:fields].compact.size).to eq(1)
        expect(argument_node2[:fields].fetch(:name)).to eq(:a)
        expect(populated_blocks(argument_node2).keys).to contain_exactly(:value)
        expect(argument_node2[:blocks][:value][:reachable]).to be_nil
        expect(children(argument_node2, :value).size).to eq(1)

        expect(integer_node2[:kind]).to eq(:integer)
        expect(integer_node2[:line]).to eql(2)
        expect(integer_node2[:fields].compact.size).to eq(1)
        expect(integer_node2[:fields].fetch(:value)).to eql(2)
        expect(populated_blocks(integer_node2)).to be_empty
      end
    end

    context "with yield in a block in a method with a block parameter" do
      let(:source) { <<~RUBY }
        def m(&b)
          n { yield }
        end
      RUBY

      let(:m_method) { statements.fetch(0) }
      let(:m_method_scope) { children(m_method, :body).fetch(0) }
      let(:return_value) { children(m_method_scope, :variables).fetch(2) }
      let(:b_definition) { children(m_method_scope, :variables).fetch(1) }
      let(:n_call) { children(m_method_scope, :body).fetch(0) }
      let(:block_node) { children(n_call, :block).fetch(0) }
      let(:block_scope) { children(block_node, :body).fetch(0) }
      let(:return_value2) { children(block_scope, :variables).fetch(0) }
      let(:parameter_node) { children(m_method, :block_parameter).fetch(0) }
      let(:variable_definition_node) { children(m_method_scope, :variables).fetch(0) }
      let(:yield_node) { children(block_scope, :body).fetch(0) }

      it do # rubocop:disable Metrics/BlockLength
        expect(variable_definitions.size).to eq(1)

        expect(self_definition[:kind]).to eq(:variable_definition)
        expect(self_definition[:line]).to be_nil
        expect(self_definition[:fields].compact.size).to eq(1)
        expect(self_definition[:fields].fetch(:name)).to eq(:self)
        expect(populated_blocks(self_definition)).to be_empty
        expect(statements.size).to eq(1)

        expect(m_method[:kind]).to eq(:method_definition)
        expect(m_method[:line]).to eql(1)
        expect(m_method[:fields].compact.size).to eq(4)
        expect(m_method[:fields].fetch(:name)).to eq(:m)
        expect(m_method[:fields].fetch(:kind)).to eq(:def)
        expect(m_method[:fields].fetch(:forwarding)).to be(false)
        expect(m_method[:fields].fetch(:return_variable)).to eql(return_value.fetch(:id))
        expect(populated_blocks(m_method).keys).to contain_exactly(:block_parameter, :body)
        expect(m_method[:blocks][:block_parameter][:reachable]).to be_nil
        expect(children(m_method, :block_parameter).size).to eq(1)

        expect(parameter_node[:kind]).to eq(:parameter)
        expect(parameter_node[:line]).to eql(1)
        expect(parameter_node[:fields].compact.size).to eq(1)
        expect(parameter_node[:fields].fetch(:variable)).to eql(b_definition.fetch(:id))
        expect(populated_blocks(parameter_node)).to be_empty
        expect(children(m_method, :body).size).to eq(1)

        expect(m_method_scope[:kind]).to eq(:scope)
        expect(m_method_scope[:line]).to eql(1)
        expect(m_method_scope[:fields].compact).to be_empty
        expect(populated_blocks(m_method_scope).keys).to contain_exactly(:variables, :body)
        expect(m_method_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(m_method_scope, :variables).size).to eq(3)

        expect(variable_definition_node[:kind]).to eq(:variable_definition)
        expect(variable_definition_node[:line]).to be_nil
        expect(variable_definition_node[:fields].compact.size).to eq(1)
        expect(variable_definition_node[:fields].fetch(:name)).to eq(:self)
        expect(populated_blocks(variable_definition_node)).to be_empty

        expect(b_definition[:kind]).to eq(:variable_definition)
        expect(b_definition[:line]).to be_nil
        expect(b_definition[:fields].compact.size).to eq(1)
        expect(b_definition[:fields].fetch(:name)).to eq(:b)
        expect(populated_blocks(b_definition)).to be_empty

        expect(return_value[:kind]).to eq(:variable_definition)
        expect(return_value[:line]).to be_nil
        expect(return_value[:fields].compact).to be_empty
        expect(populated_blocks(return_value)).to be_empty
        expect(children(m_method_scope, :body).size).to eq(1)

        expect(n_call[:kind]).to eq(:call)
        expect(n_call[:line]).to eql(2)
        expect(n_call[:fields].compact.size).to eq(4)
        expect(n_call[:fields].fetch(:name)).to eq(:n)
        expect(n_call[:fields].fetch(:safe_navigation)).to be(false)
        expect(n_call[:fields].fetch(:forwarding)).to be(false)
        expect(n_call[:fields].fetch(:attribute_write)).to be(false)
        expect(populated_blocks(n_call).keys).to contain_exactly(:block)
        expect(n_call[:blocks][:block][:reachable]).to be_nil
        expect(children(n_call, :block).size).to eq(1)

        expect(block_node[:kind]).to eq(:block)
        expect(block_node[:line]).to eql(2)
        expect(block_node[:fields].compact.size).to eq(2)
        expect(block_node[:fields].fetch(:trailing_comma)).to be(false)
        expect(block_node[:fields].fetch(:return_variable)).to eql(return_value2.fetch(:id))
        expect(populated_blocks(block_node).keys).to contain_exactly(:body)
        expect(block_node[:blocks][:body][:reachable]).to be_nil
        expect(children(block_node, :body).size).to eq(1)

        expect(block_scope[:kind]).to eq(:scope)
        expect(block_scope[:line]).to eql(2)
        expect(block_scope[:fields].compact).to be_empty
        expect(populated_blocks(block_scope).keys).to contain_exactly(:variables, :body)
        expect(block_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(block_scope, :variables).size).to eq(1)

        expect(return_value2[:kind]).to eq(:variable_definition)
        expect(return_value2[:line]).to be_nil
        expect(return_value2[:fields].compact).to be_empty
        expect(populated_blocks(return_value2)).to be_empty
        expect(block_scope[:blocks][:body][:reachable]).to be_nil
        expect(children(block_scope, :body).size).to eq(1)

        expect(yield_node[:kind]).to eq(:yield)
        expect(yield_node[:line]).to eql(2)
        expect(yield_node[:fields].compact.size).to eq(1)
        expect(yield_node[:fields].fetch(:block_parameter)).to eql(b_definition.fetch(:id))
        expect(populated_blocks(yield_node)).to be_empty
      end
    end

    context "with block parameters without names in a method, a block and a lambda" do
      let(:source) { <<~RUBY }
        def m(&) = yield
        m { |&| 1 }
        ->(&) { 1 }
      RUBY

      let(:m_method) { statements.fetch(0) }
      let(:m_method_scope) { children(m_method, :body).fetch(0) }
      let(:return_value) { children(m_method_scope, :variables).fetch(1) }
      let(:block_definition) { children(m_method_scope, :variables).fetch(2) }
      let(:parameter_node) { children(m_method, :block_parameter).fetch(0) }
      let(:variable_definition_node) { children(m_method_scope, :variables).fetch(0) }
      let(:yield_node) { children(m_method_scope, :body).fetch(0) }
      let(:m_call) { statements.fetch(1) }
      let(:block_node) { children(m_call, :block).fetch(0) }
      let(:block_scope) { children(block_node, :body).fetch(0) }
      let(:return_value2) { children(block_scope, :variables).fetch(0) }
      let(:block_definition2) { children(block_scope, :variables).fetch(1) }
      let(:parameter_node2) { children(block_node, :block_parameter).fetch(0) }
      let(:integer_node) { children(block_scope, :body).fetch(0) }
      let(:lambda_node) { statements.fetch(2) }
      let(:lambda_scope) { children(lambda_node, :body).fetch(0) }
      let(:return_value3) { children(lambda_scope, :variables).fetch(0) }
      let(:block_definition3) { children(lambda_scope, :variables).fetch(1) }
      let(:parameter_node3) { children(lambda_node, :block_parameter).fetch(0) }
      let(:integer_node2) { children(lambda_scope, :body).fetch(0) }

      it do # rubocop:disable Metrics/BlockLength
        expect(variable_definitions.size).to eq(1)

        expect(self_definition[:kind]).to eq(:variable_definition)
        expect(self_definition[:line]).to be_nil
        expect(self_definition[:fields].compact.size).to eq(1)
        expect(self_definition[:fields].fetch(:name)).to eq(:self)
        expect(populated_blocks(self_definition)).to be_empty
        expect(statements.size).to eq(3)

        expect(m_method[:kind]).to eq(:method_definition)
        expect(m_method[:line]).to eql(1)
        expect(m_method[:fields].compact.size).to eq(4)
        expect(m_method[:fields].fetch(:name)).to eq(:m)
        expect(m_method[:fields].fetch(:kind)).to eq(:def)
        expect(m_method[:fields].fetch(:forwarding)).to be(false)
        expect(m_method[:fields].fetch(:return_variable)).to eql(return_value.fetch(:id))
        expect(populated_blocks(m_method).keys).to contain_exactly(:block_parameter, :body)
        expect(m_method[:blocks][:block_parameter][:reachable]).to be_nil
        expect(children(m_method, :block_parameter).size).to eq(1)

        expect(parameter_node[:kind]).to eq(:parameter)
        expect(parameter_node[:line]).to eql(1)
        expect(parameter_node[:fields].compact.size).to eq(1)
        expect(parameter_node[:fields].fetch(:variable)).to eql(block_definition.fetch(:id))
        expect(populated_blocks(parameter_node)).to be_empty
        expect(m_method[:blocks][:body][:reachable]).to be_nil
        expect(children(m_method, :body).size).to eq(1)

        expect(m_method_scope[:kind]).to eq(:scope)
        expect(m_method_scope[:line]).to eql(1)
        expect(m_method_scope[:fields].compact).to be_empty
        expect(populated_blocks(m_method_scope).keys).to contain_exactly(:variables, :body)
        expect(m_method_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(m_method_scope, :variables).size).to eq(3)

        expect(variable_definition_node[:kind]).to eq(:variable_definition)
        expect(variable_definition_node[:line]).to be_nil
        expect(variable_definition_node[:fields].compact.size).to eq(1)
        expect(variable_definition_node[:fields].fetch(:name)).to eq(:self)
        expect(populated_blocks(variable_definition_node)).to be_empty

        expect(return_value[:kind]).to eq(:variable_definition)
        expect(return_value[:line]).to be_nil
        expect(return_value[:fields].compact).to be_empty
        expect(populated_blocks(return_value)).to be_empty

        expect(block_definition[:kind]).to eq(:variable_definition)
        expect(block_definition[:line]).to be_nil
        expect(block_definition[:fields].compact).to be_empty
        expect(populated_blocks(block_definition)).to be_empty
        expect(m_method_scope[:blocks][:body][:reachable]).to be_nil
        expect(children(m_method_scope, :body).size).to eq(1)

        expect(yield_node[:kind]).to eq(:yield)
        expect(yield_node[:line]).to eql(1)
        expect(yield_node[:fields].compact.size).to eq(1)
        expect(yield_node[:fields].fetch(:block_parameter)).to eql(block_definition.fetch(:id))
        expect(populated_blocks(yield_node)).to be_empty

        expect(m_call[:kind]).to eq(:call)
        expect(m_call[:line]).to eql(2)
        expect(m_call[:fields].compact.size).to eq(4)
        expect(m_call[:fields].fetch(:name)).to eq(:m)
        expect(m_call[:fields].fetch(:safe_navigation)).to be(false)
        expect(m_call[:fields].fetch(:forwarding)).to be(false)
        expect(m_call[:fields].fetch(:attribute_write)).to be(false)
        expect(populated_blocks(m_call).keys).to contain_exactly(:block)
        expect(m_call[:blocks][:block][:reachable]).to be_nil
        expect(children(m_call, :block).size).to eq(1)

        expect(block_node[:kind]).to eq(:block)
        expect(block_node[:line]).to eql(2)
        expect(block_node[:fields].compact.size).to eq(2)
        expect(block_node[:fields].fetch(:trailing_comma)).to be(false)
        expect(block_node[:fields].fetch(:return_variable)).to eql(return_value2.fetch(:id))
        expect(populated_blocks(block_node).keys).to contain_exactly(:block_parameter, :body)
        expect(block_node[:blocks][:block_parameter][:reachable]).to be_nil
        expect(children(block_node, :block_parameter).size).to eq(1)

        expect(parameter_node2[:kind]).to eq(:parameter)
        expect(parameter_node2[:line]).to eql(2)
        expect(parameter_node2[:fields].compact.size).to eq(1)
        expect(parameter_node2[:fields].fetch(:variable)).to eql(block_definition2.fetch(:id))
        expect(populated_blocks(parameter_node2)).to be_empty
        expect(block_node[:blocks][:body][:reachable]).to be_nil
        expect(children(block_node, :body).size).to eq(1)

        expect(block_scope[:kind]).to eq(:scope)
        expect(block_scope[:line]).to eql(2)
        expect(block_scope[:fields].compact).to be_empty
        expect(populated_blocks(block_scope).keys).to contain_exactly(:variables, :body)
        expect(block_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(block_scope, :variables).size).to eq(2)

        expect(return_value2[:kind]).to eq(:variable_definition)
        expect(return_value2[:line]).to be_nil
        expect(return_value2[:fields].compact).to be_empty
        expect(populated_blocks(return_value2)).to be_empty

        expect(block_definition2[:kind]).to eq(:variable_definition)
        expect(block_definition2[:line]).to be_nil
        expect(block_definition2[:fields].compact).to be_empty
        expect(populated_blocks(block_definition2)).to be_empty
        expect(block_scope[:blocks][:body][:reachable]).to be_nil
        expect(children(block_scope, :body).size).to eq(1)

        expect(integer_node[:kind]).to eq(:integer)
        expect(integer_node[:line]).to eql(2)
        expect(integer_node[:fields].compact.size).to eq(1)
        expect(integer_node[:fields].fetch(:value)).to eql(1)
        expect(populated_blocks(integer_node)).to be_empty

        expect(lambda_node[:kind]).to eq(:lambda)
        expect(lambda_node[:line]).to eql(3)
        expect(lambda_node[:fields].compact.size).to eq(1)
        expect(lambda_node[:fields].fetch(:return_variable)).to eql(return_value3.fetch(:id))
        expect(populated_blocks(lambda_node).keys).to contain_exactly(:block_parameter, :body)
        expect(lambda_node[:blocks][:block_parameter][:reachable]).to be_nil
        expect(children(lambda_node, :block_parameter).size).to eq(1)

        expect(parameter_node3[:kind]).to eq(:parameter)
        expect(parameter_node3[:line]).to eql(3)
        expect(parameter_node3[:fields].compact.size).to eq(1)
        expect(parameter_node3[:fields].fetch(:variable)).to eql(block_definition3.fetch(:id))
        expect(populated_blocks(parameter_node3)).to be_empty
        expect(lambda_node[:blocks][:body][:reachable]).to be_nil
        expect(children(lambda_node, :body).size).to eq(1)

        expect(lambda_scope[:kind]).to eq(:scope)
        expect(lambda_scope[:line]).to eql(3)
        expect(lambda_scope[:fields].compact).to be_empty
        expect(populated_blocks(lambda_scope).keys).to contain_exactly(:variables, :body)
        expect(lambda_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(lambda_scope, :variables).size).to eq(2)

        expect(return_value3[:kind]).to eq(:variable_definition)
        expect(return_value3[:line]).to be_nil
        expect(return_value3[:fields].compact).to be_empty
        expect(populated_blocks(return_value3)).to be_empty

        expect(block_definition3[:kind]).to eq(:variable_definition)
        expect(block_definition3[:line]).to be_nil
        expect(block_definition3[:fields].compact).to be_empty
        expect(populated_blocks(block_definition3)).to be_empty
        expect(lambda_scope[:blocks][:body][:reachable]).to be_nil
        expect(children(lambda_scope, :body).size).to eq(1)

        expect(integer_node2[:kind]).to eq(:integer)
        expect(integer_node2[:line]).to eql(3)
        expect(integer_node2[:fields].compact.size).to eq(1)
        expect(integer_node2[:fields].fetch(:value)).to eql(1)
        expect(populated_blocks(integer_node2)).to be_empty
      end
    end

    context "with yield in the default values of methods with a block parameter" do
      let(:source) { <<~RUBY }
        def f(x = yield, &b) = x
        def g(x = yield, &) = x
        def h(x: yield, &b) = x
        def i(x: yield, &) = x
      RUBY

      let(:method_scopes) { statements.map { |method| children(method, :body).fetch(0) } }
      let(:block_parameters) { statements.map { |method| children(method, :block_parameter).fetch(0) } }
      let(:yield_nodes) { statements.map { |method| nodes_of_kind(method, :yield).fetch(0) } }
      let(:block_variables) { block_parameters.map { |parameter| parameter[:fields].fetch(:variable) } }
      let(:f_b_definition) { children(method_scopes.fetch(0), :variables).fetch(2) }
      let(:h_b_definition) { children(method_scopes.fetch(2), :variables).fetch(2) }

      it do
        expect(statements.map { |method| children(method, :block_parameter).size }).to eq([1, 1, 1, 1])
        expect(method_scopes.map { |scope| children(scope, :variables).size }).to eq([4, 4, 4, 4])
        expect(block_parameters.map { |parameter| parameter[:line] }).to eq([1, 2, 3, 4])

        expect(f_b_definition[:fields].fetch(:name)).to eq(:b)
        expect(block_variables.fetch(0)).to eql(f_b_definition.fetch(:id))
        expect(h_b_definition[:fields].fetch(:name)).to eq(:b)
        expect(block_variables.fetch(2)).to eql(h_b_definition.fetch(:id))

        expect(yield_nodes.map { |node| node[:fields].fetch(:block_parameter) }).to eq(block_variables)
      end
    end

    context "with block_given? and super in the default values of methods with a block parameter" do
      let(:source) { <<~RUBY }
        def f(x = block_given?, &b) = x
        def g(x = super(), &b) = x
        def h(x = super, &) = x
      RUBY

      let(:method_scopes) { statements.map { |method| children(method, :body).fetch(0) } }
      let(:block_parameters) { statements.map { |method| children(method, :block_parameter).fetch(0) } }

      it do
        expect(statements.map { |method| children(method, :block_parameter).size }).to eq([1, 1, 1])
        expect(method_scopes.map { |scope| children(scope, :variables).size }).to eq([4, 4, 4])
        expect(block_parameters.map { |parameter| parameter[:line] }).to eq([1, 2, 3])
      end
    end

    context "with super without arguments and parentheses in the default values of methods" do
      let(:source) { <<~RUBY }
        def f(a, x = super, y = 5, k: 1) = x
        def g(a, x = 1, k: super, j: 2) = k
        def h(x = super, z, k:) = x
        def i(x = f(1) { super }, y = 5) = x
      RUBY

      let(:method_scopes) { statements.map { |method| children(method, :body).fetch(0) } }
      let(:variables) { method_scopes.flat_map { |method_scope| children(method_scope, :variables) } }
      let(:variable_names) { variables.to_h { |variable| [variable.fetch(:id), variable[:fields].fetch(:name)] } }
      let(:super_nodes) { statements.map { |method| nodes_of_kind(method, :super).fetch(0) } }
      let(:argument_lists) { super_nodes.map { |super_node| children(super_node, :arguments) } }
      let(:arguments) { argument_lists.flatten }
      let(:read_nodes) { arguments.map { |argument| children(argument, :value).fetch(0) } }
      let(:read_names) { read_nodes.map { |node| variable_names.fetch(node[:fields].fetch(:variable)) } }

      it do
        expect(argument_lists.map(&:size)).to eq([4, 4, 3, 2])
        expect(arguments.map { |argument| argument[:fields].fetch(:name) })
          .to eq([nil, nil, nil, :k, nil, nil, :k, :j, nil, nil, :k, nil, nil])
        expect(read_nodes.map { |node| node[:kind] }).to all(eq(:local_variable_read))
        expect(read_names).to eq(%i[a x y k a x k j x z k x y])
      end
    end

    context "with ... in a call after another argument and in a call in a block" do
      let(:source) { <<~RUBY }
        def f(a, ...)
          g(a, ...)
          h { g(...) }
        end
      RUBY

      let(:f_method) { statements.fetch(0) }
      let(:f_method_scope) { children(f_method, :body).fetch(0) }
      let(:f_parameter) { children(f_method, :block_parameter).fetch(0) }
      let(:g_call) { children(f_method_scope, :body).fetch(0) }
      let(:h_call) { children(f_method_scope, :body).fetch(1) }
      let(:h_block) { children(h_call, :block).fetch(0) }
      let(:h_block_scope) { children(h_block, :body).fetch(0) }
      let(:g_call2) { children(h_block_scope, :body).fetch(0) }
      let(:block_arguments) { [g_call, g_call2].flat_map { children(it, :block) } }
      let(:reads) { block_arguments.flat_map { children(it, :expression) } }

      it { expect(children(f_method, :block_parameter).size).to eq(1) }
      it { expect(children(g_call, :arguments).size).to eq(1) }
      it { expect(children(g_call2, :arguments)).to be_empty }
      it { expect(block_arguments.map { it[:kind] }).to eq(%i[block_argument block_argument]) }
      it { expect(block_arguments.map { it[:line] }).to eql([2, 3]) }
      it { expect(reads.map { it[:fields].fetch(:variable) }).to eql([f_parameter[:fields].fetch(:variable)] * 2) }
    end

    context "with & without an expression in a call, in a call in a block and in super" do
      let(:source) { <<~RUBY }
        def f(&) = g(&)
        def h(&)
          g { g(&) }
          super(&)
        end
      RUBY

      let(:f_method) { statements.fetch(0) }
      let(:f_method_scope) { children(f_method, :body).fetch(0) }
      let(:f_parameter) { children(f_method, :block_parameter).fetch(0) }
      let(:f_call) { children(f_method_scope, :body).fetch(0) }
      let(:block_argument_node) { children(f_call, :block).fetch(0) }
      let(:local_variable_read_node) { children(block_argument_node, :expression).fetch(0) }
      let(:h_method) { statements.fetch(1) }
      let(:h_method_scope) { children(h_method, :body).fetch(0) }
      let(:h_parameter) { children(h_method, :block_parameter).fetch(0) }
      let(:outer_call) { children(h_method_scope, :body).fetch(0) }
      let(:block_scope) { children(children(outer_call, :block).fetch(0), :body).fetch(0) }
      let(:inner_call) { children(block_scope, :body).fetch(0) }
      let(:block_argument_node2) { children(inner_call, :block).fetch(0) }
      let(:local_variable_read_node2) { children(block_argument_node2, :expression).fetch(0) }
      let(:super_node) { children(h_method_scope, :body).fetch(1) }
      let(:block_argument_node3) { children(super_node, :block).fetch(0) }
      let(:local_variable_read_node3) { children(block_argument_node3, :expression).fetch(0) }

      it do # rubocop:disable Metrics/BlockLength
        expect(children(f_method, :block_parameter).size).to eq(1)
        expect(children(f_method_scope, :variables).size).to eq(3)
        expect(children(f_call, :block).size).to eq(1)

        expect(block_argument_node[:kind]).to eq(:block_argument)
        expect(block_argument_node[:line]).to eql(1)
        expect(block_argument_node[:fields].compact).to be_empty
        expect(populated_blocks(block_argument_node).keys).to contain_exactly(:expression)
        expect(children(block_argument_node, :expression).size).to eq(1)

        expect(local_variable_read_node[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node[:line]).to eql(1)
        expect(local_variable_read_node[:fields].compact.size).to eq(1)
        expect(local_variable_read_node[:fields].fetch(:variable)).to eql(f_parameter[:fields].fetch(:variable))
        expect(populated_blocks(local_variable_read_node)).to be_empty

        expect(children(h_method, :block_parameter).size).to eq(1)
        expect(children(h_method_scope, :variables).size).to eq(3)

        expect(block_argument_node2[:kind]).to eq(:block_argument)
        expect(block_argument_node2[:line]).to eql(3)
        expect(children(block_argument_node2, :expression).size).to eq(1)

        expect(local_variable_read_node2[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node2[:line]).to eql(3)
        expect(local_variable_read_node2[:fields].fetch(:variable)).to eql(h_parameter[:fields].fetch(:variable))

        expect(super_node[:kind]).to eq(:super)
        expect(block_argument_node3[:kind]).to eq(:block_argument)
        expect(block_argument_node3[:line]).to eql(4)
        expect(children(block_argument_node3, :expression).size).to eq(1)

        expect(local_variable_read_node3[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node3[:line]).to eql(4)
        expect(local_variable_read_node3[:fields].fetch(:variable)).to eql(h_parameter[:fields].fetch(:variable))
      end
    end

    context "with block_given? in a method without a block parameter" do
      let(:source) { <<~RUBY }
        def m
          block_given?
        end
      RUBY

      let(:m_method) { statements.fetch(0) }
      let(:m_method_scope) { children(m_method, :body).fetch(0) }
      let(:return_value) { children(m_method_scope, :variables).fetch(1) }
      let(:return_value2) { children(m_method_scope, :variables).fetch(2) }
      let(:parameter_node) { children(m_method, :block_parameter).fetch(0) }
      let(:variable_definition_node) { children(m_method_scope, :variables).fetch(0) }
      let(:call_node) { children(m_method_scope, :body).fetch(0) }

      it do # rubocop:disable Metrics/BlockLength
        expect(variable_definitions.size).to eq(1)

        expect(self_definition[:kind]).to eq(:variable_definition)
        expect(self_definition[:line]).to be_nil
        expect(self_definition[:fields].compact.size).to eq(1)
        expect(self_definition[:fields].fetch(:name)).to eq(:self)
        expect(populated_blocks(self_definition)).to be_empty
        expect(statements.size).to eq(1)

        expect(m_method[:kind]).to eq(:method_definition)
        expect(m_method[:line]).to eql(1)
        expect(m_method[:fields].compact.size).to eq(4)
        expect(m_method[:fields].fetch(:name)).to eq(:m)
        expect(m_method[:fields].fetch(:kind)).to eq(:def)
        expect(m_method[:fields].fetch(:forwarding)).to be(false)
        expect(m_method[:fields].fetch(:return_variable)).to eql(return_value.fetch(:id))
        expect(populated_blocks(m_method).keys).to contain_exactly(:block_parameter, :body)
        expect(m_method[:blocks][:block_parameter][:reachable]).to be_nil
        expect(children(m_method, :block_parameter).size).to eq(1)

        expect(parameter_node[:kind]).to eq(:parameter)
        expect(parameter_node[:line]).to be_nil
        expect(parameter_node[:fields].compact.size).to eq(1)
        expect(parameter_node[:fields].fetch(:variable)).to eql(return_value2.fetch(:id))
        expect(populated_blocks(parameter_node)).to be_empty
        expect(m_method[:blocks][:body][:reachable]).to be_nil
        expect(children(m_method, :body).size).to eq(1)

        expect(m_method_scope[:kind]).to eq(:scope)
        expect(m_method_scope[:line]).to eql(1)
        expect(m_method_scope[:fields].compact).to be_empty
        expect(populated_blocks(m_method_scope).keys).to contain_exactly(:variables, :body)
        expect(m_method_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(m_method_scope, :variables).size).to eq(3)

        expect(variable_definition_node[:kind]).to eq(:variable_definition)
        expect(variable_definition_node[:line]).to be_nil
        expect(variable_definition_node[:fields].compact.size).to eq(1)
        expect(variable_definition_node[:fields].fetch(:name)).to eq(:self)
        expect(populated_blocks(variable_definition_node)).to be_empty

        expect(return_value[:kind]).to eq(:variable_definition)
        expect(return_value[:line]).to be_nil
        expect(return_value[:fields].compact).to be_empty
        expect(populated_blocks(return_value)).to be_empty

        expect(return_value2[:kind]).to eq(:variable_definition)
        expect(return_value2[:line]).to be_nil
        expect(return_value2[:fields].compact).to be_empty
        expect(populated_blocks(return_value2)).to be_empty
        expect(m_method_scope[:blocks][:body][:reachable]).to be_nil
        expect(children(m_method_scope, :body).size).to eq(1)

        expect(call_node[:kind]).to eq(:call)
        expect(call_node[:line]).to eql(2)
        expect(call_node[:fields].compact.size).to eq(4)
        expect(call_node[:fields].fetch(:name)).to eq(:block_given?)
        expect(call_node[:fields].fetch(:safe_navigation)).to be(false)
        expect(call_node[:fields].fetch(:forwarding)).to be(false)
        expect(call_node[:fields].fetch(:attribute_write)).to be(false)
        expect(populated_blocks(call_node)).to be_empty
      end
    end

    context "with block_given? at the top level" do
      let(:source) { "block_given?" }
      let(:call_node) { statements.fetch(0) }

      it do
        expect(variable_definitions.size).to eq(1)

        expect(self_definition[:kind]).to eq(:variable_definition)
        expect(self_definition[:line]).to be_nil
        expect(self_definition[:fields].compact.size).to eq(1)
        expect(self_definition[:fields].fetch(:name)).to eq(:self)
        expect(populated_blocks(self_definition)).to be_empty
        expect(statements.size).to eq(1)

        expect(call_node[:kind]).to eq(:call)
        expect(call_node[:line]).to eql(1)
        expect(call_node[:fields].compact.size).to eq(4)
        expect(call_node[:fields].fetch(:name)).to eq(:block_given?)
        expect(call_node[:fields].fetch(:safe_navigation)).to be(false)
        expect(call_node[:fields].fetch(:forwarding)).to be(false)
        expect(call_node[:fields].fetch(:attribute_write)).to be(false)
        expect(populated_blocks(call_node)).to be_empty
      end
    end

    context "with a method that forwards its arguments to a call and super with ..." do
      let(:source) { <<~RUBY }
        def m(...)
          n(...)
          super(...)
        end
      RUBY

      let(:m_method) { statements.fetch(0) }
      let(:m_method_scope) { children(m_method, :body).fetch(0) }
      let(:return_value) { children(m_method_scope, :variables).fetch(1) }
      let(:return_value2) { children(m_method_scope, :variables).fetch(2) }
      let(:parameter_node) { children(m_method, :block_parameter).fetch(0) }
      let(:variable_definition_node) { children(m_method_scope, :variables).fetch(0) }
      let(:call_node) { children(m_method_scope, :body).fetch(0) }
      let(:block_argument_node) { children(call_node, :block).fetch(0) }
      let(:local_variable_read_node) { children(block_argument_node, :expression).fetch(0) }
      let(:super_node) { children(m_method_scope, :body).fetch(1) }

      it do # rubocop:disable Metrics/BlockLength
        expect(variable_definitions.size).to eq(1)

        expect(self_definition[:kind]).to eq(:variable_definition)
        expect(self_definition[:line]).to be_nil
        expect(self_definition[:fields].compact.size).to eq(1)
        expect(self_definition[:fields].fetch(:name)).to eq(:self)
        expect(populated_blocks(self_definition)).to be_empty
        expect(statements.size).to eq(1)

        expect(m_method[:kind]).to eq(:method_definition)
        expect(m_method[:line]).to eql(1)
        expect(m_method[:fields].compact.size).to eq(4)
        expect(m_method[:fields].fetch(:name)).to eq(:m)
        expect(m_method[:fields].fetch(:kind)).to eq(:def)
        expect(m_method[:fields].fetch(:forwarding)).to be(true)
        expect(m_method[:fields].fetch(:return_variable)).to eql(return_value.fetch(:id))
        expect(populated_blocks(m_method).keys).to contain_exactly(:block_parameter, :body)
        expect(m_method[:blocks][:block_parameter][:reachable]).to be_nil
        expect(children(m_method, :block_parameter).size).to eq(1)

        expect(parameter_node[:kind]).to eq(:parameter)
        expect(parameter_node[:line]).to be_nil
        expect(parameter_node[:fields].compact.size).to eq(1)
        expect(parameter_node[:fields].fetch(:variable)).to eql(return_value2.fetch(:id))
        expect(populated_blocks(parameter_node)).to be_empty
        expect(m_method[:blocks][:body][:reachable]).to be_nil
        expect(children(m_method, :body).size).to eq(1)

        expect(m_method_scope[:kind]).to eq(:scope)
        expect(m_method_scope[:line]).to eql(1)
        expect(m_method_scope[:fields].compact).to be_empty
        expect(populated_blocks(m_method_scope).keys).to contain_exactly(:variables, :body)
        expect(m_method_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(m_method_scope, :variables).size).to eq(3)

        expect(variable_definition_node[:kind]).to eq(:variable_definition)
        expect(variable_definition_node[:line]).to be_nil
        expect(variable_definition_node[:fields].compact.size).to eq(1)
        expect(variable_definition_node[:fields].fetch(:name)).to eq(:self)
        expect(populated_blocks(variable_definition_node)).to be_empty

        expect(return_value[:kind]).to eq(:variable_definition)
        expect(return_value[:line]).to be_nil
        expect(return_value[:fields].compact).to be_empty
        expect(populated_blocks(return_value)).to be_empty

        expect(return_value2[:kind]).to eq(:variable_definition)
        expect(return_value2[:line]).to be_nil
        expect(return_value2[:fields].compact).to be_empty
        expect(populated_blocks(return_value2)).to be_empty
        expect(m_method_scope[:blocks][:body][:reachable]).to be_nil
        expect(children(m_method_scope, :body).size).to eq(2)

        expect(call_node[:kind]).to eq(:call)
        expect(call_node[:line]).to eql(2)
        expect(call_node[:fields].compact.size).to eq(4)
        expect(call_node[:fields].fetch(:name)).to eq(:n)
        expect(call_node[:fields].fetch(:safe_navigation)).to be(false)
        expect(call_node[:fields].fetch(:forwarding)).to be(true)
        expect(call_node[:fields].fetch(:attribute_write)).to be(false)
        expect(populated_blocks(call_node).keys).to contain_exactly(:block)
        expect(call_node[:blocks][:block][:reachable]).to be_nil
        expect(children(call_node, :block).size).to eq(1)

        expect(block_argument_node[:kind]).to eq(:block_argument)
        expect(block_argument_node[:line]).to eql(2)
        expect(block_argument_node[:fields].compact).to be_empty
        expect(populated_blocks(block_argument_node).keys).to contain_exactly(:expression)
        expect(block_argument_node[:blocks][:expression][:reachable]).to be_nil
        expect(children(block_argument_node, :expression).size).to eq(1)

        expect(local_variable_read_node[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node[:line]).to eql(2)
        expect(local_variable_read_node[:fields].compact.size).to eq(1)
        expect(local_variable_read_node[:fields].fetch(:variable)).to eql(return_value2.fetch(:id))
        expect(populated_blocks(local_variable_read_node)).to be_empty

        expect(super_node[:kind]).to eq(:super)
        expect(super_node[:line]).to eql(3)
        expect(super_node[:fields].compact.size).to eq(1)
        expect(super_node[:fields].fetch(:forwarding)).to be(true)
        expect(populated_blocks(super_node)).to be_empty
      end
    end

    context "with break with a value and next without a value in a loop" do
      let(:source) { <<~RUBY }
        while A
          break 1
          next
        end
      RUBY

      let(:while_node) { statements.fetch(0) }
      let(:constant_read_node) { children(while_node, :predicate).fetch(0) }
      let(:break_node) { children(while_node, :statements).fetch(0) }
      let(:integer_node) { children(break_node, :value).fetch(0) }
      let(:next_node) { children(while_node, :statements).fetch(1) }

      it do # rubocop:disable Metrics/BlockLength
        expect(variable_definitions.size).to eq(1)

        expect(self_definition[:kind]).to eq(:variable_definition)
        expect(self_definition[:line]).to be_nil
        expect(self_definition[:fields].compact.size).to eq(1)
        expect(self_definition[:fields].fetch(:name)).to eq(:self)
        expect(populated_blocks(self_definition)).to be_empty
        expect(statements.size).to eq(1)

        expect(while_node[:kind]).to eq(:while)
        expect(while_node[:line]).to eql(1)
        expect(while_node[:fields].compact.size).to eq(1)
        expect(while_node[:fields].fetch(:begin_modifier)).to be(false)
        expect(populated_blocks(while_node).keys).to contain_exactly(:predicate, :statements)
        expect(while_node[:blocks][:predicate][:reachable]).to be_nil
        expect(children(while_node, :predicate).size).to eq(1)

        expect(constant_read_node[:kind]).to eq(:constant_read)
        expect(constant_read_node[:line]).to eql(1)
        expect(constant_read_node[:fields].compact.size).to eq(2)
        expect(constant_read_node[:fields].fetch(:name)).to eq(:A)
        expect(constant_read_node[:fields].fetch(:qualified)).to be(false)
        expect(populated_blocks(constant_read_node)).to be_empty
        expect(while_node[:blocks][:statements][:reachable]).to be_nil
        expect(children(while_node, :statements).size).to eq(2)

        expect(break_node[:kind]).to eq(:break)
        expect(break_node[:line]).to eql(2)
        expect(break_node[:fields].compact.size).to eq(1)
        expect(break_node[:fields].fetch(:target)).to eql(while_node.fetch(:id))
        expect(populated_blocks(break_node).keys).to contain_exactly(:value)
        expect(break_node[:blocks][:value][:reachable]).to be_nil
        expect(children(break_node, :value).size).to eq(1)

        expect(integer_node[:kind]).to eq(:integer)
        expect(integer_node[:line]).to eql(2)
        expect(integer_node[:fields].compact.size).to eq(1)
        expect(integer_node[:fields].fetch(:value)).to eql(1)
        expect(populated_blocks(integer_node)).to be_empty

        expect(next_node[:kind]).to eq(:next)
        expect(next_node[:line]).to eql(3)
        expect(next_node[:fields].compact.size).to eq(1)
        expect(next_node[:fields].fetch(:target)).to eql(while_node.fetch(:id))
        expect(populated_blocks(next_node)).to be_empty
      end
    end

    context "with return with a value in a method" do
      let(:source) { <<~RUBY }
        def m
          return 1
        end
      RUBY

      let(:m_method) { statements.fetch(0) }
      let(:m_method_scope) { children(m_method, :body).fetch(0) }
      let(:return_value) { children(m_method_scope, :variables).fetch(1) }
      let(:variable_definition_node) { children(m_method_scope, :variables).fetch(0) }
      let(:return_node) { children(m_method_scope, :body).fetch(0) }
      let(:integer_node) { children(return_node, :value).fetch(0) }

      it do # rubocop:disable Metrics/BlockLength
        expect(variable_definitions.size).to eq(1)

        expect(self_definition[:kind]).to eq(:variable_definition)
        expect(self_definition[:line]).to be_nil
        expect(self_definition[:fields].compact.size).to eq(1)
        expect(self_definition[:fields].fetch(:name)).to eq(:self)
        expect(populated_blocks(self_definition)).to be_empty
        expect(statements.size).to eq(1)

        expect(m_method[:kind]).to eq(:method_definition)
        expect(m_method[:line]).to eql(1)
        expect(m_method[:fields].compact.size).to eq(4)
        expect(m_method[:fields].fetch(:name)).to eq(:m)
        expect(m_method[:fields].fetch(:kind)).to eq(:def)
        expect(m_method[:fields].fetch(:forwarding)).to be(false)
        expect(m_method[:fields].fetch(:return_variable)).to eql(return_value.fetch(:id))
        expect(populated_blocks(m_method).keys).to contain_exactly(:body)
        expect(m_method[:blocks][:body][:reachable]).to be_nil
        expect(children(m_method, :body).size).to eq(1)

        expect(m_method_scope[:kind]).to eq(:scope)
        expect(m_method_scope[:line]).to eql(1)
        expect(m_method_scope[:fields].compact).to be_empty
        expect(populated_blocks(m_method_scope).keys).to contain_exactly(:variables, :body)
        expect(m_method_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(m_method_scope, :variables).size).to eq(2)

        expect(variable_definition_node[:kind]).to eq(:variable_definition)
        expect(variable_definition_node[:line]).to be_nil
        expect(variable_definition_node[:fields].compact.size).to eq(1)
        expect(variable_definition_node[:fields].fetch(:name)).to eq(:self)
        expect(populated_blocks(variable_definition_node)).to be_empty

        expect(return_value[:kind]).to eq(:variable_definition)
        expect(return_value[:line]).to be_nil
        expect(return_value[:fields].compact).to be_empty
        expect(populated_blocks(return_value)).to be_empty
        expect(m_method_scope[:blocks][:body][:reachable]).to be_nil
        expect(children(m_method_scope, :body).size).to eq(1)

        expect(return_node[:kind]).to eq(:return)
        expect(return_node[:line]).to eql(2)
        expect(return_node[:fields].compact.size).to eq(1)
        expect(return_node[:fields].fetch(:target)).to eql(m_method.fetch(:id))
        expect(populated_blocks(return_node).keys).to contain_exactly(:value)
        expect(return_node[:blocks][:value][:reachable]).to be_nil
        expect(children(return_node, :value).size).to eq(1)

        expect(integer_node[:kind]).to eq(:integer)
        expect(integer_node[:line]).to eql(2)
        expect(integer_node[:fields].compact.size).to eq(1)
        expect(integer_node[:fields].fetch(:value)).to eql(1)
        expect(populated_blocks(integer_node)).to be_empty
      end
    end

    context "with break and return in a block in a method" do
      let(:source) { <<~RUBY }
        def m
          n do
            break
            return
          end
        end
      RUBY

      let(:m_method) { statements.fetch(0) }
      let(:m_method_scope) { children(m_method, :body).fetch(0) }
      let(:return_value) { children(m_method_scope, :variables).fetch(1) }
      let(:n_call) { children(m_method_scope, :body).fetch(0) }
      let(:block_node) { children(n_call, :block).fetch(0) }
      let(:block_scope) { children(block_node, :body).fetch(0) }
      let(:return_value2) { children(block_scope, :variables).fetch(0) }
      let(:variable_definition_node) { children(m_method_scope, :variables).fetch(0) }
      let(:break_node) { children(block_scope, :body).fetch(0) }
      let(:return_node) { children(block_scope, :body).fetch(1) }

      it do # rubocop:disable Metrics/BlockLength
        expect(variable_definitions.size).to eq(1)

        expect(self_definition[:kind]).to eq(:variable_definition)
        expect(self_definition[:line]).to be_nil
        expect(self_definition[:fields].compact.size).to eq(1)
        expect(self_definition[:fields].fetch(:name)).to eq(:self)
        expect(populated_blocks(self_definition)).to be_empty
        expect(statements.size).to eq(1)

        expect(m_method[:kind]).to eq(:method_definition)
        expect(m_method[:line]).to eql(1)
        expect(m_method[:fields].compact.size).to eq(4)
        expect(m_method[:fields].fetch(:name)).to eq(:m)
        expect(m_method[:fields].fetch(:kind)).to eq(:def)
        expect(m_method[:fields].fetch(:forwarding)).to be(false)
        expect(m_method[:fields].fetch(:return_variable)).to eql(return_value.fetch(:id))
        expect(populated_blocks(m_method).keys).to contain_exactly(:body)
        expect(children(m_method, :body).size).to eq(1)

        expect(m_method_scope[:kind]).to eq(:scope)
        expect(m_method_scope[:line]).to eql(1)
        expect(m_method_scope[:fields].compact).to be_empty
        expect(populated_blocks(m_method_scope).keys).to contain_exactly(:variables, :body)
        expect(m_method_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(m_method_scope, :variables).size).to eq(2)

        expect(variable_definition_node[:kind]).to eq(:variable_definition)
        expect(variable_definition_node[:line]).to be_nil
        expect(variable_definition_node[:fields].compact.size).to eq(1)
        expect(variable_definition_node[:fields].fetch(:name)).to eq(:self)
        expect(populated_blocks(variable_definition_node)).to be_empty

        expect(return_value[:kind]).to eq(:variable_definition)
        expect(return_value[:line]).to be_nil
        expect(return_value[:fields].compact).to be_empty
        expect(populated_blocks(return_value)).to be_empty
        expect(children(m_method_scope, :body).size).to eq(1)

        expect(n_call[:kind]).to eq(:call)
        expect(n_call[:line]).to eql(2)
        expect(n_call[:fields].compact.size).to eq(4)
        expect(n_call[:fields].fetch(:name)).to eq(:n)
        expect(n_call[:fields].fetch(:safe_navigation)).to be(false)
        expect(n_call[:fields].fetch(:forwarding)).to be(false)
        expect(n_call[:fields].fetch(:attribute_write)).to be(false)
        expect(populated_blocks(n_call).keys).to contain_exactly(:block)
        expect(n_call[:blocks][:block][:reachable]).to be_nil
        expect(children(n_call, :block).size).to eq(1)

        expect(block_node[:kind]).to eq(:block)
        expect(block_node[:line]).to eql(2)
        expect(block_node[:fields].compact.size).to eq(2)
        expect(block_node[:fields].fetch(:trailing_comma)).to be(false)
        expect(block_node[:fields].fetch(:return_variable)).to eql(return_value2.fetch(:id))
        expect(populated_blocks(block_node).keys).to contain_exactly(:body)
        expect(block_node[:blocks][:body][:reachable]).to be_nil
        expect(children(block_node, :body).size).to eq(1)

        expect(block_scope[:kind]).to eq(:scope)
        expect(block_scope[:line]).to eql(2)
        expect(block_scope[:fields].compact).to be_empty
        expect(populated_blocks(block_scope).keys).to contain_exactly(:variables, :body)
        expect(block_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(block_scope, :variables).size).to eq(1)

        expect(return_value2[:kind]).to eq(:variable_definition)
        expect(return_value2[:line]).to be_nil
        expect(return_value2[:fields].compact).to be_empty
        expect(populated_blocks(return_value2)).to be_empty
        expect(block_scope[:blocks][:body][:reachable]).to be_nil
        expect(children(block_scope, :body).size).to eq(2)

        expect(break_node[:kind]).to eq(:break)
        expect(break_node[:line]).to eql(3)
        expect(break_node[:fields].compact.size).to eq(1)
        expect(break_node[:fields].fetch(:target)).to eql(block_node.fetch(:id))
        expect(populated_blocks(break_node)).to be_empty

        expect(return_node[:kind]).to eq(:return)
        expect(return_node[:line]).to eql(4)
        expect(return_node[:fields].compact.size).to eq(1)
        expect(return_node[:fields].fetch(:target)).to eql(m_method.fetch(:id))
        expect(populated_blocks(return_node)).to be_empty
      end
    end

    context "with return in a lambda" do
      let(:source) { "-> { return }" }
      let(:lambda_node) { statements.fetch(0) }
      let(:lambda_scope) { children(lambda_node, :body).fetch(0) }
      let(:return_value) { children(lambda_scope, :variables).fetch(0) }
      let(:return_node) { children(lambda_scope, :body).fetch(0) }

      it do # rubocop:disable Metrics/BlockLength
        expect(variable_definitions.size).to eq(1)

        expect(self_definition[:kind]).to eq(:variable_definition)
        expect(self_definition[:line]).to be_nil
        expect(self_definition[:fields].compact.size).to eq(1)
        expect(self_definition[:fields].fetch(:name)).to eq(:self)
        expect(populated_blocks(self_definition)).to be_empty
        expect(statements.size).to eq(1)

        expect(lambda_node[:kind]).to eq(:lambda)
        expect(lambda_node[:line]).to eql(1)
        expect(lambda_node[:fields].compact.size).to eq(1)
        expect(lambda_node[:fields].fetch(:return_variable)).to eql(return_value.fetch(:id))
        expect(populated_blocks(lambda_node).keys).to contain_exactly(:body)
        expect(lambda_node[:blocks][:body][:reachable]).to be_nil
        expect(children(lambda_node, :body).size).to eq(1)

        expect(lambda_scope[:kind]).to eq(:scope)
        expect(lambda_scope[:line]).to eql(1)
        expect(lambda_scope[:fields].compact).to be_empty
        expect(populated_blocks(lambda_scope).keys).to contain_exactly(:variables, :body)
        expect(lambda_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(lambda_scope, :variables).size).to eq(1)

        expect(return_value[:kind]).to eq(:variable_definition)
        expect(return_value[:line]).to be_nil
        expect(return_value[:fields].compact).to be_empty
        expect(populated_blocks(return_value)).to be_empty
        expect(lambda_scope[:blocks][:body][:reachable]).to be_nil
        expect(children(lambda_scope, :body).size).to eq(1)

        expect(return_node[:kind]).to eq(:return)
        expect(return_node[:line]).to eql(1)
        expect(return_node[:fields].compact.size).to eq(1)
        expect(return_node[:fields].fetch(:target)).to eql(lambda_node.fetch(:id))
        expect(populated_blocks(return_node)).to be_empty
      end
    end

    context "with return at the top level" do
      let(:source) { "return" }
      let(:return_node) { statements.fetch(0) }

      it do
        expect(variable_definitions.size).to eq(1)

        expect(self_definition[:kind]).to eq(:variable_definition)
        expect(self_definition[:line]).to be_nil
        expect(self_definition[:fields].compact.size).to eq(1)
        expect(self_definition[:fields].fetch(:name)).to eq(:self)
        expect(populated_blocks(self_definition)).to be_empty
        expect(statements.size).to eq(1)

        expect(return_node[:kind]).to eq(:return)
        expect(return_node[:line]).to eql(1)
        expect(return_node[:fields].compact).to be_empty
        expect(populated_blocks(return_node)).to be_empty
      end
    end

    context "with begin with a rescue clause with a variable, else and ensure" do
      let(:source) { <<~RUBY }
        begin
          1
        rescue StandardError => e
          retry
        else
          2
        ensure
          3
        end
      RUBY

      let(:e_definition) { variable_definitions.fetch(1) }
      let(:begin_node) { statements.fetch(0) }

      let(:begin_node_block_names) { %i[statements rescue_clauses else_clause ensure_clause] }
      let(:integer_node) { children(begin_node, :statements).fetch(0) }
      let(:rescue_node) { children(begin_node, :rescue_clauses).fetch(0) }
      let(:constant_read_node) { children(rescue_node, :exceptions).fetch(0) }
      let(:retry_node) { children(rescue_node, :statements).fetch(0) }
      let(:integer_node2) { children(begin_node, :else_clause).fetch(0) }
      let(:ensure_node) { children(begin_node, :ensure_clause).fetch(0) }
      let(:integer_node3) { children(ensure_node, :statements).fetch(0) }

      it do # rubocop:disable Metrics/BlockLength
        expect(variable_definitions.size).to eq(2)

        expect(self_definition[:kind]).to eq(:variable_definition)
        expect(self_definition[:line]).to be_nil
        expect(self_definition[:fields].compact.size).to eq(1)
        expect(self_definition[:fields].fetch(:name)).to eq(:self)
        expect(populated_blocks(self_definition)).to be_empty

        expect(e_definition[:kind]).to eq(:variable_definition)
        expect(e_definition[:line]).to be_nil
        expect(e_definition[:fields].compact.size).to eq(1)
        expect(e_definition[:fields].fetch(:name)).to eq(:e)
        expect(populated_blocks(e_definition)).to be_empty
        expect(statements.size).to eq(1)

        expect(begin_node[:kind]).to eq(:begin)
        expect(begin_node[:line]).to eql(1)
        expect(begin_node[:fields].compact).to be_empty
        expect(populated_blocks(begin_node).keys).to contain_exactly(*begin_node_block_names)
        expect(begin_node[:blocks][:statements][:reachable]).to be_nil
        expect(children(begin_node, :statements).size).to eq(1)

        expect(integer_node[:kind]).to eq(:integer)
        expect(integer_node[:line]).to eql(2)
        expect(integer_node[:fields].compact.size).to eq(1)
        expect(integer_node[:fields].fetch(:value)).to eql(1)
        expect(populated_blocks(integer_node)).to be_empty
        expect(begin_node[:blocks][:rescue_clauses][:reachable]).to be_nil
        expect(children(begin_node, :rescue_clauses).size).to eq(1)

        expect(rescue_node[:kind]).to eq(:rescue)
        expect(rescue_node[:line]).to eql(3)
        expect(rescue_node[:fields].compact.size).to eq(1)
        expect(rescue_node[:fields].fetch(:variable)).to eql(e_definition.fetch(:id))
        expect(populated_blocks(rescue_node).keys).to contain_exactly(:exceptions, :statements)
        expect(rescue_node[:blocks][:exceptions][:reachable]).to be_nil
        expect(children(rescue_node, :exceptions).size).to eq(1)

        expect(constant_read_node[:kind]).to eq(:constant_read)
        expect(constant_read_node[:line]).to eql(3)
        expect(constant_read_node[:fields].compact.size).to eq(2)
        expect(constant_read_node[:fields].fetch(:name)).to eq(:StandardError)
        expect(constant_read_node[:fields].fetch(:qualified)).to be(false)
        expect(populated_blocks(constant_read_node)).to be_empty
        expect(rescue_node[:blocks][:statements][:reachable]).to be_nil
        expect(children(rescue_node, :statements).size).to eq(1)

        expect(retry_node[:kind]).to eq(:retry)
        expect(retry_node[:line]).to eql(4)
        expect(retry_node[:fields].compact.size).to eq(1)
        expect(retry_node[:fields].fetch(:target)).to eql(begin_node.fetch(:id))
        expect(populated_blocks(retry_node)).to be_empty
        expect(begin_node[:blocks][:else_clause][:reachable]).to be_nil
        expect(children(begin_node, :else_clause).size).to eq(1)

        expect(integer_node2[:kind]).to eq(:integer)
        expect(integer_node2[:line]).to eql(6)
        expect(integer_node2[:fields].compact.size).to eq(1)
        expect(integer_node2[:fields].fetch(:value)).to eql(2)
        expect(populated_blocks(integer_node2)).to be_empty
        expect(begin_node[:blocks][:ensure_clause][:reachable]).to be_nil
        expect(children(begin_node, :ensure_clause).size).to eq(1)

        expect(ensure_node[:kind]).to eq(:ensure)
        expect(ensure_node[:line]).to eql(7)
        expect(ensure_node[:fields].compact).to be_empty
        expect(populated_blocks(ensure_node).keys).to contain_exactly(:statements)
        expect(ensure_node[:blocks][:statements][:reachable]).to be_nil
        expect(children(ensure_node, :statements).size).to eq(1)

        expect(integer_node3[:kind]).to eq(:integer)
        expect(integer_node3[:line]).to eql(8)
        expect(integer_node3[:fields].compact.size).to eq(1)
        expect(integer_node3[:fields].fetch(:value)).to eql(3)
        expect(populated_blocks(integer_node3)).to be_empty
      end
    end

    context "with a retry in a block in a rescue clause" do
      let(:source) { <<~RUBY }
        begin
        rescue
          [1].each { retry }
        end
      RUBY

      it { expect { tree }.to raise_error(BareRuby::Compiler::Error, /\Amain\.rb:3: Invalid retry/) }
    end

    context "with a retry in a lambda in a rescue clause" do
      let(:source) { <<~RUBY }
        begin
        rescue
          -> { retry }
        end
      RUBY

      it { expect { tree }.to raise_error(BareRuby::Compiler::Error, /\Amain\.rb:3: Invalid retry/) }
    end

    context "with a retry in a for loop in a rescue clause" do
      let(:source) { <<~RUBY }
        begin
        rescue
          for i in [1]
            retry
          end
        end
      RUBY

      it { expect { tree }.to raise_error(BareRuby::Compiler::Error, /\Amain\.rb:4: Invalid retry/) }
    end

    context "with a retry in an ensure clause in a rescue clause" do
      let(:source) { <<~RUBY }
        begin
        rescue
          begin
          ensure
            retry
          end
        end
      RUBY

      it { expect { tree }.to raise_error(BareRuby::Compiler::Error, /\Amain\.rb:5: Invalid retry/) }
    end

    context "with a retry in a rescue clause in a block in a rescue clause" do
      let(:source) { <<~RUBY }
        begin
        rescue
          [1].each do
            begin
            rescue
              retry
            end
          end
        end
      RUBY

      let(:inner_begin_node) { nodes_of_kind(tree, :begin).fetch(1) }
      let(:retry_node) { nodes_of_kind(tree, :retry).fetch(0) }

      it { expect(retry_node[:fields].fetch(:target)).to eql(inner_begin_node.fetch(:id)) }
    end

    context "with a retry in a while loop in a rescue clause" do
      let(:source) { <<~RUBY }
        begin
        rescue
          while true
            retry
          end
        end
      RUBY

      let(:begin_node) { statements.fetch(0) }
      let(:retry_node) { nodes_of_kind(tree, :retry).fetch(0) }

      it { expect(retry_node[:fields].fetch(:target)).to eql(begin_node.fetch(:id)) }
    end

    context "with a retry in an else clause in a rescue clause" do
      let(:source) { <<~RUBY }
        begin
        rescue
          begin
          rescue
          else
            retry
          ensure
          end
        end
      RUBY

      let(:begin_node) { statements.fetch(0) }
      let(:retry_node) { nodes_of_kind(tree, :retry).fetch(0) }

      it { expect(retry_node[:fields].fetch(:target)).to eql(begin_node.fetch(:id)) }
    end

    context "with a retry in the rescue expression of a rescue modifier" do
      let(:source) { "1 rescue retry" }

      let(:rescue_modifier_node) { statements.fetch(0) }
      let(:retry_node) { nodes_of_kind(tree, :retry).fetch(0) }

      it { expect(retry_node[:fields].fetch(:target)).to eql(rescue_modifier_node.fetch(:id)) }
    end

    context "with a retry in the rescue expression of a rescue modifier in a block" do
      let(:source) { "[1].each { 1 rescue retry }" }

      let(:rescue_modifier_node) { nodes_of_kind(tree, :rescue_modifier).fetch(0) }
      let(:retry_node) { nodes_of_kind(tree, :retry).fetch(0) }

      it { expect(retry_node[:fields].fetch(:target)).to eql(rescue_modifier_node.fetch(:id)) }
    end

    context "with a retry in the rescue expression of a rescue modifier in a rescue clause" do
      let(:source) { <<~RUBY }
        begin
        rescue
          1 rescue retry
        end
      RUBY

      let(:rescue_modifier_node) { nodes_of_kind(tree, :rescue_modifier).fetch(0) }
      let(:retry_node) { nodes_of_kind(tree, :retry).fetch(0) }

      it { expect(retry_node[:fields].fetch(:target)).to eql(rescue_modifier_node.fetch(:id)) }
    end

    context "with a retry before the rescue of a rescue modifier in a rescue clause" do
      let(:source) { <<~RUBY }
        begin
        rescue
          retry rescue 1
        end
      RUBY

      let(:begin_node) { statements.fetch(0) }
      let(:retry_node) { nodes_of_kind(tree, :retry).fetch(0) }

      it { expect(retry_node[:fields].fetch(:target)).to eql(begin_node.fetch(:id)) }
    end

    context "with a begin expression that rescues an exception" do
      let(:source) { "begin; 1; rescue; 2; #{ending}end" }

      context "without an else clause" do
        let(:ending) { "" }
        let(:begin_node) { statements.fetch(0) }
        let(:integer_node) { children(begin_node, :statements).fetch(0) }
        let(:rescue_node) { children(begin_node, :rescue_clauses).fetch(0) }
        let(:integer_node2) { children(rescue_node, :statements).fetch(0) }

        it do # rubocop:disable Metrics/BlockLength
          expect(variable_definitions.size).to eq(1)

          expect(self_definition[:kind]).to eq(:variable_definition)
          expect(self_definition[:line]).to be_nil
          expect(self_definition[:fields].compact.size).to eq(1)
          expect(self_definition[:fields].fetch(:name)).to eq(:self)
          expect(populated_blocks(self_definition)).to be_empty
          expect(statements.size).to eq(1)

          expect(begin_node[:kind]).to eq(:begin)
          expect(begin_node[:line]).to eql(1)
          expect(begin_node[:fields].compact).to be_empty
          expect(populated_blocks(begin_node).keys).to contain_exactly(:statements, :rescue_clauses)
          expect(begin_node[:blocks][:statements][:reachable]).to be_nil
          expect(children(begin_node, :statements).size).to eq(1)

          expect(integer_node[:kind]).to eq(:integer)
          expect(integer_node[:line]).to eql(1)
          expect(integer_node[:fields].compact.size).to eq(1)
          expect(integer_node[:fields].fetch(:value)).to eql(1)
          expect(populated_blocks(integer_node)).to be_empty
          expect(begin_node[:blocks][:rescue_clauses][:reachable]).to be_nil
          expect(children(begin_node, :rescue_clauses).size).to eq(1)

          expect(rescue_node[:kind]).to eq(:rescue)
          expect(rescue_node[:line]).to eql(1)
          expect(rescue_node[:fields].compact).to be_empty
          expect(populated_blocks(rescue_node).keys).to contain_exactly(:statements)
          expect(rescue_node[:blocks][:statements][:reachable]).to be_nil
          expect(children(rescue_node, :statements).size).to eq(1)

          expect(integer_node2[:kind]).to eq(:integer)
          expect(integer_node2[:line]).to eql(1)
          expect(integer_node2[:fields].compact.size).to eq(1)
          expect(integer_node2[:fields].fetch(:value)).to eql(2)
          expect(populated_blocks(integer_node2)).to be_empty
        end
      end

      context "with an empty else clause" do
        let(:ending) { "else; " }
        let(:begin_node) { statements.fetch(0) }
        let(:integer_node) { children(begin_node, :statements).fetch(0) }
        let(:rescue_node) { children(begin_node, :rescue_clauses).fetch(0) }
        let(:integer_node2) { children(rescue_node, :statements).fetch(0) }

        it do # rubocop:disable Metrics/BlockLength
          expect(variable_definitions.size).to eq(1)

          expect(self_definition[:kind]).to eq(:variable_definition)
          expect(self_definition[:line]).to be_nil
          expect(self_definition[:fields].compact.size).to eq(1)
          expect(self_definition[:fields].fetch(:name)).to eq(:self)
          expect(populated_blocks(self_definition)).to be_empty
          expect(statements.size).to eq(1)

          expect(begin_node[:kind]).to eq(:begin)
          expect(begin_node[:line]).to eql(1)
          expect(begin_node[:fields].compact).to be_empty
          expect(populated_blocks(begin_node).keys).to contain_exactly(:statements, :rescue_clauses, :else_clause)
          expect(begin_node[:blocks][:statements][:reachable]).to be_nil
          expect(children(begin_node, :statements).size).to eq(1)

          expect(integer_node[:kind]).to eq(:integer)
          expect(integer_node[:line]).to eql(1)
          expect(integer_node[:fields].compact.size).to eq(1)
          expect(integer_node[:fields].fetch(:value)).to eql(1)
          expect(populated_blocks(integer_node)).to be_empty
          expect(begin_node[:blocks][:rescue_clauses][:reachable]).to be_nil
          expect(children(begin_node, :rescue_clauses).size).to eq(1)

          expect(rescue_node[:kind]).to eq(:rescue)
          expect(rescue_node[:line]).to eql(1)
          expect(rescue_node[:fields].compact).to be_empty
          expect(populated_blocks(rescue_node).keys).to contain_exactly(:statements)
          expect(rescue_node[:blocks][:statements][:reachable]).to be_nil
          expect(children(rescue_node, :statements).size).to eq(1)

          expect(integer_node2[:kind]).to eq(:integer)
          expect(integer_node2[:line]).to eql(1)
          expect(integer_node2[:fields].compact.size).to eq(1)
          expect(integer_node2[:fields].fetch(:value)).to eql(2)
          expect(populated_blocks(integer_node2)).to be_empty
          expect(begin_node[:blocks][:else_clause][:reachable]).to be_nil
          expect(children(begin_node, :else_clause).size).to eq(0)
        end
      end

      context "with nil in the else clause" do
        let(:ending) { "else; nil; " }
        let(:begin_node) { statements.fetch(0) }
        let(:integer_node) { children(begin_node, :statements).fetch(0) }
        let(:rescue_node) { children(begin_node, :rescue_clauses).fetch(0) }
        let(:integer_node2) { children(rescue_node, :statements).fetch(0) }
        let(:nil_node) { children(begin_node, :else_clause).fetch(0) }

        it do # rubocop:disable Metrics/BlockLength
          expect(variable_definitions.size).to eq(1)

          expect(self_definition[:kind]).to eq(:variable_definition)
          expect(self_definition[:line]).to be_nil
          expect(self_definition[:fields].compact.size).to eq(1)
          expect(self_definition[:fields].fetch(:name)).to eq(:self)
          expect(populated_blocks(self_definition)).to be_empty
          expect(statements.size).to eq(1)

          expect(begin_node[:kind]).to eq(:begin)
          expect(begin_node[:line]).to eql(1)
          expect(begin_node[:fields].compact).to be_empty
          expect(populated_blocks(begin_node).keys).to contain_exactly(:statements, :rescue_clauses, :else_clause)
          expect(begin_node[:blocks][:statements][:reachable]).to be_nil
          expect(children(begin_node, :statements).size).to eq(1)

          expect(integer_node[:kind]).to eq(:integer)
          expect(integer_node[:line]).to eql(1)
          expect(integer_node[:fields].compact.size).to eq(1)
          expect(integer_node[:fields].fetch(:value)).to eql(1)
          expect(populated_blocks(integer_node)).to be_empty
          expect(begin_node[:blocks][:rescue_clauses][:reachable]).to be_nil
          expect(children(begin_node, :rescue_clauses).size).to eq(1)

          expect(rescue_node[:kind]).to eq(:rescue)
          expect(rescue_node[:line]).to eql(1)
          expect(rescue_node[:fields].compact).to be_empty
          expect(populated_blocks(rescue_node).keys).to contain_exactly(:statements)
          expect(rescue_node[:blocks][:statements][:reachable]).to be_nil
          expect(children(rescue_node, :statements).size).to eq(1)

          expect(integer_node2[:kind]).to eq(:integer)
          expect(integer_node2[:line]).to eql(1)
          expect(integer_node2[:fields].compact.size).to eq(1)
          expect(integer_node2[:fields].fetch(:value)).to eql(2)
          expect(populated_blocks(integer_node2)).to be_empty
          expect(begin_node[:blocks][:else_clause][:reachable]).to be_nil
          expect(children(begin_node, :else_clause).size).to eq(1)

          expect(nil_node[:kind]).to eq(:nil)
          expect(nil_node[:line]).to eql(1)
          expect(nil_node[:fields].compact).to be_empty
          expect(populated_blocks(nil_node)).to be_empty
        end
      end

      context "with an empty else clause before ensure" do
        let(:ending) { "else; ensure; 3; " }
        let(:begin_node) { statements.fetch(0) }
        let(:begin_node_block_names) { %i[statements rescue_clauses else_clause ensure_clause] }
        let(:integer_node) { children(begin_node, :statements).fetch(0) }
        let(:rescue_node) { children(begin_node, :rescue_clauses).fetch(0) }
        let(:integer_node2) { children(rescue_node, :statements).fetch(0) }
        let(:ensure_node) { children(begin_node, :ensure_clause).fetch(0) }
        let(:integer_node3) { children(ensure_node, :statements).fetch(0) }

        it do # rubocop:disable Metrics/BlockLength
          expect(variable_definitions.size).to eq(1)

          expect(self_definition[:kind]).to eq(:variable_definition)
          expect(self_definition[:line]).to be_nil
          expect(self_definition[:fields].compact.size).to eq(1)
          expect(self_definition[:fields].fetch(:name)).to eq(:self)
          expect(populated_blocks(self_definition)).to be_empty
          expect(statements.size).to eq(1)

          expect(begin_node[:kind]).to eq(:begin)
          expect(begin_node[:line]).to eql(1)
          expect(begin_node[:fields].compact).to be_empty
          expect(populated_blocks(begin_node).keys).to contain_exactly(*begin_node_block_names)
          expect(begin_node[:blocks][:statements][:reachable]).to be_nil
          expect(children(begin_node, :statements).size).to eq(1)

          expect(integer_node[:kind]).to eq(:integer)
          expect(integer_node[:line]).to eql(1)
          expect(integer_node[:fields].compact.size).to eq(1)
          expect(integer_node[:fields].fetch(:value)).to eql(1)
          expect(populated_blocks(integer_node)).to be_empty
          expect(begin_node[:blocks][:rescue_clauses][:reachable]).to be_nil
          expect(children(begin_node, :rescue_clauses).size).to eq(1)

          expect(rescue_node[:kind]).to eq(:rescue)
          expect(rescue_node[:line]).to eql(1)
          expect(rescue_node[:fields].compact).to be_empty
          expect(populated_blocks(rescue_node).keys).to contain_exactly(:statements)
          expect(rescue_node[:blocks][:statements][:reachable]).to be_nil
          expect(children(rescue_node, :statements).size).to eq(1)

          expect(integer_node2[:kind]).to eq(:integer)
          expect(integer_node2[:line]).to eql(1)
          expect(integer_node2[:fields].compact.size).to eq(1)
          expect(integer_node2[:fields].fetch(:value)).to eql(2)
          expect(populated_blocks(integer_node2)).to be_empty
          expect(begin_node[:blocks][:else_clause][:reachable]).to be_nil
          expect(children(begin_node, :else_clause).size).to eq(0)
          expect(begin_node[:blocks][:ensure_clause][:reachable]).to be_nil
          expect(children(begin_node, :ensure_clause).size).to eq(1)

          expect(ensure_node[:kind]).to eq(:ensure)
          expect(ensure_node[:line]).to eql(1)
          expect(ensure_node[:fields].compact).to be_empty
          expect(populated_blocks(ensure_node).keys).to contain_exactly(:statements)
          expect(ensure_node[:blocks][:statements][:reachable]).to be_nil
          expect(children(ensure_node, :statements).size).to eq(1)

          expect(integer_node3[:kind]).to eq(:integer)
          expect(integer_node3[:line]).to eql(1)
          expect(integer_node3[:fields].compact.size).to eq(1)
          expect(integer_node3[:fields].fetch(:value)).to eql(3)
          expect(populated_blocks(integer_node3)).to be_empty
        end
      end
    end

    context "with an empty ensure clause" do
      let(:source) { "begin; 1; ensure; end" }
      let(:begin_node) { statements.fetch(0) }
      let(:integer_node) { children(begin_node, :statements).fetch(0) }
      let(:ensure_node) { children(begin_node, :ensure_clause).fetch(0) }

      it do
        expect(variable_definitions.size).to eq(1)

        expect(self_definition[:kind]).to eq(:variable_definition)
        expect(self_definition[:line]).to be_nil
        expect(self_definition[:fields].compact.size).to eq(1)
        expect(self_definition[:fields].fetch(:name)).to eq(:self)
        expect(populated_blocks(self_definition)).to be_empty
        expect(statements.size).to eq(1)

        expect(begin_node[:kind]).to eq(:begin)
        expect(begin_node[:line]).to eql(1)
        expect(begin_node[:fields].compact).to be_empty
        expect(populated_blocks(begin_node).keys).to contain_exactly(:statements, :ensure_clause)
        expect(begin_node[:blocks][:statements][:reachable]).to be_nil
        expect(children(begin_node, :statements).size).to eq(1)

        expect(integer_node[:kind]).to eq(:integer)
        expect(integer_node[:line]).to eql(1)
        expect(integer_node[:fields].compact.size).to eq(1)
        expect(integer_node[:fields].fetch(:value)).to eql(1)
        expect(populated_blocks(integer_node)).to be_empty
        expect(begin_node[:blocks][:ensure_clause][:reachable]).to be_nil
        expect(children(begin_node, :ensure_clause).size).to eq(1)

        expect(ensure_node[:kind]).to eq(:ensure)
        expect(ensure_node[:line]).to eql(1)
        expect(ensure_node[:fields].compact).to be_empty
        expect(populated_blocks(ensure_node)).to be_empty
      end
    end

    context "with an empty else clause in a method body" do
      let(:source) { "def f; 1; rescue; 2; else; end" }
      let(:f_method) { statements.fetch(0) }
      let(:f_method_scope) { children(f_method, :body).fetch(0) }
      let(:return_value) { children(f_method_scope, :variables).fetch(1) }
      let(:variable_definition_node) { children(f_method_scope, :variables).fetch(0) }
      let(:begin_node) { children(f_method_scope, :body).fetch(0) }
      let(:integer_node) { children(begin_node, :statements).fetch(0) }
      let(:rescue_node) { children(begin_node, :rescue_clauses).fetch(0) }
      let(:integer_node2) { children(rescue_node, :statements).fetch(0) }

      it do # rubocop:disable Metrics/BlockLength
        expect(variable_definitions.size).to eq(1)

        expect(self_definition[:kind]).to eq(:variable_definition)
        expect(self_definition[:line]).to be_nil
        expect(self_definition[:fields].compact.size).to eq(1)
        expect(self_definition[:fields].fetch(:name)).to eq(:self)
        expect(populated_blocks(self_definition)).to be_empty
        expect(statements.size).to eq(1)

        expect(f_method[:kind]).to eq(:method_definition)
        expect(f_method[:line]).to eql(1)
        expect(f_method[:fields].compact.size).to eq(4)
        expect(f_method[:fields].fetch(:name)).to eq(:f)
        expect(f_method[:fields].fetch(:kind)).to eq(:def)
        expect(f_method[:fields].fetch(:forwarding)).to be(false)
        expect(f_method[:fields].fetch(:return_variable)).to eql(return_value.fetch(:id))
        expect(populated_blocks(f_method).keys).to contain_exactly(:body)
        expect(f_method[:blocks][:body][:reachable]).to be_nil
        expect(children(f_method, :body).size).to eq(1)

        expect(f_method_scope[:kind]).to eq(:scope)
        expect(f_method_scope[:line]).to eql(1)
        expect(f_method_scope[:fields].compact).to be_empty
        expect(populated_blocks(f_method_scope).keys).to contain_exactly(:variables, :body)
        expect(f_method_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(f_method_scope, :variables).size).to eq(2)

        expect(variable_definition_node[:kind]).to eq(:variable_definition)
        expect(variable_definition_node[:line]).to be_nil
        expect(variable_definition_node[:fields].compact.size).to eq(1)
        expect(variable_definition_node[:fields].fetch(:name)).to eq(:self)
        expect(populated_blocks(variable_definition_node)).to be_empty

        expect(return_value[:kind]).to eq(:variable_definition)
        expect(return_value[:line]).to be_nil
        expect(return_value[:fields].compact).to be_empty
        expect(populated_blocks(return_value)).to be_empty
        expect(f_method_scope[:blocks][:body][:reachable]).to be_nil
        expect(children(f_method_scope, :body).size).to eq(1)

        expect(begin_node[:kind]).to eq(:begin)
        expect(begin_node[:line]).to eql(1)
        expect(begin_node[:fields].compact).to be_empty
        expect(populated_blocks(begin_node).keys).to contain_exactly(:statements, :rescue_clauses, :else_clause)
        expect(begin_node[:blocks][:statements][:reachable]).to be_nil
        expect(children(begin_node, :statements).size).to eq(1)

        expect(integer_node[:kind]).to eq(:integer)
        expect(integer_node[:line]).to eql(1)
        expect(integer_node[:fields].compact.size).to eq(1)
        expect(integer_node[:fields].fetch(:value)).to eql(1)
        expect(populated_blocks(integer_node)).to be_empty
        expect(begin_node[:blocks][:rescue_clauses][:reachable]).to be_nil
        expect(children(begin_node, :rescue_clauses).size).to eq(1)

        expect(rescue_node[:kind]).to eq(:rescue)
        expect(rescue_node[:line]).to eql(1)
        expect(rescue_node[:fields].compact).to be_empty
        expect(populated_blocks(rescue_node).keys).to contain_exactly(:statements)
        expect(rescue_node[:blocks][:statements][:reachable]).to be_nil
        expect(children(rescue_node, :statements).size).to eq(1)

        expect(integer_node2[:kind]).to eq(:integer)
        expect(integer_node2[:line]).to eql(1)
        expect(integer_node2[:fields].compact.size).to eq(1)
        expect(integer_node2[:fields].fetch(:value)).to eql(2)
        expect(populated_blocks(integer_node2)).to be_empty
        expect(begin_node[:blocks][:else_clause][:reachable]).to be_nil
        expect(children(begin_node, :else_clause).size).to eq(0)
      end
    end

    context "with begin with two rescue clauses" do
      let(:source) { <<~RUBY }
        begin
          1
        rescue A, B
          2
        rescue
          3
        end
      RUBY

      let(:begin_node) { statements.fetch(0) }
      let(:integer_node) { children(begin_node, :statements).fetch(0) }
      let(:rescue_node) { children(begin_node, :rescue_clauses).fetch(0) }
      let(:constant_read_node) { children(rescue_node, :exceptions).fetch(0) }
      let(:constant_read_node2) { children(rescue_node, :exceptions).fetch(1) }
      let(:integer_node2) { children(rescue_node, :statements).fetch(0) }
      let(:rescue_node2) { children(begin_node, :rescue_clauses).fetch(1) }
      let(:integer_node3) { children(rescue_node2, :statements).fetch(0) }

      it do # rubocop:disable Metrics/BlockLength
        expect(variable_definitions.size).to eq(1)

        expect(self_definition[:kind]).to eq(:variable_definition)
        expect(self_definition[:line]).to be_nil
        expect(self_definition[:fields].compact.size).to eq(1)
        expect(self_definition[:fields].fetch(:name)).to eq(:self)
        expect(populated_blocks(self_definition)).to be_empty
        expect(statements.size).to eq(1)

        expect(begin_node[:kind]).to eq(:begin)
        expect(begin_node[:line]).to eql(1)
        expect(begin_node[:fields].compact).to be_empty
        expect(populated_blocks(begin_node).keys).to contain_exactly(:statements, :rescue_clauses)
        expect(begin_node[:blocks][:statements][:reachable]).to be_nil
        expect(children(begin_node, :statements).size).to eq(1)

        expect(integer_node[:kind]).to eq(:integer)
        expect(integer_node[:line]).to eql(2)
        expect(integer_node[:fields].compact.size).to eq(1)
        expect(integer_node[:fields].fetch(:value)).to eql(1)
        expect(populated_blocks(integer_node)).to be_empty
        expect(begin_node[:blocks][:rescue_clauses][:reachable]).to be_nil
        expect(children(begin_node, :rescue_clauses).size).to eq(2)

        expect(rescue_node[:kind]).to eq(:rescue)
        expect(rescue_node[:line]).to eql(3)
        expect(rescue_node[:fields].compact).to be_empty
        expect(populated_blocks(rescue_node).keys).to contain_exactly(:exceptions, :statements)
        expect(rescue_node[:blocks][:exceptions][:reachable]).to be_nil
        expect(children(rescue_node, :exceptions).size).to eq(2)

        expect(constant_read_node[:kind]).to eq(:constant_read)
        expect(constant_read_node[:line]).to eql(3)
        expect(constant_read_node[:fields].compact.size).to eq(2)
        expect(constant_read_node[:fields].fetch(:name)).to eq(:A)
        expect(constant_read_node[:fields].fetch(:qualified)).to be(false)
        expect(populated_blocks(constant_read_node)).to be_empty

        expect(constant_read_node2[:kind]).to eq(:constant_read)
        expect(constant_read_node2[:line]).to eql(3)
        expect(constant_read_node2[:fields].compact.size).to eq(2)
        expect(constant_read_node2[:fields].fetch(:name)).to eq(:B)
        expect(constant_read_node2[:fields].fetch(:qualified)).to be(false)
        expect(populated_blocks(constant_read_node2)).to be_empty
        expect(rescue_node[:blocks][:statements][:reachable]).to be_nil
        expect(children(rescue_node, :statements).size).to eq(1)

        expect(integer_node2[:kind]).to eq(:integer)
        expect(integer_node2[:line]).to eql(4)
        expect(integer_node2[:fields].compact.size).to eq(1)
        expect(integer_node2[:fields].fetch(:value)).to eql(2)
        expect(populated_blocks(integer_node2)).to be_empty

        expect(rescue_node2[:kind]).to eq(:rescue)
        expect(rescue_node2[:line]).to eql(5)
        expect(rescue_node2[:fields].compact).to be_empty
        expect(populated_blocks(rescue_node2).keys).to contain_exactly(:statements)
        expect(rescue_node2[:blocks][:statements][:reachable]).to be_nil
        expect(children(rescue_node2, :statements).size).to eq(1)

        expect(integer_node3[:kind]).to eq(:integer)
        expect(integer_node3[:line]).to eql(6)
        expect(integer_node3[:fields].compact.size).to eq(1)
        expect(integer_node3[:fields].fetch(:value)).to eql(3)
        expect(populated_blocks(integer_node3)).to be_empty
      end
    end

    context "with a method whose body has a rescue clause" do
      let(:source) { <<~RUBY }
        def m
          1
        rescue
          2
        end
      RUBY

      let(:m_method) { statements.fetch(0) }
      let(:m_method_scope) { children(m_method, :body).fetch(0) }
      let(:return_value) { children(m_method_scope, :variables).fetch(1) }
      let(:variable_definition_node) { children(m_method_scope, :variables).fetch(0) }
      let(:begin_node) { children(m_method_scope, :body).fetch(0) }
      let(:integer_node) { children(begin_node, :statements).fetch(0) }
      let(:rescue_node) { children(begin_node, :rescue_clauses).fetch(0) }
      let(:integer_node2) { children(rescue_node, :statements).fetch(0) }

      it do # rubocop:disable Metrics/BlockLength
        expect(variable_definitions.size).to eq(1)

        expect(self_definition[:kind]).to eq(:variable_definition)
        expect(self_definition[:line]).to be_nil
        expect(self_definition[:fields].compact.size).to eq(1)
        expect(self_definition[:fields].fetch(:name)).to eq(:self)
        expect(populated_blocks(self_definition)).to be_empty
        expect(statements.size).to eq(1)

        expect(m_method[:kind]).to eq(:method_definition)
        expect(m_method[:line]).to eql(1)
        expect(m_method[:fields].compact.size).to eq(4)
        expect(m_method[:fields].fetch(:name)).to eq(:m)
        expect(m_method[:fields].fetch(:kind)).to eq(:def)
        expect(m_method[:fields].fetch(:forwarding)).to be(false)
        expect(m_method[:fields].fetch(:return_variable)).to eql(return_value.fetch(:id))
        expect(populated_blocks(m_method).keys).to contain_exactly(:body)
        expect(m_method[:blocks][:body][:reachable]).to be_nil
        expect(children(m_method, :body).size).to eq(1)

        expect(m_method_scope[:kind]).to eq(:scope)
        expect(m_method_scope[:line]).to eql(1)
        expect(m_method_scope[:fields].compact).to be_empty
        expect(populated_blocks(m_method_scope).keys).to contain_exactly(:variables, :body)
        expect(m_method_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(m_method_scope, :variables).size).to eq(2)

        expect(variable_definition_node[:kind]).to eq(:variable_definition)
        expect(variable_definition_node[:line]).to be_nil
        expect(variable_definition_node[:fields].compact.size).to eq(1)
        expect(variable_definition_node[:fields].fetch(:name)).to eq(:self)
        expect(populated_blocks(variable_definition_node)).to be_empty

        expect(return_value[:kind]).to eq(:variable_definition)
        expect(return_value[:line]).to be_nil
        expect(return_value[:fields].compact).to be_empty
        expect(populated_blocks(return_value)).to be_empty
        expect(m_method_scope[:blocks][:body][:reachable]).to be_nil
        expect(children(m_method_scope, :body).size).to eq(1)

        expect(begin_node[:kind]).to eq(:begin)
        expect(begin_node[:line]).to eql(1)
        expect(begin_node[:fields].compact).to be_empty
        expect(populated_blocks(begin_node).keys).to contain_exactly(:statements, :rescue_clauses)
        expect(begin_node[:blocks][:statements][:reachable]).to be_nil
        expect(children(begin_node, :statements).size).to eq(1)

        expect(integer_node[:kind]).to eq(:integer)
        expect(integer_node[:line]).to eql(2)
        expect(integer_node[:fields].compact.size).to eq(1)
        expect(integer_node[:fields].fetch(:value)).to eql(1)
        expect(populated_blocks(integer_node)).to be_empty
        expect(begin_node[:blocks][:rescue_clauses][:reachable]).to be_nil
        expect(children(begin_node, :rescue_clauses).size).to eq(1)

        expect(rescue_node[:kind]).to eq(:rescue)
        expect(rescue_node[:line]).to eql(3)
        expect(rescue_node[:fields].compact).to be_empty
        expect(populated_blocks(rescue_node).keys).to contain_exactly(:statements)
        expect(rescue_node[:blocks][:statements][:reachable]).to be_nil
        expect(children(rescue_node, :statements).size).to eq(1)

        expect(integer_node2[:kind]).to eq(:integer)
        expect(integer_node2[:line]).to eql(4)
        expect(integer_node2[:fields].compact.size).to eq(1)
        expect(integer_node2[:fields].fetch(:value)).to eql(2)
        expect(populated_blocks(integer_node2)).to be_empty
      end
    end

    context "with begin without rescue or ensure as the value of an assignment" do
      let(:source) { <<~RUBY }
        x = begin
          1
          2
        end
      RUBY

      let(:x_definition) { variable_definitions.fetch(1) }
      let(:write_node) { statements.fetch(0) }
      let(:local_variable_target_node) { children(write_node, :target).fetch(0) }
      let(:integer_node) { children(write_node, :value).fetch(0) }
      let(:integer_node2) { children(write_node, :value).fetch(1) }

      it do # rubocop:disable Metrics/BlockLength
        expect(variable_definitions.size).to eq(2)

        expect(self_definition[:kind]).to eq(:variable_definition)
        expect(self_definition[:line]).to be_nil
        expect(self_definition[:fields].compact.size).to eq(1)
        expect(self_definition[:fields].fetch(:name)).to eq(:self)
        expect(populated_blocks(self_definition)).to be_empty

        expect(x_definition[:kind]).to eq(:variable_definition)
        expect(x_definition[:line]).to be_nil
        expect(x_definition[:fields].compact.size).to eq(1)
        expect(x_definition[:fields].fetch(:name)).to eq(:x)
        expect(populated_blocks(x_definition)).to be_empty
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
        expect(local_variable_target_node[:fields].fetch(:variable)).to eql(x_definition.fetch(:id))
        expect(populated_blocks(local_variable_target_node)).to be_empty
        expect(write_node[:blocks][:value][:reachable]).to be_nil
        expect(children(write_node, :value).size).to eq(2)

        expect(integer_node[:kind]).to eq(:integer)
        expect(integer_node[:line]).to eql(2)
        expect(integer_node[:fields].compact.size).to eq(1)
        expect(integer_node[:fields].fetch(:value)).to eql(1)
        expect(populated_blocks(integer_node)).to be_empty

        expect(integer_node2[:kind]).to eq(:integer)
        expect(integer_node2[:line]).to eql(3)
        expect(integer_node2[:fields].compact.size).to eq(1)
        expect(integer_node2[:fields].fetch(:value)).to eql(2)
        expect(populated_blocks(integer_node2)).to be_empty
      end
    end

    context "with a loop that tests its condition after its body" do
      let(:source) { <<~RUBY }
        begin
          1
        end while A
      RUBY

      let(:while_node) { statements.fetch(0) }
      let(:constant_read_node) { children(while_node, :predicate).fetch(0) }
      let(:integer_node) { children(while_node, :statements).fetch(0) }

      it do # rubocop:disable Metrics/BlockLength
        expect(variable_definitions.size).to eq(1)

        expect(self_definition[:kind]).to eq(:variable_definition)
        expect(self_definition[:line]).to be_nil
        expect(self_definition[:fields].compact.size).to eq(1)
        expect(self_definition[:fields].fetch(:name)).to eq(:self)
        expect(populated_blocks(self_definition)).to be_empty
        expect(statements.size).to eq(1)

        expect(while_node[:kind]).to eq(:while)
        expect(while_node[:line]).to eql(1)
        expect(while_node[:fields].compact.size).to eq(1)
        expect(while_node[:fields].fetch(:begin_modifier)).to be(true)
        expect(populated_blocks(while_node).keys).to contain_exactly(:predicate, :statements)
        expect(while_node[:blocks][:predicate][:reachable]).to be_nil
        expect(children(while_node, :predicate).size).to eq(1)

        expect(constant_read_node[:kind]).to eq(:constant_read)
        expect(constant_read_node[:line]).to eql(3)
        expect(constant_read_node[:fields].compact.size).to eq(2)
        expect(constant_read_node[:fields].fetch(:name)).to eq(:A)
        expect(constant_read_node[:fields].fetch(:qualified)).to be(false)
        expect(populated_blocks(constant_read_node)).to be_empty
        expect(while_node[:blocks][:statements][:reachable]).to be_nil
        expect(children(while_node, :statements).size).to eq(1)

        expect(integer_node[:kind]).to eq(:integer)
        expect(integer_node[:line]).to eql(2)
        expect(integer_node[:fields].compact.size).to eq(1)
        expect(integer_node[:fields].fetch(:value)).to eql(1)
        expect(populated_blocks(integer_node)).to be_empty
      end
    end

    context "with a rescue modifier" do
      let(:source) { "1 rescue 2" }
      let(:rescue_modifier_node) { statements.fetch(0) }
      let(:integer_node) { children(rescue_modifier_node, :expression).fetch(0) }
      let(:integer_node2) { children(rescue_modifier_node, :rescue_expression).fetch(0) }

      it do
        expect(variable_definitions.size).to eq(1)

        expect(self_definition[:kind]).to eq(:variable_definition)
        expect(self_definition[:line]).to be_nil
        expect(self_definition[:fields].compact.size).to eq(1)
        expect(self_definition[:fields].fetch(:name)).to eq(:self)
        expect(populated_blocks(self_definition)).to be_empty
        expect(statements.size).to eq(1)

        expect(rescue_modifier_node[:kind]).to eq(:rescue_modifier)
        expect(rescue_modifier_node[:line]).to eql(1)
        expect(rescue_modifier_node[:fields].compact).to be_empty
        expect(populated_blocks(rescue_modifier_node).keys).to contain_exactly(:expression, :rescue_expression)
        expect(rescue_modifier_node[:blocks][:expression][:reachable]).to be_nil
        expect(children(rescue_modifier_node, :expression).size).to eq(1)

        expect(integer_node[:kind]).to eq(:integer)
        expect(integer_node[:line]).to eql(1)
        expect(integer_node[:fields].compact.size).to eq(1)
        expect(integer_node[:fields].fetch(:value)).to eql(1)
        expect(populated_blocks(integer_node)).to be_empty
        expect(rescue_modifier_node[:blocks][:rescue_expression][:reachable]).to be_nil
        expect(children(rescue_modifier_node, :rescue_expression).size).to eq(1)

        expect(integer_node2[:kind]).to eq(:integer)
        expect(integer_node2[:line]).to eql(1)
        expect(integer_node2[:fields].compact.size).to eq(1)
        expect(integer_node2[:fields].fetch(:value)).to eql(2)
        expect(populated_blocks(integer_node2)).to be_empty
      end
    end

    context "with parenthesized statements as the value of an assignment" do
      let(:source) { "x = (1; 2)" }
      let(:x_definition) { variable_definitions.fetch(1) }

      let(:write_node) { statements.fetch(0) }
      let(:local_variable_target_node) { children(write_node, :target).fetch(0) }
      let(:integer_node) { children(write_node, :value).fetch(0) }
      let(:integer_node2) { children(write_node, :value).fetch(1) }

      it do # rubocop:disable Metrics/BlockLength
        expect(variable_definitions.size).to eq(2)

        expect(self_definition[:kind]).to eq(:variable_definition)
        expect(self_definition[:line]).to be_nil
        expect(self_definition[:fields].compact.size).to eq(1)
        expect(self_definition[:fields].fetch(:name)).to eq(:self)
        expect(populated_blocks(self_definition)).to be_empty

        expect(x_definition[:kind]).to eq(:variable_definition)
        expect(x_definition[:line]).to be_nil
        expect(x_definition[:fields].compact.size).to eq(1)
        expect(x_definition[:fields].fetch(:name)).to eq(:x)
        expect(populated_blocks(x_definition)).to be_empty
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
        expect(local_variable_target_node[:fields].fetch(:variable)).to eql(x_definition.fetch(:id))
        expect(populated_blocks(local_variable_target_node)).to be_empty
        expect(write_node[:blocks][:value][:reachable]).to be_nil
        expect(children(write_node, :value).size).to eq(2)

        expect(integer_node[:kind]).to eq(:integer)
        expect(integer_node[:line]).to eql(1)
        expect(integer_node[:fields].compact.size).to eq(1)
        expect(integer_node[:fields].fetch(:value)).to eql(1)
        expect(populated_blocks(integer_node)).to be_empty

        expect(integer_node2[:kind]).to eq(:integer)
        expect(integer_node2[:line]).to eql(1)
        expect(integer_node2[:fields].compact.size).to eq(1)
        expect(integer_node2[:fields].fetch(:value)).to eql(2)
        expect(populated_blocks(integer_node2)).to be_empty
      end
    end

    context "with an assignment to a constant in a method" do
      let(:source) { <<~RUBY }
        def never
          KEPT = 1
        end
      RUBY

      it { expect { tree }.to raise_error(BareRuby::Compiler::Error, "main.rb:2: dynamic constant assignment") }
    end

    context "with a method definition without an end" do
      let(:source) { <<~RUBY }
        def unclosed
          1
      RUBY

      it { expect { tree }.to raise_error(BareRuby::Compiler::Error, /\Amain\.rb:1: expected an `end`/) }
    end

    context "with parenthesized statements as an argument" do
      let(:source) { "m((1; 2))" }
      let(:call_node) { statements.fetch(0) }
      let(:argument_node) { children(call_node, :arguments).fetch(0) }
      let(:statements_node) { children(argument_node, :value).fetch(0) }
      let(:integer_node) { children(statements_node, :body).fetch(0) }
      let(:integer_node2) { children(statements_node, :body).fetch(1) }

      it do # rubocop:disable Metrics/BlockLength
        expect(variable_definitions.size).to eq(1)

        expect(self_definition[:kind]).to eq(:variable_definition)
        expect(self_definition[:line]).to be_nil
        expect(self_definition[:fields].compact.size).to eq(1)
        expect(self_definition[:fields].fetch(:name)).to eq(:self)
        expect(populated_blocks(self_definition)).to be_empty
        expect(statements.size).to eq(1)

        expect(call_node[:kind]).to eq(:call)
        expect(call_node[:line]).to eql(1)
        expect(call_node[:fields].compact.size).to eq(4)
        expect(call_node[:fields].fetch(:name)).to eq(:m)
        expect(call_node[:fields].fetch(:safe_navigation)).to be(false)
        expect(call_node[:fields].fetch(:forwarding)).to be(false)
        expect(call_node[:fields].fetch(:attribute_write)).to be(false)
        expect(populated_blocks(call_node).keys).to contain_exactly(:arguments)
        expect(call_node[:blocks][:arguments][:reachable]).to be_nil
        expect(children(call_node, :arguments).size).to eq(1)

        expect(argument_node[:kind]).to eq(:argument)
        expect(argument_node[:line]).to eql(1)
        expect(argument_node[:fields].compact).to be_empty
        expect(populated_blocks(argument_node).keys).to contain_exactly(:value)
        expect(argument_node[:blocks][:value][:reachable]).to be_nil
        expect(children(argument_node, :value).size).to eq(1)

        expect(statements_node[:kind]).to eq(:statements)
        expect(statements_node[:line]).to eql(1)
        expect(statements_node[:fields].compact).to be_empty
        expect(populated_blocks(statements_node).keys).to contain_exactly(:body)
        expect(statements_node[:blocks][:body][:reachable]).to be_nil
        expect(children(statements_node, :body).size).to eq(2)

        expect(integer_node[:kind]).to eq(:integer)
        expect(integer_node[:line]).to eql(1)
        expect(integer_node[:fields].compact.size).to eq(1)
        expect(integer_node[:fields].fetch(:value)).to eql(1)
        expect(populated_blocks(integer_node)).to be_empty

        expect(integer_node2[:kind]).to eq(:integer)
        expect(integer_node2[:line]).to eql(1)
        expect(integer_node2[:fields].compact.size).to eq(1)
        expect(integer_node2[:fields].fetch(:value)).to eql(2)
        expect(populated_blocks(integer_node2)).to be_empty
      end
    end

    context "with parenthesized statements as the receiver of a call" do
      let(:source) { "(1; 2).m" }
      let(:receiver_nodes) { children(statements.fetch(0), :receiver) }
      let(:body_nodes) { children(receiver_nodes.fetch(0), :body) }

      it { expect(receiver_nodes.map { it[:kind] }).to match([:statements]) }
      it { expect(body_nodes.map { it[:fields].fetch(:value) }).to match([1, 2]) }
    end

    context "with begin with two statements as the receiver of a call" do
      let(:source) { "begin; 1; 2; end.m" }
      let(:receiver_nodes) { children(statements.fetch(0), :receiver) }
      let(:body_nodes) { children(receiver_nodes.fetch(0), :body) }

      it { expect(receiver_nodes.map { it[:kind] }).to match([:statements]) }
      it { expect(body_nodes.map { it[:fields].fetch(:value) }).to match([1, 2]) }
    end

    context "with one parenthesized statement as the receiver of a call" do
      let(:source) { "(1).m" }
      let(:receiver_nodes) { children(statements.fetch(0), :receiver) }

      it { expect(receiver_nodes.map { it[:kind] }).to match([:integer]) }
    end

    context "with empty parentheses as the receiver of a call" do
      let(:source) { "().m" }
      let(:receiver_nodes) { children(statements.fetch(0), :receiver) }

      it { expect(receiver_nodes.map { it[:kind] }).to match([:statements]) }
      it { expect(children(receiver_nodes.fetch(0), :body)).to be_empty }
    end

    context "with parenthesized statements as the receiver of an assignment to an attribute" do
      let(:source) { "(1; 2).m = 3" }
      let(:target_node) { children(statements.fetch(0), :target).fetch(0) }
      let(:receiver_nodes) { children(target_node, :receiver) }

      it { expect(receiver_nodes.map { it[:kind] }).to match([:statements]) }
    end

    context "with parenthesized statements as the receiver of an assignment to an index" do
      let(:source) { "(1; 2)[0] = 3" }
      let(:target_node) { children(statements.fetch(0), :target).fetch(0) }
      let(:receiver_nodes) { children(target_node, :receiver) }

      it { expect(receiver_nodes.map { it[:kind] }).to match([:statements]) }
    end
  end
end
