# frozen_string_literal: true

require "tmpdir"
require_relative "../../support/brast_tree"

# Long examples keep all checks for one input together so the compiler runs once per input.
RSpec.describe BareRuby::Compiler::Pipeline do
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

    context "with a program that assigns a local variable and passes it to a call" do
      let(:source) { <<~RUBY }
        x = 1
        puts x
      RUBY

      let(:x_definition) { variable_definitions.fetch(1) }
      let(:write_node) { statements.fetch(0) }
      let(:local_variable_target_node) { children(write_node, :target).fetch(0) }
      let(:integer_node) { children(write_node, :value).fetch(0) }
      let(:call_node) { statements.fetch(1) }
      let(:argument_node) { children(call_node, :arguments).fetch(0) }
      let(:local_variable_read_node) { children(argument_node, :value).fetch(0) }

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

        expect(x_definition[:kind]).to eq(:variable_definition)
        expect(x_definition[:line]).to be_nil
        expect(x_definition[:fields].compact.size).to eq(2)
        expect(x_definition[:fields].fetch(:name)).to eq(:x)
        expect(x_definition[:fields].fetch(:type)).to eq(:Int32)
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

        expect(call_node[:kind]).to eq(:call)
        expect(call_node[:line]).to eql(2)
        expect(call_node[:fields].compact.size).to eq(4)
        expect(call_node[:fields].fetch(:name)).to eq(:puts)
        expect(call_node[:fields].fetch(:safe_navigation)).to be(false)
        expect(call_node[:fields].fetch(:forwarding)).to be(false)
        expect(call_node[:fields].fetch(:attribute_write)).to be(false)
        expect(populated_blocks(call_node).keys).to contain_exactly(:arguments)
        expect(call_node[:blocks][:arguments][:reachable]).to be_nil
        expect(children(call_node, :arguments).size).to eq(1)

        expect(argument_node[:kind]).to eq(:argument)
        expect(argument_node[:line]).to eql(2)
        expect(argument_node[:fields].compact).to be_empty
        expect(populated_blocks(argument_node).keys).to contain_exactly(:value)
        expect(argument_node[:blocks][:value][:reachable]).to be_nil
        expect(children(argument_node, :value).size).to eq(1)

        expect(local_variable_read_node[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node[:line]).to eql(2)
        expect(local_variable_read_node[:fields].compact.size).to eq(2)
        expect(local_variable_read_node[:fields].fetch(:variable)).to eql(x_definition.fetch(:id))
        expect(local_variable_read_node[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(local_variable_read_node)).to be_empty
      end
    end

    context "with a program that calls a method unless a constant is truthy" do
      let(:source) { "puts 1 unless A" }
      let(:if_node) { statements.fetch(0) }
      let(:constant_read_node) { children(if_node, :predicate).fetch(0) }
      let(:call_node) { children(if_node, :subsequent).fetch(0) }
      let(:argument_node) { children(call_node, :arguments).fetch(0) }
      let(:integer_node) { children(argument_node, :value).fetch(0) }

      it do # rubocop:disable Metrics/BlockLength
        expect(variable_definitions.size).to eq(1)

        expect(self_definition[:kind]).to eq(:variable_definition)
        expect(self_definition[:line]).to be_nil
        expect(self_definition[:fields].compact.size).to eq(2)
        expect(self_definition[:fields].fetch(:name)).to eq(:self)
        expect(self_definition[:fields].fetch(:type)).to eq(:Object)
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
        expect(constant_read_node[:fields].compact.size).to eq(3)
        expect(constant_read_node[:fields].fetch(:name)).to eq(:A)
        expect(constant_read_node[:fields].fetch(:qualified)).to be(false)
        expect(constant_read_node[:fields].fetch(:owners)).to be_empty
        expect(populated_blocks(constant_read_node)).to be_empty
        expect(if_node[:blocks][:statements][:reachable]).to be(true)
        expect(children(if_node, :statements).size).to eq(0)
        expect(if_node[:blocks][:subsequent][:reachable]).to be(true)
        expect(children(if_node, :subsequent).size).to eq(1)

        expect(call_node[:kind]).to eq(:call)
        expect(call_node[:line]).to eql(1)
        expect(call_node[:fields].compact.size).to eq(4)
        expect(call_node[:fields].fetch(:name)).to eq(:puts)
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

        expect(integer_node[:kind]).to eq(:integer)
        expect(integer_node[:line]).to eql(1)
        expect(integer_node[:fields].compact.size).to eq(1)
        expect(integer_node[:fields].fetch(:value)).to eql(1)
        expect(populated_blocks(integer_node)).to be_empty
      end
    end

    context "with a program that branches on an undefined constant" do
      let(:source) { <<~RUBY }
        if A then b = 1 else c = 2 end
      RUBY

      let(:b_definition) { variable_definitions.fetch(1) }
      let(:c_definition) { variable_definitions.fetch(2) }
      let(:conditional) { statements.fetch(0) }
      let(:constant_read_node) { children(conditional, :predicate).fetch(0) }
      let(:write_node) { children(conditional, :statements).fetch(0) }
      let(:local_variable_target_node) { children(write_node, :target).fetch(0) }
      let(:integer_node) { children(write_node, :value).fetch(0) }
      let(:write_node2) { children(conditional, :subsequent).fetch(0) }
      let(:local_variable_target_node2) { children(write_node2, :target).fetch(0) }
      let(:integer_node2) { children(write_node2, :value).fetch(0) }

      it do # rubocop:disable Metrics/BlockLength
        expect(variable_definitions.size).to eq(3)

        expect(self_definition[:kind]).to eq(:variable_definition)
        expect(self_definition[:line]).to be_nil
        expect(self_definition[:fields].compact.size).to eq(2)
        expect(self_definition[:fields].fetch(:name)).to eq(:self)
        expect(self_definition[:fields].fetch(:type)).to eq(:Object)
        expect(populated_blocks(self_definition)).to be_empty

        expect(b_definition[:kind]).to eq(:variable_definition)
        expect(b_definition[:line]).to be_nil
        expect(b_definition[:fields].compact.size).to eq(2)
        expect(b_definition[:fields].fetch(:name)).to eq(:b)
        expect(b_definition[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(b_definition)).to be_empty

        expect(c_definition[:kind]).to eq(:variable_definition)
        expect(c_definition[:line]).to be_nil
        expect(c_definition[:fields].compact.size).to eq(2)
        expect(c_definition[:fields].fetch(:name)).to eq(:c)
        expect(c_definition[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(c_definition)).to be_empty
        expect(statements.size).to eq(1)

        expect(conditional[:kind]).to eq(:if)
        expect(conditional[:line]).to eql(1)
        expect(conditional[:fields].compact).to be_empty
        expect(populated_blocks(conditional).keys).to contain_exactly(:predicate, :statements, :subsequent)
        expect(conditional[:blocks][:predicate][:reachable]).to be_nil
        expect(children(conditional, :predicate).size).to eq(1)

        expect(constant_read_node[:kind]).to eq(:constant_read)
        expect(constant_read_node[:line]).to eql(1)
        expect(constant_read_node[:fields].compact.size).to eq(3)
        expect(constant_read_node[:fields].fetch(:name)).to eq(:A)
        expect(constant_read_node[:fields].fetch(:qualified)).to be(false)
        expect(constant_read_node[:fields].fetch(:owners)).to be_empty
        expect(populated_blocks(constant_read_node)).to be_empty
        expect(conditional[:blocks][:statements][:reachable]).to be(true)
        expect(children(conditional, :statements).size).to eq(1)

        expect(write_node[:kind]).to eq(:write)
        expect(write_node[:line]).to eql(1)
        expect(write_node[:fields].compact).to be_empty
        expect(populated_blocks(write_node).keys).to contain_exactly(:target, :value)
        expect(write_node[:blocks][:target][:reachable]).to be_nil
        expect(children(write_node, :target).size).to eq(1)

        expect(local_variable_target_node[:kind]).to eq(:local_variable_target)
        expect(local_variable_target_node[:line]).to eql(1)
        expect(local_variable_target_node[:fields].compact.size).to eq(1)
        expect(local_variable_target_node[:fields].fetch(:variable)).to eql(b_definition.fetch(:id))
        expect(populated_blocks(local_variable_target_node)).to be_empty
        expect(write_node[:blocks][:value][:reachable]).to be_nil
        expect(children(write_node, :value).size).to eq(1)

        expect(integer_node[:kind]).to eq(:integer)
        expect(integer_node[:line]).to eql(1)
        expect(integer_node[:fields].compact.size).to eq(1)
        expect(integer_node[:fields].fetch(:value)).to eql(1)
        expect(populated_blocks(integer_node)).to be_empty
        expect(conditional[:blocks][:subsequent][:reachable]).to be(true)
        expect(children(conditional, :subsequent).size).to eq(1)

        expect(write_node2[:kind]).to eq(:write)
        expect(write_node2[:line]).to eql(1)
        expect(write_node2[:fields].compact).to be_empty
        expect(populated_blocks(write_node2).keys).to contain_exactly(:target, :value)
        expect(write_node2[:blocks][:target][:reachable]).to be_nil
        expect(children(write_node2, :target).size).to eq(1)

        expect(local_variable_target_node2[:kind]).to eq(:local_variable_target)
        expect(local_variable_target_node2[:line]).to eql(1)
        expect(local_variable_target_node2[:fields].compact.size).to eq(1)
        expect(local_variable_target_node2[:fields].fetch(:variable)).to eql(c_definition.fetch(:id))
        expect(populated_blocks(local_variable_target_node2)).to be_empty
        expect(write_node2[:blocks][:value][:reachable]).to be_nil
        expect(children(write_node2, :value).size).to eq(1)

        expect(integer_node2[:kind]).to eq(:integer)
        expect(integer_node2[:line]).to eql(1)
        expect(integer_node2[:fields].compact.size).to eq(1)
        expect(integer_node2[:fields].fetch(:value)).to eql(2)
        expect(populated_blocks(integer_node2)).to be_empty
      end
    end

    context "with a program that passes a block to a method that yields" do
      let(:source) { <<~RUBY }
        class BasicObject
        end
        class Object < BasicObject
        end
        def m = yield
        m { 1 }
      RUBY

      it { expect(statements.map { it[:kind] }).to eq(%i[class class method_definition statements]) }
    end
  end
end
