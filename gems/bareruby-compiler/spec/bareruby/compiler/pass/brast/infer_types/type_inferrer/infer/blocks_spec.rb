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

    context "with a block that reads its parameter in the default value before the value" do
      let(:source) { <<~RUBY }
        #{prelude}def m = yield
        m do |x = (y = x; 3)|
          x
          y
        end
      RUBY

      let(:reads) { nodes_of_kind(tree, :local_variable_read) }

      it { expect(reads.map { it[:fields].fetch(:type) }).to eq(%i[nil Int32 nil]) }
    end

    context "with a block whose keyword parameter is its own default value" do
      let(:source) { <<~RUBY }
        #{prelude}def m = yield
        m { |k: k| k }
      RUBY

      let(:reads) { nodes_of_kind(tree, :local_variable_read) }

      it { expect(reads.map { it[:fields].fetch(:type) }).to eq(%i[nil nil]) }
    end

    context "with yields that pass and leave out an argument of a block that reads its parameter in its default" do
      let(:source) { <<~RUBY }
        #{prelude}def m
          yield
          yield(1.5)
        end
        m do |x = (y = x; z = 2; 3.5)|
          x
          y
          z
        end
      RUBY

      let(:reads) { nodes_of_kind(tree, :local_variable_read) }

      it { expect(reads.map { it[:fields].fetch(:type) }).to eq(%i[nil Float nil Int32?]) }
    end

    context "with a yield of an array to a block that reads the second parameter in its default value" do
      let(:source) { <<~RUBY }
        #{prelude}def m = yield([1, 2])
        m do |a, b = (y = b; 3)|
          a
          b
        end
      RUBY

      let(:reads) { nodes_of_kind(tree, :local_variable_read) }

      it { expect(reads.map { it[:fields].fetch(:type) }).to eq(%i[nil Int32? Int32]) }
    end

    context "with a yield of an array or nil to a block whose first parameter has a default value" do
      let(:source) { <<~RUBY }
        #{prelude}def m(c) = yield(c ? [1, 2] : nil)
        m(true) { |a = 3, b| a }
      RUBY

      let(:reads) { nodes_of_kind(tree, :local_variable_read) }

      it { expect(reads.map { it[:fields].fetch(:type) }).to eq(%i[Bool Int32?]) }
    end

    context "with methods that yield to blocks returning different types" do
      let(:source) { <<~RUBY }
        #{prelude}class Integer
          Primitive.native_def :<, function: :lt_int, returns: Bool, parameters: { other: Int }
          Primitive.native_def :+, function: :add_int, returns: Int, parameters: { other: Int }
          Primitive.native_def :*, function: :mul_int, returns: Int, parameters: { other: Int }
          Primitive.native_def :*, function: :mul_float, returns: Float, parameters: { other: Float }
          def times
            i = 0
            while i < self
              yield i
              i += 1
            end
            self
          end
          def apply = yield(self)
        end
        a = 3.times { |i| i * 2 }
        b = 2.apply { |x| x * 1.5 }
        c = 4.apply { |x| x + 1 }
      RUBY

      let(:integer_class) { statements.fetch(2) }
      let(:integer_class_scope) { children(integer_class, :body).fetch(0) }
      let(:operator_method) { children(integer_class_scope, :body).fetch(0) }
      let(:operator_method_scope) { children(operator_method, :body).fetch(0) }
      let(:return_value) { children(operator_method_scope, :variables).fetch(2) }
      let(:other_definition) { children(operator_method_scope, :variables).fetch(1) }
      let(:operator_method2) { children(integer_class_scope, :body).fetch(1) }
      let(:operator_method2_scope) { children(operator_method2, :body).fetch(0) }
      let(:return_value2) { children(operator_method2_scope, :variables).fetch(2) }
      let(:other_definition2) { children(operator_method2_scope, :variables).fetch(1) }
      let(:operator_method3) { children(integer_class_scope, :body).fetch(2) }
      let(:operator_method3_scope) { children(operator_method3, :body).fetch(0) }
      let(:return_value3) { children(operator_method3_scope, :variables).fetch(2) }
      let(:other_definition3) { children(operator_method3_scope, :variables).fetch(1) }
      let(:operator_method4) { children(integer_class_scope, :body).fetch(3) }
      let(:operator_method4_scope) { children(operator_method4, :body).fetch(0) }
      let(:return_value4) { children(operator_method4_scope, :variables).fetch(2) }
      let(:other_definition4) { children(operator_method4_scope, :variables).fetch(1) }
      let(:times_method) { children(integer_class_scope, :body).fetch(4) }
      let(:times_method_scope) { children(times_method, :body).fetch(0) }
      let(:return_value5) { children(times_method_scope, :variables).fetch(2) }
      let(:return_value6) { children(times_method_scope, :variables).fetch(3) }
      let(:i_definition) { children(times_method_scope, :variables).fetch(1) }
      let(:self_definition2) { children(times_method_scope, :variables).fetch(0) }
      let(:write_a) { statements.fetch(3) }
      let(:times_call) { children(write_a, :value).fetch(0) }
      let(:block_node) { children(times_call, :block).fetch(0) }
      let(:apply_method) { children(integer_class_scope, :body).fetch(5) }
      let(:apply_method_scope) { children(apply_method, :body).fetch(0) }
      let(:return_value7) { children(apply_method_scope, :variables).fetch(1) }
      let(:return_value8) { children(apply_method_scope, :variables).fetch(2) }
      let(:write_b) { statements.fetch(4) }
      let(:apply_call) { children(write_b, :value).fetch(0) }
      let(:block_node2) { children(apply_call, :block).fetch(0) }
      let(:self_definition3) { children(apply_method_scope, :variables).fetch(0) }
      let(:apply_method2) { children(integer_class_scope, :body).fetch(6) }
      let(:apply_method2_scope) { children(apply_method2, :body).fetch(0) }
      let(:return_value9) { children(apply_method2_scope, :variables).fetch(1) }
      let(:return_value10) { children(apply_method2_scope, :variables).fetch(2) }
      let(:write_c) { statements.fetch(5) }
      let(:apply_call2) { children(write_c, :value).fetch(0) }
      let(:block_node3) { children(apply_call2, :block).fetch(0) }
      let(:self_definition4) { children(apply_method2_scope, :variables).fetch(0) }
      let(:a_definition) { variable_definitions.fetch(1) }
      let(:block_scope) { children(block_node, :body).fetch(0) }
      let(:return_value11) { children(block_scope, :variables).fetch(1) }
      let(:i_definition2) { children(block_scope, :variables).fetch(0) }
      let(:b_definition) { variable_definitions.fetch(2) }
      let(:block_node2_scope) { children(block_node2, :body).fetch(0) }
      let(:return_value12) { children(block_node2_scope, :variables).fetch(1) }
      let(:x_definition) { children(block_node2_scope, :variables).fetch(0) }
      let(:c_definition) { variable_definitions.fetch(3) }
      let(:block_node3_scope) { children(block_node3, :body).fetch(0) }
      let(:return_value13) { children(block_node3_scope, :variables).fetch(1) }
      let(:x_definition2) { children(block_node3_scope, :variables).fetch(0) }
      let(:write_i) { children(times_method_scope, :body).fetch(0) }
      let(:while_node) { children(times_method_scope, :body).fetch(1) }
      let(:yield_node) { children(while_node, :statements).fetch(0) }
      let(:write_i2) { children(while_node, :statements).fetch(1) }
      let(:operator_call) { children(write_i2, :value).fetch(0) }
      let(:operator_call2) { children(while_node, :predicate).fetch(0) }
      let(:read_node) { children(times_method_scope, :body).fetch(2) }
      let(:operator_call3) { children(block_scope, :body).fetch(0) }
      let(:operator_call4) { children(block_node2_scope, :body).fetch(0) }
      let(:operator_call5) { children(block_node3_scope, :body).fetch(0) }
      let(:constant_read_node) { children(integer_class, :constant_path).fetch(0) }
      let(:variable_definition_node) { children(integer_class_scope, :variables).fetch(0) }
      let(:parameter_node) { children(operator_method, :positional_parameters).fetch(0) }
      let(:variable_definition_node2) { children(operator_method_scope, :variables).fetch(0) }
      let(:parameter_node2) { children(operator_method2, :positional_parameters).fetch(0) }
      let(:variable_definition_node3) { children(operator_method2_scope, :variables).fetch(0) }
      let(:parameter_node3) { children(operator_method3, :positional_parameters).fetch(0) }
      let(:variable_definition_node4) { children(operator_method3_scope, :variables).fetch(0) }
      let(:parameter_node4) { children(operator_method4, :positional_parameters).fetch(0) }
      let(:variable_definition_node5) { children(operator_method4_scope, :variables).fetch(0) }
      let(:parameter_node5) { children(times_method, :block_parameter).fetch(0) }
      let(:local_variable_target_node) { children(write_i, :target).fetch(0) }
      let(:integer_node) { children(write_i, :value).fetch(0) }
      let(:argument_node) { children(yield_node, :arguments).fetch(0) }
      let(:local_variable_read_node) { children(argument_node, :value).fetch(0) }
      let(:local_variable_target_node2) { children(write_i2, :target).fetch(0) }
      let(:local_variable_read_node2) { children(operator_call, :receiver).fetch(0) }
      let(:argument_node2) { children(operator_call, :arguments).fetch(0) }
      let(:integer_node2) { children(argument_node2, :value).fetch(0) }
      let(:local_variable_read_node3) { children(operator_call2, :receiver).fetch(0) }
      let(:argument_node3) { children(operator_call2, :arguments).fetch(0) }
      let(:local_variable_read_node4) { children(argument_node3, :value).fetch(0) }
      let(:parameter_node6) { children(apply_method, :block_parameter).fetch(0) }
      let(:yield_node2) { children(apply_method_scope, :body).fetch(0) }
      let(:argument_node4) { children(yield_node2, :arguments).fetch(0) }
      let(:local_variable_read_node5) { children(argument_node4, :value).fetch(0) }
      let(:parameter_node7) { children(apply_method2, :block_parameter).fetch(0) }
      let(:yield_node3) { children(apply_method2_scope, :body).fetch(0) }
      let(:argument_node5) { children(yield_node3, :arguments).fetch(0) }
      let(:local_variable_read_node6) { children(argument_node5, :value).fetch(0) }
      let(:local_variable_target_node3) { children(write_a, :target).fetch(0) }
      let(:integer_node3) { children(times_call, :receiver).fetch(0) }
      let(:parameter_node8) { children(block_node, :positional_parameters).fetch(0) }
      let(:local_variable_read_node7) { children(operator_call3, :receiver).fetch(0) }
      let(:argument_node6) { children(operator_call3, :arguments).fetch(0) }
      let(:integer_node4) { children(argument_node6, :value).fetch(0) }
      let(:local_variable_target_node4) { children(write_b, :target).fetch(0) }
      let(:integer_node5) { children(apply_call, :receiver).fetch(0) }
      let(:parameter_node9) { children(block_node2, :positional_parameters).fetch(0) }
      let(:local_variable_read_node8) { children(operator_call4, :receiver).fetch(0) }
      let(:argument_node7) { children(operator_call4, :arguments).fetch(0) }
      let(:float_node) { children(argument_node7, :value).fetch(0) }
      let(:local_variable_target_node5) { children(write_c, :target).fetch(0) }
      let(:integer_node6) { children(apply_call2, :receiver).fetch(0) }
      let(:parameter_node10) { children(block_node3, :positional_parameters).fetch(0) }
      let(:local_variable_read_node9) { children(operator_call5, :receiver).fetch(0) }
      let(:argument_node8) { children(operator_call5, :arguments).fetch(0) }
      let(:integer_node7) { children(argument_node8, :value).fetch(0) }

      it do # rubocop:disable Metrics/BlockLength
        expect(variable_definitions.size).to eq(4)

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

        expect(b_definition[:kind]).to eq(:variable_definition)
        expect(b_definition[:line]).to be_nil
        expect(b_definition[:fields].compact.size).to eq(2)
        expect(b_definition[:fields].fetch(:name)).to eq(:b)
        expect(b_definition[:fields].fetch(:type)).to eq(:Float)
        expect(populated_blocks(b_definition)).to be_empty

        expect(c_definition[:kind]).to eq(:variable_definition)
        expect(c_definition[:line]).to be_nil
        expect(c_definition[:fields].compact.size).to eq(2)
        expect(c_definition[:fields].fetch(:name)).to eq(:c)
        expect(c_definition[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(c_definition)).to be_empty
        expect(statements.drop(2).size).to eq(4)

        expect(integer_class[:kind]).to eq(:class)
        expect(integer_class[:line]).to eql(5)
        expect(integer_class[:fields].compact.size).to eq(1)
        expect(integer_class[:fields].fetch(:ancestors)).to eq(%i[Integer Object BasicObject])
        expect(populated_blocks(integer_class).keys).to contain_exactly(:constant_path, :body)
        expect(integer_class[:blocks][:constant_path][:reachable]).to be_nil
        expect(children(integer_class, :constant_path).size).to eq(1)

        expect(constant_read_node[:kind]).to eq(:constant_read)
        expect(constant_read_node[:line]).to eql(5)
        expect(constant_read_node[:fields].compact.size).to eq(2)
        expect(constant_read_node[:fields].fetch(:name)).to eq(:Integer)
        expect(constant_read_node[:fields].fetch(:qualified)).to be(false)
        expect(populated_blocks(constant_read_node)).to be_empty
        expect(children(integer_class, :body).size).to eq(1)

        expect(integer_class_scope[:kind]).to eq(:scope)
        expect(integer_class_scope[:line]).to eql(5)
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
        expect(children(integer_class_scope, :body).size).to eq(7)

        expect(operator_method[:kind]).to eq(:method_definition)
        expect(operator_method[:line]).to eql(6)
        expect(operator_method[:fields].compact.size).to eq(5)
        expect(operator_method[:fields].fetch(:name)).to eq(:<)
        expect(operator_method[:fields].fetch(:kind)).to eq(:native_def)
        expect(operator_method[:fields].fetch(:function)).to eq(:lt_int)
        expect(operator_method[:fields].fetch(:forwarding)).to be(false)
        expect(operator_method[:fields].fetch(:return_variable)).to eql(return_value.fetch(:id))
        expect(populated_blocks(operator_method).keys).to contain_exactly(:positional_parameters, :body)
        expect(operator_method[:blocks][:positional_parameters][:reachable]).to be_nil
        expect(children(operator_method, :positional_parameters).size).to eq(1)

        expect(parameter_node[:kind]).to eq(:parameter)
        expect(parameter_node[:line]).to eql(6)
        expect(parameter_node[:fields].compact.size).to eq(1)
        expect(parameter_node[:fields].fetch(:variable)).to eql(other_definition.fetch(:id))
        expect(populated_blocks(parameter_node)).to be_empty
        expect(operator_method[:blocks][:body][:reachable]).to be_nil
        expect(children(operator_method, :body).size).to eq(1)

        expect(operator_method_scope[:kind]).to eq(:scope)
        expect(operator_method_scope[:line]).to eql(6)
        expect(operator_method_scope[:fields].compact).to be_empty
        expect(populated_blocks(operator_method_scope).keys).to contain_exactly(:variables)
        expect(operator_method_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(operator_method_scope, :variables).size).to eq(3)

        expect(variable_definition_node2[:kind]).to eq(:variable_definition)
        expect(variable_definition_node2[:line]).to be_nil
        expect(variable_definition_node2[:fields].compact.size).to eq(1)
        expect(variable_definition_node2[:fields].fetch(:name)).to eq(:self)
        expect(populated_blocks(variable_definition_node2)).to be_empty

        expect(other_definition[:kind]).to eq(:variable_definition)
        expect(other_definition[:line]).to be_nil
        expect(other_definition[:fields].compact.size).to eq(2)
        expect(other_definition[:fields].fetch(:name)).to eq(:other)
        expect(other_definition[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(other_definition)).to be_empty

        expect(return_value[:kind]).to eq(:variable_definition)
        expect(return_value[:line]).to be_nil
        expect(return_value[:fields].compact.size).to eq(1)
        expect(return_value[:fields].fetch(:type)).to eq(:Bool)
        expect(populated_blocks(return_value)).to be_empty

        expect(operator_method2[:kind]).to eq(:method_definition)
        expect(operator_method2[:line]).to eql(7)
        expect(operator_method2[:fields].compact.size).to eq(5)
        expect(operator_method2[:fields].fetch(:name)).to eq(:+)
        expect(operator_method2[:fields].fetch(:kind)).to eq(:native_def)
        expect(operator_method2[:fields].fetch(:function)).to eq(:add_int)
        expect(operator_method2[:fields].fetch(:forwarding)).to be(false)
        expect(operator_method2[:fields].fetch(:return_variable)).to eql(return_value2.fetch(:id))
        expect(populated_blocks(operator_method2).keys).to contain_exactly(:positional_parameters, :body)
        expect(operator_method2[:blocks][:positional_parameters][:reachable]).to be_nil
        expect(children(operator_method2, :positional_parameters).size).to eq(1)

        expect(parameter_node2[:kind]).to eq(:parameter)
        expect(parameter_node2[:line]).to eql(7)
        expect(parameter_node2[:fields].compact.size).to eq(1)
        expect(parameter_node2[:fields].fetch(:variable)).to eql(other_definition2.fetch(:id))
        expect(populated_blocks(parameter_node2)).to be_empty
        expect(operator_method2[:blocks][:body][:reachable]).to be_nil
        expect(children(operator_method2, :body).size).to eq(1)

        expect(operator_method2_scope[:kind]).to eq(:scope)
        expect(operator_method2_scope[:line]).to eql(7)
        expect(operator_method2_scope[:fields].compact).to be_empty
        expect(populated_blocks(operator_method2_scope).keys).to contain_exactly(:variables)
        expect(operator_method2_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(operator_method2_scope, :variables).size).to eq(3)

        expect(variable_definition_node3[:kind]).to eq(:variable_definition)
        expect(variable_definition_node3[:line]).to be_nil
        expect(variable_definition_node3[:fields].compact.size).to eq(1)
        expect(variable_definition_node3[:fields].fetch(:name)).to eq(:self)
        expect(populated_blocks(variable_definition_node3)).to be_empty

        expect(other_definition2[:kind]).to eq(:variable_definition)
        expect(other_definition2[:line]).to be_nil
        expect(other_definition2[:fields].compact.size).to eq(2)
        expect(other_definition2[:fields].fetch(:name)).to eq(:other)
        expect(other_definition2[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(other_definition2)).to be_empty

        expect(return_value2[:kind]).to eq(:variable_definition)
        expect(return_value2[:line]).to be_nil
        expect(return_value2[:fields].compact.size).to eq(1)
        expect(return_value2[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(return_value2)).to be_empty

        expect(operator_method3[:kind]).to eq(:method_definition)
        expect(operator_method3[:line]).to eql(8)
        expect(operator_method3[:fields].compact.size).to eq(5)
        expect(operator_method3[:fields].fetch(:name)).to eq(:*)
        expect(operator_method3[:fields].fetch(:kind)).to eq(:native_def)
        expect(operator_method3[:fields].fetch(:function)).to eq(:mul_int)
        expect(operator_method3[:fields].fetch(:forwarding)).to be(false)
        expect(operator_method3[:fields].fetch(:return_variable)).to eql(return_value3.fetch(:id))
        expect(populated_blocks(operator_method3).keys).to contain_exactly(:positional_parameters, :body)
        expect(operator_method3[:blocks][:positional_parameters][:reachable]).to be_nil
        expect(children(operator_method3, :positional_parameters).size).to eq(1)

        expect(parameter_node3[:kind]).to eq(:parameter)
        expect(parameter_node3[:line]).to eql(8)
        expect(parameter_node3[:fields].compact.size).to eq(1)
        expect(parameter_node3[:fields].fetch(:variable)).to eql(other_definition3.fetch(:id))
        expect(populated_blocks(parameter_node3)).to be_empty
        expect(operator_method3[:blocks][:body][:reachable]).to be_nil
        expect(children(operator_method3, :body).size).to eq(1)

        expect(operator_method3_scope[:kind]).to eq(:scope)
        expect(operator_method3_scope[:line]).to eql(8)
        expect(operator_method3_scope[:fields].compact).to be_empty
        expect(populated_blocks(operator_method3_scope).keys).to contain_exactly(:variables)
        expect(operator_method3_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(operator_method3_scope, :variables).size).to eq(3)

        expect(variable_definition_node4[:kind]).to eq(:variable_definition)
        expect(variable_definition_node4[:line]).to be_nil
        expect(variable_definition_node4[:fields].compact.size).to eq(1)
        expect(variable_definition_node4[:fields].fetch(:name)).to eq(:self)
        expect(populated_blocks(variable_definition_node4)).to be_empty

        expect(other_definition3[:kind]).to eq(:variable_definition)
        expect(other_definition3[:line]).to be_nil
        expect(other_definition3[:fields].compact.size).to eq(2)
        expect(other_definition3[:fields].fetch(:name)).to eq(:other)
        expect(other_definition3[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(other_definition3)).to be_empty

        expect(return_value3[:kind]).to eq(:variable_definition)
        expect(return_value3[:line]).to be_nil
        expect(return_value3[:fields].compact.size).to eq(1)
        expect(return_value3[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(return_value3)).to be_empty

        expect(operator_method4[:kind]).to eq(:method_definition)
        expect(operator_method4[:line]).to eql(9)
        expect(operator_method4[:fields].compact.size).to eq(5)
        expect(operator_method4[:fields].fetch(:name)).to eq(:*)
        expect(operator_method4[:fields].fetch(:kind)).to eq(:native_def)
        expect(operator_method4[:fields].fetch(:function)).to eq(:mul_float)
        expect(operator_method4[:fields].fetch(:forwarding)).to be(false)
        expect(operator_method4[:fields].fetch(:return_variable)).to eql(return_value4.fetch(:id))
        expect(populated_blocks(operator_method4).keys).to contain_exactly(:positional_parameters, :body)
        expect(operator_method4[:blocks][:positional_parameters][:reachable]).to be_nil
        expect(children(operator_method4, :positional_parameters).size).to eq(1)

        expect(parameter_node4[:kind]).to eq(:parameter)
        expect(parameter_node4[:line]).to eql(9)
        expect(parameter_node4[:fields].compact.size).to eq(1)
        expect(parameter_node4[:fields].fetch(:variable)).to eql(other_definition4.fetch(:id))
        expect(populated_blocks(parameter_node4)).to be_empty
        expect(operator_method4[:blocks][:body][:reachable]).to be_nil
        expect(children(operator_method4, :body).size).to eq(1)

        expect(operator_method4_scope[:kind]).to eq(:scope)
        expect(operator_method4_scope[:line]).to eql(9)
        expect(operator_method4_scope[:fields].compact).to be_empty
        expect(populated_blocks(operator_method4_scope).keys).to contain_exactly(:variables)
        expect(operator_method4_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(operator_method4_scope, :variables).size).to eq(3)

        expect(variable_definition_node5[:kind]).to eq(:variable_definition)
        expect(variable_definition_node5[:line]).to be_nil
        expect(variable_definition_node5[:fields].compact.size).to eq(1)
        expect(variable_definition_node5[:fields].fetch(:name)).to eq(:self)
        expect(populated_blocks(variable_definition_node5)).to be_empty

        expect(other_definition4[:kind]).to eq(:variable_definition)
        expect(other_definition4[:line]).to be_nil
        expect(other_definition4[:fields].compact.size).to eq(2)
        expect(other_definition4[:fields].fetch(:name)).to eq(:other)
        expect(other_definition4[:fields].fetch(:type)).to eq(:Float)
        expect(populated_blocks(other_definition4)).to be_empty

        expect(return_value4[:kind]).to eq(:variable_definition)
        expect(return_value4[:line]).to be_nil
        expect(return_value4[:fields].compact.size).to eq(1)
        expect(return_value4[:fields].fetch(:type)).to eq(:Float)
        expect(populated_blocks(return_value4)).to be_empty

        expect(times_method[:kind]).to eq(:method_definition)
        expect(times_method[:line]).to eql(10)
        expect(times_method[:fields].compact.size).to eq(4)
        expect(times_method[:fields].fetch(:name)).to eq(:times)
        expect(times_method[:fields].fetch(:kind)).to eq(:def)
        expect(times_method[:fields].fetch(:forwarding)).to be(false)
        expect(times_method[:fields].fetch(:return_variable)).to eql(return_value5.fetch(:id))
        expect(populated_blocks(times_method).keys).to contain_exactly(:block_parameter, :body)
        expect(times_method[:blocks][:block_parameter][:reachable]).to be_nil
        expect(children(times_method, :block_parameter).size).to eq(1)

        expect(parameter_node5[:kind]).to eq(:parameter)
        expect(parameter_node5[:line]).to be_nil
        expect(parameter_node5[:fields].compact.size).to eq(1)
        expect(parameter_node5[:fields].fetch(:variable)).to eql(return_value6.fetch(:id))
        expect(populated_blocks(parameter_node5)).to be_empty
        expect(children(times_method, :body).size).to eq(1)

        expect(times_method_scope[:kind]).to eq(:scope)
        expect(times_method_scope[:line]).to eql(10)
        expect(times_method_scope[:fields].compact).to be_empty
        expect(populated_blocks(times_method_scope).keys).to contain_exactly(:variables, :body)
        expect(times_method_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(times_method_scope, :variables).size).to eq(4)

        expect(self_definition2[:kind]).to eq(:variable_definition)
        expect(self_definition2[:line]).to be_nil
        expect(self_definition2[:fields].compact.size).to eq(2)
        expect(self_definition2[:fields].fetch(:name)).to eq(:self)
        expect(self_definition2[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(self_definition2)).to be_empty

        expect(i_definition[:kind]).to eq(:variable_definition)
        expect(i_definition[:line]).to be_nil
        expect(i_definition[:fields].compact.size).to eq(2)
        expect(i_definition[:fields].fetch(:name)).to eq(:i)
        expect(i_definition[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(i_definition)).to be_empty

        expect(return_value5[:kind]).to eq(:variable_definition)
        expect(return_value5[:line]).to be_nil
        expect(return_value5[:fields].compact.size).to eq(1)
        expect(return_value5[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(return_value5)).to be_empty

        expect(return_value6[:kind]).to eq(:variable_definition)
        expect(return_value6[:line]).to be_nil
        expect(return_value6[:fields].compact.size).to eq(1)
        expect(return_value6[:fields].fetch(:type)).to eq(:"Proc[(Int32) -> Int32]")
        expect(populated_blocks(return_value6)).to be_empty
        expect(children(times_method_scope, :body).size).to eq(3)

        expect(write_i[:kind]).to eq(:write)
        expect(write_i[:line]).to eql(11)
        expect(write_i[:fields].compact).to be_empty
        expect(populated_blocks(write_i).keys).to contain_exactly(:target, :value)
        expect(write_i[:blocks][:target][:reachable]).to be_nil
        expect(children(write_i, :target).size).to eq(1)

        expect(local_variable_target_node[:kind]).to eq(:local_variable_target)
        expect(local_variable_target_node[:line]).to eql(11)
        expect(local_variable_target_node[:fields].compact.size).to eq(1)
        expect(local_variable_target_node[:fields].fetch(:variable)).to eql(i_definition.fetch(:id))
        expect(populated_blocks(local_variable_target_node)).to be_empty
        expect(write_i[:blocks][:value][:reachable]).to be_nil
        expect(children(write_i, :value).size).to eq(1)

        expect(integer_node[:kind]).to eq(:integer)
        expect(integer_node[:line]).to eql(11)
        expect(integer_node[:fields].compact.size).to eq(1)
        expect(integer_node[:fields].fetch(:value)).to eql(0)
        expect(populated_blocks(integer_node)).to be_empty

        expect(while_node[:kind]).to eq(:while)
        expect(while_node[:line]).to eql(12)
        expect(while_node[:fields].compact.size).to eq(2)
        expect(while_node[:fields].fetch(:begin_modifier)).to be(false)
        expect(while_node[:fields].fetch(:type)).to eq(:nil)
        expect(populated_blocks(while_node).keys).to contain_exactly(:statements, :predicate)
        expect(while_node[:blocks][:statements][:reachable]).to be(true)
        expect(children(while_node, :statements).size).to eq(2)

        expect(yield_node[:kind]).to eq(:yield)
        expect(yield_node[:line]).to eql(13)
        expect(yield_node[:fields].compact.size).to eq(3)
        expect(yield_node[:fields].fetch(:block_parameter)).to eql(return_value6.fetch(:id))
        expect(yield_node[:fields].fetch(:callees)).to match([eql(block_node.fetch(:id))])
        expect(yield_node[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(yield_node).keys).to contain_exactly(:arguments)
        expect(yield_node[:blocks][:arguments][:reachable]).to be_nil
        expect(children(yield_node, :arguments).size).to eq(1)

        expect(argument_node[:kind]).to eq(:argument)
        expect(argument_node[:line]).to eql(13)
        expect(argument_node[:fields].compact).to be_empty
        expect(populated_blocks(argument_node).keys).to contain_exactly(:value)
        expect(argument_node[:blocks][:value][:reachable]).to be_nil
        expect(children(argument_node, :value).size).to eq(1)

        expect(local_variable_read_node[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node[:line]).to eql(13)
        expect(local_variable_read_node[:fields].compact.size).to eq(2)
        expect(local_variable_read_node[:fields].fetch(:variable)).to eql(i_definition.fetch(:id))
        expect(local_variable_read_node[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(local_variable_read_node)).to be_empty

        expect(write_i2[:kind]).to eq(:write)
        expect(write_i2[:line]).to eql(14)
        expect(write_i2[:fields].compact).to be_empty
        expect(populated_blocks(write_i2).keys).to contain_exactly(:target, :value)
        expect(write_i2[:blocks][:target][:reachable]).to be_nil
        expect(children(write_i2, :target).size).to eq(1)

        expect(local_variable_target_node2[:kind]).to eq(:local_variable_target)
        expect(local_variable_target_node2[:line]).to eql(14)
        expect(local_variable_target_node2[:fields].compact.size).to eq(1)
        expect(local_variable_target_node2[:fields].fetch(:variable)).to eql(i_definition.fetch(:id))
        expect(populated_blocks(local_variable_target_node2)).to be_empty
        expect(children(write_i2, :value).size).to eq(1)

        expect(operator_call[:kind]).to eq(:call)
        expect(operator_call[:line]).to eql(14)
        expect(operator_call[:fields].compact.size).to eq(6)
        expect(operator_call[:fields].fetch(:name)).to eq(:+)
        expect(operator_call[:fields].fetch(:safe_navigation)).to be(false)
        expect(operator_call[:fields].fetch(:forwarding)).to be(false)
        expect(operator_call[:fields].fetch(:attribute_write)).to be(false)
        expect(operator_call[:fields].fetch(:callee)).to eql(operator_method2.fetch(:id))
        expect(operator_call[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(operator_call).keys).to contain_exactly(:receiver, :arguments)
        expect(operator_call[:blocks][:receiver][:reachable]).to be_nil
        expect(children(operator_call, :receiver).size).to eq(1)

        expect(local_variable_read_node2[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node2[:line]).to eql(14)
        expect(local_variable_read_node2[:fields].compact.size).to eq(2)
        expect(local_variable_read_node2[:fields].fetch(:variable)).to eql(i_definition.fetch(:id))
        expect(local_variable_read_node2[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(local_variable_read_node2)).to be_empty
        expect(operator_call[:blocks][:arguments][:reachable]).to be_nil
        expect(children(operator_call, :arguments).size).to eq(1)

        expect(argument_node2[:kind]).to eq(:argument)
        expect(argument_node2[:line]).to eql(14)
        expect(argument_node2[:fields].compact.size).to eq(1)
        expect(argument_node2[:fields].fetch(:parameter)).to eql(other_definition2.fetch(:id))
        expect(populated_blocks(argument_node2).keys).to contain_exactly(:value)
        expect(argument_node2[:blocks][:value][:reachable]).to be_nil
        expect(children(argument_node2, :value).size).to eq(1)

        expect(integer_node2[:kind]).to eq(:integer)
        expect(integer_node2[:line]).to eql(14)
        expect(integer_node2[:fields].compact.size).to eq(1)
        expect(integer_node2[:fields].fetch(:value)).to eql(1)
        expect(populated_blocks(integer_node2)).to be_empty
        expect(children(while_node, :predicate).size).to eq(1)

        expect(operator_call2[:kind]).to eq(:call)
        expect(operator_call2[:line]).to eql(12)
        expect(operator_call2[:fields].compact.size).to eq(6)
        expect(operator_call2[:fields].fetch(:name)).to eq(:<)
        expect(operator_call2[:fields].fetch(:safe_navigation)).to be(false)
        expect(operator_call2[:fields].fetch(:forwarding)).to be(false)
        expect(operator_call2[:fields].fetch(:attribute_write)).to be(false)
        expect(operator_call2[:fields].fetch(:callee)).to eql(operator_method.fetch(:id))
        expect(operator_call2[:fields].fetch(:type)).to eq(:Bool)
        expect(populated_blocks(operator_call2).keys).to contain_exactly(:receiver, :arguments)
        expect(operator_call2[:blocks][:receiver][:reachable]).to be_nil
        expect(children(operator_call2, :receiver).size).to eq(1)

        expect(local_variable_read_node3[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node3[:line]).to eql(12)
        expect(local_variable_read_node3[:fields].compact.size).to eq(2)
        expect(local_variable_read_node3[:fields].fetch(:variable)).to eql(i_definition.fetch(:id))
        expect(local_variable_read_node3[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(local_variable_read_node3)).to be_empty
        expect(operator_call2[:blocks][:arguments][:reachable]).to be_nil
        expect(children(operator_call2, :arguments).size).to eq(1)

        expect(argument_node3[:kind]).to eq(:argument)
        expect(argument_node3[:line]).to eql(12)
        expect(argument_node3[:fields].compact.size).to eq(1)
        expect(argument_node3[:fields].fetch(:parameter)).to eql(other_definition.fetch(:id))
        expect(populated_blocks(argument_node3).keys).to contain_exactly(:value)
        expect(argument_node3[:blocks][:value][:reachable]).to be_nil
        expect(children(argument_node3, :value).size).to eq(1)

        expect(local_variable_read_node4[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node4[:line]).to eql(12)
        expect(local_variable_read_node4[:fields].compact.size).to eq(2)
        expect(local_variable_read_node4[:fields].fetch(:variable)).to eql(self_definition2.fetch(:id))
        expect(local_variable_read_node4[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(local_variable_read_node4)).to be_empty

        expect(read_node[:kind]).to eq(:local_variable_read)
        expect(read_node[:line]).to eql(16)
        expect(read_node[:fields].compact.size).to eq(2)
        expect(read_node[:fields].fetch(:variable)).to eql(self_definition2.fetch(:id))
        expect(read_node[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(read_node)).to be_empty

        expect(apply_method[:kind]).to eq(:method_definition)
        expect(apply_method[:line]).to eql(18)
        expect(apply_method[:fields].compact.size).to eq(4)
        expect(apply_method[:fields].fetch(:name)).to eq(:apply)
        expect(apply_method[:fields].fetch(:kind)).to eq(:def)
        expect(apply_method[:fields].fetch(:forwarding)).to be(false)
        expect(apply_method[:fields].fetch(:return_variable)).to eql(return_value7.fetch(:id))
        expect(populated_blocks(apply_method).keys).to contain_exactly(:block_parameter, :body)
        expect(apply_method[:blocks][:block_parameter][:reachable]).to be_nil
        expect(children(apply_method, :block_parameter).size).to eq(1)

        expect(parameter_node6[:kind]).to eq(:parameter)
        expect(parameter_node6[:line]).to be_nil
        expect(parameter_node6[:fields].compact.size).to eq(1)
        expect(parameter_node6[:fields].fetch(:variable)).to eql(return_value8.fetch(:id))
        expect(populated_blocks(parameter_node6)).to be_empty
        expect(children(apply_method, :body).size).to eq(1)

        expect(apply_method_scope[:kind]).to eq(:scope)
        expect(apply_method_scope[:line]).to eql(18)
        expect(apply_method_scope[:fields].compact).to be_empty
        expect(populated_blocks(apply_method_scope).keys).to contain_exactly(:variables, :body)
        expect(apply_method_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(apply_method_scope, :variables).size).to eq(3)

        expect(self_definition3[:kind]).to eq(:variable_definition)
        expect(self_definition3[:line]).to be_nil
        expect(self_definition3[:fields].compact.size).to eq(2)
        expect(self_definition3[:fields].fetch(:name)).to eq(:self)
        expect(self_definition3[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(self_definition3)).to be_empty

        expect(return_value7[:kind]).to eq(:variable_definition)
        expect(return_value7[:line]).to be_nil
        expect(return_value7[:fields].compact.size).to eq(1)
        expect(return_value7[:fields].fetch(:type)).to eq(:Float)
        expect(populated_blocks(return_value7)).to be_empty

        expect(return_value8[:kind]).to eq(:variable_definition)
        expect(return_value8[:line]).to be_nil
        expect(return_value8[:fields].compact.size).to eq(1)
        expect(return_value8[:fields].fetch(:type)).to eq(:"Proc[(Int32) -> Float]")
        expect(populated_blocks(return_value8)).to be_empty
        expect(apply_method_scope[:blocks][:body][:reachable]).to be_nil
        expect(children(apply_method_scope, :body).size).to eq(1)

        expect(yield_node2[:kind]).to eq(:yield)
        expect(yield_node2[:line]).to eql(18)
        expect(yield_node2[:fields].compact.size).to eq(3)
        expect(yield_node2[:fields].fetch(:block_parameter)).to eql(return_value8.fetch(:id))
        expect(yield_node2[:fields].fetch(:callees)).to match([eql(block_node2.fetch(:id))])
        expect(yield_node2[:fields].fetch(:type)).to eq(:Float)
        expect(populated_blocks(yield_node2).keys).to contain_exactly(:arguments)
        expect(yield_node2[:blocks][:arguments][:reachable]).to be_nil
        expect(children(yield_node2, :arguments).size).to eq(1)

        expect(argument_node4[:kind]).to eq(:argument)
        expect(argument_node4[:line]).to eql(18)
        expect(argument_node4[:fields].compact).to be_empty
        expect(populated_blocks(argument_node4).keys).to contain_exactly(:value)
        expect(argument_node4[:blocks][:value][:reachable]).to be_nil
        expect(children(argument_node4, :value).size).to eq(1)

        expect(local_variable_read_node5[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node5[:line]).to eql(18)
        expect(local_variable_read_node5[:fields].compact.size).to eq(2)
        expect(local_variable_read_node5[:fields].fetch(:variable)).to eql(self_definition3.fetch(:id))
        expect(local_variable_read_node5[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(local_variable_read_node5)).to be_empty

        expect(apply_method2[:kind]).to eq(:method_definition)
        expect(apply_method2[:line]).to eql(18)
        expect(apply_method2[:fields].compact.size).to eq(4)
        expect(apply_method2[:fields].fetch(:name)).to eq(:apply)
        expect(apply_method2[:fields].fetch(:kind)).to eq(:def)
        expect(apply_method2[:fields].fetch(:forwarding)).to be(false)
        expect(apply_method2[:fields].fetch(:return_variable)).to eql(return_value9.fetch(:id))
        expect(populated_blocks(apply_method2).keys).to contain_exactly(:block_parameter, :body)
        expect(apply_method2[:blocks][:block_parameter][:reachable]).to be_nil
        expect(children(apply_method2, :block_parameter).size).to eq(1)

        expect(parameter_node7[:kind]).to eq(:parameter)
        expect(parameter_node7[:line]).to be_nil
        expect(parameter_node7[:fields].compact.size).to eq(1)
        expect(parameter_node7[:fields].fetch(:variable)).to eql(return_value10.fetch(:id))
        expect(populated_blocks(parameter_node7)).to be_empty
        expect(children(apply_method2, :body).size).to eq(1)

        expect(apply_method2_scope[:kind]).to eq(:scope)
        expect(apply_method2_scope[:line]).to eql(18)
        expect(apply_method2_scope[:fields].compact).to be_empty
        expect(populated_blocks(apply_method2_scope).keys).to contain_exactly(:variables, :body)
        expect(apply_method2_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(apply_method2_scope, :variables).size).to eq(3)

        expect(self_definition4[:kind]).to eq(:variable_definition)
        expect(self_definition4[:line]).to be_nil
        expect(self_definition4[:fields].compact.size).to eq(2)
        expect(self_definition4[:fields].fetch(:name)).to eq(:self)
        expect(self_definition4[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(self_definition4)).to be_empty

        expect(return_value9[:kind]).to eq(:variable_definition)
        expect(return_value9[:line]).to be_nil
        expect(return_value9[:fields].compact.size).to eq(1)
        expect(return_value9[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(return_value9)).to be_empty

        expect(return_value10[:kind]).to eq(:variable_definition)
        expect(return_value10[:line]).to be_nil
        expect(return_value10[:fields].compact.size).to eq(1)
        expect(return_value10[:fields].fetch(:type)).to eq(:"Proc[(Int32) -> Int32]")
        expect(populated_blocks(return_value10)).to be_empty
        expect(apply_method2_scope[:blocks][:body][:reachable]).to be_nil
        expect(children(apply_method2_scope, :body).size).to eq(1)

        expect(yield_node3[:kind]).to eq(:yield)
        expect(yield_node3[:line]).to eql(18)
        expect(yield_node3[:fields].compact.size).to eq(3)
        expect(yield_node3[:fields].fetch(:block_parameter)).to eql(return_value10.fetch(:id))
        expect(yield_node3[:fields].fetch(:callees)).to match([eql(block_node3.fetch(:id))])
        expect(yield_node3[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(yield_node3).keys).to contain_exactly(:arguments)
        expect(yield_node3[:blocks][:arguments][:reachable]).to be_nil
        expect(children(yield_node3, :arguments).size).to eq(1)

        expect(argument_node5[:kind]).to eq(:argument)
        expect(argument_node5[:line]).to eql(18)
        expect(argument_node5[:fields].compact).to be_empty
        expect(populated_blocks(argument_node5).keys).to contain_exactly(:value)
        expect(argument_node5[:blocks][:value][:reachable]).to be_nil
        expect(children(argument_node5, :value).size).to eq(1)

        expect(local_variable_read_node6[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node6[:line]).to eql(18)
        expect(local_variable_read_node6[:fields].compact.size).to eq(2)
        expect(local_variable_read_node6[:fields].fetch(:variable)).to eql(self_definition4.fetch(:id))
        expect(local_variable_read_node6[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(local_variable_read_node6)).to be_empty

        expect(write_a[:kind]).to eq(:write)
        expect(write_a[:line]).to eql(20)
        expect(write_a[:fields].compact).to be_empty
        expect(populated_blocks(write_a).keys).to contain_exactly(:target, :value)
        expect(write_a[:blocks][:target][:reachable]).to be_nil
        expect(children(write_a, :target).size).to eq(1)

        expect(local_variable_target_node3[:kind]).to eq(:local_variable_target)
        expect(local_variable_target_node3[:line]).to eql(20)
        expect(local_variable_target_node3[:fields].compact.size).to eq(1)
        expect(local_variable_target_node3[:fields].fetch(:variable)).to eql(a_definition.fetch(:id))
        expect(populated_blocks(local_variable_target_node3)).to be_empty
        expect(children(write_a, :value).size).to eq(1)

        expect(times_call[:kind]).to eq(:call)
        expect(times_call[:line]).to eql(20)
        expect(times_call[:fields].compact.size).to eq(6)
        expect(times_call[:fields].fetch(:name)).to eq(:times)
        expect(times_call[:fields].fetch(:safe_navigation)).to be(false)
        expect(times_call[:fields].fetch(:forwarding)).to be(false)
        expect(times_call[:fields].fetch(:attribute_write)).to be(false)
        expect(times_call[:fields].fetch(:callee)).to eql(times_method.fetch(:id))
        expect(times_call[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(times_call).keys).to contain_exactly(:receiver, :block)
        expect(times_call[:blocks][:receiver][:reachable]).to be_nil
        expect(children(times_call, :receiver).size).to eq(1)

        expect(integer_node3[:kind]).to eq(:integer)
        expect(integer_node3[:line]).to eql(20)
        expect(integer_node3[:fields].compact.size).to eq(1)
        expect(integer_node3[:fields].fetch(:value)).to eql(3)
        expect(populated_blocks(integer_node3)).to be_empty
        expect(children(times_call, :block).size).to eq(1)

        expect(block_node[:kind]).to eq(:block)
        expect(block_node[:line]).to eql(20)
        expect(block_node[:fields].compact.size).to eq(2)
        expect(block_node[:fields].fetch(:trailing_comma)).to be(false)
        expect(block_node[:fields].fetch(:return_variable)).to eql(return_value11.fetch(:id))
        expect(populated_blocks(block_node).keys).to contain_exactly(:positional_parameters, :body)
        expect(block_node[:blocks][:positional_parameters][:reachable]).to be_nil
        expect(children(block_node, :positional_parameters).size).to eq(1)

        expect(parameter_node8[:kind]).to eq(:parameter)
        expect(parameter_node8[:line]).to eql(20)
        expect(parameter_node8[:fields].compact.size).to eq(1)
        expect(parameter_node8[:fields].fetch(:variable)).to eql(i_definition2.fetch(:id))
        expect(populated_blocks(parameter_node8)).to be_empty
        expect(children(block_node, :body).size).to eq(1)

        expect(block_scope[:kind]).to eq(:scope)
        expect(block_scope[:line]).to eql(20)
        expect(block_scope[:fields].compact).to be_empty
        expect(populated_blocks(block_scope).keys).to contain_exactly(:variables, :body)
        expect(block_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(block_scope, :variables).size).to eq(2)

        expect(i_definition2[:kind]).to eq(:variable_definition)
        expect(i_definition2[:line]).to be_nil
        expect(i_definition2[:fields].compact.size).to eq(2)
        expect(i_definition2[:fields].fetch(:name)).to eq(:i)
        expect(i_definition2[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(i_definition2)).to be_empty

        expect(return_value11[:kind]).to eq(:variable_definition)
        expect(return_value11[:line]).to be_nil
        expect(return_value11[:fields].compact.size).to eq(1)
        expect(return_value11[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(return_value11)).to be_empty
        expect(children(block_scope, :body).size).to eq(1)

        expect(operator_call3[:kind]).to eq(:call)
        expect(operator_call3[:line]).to eql(20)
        expect(operator_call3[:fields].compact.size).to eq(6)
        expect(operator_call3[:fields].fetch(:name)).to eq(:*)
        expect(operator_call3[:fields].fetch(:safe_navigation)).to be(false)
        expect(operator_call3[:fields].fetch(:forwarding)).to be(false)
        expect(operator_call3[:fields].fetch(:attribute_write)).to be(false)
        expect(operator_call3[:fields].fetch(:callee)).to eql(operator_method3.fetch(:id))
        expect(operator_call3[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(operator_call3).keys).to contain_exactly(:receiver, :arguments)
        expect(operator_call3[:blocks][:receiver][:reachable]).to be_nil
        expect(children(operator_call3, :receiver).size).to eq(1)

        expect(local_variable_read_node7[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node7[:line]).to eql(20)
        expect(local_variable_read_node7[:fields].compact.size).to eq(2)
        expect(local_variable_read_node7[:fields].fetch(:variable)).to eql(i_definition2.fetch(:id))
        expect(local_variable_read_node7[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(local_variable_read_node7)).to be_empty
        expect(operator_call3[:blocks][:arguments][:reachable]).to be_nil
        expect(children(operator_call3, :arguments).size).to eq(1)

        expect(argument_node6[:kind]).to eq(:argument)
        expect(argument_node6[:line]).to eql(20)
        expect(argument_node6[:fields].compact.size).to eq(1)
        expect(argument_node6[:fields].fetch(:parameter)).to eql(other_definition3.fetch(:id))
        expect(populated_blocks(argument_node6).keys).to contain_exactly(:value)
        expect(argument_node6[:blocks][:value][:reachable]).to be_nil
        expect(children(argument_node6, :value).size).to eq(1)

        expect(integer_node4[:kind]).to eq(:integer)
        expect(integer_node4[:line]).to eql(20)
        expect(integer_node4[:fields].compact.size).to eq(1)
        expect(integer_node4[:fields].fetch(:value)).to eql(2)
        expect(populated_blocks(integer_node4)).to be_empty

        expect(write_b[:kind]).to eq(:write)
        expect(write_b[:line]).to eql(21)
        expect(write_b[:fields].compact).to be_empty
        expect(populated_blocks(write_b).keys).to contain_exactly(:target, :value)
        expect(write_b[:blocks][:target][:reachable]).to be_nil
        expect(children(write_b, :target).size).to eq(1)

        expect(local_variable_target_node4[:kind]).to eq(:local_variable_target)
        expect(local_variable_target_node4[:line]).to eql(21)
        expect(local_variable_target_node4[:fields].compact.size).to eq(1)
        expect(local_variable_target_node4[:fields].fetch(:variable)).to eql(b_definition.fetch(:id))
        expect(populated_blocks(local_variable_target_node4)).to be_empty
        expect(children(write_b, :value).size).to eq(1)

        expect(apply_call[:kind]).to eq(:call)
        expect(apply_call[:line]).to eql(21)
        expect(apply_call[:fields].compact.size).to eq(6)
        expect(apply_call[:fields].fetch(:name)).to eq(:apply)
        expect(apply_call[:fields].fetch(:safe_navigation)).to be(false)
        expect(apply_call[:fields].fetch(:forwarding)).to be(false)
        expect(apply_call[:fields].fetch(:attribute_write)).to be(false)
        expect(apply_call[:fields].fetch(:callee)).to eql(apply_method.fetch(:id))
        expect(apply_call[:fields].fetch(:type)).to eq(:Float)
        expect(populated_blocks(apply_call).keys).to contain_exactly(:receiver, :block)
        expect(apply_call[:blocks][:receiver][:reachable]).to be_nil
        expect(children(apply_call, :receiver).size).to eq(1)

        expect(integer_node5[:kind]).to eq(:integer)
        expect(integer_node5[:line]).to eql(21)
        expect(integer_node5[:fields].compact.size).to eq(1)
        expect(integer_node5[:fields].fetch(:value)).to eql(2)
        expect(populated_blocks(integer_node5)).to be_empty
        expect(children(apply_call, :block).size).to eq(1)

        expect(block_node2[:kind]).to eq(:block)
        expect(block_node2[:line]).to eql(21)
        expect(block_node2[:fields].compact.size).to eq(2)
        expect(block_node2[:fields].fetch(:trailing_comma)).to be(false)
        expect(block_node2[:fields].fetch(:return_variable)).to eql(return_value12.fetch(:id))
        expect(populated_blocks(block_node2).keys).to contain_exactly(:positional_parameters, :body)
        expect(block_node2[:blocks][:positional_parameters][:reachable]).to be_nil
        expect(children(block_node2, :positional_parameters).size).to eq(1)

        expect(parameter_node9[:kind]).to eq(:parameter)
        expect(parameter_node9[:line]).to eql(21)
        expect(parameter_node9[:fields].compact.size).to eq(1)
        expect(parameter_node9[:fields].fetch(:variable)).to eql(x_definition.fetch(:id))
        expect(populated_blocks(parameter_node9)).to be_empty
        expect(children(block_node2, :body).size).to eq(1)

        expect(block_node2_scope[:kind]).to eq(:scope)
        expect(block_node2_scope[:line]).to eql(21)
        expect(block_node2_scope[:fields].compact).to be_empty
        expect(populated_blocks(block_node2_scope).keys).to contain_exactly(:variables, :body)
        expect(block_node2_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(block_node2_scope, :variables).size).to eq(2)

        expect(x_definition[:kind]).to eq(:variable_definition)
        expect(x_definition[:line]).to be_nil
        expect(x_definition[:fields].compact.size).to eq(2)
        expect(x_definition[:fields].fetch(:name)).to eq(:x)
        expect(x_definition[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(x_definition)).to be_empty

        expect(return_value12[:kind]).to eq(:variable_definition)
        expect(return_value12[:line]).to be_nil
        expect(return_value12[:fields].compact.size).to eq(1)
        expect(return_value12[:fields].fetch(:type)).to eq(:Float)
        expect(populated_blocks(return_value12)).to be_empty
        expect(children(block_node2_scope, :body).size).to eq(1)

        expect(operator_call4[:kind]).to eq(:call)
        expect(operator_call4[:line]).to eql(21)
        expect(operator_call4[:fields].compact.size).to eq(6)
        expect(operator_call4[:fields].fetch(:name)).to eq(:*)
        expect(operator_call4[:fields].fetch(:safe_navigation)).to be(false)
        expect(operator_call4[:fields].fetch(:forwarding)).to be(false)
        expect(operator_call4[:fields].fetch(:attribute_write)).to be(false)
        expect(operator_call4[:fields].fetch(:callee)).to eql(operator_method4.fetch(:id))
        expect(operator_call4[:fields].fetch(:type)).to eq(:Float)
        expect(populated_blocks(operator_call4).keys).to contain_exactly(:receiver, :arguments)
        expect(operator_call4[:blocks][:receiver][:reachable]).to be_nil
        expect(children(operator_call4, :receiver).size).to eq(1)

        expect(local_variable_read_node8[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node8[:line]).to eql(21)
        expect(local_variable_read_node8[:fields].compact.size).to eq(2)
        expect(local_variable_read_node8[:fields].fetch(:variable)).to eql(x_definition.fetch(:id))
        expect(local_variable_read_node8[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(local_variable_read_node8)).to be_empty
        expect(operator_call4[:blocks][:arguments][:reachable]).to be_nil
        expect(children(operator_call4, :arguments).size).to eq(1)

        expect(argument_node7[:kind]).to eq(:argument)
        expect(argument_node7[:line]).to eql(21)
        expect(argument_node7[:fields].compact.size).to eq(1)
        expect(argument_node7[:fields].fetch(:parameter)).to eql(other_definition4.fetch(:id))
        expect(populated_blocks(argument_node7).keys).to contain_exactly(:value)
        expect(argument_node7[:blocks][:value][:reachable]).to be_nil
        expect(children(argument_node7, :value).size).to eq(1)

        expect(float_node[:kind]).to eq(:float)
        expect(float_node[:line]).to eql(21)
        expect(float_node[:fields].compact.size).to eq(1)
        expect(float_node[:fields].fetch(:value)).to eq("1.5")
        expect(populated_blocks(float_node)).to be_empty

        expect(write_c[:kind]).to eq(:write)
        expect(write_c[:line]).to eql(22)
        expect(write_c[:fields].compact).to be_empty
        expect(populated_blocks(write_c).keys).to contain_exactly(:target, :value)
        expect(write_c[:blocks][:target][:reachable]).to be_nil
        expect(children(write_c, :target).size).to eq(1)

        expect(local_variable_target_node5[:kind]).to eq(:local_variable_target)
        expect(local_variable_target_node5[:line]).to eql(22)
        expect(local_variable_target_node5[:fields].compact.size).to eq(1)
        expect(local_variable_target_node5[:fields].fetch(:variable)).to eql(c_definition.fetch(:id))
        expect(populated_blocks(local_variable_target_node5)).to be_empty
        expect(children(write_c, :value).size).to eq(1)

        expect(apply_call2[:kind]).to eq(:call)
        expect(apply_call2[:line]).to eql(22)
        expect(apply_call2[:fields].compact.size).to eq(6)
        expect(apply_call2[:fields].fetch(:name)).to eq(:apply)
        expect(apply_call2[:fields].fetch(:safe_navigation)).to be(false)
        expect(apply_call2[:fields].fetch(:forwarding)).to be(false)
        expect(apply_call2[:fields].fetch(:attribute_write)).to be(false)
        expect(apply_call2[:fields].fetch(:callee)).to eql(apply_method2.fetch(:id))
        expect(apply_call2[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(apply_call2).keys).to contain_exactly(:receiver, :block)
        expect(apply_call2[:blocks][:receiver][:reachable]).to be_nil
        expect(children(apply_call2, :receiver).size).to eq(1)

        expect(integer_node6[:kind]).to eq(:integer)
        expect(integer_node6[:line]).to eql(22)
        expect(integer_node6[:fields].compact.size).to eq(1)
        expect(integer_node6[:fields].fetch(:value)).to eql(4)
        expect(populated_blocks(integer_node6)).to be_empty
        expect(children(apply_call2, :block).size).to eq(1)

        expect(block_node3[:kind]).to eq(:block)
        expect(block_node3[:line]).to eql(22)
        expect(block_node3[:fields].compact.size).to eq(2)
        expect(block_node3[:fields].fetch(:trailing_comma)).to be(false)
        expect(block_node3[:fields].fetch(:return_variable)).to eql(return_value13.fetch(:id))
        expect(populated_blocks(block_node3).keys).to contain_exactly(:positional_parameters, :body)
        expect(block_node3[:blocks][:positional_parameters][:reachable]).to be_nil
        expect(children(block_node3, :positional_parameters).size).to eq(1)

        expect(parameter_node10[:kind]).to eq(:parameter)
        expect(parameter_node10[:line]).to eql(22)
        expect(parameter_node10[:fields].compact.size).to eq(1)
        expect(parameter_node10[:fields].fetch(:variable)).to eql(x_definition2.fetch(:id))
        expect(populated_blocks(parameter_node10)).to be_empty
        expect(children(block_node3, :body).size).to eq(1)

        expect(block_node3_scope[:kind]).to eq(:scope)
        expect(block_node3_scope[:line]).to eql(22)
        expect(block_node3_scope[:fields].compact).to be_empty
        expect(populated_blocks(block_node3_scope).keys).to contain_exactly(:variables, :body)
        expect(block_node3_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(block_node3_scope, :variables).size).to eq(2)

        expect(x_definition2[:kind]).to eq(:variable_definition)
        expect(x_definition2[:line]).to be_nil
        expect(x_definition2[:fields].compact.size).to eq(2)
        expect(x_definition2[:fields].fetch(:name)).to eq(:x)
        expect(x_definition2[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(x_definition2)).to be_empty

        expect(return_value13[:kind]).to eq(:variable_definition)
        expect(return_value13[:line]).to be_nil
        expect(return_value13[:fields].compact.size).to eq(1)
        expect(return_value13[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(return_value13)).to be_empty
        expect(children(block_node3_scope, :body).size).to eq(1)

        expect(operator_call5[:kind]).to eq(:call)
        expect(operator_call5[:line]).to eql(22)
        expect(operator_call5[:fields].compact.size).to eq(6)
        expect(operator_call5[:fields].fetch(:name)).to eq(:+)
        expect(operator_call5[:fields].fetch(:safe_navigation)).to be(false)
        expect(operator_call5[:fields].fetch(:forwarding)).to be(false)
        expect(operator_call5[:fields].fetch(:attribute_write)).to be(false)
        expect(operator_call5[:fields].fetch(:callee)).to eql(operator_method2.fetch(:id))
        expect(operator_call5[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(operator_call5).keys).to contain_exactly(:receiver, :arguments)
        expect(operator_call5[:blocks][:receiver][:reachable]).to be_nil
        expect(children(operator_call5, :receiver).size).to eq(1)

        expect(local_variable_read_node9[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node9[:line]).to eql(22)
        expect(local_variable_read_node9[:fields].compact.size).to eq(2)
        expect(local_variable_read_node9[:fields].fetch(:variable)).to eql(x_definition2.fetch(:id))
        expect(local_variable_read_node9[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(local_variable_read_node9)).to be_empty
        expect(operator_call5[:blocks][:arguments][:reachable]).to be_nil
        expect(children(operator_call5, :arguments).size).to eq(1)

        expect(argument_node8[:kind]).to eq(:argument)
        expect(argument_node8[:line]).to eql(22)
        expect(argument_node8[:fields].compact.size).to eq(1)
        expect(argument_node8[:fields].fetch(:parameter)).to eql(other_definition2.fetch(:id))
        expect(populated_blocks(argument_node8).keys).to contain_exactly(:value)
        expect(argument_node8[:blocks][:value][:reachable]).to be_nil
        expect(children(argument_node8, :value).size).to eq(1)

        expect(integer_node7[:kind]).to eq(:integer)
        expect(integer_node7[:line]).to eql(22)
        expect(integer_node7[:fields].compact.size).to eq(1)
        expect(integer_node7[:fields].fetch(:value)).to eql(1)
        expect(populated_blocks(integer_node7)).to be_empty
      end
    end

    context "with a yield to blocks of which one returns an integer and one returns nil" do
      let(:source) { <<~RUBY }
        #{prelude}def each2(&b)
          x = yield
        end
        def w(x)
          k = x
          each2 { k = x; k }
        end
        w(1)
        w(nil)
      RUBY

      let(:yield_node) { nodes_of_kind(tree, :yield).fetch(0) }
      let(:blocks) { nodes_of_kind(tree, :block) }

      it { expect(yield_node[:fields].fetch(:callees)).to match_array(blocks.map { it.fetch(:id) }) }
      it { expect(yield_node[:fields].fetch(:type)).to eq(:Int32?) }
    end

    context "with a method that forwards blocks returning different types with ..." do
      let(:source) { <<~RUBY }
        #{prelude}def go(n) = yield(n)
        def forward(...) = go(...)
        x = forward(1) { |a| a }
        y = forward(1) { |a| 2.5 }
      RUBY

      let(:blocks) { nodes_of_kind(tree, :block) }
      let(:block_parameters) { blocks.map { nodes_of_kind(it, :local_variable_read) }.fetch(0) }

      it { expect(variable_definitions.map { it[:fields].fetch(:type) }).to eq(%i[Object Int32 Float]) }
      it { expect(block_parameters.map { it[:fields].fetch(:type) }).to eq(%i[Int32]) }
    end

    context "with yields to blocks that take a block parameter" do
      let(:source) { <<~RUBY }
        #{prelude}def m = yield(1)
        m { |x, &b| b }
        m(&->(x, &b) { b })
      RUBY

      let(:reads) { nodes_of_kind(tree, :local_variable_read) }

      it { expect(reads.map { it[:fields].fetch(:type) }).to eq(%i[nil nil]) }
    end

    context "with a method that yields without a block" do
      let(:source) { <<~RUBY }
        #{prelude}def z = yield
        def call_z = z
        r = call_z
      RUBY

      let(:z_method) { statements.fetch(2) }
      let(:z_method_scope) { children(z_method, :body).fetch(0) }
      let(:return_value) { children(z_method_scope, :variables).fetch(1) }
      let(:return_value2) { children(z_method_scope, :variables).fetch(2) }
      let(:call_z_method) { statements.fetch(3) }
      let(:call_z_method_scope) { children(call_z_method, :body).fetch(0) }
      let(:return_value3) { children(call_z_method_scope, :variables).fetch(1) }
      let(:r_definition) { variable_definitions.fetch(1) }
      let(:write_r) { statements.fetch(4) }
      let(:parameter_node) { children(z_method, :block_parameter).fetch(0) }
      let(:variable_definition_node) { children(z_method_scope, :variables).fetch(0) }
      let(:yield_node) { children(z_method_scope, :body).fetch(0) }
      let(:variable_definition_node2) { children(call_z_method_scope, :variables).fetch(0) }
      let(:call_node) { children(call_z_method_scope, :body).fetch(0) }
      let(:local_variable_target_node) { children(write_r, :target).fetch(0) }
      let(:call_node2) { children(write_r, :value).fetch(0) }

      it do # rubocop:disable Metrics/BlockLength
        expect(variable_definitions.size).to eq(2)

        expect(self_definition[:kind]).to eq(:variable_definition)
        expect(self_definition[:line]).to be_nil
        expect(self_definition[:fields].compact.size).to eq(2)
        expect(self_definition[:fields].fetch(:name)).to eq(:self)
        expect(self_definition[:fields].fetch(:type)).to eq(:Object)
        expect(populated_blocks(self_definition)).to be_empty

        expect(r_definition[:kind]).to eq(:variable_definition)
        expect(r_definition[:line]).to be_nil
        expect(r_definition[:fields].compact.size).to eq(2)
        expect(r_definition[:fields].fetch(:name)).to eq(:r)
        expect(r_definition[:fields].fetch(:type)).to eq(:nil)
        expect(populated_blocks(r_definition)).to be_empty
        expect(statements.drop(2).size).to eq(3)

        expect(z_method[:kind]).to eq(:method_definition)
        expect(z_method[:line]).to eql(5)
        expect(z_method[:fields].compact.size).to eq(4)
        expect(z_method[:fields].fetch(:name)).to eq(:z)
        expect(z_method[:fields].fetch(:kind)).to eq(:def)
        expect(z_method[:fields].fetch(:forwarding)).to be(false)
        expect(z_method[:fields].fetch(:return_variable)).to eql(return_value.fetch(:id))
        expect(populated_blocks(z_method).keys).to contain_exactly(:block_parameter, :body)
        expect(z_method[:blocks][:block_parameter][:reachable]).to be_nil
        expect(children(z_method, :block_parameter).size).to eq(1)

        expect(parameter_node[:kind]).to eq(:parameter)
        expect(parameter_node[:line]).to be_nil
        expect(parameter_node[:fields].compact.size).to eq(1)
        expect(parameter_node[:fields].fetch(:variable)).to eql(return_value2.fetch(:id))
        expect(populated_blocks(parameter_node)).to be_empty
        expect(z_method[:blocks][:body][:reachable]).to be_nil
        expect(children(z_method, :body).size).to eq(1)

        expect(z_method_scope[:kind]).to eq(:scope)
        expect(z_method_scope[:line]).to eql(5)
        expect(z_method_scope[:fields].compact).to be_empty
        expect(populated_blocks(z_method_scope).keys).to contain_exactly(:variables, :body)
        expect(z_method_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(z_method_scope, :variables).size).to eq(3)

        expect(variable_definition_node[:kind]).to eq(:variable_definition)
        expect(variable_definition_node[:line]).to be_nil
        expect(variable_definition_node[:fields].compact.size).to eq(2)
        expect(variable_definition_node[:fields].fetch(:name)).to eq(:self)
        expect(variable_definition_node[:fields].fetch(:type)).to eq(:Object)
        expect(populated_blocks(variable_definition_node)).to be_empty

        expect(return_value[:kind]).to eq(:variable_definition)
        expect(return_value[:line]).to be_nil
        expect(return_value[:fields].compact.size).to eq(1)
        expect(return_value[:fields].fetch(:type)).to eq(:never)
        expect(populated_blocks(return_value)).to be_empty

        expect(return_value2[:kind]).to eq(:variable_definition)
        expect(return_value2[:line]).to be_nil
        expect(return_value2[:fields].compact.size).to eq(1)
        expect(return_value2[:fields].fetch(:type)).to eq(:nil)
        expect(populated_blocks(return_value2)).to be_empty
        expect(z_method_scope[:blocks][:body][:reachable]).to be_nil
        expect(children(z_method_scope, :body).size).to eq(1)

        expect(yield_node[:kind]).to eq(:yield)
        expect(yield_node[:line]).to eql(5)
        expect(yield_node[:fields].compact.size).to eq(3)
        expect(yield_node[:fields].fetch(:block_parameter)).to eql(return_value2.fetch(:id))
        expect(yield_node[:fields].fetch(:callees)).to be_empty
        expect(yield_node[:fields].fetch(:type)).to eq(:never)
        expect(populated_blocks(yield_node)).to be_empty

        expect(call_z_method[:kind]).to eq(:method_definition)
        expect(call_z_method[:line]).to eql(6)
        expect(call_z_method[:fields].compact.size).to eq(4)
        expect(call_z_method[:fields].fetch(:name)).to eq(:call_z)
        expect(call_z_method[:fields].fetch(:kind)).to eq(:def)
        expect(call_z_method[:fields].fetch(:forwarding)).to be(false)
        expect(call_z_method[:fields].fetch(:return_variable)).to eql(return_value3.fetch(:id))
        expect(populated_blocks(call_z_method).keys).to contain_exactly(:body)
        expect(call_z_method[:blocks][:body][:reachable]).to be_nil
        expect(children(call_z_method, :body).size).to eq(1)

        expect(call_z_method_scope[:kind]).to eq(:scope)
        expect(call_z_method_scope[:line]).to eql(6)
        expect(call_z_method_scope[:fields].compact).to be_empty
        expect(populated_blocks(call_z_method_scope).keys).to contain_exactly(:variables, :body)
        expect(call_z_method_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(call_z_method_scope, :variables).size).to eq(2)

        expect(variable_definition_node2[:kind]).to eq(:variable_definition)
        expect(variable_definition_node2[:line]).to be_nil
        expect(variable_definition_node2[:fields].compact.size).to eq(2)
        expect(variable_definition_node2[:fields].fetch(:name)).to eq(:self)
        expect(variable_definition_node2[:fields].fetch(:type)).to eq(:Object)
        expect(populated_blocks(variable_definition_node2)).to be_empty

        expect(return_value3[:kind]).to eq(:variable_definition)
        expect(return_value3[:line]).to be_nil
        expect(return_value3[:fields].compact.size).to eq(1)
        expect(return_value3[:fields].fetch(:type)).to eq(:never)
        expect(populated_blocks(return_value3)).to be_empty
        expect(call_z_method_scope[:blocks][:body][:reachable]).to be_nil
        expect(children(call_z_method_scope, :body).size).to eq(1)

        expect(call_node[:kind]).to eq(:call)
        expect(call_node[:line]).to eql(6)
        expect(call_node[:fields].compact.size).to eq(6)
        expect(call_node[:fields].fetch(:name)).to eq(:z)
        expect(call_node[:fields].fetch(:safe_navigation)).to be(false)
        expect(call_node[:fields].fetch(:forwarding)).to be(false)
        expect(call_node[:fields].fetch(:attribute_write)).to be(false)
        expect(call_node[:fields].fetch(:callee)).to eql(z_method.fetch(:id))
        expect(call_node[:fields].fetch(:type)).to eq(:never)
        expect(populated_blocks(call_node)).to be_empty

        expect(write_r[:kind]).to eq(:write)
        expect(write_r[:line]).to eql(7)
        expect(write_r[:fields].compact).to be_empty
        expect(populated_blocks(write_r).keys).to contain_exactly(:target, :value)
        expect(write_r[:blocks][:target][:reachable]).to be_nil
        expect(children(write_r, :target).size).to eq(1)

        expect(local_variable_target_node[:kind]).to eq(:local_variable_target)
        expect(local_variable_target_node[:line]).to eql(7)
        expect(local_variable_target_node[:fields].compact.size).to eq(1)
        expect(local_variable_target_node[:fields].fetch(:variable)).to eql(r_definition.fetch(:id))
        expect(populated_blocks(local_variable_target_node)).to be_empty
        expect(write_r[:blocks][:value][:reachable]).to be_nil
        expect(children(write_r, :value).size).to eq(1)

        expect(call_node2[:kind]).to eq(:call)
        expect(call_node2[:line]).to eql(7)
        expect(call_node2[:fields].compact.size).to eq(6)
        expect(call_node2[:fields].fetch(:name)).to eq(:call_z)
        expect(call_node2[:fields].fetch(:safe_navigation)).to be(false)
        expect(call_node2[:fields].fetch(:forwarding)).to be(false)
        expect(call_node2[:fields].fetch(:attribute_write)).to be(false)
        expect(call_node2[:fields].fetch(:callee)).to eql(call_z_method.fetch(:id))
        expect(call_node2[:fields].fetch(:type)).to eq(:never)
        expect(populated_blocks(call_node2)).to be_empty
      end
    end

    context "with blocks that take fewer and more parameters than the yields pass" do
      let(:source) { <<~RUBY }
        #{prelude}def m = (yield(1, 2); yield(3))
        r = m { |a, b, c = 2.5| b }
        s = m { |a| a }
      RUBY

      let(:m_method) { statements.fetch(2) }
      let(:m_method_scope) { children(m_method, :body).fetch(0) }
      let(:return_value) { children(m_method_scope, :variables).fetch(1) }
      let(:return_value2) { children(m_method_scope, :variables).fetch(2) }
      let(:write_r) { statements.fetch(4) }
      let(:m_call) { children(write_r, :value).fetch(0) }
      let(:block_node) { children(m_call, :block).fetch(0) }
      let(:m_method2) { statements.fetch(3) }
      let(:m_method2_scope) { children(m_method2, :body).fetch(0) }
      let(:return_value3) { children(m_method2_scope, :variables).fetch(1) }
      let(:return_value4) { children(m_method2_scope, :variables).fetch(2) }
      let(:write_s) { statements.fetch(5) }
      let(:m_call2) { children(write_s, :value).fetch(0) }
      let(:block_node2) { children(m_call2, :block).fetch(0) }
      let(:r_definition) { variable_definitions.fetch(1) }
      let(:block_scope) { children(block_node, :body).fetch(0) }
      let(:return_value5) { children(block_scope, :variables).fetch(3) }
      let(:a_definition) { children(block_scope, :variables).fetch(0) }
      let(:b_definition) { children(block_scope, :variables).fetch(1) }
      let(:c_definition) { children(block_scope, :variables).fetch(2) }
      let(:s_definition) { variable_definitions.fetch(2) }
      let(:block_node2_scope) { children(block_node2, :body).fetch(0) }
      let(:return_value6) { children(block_node2_scope, :variables).fetch(1) }
      let(:a_definition2) { children(block_node2_scope, :variables).fetch(0) }
      let(:yield_node) { children(m_method_scope, :body).fetch(0) }
      let(:yield_node2) { children(m_method_scope, :body).fetch(1) }
      let(:yield_node3) { children(m_method2_scope, :body).fetch(0) }
      let(:yield_node4) { children(m_method2_scope, :body).fetch(1) }
      let(:parameter_node) { children(m_method, :block_parameter).fetch(0) }
      let(:variable_definition_node) { children(m_method_scope, :variables).fetch(0) }
      let(:argument_node) { children(yield_node, :arguments).fetch(0) }
      let(:integer_node) { children(argument_node, :value).fetch(0) }
      let(:argument_node2) { children(yield_node, :arguments).fetch(1) }
      let(:integer_node2) { children(argument_node2, :value).fetch(0) }
      let(:argument_node3) { children(yield_node2, :arguments).fetch(0) }
      let(:integer_node3) { children(argument_node3, :value).fetch(0) }
      let(:parameter_node2) { children(m_method2, :block_parameter).fetch(0) }
      let(:variable_definition_node2) { children(m_method2_scope, :variables).fetch(0) }
      let(:argument_node4) { children(yield_node3, :arguments).fetch(0) }
      let(:integer_node4) { children(argument_node4, :value).fetch(0) }
      let(:argument_node5) { children(yield_node3, :arguments).fetch(1) }
      let(:integer_node5) { children(argument_node5, :value).fetch(0) }
      let(:argument_node6) { children(yield_node4, :arguments).fetch(0) }
      let(:integer_node6) { children(argument_node6, :value).fetch(0) }
      let(:local_variable_target_node) { children(write_r, :target).fetch(0) }
      let(:parameter_node3) { children(block_node, :positional_parameters).fetch(0) }
      let(:parameter_node4) { children(block_node, :positional_parameters).fetch(1) }
      let(:parameter_node5) { children(block_node, :positional_parameters).fetch(2) }
      let(:float_node) { children(parameter_node5, :value).fetch(0) }
      let(:local_variable_read_node) { children(block_scope, :body).fetch(0) }
      let(:local_variable_target_node2) { children(write_s, :target).fetch(0) }
      let(:parameter_node6) { children(block_node2, :positional_parameters).fetch(0) }
      let(:local_variable_read_node2) { children(block_node2_scope, :body).fetch(0) }

      it do # rubocop:disable Metrics/BlockLength
        expect(variable_definitions.size).to eq(3)

        expect(self_definition[:kind]).to eq(:variable_definition)
        expect(self_definition[:line]).to be_nil
        expect(self_definition[:fields].compact.size).to eq(2)
        expect(self_definition[:fields].fetch(:name)).to eq(:self)
        expect(self_definition[:fields].fetch(:type)).to eq(:Object)
        expect(populated_blocks(self_definition)).to be_empty

        expect(r_definition[:kind]).to eq(:variable_definition)
        expect(r_definition[:line]).to be_nil
        expect(r_definition[:fields].compact.size).to eq(2)
        expect(r_definition[:fields].fetch(:name)).to eq(:r)
        expect(r_definition[:fields].fetch(:type)).to eq(:Int32?)
        expect(populated_blocks(r_definition)).to be_empty

        expect(s_definition[:kind]).to eq(:variable_definition)
        expect(s_definition[:line]).to be_nil
        expect(s_definition[:fields].compact.size).to eq(2)
        expect(s_definition[:fields].fetch(:name)).to eq(:s)
        expect(s_definition[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(s_definition)).to be_empty
        expect(statements.drop(2).size).to eq(4)

        expect(m_method[:kind]).to eq(:method_definition)
        expect(m_method[:line]).to eql(5)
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
        expect(m_method_scope[:line]).to eql(5)
        expect(m_method_scope[:fields].compact).to be_empty
        expect(populated_blocks(m_method_scope).keys).to contain_exactly(:variables, :body)
        expect(m_method_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(m_method_scope, :variables).size).to eq(3)

        expect(variable_definition_node[:kind]).to eq(:variable_definition)
        expect(variable_definition_node[:line]).to be_nil
        expect(variable_definition_node[:fields].compact.size).to eq(2)
        expect(variable_definition_node[:fields].fetch(:name)).to eq(:self)
        expect(variable_definition_node[:fields].fetch(:type)).to eq(:Object)
        expect(populated_blocks(variable_definition_node)).to be_empty

        expect(return_value[:kind]).to eq(:variable_definition)
        expect(return_value[:line]).to be_nil
        expect(return_value[:fields].compact.size).to eq(1)
        expect(return_value[:fields].fetch(:type)).to eq(:Int32?)
        expect(populated_blocks(return_value)).to be_empty

        expect(return_value2[:kind]).to eq(:variable_definition)
        expect(return_value2[:line]).to be_nil
        expect(return_value2[:fields].compact.size).to eq(1)
        expect(return_value2[:fields].fetch(:type)).to eq(:"Proc[(Int32, Int32?, Float) -> Int32?]")
        expect(populated_blocks(return_value2)).to be_empty
        expect(children(m_method_scope, :body).size).to eq(2)

        expect(yield_node[:kind]).to eq(:yield)
        expect(yield_node[:line]).to eql(5)
        expect(yield_node[:fields].compact.size).to eq(3)
        expect(yield_node[:fields].fetch(:block_parameter)).to eql(return_value2.fetch(:id))
        expect(yield_node[:fields].fetch(:callees)).to match([eql(block_node.fetch(:id))])
        expect(yield_node[:fields].fetch(:type)).to eq(:Int32?)
        expect(populated_blocks(yield_node).keys).to contain_exactly(:arguments)
        expect(yield_node[:blocks][:arguments][:reachable]).to be_nil
        expect(children(yield_node, :arguments).size).to eq(2)

        expect(argument_node[:kind]).to eq(:argument)
        expect(argument_node[:line]).to eql(5)
        expect(argument_node[:fields].compact).to be_empty
        expect(populated_blocks(argument_node).keys).to contain_exactly(:value)
        expect(argument_node[:blocks][:value][:reachable]).to be_nil
        expect(children(argument_node, :value).size).to eq(1)

        expect(integer_node[:kind]).to eq(:integer)
        expect(integer_node[:line]).to eql(5)
        expect(integer_node[:fields].compact.size).to eq(1)
        expect(integer_node[:fields].fetch(:value)).to eql(1)
        expect(populated_blocks(integer_node)).to be_empty

        expect(argument_node2[:kind]).to eq(:argument)
        expect(argument_node2[:line]).to eql(5)
        expect(argument_node2[:fields].compact).to be_empty
        expect(populated_blocks(argument_node2).keys).to contain_exactly(:value)
        expect(argument_node2[:blocks][:value][:reachable]).to be_nil
        expect(children(argument_node2, :value).size).to eq(1)

        expect(integer_node2[:kind]).to eq(:integer)
        expect(integer_node2[:line]).to eql(5)
        expect(integer_node2[:fields].compact.size).to eq(1)
        expect(integer_node2[:fields].fetch(:value)).to eql(2)
        expect(populated_blocks(integer_node2)).to be_empty

        expect(yield_node2[:kind]).to eq(:yield)
        expect(yield_node2[:line]).to eql(5)
        expect(yield_node2[:fields].compact.size).to eq(3)
        expect(yield_node2[:fields].fetch(:block_parameter)).to eql(return_value2.fetch(:id))
        expect(yield_node2[:fields].fetch(:callees)).to match([eql(block_node.fetch(:id))])
        expect(yield_node2[:fields].fetch(:type)).to eq(:Int32?)
        expect(populated_blocks(yield_node2).keys).to contain_exactly(:arguments)
        expect(yield_node2[:blocks][:arguments][:reachable]).to be_nil
        expect(children(yield_node2, :arguments).size).to eq(1)

        expect(argument_node3[:kind]).to eq(:argument)
        expect(argument_node3[:line]).to eql(5)
        expect(argument_node3[:fields].compact).to be_empty
        expect(populated_blocks(argument_node3).keys).to contain_exactly(:value)
        expect(argument_node3[:blocks][:value][:reachable]).to be_nil
        expect(children(argument_node3, :value).size).to eq(1)

        expect(integer_node3[:kind]).to eq(:integer)
        expect(integer_node3[:line]).to eql(5)
        expect(integer_node3[:fields].compact.size).to eq(1)
        expect(integer_node3[:fields].fetch(:value)).to eql(3)
        expect(populated_blocks(integer_node3)).to be_empty

        expect(m_method2[:kind]).to eq(:method_definition)
        expect(m_method2[:line]).to eql(5)
        expect(m_method2[:fields].compact.size).to eq(4)
        expect(m_method2[:fields].fetch(:name)).to eq(:m)
        expect(m_method2[:fields].fetch(:kind)).to eq(:def)
        expect(m_method2[:fields].fetch(:forwarding)).to be(false)
        expect(m_method2[:fields].fetch(:return_variable)).to eql(return_value3.fetch(:id))
        expect(populated_blocks(m_method2).keys).to contain_exactly(:block_parameter, :body)
        expect(m_method2[:blocks][:block_parameter][:reachable]).to be_nil
        expect(children(m_method2, :block_parameter).size).to eq(1)

        expect(parameter_node2[:kind]).to eq(:parameter)
        expect(parameter_node2[:line]).to be_nil
        expect(parameter_node2[:fields].compact.size).to eq(1)
        expect(parameter_node2[:fields].fetch(:variable)).to eql(return_value4.fetch(:id))
        expect(populated_blocks(parameter_node2)).to be_empty
        expect(children(m_method2, :body).size).to eq(1)

        expect(m_method2_scope[:kind]).to eq(:scope)
        expect(m_method2_scope[:line]).to eql(5)
        expect(m_method2_scope[:fields].compact).to be_empty
        expect(populated_blocks(m_method2_scope).keys).to contain_exactly(:variables, :body)
        expect(m_method2_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(m_method2_scope, :variables).size).to eq(3)

        expect(variable_definition_node2[:kind]).to eq(:variable_definition)
        expect(variable_definition_node2[:line]).to be_nil
        expect(variable_definition_node2[:fields].compact.size).to eq(2)
        expect(variable_definition_node2[:fields].fetch(:name)).to eq(:self)
        expect(variable_definition_node2[:fields].fetch(:type)).to eq(:Object)
        expect(populated_blocks(variable_definition_node2)).to be_empty

        expect(return_value3[:kind]).to eq(:variable_definition)
        expect(return_value3[:line]).to be_nil
        expect(return_value3[:fields].compact.size).to eq(1)
        expect(return_value3[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(return_value3)).to be_empty

        expect(return_value4[:kind]).to eq(:variable_definition)
        expect(return_value4[:line]).to be_nil
        expect(return_value4[:fields].compact.size).to eq(1)
        expect(return_value4[:fields].fetch(:type)).to eq(:"Proc[(Int32) -> Int32]")
        expect(populated_blocks(return_value4)).to be_empty
        expect(children(m_method2_scope, :body).size).to eq(2)

        expect(yield_node3[:kind]).to eq(:yield)
        expect(yield_node3[:line]).to eql(5)
        expect(yield_node3[:fields].compact.size).to eq(3)
        expect(yield_node3[:fields].fetch(:block_parameter)).to eql(return_value4.fetch(:id))
        expect(yield_node3[:fields].fetch(:callees)).to match([eql(block_node2.fetch(:id))])
        expect(yield_node3[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(yield_node3).keys).to contain_exactly(:arguments)
        expect(yield_node3[:blocks][:arguments][:reachable]).to be_nil
        expect(children(yield_node3, :arguments).size).to eq(2)

        expect(argument_node4[:kind]).to eq(:argument)
        expect(argument_node4[:line]).to eql(5)
        expect(argument_node4[:fields].compact).to be_empty
        expect(populated_blocks(argument_node4).keys).to contain_exactly(:value)
        expect(argument_node4[:blocks][:value][:reachable]).to be_nil
        expect(children(argument_node4, :value).size).to eq(1)

        expect(integer_node4[:kind]).to eq(:integer)
        expect(integer_node4[:line]).to eql(5)
        expect(integer_node4[:fields].compact.size).to eq(1)
        expect(integer_node4[:fields].fetch(:value)).to eql(1)
        expect(populated_blocks(integer_node4)).to be_empty

        expect(argument_node5[:kind]).to eq(:argument)
        expect(argument_node5[:line]).to eql(5)
        expect(argument_node5[:fields].compact).to be_empty
        expect(populated_blocks(argument_node5).keys).to contain_exactly(:value)
        expect(argument_node5[:blocks][:value][:reachable]).to be_nil
        expect(children(argument_node5, :value).size).to eq(1)

        expect(integer_node5[:kind]).to eq(:integer)
        expect(integer_node5[:line]).to eql(5)
        expect(integer_node5[:fields].compact.size).to eq(1)
        expect(integer_node5[:fields].fetch(:value)).to eql(2)
        expect(populated_blocks(integer_node5)).to be_empty

        expect(yield_node4[:kind]).to eq(:yield)
        expect(yield_node4[:line]).to eql(5)
        expect(yield_node4[:fields].compact.size).to eq(3)
        expect(yield_node4[:fields].fetch(:block_parameter)).to eql(return_value4.fetch(:id))
        expect(yield_node4[:fields].fetch(:callees)).to match([eql(block_node2.fetch(:id))])
        expect(yield_node4[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(yield_node4).keys).to contain_exactly(:arguments)
        expect(yield_node4[:blocks][:arguments][:reachable]).to be_nil
        expect(children(yield_node4, :arguments).size).to eq(1)

        expect(argument_node6[:kind]).to eq(:argument)
        expect(argument_node6[:line]).to eql(5)
        expect(argument_node6[:fields].compact).to be_empty
        expect(populated_blocks(argument_node6).keys).to contain_exactly(:value)
        expect(argument_node6[:blocks][:value][:reachable]).to be_nil
        expect(children(argument_node6, :value).size).to eq(1)

        expect(integer_node6[:kind]).to eq(:integer)
        expect(integer_node6[:line]).to eql(5)
        expect(integer_node6[:fields].compact.size).to eq(1)
        expect(integer_node6[:fields].fetch(:value)).to eql(3)
        expect(populated_blocks(integer_node6)).to be_empty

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
        expect(children(write_r, :value).size).to eq(1)

        expect(m_call[:kind]).to eq(:call)
        expect(m_call[:line]).to eql(6)
        expect(m_call[:fields].compact.size).to eq(6)
        expect(m_call[:fields].fetch(:name)).to eq(:m)
        expect(m_call[:fields].fetch(:safe_navigation)).to be(false)
        expect(m_call[:fields].fetch(:forwarding)).to be(false)
        expect(m_call[:fields].fetch(:attribute_write)).to be(false)
        expect(m_call[:fields].fetch(:callee)).to eql(m_method.fetch(:id))
        expect(m_call[:fields].fetch(:type)).to eq(:Int32?)
        expect(populated_blocks(m_call).keys).to contain_exactly(:block)
        expect(children(m_call, :block).size).to eq(1)

        expect(block_node[:kind]).to eq(:block)
        expect(block_node[:line]).to eql(6)
        expect(block_node[:fields].compact.size).to eq(2)
        expect(block_node[:fields].fetch(:trailing_comma)).to be(false)
        expect(block_node[:fields].fetch(:return_variable)).to eql(return_value5.fetch(:id))
        expect(populated_blocks(block_node).keys).to contain_exactly(:positional_parameters, :body)
        expect(block_node[:blocks][:positional_parameters][:reachable]).to be_nil
        expect(children(block_node, :positional_parameters).size).to eq(3)

        expect(parameter_node3[:kind]).to eq(:parameter)
        expect(parameter_node3[:line]).to eql(6)
        expect(parameter_node3[:fields].compact.size).to eq(1)
        expect(parameter_node3[:fields].fetch(:variable)).to eql(a_definition.fetch(:id))
        expect(populated_blocks(parameter_node3)).to be_empty

        expect(parameter_node4[:kind]).to eq(:parameter)
        expect(parameter_node4[:line]).to eql(6)
        expect(parameter_node4[:fields].compact.size).to eq(1)
        expect(parameter_node4[:fields].fetch(:variable)).to eql(b_definition.fetch(:id))
        expect(populated_blocks(parameter_node4)).to be_empty

        expect(parameter_node5[:kind]).to eq(:parameter)
        expect(parameter_node5[:line]).to eql(6)
        expect(parameter_node5[:fields].compact.size).to eq(1)
        expect(parameter_node5[:fields].fetch(:variable)).to eql(c_definition.fetch(:id))
        expect(populated_blocks(parameter_node5).keys).to contain_exactly(:value)
        expect(parameter_node5[:blocks][:value][:reachable]).to be_nil
        expect(children(parameter_node5, :value).size).to eq(1)

        expect(float_node[:kind]).to eq(:float)
        expect(float_node[:line]).to eql(6)
        expect(float_node[:fields].compact.size).to eq(1)
        expect(float_node[:fields].fetch(:value)).to eq("2.5")
        expect(populated_blocks(float_node)).to be_empty
        expect(children(block_node, :body).size).to eq(1)

        expect(block_scope[:kind]).to eq(:scope)
        expect(block_scope[:line]).to eql(6)
        expect(block_scope[:fields].compact).to be_empty
        expect(populated_blocks(block_scope).keys).to contain_exactly(:variables, :body)
        expect(block_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(block_scope, :variables).size).to eq(4)

        expect(a_definition[:kind]).to eq(:variable_definition)
        expect(a_definition[:line]).to be_nil
        expect(a_definition[:fields].compact.size).to eq(2)
        expect(a_definition[:fields].fetch(:name)).to eq(:a)
        expect(a_definition[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(a_definition)).to be_empty

        expect(b_definition[:kind]).to eq(:variable_definition)
        expect(b_definition[:line]).to be_nil
        expect(b_definition[:fields].compact.size).to eq(2)
        expect(b_definition[:fields].fetch(:name)).to eq(:b)
        expect(b_definition[:fields].fetch(:type)).to eq(:Int32?)
        expect(populated_blocks(b_definition)).to be_empty

        expect(c_definition[:kind]).to eq(:variable_definition)
        expect(c_definition[:line]).to be_nil
        expect(c_definition[:fields].compact.size).to eq(2)
        expect(c_definition[:fields].fetch(:name)).to eq(:c)
        expect(c_definition[:fields].fetch(:type)).to eq(:Float)
        expect(populated_blocks(c_definition)).to be_empty

        expect(return_value5[:kind]).to eq(:variable_definition)
        expect(return_value5[:line]).to be_nil
        expect(return_value5[:fields].compact.size).to eq(1)
        expect(return_value5[:fields].fetch(:type)).to eq(:Int32?)
        expect(populated_blocks(return_value5)).to be_empty
        expect(block_scope[:blocks][:body][:reachable]).to be_nil
        expect(children(block_scope, :body).size).to eq(1)

        expect(local_variable_read_node[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node[:line]).to eql(6)
        expect(local_variable_read_node[:fields].compact.size).to eq(2)
        expect(local_variable_read_node[:fields].fetch(:variable)).to eql(b_definition.fetch(:id))
        expect(local_variable_read_node[:fields].fetch(:type)).to eq(:Int32?)
        expect(populated_blocks(local_variable_read_node)).to be_empty

        expect(write_s[:kind]).to eq(:write)
        expect(write_s[:line]).to eql(7)
        expect(write_s[:fields].compact).to be_empty
        expect(populated_blocks(write_s).keys).to contain_exactly(:target, :value)
        expect(write_s[:blocks][:target][:reachable]).to be_nil
        expect(children(write_s, :target).size).to eq(1)

        expect(local_variable_target_node2[:kind]).to eq(:local_variable_target)
        expect(local_variable_target_node2[:line]).to eql(7)
        expect(local_variable_target_node2[:fields].compact.size).to eq(1)
        expect(local_variable_target_node2[:fields].fetch(:variable)).to eql(s_definition.fetch(:id))
        expect(populated_blocks(local_variable_target_node2)).to be_empty
        expect(children(write_s, :value).size).to eq(1)

        expect(m_call2[:kind]).to eq(:call)
        expect(m_call2[:line]).to eql(7)
        expect(m_call2[:fields].compact.size).to eq(6)
        expect(m_call2[:fields].fetch(:name)).to eq(:m)
        expect(m_call2[:fields].fetch(:safe_navigation)).to be(false)
        expect(m_call2[:fields].fetch(:forwarding)).to be(false)
        expect(m_call2[:fields].fetch(:attribute_write)).to be(false)
        expect(m_call2[:fields].fetch(:callee)).to eql(m_method2.fetch(:id))
        expect(m_call2[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(m_call2).keys).to contain_exactly(:block)
        expect(children(m_call2, :block).size).to eq(1)

        expect(block_node2[:kind]).to eq(:block)
        expect(block_node2[:line]).to eql(7)
        expect(block_node2[:fields].compact.size).to eq(2)
        expect(block_node2[:fields].fetch(:trailing_comma)).to be(false)
        expect(block_node2[:fields].fetch(:return_variable)).to eql(return_value6.fetch(:id))
        expect(populated_blocks(block_node2).keys).to contain_exactly(:positional_parameters, :body)
        expect(block_node2[:blocks][:positional_parameters][:reachable]).to be_nil
        expect(children(block_node2, :positional_parameters).size).to eq(1)

        expect(parameter_node6[:kind]).to eq(:parameter)
        expect(parameter_node6[:line]).to eql(7)
        expect(parameter_node6[:fields].compact.size).to eq(1)
        expect(parameter_node6[:fields].fetch(:variable)).to eql(a_definition2.fetch(:id))
        expect(populated_blocks(parameter_node6)).to be_empty
        expect(block_node2[:blocks][:body][:reachable]).to be_nil
        expect(children(block_node2, :body).size).to eq(1)

        expect(block_node2_scope[:kind]).to eq(:scope)
        expect(block_node2_scope[:line]).to eql(7)
        expect(block_node2_scope[:fields].compact).to be_empty
        expect(populated_blocks(block_node2_scope).keys).to contain_exactly(:variables, :body)
        expect(block_node2_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(block_node2_scope, :variables).size).to eq(2)

        expect(a_definition2[:kind]).to eq(:variable_definition)
        expect(a_definition2[:line]).to be_nil
        expect(a_definition2[:fields].compact.size).to eq(2)
        expect(a_definition2[:fields].fetch(:name)).to eq(:a)
        expect(a_definition2[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(a_definition2)).to be_empty

        expect(return_value6[:kind]).to eq(:variable_definition)
        expect(return_value6[:line]).to be_nil
        expect(return_value6[:fields].compact.size).to eq(1)
        expect(return_value6[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(return_value6)).to be_empty
        expect(block_node2_scope[:blocks][:body][:reachable]).to be_nil
        expect(children(block_node2_scope, :body).size).to eq(1)

        expect(local_variable_read_node2[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node2[:line]).to eql(7)
        expect(local_variable_read_node2[:fields].compact.size).to eq(2)
        expect(local_variable_read_node2[:fields].fetch(:variable)).to eql(a_definition2.fetch(:id))
        expect(local_variable_read_node2[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(local_variable_read_node2)).to be_empty
      end
    end

    context "with a block that takes a parameter with a default value before one without" do
      let(:source) { <<~RUBY }
        #{prelude}def m = (yield(1); yield(1, true); yield(1, 2, true))
        m { |a, b = 6, c| a }
      RUBY

      let(:block_node) { children(statements.fetch(3), :block).fetch(0) }
      let(:block_definitions) { children(children(block_node, :body).fetch(0), :variables) }
      let(:named_types) { block_definitions.map { |node| node[:fields].values_at(:name, :type) } }

      it { expect(named_types).to eq([%i[a Int32], %i[b Int32], %i[c Bool?], [nil, :Int32]]) }
    end

    context "with a block that reads and assigns a local variable outside it" do
      let(:source) { <<~RUBY }
        #{prelude}class Integer
          Primitive.native_def :<, function: :lt_int, returns: Bool, parameters: { other: Int }
          Primitive.native_def :==, function: :eq_int, returns: Bool, parameters: { other: Int }
          Primitive.native_def :+, function: :add_int, returns: Int, parameters: { other: Int }
          def times
            i = 0
            while i < self
              yield i
              i += 1
            end
            self
          end
        end
        x = nil
        3.times { |i| y = x; x = i }
        w = x
      RUBY

      let(:integer_class) { statements.fetch(2) }
      let(:integer_class_scope) { children(integer_class, :body).fetch(0) }
      let(:operator_method) { children(integer_class_scope, :body).fetch(0) }
      let(:operator_method_scope) { children(operator_method, :body).fetch(0) }
      let(:return_value) { children(operator_method_scope, :variables).fetch(2) }
      let(:other_definition) { children(operator_method_scope, :variables).fetch(1) }
      let(:operator_method2) { children(integer_class_scope, :body).fetch(1) }
      let(:operator_method2_scope) { children(operator_method2, :body).fetch(0) }
      let(:return_value2) { children(operator_method2_scope, :variables).fetch(2) }
      let(:other_definition2) { children(operator_method2_scope, :variables).fetch(1) }
      let(:operator_method3) { children(integer_class_scope, :body).fetch(2) }
      let(:operator_method3_scope) { children(operator_method3, :body).fetch(0) }
      let(:return_value3) { children(operator_method3_scope, :variables).fetch(2) }
      let(:other_definition3) { children(operator_method3_scope, :variables).fetch(1) }
      let(:times_method) { children(integer_class_scope, :body).fetch(3) }
      let(:times_method_scope) { children(times_method, :body).fetch(0) }
      let(:return_value4) { children(times_method_scope, :variables).fetch(2) }
      let(:return_value5) { children(times_method_scope, :variables).fetch(3) }
      let(:i_definition) { children(times_method_scope, :variables).fetch(1) }
      let(:self_definition2) { children(times_method_scope, :variables).fetch(0) }
      let(:times_call) { statements.fetch(4) }
      let(:block_node) { children(times_call, :block).fetch(0) }
      let(:x_definition) { variable_definitions.fetch(1) }
      let(:block_scope) { children(block_node, :body).fetch(0) }
      let(:return_value6) { children(block_scope, :variables).fetch(2) }
      let(:i_definition2) { children(block_scope, :variables).fetch(0) }
      let(:y_definition) { children(block_scope, :variables).fetch(1) }
      let(:w_definition) { variable_definitions.fetch(2) }
      let(:write_i) { children(times_method_scope, :body).fetch(0) }
      let(:while_node) { children(times_method_scope, :body).fetch(1) }
      let(:yield_node) { children(while_node, :statements).fetch(0) }
      let(:write_i2) { children(while_node, :statements).fetch(1) }
      let(:operator_call) { children(write_i2, :value).fetch(0) }
      let(:operator_call2) { children(while_node, :predicate).fetch(0) }
      let(:read_node) { children(times_method_scope, :body).fetch(2) }
      let(:write_x) { statements.fetch(3) }
      let(:write_w) { statements.fetch(5) }
      let(:constant_read_node) { children(integer_class, :constant_path).fetch(0) }
      let(:variable_definition_node) { children(integer_class_scope, :variables).fetch(0) }
      let(:parameter_node) { children(operator_method, :positional_parameters).fetch(0) }
      let(:variable_definition_node2) { children(operator_method_scope, :variables).fetch(0) }
      let(:parameter_node2) { children(operator_method2, :positional_parameters).fetch(0) }
      let(:variable_definition_node3) { children(operator_method2_scope, :variables).fetch(0) }
      let(:parameter_node3) { children(operator_method3, :positional_parameters).fetch(0) }
      let(:variable_definition_node4) { children(operator_method3_scope, :variables).fetch(0) }
      let(:parameter_node4) { children(times_method, :block_parameter).fetch(0) }
      let(:local_variable_target_node) { children(write_i, :target).fetch(0) }
      let(:integer_node) { children(write_i, :value).fetch(0) }
      let(:argument_node) { children(yield_node, :arguments).fetch(0) }
      let(:local_variable_read_node) { children(argument_node, :value).fetch(0) }
      let(:local_variable_target_node2) { children(write_i2, :target).fetch(0) }
      let(:local_variable_read_node2) { children(operator_call, :receiver).fetch(0) }
      let(:argument_node2) { children(operator_call, :arguments).fetch(0) }
      let(:integer_node2) { children(argument_node2, :value).fetch(0) }
      let(:local_variable_read_node3) { children(operator_call2, :receiver).fetch(0) }
      let(:argument_node3) { children(operator_call2, :arguments).fetch(0) }
      let(:local_variable_read_node4) { children(argument_node3, :value).fetch(0) }
      let(:local_variable_target_node3) { children(write_x, :target).fetch(0) }
      let(:nil_node) { children(write_x, :value).fetch(0) }
      let(:integer_node3) { children(times_call, :receiver).fetch(0) }
      let(:parameter_node5) { children(block_node, :positional_parameters).fetch(0) }
      let(:write_node) { children(block_scope, :body).fetch(0) }
      let(:local_variable_target_node4) { children(write_node, :target).fetch(0) }
      let(:local_variable_read_node5) { children(write_node, :value).fetch(0) }
      let(:write_node2) { children(block_scope, :body).fetch(1) }
      let(:local_variable_target_node5) { children(write_node2, :target).fetch(0) }
      let(:local_variable_read_node6) { children(write_node2, :value).fetch(0) }
      let(:local_variable_target_node6) { children(write_w, :target).fetch(0) }
      let(:local_variable_read_node7) { children(write_w, :value).fetch(0) }

      it do # rubocop:disable Metrics/BlockLength
        expect(variable_definitions.size).to eq(3)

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
        expect(x_definition[:fields].fetch(:type)).to eq(:Int32?)
        expect(populated_blocks(x_definition)).to be_empty

        expect(w_definition[:kind]).to eq(:variable_definition)
        expect(w_definition[:line]).to be_nil
        expect(w_definition[:fields].compact.size).to eq(2)
        expect(w_definition[:fields].fetch(:name)).to eq(:w)
        expect(w_definition[:fields].fetch(:type)).to eq(:Int32?)
        expect(populated_blocks(w_definition)).to be_empty
        expect(statements.drop(2).size).to eq(4)

        expect(integer_class[:kind]).to eq(:class)
        expect(integer_class[:line]).to eql(5)
        expect(integer_class[:fields].compact.size).to eq(1)
        expect(integer_class[:fields].fetch(:ancestors)).to eq(%i[Integer Object BasicObject])
        expect(populated_blocks(integer_class).keys).to contain_exactly(:constant_path, :body)
        expect(integer_class[:blocks][:constant_path][:reachable]).to be_nil
        expect(children(integer_class, :constant_path).size).to eq(1)

        expect(constant_read_node[:kind]).to eq(:constant_read)
        expect(constant_read_node[:line]).to eql(5)
        expect(constant_read_node[:fields].compact.size).to eq(2)
        expect(constant_read_node[:fields].fetch(:name)).to eq(:Integer)
        expect(constant_read_node[:fields].fetch(:qualified)).to be(false)
        expect(populated_blocks(constant_read_node)).to be_empty
        expect(children(integer_class, :body).size).to eq(1)

        expect(integer_class_scope[:kind]).to eq(:scope)
        expect(integer_class_scope[:line]).to eql(5)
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
        expect(children(integer_class_scope, :body).size).to eq(4)

        expect(operator_method[:kind]).to eq(:method_definition)
        expect(operator_method[:line]).to eql(6)
        expect(operator_method[:fields].compact.size).to eq(5)
        expect(operator_method[:fields].fetch(:name)).to eq(:<)
        expect(operator_method[:fields].fetch(:kind)).to eq(:native_def)
        expect(operator_method[:fields].fetch(:function)).to eq(:lt_int)
        expect(operator_method[:fields].fetch(:forwarding)).to be(false)
        expect(operator_method[:fields].fetch(:return_variable)).to eql(return_value.fetch(:id))
        expect(populated_blocks(operator_method).keys).to contain_exactly(:positional_parameters, :body)
        expect(operator_method[:blocks][:positional_parameters][:reachable]).to be_nil
        expect(children(operator_method, :positional_parameters).size).to eq(1)

        expect(parameter_node[:kind]).to eq(:parameter)
        expect(parameter_node[:line]).to eql(6)
        expect(parameter_node[:fields].compact.size).to eq(1)
        expect(parameter_node[:fields].fetch(:variable)).to eql(other_definition.fetch(:id))
        expect(populated_blocks(parameter_node)).to be_empty
        expect(operator_method[:blocks][:body][:reachable]).to be_nil
        expect(children(operator_method, :body).size).to eq(1)

        expect(operator_method_scope[:kind]).to eq(:scope)
        expect(operator_method_scope[:line]).to eql(6)
        expect(operator_method_scope[:fields].compact).to be_empty
        expect(populated_blocks(operator_method_scope).keys).to contain_exactly(:variables)
        expect(operator_method_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(operator_method_scope, :variables).size).to eq(3)

        expect(variable_definition_node2[:kind]).to eq(:variable_definition)
        expect(variable_definition_node2[:line]).to be_nil
        expect(variable_definition_node2[:fields].compact.size).to eq(1)
        expect(variable_definition_node2[:fields].fetch(:name)).to eq(:self)
        expect(populated_blocks(variable_definition_node2)).to be_empty

        expect(other_definition[:kind]).to eq(:variable_definition)
        expect(other_definition[:line]).to be_nil
        expect(other_definition[:fields].compact.size).to eq(2)
        expect(other_definition[:fields].fetch(:name)).to eq(:other)
        expect(other_definition[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(other_definition)).to be_empty

        expect(return_value[:kind]).to eq(:variable_definition)
        expect(return_value[:line]).to be_nil
        expect(return_value[:fields].compact.size).to eq(1)
        expect(return_value[:fields].fetch(:type)).to eq(:Bool)
        expect(populated_blocks(return_value)).to be_empty

        expect(operator_method2[:kind]).to eq(:method_definition)
        expect(operator_method2[:line]).to eql(7)
        expect(operator_method2[:fields].compact.size).to eq(5)
        expect(operator_method2[:fields].fetch(:name)).to eq(:==)
        expect(operator_method2[:fields].fetch(:kind)).to eq(:native_def)
        expect(operator_method2[:fields].fetch(:function)).to eq(:eq_int)
        expect(operator_method2[:fields].fetch(:forwarding)).to be(false)
        expect(operator_method2[:fields].fetch(:return_variable)).to eql(return_value2.fetch(:id))
        expect(populated_blocks(operator_method2).keys).to contain_exactly(:positional_parameters, :body)
        expect(operator_method2[:blocks][:positional_parameters][:reachable]).to be_nil
        expect(children(operator_method2, :positional_parameters).size).to eq(1)

        expect(parameter_node2[:kind]).to eq(:parameter)
        expect(parameter_node2[:line]).to eql(7)
        expect(parameter_node2[:fields].compact.size).to eq(1)
        expect(parameter_node2[:fields].fetch(:variable)).to eql(other_definition2.fetch(:id))
        expect(populated_blocks(parameter_node2)).to be_empty
        expect(operator_method2[:blocks][:body][:reachable]).to be_nil
        expect(children(operator_method2, :body).size).to eq(1)

        expect(operator_method2_scope[:kind]).to eq(:scope)
        expect(operator_method2_scope[:line]).to eql(7)
        expect(operator_method2_scope[:fields].compact).to be_empty
        expect(populated_blocks(operator_method2_scope).keys).to contain_exactly(:variables)
        expect(operator_method2_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(operator_method2_scope, :variables).size).to eq(3)

        expect(variable_definition_node3[:kind]).to eq(:variable_definition)
        expect(variable_definition_node3[:line]).to be_nil
        expect(variable_definition_node3[:fields].compact.size).to eq(1)
        expect(variable_definition_node3[:fields].fetch(:name)).to eq(:self)
        expect(populated_blocks(variable_definition_node3)).to be_empty

        expect(other_definition2[:kind]).to eq(:variable_definition)
        expect(other_definition2[:line]).to be_nil
        expect(other_definition2[:fields].compact.size).to eq(2)
        expect(other_definition2[:fields].fetch(:name)).to eq(:other)
        expect(other_definition2[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(other_definition2)).to be_empty

        expect(return_value2[:kind]).to eq(:variable_definition)
        expect(return_value2[:line]).to be_nil
        expect(return_value2[:fields].compact.size).to eq(1)
        expect(return_value2[:fields].fetch(:type)).to eq(:Bool)
        expect(populated_blocks(return_value2)).to be_empty

        expect(operator_method3[:kind]).to eq(:method_definition)
        expect(operator_method3[:line]).to eql(8)
        expect(operator_method3[:fields].compact.size).to eq(5)
        expect(operator_method3[:fields].fetch(:name)).to eq(:+)
        expect(operator_method3[:fields].fetch(:kind)).to eq(:native_def)
        expect(operator_method3[:fields].fetch(:function)).to eq(:add_int)
        expect(operator_method3[:fields].fetch(:forwarding)).to be(false)
        expect(operator_method3[:fields].fetch(:return_variable)).to eql(return_value3.fetch(:id))
        expect(populated_blocks(operator_method3).keys).to contain_exactly(:positional_parameters, :body)
        expect(operator_method3[:blocks][:positional_parameters][:reachable]).to be_nil
        expect(children(operator_method3, :positional_parameters).size).to eq(1)

        expect(parameter_node3[:kind]).to eq(:parameter)
        expect(parameter_node3[:line]).to eql(8)
        expect(parameter_node3[:fields].compact.size).to eq(1)
        expect(parameter_node3[:fields].fetch(:variable)).to eql(other_definition3.fetch(:id))
        expect(populated_blocks(parameter_node3)).to be_empty
        expect(operator_method3[:blocks][:body][:reachable]).to be_nil
        expect(children(operator_method3, :body).size).to eq(1)

        expect(operator_method3_scope[:kind]).to eq(:scope)
        expect(operator_method3_scope[:line]).to eql(8)
        expect(operator_method3_scope[:fields].compact).to be_empty
        expect(populated_blocks(operator_method3_scope).keys).to contain_exactly(:variables)
        expect(operator_method3_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(operator_method3_scope, :variables).size).to eq(3)

        expect(variable_definition_node4[:kind]).to eq(:variable_definition)
        expect(variable_definition_node4[:line]).to be_nil
        expect(variable_definition_node4[:fields].compact.size).to eq(1)
        expect(variable_definition_node4[:fields].fetch(:name)).to eq(:self)
        expect(populated_blocks(variable_definition_node4)).to be_empty

        expect(other_definition3[:kind]).to eq(:variable_definition)
        expect(other_definition3[:line]).to be_nil
        expect(other_definition3[:fields].compact.size).to eq(2)
        expect(other_definition3[:fields].fetch(:name)).to eq(:other)
        expect(other_definition3[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(other_definition3)).to be_empty

        expect(return_value3[:kind]).to eq(:variable_definition)
        expect(return_value3[:line]).to be_nil
        expect(return_value3[:fields].compact.size).to eq(1)
        expect(return_value3[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(return_value3)).to be_empty

        expect(times_method[:kind]).to eq(:method_definition)
        expect(times_method[:line]).to eql(9)
        expect(times_method[:fields].compact.size).to eq(4)
        expect(times_method[:fields].fetch(:name)).to eq(:times)
        expect(times_method[:fields].fetch(:kind)).to eq(:def)
        expect(times_method[:fields].fetch(:forwarding)).to be(false)
        expect(times_method[:fields].fetch(:return_variable)).to eql(return_value4.fetch(:id))
        expect(populated_blocks(times_method).keys).to contain_exactly(:block_parameter, :body)
        expect(times_method[:blocks][:block_parameter][:reachable]).to be_nil
        expect(children(times_method, :block_parameter).size).to eq(1)

        expect(parameter_node4[:kind]).to eq(:parameter)
        expect(parameter_node4[:line]).to be_nil
        expect(parameter_node4[:fields].compact.size).to eq(1)
        expect(parameter_node4[:fields].fetch(:variable)).to eql(return_value5.fetch(:id))
        expect(populated_blocks(parameter_node4)).to be_empty
        expect(children(times_method, :body).size).to eq(1)

        expect(times_method_scope[:kind]).to eq(:scope)
        expect(times_method_scope[:line]).to eql(9)
        expect(times_method_scope[:fields].compact).to be_empty
        expect(populated_blocks(times_method_scope).keys).to contain_exactly(:variables, :body)
        expect(times_method_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(times_method_scope, :variables).size).to eq(4)

        expect(self_definition2[:kind]).to eq(:variable_definition)
        expect(self_definition2[:line]).to be_nil
        expect(self_definition2[:fields].compact.size).to eq(2)
        expect(self_definition2[:fields].fetch(:name)).to eq(:self)
        expect(self_definition2[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(self_definition2)).to be_empty

        expect(i_definition[:kind]).to eq(:variable_definition)
        expect(i_definition[:line]).to be_nil
        expect(i_definition[:fields].compact.size).to eq(2)
        expect(i_definition[:fields].fetch(:name)).to eq(:i)
        expect(i_definition[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(i_definition)).to be_empty

        expect(return_value4[:kind]).to eq(:variable_definition)
        expect(return_value4[:line]).to be_nil
        expect(return_value4[:fields].compact.size).to eq(1)
        expect(return_value4[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(return_value4)).to be_empty

        expect(return_value5[:kind]).to eq(:variable_definition)
        expect(return_value5[:line]).to be_nil
        expect(return_value5[:fields].compact.size).to eq(1)
        expect(return_value5[:fields].fetch(:type)).to eq(:"Proc[(Int32) -> Int32]")
        expect(populated_blocks(return_value5)).to be_empty
        expect(children(times_method_scope, :body).size).to eq(3)

        expect(write_i[:kind]).to eq(:write)
        expect(write_i[:line]).to eql(10)
        expect(write_i[:fields].compact).to be_empty
        expect(populated_blocks(write_i).keys).to contain_exactly(:target, :value)
        expect(write_i[:blocks][:target][:reachable]).to be_nil
        expect(children(write_i, :target).size).to eq(1)

        expect(local_variable_target_node[:kind]).to eq(:local_variable_target)
        expect(local_variable_target_node[:line]).to eql(10)
        expect(local_variable_target_node[:fields].compact.size).to eq(1)
        expect(local_variable_target_node[:fields].fetch(:variable)).to eql(i_definition.fetch(:id))
        expect(populated_blocks(local_variable_target_node)).to be_empty
        expect(write_i[:blocks][:value][:reachable]).to be_nil
        expect(children(write_i, :value).size).to eq(1)

        expect(integer_node[:kind]).to eq(:integer)
        expect(integer_node[:line]).to eql(10)
        expect(integer_node[:fields].compact.size).to eq(1)
        expect(integer_node[:fields].fetch(:value)).to eql(0)
        expect(populated_blocks(integer_node)).to be_empty

        expect(while_node[:kind]).to eq(:while)
        expect(while_node[:line]).to eql(11)
        expect(while_node[:fields].compact.size).to eq(2)
        expect(while_node[:fields].fetch(:begin_modifier)).to be(false)
        expect(while_node[:fields].fetch(:type)).to eq(:nil)
        expect(populated_blocks(while_node).keys).to contain_exactly(:statements, :predicate)
        expect(while_node[:blocks][:statements][:reachable]).to be(true)
        expect(children(while_node, :statements).size).to eq(2)

        expect(yield_node[:kind]).to eq(:yield)
        expect(yield_node[:line]).to eql(12)
        expect(yield_node[:fields].compact.size).to eq(3)
        expect(yield_node[:fields].fetch(:block_parameter)).to eql(return_value5.fetch(:id))
        expect(yield_node[:fields].fetch(:callees)).to match([eql(block_node.fetch(:id))])
        expect(yield_node[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(yield_node).keys).to contain_exactly(:arguments)
        expect(yield_node[:blocks][:arguments][:reachable]).to be_nil
        expect(children(yield_node, :arguments).size).to eq(1)

        expect(argument_node[:kind]).to eq(:argument)
        expect(argument_node[:line]).to eql(12)
        expect(argument_node[:fields].compact).to be_empty
        expect(populated_blocks(argument_node).keys).to contain_exactly(:value)
        expect(argument_node[:blocks][:value][:reachable]).to be_nil
        expect(children(argument_node, :value).size).to eq(1)

        expect(local_variable_read_node[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node[:line]).to eql(12)
        expect(local_variable_read_node[:fields].compact.size).to eq(2)
        expect(local_variable_read_node[:fields].fetch(:variable)).to eql(i_definition.fetch(:id))
        expect(local_variable_read_node[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(local_variable_read_node)).to be_empty

        expect(write_i2[:kind]).to eq(:write)
        expect(write_i2[:line]).to eql(13)
        expect(write_i2[:fields].compact).to be_empty
        expect(populated_blocks(write_i2).keys).to contain_exactly(:target, :value)
        expect(write_i2[:blocks][:target][:reachable]).to be_nil
        expect(children(write_i2, :target).size).to eq(1)

        expect(local_variable_target_node2[:kind]).to eq(:local_variable_target)
        expect(local_variable_target_node2[:line]).to eql(13)
        expect(local_variable_target_node2[:fields].compact.size).to eq(1)
        expect(local_variable_target_node2[:fields].fetch(:variable)).to eql(i_definition.fetch(:id))
        expect(populated_blocks(local_variable_target_node2)).to be_empty
        expect(children(write_i2, :value).size).to eq(1)

        expect(operator_call[:kind]).to eq(:call)
        expect(operator_call[:line]).to eql(13)
        expect(operator_call[:fields].compact.size).to eq(6)
        expect(operator_call[:fields].fetch(:name)).to eq(:+)
        expect(operator_call[:fields].fetch(:safe_navigation)).to be(false)
        expect(operator_call[:fields].fetch(:forwarding)).to be(false)
        expect(operator_call[:fields].fetch(:attribute_write)).to be(false)
        expect(operator_call[:fields].fetch(:callee)).to eql(operator_method3.fetch(:id))
        expect(operator_call[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(operator_call).keys).to contain_exactly(:receiver, :arguments)
        expect(operator_call[:blocks][:receiver][:reachable]).to be_nil
        expect(children(operator_call, :receiver).size).to eq(1)

        expect(local_variable_read_node2[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node2[:line]).to eql(13)
        expect(local_variable_read_node2[:fields].compact.size).to eq(2)
        expect(local_variable_read_node2[:fields].fetch(:variable)).to eql(i_definition.fetch(:id))
        expect(local_variable_read_node2[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(local_variable_read_node2)).to be_empty
        expect(operator_call[:blocks][:arguments][:reachable]).to be_nil
        expect(children(operator_call, :arguments).size).to eq(1)

        expect(argument_node2[:kind]).to eq(:argument)
        expect(argument_node2[:line]).to eql(13)
        expect(argument_node2[:fields].compact.size).to eq(1)
        expect(argument_node2[:fields].fetch(:parameter)).to eql(other_definition3.fetch(:id))
        expect(populated_blocks(argument_node2).keys).to contain_exactly(:value)
        expect(argument_node2[:blocks][:value][:reachable]).to be_nil
        expect(children(argument_node2, :value).size).to eq(1)

        expect(integer_node2[:kind]).to eq(:integer)
        expect(integer_node2[:line]).to eql(13)
        expect(integer_node2[:fields].compact.size).to eq(1)
        expect(integer_node2[:fields].fetch(:value)).to eql(1)
        expect(populated_blocks(integer_node2)).to be_empty
        expect(children(while_node, :predicate).size).to eq(1)

        expect(operator_call2[:kind]).to eq(:call)
        expect(operator_call2[:line]).to eql(11)
        expect(operator_call2[:fields].compact.size).to eq(6)
        expect(operator_call2[:fields].fetch(:name)).to eq(:<)
        expect(operator_call2[:fields].fetch(:safe_navigation)).to be(false)
        expect(operator_call2[:fields].fetch(:forwarding)).to be(false)
        expect(operator_call2[:fields].fetch(:attribute_write)).to be(false)
        expect(operator_call2[:fields].fetch(:callee)).to eql(operator_method.fetch(:id))
        expect(operator_call2[:fields].fetch(:type)).to eq(:Bool)
        expect(populated_blocks(operator_call2).keys).to contain_exactly(:receiver, :arguments)
        expect(operator_call2[:blocks][:receiver][:reachable]).to be_nil
        expect(children(operator_call2, :receiver).size).to eq(1)

        expect(local_variable_read_node3[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node3[:line]).to eql(11)
        expect(local_variable_read_node3[:fields].compact.size).to eq(2)
        expect(local_variable_read_node3[:fields].fetch(:variable)).to eql(i_definition.fetch(:id))
        expect(local_variable_read_node3[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(local_variable_read_node3)).to be_empty
        expect(operator_call2[:blocks][:arguments][:reachable]).to be_nil
        expect(children(operator_call2, :arguments).size).to eq(1)

        expect(argument_node3[:kind]).to eq(:argument)
        expect(argument_node3[:line]).to eql(11)
        expect(argument_node3[:fields].compact.size).to eq(1)
        expect(argument_node3[:fields].fetch(:parameter)).to eql(other_definition.fetch(:id))
        expect(populated_blocks(argument_node3).keys).to contain_exactly(:value)
        expect(argument_node3[:blocks][:value][:reachable]).to be_nil
        expect(children(argument_node3, :value).size).to eq(1)

        expect(local_variable_read_node4[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node4[:line]).to eql(11)
        expect(local_variable_read_node4[:fields].compact.size).to eq(2)
        expect(local_variable_read_node4[:fields].fetch(:variable)).to eql(self_definition2.fetch(:id))
        expect(local_variable_read_node4[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(local_variable_read_node4)).to be_empty

        expect(read_node[:kind]).to eq(:local_variable_read)
        expect(read_node[:line]).to eql(15)
        expect(read_node[:fields].compact.size).to eq(2)
        expect(read_node[:fields].fetch(:variable)).to eql(self_definition2.fetch(:id))
        expect(read_node[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(read_node)).to be_empty

        expect(write_x[:kind]).to eq(:write)
        expect(write_x[:line]).to eql(18)
        expect(write_x[:fields].compact).to be_empty
        expect(populated_blocks(write_x).keys).to contain_exactly(:target, :value)
        expect(write_x[:blocks][:target][:reachable]).to be_nil
        expect(children(write_x, :target).size).to eq(1)

        expect(local_variable_target_node3[:kind]).to eq(:local_variable_target)
        expect(local_variable_target_node3[:line]).to eql(18)
        expect(local_variable_target_node3[:fields].compact.size).to eq(1)
        expect(local_variable_target_node3[:fields].fetch(:variable)).to eql(x_definition.fetch(:id))
        expect(populated_blocks(local_variable_target_node3)).to be_empty
        expect(write_x[:blocks][:value][:reachable]).to be_nil
        expect(children(write_x, :value).size).to eq(1)

        expect(nil_node[:kind]).to eq(:nil)
        expect(nil_node[:line]).to eql(18)
        expect(nil_node[:fields].compact).to be_empty
        expect(populated_blocks(nil_node)).to be_empty

        expect(times_call[:kind]).to eq(:call)
        expect(times_call[:line]).to eql(19)
        expect(times_call[:fields].compact.size).to eq(6)
        expect(times_call[:fields].fetch(:name)).to eq(:times)
        expect(times_call[:fields].fetch(:safe_navigation)).to be(false)
        expect(times_call[:fields].fetch(:forwarding)).to be(false)
        expect(times_call[:fields].fetch(:attribute_write)).to be(false)
        expect(times_call[:fields].fetch(:callee)).to eql(times_method.fetch(:id))
        expect(times_call[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(times_call).keys).to contain_exactly(:receiver, :block)
        expect(times_call[:blocks][:receiver][:reachable]).to be_nil
        expect(children(times_call, :receiver).size).to eq(1)

        expect(integer_node3[:kind]).to eq(:integer)
        expect(integer_node3[:line]).to eql(19)
        expect(integer_node3[:fields].compact.size).to eq(1)
        expect(integer_node3[:fields].fetch(:value)).to eql(3)
        expect(populated_blocks(integer_node3)).to be_empty
        expect(children(times_call, :block).size).to eq(1)

        expect(block_node[:kind]).to eq(:block)
        expect(block_node[:line]).to eql(19)
        expect(block_node[:fields].compact.size).to eq(2)
        expect(block_node[:fields].fetch(:trailing_comma)).to be(false)
        expect(block_node[:fields].fetch(:return_variable)).to eql(return_value6.fetch(:id))
        expect(populated_blocks(block_node).keys).to contain_exactly(:positional_parameters, :body)
        expect(block_node[:blocks][:positional_parameters][:reachable]).to be_nil
        expect(children(block_node, :positional_parameters).size).to eq(1)

        expect(parameter_node5[:kind]).to eq(:parameter)
        expect(parameter_node5[:line]).to eql(19)
        expect(parameter_node5[:fields].compact.size).to eq(1)
        expect(parameter_node5[:fields].fetch(:variable)).to eql(i_definition2.fetch(:id))
        expect(populated_blocks(parameter_node5)).to be_empty
        expect(children(block_node, :body).size).to eq(1)

        expect(block_scope[:kind]).to eq(:scope)
        expect(block_scope[:line]).to eql(19)
        expect(block_scope[:fields].compact).to be_empty
        expect(populated_blocks(block_scope).keys).to contain_exactly(:variables, :body)
        expect(block_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(block_scope, :variables).size).to eq(3)

        expect(i_definition2[:kind]).to eq(:variable_definition)
        expect(i_definition2[:line]).to be_nil
        expect(i_definition2[:fields].compact.size).to eq(2)
        expect(i_definition2[:fields].fetch(:name)).to eq(:i)
        expect(i_definition2[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(i_definition2)).to be_empty

        expect(y_definition[:kind]).to eq(:variable_definition)
        expect(y_definition[:line]).to be_nil
        expect(y_definition[:fields].compact.size).to eq(2)
        expect(y_definition[:fields].fetch(:name)).to eq(:y)
        expect(y_definition[:fields].fetch(:type)).to eq(:Int32?)
        expect(populated_blocks(y_definition)).to be_empty

        expect(return_value6[:kind]).to eq(:variable_definition)
        expect(return_value6[:line]).to be_nil
        expect(return_value6[:fields].compact.size).to eq(1)
        expect(return_value6[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(return_value6)).to be_empty
        expect(children(block_scope, :body).size).to eq(2)

        expect(write_node[:kind]).to eq(:write)
        expect(write_node[:line]).to eql(19)
        expect(write_node[:fields].compact).to be_empty
        expect(populated_blocks(write_node).keys).to contain_exactly(:target, :value)
        expect(write_node[:blocks][:target][:reachable]).to be_nil
        expect(children(write_node, :target).size).to eq(1)

        expect(local_variable_target_node4[:kind]).to eq(:local_variable_target)
        expect(local_variable_target_node4[:line]).to eql(19)
        expect(local_variable_target_node4[:fields].compact.size).to eq(1)
        expect(local_variable_target_node4[:fields].fetch(:variable)).to eql(y_definition.fetch(:id))
        expect(populated_blocks(local_variable_target_node4)).to be_empty
        expect(write_node[:blocks][:value][:reachable]).to be_nil
        expect(children(write_node, :value).size).to eq(1)

        expect(local_variable_read_node5[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node5[:line]).to eql(19)
        expect(local_variable_read_node5[:fields].compact.size).to eq(2)
        expect(local_variable_read_node5[:fields].fetch(:variable)).to eql(x_definition.fetch(:id))
        expect(local_variable_read_node5[:fields].fetch(:type)).to eq(:Int32?)
        expect(populated_blocks(local_variable_read_node5)).to be_empty

        expect(write_node2[:kind]).to eq(:write)
        expect(write_node2[:line]).to eql(19)
        expect(write_node2[:fields].compact).to be_empty
        expect(populated_blocks(write_node2).keys).to contain_exactly(:target, :value)
        expect(write_node2[:blocks][:target][:reachable]).to be_nil
        expect(children(write_node2, :target).size).to eq(1)

        expect(local_variable_target_node5[:kind]).to eq(:local_variable_target)
        expect(local_variable_target_node5[:line]).to eql(19)
        expect(local_variable_target_node5[:fields].compact.size).to eq(1)
        expect(local_variable_target_node5[:fields].fetch(:variable)).to eql(x_definition.fetch(:id))
        expect(populated_blocks(local_variable_target_node5)).to be_empty
        expect(write_node2[:blocks][:value][:reachable]).to be_nil
        expect(children(write_node2, :value).size).to eq(1)

        expect(local_variable_read_node6[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node6[:line]).to eql(19)
        expect(local_variable_read_node6[:fields].compact.size).to eq(2)
        expect(local_variable_read_node6[:fields].fetch(:variable)).to eql(i_definition2.fetch(:id))
        expect(local_variable_read_node6[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(local_variable_read_node6)).to be_empty

        expect(write_w[:kind]).to eq(:write)
        expect(write_w[:line]).to eql(20)
        expect(write_w[:fields].compact).to be_empty
        expect(populated_blocks(write_w).keys).to contain_exactly(:target, :value)
        expect(write_w[:blocks][:target][:reachable]).to be_nil
        expect(children(write_w, :target).size).to eq(1)

        expect(local_variable_target_node6[:kind]).to eq(:local_variable_target)
        expect(local_variable_target_node6[:line]).to eql(20)
        expect(local_variable_target_node6[:fields].compact.size).to eq(1)
        expect(local_variable_target_node6[:fields].fetch(:variable)).to eql(w_definition.fetch(:id))
        expect(populated_blocks(local_variable_target_node6)).to be_empty
        expect(write_w[:blocks][:value][:reachable]).to be_nil
        expect(children(write_w, :value).size).to eq(1)

        expect(local_variable_read_node7[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node7[:line]).to eql(20)
        expect(local_variable_read_node7[:fields].compact.size).to eq(2)
        expect(local_variable_read_node7[:fields].fetch(:variable)).to eql(x_definition.fetch(:id))
        expect(local_variable_read_node7[:fields].fetch(:type)).to eq(:Int32?)
        expect(populated_blocks(local_variable_read_node7)).to be_empty
      end
    end

    context "with a block whose local variable is assigned before and after it is read" do
      let(:source) { <<~RUBY }
        #{prelude}class Integer
          Primitive.native_def :<, function: :lt_int, returns: Bool, parameters: { other: Int }
          Primitive.native_def :==, function: :eq_int, returns: Bool, parameters: { other: Int }
          Primitive.native_def :+, function: :add_int, returns: Int, parameters: { other: Int }
          def times
            i = 0
            while i < self
              yield i
              i += 1
            end
            self
          end
        end
        3.times { |i| d = 1 if i == 0; e = d; d = 3_000_000_000 }
      RUBY

      let(:integer_class) { statements.fetch(2) }
      let(:integer_class_scope) { children(integer_class, :body).fetch(0) }
      let(:operator_method) { children(integer_class_scope, :body).fetch(0) }
      let(:operator_method_scope) { children(operator_method, :body).fetch(0) }
      let(:return_value) { children(operator_method_scope, :variables).fetch(2) }
      let(:other_definition) { children(operator_method_scope, :variables).fetch(1) }
      let(:operator_method2) { children(integer_class_scope, :body).fetch(1) }
      let(:operator_method2_scope) { children(operator_method2, :body).fetch(0) }
      let(:return_value2) { children(operator_method2_scope, :variables).fetch(2) }
      let(:other_definition2) { children(operator_method2_scope, :variables).fetch(1) }
      let(:operator_method3) { children(integer_class_scope, :body).fetch(2) }
      let(:operator_method3_scope) { children(operator_method3, :body).fetch(0) }
      let(:return_value3) { children(operator_method3_scope, :variables).fetch(2) }
      let(:other_definition3) { children(operator_method3_scope, :variables).fetch(1) }
      let(:times_method) { children(integer_class_scope, :body).fetch(3) }
      let(:times_method_scope) { children(times_method, :body).fetch(0) }
      let(:return_value4) { children(times_method_scope, :variables).fetch(2) }
      let(:return_value5) { children(times_method_scope, :variables).fetch(3) }
      let(:i_definition) { children(times_method_scope, :variables).fetch(1) }
      let(:self_definition2) { children(times_method_scope, :variables).fetch(0) }
      let(:times_call) { statements.fetch(3) }
      let(:block_node) { children(times_call, :block).fetch(0) }
      let(:block_scope) { children(block_node, :body).fetch(0) }
      let(:return_value6) { children(block_scope, :variables).fetch(3) }
      let(:i_definition2) { children(block_scope, :variables).fetch(0) }
      let(:d_definition) { children(block_scope, :variables).fetch(1) }
      let(:e_definition) { children(block_scope, :variables).fetch(2) }
      let(:write_i) { children(times_method_scope, :body).fetch(0) }
      let(:while_node) { children(times_method_scope, :body).fetch(1) }
      let(:yield_node) { children(while_node, :statements).fetch(0) }
      let(:write_i2) { children(while_node, :statements).fetch(1) }
      let(:operator_call) { children(write_i2, :value).fetch(0) }
      let(:operator_call2) { children(while_node, :predicate).fetch(0) }
      let(:read_node) { children(times_method_scope, :body).fetch(2) }
      let(:conditional) { children(block_scope, :body).fetch(0) }
      let(:operator_call3) { children(conditional, :predicate).fetch(0) }
      let(:write_e) { children(block_scope, :body).fetch(1) }
      let(:write_d) { children(block_scope, :body).fetch(2) }
      let(:constant_read_node) { children(integer_class, :constant_path).fetch(0) }
      let(:variable_definition_node) { children(integer_class_scope, :variables).fetch(0) }
      let(:parameter_node) { children(operator_method, :positional_parameters).fetch(0) }
      let(:variable_definition_node2) { children(operator_method_scope, :variables).fetch(0) }
      let(:parameter_node2) { children(operator_method2, :positional_parameters).fetch(0) }
      let(:variable_definition_node3) { children(operator_method2_scope, :variables).fetch(0) }
      let(:parameter_node3) { children(operator_method3, :positional_parameters).fetch(0) }
      let(:variable_definition_node4) { children(operator_method3_scope, :variables).fetch(0) }
      let(:parameter_node4) { children(times_method, :block_parameter).fetch(0) }
      let(:local_variable_target_node) { children(write_i, :target).fetch(0) }
      let(:integer_node) { children(write_i, :value).fetch(0) }
      let(:argument_node) { children(yield_node, :arguments).fetch(0) }
      let(:local_variable_read_node) { children(argument_node, :value).fetch(0) }
      let(:local_variable_target_node2) { children(write_i2, :target).fetch(0) }
      let(:local_variable_read_node2) { children(operator_call, :receiver).fetch(0) }
      let(:argument_node2) { children(operator_call, :arguments).fetch(0) }
      let(:integer_node2) { children(argument_node2, :value).fetch(0) }
      let(:local_variable_read_node3) { children(operator_call2, :receiver).fetch(0) }
      let(:argument_node3) { children(operator_call2, :arguments).fetch(0) }
      let(:local_variable_read_node4) { children(argument_node3, :value).fetch(0) }
      let(:integer_node3) { children(times_call, :receiver).fetch(0) }
      let(:parameter_node5) { children(block_node, :positional_parameters).fetch(0) }
      let(:write_node) { children(conditional, :statements).fetch(0) }
      let(:local_variable_target_node3) { children(write_node, :target).fetch(0) }
      let(:integer_node4) { children(write_node, :value).fetch(0) }
      let(:local_variable_read_node5) { children(operator_call3, :receiver).fetch(0) }
      let(:argument_node4) { children(operator_call3, :arguments).fetch(0) }
      let(:integer_node5) { children(argument_node4, :value).fetch(0) }
      let(:local_variable_target_node4) { children(write_e, :target).fetch(0) }
      let(:local_variable_read_node6) { children(write_e, :value).fetch(0) }
      let(:local_variable_target_node5) { children(write_d, :target).fetch(0) }
      let(:integer_node6) { children(write_d, :value).fetch(0) }

      it do # rubocop:disable Metrics/BlockLength
        expect(variable_definitions.size).to eq(1)

        expect(self_definition[:kind]).to eq(:variable_definition)
        expect(self_definition[:line]).to be_nil
        expect(self_definition[:fields].compact.size).to eq(2)
        expect(self_definition[:fields].fetch(:name)).to eq(:self)
        expect(self_definition[:fields].fetch(:type)).to eq(:Object)
        expect(populated_blocks(self_definition)).to be_empty
        expect(statements.drop(2).size).to eq(2)

        expect(integer_class[:kind]).to eq(:class)
        expect(integer_class[:line]).to eql(5)
        expect(integer_class[:fields].compact.size).to eq(1)
        expect(integer_class[:fields].fetch(:ancestors)).to eq(%i[Integer Object BasicObject])
        expect(populated_blocks(integer_class).keys).to contain_exactly(:constant_path, :body)
        expect(integer_class[:blocks][:constant_path][:reachable]).to be_nil
        expect(children(integer_class, :constant_path).size).to eq(1)

        expect(constant_read_node[:kind]).to eq(:constant_read)
        expect(constant_read_node[:line]).to eql(5)
        expect(constant_read_node[:fields].compact.size).to eq(2)
        expect(constant_read_node[:fields].fetch(:name)).to eq(:Integer)
        expect(constant_read_node[:fields].fetch(:qualified)).to be(false)
        expect(populated_blocks(constant_read_node)).to be_empty
        expect(children(integer_class, :body).size).to eq(1)

        expect(integer_class_scope[:kind]).to eq(:scope)
        expect(integer_class_scope[:line]).to eql(5)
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
        expect(children(integer_class_scope, :body).size).to eq(4)

        expect(operator_method[:kind]).to eq(:method_definition)
        expect(operator_method[:line]).to eql(6)
        expect(operator_method[:fields].compact.size).to eq(5)
        expect(operator_method[:fields].fetch(:name)).to eq(:<)
        expect(operator_method[:fields].fetch(:kind)).to eq(:native_def)
        expect(operator_method[:fields].fetch(:function)).to eq(:lt_int)
        expect(operator_method[:fields].fetch(:forwarding)).to be(false)
        expect(operator_method[:fields].fetch(:return_variable)).to eql(return_value.fetch(:id))
        expect(populated_blocks(operator_method).keys).to contain_exactly(:positional_parameters, :body)
        expect(operator_method[:blocks][:positional_parameters][:reachable]).to be_nil
        expect(children(operator_method, :positional_parameters).size).to eq(1)

        expect(parameter_node[:kind]).to eq(:parameter)
        expect(parameter_node[:line]).to eql(6)
        expect(parameter_node[:fields].compact.size).to eq(1)
        expect(parameter_node[:fields].fetch(:variable)).to eql(other_definition.fetch(:id))
        expect(populated_blocks(parameter_node)).to be_empty
        expect(operator_method[:blocks][:body][:reachable]).to be_nil
        expect(children(operator_method, :body).size).to eq(1)

        expect(operator_method_scope[:kind]).to eq(:scope)
        expect(operator_method_scope[:line]).to eql(6)
        expect(operator_method_scope[:fields].compact).to be_empty
        expect(populated_blocks(operator_method_scope).keys).to contain_exactly(:variables)
        expect(operator_method_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(operator_method_scope, :variables).size).to eq(3)

        expect(variable_definition_node2[:kind]).to eq(:variable_definition)
        expect(variable_definition_node2[:line]).to be_nil
        expect(variable_definition_node2[:fields].compact.size).to eq(1)
        expect(variable_definition_node2[:fields].fetch(:name)).to eq(:self)
        expect(populated_blocks(variable_definition_node2)).to be_empty

        expect(other_definition[:kind]).to eq(:variable_definition)
        expect(other_definition[:line]).to be_nil
        expect(other_definition[:fields].compact.size).to eq(2)
        expect(other_definition[:fields].fetch(:name)).to eq(:other)
        expect(other_definition[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(other_definition)).to be_empty

        expect(return_value[:kind]).to eq(:variable_definition)
        expect(return_value[:line]).to be_nil
        expect(return_value[:fields].compact.size).to eq(1)
        expect(return_value[:fields].fetch(:type)).to eq(:Bool)
        expect(populated_blocks(return_value)).to be_empty

        expect(operator_method2[:kind]).to eq(:method_definition)
        expect(operator_method2[:line]).to eql(7)
        expect(operator_method2[:fields].compact.size).to eq(5)
        expect(operator_method2[:fields].fetch(:name)).to eq(:==)
        expect(operator_method2[:fields].fetch(:kind)).to eq(:native_def)
        expect(operator_method2[:fields].fetch(:function)).to eq(:eq_int)
        expect(operator_method2[:fields].fetch(:forwarding)).to be(false)
        expect(operator_method2[:fields].fetch(:return_variable)).to eql(return_value2.fetch(:id))
        expect(populated_blocks(operator_method2).keys).to contain_exactly(:positional_parameters, :body)
        expect(operator_method2[:blocks][:positional_parameters][:reachable]).to be_nil
        expect(children(operator_method2, :positional_parameters).size).to eq(1)

        expect(parameter_node2[:kind]).to eq(:parameter)
        expect(parameter_node2[:line]).to eql(7)
        expect(parameter_node2[:fields].compact.size).to eq(1)
        expect(parameter_node2[:fields].fetch(:variable)).to eql(other_definition2.fetch(:id))
        expect(populated_blocks(parameter_node2)).to be_empty
        expect(operator_method2[:blocks][:body][:reachable]).to be_nil
        expect(children(operator_method2, :body).size).to eq(1)

        expect(operator_method2_scope[:kind]).to eq(:scope)
        expect(operator_method2_scope[:line]).to eql(7)
        expect(operator_method2_scope[:fields].compact).to be_empty
        expect(populated_blocks(operator_method2_scope).keys).to contain_exactly(:variables)
        expect(operator_method2_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(operator_method2_scope, :variables).size).to eq(3)

        expect(variable_definition_node3[:kind]).to eq(:variable_definition)
        expect(variable_definition_node3[:line]).to be_nil
        expect(variable_definition_node3[:fields].compact.size).to eq(1)
        expect(variable_definition_node3[:fields].fetch(:name)).to eq(:self)
        expect(populated_blocks(variable_definition_node3)).to be_empty

        expect(other_definition2[:kind]).to eq(:variable_definition)
        expect(other_definition2[:line]).to be_nil
        expect(other_definition2[:fields].compact.size).to eq(2)
        expect(other_definition2[:fields].fetch(:name)).to eq(:other)
        expect(other_definition2[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(other_definition2)).to be_empty

        expect(return_value2[:kind]).to eq(:variable_definition)
        expect(return_value2[:line]).to be_nil
        expect(return_value2[:fields].compact.size).to eq(1)
        expect(return_value2[:fields].fetch(:type)).to eq(:Bool)
        expect(populated_blocks(return_value2)).to be_empty

        expect(operator_method3[:kind]).to eq(:method_definition)
        expect(operator_method3[:line]).to eql(8)
        expect(operator_method3[:fields].compact.size).to eq(5)
        expect(operator_method3[:fields].fetch(:name)).to eq(:+)
        expect(operator_method3[:fields].fetch(:kind)).to eq(:native_def)
        expect(operator_method3[:fields].fetch(:function)).to eq(:add_int)
        expect(operator_method3[:fields].fetch(:forwarding)).to be(false)
        expect(operator_method3[:fields].fetch(:return_variable)).to eql(return_value3.fetch(:id))
        expect(populated_blocks(operator_method3).keys).to contain_exactly(:positional_parameters, :body)
        expect(operator_method3[:blocks][:positional_parameters][:reachable]).to be_nil
        expect(children(operator_method3, :positional_parameters).size).to eq(1)

        expect(parameter_node3[:kind]).to eq(:parameter)
        expect(parameter_node3[:line]).to eql(8)
        expect(parameter_node3[:fields].compact.size).to eq(1)
        expect(parameter_node3[:fields].fetch(:variable)).to eql(other_definition3.fetch(:id))
        expect(populated_blocks(parameter_node3)).to be_empty
        expect(operator_method3[:blocks][:body][:reachable]).to be_nil
        expect(children(operator_method3, :body).size).to eq(1)

        expect(operator_method3_scope[:kind]).to eq(:scope)
        expect(operator_method3_scope[:line]).to eql(8)
        expect(operator_method3_scope[:fields].compact).to be_empty
        expect(populated_blocks(operator_method3_scope).keys).to contain_exactly(:variables)
        expect(operator_method3_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(operator_method3_scope, :variables).size).to eq(3)

        expect(variable_definition_node4[:kind]).to eq(:variable_definition)
        expect(variable_definition_node4[:line]).to be_nil
        expect(variable_definition_node4[:fields].compact.size).to eq(1)
        expect(variable_definition_node4[:fields].fetch(:name)).to eq(:self)
        expect(populated_blocks(variable_definition_node4)).to be_empty

        expect(other_definition3[:kind]).to eq(:variable_definition)
        expect(other_definition3[:line]).to be_nil
        expect(other_definition3[:fields].compact.size).to eq(2)
        expect(other_definition3[:fields].fetch(:name)).to eq(:other)
        expect(other_definition3[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(other_definition3)).to be_empty

        expect(return_value3[:kind]).to eq(:variable_definition)
        expect(return_value3[:line]).to be_nil
        expect(return_value3[:fields].compact.size).to eq(1)
        expect(return_value3[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(return_value3)).to be_empty

        expect(times_method[:kind]).to eq(:method_definition)
        expect(times_method[:line]).to eql(9)
        expect(times_method[:fields].compact.size).to eq(4)
        expect(times_method[:fields].fetch(:name)).to eq(:times)
        expect(times_method[:fields].fetch(:kind)).to eq(:def)
        expect(times_method[:fields].fetch(:forwarding)).to be(false)
        expect(times_method[:fields].fetch(:return_variable)).to eql(return_value4.fetch(:id))
        expect(populated_blocks(times_method).keys).to contain_exactly(:block_parameter, :body)
        expect(times_method[:blocks][:block_parameter][:reachable]).to be_nil
        expect(children(times_method, :block_parameter).size).to eq(1)

        expect(parameter_node4[:kind]).to eq(:parameter)
        expect(parameter_node4[:line]).to be_nil
        expect(parameter_node4[:fields].compact.size).to eq(1)
        expect(parameter_node4[:fields].fetch(:variable)).to eql(return_value5.fetch(:id))
        expect(populated_blocks(parameter_node4)).to be_empty
        expect(children(times_method, :body).size).to eq(1)

        expect(times_method_scope[:kind]).to eq(:scope)
        expect(times_method_scope[:line]).to eql(9)
        expect(times_method_scope[:fields].compact).to be_empty
        expect(populated_blocks(times_method_scope).keys).to contain_exactly(:variables, :body)
        expect(times_method_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(times_method_scope, :variables).size).to eq(4)

        expect(self_definition2[:kind]).to eq(:variable_definition)
        expect(self_definition2[:line]).to be_nil
        expect(self_definition2[:fields].compact.size).to eq(2)
        expect(self_definition2[:fields].fetch(:name)).to eq(:self)
        expect(self_definition2[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(self_definition2)).to be_empty

        expect(i_definition[:kind]).to eq(:variable_definition)
        expect(i_definition[:line]).to be_nil
        expect(i_definition[:fields].compact.size).to eq(2)
        expect(i_definition[:fields].fetch(:name)).to eq(:i)
        expect(i_definition[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(i_definition)).to be_empty

        expect(return_value4[:kind]).to eq(:variable_definition)
        expect(return_value4[:line]).to be_nil
        expect(return_value4[:fields].compact.size).to eq(1)
        expect(return_value4[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(return_value4)).to be_empty

        expect(return_value5[:kind]).to eq(:variable_definition)
        expect(return_value5[:line]).to be_nil
        expect(return_value5[:fields].compact.size).to eq(1)
        expect(return_value5[:fields].fetch(:type)).to eq(:"Proc[(Int32) -> Int64]")
        expect(populated_blocks(return_value5)).to be_empty
        expect(children(times_method_scope, :body).size).to eq(3)

        expect(write_i[:kind]).to eq(:write)
        expect(write_i[:line]).to eql(10)
        expect(write_i[:fields].compact).to be_empty
        expect(populated_blocks(write_i).keys).to contain_exactly(:target, :value)
        expect(write_i[:blocks][:target][:reachable]).to be_nil
        expect(children(write_i, :target).size).to eq(1)

        expect(local_variable_target_node[:kind]).to eq(:local_variable_target)
        expect(local_variable_target_node[:line]).to eql(10)
        expect(local_variable_target_node[:fields].compact.size).to eq(1)
        expect(local_variable_target_node[:fields].fetch(:variable)).to eql(i_definition.fetch(:id))
        expect(populated_blocks(local_variable_target_node)).to be_empty
        expect(write_i[:blocks][:value][:reachable]).to be_nil
        expect(children(write_i, :value).size).to eq(1)

        expect(integer_node[:kind]).to eq(:integer)
        expect(integer_node[:line]).to eql(10)
        expect(integer_node[:fields].compact.size).to eq(1)
        expect(integer_node[:fields].fetch(:value)).to eql(0)
        expect(populated_blocks(integer_node)).to be_empty

        expect(while_node[:kind]).to eq(:while)
        expect(while_node[:line]).to eql(11)
        expect(while_node[:fields].compact.size).to eq(2)
        expect(while_node[:fields].fetch(:begin_modifier)).to be(false)
        expect(while_node[:fields].fetch(:type)).to eq(:nil)
        expect(populated_blocks(while_node).keys).to contain_exactly(:statements, :predicate)
        expect(while_node[:blocks][:statements][:reachable]).to be(true)
        expect(children(while_node, :statements).size).to eq(2)

        expect(yield_node[:kind]).to eq(:yield)
        expect(yield_node[:line]).to eql(12)
        expect(yield_node[:fields].compact.size).to eq(3)
        expect(yield_node[:fields].fetch(:block_parameter)).to eql(return_value5.fetch(:id))
        expect(yield_node[:fields].fetch(:callees)).to match([eql(block_node.fetch(:id))])
        expect(yield_node[:fields].fetch(:type)).to eq(:Int64)
        expect(populated_blocks(yield_node).keys).to contain_exactly(:arguments)
        expect(yield_node[:blocks][:arguments][:reachable]).to be_nil
        expect(children(yield_node, :arguments).size).to eq(1)

        expect(argument_node[:kind]).to eq(:argument)
        expect(argument_node[:line]).to eql(12)
        expect(argument_node[:fields].compact).to be_empty
        expect(populated_blocks(argument_node).keys).to contain_exactly(:value)
        expect(argument_node[:blocks][:value][:reachable]).to be_nil
        expect(children(argument_node, :value).size).to eq(1)

        expect(local_variable_read_node[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node[:line]).to eql(12)
        expect(local_variable_read_node[:fields].compact.size).to eq(2)
        expect(local_variable_read_node[:fields].fetch(:variable)).to eql(i_definition.fetch(:id))
        expect(local_variable_read_node[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(local_variable_read_node)).to be_empty

        expect(write_i2[:kind]).to eq(:write)
        expect(write_i2[:line]).to eql(13)
        expect(write_i2[:fields].compact).to be_empty
        expect(populated_blocks(write_i2).keys).to contain_exactly(:target, :value)
        expect(write_i2[:blocks][:target][:reachable]).to be_nil
        expect(children(write_i2, :target).size).to eq(1)

        expect(local_variable_target_node2[:kind]).to eq(:local_variable_target)
        expect(local_variable_target_node2[:line]).to eql(13)
        expect(local_variable_target_node2[:fields].compact.size).to eq(1)
        expect(local_variable_target_node2[:fields].fetch(:variable)).to eql(i_definition.fetch(:id))
        expect(populated_blocks(local_variable_target_node2)).to be_empty
        expect(children(write_i2, :value).size).to eq(1)

        expect(operator_call[:kind]).to eq(:call)
        expect(operator_call[:line]).to eql(13)
        expect(operator_call[:fields].compact.size).to eq(6)
        expect(operator_call[:fields].fetch(:name)).to eq(:+)
        expect(operator_call[:fields].fetch(:safe_navigation)).to be(false)
        expect(operator_call[:fields].fetch(:forwarding)).to be(false)
        expect(operator_call[:fields].fetch(:attribute_write)).to be(false)
        expect(operator_call[:fields].fetch(:callee)).to eql(operator_method3.fetch(:id))
        expect(operator_call[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(operator_call).keys).to contain_exactly(:receiver, :arguments)
        expect(operator_call[:blocks][:receiver][:reachable]).to be_nil
        expect(children(operator_call, :receiver).size).to eq(1)

        expect(local_variable_read_node2[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node2[:line]).to eql(13)
        expect(local_variable_read_node2[:fields].compact.size).to eq(2)
        expect(local_variable_read_node2[:fields].fetch(:variable)).to eql(i_definition.fetch(:id))
        expect(local_variable_read_node2[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(local_variable_read_node2)).to be_empty
        expect(operator_call[:blocks][:arguments][:reachable]).to be_nil
        expect(children(operator_call, :arguments).size).to eq(1)

        expect(argument_node2[:kind]).to eq(:argument)
        expect(argument_node2[:line]).to eql(13)
        expect(argument_node2[:fields].compact.size).to eq(1)
        expect(argument_node2[:fields].fetch(:parameter)).to eql(other_definition3.fetch(:id))
        expect(populated_blocks(argument_node2).keys).to contain_exactly(:value)
        expect(argument_node2[:blocks][:value][:reachable]).to be_nil
        expect(children(argument_node2, :value).size).to eq(1)

        expect(integer_node2[:kind]).to eq(:integer)
        expect(integer_node2[:line]).to eql(13)
        expect(integer_node2[:fields].compact.size).to eq(1)
        expect(integer_node2[:fields].fetch(:value)).to eql(1)
        expect(populated_blocks(integer_node2)).to be_empty
        expect(children(while_node, :predicate).size).to eq(1)

        expect(operator_call2[:kind]).to eq(:call)
        expect(operator_call2[:line]).to eql(11)
        expect(operator_call2[:fields].compact.size).to eq(6)
        expect(operator_call2[:fields].fetch(:name)).to eq(:<)
        expect(operator_call2[:fields].fetch(:safe_navigation)).to be(false)
        expect(operator_call2[:fields].fetch(:forwarding)).to be(false)
        expect(operator_call2[:fields].fetch(:attribute_write)).to be(false)
        expect(operator_call2[:fields].fetch(:callee)).to eql(operator_method.fetch(:id))
        expect(operator_call2[:fields].fetch(:type)).to eq(:Bool)
        expect(populated_blocks(operator_call2).keys).to contain_exactly(:receiver, :arguments)
        expect(operator_call2[:blocks][:receiver][:reachable]).to be_nil
        expect(children(operator_call2, :receiver).size).to eq(1)

        expect(local_variable_read_node3[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node3[:line]).to eql(11)
        expect(local_variable_read_node3[:fields].compact.size).to eq(2)
        expect(local_variable_read_node3[:fields].fetch(:variable)).to eql(i_definition.fetch(:id))
        expect(local_variable_read_node3[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(local_variable_read_node3)).to be_empty
        expect(operator_call2[:blocks][:arguments][:reachable]).to be_nil
        expect(children(operator_call2, :arguments).size).to eq(1)

        expect(argument_node3[:kind]).to eq(:argument)
        expect(argument_node3[:line]).to eql(11)
        expect(argument_node3[:fields].compact.size).to eq(1)
        expect(argument_node3[:fields].fetch(:parameter)).to eql(other_definition.fetch(:id))
        expect(populated_blocks(argument_node3).keys).to contain_exactly(:value)
        expect(argument_node3[:blocks][:value][:reachable]).to be_nil
        expect(children(argument_node3, :value).size).to eq(1)

        expect(local_variable_read_node4[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node4[:line]).to eql(11)
        expect(local_variable_read_node4[:fields].compact.size).to eq(2)
        expect(local_variable_read_node4[:fields].fetch(:variable)).to eql(self_definition2.fetch(:id))
        expect(local_variable_read_node4[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(local_variable_read_node4)).to be_empty

        expect(read_node[:kind]).to eq(:local_variable_read)
        expect(read_node[:line]).to eql(15)
        expect(read_node[:fields].compact.size).to eq(2)
        expect(read_node[:fields].fetch(:variable)).to eql(self_definition2.fetch(:id))
        expect(read_node[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(read_node)).to be_empty

        expect(times_call[:kind]).to eq(:call)
        expect(times_call[:line]).to eql(18)
        expect(times_call[:fields].compact.size).to eq(6)
        expect(times_call[:fields].fetch(:name)).to eq(:times)
        expect(times_call[:fields].fetch(:safe_navigation)).to be(false)
        expect(times_call[:fields].fetch(:forwarding)).to be(false)
        expect(times_call[:fields].fetch(:attribute_write)).to be(false)
        expect(times_call[:fields].fetch(:callee)).to eql(times_method.fetch(:id))
        expect(times_call[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(times_call).keys).to contain_exactly(:receiver, :block)
        expect(times_call[:blocks][:receiver][:reachable]).to be_nil
        expect(children(times_call, :receiver).size).to eq(1)

        expect(integer_node3[:kind]).to eq(:integer)
        expect(integer_node3[:line]).to eql(18)
        expect(integer_node3[:fields].compact.size).to eq(1)
        expect(integer_node3[:fields].fetch(:value)).to eql(3)
        expect(populated_blocks(integer_node3)).to be_empty
        expect(children(times_call, :block).size).to eq(1)

        expect(block_node[:kind]).to eq(:block)
        expect(block_node[:line]).to eql(18)
        expect(block_node[:fields].compact.size).to eq(2)
        expect(block_node[:fields].fetch(:trailing_comma)).to be(false)
        expect(block_node[:fields].fetch(:return_variable)).to eql(return_value6.fetch(:id))
        expect(populated_blocks(block_node).keys).to contain_exactly(:positional_parameters, :body)
        expect(block_node[:blocks][:positional_parameters][:reachable]).to be_nil
        expect(children(block_node, :positional_parameters).size).to eq(1)

        expect(parameter_node5[:kind]).to eq(:parameter)
        expect(parameter_node5[:line]).to eql(18)
        expect(parameter_node5[:fields].compact.size).to eq(1)
        expect(parameter_node5[:fields].fetch(:variable)).to eql(i_definition2.fetch(:id))
        expect(populated_blocks(parameter_node5)).to be_empty
        expect(children(block_node, :body).size).to eq(1)

        expect(block_scope[:kind]).to eq(:scope)
        expect(block_scope[:line]).to eql(18)
        expect(block_scope[:fields].compact).to be_empty
        expect(populated_blocks(block_scope).keys).to contain_exactly(:variables, :body)
        expect(block_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(block_scope, :variables).size).to eq(4)

        expect(i_definition2[:kind]).to eq(:variable_definition)
        expect(i_definition2[:line]).to be_nil
        expect(i_definition2[:fields].compact.size).to eq(2)
        expect(i_definition2[:fields].fetch(:name)).to eq(:i)
        expect(i_definition2[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(i_definition2)).to be_empty

        expect(d_definition[:kind]).to eq(:variable_definition)
        expect(d_definition[:line]).to be_nil
        expect(d_definition[:fields].compact.size).to eq(2)
        expect(d_definition[:fields].fetch(:name)).to eq(:d)
        expect(d_definition[:fields].fetch(:type)).to eq(:Int64?)
        expect(populated_blocks(d_definition)).to be_empty

        expect(e_definition[:kind]).to eq(:variable_definition)
        expect(e_definition[:line]).to be_nil
        expect(e_definition[:fields].compact.size).to eq(2)
        expect(e_definition[:fields].fetch(:name)).to eq(:e)
        expect(e_definition[:fields].fetch(:type)).to eq(:Int32?)
        expect(populated_blocks(e_definition)).to be_empty

        expect(return_value6[:kind]).to eq(:variable_definition)
        expect(return_value6[:line]).to be_nil
        expect(return_value6[:fields].compact.size).to eq(1)
        expect(return_value6[:fields].fetch(:type)).to eq(:Int64)
        expect(populated_blocks(return_value6)).to be_empty
        expect(children(block_scope, :body).size).to eq(3)

        expect(conditional[:kind]).to eq(:if)
        expect(conditional[:line]).to eql(18)
        expect(conditional[:fields].compact.size).to eq(1)
        expect(conditional[:fields].fetch(:type)).to eq(:Int32?)
        expect(populated_blocks(conditional).keys).to contain_exactly(:statements, :subsequent, :predicate)
        expect(conditional[:blocks][:statements][:reachable]).to be(true)
        expect(children(conditional, :statements).size).to eq(1)

        expect(write_node[:kind]).to eq(:write)
        expect(write_node[:line]).to eql(18)
        expect(write_node[:fields].compact).to be_empty
        expect(populated_blocks(write_node).keys).to contain_exactly(:target, :value)
        expect(write_node[:blocks][:target][:reachable]).to be_nil
        expect(children(write_node, :target).size).to eq(1)

        expect(local_variable_target_node3[:kind]).to eq(:local_variable_target)
        expect(local_variable_target_node3[:line]).to eql(18)
        expect(local_variable_target_node3[:fields].compact.size).to eq(1)
        expect(local_variable_target_node3[:fields].fetch(:variable)).to eql(d_definition.fetch(:id))
        expect(populated_blocks(local_variable_target_node3)).to be_empty
        expect(write_node[:blocks][:value][:reachable]).to be_nil
        expect(children(write_node, :value).size).to eq(1)

        expect(integer_node4[:kind]).to eq(:integer)
        expect(integer_node4[:line]).to eql(18)
        expect(integer_node4[:fields].compact.size).to eq(1)
        expect(integer_node4[:fields].fetch(:value)).to eql(1)
        expect(populated_blocks(integer_node4)).to be_empty
        expect(conditional[:blocks][:subsequent][:reachable]).to be(true)
        expect(children(conditional, :subsequent).size).to eq(0)
        expect(children(conditional, :predicate).size).to eq(1)

        expect(operator_call3[:kind]).to eq(:call)
        expect(operator_call3[:line]).to eql(18)
        expect(operator_call3[:fields].compact.size).to eq(6)
        expect(operator_call3[:fields].fetch(:name)).to eq(:==)
        expect(operator_call3[:fields].fetch(:safe_navigation)).to be(false)
        expect(operator_call3[:fields].fetch(:forwarding)).to be(false)
        expect(operator_call3[:fields].fetch(:attribute_write)).to be(false)
        expect(operator_call3[:fields].fetch(:callee)).to eql(operator_method2.fetch(:id))
        expect(operator_call3[:fields].fetch(:type)).to eq(:Bool)
        expect(populated_blocks(operator_call3).keys).to contain_exactly(:receiver, :arguments)
        expect(operator_call3[:blocks][:receiver][:reachable]).to be_nil
        expect(children(operator_call3, :receiver).size).to eq(1)

        expect(local_variable_read_node5[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node5[:line]).to eql(18)
        expect(local_variable_read_node5[:fields].compact.size).to eq(2)
        expect(local_variable_read_node5[:fields].fetch(:variable)).to eql(i_definition2.fetch(:id))
        expect(local_variable_read_node5[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(local_variable_read_node5)).to be_empty
        expect(operator_call3[:blocks][:arguments][:reachable]).to be_nil
        expect(children(operator_call3, :arguments).size).to eq(1)

        expect(argument_node4[:kind]).to eq(:argument)
        expect(argument_node4[:line]).to eql(18)
        expect(argument_node4[:fields].compact.size).to eq(1)
        expect(argument_node4[:fields].fetch(:parameter)).to eql(other_definition2.fetch(:id))
        expect(populated_blocks(argument_node4).keys).to contain_exactly(:value)
        expect(argument_node4[:blocks][:value][:reachable]).to be_nil
        expect(children(argument_node4, :value).size).to eq(1)

        expect(integer_node5[:kind]).to eq(:integer)
        expect(integer_node5[:line]).to eql(18)
        expect(integer_node5[:fields].compact.size).to eq(1)
        expect(integer_node5[:fields].fetch(:value)).to eql(0)
        expect(populated_blocks(integer_node5)).to be_empty

        expect(write_e[:kind]).to eq(:write)
        expect(write_e[:line]).to eql(18)
        expect(write_e[:fields].compact).to be_empty
        expect(populated_blocks(write_e).keys).to contain_exactly(:target, :value)
        expect(write_e[:blocks][:target][:reachable]).to be_nil
        expect(children(write_e, :target).size).to eq(1)

        expect(local_variable_target_node4[:kind]).to eq(:local_variable_target)
        expect(local_variable_target_node4[:line]).to eql(18)
        expect(local_variable_target_node4[:fields].compact.size).to eq(1)
        expect(local_variable_target_node4[:fields].fetch(:variable)).to eql(e_definition.fetch(:id))
        expect(populated_blocks(local_variable_target_node4)).to be_empty
        expect(write_e[:blocks][:value][:reachable]).to be_nil
        expect(children(write_e, :value).size).to eq(1)

        expect(local_variable_read_node6[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node6[:line]).to eql(18)
        expect(local_variable_read_node6[:fields].compact.size).to eq(2)
        expect(local_variable_read_node6[:fields].fetch(:variable)).to eql(d_definition.fetch(:id))
        expect(local_variable_read_node6[:fields].fetch(:type)).to eq(:Int32?)
        expect(populated_blocks(local_variable_read_node6)).to be_empty

        expect(write_d[:kind]).to eq(:write)
        expect(write_d[:line]).to eql(18)
        expect(write_d[:fields].compact).to be_empty
        expect(populated_blocks(write_d).keys).to contain_exactly(:target, :value)
        expect(write_d[:blocks][:target][:reachable]).to be_nil
        expect(children(write_d, :target).size).to eq(1)

        expect(local_variable_target_node5[:kind]).to eq(:local_variable_target)
        expect(local_variable_target_node5[:line]).to eql(18)
        expect(local_variable_target_node5[:fields].compact.size).to eq(1)
        expect(local_variable_target_node5[:fields].fetch(:variable)).to eql(d_definition.fetch(:id))
        expect(populated_blocks(local_variable_target_node5)).to be_empty
        expect(write_d[:blocks][:value][:reachable]).to be_nil
        expect(children(write_d, :value).size).to eq(1)

        expect(integer_node6[:kind]).to eq(:integer)
        expect(integer_node6[:line]).to eql(18)
        expect(integer_node6[:fields].compact.size).to eq(1)
        expect(integer_node6[:fields].fetch(:value)).to eql(3_000_000_000)
        expect(populated_blocks(integer_node6)).to be_empty
      end
    end

    context "with blocks that return, break and go to the next run" do
      let(:source) { <<~RUBY }
        #{prelude}class Integer
          Primitive.native_def :<, function: :lt_int, returns: Bool, parameters: { other: Int }
          Primitive.native_def :==, function: :eq_int, returns: Bool, parameters: { other: Int }
          Primitive.native_def :+, function: :add_int, returns: Int, parameters: { other: Int }
          def times
            i = 0
            while i < self
              yield i
              i += 1
            end
            self
          end
          def apply = yield(self)
        end
        def first = 5.times { |i| return nil if i == 2 }
        f = first
        v = 5.times { |i| break if i == 2 }
        u = 2.apply { |x| next if x == 2; 8 }
        s = nil
        3.times { |i| s = i; break }
        t = s
        n = nil
        3.times { |i| n = i; next }
        o = n
      RUBY

      let(:integer_class) { statements.fetch(2) }
      let(:integer_class_scope) { children(integer_class, :body).fetch(0) }
      let(:operator_method) { children(integer_class_scope, :body).fetch(0) }
      let(:operator_method_scope) { children(operator_method, :body).fetch(0) }
      let(:return_value) { children(operator_method_scope, :variables).fetch(2) }
      let(:other_definition) { children(operator_method_scope, :variables).fetch(1) }
      let(:operator_method2) { children(integer_class_scope, :body).fetch(1) }
      let(:operator_method2_scope) { children(operator_method2, :body).fetch(0) }
      let(:return_value2) { children(operator_method2_scope, :variables).fetch(2) }
      let(:other_definition2) { children(operator_method2_scope, :variables).fetch(1) }
      let(:operator_method3) { children(integer_class_scope, :body).fetch(2) }
      let(:operator_method3_scope) { children(operator_method3, :body).fetch(0) }
      let(:return_value3) { children(operator_method3_scope, :variables).fetch(2) }
      let(:other_definition3) { children(operator_method3_scope, :variables).fetch(1) }
      let(:times_method) { children(integer_class_scope, :body).fetch(3) }
      let(:times_method_scope) { children(times_method, :body).fetch(0) }
      let(:return_value4) { children(times_method_scope, :variables).fetch(2) }
      let(:return_value5) { children(times_method_scope, :variables).fetch(3) }
      let(:i_definition) { children(times_method_scope, :variables).fetch(1) }
      let(:self_definition2) { children(times_method_scope, :variables).fetch(0) }
      let(:first_method) { statements.fetch(3) }
      let(:first_method_scope) { children(first_method, :body).fetch(0) }
      let(:times_call) { children(first_method_scope, :body).fetch(0) }
      let(:block_node) { children(times_call, :block).fetch(0) }
      let(:write_v) { statements.fetch(5) }
      let(:times_call2) { children(write_v, :value).fetch(0) }
      let(:block_node2) { children(times_call2, :block).fetch(0) }
      let(:times_call3) { statements.fetch(11) }
      let(:block_node3) { children(times_call3, :block).fetch(0) }
      let(:times_method2) { children(integer_class_scope, :body).fetch(4) }
      let(:times_method2_scope) { children(times_method2, :body).fetch(0) }
      let(:return_value6) { children(times_method2_scope, :variables).fetch(2) }
      let(:return_value7) { children(times_method2_scope, :variables).fetch(3) }
      let(:i_definition2) { children(times_method2_scope, :variables).fetch(1) }
      let(:self_definition3) { children(times_method2_scope, :variables).fetch(0) }
      let(:times_call4) { statements.fetch(8) }
      let(:block_node4) { children(times_call4, :block).fetch(0) }
      let(:apply_method) { children(integer_class_scope, :body).fetch(5) }
      let(:apply_method_scope) { children(apply_method, :body).fetch(0) }
      let(:return_value8) { children(apply_method_scope, :variables).fetch(1) }
      let(:return_value9) { children(apply_method_scope, :variables).fetch(2) }
      let(:write_u) { statements.fetch(6) }
      let(:apply_call) { children(write_u, :value).fetch(0) }
      let(:block_node5) { children(apply_call, :block).fetch(0) }
      let(:self_definition4) { children(apply_method_scope, :variables).fetch(0) }
      let(:return_value10) { children(first_method_scope, :variables).fetch(1) }
      let(:block_scope) { children(block_node, :body).fetch(0) }
      let(:return_value11) { children(block_scope, :variables).fetch(1) }
      let(:i_definition3) { children(block_scope, :variables).fetch(0) }
      let(:f_definition) { variable_definitions.fetch(1) }
      let(:v_definition) { variable_definitions.fetch(2) }
      let(:block_node2_scope) { children(block_node2, :body).fetch(0) }
      let(:return_value12) { children(block_node2_scope, :variables).fetch(1) }
      let(:i_definition4) { children(block_node2_scope, :variables).fetch(0) }
      let(:u_definition) { variable_definitions.fetch(3) }
      let(:block_node5_scope) { children(block_node5, :body).fetch(0) }
      let(:return_value13) { children(block_node5_scope, :variables).fetch(1) }
      let(:x_definition) { children(block_node5_scope, :variables).fetch(0) }
      let(:s_definition) { variable_definitions.fetch(4) }
      let(:block_node4_scope) { children(block_node4, :body).fetch(0) }
      let(:return_value14) { children(block_node4_scope, :variables).fetch(1) }
      let(:i_definition5) { children(block_node4_scope, :variables).fetch(0) }
      let(:t_definition) { variable_definitions.fetch(5) }
      let(:n_definition) { variable_definitions.fetch(6) }
      let(:block_node3_scope) { children(block_node3, :body).fetch(0) }
      let(:return_value15) { children(block_node3_scope, :variables).fetch(1) }
      let(:i_definition6) { children(block_node3_scope, :variables).fetch(0) }
      let(:o_definition) { variable_definitions.fetch(7) }
      let(:write_i) { children(times_method_scope, :body).fetch(0) }
      let(:while_node) { children(times_method_scope, :body).fetch(1) }
      let(:yield_node) { children(while_node, :statements).fetch(0) }
      let(:write_i2) { children(while_node, :statements).fetch(1) }
      let(:operator_call) { children(write_i2, :value).fetch(0) }
      let(:operator_call2) { children(while_node, :predicate).fetch(0) }
      let(:read_node) { children(times_method_scope, :body).fetch(2) }
      let(:write_i3) { children(times_method2_scope, :body).fetch(0) }
      let(:while_node2) { children(times_method2_scope, :body).fetch(1) }
      let(:yield_node2) { children(while_node2, :statements).fetch(0) }
      let(:write_i4) { children(while_node2, :statements).fetch(1) }
      let(:operator_call3) { children(write_i4, :value).fetch(0) }
      let(:operator_call4) { children(while_node2, :predicate).fetch(0) }
      let(:read_node2) { children(times_method2_scope, :body).fetch(2) }
      let(:conditional) { children(block_scope, :body).fetch(0) }
      let(:operator_call5) { children(conditional, :predicate).fetch(0) }
      let(:write_f) { statements.fetch(4) }
      let(:conditional2) { children(block_node2_scope, :body).fetch(0) }
      let(:operator_call6) { children(conditional2, :predicate).fetch(0) }
      let(:conditional3) { children(block_node5_scope, :body).fetch(0) }
      let(:operator_call7) { children(conditional3, :predicate).fetch(0) }
      let(:integer_node) { children(block_node5_scope, :body).fetch(1) }
      let(:write_s) { statements.fetch(7) }
      let(:write_t) { statements.fetch(9) }
      let(:write_n) { statements.fetch(10) }
      let(:write_o) { statements.fetch(12) }
      let(:constant_read_node) { children(integer_class, :constant_path).fetch(0) }
      let(:variable_definition_node) { children(integer_class_scope, :variables).fetch(0) }
      let(:parameter_node) { children(operator_method, :positional_parameters).fetch(0) }
      let(:variable_definition_node2) { children(operator_method_scope, :variables).fetch(0) }
      let(:parameter_node2) { children(operator_method2, :positional_parameters).fetch(0) }
      let(:variable_definition_node3) { children(operator_method2_scope, :variables).fetch(0) }
      let(:parameter_node3) { children(operator_method3, :positional_parameters).fetch(0) }
      let(:variable_definition_node4) { children(operator_method3_scope, :variables).fetch(0) }
      let(:parameter_node4) { children(times_method, :block_parameter).fetch(0) }
      let(:local_variable_target_node) { children(write_i, :target).fetch(0) }
      let(:integer_node2) { children(write_i, :value).fetch(0) }
      let(:argument_node) { children(yield_node, :arguments).fetch(0) }
      let(:local_variable_read_node) { children(argument_node, :value).fetch(0) }
      let(:local_variable_target_node2) { children(write_i2, :target).fetch(0) }
      let(:local_variable_read_node2) { children(operator_call, :receiver).fetch(0) }
      let(:argument_node2) { children(operator_call, :arguments).fetch(0) }
      let(:integer_node3) { children(argument_node2, :value).fetch(0) }
      let(:local_variable_read_node3) { children(operator_call2, :receiver).fetch(0) }
      let(:argument_node3) { children(operator_call2, :arguments).fetch(0) }
      let(:local_variable_read_node4) { children(argument_node3, :value).fetch(0) }
      let(:parameter_node5) { children(times_method2, :block_parameter).fetch(0) }
      let(:local_variable_target_node3) { children(write_i3, :target).fetch(0) }
      let(:integer_node4) { children(write_i3, :value).fetch(0) }
      let(:argument_node4) { children(yield_node2, :arguments).fetch(0) }
      let(:local_variable_read_node5) { children(argument_node4, :value).fetch(0) }
      let(:local_variable_target_node4) { children(write_i4, :target).fetch(0) }
      let(:local_variable_read_node6) { children(operator_call3, :receiver).fetch(0) }
      let(:argument_node5) { children(operator_call3, :arguments).fetch(0) }
      let(:integer_node5) { children(argument_node5, :value).fetch(0) }
      let(:local_variable_read_node7) { children(operator_call4, :receiver).fetch(0) }
      let(:argument_node6) { children(operator_call4, :arguments).fetch(0) }
      let(:local_variable_read_node8) { children(argument_node6, :value).fetch(0) }
      let(:parameter_node6) { children(apply_method, :block_parameter).fetch(0) }
      let(:yield_node3) { children(apply_method_scope, :body).fetch(0) }
      let(:argument_node7) { children(yield_node3, :arguments).fetch(0) }
      let(:local_variable_read_node9) { children(argument_node7, :value).fetch(0) }
      let(:variable_definition_node5) { children(first_method_scope, :variables).fetch(0) }
      let(:integer_node6) { children(times_call, :receiver).fetch(0) }
      let(:parameter_node7) { children(block_node, :positional_parameters).fetch(0) }
      let(:return_node) { children(conditional, :statements).fetch(0) }
      let(:nil_node) { children(return_node, :value).fetch(0) }
      let(:local_variable_read_node10) { children(operator_call5, :receiver).fetch(0) }
      let(:argument_node8) { children(operator_call5, :arguments).fetch(0) }
      let(:integer_node7) { children(argument_node8, :value).fetch(0) }
      let(:local_variable_target_node5) { children(write_f, :target).fetch(0) }
      let(:call_node) { children(write_f, :value).fetch(0) }
      let(:local_variable_target_node6) { children(write_v, :target).fetch(0) }
      let(:integer_node8) { children(times_call2, :receiver).fetch(0) }
      let(:parameter_node8) { children(block_node2, :positional_parameters).fetch(0) }
      let(:break_node) { children(conditional2, :statements).fetch(0) }
      let(:local_variable_read_node11) { children(operator_call6, :receiver).fetch(0) }
      let(:argument_node9) { children(operator_call6, :arguments).fetch(0) }
      let(:integer_node9) { children(argument_node9, :value).fetch(0) }
      let(:local_variable_target_node7) { children(write_u, :target).fetch(0) }
      let(:integer_node10) { children(apply_call, :receiver).fetch(0) }
      let(:parameter_node9) { children(block_node5, :positional_parameters).fetch(0) }
      let(:next_node) { children(conditional3, :statements).fetch(0) }
      let(:local_variable_read_node12) { children(operator_call7, :receiver).fetch(0) }
      let(:argument_node10) { children(operator_call7, :arguments).fetch(0) }
      let(:integer_node11) { children(argument_node10, :value).fetch(0) }
      let(:local_variable_target_node8) { children(write_s, :target).fetch(0) }
      let(:nil_node2) { children(write_s, :value).fetch(0) }
      let(:integer_node12) { children(times_call4, :receiver).fetch(0) }
      let(:parameter_node10) { children(block_node4, :positional_parameters).fetch(0) }
      let(:write_node) { children(block_node4_scope, :body).fetch(0) }
      let(:local_variable_target_node9) { children(write_node, :target).fetch(0) }
      let(:local_variable_read_node13) { children(write_node, :value).fetch(0) }
      let(:break_node2) { children(block_node4_scope, :body).fetch(1) }
      let(:local_variable_target_node10) { children(write_t, :target).fetch(0) }
      let(:local_variable_read_node14) { children(write_t, :value).fetch(0) }
      let(:local_variable_target_node11) { children(write_n, :target).fetch(0) }
      let(:nil_node3) { children(write_n, :value).fetch(0) }
      let(:integer_node13) { children(times_call3, :receiver).fetch(0) }
      let(:parameter_node11) { children(block_node3, :positional_parameters).fetch(0) }
      let(:write_node2) { children(block_node3_scope, :body).fetch(0) }
      let(:local_variable_target_node12) { children(write_node2, :target).fetch(0) }
      let(:local_variable_read_node15) { children(write_node2, :value).fetch(0) }
      let(:next_node2) { children(block_node3_scope, :body).fetch(1) }
      let(:local_variable_target_node13) { children(write_o, :target).fetch(0) }
      let(:local_variable_read_node16) { children(write_o, :value).fetch(0) }

      it do # rubocop:disable Metrics/BlockLength
        expect(variable_definitions.size).to eq(8)

        expect(self_definition[:kind]).to eq(:variable_definition)
        expect(self_definition[:line]).to be_nil
        expect(self_definition[:fields].compact.size).to eq(2)
        expect(self_definition[:fields].fetch(:name)).to eq(:self)
        expect(self_definition[:fields].fetch(:type)).to eq(:Object)
        expect(populated_blocks(self_definition)).to be_empty

        expect(f_definition[:kind]).to eq(:variable_definition)
        expect(f_definition[:line]).to be_nil
        expect(f_definition[:fields].compact.size).to eq(2)
        expect(f_definition[:fields].fetch(:name)).to eq(:f)
        expect(f_definition[:fields].fetch(:type)).to eq(:Int32?)
        expect(populated_blocks(f_definition)).to be_empty

        expect(v_definition[:kind]).to eq(:variable_definition)
        expect(v_definition[:line]).to be_nil
        expect(v_definition[:fields].compact.size).to eq(2)
        expect(v_definition[:fields].fetch(:name)).to eq(:v)
        expect(v_definition[:fields].fetch(:type)).to eq(:Int32?)
        expect(populated_blocks(v_definition)).to be_empty

        expect(u_definition[:kind]).to eq(:variable_definition)
        expect(u_definition[:line]).to be_nil
        expect(u_definition[:fields].compact.size).to eq(2)
        expect(u_definition[:fields].fetch(:name)).to eq(:u)
        expect(u_definition[:fields].fetch(:type)).to eq(:Int32?)
        expect(populated_blocks(u_definition)).to be_empty

        expect(s_definition[:kind]).to eq(:variable_definition)
        expect(s_definition[:line]).to be_nil
        expect(s_definition[:fields].compact.size).to eq(2)
        expect(s_definition[:fields].fetch(:name)).to eq(:s)
        expect(s_definition[:fields].fetch(:type)).to eq(:Int32?)
        expect(populated_blocks(s_definition)).to be_empty

        expect(t_definition[:kind]).to eq(:variable_definition)
        expect(t_definition[:line]).to be_nil
        expect(t_definition[:fields].compact.size).to eq(2)
        expect(t_definition[:fields].fetch(:name)).to eq(:t)
        expect(t_definition[:fields].fetch(:type)).to eq(:Int32?)
        expect(populated_blocks(t_definition)).to be_empty

        expect(n_definition[:kind]).to eq(:variable_definition)
        expect(n_definition[:line]).to be_nil
        expect(n_definition[:fields].compact.size).to eq(2)
        expect(n_definition[:fields].fetch(:name)).to eq(:n)
        expect(n_definition[:fields].fetch(:type)).to eq(:Int32?)
        expect(populated_blocks(n_definition)).to be_empty

        expect(o_definition[:kind]).to eq(:variable_definition)
        expect(o_definition[:line]).to be_nil
        expect(o_definition[:fields].compact.size).to eq(2)
        expect(o_definition[:fields].fetch(:name)).to eq(:o)
        expect(o_definition[:fields].fetch(:type)).to eq(:Int32?)
        expect(populated_blocks(o_definition)).to be_empty
        expect(statements.drop(2).size).to eq(11)

        expect(integer_class[:kind]).to eq(:class)
        expect(integer_class[:line]).to eql(5)
        expect(integer_class[:fields].compact.size).to eq(1)
        expect(integer_class[:fields].fetch(:ancestors)).to eq(%i[Integer Object BasicObject])
        expect(populated_blocks(integer_class).keys).to contain_exactly(:constant_path, :body)
        expect(integer_class[:blocks][:constant_path][:reachable]).to be_nil
        expect(children(integer_class, :constant_path).size).to eq(1)

        expect(constant_read_node[:kind]).to eq(:constant_read)
        expect(constant_read_node[:line]).to eql(5)
        expect(constant_read_node[:fields].compact.size).to eq(2)
        expect(constant_read_node[:fields].fetch(:name)).to eq(:Integer)
        expect(constant_read_node[:fields].fetch(:qualified)).to be(false)
        expect(populated_blocks(constant_read_node)).to be_empty
        expect(children(integer_class, :body).size).to eq(1)

        expect(integer_class_scope[:kind]).to eq(:scope)
        expect(integer_class_scope[:line]).to eql(5)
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
        expect(children(integer_class_scope, :body).size).to eq(6)

        expect(operator_method[:kind]).to eq(:method_definition)
        expect(operator_method[:line]).to eql(6)
        expect(operator_method[:fields].compact.size).to eq(5)
        expect(operator_method[:fields].fetch(:name)).to eq(:<)
        expect(operator_method[:fields].fetch(:kind)).to eq(:native_def)
        expect(operator_method[:fields].fetch(:function)).to eq(:lt_int)
        expect(operator_method[:fields].fetch(:forwarding)).to be(false)
        expect(operator_method[:fields].fetch(:return_variable)).to eql(return_value.fetch(:id))
        expect(populated_blocks(operator_method).keys).to contain_exactly(:positional_parameters, :body)
        expect(operator_method[:blocks][:positional_parameters][:reachable]).to be_nil
        expect(children(operator_method, :positional_parameters).size).to eq(1)

        expect(parameter_node[:kind]).to eq(:parameter)
        expect(parameter_node[:line]).to eql(6)
        expect(parameter_node[:fields].compact.size).to eq(1)
        expect(parameter_node[:fields].fetch(:variable)).to eql(other_definition.fetch(:id))
        expect(populated_blocks(parameter_node)).to be_empty
        expect(operator_method[:blocks][:body][:reachable]).to be_nil
        expect(children(operator_method, :body).size).to eq(1)

        expect(operator_method_scope[:kind]).to eq(:scope)
        expect(operator_method_scope[:line]).to eql(6)
        expect(operator_method_scope[:fields].compact).to be_empty
        expect(populated_blocks(operator_method_scope).keys).to contain_exactly(:variables)
        expect(operator_method_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(operator_method_scope, :variables).size).to eq(3)

        expect(variable_definition_node2[:kind]).to eq(:variable_definition)
        expect(variable_definition_node2[:line]).to be_nil
        expect(variable_definition_node2[:fields].compact.size).to eq(1)
        expect(variable_definition_node2[:fields].fetch(:name)).to eq(:self)
        expect(populated_blocks(variable_definition_node2)).to be_empty

        expect(other_definition[:kind]).to eq(:variable_definition)
        expect(other_definition[:line]).to be_nil
        expect(other_definition[:fields].compact.size).to eq(2)
        expect(other_definition[:fields].fetch(:name)).to eq(:other)
        expect(other_definition[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(other_definition)).to be_empty

        expect(return_value[:kind]).to eq(:variable_definition)
        expect(return_value[:line]).to be_nil
        expect(return_value[:fields].compact.size).to eq(1)
        expect(return_value[:fields].fetch(:type)).to eq(:Bool)
        expect(populated_blocks(return_value)).to be_empty

        expect(operator_method2[:kind]).to eq(:method_definition)
        expect(operator_method2[:line]).to eql(7)
        expect(operator_method2[:fields].compact.size).to eq(5)
        expect(operator_method2[:fields].fetch(:name)).to eq(:==)
        expect(operator_method2[:fields].fetch(:kind)).to eq(:native_def)
        expect(operator_method2[:fields].fetch(:function)).to eq(:eq_int)
        expect(operator_method2[:fields].fetch(:forwarding)).to be(false)
        expect(operator_method2[:fields].fetch(:return_variable)).to eql(return_value2.fetch(:id))
        expect(populated_blocks(operator_method2).keys).to contain_exactly(:positional_parameters, :body)
        expect(operator_method2[:blocks][:positional_parameters][:reachable]).to be_nil
        expect(children(operator_method2, :positional_parameters).size).to eq(1)

        expect(parameter_node2[:kind]).to eq(:parameter)
        expect(parameter_node2[:line]).to eql(7)
        expect(parameter_node2[:fields].compact.size).to eq(1)
        expect(parameter_node2[:fields].fetch(:variable)).to eql(other_definition2.fetch(:id))
        expect(populated_blocks(parameter_node2)).to be_empty
        expect(operator_method2[:blocks][:body][:reachable]).to be_nil
        expect(children(operator_method2, :body).size).to eq(1)

        expect(operator_method2_scope[:kind]).to eq(:scope)
        expect(operator_method2_scope[:line]).to eql(7)
        expect(operator_method2_scope[:fields].compact).to be_empty
        expect(populated_blocks(operator_method2_scope).keys).to contain_exactly(:variables)
        expect(operator_method2_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(operator_method2_scope, :variables).size).to eq(3)

        expect(variable_definition_node3[:kind]).to eq(:variable_definition)
        expect(variable_definition_node3[:line]).to be_nil
        expect(variable_definition_node3[:fields].compact.size).to eq(1)
        expect(variable_definition_node3[:fields].fetch(:name)).to eq(:self)
        expect(populated_blocks(variable_definition_node3)).to be_empty

        expect(other_definition2[:kind]).to eq(:variable_definition)
        expect(other_definition2[:line]).to be_nil
        expect(other_definition2[:fields].compact.size).to eq(2)
        expect(other_definition2[:fields].fetch(:name)).to eq(:other)
        expect(other_definition2[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(other_definition2)).to be_empty

        expect(return_value2[:kind]).to eq(:variable_definition)
        expect(return_value2[:line]).to be_nil
        expect(return_value2[:fields].compact.size).to eq(1)
        expect(return_value2[:fields].fetch(:type)).to eq(:Bool)
        expect(populated_blocks(return_value2)).to be_empty

        expect(operator_method3[:kind]).to eq(:method_definition)
        expect(operator_method3[:line]).to eql(8)
        expect(operator_method3[:fields].compact.size).to eq(5)
        expect(operator_method3[:fields].fetch(:name)).to eq(:+)
        expect(operator_method3[:fields].fetch(:kind)).to eq(:native_def)
        expect(operator_method3[:fields].fetch(:function)).to eq(:add_int)
        expect(operator_method3[:fields].fetch(:forwarding)).to be(false)
        expect(operator_method3[:fields].fetch(:return_variable)).to eql(return_value3.fetch(:id))
        expect(populated_blocks(operator_method3).keys).to contain_exactly(:positional_parameters, :body)
        expect(operator_method3[:blocks][:positional_parameters][:reachable]).to be_nil
        expect(children(operator_method3, :positional_parameters).size).to eq(1)

        expect(parameter_node3[:kind]).to eq(:parameter)
        expect(parameter_node3[:line]).to eql(8)
        expect(parameter_node3[:fields].compact.size).to eq(1)
        expect(parameter_node3[:fields].fetch(:variable)).to eql(other_definition3.fetch(:id))
        expect(populated_blocks(parameter_node3)).to be_empty
        expect(operator_method3[:blocks][:body][:reachable]).to be_nil
        expect(children(operator_method3, :body).size).to eq(1)

        expect(operator_method3_scope[:kind]).to eq(:scope)
        expect(operator_method3_scope[:line]).to eql(8)
        expect(operator_method3_scope[:fields].compact).to be_empty
        expect(populated_blocks(operator_method3_scope).keys).to contain_exactly(:variables)
        expect(operator_method3_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(operator_method3_scope, :variables).size).to eq(3)

        expect(variable_definition_node4[:kind]).to eq(:variable_definition)
        expect(variable_definition_node4[:line]).to be_nil
        expect(variable_definition_node4[:fields].compact.size).to eq(1)
        expect(variable_definition_node4[:fields].fetch(:name)).to eq(:self)
        expect(populated_blocks(variable_definition_node4)).to be_empty

        expect(other_definition3[:kind]).to eq(:variable_definition)
        expect(other_definition3[:line]).to be_nil
        expect(other_definition3[:fields].compact.size).to eq(2)
        expect(other_definition3[:fields].fetch(:name)).to eq(:other)
        expect(other_definition3[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(other_definition3)).to be_empty

        expect(return_value3[:kind]).to eq(:variable_definition)
        expect(return_value3[:line]).to be_nil
        expect(return_value3[:fields].compact.size).to eq(1)
        expect(return_value3[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(return_value3)).to be_empty

        expect(times_method[:kind]).to eq(:method_definition)
        expect(times_method[:line]).to eql(9)
        expect(times_method[:fields].compact.size).to eq(4)
        expect(times_method[:fields].fetch(:name)).to eq(:times)
        expect(times_method[:fields].fetch(:kind)).to eq(:def)
        expect(times_method[:fields].fetch(:forwarding)).to be(false)
        expect(times_method[:fields].fetch(:return_variable)).to eql(return_value4.fetch(:id))
        expect(populated_blocks(times_method).keys).to contain_exactly(:block_parameter, :body)
        expect(times_method[:blocks][:block_parameter][:reachable]).to be_nil
        expect(children(times_method, :block_parameter).size).to eq(1)

        expect(parameter_node4[:kind]).to eq(:parameter)
        expect(parameter_node4[:line]).to be_nil
        expect(parameter_node4[:fields].compact.size).to eq(1)
        expect(parameter_node4[:fields].fetch(:variable)).to eql(return_value5.fetch(:id))
        expect(populated_blocks(parameter_node4)).to be_empty
        expect(children(times_method, :body).size).to eq(1)

        expect(times_method_scope[:kind]).to eq(:scope)
        expect(times_method_scope[:line]).to eql(9)
        expect(times_method_scope[:fields].compact).to be_empty
        expect(populated_blocks(times_method_scope).keys).to contain_exactly(:variables, :body)
        expect(times_method_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(times_method_scope, :variables).size).to eq(4)

        expect(self_definition2[:kind]).to eq(:variable_definition)
        expect(self_definition2[:line]).to be_nil
        expect(self_definition2[:fields].compact.size).to eq(2)
        expect(self_definition2[:fields].fetch(:name)).to eq(:self)
        expect(self_definition2[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(self_definition2)).to be_empty

        expect(i_definition[:kind]).to eq(:variable_definition)
        expect(i_definition[:line]).to be_nil
        expect(i_definition[:fields].compact.size).to eq(2)
        expect(i_definition[:fields].fetch(:name)).to eq(:i)
        expect(i_definition[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(i_definition)).to be_empty

        expect(return_value4[:kind]).to eq(:variable_definition)
        expect(return_value4[:line]).to be_nil
        expect(return_value4[:fields].compact.size).to eq(1)
        expect(return_value4[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(return_value4)).to be_empty

        expect(return_value5[:kind]).to eq(:variable_definition)
        expect(return_value5[:line]).to be_nil
        expect(return_value5[:fields].compact.size).to eq(1)
        expect(return_value5[:fields].fetch(:type)).to eq(:"Proc[(Int32) -> nil]")
        expect(populated_blocks(return_value5)).to be_empty
        expect(children(times_method_scope, :body).size).to eq(3)

        expect(write_i[:kind]).to eq(:write)
        expect(write_i[:line]).to eql(10)
        expect(write_i[:fields].compact).to be_empty
        expect(populated_blocks(write_i).keys).to contain_exactly(:target, :value)
        expect(write_i[:blocks][:target][:reachable]).to be_nil
        expect(children(write_i, :target).size).to eq(1)

        expect(local_variable_target_node[:kind]).to eq(:local_variable_target)
        expect(local_variable_target_node[:line]).to eql(10)
        expect(local_variable_target_node[:fields].compact.size).to eq(1)
        expect(local_variable_target_node[:fields].fetch(:variable)).to eql(i_definition.fetch(:id))
        expect(populated_blocks(local_variable_target_node)).to be_empty
        expect(write_i[:blocks][:value][:reachable]).to be_nil
        expect(children(write_i, :value).size).to eq(1)

        expect(integer_node2[:kind]).to eq(:integer)
        expect(integer_node2[:line]).to eql(10)
        expect(integer_node2[:fields].compact.size).to eq(1)
        expect(integer_node2[:fields].fetch(:value)).to eql(0)
        expect(populated_blocks(integer_node2)).to be_empty

        expect(while_node[:kind]).to eq(:while)
        expect(while_node[:line]).to eql(11)
        expect(while_node[:fields].compact.size).to eq(2)
        expect(while_node[:fields].fetch(:begin_modifier)).to be(false)
        expect(while_node[:fields].fetch(:type)).to eq(:nil)
        expect(populated_blocks(while_node).keys).to contain_exactly(:statements, :predicate)
        expect(while_node[:blocks][:statements][:reachable]).to be(true)
        expect(children(while_node, :statements).size).to eq(2)

        expect(yield_node[:kind]).to eq(:yield)
        expect(yield_node[:line]).to eql(12)
        expect(yield_node[:fields].compact.size).to eq(3)
        expect(yield_node[:fields].fetch(:block_parameter)).to eql(return_value5.fetch(:id))
        expect(yield_node[:fields].fetch(:callees).size).to eq(3)
        expect(yield_node[:fields].fetch(:callees).fetch(0)).to eql(block_node.fetch(:id))
        expect(yield_node[:fields].fetch(:callees).fetch(1)).to eql(block_node2.fetch(:id))
        expect(yield_node[:fields].fetch(:callees).fetch(2)).to eql(block_node3.fetch(:id))
        expect(yield_node[:fields].fetch(:type)).to eq(:nil)
        expect(populated_blocks(yield_node).keys).to contain_exactly(:arguments)
        expect(yield_node[:blocks][:arguments][:reachable]).to be_nil
        expect(children(yield_node, :arguments).size).to eq(1)

        expect(argument_node[:kind]).to eq(:argument)
        expect(argument_node[:line]).to eql(12)
        expect(argument_node[:fields].compact).to be_empty
        expect(populated_blocks(argument_node).keys).to contain_exactly(:value)
        expect(argument_node[:blocks][:value][:reachable]).to be_nil
        expect(children(argument_node, :value).size).to eq(1)

        expect(local_variable_read_node[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node[:line]).to eql(12)
        expect(local_variable_read_node[:fields].compact.size).to eq(2)
        expect(local_variable_read_node[:fields].fetch(:variable)).to eql(i_definition.fetch(:id))
        expect(local_variable_read_node[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(local_variable_read_node)).to be_empty

        expect(write_i2[:kind]).to eq(:write)
        expect(write_i2[:line]).to eql(13)
        expect(write_i2[:fields].compact).to be_empty
        expect(populated_blocks(write_i2).keys).to contain_exactly(:target, :value)
        expect(write_i2[:blocks][:target][:reachable]).to be_nil
        expect(children(write_i2, :target).size).to eq(1)

        expect(local_variable_target_node2[:kind]).to eq(:local_variable_target)
        expect(local_variable_target_node2[:line]).to eql(13)
        expect(local_variable_target_node2[:fields].compact.size).to eq(1)
        expect(local_variable_target_node2[:fields].fetch(:variable)).to eql(i_definition.fetch(:id))
        expect(populated_blocks(local_variable_target_node2)).to be_empty
        expect(children(write_i2, :value).size).to eq(1)

        expect(operator_call[:kind]).to eq(:call)
        expect(operator_call[:line]).to eql(13)
        expect(operator_call[:fields].compact.size).to eq(6)
        expect(operator_call[:fields].fetch(:name)).to eq(:+)
        expect(operator_call[:fields].fetch(:safe_navigation)).to be(false)
        expect(operator_call[:fields].fetch(:forwarding)).to be(false)
        expect(operator_call[:fields].fetch(:attribute_write)).to be(false)
        expect(operator_call[:fields].fetch(:callee)).to eql(operator_method3.fetch(:id))
        expect(operator_call[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(operator_call).keys).to contain_exactly(:receiver, :arguments)
        expect(operator_call[:blocks][:receiver][:reachable]).to be_nil
        expect(children(operator_call, :receiver).size).to eq(1)

        expect(local_variable_read_node2[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node2[:line]).to eql(13)
        expect(local_variable_read_node2[:fields].compact.size).to eq(2)
        expect(local_variable_read_node2[:fields].fetch(:variable)).to eql(i_definition.fetch(:id))
        expect(local_variable_read_node2[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(local_variable_read_node2)).to be_empty
        expect(operator_call[:blocks][:arguments][:reachable]).to be_nil
        expect(children(operator_call, :arguments).size).to eq(1)

        expect(argument_node2[:kind]).to eq(:argument)
        expect(argument_node2[:line]).to eql(13)
        expect(argument_node2[:fields].compact.size).to eq(1)
        expect(argument_node2[:fields].fetch(:parameter)).to eql(other_definition3.fetch(:id))
        expect(populated_blocks(argument_node2).keys).to contain_exactly(:value)
        expect(argument_node2[:blocks][:value][:reachable]).to be_nil
        expect(children(argument_node2, :value).size).to eq(1)

        expect(integer_node3[:kind]).to eq(:integer)
        expect(integer_node3[:line]).to eql(13)
        expect(integer_node3[:fields].compact.size).to eq(1)
        expect(integer_node3[:fields].fetch(:value)).to eql(1)
        expect(populated_blocks(integer_node3)).to be_empty
        expect(children(while_node, :predicate).size).to eq(1)

        expect(operator_call2[:kind]).to eq(:call)
        expect(operator_call2[:line]).to eql(11)
        expect(operator_call2[:fields].compact.size).to eq(6)
        expect(operator_call2[:fields].fetch(:name)).to eq(:<)
        expect(operator_call2[:fields].fetch(:safe_navigation)).to be(false)
        expect(operator_call2[:fields].fetch(:forwarding)).to be(false)
        expect(operator_call2[:fields].fetch(:attribute_write)).to be(false)
        expect(operator_call2[:fields].fetch(:callee)).to eql(operator_method.fetch(:id))
        expect(operator_call2[:fields].fetch(:type)).to eq(:Bool)
        expect(populated_blocks(operator_call2).keys).to contain_exactly(:receiver, :arguments)
        expect(operator_call2[:blocks][:receiver][:reachable]).to be_nil
        expect(children(operator_call2, :receiver).size).to eq(1)

        expect(local_variable_read_node3[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node3[:line]).to eql(11)
        expect(local_variable_read_node3[:fields].compact.size).to eq(2)
        expect(local_variable_read_node3[:fields].fetch(:variable)).to eql(i_definition.fetch(:id))
        expect(local_variable_read_node3[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(local_variable_read_node3)).to be_empty
        expect(operator_call2[:blocks][:arguments][:reachable]).to be_nil
        expect(children(operator_call2, :arguments).size).to eq(1)

        expect(argument_node3[:kind]).to eq(:argument)
        expect(argument_node3[:line]).to eql(11)
        expect(argument_node3[:fields].compact.size).to eq(1)
        expect(argument_node3[:fields].fetch(:parameter)).to eql(other_definition.fetch(:id))
        expect(populated_blocks(argument_node3).keys).to contain_exactly(:value)
        expect(argument_node3[:blocks][:value][:reachable]).to be_nil
        expect(children(argument_node3, :value).size).to eq(1)

        expect(local_variable_read_node4[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node4[:line]).to eql(11)
        expect(local_variable_read_node4[:fields].compact.size).to eq(2)
        expect(local_variable_read_node4[:fields].fetch(:variable)).to eql(self_definition2.fetch(:id))
        expect(local_variable_read_node4[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(local_variable_read_node4)).to be_empty

        expect(read_node[:kind]).to eq(:local_variable_read)
        expect(read_node[:line]).to eql(15)
        expect(read_node[:fields].compact.size).to eq(2)
        expect(read_node[:fields].fetch(:variable)).to eql(self_definition2.fetch(:id))
        expect(read_node[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(read_node)).to be_empty

        expect(times_method2[:kind]).to eq(:method_definition)
        expect(times_method2[:line]).to eql(9)
        expect(times_method2[:fields].compact.size).to eq(4)
        expect(times_method2[:fields].fetch(:name)).to eq(:times)
        expect(times_method2[:fields].fetch(:kind)).to eq(:def)
        expect(times_method2[:fields].fetch(:forwarding)).to be(false)
        expect(times_method2[:fields].fetch(:return_variable)).to eql(return_value6.fetch(:id))
        expect(populated_blocks(times_method2).keys).to contain_exactly(:block_parameter, :body)
        expect(times_method2[:blocks][:block_parameter][:reachable]).to be_nil
        expect(children(times_method2, :block_parameter).size).to eq(1)

        expect(parameter_node5[:kind]).to eq(:parameter)
        expect(parameter_node5[:line]).to be_nil
        expect(parameter_node5[:fields].compact.size).to eq(1)
        expect(parameter_node5[:fields].fetch(:variable)).to eql(return_value7.fetch(:id))
        expect(populated_blocks(parameter_node5)).to be_empty
        expect(children(times_method2, :body).size).to eq(1)

        expect(times_method2_scope[:kind]).to eq(:scope)
        expect(times_method2_scope[:line]).to eql(9)
        expect(times_method2_scope[:fields].compact).to be_empty
        expect(populated_blocks(times_method2_scope).keys).to contain_exactly(:variables, :body)
        expect(times_method2_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(times_method2_scope, :variables).size).to eq(4)

        expect(self_definition3[:kind]).to eq(:variable_definition)
        expect(self_definition3[:line]).to be_nil
        expect(self_definition3[:fields].compact.size).to eq(2)
        expect(self_definition3[:fields].fetch(:name)).to eq(:self)
        expect(self_definition3[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(self_definition3)).to be_empty

        expect(i_definition2[:kind]).to eq(:variable_definition)
        expect(i_definition2[:line]).to be_nil
        expect(i_definition2[:fields].compact.size).to eq(2)
        expect(i_definition2[:fields].fetch(:name)).to eq(:i)
        expect(i_definition2[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(i_definition2)).to be_empty

        expect(return_value6[:kind]).to eq(:variable_definition)
        expect(return_value6[:line]).to be_nil
        expect(return_value6[:fields].compact.size).to eq(1)
        expect(return_value6[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(return_value6)).to be_empty

        expect(return_value7[:kind]).to eq(:variable_definition)
        expect(return_value7[:line]).to be_nil
        expect(return_value7[:fields].compact.size).to eq(1)
        expect(return_value7[:fields].fetch(:type)).to eq(:"Proc[(Int32) -> never]")
        expect(populated_blocks(return_value7)).to be_empty
        expect(children(times_method2_scope, :body).size).to eq(3)

        expect(write_i3[:kind]).to eq(:write)
        expect(write_i3[:line]).to eql(10)
        expect(write_i3[:fields].compact).to be_empty
        expect(populated_blocks(write_i3).keys).to contain_exactly(:target, :value)
        expect(write_i3[:blocks][:target][:reachable]).to be_nil
        expect(children(write_i3, :target).size).to eq(1)

        expect(local_variable_target_node3[:kind]).to eq(:local_variable_target)
        expect(local_variable_target_node3[:line]).to eql(10)
        expect(local_variable_target_node3[:fields].compact.size).to eq(1)
        expect(local_variable_target_node3[:fields].fetch(:variable)).to eql(i_definition2.fetch(:id))
        expect(populated_blocks(local_variable_target_node3)).to be_empty
        expect(write_i3[:blocks][:value][:reachable]).to be_nil
        expect(children(write_i3, :value).size).to eq(1)

        expect(integer_node4[:kind]).to eq(:integer)
        expect(integer_node4[:line]).to eql(10)
        expect(integer_node4[:fields].compact.size).to eq(1)
        expect(integer_node4[:fields].fetch(:value)).to eql(0)
        expect(populated_blocks(integer_node4)).to be_empty

        expect(while_node2[:kind]).to eq(:while)
        expect(while_node2[:line]).to eql(11)
        expect(while_node2[:fields].compact.size).to eq(2)
        expect(while_node2[:fields].fetch(:begin_modifier)).to be(false)
        expect(while_node2[:fields].fetch(:type)).to eq(:nil)
        expect(populated_blocks(while_node2).keys).to contain_exactly(:statements, :predicate)
        expect(while_node2[:blocks][:statements][:reachable]).to be(true)
        expect(children(while_node2, :statements).size).to eq(2)

        expect(yield_node2[:kind]).to eq(:yield)
        expect(yield_node2[:line]).to eql(12)
        expect(yield_node2[:fields].compact.size).to eq(3)
        expect(yield_node2[:fields].fetch(:block_parameter)).to eql(return_value7.fetch(:id))
        expect(yield_node2[:fields].fetch(:callees)).to match([eql(block_node4.fetch(:id))])
        expect(yield_node2[:fields].fetch(:type)).to eq(:never)
        expect(populated_blocks(yield_node2).keys).to contain_exactly(:arguments)
        expect(yield_node2[:blocks][:arguments][:reachable]).to be_nil
        expect(children(yield_node2, :arguments).size).to eq(1)

        expect(argument_node4[:kind]).to eq(:argument)
        expect(argument_node4[:line]).to eql(12)
        expect(argument_node4[:fields].compact).to be_empty
        expect(populated_blocks(argument_node4).keys).to contain_exactly(:value)
        expect(argument_node4[:blocks][:value][:reachable]).to be_nil
        expect(children(argument_node4, :value).size).to eq(1)

        expect(local_variable_read_node5[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node5[:line]).to eql(12)
        expect(local_variable_read_node5[:fields].compact.size).to eq(2)
        expect(local_variable_read_node5[:fields].fetch(:variable)).to eql(i_definition2.fetch(:id))
        expect(local_variable_read_node5[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(local_variable_read_node5)).to be_empty

        expect(write_i4[:kind]).to eq(:write)
        expect(write_i4[:line]).to eql(13)
        expect(write_i4[:fields].compact).to be_empty
        expect(populated_blocks(write_i4).keys).to contain_exactly(:target, :value)
        expect(write_i4[:blocks][:target][:reachable]).to be_nil
        expect(children(write_i4, :target).size).to eq(1)

        expect(local_variable_target_node4[:kind]).to eq(:local_variable_target)
        expect(local_variable_target_node4[:line]).to eql(13)
        expect(local_variable_target_node4[:fields].compact.size).to eq(1)
        expect(local_variable_target_node4[:fields].fetch(:variable)).to eql(i_definition2.fetch(:id))
        expect(populated_blocks(local_variable_target_node4)).to be_empty
        expect(children(write_i4, :value).size).to eq(1)

        expect(operator_call3[:kind]).to eq(:call)
        expect(operator_call3[:line]).to eql(13)
        expect(operator_call3[:fields].compact.size).to eq(6)
        expect(operator_call3[:fields].fetch(:name)).to eq(:+)
        expect(operator_call3[:fields].fetch(:safe_navigation)).to be(false)
        expect(operator_call3[:fields].fetch(:forwarding)).to be(false)
        expect(operator_call3[:fields].fetch(:attribute_write)).to be(false)
        expect(operator_call3[:fields].fetch(:callee)).to eql(operator_method3.fetch(:id))
        expect(operator_call3[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(operator_call3).keys).to contain_exactly(:receiver, :arguments)
        expect(operator_call3[:blocks][:receiver][:reachable]).to be_nil
        expect(children(operator_call3, :receiver).size).to eq(1)

        expect(local_variable_read_node6[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node6[:line]).to eql(13)
        expect(local_variable_read_node6[:fields].compact.size).to eq(2)
        expect(local_variable_read_node6[:fields].fetch(:variable)).to eql(i_definition2.fetch(:id))
        expect(local_variable_read_node6[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(local_variable_read_node6)).to be_empty
        expect(operator_call3[:blocks][:arguments][:reachable]).to be_nil
        expect(children(operator_call3, :arguments).size).to eq(1)

        expect(argument_node5[:kind]).to eq(:argument)
        expect(argument_node5[:line]).to eql(13)
        expect(argument_node5[:fields].compact.size).to eq(1)
        expect(argument_node5[:fields].fetch(:parameter)).to eql(other_definition3.fetch(:id))
        expect(populated_blocks(argument_node5).keys).to contain_exactly(:value)
        expect(argument_node5[:blocks][:value][:reachable]).to be_nil
        expect(children(argument_node5, :value).size).to eq(1)

        expect(integer_node5[:kind]).to eq(:integer)
        expect(integer_node5[:line]).to eql(13)
        expect(integer_node5[:fields].compact.size).to eq(1)
        expect(integer_node5[:fields].fetch(:value)).to eql(1)
        expect(populated_blocks(integer_node5)).to be_empty
        expect(children(while_node2, :predicate).size).to eq(1)

        expect(operator_call4[:kind]).to eq(:call)
        expect(operator_call4[:line]).to eql(11)
        expect(operator_call4[:fields].compact.size).to eq(6)
        expect(operator_call4[:fields].fetch(:name)).to eq(:<)
        expect(operator_call4[:fields].fetch(:safe_navigation)).to be(false)
        expect(operator_call4[:fields].fetch(:forwarding)).to be(false)
        expect(operator_call4[:fields].fetch(:attribute_write)).to be(false)
        expect(operator_call4[:fields].fetch(:callee)).to eql(operator_method.fetch(:id))
        expect(operator_call4[:fields].fetch(:type)).to eq(:Bool)
        expect(populated_blocks(operator_call4).keys).to contain_exactly(:receiver, :arguments)
        expect(operator_call4[:blocks][:receiver][:reachable]).to be_nil
        expect(children(operator_call4, :receiver).size).to eq(1)

        expect(local_variable_read_node7[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node7[:line]).to eql(11)
        expect(local_variable_read_node7[:fields].compact.size).to eq(2)
        expect(local_variable_read_node7[:fields].fetch(:variable)).to eql(i_definition2.fetch(:id))
        expect(local_variable_read_node7[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(local_variable_read_node7)).to be_empty
        expect(operator_call4[:blocks][:arguments][:reachable]).to be_nil
        expect(children(operator_call4, :arguments).size).to eq(1)

        expect(argument_node6[:kind]).to eq(:argument)
        expect(argument_node6[:line]).to eql(11)
        expect(argument_node6[:fields].compact.size).to eq(1)
        expect(argument_node6[:fields].fetch(:parameter)).to eql(other_definition.fetch(:id))
        expect(populated_blocks(argument_node6).keys).to contain_exactly(:value)
        expect(argument_node6[:blocks][:value][:reachable]).to be_nil
        expect(children(argument_node6, :value).size).to eq(1)

        expect(local_variable_read_node8[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node8[:line]).to eql(11)
        expect(local_variable_read_node8[:fields].compact.size).to eq(2)
        expect(local_variable_read_node8[:fields].fetch(:variable)).to eql(self_definition3.fetch(:id))
        expect(local_variable_read_node8[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(local_variable_read_node8)).to be_empty

        expect(read_node2[:kind]).to eq(:local_variable_read)
        expect(read_node2[:line]).to eql(15)
        expect(read_node2[:fields].compact.size).to eq(2)
        expect(read_node2[:fields].fetch(:variable)).to eql(self_definition3.fetch(:id))
        expect(read_node2[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(read_node2)).to be_empty

        expect(apply_method[:kind]).to eq(:method_definition)
        expect(apply_method[:line]).to eql(17)
        expect(apply_method[:fields].compact.size).to eq(4)
        expect(apply_method[:fields].fetch(:name)).to eq(:apply)
        expect(apply_method[:fields].fetch(:kind)).to eq(:def)
        expect(apply_method[:fields].fetch(:forwarding)).to be(false)
        expect(apply_method[:fields].fetch(:return_variable)).to eql(return_value8.fetch(:id))
        expect(populated_blocks(apply_method).keys).to contain_exactly(:block_parameter, :body)
        expect(apply_method[:blocks][:block_parameter][:reachable]).to be_nil
        expect(children(apply_method, :block_parameter).size).to eq(1)

        expect(parameter_node6[:kind]).to eq(:parameter)
        expect(parameter_node6[:line]).to be_nil
        expect(parameter_node6[:fields].compact.size).to eq(1)
        expect(parameter_node6[:fields].fetch(:variable)).to eql(return_value9.fetch(:id))
        expect(populated_blocks(parameter_node6)).to be_empty
        expect(children(apply_method, :body).size).to eq(1)

        expect(apply_method_scope[:kind]).to eq(:scope)
        expect(apply_method_scope[:line]).to eql(17)
        expect(apply_method_scope[:fields].compact).to be_empty
        expect(populated_blocks(apply_method_scope).keys).to contain_exactly(:variables, :body)
        expect(apply_method_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(apply_method_scope, :variables).size).to eq(3)

        expect(self_definition4[:kind]).to eq(:variable_definition)
        expect(self_definition4[:line]).to be_nil
        expect(self_definition4[:fields].compact.size).to eq(2)
        expect(self_definition4[:fields].fetch(:name)).to eq(:self)
        expect(self_definition4[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(self_definition4)).to be_empty

        expect(return_value8[:kind]).to eq(:variable_definition)
        expect(return_value8[:line]).to be_nil
        expect(return_value8[:fields].compact.size).to eq(1)
        expect(return_value8[:fields].fetch(:type)).to eq(:Int32?)
        expect(populated_blocks(return_value8)).to be_empty

        expect(return_value9[:kind]).to eq(:variable_definition)
        expect(return_value9[:line]).to be_nil
        expect(return_value9[:fields].compact.size).to eq(1)
        expect(return_value9[:fields].fetch(:type)).to eq(:"Proc[(Int32) -> Int32?]")
        expect(populated_blocks(return_value9)).to be_empty
        expect(apply_method_scope[:blocks][:body][:reachable]).to be_nil
        expect(children(apply_method_scope, :body).size).to eq(1)

        expect(yield_node3[:kind]).to eq(:yield)
        expect(yield_node3[:line]).to eql(17)
        expect(yield_node3[:fields].compact.size).to eq(3)
        expect(yield_node3[:fields].fetch(:block_parameter)).to eql(return_value9.fetch(:id))
        expect(yield_node3[:fields].fetch(:callees)).to match([eql(block_node5.fetch(:id))])
        expect(yield_node3[:fields].fetch(:type)).to eq(:Int32?)
        expect(populated_blocks(yield_node3).keys).to contain_exactly(:arguments)
        expect(yield_node3[:blocks][:arguments][:reachable]).to be_nil
        expect(children(yield_node3, :arguments).size).to eq(1)

        expect(argument_node7[:kind]).to eq(:argument)
        expect(argument_node7[:line]).to eql(17)
        expect(argument_node7[:fields].compact).to be_empty
        expect(populated_blocks(argument_node7).keys).to contain_exactly(:value)
        expect(argument_node7[:blocks][:value][:reachable]).to be_nil
        expect(children(argument_node7, :value).size).to eq(1)

        expect(local_variable_read_node9[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node9[:line]).to eql(17)
        expect(local_variable_read_node9[:fields].compact.size).to eq(2)
        expect(local_variable_read_node9[:fields].fetch(:variable)).to eql(self_definition4.fetch(:id))
        expect(local_variable_read_node9[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(local_variable_read_node9)).to be_empty

        expect(first_method[:kind]).to eq(:method_definition)
        expect(first_method[:line]).to eql(19)
        expect(first_method[:fields].compact.size).to eq(4)
        expect(first_method[:fields].fetch(:name)).to eq(:first)
        expect(first_method[:fields].fetch(:kind)).to eq(:def)
        expect(first_method[:fields].fetch(:forwarding)).to be(false)
        expect(first_method[:fields].fetch(:return_variable)).to eql(return_value10.fetch(:id))
        expect(populated_blocks(first_method).keys).to contain_exactly(:body)
        expect(children(first_method, :body).size).to eq(1)

        expect(first_method_scope[:kind]).to eq(:scope)
        expect(first_method_scope[:line]).to eql(19)
        expect(first_method_scope[:fields].compact).to be_empty
        expect(populated_blocks(first_method_scope).keys).to contain_exactly(:variables, :body)
        expect(first_method_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(first_method_scope, :variables).size).to eq(2)

        expect(variable_definition_node5[:kind]).to eq(:variable_definition)
        expect(variable_definition_node5[:line]).to be_nil
        expect(variable_definition_node5[:fields].compact.size).to eq(2)
        expect(variable_definition_node5[:fields].fetch(:name)).to eq(:self)
        expect(variable_definition_node5[:fields].fetch(:type)).to eq(:Object)
        expect(populated_blocks(variable_definition_node5)).to be_empty

        expect(return_value10[:kind]).to eq(:variable_definition)
        expect(return_value10[:line]).to be_nil
        expect(return_value10[:fields].compact.size).to eq(1)
        expect(return_value10[:fields].fetch(:type)).to eq(:Int32?)
        expect(populated_blocks(return_value10)).to be_empty
        expect(children(first_method_scope, :body).size).to eq(1)

        expect(times_call[:kind]).to eq(:call)
        expect(times_call[:line]).to eql(19)
        expect(times_call[:fields].compact.size).to eq(6)
        expect(times_call[:fields].fetch(:name)).to eq(:times)
        expect(times_call[:fields].fetch(:safe_navigation)).to be(false)
        expect(times_call[:fields].fetch(:forwarding)).to be(false)
        expect(times_call[:fields].fetch(:attribute_write)).to be(false)
        expect(times_call[:fields].fetch(:callee)).to eql(times_method.fetch(:id))
        expect(times_call[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(times_call).keys).to contain_exactly(:receiver, :block)
        expect(times_call[:blocks][:receiver][:reachable]).to be_nil
        expect(children(times_call, :receiver).size).to eq(1)

        expect(integer_node6[:kind]).to eq(:integer)
        expect(integer_node6[:line]).to eql(19)
        expect(integer_node6[:fields].compact.size).to eq(1)
        expect(integer_node6[:fields].fetch(:value)).to eql(5)
        expect(populated_blocks(integer_node6)).to be_empty
        expect(children(times_call, :block).size).to eq(1)

        expect(block_node[:kind]).to eq(:block)
        expect(block_node[:line]).to eql(19)
        expect(block_node[:fields].compact.size).to eq(2)
        expect(block_node[:fields].fetch(:trailing_comma)).to be(false)
        expect(block_node[:fields].fetch(:return_variable)).to eql(return_value11.fetch(:id))
        expect(populated_blocks(block_node).keys).to contain_exactly(:positional_parameters, :body)
        expect(block_node[:blocks][:positional_parameters][:reachable]).to be_nil
        expect(children(block_node, :positional_parameters).size).to eq(1)

        expect(parameter_node7[:kind]).to eq(:parameter)
        expect(parameter_node7[:line]).to eql(19)
        expect(parameter_node7[:fields].compact.size).to eq(1)
        expect(parameter_node7[:fields].fetch(:variable)).to eql(i_definition3.fetch(:id))
        expect(populated_blocks(parameter_node7)).to be_empty
        expect(children(block_node, :body).size).to eq(1)

        expect(block_scope[:kind]).to eq(:scope)
        expect(block_scope[:line]).to eql(19)
        expect(block_scope[:fields].compact).to be_empty
        expect(populated_blocks(block_scope).keys).to contain_exactly(:variables, :body)
        expect(block_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(block_scope, :variables).size).to eq(2)

        expect(i_definition3[:kind]).to eq(:variable_definition)
        expect(i_definition3[:line]).to be_nil
        expect(i_definition3[:fields].compact.size).to eq(2)
        expect(i_definition3[:fields].fetch(:name)).to eq(:i)
        expect(i_definition3[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(i_definition3)).to be_empty

        expect(return_value11[:kind]).to eq(:variable_definition)
        expect(return_value11[:line]).to be_nil
        expect(return_value11[:fields].compact.size).to eq(1)
        expect(return_value11[:fields].fetch(:type)).to eq(:nil)
        expect(populated_blocks(return_value11)).to be_empty
        expect(children(block_scope, :body).size).to eq(1)

        expect(conditional[:kind]).to eq(:if)
        expect(conditional[:line]).to eql(19)
        expect(conditional[:fields].compact.size).to eq(1)
        expect(conditional[:fields].fetch(:type)).to eq(:nil)
        expect(populated_blocks(conditional).keys).to contain_exactly(:statements, :subsequent, :predicate)
        expect(conditional[:blocks][:statements][:reachable]).to be(true)
        expect(children(conditional, :statements).size).to eq(1)

        expect(return_node[:kind]).to eq(:return)
        expect(return_node[:line]).to eql(19)
        expect(return_node[:fields].compact.size).to eq(1)
        expect(return_node[:fields].fetch(:target)).to eql(first_method.fetch(:id))
        expect(populated_blocks(return_node).keys).to contain_exactly(:value)
        expect(return_node[:blocks][:value][:reachable]).to be_nil
        expect(children(return_node, :value).size).to eq(1)

        expect(nil_node[:kind]).to eq(:nil)
        expect(nil_node[:line]).to eql(19)
        expect(nil_node[:fields].compact).to be_empty
        expect(populated_blocks(nil_node)).to be_empty
        expect(conditional[:blocks][:subsequent][:reachable]).to be(true)
        expect(children(conditional, :subsequent).size).to eq(0)
        expect(children(conditional, :predicate).size).to eq(1)

        expect(operator_call5[:kind]).to eq(:call)
        expect(operator_call5[:line]).to eql(19)
        expect(operator_call5[:fields].compact.size).to eq(6)
        expect(operator_call5[:fields].fetch(:name)).to eq(:==)
        expect(operator_call5[:fields].fetch(:safe_navigation)).to be(false)
        expect(operator_call5[:fields].fetch(:forwarding)).to be(false)
        expect(operator_call5[:fields].fetch(:attribute_write)).to be(false)
        expect(operator_call5[:fields].fetch(:callee)).to eql(operator_method2.fetch(:id))
        expect(operator_call5[:fields].fetch(:type)).to eq(:Bool)
        expect(populated_blocks(operator_call5).keys).to contain_exactly(:receiver, :arguments)
        expect(operator_call5[:blocks][:receiver][:reachable]).to be_nil
        expect(children(operator_call5, :receiver).size).to eq(1)

        expect(local_variable_read_node10[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node10[:line]).to eql(19)
        expect(local_variable_read_node10[:fields].compact.size).to eq(2)
        expect(local_variable_read_node10[:fields].fetch(:variable)).to eql(i_definition3.fetch(:id))
        expect(local_variable_read_node10[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(local_variable_read_node10)).to be_empty
        expect(operator_call5[:blocks][:arguments][:reachable]).to be_nil
        expect(children(operator_call5, :arguments).size).to eq(1)

        expect(argument_node8[:kind]).to eq(:argument)
        expect(argument_node8[:line]).to eql(19)
        expect(argument_node8[:fields].compact.size).to eq(1)
        expect(argument_node8[:fields].fetch(:parameter)).to eql(other_definition2.fetch(:id))
        expect(populated_blocks(argument_node8).keys).to contain_exactly(:value)
        expect(argument_node8[:blocks][:value][:reachable]).to be_nil
        expect(children(argument_node8, :value).size).to eq(1)

        expect(integer_node7[:kind]).to eq(:integer)
        expect(integer_node7[:line]).to eql(19)
        expect(integer_node7[:fields].compact.size).to eq(1)
        expect(integer_node7[:fields].fetch(:value)).to eql(2)
        expect(populated_blocks(integer_node7)).to be_empty

        expect(write_f[:kind]).to eq(:write)
        expect(write_f[:line]).to eql(20)
        expect(write_f[:fields].compact).to be_empty
        expect(populated_blocks(write_f).keys).to contain_exactly(:target, :value)
        expect(write_f[:blocks][:target][:reachable]).to be_nil
        expect(children(write_f, :target).size).to eq(1)

        expect(local_variable_target_node5[:kind]).to eq(:local_variable_target)
        expect(local_variable_target_node5[:line]).to eql(20)
        expect(local_variable_target_node5[:fields].compact.size).to eq(1)
        expect(local_variable_target_node5[:fields].fetch(:variable)).to eql(f_definition.fetch(:id))
        expect(populated_blocks(local_variable_target_node5)).to be_empty
        expect(write_f[:blocks][:value][:reachable]).to be_nil
        expect(children(write_f, :value).size).to eq(1)

        expect(call_node[:kind]).to eq(:call)
        expect(call_node[:line]).to eql(20)
        expect(call_node[:fields].compact.size).to eq(6)
        expect(call_node[:fields].fetch(:name)).to eq(:first)
        expect(call_node[:fields].fetch(:safe_navigation)).to be(false)
        expect(call_node[:fields].fetch(:forwarding)).to be(false)
        expect(call_node[:fields].fetch(:attribute_write)).to be(false)
        expect(call_node[:fields].fetch(:callee)).to eql(first_method.fetch(:id))
        expect(call_node[:fields].fetch(:type)).to eq(:Int32?)
        expect(populated_blocks(call_node)).to be_empty

        expect(write_v[:kind]).to eq(:write)
        expect(write_v[:line]).to eql(21)
        expect(write_v[:fields].compact).to be_empty
        expect(populated_blocks(write_v).keys).to contain_exactly(:target, :value)
        expect(write_v[:blocks][:target][:reachable]).to be_nil
        expect(children(write_v, :target).size).to eq(1)

        expect(local_variable_target_node6[:kind]).to eq(:local_variable_target)
        expect(local_variable_target_node6[:line]).to eql(21)
        expect(local_variable_target_node6[:fields].compact.size).to eq(1)
        expect(local_variable_target_node6[:fields].fetch(:variable)).to eql(v_definition.fetch(:id))
        expect(populated_blocks(local_variable_target_node6)).to be_empty
        expect(children(write_v, :value).size).to eq(1)

        expect(times_call2[:kind]).to eq(:call)
        expect(times_call2[:line]).to eql(21)
        expect(times_call2[:fields].compact.size).to eq(6)
        expect(times_call2[:fields].fetch(:name)).to eq(:times)
        expect(times_call2[:fields].fetch(:safe_navigation)).to be(false)
        expect(times_call2[:fields].fetch(:forwarding)).to be(false)
        expect(times_call2[:fields].fetch(:attribute_write)).to be(false)
        expect(times_call2[:fields].fetch(:callee)).to eql(times_method.fetch(:id))
        expect(times_call2[:fields].fetch(:type)).to eq(:Int32?)
        expect(populated_blocks(times_call2).keys).to contain_exactly(:receiver, :block)
        expect(times_call2[:blocks][:receiver][:reachable]).to be_nil
        expect(children(times_call2, :receiver).size).to eq(1)

        expect(integer_node8[:kind]).to eq(:integer)
        expect(integer_node8[:line]).to eql(21)
        expect(integer_node8[:fields].compact.size).to eq(1)
        expect(integer_node8[:fields].fetch(:value)).to eql(5)
        expect(populated_blocks(integer_node8)).to be_empty
        expect(children(times_call2, :block).size).to eq(1)

        expect(block_node2[:kind]).to eq(:block)
        expect(block_node2[:line]).to eql(21)
        expect(block_node2[:fields].compact.size).to eq(2)
        expect(block_node2[:fields].fetch(:trailing_comma)).to be(false)
        expect(block_node2[:fields].fetch(:return_variable)).to eql(return_value12.fetch(:id))
        expect(populated_blocks(block_node2).keys).to contain_exactly(:positional_parameters, :body)
        expect(block_node2[:blocks][:positional_parameters][:reachable]).to be_nil
        expect(children(block_node2, :positional_parameters).size).to eq(1)

        expect(parameter_node8[:kind]).to eq(:parameter)
        expect(parameter_node8[:line]).to eql(21)
        expect(parameter_node8[:fields].compact.size).to eq(1)
        expect(parameter_node8[:fields].fetch(:variable)).to eql(i_definition4.fetch(:id))
        expect(populated_blocks(parameter_node8)).to be_empty
        expect(children(block_node2, :body).size).to eq(1)

        expect(block_node2_scope[:kind]).to eq(:scope)
        expect(block_node2_scope[:line]).to eql(21)
        expect(block_node2_scope[:fields].compact).to be_empty
        expect(populated_blocks(block_node2_scope).keys).to contain_exactly(:variables, :body)
        expect(block_node2_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(block_node2_scope, :variables).size).to eq(2)

        expect(i_definition4[:kind]).to eq(:variable_definition)
        expect(i_definition4[:line]).to be_nil
        expect(i_definition4[:fields].compact.size).to eq(2)
        expect(i_definition4[:fields].fetch(:name)).to eq(:i)
        expect(i_definition4[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(i_definition4)).to be_empty

        expect(return_value12[:kind]).to eq(:variable_definition)
        expect(return_value12[:line]).to be_nil
        expect(return_value12[:fields].compact.size).to eq(1)
        expect(return_value12[:fields].fetch(:type)).to eq(:nil)
        expect(populated_blocks(return_value12)).to be_empty
        expect(children(block_node2_scope, :body).size).to eq(1)

        expect(conditional2[:kind]).to eq(:if)
        expect(conditional2[:line]).to eql(21)
        expect(conditional2[:fields].compact.size).to eq(1)
        expect(conditional2[:fields].fetch(:type)).to eq(:nil)
        expect(populated_blocks(conditional2).keys).to contain_exactly(:statements, :subsequent, :predicate)
        expect(conditional2[:blocks][:statements][:reachable]).to be(true)
        expect(children(conditional2, :statements).size).to eq(1)

        expect(break_node[:kind]).to eq(:break)
        expect(break_node[:line]).to eql(21)
        expect(break_node[:fields].compact.size).to eq(1)
        expect(break_node[:fields].fetch(:target)).to eql(block_node2.fetch(:id))
        expect(populated_blocks(break_node)).to be_empty
        expect(conditional2[:blocks][:subsequent][:reachable]).to be(true)
        expect(children(conditional2, :subsequent).size).to eq(0)
        expect(children(conditional2, :predicate).size).to eq(1)

        expect(operator_call6[:kind]).to eq(:call)
        expect(operator_call6[:line]).to eql(21)
        expect(operator_call6[:fields].compact.size).to eq(6)
        expect(operator_call6[:fields].fetch(:name)).to eq(:==)
        expect(operator_call6[:fields].fetch(:safe_navigation)).to be(false)
        expect(operator_call6[:fields].fetch(:forwarding)).to be(false)
        expect(operator_call6[:fields].fetch(:attribute_write)).to be(false)
        expect(operator_call6[:fields].fetch(:callee)).to eql(operator_method2.fetch(:id))
        expect(operator_call6[:fields].fetch(:type)).to eq(:Bool)
        expect(populated_blocks(operator_call6).keys).to contain_exactly(:receiver, :arguments)
        expect(operator_call6[:blocks][:receiver][:reachable]).to be_nil
        expect(children(operator_call6, :receiver).size).to eq(1)

        expect(local_variable_read_node11[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node11[:line]).to eql(21)
        expect(local_variable_read_node11[:fields].compact.size).to eq(2)
        expect(local_variable_read_node11[:fields].fetch(:variable)).to eql(i_definition4.fetch(:id))
        expect(local_variable_read_node11[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(local_variable_read_node11)).to be_empty
        expect(operator_call6[:blocks][:arguments][:reachable]).to be_nil
        expect(children(operator_call6, :arguments).size).to eq(1)

        expect(argument_node9[:kind]).to eq(:argument)
        expect(argument_node9[:line]).to eql(21)
        expect(argument_node9[:fields].compact.size).to eq(1)
        expect(argument_node9[:fields].fetch(:parameter)).to eql(other_definition2.fetch(:id))
        expect(populated_blocks(argument_node9).keys).to contain_exactly(:value)
        expect(argument_node9[:blocks][:value][:reachable]).to be_nil
        expect(children(argument_node9, :value).size).to eq(1)

        expect(integer_node9[:kind]).to eq(:integer)
        expect(integer_node9[:line]).to eql(21)
        expect(integer_node9[:fields].compact.size).to eq(1)
        expect(integer_node9[:fields].fetch(:value)).to eql(2)
        expect(populated_blocks(integer_node9)).to be_empty

        expect(write_u[:kind]).to eq(:write)
        expect(write_u[:line]).to eql(22)
        expect(write_u[:fields].compact).to be_empty
        expect(populated_blocks(write_u).keys).to contain_exactly(:target, :value)
        expect(write_u[:blocks][:target][:reachable]).to be_nil
        expect(children(write_u, :target).size).to eq(1)

        expect(local_variable_target_node7[:kind]).to eq(:local_variable_target)
        expect(local_variable_target_node7[:line]).to eql(22)
        expect(local_variable_target_node7[:fields].compact.size).to eq(1)
        expect(local_variable_target_node7[:fields].fetch(:variable)).to eql(u_definition.fetch(:id))
        expect(populated_blocks(local_variable_target_node7)).to be_empty
        expect(children(write_u, :value).size).to eq(1)

        expect(apply_call[:kind]).to eq(:call)
        expect(apply_call[:line]).to eql(22)
        expect(apply_call[:fields].compact.size).to eq(6)
        expect(apply_call[:fields].fetch(:name)).to eq(:apply)
        expect(apply_call[:fields].fetch(:safe_navigation)).to be(false)
        expect(apply_call[:fields].fetch(:forwarding)).to be(false)
        expect(apply_call[:fields].fetch(:attribute_write)).to be(false)
        expect(apply_call[:fields].fetch(:callee)).to eql(apply_method.fetch(:id))
        expect(apply_call[:fields].fetch(:type)).to eq(:Int32?)
        expect(populated_blocks(apply_call).keys).to contain_exactly(:receiver, :block)
        expect(apply_call[:blocks][:receiver][:reachable]).to be_nil
        expect(children(apply_call, :receiver).size).to eq(1)

        expect(integer_node10[:kind]).to eq(:integer)
        expect(integer_node10[:line]).to eql(22)
        expect(integer_node10[:fields].compact.size).to eq(1)
        expect(integer_node10[:fields].fetch(:value)).to eql(2)
        expect(populated_blocks(integer_node10)).to be_empty
        expect(children(apply_call, :block).size).to eq(1)

        expect(block_node5[:kind]).to eq(:block)
        expect(block_node5[:line]).to eql(22)
        expect(block_node5[:fields].compact.size).to eq(2)
        expect(block_node5[:fields].fetch(:trailing_comma)).to be(false)
        expect(block_node5[:fields].fetch(:return_variable)).to eql(return_value13.fetch(:id))
        expect(populated_blocks(block_node5).keys).to contain_exactly(:positional_parameters, :body)
        expect(block_node5[:blocks][:positional_parameters][:reachable]).to be_nil
        expect(children(block_node5, :positional_parameters).size).to eq(1)

        expect(parameter_node9[:kind]).to eq(:parameter)
        expect(parameter_node9[:line]).to eql(22)
        expect(parameter_node9[:fields].compact.size).to eq(1)
        expect(parameter_node9[:fields].fetch(:variable)).to eql(x_definition.fetch(:id))
        expect(populated_blocks(parameter_node9)).to be_empty
        expect(children(block_node5, :body).size).to eq(1)

        expect(block_node5_scope[:kind]).to eq(:scope)
        expect(block_node5_scope[:line]).to eql(22)
        expect(block_node5_scope[:fields].compact).to be_empty
        expect(populated_blocks(block_node5_scope).keys).to contain_exactly(:variables, :body)
        expect(block_node5_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(block_node5_scope, :variables).size).to eq(2)

        expect(x_definition[:kind]).to eq(:variable_definition)
        expect(x_definition[:line]).to be_nil
        expect(x_definition[:fields].compact.size).to eq(2)
        expect(x_definition[:fields].fetch(:name)).to eq(:x)
        expect(x_definition[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(x_definition)).to be_empty

        expect(return_value13[:kind]).to eq(:variable_definition)
        expect(return_value13[:line]).to be_nil
        expect(return_value13[:fields].compact.size).to eq(1)
        expect(return_value13[:fields].fetch(:type)).to eq(:Int32?)
        expect(populated_blocks(return_value13)).to be_empty
        expect(children(block_node5_scope, :body).size).to eq(2)

        expect(conditional3[:kind]).to eq(:if)
        expect(conditional3[:line]).to eql(22)
        expect(conditional3[:fields].compact.size).to eq(1)
        expect(conditional3[:fields].fetch(:type)).to eq(:nil)
        expect(populated_blocks(conditional3).keys).to contain_exactly(:statements, :subsequent, :predicate)
        expect(conditional3[:blocks][:statements][:reachable]).to be(true)
        expect(children(conditional3, :statements).size).to eq(1)

        expect(next_node[:kind]).to eq(:next)
        expect(next_node[:line]).to eql(22)
        expect(next_node[:fields].compact.size).to eq(1)
        expect(next_node[:fields].fetch(:target)).to eql(block_node5.fetch(:id))
        expect(populated_blocks(next_node)).to be_empty
        expect(conditional3[:blocks][:subsequent][:reachable]).to be(true)
        expect(children(conditional3, :subsequent).size).to eq(0)
        expect(children(conditional3, :predicate).size).to eq(1)

        expect(operator_call7[:kind]).to eq(:call)
        expect(operator_call7[:line]).to eql(22)
        expect(operator_call7[:fields].compact.size).to eq(6)
        expect(operator_call7[:fields].fetch(:name)).to eq(:==)
        expect(operator_call7[:fields].fetch(:safe_navigation)).to be(false)
        expect(operator_call7[:fields].fetch(:forwarding)).to be(false)
        expect(operator_call7[:fields].fetch(:attribute_write)).to be(false)
        expect(operator_call7[:fields].fetch(:callee)).to eql(operator_method2.fetch(:id))
        expect(operator_call7[:fields].fetch(:type)).to eq(:Bool)
        expect(populated_blocks(operator_call7).keys).to contain_exactly(:receiver, :arguments)
        expect(operator_call7[:blocks][:receiver][:reachable]).to be_nil
        expect(children(operator_call7, :receiver).size).to eq(1)

        expect(local_variable_read_node12[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node12[:line]).to eql(22)
        expect(local_variable_read_node12[:fields].compact.size).to eq(2)
        expect(local_variable_read_node12[:fields].fetch(:variable)).to eql(x_definition.fetch(:id))
        expect(local_variable_read_node12[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(local_variable_read_node12)).to be_empty
        expect(operator_call7[:blocks][:arguments][:reachable]).to be_nil
        expect(children(operator_call7, :arguments).size).to eq(1)

        expect(argument_node10[:kind]).to eq(:argument)
        expect(argument_node10[:line]).to eql(22)
        expect(argument_node10[:fields].compact.size).to eq(1)
        expect(argument_node10[:fields].fetch(:parameter)).to eql(other_definition2.fetch(:id))
        expect(populated_blocks(argument_node10).keys).to contain_exactly(:value)
        expect(argument_node10[:blocks][:value][:reachable]).to be_nil
        expect(children(argument_node10, :value).size).to eq(1)

        expect(integer_node11[:kind]).to eq(:integer)
        expect(integer_node11[:line]).to eql(22)
        expect(integer_node11[:fields].compact.size).to eq(1)
        expect(integer_node11[:fields].fetch(:value)).to eql(2)
        expect(populated_blocks(integer_node11)).to be_empty

        expect(integer_node[:kind]).to eq(:integer)
        expect(integer_node[:line]).to eql(22)
        expect(integer_node[:fields].compact.size).to eq(1)
        expect(integer_node[:fields].fetch(:value)).to eql(8)
        expect(populated_blocks(integer_node)).to be_empty

        expect(write_s[:kind]).to eq(:write)
        expect(write_s[:line]).to eql(23)
        expect(write_s[:fields].compact).to be_empty
        expect(populated_blocks(write_s).keys).to contain_exactly(:target, :value)
        expect(write_s[:blocks][:target][:reachable]).to be_nil
        expect(children(write_s, :target).size).to eq(1)

        expect(local_variable_target_node8[:kind]).to eq(:local_variable_target)
        expect(local_variable_target_node8[:line]).to eql(23)
        expect(local_variable_target_node8[:fields].compact.size).to eq(1)
        expect(local_variable_target_node8[:fields].fetch(:variable)).to eql(s_definition.fetch(:id))
        expect(populated_blocks(local_variable_target_node8)).to be_empty
        expect(write_s[:blocks][:value][:reachable]).to be_nil
        expect(children(write_s, :value).size).to eq(1)

        expect(nil_node2[:kind]).to eq(:nil)
        expect(nil_node2[:line]).to eql(23)
        expect(nil_node2[:fields].compact).to be_empty
        expect(populated_blocks(nil_node2)).to be_empty

        expect(times_call4[:kind]).to eq(:call)
        expect(times_call4[:line]).to eql(24)
        expect(times_call4[:fields].compact.size).to eq(6)
        expect(times_call4[:fields].fetch(:name)).to eq(:times)
        expect(times_call4[:fields].fetch(:safe_navigation)).to be(false)
        expect(times_call4[:fields].fetch(:forwarding)).to be(false)
        expect(times_call4[:fields].fetch(:attribute_write)).to be(false)
        expect(times_call4[:fields].fetch(:callee)).to eql(times_method2.fetch(:id))
        expect(times_call4[:fields].fetch(:type)).to eq(:Int32?)
        expect(populated_blocks(times_call4).keys).to contain_exactly(:receiver, :block)
        expect(times_call4[:blocks][:receiver][:reachable]).to be_nil
        expect(children(times_call4, :receiver).size).to eq(1)

        expect(integer_node12[:kind]).to eq(:integer)
        expect(integer_node12[:line]).to eql(24)
        expect(integer_node12[:fields].compact.size).to eq(1)
        expect(integer_node12[:fields].fetch(:value)).to eql(3)
        expect(populated_blocks(integer_node12)).to be_empty
        expect(children(times_call4, :block).size).to eq(1)

        expect(block_node4[:kind]).to eq(:block)
        expect(block_node4[:line]).to eql(24)
        expect(block_node4[:fields].compact.size).to eq(2)
        expect(block_node4[:fields].fetch(:trailing_comma)).to be(false)
        expect(block_node4[:fields].fetch(:return_variable)).to eql(return_value14.fetch(:id))
        expect(populated_blocks(block_node4).keys).to contain_exactly(:positional_parameters, :body)
        expect(block_node4[:blocks][:positional_parameters][:reachable]).to be_nil
        expect(children(block_node4, :positional_parameters).size).to eq(1)

        expect(parameter_node10[:kind]).to eq(:parameter)
        expect(parameter_node10[:line]).to eql(24)
        expect(parameter_node10[:fields].compact.size).to eq(1)
        expect(parameter_node10[:fields].fetch(:variable)).to eql(i_definition5.fetch(:id))
        expect(populated_blocks(parameter_node10)).to be_empty
        expect(children(block_node4, :body).size).to eq(1)

        expect(block_node4_scope[:kind]).to eq(:scope)
        expect(block_node4_scope[:line]).to eql(24)
        expect(block_node4_scope[:fields].compact).to be_empty
        expect(populated_blocks(block_node4_scope).keys).to contain_exactly(:variables, :body)
        expect(block_node4_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(block_node4_scope, :variables).size).to eq(2)

        expect(i_definition5[:kind]).to eq(:variable_definition)
        expect(i_definition5[:line]).to be_nil
        expect(i_definition5[:fields].compact.size).to eq(2)
        expect(i_definition5[:fields].fetch(:name)).to eq(:i)
        expect(i_definition5[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(i_definition5)).to be_empty

        expect(return_value14[:kind]).to eq(:variable_definition)
        expect(return_value14[:line]).to be_nil
        expect(return_value14[:fields].compact.size).to eq(1)
        expect(return_value14[:fields].fetch(:type)).to eq(:never)
        expect(populated_blocks(return_value14)).to be_empty
        expect(block_node4_scope[:blocks][:body][:reachable]).to be_nil
        expect(children(block_node4_scope, :body).size).to eq(2)

        expect(write_node[:kind]).to eq(:write)
        expect(write_node[:line]).to eql(24)
        expect(write_node[:fields].compact).to be_empty
        expect(populated_blocks(write_node).keys).to contain_exactly(:target, :value)
        expect(write_node[:blocks][:target][:reachable]).to be_nil
        expect(children(write_node, :target).size).to eq(1)

        expect(local_variable_target_node9[:kind]).to eq(:local_variable_target)
        expect(local_variable_target_node9[:line]).to eql(24)
        expect(local_variable_target_node9[:fields].compact.size).to eq(1)
        expect(local_variable_target_node9[:fields].fetch(:variable)).to eql(s_definition.fetch(:id))
        expect(populated_blocks(local_variable_target_node9)).to be_empty
        expect(write_node[:blocks][:value][:reachable]).to be_nil
        expect(children(write_node, :value).size).to eq(1)

        expect(local_variable_read_node13[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node13[:line]).to eql(24)
        expect(local_variable_read_node13[:fields].compact.size).to eq(2)
        expect(local_variable_read_node13[:fields].fetch(:variable)).to eql(i_definition5.fetch(:id))
        expect(local_variable_read_node13[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(local_variable_read_node13)).to be_empty

        expect(break_node2[:kind]).to eq(:break)
        expect(break_node2[:line]).to eql(24)
        expect(break_node2[:fields].compact.size).to eq(1)
        expect(break_node2[:fields].fetch(:target)).to eql(block_node4.fetch(:id))
        expect(populated_blocks(break_node2)).to be_empty

        expect(write_t[:kind]).to eq(:write)
        expect(write_t[:line]).to eql(25)
        expect(write_t[:fields].compact).to be_empty
        expect(populated_blocks(write_t).keys).to contain_exactly(:target, :value)
        expect(write_t[:blocks][:target][:reachable]).to be_nil
        expect(children(write_t, :target).size).to eq(1)

        expect(local_variable_target_node10[:kind]).to eq(:local_variable_target)
        expect(local_variable_target_node10[:line]).to eql(25)
        expect(local_variable_target_node10[:fields].compact.size).to eq(1)
        expect(local_variable_target_node10[:fields].fetch(:variable)).to eql(t_definition.fetch(:id))
        expect(populated_blocks(local_variable_target_node10)).to be_empty
        expect(write_t[:blocks][:value][:reachable]).to be_nil
        expect(children(write_t, :value).size).to eq(1)

        expect(local_variable_read_node14[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node14[:line]).to eql(25)
        expect(local_variable_read_node14[:fields].compact.size).to eq(2)
        expect(local_variable_read_node14[:fields].fetch(:variable)).to eql(s_definition.fetch(:id))
        expect(local_variable_read_node14[:fields].fetch(:type)).to eq(:Int32?)
        expect(populated_blocks(local_variable_read_node14)).to be_empty

        expect(write_n[:kind]).to eq(:write)
        expect(write_n[:line]).to eql(26)
        expect(write_n[:fields].compact).to be_empty
        expect(populated_blocks(write_n).keys).to contain_exactly(:target, :value)
        expect(write_n[:blocks][:target][:reachable]).to be_nil
        expect(children(write_n, :target).size).to eq(1)

        expect(local_variable_target_node11[:kind]).to eq(:local_variable_target)
        expect(local_variable_target_node11[:line]).to eql(26)
        expect(local_variable_target_node11[:fields].compact.size).to eq(1)
        expect(local_variable_target_node11[:fields].fetch(:variable)).to eql(n_definition.fetch(:id))
        expect(populated_blocks(local_variable_target_node11)).to be_empty
        expect(write_n[:blocks][:value][:reachable]).to be_nil
        expect(children(write_n, :value).size).to eq(1)

        expect(nil_node3[:kind]).to eq(:nil)
        expect(nil_node3[:line]).to eql(26)
        expect(nil_node3[:fields].compact).to be_empty
        expect(populated_blocks(nil_node3)).to be_empty

        expect(times_call3[:kind]).to eq(:call)
        expect(times_call3[:line]).to eql(27)
        expect(times_call3[:fields].compact.size).to eq(6)
        expect(times_call3[:fields].fetch(:name)).to eq(:times)
        expect(times_call3[:fields].fetch(:safe_navigation)).to be(false)
        expect(times_call3[:fields].fetch(:forwarding)).to be(false)
        expect(times_call3[:fields].fetch(:attribute_write)).to be(false)
        expect(times_call3[:fields].fetch(:callee)).to eql(times_method.fetch(:id))
        expect(times_call3[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(times_call3).keys).to contain_exactly(:receiver, :block)
        expect(times_call3[:blocks][:receiver][:reachable]).to be_nil
        expect(children(times_call3, :receiver).size).to eq(1)

        expect(integer_node13[:kind]).to eq(:integer)
        expect(integer_node13[:line]).to eql(27)
        expect(integer_node13[:fields].compact.size).to eq(1)
        expect(integer_node13[:fields].fetch(:value)).to eql(3)
        expect(populated_blocks(integer_node13)).to be_empty
        expect(children(times_call3, :block).size).to eq(1)

        expect(block_node3[:kind]).to eq(:block)
        expect(block_node3[:line]).to eql(27)
        expect(block_node3[:fields].compact.size).to eq(2)
        expect(block_node3[:fields].fetch(:trailing_comma)).to be(false)
        expect(block_node3[:fields].fetch(:return_variable)).to eql(return_value15.fetch(:id))
        expect(populated_blocks(block_node3).keys).to contain_exactly(:positional_parameters, :body)
        expect(block_node3[:blocks][:positional_parameters][:reachable]).to be_nil
        expect(children(block_node3, :positional_parameters).size).to eq(1)

        expect(parameter_node11[:kind]).to eq(:parameter)
        expect(parameter_node11[:line]).to eql(27)
        expect(parameter_node11[:fields].compact.size).to eq(1)
        expect(parameter_node11[:fields].fetch(:variable)).to eql(i_definition6.fetch(:id))
        expect(populated_blocks(parameter_node11)).to be_empty
        expect(children(block_node3, :body).size).to eq(1)

        expect(block_node3_scope[:kind]).to eq(:scope)
        expect(block_node3_scope[:line]).to eql(27)
        expect(block_node3_scope[:fields].compact).to be_empty
        expect(populated_blocks(block_node3_scope).keys).to contain_exactly(:variables, :body)
        expect(block_node3_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(block_node3_scope, :variables).size).to eq(2)

        expect(i_definition6[:kind]).to eq(:variable_definition)
        expect(i_definition6[:line]).to be_nil
        expect(i_definition6[:fields].compact.size).to eq(2)
        expect(i_definition6[:fields].fetch(:name)).to eq(:i)
        expect(i_definition6[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(i_definition6)).to be_empty

        expect(return_value15[:kind]).to eq(:variable_definition)
        expect(return_value15[:line]).to be_nil
        expect(return_value15[:fields].compact.size).to eq(1)
        expect(return_value15[:fields].fetch(:type)).to eq(:nil)
        expect(populated_blocks(return_value15)).to be_empty
        expect(block_node3_scope[:blocks][:body][:reachable]).to be_nil
        expect(children(block_node3_scope, :body).size).to eq(2)

        expect(write_node2[:kind]).to eq(:write)
        expect(write_node2[:line]).to eql(27)
        expect(write_node2[:fields].compact).to be_empty
        expect(populated_blocks(write_node2).keys).to contain_exactly(:target, :value)
        expect(write_node2[:blocks][:target][:reachable]).to be_nil
        expect(children(write_node2, :target).size).to eq(1)

        expect(local_variable_target_node12[:kind]).to eq(:local_variable_target)
        expect(local_variable_target_node12[:line]).to eql(27)
        expect(local_variable_target_node12[:fields].compact.size).to eq(1)
        expect(local_variable_target_node12[:fields].fetch(:variable)).to eql(n_definition.fetch(:id))
        expect(populated_blocks(local_variable_target_node12)).to be_empty
        expect(write_node2[:blocks][:value][:reachable]).to be_nil
        expect(children(write_node2, :value).size).to eq(1)

        expect(local_variable_read_node15[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node15[:line]).to eql(27)
        expect(local_variable_read_node15[:fields].compact.size).to eq(2)
        expect(local_variable_read_node15[:fields].fetch(:variable)).to eql(i_definition6.fetch(:id))
        expect(local_variable_read_node15[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(local_variable_read_node15)).to be_empty

        expect(next_node2[:kind]).to eq(:next)
        expect(next_node2[:line]).to eql(27)
        expect(next_node2[:fields].compact.size).to eq(1)
        expect(next_node2[:fields].fetch(:target)).to eql(block_node3.fetch(:id))
        expect(populated_blocks(next_node2)).to be_empty

        expect(write_o[:kind]).to eq(:write)
        expect(write_o[:line]).to eql(28)
        expect(write_o[:fields].compact).to be_empty
        expect(populated_blocks(write_o).keys).to contain_exactly(:target, :value)
        expect(write_o[:blocks][:target][:reachable]).to be_nil
        expect(children(write_o, :target).size).to eq(1)

        expect(local_variable_target_node13[:kind]).to eq(:local_variable_target)
        expect(local_variable_target_node13[:line]).to eql(28)
        expect(local_variable_target_node13[:fields].compact.size).to eq(1)
        expect(local_variable_target_node13[:fields].fetch(:variable)).to eql(o_definition.fetch(:id))
        expect(populated_blocks(local_variable_target_node13)).to be_empty
        expect(write_o[:blocks][:value][:reachable]).to be_nil
        expect(children(write_o, :value).size).to eq(1)

        expect(local_variable_read_node16[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node16[:line]).to eql(28)
        expect(local_variable_read_node16[:fields].compact.size).to eq(2)
        expect(local_variable_read_node16[:fields].fetch(:variable)).to eql(n_definition.fetch(:id))
        expect(local_variable_read_node16[:fields].fetch(:type)).to eq(:Int32?)
        expect(populated_blocks(local_variable_read_node16)).to be_empty
      end
    end

    context "with a method that yields and a method that returns the block it receives" do
      let(:source) { <<~RUBY }
        #{prelude}class Integer
          Primitive.native_def :+, function: :add_int, returns: Int, parameters: { other: Int }
          def apply = yield(self)
        end
        class Object
          def keep(&block) = block
        end
        a = 2.apply { |x| x + 1 }
        k = keep { 1.5 }
        n = keep
      RUBY

      let(:integer_class) { statements.fetch(2) }
      let(:integer_class_scope) { children(integer_class, :body).fetch(0) }
      let(:operator_method) { children(integer_class_scope, :body).fetch(0) }
      let(:operator_method_scope) { children(operator_method, :body).fetch(0) }
      let(:return_value) { children(operator_method_scope, :variables).fetch(2) }
      let(:other_definition) { children(operator_method_scope, :variables).fetch(1) }
      let(:apply_method) { children(integer_class_scope, :body).fetch(1) }
      let(:apply_method_scope) { children(apply_method, :body).fetch(0) }
      let(:return_value2) { children(apply_method_scope, :variables).fetch(1) }
      let(:return_value3) { children(apply_method_scope, :variables).fetch(2) }
      let(:write_a) { statements.fetch(4) }
      let(:apply_call) { children(write_a, :value).fetch(0) }
      let(:block_node) { children(apply_call, :block).fetch(0) }
      let(:self_definition2) { children(apply_method_scope, :variables).fetch(0) }
      let(:object_class) { statements.fetch(3) }
      let(:object_class_scope) { children(object_class, :body).fetch(0) }
      let(:keep_method) { children(object_class_scope, :body).fetch(0) }
      let(:keep_method_scope) { children(keep_method, :body).fetch(0) }
      let(:return_value4) { children(keep_method_scope, :variables).fetch(2) }
      let(:block_definition) { children(keep_method_scope, :variables).fetch(1) }
      let(:keep_method2) { children(object_class_scope, :body).fetch(1) }
      let(:keep_method2_scope) { children(keep_method2, :body).fetch(0) }
      let(:return_value5) { children(keep_method2_scope, :variables).fetch(2) }
      let(:block_definition2) { children(keep_method2_scope, :variables).fetch(1) }
      let(:a_definition) { variable_definitions.fetch(1) }
      let(:block_scope) { children(block_node, :body).fetch(0) }
      let(:return_value6) { children(block_scope, :variables).fetch(1) }
      let(:x_definition) { children(block_scope, :variables).fetch(0) }
      let(:k_definition) { variable_definitions.fetch(2) }
      let(:write_k) { statements.fetch(5) }
      let(:keep_call) { children(write_k, :value).fetch(0) }
      let(:block_node2) { children(keep_call, :block).fetch(0) }
      let(:block_node2_scope) { children(block_node2, :body).fetch(0) }
      let(:return_value7) { children(block_node2_scope, :variables).fetch(0) }
      let(:n_definition) { variable_definitions.fetch(3) }
      let(:operator_call) { children(block_scope, :body).fetch(0) }
      let(:write_n) { statements.fetch(6) }
      let(:constant_read_node) { children(integer_class, :constant_path).fetch(0) }
      let(:variable_definition_node) { children(integer_class_scope, :variables).fetch(0) }
      let(:parameter_node) { children(operator_method, :positional_parameters).fetch(0) }
      let(:variable_definition_node2) { children(operator_method_scope, :variables).fetch(0) }
      let(:parameter_node2) { children(apply_method, :block_parameter).fetch(0) }
      let(:yield_node) { children(apply_method_scope, :body).fetch(0) }
      let(:argument_node) { children(yield_node, :arguments).fetch(0) }
      let(:local_variable_read_node) { children(argument_node, :value).fetch(0) }
      let(:constant_read_node2) { children(object_class, :constant_path).fetch(0) }
      let(:variable_definition_node3) { children(object_class_scope, :variables).fetch(0) }
      let(:parameter_node3) { children(keep_method, :block_parameter).fetch(0) }
      let(:variable_definition_node4) { children(keep_method_scope, :variables).fetch(0) }
      let(:local_variable_read_node2) { children(keep_method_scope, :body).fetch(0) }
      let(:parameter_node4) { children(keep_method2, :block_parameter).fetch(0) }
      let(:variable_definition_node5) { children(keep_method2_scope, :variables).fetch(0) }
      let(:local_variable_read_node3) { children(keep_method2_scope, :body).fetch(0) }
      let(:local_variable_target_node) { children(write_a, :target).fetch(0) }
      let(:integer_node) { children(apply_call, :receiver).fetch(0) }
      let(:parameter_node5) { children(block_node, :positional_parameters).fetch(0) }
      let(:local_variable_read_node4) { children(operator_call, :receiver).fetch(0) }
      let(:argument_node2) { children(operator_call, :arguments).fetch(0) }
      let(:integer_node2) { children(argument_node2, :value).fetch(0) }
      let(:local_variable_target_node2) { children(write_k, :target).fetch(0) }
      let(:float_node) { children(block_node2_scope, :body).fetch(0) }
      let(:local_variable_target_node3) { children(write_n, :target).fetch(0) }
      let(:call_node) { children(write_n, :value).fetch(0) }

      it do # rubocop:disable Metrics/BlockLength
        expect(variable_definitions.size).to eq(4)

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

        expect(k_definition[:kind]).to eq(:variable_definition)
        expect(k_definition[:line]).to be_nil
        expect(k_definition[:fields].compact.size).to eq(2)
        expect(k_definition[:fields].fetch(:name)).to eq(:k)
        expect(k_definition[:fields].fetch(:type)).to eq(:"Proc[() -> Float]")
        expect(populated_blocks(k_definition)).to be_empty

        expect(n_definition[:kind]).to eq(:variable_definition)
        expect(n_definition[:line]).to be_nil
        expect(n_definition[:fields].compact.size).to eq(2)
        expect(n_definition[:fields].fetch(:name)).to eq(:n)
        expect(n_definition[:fields].fetch(:type)).to eq(:nil)
        expect(populated_blocks(n_definition)).to be_empty
        expect(statements.drop(2).size).to eq(5)

        expect(integer_class[:kind]).to eq(:class)
        expect(integer_class[:line]).to eql(5)
        expect(integer_class[:fields].compact.size).to eq(1)
        expect(integer_class[:fields].fetch(:ancestors)).to eq(%i[Integer Object BasicObject])
        expect(populated_blocks(integer_class).keys).to contain_exactly(:constant_path, :body)
        expect(integer_class[:blocks][:constant_path][:reachable]).to be_nil
        expect(children(integer_class, :constant_path).size).to eq(1)

        expect(constant_read_node[:kind]).to eq(:constant_read)
        expect(constant_read_node[:line]).to eql(5)
        expect(constant_read_node[:fields].compact.size).to eq(2)
        expect(constant_read_node[:fields].fetch(:name)).to eq(:Integer)
        expect(constant_read_node[:fields].fetch(:qualified)).to be(false)
        expect(populated_blocks(constant_read_node)).to be_empty
        expect(children(integer_class, :body).size).to eq(1)

        expect(integer_class_scope[:kind]).to eq(:scope)
        expect(integer_class_scope[:line]).to eql(5)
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
        expect(children(integer_class_scope, :body).size).to eq(2)

        expect(operator_method[:kind]).to eq(:method_definition)
        expect(operator_method[:line]).to eql(6)
        expect(operator_method[:fields].compact.size).to eq(5)
        expect(operator_method[:fields].fetch(:name)).to eq(:+)
        expect(operator_method[:fields].fetch(:kind)).to eq(:native_def)
        expect(operator_method[:fields].fetch(:function)).to eq(:add_int)
        expect(operator_method[:fields].fetch(:forwarding)).to be(false)
        expect(operator_method[:fields].fetch(:return_variable)).to eql(return_value.fetch(:id))
        expect(populated_blocks(operator_method).keys).to contain_exactly(:positional_parameters, :body)
        expect(operator_method[:blocks][:positional_parameters][:reachable]).to be_nil
        expect(children(operator_method, :positional_parameters).size).to eq(1)

        expect(parameter_node[:kind]).to eq(:parameter)
        expect(parameter_node[:line]).to eql(6)
        expect(parameter_node[:fields].compact.size).to eq(1)
        expect(parameter_node[:fields].fetch(:variable)).to eql(other_definition.fetch(:id))
        expect(populated_blocks(parameter_node)).to be_empty
        expect(operator_method[:blocks][:body][:reachable]).to be_nil
        expect(children(operator_method, :body).size).to eq(1)

        expect(operator_method_scope[:kind]).to eq(:scope)
        expect(operator_method_scope[:line]).to eql(6)
        expect(operator_method_scope[:fields].compact).to be_empty
        expect(populated_blocks(operator_method_scope).keys).to contain_exactly(:variables)
        expect(operator_method_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(operator_method_scope, :variables).size).to eq(3)

        expect(variable_definition_node2[:kind]).to eq(:variable_definition)
        expect(variable_definition_node2[:line]).to be_nil
        expect(variable_definition_node2[:fields].compact.size).to eq(1)
        expect(variable_definition_node2[:fields].fetch(:name)).to eq(:self)
        expect(populated_blocks(variable_definition_node2)).to be_empty

        expect(other_definition[:kind]).to eq(:variable_definition)
        expect(other_definition[:line]).to be_nil
        expect(other_definition[:fields].compact.size).to eq(2)
        expect(other_definition[:fields].fetch(:name)).to eq(:other)
        expect(other_definition[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(other_definition)).to be_empty

        expect(return_value[:kind]).to eq(:variable_definition)
        expect(return_value[:line]).to be_nil
        expect(return_value[:fields].compact.size).to eq(1)
        expect(return_value[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(return_value)).to be_empty

        expect(apply_method[:kind]).to eq(:method_definition)
        expect(apply_method[:line]).to eql(7)
        expect(apply_method[:fields].compact.size).to eq(4)
        expect(apply_method[:fields].fetch(:name)).to eq(:apply)
        expect(apply_method[:fields].fetch(:kind)).to eq(:def)
        expect(apply_method[:fields].fetch(:forwarding)).to be(false)
        expect(apply_method[:fields].fetch(:return_variable)).to eql(return_value2.fetch(:id))
        expect(populated_blocks(apply_method).keys).to contain_exactly(:block_parameter, :body)
        expect(apply_method[:blocks][:block_parameter][:reachable]).to be_nil
        expect(children(apply_method, :block_parameter).size).to eq(1)

        expect(parameter_node2[:kind]).to eq(:parameter)
        expect(parameter_node2[:line]).to be_nil
        expect(parameter_node2[:fields].compact.size).to eq(1)
        expect(parameter_node2[:fields].fetch(:variable)).to eql(return_value3.fetch(:id))
        expect(populated_blocks(parameter_node2)).to be_empty
        expect(children(apply_method, :body).size).to eq(1)

        expect(apply_method_scope[:kind]).to eq(:scope)
        expect(apply_method_scope[:line]).to eql(7)
        expect(apply_method_scope[:fields].compact).to be_empty
        expect(populated_blocks(apply_method_scope).keys).to contain_exactly(:variables, :body)
        expect(apply_method_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(apply_method_scope, :variables).size).to eq(3)

        expect(self_definition2[:kind]).to eq(:variable_definition)
        expect(self_definition2[:line]).to be_nil
        expect(self_definition2[:fields].compact.size).to eq(2)
        expect(self_definition2[:fields].fetch(:name)).to eq(:self)
        expect(self_definition2[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(self_definition2)).to be_empty

        expect(return_value2[:kind]).to eq(:variable_definition)
        expect(return_value2[:line]).to be_nil
        expect(return_value2[:fields].compact.size).to eq(1)
        expect(return_value2[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(return_value2)).to be_empty

        expect(return_value3[:kind]).to eq(:variable_definition)
        expect(return_value3[:line]).to be_nil
        expect(return_value3[:fields].compact.size).to eq(1)
        expect(return_value3[:fields].fetch(:type)).to eq(:"Proc[(Int32) -> Int32]")
        expect(populated_blocks(return_value3)).to be_empty
        expect(apply_method_scope[:blocks][:body][:reachable]).to be_nil
        expect(children(apply_method_scope, :body).size).to eq(1)

        expect(yield_node[:kind]).to eq(:yield)
        expect(yield_node[:line]).to eql(7)
        expect(yield_node[:fields].compact.size).to eq(3)
        expect(yield_node[:fields].fetch(:block_parameter)).to eql(return_value3.fetch(:id))
        expect(yield_node[:fields].fetch(:callees)).to match([eql(block_node.fetch(:id))])
        expect(yield_node[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(yield_node).keys).to contain_exactly(:arguments)
        expect(yield_node[:blocks][:arguments][:reachable]).to be_nil
        expect(children(yield_node, :arguments).size).to eq(1)

        expect(argument_node[:kind]).to eq(:argument)
        expect(argument_node[:line]).to eql(7)
        expect(argument_node[:fields].compact).to be_empty
        expect(populated_blocks(argument_node).keys).to contain_exactly(:value)
        expect(argument_node[:blocks][:value][:reachable]).to be_nil
        expect(children(argument_node, :value).size).to eq(1)

        expect(local_variable_read_node[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node[:line]).to eql(7)
        expect(local_variable_read_node[:fields].compact.size).to eq(2)
        expect(local_variable_read_node[:fields].fetch(:variable)).to eql(self_definition2.fetch(:id))
        expect(local_variable_read_node[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(local_variable_read_node)).to be_empty

        expect(object_class[:kind]).to eq(:class)
        expect(object_class[:line]).to eql(9)
        expect(object_class[:fields].compact.size).to eq(1)
        expect(object_class[:fields].fetch(:ancestors)).to eq(%i[Object BasicObject])
        expect(populated_blocks(object_class).keys).to contain_exactly(:constant_path, :body)
        expect(object_class[:blocks][:constant_path][:reachable]).to be_nil
        expect(children(object_class, :constant_path).size).to eq(1)

        expect(constant_read_node2[:kind]).to eq(:constant_read)
        expect(constant_read_node2[:line]).to eql(9)
        expect(constant_read_node2[:fields].compact.size).to eq(2)
        expect(constant_read_node2[:fields].fetch(:name)).to eq(:Object)
        expect(constant_read_node2[:fields].fetch(:qualified)).to be(false)
        expect(populated_blocks(constant_read_node2)).to be_empty
        expect(children(object_class, :body).size).to eq(1)

        expect(object_class_scope[:kind]).to eq(:scope)
        expect(object_class_scope[:line]).to eql(9)
        expect(object_class_scope[:fields].compact).to be_empty
        expect(populated_blocks(object_class_scope).keys).to contain_exactly(:variables, :body)
        expect(object_class_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(object_class_scope, :variables).size).to eq(1)

        expect(variable_definition_node3[:kind]).to eq(:variable_definition)
        expect(variable_definition_node3[:line]).to be_nil
        expect(variable_definition_node3[:fields].compact.size).to eq(2)
        expect(variable_definition_node3[:fields].fetch(:name)).to eq(:self)
        expect(variable_definition_node3[:fields].fetch(:type)).to eq(:"#<Class:Object>")
        expect(populated_blocks(variable_definition_node3)).to be_empty
        expect(children(object_class_scope, :body).size).to eq(2)

        expect(keep_method[:kind]).to eq(:method_definition)
        expect(keep_method[:line]).to eql(10)
        expect(keep_method[:fields].compact.size).to eq(4)
        expect(keep_method[:fields].fetch(:name)).to eq(:keep)
        expect(keep_method[:fields].fetch(:kind)).to eq(:def)
        expect(keep_method[:fields].fetch(:forwarding)).to be(false)
        expect(keep_method[:fields].fetch(:return_variable)).to eql(return_value4.fetch(:id))
        expect(populated_blocks(keep_method).keys).to contain_exactly(:block_parameter, :body)
        expect(keep_method[:blocks][:block_parameter][:reachable]).to be_nil
        expect(children(keep_method, :block_parameter).size).to eq(1)

        expect(parameter_node3[:kind]).to eq(:parameter)
        expect(parameter_node3[:line]).to eql(10)
        expect(parameter_node3[:fields].compact.size).to eq(1)
        expect(parameter_node3[:fields].fetch(:variable)).to eql(block_definition.fetch(:id))
        expect(populated_blocks(parameter_node3)).to be_empty
        expect(keep_method[:blocks][:body][:reachable]).to be_nil
        expect(children(keep_method, :body).size).to eq(1)

        expect(keep_method_scope[:kind]).to eq(:scope)
        expect(keep_method_scope[:line]).to eql(10)
        expect(keep_method_scope[:fields].compact).to be_empty
        expect(populated_blocks(keep_method_scope).keys).to contain_exactly(:variables, :body)
        expect(keep_method_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(keep_method_scope, :variables).size).to eq(3)

        expect(variable_definition_node4[:kind]).to eq(:variable_definition)
        expect(variable_definition_node4[:line]).to be_nil
        expect(variable_definition_node4[:fields].compact.size).to eq(2)
        expect(variable_definition_node4[:fields].fetch(:name)).to eq(:self)
        expect(variable_definition_node4[:fields].fetch(:type)).to eq(:Object)
        expect(populated_blocks(variable_definition_node4)).to be_empty

        expect(block_definition[:kind]).to eq(:variable_definition)
        expect(block_definition[:line]).to be_nil
        expect(block_definition[:fields].compact.size).to eq(2)
        expect(block_definition[:fields].fetch(:name)).to eq(:block)
        expect(block_definition[:fields].fetch(:type)).to eq(:"Proc[() -> Float]")
        expect(populated_blocks(block_definition)).to be_empty

        expect(return_value4[:kind]).to eq(:variable_definition)
        expect(return_value4[:line]).to be_nil
        expect(return_value4[:fields].compact.size).to eq(1)
        expect(return_value4[:fields].fetch(:type)).to eq(:"Proc[() -> Float]")
        expect(populated_blocks(return_value4)).to be_empty
        expect(keep_method_scope[:blocks][:body][:reachable]).to be_nil
        expect(children(keep_method_scope, :body).size).to eq(1)

        expect(local_variable_read_node2[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node2[:line]).to eql(10)
        expect(local_variable_read_node2[:fields].compact.size).to eq(2)
        expect(local_variable_read_node2[:fields].fetch(:variable)).to eql(block_definition.fetch(:id))
        expect(local_variable_read_node2[:fields].fetch(:type)).to eq(:"Proc[() -> Float]")
        expect(populated_blocks(local_variable_read_node2)).to be_empty

        expect(keep_method2[:kind]).to eq(:method_definition)
        expect(keep_method2[:line]).to eql(10)
        expect(keep_method2[:fields].compact.size).to eq(4)
        expect(keep_method2[:fields].fetch(:name)).to eq(:keep)
        expect(keep_method2[:fields].fetch(:kind)).to eq(:def)
        expect(keep_method2[:fields].fetch(:forwarding)).to be(false)
        expect(keep_method2[:fields].fetch(:return_variable)).to eql(return_value5.fetch(:id))
        expect(populated_blocks(keep_method2).keys).to contain_exactly(:block_parameter, :body)
        expect(keep_method2[:blocks][:block_parameter][:reachable]).to be_nil
        expect(children(keep_method2, :block_parameter).size).to eq(1)

        expect(parameter_node4[:kind]).to eq(:parameter)
        expect(parameter_node4[:line]).to eql(10)
        expect(parameter_node4[:fields].compact.size).to eq(1)
        expect(parameter_node4[:fields].fetch(:variable)).to eql(block_definition2.fetch(:id))
        expect(populated_blocks(parameter_node4)).to be_empty
        expect(keep_method2[:blocks][:body][:reachable]).to be_nil
        expect(children(keep_method2, :body).size).to eq(1)

        expect(keep_method2_scope[:kind]).to eq(:scope)
        expect(keep_method2_scope[:line]).to eql(10)
        expect(keep_method2_scope[:fields].compact).to be_empty
        expect(populated_blocks(keep_method2_scope).keys).to contain_exactly(:variables, :body)
        expect(keep_method2_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(keep_method2_scope, :variables).size).to eq(3)

        expect(variable_definition_node5[:kind]).to eq(:variable_definition)
        expect(variable_definition_node5[:line]).to be_nil
        expect(variable_definition_node5[:fields].compact.size).to eq(2)
        expect(variable_definition_node5[:fields].fetch(:name)).to eq(:self)
        expect(variable_definition_node5[:fields].fetch(:type)).to eq(:Object)
        expect(populated_blocks(variable_definition_node5)).to be_empty

        expect(block_definition2[:kind]).to eq(:variable_definition)
        expect(block_definition2[:line]).to be_nil
        expect(block_definition2[:fields].compact.size).to eq(2)
        expect(block_definition2[:fields].fetch(:name)).to eq(:block)
        expect(block_definition2[:fields].fetch(:type)).to eq(:nil)
        expect(populated_blocks(block_definition2)).to be_empty

        expect(return_value5[:kind]).to eq(:variable_definition)
        expect(return_value5[:line]).to be_nil
        expect(return_value5[:fields].compact.size).to eq(1)
        expect(return_value5[:fields].fetch(:type)).to eq(:nil)
        expect(populated_blocks(return_value5)).to be_empty
        expect(keep_method2_scope[:blocks][:body][:reachable]).to be_nil
        expect(children(keep_method2_scope, :body).size).to eq(1)

        expect(local_variable_read_node3[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node3[:line]).to eql(10)
        expect(local_variable_read_node3[:fields].compact.size).to eq(2)
        expect(local_variable_read_node3[:fields].fetch(:variable)).to eql(block_definition2.fetch(:id))
        expect(local_variable_read_node3[:fields].fetch(:type)).to eq(:nil)
        expect(populated_blocks(local_variable_read_node3)).to be_empty

        expect(write_a[:kind]).to eq(:write)
        expect(write_a[:line]).to eql(12)
        expect(write_a[:fields].compact).to be_empty
        expect(populated_blocks(write_a).keys).to contain_exactly(:target, :value)
        expect(write_a[:blocks][:target][:reachable]).to be_nil
        expect(children(write_a, :target).size).to eq(1)

        expect(local_variable_target_node[:kind]).to eq(:local_variable_target)
        expect(local_variable_target_node[:line]).to eql(12)
        expect(local_variable_target_node[:fields].compact.size).to eq(1)
        expect(local_variable_target_node[:fields].fetch(:variable)).to eql(a_definition.fetch(:id))
        expect(populated_blocks(local_variable_target_node)).to be_empty
        expect(children(write_a, :value).size).to eq(1)

        expect(apply_call[:kind]).to eq(:call)
        expect(apply_call[:line]).to eql(12)
        expect(apply_call[:fields].compact.size).to eq(6)
        expect(apply_call[:fields].fetch(:name)).to eq(:apply)
        expect(apply_call[:fields].fetch(:safe_navigation)).to be(false)
        expect(apply_call[:fields].fetch(:forwarding)).to be(false)
        expect(apply_call[:fields].fetch(:attribute_write)).to be(false)
        expect(apply_call[:fields].fetch(:callee)).to eql(apply_method.fetch(:id))
        expect(apply_call[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(apply_call).keys).to contain_exactly(:receiver, :block)
        expect(apply_call[:blocks][:receiver][:reachable]).to be_nil
        expect(children(apply_call, :receiver).size).to eq(1)

        expect(integer_node[:kind]).to eq(:integer)
        expect(integer_node[:line]).to eql(12)
        expect(integer_node[:fields].compact.size).to eq(1)
        expect(integer_node[:fields].fetch(:value)).to eql(2)
        expect(populated_blocks(integer_node)).to be_empty
        expect(children(apply_call, :block).size).to eq(1)

        expect(block_node[:kind]).to eq(:block)
        expect(block_node[:line]).to eql(12)
        expect(block_node[:fields].compact.size).to eq(2)
        expect(block_node[:fields].fetch(:trailing_comma)).to be(false)
        expect(block_node[:fields].fetch(:return_variable)).to eql(return_value6.fetch(:id))
        expect(populated_blocks(block_node).keys).to contain_exactly(:positional_parameters, :body)
        expect(block_node[:blocks][:positional_parameters][:reachable]).to be_nil
        expect(children(block_node, :positional_parameters).size).to eq(1)

        expect(parameter_node5[:kind]).to eq(:parameter)
        expect(parameter_node5[:line]).to eql(12)
        expect(parameter_node5[:fields].compact.size).to eq(1)
        expect(parameter_node5[:fields].fetch(:variable)).to eql(x_definition.fetch(:id))
        expect(populated_blocks(parameter_node5)).to be_empty
        expect(children(block_node, :body).size).to eq(1)

        expect(block_scope[:kind]).to eq(:scope)
        expect(block_scope[:line]).to eql(12)
        expect(block_scope[:fields].compact).to be_empty
        expect(populated_blocks(block_scope).keys).to contain_exactly(:variables, :body)
        expect(block_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(block_scope, :variables).size).to eq(2)

        expect(x_definition[:kind]).to eq(:variable_definition)
        expect(x_definition[:line]).to be_nil
        expect(x_definition[:fields].compact.size).to eq(2)
        expect(x_definition[:fields].fetch(:name)).to eq(:x)
        expect(x_definition[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(x_definition)).to be_empty

        expect(return_value6[:kind]).to eq(:variable_definition)
        expect(return_value6[:line]).to be_nil
        expect(return_value6[:fields].compact.size).to eq(1)
        expect(return_value6[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(return_value6)).to be_empty
        expect(children(block_scope, :body).size).to eq(1)

        expect(operator_call[:kind]).to eq(:call)
        expect(operator_call[:line]).to eql(12)
        expect(operator_call[:fields].compact.size).to eq(6)
        expect(operator_call[:fields].fetch(:name)).to eq(:+)
        expect(operator_call[:fields].fetch(:safe_navigation)).to be(false)
        expect(operator_call[:fields].fetch(:forwarding)).to be(false)
        expect(operator_call[:fields].fetch(:attribute_write)).to be(false)
        expect(operator_call[:fields].fetch(:callee)).to eql(operator_method.fetch(:id))
        expect(operator_call[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(operator_call).keys).to contain_exactly(:receiver, :arguments)
        expect(operator_call[:blocks][:receiver][:reachable]).to be_nil
        expect(children(operator_call, :receiver).size).to eq(1)

        expect(local_variable_read_node4[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node4[:line]).to eql(12)
        expect(local_variable_read_node4[:fields].compact.size).to eq(2)
        expect(local_variable_read_node4[:fields].fetch(:variable)).to eql(x_definition.fetch(:id))
        expect(local_variable_read_node4[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(local_variable_read_node4)).to be_empty
        expect(operator_call[:blocks][:arguments][:reachable]).to be_nil
        expect(children(operator_call, :arguments).size).to eq(1)

        expect(argument_node2[:kind]).to eq(:argument)
        expect(argument_node2[:line]).to eql(12)
        expect(argument_node2[:fields].compact.size).to eq(1)
        expect(argument_node2[:fields].fetch(:parameter)).to eql(other_definition.fetch(:id))
        expect(populated_blocks(argument_node2).keys).to contain_exactly(:value)
        expect(argument_node2[:blocks][:value][:reachable]).to be_nil
        expect(children(argument_node2, :value).size).to eq(1)

        expect(integer_node2[:kind]).to eq(:integer)
        expect(integer_node2[:line]).to eql(12)
        expect(integer_node2[:fields].compact.size).to eq(1)
        expect(integer_node2[:fields].fetch(:value)).to eql(1)
        expect(populated_blocks(integer_node2)).to be_empty

        expect(write_k[:kind]).to eq(:write)
        expect(write_k[:line]).to eql(13)
        expect(write_k[:fields].compact).to be_empty
        expect(populated_blocks(write_k).keys).to contain_exactly(:target, :value)
        expect(write_k[:blocks][:target][:reachable]).to be_nil
        expect(children(write_k, :target).size).to eq(1)

        expect(local_variable_target_node2[:kind]).to eq(:local_variable_target)
        expect(local_variable_target_node2[:line]).to eql(13)
        expect(local_variable_target_node2[:fields].compact.size).to eq(1)
        expect(local_variable_target_node2[:fields].fetch(:variable)).to eql(k_definition.fetch(:id))
        expect(populated_blocks(local_variable_target_node2)).to be_empty
        expect(children(write_k, :value).size).to eq(1)

        expect(keep_call[:kind]).to eq(:call)
        expect(keep_call[:line]).to eql(13)
        expect(keep_call[:fields].compact.size).to eq(6)
        expect(keep_call[:fields].fetch(:name)).to eq(:keep)
        expect(keep_call[:fields].fetch(:safe_navigation)).to be(false)
        expect(keep_call[:fields].fetch(:forwarding)).to be(false)
        expect(keep_call[:fields].fetch(:attribute_write)).to be(false)
        expect(keep_call[:fields].fetch(:callee)).to eql(keep_method.fetch(:id))
        expect(keep_call[:fields].fetch(:type)).to eq(:"Proc[() -> Float]")
        expect(populated_blocks(keep_call).keys).to contain_exactly(:block)
        expect(keep_call[:blocks][:block][:reachable]).to be_nil
        expect(children(keep_call, :block).size).to eq(1)

        expect(block_node2[:kind]).to eq(:block)
        expect(block_node2[:line]).to eql(13)
        expect(block_node2[:fields].compact.size).to eq(2)
        expect(block_node2[:fields].fetch(:trailing_comma)).to be(false)
        expect(block_node2[:fields].fetch(:return_variable)).to eql(return_value7.fetch(:id))
        expect(populated_blocks(block_node2).keys).to contain_exactly(:body)
        expect(block_node2[:blocks][:body][:reachable]).to be_nil
        expect(children(block_node2, :body).size).to eq(1)

        expect(block_node2_scope[:kind]).to eq(:scope)
        expect(block_node2_scope[:line]).to eql(13)
        expect(block_node2_scope[:fields].compact).to be_empty
        expect(populated_blocks(block_node2_scope).keys).to contain_exactly(:variables, :body)
        expect(block_node2_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(block_node2_scope, :variables).size).to eq(1)

        expect(return_value7[:kind]).to eq(:variable_definition)
        expect(return_value7[:line]).to be_nil
        expect(return_value7[:fields].compact.size).to eq(1)
        expect(return_value7[:fields].fetch(:type)).to eq(:Float)
        expect(populated_blocks(return_value7)).to be_empty
        expect(block_node2_scope[:blocks][:body][:reachable]).to be_nil
        expect(children(block_node2_scope, :body).size).to eq(1)

        expect(float_node[:kind]).to eq(:float)
        expect(float_node[:line]).to eql(13)
        expect(float_node[:fields].compact.size).to eq(1)
        expect(float_node[:fields].fetch(:value)).to eq("1.5")
        expect(populated_blocks(float_node)).to be_empty

        expect(write_n[:kind]).to eq(:write)
        expect(write_n[:line]).to eql(14)
        expect(write_n[:fields].compact).to be_empty
        expect(populated_blocks(write_n).keys).to contain_exactly(:target, :value)
        expect(write_n[:blocks][:target][:reachable]).to be_nil
        expect(children(write_n, :target).size).to eq(1)

        expect(local_variable_target_node3[:kind]).to eq(:local_variable_target)
        expect(local_variable_target_node3[:line]).to eql(14)
        expect(local_variable_target_node3[:fields].compact.size).to eq(1)
        expect(local_variable_target_node3[:fields].fetch(:variable)).to eql(n_definition.fetch(:id))
        expect(populated_blocks(local_variable_target_node3)).to be_empty
        expect(write_n[:blocks][:value][:reachable]).to be_nil
        expect(children(write_n, :value).size).to eq(1)

        expect(call_node[:kind]).to eq(:call)
        expect(call_node[:line]).to eql(14)
        expect(call_node[:fields].compact.size).to eq(6)
        expect(call_node[:fields].fetch(:name)).to eq(:keep)
        expect(call_node[:fields].fetch(:safe_navigation)).to be(false)
        expect(call_node[:fields].fetch(:forwarding)).to be(false)
        expect(call_node[:fields].fetch(:attribute_write)).to be(false)
        expect(call_node[:fields].fetch(:callee)).to eql(keep_method2.fetch(:id))
        expect(call_node[:fields].fetch(:type)).to eq(:nil)
        expect(populated_blocks(call_node)).to be_empty
      end
    end

    context "with blocks that return the same type and take different numbers of parameters" do
      let(:source) { <<~RUBY }
        #{prelude}def m = yield(1)
        r = m { |a| 1 }
        s = m { |a, b| 2 }
      RUBY

      let(:m_method) { statements.fetch(2) }
      let(:m_method_scope) { children(m_method, :body).fetch(0) }
      let(:return_value) { children(m_method_scope, :variables).fetch(1) }
      let(:return_value2) { children(m_method_scope, :variables).fetch(2) }
      let(:write_r) { statements.fetch(4) }
      let(:m_call) { children(write_r, :value).fetch(0) }
      let(:block_node) { children(m_call, :block).fetch(0) }
      let(:m_method2) { statements.fetch(3) }
      let(:m_method2_scope) { children(m_method2, :body).fetch(0) }
      let(:return_value3) { children(m_method2_scope, :variables).fetch(1) }
      let(:return_value4) { children(m_method2_scope, :variables).fetch(2) }
      let(:write_s) { statements.fetch(5) }
      let(:m_call2) { children(write_s, :value).fetch(0) }
      let(:block_node2) { children(m_call2, :block).fetch(0) }
      let(:r_definition) { variable_definitions.fetch(1) }
      let(:block_scope) { children(block_node, :body).fetch(0) }
      let(:return_value5) { children(block_scope, :variables).fetch(1) }
      let(:a_definition) { children(block_scope, :variables).fetch(0) }
      let(:s_definition) { variable_definitions.fetch(2) }
      let(:block_node2_scope) { children(block_node2, :body).fetch(0) }
      let(:return_value6) { children(block_node2_scope, :variables).fetch(2) }
      let(:a_definition2) { children(block_node2_scope, :variables).fetch(0) }
      let(:b_definition) { children(block_node2_scope, :variables).fetch(1) }
      let(:parameter_node) { children(m_method, :block_parameter).fetch(0) }
      let(:variable_definition_node) { children(m_method_scope, :variables).fetch(0) }
      let(:yield_node) { children(m_method_scope, :body).fetch(0) }
      let(:argument_node) { children(yield_node, :arguments).fetch(0) }
      let(:integer_node) { children(argument_node, :value).fetch(0) }
      let(:parameter_node2) { children(m_method2, :block_parameter).fetch(0) }
      let(:variable_definition_node2) { children(m_method2_scope, :variables).fetch(0) }
      let(:yield_node2) { children(m_method2_scope, :body).fetch(0) }
      let(:argument_node2) { children(yield_node2, :arguments).fetch(0) }
      let(:integer_node2) { children(argument_node2, :value).fetch(0) }
      let(:local_variable_target_node) { children(write_r, :target).fetch(0) }
      let(:parameter_node3) { children(block_node, :positional_parameters).fetch(0) }
      let(:integer_node3) { children(block_scope, :body).fetch(0) }
      let(:local_variable_target_node2) { children(write_s, :target).fetch(0) }
      let(:parameter_node4) { children(block_node2, :positional_parameters).fetch(0) }
      let(:parameter_node5) { children(block_node2, :positional_parameters).fetch(1) }
      let(:integer_node4) { children(block_node2_scope, :body).fetch(0) }

      it do # rubocop:disable Metrics/BlockLength
        expect(variable_definitions.size).to eq(3)

        expect(self_definition[:kind]).to eq(:variable_definition)
        expect(self_definition[:line]).to be_nil
        expect(self_definition[:fields].compact.size).to eq(2)
        expect(self_definition[:fields].fetch(:name)).to eq(:self)
        expect(self_definition[:fields].fetch(:type)).to eq(:Object)
        expect(populated_blocks(self_definition)).to be_empty

        expect(r_definition[:kind]).to eq(:variable_definition)
        expect(r_definition[:line]).to be_nil
        expect(r_definition[:fields].compact.size).to eq(2)
        expect(r_definition[:fields].fetch(:name)).to eq(:r)
        expect(r_definition[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(r_definition)).to be_empty

        expect(s_definition[:kind]).to eq(:variable_definition)
        expect(s_definition[:line]).to be_nil
        expect(s_definition[:fields].compact.size).to eq(2)
        expect(s_definition[:fields].fetch(:name)).to eq(:s)
        expect(s_definition[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(s_definition)).to be_empty
        expect(statements.drop(2).size).to eq(4)

        expect(m_method[:kind]).to eq(:method_definition)
        expect(m_method[:line]).to eql(5)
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
        expect(m_method_scope[:line]).to eql(5)
        expect(m_method_scope[:fields].compact).to be_empty
        expect(populated_blocks(m_method_scope).keys).to contain_exactly(:variables, :body)
        expect(m_method_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(m_method_scope, :variables).size).to eq(3)

        expect(variable_definition_node[:kind]).to eq(:variable_definition)
        expect(variable_definition_node[:line]).to be_nil
        expect(variable_definition_node[:fields].compact.size).to eq(2)
        expect(variable_definition_node[:fields].fetch(:name)).to eq(:self)
        expect(variable_definition_node[:fields].fetch(:type)).to eq(:Object)
        expect(populated_blocks(variable_definition_node)).to be_empty

        expect(return_value[:kind]).to eq(:variable_definition)
        expect(return_value[:line]).to be_nil
        expect(return_value[:fields].compact.size).to eq(1)
        expect(return_value[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(return_value)).to be_empty

        expect(return_value2[:kind]).to eq(:variable_definition)
        expect(return_value2[:line]).to be_nil
        expect(return_value2[:fields].compact.size).to eq(1)
        expect(return_value2[:fields].fetch(:type)).to eq(:"Proc[(Int32) -> Int32]")
        expect(populated_blocks(return_value2)).to be_empty
        expect(m_method_scope[:blocks][:body][:reachable]).to be_nil
        expect(children(m_method_scope, :body).size).to eq(1)

        expect(yield_node[:kind]).to eq(:yield)
        expect(yield_node[:line]).to eql(5)
        expect(yield_node[:fields].compact.size).to eq(3)
        expect(yield_node[:fields].fetch(:block_parameter)).to eql(return_value2.fetch(:id))
        expect(yield_node[:fields].fetch(:callees)).to match([eql(block_node.fetch(:id))])
        expect(yield_node[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(yield_node).keys).to contain_exactly(:arguments)
        expect(yield_node[:blocks][:arguments][:reachable]).to be_nil
        expect(children(yield_node, :arguments).size).to eq(1)

        expect(argument_node[:kind]).to eq(:argument)
        expect(argument_node[:line]).to eql(5)
        expect(argument_node[:fields].compact).to be_empty
        expect(populated_blocks(argument_node).keys).to contain_exactly(:value)
        expect(argument_node[:blocks][:value][:reachable]).to be_nil
        expect(children(argument_node, :value).size).to eq(1)

        expect(integer_node[:kind]).to eq(:integer)
        expect(integer_node[:line]).to eql(5)
        expect(integer_node[:fields].compact.size).to eq(1)
        expect(integer_node[:fields].fetch(:value)).to eql(1)
        expect(populated_blocks(integer_node)).to be_empty

        expect(m_method2[:kind]).to eq(:method_definition)
        expect(m_method2[:line]).to eql(5)
        expect(m_method2[:fields].compact.size).to eq(4)
        expect(m_method2[:fields].fetch(:name)).to eq(:m)
        expect(m_method2[:fields].fetch(:kind)).to eq(:def)
        expect(m_method2[:fields].fetch(:forwarding)).to be(false)
        expect(m_method2[:fields].fetch(:return_variable)).to eql(return_value3.fetch(:id))
        expect(populated_blocks(m_method2).keys).to contain_exactly(:block_parameter, :body)
        expect(m_method2[:blocks][:block_parameter][:reachable]).to be_nil
        expect(children(m_method2, :block_parameter).size).to eq(1)

        expect(parameter_node2[:kind]).to eq(:parameter)
        expect(parameter_node2[:line]).to be_nil
        expect(parameter_node2[:fields].compact.size).to eq(1)
        expect(parameter_node2[:fields].fetch(:variable)).to eql(return_value4.fetch(:id))
        expect(populated_blocks(parameter_node2)).to be_empty
        expect(children(m_method2, :body).size).to eq(1)

        expect(m_method2_scope[:kind]).to eq(:scope)
        expect(m_method2_scope[:line]).to eql(5)
        expect(m_method2_scope[:fields].compact).to be_empty
        expect(populated_blocks(m_method2_scope).keys).to contain_exactly(:variables, :body)
        expect(m_method2_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(m_method2_scope, :variables).size).to eq(3)

        expect(variable_definition_node2[:kind]).to eq(:variable_definition)
        expect(variable_definition_node2[:line]).to be_nil
        expect(variable_definition_node2[:fields].compact.size).to eq(2)
        expect(variable_definition_node2[:fields].fetch(:name)).to eq(:self)
        expect(variable_definition_node2[:fields].fetch(:type)).to eq(:Object)
        expect(populated_blocks(variable_definition_node2)).to be_empty

        expect(return_value3[:kind]).to eq(:variable_definition)
        expect(return_value3[:line]).to be_nil
        expect(return_value3[:fields].compact.size).to eq(1)
        expect(return_value3[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(return_value3)).to be_empty

        expect(return_value4[:kind]).to eq(:variable_definition)
        expect(return_value4[:line]).to be_nil
        expect(return_value4[:fields].compact.size).to eq(1)
        expect(return_value4[:fields].fetch(:type)).to eq(:"Proc[(Int32, nil) -> Int32]")
        expect(populated_blocks(return_value4)).to be_empty
        expect(m_method2_scope[:blocks][:body][:reachable]).to be_nil
        expect(children(m_method2_scope, :body).size).to eq(1)

        expect(yield_node2[:kind]).to eq(:yield)
        expect(yield_node2[:line]).to eql(5)
        expect(yield_node2[:fields].compact.size).to eq(3)
        expect(yield_node2[:fields].fetch(:block_parameter)).to eql(return_value4.fetch(:id))
        expect(yield_node2[:fields].fetch(:callees)).to match([eql(block_node2.fetch(:id))])
        expect(yield_node2[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(yield_node2).keys).to contain_exactly(:arguments)
        expect(yield_node2[:blocks][:arguments][:reachable]).to be_nil
        expect(children(yield_node2, :arguments).size).to eq(1)

        expect(argument_node2[:kind]).to eq(:argument)
        expect(argument_node2[:line]).to eql(5)
        expect(argument_node2[:fields].compact).to be_empty
        expect(populated_blocks(argument_node2).keys).to contain_exactly(:value)
        expect(argument_node2[:blocks][:value][:reachable]).to be_nil
        expect(children(argument_node2, :value).size).to eq(1)

        expect(integer_node2[:kind]).to eq(:integer)
        expect(integer_node2[:line]).to eql(5)
        expect(integer_node2[:fields].compact.size).to eq(1)
        expect(integer_node2[:fields].fetch(:value)).to eql(1)
        expect(populated_blocks(integer_node2)).to be_empty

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
        expect(children(write_r, :value).size).to eq(1)

        expect(m_call[:kind]).to eq(:call)
        expect(m_call[:line]).to eql(6)
        expect(m_call[:fields].compact.size).to eq(6)
        expect(m_call[:fields].fetch(:name)).to eq(:m)
        expect(m_call[:fields].fetch(:safe_navigation)).to be(false)
        expect(m_call[:fields].fetch(:forwarding)).to be(false)
        expect(m_call[:fields].fetch(:attribute_write)).to be(false)
        expect(m_call[:fields].fetch(:callee)).to eql(m_method.fetch(:id))
        expect(m_call[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(m_call).keys).to contain_exactly(:block)
        expect(m_call[:blocks][:block][:reachable]).to be_nil
        expect(children(m_call, :block).size).to eq(1)

        expect(block_node[:kind]).to eq(:block)
        expect(block_node[:line]).to eql(6)
        expect(block_node[:fields].compact.size).to eq(2)
        expect(block_node[:fields].fetch(:trailing_comma)).to be(false)
        expect(block_node[:fields].fetch(:return_variable)).to eql(return_value5.fetch(:id))
        expect(populated_blocks(block_node).keys).to contain_exactly(:positional_parameters, :body)
        expect(block_node[:blocks][:positional_parameters][:reachable]).to be_nil
        expect(children(block_node, :positional_parameters).size).to eq(1)

        expect(parameter_node3[:kind]).to eq(:parameter)
        expect(parameter_node3[:line]).to eql(6)
        expect(parameter_node3[:fields].compact.size).to eq(1)
        expect(parameter_node3[:fields].fetch(:variable)).to eql(a_definition.fetch(:id))
        expect(populated_blocks(parameter_node3)).to be_empty
        expect(block_node[:blocks][:body][:reachable]).to be_nil
        expect(children(block_node, :body).size).to eq(1)

        expect(block_scope[:kind]).to eq(:scope)
        expect(block_scope[:line]).to eql(6)
        expect(block_scope[:fields].compact).to be_empty
        expect(populated_blocks(block_scope).keys).to contain_exactly(:variables, :body)
        expect(block_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(block_scope, :variables).size).to eq(2)

        expect(a_definition[:kind]).to eq(:variable_definition)
        expect(a_definition[:line]).to be_nil
        expect(a_definition[:fields].compact.size).to eq(2)
        expect(a_definition[:fields].fetch(:name)).to eq(:a)
        expect(a_definition[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(a_definition)).to be_empty

        expect(return_value5[:kind]).to eq(:variable_definition)
        expect(return_value5[:line]).to be_nil
        expect(return_value5[:fields].compact.size).to eq(1)
        expect(return_value5[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(return_value5)).to be_empty
        expect(block_scope[:blocks][:body][:reachable]).to be_nil
        expect(children(block_scope, :body).size).to eq(1)

        expect(integer_node3[:kind]).to eq(:integer)
        expect(integer_node3[:line]).to eql(6)
        expect(integer_node3[:fields].compact.size).to eq(1)
        expect(integer_node3[:fields].fetch(:value)).to eql(1)
        expect(populated_blocks(integer_node3)).to be_empty

        expect(write_s[:kind]).to eq(:write)
        expect(write_s[:line]).to eql(7)
        expect(write_s[:fields].compact).to be_empty
        expect(populated_blocks(write_s).keys).to contain_exactly(:target, :value)
        expect(write_s[:blocks][:target][:reachable]).to be_nil
        expect(children(write_s, :target).size).to eq(1)

        expect(local_variable_target_node2[:kind]).to eq(:local_variable_target)
        expect(local_variable_target_node2[:line]).to eql(7)
        expect(local_variable_target_node2[:fields].compact.size).to eq(1)
        expect(local_variable_target_node2[:fields].fetch(:variable)).to eql(s_definition.fetch(:id))
        expect(populated_blocks(local_variable_target_node2)).to be_empty
        expect(children(write_s, :value).size).to eq(1)

        expect(m_call2[:kind]).to eq(:call)
        expect(m_call2[:line]).to eql(7)
        expect(m_call2[:fields].compact.size).to eq(6)
        expect(m_call2[:fields].fetch(:name)).to eq(:m)
        expect(m_call2[:fields].fetch(:safe_navigation)).to be(false)
        expect(m_call2[:fields].fetch(:forwarding)).to be(false)
        expect(m_call2[:fields].fetch(:attribute_write)).to be(false)
        expect(m_call2[:fields].fetch(:callee)).to eql(m_method2.fetch(:id))
        expect(m_call2[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(m_call2).keys).to contain_exactly(:block)
        expect(m_call2[:blocks][:block][:reachable]).to be_nil
        expect(children(m_call2, :block).size).to eq(1)

        expect(block_node2[:kind]).to eq(:block)
        expect(block_node2[:line]).to eql(7)
        expect(block_node2[:fields].compact.size).to eq(2)
        expect(block_node2[:fields].fetch(:trailing_comma)).to be(false)
        expect(block_node2[:fields].fetch(:return_variable)).to eql(return_value6.fetch(:id))
        expect(populated_blocks(block_node2).keys).to contain_exactly(:positional_parameters, :body)
        expect(block_node2[:blocks][:positional_parameters][:reachable]).to be_nil
        expect(children(block_node2, :positional_parameters).size).to eq(2)

        expect(parameter_node4[:kind]).to eq(:parameter)
        expect(parameter_node4[:line]).to eql(7)
        expect(parameter_node4[:fields].compact.size).to eq(1)
        expect(parameter_node4[:fields].fetch(:variable)).to eql(a_definition2.fetch(:id))
        expect(populated_blocks(parameter_node4)).to be_empty

        expect(parameter_node5[:kind]).to eq(:parameter)
        expect(parameter_node5[:line]).to eql(7)
        expect(parameter_node5[:fields].compact.size).to eq(1)
        expect(parameter_node5[:fields].fetch(:variable)).to eql(b_definition.fetch(:id))
        expect(populated_blocks(parameter_node5)).to be_empty
        expect(block_node2[:blocks][:body][:reachable]).to be_nil
        expect(children(block_node2, :body).size).to eq(1)

        expect(block_node2_scope[:kind]).to eq(:scope)
        expect(block_node2_scope[:line]).to eql(7)
        expect(block_node2_scope[:fields].compact).to be_empty
        expect(populated_blocks(block_node2_scope).keys).to contain_exactly(:variables, :body)
        expect(block_node2_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(block_node2_scope, :variables).size).to eq(3)

        expect(a_definition2[:kind]).to eq(:variable_definition)
        expect(a_definition2[:line]).to be_nil
        expect(a_definition2[:fields].compact.size).to eq(2)
        expect(a_definition2[:fields].fetch(:name)).to eq(:a)
        expect(a_definition2[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(a_definition2)).to be_empty

        expect(b_definition[:kind]).to eq(:variable_definition)
        expect(b_definition[:line]).to be_nil
        expect(b_definition[:fields].compact.size).to eq(2)
        expect(b_definition[:fields].fetch(:name)).to eq(:b)
        expect(b_definition[:fields].fetch(:type)).to eq(:nil)
        expect(populated_blocks(b_definition)).to be_empty

        expect(return_value6[:kind]).to eq(:variable_definition)
        expect(return_value6[:line]).to be_nil
        expect(return_value6[:fields].compact.size).to eq(1)
        expect(return_value6[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(return_value6)).to be_empty
        expect(block_node2_scope[:blocks][:body][:reachable]).to be_nil
        expect(children(block_node2_scope, :body).size).to eq(1)

        expect(integer_node4[:kind]).to eq(:integer)
        expect(integer_node4[:line]).to eql(7)
        expect(integer_node4[:fields].compact.size).to eq(1)
        expect(integer_node4[:fields].fetch(:value)).to eql(2)
        expect(populated_blocks(integer_node4)).to be_empty
      end
    end

    context "with blocks passed to a method without a block parameter and to a method that is not defined" do
      let(:source) { <<~RUBY }
        #{prelude}def m = 1
        r = m { |x| x }
        s = n { |y| y }
      RUBY

      let(:m_method) { statements.fetch(2) }
      let(:m_method_scope) { children(m_method, :body).fetch(0) }
      let(:return_value) { children(m_method_scope, :variables).fetch(1) }
      let(:r_definition) { variable_definitions.fetch(1) }
      let(:write_r) { statements.fetch(3) }
      let(:m_call) { children(write_r, :value).fetch(0) }
      let(:block_node) { children(m_call, :block).fetch(0) }
      let(:block_scope) { children(block_node, :body).fetch(0) }
      let(:return_value2) { children(block_scope, :variables).fetch(1) }
      let(:x_definition) { children(block_scope, :variables).fetch(0) }
      let(:s_definition) { variable_definitions.fetch(2) }
      let(:write_s) { statements.fetch(4) }
      let(:n_call) { children(write_s, :value).fetch(0) }
      let(:block_node2) { children(n_call, :block).fetch(0) }
      let(:block_node2_scope) { children(block_node2, :body).fetch(0) }
      let(:return_value3) { children(block_node2_scope, :variables).fetch(1) }
      let(:y_definition) { children(block_node2_scope, :variables).fetch(0) }
      let(:variable_definition_node) { children(m_method_scope, :variables).fetch(0) }
      let(:integer_node) { children(m_method_scope, :body).fetch(0) }
      let(:local_variable_target_node) { children(write_r, :target).fetch(0) }
      let(:parameter_node) { children(block_node, :positional_parameters).fetch(0) }
      let(:local_variable_read_node) { children(block_scope, :body).fetch(0) }
      let(:local_variable_target_node2) { children(write_s, :target).fetch(0) }
      let(:parameter_node2) { children(block_node2, :positional_parameters).fetch(0) }
      let(:local_variable_read_node2) { children(block_node2_scope, :body).fetch(0) }

      it do # rubocop:disable Metrics/BlockLength
        expect(variable_definitions.size).to eq(3)

        expect(self_definition[:kind]).to eq(:variable_definition)
        expect(self_definition[:line]).to be_nil
        expect(self_definition[:fields].compact.size).to eq(2)
        expect(self_definition[:fields].fetch(:name)).to eq(:self)
        expect(self_definition[:fields].fetch(:type)).to eq(:Object)
        expect(populated_blocks(self_definition)).to be_empty

        expect(r_definition[:kind]).to eq(:variable_definition)
        expect(r_definition[:line]).to be_nil
        expect(r_definition[:fields].compact.size).to eq(2)
        expect(r_definition[:fields].fetch(:name)).to eq(:r)
        expect(r_definition[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(r_definition)).to be_empty

        expect(s_definition[:kind]).to eq(:variable_definition)
        expect(s_definition[:line]).to be_nil
        expect(s_definition[:fields].compact.size).to eq(1)
        expect(s_definition[:fields].fetch(:name)).to eq(:s)
        expect(populated_blocks(s_definition)).to be_empty
        expect(statements.drop(2).size).to eq(3)

        expect(m_method[:kind]).to eq(:method_definition)
        expect(m_method[:line]).to eql(5)
        expect(m_method[:fields].compact.size).to eq(4)
        expect(m_method[:fields].fetch(:name)).to eq(:m)
        expect(m_method[:fields].fetch(:kind)).to eq(:def)
        expect(m_method[:fields].fetch(:forwarding)).to be(false)
        expect(m_method[:fields].fetch(:return_variable)).to eql(return_value.fetch(:id))
        expect(populated_blocks(m_method).keys).to contain_exactly(:body)
        expect(m_method[:blocks][:body][:reachable]).to be_nil
        expect(children(m_method, :body).size).to eq(1)

        expect(m_method_scope[:kind]).to eq(:scope)
        expect(m_method_scope[:line]).to eql(5)
        expect(m_method_scope[:fields].compact).to be_empty
        expect(populated_blocks(m_method_scope).keys).to contain_exactly(:variables, :body)
        expect(m_method_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(m_method_scope, :variables).size).to eq(2)

        expect(variable_definition_node[:kind]).to eq(:variable_definition)
        expect(variable_definition_node[:line]).to be_nil
        expect(variable_definition_node[:fields].compact.size).to eq(2)
        expect(variable_definition_node[:fields].fetch(:name)).to eq(:self)
        expect(variable_definition_node[:fields].fetch(:type)).to eq(:Object)
        expect(populated_blocks(variable_definition_node)).to be_empty

        expect(return_value[:kind]).to eq(:variable_definition)
        expect(return_value[:line]).to be_nil
        expect(return_value[:fields].compact.size).to eq(1)
        expect(return_value[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(return_value)).to be_empty
        expect(m_method_scope[:blocks][:body][:reachable]).to be_nil
        expect(children(m_method_scope, :body).size).to eq(1)

        expect(integer_node[:kind]).to eq(:integer)
        expect(integer_node[:line]).to eql(5)
        expect(integer_node[:fields].compact.size).to eq(1)
        expect(integer_node[:fields].fetch(:value)).to eql(1)
        expect(populated_blocks(integer_node)).to be_empty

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
        expect(children(write_r, :value).size).to eq(1)

        expect(m_call[:kind]).to eq(:call)
        expect(m_call[:line]).to eql(6)
        expect(m_call[:fields].compact.size).to eq(6)
        expect(m_call[:fields].fetch(:name)).to eq(:m)
        expect(m_call[:fields].fetch(:safe_navigation)).to be(false)
        expect(m_call[:fields].fetch(:forwarding)).to be(false)
        expect(m_call[:fields].fetch(:attribute_write)).to be(false)
        expect(m_call[:fields].fetch(:callee)).to eql(m_method.fetch(:id))
        expect(m_call[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(m_call).keys).to contain_exactly(:block)
        expect(m_call[:blocks][:block][:reachable]).to be_nil
        expect(children(m_call, :block).size).to eq(1)

        expect(block_node[:kind]).to eq(:block)
        expect(block_node[:line]).to eql(6)
        expect(block_node[:fields].compact.size).to eq(2)
        expect(block_node[:fields].fetch(:trailing_comma)).to be(false)
        expect(block_node[:fields].fetch(:return_variable)).to eql(return_value2.fetch(:id))
        expect(populated_blocks(block_node).keys).to contain_exactly(:positional_parameters, :body)
        expect(block_node[:blocks][:positional_parameters][:reachable]).to be_nil
        expect(children(block_node, :positional_parameters).size).to eq(1)

        expect(parameter_node[:kind]).to eq(:parameter)
        expect(parameter_node[:line]).to eql(6)
        expect(parameter_node[:fields].compact.size).to eq(1)
        expect(parameter_node[:fields].fetch(:variable)).to eql(x_definition.fetch(:id))
        expect(populated_blocks(parameter_node)).to be_empty
        expect(block_node[:blocks][:body][:reachable]).to be_nil
        expect(children(block_node, :body).size).to eq(1)

        expect(block_scope[:kind]).to eq(:scope)
        expect(block_scope[:line]).to eql(6)
        expect(block_scope[:fields].compact).to be_empty
        expect(populated_blocks(block_scope).keys).to contain_exactly(:variables, :body)
        expect(block_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(block_scope, :variables).size).to eq(2)

        expect(x_definition[:kind]).to eq(:variable_definition)
        expect(x_definition[:line]).to be_nil
        expect(x_definition[:fields].compact.size).to eq(1)
        expect(x_definition[:fields].fetch(:name)).to eq(:x)
        expect(populated_blocks(x_definition)).to be_empty

        expect(return_value2[:kind]).to eq(:variable_definition)
        expect(return_value2[:line]).to be_nil
        expect(return_value2[:fields].compact).to be_empty
        expect(populated_blocks(return_value2)).to be_empty
        expect(block_scope[:blocks][:body][:reachable]).to be_nil
        expect(children(block_scope, :body).size).to eq(1)

        expect(local_variable_read_node[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node[:line]).to eql(6)
        expect(local_variable_read_node[:fields].compact.size).to eq(1)
        expect(local_variable_read_node[:fields].fetch(:variable)).to eql(x_definition.fetch(:id))
        expect(populated_blocks(local_variable_read_node)).to be_empty

        expect(write_s[:kind]).to eq(:write)
        expect(write_s[:line]).to eql(7)
        expect(write_s[:fields].compact).to be_empty
        expect(populated_blocks(write_s).keys).to contain_exactly(:target, :value)
        expect(write_s[:blocks][:target][:reachable]).to be_nil
        expect(children(write_s, :target).size).to eq(1)

        expect(local_variable_target_node2[:kind]).to eq(:local_variable_target)
        expect(local_variable_target_node2[:line]).to eql(7)
        expect(local_variable_target_node2[:fields].compact.size).to eq(1)
        expect(local_variable_target_node2[:fields].fetch(:variable)).to eql(s_definition.fetch(:id))
        expect(populated_blocks(local_variable_target_node2)).to be_empty
        expect(children(write_s, :value).size).to eq(1)

        expect(n_call[:kind]).to eq(:call)
        expect(n_call[:line]).to eql(7)
        expect(n_call[:fields].compact.size).to eq(5)
        expect(n_call[:fields].fetch(:failure_class)).to eq(:NoMethodError)
        expect(n_call[:fields].fetch(:name)).to eq(:n)
        expect(n_call[:fields].fetch(:safe_navigation)).to be(false)
        expect(n_call[:fields].fetch(:forwarding)).to be(false)
        expect(n_call[:fields].fetch(:attribute_write)).to be(false)
        expect(populated_blocks(n_call).keys).to contain_exactly(:block)
        expect(n_call[:blocks][:block][:reachable]).to be_nil
        expect(children(n_call, :block).size).to eq(1)

        expect(block_node2[:kind]).to eq(:block)
        expect(block_node2[:line]).to eql(7)
        expect(block_node2[:fields].compact.size).to eq(2)
        expect(block_node2[:fields].fetch(:trailing_comma)).to be(false)
        expect(block_node2[:fields].fetch(:return_variable)).to eql(return_value3.fetch(:id))
        expect(populated_blocks(block_node2).keys).to contain_exactly(:positional_parameters, :body)
        expect(block_node2[:blocks][:positional_parameters][:reachable]).to be_nil
        expect(children(block_node2, :positional_parameters).size).to eq(1)

        expect(parameter_node2[:kind]).to eq(:parameter)
        expect(parameter_node2[:line]).to eql(7)
        expect(parameter_node2[:fields].compact.size).to eq(1)
        expect(parameter_node2[:fields].fetch(:variable)).to eql(y_definition.fetch(:id))
        expect(populated_blocks(parameter_node2)).to be_empty
        expect(block_node2[:blocks][:body][:reachable]).to be_nil
        expect(children(block_node2, :body).size).to eq(1)

        expect(block_node2_scope[:kind]).to eq(:scope)
        expect(block_node2_scope[:line]).to eql(7)
        expect(block_node2_scope[:fields].compact).to be_empty
        expect(populated_blocks(block_node2_scope).keys).to contain_exactly(:variables, :body)
        expect(block_node2_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(block_node2_scope, :variables).size).to eq(2)

        expect(y_definition[:kind]).to eq(:variable_definition)
        expect(y_definition[:line]).to be_nil
        expect(y_definition[:fields].compact.size).to eq(1)
        expect(y_definition[:fields].fetch(:name)).to eq(:y)
        expect(populated_blocks(y_definition)).to be_empty

        expect(return_value3[:kind]).to eq(:variable_definition)
        expect(return_value3[:line]).to be_nil
        expect(return_value3[:fields].compact).to be_empty
        expect(populated_blocks(return_value3)).to be_empty
        expect(block_node2_scope[:blocks][:body][:reachable]).to be_nil
        expect(children(block_node2_scope, :body).size).to eq(1)

        expect(local_variable_read_node2[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node2[:line]).to eql(7)
        expect(local_variable_read_node2[:fields].compact.size).to eq(1)
        expect(local_variable_read_node2[:fields].fetch(:variable)).to eql(y_definition.fetch(:id))
        expect(populated_blocks(local_variable_read_node2)).to be_empty
      end
    end

    context "with blocks that take keyword parameters from yields that pass and omit their keyword" do
      let(:source) { <<~RUBY }
        #{prelude}def y1 = yield(1, k: 2.5)
        a = y1 { |x, k:| k }
        def y2 = yield(1)
        b = y2 { |x, k: 2| k }
      RUBY

      let(:y1_method) { statements.fetch(2) }
      let(:y1_method_scope) { children(y1_method, :body).fetch(0) }
      let(:return_value) { children(y1_method_scope, :variables).fetch(1) }
      let(:return_value2) { children(y1_method_scope, :variables).fetch(2) }
      let(:write_a) { statements.fetch(3) }
      let(:y1_call) { children(write_a, :value).fetch(0) }
      let(:block_node) { children(y1_call, :block).fetch(0) }
      let(:a_definition) { variable_definitions.fetch(1) }
      let(:block_scope) { children(block_node, :body).fetch(0) }
      let(:return_value3) { children(block_scope, :variables).fetch(2) }
      let(:x_definition) { children(block_scope, :variables).fetch(0) }
      let(:k_definition) { children(block_scope, :variables).fetch(1) }
      let(:y2_method) { statements.fetch(4) }
      let(:y2_method_scope) { children(y2_method, :body).fetch(0) }
      let(:return_value4) { children(y2_method_scope, :variables).fetch(1) }
      let(:return_value5) { children(y2_method_scope, :variables).fetch(2) }
      let(:write_b) { statements.fetch(5) }
      let(:y2_call) { children(write_b, :value).fetch(0) }
      let(:block_node2) { children(y2_call, :block).fetch(0) }
      let(:b_definition) { variable_definitions.fetch(2) }
      let(:block_node2_scope) { children(block_node2, :body).fetch(0) }
      let(:return_value6) { children(block_node2_scope, :variables).fetch(2) }
      let(:x_definition2) { children(block_node2_scope, :variables).fetch(0) }
      let(:k_definition2) { children(block_node2_scope, :variables).fetch(1) }
      let(:parameter_node) { children(y1_method, :block_parameter).fetch(0) }
      let(:variable_definition_node) { children(y1_method_scope, :variables).fetch(0) }
      let(:yield_node) { children(y1_method_scope, :body).fetch(0) }
      let(:argument_node) { children(yield_node, :arguments).fetch(0) }
      let(:integer_node) { children(argument_node, :value).fetch(0) }
      let(:argument_node2) { children(yield_node, :arguments).fetch(1) }
      let(:float_node) { children(argument_node2, :value).fetch(0) }
      let(:local_variable_target_node) { children(write_a, :target).fetch(0) }
      let(:block_node_block_names) { %i[positional_parameters keyword_parameters body] }
      let(:parameter_node2) { children(block_node, :positional_parameters).fetch(0) }
      let(:parameter_node3) { children(block_node, :keyword_parameters).fetch(0) }
      let(:local_variable_read_node) { children(block_scope, :body).fetch(0) }
      let(:parameter_node4) { children(y2_method, :block_parameter).fetch(0) }
      let(:variable_definition_node2) { children(y2_method_scope, :variables).fetch(0) }
      let(:yield_node2) { children(y2_method_scope, :body).fetch(0) }
      let(:argument_node3) { children(yield_node2, :arguments).fetch(0) }
      let(:integer_node2) { children(argument_node3, :value).fetch(0) }
      let(:local_variable_target_node2) { children(write_b, :target).fetch(0) }
      let(:parameter_node5) { children(block_node2, :positional_parameters).fetch(0) }
      let(:parameter_node6) { children(block_node2, :keyword_parameters).fetch(0) }
      let(:integer_node3) { children(parameter_node6, :value).fetch(0) }
      let(:local_variable_read_node2) { children(block_node2_scope, :body).fetch(0) }

      it do # rubocop:disable Metrics/BlockLength
        expect(variable_definitions.size).to eq(3)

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

        expect(b_definition[:kind]).to eq(:variable_definition)
        expect(b_definition[:line]).to be_nil
        expect(b_definition[:fields].compact.size).to eq(2)
        expect(b_definition[:fields].fetch(:name)).to eq(:b)
        expect(b_definition[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(b_definition)).to be_empty
        expect(statements.drop(2).size).to eq(4)

        expect(y1_method[:kind]).to eq(:method_definition)
        expect(y1_method[:line]).to eql(5)
        expect(y1_method[:fields].compact.size).to eq(4)
        expect(y1_method[:fields].fetch(:name)).to eq(:y1)
        expect(y1_method[:fields].fetch(:kind)).to eq(:def)
        expect(y1_method[:fields].fetch(:forwarding)).to be(false)
        expect(y1_method[:fields].fetch(:return_variable)).to eql(return_value.fetch(:id))
        expect(populated_blocks(y1_method).keys).to contain_exactly(:block_parameter, :body)
        expect(y1_method[:blocks][:block_parameter][:reachable]).to be_nil
        expect(children(y1_method, :block_parameter).size).to eq(1)

        expect(parameter_node[:kind]).to eq(:parameter)
        expect(parameter_node[:line]).to be_nil
        expect(parameter_node[:fields].compact.size).to eq(1)
        expect(parameter_node[:fields].fetch(:variable)).to eql(return_value2.fetch(:id))
        expect(populated_blocks(parameter_node)).to be_empty
        expect(children(y1_method, :body).size).to eq(1)

        expect(y1_method_scope[:kind]).to eq(:scope)
        expect(y1_method_scope[:line]).to eql(5)
        expect(y1_method_scope[:fields].compact).to be_empty
        expect(populated_blocks(y1_method_scope).keys).to contain_exactly(:variables, :body)
        expect(y1_method_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(y1_method_scope, :variables).size).to eq(3)

        expect(variable_definition_node[:kind]).to eq(:variable_definition)
        expect(variable_definition_node[:line]).to be_nil
        expect(variable_definition_node[:fields].compact.size).to eq(2)
        expect(variable_definition_node[:fields].fetch(:name)).to eq(:self)
        expect(variable_definition_node[:fields].fetch(:type)).to eq(:Object)
        expect(populated_blocks(variable_definition_node)).to be_empty

        expect(return_value[:kind]).to eq(:variable_definition)
        expect(return_value[:line]).to be_nil
        expect(return_value[:fields].compact.size).to eq(1)
        expect(return_value[:fields].fetch(:type)).to eq(:Float)
        expect(populated_blocks(return_value)).to be_empty

        expect(return_value2[:kind]).to eq(:variable_definition)
        expect(return_value2[:line]).to be_nil
        expect(return_value2[:fields].compact.size).to eq(1)
        expect(return_value2[:fields].fetch(:type)).to eq(:"Proc[(Int32, k: Float) -> Float]")
        expect(populated_blocks(return_value2)).to be_empty
        expect(y1_method_scope[:blocks][:body][:reachable]).to be_nil
        expect(children(y1_method_scope, :body).size).to eq(1)

        expect(yield_node[:kind]).to eq(:yield)
        expect(yield_node[:line]).to eql(5)
        expect(yield_node[:fields].compact.size).to eq(3)
        expect(yield_node[:fields].fetch(:block_parameter)).to eql(return_value2.fetch(:id))
        expect(yield_node[:fields].fetch(:callees)).to match([eql(block_node.fetch(:id))])
        expect(yield_node[:fields].fetch(:type)).to eq(:Float)
        expect(populated_blocks(yield_node).keys).to contain_exactly(:arguments)
        expect(yield_node[:blocks][:arguments][:reachable]).to be_nil
        expect(children(yield_node, :arguments).size).to eq(2)

        expect(argument_node[:kind]).to eq(:argument)
        expect(argument_node[:line]).to eql(5)
        expect(argument_node[:fields].compact).to be_empty
        expect(populated_blocks(argument_node).keys).to contain_exactly(:value)
        expect(argument_node[:blocks][:value][:reachable]).to be_nil
        expect(children(argument_node, :value).size).to eq(1)

        expect(integer_node[:kind]).to eq(:integer)
        expect(integer_node[:line]).to eql(5)
        expect(integer_node[:fields].compact.size).to eq(1)
        expect(integer_node[:fields].fetch(:value)).to eql(1)
        expect(populated_blocks(integer_node)).to be_empty

        expect(argument_node2[:kind]).to eq(:argument)
        expect(argument_node2[:line]).to eql(5)
        expect(argument_node2[:fields].compact.size).to eq(1)
        expect(argument_node2[:fields].fetch(:name)).to eq(:k)
        expect(populated_blocks(argument_node2).keys).to contain_exactly(:value)
        expect(argument_node2[:blocks][:value][:reachable]).to be_nil
        expect(children(argument_node2, :value).size).to eq(1)

        expect(float_node[:kind]).to eq(:float)
        expect(float_node[:line]).to eql(5)
        expect(float_node[:fields].compact.size).to eq(1)
        expect(float_node[:fields].fetch(:value)).to eq("2.5")
        expect(populated_blocks(float_node)).to be_empty

        expect(write_a[:kind]).to eq(:write)
        expect(write_a[:line]).to eql(6)
        expect(write_a[:fields].compact).to be_empty
        expect(populated_blocks(write_a).keys).to contain_exactly(:target, :value)
        expect(write_a[:blocks][:target][:reachable]).to be_nil
        expect(children(write_a, :target).size).to eq(1)

        expect(local_variable_target_node[:kind]).to eq(:local_variable_target)
        expect(local_variable_target_node[:line]).to eql(6)
        expect(local_variable_target_node[:fields].compact.size).to eq(1)
        expect(local_variable_target_node[:fields].fetch(:variable)).to eql(a_definition.fetch(:id))
        expect(populated_blocks(local_variable_target_node)).to be_empty
        expect(children(write_a, :value).size).to eq(1)

        expect(y1_call[:kind]).to eq(:call)
        expect(y1_call[:line]).to eql(6)
        expect(y1_call[:fields].compact.size).to eq(6)
        expect(y1_call[:fields].fetch(:name)).to eq(:y1)
        expect(y1_call[:fields].fetch(:safe_navigation)).to be(false)
        expect(y1_call[:fields].fetch(:forwarding)).to be(false)
        expect(y1_call[:fields].fetch(:attribute_write)).to be(false)
        expect(y1_call[:fields].fetch(:callee)).to eql(y1_method.fetch(:id))
        expect(y1_call[:fields].fetch(:type)).to eq(:Float)
        expect(populated_blocks(y1_call).keys).to contain_exactly(:block)
        expect(children(y1_call, :block).size).to eq(1)

        expect(block_node[:kind]).to eq(:block)
        expect(block_node[:line]).to eql(6)
        expect(block_node[:fields].compact.size).to eq(2)
        expect(block_node[:fields].fetch(:trailing_comma)).to be(false)
        expect(block_node[:fields].fetch(:return_variable)).to eql(return_value3.fetch(:id))
        expect(populated_blocks(block_node).keys).to contain_exactly(*block_node_block_names)
        expect(block_node[:blocks][:positional_parameters][:reachable]).to be_nil
        expect(children(block_node, :positional_parameters).size).to eq(1)

        expect(parameter_node2[:kind]).to eq(:parameter)
        expect(parameter_node2[:line]).to eql(6)
        expect(parameter_node2[:fields].compact.size).to eq(1)
        expect(parameter_node2[:fields].fetch(:variable)).to eql(x_definition.fetch(:id))
        expect(populated_blocks(parameter_node2)).to be_empty
        expect(block_node[:blocks][:keyword_parameters][:reachable]).to be_nil
        expect(children(block_node, :keyword_parameters).size).to eq(1)

        expect(parameter_node3[:kind]).to eq(:parameter)
        expect(parameter_node3[:line]).to eql(6)
        expect(parameter_node3[:fields].compact.size).to eq(1)
        expect(parameter_node3[:fields].fetch(:variable)).to eql(k_definition.fetch(:id))
        expect(populated_blocks(parameter_node3)).to be_empty
        expect(block_node[:blocks][:body][:reachable]).to be_nil
        expect(children(block_node, :body).size).to eq(1)

        expect(block_scope[:kind]).to eq(:scope)
        expect(block_scope[:line]).to eql(6)
        expect(block_scope[:fields].compact).to be_empty
        expect(populated_blocks(block_scope).keys).to contain_exactly(:variables, :body)
        expect(block_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(block_scope, :variables).size).to eq(3)

        expect(x_definition[:kind]).to eq(:variable_definition)
        expect(x_definition[:line]).to be_nil
        expect(x_definition[:fields].compact.size).to eq(2)
        expect(x_definition[:fields].fetch(:name)).to eq(:x)
        expect(x_definition[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(x_definition)).to be_empty

        expect(k_definition[:kind]).to eq(:variable_definition)
        expect(k_definition[:line]).to be_nil
        expect(k_definition[:fields].compact.size).to eq(2)
        expect(k_definition[:fields].fetch(:name)).to eq(:k)
        expect(k_definition[:fields].fetch(:type)).to eq(:Float)
        expect(populated_blocks(k_definition)).to be_empty

        expect(return_value3[:kind]).to eq(:variable_definition)
        expect(return_value3[:line]).to be_nil
        expect(return_value3[:fields].compact.size).to eq(1)
        expect(return_value3[:fields].fetch(:type)).to eq(:Float)
        expect(populated_blocks(return_value3)).to be_empty
        expect(block_scope[:blocks][:body][:reachable]).to be_nil
        expect(children(block_scope, :body).size).to eq(1)

        expect(local_variable_read_node[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node[:line]).to eql(6)
        expect(local_variable_read_node[:fields].compact.size).to eq(2)
        expect(local_variable_read_node[:fields].fetch(:variable)).to eql(k_definition.fetch(:id))
        expect(local_variable_read_node[:fields].fetch(:type)).to eq(:Float)
        expect(populated_blocks(local_variable_read_node)).to be_empty

        expect(y2_method[:kind]).to eq(:method_definition)
        expect(y2_method[:line]).to eql(7)
        expect(y2_method[:fields].compact.size).to eq(4)
        expect(y2_method[:fields].fetch(:name)).to eq(:y2)
        expect(y2_method[:fields].fetch(:kind)).to eq(:def)
        expect(y2_method[:fields].fetch(:forwarding)).to be(false)
        expect(y2_method[:fields].fetch(:return_variable)).to eql(return_value4.fetch(:id))
        expect(populated_blocks(y2_method).keys).to contain_exactly(:block_parameter, :body)
        expect(y2_method[:blocks][:block_parameter][:reachable]).to be_nil
        expect(children(y2_method, :block_parameter).size).to eq(1)

        expect(parameter_node4[:kind]).to eq(:parameter)
        expect(parameter_node4[:line]).to be_nil
        expect(parameter_node4[:fields].compact.size).to eq(1)
        expect(parameter_node4[:fields].fetch(:variable)).to eql(return_value5.fetch(:id))
        expect(populated_blocks(parameter_node4)).to be_empty
        expect(children(y2_method, :body).size).to eq(1)

        expect(y2_method_scope[:kind]).to eq(:scope)
        expect(y2_method_scope[:line]).to eql(7)
        expect(y2_method_scope[:fields].compact).to be_empty
        expect(populated_blocks(y2_method_scope).keys).to contain_exactly(:variables, :body)
        expect(y2_method_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(y2_method_scope, :variables).size).to eq(3)

        expect(variable_definition_node2[:kind]).to eq(:variable_definition)
        expect(variable_definition_node2[:line]).to be_nil
        expect(variable_definition_node2[:fields].compact.size).to eq(2)
        expect(variable_definition_node2[:fields].fetch(:name)).to eq(:self)
        expect(variable_definition_node2[:fields].fetch(:type)).to eq(:Object)
        expect(populated_blocks(variable_definition_node2)).to be_empty

        expect(return_value4[:kind]).to eq(:variable_definition)
        expect(return_value4[:line]).to be_nil
        expect(return_value4[:fields].compact.size).to eq(1)
        expect(return_value4[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(return_value4)).to be_empty

        expect(return_value5[:kind]).to eq(:variable_definition)
        expect(return_value5[:line]).to be_nil
        expect(return_value5[:fields].compact.size).to eq(1)
        expect(return_value5[:fields].fetch(:type)).to eq(:"Proc[(Int32, k: Int32) -> Int32]")
        expect(populated_blocks(return_value5)).to be_empty
        expect(y2_method_scope[:blocks][:body][:reachable]).to be_nil
        expect(children(y2_method_scope, :body).size).to eq(1)

        expect(yield_node2[:kind]).to eq(:yield)
        expect(yield_node2[:line]).to eql(7)
        expect(yield_node2[:fields].compact.size).to eq(3)
        expect(yield_node2[:fields].fetch(:block_parameter)).to eql(return_value5.fetch(:id))
        expect(yield_node2[:fields].fetch(:callees)).to match([eql(block_node2.fetch(:id))])
        expect(yield_node2[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(yield_node2).keys).to contain_exactly(:arguments)
        expect(yield_node2[:blocks][:arguments][:reachable]).to be_nil
        expect(children(yield_node2, :arguments).size).to eq(1)

        expect(argument_node3[:kind]).to eq(:argument)
        expect(argument_node3[:line]).to eql(7)
        expect(argument_node3[:fields].compact).to be_empty
        expect(populated_blocks(argument_node3).keys).to contain_exactly(:value)
        expect(argument_node3[:blocks][:value][:reachable]).to be_nil
        expect(children(argument_node3, :value).size).to eq(1)

        expect(integer_node2[:kind]).to eq(:integer)
        expect(integer_node2[:line]).to eql(7)
        expect(integer_node2[:fields].compact.size).to eq(1)
        expect(integer_node2[:fields].fetch(:value)).to eql(1)
        expect(populated_blocks(integer_node2)).to be_empty

        expect(write_b[:kind]).to eq(:write)
        expect(write_b[:line]).to eql(8)
        expect(write_b[:fields].compact).to be_empty
        expect(populated_blocks(write_b).keys).to contain_exactly(:target, :value)
        expect(write_b[:blocks][:target][:reachable]).to be_nil
        expect(children(write_b, :target).size).to eq(1)

        expect(local_variable_target_node2[:kind]).to eq(:local_variable_target)
        expect(local_variable_target_node2[:line]).to eql(8)
        expect(local_variable_target_node2[:fields].compact.size).to eq(1)
        expect(local_variable_target_node2[:fields].fetch(:variable)).to eql(b_definition.fetch(:id))
        expect(populated_blocks(local_variable_target_node2)).to be_empty
        expect(children(write_b, :value).size).to eq(1)

        expect(y2_call[:kind]).to eq(:call)
        expect(y2_call[:line]).to eql(8)
        expect(y2_call[:fields].compact.size).to eq(6)
        expect(y2_call[:fields].fetch(:name)).to eq(:y2)
        expect(y2_call[:fields].fetch(:safe_navigation)).to be(false)
        expect(y2_call[:fields].fetch(:forwarding)).to be(false)
        expect(y2_call[:fields].fetch(:attribute_write)).to be(false)
        expect(y2_call[:fields].fetch(:callee)).to eql(y2_method.fetch(:id))
        expect(y2_call[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(y2_call).keys).to contain_exactly(:block)
        expect(children(y2_call, :block).size).to eq(1)

        expect(block_node2[:kind]).to eq(:block)
        expect(block_node2[:line]).to eql(8)
        expect(block_node2[:fields].compact.size).to eq(2)
        expect(block_node2[:fields].fetch(:trailing_comma)).to be(false)
        expect(block_node2[:fields].fetch(:return_variable)).to eql(return_value6.fetch(:id))
        expect(populated_blocks(block_node2).keys).to contain_exactly(*block_node_block_names)
        expect(block_node2[:blocks][:positional_parameters][:reachable]).to be_nil
        expect(children(block_node2, :positional_parameters).size).to eq(1)

        expect(parameter_node5[:kind]).to eq(:parameter)
        expect(parameter_node5[:line]).to eql(8)
        expect(parameter_node5[:fields].compact.size).to eq(1)
        expect(parameter_node5[:fields].fetch(:variable)).to eql(x_definition2.fetch(:id))
        expect(populated_blocks(parameter_node5)).to be_empty
        expect(block_node2[:blocks][:keyword_parameters][:reachable]).to be_nil
        expect(children(block_node2, :keyword_parameters).size).to eq(1)

        expect(parameter_node6[:kind]).to eq(:parameter)
        expect(parameter_node6[:line]).to eql(8)
        expect(parameter_node6[:fields].compact.size).to eq(1)
        expect(parameter_node6[:fields].fetch(:variable)).to eql(k_definition2.fetch(:id))
        expect(populated_blocks(parameter_node6).keys).to contain_exactly(:value)
        expect(parameter_node6[:blocks][:value][:reachable]).to be_nil
        expect(children(parameter_node6, :value).size).to eq(1)

        expect(integer_node3[:kind]).to eq(:integer)
        expect(integer_node3[:line]).to eql(8)
        expect(integer_node3[:fields].compact.size).to eq(1)
        expect(integer_node3[:fields].fetch(:value)).to eql(2)
        expect(populated_blocks(integer_node3)).to be_empty
        expect(children(block_node2, :body).size).to eq(1)

        expect(block_node2_scope[:kind]).to eq(:scope)
        expect(block_node2_scope[:line]).to eql(8)
        expect(block_node2_scope[:fields].compact).to be_empty
        expect(populated_blocks(block_node2_scope).keys).to contain_exactly(:variables, :body)
        expect(block_node2_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(block_node2_scope, :variables).size).to eq(3)

        expect(x_definition2[:kind]).to eq(:variable_definition)
        expect(x_definition2[:line]).to be_nil
        expect(x_definition2[:fields].compact.size).to eq(2)
        expect(x_definition2[:fields].fetch(:name)).to eq(:x)
        expect(x_definition2[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(x_definition2)).to be_empty

        expect(k_definition2[:kind]).to eq(:variable_definition)
        expect(k_definition2[:line]).to be_nil
        expect(k_definition2[:fields].compact.size).to eq(2)
        expect(k_definition2[:fields].fetch(:name)).to eq(:k)
        expect(k_definition2[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(k_definition2)).to be_empty

        expect(return_value6[:kind]).to eq(:variable_definition)
        expect(return_value6[:line]).to be_nil
        expect(return_value6[:fields].compact.size).to eq(1)
        expect(return_value6[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(return_value6)).to be_empty
        expect(block_node2_scope[:blocks][:body][:reachable]).to be_nil
        expect(children(block_node2_scope, :body).size).to eq(1)

        expect(local_variable_read_node2[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node2[:line]).to eql(8)
        expect(local_variable_read_node2[:fields].compact.size).to eq(2)
        expect(local_variable_read_node2[:fields].fetch(:variable)).to eql(k_definition2.fetch(:id))
        expect(local_variable_read_node2[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(local_variable_read_node2)).to be_empty
      end
    end

    context "with blocks that yields pass no required keyword, an unknown keyword and a keyword they do not take" do
      let(:source) { <<~RUBY }
        #{prelude}def y3 = yield(1)
        c = y3 { |x, k:| x }
        def y4 = yield(1, j: 2)
        d = y4 { |x, k: 1| x }
        def y5 = yield(1, k: 2)
        e = y5 { |x| x }
      RUBY

      let(:y3_method) { statements.fetch(2) }
      let(:y3_method_scope) { children(y3_method, :body).fetch(0) }
      let(:return_value) { children(y3_method_scope, :variables).fetch(1) }
      let(:return_value2) { children(y3_method_scope, :variables).fetch(2) }
      let(:write_c) { statements.fetch(3) }
      let(:y3_call) { children(write_c, :value).fetch(0) }
      let(:block_node) { children(y3_call, :block).fetch(0) }
      let(:c_definition) { variable_definitions.fetch(1) }
      let(:block_scope) { children(block_node, :body).fetch(0) }
      let(:return_value3) { children(block_scope, :variables).fetch(2) }
      let(:x_definition) { children(block_scope, :variables).fetch(0) }
      let(:k_definition) { children(block_scope, :variables).fetch(1) }
      let(:y4_method) { statements.fetch(4) }
      let(:y4_method_scope) { children(y4_method, :body).fetch(0) }
      let(:return_value4) { children(y4_method_scope, :variables).fetch(1) }
      let(:return_value5) { children(y4_method_scope, :variables).fetch(2) }
      let(:write_d) { statements.fetch(5) }
      let(:y4_call) { children(write_d, :value).fetch(0) }
      let(:block_node2) { children(y4_call, :block).fetch(0) }
      let(:d_definition) { variable_definitions.fetch(2) }
      let(:block_node2_scope) { children(block_node2, :body).fetch(0) }
      let(:return_value6) { children(block_node2_scope, :variables).fetch(2) }
      let(:x_definition2) { children(block_node2_scope, :variables).fetch(0) }
      let(:k_definition2) { children(block_node2_scope, :variables).fetch(1) }
      let(:y5_method) { statements.fetch(6) }
      let(:y5_method_scope) { children(y5_method, :body).fetch(0) }
      let(:return_value7) { children(y5_method_scope, :variables).fetch(1) }
      let(:return_value8) { children(y5_method_scope, :variables).fetch(2) }
      let(:write_e) { statements.fetch(7) }
      let(:y5_call) { children(write_e, :value).fetch(0) }
      let(:block_node3) { children(y5_call, :block).fetch(0) }
      let(:e_definition) { variable_definitions.fetch(3) }
      let(:block_node3_scope) { children(block_node3, :body).fetch(0) }
      let(:return_value9) { children(block_node3_scope, :variables).fetch(1) }
      let(:x_definition3) { children(block_node3_scope, :variables).fetch(0) }
      let(:parameter_node) { children(y3_method, :block_parameter).fetch(0) }
      let(:variable_definition_node) { children(y3_method_scope, :variables).fetch(0) }
      let(:yield_node) { children(y3_method_scope, :body).fetch(0) }
      let(:argument_node) { children(yield_node, :arguments).fetch(0) }
      let(:integer_node) { children(argument_node, :value).fetch(0) }
      let(:local_variable_target_node) { children(write_c, :target).fetch(0) }
      let(:block_node_block_names) { %i[positional_parameters keyword_parameters body] }
      let(:parameter_node2) { children(block_node, :positional_parameters).fetch(0) }
      let(:parameter_node3) { children(block_node, :keyword_parameters).fetch(0) }
      let(:local_variable_read_node) { children(block_scope, :body).fetch(0) }
      let(:parameter_node4) { children(y4_method, :block_parameter).fetch(0) }
      let(:variable_definition_node2) { children(y4_method_scope, :variables).fetch(0) }
      let(:yield_node2) { children(y4_method_scope, :body).fetch(0) }
      let(:argument_node2) { children(yield_node2, :arguments).fetch(0) }
      let(:integer_node2) { children(argument_node2, :value).fetch(0) }
      let(:argument_node3) { children(yield_node2, :arguments).fetch(1) }
      let(:integer_node3) { children(argument_node3, :value).fetch(0) }
      let(:local_variable_target_node2) { children(write_d, :target).fetch(0) }
      let(:parameter_node5) { children(block_node2, :positional_parameters).fetch(0) }
      let(:parameter_node6) { children(block_node2, :keyword_parameters).fetch(0) }
      let(:integer_node4) { children(parameter_node6, :value).fetch(0) }
      let(:local_variable_read_node2) { children(block_node2_scope, :body).fetch(0) }
      let(:parameter_node7) { children(y5_method, :block_parameter).fetch(0) }
      let(:variable_definition_node3) { children(y5_method_scope, :variables).fetch(0) }
      let(:yield_node3) { children(y5_method_scope, :body).fetch(0) }
      let(:argument_node4) { children(yield_node3, :arguments).fetch(0) }
      let(:integer_node5) { children(argument_node4, :value).fetch(0) }
      let(:argument_node5) { children(yield_node3, :arguments).fetch(1) }
      let(:integer_node6) { children(argument_node5, :value).fetch(0) }
      let(:local_variable_target_node3) { children(write_e, :target).fetch(0) }
      let(:parameter_node8) { children(block_node3, :positional_parameters).fetch(0) }
      let(:local_variable_read_node3) { children(block_node3_scope, :body).fetch(0) }

      it do # rubocop:disable Metrics/BlockLength
        expect(variable_definitions.size).to eq(4)

        expect(self_definition[:kind]).to eq(:variable_definition)
        expect(self_definition[:line]).to be_nil
        expect(self_definition[:fields].compact.size).to eq(2)
        expect(self_definition[:fields].fetch(:name)).to eq(:self)
        expect(self_definition[:fields].fetch(:type)).to eq(:Object)
        expect(populated_blocks(self_definition)).to be_empty

        expect(c_definition[:kind]).to eq(:variable_definition)
        expect(c_definition[:line]).to be_nil
        expect(c_definition[:fields].compact.size).to eq(2)
        expect(c_definition[:fields].fetch(:name)).to eq(:c)
        expect(c_definition[:fields].fetch(:type)).to eq(:nil)
        expect(populated_blocks(c_definition)).to be_empty

        expect(d_definition[:kind]).to eq(:variable_definition)
        expect(d_definition[:line]).to be_nil
        expect(d_definition[:fields].compact.size).to eq(2)
        expect(d_definition[:fields].fetch(:name)).to eq(:d)
        expect(d_definition[:fields].fetch(:type)).to eq(:nil)
        expect(populated_blocks(d_definition)).to be_empty

        expect(e_definition[:kind]).to eq(:variable_definition)
        expect(e_definition[:line]).to be_nil
        expect(e_definition[:fields].compact.size).to eq(2)
        expect(e_definition[:fields].fetch(:name)).to eq(:e)
        expect(e_definition[:fields].fetch(:type)).to eq(:nil)
        expect(populated_blocks(e_definition)).to be_empty
        expect(statements.drop(2).size).to eq(6)

        expect(y3_method[:kind]).to eq(:method_definition)
        expect(y3_method[:line]).to eql(5)
        expect(y3_method[:fields].compact.size).to eq(4)
        expect(y3_method[:fields].fetch(:name)).to eq(:y3)
        expect(y3_method[:fields].fetch(:kind)).to eq(:def)
        expect(y3_method[:fields].fetch(:forwarding)).to be(false)
        expect(y3_method[:fields].fetch(:return_variable)).to eql(return_value.fetch(:id))
        expect(populated_blocks(y3_method).keys).to contain_exactly(:block_parameter, :body)
        expect(y3_method[:blocks][:block_parameter][:reachable]).to be_nil
        expect(children(y3_method, :block_parameter).size).to eq(1)

        expect(parameter_node[:kind]).to eq(:parameter)
        expect(parameter_node[:line]).to be_nil
        expect(parameter_node[:fields].compact.size).to eq(1)
        expect(parameter_node[:fields].fetch(:variable)).to eql(return_value2.fetch(:id))
        expect(populated_blocks(parameter_node)).to be_empty
        expect(children(y3_method, :body).size).to eq(1)

        expect(y3_method_scope[:kind]).to eq(:scope)
        expect(y3_method_scope[:line]).to eql(5)
        expect(y3_method_scope[:fields].compact).to be_empty
        expect(populated_blocks(y3_method_scope).keys).to contain_exactly(:variables, :body)
        expect(y3_method_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(y3_method_scope, :variables).size).to eq(3)

        expect(variable_definition_node[:kind]).to eq(:variable_definition)
        expect(variable_definition_node[:line]).to be_nil
        expect(variable_definition_node[:fields].compact.size).to eq(2)
        expect(variable_definition_node[:fields].fetch(:name)).to eq(:self)
        expect(variable_definition_node[:fields].fetch(:type)).to eq(:Object)
        expect(populated_blocks(variable_definition_node)).to be_empty

        expect(return_value[:kind]).to eq(:variable_definition)
        expect(return_value[:line]).to be_nil
        expect(return_value[:fields].compact.size).to eq(1)
        expect(return_value[:fields].fetch(:type)).to eq(:never)
        expect(populated_blocks(return_value)).to be_empty

        expect(return_value2[:kind]).to eq(:variable_definition)
        expect(return_value2[:line]).to be_nil
        expect(return_value2[:fields].compact.size).to eq(1)
        expect(return_value2[:fields].fetch(:type)).to eq(:"Proc[(never, k: never) -> never]")
        expect(populated_blocks(return_value2)).to be_empty
        expect(y3_method_scope[:blocks][:body][:reachable]).to be_nil
        expect(children(y3_method_scope, :body).size).to eq(1)

        expect(yield_node[:kind]).to eq(:yield)
        expect(yield_node[:line]).to eql(5)
        expect(yield_node[:fields].compact.size).to eq(3)
        expect(yield_node[:fields].fetch(:block_parameter)).to eql(return_value2.fetch(:id))
        expect(yield_node[:fields].fetch(:callees)).to match([eql(block_node.fetch(:id))])
        expect(yield_node[:fields].fetch(:type)).to eq(:never)
        expect(populated_blocks(yield_node).keys).to contain_exactly(:arguments)
        expect(yield_node[:blocks][:arguments][:reachable]).to be_nil
        expect(children(yield_node, :arguments).size).to eq(1)

        expect(argument_node[:kind]).to eq(:argument)
        expect(argument_node[:line]).to eql(5)
        expect(argument_node[:fields].compact).to be_empty
        expect(populated_blocks(argument_node).keys).to contain_exactly(:value)
        expect(argument_node[:blocks][:value][:reachable]).to be_nil
        expect(children(argument_node, :value).size).to eq(1)

        expect(integer_node[:kind]).to eq(:integer)
        expect(integer_node[:line]).to eql(5)
        expect(integer_node[:fields].compact.size).to eq(1)
        expect(integer_node[:fields].fetch(:value)).to eql(1)
        expect(populated_blocks(integer_node)).to be_empty

        expect(write_c[:kind]).to eq(:write)
        expect(write_c[:line]).to eql(6)
        expect(write_c[:fields].compact).to be_empty
        expect(populated_blocks(write_c).keys).to contain_exactly(:target, :value)
        expect(write_c[:blocks][:target][:reachable]).to be_nil
        expect(children(write_c, :target).size).to eq(1)

        expect(local_variable_target_node[:kind]).to eq(:local_variable_target)
        expect(local_variable_target_node[:line]).to eql(6)
        expect(local_variable_target_node[:fields].compact.size).to eq(1)
        expect(local_variable_target_node[:fields].fetch(:variable)).to eql(c_definition.fetch(:id))
        expect(populated_blocks(local_variable_target_node)).to be_empty
        expect(children(write_c, :value).size).to eq(1)

        expect(y3_call[:kind]).to eq(:call)
        expect(y3_call[:line]).to eql(6)
        expect(y3_call[:fields].compact.size).to eq(6)
        expect(y3_call[:fields].fetch(:name)).to eq(:y3)
        expect(y3_call[:fields].fetch(:safe_navigation)).to be(false)
        expect(y3_call[:fields].fetch(:forwarding)).to be(false)
        expect(y3_call[:fields].fetch(:attribute_write)).to be(false)
        expect(y3_call[:fields].fetch(:callee)).to eql(y3_method.fetch(:id))
        expect(y3_call[:fields].fetch(:type)).to eq(:never)
        expect(populated_blocks(y3_call).keys).to contain_exactly(:block)
        expect(children(y3_call, :block).size).to eq(1)

        expect(block_node[:kind]).to eq(:block)
        expect(block_node[:line]).to eql(6)
        expect(block_node[:fields].compact.size).to eq(2)
        expect(block_node[:fields].fetch(:trailing_comma)).to be(false)
        expect(block_node[:fields].fetch(:return_variable)).to eql(return_value3.fetch(:id))
        expect(populated_blocks(block_node).keys).to contain_exactly(*block_node_block_names)
        expect(block_node[:blocks][:positional_parameters][:reachable]).to be_nil
        expect(children(block_node, :positional_parameters).size).to eq(1)

        expect(parameter_node2[:kind]).to eq(:parameter)
        expect(parameter_node2[:line]).to eql(6)
        expect(parameter_node2[:fields].compact.size).to eq(1)
        expect(parameter_node2[:fields].fetch(:variable)).to eql(x_definition.fetch(:id))
        expect(populated_blocks(parameter_node2)).to be_empty
        expect(block_node[:blocks][:keyword_parameters][:reachable]).to be_nil
        expect(children(block_node, :keyword_parameters).size).to eq(1)

        expect(parameter_node3[:kind]).to eq(:parameter)
        expect(parameter_node3[:line]).to eql(6)
        expect(parameter_node3[:fields].compact.size).to eq(1)
        expect(parameter_node3[:fields].fetch(:variable)).to eql(k_definition.fetch(:id))
        expect(populated_blocks(parameter_node3)).to be_empty
        expect(block_node[:blocks][:body][:reachable]).to be_nil
        expect(children(block_node, :body).size).to eq(1)

        expect(block_scope[:kind]).to eq(:scope)
        expect(block_scope[:line]).to eql(6)
        expect(block_scope[:fields].compact).to be_empty
        expect(populated_blocks(block_scope).keys).to contain_exactly(:variables, :body)
        expect(block_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(block_scope, :variables).size).to eq(3)

        expect(x_definition[:kind]).to eq(:variable_definition)
        expect(x_definition[:line]).to be_nil
        expect(x_definition[:fields].compact.size).to eq(1)
        expect(x_definition[:fields].fetch(:name)).to eq(:x)
        expect(populated_blocks(x_definition)).to be_empty

        expect(k_definition[:kind]).to eq(:variable_definition)
        expect(k_definition[:line]).to be_nil
        expect(k_definition[:fields].compact.size).to eq(1)
        expect(k_definition[:fields].fetch(:name)).to eq(:k)
        expect(populated_blocks(k_definition)).to be_empty

        expect(return_value3[:kind]).to eq(:variable_definition)
        expect(return_value3[:line]).to be_nil
        expect(return_value3[:fields].compact).to be_empty
        expect(populated_blocks(return_value3)).to be_empty
        expect(block_scope[:blocks][:body][:reachable]).to be_nil
        expect(children(block_scope, :body).size).to eq(1)

        expect(local_variable_read_node[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node[:line]).to eql(6)
        expect(local_variable_read_node[:fields].compact.size).to eq(1)
        expect(local_variable_read_node[:fields].fetch(:variable)).to eql(x_definition.fetch(:id))
        expect(populated_blocks(local_variable_read_node)).to be_empty

        expect(y4_method[:kind]).to eq(:method_definition)
        expect(y4_method[:line]).to eql(7)
        expect(y4_method[:fields].compact.size).to eq(4)
        expect(y4_method[:fields].fetch(:name)).to eq(:y4)
        expect(y4_method[:fields].fetch(:kind)).to eq(:def)
        expect(y4_method[:fields].fetch(:forwarding)).to be(false)
        expect(y4_method[:fields].fetch(:return_variable)).to eql(return_value4.fetch(:id))
        expect(populated_blocks(y4_method).keys).to contain_exactly(:block_parameter, :body)
        expect(y4_method[:blocks][:block_parameter][:reachable]).to be_nil
        expect(children(y4_method, :block_parameter).size).to eq(1)

        expect(parameter_node4[:kind]).to eq(:parameter)
        expect(parameter_node4[:line]).to be_nil
        expect(parameter_node4[:fields].compact.size).to eq(1)
        expect(parameter_node4[:fields].fetch(:variable)).to eql(return_value5.fetch(:id))
        expect(populated_blocks(parameter_node4)).to be_empty
        expect(children(y4_method, :body).size).to eq(1)

        expect(y4_method_scope[:kind]).to eq(:scope)
        expect(y4_method_scope[:line]).to eql(7)
        expect(y4_method_scope[:fields].compact).to be_empty
        expect(populated_blocks(y4_method_scope).keys).to contain_exactly(:variables, :body)
        expect(y4_method_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(y4_method_scope, :variables).size).to eq(3)

        expect(variable_definition_node2[:kind]).to eq(:variable_definition)
        expect(variable_definition_node2[:line]).to be_nil
        expect(variable_definition_node2[:fields].compact.size).to eq(2)
        expect(variable_definition_node2[:fields].fetch(:name)).to eq(:self)
        expect(variable_definition_node2[:fields].fetch(:type)).to eq(:Object)
        expect(populated_blocks(variable_definition_node2)).to be_empty

        expect(return_value4[:kind]).to eq(:variable_definition)
        expect(return_value4[:line]).to be_nil
        expect(return_value4[:fields].compact.size).to eq(1)
        expect(return_value4[:fields].fetch(:type)).to eq(:never)
        expect(populated_blocks(return_value4)).to be_empty

        expect(return_value5[:kind]).to eq(:variable_definition)
        expect(return_value5[:line]).to be_nil
        expect(return_value5[:fields].compact.size).to eq(1)
        expect(return_value5[:fields].fetch(:type)).to eq(:"Proc[(never, k: never) -> never]")
        expect(populated_blocks(return_value5)).to be_empty
        expect(y4_method_scope[:blocks][:body][:reachable]).to be_nil
        expect(children(y4_method_scope, :body).size).to eq(1)

        expect(yield_node2[:kind]).to eq(:yield)
        expect(yield_node2[:line]).to eql(7)
        expect(yield_node2[:fields].compact.size).to eq(3)
        expect(yield_node2[:fields].fetch(:block_parameter)).to eql(return_value5.fetch(:id))
        expect(yield_node2[:fields].fetch(:callees)).to match([eql(block_node2.fetch(:id))])
        expect(yield_node2[:fields].fetch(:type)).to eq(:never)
        expect(populated_blocks(yield_node2).keys).to contain_exactly(:arguments)
        expect(yield_node2[:blocks][:arguments][:reachable]).to be_nil
        expect(children(yield_node2, :arguments).size).to eq(2)

        expect(argument_node2[:kind]).to eq(:argument)
        expect(argument_node2[:line]).to eql(7)
        expect(argument_node2[:fields].compact).to be_empty
        expect(populated_blocks(argument_node2).keys).to contain_exactly(:value)
        expect(argument_node2[:blocks][:value][:reachable]).to be_nil
        expect(children(argument_node2, :value).size).to eq(1)

        expect(integer_node2[:kind]).to eq(:integer)
        expect(integer_node2[:line]).to eql(7)
        expect(integer_node2[:fields].compact.size).to eq(1)
        expect(integer_node2[:fields].fetch(:value)).to eql(1)
        expect(populated_blocks(integer_node2)).to be_empty

        expect(argument_node3[:kind]).to eq(:argument)
        expect(argument_node3[:line]).to eql(7)
        expect(argument_node3[:fields].compact.size).to eq(1)
        expect(argument_node3[:fields].fetch(:name)).to eq(:j)
        expect(populated_blocks(argument_node3).keys).to contain_exactly(:value)
        expect(argument_node3[:blocks][:value][:reachable]).to be_nil
        expect(children(argument_node3, :value).size).to eq(1)

        expect(integer_node3[:kind]).to eq(:integer)
        expect(integer_node3[:line]).to eql(7)
        expect(integer_node3[:fields].compact.size).to eq(1)
        expect(integer_node3[:fields].fetch(:value)).to eql(2)
        expect(populated_blocks(integer_node3)).to be_empty

        expect(write_d[:kind]).to eq(:write)
        expect(write_d[:line]).to eql(8)
        expect(write_d[:fields].compact).to be_empty
        expect(populated_blocks(write_d).keys).to contain_exactly(:target, :value)
        expect(write_d[:blocks][:target][:reachable]).to be_nil
        expect(children(write_d, :target).size).to eq(1)

        expect(local_variable_target_node2[:kind]).to eq(:local_variable_target)
        expect(local_variable_target_node2[:line]).to eql(8)
        expect(local_variable_target_node2[:fields].compact.size).to eq(1)
        expect(local_variable_target_node2[:fields].fetch(:variable)).to eql(d_definition.fetch(:id))
        expect(populated_blocks(local_variable_target_node2)).to be_empty
        expect(children(write_d, :value).size).to eq(1)

        expect(y4_call[:kind]).to eq(:call)
        expect(y4_call[:line]).to eql(8)
        expect(y4_call[:fields].compact.size).to eq(6)
        expect(y4_call[:fields].fetch(:name)).to eq(:y4)
        expect(y4_call[:fields].fetch(:safe_navigation)).to be(false)
        expect(y4_call[:fields].fetch(:forwarding)).to be(false)
        expect(y4_call[:fields].fetch(:attribute_write)).to be(false)
        expect(y4_call[:fields].fetch(:callee)).to eql(y4_method.fetch(:id))
        expect(y4_call[:fields].fetch(:type)).to eq(:never)
        expect(populated_blocks(y4_call).keys).to contain_exactly(:block)
        expect(children(y4_call, :block).size).to eq(1)

        expect(block_node2[:kind]).to eq(:block)
        expect(block_node2[:line]).to eql(8)
        expect(block_node2[:fields].compact.size).to eq(2)
        expect(block_node2[:fields].fetch(:trailing_comma)).to be(false)
        expect(block_node2[:fields].fetch(:return_variable)).to eql(return_value6.fetch(:id))
        expect(populated_blocks(block_node2).keys).to contain_exactly(*block_node_block_names)
        expect(block_node2[:blocks][:positional_parameters][:reachable]).to be_nil
        expect(children(block_node2, :positional_parameters).size).to eq(1)

        expect(parameter_node5[:kind]).to eq(:parameter)
        expect(parameter_node5[:line]).to eql(8)
        expect(parameter_node5[:fields].compact.size).to eq(1)
        expect(parameter_node5[:fields].fetch(:variable)).to eql(x_definition2.fetch(:id))
        expect(populated_blocks(parameter_node5)).to be_empty
        expect(block_node2[:blocks][:keyword_parameters][:reachable]).to be_nil
        expect(children(block_node2, :keyword_parameters).size).to eq(1)

        expect(parameter_node6[:kind]).to eq(:parameter)
        expect(parameter_node6[:line]).to eql(8)
        expect(parameter_node6[:fields].compact.size).to eq(1)
        expect(parameter_node6[:fields].fetch(:variable)).to eql(k_definition2.fetch(:id))
        expect(populated_blocks(parameter_node6).keys).to contain_exactly(:value)
        expect(parameter_node6[:blocks][:value][:reachable]).to be_nil
        expect(children(parameter_node6, :value).size).to eq(1)

        expect(integer_node4[:kind]).to eq(:integer)
        expect(integer_node4[:line]).to eql(8)
        expect(integer_node4[:fields].compact.size).to eq(1)
        expect(integer_node4[:fields].fetch(:value)).to eql(1)
        expect(populated_blocks(integer_node4)).to be_empty
        expect(children(block_node2, :body).size).to eq(1)

        expect(block_node2_scope[:kind]).to eq(:scope)
        expect(block_node2_scope[:line]).to eql(8)
        expect(block_node2_scope[:fields].compact).to be_empty
        expect(populated_blocks(block_node2_scope).keys).to contain_exactly(:variables, :body)
        expect(block_node2_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(block_node2_scope, :variables).size).to eq(3)

        expect(x_definition2[:kind]).to eq(:variable_definition)
        expect(x_definition2[:line]).to be_nil
        expect(x_definition2[:fields].compact.size).to eq(1)
        expect(x_definition2[:fields].fetch(:name)).to eq(:x)
        expect(populated_blocks(x_definition2)).to be_empty

        expect(k_definition2[:kind]).to eq(:variable_definition)
        expect(k_definition2[:line]).to be_nil
        expect(k_definition2[:fields].compact.size).to eq(1)
        expect(k_definition2[:fields].fetch(:name)).to eq(:k)
        expect(populated_blocks(k_definition2)).to be_empty

        expect(return_value6[:kind]).to eq(:variable_definition)
        expect(return_value6[:line]).to be_nil
        expect(return_value6[:fields].compact).to be_empty
        expect(populated_blocks(return_value6)).to be_empty
        expect(block_node2_scope[:blocks][:body][:reachable]).to be_nil
        expect(children(block_node2_scope, :body).size).to eq(1)

        expect(local_variable_read_node2[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node2[:line]).to eql(8)
        expect(local_variable_read_node2[:fields].compact.size).to eq(1)
        expect(local_variable_read_node2[:fields].fetch(:variable)).to eql(x_definition2.fetch(:id))
        expect(populated_blocks(local_variable_read_node2)).to be_empty

        expect(y5_method[:kind]).to eq(:method_definition)
        expect(y5_method[:line]).to eql(9)
        expect(y5_method[:fields].compact.size).to eq(4)
        expect(y5_method[:fields].fetch(:name)).to eq(:y5)
        expect(y5_method[:fields].fetch(:kind)).to eq(:def)
        expect(y5_method[:fields].fetch(:forwarding)).to be(false)
        expect(y5_method[:fields].fetch(:return_variable)).to eql(return_value7.fetch(:id))
        expect(populated_blocks(y5_method).keys).to contain_exactly(:block_parameter, :body)
        expect(y5_method[:blocks][:block_parameter][:reachable]).to be_nil
        expect(children(y5_method, :block_parameter).size).to eq(1)

        expect(parameter_node7[:kind]).to eq(:parameter)
        expect(parameter_node7[:line]).to be_nil
        expect(parameter_node7[:fields].compact.size).to eq(1)
        expect(parameter_node7[:fields].fetch(:variable)).to eql(return_value8.fetch(:id))
        expect(populated_blocks(parameter_node7)).to be_empty
        expect(children(y5_method, :body).size).to eq(1)

        expect(y5_method_scope[:kind]).to eq(:scope)
        expect(y5_method_scope[:line]).to eql(9)
        expect(y5_method_scope[:fields].compact).to be_empty
        expect(populated_blocks(y5_method_scope).keys).to contain_exactly(:variables, :body)
        expect(y5_method_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(y5_method_scope, :variables).size).to eq(3)

        expect(variable_definition_node3[:kind]).to eq(:variable_definition)
        expect(variable_definition_node3[:line]).to be_nil
        expect(variable_definition_node3[:fields].compact.size).to eq(2)
        expect(variable_definition_node3[:fields].fetch(:name)).to eq(:self)
        expect(variable_definition_node3[:fields].fetch(:type)).to eq(:Object)
        expect(populated_blocks(variable_definition_node3)).to be_empty

        expect(return_value7[:kind]).to eq(:variable_definition)
        expect(return_value7[:line]).to be_nil
        expect(return_value7[:fields].compact.size).to eq(1)
        expect(return_value7[:fields].fetch(:type)).to eq(:never)
        expect(populated_blocks(return_value7)).to be_empty

        expect(return_value8[:kind]).to eq(:variable_definition)
        expect(return_value8[:line]).to be_nil
        expect(return_value8[:fields].compact.size).to eq(1)
        expect(return_value8[:fields].fetch(:type)).to eq(:"Proc[(never) -> never]")
        expect(populated_blocks(return_value8)).to be_empty
        expect(y5_method_scope[:blocks][:body][:reachable]).to be_nil
        expect(children(y5_method_scope, :body).size).to eq(1)

        expect(yield_node3[:kind]).to eq(:yield)
        expect(yield_node3[:line]).to eql(9)
        expect(yield_node3[:fields].compact.size).to eq(3)
        expect(yield_node3[:fields].fetch(:block_parameter)).to eql(return_value8.fetch(:id))
        expect(yield_node3[:fields].fetch(:callees)).to match([eql(block_node3.fetch(:id))])
        expect(yield_node3[:fields].fetch(:type)).to eq(:never)
        expect(populated_blocks(yield_node3).keys).to contain_exactly(:arguments)
        expect(yield_node3[:blocks][:arguments][:reachable]).to be_nil
        expect(children(yield_node3, :arguments).size).to eq(2)

        expect(argument_node4[:kind]).to eq(:argument)
        expect(argument_node4[:line]).to eql(9)
        expect(argument_node4[:fields].compact).to be_empty
        expect(populated_blocks(argument_node4).keys).to contain_exactly(:value)
        expect(argument_node4[:blocks][:value][:reachable]).to be_nil
        expect(children(argument_node4, :value).size).to eq(1)

        expect(integer_node5[:kind]).to eq(:integer)
        expect(integer_node5[:line]).to eql(9)
        expect(integer_node5[:fields].compact.size).to eq(1)
        expect(integer_node5[:fields].fetch(:value)).to eql(1)
        expect(populated_blocks(integer_node5)).to be_empty

        expect(argument_node5[:kind]).to eq(:argument)
        expect(argument_node5[:line]).to eql(9)
        expect(argument_node5[:fields].compact.size).to eq(1)
        expect(argument_node5[:fields].fetch(:name)).to eq(:k)
        expect(populated_blocks(argument_node5).keys).to contain_exactly(:value)
        expect(argument_node5[:blocks][:value][:reachable]).to be_nil
        expect(children(argument_node5, :value).size).to eq(1)

        expect(integer_node6[:kind]).to eq(:integer)
        expect(integer_node6[:line]).to eql(9)
        expect(integer_node6[:fields].compact.size).to eq(1)
        expect(integer_node6[:fields].fetch(:value)).to eql(2)
        expect(populated_blocks(integer_node6)).to be_empty

        expect(write_e[:kind]).to eq(:write)
        expect(write_e[:line]).to eql(10)
        expect(write_e[:fields].compact).to be_empty
        expect(populated_blocks(write_e).keys).to contain_exactly(:target, :value)
        expect(write_e[:blocks][:target][:reachable]).to be_nil
        expect(children(write_e, :target).size).to eq(1)

        expect(local_variable_target_node3[:kind]).to eq(:local_variable_target)
        expect(local_variable_target_node3[:line]).to eql(10)
        expect(local_variable_target_node3[:fields].compact.size).to eq(1)
        expect(local_variable_target_node3[:fields].fetch(:variable)).to eql(e_definition.fetch(:id))
        expect(populated_blocks(local_variable_target_node3)).to be_empty
        expect(children(write_e, :value).size).to eq(1)

        expect(y5_call[:kind]).to eq(:call)
        expect(y5_call[:line]).to eql(10)
        expect(y5_call[:fields].compact.size).to eq(6)
        expect(y5_call[:fields].fetch(:name)).to eq(:y5)
        expect(y5_call[:fields].fetch(:safe_navigation)).to be(false)
        expect(y5_call[:fields].fetch(:forwarding)).to be(false)
        expect(y5_call[:fields].fetch(:attribute_write)).to be(false)
        expect(y5_call[:fields].fetch(:callee)).to eql(y5_method.fetch(:id))
        expect(y5_call[:fields].fetch(:type)).to eq(:never)
        expect(populated_blocks(y5_call).keys).to contain_exactly(:block)
        expect(y5_call[:blocks][:block][:reachable]).to be_nil
        expect(children(y5_call, :block).size).to eq(1)

        expect(block_node3[:kind]).to eq(:block)
        expect(block_node3[:line]).to eql(10)
        expect(block_node3[:fields].compact.size).to eq(2)
        expect(block_node3[:fields].fetch(:trailing_comma)).to be(false)
        expect(block_node3[:fields].fetch(:return_variable)).to eql(return_value9.fetch(:id))
        expect(populated_blocks(block_node3).keys).to contain_exactly(:positional_parameters, :body)
        expect(block_node3[:blocks][:positional_parameters][:reachable]).to be_nil
        expect(children(block_node3, :positional_parameters).size).to eq(1)

        expect(parameter_node8[:kind]).to eq(:parameter)
        expect(parameter_node8[:line]).to eql(10)
        expect(parameter_node8[:fields].compact.size).to eq(1)
        expect(parameter_node8[:fields].fetch(:variable)).to eql(x_definition3.fetch(:id))
        expect(populated_blocks(parameter_node8)).to be_empty
        expect(block_node3[:blocks][:body][:reachable]).to be_nil
        expect(children(block_node3, :body).size).to eq(1)

        expect(block_node3_scope[:kind]).to eq(:scope)
        expect(block_node3_scope[:line]).to eql(10)
        expect(block_node3_scope[:fields].compact).to be_empty
        expect(populated_blocks(block_node3_scope).keys).to contain_exactly(:variables, :body)
        expect(block_node3_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(block_node3_scope, :variables).size).to eq(2)

        expect(x_definition3[:kind]).to eq(:variable_definition)
        expect(x_definition3[:line]).to be_nil
        expect(x_definition3[:fields].compact.size).to eq(1)
        expect(x_definition3[:fields].fetch(:name)).to eq(:x)
        expect(populated_blocks(x_definition3)).to be_empty

        expect(return_value9[:kind]).to eq(:variable_definition)
        expect(return_value9[:line]).to be_nil
        expect(return_value9[:fields].compact).to be_empty
        expect(populated_blocks(return_value9)).to be_empty
        expect(block_node3_scope[:blocks][:body][:reachable]).to be_nil
        expect(children(block_node3_scope, :body).size).to eq(1)

        expect(local_variable_read_node3[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node3[:line]).to eql(10)
        expect(local_variable_read_node3[:fields].compact.size).to eq(1)
        expect(local_variable_read_node3[:fields].fetch(:variable)).to eql(x_definition3.fetch(:id))
        expect(populated_blocks(local_variable_read_node3)).to be_empty
      end
    end

    context "with a method that yields a keyword to blocks that take it, take no keyword and take another keyword" do
      let(:source) { <<~RUBY }
        #{prelude}def y6 = yield(1, k: 2)
        q = y6 { |x, k: 1| k }
        r = y6 { |x| 1 }
        s = y6 { |x, j: 1| 1 }
      RUBY

      let(:y6_method) { statements.fetch(2) }
      let(:y6_method_scope) { children(y6_method, :body).fetch(0) }
      let(:return_value) { children(y6_method_scope, :variables).fetch(1) }
      let(:return_value2) { children(y6_method_scope, :variables).fetch(2) }
      let(:write_q) { statements.fetch(5) }
      let(:y6_call) { children(write_q, :value).fetch(0) }
      let(:block_node) { children(y6_call, :block).fetch(0) }
      let(:y6_method2) { statements.fetch(3) }
      let(:y6_method2_scope) { children(y6_method2, :body).fetch(0) }
      let(:return_value3) { children(y6_method2_scope, :variables).fetch(1) }
      let(:return_value4) { children(y6_method2_scope, :variables).fetch(2) }
      let(:write_s) { statements.fetch(7) }
      let(:y6_call2) { children(write_s, :value).fetch(0) }
      let(:block_node2) { children(y6_call2, :block).fetch(0) }
      let(:y6_method3) { statements.fetch(4) }
      let(:y6_method3_scope) { children(y6_method3, :body).fetch(0) }
      let(:return_value5) { children(y6_method3_scope, :variables).fetch(1) }
      let(:return_value6) { children(y6_method3_scope, :variables).fetch(2) }
      let(:write_r) { statements.fetch(6) }
      let(:y6_call3) { children(write_r, :value).fetch(0) }
      let(:block_node3) { children(y6_call3, :block).fetch(0) }
      let(:q_definition) { variable_definitions.fetch(1) }
      let(:block_scope) { children(block_node, :body).fetch(0) }
      let(:return_value7) { children(block_scope, :variables).fetch(2) }
      let(:x_definition) { children(block_scope, :variables).fetch(0) }
      let(:k_definition) { children(block_scope, :variables).fetch(1) }
      let(:r_definition) { variable_definitions.fetch(2) }
      let(:block_node3_scope) { children(block_node3, :body).fetch(0) }
      let(:return_value8) { children(block_node3_scope, :variables).fetch(1) }
      let(:x_definition2) { children(block_node3_scope, :variables).fetch(0) }
      let(:s_definition) { variable_definitions.fetch(3) }
      let(:block_node2_scope) { children(block_node2, :body).fetch(0) }
      let(:return_value9) { children(block_node2_scope, :variables).fetch(2) }
      let(:x_definition3) { children(block_node2_scope, :variables).fetch(0) }
      let(:j_definition) { children(block_node2_scope, :variables).fetch(1) }
      let(:parameter_node) { children(y6_method, :block_parameter).fetch(0) }
      let(:variable_definition_node) { children(y6_method_scope, :variables).fetch(0) }
      let(:yield_node) { children(y6_method_scope, :body).fetch(0) }
      let(:argument_node) { children(yield_node, :arguments).fetch(0) }
      let(:integer_node) { children(argument_node, :value).fetch(0) }
      let(:argument_node2) { children(yield_node, :arguments).fetch(1) }
      let(:integer_node2) { children(argument_node2, :value).fetch(0) }
      let(:parameter_node2) { children(y6_method2, :block_parameter).fetch(0) }
      let(:variable_definition_node2) { children(y6_method2_scope, :variables).fetch(0) }
      let(:yield_node2) { children(y6_method2_scope, :body).fetch(0) }
      let(:argument_node3) { children(yield_node2, :arguments).fetch(0) }
      let(:integer_node3) { children(argument_node3, :value).fetch(0) }
      let(:argument_node4) { children(yield_node2, :arguments).fetch(1) }
      let(:integer_node4) { children(argument_node4, :value).fetch(0) }
      let(:parameter_node3) { children(y6_method3, :block_parameter).fetch(0) }
      let(:variable_definition_node3) { children(y6_method3_scope, :variables).fetch(0) }
      let(:yield_node3) { children(y6_method3_scope, :body).fetch(0) }
      let(:argument_node5) { children(yield_node3, :arguments).fetch(0) }
      let(:integer_node5) { children(argument_node5, :value).fetch(0) }
      let(:argument_node6) { children(yield_node3, :arguments).fetch(1) }
      let(:integer_node6) { children(argument_node6, :value).fetch(0) }
      let(:local_variable_target_node) { children(write_q, :target).fetch(0) }
      let(:block_node_block_names) { %i[positional_parameters keyword_parameters body] }
      let(:parameter_node4) { children(block_node, :positional_parameters).fetch(0) }
      let(:parameter_node5) { children(block_node, :keyword_parameters).fetch(0) }
      let(:integer_node7) { children(parameter_node5, :value).fetch(0) }
      let(:local_variable_read_node) { children(block_scope, :body).fetch(0) }
      let(:local_variable_target_node2) { children(write_r, :target).fetch(0) }
      let(:parameter_node6) { children(block_node3, :positional_parameters).fetch(0) }
      let(:integer_node8) { children(block_node3_scope, :body).fetch(0) }
      let(:local_variable_target_node3) { children(write_s, :target).fetch(0) }
      let(:parameter_node7) { children(block_node2, :positional_parameters).fetch(0) }
      let(:parameter_node8) { children(block_node2, :keyword_parameters).fetch(0) }
      let(:integer_node9) { children(parameter_node8, :value).fetch(0) }
      let(:integer_node10) { children(block_node2_scope, :body).fetch(0) }

      it do # rubocop:disable Metrics/BlockLength
        expect(variable_definitions.size).to eq(4)

        expect(self_definition[:kind]).to eq(:variable_definition)
        expect(self_definition[:line]).to be_nil
        expect(self_definition[:fields].compact.size).to eq(2)
        expect(self_definition[:fields].fetch(:name)).to eq(:self)
        expect(self_definition[:fields].fetch(:type)).to eq(:Object)
        expect(populated_blocks(self_definition)).to be_empty

        expect(q_definition[:kind]).to eq(:variable_definition)
        expect(q_definition[:line]).to be_nil
        expect(q_definition[:fields].compact.size).to eq(2)
        expect(q_definition[:fields].fetch(:name)).to eq(:q)
        expect(q_definition[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(q_definition)).to be_empty

        expect(r_definition[:kind]).to eq(:variable_definition)
        expect(r_definition[:line]).to be_nil
        expect(r_definition[:fields].compact.size).to eq(2)
        expect(r_definition[:fields].fetch(:name)).to eq(:r)
        expect(r_definition[:fields].fetch(:type)).to eq(:nil)
        expect(populated_blocks(r_definition)).to be_empty

        expect(s_definition[:kind]).to eq(:variable_definition)
        expect(s_definition[:line]).to be_nil
        expect(s_definition[:fields].compact.size).to eq(2)
        expect(s_definition[:fields].fetch(:name)).to eq(:s)
        expect(s_definition[:fields].fetch(:type)).to eq(:nil)
        expect(populated_blocks(s_definition)).to be_empty
        expect(statements.drop(2).size).to eq(6)

        expect(y6_method[:kind]).to eq(:method_definition)
        expect(y6_method[:line]).to eql(5)
        expect(y6_method[:fields].compact.size).to eq(4)
        expect(y6_method[:fields].fetch(:name)).to eq(:y6)
        expect(y6_method[:fields].fetch(:kind)).to eq(:def)
        expect(y6_method[:fields].fetch(:forwarding)).to be(false)
        expect(y6_method[:fields].fetch(:return_variable)).to eql(return_value.fetch(:id))
        expect(populated_blocks(y6_method).keys).to contain_exactly(:block_parameter, :body)
        expect(y6_method[:blocks][:block_parameter][:reachable]).to be_nil
        expect(children(y6_method, :block_parameter).size).to eq(1)

        expect(parameter_node[:kind]).to eq(:parameter)
        expect(parameter_node[:line]).to be_nil
        expect(parameter_node[:fields].compact.size).to eq(1)
        expect(parameter_node[:fields].fetch(:variable)).to eql(return_value2.fetch(:id))
        expect(populated_blocks(parameter_node)).to be_empty
        expect(children(y6_method, :body).size).to eq(1)

        expect(y6_method_scope[:kind]).to eq(:scope)
        expect(y6_method_scope[:line]).to eql(5)
        expect(y6_method_scope[:fields].compact).to be_empty
        expect(populated_blocks(y6_method_scope).keys).to contain_exactly(:variables, :body)
        expect(y6_method_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(y6_method_scope, :variables).size).to eq(3)

        expect(variable_definition_node[:kind]).to eq(:variable_definition)
        expect(variable_definition_node[:line]).to be_nil
        expect(variable_definition_node[:fields].compact.size).to eq(2)
        expect(variable_definition_node[:fields].fetch(:name)).to eq(:self)
        expect(variable_definition_node[:fields].fetch(:type)).to eq(:Object)
        expect(populated_blocks(variable_definition_node)).to be_empty

        expect(return_value[:kind]).to eq(:variable_definition)
        expect(return_value[:line]).to be_nil
        expect(return_value[:fields].compact.size).to eq(1)
        expect(return_value[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(return_value)).to be_empty

        expect(return_value2[:kind]).to eq(:variable_definition)
        expect(return_value2[:line]).to be_nil
        expect(return_value2[:fields].compact.size).to eq(1)
        expect(return_value2[:fields].fetch(:type)).to eq(:"Proc[(Int32, k: Int32) -> Int32]")
        expect(populated_blocks(return_value2)).to be_empty
        expect(y6_method_scope[:blocks][:body][:reachable]).to be_nil
        expect(children(y6_method_scope, :body).size).to eq(1)

        expect(yield_node[:kind]).to eq(:yield)
        expect(yield_node[:line]).to eql(5)
        expect(yield_node[:fields].compact.size).to eq(3)
        expect(yield_node[:fields].fetch(:block_parameter)).to eql(return_value2.fetch(:id))
        expect(yield_node[:fields].fetch(:callees)).to match([eql(block_node.fetch(:id))])
        expect(yield_node[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(yield_node).keys).to contain_exactly(:arguments)
        expect(yield_node[:blocks][:arguments][:reachable]).to be_nil
        expect(children(yield_node, :arguments).size).to eq(2)

        expect(argument_node[:kind]).to eq(:argument)
        expect(argument_node[:line]).to eql(5)
        expect(argument_node[:fields].compact).to be_empty
        expect(populated_blocks(argument_node).keys).to contain_exactly(:value)
        expect(argument_node[:blocks][:value][:reachable]).to be_nil
        expect(children(argument_node, :value).size).to eq(1)

        expect(integer_node[:kind]).to eq(:integer)
        expect(integer_node[:line]).to eql(5)
        expect(integer_node[:fields].compact.size).to eq(1)
        expect(integer_node[:fields].fetch(:value)).to eql(1)
        expect(populated_blocks(integer_node)).to be_empty

        expect(argument_node2[:kind]).to eq(:argument)
        expect(argument_node2[:line]).to eql(5)
        expect(argument_node2[:fields].compact.size).to eq(1)
        expect(argument_node2[:fields].fetch(:name)).to eq(:k)
        expect(populated_blocks(argument_node2).keys).to contain_exactly(:value)
        expect(argument_node2[:blocks][:value][:reachable]).to be_nil
        expect(children(argument_node2, :value).size).to eq(1)

        expect(integer_node2[:kind]).to eq(:integer)
        expect(integer_node2[:line]).to eql(5)
        expect(integer_node2[:fields].compact.size).to eq(1)
        expect(integer_node2[:fields].fetch(:value)).to eql(2)
        expect(populated_blocks(integer_node2)).to be_empty

        expect(y6_method2[:kind]).to eq(:method_definition)
        expect(y6_method2[:line]).to eql(5)
        expect(y6_method2[:fields].compact.size).to eq(4)
        expect(y6_method2[:fields].fetch(:name)).to eq(:y6)
        expect(y6_method2[:fields].fetch(:kind)).to eq(:def)
        expect(y6_method2[:fields].fetch(:forwarding)).to be(false)
        expect(y6_method2[:fields].fetch(:return_variable)).to eql(return_value3.fetch(:id))
        expect(populated_blocks(y6_method2).keys).to contain_exactly(:block_parameter, :body)
        expect(y6_method2[:blocks][:block_parameter][:reachable]).to be_nil
        expect(children(y6_method2, :block_parameter).size).to eq(1)

        expect(parameter_node2[:kind]).to eq(:parameter)
        expect(parameter_node2[:line]).to be_nil
        expect(parameter_node2[:fields].compact.size).to eq(1)
        expect(parameter_node2[:fields].fetch(:variable)).to eql(return_value4.fetch(:id))
        expect(populated_blocks(parameter_node2)).to be_empty
        expect(children(y6_method2, :body).size).to eq(1)

        expect(y6_method2_scope[:kind]).to eq(:scope)
        expect(y6_method2_scope[:line]).to eql(5)
        expect(y6_method2_scope[:fields].compact).to be_empty
        expect(populated_blocks(y6_method2_scope).keys).to contain_exactly(:variables, :body)
        expect(y6_method2_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(y6_method2_scope, :variables).size).to eq(3)

        expect(variable_definition_node2[:kind]).to eq(:variable_definition)
        expect(variable_definition_node2[:line]).to be_nil
        expect(variable_definition_node2[:fields].compact.size).to eq(2)
        expect(variable_definition_node2[:fields].fetch(:name)).to eq(:self)
        expect(variable_definition_node2[:fields].fetch(:type)).to eq(:Object)
        expect(populated_blocks(variable_definition_node2)).to be_empty

        expect(return_value3[:kind]).to eq(:variable_definition)
        expect(return_value3[:line]).to be_nil
        expect(return_value3[:fields].compact.size).to eq(1)
        expect(return_value3[:fields].fetch(:type)).to eq(:never)
        expect(populated_blocks(return_value3)).to be_empty

        expect(return_value4[:kind]).to eq(:variable_definition)
        expect(return_value4[:line]).to be_nil
        expect(return_value4[:fields].compact.size).to eq(1)
        expect(return_value4[:fields].fetch(:type)).to eq(:"Proc[(never, j: never) -> Int32]")
        expect(populated_blocks(return_value4)).to be_empty
        expect(y6_method2_scope[:blocks][:body][:reachable]).to be_nil
        expect(children(y6_method2_scope, :body).size).to eq(1)

        expect(yield_node2[:kind]).to eq(:yield)
        expect(yield_node2[:line]).to eql(5)
        expect(yield_node2[:fields].compact.size).to eq(3)
        expect(yield_node2[:fields].fetch(:block_parameter)).to eql(return_value4.fetch(:id))
        expect(yield_node2[:fields].fetch(:callees)).to match([eql(block_node2.fetch(:id))])
        expect(yield_node2[:fields].fetch(:type)).to eq(:never)
        expect(populated_blocks(yield_node2).keys).to contain_exactly(:arguments)
        expect(yield_node2[:blocks][:arguments][:reachable]).to be_nil
        expect(children(yield_node2, :arguments).size).to eq(2)

        expect(argument_node3[:kind]).to eq(:argument)
        expect(argument_node3[:line]).to eql(5)
        expect(argument_node3[:fields].compact).to be_empty
        expect(populated_blocks(argument_node3).keys).to contain_exactly(:value)
        expect(argument_node3[:blocks][:value][:reachable]).to be_nil
        expect(children(argument_node3, :value).size).to eq(1)

        expect(integer_node3[:kind]).to eq(:integer)
        expect(integer_node3[:line]).to eql(5)
        expect(integer_node3[:fields].compact.size).to eq(1)
        expect(integer_node3[:fields].fetch(:value)).to eql(1)
        expect(populated_blocks(integer_node3)).to be_empty

        expect(argument_node4[:kind]).to eq(:argument)
        expect(argument_node4[:line]).to eql(5)
        expect(argument_node4[:fields].compact.size).to eq(1)
        expect(argument_node4[:fields].fetch(:name)).to eq(:k)
        expect(populated_blocks(argument_node4).keys).to contain_exactly(:value)
        expect(argument_node4[:blocks][:value][:reachable]).to be_nil
        expect(children(argument_node4, :value).size).to eq(1)

        expect(integer_node4[:kind]).to eq(:integer)
        expect(integer_node4[:line]).to eql(5)
        expect(integer_node4[:fields].compact.size).to eq(1)
        expect(integer_node4[:fields].fetch(:value)).to eql(2)
        expect(populated_blocks(integer_node4)).to be_empty

        expect(y6_method3[:kind]).to eq(:method_definition)
        expect(y6_method3[:line]).to eql(5)
        expect(y6_method3[:fields].compact.size).to eq(4)
        expect(y6_method3[:fields].fetch(:name)).to eq(:y6)
        expect(y6_method3[:fields].fetch(:kind)).to eq(:def)
        expect(y6_method3[:fields].fetch(:forwarding)).to be(false)
        expect(y6_method3[:fields].fetch(:return_variable)).to eql(return_value5.fetch(:id))
        expect(populated_blocks(y6_method3).keys).to contain_exactly(:block_parameter, :body)
        expect(y6_method3[:blocks][:block_parameter][:reachable]).to be_nil
        expect(children(y6_method3, :block_parameter).size).to eq(1)

        expect(parameter_node3[:kind]).to eq(:parameter)
        expect(parameter_node3[:line]).to be_nil
        expect(parameter_node3[:fields].compact.size).to eq(1)
        expect(parameter_node3[:fields].fetch(:variable)).to eql(return_value6.fetch(:id))
        expect(populated_blocks(parameter_node3)).to be_empty
        expect(children(y6_method3, :body).size).to eq(1)

        expect(y6_method3_scope[:kind]).to eq(:scope)
        expect(y6_method3_scope[:line]).to eql(5)
        expect(y6_method3_scope[:fields].compact).to be_empty
        expect(populated_blocks(y6_method3_scope).keys).to contain_exactly(:variables, :body)
        expect(y6_method3_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(y6_method3_scope, :variables).size).to eq(3)

        expect(variable_definition_node3[:kind]).to eq(:variable_definition)
        expect(variable_definition_node3[:line]).to be_nil
        expect(variable_definition_node3[:fields].compact.size).to eq(2)
        expect(variable_definition_node3[:fields].fetch(:name)).to eq(:self)
        expect(variable_definition_node3[:fields].fetch(:type)).to eq(:Object)
        expect(populated_blocks(variable_definition_node3)).to be_empty

        expect(return_value5[:kind]).to eq(:variable_definition)
        expect(return_value5[:line]).to be_nil
        expect(return_value5[:fields].compact.size).to eq(1)
        expect(return_value5[:fields].fetch(:type)).to eq(:never)
        expect(populated_blocks(return_value5)).to be_empty

        expect(return_value6[:kind]).to eq(:variable_definition)
        expect(return_value6[:line]).to be_nil
        expect(return_value6[:fields].compact.size).to eq(1)
        expect(return_value6[:fields].fetch(:type)).to eq(:"Proc[(never) -> Int32]")
        expect(populated_blocks(return_value6)).to be_empty
        expect(y6_method3_scope[:blocks][:body][:reachable]).to be_nil
        expect(children(y6_method3_scope, :body).size).to eq(1)

        expect(yield_node3[:kind]).to eq(:yield)
        expect(yield_node3[:line]).to eql(5)
        expect(yield_node3[:fields].compact.size).to eq(3)
        expect(yield_node3[:fields].fetch(:block_parameter)).to eql(return_value6.fetch(:id))
        expect(yield_node3[:fields].fetch(:callees)).to match([eql(block_node3.fetch(:id))])
        expect(yield_node3[:fields].fetch(:type)).to eq(:never)
        expect(populated_blocks(yield_node3).keys).to contain_exactly(:arguments)
        expect(yield_node3[:blocks][:arguments][:reachable]).to be_nil
        expect(children(yield_node3, :arguments).size).to eq(2)

        expect(argument_node5[:kind]).to eq(:argument)
        expect(argument_node5[:line]).to eql(5)
        expect(argument_node5[:fields].compact).to be_empty
        expect(populated_blocks(argument_node5).keys).to contain_exactly(:value)
        expect(argument_node5[:blocks][:value][:reachable]).to be_nil
        expect(children(argument_node5, :value).size).to eq(1)

        expect(integer_node5[:kind]).to eq(:integer)
        expect(integer_node5[:line]).to eql(5)
        expect(integer_node5[:fields].compact.size).to eq(1)
        expect(integer_node5[:fields].fetch(:value)).to eql(1)
        expect(populated_blocks(integer_node5)).to be_empty

        expect(argument_node6[:kind]).to eq(:argument)
        expect(argument_node6[:line]).to eql(5)
        expect(argument_node6[:fields].compact.size).to eq(1)
        expect(argument_node6[:fields].fetch(:name)).to eq(:k)
        expect(populated_blocks(argument_node6).keys).to contain_exactly(:value)
        expect(argument_node6[:blocks][:value][:reachable]).to be_nil
        expect(children(argument_node6, :value).size).to eq(1)

        expect(integer_node6[:kind]).to eq(:integer)
        expect(integer_node6[:line]).to eql(5)
        expect(integer_node6[:fields].compact.size).to eq(1)
        expect(integer_node6[:fields].fetch(:value)).to eql(2)
        expect(populated_blocks(integer_node6)).to be_empty

        expect(write_q[:kind]).to eq(:write)
        expect(write_q[:line]).to eql(6)
        expect(write_q[:fields].compact).to be_empty
        expect(populated_blocks(write_q).keys).to contain_exactly(:target, :value)
        expect(write_q[:blocks][:target][:reachable]).to be_nil
        expect(children(write_q, :target).size).to eq(1)

        expect(local_variable_target_node[:kind]).to eq(:local_variable_target)
        expect(local_variable_target_node[:line]).to eql(6)
        expect(local_variable_target_node[:fields].compact.size).to eq(1)
        expect(local_variable_target_node[:fields].fetch(:variable)).to eql(q_definition.fetch(:id))
        expect(populated_blocks(local_variable_target_node)).to be_empty
        expect(children(write_q, :value).size).to eq(1)

        expect(y6_call[:kind]).to eq(:call)
        expect(y6_call[:line]).to eql(6)
        expect(y6_call[:fields].compact.size).to eq(6)
        expect(y6_call[:fields].fetch(:name)).to eq(:y6)
        expect(y6_call[:fields].fetch(:safe_navigation)).to be(false)
        expect(y6_call[:fields].fetch(:forwarding)).to be(false)
        expect(y6_call[:fields].fetch(:attribute_write)).to be(false)
        expect(y6_call[:fields].fetch(:callee)).to eql(y6_method.fetch(:id))
        expect(y6_call[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(y6_call).keys).to contain_exactly(:block)
        expect(children(y6_call, :block).size).to eq(1)

        expect(block_node[:kind]).to eq(:block)
        expect(block_node[:line]).to eql(6)
        expect(block_node[:fields].compact.size).to eq(2)
        expect(block_node[:fields].fetch(:trailing_comma)).to be(false)
        expect(block_node[:fields].fetch(:return_variable)).to eql(return_value7.fetch(:id))
        expect(populated_blocks(block_node).keys).to contain_exactly(*block_node_block_names)
        expect(block_node[:blocks][:positional_parameters][:reachable]).to be_nil
        expect(children(block_node, :positional_parameters).size).to eq(1)

        expect(parameter_node4[:kind]).to eq(:parameter)
        expect(parameter_node4[:line]).to eql(6)
        expect(parameter_node4[:fields].compact.size).to eq(1)
        expect(parameter_node4[:fields].fetch(:variable)).to eql(x_definition.fetch(:id))
        expect(populated_blocks(parameter_node4)).to be_empty
        expect(block_node[:blocks][:keyword_parameters][:reachable]).to be_nil
        expect(children(block_node, :keyword_parameters).size).to eq(1)

        expect(parameter_node5[:kind]).to eq(:parameter)
        expect(parameter_node5[:line]).to eql(6)
        expect(parameter_node5[:fields].compact.size).to eq(1)
        expect(parameter_node5[:fields].fetch(:variable)).to eql(k_definition.fetch(:id))
        expect(populated_blocks(parameter_node5).keys).to contain_exactly(:value)
        expect(parameter_node5[:blocks][:value][:reachable]).to be_nil
        expect(children(parameter_node5, :value).size).to eq(1)

        expect(integer_node7[:kind]).to eq(:integer)
        expect(integer_node7[:line]).to eql(6)
        expect(integer_node7[:fields].compact.size).to eq(1)
        expect(integer_node7[:fields].fetch(:value)).to eql(1)
        expect(populated_blocks(integer_node7)).to be_empty
        expect(children(block_node, :body).size).to eq(1)

        expect(block_scope[:kind]).to eq(:scope)
        expect(block_scope[:line]).to eql(6)
        expect(block_scope[:fields].compact).to be_empty
        expect(populated_blocks(block_scope).keys).to contain_exactly(:variables, :body)
        expect(block_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(block_scope, :variables).size).to eq(3)

        expect(x_definition[:kind]).to eq(:variable_definition)
        expect(x_definition[:line]).to be_nil
        expect(x_definition[:fields].compact.size).to eq(2)
        expect(x_definition[:fields].fetch(:name)).to eq(:x)
        expect(x_definition[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(x_definition)).to be_empty

        expect(k_definition[:kind]).to eq(:variable_definition)
        expect(k_definition[:line]).to be_nil
        expect(k_definition[:fields].compact.size).to eq(2)
        expect(k_definition[:fields].fetch(:name)).to eq(:k)
        expect(k_definition[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(k_definition)).to be_empty

        expect(return_value7[:kind]).to eq(:variable_definition)
        expect(return_value7[:line]).to be_nil
        expect(return_value7[:fields].compact.size).to eq(1)
        expect(return_value7[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(return_value7)).to be_empty
        expect(block_scope[:blocks][:body][:reachable]).to be_nil
        expect(children(block_scope, :body).size).to eq(1)

        expect(local_variable_read_node[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node[:line]).to eql(6)
        expect(local_variable_read_node[:fields].compact.size).to eq(2)
        expect(local_variable_read_node[:fields].fetch(:variable)).to eql(k_definition.fetch(:id))
        expect(local_variable_read_node[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(local_variable_read_node)).to be_empty

        expect(write_r[:kind]).to eq(:write)
        expect(write_r[:line]).to eql(7)
        expect(write_r[:fields].compact).to be_empty
        expect(populated_blocks(write_r).keys).to contain_exactly(:target, :value)
        expect(write_r[:blocks][:target][:reachable]).to be_nil
        expect(children(write_r, :target).size).to eq(1)

        expect(local_variable_target_node2[:kind]).to eq(:local_variable_target)
        expect(local_variable_target_node2[:line]).to eql(7)
        expect(local_variable_target_node2[:fields].compact.size).to eq(1)
        expect(local_variable_target_node2[:fields].fetch(:variable)).to eql(r_definition.fetch(:id))
        expect(populated_blocks(local_variable_target_node2)).to be_empty
        expect(children(write_r, :value).size).to eq(1)

        expect(y6_call3[:kind]).to eq(:call)
        expect(y6_call3[:line]).to eql(7)
        expect(y6_call3[:fields].compact.size).to eq(6)
        expect(y6_call3[:fields].fetch(:name)).to eq(:y6)
        expect(y6_call3[:fields].fetch(:safe_navigation)).to be(false)
        expect(y6_call3[:fields].fetch(:forwarding)).to be(false)
        expect(y6_call3[:fields].fetch(:attribute_write)).to be(false)
        expect(y6_call3[:fields].fetch(:callee)).to eql(y6_method3.fetch(:id))
        expect(y6_call3[:fields].fetch(:type)).to eq(:never)
        expect(populated_blocks(y6_call3).keys).to contain_exactly(:block)
        expect(y6_call3[:blocks][:block][:reachable]).to be_nil
        expect(children(y6_call3, :block).size).to eq(1)

        expect(block_node3[:kind]).to eq(:block)
        expect(block_node3[:line]).to eql(7)
        expect(block_node3[:fields].compact.size).to eq(2)
        expect(block_node3[:fields].fetch(:trailing_comma)).to be(false)
        expect(block_node3[:fields].fetch(:return_variable)).to eql(return_value8.fetch(:id))
        expect(populated_blocks(block_node3).keys).to contain_exactly(:positional_parameters, :body)
        expect(block_node3[:blocks][:positional_parameters][:reachable]).to be_nil
        expect(children(block_node3, :positional_parameters).size).to eq(1)

        expect(parameter_node6[:kind]).to eq(:parameter)
        expect(parameter_node6[:line]).to eql(7)
        expect(parameter_node6[:fields].compact.size).to eq(1)
        expect(parameter_node6[:fields].fetch(:variable)).to eql(x_definition2.fetch(:id))
        expect(populated_blocks(parameter_node6)).to be_empty
        expect(block_node3[:blocks][:body][:reachable]).to be_nil
        expect(children(block_node3, :body).size).to eq(1)

        expect(block_node3_scope[:kind]).to eq(:scope)
        expect(block_node3_scope[:line]).to eql(7)
        expect(block_node3_scope[:fields].compact).to be_empty
        expect(populated_blocks(block_node3_scope).keys).to contain_exactly(:variables, :body)
        expect(block_node3_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(block_node3_scope, :variables).size).to eq(2)

        expect(x_definition2[:kind]).to eq(:variable_definition)
        expect(x_definition2[:line]).to be_nil
        expect(x_definition2[:fields].compact.size).to eq(1)
        expect(x_definition2[:fields].fetch(:name)).to eq(:x)
        expect(populated_blocks(x_definition2)).to be_empty

        expect(return_value8[:kind]).to eq(:variable_definition)
        expect(return_value8[:line]).to be_nil
        expect(return_value8[:fields].compact.size).to eq(1)
        expect(return_value8[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(return_value8)).to be_empty
        expect(block_node3_scope[:blocks][:body][:reachable]).to be_nil
        expect(children(block_node3_scope, :body).size).to eq(1)

        expect(integer_node8[:kind]).to eq(:integer)
        expect(integer_node8[:line]).to eql(7)
        expect(integer_node8[:fields].compact.size).to eq(1)
        expect(integer_node8[:fields].fetch(:value)).to eql(1)
        expect(populated_blocks(integer_node8)).to be_empty

        expect(write_s[:kind]).to eq(:write)
        expect(write_s[:line]).to eql(8)
        expect(write_s[:fields].compact).to be_empty
        expect(populated_blocks(write_s).keys).to contain_exactly(:target, :value)
        expect(write_s[:blocks][:target][:reachable]).to be_nil
        expect(children(write_s, :target).size).to eq(1)

        expect(local_variable_target_node3[:kind]).to eq(:local_variable_target)
        expect(local_variable_target_node3[:line]).to eql(8)
        expect(local_variable_target_node3[:fields].compact.size).to eq(1)
        expect(local_variable_target_node3[:fields].fetch(:variable)).to eql(s_definition.fetch(:id))
        expect(populated_blocks(local_variable_target_node3)).to be_empty
        expect(children(write_s, :value).size).to eq(1)

        expect(y6_call2[:kind]).to eq(:call)
        expect(y6_call2[:line]).to eql(8)
        expect(y6_call2[:fields].compact.size).to eq(6)
        expect(y6_call2[:fields].fetch(:name)).to eq(:y6)
        expect(y6_call2[:fields].fetch(:safe_navigation)).to be(false)
        expect(y6_call2[:fields].fetch(:forwarding)).to be(false)
        expect(y6_call2[:fields].fetch(:attribute_write)).to be(false)
        expect(y6_call2[:fields].fetch(:callee)).to eql(y6_method2.fetch(:id))
        expect(y6_call2[:fields].fetch(:type)).to eq(:never)
        expect(populated_blocks(y6_call2).keys).to contain_exactly(:block)
        expect(children(y6_call2, :block).size).to eq(1)

        expect(block_node2[:kind]).to eq(:block)
        expect(block_node2[:line]).to eql(8)
        expect(block_node2[:fields].compact.size).to eq(2)
        expect(block_node2[:fields].fetch(:trailing_comma)).to be(false)
        expect(block_node2[:fields].fetch(:return_variable)).to eql(return_value9.fetch(:id))
        expect(populated_blocks(block_node2).keys).to contain_exactly(*block_node_block_names)
        expect(block_node2[:blocks][:positional_parameters][:reachable]).to be_nil
        expect(children(block_node2, :positional_parameters).size).to eq(1)

        expect(parameter_node7[:kind]).to eq(:parameter)
        expect(parameter_node7[:line]).to eql(8)
        expect(parameter_node7[:fields].compact.size).to eq(1)
        expect(parameter_node7[:fields].fetch(:variable)).to eql(x_definition3.fetch(:id))
        expect(populated_blocks(parameter_node7)).to be_empty
        expect(block_node2[:blocks][:keyword_parameters][:reachable]).to be_nil
        expect(children(block_node2, :keyword_parameters).size).to eq(1)

        expect(parameter_node8[:kind]).to eq(:parameter)
        expect(parameter_node8[:line]).to eql(8)
        expect(parameter_node8[:fields].compact.size).to eq(1)
        expect(parameter_node8[:fields].fetch(:variable)).to eql(j_definition.fetch(:id))
        expect(populated_blocks(parameter_node8).keys).to contain_exactly(:value)
        expect(parameter_node8[:blocks][:value][:reachable]).to be_nil
        expect(children(parameter_node8, :value).size).to eq(1)

        expect(integer_node9[:kind]).to eq(:integer)
        expect(integer_node9[:line]).to eql(8)
        expect(integer_node9[:fields].compact.size).to eq(1)
        expect(integer_node9[:fields].fetch(:value)).to eql(1)
        expect(populated_blocks(integer_node9)).to be_empty
        expect(block_node2[:blocks][:body][:reachable]).to be_nil
        expect(children(block_node2, :body).size).to eq(1)

        expect(block_node2_scope[:kind]).to eq(:scope)
        expect(block_node2_scope[:line]).to eql(8)
        expect(block_node2_scope[:fields].compact).to be_empty
        expect(populated_blocks(block_node2_scope).keys).to contain_exactly(:variables, :body)
        expect(block_node2_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(block_node2_scope, :variables).size).to eq(3)

        expect(x_definition3[:kind]).to eq(:variable_definition)
        expect(x_definition3[:line]).to be_nil
        expect(x_definition3[:fields].compact.size).to eq(1)
        expect(x_definition3[:fields].fetch(:name)).to eq(:x)
        expect(populated_blocks(x_definition3)).to be_empty

        expect(j_definition[:kind]).to eq(:variable_definition)
        expect(j_definition[:line]).to be_nil
        expect(j_definition[:fields].compact.size).to eq(1)
        expect(j_definition[:fields].fetch(:name)).to eq(:j)
        expect(populated_blocks(j_definition)).to be_empty

        expect(return_value9[:kind]).to eq(:variable_definition)
        expect(return_value9[:line]).to be_nil
        expect(return_value9[:fields].compact.size).to eq(1)
        expect(return_value9[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(return_value9)).to be_empty
        expect(block_node2_scope[:blocks][:body][:reachable]).to be_nil
        expect(children(block_node2_scope, :body).size).to eq(1)

        expect(integer_node10[:kind]).to eq(:integer)
        expect(integer_node10[:line]).to eql(8)
        expect(integer_node10[:fields].compact.size).to eq(1)
        expect(integer_node10[:fields].fetch(:value)).to eql(1)
        expect(populated_blocks(integer_node10)).to be_empty
      end
    end

    context "with a method that yields to blocks returning Procs that take keyword parameters of different names" do
      let(:source) { <<~RUBY }
        #{prelude}class Object
          Primitive.builtin_def :proc, returns: Proc, parameters: {}
        end
        class Proc
          def call(...) = Primitive.proc_call(...)
        end
        def y7 = yield
        t = y7 { proc { |k: 1| k } }
        u = y7 { proc { |j: 1| j } }
        t.call
        u.call
      RUBY

      let(:object_class) { statements.fetch(2) }
      let(:object_class_scope) { children(object_class, :body).fetch(0) }
      let(:proc_method) { children(object_class_scope, :body).fetch(0) }
      let(:proc_method_scope) { children(proc_method, :body).fetch(0) }
      let(:return_value) { children(proc_method_scope, :variables).fetch(1) }
      let(:proc_class) { statements.fetch(3) }
      let(:proc_class_scope) { children(proc_class, :body).fetch(0) }
      let(:call_method) { children(proc_class_scope, :body).fetch(0) }
      let(:call_method_scope) { children(call_method, :body).fetch(0) }
      let(:return_value2) { children(call_method_scope, :variables).fetch(1) }
      let(:write_t) { statements.fetch(6) }
      let(:y7_call) { children(write_t, :value).fetch(0) }
      let(:block_node) { children(y7_call, :block).fetch(0) }
      let(:block_scope) { children(block_node, :body).fetch(0) }
      let(:proc_call) { children(block_scope, :body).fetch(0) }
      let(:block_node2) { children(proc_call, :block).fetch(0) }
      let(:call_method2) { children(proc_class_scope, :body).fetch(1) }
      let(:call_method2_scope) { children(call_method2, :body).fetch(0) }
      let(:return_value3) { children(call_method2_scope, :variables).fetch(1) }
      let(:write_u) { statements.fetch(7) }
      let(:y7_call2) { children(write_u, :value).fetch(0) }
      let(:block_node3) { children(y7_call2, :block).fetch(0) }
      let(:block_node3_scope) { children(block_node3, :body).fetch(0) }
      let(:proc_call2) { children(block_node3_scope, :body).fetch(0) }
      let(:block_node4) { children(proc_call2, :block).fetch(0) }
      let(:y7_method) { statements.fetch(4) }
      let(:y7_method_scope) { children(y7_method, :body).fetch(0) }
      let(:return_value4) { children(y7_method_scope, :variables).fetch(1) }
      let(:return_value5) { children(y7_method_scope, :variables).fetch(2) }
      let(:y7_method2) { statements.fetch(5) }
      let(:y7_method2_scope) { children(y7_method2, :body).fetch(0) }
      let(:return_value6) { children(y7_method2_scope, :variables).fetch(1) }
      let(:return_value7) { children(y7_method2_scope, :variables).fetch(2) }
      let(:t_definition) { variable_definitions.fetch(1) }
      let(:return_value8) { children(block_scope, :variables).fetch(0) }
      let(:block_node2_scope) { children(block_node2, :body).fetch(0) }
      let(:return_value9) { children(block_node2_scope, :variables).fetch(1) }
      let(:k_definition) { children(block_node2_scope, :variables).fetch(0) }
      let(:u_definition) { variable_definitions.fetch(2) }
      let(:return_value10) { children(block_node3_scope, :variables).fetch(0) }
      let(:block_node4_scope) { children(block_node4, :body).fetch(0) }
      let(:return_value11) { children(block_node4_scope, :variables).fetch(1) }
      let(:j_definition) { children(block_node4_scope, :variables).fetch(0) }
      let(:call_call) { statements.fetch(8) }
      let(:call_call2) { statements.fetch(9) }
      let(:constant_read_node) { children(object_class, :constant_path).fetch(0) }
      let(:variable_definition_node) { children(object_class_scope, :variables).fetch(0) }
      let(:variable_definition_node2) { children(proc_method_scope, :variables).fetch(0) }
      let(:constant_read_node2) { children(proc_class, :constant_path).fetch(0) }
      let(:variable_definition_node3) { children(proc_class_scope, :variables).fetch(0) }
      let(:variable_definition_node4) { children(call_method_scope, :variables).fetch(0) }
      let(:proc_call_node) { children(call_method_scope, :body).fetch(0) }
      let(:call_block_parameter) { children(call_method, :block_parameter).fetch(0) }
      let(:call_block_definition) { children(call_method_scope, :variables).fetch(2) }
      let(:call_block_argument) { children(proc_call_node, :block).fetch(0) }
      let(:call_block_read) { children(call_block_argument, :expression).fetch(0) }
      let(:variable_definition_node5) { children(call_method2_scope, :variables).fetch(0) }
      let(:proc_call_node2) { children(call_method2_scope, :body).fetch(0) }
      let(:call_method2_block_parameter) { children(call_method2, :block_parameter).fetch(0) }
      let(:call_method2_block_definition) { children(call_method2_scope, :variables).fetch(2) }
      let(:call_method2_block_argument) { children(proc_call_node2, :block).fetch(0) }
      let(:call_method2_block_read) { children(call_method2_block_argument, :expression).fetch(0) }
      let(:parameter_node) { children(y7_method, :block_parameter).fetch(0) }
      let(:variable_definition_node6) { children(y7_method_scope, :variables).fetch(0) }
      let(:yield_node) { children(y7_method_scope, :body).fetch(0) }
      let(:parameter_node2) { children(y7_method2, :block_parameter).fetch(0) }
      let(:variable_definition_node7) { children(y7_method2_scope, :variables).fetch(0) }
      let(:yield_node2) { children(y7_method2_scope, :body).fetch(0) }
      let(:local_variable_target_node) { children(write_t, :target).fetch(0) }
      let(:parameter_node3) { children(block_node2, :keyword_parameters).fetch(0) }
      let(:integer_node) { children(parameter_node3, :value).fetch(0) }
      let(:local_variable_read_node) { children(block_node2_scope, :body).fetch(0) }
      let(:local_variable_target_node2) { children(write_u, :target).fetch(0) }
      let(:parameter_node4) { children(block_node4, :keyword_parameters).fetch(0) }
      let(:integer_node2) { children(parameter_node4, :value).fetch(0) }
      let(:local_variable_read_node2) { children(block_node4_scope, :body).fetch(0) }
      let(:local_variable_read_node3) { children(call_call, :receiver).fetch(0) }
      let(:local_variable_read_node4) { children(call_call2, :receiver).fetch(0) }

      it do # rubocop:disable Metrics/BlockLength
        expect(variable_definitions.size).to eq(3)

        expect(self_definition[:kind]).to eq(:variable_definition)
        expect(self_definition[:line]).to be_nil
        expect(self_definition[:fields].compact.size).to eq(2)
        expect(self_definition[:fields].fetch(:name)).to eq(:self)
        expect(self_definition[:fields].fetch(:type)).to eq(:Object)
        expect(populated_blocks(self_definition)).to be_empty

        expect(t_definition[:kind]).to eq(:variable_definition)
        expect(t_definition[:line]).to be_nil
        expect(t_definition[:fields].compact.size).to eq(2)
        expect(t_definition[:fields].fetch(:name)).to eq(:t)
        expect(t_definition[:fields].fetch(:type)).to eq(:"Proc[(k: Int32) -> Int32]")
        expect(populated_blocks(t_definition)).to be_empty

        expect(u_definition[:kind]).to eq(:variable_definition)
        expect(u_definition[:line]).to be_nil
        expect(u_definition[:fields].compact.size).to eq(2)
        expect(u_definition[:fields].fetch(:name)).to eq(:u)
        expect(u_definition[:fields].fetch(:type)).to eq(:"Proc[(j: Int32) -> Int32]")
        expect(populated_blocks(u_definition)).to be_empty
        expect(statements.drop(2).size).to eq(8)

        expect(object_class[:kind]).to eq(:class)
        expect(object_class[:line]).to eql(5)
        expect(object_class[:fields].compact.size).to eq(1)
        expect(object_class[:fields].fetch(:ancestors)).to eq(%i[Object BasicObject])
        expect(populated_blocks(object_class).keys).to contain_exactly(:constant_path, :body)
        expect(object_class[:blocks][:constant_path][:reachable]).to be_nil
        expect(children(object_class, :constant_path).size).to eq(1)

        expect(constant_read_node[:kind]).to eq(:constant_read)
        expect(constant_read_node[:line]).to eql(5)
        expect(constant_read_node[:fields].compact.size).to eq(2)
        expect(constant_read_node[:fields].fetch(:name)).to eq(:Object)
        expect(constant_read_node[:fields].fetch(:qualified)).to be(false)
        expect(populated_blocks(constant_read_node)).to be_empty
        expect(children(object_class, :body).size).to eq(1)

        expect(object_class_scope[:kind]).to eq(:scope)
        expect(object_class_scope[:line]).to eql(5)
        expect(object_class_scope[:fields].compact).to be_empty
        expect(populated_blocks(object_class_scope).keys).to contain_exactly(:variables, :body)
        expect(object_class_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(object_class_scope, :variables).size).to eq(1)

        expect(variable_definition_node[:kind]).to eq(:variable_definition)
        expect(variable_definition_node[:line]).to be_nil
        expect(variable_definition_node[:fields].compact.size).to eq(2)
        expect(variable_definition_node[:fields].fetch(:name)).to eq(:self)
        expect(variable_definition_node[:fields].fetch(:type)).to eq(:"#<Class:Object>")
        expect(populated_blocks(variable_definition_node)).to be_empty
        expect(object_class_scope[:blocks][:body][:reachable]).to be_nil
        expect(children(object_class_scope, :body).size).to eq(1)

        expect(proc_method[:kind]).to eq(:method_definition)
        expect(proc_method[:line]).to eql(6)
        expect(proc_method[:fields].compact.size).to eq(4)
        expect(proc_method[:fields].fetch(:name)).to eq(:proc)
        expect(proc_method[:fields].fetch(:kind)).to eq(:builtin_def)
        expect(proc_method[:fields].fetch(:forwarding)).to be(false)
        expect(proc_method[:fields].fetch(:return_variable)).to eql(return_value.fetch(:id))
        expect(populated_blocks(proc_method).keys).to contain_exactly(:body)
        expect(proc_method[:blocks][:body][:reachable]).to be_nil
        expect(children(proc_method, :body).size).to eq(1)

        expect(proc_method_scope[:kind]).to eq(:scope)
        expect(proc_method_scope[:line]).to eql(6)
        expect(proc_method_scope[:fields].compact).to be_empty
        expect(populated_blocks(proc_method_scope).keys).to contain_exactly(:variables)
        expect(proc_method_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(proc_method_scope, :variables).size).to eq(2)

        expect(variable_definition_node2[:kind]).to eq(:variable_definition)
        expect(variable_definition_node2[:line]).to be_nil
        expect(variable_definition_node2[:fields].compact.size).to eq(1)
        expect(variable_definition_node2[:fields].fetch(:name)).to eq(:self)
        expect(populated_blocks(variable_definition_node2)).to be_empty

        expect(return_value[:kind]).to eq(:variable_definition)
        expect(return_value[:line]).to be_nil
        expect(return_value[:fields].compact.size).to eq(1)
        expect(return_value[:fields].fetch(:type)).to eq(:Proc)
        expect(populated_blocks(return_value)).to be_empty

        expect(proc_class[:kind]).to eq(:class)
        expect(proc_class[:line]).to eql(8)
        expect(proc_class[:fields].compact.size).to eq(1)
        expect(proc_class[:fields].fetch(:ancestors)).to eq(%i[Proc Object BasicObject])
        expect(populated_blocks(proc_class).keys).to contain_exactly(:constant_path, :body)
        expect(proc_class[:blocks][:constant_path][:reachable]).to be_nil
        expect(children(proc_class, :constant_path).size).to eq(1)

        expect(constant_read_node2[:kind]).to eq(:constant_read)
        expect(constant_read_node2[:line]).to eql(8)
        expect(constant_read_node2[:fields].compact.size).to eq(2)
        expect(constant_read_node2[:fields].fetch(:name)).to eq(:Proc)
        expect(constant_read_node2[:fields].fetch(:qualified)).to be(false)
        expect(populated_blocks(constant_read_node2)).to be_empty
        expect(children(proc_class, :body).size).to eq(1)

        expect(proc_class_scope[:kind]).to eq(:scope)
        expect(proc_class_scope[:line]).to eql(8)
        expect(proc_class_scope[:fields].compact).to be_empty
        expect(populated_blocks(proc_class_scope).keys).to contain_exactly(:variables, :body)
        expect(proc_class_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(proc_class_scope, :variables).size).to eq(1)

        expect(variable_definition_node3[:kind]).to eq(:variable_definition)
        expect(variable_definition_node3[:line]).to be_nil
        expect(variable_definition_node3[:fields].compact.size).to eq(2)
        expect(variable_definition_node3[:fields].fetch(:name)).to eq(:self)
        expect(variable_definition_node3[:fields].fetch(:type)).to eq(:"#<Class:Proc>")
        expect(populated_blocks(variable_definition_node3)).to be_empty
        expect(children(proc_class_scope, :body).size).to eq(2)

        expect(call_method[:kind]).to eq(:method_definition)
        expect(call_method[:line]).to eql(9)
        expect(call_method[:fields].compact.size).to eq(4)
        expect(call_method[:fields].fetch(:name)).to eq(:call)
        expect(call_method[:fields].fetch(:kind)).to eq(:def)
        expect(call_method[:fields].fetch(:forwarding)).to be(true)
        expect(call_method[:fields].fetch(:return_variable)).to eql(return_value2.fetch(:id))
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
        expect(call_method_scope[:line]).to eql(9)
        expect(call_method_scope[:fields].compact).to be_empty
        expect(populated_blocks(call_method_scope).keys).to contain_exactly(:variables, :body)
        expect(call_method_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(call_method_scope, :variables).size).to eq(3)

        expect(variable_definition_node4[:kind]).to eq(:variable_definition)
        expect(variable_definition_node4[:line]).to be_nil
        expect(variable_definition_node4[:fields].compact.size).to eq(2)
        expect(variable_definition_node4[:fields].fetch(:name)).to eq(:self)
        expect(variable_definition_node4[:fields].fetch(:type)).to eq(:"Proc[(k: Int32) -> Int32]")
        expect(populated_blocks(variable_definition_node4)).to be_empty

        expect(return_value2[:kind]).to eq(:variable_definition)
        expect(return_value2[:line]).to be_nil
        expect(return_value2[:fields].compact.size).to eq(1)
        expect(return_value2[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(return_value2)).to be_empty

        expect(call_block_definition[:kind]).to eq(:variable_definition)
        expect(call_block_definition[:line]).to be_nil
        expect(call_block_definition[:fields].compact.size).to eq(1)
        expect(call_block_definition[:fields].fetch(:type)).to eq(:nil)
        expect(populated_blocks(call_block_definition)).to be_empty
        expect(call_method_scope[:blocks][:body][:reachable]).to be_nil
        expect(children(call_method_scope, :body).size).to eq(1)

        expect(proc_call_node[:kind]).to eq(:proc_call)
        expect(proc_call_node[:line]).to eql(9)
        expect(proc_call_node[:fields].compact.size).to eq(3)
        expect(proc_call_node[:fields].fetch(:forwarding)).to be(true)
        expect(proc_call_node[:fields][:callees]).to match([eql(block_node2.fetch(:id))])
        expect(proc_call_node[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(proc_call_node).keys).to contain_exactly(:block)
        expect(proc_call_node[:blocks][:block][:reachable]).to be_nil
        expect(children(proc_call_node, :block).size).to eq(1)

        expect(call_block_argument[:kind]).to eq(:block_argument)
        expect(call_block_argument[:line]).to eql(9)
        expect(call_block_argument[:fields].compact).to be_empty
        expect(populated_blocks(call_block_argument).keys).to contain_exactly(:expression)
        expect(call_block_argument[:blocks][:expression][:reachable]).to be_nil
        expect(children(call_block_argument, :expression).size).to eq(1)

        expect(call_block_read[:kind]).to eq(:local_variable_read)
        expect(call_block_read[:line]).to eql(9)
        expect(call_block_read[:fields].compact.size).to eq(2)
        expect(call_block_read[:fields].fetch(:type)).to eq(:nil)
        expect(call_block_read[:fields].fetch(:variable)).to eql(call_block_definition.fetch(:id))
        expect(populated_blocks(call_block_read)).to be_empty

        expect(call_method2[:kind]).to eq(:method_definition)
        expect(call_method2[:line]).to eql(9)
        expect(call_method2[:fields].compact.size).to eq(4)
        expect(call_method2[:fields].fetch(:name)).to eq(:call)
        expect(call_method2[:fields].fetch(:kind)).to eq(:def)
        expect(call_method2[:fields].fetch(:forwarding)).to be(true)
        expect(call_method2[:fields].fetch(:return_variable)).to eql(return_value3.fetch(:id))
        expect(populated_blocks(call_method2).keys).to contain_exactly(:block_parameter, :body)
        expect(call_method2[:blocks][:block_parameter][:reachable]).to be_nil
        expect(children(call_method2, :block_parameter).size).to eq(1)

        expect(call_method2_block_parameter[:kind]).to eq(:parameter)
        expect(call_method2_block_parameter[:line]).to be_nil
        expect(call_method2_block_parameter[:fields].compact.size).to eq(1)
        expect(call_method2_block_parameter[:fields].fetch(:variable)).to eql(call_method2_block_definition.fetch(:id))
        expect(populated_blocks(call_method2_block_parameter)).to be_empty
        expect(call_method2[:blocks][:body][:reachable]).to be_nil
        expect(children(call_method2, :body).size).to eq(1)

        expect(call_method2_scope[:kind]).to eq(:scope)
        expect(call_method2_scope[:line]).to eql(9)
        expect(call_method2_scope[:fields].compact).to be_empty
        expect(populated_blocks(call_method2_scope).keys).to contain_exactly(:variables, :body)
        expect(call_method2_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(call_method2_scope, :variables).size).to eq(3)

        expect(variable_definition_node5[:kind]).to eq(:variable_definition)
        expect(variable_definition_node5[:line]).to be_nil
        expect(variable_definition_node5[:fields].compact.size).to eq(2)
        expect(variable_definition_node5[:fields].fetch(:name)).to eq(:self)
        expect(variable_definition_node5[:fields].fetch(:type)).to eq(:"Proc[(j: Int32) -> Int32]")
        expect(populated_blocks(variable_definition_node5)).to be_empty

        expect(return_value3[:kind]).to eq(:variable_definition)
        expect(return_value3[:line]).to be_nil
        expect(return_value3[:fields].compact.size).to eq(1)
        expect(return_value3[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(return_value3)).to be_empty

        expect(call_method2_block_definition[:kind]).to eq(:variable_definition)
        expect(call_method2_block_definition[:line]).to be_nil
        expect(call_method2_block_definition[:fields].compact.size).to eq(1)
        expect(call_method2_block_definition[:fields].fetch(:type)).to eq(:nil)
        expect(populated_blocks(call_method2_block_definition)).to be_empty
        expect(call_method2_scope[:blocks][:body][:reachable]).to be_nil
        expect(children(call_method2_scope, :body).size).to eq(1)

        expect(proc_call_node2[:kind]).to eq(:proc_call)
        expect(proc_call_node2[:line]).to eql(9)
        expect(proc_call_node2[:fields].compact.size).to eq(3)
        expect(proc_call_node2[:fields].fetch(:forwarding)).to be(true)
        expect(proc_call_node2[:fields].fetch(:callees)).to match([eql(block_node4.fetch(:id))])
        expect(proc_call_node2[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(proc_call_node2).keys).to contain_exactly(:block)
        expect(proc_call_node2[:blocks][:block][:reachable]).to be_nil
        expect(children(proc_call_node2, :block).size).to eq(1)

        expect(call_method2_block_argument[:kind]).to eq(:block_argument)
        expect(call_method2_block_argument[:line]).to eql(9)
        expect(call_method2_block_argument[:fields].compact).to be_empty
        expect(populated_blocks(call_method2_block_argument).keys).to contain_exactly(:expression)
        expect(call_method2_block_argument[:blocks][:expression][:reachable]).to be_nil
        expect(children(call_method2_block_argument, :expression).size).to eq(1)

        expect(call_method2_block_read[:kind]).to eq(:local_variable_read)
        expect(call_method2_block_read[:line]).to eql(9)
        expect(call_method2_block_read[:fields].compact.size).to eq(2)
        expect(call_method2_block_read[:fields].fetch(:type)).to eq(:nil)
        expect(call_method2_block_read[:fields].fetch(:variable)).to eql(call_method2_block_definition.fetch(:id))
        expect(populated_blocks(call_method2_block_read)).to be_empty

        expect(y7_method[:kind]).to eq(:method_definition)
        expect(y7_method[:line]).to eql(11)
        expect(y7_method[:fields].compact.size).to eq(4)
        expect(y7_method[:fields].fetch(:name)).to eq(:y7)
        expect(y7_method[:fields].fetch(:kind)).to eq(:def)
        expect(y7_method[:fields].fetch(:forwarding)).to be(false)
        expect(y7_method[:fields].fetch(:return_variable)).to eql(return_value4.fetch(:id))
        expect(populated_blocks(y7_method).keys).to contain_exactly(:block_parameter, :body)
        expect(y7_method[:blocks][:block_parameter][:reachable]).to be_nil
        expect(children(y7_method, :block_parameter).size).to eq(1)

        expect(parameter_node[:kind]).to eq(:parameter)
        expect(parameter_node[:line]).to be_nil
        expect(parameter_node[:fields].compact.size).to eq(1)
        expect(parameter_node[:fields].fetch(:variable)).to eql(return_value5.fetch(:id))
        expect(populated_blocks(parameter_node)).to be_empty
        expect(y7_method[:blocks][:body][:reachable]).to be_nil
        expect(children(y7_method, :body).size).to eq(1)

        expect(y7_method_scope[:kind]).to eq(:scope)
        expect(y7_method_scope[:line]).to eql(11)
        expect(y7_method_scope[:fields].compact).to be_empty
        expect(populated_blocks(y7_method_scope).keys).to contain_exactly(:variables, :body)
        expect(y7_method_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(y7_method_scope, :variables).size).to eq(3)

        expect(variable_definition_node6[:kind]).to eq(:variable_definition)
        expect(variable_definition_node6[:line]).to be_nil
        expect(variable_definition_node6[:fields].compact.size).to eq(2)
        expect(variable_definition_node6[:fields].fetch(:name)).to eq(:self)
        expect(variable_definition_node6[:fields].fetch(:type)).to eq(:Object)
        expect(populated_blocks(variable_definition_node6)).to be_empty

        expect(return_value4[:kind]).to eq(:variable_definition)
        expect(return_value4[:line]).to be_nil
        expect(return_value4[:fields].compact.size).to eq(1)
        expect(return_value4[:fields].fetch(:type)).to eq(:"Proc[(k: Int32) -> Int32]")
        expect(populated_blocks(return_value4)).to be_empty

        expect(return_value5[:kind]).to eq(:variable_definition)
        expect(return_value5[:line]).to be_nil
        expect(return_value5[:fields].compact.size).to eq(1)
        expect(return_value5[:fields].fetch(:type)).to eq(:"Proc[() -> Proc[(k: Int32) -> Int32]]")
        expect(populated_blocks(return_value5)).to be_empty
        expect(y7_method_scope[:blocks][:body][:reachable]).to be_nil
        expect(children(y7_method_scope, :body).size).to eq(1)

        expect(yield_node[:kind]).to eq(:yield)
        expect(yield_node[:line]).to eql(11)
        expect(yield_node[:fields].compact.size).to eq(3)
        expect(yield_node[:fields].fetch(:block_parameter)).to eql(return_value5.fetch(:id))
        expect(yield_node[:fields].fetch(:callees)).to match([eql(block_node.fetch(:id))])
        expect(yield_node[:fields].fetch(:type)).to eq(:"Proc[(k: Int32) -> Int32]")
        expect(populated_blocks(yield_node)).to be_empty

        expect(y7_method2[:kind]).to eq(:method_definition)
        expect(y7_method2[:line]).to eql(11)
        expect(y7_method2[:fields].compact.size).to eq(4)
        expect(y7_method2[:fields].fetch(:name)).to eq(:y7)
        expect(y7_method2[:fields].fetch(:kind)).to eq(:def)
        expect(y7_method2[:fields].fetch(:forwarding)).to be(false)
        expect(y7_method2[:fields].fetch(:return_variable)).to eql(return_value6.fetch(:id))
        expect(populated_blocks(y7_method2).keys).to contain_exactly(:block_parameter, :body)
        expect(y7_method2[:blocks][:block_parameter][:reachable]).to be_nil
        expect(children(y7_method2, :block_parameter).size).to eq(1)

        expect(parameter_node2[:kind]).to eq(:parameter)
        expect(parameter_node2[:line]).to be_nil
        expect(parameter_node2[:fields].compact.size).to eq(1)
        expect(parameter_node2[:fields].fetch(:variable)).to eql(return_value7.fetch(:id))
        expect(populated_blocks(parameter_node2)).to be_empty
        expect(y7_method2[:blocks][:body][:reachable]).to be_nil
        expect(children(y7_method2, :body).size).to eq(1)

        expect(y7_method2_scope[:kind]).to eq(:scope)
        expect(y7_method2_scope[:line]).to eql(11)
        expect(y7_method2_scope[:fields].compact).to be_empty
        expect(populated_blocks(y7_method2_scope).keys).to contain_exactly(:variables, :body)
        expect(y7_method2_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(y7_method2_scope, :variables).size).to eq(3)

        expect(variable_definition_node7[:kind]).to eq(:variable_definition)
        expect(variable_definition_node7[:line]).to be_nil
        expect(variable_definition_node7[:fields].compact.size).to eq(2)
        expect(variable_definition_node7[:fields].fetch(:name)).to eq(:self)
        expect(variable_definition_node7[:fields].fetch(:type)).to eq(:Object)
        expect(populated_blocks(variable_definition_node7)).to be_empty

        expect(return_value6[:kind]).to eq(:variable_definition)
        expect(return_value6[:line]).to be_nil
        expect(return_value6[:fields].compact.size).to eq(1)
        expect(return_value6[:fields].fetch(:type)).to eq(:"Proc[(j: Int32) -> Int32]")
        expect(populated_blocks(return_value6)).to be_empty

        expect(return_value7[:kind]).to eq(:variable_definition)
        expect(return_value7[:line]).to be_nil
        expect(return_value7[:fields].compact.size).to eq(1)
        expect(return_value7[:fields].fetch(:type)).to eq(:"Proc[() -> Proc[(j: Int32) -> Int32]]")
        expect(populated_blocks(return_value7)).to be_empty
        expect(y7_method2_scope[:blocks][:body][:reachable]).to be_nil
        expect(children(y7_method2_scope, :body).size).to eq(1)

        expect(yield_node2[:kind]).to eq(:yield)
        expect(yield_node2[:line]).to eql(11)
        expect(yield_node2[:fields].compact.size).to eq(3)
        expect(yield_node2[:fields].fetch(:block_parameter)).to eql(return_value7.fetch(:id))
        expect(yield_node2[:fields].fetch(:callees)).to match([eql(block_node3.fetch(:id))])
        expect(yield_node2[:fields].fetch(:type)).to eq(:"Proc[(j: Int32) -> Int32]")
        expect(populated_blocks(yield_node2)).to be_empty

        expect(write_t[:kind]).to eq(:write)
        expect(write_t[:line]).to eql(12)
        expect(write_t[:fields].compact).to be_empty
        expect(populated_blocks(write_t).keys).to contain_exactly(:target, :value)
        expect(write_t[:blocks][:target][:reachable]).to be_nil
        expect(children(write_t, :target).size).to eq(1)

        expect(local_variable_target_node[:kind]).to eq(:local_variable_target)
        expect(local_variable_target_node[:line]).to eql(12)
        expect(local_variable_target_node[:fields].compact.size).to eq(1)
        expect(local_variable_target_node[:fields].fetch(:variable)).to eql(t_definition.fetch(:id))
        expect(populated_blocks(local_variable_target_node)).to be_empty
        expect(children(write_t, :value).size).to eq(1)

        expect(y7_call[:kind]).to eq(:call)
        expect(y7_call[:line]).to eql(12)
        expect(y7_call[:fields].compact.size).to eq(6)
        expect(y7_call[:fields].fetch(:name)).to eq(:y7)
        expect(y7_call[:fields].fetch(:safe_navigation)).to be(false)
        expect(y7_call[:fields].fetch(:forwarding)).to be(false)
        expect(y7_call[:fields].fetch(:attribute_write)).to be(false)
        expect(y7_call[:fields].fetch(:callee)).to eql(y7_method.fetch(:id))
        expect(y7_call[:fields].fetch(:type)).to eq(:"Proc[(k: Int32) -> Int32]")
        expect(populated_blocks(y7_call).keys).to contain_exactly(:block)
        expect(children(y7_call, :block).size).to eq(1)

        expect(block_node[:kind]).to eq(:block)
        expect(block_node[:line]).to eql(12)
        expect(block_node[:fields].compact.size).to eq(2)
        expect(block_node[:fields].fetch(:trailing_comma)).to be(false)
        expect(block_node[:fields].fetch(:return_variable)).to eql(return_value8.fetch(:id))
        expect(populated_blocks(block_node).keys).to contain_exactly(:body)
        expect(children(block_node, :body).size).to eq(1)

        expect(block_scope[:kind]).to eq(:scope)
        expect(block_scope[:line]).to eql(12)
        expect(block_scope[:fields].compact).to be_empty
        expect(populated_blocks(block_scope).keys).to contain_exactly(:variables, :body)
        expect(block_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(block_scope, :variables).size).to eq(1)

        expect(return_value8[:kind]).to eq(:variable_definition)
        expect(return_value8[:line]).to be_nil
        expect(return_value8[:fields].compact.size).to eq(1)
        expect(return_value8[:fields].fetch(:type)).to eq(:"Proc[(k: Int32) -> Int32]")
        expect(populated_blocks(return_value8)).to be_empty
        expect(children(block_scope, :body).size).to eq(1)

        expect(proc_call[:kind]).to eq(:call)
        expect(proc_call[:line]).to eql(12)
        expect(proc_call[:fields].compact.size).to eq(6)
        expect(proc_call[:fields].fetch(:name)).to eq(:proc)
        expect(proc_call[:fields].fetch(:safe_navigation)).to be(false)
        expect(proc_call[:fields].fetch(:forwarding)).to be(false)
        expect(proc_call[:fields].fetch(:attribute_write)).to be(false)
        expect(proc_call[:fields].fetch(:callee)).to eql(proc_method.fetch(:id))
        expect(proc_call[:fields].fetch(:type)).to eq(:"Proc[(k: Int32) -> Int32]")
        expect(populated_blocks(proc_call).keys).to contain_exactly(:block)
        expect(children(proc_call, :block).size).to eq(1)

        expect(block_node2[:kind]).to eq(:block)
        expect(block_node2[:line]).to eql(12)
        expect(block_node2[:fields].compact.size).to eq(2)
        expect(block_node2[:fields].fetch(:trailing_comma)).to be(false)
        expect(block_node2[:fields].fetch(:return_variable)).to eql(return_value9.fetch(:id))
        expect(populated_blocks(block_node2).keys).to contain_exactly(:keyword_parameters, :body)
        expect(block_node2[:blocks][:keyword_parameters][:reachable]).to be_nil
        expect(children(block_node2, :keyword_parameters).size).to eq(1)

        expect(parameter_node3[:kind]).to eq(:parameter)
        expect(parameter_node3[:line]).to eql(12)
        expect(parameter_node3[:fields].compact.size).to eq(1)
        expect(parameter_node3[:fields].fetch(:variable)).to eql(k_definition.fetch(:id))
        expect(populated_blocks(parameter_node3).keys).to contain_exactly(:value)
        expect(parameter_node3[:blocks][:value][:reachable]).to be_nil
        expect(children(parameter_node3, :value).size).to eq(1)

        expect(integer_node[:kind]).to eq(:integer)
        expect(integer_node[:line]).to eql(12)
        expect(integer_node[:fields].compact.size).to eq(1)
        expect(integer_node[:fields].fetch(:value)).to eql(1)
        expect(populated_blocks(integer_node)).to be_empty
        expect(block_node2[:blocks][:body][:reachable]).to be_nil
        expect(children(block_node2, :body).size).to eq(1)

        expect(block_node2_scope[:kind]).to eq(:scope)
        expect(block_node2_scope[:line]).to eql(12)
        expect(block_node2_scope[:fields].compact).to be_empty
        expect(populated_blocks(block_node2_scope).keys).to contain_exactly(:variables, :body)
        expect(block_node2_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(block_node2_scope, :variables).size).to eq(2)

        expect(k_definition[:kind]).to eq(:variable_definition)
        expect(k_definition[:line]).to be_nil
        expect(k_definition[:fields].compact.size).to eq(2)
        expect(k_definition[:fields].fetch(:name)).to eq(:k)
        expect(k_definition[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(k_definition)).to be_empty

        expect(return_value9[:kind]).to eq(:variable_definition)
        expect(return_value9[:line]).to be_nil
        expect(return_value9[:fields].compact.size).to eq(1)
        expect(return_value9[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(return_value9)).to be_empty
        expect(block_node2_scope[:blocks][:body][:reachable]).to be_nil
        expect(children(block_node2_scope, :body).size).to eq(1)

        expect(local_variable_read_node[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node[:line]).to eql(12)
        expect(local_variable_read_node[:fields].compact.size).to eq(2)
        expect(local_variable_read_node[:fields].fetch(:variable)).to eql(k_definition.fetch(:id))
        expect(local_variable_read_node[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(local_variable_read_node)).to be_empty

        expect(write_u[:kind]).to eq(:write)
        expect(write_u[:line]).to eql(13)
        expect(write_u[:fields].compact).to be_empty
        expect(populated_blocks(write_u).keys).to contain_exactly(:target, :value)
        expect(write_u[:blocks][:target][:reachable]).to be_nil
        expect(children(write_u, :target).size).to eq(1)

        expect(local_variable_target_node2[:kind]).to eq(:local_variable_target)
        expect(local_variable_target_node2[:line]).to eql(13)
        expect(local_variable_target_node2[:fields].compact.size).to eq(1)
        expect(local_variable_target_node2[:fields].fetch(:variable)).to eql(u_definition.fetch(:id))
        expect(populated_blocks(local_variable_target_node2)).to be_empty
        expect(children(write_u, :value).size).to eq(1)

        expect(y7_call2[:kind]).to eq(:call)
        expect(y7_call2[:line]).to eql(13)
        expect(y7_call2[:fields].compact.size).to eq(6)
        expect(y7_call2[:fields].fetch(:name)).to eq(:y7)
        expect(y7_call2[:fields].fetch(:safe_navigation)).to be(false)
        expect(y7_call2[:fields].fetch(:forwarding)).to be(false)
        expect(y7_call2[:fields].fetch(:attribute_write)).to be(false)
        expect(y7_call2[:fields].fetch(:callee)).to eql(y7_method2.fetch(:id))
        expect(y7_call2[:fields].fetch(:type)).to eq(:"Proc[(j: Int32) -> Int32]")
        expect(populated_blocks(y7_call2).keys).to contain_exactly(:block)
        expect(children(y7_call2, :block).size).to eq(1)

        expect(block_node3[:kind]).to eq(:block)
        expect(block_node3[:line]).to eql(13)
        expect(block_node3[:fields].compact.size).to eq(2)
        expect(block_node3[:fields].fetch(:trailing_comma)).to be(false)
        expect(block_node3[:fields].fetch(:return_variable)).to eql(return_value10.fetch(:id))
        expect(populated_blocks(block_node3).keys).to contain_exactly(:body)
        expect(children(block_node3, :body).size).to eq(1)

        expect(block_node3_scope[:kind]).to eq(:scope)
        expect(block_node3_scope[:line]).to eql(13)
        expect(block_node3_scope[:fields].compact).to be_empty
        expect(populated_blocks(block_node3_scope).keys).to contain_exactly(:variables, :body)
        expect(block_node3_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(block_node3_scope, :variables).size).to eq(1)

        expect(return_value10[:kind]).to eq(:variable_definition)
        expect(return_value10[:line]).to be_nil
        expect(return_value10[:fields].compact.size).to eq(1)
        expect(return_value10[:fields].fetch(:type)).to eq(:"Proc[(j: Int32) -> Int32]")
        expect(populated_blocks(return_value10)).to be_empty
        expect(children(block_node3_scope, :body).size).to eq(1)

        expect(proc_call2[:kind]).to eq(:call)
        expect(proc_call2[:line]).to eql(13)
        expect(proc_call2[:fields].compact.size).to eq(6)
        expect(proc_call2[:fields].fetch(:name)).to eq(:proc)
        expect(proc_call2[:fields].fetch(:safe_navigation)).to be(false)
        expect(proc_call2[:fields].fetch(:forwarding)).to be(false)
        expect(proc_call2[:fields].fetch(:attribute_write)).to be(false)
        expect(proc_call2[:fields].fetch(:callee)).to eql(proc_method.fetch(:id))
        expect(proc_call2[:fields].fetch(:type)).to eq(:"Proc[(j: Int32) -> Int32]")
        expect(populated_blocks(proc_call2).keys).to contain_exactly(:block)
        expect(children(proc_call2, :block).size).to eq(1)

        expect(block_node4[:kind]).to eq(:block)
        expect(block_node4[:line]).to eql(13)
        expect(block_node4[:fields].compact.size).to eq(2)
        expect(block_node4[:fields].fetch(:trailing_comma)).to be(false)
        expect(block_node4[:fields].fetch(:return_variable)).to eql(return_value11.fetch(:id))
        expect(populated_blocks(block_node4).keys).to contain_exactly(:keyword_parameters, :body)
        expect(block_node4[:blocks][:keyword_parameters][:reachable]).to be_nil
        expect(children(block_node4, :keyword_parameters).size).to eq(1)

        expect(parameter_node4[:kind]).to eq(:parameter)
        expect(parameter_node4[:line]).to eql(13)
        expect(parameter_node4[:fields].compact.size).to eq(1)
        expect(parameter_node4[:fields].fetch(:variable)).to eql(j_definition.fetch(:id))
        expect(populated_blocks(parameter_node4).keys).to contain_exactly(:value)
        expect(parameter_node4[:blocks][:value][:reachable]).to be_nil
        expect(children(parameter_node4, :value).size).to eq(1)

        expect(integer_node2[:kind]).to eq(:integer)
        expect(integer_node2[:line]).to eql(13)
        expect(integer_node2[:fields].compact.size).to eq(1)
        expect(integer_node2[:fields].fetch(:value)).to eql(1)
        expect(populated_blocks(integer_node2)).to be_empty
        expect(block_node4[:blocks][:body][:reachable]).to be_nil
        expect(children(block_node4, :body).size).to eq(1)

        expect(block_node4_scope[:kind]).to eq(:scope)
        expect(block_node4_scope[:line]).to eql(13)
        expect(block_node4_scope[:fields].compact).to be_empty
        expect(populated_blocks(block_node4_scope).keys).to contain_exactly(:variables, :body)
        expect(block_node4_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(block_node4_scope, :variables).size).to eq(2)

        expect(j_definition[:kind]).to eq(:variable_definition)
        expect(j_definition[:line]).to be_nil
        expect(j_definition[:fields].compact.size).to eq(2)
        expect(j_definition[:fields].fetch(:name)).to eq(:j)
        expect(j_definition[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(j_definition)).to be_empty

        expect(return_value11[:kind]).to eq(:variable_definition)
        expect(return_value11[:line]).to be_nil
        expect(return_value11[:fields].compact.size).to eq(1)
        expect(return_value11[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(return_value11)).to be_empty
        expect(block_node4_scope[:blocks][:body][:reachable]).to be_nil
        expect(children(block_node4_scope, :body).size).to eq(1)

        expect(local_variable_read_node2[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node2[:line]).to eql(13)
        expect(local_variable_read_node2[:fields].compact.size).to eq(2)
        expect(local_variable_read_node2[:fields].fetch(:variable)).to eql(j_definition.fetch(:id))
        expect(local_variable_read_node2[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(local_variable_read_node2)).to be_empty

        expect(call_call[:kind]).to eq(:call)
        expect(call_call[:line]).to eql(14)
        expect(call_call[:fields].compact.size).to eq(6)
        expect(call_call[:fields].fetch(:name)).to eq(:call)
        expect(call_call[:fields].fetch(:safe_navigation)).to be(false)
        expect(call_call[:fields].fetch(:forwarding)).to be(false)
        expect(call_call[:fields].fetch(:attribute_write)).to be(false)
        expect(call_call[:fields].fetch(:callee)).to eql(call_method.fetch(:id))
        expect(call_call[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(call_call).keys).to contain_exactly(:receiver)
        expect(call_call[:blocks][:receiver][:reachable]).to be_nil
        expect(children(call_call, :receiver).size).to eq(1)

        expect(local_variable_read_node3[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node3[:line]).to eql(14)
        expect(local_variable_read_node3[:fields].compact.size).to eq(2)
        expect(local_variable_read_node3[:fields].fetch(:variable)).to eql(t_definition.fetch(:id))
        expect(local_variable_read_node3[:fields].fetch(:type)).to eq(:"Proc[(k: Int32) -> Int32]")
        expect(populated_blocks(local_variable_read_node3)).to be_empty

        expect(call_call2[:kind]).to eq(:call)
        expect(call_call2[:line]).to eql(15)
        expect(call_call2[:fields].compact.size).to eq(6)
        expect(call_call2[:fields].fetch(:name)).to eq(:call)
        expect(call_call2[:fields].fetch(:safe_navigation)).to be(false)
        expect(call_call2[:fields].fetch(:forwarding)).to be(false)
        expect(call_call2[:fields].fetch(:attribute_write)).to be(false)
        expect(call_call2[:fields].fetch(:callee)).to eql(call_method2.fetch(:id))
        expect(call_call2[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(call_call2).keys).to contain_exactly(:receiver)
        expect(call_call2[:blocks][:receiver][:reachable]).to be_nil
        expect(children(call_call2, :receiver).size).to eq(1)

        expect(local_variable_read_node4[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node4[:line]).to eql(15)
        expect(local_variable_read_node4[:fields].compact.size).to eq(2)
        expect(local_variable_read_node4[:fields].fetch(:variable)).to eql(u_definition.fetch(:id))
        expect(local_variable_read_node4[:fields].fetch(:type)).to eq(:"Proc[(j: Int32) -> Int32]")
        expect(populated_blocks(local_variable_read_node4)).to be_empty
      end
    end
  end
end
