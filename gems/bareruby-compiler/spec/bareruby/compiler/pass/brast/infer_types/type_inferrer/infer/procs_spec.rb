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

    context "with Procs that their calls pass arguments of different types" do
      let(:source) { <<~RUBY }
        #{prelude}class Integer
          Primitive.native_def :*, function: :mul_float, returns: Float, parameters: { other: Float }
        end
        class Object
          def keep(&block) = block
        end
        class Proc
          def call(...) = Primitive.proc_call(...)
        end
        f = keep { |x| x * 1.5 }
        t = f.call(2)
        g = keep { |x| x }
        g.call(1)
        h = g.call(nil)
      RUBY

      let(:integer_class) { statements.fetch(2) }
      let(:integer_class_scope) { children(integer_class, :body).fetch(0) }
      let(:operator_method) { children(integer_class_scope, :body).fetch(0) }
      let(:operator_method_scope) { children(operator_method, :body).fetch(0) }
      let(:return_value) { children(operator_method_scope, :variables).fetch(2) }
      let(:other_definition) { children(operator_method_scope, :variables).fetch(1) }
      let(:object_class) { statements.fetch(3) }
      let(:object_class_scope) { children(object_class, :body).fetch(0) }
      let(:keep_method) { children(object_class_scope, :body).fetch(0) }
      let(:keep_method_scope) { children(keep_method, :body).fetch(0) }
      let(:return_value2) { children(keep_method_scope, :variables).fetch(2) }
      let(:block_definition) { children(keep_method_scope, :variables).fetch(1) }
      let(:keep_method2) { children(object_class_scope, :body).fetch(1) }
      let(:keep_method2_scope) { children(keep_method2, :body).fetch(0) }
      let(:return_value3) { children(keep_method2_scope, :variables).fetch(2) }
      let(:block_definition2) { children(keep_method2_scope, :variables).fetch(1) }
      let(:proc_class) { statements.fetch(4) }
      let(:proc_class_scope) { children(proc_class, :body).fetch(0) }
      let(:call_method) { children(proc_class_scope, :body).fetch(0) }
      let(:call_method_scope) { children(call_method, :body).fetch(0) }
      let(:return_value4) { children(call_method_scope, :variables).fetch(1) }
      let(:return_value5) { children(call_method_scope, :variables).fetch(3) }
      let(:write_f) { statements.fetch(5) }
      let(:keep_call) { children(write_f, :value).fetch(0) }
      let(:block_node) { children(keep_call, :block).fetch(0) }
      let(:call_method2) { children(proc_class_scope, :body).fetch(1) }
      let(:call_method2_scope) { children(call_method2, :body).fetch(0) }
      let(:return_value6) { children(call_method2_scope, :variables).fetch(1) }
      let(:return_value7) { children(call_method2_scope, :variables).fetch(3) }
      let(:write_g) { statements.fetch(7) }
      let(:keep_call2) { children(write_g, :value).fetch(0) }
      let(:block_node2) { children(keep_call2, :block).fetch(0) }
      let(:call_method3) { children(proc_class_scope, :body).fetch(2) }
      let(:call_method3_scope) { children(call_method3, :body).fetch(0) }
      let(:return_value8) { children(call_method3_scope, :variables).fetch(1) }
      let(:return_value9) { children(call_method3_scope, :variables).fetch(3) }
      let(:f_definition) { variable_definitions.fetch(1) }
      let(:block_scope) { children(block_node, :body).fetch(0) }
      let(:return_value10) { children(block_scope, :variables).fetch(1) }
      let(:x_definition) { children(block_scope, :variables).fetch(0) }
      let(:t_definition) { variable_definitions.fetch(2) }
      let(:g_definition) { variable_definitions.fetch(3) }
      let(:block_node2_scope) { children(block_node2, :body).fetch(0) }
      let(:return_value11) { children(block_node2_scope, :variables).fetch(1) }
      let(:x_definition2) { children(block_node2_scope, :variables).fetch(0) }
      let(:h_definition) { variable_definitions.fetch(4) }
      let(:operator_call) { children(block_scope, :body).fetch(0) }
      let(:write_t) { statements.fetch(6) }
      let(:call_call) { children(write_t, :value).fetch(0) }
      let(:call_call2) { statements.fetch(8) }
      let(:write_h) { statements.fetch(9) }
      let(:call_call3) { children(write_h, :value).fetch(0) }
      let(:constant_read_node) { children(integer_class, :constant_path).fetch(0) }
      let(:variable_definition_node) { children(integer_class_scope, :variables).fetch(0) }
      let(:parameter_node) { children(operator_method, :positional_parameters).fetch(0) }
      let(:variable_definition_node2) { children(operator_method_scope, :variables).fetch(0) }
      let(:constant_read_node2) { children(object_class, :constant_path).fetch(0) }
      let(:variable_definition_node3) { children(object_class_scope, :variables).fetch(0) }
      let(:parameter_node2) { children(keep_method, :block_parameter).fetch(0) }
      let(:variable_definition_node4) { children(keep_method_scope, :variables).fetch(0) }
      let(:local_variable_read_node) { children(keep_method_scope, :body).fetch(0) }
      let(:parameter_node3) { children(keep_method2, :block_parameter).fetch(0) }
      let(:variable_definition_node5) { children(keep_method2_scope, :variables).fetch(0) }
      let(:local_variable_read_node2) { children(keep_method2_scope, :body).fetch(0) }
      let(:constant_read_node3) { children(proc_class, :constant_path).fetch(0) }
      let(:variable_definition_node6) { children(proc_class_scope, :variables).fetch(0) }
      let(:parameter_node4) { children(call_method, :positional_parameters).fetch(0) }
      let(:variable_definition_node7) { children(call_method_scope, :variables).fetch(0) }
      let(:proc_call_node) { children(call_method_scope, :body).fetch(0) }
      let(:call_block_parameter) { children(call_method, :block_parameter).fetch(0) }
      let(:call_block_definition) { children(call_method_scope, :variables).fetch(2) }
      let(:call_block_argument) { children(proc_call_node, :block).fetch(0) }
      let(:call_block_read) { children(call_block_argument, :expression).fetch(0) }
      let(:argument_node) { children(proc_call_node, :arguments).fetch(0) }
      let(:local_variable_read_node3) { children(argument_node, :value).fetch(0) }
      let(:parameter_node5) { children(call_method2, :positional_parameters).fetch(0) }
      let(:variable_definition_node8) { children(call_method2_scope, :variables).fetch(0) }
      let(:proc_call_node2) { children(call_method2_scope, :body).fetch(0) }
      let(:call_method2_block_parameter) { children(call_method2, :block_parameter).fetch(0) }
      let(:call_method2_block_definition) { children(call_method2_scope, :variables).fetch(2) }
      let(:call_method2_block_argument) { children(proc_call_node2, :block).fetch(0) }
      let(:call_method2_block_read) { children(call_method2_block_argument, :expression).fetch(0) }
      let(:argument_node2) { children(proc_call_node2, :arguments).fetch(0) }
      let(:local_variable_read_node4) { children(argument_node2, :value).fetch(0) }
      let(:parameter_node6) { children(call_method3, :positional_parameters).fetch(0) }
      let(:variable_definition_node9) { children(call_method3_scope, :variables).fetch(0) }
      let(:proc_call_node3) { children(call_method3_scope, :body).fetch(0) }
      let(:call_method3_block_parameter) { children(call_method3, :block_parameter).fetch(0) }
      let(:call_method3_block_definition) { children(call_method3_scope, :variables).fetch(2) }
      let(:call_method3_block_argument) { children(proc_call_node3, :block).fetch(0) }
      let(:call_method3_block_read) { children(call_method3_block_argument, :expression).fetch(0) }
      let(:argument_node3) { children(proc_call_node3, :arguments).fetch(0) }
      let(:local_variable_read_node5) { children(argument_node3, :value).fetch(0) }
      let(:local_variable_target_node) { children(write_f, :target).fetch(0) }
      let(:parameter_node7) { children(block_node, :positional_parameters).fetch(0) }
      let(:local_variable_read_node6) { children(operator_call, :receiver).fetch(0) }
      let(:argument_node4) { children(operator_call, :arguments).fetch(0) }
      let(:float_node) { children(argument_node4, :value).fetch(0) }
      let(:local_variable_target_node2) { children(write_t, :target).fetch(0) }
      let(:local_variable_read_node7) { children(call_call, :receiver).fetch(0) }
      let(:argument_node5) { children(call_call, :arguments).fetch(0) }
      let(:integer_node) { children(argument_node5, :value).fetch(0) }
      let(:local_variable_target_node3) { children(write_g, :target).fetch(0) }
      let(:parameter_node8) { children(block_node2, :positional_parameters).fetch(0) }
      let(:local_variable_read_node8) { children(block_node2_scope, :body).fetch(0) }
      let(:local_variable_read_node9) { children(call_call2, :receiver).fetch(0) }
      let(:argument_node6) { children(call_call2, :arguments).fetch(0) }
      let(:integer_node2) { children(argument_node6, :value).fetch(0) }
      let(:local_variable_target_node4) { children(write_h, :target).fetch(0) }
      let(:local_variable_read_node10) { children(call_call3, :receiver).fetch(0) }
      let(:argument_node7) { children(call_call3, :arguments).fetch(0) }
      let(:nil_node) { children(argument_node7, :value).fetch(0) }

      it do # rubocop:disable Metrics/BlockLength
        expect(variable_definitions.size).to eq(5)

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
        expect(f_definition[:fields].fetch(:type)).to eq(:"Proc[(Int32) -> Float]")
        expect(populated_blocks(f_definition)).to be_empty

        expect(t_definition[:kind]).to eq(:variable_definition)
        expect(t_definition[:line]).to be_nil
        expect(t_definition[:fields].compact.size).to eq(2)
        expect(t_definition[:fields].fetch(:name)).to eq(:t)
        expect(t_definition[:fields].fetch(:type)).to eq(:Float)
        expect(populated_blocks(t_definition)).to be_empty

        expect(g_definition[:kind]).to eq(:variable_definition)
        expect(g_definition[:line]).to be_nil
        expect(g_definition[:fields].compact.size).to eq(2)
        expect(g_definition[:fields].fetch(:name)).to eq(:g)
        expect(g_definition[:fields].fetch(:type)).to eq(:"Proc[(Int32?) -> Int32?]")
        expect(populated_blocks(g_definition)).to be_empty

        expect(h_definition[:kind]).to eq(:variable_definition)
        expect(h_definition[:line]).to be_nil
        expect(h_definition[:fields].compact.size).to eq(2)
        expect(h_definition[:fields].fetch(:name)).to eq(:h)
        expect(h_definition[:fields].fetch(:type)).to eq(:Int32?)
        expect(populated_blocks(h_definition)).to be_empty
        expect(statements.drop(2).size).to eq(8)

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
        expect(children(integer_class_scope, :body).size).to eq(1)

        expect(operator_method[:kind]).to eq(:method_definition)
        expect(operator_method[:line]).to eql(6)
        expect(operator_method[:fields].compact.size).to eq(5)
        expect(operator_method[:fields].fetch(:name)).to eq(:*)
        expect(operator_method[:fields].fetch(:kind)).to eq(:native_def)
        expect(operator_method[:fields].fetch(:function)).to eq(:mul_float)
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
        expect(other_definition[:fields].fetch(:type)).to eq(:Float)
        expect(populated_blocks(other_definition)).to be_empty

        expect(return_value[:kind]).to eq(:variable_definition)
        expect(return_value[:line]).to be_nil
        expect(return_value[:fields].compact.size).to eq(1)
        expect(return_value[:fields].fetch(:type)).to eq(:Float)
        expect(populated_blocks(return_value)).to be_empty

        expect(object_class[:kind]).to eq(:class)
        expect(object_class[:line]).to eql(8)
        expect(object_class[:fields].compact.size).to eq(1)
        expect(object_class[:fields].fetch(:ancestors)).to eq(%i[Object BasicObject])
        expect(populated_blocks(object_class).keys).to contain_exactly(:constant_path, :body)
        expect(object_class[:blocks][:constant_path][:reachable]).to be_nil
        expect(children(object_class, :constant_path).size).to eq(1)

        expect(constant_read_node2[:kind]).to eq(:constant_read)
        expect(constant_read_node2[:line]).to eql(8)
        expect(constant_read_node2[:fields].compact.size).to eq(2)
        expect(constant_read_node2[:fields].fetch(:name)).to eq(:Object)
        expect(constant_read_node2[:fields].fetch(:qualified)).to be(false)
        expect(populated_blocks(constant_read_node2)).to be_empty
        expect(children(object_class, :body).size).to eq(1)

        expect(object_class_scope[:kind]).to eq(:scope)
        expect(object_class_scope[:line]).to eql(8)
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
        expect(keep_method[:line]).to eql(9)
        expect(keep_method[:fields].compact.size).to eq(4)
        expect(keep_method[:fields].fetch(:name)).to eq(:keep)
        expect(keep_method[:fields].fetch(:kind)).to eq(:def)
        expect(keep_method[:fields].fetch(:forwarding)).to be(false)
        expect(keep_method[:fields].fetch(:return_variable)).to eql(return_value2.fetch(:id))
        expect(populated_blocks(keep_method).keys).to contain_exactly(:block_parameter, :body)
        expect(keep_method[:blocks][:block_parameter][:reachable]).to be_nil
        expect(children(keep_method, :block_parameter).size).to eq(1)

        expect(parameter_node2[:kind]).to eq(:parameter)
        expect(parameter_node2[:line]).to eql(9)
        expect(parameter_node2[:fields].compact.size).to eq(1)
        expect(parameter_node2[:fields].fetch(:variable)).to eql(block_definition.fetch(:id))
        expect(populated_blocks(parameter_node2)).to be_empty
        expect(keep_method[:blocks][:body][:reachable]).to be_nil
        expect(children(keep_method, :body).size).to eq(1)

        expect(keep_method_scope[:kind]).to eq(:scope)
        expect(keep_method_scope[:line]).to eql(9)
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
        expect(block_definition[:fields].fetch(:type)).to eq(:"Proc[(Int32) -> Float]")
        expect(populated_blocks(block_definition)).to be_empty

        expect(return_value2[:kind]).to eq(:variable_definition)
        expect(return_value2[:line]).to be_nil
        expect(return_value2[:fields].compact.size).to eq(1)
        expect(return_value2[:fields].fetch(:type)).to eq(:"Proc[(Int32) -> Float]")
        expect(populated_blocks(return_value2)).to be_empty
        expect(keep_method_scope[:blocks][:body][:reachable]).to be_nil
        expect(children(keep_method_scope, :body).size).to eq(1)

        expect(local_variable_read_node[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node[:line]).to eql(9)
        expect(local_variable_read_node[:fields].compact.size).to eq(2)
        expect(local_variable_read_node[:fields].fetch(:variable)).to eql(block_definition.fetch(:id))
        expect(local_variable_read_node[:fields].fetch(:type)).to eq(:"Proc[(Int32) -> Float]")
        expect(populated_blocks(local_variable_read_node)).to be_empty

        expect(keep_method2[:kind]).to eq(:method_definition)
        expect(keep_method2[:line]).to eql(9)
        expect(keep_method2[:fields].compact.size).to eq(4)
        expect(keep_method2[:fields].fetch(:name)).to eq(:keep)
        expect(keep_method2[:fields].fetch(:kind)).to eq(:def)
        expect(keep_method2[:fields].fetch(:forwarding)).to be(false)
        expect(keep_method2[:fields].fetch(:return_variable)).to eql(return_value3.fetch(:id))
        expect(populated_blocks(keep_method2).keys).to contain_exactly(:block_parameter, :body)
        expect(keep_method2[:blocks][:block_parameter][:reachable]).to be_nil
        expect(children(keep_method2, :block_parameter).size).to eq(1)

        expect(parameter_node3[:kind]).to eq(:parameter)
        expect(parameter_node3[:line]).to eql(9)
        expect(parameter_node3[:fields].compact.size).to eq(1)
        expect(parameter_node3[:fields].fetch(:variable)).to eql(block_definition2.fetch(:id))
        expect(populated_blocks(parameter_node3)).to be_empty
        expect(keep_method2[:blocks][:body][:reachable]).to be_nil
        expect(children(keep_method2, :body).size).to eq(1)

        expect(keep_method2_scope[:kind]).to eq(:scope)
        expect(keep_method2_scope[:line]).to eql(9)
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
        expect(block_definition2[:fields].fetch(:type)).to eq(:"Proc[(Int32?) -> Int32?]")
        expect(populated_blocks(block_definition2)).to be_empty

        expect(return_value3[:kind]).to eq(:variable_definition)
        expect(return_value3[:line]).to be_nil
        expect(return_value3[:fields].compact.size).to eq(1)
        expect(return_value3[:fields].fetch(:type)).to eq(:"Proc[(Int32?) -> Int32?]")
        expect(populated_blocks(return_value3)).to be_empty
        expect(keep_method2_scope[:blocks][:body][:reachable]).to be_nil
        expect(children(keep_method2_scope, :body).size).to eq(1)

        expect(local_variable_read_node2[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node2[:line]).to eql(9)
        expect(local_variable_read_node2[:fields].compact.size).to eq(2)
        expect(local_variable_read_node2[:fields].fetch(:variable)).to eql(block_definition2.fetch(:id))
        expect(local_variable_read_node2[:fields].fetch(:type)).to eq(:"Proc[(Int32?) -> Int32?]")
        expect(populated_blocks(local_variable_read_node2)).to be_empty

        expect(proc_class[:kind]).to eq(:class)
        expect(proc_class[:line]).to eql(11)
        expect(proc_class[:fields].compact.size).to eq(1)
        expect(proc_class[:fields].fetch(:ancestors)).to eq(%i[Proc Object BasicObject])
        expect(populated_blocks(proc_class).keys).to contain_exactly(:constant_path, :body)
        expect(proc_class[:blocks][:constant_path][:reachable]).to be_nil
        expect(children(proc_class, :constant_path).size).to eq(1)

        expect(constant_read_node3[:kind]).to eq(:constant_read)
        expect(constant_read_node3[:line]).to eql(11)
        expect(constant_read_node3[:fields].compact.size).to eq(2)
        expect(constant_read_node3[:fields].fetch(:name)).to eq(:Proc)
        expect(constant_read_node3[:fields].fetch(:qualified)).to be(false)
        expect(populated_blocks(constant_read_node3)).to be_empty
        expect(children(proc_class, :body).size).to eq(1)

        expect(proc_class_scope[:kind]).to eq(:scope)
        expect(proc_class_scope[:line]).to eql(11)
        expect(proc_class_scope[:fields].compact).to be_empty
        expect(populated_blocks(proc_class_scope).keys).to contain_exactly(:variables, :body)
        expect(proc_class_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(proc_class_scope, :variables).size).to eq(1)

        expect(variable_definition_node6[:kind]).to eq(:variable_definition)
        expect(variable_definition_node6[:line]).to be_nil
        expect(variable_definition_node6[:fields].compact.size).to eq(2)
        expect(variable_definition_node6[:fields].fetch(:name)).to eq(:self)
        expect(variable_definition_node6[:fields].fetch(:type)).to eq(:"#<Class:Proc>")
        expect(populated_blocks(variable_definition_node6)).to be_empty
        expect(children(proc_class_scope, :body).size).to eq(3)

        expect(call_method[:kind]).to eq(:method_definition)
        expect(call_method[:line]).to eql(12)
        expect(call_method[:fields].compact.size).to eq(4)
        expect(call_method[:fields].fetch(:name)).to eq(:call)
        expect(call_method[:fields].fetch(:kind)).to eq(:def)
        expect(call_method[:fields].fetch(:forwarding)).to be(true)
        expect(call_method[:fields].fetch(:return_variable)).to eql(return_value4.fetch(:id))
        expect(populated_blocks(call_method).keys).to contain_exactly(:positional_parameters, :block_parameter, :body)
        expect(call_method[:blocks][:positional_parameters][:reachable]).to be_nil
        expect(children(call_method, :positional_parameters).size).to eq(1)

        expect(parameter_node4[:kind]).to eq(:parameter)
        expect(parameter_node4[:line]).to be_nil
        expect(parameter_node4[:fields].compact.size).to eq(1)
        expect(parameter_node4[:fields].fetch(:variable)).to eql(return_value5.fetch(:id))
        expect(populated_blocks(parameter_node4)).to be_empty
        expect(call_method[:blocks][:block_parameter][:reachable]).to be_nil
        expect(children(call_method, :block_parameter).size).to eq(1)

        expect(call_block_parameter[:kind]).to eq(:parameter)
        expect(call_block_parameter[:line]).to be_nil
        expect(call_block_parameter[:fields].compact.size).to eq(1)
        expect(call_block_parameter[:fields].fetch(:variable)).to eql(call_block_definition.fetch(:id))
        expect(populated_blocks(call_block_parameter)).to be_empty
        expect(children(call_method, :body).size).to eq(1)

        expect(call_method_scope[:kind]).to eq(:scope)
        expect(call_method_scope[:line]).to eql(12)
        expect(call_method_scope[:fields].compact).to be_empty
        expect(populated_blocks(call_method_scope).keys).to contain_exactly(:variables, :body)
        expect(call_method_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(call_method_scope, :variables).size).to eq(4)

        expect(variable_definition_node7[:kind]).to eq(:variable_definition)
        expect(variable_definition_node7[:line]).to be_nil
        expect(variable_definition_node7[:fields].compact.size).to eq(2)
        expect(variable_definition_node7[:fields].fetch(:name)).to eq(:self)
        expect(variable_definition_node7[:fields].fetch(:type)).to eq(:"Proc[(Int32) -> Float]")
        expect(populated_blocks(variable_definition_node7)).to be_empty

        expect(return_value4[:kind]).to eq(:variable_definition)
        expect(return_value4[:line]).to be_nil
        expect(return_value4[:fields].compact.size).to eq(1)
        expect(return_value4[:fields].fetch(:type)).to eq(:Float)
        expect(populated_blocks(return_value4)).to be_empty

        expect(call_block_definition[:kind]).to eq(:variable_definition)
        expect(call_block_definition[:line]).to be_nil
        expect(call_block_definition[:fields].compact.size).to eq(1)
        expect(call_block_definition[:fields].fetch(:type)).to eq(:nil)
        expect(populated_blocks(call_block_definition)).to be_empty

        expect(return_value5[:kind]).to eq(:variable_definition)
        expect(return_value5[:line]).to be_nil
        expect(return_value5[:fields].compact.size).to eq(1)
        expect(return_value5[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(return_value5)).to be_empty
        expect(call_method_scope[:blocks][:body][:reachable]).to be_nil
        expect(children(call_method_scope, :body).size).to eq(1)

        expect(proc_call_node[:kind]).to eq(:proc_call)
        expect(proc_call_node[:line]).to eql(12)
        expect(proc_call_node[:fields].compact.size).to eq(3)
        expect(proc_call_node[:fields].fetch(:forwarding)).to be(true)
        expect(proc_call_node[:fields][:callees]).to match([eql(block_node.fetch(:id))])
        expect(proc_call_node[:fields].fetch(:type)).to eq(:Float)
        expect(populated_blocks(proc_call_node).keys).to contain_exactly(:arguments, :block)
        expect(proc_call_node[:blocks][:arguments][:reachable]).to be_nil
        expect(children(proc_call_node, :arguments).size).to eq(1)

        expect(argument_node[:kind]).to eq(:argument)
        expect(argument_node[:line]).to eql(12)
        expect(argument_node[:fields].compact).to be_empty
        expect(populated_blocks(argument_node).keys).to contain_exactly(:value)
        expect(argument_node[:blocks][:value][:reachable]).to be_nil
        expect(children(argument_node, :value).size).to eq(1)

        expect(local_variable_read_node3[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node3[:line]).to eql(12)
        expect(local_variable_read_node3[:fields].compact.size).to eq(2)
        expect(local_variable_read_node3[:fields].fetch(:variable)).to eql(return_value5.fetch(:id))
        expect(local_variable_read_node3[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(local_variable_read_node3)).to be_empty
        expect(proc_call_node[:blocks][:block][:reachable]).to be_nil
        expect(children(proc_call_node, :block).size).to eq(1)

        expect(call_block_argument[:kind]).to eq(:block_argument)
        expect(call_block_argument[:line]).to eql(12)
        expect(call_block_argument[:fields].compact).to be_empty
        expect(populated_blocks(call_block_argument).keys).to contain_exactly(:expression)
        expect(call_block_argument[:blocks][:expression][:reachable]).to be_nil
        expect(children(call_block_argument, :expression).size).to eq(1)

        expect(call_block_read[:kind]).to eq(:local_variable_read)
        expect(call_block_read[:line]).to eql(12)
        expect(call_block_read[:fields].compact.size).to eq(2)
        expect(call_block_read[:fields].fetch(:type)).to eq(:nil)
        expect(call_block_read[:fields].fetch(:variable)).to eql(call_block_definition.fetch(:id))
        expect(populated_blocks(call_block_read)).to be_empty

        expect(call_method2[:kind]).to eq(:method_definition)
        expect(call_method2[:line]).to eql(12)
        expect(call_method2[:fields].compact.size).to eq(4)
        expect(call_method2[:fields].fetch(:name)).to eq(:call)
        expect(call_method2[:fields].fetch(:kind)).to eq(:def)
        expect(call_method2[:fields].fetch(:forwarding)).to be(true)
        expect(call_method2[:fields].fetch(:return_variable)).to eql(return_value6.fetch(:id))
        expect(populated_blocks(call_method2).keys).to contain_exactly(:positional_parameters, :block_parameter, :body)
        expect(call_method2[:blocks][:positional_parameters][:reachable]).to be_nil
        expect(children(call_method2, :positional_parameters).size).to eq(1)

        expect(parameter_node5[:kind]).to eq(:parameter)
        expect(parameter_node5[:line]).to be_nil
        expect(parameter_node5[:fields].compact.size).to eq(1)
        expect(parameter_node5[:fields].fetch(:variable)).to eql(return_value7.fetch(:id))
        expect(populated_blocks(parameter_node5)).to be_empty
        expect(call_method2[:blocks][:block_parameter][:reachable]).to be_nil
        expect(children(call_method2, :block_parameter).size).to eq(1)

        expect(call_method2_block_parameter[:kind]).to eq(:parameter)
        expect(call_method2_block_parameter[:line]).to be_nil
        expect(call_method2_block_parameter[:fields].compact.size).to eq(1)
        expect(call_method2_block_parameter[:fields].fetch(:variable)).to eql(call_method2_block_definition.fetch(:id))
        expect(populated_blocks(call_method2_block_parameter)).to be_empty
        expect(children(call_method2, :body).size).to eq(1)

        expect(call_method2_scope[:kind]).to eq(:scope)
        expect(call_method2_scope[:line]).to eql(12)
        expect(call_method2_scope[:fields].compact).to be_empty
        expect(populated_blocks(call_method2_scope).keys).to contain_exactly(:variables, :body)
        expect(call_method2_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(call_method2_scope, :variables).size).to eq(4)

        expect(variable_definition_node8[:kind]).to eq(:variable_definition)
        expect(variable_definition_node8[:line]).to be_nil
        expect(variable_definition_node8[:fields].compact.size).to eq(2)
        expect(variable_definition_node8[:fields].fetch(:name)).to eq(:self)
        expect(variable_definition_node8[:fields].fetch(:type)).to eq(:"Proc[(Int32?) -> Int32?]")
        expect(populated_blocks(variable_definition_node8)).to be_empty

        expect(return_value6[:kind]).to eq(:variable_definition)
        expect(return_value6[:line]).to be_nil
        expect(return_value6[:fields].compact.size).to eq(1)
        expect(return_value6[:fields].fetch(:type)).to eq(:Int32?)
        expect(populated_blocks(return_value6)).to be_empty

        expect(call_method2_block_definition[:kind]).to eq(:variable_definition)
        expect(call_method2_block_definition[:line]).to be_nil
        expect(call_method2_block_definition[:fields].compact.size).to eq(1)
        expect(call_method2_block_definition[:fields].fetch(:type)).to eq(:nil)
        expect(populated_blocks(call_method2_block_definition)).to be_empty

        expect(return_value7[:kind]).to eq(:variable_definition)
        expect(return_value7[:line]).to be_nil
        expect(return_value7[:fields].compact.size).to eq(1)
        expect(return_value7[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(return_value7)).to be_empty
        expect(call_method2_scope[:blocks][:body][:reachable]).to be_nil
        expect(children(call_method2_scope, :body).size).to eq(1)

        expect(proc_call_node2[:kind]).to eq(:proc_call)
        expect(proc_call_node2[:line]).to eql(12)
        expect(proc_call_node2[:fields].compact.size).to eq(3)
        expect(proc_call_node2[:fields].fetch(:forwarding)).to be(true)
        expect(proc_call_node2[:fields].fetch(:callees)).to match([eql(block_node2.fetch(:id))])
        expect(proc_call_node2[:fields].fetch(:type)).to eq(:Int32?)
        expect(populated_blocks(proc_call_node2).keys).to contain_exactly(:arguments, :block)
        expect(proc_call_node2[:blocks][:arguments][:reachable]).to be_nil
        expect(children(proc_call_node2, :arguments).size).to eq(1)

        expect(argument_node2[:kind]).to eq(:argument)
        expect(argument_node2[:line]).to eql(12)
        expect(argument_node2[:fields].compact).to be_empty
        expect(populated_blocks(argument_node2).keys).to contain_exactly(:value)
        expect(argument_node2[:blocks][:value][:reachable]).to be_nil
        expect(children(argument_node2, :value).size).to eq(1)

        expect(local_variable_read_node4[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node4[:line]).to eql(12)
        expect(local_variable_read_node4[:fields].compact.size).to eq(2)
        expect(local_variable_read_node4[:fields].fetch(:variable)).to eql(return_value7.fetch(:id))
        expect(local_variable_read_node4[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(local_variable_read_node4)).to be_empty
        expect(proc_call_node2[:blocks][:block][:reachable]).to be_nil
        expect(children(proc_call_node2, :block).size).to eq(1)

        expect(call_method2_block_argument[:kind]).to eq(:block_argument)
        expect(call_method2_block_argument[:line]).to eql(12)
        expect(call_method2_block_argument[:fields].compact).to be_empty
        expect(populated_blocks(call_method2_block_argument).keys).to contain_exactly(:expression)
        expect(call_method2_block_argument[:blocks][:expression][:reachable]).to be_nil
        expect(children(call_method2_block_argument, :expression).size).to eq(1)

        expect(call_method2_block_read[:kind]).to eq(:local_variable_read)
        expect(call_method2_block_read[:line]).to eql(12)
        expect(call_method2_block_read[:fields].compact.size).to eq(2)
        expect(call_method2_block_read[:fields].fetch(:type)).to eq(:nil)
        expect(call_method2_block_read[:fields].fetch(:variable)).to eql(call_method2_block_definition.fetch(:id))
        expect(populated_blocks(call_method2_block_read)).to be_empty

        expect(call_method3[:kind]).to eq(:method_definition)
        expect(call_method3[:line]).to eql(12)
        expect(call_method3[:fields].compact.size).to eq(4)
        expect(call_method3[:fields].fetch(:name)).to eq(:call)
        expect(call_method3[:fields].fetch(:kind)).to eq(:def)
        expect(call_method3[:fields].fetch(:forwarding)).to be(true)
        expect(call_method3[:fields].fetch(:return_variable)).to eql(return_value8.fetch(:id))
        expect(populated_blocks(call_method3).keys).to contain_exactly(:positional_parameters, :block_parameter, :body)
        expect(call_method3[:blocks][:positional_parameters][:reachable]).to be_nil
        expect(children(call_method3, :positional_parameters).size).to eq(1)

        expect(parameter_node6[:kind]).to eq(:parameter)
        expect(parameter_node6[:line]).to be_nil
        expect(parameter_node6[:fields].compact.size).to eq(1)
        expect(parameter_node6[:fields].fetch(:variable)).to eql(return_value9.fetch(:id))
        expect(populated_blocks(parameter_node6)).to be_empty
        expect(call_method3[:blocks][:block_parameter][:reachable]).to be_nil
        expect(children(call_method3, :block_parameter).size).to eq(1)

        expect(call_method3_block_parameter[:kind]).to eq(:parameter)
        expect(call_method3_block_parameter[:line]).to be_nil
        expect(call_method3_block_parameter[:fields].compact.size).to eq(1)
        expect(call_method3_block_parameter[:fields].fetch(:variable)).to eql(call_method3_block_definition.fetch(:id))
        expect(populated_blocks(call_method3_block_parameter)).to be_empty
        expect(children(call_method3, :body).size).to eq(1)

        expect(call_method3_scope[:kind]).to eq(:scope)
        expect(call_method3_scope[:line]).to eql(12)
        expect(call_method3_scope[:fields].compact).to be_empty
        expect(populated_blocks(call_method3_scope).keys).to contain_exactly(:variables, :body)
        expect(call_method3_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(call_method3_scope, :variables).size).to eq(4)

        expect(variable_definition_node9[:kind]).to eq(:variable_definition)
        expect(variable_definition_node9[:line]).to be_nil
        expect(variable_definition_node9[:fields].compact.size).to eq(2)
        expect(variable_definition_node9[:fields].fetch(:name)).to eq(:self)
        expect(variable_definition_node9[:fields].fetch(:type)).to eq(:"Proc[(Int32?) -> Int32?]")
        expect(populated_blocks(variable_definition_node9)).to be_empty

        expect(return_value8[:kind]).to eq(:variable_definition)
        expect(return_value8[:line]).to be_nil
        expect(return_value8[:fields].compact.size).to eq(1)
        expect(return_value8[:fields].fetch(:type)).to eq(:Int32?)
        expect(populated_blocks(return_value8)).to be_empty

        expect(call_method3_block_definition[:kind]).to eq(:variable_definition)
        expect(call_method3_block_definition[:line]).to be_nil
        expect(call_method3_block_definition[:fields].compact.size).to eq(1)
        expect(call_method3_block_definition[:fields].fetch(:type)).to eq(:nil)
        expect(populated_blocks(call_method3_block_definition)).to be_empty

        expect(return_value9[:kind]).to eq(:variable_definition)
        expect(return_value9[:line]).to be_nil
        expect(return_value9[:fields].compact.size).to eq(1)
        expect(return_value9[:fields].fetch(:type)).to eq(:nil)
        expect(populated_blocks(return_value9)).to be_empty
        expect(call_method3_scope[:blocks][:body][:reachable]).to be_nil
        expect(children(call_method3_scope, :body).size).to eq(1)

        expect(proc_call_node3[:kind]).to eq(:proc_call)
        expect(proc_call_node3[:line]).to eql(12)
        expect(proc_call_node3[:fields].compact.size).to eq(3)
        expect(proc_call_node3[:fields].fetch(:forwarding)).to be(true)
        expect(proc_call_node3[:fields].fetch(:callees)).to match([eql(block_node2.fetch(:id))])
        expect(proc_call_node3[:fields].fetch(:type)).to eq(:Int32?)
        expect(populated_blocks(proc_call_node3).keys).to contain_exactly(:arguments, :block)
        expect(proc_call_node3[:blocks][:arguments][:reachable]).to be_nil
        expect(children(proc_call_node3, :arguments).size).to eq(1)

        expect(argument_node3[:kind]).to eq(:argument)
        expect(argument_node3[:line]).to eql(12)
        expect(argument_node3[:fields].compact).to be_empty
        expect(populated_blocks(argument_node3).keys).to contain_exactly(:value)
        expect(argument_node3[:blocks][:value][:reachable]).to be_nil
        expect(children(argument_node3, :value).size).to eq(1)

        expect(local_variable_read_node5[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node5[:line]).to eql(12)
        expect(local_variable_read_node5[:fields].compact.size).to eq(2)
        expect(local_variable_read_node5[:fields].fetch(:variable)).to eql(return_value9.fetch(:id))
        expect(local_variable_read_node5[:fields].fetch(:type)).to eq(:nil)
        expect(populated_blocks(local_variable_read_node5)).to be_empty
        expect(proc_call_node3[:blocks][:block][:reachable]).to be_nil
        expect(children(proc_call_node3, :block).size).to eq(1)

        expect(call_method3_block_argument[:kind]).to eq(:block_argument)
        expect(call_method3_block_argument[:line]).to eql(12)
        expect(call_method3_block_argument[:fields].compact).to be_empty
        expect(populated_blocks(call_method3_block_argument).keys).to contain_exactly(:expression)
        expect(call_method3_block_argument[:blocks][:expression][:reachable]).to be_nil
        expect(children(call_method3_block_argument, :expression).size).to eq(1)

        expect(call_method3_block_read[:kind]).to eq(:local_variable_read)
        expect(call_method3_block_read[:line]).to eql(12)
        expect(call_method3_block_read[:fields].compact.size).to eq(2)
        expect(call_method3_block_read[:fields].fetch(:type)).to eq(:nil)
        expect(call_method3_block_read[:fields].fetch(:variable)).to eql(call_method3_block_definition.fetch(:id))
        expect(populated_blocks(call_method3_block_read)).to be_empty

        expect(write_f[:kind]).to eq(:write)
        expect(write_f[:line]).to eql(14)
        expect(write_f[:fields].compact).to be_empty
        expect(populated_blocks(write_f).keys).to contain_exactly(:target, :value)
        expect(write_f[:blocks][:target][:reachable]).to be_nil
        expect(children(write_f, :target).size).to eq(1)

        expect(local_variable_target_node[:kind]).to eq(:local_variable_target)
        expect(local_variable_target_node[:line]).to eql(14)
        expect(local_variable_target_node[:fields].compact.size).to eq(1)
        expect(local_variable_target_node[:fields].fetch(:variable)).to eql(f_definition.fetch(:id))
        expect(populated_blocks(local_variable_target_node)).to be_empty
        expect(children(write_f, :value).size).to eq(1)

        expect(keep_call[:kind]).to eq(:call)
        expect(keep_call[:line]).to eql(14)
        expect(keep_call[:fields].compact.size).to eq(6)
        expect(keep_call[:fields].fetch(:name)).to eq(:keep)
        expect(keep_call[:fields].fetch(:safe_navigation)).to be(false)
        expect(keep_call[:fields].fetch(:forwarding)).to be(false)
        expect(keep_call[:fields].fetch(:attribute_write)).to be(false)
        expect(keep_call[:fields].fetch(:callee)).to eql(keep_method.fetch(:id))
        expect(keep_call[:fields].fetch(:type)).to eq(:"Proc[(Int32) -> Float]")
        expect(populated_blocks(keep_call).keys).to contain_exactly(:block)
        expect(children(keep_call, :block).size).to eq(1)

        expect(block_node[:kind]).to eq(:block)
        expect(block_node[:line]).to eql(14)
        expect(block_node[:fields].compact.size).to eq(2)
        expect(block_node[:fields].fetch(:trailing_comma)).to be(false)
        expect(block_node[:fields].fetch(:return_variable)).to eql(return_value10.fetch(:id))
        expect(populated_blocks(block_node).keys).to contain_exactly(:positional_parameters, :body)
        expect(block_node[:blocks][:positional_parameters][:reachable]).to be_nil
        expect(children(block_node, :positional_parameters).size).to eq(1)

        expect(parameter_node7[:kind]).to eq(:parameter)
        expect(parameter_node7[:line]).to eql(14)
        expect(parameter_node7[:fields].compact.size).to eq(1)
        expect(parameter_node7[:fields].fetch(:variable)).to eql(x_definition.fetch(:id))
        expect(populated_blocks(parameter_node7)).to be_empty
        expect(children(block_node, :body).size).to eq(1)

        expect(block_scope[:kind]).to eq(:scope)
        expect(block_scope[:line]).to eql(14)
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

        expect(return_value10[:kind]).to eq(:variable_definition)
        expect(return_value10[:line]).to be_nil
        expect(return_value10[:fields].compact.size).to eq(1)
        expect(return_value10[:fields].fetch(:type)).to eq(:Float)
        expect(populated_blocks(return_value10)).to be_empty
        expect(children(block_scope, :body).size).to eq(1)

        expect(operator_call[:kind]).to eq(:call)
        expect(operator_call[:line]).to eql(14)
        expect(operator_call[:fields].compact.size).to eq(6)
        expect(operator_call[:fields].fetch(:name)).to eq(:*)
        expect(operator_call[:fields].fetch(:safe_navigation)).to be(false)
        expect(operator_call[:fields].fetch(:forwarding)).to be(false)
        expect(operator_call[:fields].fetch(:attribute_write)).to be(false)
        expect(operator_call[:fields].fetch(:callee)).to eql(operator_method.fetch(:id))
        expect(operator_call[:fields].fetch(:type)).to eq(:Float)
        expect(populated_blocks(operator_call).keys).to contain_exactly(:receiver, :arguments)
        expect(operator_call[:blocks][:receiver][:reachable]).to be_nil
        expect(children(operator_call, :receiver).size).to eq(1)

        expect(local_variable_read_node6[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node6[:line]).to eql(14)
        expect(local_variable_read_node6[:fields].compact.size).to eq(2)
        expect(local_variable_read_node6[:fields].fetch(:variable)).to eql(x_definition.fetch(:id))
        expect(local_variable_read_node6[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(local_variable_read_node6)).to be_empty
        expect(operator_call[:blocks][:arguments][:reachable]).to be_nil
        expect(children(operator_call, :arguments).size).to eq(1)

        expect(argument_node4[:kind]).to eq(:argument)
        expect(argument_node4[:line]).to eql(14)
        expect(argument_node4[:fields].compact.size).to eq(1)
        expect(argument_node4[:fields].fetch(:parameter)).to eql(other_definition.fetch(:id))
        expect(populated_blocks(argument_node4).keys).to contain_exactly(:value)
        expect(argument_node4[:blocks][:value][:reachable]).to be_nil
        expect(children(argument_node4, :value).size).to eq(1)

        expect(float_node[:kind]).to eq(:float)
        expect(float_node[:line]).to eql(14)
        expect(float_node[:fields].compact.size).to eq(1)
        expect(float_node[:fields].fetch(:value)).to eq("1.5")
        expect(populated_blocks(float_node)).to be_empty

        expect(write_t[:kind]).to eq(:write)
        expect(write_t[:line]).to eql(15)
        expect(write_t[:fields].compact).to be_empty
        expect(populated_blocks(write_t).keys).to contain_exactly(:target, :value)
        expect(write_t[:blocks][:target][:reachable]).to be_nil
        expect(children(write_t, :target).size).to eq(1)

        expect(local_variable_target_node2[:kind]).to eq(:local_variable_target)
        expect(local_variable_target_node2[:line]).to eql(15)
        expect(local_variable_target_node2[:fields].compact.size).to eq(1)
        expect(local_variable_target_node2[:fields].fetch(:variable)).to eql(t_definition.fetch(:id))
        expect(populated_blocks(local_variable_target_node2)).to be_empty
        expect(children(write_t, :value).size).to eq(1)

        expect(call_call[:kind]).to eq(:call)
        expect(call_call[:line]).to eql(15)
        expect(call_call[:fields].compact.size).to eq(6)
        expect(call_call[:fields].fetch(:name)).to eq(:call)
        expect(call_call[:fields].fetch(:safe_navigation)).to be(false)
        expect(call_call[:fields].fetch(:forwarding)).to be(false)
        expect(call_call[:fields].fetch(:attribute_write)).to be(false)
        expect(call_call[:fields].fetch(:callee)).to eql(call_method.fetch(:id))
        expect(call_call[:fields].fetch(:type)).to eq(:Float)
        expect(populated_blocks(call_call).keys).to contain_exactly(:receiver, :arguments)
        expect(call_call[:blocks][:receiver][:reachable]).to be_nil
        expect(children(call_call, :receiver).size).to eq(1)

        expect(local_variable_read_node7[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node7[:line]).to eql(15)
        expect(local_variable_read_node7[:fields].compact.size).to eq(2)
        expect(local_variable_read_node7[:fields].fetch(:variable)).to eql(f_definition.fetch(:id))
        expect(local_variable_read_node7[:fields].fetch(:type)).to eq(:"Proc[(Int32) -> Float]")
        expect(populated_blocks(local_variable_read_node7)).to be_empty
        expect(call_call[:blocks][:arguments][:reachable]).to be_nil
        expect(children(call_call, :arguments).size).to eq(1)

        expect(argument_node5[:kind]).to eq(:argument)
        expect(argument_node5[:line]).to eql(15)
        expect(argument_node5[:fields].compact.size).to eq(1)
        expect(argument_node5[:fields].fetch(:parameter)).to eql(return_value5.fetch(:id))
        expect(populated_blocks(argument_node5).keys).to contain_exactly(:value)
        expect(argument_node5[:blocks][:value][:reachable]).to be_nil
        expect(children(argument_node5, :value).size).to eq(1)

        expect(integer_node[:kind]).to eq(:integer)
        expect(integer_node[:line]).to eql(15)
        expect(integer_node[:fields].compact.size).to eq(1)
        expect(integer_node[:fields].fetch(:value)).to eql(2)
        expect(populated_blocks(integer_node)).to be_empty

        expect(write_g[:kind]).to eq(:write)
        expect(write_g[:line]).to eql(16)
        expect(write_g[:fields].compact).to be_empty
        expect(populated_blocks(write_g).keys).to contain_exactly(:target, :value)
        expect(write_g[:blocks][:target][:reachable]).to be_nil
        expect(children(write_g, :target).size).to eq(1)

        expect(local_variable_target_node3[:kind]).to eq(:local_variable_target)
        expect(local_variable_target_node3[:line]).to eql(16)
        expect(local_variable_target_node3[:fields].compact.size).to eq(1)
        expect(local_variable_target_node3[:fields].fetch(:variable)).to eql(g_definition.fetch(:id))
        expect(populated_blocks(local_variable_target_node3)).to be_empty
        expect(children(write_g, :value).size).to eq(1)

        expect(keep_call2[:kind]).to eq(:call)
        expect(keep_call2[:line]).to eql(16)
        expect(keep_call2[:fields].compact.size).to eq(6)
        expect(keep_call2[:fields].fetch(:name)).to eq(:keep)
        expect(keep_call2[:fields].fetch(:safe_navigation)).to be(false)
        expect(keep_call2[:fields].fetch(:forwarding)).to be(false)
        expect(keep_call2[:fields].fetch(:attribute_write)).to be(false)
        expect(keep_call2[:fields].fetch(:callee)).to eql(keep_method2.fetch(:id))
        expect(keep_call2[:fields].fetch(:type)).to eq(:"Proc[(Int32?) -> Int32?]")
        expect(populated_blocks(keep_call2).keys).to contain_exactly(:block)
        expect(children(keep_call2, :block).size).to eq(1)

        expect(block_node2[:kind]).to eq(:block)
        expect(block_node2[:line]).to eql(16)
        expect(block_node2[:fields].compact.size).to eq(2)
        expect(block_node2[:fields].fetch(:trailing_comma)).to be(false)
        expect(block_node2[:fields].fetch(:return_variable)).to eql(return_value11.fetch(:id))
        expect(populated_blocks(block_node2).keys).to contain_exactly(:positional_parameters, :body)
        expect(block_node2[:blocks][:positional_parameters][:reachable]).to be_nil
        expect(children(block_node2, :positional_parameters).size).to eq(1)

        expect(parameter_node8[:kind]).to eq(:parameter)
        expect(parameter_node8[:line]).to eql(16)
        expect(parameter_node8[:fields].compact.size).to eq(1)
        expect(parameter_node8[:fields].fetch(:variable)).to eql(x_definition2.fetch(:id))
        expect(populated_blocks(parameter_node8)).to be_empty
        expect(block_node2[:blocks][:body][:reachable]).to be_nil
        expect(children(block_node2, :body).size).to eq(1)

        expect(block_node2_scope[:kind]).to eq(:scope)
        expect(block_node2_scope[:line]).to eql(16)
        expect(block_node2_scope[:fields].compact).to be_empty
        expect(populated_blocks(block_node2_scope).keys).to contain_exactly(:variables, :body)
        expect(block_node2_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(block_node2_scope, :variables).size).to eq(2)

        expect(x_definition2[:kind]).to eq(:variable_definition)
        expect(x_definition2[:line]).to be_nil
        expect(x_definition2[:fields].compact.size).to eq(2)
        expect(x_definition2[:fields].fetch(:name)).to eq(:x)
        expect(x_definition2[:fields].fetch(:type)).to eq(:Int32?)
        expect(populated_blocks(x_definition2)).to be_empty

        expect(return_value11[:kind]).to eq(:variable_definition)
        expect(return_value11[:line]).to be_nil
        expect(return_value11[:fields].compact.size).to eq(1)
        expect(return_value11[:fields].fetch(:type)).to eq(:Int32?)
        expect(populated_blocks(return_value11)).to be_empty
        expect(block_node2_scope[:blocks][:body][:reachable]).to be_nil
        expect(children(block_node2_scope, :body).size).to eq(1)

        expect(local_variable_read_node8[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node8[:line]).to eql(16)
        expect(local_variable_read_node8[:fields].compact.size).to eq(2)
        expect(local_variable_read_node8[:fields].fetch(:variable)).to eql(x_definition2.fetch(:id))
        expect(local_variable_read_node8[:fields].fetch(:type)).to eq(:Int32?)
        expect(populated_blocks(local_variable_read_node8)).to be_empty

        expect(call_call2[:kind]).to eq(:call)
        expect(call_call2[:line]).to eql(17)
        expect(call_call2[:fields].compact.size).to eq(6)
        expect(call_call2[:fields].fetch(:name)).to eq(:call)
        expect(call_call2[:fields].fetch(:safe_navigation)).to be(false)
        expect(call_call2[:fields].fetch(:forwarding)).to be(false)
        expect(call_call2[:fields].fetch(:attribute_write)).to be(false)
        expect(call_call2[:fields].fetch(:callee)).to eql(call_method2.fetch(:id))
        expect(call_call2[:fields].fetch(:type)).to eq(:Int32?)
        expect(populated_blocks(call_call2).keys).to contain_exactly(:receiver, :arguments)
        expect(call_call2[:blocks][:receiver][:reachable]).to be_nil
        expect(children(call_call2, :receiver).size).to eq(1)

        expect(local_variable_read_node9[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node9[:line]).to eql(17)
        expect(local_variable_read_node9[:fields].compact.size).to eq(2)
        expect(local_variable_read_node9[:fields].fetch(:variable)).to eql(g_definition.fetch(:id))
        expect(local_variable_read_node9[:fields].fetch(:type)).to eq(:"Proc[(Int32?) -> Int32?]")
        expect(populated_blocks(local_variable_read_node9)).to be_empty
        expect(call_call2[:blocks][:arguments][:reachable]).to be_nil
        expect(children(call_call2, :arguments).size).to eq(1)

        expect(argument_node6[:kind]).to eq(:argument)
        expect(argument_node6[:line]).to eql(17)
        expect(argument_node6[:fields].compact.size).to eq(1)
        expect(argument_node6[:fields].fetch(:parameter)).to eql(return_value7.fetch(:id))
        expect(populated_blocks(argument_node6).keys).to contain_exactly(:value)
        expect(argument_node6[:blocks][:value][:reachable]).to be_nil
        expect(children(argument_node6, :value).size).to eq(1)

        expect(integer_node2[:kind]).to eq(:integer)
        expect(integer_node2[:line]).to eql(17)
        expect(integer_node2[:fields].compact.size).to eq(1)
        expect(integer_node2[:fields].fetch(:value)).to eql(1)
        expect(populated_blocks(integer_node2)).to be_empty

        expect(write_h[:kind]).to eq(:write)
        expect(write_h[:line]).to eql(18)
        expect(write_h[:fields].compact).to be_empty
        expect(populated_blocks(write_h).keys).to contain_exactly(:target, :value)
        expect(write_h[:blocks][:target][:reachable]).to be_nil
        expect(children(write_h, :target).size).to eq(1)

        expect(local_variable_target_node4[:kind]).to eq(:local_variable_target)
        expect(local_variable_target_node4[:line]).to eql(18)
        expect(local_variable_target_node4[:fields].compact.size).to eq(1)
        expect(local_variable_target_node4[:fields].fetch(:variable)).to eql(h_definition.fetch(:id))
        expect(populated_blocks(local_variable_target_node4)).to be_empty
        expect(children(write_h, :value).size).to eq(1)

        expect(call_call3[:kind]).to eq(:call)
        expect(call_call3[:line]).to eql(18)
        expect(call_call3[:fields].compact.size).to eq(6)
        expect(call_call3[:fields].fetch(:name)).to eq(:call)
        expect(call_call3[:fields].fetch(:safe_navigation)).to be(false)
        expect(call_call3[:fields].fetch(:forwarding)).to be(false)
        expect(call_call3[:fields].fetch(:attribute_write)).to be(false)
        expect(call_call3[:fields].fetch(:callee)).to eql(call_method3.fetch(:id))
        expect(call_call3[:fields].fetch(:type)).to eq(:Int32?)
        expect(populated_blocks(call_call3).keys).to contain_exactly(:receiver, :arguments)
        expect(call_call3[:blocks][:receiver][:reachable]).to be_nil
        expect(children(call_call3, :receiver).size).to eq(1)

        expect(local_variable_read_node10[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node10[:line]).to eql(18)
        expect(local_variable_read_node10[:fields].compact.size).to eq(2)
        expect(local_variable_read_node10[:fields].fetch(:variable)).to eql(g_definition.fetch(:id))
        expect(local_variable_read_node10[:fields].fetch(:type)).to eq(:"Proc[(Int32?) -> Int32?]")
        expect(populated_blocks(local_variable_read_node10)).to be_empty
        expect(call_call3[:blocks][:arguments][:reachable]).to be_nil
        expect(children(call_call3, :arguments).size).to eq(1)

        expect(argument_node7[:kind]).to eq(:argument)
        expect(argument_node7[:line]).to eql(18)
        expect(argument_node7[:fields].compact.size).to eq(1)
        expect(argument_node7[:fields].fetch(:parameter)).to eql(return_value9.fetch(:id))
        expect(populated_blocks(argument_node7).keys).to contain_exactly(:value)
        expect(argument_node7[:blocks][:value][:reachable]).to be_nil
        expect(children(argument_node7, :value).size).to eq(1)

        expect(nil_node[:kind]).to eq(:nil)
        expect(nil_node[:line]).to eql(18)
        expect(nil_node[:fields].compact).to be_empty
        expect(populated_blocks(nil_node)).to be_empty
      end
    end

    context "with a method that calls the Procs it receives" do
      let(:source) { <<~RUBY }
        #{prelude}class Integer
          Primitive.native_def :+, function: :add_int, returns: Int, parameters: { other: Int }
          Primitive.native_def :*, function: :mul_float, returns: Float, parameters: { other: Float }
        end
        class Object
          def keep(&block) = block
        end
        class Proc
          def call(...) = Primitive.proc_call(...)
        end
        def run(f) = f.call(3)
        r1 = run(keep { |x| x + 1 })
        r2 = run(keep { |x| x * 1.5 })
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
      let(:object_class) { statements.fetch(3) }
      let(:object_class_scope) { children(object_class, :body).fetch(0) }
      let(:keep_method) { children(object_class_scope, :body).fetch(0) }
      let(:keep_method_scope) { children(keep_method, :body).fetch(0) }
      let(:return_value3) { children(keep_method_scope, :variables).fetch(2) }
      let(:block_definition) { children(keep_method_scope, :variables).fetch(1) }
      let(:keep_method2) { children(object_class_scope, :body).fetch(1) }
      let(:keep_method2_scope) { children(keep_method2, :body).fetch(0) }
      let(:return_value4) { children(keep_method2_scope, :variables).fetch(2) }
      let(:block_definition2) { children(keep_method2_scope, :variables).fetch(1) }
      let(:proc_class) { statements.fetch(4) }
      let(:proc_class_scope) { children(proc_class, :body).fetch(0) }
      let(:call_method) { children(proc_class_scope, :body).fetch(0) }
      let(:call_method_scope) { children(call_method, :body).fetch(0) }
      let(:return_value5) { children(call_method_scope, :variables).fetch(1) }
      let(:return_value6) { children(call_method_scope, :variables).fetch(3) }
      let(:write_r1) { statements.fetch(7) }
      let(:run_call) { children(write_r1, :value).fetch(0) }
      let(:argument_node) { children(run_call, :arguments).fetch(0) }
      let(:keep_call) { children(argument_node, :value).fetch(0) }
      let(:block_node) { children(keep_call, :block).fetch(0) }
      let(:call_method2) { children(proc_class_scope, :body).fetch(1) }
      let(:call_method2_scope) { children(call_method2, :body).fetch(0) }
      let(:return_value7) { children(call_method2_scope, :variables).fetch(1) }
      let(:return_value8) { children(call_method2_scope, :variables).fetch(3) }
      let(:write_r2) { statements.fetch(8) }
      let(:run_call2) { children(write_r2, :value).fetch(0) }
      let(:argument_node2) { children(run_call2, :arguments).fetch(0) }
      let(:keep_call2) { children(argument_node2, :value).fetch(0) }
      let(:block_node2) { children(keep_call2, :block).fetch(0) }
      let(:run_method) { statements.fetch(5) }
      let(:run_method_scope) { children(run_method, :body).fetch(0) }
      let(:return_value9) { children(run_method_scope, :variables).fetch(2) }
      let(:f_definition) { children(run_method_scope, :variables).fetch(1) }
      let(:run_method2) { statements.fetch(6) }
      let(:run_method2_scope) { children(run_method2, :body).fetch(0) }
      let(:return_value10) { children(run_method2_scope, :variables).fetch(2) }
      let(:f_definition2) { children(run_method2_scope, :variables).fetch(1) }
      let(:r1_definition) { variable_definitions.fetch(1) }
      let(:block_scope) { children(block_node, :body).fetch(0) }
      let(:return_value11) { children(block_scope, :variables).fetch(1) }
      let(:x_definition) { children(block_scope, :variables).fetch(0) }
      let(:r2_definition) { variable_definitions.fetch(2) }
      let(:block_node2_scope) { children(block_node2, :body).fetch(0) }
      let(:return_value12) { children(block_node2_scope, :variables).fetch(1) }
      let(:x_definition2) { children(block_node2_scope, :variables).fetch(0) }
      let(:call_call) { children(run_method_scope, :body).fetch(0) }
      let(:call_call2) { children(run_method2_scope, :body).fetch(0) }
      let(:operator_call) { children(block_scope, :body).fetch(0) }
      let(:operator_call2) { children(block_node2_scope, :body).fetch(0) }
      let(:constant_read_node) { children(integer_class, :constant_path).fetch(0) }
      let(:variable_definition_node) { children(integer_class_scope, :variables).fetch(0) }
      let(:parameter_node) { children(operator_method, :positional_parameters).fetch(0) }
      let(:variable_definition_node2) { children(operator_method_scope, :variables).fetch(0) }
      let(:parameter_node2) { children(operator_method2, :positional_parameters).fetch(0) }
      let(:variable_definition_node3) { children(operator_method2_scope, :variables).fetch(0) }
      let(:constant_read_node2) { children(object_class, :constant_path).fetch(0) }
      let(:variable_definition_node4) { children(object_class_scope, :variables).fetch(0) }
      let(:parameter_node3) { children(keep_method, :block_parameter).fetch(0) }
      let(:variable_definition_node5) { children(keep_method_scope, :variables).fetch(0) }
      let(:local_variable_read_node) { children(keep_method_scope, :body).fetch(0) }
      let(:parameter_node4) { children(keep_method2, :block_parameter).fetch(0) }
      let(:variable_definition_node6) { children(keep_method2_scope, :variables).fetch(0) }
      let(:local_variable_read_node2) { children(keep_method2_scope, :body).fetch(0) }
      let(:constant_read_node3) { children(proc_class, :constant_path).fetch(0) }
      let(:variable_definition_node7) { children(proc_class_scope, :variables).fetch(0) }
      let(:parameter_node5) { children(call_method, :positional_parameters).fetch(0) }
      let(:variable_definition_node8) { children(call_method_scope, :variables).fetch(0) }
      let(:proc_call_node) { children(call_method_scope, :body).fetch(0) }
      let(:call_block_parameter) { children(call_method, :block_parameter).fetch(0) }
      let(:call_block_definition) { children(call_method_scope, :variables).fetch(2) }
      let(:call_block_argument) { children(proc_call_node, :block).fetch(0) }
      let(:call_block_read) { children(call_block_argument, :expression).fetch(0) }
      let(:argument_node3) { children(proc_call_node, :arguments).fetch(0) }
      let(:local_variable_read_node3) { children(argument_node3, :value).fetch(0) }
      let(:parameter_node6) { children(call_method2, :positional_parameters).fetch(0) }
      let(:variable_definition_node9) { children(call_method2_scope, :variables).fetch(0) }
      let(:proc_call_node2) { children(call_method2_scope, :body).fetch(0) }
      let(:call_method2_block_parameter) { children(call_method2, :block_parameter).fetch(0) }
      let(:call_method2_block_definition) { children(call_method2_scope, :variables).fetch(2) }
      let(:call_method2_block_argument) { children(proc_call_node2, :block).fetch(0) }
      let(:call_method2_block_read) { children(call_method2_block_argument, :expression).fetch(0) }
      let(:argument_node4) { children(proc_call_node2, :arguments).fetch(0) }
      let(:local_variable_read_node4) { children(argument_node4, :value).fetch(0) }
      let(:parameter_node7) { children(run_method, :positional_parameters).fetch(0) }
      let(:variable_definition_node10) { children(run_method_scope, :variables).fetch(0) }
      let(:local_variable_read_node5) { children(call_call, :receiver).fetch(0) }
      let(:argument_node5) { children(call_call, :arguments).fetch(0) }
      let(:integer_node) { children(argument_node5, :value).fetch(0) }
      let(:parameter_node8) { children(run_method2, :positional_parameters).fetch(0) }
      let(:variable_definition_node11) { children(run_method2_scope, :variables).fetch(0) }
      let(:local_variable_read_node6) { children(call_call2, :receiver).fetch(0) }
      let(:argument_node6) { children(call_call2, :arguments).fetch(0) }
      let(:integer_node2) { children(argument_node6, :value).fetch(0) }
      let(:local_variable_target_node) { children(write_r1, :target).fetch(0) }
      let(:parameter_node9) { children(block_node, :positional_parameters).fetch(0) }
      let(:local_variable_read_node7) { children(operator_call, :receiver).fetch(0) }
      let(:argument_node7) { children(operator_call, :arguments).fetch(0) }
      let(:integer_node3) { children(argument_node7, :value).fetch(0) }
      let(:local_variable_target_node2) { children(write_r2, :target).fetch(0) }
      let(:parameter_node10) { children(block_node2, :positional_parameters).fetch(0) }
      let(:local_variable_read_node8) { children(operator_call2, :receiver).fetch(0) }
      let(:argument_node8) { children(operator_call2, :arguments).fetch(0) }
      let(:float_node) { children(argument_node8, :value).fetch(0) }

      it do # rubocop:disable Metrics/BlockLength
        expect(variable_definitions.size).to eq(3)

        expect(self_definition[:kind]).to eq(:variable_definition)
        expect(self_definition[:line]).to be_nil
        expect(self_definition[:fields].compact.size).to eq(2)
        expect(self_definition[:fields].fetch(:name)).to eq(:self)
        expect(self_definition[:fields].fetch(:type)).to eq(:Object)
        expect(populated_blocks(self_definition)).to be_empty

        expect(r1_definition[:kind]).to eq(:variable_definition)
        expect(r1_definition[:line]).to be_nil
        expect(r1_definition[:fields].compact.size).to eq(2)
        expect(r1_definition[:fields].fetch(:name)).to eq(:r1)
        expect(r1_definition[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(r1_definition)).to be_empty

        expect(r2_definition[:kind]).to eq(:variable_definition)
        expect(r2_definition[:line]).to be_nil
        expect(r2_definition[:fields].compact.size).to eq(2)
        expect(r2_definition[:fields].fetch(:name)).to eq(:r2)
        expect(r2_definition[:fields].fetch(:type)).to eq(:Float)
        expect(populated_blocks(r2_definition)).to be_empty
        expect(statements.drop(2).size).to eq(7)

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

        expect(operator_method2[:kind]).to eq(:method_definition)
        expect(operator_method2[:line]).to eql(7)
        expect(operator_method2[:fields].compact.size).to eq(5)
        expect(operator_method2[:fields].fetch(:name)).to eq(:*)
        expect(operator_method2[:fields].fetch(:kind)).to eq(:native_def)
        expect(operator_method2[:fields].fetch(:function)).to eq(:mul_float)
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
        expect(other_definition2[:fields].fetch(:type)).to eq(:Float)
        expect(populated_blocks(other_definition2)).to be_empty

        expect(return_value2[:kind]).to eq(:variable_definition)
        expect(return_value2[:line]).to be_nil
        expect(return_value2[:fields].compact.size).to eq(1)
        expect(return_value2[:fields].fetch(:type)).to eq(:Float)
        expect(populated_blocks(return_value2)).to be_empty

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

        expect(variable_definition_node4[:kind]).to eq(:variable_definition)
        expect(variable_definition_node4[:line]).to be_nil
        expect(variable_definition_node4[:fields].compact.size).to eq(2)
        expect(variable_definition_node4[:fields].fetch(:name)).to eq(:self)
        expect(variable_definition_node4[:fields].fetch(:type)).to eq(:"#<Class:Object>")
        expect(populated_blocks(variable_definition_node4)).to be_empty
        expect(children(object_class_scope, :body).size).to eq(2)

        expect(keep_method[:kind]).to eq(:method_definition)
        expect(keep_method[:line]).to eql(10)
        expect(keep_method[:fields].compact.size).to eq(4)
        expect(keep_method[:fields].fetch(:name)).to eq(:keep)
        expect(keep_method[:fields].fetch(:kind)).to eq(:def)
        expect(keep_method[:fields].fetch(:forwarding)).to be(false)
        expect(keep_method[:fields].fetch(:return_variable)).to eql(return_value3.fetch(:id))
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

        expect(variable_definition_node5[:kind]).to eq(:variable_definition)
        expect(variable_definition_node5[:line]).to be_nil
        expect(variable_definition_node5[:fields].compact.size).to eq(2)
        expect(variable_definition_node5[:fields].fetch(:name)).to eq(:self)
        expect(variable_definition_node5[:fields].fetch(:type)).to eq(:Object)
        expect(populated_blocks(variable_definition_node5)).to be_empty

        expect(block_definition[:kind]).to eq(:variable_definition)
        expect(block_definition[:line]).to be_nil
        expect(block_definition[:fields].compact.size).to eq(2)
        expect(block_definition[:fields].fetch(:name)).to eq(:block)
        expect(block_definition[:fields].fetch(:type)).to eq(:"Proc[(Int32) -> Int32]")
        expect(populated_blocks(block_definition)).to be_empty

        expect(return_value3[:kind]).to eq(:variable_definition)
        expect(return_value3[:line]).to be_nil
        expect(return_value3[:fields].compact.size).to eq(1)
        expect(return_value3[:fields].fetch(:type)).to eq(:"Proc[(Int32) -> Int32]")
        expect(populated_blocks(return_value3)).to be_empty
        expect(keep_method_scope[:blocks][:body][:reachable]).to be_nil
        expect(children(keep_method_scope, :body).size).to eq(1)

        expect(local_variable_read_node[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node[:line]).to eql(10)
        expect(local_variable_read_node[:fields].compact.size).to eq(2)
        expect(local_variable_read_node[:fields].fetch(:variable)).to eql(block_definition.fetch(:id))
        expect(local_variable_read_node[:fields].fetch(:type)).to eq(:"Proc[(Int32) -> Int32]")
        expect(populated_blocks(local_variable_read_node)).to be_empty

        expect(keep_method2[:kind]).to eq(:method_definition)
        expect(keep_method2[:line]).to eql(10)
        expect(keep_method2[:fields].compact.size).to eq(4)
        expect(keep_method2[:fields].fetch(:name)).to eq(:keep)
        expect(keep_method2[:fields].fetch(:kind)).to eq(:def)
        expect(keep_method2[:fields].fetch(:forwarding)).to be(false)
        expect(keep_method2[:fields].fetch(:return_variable)).to eql(return_value4.fetch(:id))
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

        expect(variable_definition_node6[:kind]).to eq(:variable_definition)
        expect(variable_definition_node6[:line]).to be_nil
        expect(variable_definition_node6[:fields].compact.size).to eq(2)
        expect(variable_definition_node6[:fields].fetch(:name)).to eq(:self)
        expect(variable_definition_node6[:fields].fetch(:type)).to eq(:Object)
        expect(populated_blocks(variable_definition_node6)).to be_empty

        expect(block_definition2[:kind]).to eq(:variable_definition)
        expect(block_definition2[:line]).to be_nil
        expect(block_definition2[:fields].compact.size).to eq(2)
        expect(block_definition2[:fields].fetch(:name)).to eq(:block)
        expect(block_definition2[:fields].fetch(:type)).to eq(:"Proc[(Int32) -> Float]")
        expect(populated_blocks(block_definition2)).to be_empty

        expect(return_value4[:kind]).to eq(:variable_definition)
        expect(return_value4[:line]).to be_nil
        expect(return_value4[:fields].compact.size).to eq(1)
        expect(return_value4[:fields].fetch(:type)).to eq(:"Proc[(Int32) -> Float]")
        expect(populated_blocks(return_value4)).to be_empty
        expect(keep_method2_scope[:blocks][:body][:reachable]).to be_nil
        expect(children(keep_method2_scope, :body).size).to eq(1)

        expect(local_variable_read_node2[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node2[:line]).to eql(10)
        expect(local_variable_read_node2[:fields].compact.size).to eq(2)
        expect(local_variable_read_node2[:fields].fetch(:variable)).to eql(block_definition2.fetch(:id))
        expect(local_variable_read_node2[:fields].fetch(:type)).to eq(:"Proc[(Int32) -> Float]")
        expect(populated_blocks(local_variable_read_node2)).to be_empty

        expect(proc_class[:kind]).to eq(:class)
        expect(proc_class[:line]).to eql(12)
        expect(proc_class[:fields].compact.size).to eq(1)
        expect(proc_class[:fields].fetch(:ancestors)).to eq(%i[Proc Object BasicObject])
        expect(populated_blocks(proc_class).keys).to contain_exactly(:constant_path, :body)
        expect(proc_class[:blocks][:constant_path][:reachable]).to be_nil
        expect(children(proc_class, :constant_path).size).to eq(1)

        expect(constant_read_node3[:kind]).to eq(:constant_read)
        expect(constant_read_node3[:line]).to eql(12)
        expect(constant_read_node3[:fields].compact.size).to eq(2)
        expect(constant_read_node3[:fields].fetch(:name)).to eq(:Proc)
        expect(constant_read_node3[:fields].fetch(:qualified)).to be(false)
        expect(populated_blocks(constant_read_node3)).to be_empty
        expect(children(proc_class, :body).size).to eq(1)

        expect(proc_class_scope[:kind]).to eq(:scope)
        expect(proc_class_scope[:line]).to eql(12)
        expect(proc_class_scope[:fields].compact).to be_empty
        expect(populated_blocks(proc_class_scope).keys).to contain_exactly(:variables, :body)
        expect(proc_class_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(proc_class_scope, :variables).size).to eq(1)

        expect(variable_definition_node7[:kind]).to eq(:variable_definition)
        expect(variable_definition_node7[:line]).to be_nil
        expect(variable_definition_node7[:fields].compact.size).to eq(2)
        expect(variable_definition_node7[:fields].fetch(:name)).to eq(:self)
        expect(variable_definition_node7[:fields].fetch(:type)).to eq(:"#<Class:Proc>")
        expect(populated_blocks(variable_definition_node7)).to be_empty
        expect(children(proc_class_scope, :body).size).to eq(2)

        expect(call_method[:kind]).to eq(:method_definition)
        expect(call_method[:line]).to eql(13)
        expect(call_method[:fields].compact.size).to eq(4)
        expect(call_method[:fields].fetch(:name)).to eq(:call)
        expect(call_method[:fields].fetch(:kind)).to eq(:def)
        expect(call_method[:fields].fetch(:forwarding)).to be(true)
        expect(call_method[:fields].fetch(:return_variable)).to eql(return_value5.fetch(:id))
        expect(populated_blocks(call_method).keys).to contain_exactly(:positional_parameters, :block_parameter, :body)
        expect(call_method[:blocks][:positional_parameters][:reachable]).to be_nil
        expect(children(call_method, :positional_parameters).size).to eq(1)

        expect(parameter_node5[:kind]).to eq(:parameter)
        expect(parameter_node5[:line]).to be_nil
        expect(parameter_node5[:fields].compact.size).to eq(1)
        expect(parameter_node5[:fields].fetch(:variable)).to eql(return_value6.fetch(:id))
        expect(populated_blocks(parameter_node5)).to be_empty
        expect(call_method[:blocks][:block_parameter][:reachable]).to be_nil
        expect(children(call_method, :block_parameter).size).to eq(1)

        expect(call_block_parameter[:kind]).to eq(:parameter)
        expect(call_block_parameter[:line]).to be_nil
        expect(call_block_parameter[:fields].compact.size).to eq(1)
        expect(call_block_parameter[:fields].fetch(:variable)).to eql(call_block_definition.fetch(:id))
        expect(populated_blocks(call_block_parameter)).to be_empty
        expect(children(call_method, :body).size).to eq(1)

        expect(call_method_scope[:kind]).to eq(:scope)
        expect(call_method_scope[:line]).to eql(13)
        expect(call_method_scope[:fields].compact).to be_empty
        expect(populated_blocks(call_method_scope).keys).to contain_exactly(:variables, :body)
        expect(call_method_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(call_method_scope, :variables).size).to eq(4)

        expect(variable_definition_node8[:kind]).to eq(:variable_definition)
        expect(variable_definition_node8[:line]).to be_nil
        expect(variable_definition_node8[:fields].compact.size).to eq(2)
        expect(variable_definition_node8[:fields].fetch(:name)).to eq(:self)
        expect(variable_definition_node8[:fields].fetch(:type)).to eq(:"Proc[(Int32) -> Int32]")
        expect(populated_blocks(variable_definition_node8)).to be_empty

        expect(return_value5[:kind]).to eq(:variable_definition)
        expect(return_value5[:line]).to be_nil
        expect(return_value5[:fields].compact.size).to eq(1)
        expect(return_value5[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(return_value5)).to be_empty

        expect(call_block_definition[:kind]).to eq(:variable_definition)
        expect(call_block_definition[:line]).to be_nil
        expect(call_block_definition[:fields].compact.size).to eq(1)
        expect(call_block_definition[:fields].fetch(:type)).to eq(:nil)
        expect(populated_blocks(call_block_definition)).to be_empty

        expect(return_value6[:kind]).to eq(:variable_definition)
        expect(return_value6[:line]).to be_nil
        expect(return_value6[:fields].compact.size).to eq(1)
        expect(return_value6[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(return_value6)).to be_empty
        expect(call_method_scope[:blocks][:body][:reachable]).to be_nil
        expect(children(call_method_scope, :body).size).to eq(1)

        expect(proc_call_node[:kind]).to eq(:proc_call)
        expect(proc_call_node[:line]).to eql(13)
        expect(proc_call_node[:fields].compact.size).to eq(3)
        expect(proc_call_node[:fields].fetch(:forwarding)).to be(true)
        expect(proc_call_node[:fields][:callees]).to match([eql(block_node.fetch(:id))])
        expect(proc_call_node[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(proc_call_node).keys).to contain_exactly(:arguments, :block)
        expect(proc_call_node[:blocks][:arguments][:reachable]).to be_nil
        expect(children(proc_call_node, :arguments).size).to eq(1)

        expect(argument_node3[:kind]).to eq(:argument)
        expect(argument_node3[:line]).to eql(13)
        expect(argument_node3[:fields].compact).to be_empty
        expect(populated_blocks(argument_node3).keys).to contain_exactly(:value)
        expect(argument_node3[:blocks][:value][:reachable]).to be_nil
        expect(children(argument_node3, :value).size).to eq(1)

        expect(local_variable_read_node3[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node3[:line]).to eql(13)
        expect(local_variable_read_node3[:fields].compact.size).to eq(2)
        expect(local_variable_read_node3[:fields].fetch(:variable)).to eql(return_value6.fetch(:id))
        expect(local_variable_read_node3[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(local_variable_read_node3)).to be_empty
        expect(proc_call_node[:blocks][:block][:reachable]).to be_nil
        expect(children(proc_call_node, :block).size).to eq(1)

        expect(call_block_argument[:kind]).to eq(:block_argument)
        expect(call_block_argument[:line]).to eql(13)
        expect(call_block_argument[:fields].compact).to be_empty
        expect(populated_blocks(call_block_argument).keys).to contain_exactly(:expression)
        expect(call_block_argument[:blocks][:expression][:reachable]).to be_nil
        expect(children(call_block_argument, :expression).size).to eq(1)

        expect(call_block_read[:kind]).to eq(:local_variable_read)
        expect(call_block_read[:line]).to eql(13)
        expect(call_block_read[:fields].compact.size).to eq(2)
        expect(call_block_read[:fields].fetch(:type)).to eq(:nil)
        expect(call_block_read[:fields].fetch(:variable)).to eql(call_block_definition.fetch(:id))
        expect(populated_blocks(call_block_read)).to be_empty

        expect(call_method2[:kind]).to eq(:method_definition)
        expect(call_method2[:line]).to eql(13)
        expect(call_method2[:fields].compact.size).to eq(4)
        expect(call_method2[:fields].fetch(:name)).to eq(:call)
        expect(call_method2[:fields].fetch(:kind)).to eq(:def)
        expect(call_method2[:fields].fetch(:forwarding)).to be(true)
        expect(call_method2[:fields].fetch(:return_variable)).to eql(return_value7.fetch(:id))
        expect(populated_blocks(call_method2).keys).to contain_exactly(:positional_parameters, :block_parameter, :body)
        expect(call_method2[:blocks][:positional_parameters][:reachable]).to be_nil
        expect(children(call_method2, :positional_parameters).size).to eq(1)

        expect(parameter_node6[:kind]).to eq(:parameter)
        expect(parameter_node6[:line]).to be_nil
        expect(parameter_node6[:fields].compact.size).to eq(1)
        expect(parameter_node6[:fields].fetch(:variable)).to eql(return_value8.fetch(:id))
        expect(populated_blocks(parameter_node6)).to be_empty
        expect(call_method2[:blocks][:block_parameter][:reachable]).to be_nil
        expect(children(call_method2, :block_parameter).size).to eq(1)

        expect(call_method2_block_parameter[:kind]).to eq(:parameter)
        expect(call_method2_block_parameter[:line]).to be_nil
        expect(call_method2_block_parameter[:fields].compact.size).to eq(1)
        expect(call_method2_block_parameter[:fields].fetch(:variable)).to eql(call_method2_block_definition.fetch(:id))
        expect(populated_blocks(call_method2_block_parameter)).to be_empty
        expect(children(call_method2, :body).size).to eq(1)

        expect(call_method2_scope[:kind]).to eq(:scope)
        expect(call_method2_scope[:line]).to eql(13)
        expect(call_method2_scope[:fields].compact).to be_empty
        expect(populated_blocks(call_method2_scope).keys).to contain_exactly(:variables, :body)
        expect(call_method2_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(call_method2_scope, :variables).size).to eq(4)

        expect(variable_definition_node9[:kind]).to eq(:variable_definition)
        expect(variable_definition_node9[:line]).to be_nil
        expect(variable_definition_node9[:fields].compact.size).to eq(2)
        expect(variable_definition_node9[:fields].fetch(:name)).to eq(:self)
        expect(variable_definition_node9[:fields].fetch(:type)).to eq(:"Proc[(Int32) -> Float]")
        expect(populated_blocks(variable_definition_node9)).to be_empty

        expect(return_value7[:kind]).to eq(:variable_definition)
        expect(return_value7[:line]).to be_nil
        expect(return_value7[:fields].compact.size).to eq(1)
        expect(return_value7[:fields].fetch(:type)).to eq(:Float)
        expect(populated_blocks(return_value7)).to be_empty

        expect(call_method2_block_definition[:kind]).to eq(:variable_definition)
        expect(call_method2_block_definition[:line]).to be_nil
        expect(call_method2_block_definition[:fields].compact.size).to eq(1)
        expect(call_method2_block_definition[:fields].fetch(:type)).to eq(:nil)
        expect(populated_blocks(call_method2_block_definition)).to be_empty

        expect(return_value8[:kind]).to eq(:variable_definition)
        expect(return_value8[:line]).to be_nil
        expect(return_value8[:fields].compact.size).to eq(1)
        expect(return_value8[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(return_value8)).to be_empty
        expect(call_method2_scope[:blocks][:body][:reachable]).to be_nil
        expect(children(call_method2_scope, :body).size).to eq(1)

        expect(proc_call_node2[:kind]).to eq(:proc_call)
        expect(proc_call_node2[:line]).to eql(13)
        expect(proc_call_node2[:fields].compact.size).to eq(3)
        expect(proc_call_node2[:fields].fetch(:forwarding)).to be(true)
        expect(proc_call_node2[:fields].fetch(:callees)).to match([eql(block_node2.fetch(:id))])
        expect(proc_call_node2[:fields].fetch(:type)).to eq(:Float)
        expect(populated_blocks(proc_call_node2).keys).to contain_exactly(:arguments, :block)
        expect(proc_call_node2[:blocks][:arguments][:reachable]).to be_nil
        expect(children(proc_call_node2, :arguments).size).to eq(1)

        expect(argument_node4[:kind]).to eq(:argument)
        expect(argument_node4[:line]).to eql(13)
        expect(argument_node4[:fields].compact).to be_empty
        expect(populated_blocks(argument_node4).keys).to contain_exactly(:value)
        expect(argument_node4[:blocks][:value][:reachable]).to be_nil
        expect(children(argument_node4, :value).size).to eq(1)

        expect(local_variable_read_node4[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node4[:line]).to eql(13)
        expect(local_variable_read_node4[:fields].compact.size).to eq(2)
        expect(local_variable_read_node4[:fields].fetch(:variable)).to eql(return_value8.fetch(:id))
        expect(local_variable_read_node4[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(local_variable_read_node4)).to be_empty
        expect(proc_call_node2[:blocks][:block][:reachable]).to be_nil
        expect(children(proc_call_node2, :block).size).to eq(1)

        expect(call_method2_block_argument[:kind]).to eq(:block_argument)
        expect(call_method2_block_argument[:line]).to eql(13)
        expect(call_method2_block_argument[:fields].compact).to be_empty
        expect(populated_blocks(call_method2_block_argument).keys).to contain_exactly(:expression)
        expect(call_method2_block_argument[:blocks][:expression][:reachable]).to be_nil
        expect(children(call_method2_block_argument, :expression).size).to eq(1)

        expect(call_method2_block_read[:kind]).to eq(:local_variable_read)
        expect(call_method2_block_read[:line]).to eql(13)
        expect(call_method2_block_read[:fields].compact.size).to eq(2)
        expect(call_method2_block_read[:fields].fetch(:type)).to eq(:nil)
        expect(call_method2_block_read[:fields].fetch(:variable)).to eql(call_method2_block_definition.fetch(:id))
        expect(populated_blocks(call_method2_block_read)).to be_empty

        expect(run_method[:kind]).to eq(:method_definition)
        expect(run_method[:line]).to eql(15)
        expect(run_method[:fields].compact.size).to eq(4)
        expect(run_method[:fields].fetch(:name)).to eq(:run)
        expect(run_method[:fields].fetch(:kind)).to eq(:def)
        expect(run_method[:fields].fetch(:forwarding)).to be(false)
        expect(run_method[:fields].fetch(:return_variable)).to eql(return_value9.fetch(:id))
        expect(populated_blocks(run_method).keys).to contain_exactly(:positional_parameters, :body)
        expect(run_method[:blocks][:positional_parameters][:reachable]).to be_nil
        expect(children(run_method, :positional_parameters).size).to eq(1)

        expect(parameter_node7[:kind]).to eq(:parameter)
        expect(parameter_node7[:line]).to eql(15)
        expect(parameter_node7[:fields].compact.size).to eq(1)
        expect(parameter_node7[:fields].fetch(:variable)).to eql(f_definition.fetch(:id))
        expect(populated_blocks(parameter_node7)).to be_empty
        expect(children(run_method, :body).size).to eq(1)

        expect(run_method_scope[:kind]).to eq(:scope)
        expect(run_method_scope[:line]).to eql(15)
        expect(run_method_scope[:fields].compact).to be_empty
        expect(populated_blocks(run_method_scope).keys).to contain_exactly(:variables, :body)
        expect(run_method_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(run_method_scope, :variables).size).to eq(3)

        expect(variable_definition_node10[:kind]).to eq(:variable_definition)
        expect(variable_definition_node10[:line]).to be_nil
        expect(variable_definition_node10[:fields].compact.size).to eq(2)
        expect(variable_definition_node10[:fields].fetch(:name)).to eq(:self)
        expect(variable_definition_node10[:fields].fetch(:type)).to eq(:Object)
        expect(populated_blocks(variable_definition_node10)).to be_empty

        expect(f_definition[:kind]).to eq(:variable_definition)
        expect(f_definition[:line]).to be_nil
        expect(f_definition[:fields].compact.size).to eq(2)
        expect(f_definition[:fields].fetch(:name)).to eq(:f)
        expect(f_definition[:fields].fetch(:type)).to eq(:"Proc[(Int32) -> Int32]")
        expect(populated_blocks(f_definition)).to be_empty

        expect(return_value9[:kind]).to eq(:variable_definition)
        expect(return_value9[:line]).to be_nil
        expect(return_value9[:fields].compact.size).to eq(1)
        expect(return_value9[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(return_value9)).to be_empty
        expect(children(run_method_scope, :body).size).to eq(1)

        expect(call_call[:kind]).to eq(:call)
        expect(call_call[:line]).to eql(15)
        expect(call_call[:fields].compact.size).to eq(6)
        expect(call_call[:fields].fetch(:name)).to eq(:call)
        expect(call_call[:fields].fetch(:safe_navigation)).to be(false)
        expect(call_call[:fields].fetch(:forwarding)).to be(false)
        expect(call_call[:fields].fetch(:attribute_write)).to be(false)
        expect(call_call[:fields].fetch(:callee)).to eql(call_method.fetch(:id))
        expect(call_call[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(call_call).keys).to contain_exactly(:receiver, :arguments)
        expect(call_call[:blocks][:receiver][:reachable]).to be_nil
        expect(children(call_call, :receiver).size).to eq(1)

        expect(local_variable_read_node5[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node5[:line]).to eql(15)
        expect(local_variable_read_node5[:fields].compact.size).to eq(2)
        expect(local_variable_read_node5[:fields].fetch(:variable)).to eql(f_definition.fetch(:id))
        expect(local_variable_read_node5[:fields].fetch(:type)).to eq(:"Proc[(Int32) -> Int32]")
        expect(populated_blocks(local_variable_read_node5)).to be_empty
        expect(call_call[:blocks][:arguments][:reachable]).to be_nil
        expect(children(call_call, :arguments).size).to eq(1)

        expect(argument_node5[:kind]).to eq(:argument)
        expect(argument_node5[:line]).to eql(15)
        expect(argument_node5[:fields].compact.size).to eq(1)
        expect(argument_node5[:fields].fetch(:parameter)).to eql(return_value6.fetch(:id))
        expect(populated_blocks(argument_node5).keys).to contain_exactly(:value)
        expect(argument_node5[:blocks][:value][:reachable]).to be_nil
        expect(children(argument_node5, :value).size).to eq(1)

        expect(integer_node[:kind]).to eq(:integer)
        expect(integer_node[:line]).to eql(15)
        expect(integer_node[:fields].compact.size).to eq(1)
        expect(integer_node[:fields].fetch(:value)).to eql(3)
        expect(populated_blocks(integer_node)).to be_empty

        expect(run_method2[:kind]).to eq(:method_definition)
        expect(run_method2[:line]).to eql(15)
        expect(run_method2[:fields].compact.size).to eq(4)
        expect(run_method2[:fields].fetch(:name)).to eq(:run)
        expect(run_method2[:fields].fetch(:kind)).to eq(:def)
        expect(run_method2[:fields].fetch(:forwarding)).to be(false)
        expect(run_method2[:fields].fetch(:return_variable)).to eql(return_value10.fetch(:id))
        expect(populated_blocks(run_method2).keys).to contain_exactly(:positional_parameters, :body)
        expect(run_method2[:blocks][:positional_parameters][:reachable]).to be_nil
        expect(children(run_method2, :positional_parameters).size).to eq(1)

        expect(parameter_node8[:kind]).to eq(:parameter)
        expect(parameter_node8[:line]).to eql(15)
        expect(parameter_node8[:fields].compact.size).to eq(1)
        expect(parameter_node8[:fields].fetch(:variable)).to eql(f_definition2.fetch(:id))
        expect(populated_blocks(parameter_node8)).to be_empty
        expect(children(run_method2, :body).size).to eq(1)

        expect(run_method2_scope[:kind]).to eq(:scope)
        expect(run_method2_scope[:line]).to eql(15)
        expect(run_method2_scope[:fields].compact).to be_empty
        expect(populated_blocks(run_method2_scope).keys).to contain_exactly(:variables, :body)
        expect(run_method2_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(run_method2_scope, :variables).size).to eq(3)

        expect(variable_definition_node11[:kind]).to eq(:variable_definition)
        expect(variable_definition_node11[:line]).to be_nil
        expect(variable_definition_node11[:fields].compact.size).to eq(2)
        expect(variable_definition_node11[:fields].fetch(:name)).to eq(:self)
        expect(variable_definition_node11[:fields].fetch(:type)).to eq(:Object)
        expect(populated_blocks(variable_definition_node11)).to be_empty

        expect(f_definition2[:kind]).to eq(:variable_definition)
        expect(f_definition2[:line]).to be_nil
        expect(f_definition2[:fields].compact.size).to eq(2)
        expect(f_definition2[:fields].fetch(:name)).to eq(:f)
        expect(f_definition2[:fields].fetch(:type)).to eq(:"Proc[(Int32) -> Float]")
        expect(populated_blocks(f_definition2)).to be_empty

        expect(return_value10[:kind]).to eq(:variable_definition)
        expect(return_value10[:line]).to be_nil
        expect(return_value10[:fields].compact.size).to eq(1)
        expect(return_value10[:fields].fetch(:type)).to eq(:Float)
        expect(populated_blocks(return_value10)).to be_empty
        expect(children(run_method2_scope, :body).size).to eq(1)

        expect(call_call2[:kind]).to eq(:call)
        expect(call_call2[:line]).to eql(15)
        expect(call_call2[:fields].compact.size).to eq(6)
        expect(call_call2[:fields].fetch(:name)).to eq(:call)
        expect(call_call2[:fields].fetch(:safe_navigation)).to be(false)
        expect(call_call2[:fields].fetch(:forwarding)).to be(false)
        expect(call_call2[:fields].fetch(:attribute_write)).to be(false)
        expect(call_call2[:fields].fetch(:callee)).to eql(call_method2.fetch(:id))
        expect(call_call2[:fields].fetch(:type)).to eq(:Float)
        expect(populated_blocks(call_call2).keys).to contain_exactly(:receiver, :arguments)
        expect(call_call2[:blocks][:receiver][:reachable]).to be_nil
        expect(children(call_call2, :receiver).size).to eq(1)

        expect(local_variable_read_node6[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node6[:line]).to eql(15)
        expect(local_variable_read_node6[:fields].compact.size).to eq(2)
        expect(local_variable_read_node6[:fields].fetch(:variable)).to eql(f_definition2.fetch(:id))
        expect(local_variable_read_node6[:fields].fetch(:type)).to eq(:"Proc[(Int32) -> Float]")
        expect(populated_blocks(local_variable_read_node6)).to be_empty
        expect(call_call2[:blocks][:arguments][:reachable]).to be_nil
        expect(children(call_call2, :arguments).size).to eq(1)

        expect(argument_node6[:kind]).to eq(:argument)
        expect(argument_node6[:line]).to eql(15)
        expect(argument_node6[:fields].compact.size).to eq(1)
        expect(argument_node6[:fields].fetch(:parameter)).to eql(return_value8.fetch(:id))
        expect(populated_blocks(argument_node6).keys).to contain_exactly(:value)
        expect(argument_node6[:blocks][:value][:reachable]).to be_nil
        expect(children(argument_node6, :value).size).to eq(1)

        expect(integer_node2[:kind]).to eq(:integer)
        expect(integer_node2[:line]).to eql(15)
        expect(integer_node2[:fields].compact.size).to eq(1)
        expect(integer_node2[:fields].fetch(:value)).to eql(3)
        expect(populated_blocks(integer_node2)).to be_empty

        expect(write_r1[:kind]).to eq(:write)
        expect(write_r1[:line]).to eql(16)
        expect(write_r1[:fields].compact).to be_empty
        expect(populated_blocks(write_r1).keys).to contain_exactly(:target, :value)
        expect(write_r1[:blocks][:target][:reachable]).to be_nil
        expect(children(write_r1, :target).size).to eq(1)

        expect(local_variable_target_node[:kind]).to eq(:local_variable_target)
        expect(local_variable_target_node[:line]).to eql(16)
        expect(local_variable_target_node[:fields].compact.size).to eq(1)
        expect(local_variable_target_node[:fields].fetch(:variable)).to eql(r1_definition.fetch(:id))
        expect(populated_blocks(local_variable_target_node)).to be_empty
        expect(children(write_r1, :value).size).to eq(1)

        expect(run_call[:kind]).to eq(:call)
        expect(run_call[:line]).to eql(16)
        expect(run_call[:fields].compact.size).to eq(6)
        expect(run_call[:fields].fetch(:name)).to eq(:run)
        expect(run_call[:fields].fetch(:safe_navigation)).to be(false)
        expect(run_call[:fields].fetch(:forwarding)).to be(false)
        expect(run_call[:fields].fetch(:attribute_write)).to be(false)
        expect(run_call[:fields].fetch(:callee)).to eql(run_method.fetch(:id))
        expect(run_call[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(run_call).keys).to contain_exactly(:arguments)
        expect(children(run_call, :arguments).size).to eq(1)

        expect(argument_node[:kind]).to eq(:argument)
        expect(argument_node[:line]).to eql(16)
        expect(argument_node[:fields].compact.size).to eq(1)
        expect(argument_node[:fields].fetch(:parameter)).to eql(f_definition.fetch(:id))
        expect(populated_blocks(argument_node).keys).to contain_exactly(:value)
        expect(children(argument_node, :value).size).to eq(1)

        expect(keep_call[:kind]).to eq(:call)
        expect(keep_call[:line]).to eql(16)
        expect(keep_call[:fields].compact.size).to eq(6)
        expect(keep_call[:fields].fetch(:name)).to eq(:keep)
        expect(keep_call[:fields].fetch(:safe_navigation)).to be(false)
        expect(keep_call[:fields].fetch(:forwarding)).to be(false)
        expect(keep_call[:fields].fetch(:attribute_write)).to be(false)
        expect(keep_call[:fields].fetch(:callee)).to eql(keep_method.fetch(:id))
        expect(keep_call[:fields].fetch(:type)).to eq(:"Proc[(Int32) -> Int32]")
        expect(populated_blocks(keep_call).keys).to contain_exactly(:block)
        expect(children(keep_call, :block).size).to eq(1)

        expect(block_node[:kind]).to eq(:block)
        expect(block_node[:line]).to eql(16)
        expect(block_node[:fields].compact.size).to eq(2)
        expect(block_node[:fields].fetch(:trailing_comma)).to be(false)
        expect(block_node[:fields].fetch(:return_variable)).to eql(return_value11.fetch(:id))
        expect(populated_blocks(block_node).keys).to contain_exactly(:positional_parameters, :body)
        expect(block_node[:blocks][:positional_parameters][:reachable]).to be_nil
        expect(children(block_node, :positional_parameters).size).to eq(1)

        expect(parameter_node9[:kind]).to eq(:parameter)
        expect(parameter_node9[:line]).to eql(16)
        expect(parameter_node9[:fields].compact.size).to eq(1)
        expect(parameter_node9[:fields].fetch(:variable)).to eql(x_definition.fetch(:id))
        expect(populated_blocks(parameter_node9)).to be_empty
        expect(children(block_node, :body).size).to eq(1)

        expect(block_scope[:kind]).to eq(:scope)
        expect(block_scope[:line]).to eql(16)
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

        expect(return_value11[:kind]).to eq(:variable_definition)
        expect(return_value11[:line]).to be_nil
        expect(return_value11[:fields].compact.size).to eq(1)
        expect(return_value11[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(return_value11)).to be_empty
        expect(children(block_scope, :body).size).to eq(1)

        expect(operator_call[:kind]).to eq(:call)
        expect(operator_call[:line]).to eql(16)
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

        expect(local_variable_read_node7[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node7[:line]).to eql(16)
        expect(local_variable_read_node7[:fields].compact.size).to eq(2)
        expect(local_variable_read_node7[:fields].fetch(:variable)).to eql(x_definition.fetch(:id))
        expect(local_variable_read_node7[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(local_variable_read_node7)).to be_empty
        expect(operator_call[:blocks][:arguments][:reachable]).to be_nil
        expect(children(operator_call, :arguments).size).to eq(1)

        expect(argument_node7[:kind]).to eq(:argument)
        expect(argument_node7[:line]).to eql(16)
        expect(argument_node7[:fields].compact.size).to eq(1)
        expect(argument_node7[:fields].fetch(:parameter)).to eql(other_definition.fetch(:id))
        expect(populated_blocks(argument_node7).keys).to contain_exactly(:value)
        expect(argument_node7[:blocks][:value][:reachable]).to be_nil
        expect(children(argument_node7, :value).size).to eq(1)

        expect(integer_node3[:kind]).to eq(:integer)
        expect(integer_node3[:line]).to eql(16)
        expect(integer_node3[:fields].compact.size).to eq(1)
        expect(integer_node3[:fields].fetch(:value)).to eql(1)
        expect(populated_blocks(integer_node3)).to be_empty

        expect(write_r2[:kind]).to eq(:write)
        expect(write_r2[:line]).to eql(17)
        expect(write_r2[:fields].compact).to be_empty
        expect(populated_blocks(write_r2).keys).to contain_exactly(:target, :value)
        expect(write_r2[:blocks][:target][:reachable]).to be_nil
        expect(children(write_r2, :target).size).to eq(1)

        expect(local_variable_target_node2[:kind]).to eq(:local_variable_target)
        expect(local_variable_target_node2[:line]).to eql(17)
        expect(local_variable_target_node2[:fields].compact.size).to eq(1)
        expect(local_variable_target_node2[:fields].fetch(:variable)).to eql(r2_definition.fetch(:id))
        expect(populated_blocks(local_variable_target_node2)).to be_empty
        expect(children(write_r2, :value).size).to eq(1)

        expect(run_call2[:kind]).to eq(:call)
        expect(run_call2[:line]).to eql(17)
        expect(run_call2[:fields].compact.size).to eq(6)
        expect(run_call2[:fields].fetch(:name)).to eq(:run)
        expect(run_call2[:fields].fetch(:safe_navigation)).to be(false)
        expect(run_call2[:fields].fetch(:forwarding)).to be(false)
        expect(run_call2[:fields].fetch(:attribute_write)).to be(false)
        expect(run_call2[:fields].fetch(:callee)).to eql(run_method2.fetch(:id))
        expect(run_call2[:fields].fetch(:type)).to eq(:Float)
        expect(populated_blocks(run_call2).keys).to contain_exactly(:arguments)
        expect(children(run_call2, :arguments).size).to eq(1)

        expect(argument_node2[:kind]).to eq(:argument)
        expect(argument_node2[:line]).to eql(17)
        expect(argument_node2[:fields].compact.size).to eq(1)
        expect(argument_node2[:fields].fetch(:parameter)).to eql(f_definition2.fetch(:id))
        expect(populated_blocks(argument_node2).keys).to contain_exactly(:value)
        expect(children(argument_node2, :value).size).to eq(1)

        expect(keep_call2[:kind]).to eq(:call)
        expect(keep_call2[:line]).to eql(17)
        expect(keep_call2[:fields].compact.size).to eq(6)
        expect(keep_call2[:fields].fetch(:name)).to eq(:keep)
        expect(keep_call2[:fields].fetch(:safe_navigation)).to be(false)
        expect(keep_call2[:fields].fetch(:forwarding)).to be(false)
        expect(keep_call2[:fields].fetch(:attribute_write)).to be(false)
        expect(keep_call2[:fields].fetch(:callee)).to eql(keep_method2.fetch(:id))
        expect(keep_call2[:fields].fetch(:type)).to eq(:"Proc[(Int32) -> Float]")
        expect(populated_blocks(keep_call2).keys).to contain_exactly(:block)
        expect(children(keep_call2, :block).size).to eq(1)

        expect(block_node2[:kind]).to eq(:block)
        expect(block_node2[:line]).to eql(17)
        expect(block_node2[:fields].compact.size).to eq(2)
        expect(block_node2[:fields].fetch(:trailing_comma)).to be(false)
        expect(block_node2[:fields].fetch(:return_variable)).to eql(return_value12.fetch(:id))
        expect(populated_blocks(block_node2).keys).to contain_exactly(:positional_parameters, :body)
        expect(block_node2[:blocks][:positional_parameters][:reachable]).to be_nil
        expect(children(block_node2, :positional_parameters).size).to eq(1)

        expect(parameter_node10[:kind]).to eq(:parameter)
        expect(parameter_node10[:line]).to eql(17)
        expect(parameter_node10[:fields].compact.size).to eq(1)
        expect(parameter_node10[:fields].fetch(:variable)).to eql(x_definition2.fetch(:id))
        expect(populated_blocks(parameter_node10)).to be_empty
        expect(children(block_node2, :body).size).to eq(1)

        expect(block_node2_scope[:kind]).to eq(:scope)
        expect(block_node2_scope[:line]).to eql(17)
        expect(block_node2_scope[:fields].compact).to be_empty
        expect(populated_blocks(block_node2_scope).keys).to contain_exactly(:variables, :body)
        expect(block_node2_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(block_node2_scope, :variables).size).to eq(2)

        expect(x_definition2[:kind]).to eq(:variable_definition)
        expect(x_definition2[:line]).to be_nil
        expect(x_definition2[:fields].compact.size).to eq(2)
        expect(x_definition2[:fields].fetch(:name)).to eq(:x)
        expect(x_definition2[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(x_definition2)).to be_empty

        expect(return_value12[:kind]).to eq(:variable_definition)
        expect(return_value12[:line]).to be_nil
        expect(return_value12[:fields].compact.size).to eq(1)
        expect(return_value12[:fields].fetch(:type)).to eq(:Float)
        expect(populated_blocks(return_value12)).to be_empty
        expect(children(block_node2_scope, :body).size).to eq(1)

        expect(operator_call2[:kind]).to eq(:call)
        expect(operator_call2[:line]).to eql(17)
        expect(operator_call2[:fields].compact.size).to eq(6)
        expect(operator_call2[:fields].fetch(:name)).to eq(:*)
        expect(operator_call2[:fields].fetch(:safe_navigation)).to be(false)
        expect(operator_call2[:fields].fetch(:forwarding)).to be(false)
        expect(operator_call2[:fields].fetch(:attribute_write)).to be(false)
        expect(operator_call2[:fields].fetch(:callee)).to eql(operator_method2.fetch(:id))
        expect(operator_call2[:fields].fetch(:type)).to eq(:Float)
        expect(populated_blocks(operator_call2).keys).to contain_exactly(:receiver, :arguments)
        expect(operator_call2[:blocks][:receiver][:reachable]).to be_nil
        expect(children(operator_call2, :receiver).size).to eq(1)

        expect(local_variable_read_node8[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node8[:line]).to eql(17)
        expect(local_variable_read_node8[:fields].compact.size).to eq(2)
        expect(local_variable_read_node8[:fields].fetch(:variable)).to eql(x_definition2.fetch(:id))
        expect(local_variable_read_node8[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(local_variable_read_node8)).to be_empty
        expect(operator_call2[:blocks][:arguments][:reachable]).to be_nil
        expect(children(operator_call2, :arguments).size).to eq(1)

        expect(argument_node8[:kind]).to eq(:argument)
        expect(argument_node8[:line]).to eql(17)
        expect(argument_node8[:fields].compact.size).to eq(1)
        expect(argument_node8[:fields].fetch(:parameter)).to eql(other_definition2.fetch(:id))
        expect(populated_blocks(argument_node8).keys).to contain_exactly(:value)
        expect(argument_node8[:blocks][:value][:reachable]).to be_nil
        expect(children(argument_node8, :value).size).to eq(1)

        expect(float_node[:kind]).to eq(:float)
        expect(float_node[:line]).to eql(17)
        expect(float_node[:fields].compact.size).to eq(1)
        expect(float_node[:fields].fetch(:value)).to eq("1.5")
        expect(populated_blocks(float_node)).to be_empty
      end
    end

    context "with two blocks of the same type that a method returns and calls pass different arguments" do
      let(:source) { <<~RUBY }
        #{prelude}class Object
          def keep(&block) = block
        end
        class Proc
          def call(...) = Primitive.proc_call(...)
        end
        a = keep { |x| 0 }
        b = keep { |x| 0 }
        a.call(1)
        b.call(1.5)
      RUBY

      let(:object_class) { statements.fetch(2) }
      let(:object_class_scope) { children(object_class, :body).fetch(0) }
      let(:keep_method) { children(object_class_scope, :body).fetch(0) }
      let(:keep_method_scope) { children(keep_method, :body).fetch(0) }
      let(:return_value) { children(keep_method_scope, :variables).fetch(2) }
      let(:block_definition) { children(keep_method_scope, :variables).fetch(1) }
      let(:keep_method2) { children(object_class_scope, :body).fetch(1) }
      let(:keep_method2_scope) { children(keep_method2, :body).fetch(0) }
      let(:return_value2) { children(keep_method2_scope, :variables).fetch(2) }
      let(:block_definition2) { children(keep_method2_scope, :variables).fetch(1) }
      let(:proc_class) { statements.fetch(3) }
      let(:proc_class_scope) { children(proc_class, :body).fetch(0) }
      let(:call_method) { children(proc_class_scope, :body).fetch(0) }
      let(:call_method_scope) { children(call_method, :body).fetch(0) }
      let(:return_value3) { children(call_method_scope, :variables).fetch(1) }
      let(:return_value4) { children(call_method_scope, :variables).fetch(3) }
      let(:write_a) { statements.fetch(4) }
      let(:keep_call) { children(write_a, :value).fetch(0) }
      let(:block_node) { children(keep_call, :block).fetch(0) }
      let(:call_method2) { children(proc_class_scope, :body).fetch(1) }
      let(:call_method2_scope) { children(call_method2, :body).fetch(0) }
      let(:return_value5) { children(call_method2_scope, :variables).fetch(1) }
      let(:return_value6) { children(call_method2_scope, :variables).fetch(3) }
      let(:write_b) { statements.fetch(5) }
      let(:keep_call2) { children(write_b, :value).fetch(0) }
      let(:block_node2) { children(keep_call2, :block).fetch(0) }
      let(:a_definition) { variable_definitions.fetch(1) }
      let(:block_scope) { children(block_node, :body).fetch(0) }
      let(:return_value7) { children(block_scope, :variables).fetch(1) }
      let(:x_definition) { children(block_scope, :variables).fetch(0) }
      let(:b_definition) { variable_definitions.fetch(2) }
      let(:block_node2_scope) { children(block_node2, :body).fetch(0) }
      let(:return_value8) { children(block_node2_scope, :variables).fetch(1) }
      let(:x_definition2) { children(block_node2_scope, :variables).fetch(0) }
      let(:call_call) { statements.fetch(6) }
      let(:call_call2) { statements.fetch(7) }
      let(:constant_read_node) { children(object_class, :constant_path).fetch(0) }
      let(:variable_definition_node) { children(object_class_scope, :variables).fetch(0) }
      let(:parameter_node) { children(keep_method, :block_parameter).fetch(0) }
      let(:variable_definition_node2) { children(keep_method_scope, :variables).fetch(0) }
      let(:local_variable_read_node) { children(keep_method_scope, :body).fetch(0) }
      let(:parameter_node2) { children(keep_method2, :block_parameter).fetch(0) }
      let(:variable_definition_node3) { children(keep_method2_scope, :variables).fetch(0) }
      let(:local_variable_read_node2) { children(keep_method2_scope, :body).fetch(0) }
      let(:constant_read_node2) { children(proc_class, :constant_path).fetch(0) }
      let(:variable_definition_node4) { children(proc_class_scope, :variables).fetch(0) }
      let(:parameter_node3) { children(call_method, :positional_parameters).fetch(0) }
      let(:variable_definition_node5) { children(call_method_scope, :variables).fetch(0) }
      let(:proc_call_node) { children(call_method_scope, :body).fetch(0) }
      let(:call_block_parameter) { children(call_method, :block_parameter).fetch(0) }
      let(:call_block_definition) { children(call_method_scope, :variables).fetch(2) }
      let(:call_block_argument) { children(proc_call_node, :block).fetch(0) }
      let(:call_block_read) { children(call_block_argument, :expression).fetch(0) }
      let(:argument_node) { children(proc_call_node, :arguments).fetch(0) }
      let(:local_variable_read_node3) { children(argument_node, :value).fetch(0) }
      let(:parameter_node4) { children(call_method2, :positional_parameters).fetch(0) }
      let(:variable_definition_node6) { children(call_method2_scope, :variables).fetch(0) }
      let(:proc_call_node2) { children(call_method2_scope, :body).fetch(0) }
      let(:call_method2_block_parameter) { children(call_method2, :block_parameter).fetch(0) }
      let(:call_method2_block_definition) { children(call_method2_scope, :variables).fetch(2) }
      let(:call_method2_block_argument) { children(proc_call_node2, :block).fetch(0) }
      let(:call_method2_block_read) { children(call_method2_block_argument, :expression).fetch(0) }
      let(:argument_node2) { children(proc_call_node2, :arguments).fetch(0) }
      let(:local_variable_read_node4) { children(argument_node2, :value).fetch(0) }
      let(:local_variable_target_node) { children(write_a, :target).fetch(0) }
      let(:parameter_node5) { children(block_node, :positional_parameters).fetch(0) }
      let(:integer_node) { children(block_scope, :body).fetch(0) }
      let(:local_variable_target_node2) { children(write_b, :target).fetch(0) }
      let(:parameter_node6) { children(block_node2, :positional_parameters).fetch(0) }
      let(:integer_node2) { children(block_node2_scope, :body).fetch(0) }
      let(:local_variable_read_node5) { children(call_call, :receiver).fetch(0) }
      let(:argument_node3) { children(call_call, :arguments).fetch(0) }
      let(:integer_node3) { children(argument_node3, :value).fetch(0) }
      let(:local_variable_read_node6) { children(call_call2, :receiver).fetch(0) }
      let(:argument_node4) { children(call_call2, :arguments).fetch(0) }
      let(:float_node) { children(argument_node4, :value).fetch(0) }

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
        expect(a_definition[:fields].fetch(:type)).to eq(:"Proc[(Int32) -> Int32]")
        expect(populated_blocks(a_definition)).to be_empty

        expect(b_definition[:kind]).to eq(:variable_definition)
        expect(b_definition[:line]).to be_nil
        expect(b_definition[:fields].compact.size).to eq(2)
        expect(b_definition[:fields].fetch(:name)).to eq(:b)
        expect(b_definition[:fields].fetch(:type)).to eq(:"Proc[(Float) -> Int32]")
        expect(populated_blocks(b_definition)).to be_empty
        expect(statements.drop(2).size).to eq(6)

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
        expect(children(object_class_scope, :body).size).to eq(2)

        expect(keep_method[:kind]).to eq(:method_definition)
        expect(keep_method[:line]).to eql(6)
        expect(keep_method[:fields].compact.size).to eq(4)
        expect(keep_method[:fields].fetch(:name)).to eq(:keep)
        expect(keep_method[:fields].fetch(:kind)).to eq(:def)
        expect(keep_method[:fields].fetch(:forwarding)).to be(false)
        expect(keep_method[:fields].fetch(:return_variable)).to eql(return_value.fetch(:id))
        expect(populated_blocks(keep_method).keys).to contain_exactly(:block_parameter, :body)
        expect(keep_method[:blocks][:block_parameter][:reachable]).to be_nil
        expect(children(keep_method, :block_parameter).size).to eq(1)

        expect(parameter_node[:kind]).to eq(:parameter)
        expect(parameter_node[:line]).to eql(6)
        expect(parameter_node[:fields].compact.size).to eq(1)
        expect(parameter_node[:fields].fetch(:variable)).to eql(block_definition.fetch(:id))
        expect(populated_blocks(parameter_node)).to be_empty
        expect(keep_method[:blocks][:body][:reachable]).to be_nil
        expect(children(keep_method, :body).size).to eq(1)

        expect(keep_method_scope[:kind]).to eq(:scope)
        expect(keep_method_scope[:line]).to eql(6)
        expect(keep_method_scope[:fields].compact).to be_empty
        expect(populated_blocks(keep_method_scope).keys).to contain_exactly(:variables, :body)
        expect(keep_method_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(keep_method_scope, :variables).size).to eq(3)

        expect(variable_definition_node2[:kind]).to eq(:variable_definition)
        expect(variable_definition_node2[:line]).to be_nil
        expect(variable_definition_node2[:fields].compact.size).to eq(2)
        expect(variable_definition_node2[:fields].fetch(:name)).to eq(:self)
        expect(variable_definition_node2[:fields].fetch(:type)).to eq(:Object)
        expect(populated_blocks(variable_definition_node2)).to be_empty

        expect(block_definition[:kind]).to eq(:variable_definition)
        expect(block_definition[:line]).to be_nil
        expect(block_definition[:fields].compact.size).to eq(2)
        expect(block_definition[:fields].fetch(:name)).to eq(:block)
        expect(block_definition[:fields].fetch(:type)).to eq(:"Proc[(Int32) -> Int32]")
        expect(populated_blocks(block_definition)).to be_empty

        expect(return_value[:kind]).to eq(:variable_definition)
        expect(return_value[:line]).to be_nil
        expect(return_value[:fields].compact.size).to eq(1)
        expect(return_value[:fields].fetch(:type)).to eq(:"Proc[(Int32) -> Int32]")
        expect(populated_blocks(return_value)).to be_empty
        expect(keep_method_scope[:blocks][:body][:reachable]).to be_nil
        expect(children(keep_method_scope, :body).size).to eq(1)

        expect(local_variable_read_node[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node[:line]).to eql(6)
        expect(local_variable_read_node[:fields].compact.size).to eq(2)
        expect(local_variable_read_node[:fields].fetch(:variable)).to eql(block_definition.fetch(:id))
        expect(local_variable_read_node[:fields].fetch(:type)).to eq(:"Proc[(Int32) -> Int32]")
        expect(populated_blocks(local_variable_read_node)).to be_empty

        expect(keep_method2[:kind]).to eq(:method_definition)
        expect(keep_method2[:line]).to eql(6)
        expect(keep_method2[:fields].compact.size).to eq(4)
        expect(keep_method2[:fields].fetch(:name)).to eq(:keep)
        expect(keep_method2[:fields].fetch(:kind)).to eq(:def)
        expect(keep_method2[:fields].fetch(:forwarding)).to be(false)
        expect(keep_method2[:fields].fetch(:return_variable)).to eql(return_value2.fetch(:id))
        expect(populated_blocks(keep_method2).keys).to contain_exactly(:block_parameter, :body)
        expect(keep_method2[:blocks][:block_parameter][:reachable]).to be_nil
        expect(children(keep_method2, :block_parameter).size).to eq(1)

        expect(parameter_node2[:kind]).to eq(:parameter)
        expect(parameter_node2[:line]).to eql(6)
        expect(parameter_node2[:fields].compact.size).to eq(1)
        expect(parameter_node2[:fields].fetch(:variable)).to eql(block_definition2.fetch(:id))
        expect(populated_blocks(parameter_node2)).to be_empty
        expect(keep_method2[:blocks][:body][:reachable]).to be_nil
        expect(children(keep_method2, :body).size).to eq(1)

        expect(keep_method2_scope[:kind]).to eq(:scope)
        expect(keep_method2_scope[:line]).to eql(6)
        expect(keep_method2_scope[:fields].compact).to be_empty
        expect(populated_blocks(keep_method2_scope).keys).to contain_exactly(:variables, :body)
        expect(keep_method2_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(keep_method2_scope, :variables).size).to eq(3)

        expect(variable_definition_node3[:kind]).to eq(:variable_definition)
        expect(variable_definition_node3[:line]).to be_nil
        expect(variable_definition_node3[:fields].compact.size).to eq(2)
        expect(variable_definition_node3[:fields].fetch(:name)).to eq(:self)
        expect(variable_definition_node3[:fields].fetch(:type)).to eq(:Object)
        expect(populated_blocks(variable_definition_node3)).to be_empty

        expect(block_definition2[:kind]).to eq(:variable_definition)
        expect(block_definition2[:line]).to be_nil
        expect(block_definition2[:fields].compact.size).to eq(2)
        expect(block_definition2[:fields].fetch(:name)).to eq(:block)
        expect(block_definition2[:fields].fetch(:type)).to eq(:"Proc[(Float) -> Int32]")
        expect(populated_blocks(block_definition2)).to be_empty

        expect(return_value2[:kind]).to eq(:variable_definition)
        expect(return_value2[:line]).to be_nil
        expect(return_value2[:fields].compact.size).to eq(1)
        expect(return_value2[:fields].fetch(:type)).to eq(:"Proc[(Float) -> Int32]")
        expect(populated_blocks(return_value2)).to be_empty
        expect(keep_method2_scope[:blocks][:body][:reachable]).to be_nil
        expect(children(keep_method2_scope, :body).size).to eq(1)

        expect(local_variable_read_node2[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node2[:line]).to eql(6)
        expect(local_variable_read_node2[:fields].compact.size).to eq(2)
        expect(local_variable_read_node2[:fields].fetch(:variable)).to eql(block_definition2.fetch(:id))
        expect(local_variable_read_node2[:fields].fetch(:type)).to eq(:"Proc[(Float) -> Int32]")
        expect(populated_blocks(local_variable_read_node2)).to be_empty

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

        expect(variable_definition_node4[:kind]).to eq(:variable_definition)
        expect(variable_definition_node4[:line]).to be_nil
        expect(variable_definition_node4[:fields].compact.size).to eq(2)
        expect(variable_definition_node4[:fields].fetch(:name)).to eq(:self)
        expect(variable_definition_node4[:fields].fetch(:type)).to eq(:"#<Class:Proc>")
        expect(populated_blocks(variable_definition_node4)).to be_empty
        expect(children(proc_class_scope, :body).size).to eq(2)

        expect(call_method[:kind]).to eq(:method_definition)
        expect(call_method[:line]).to eql(9)
        expect(call_method[:fields].compact.size).to eq(4)
        expect(call_method[:fields].fetch(:name)).to eq(:call)
        expect(call_method[:fields].fetch(:kind)).to eq(:def)
        expect(call_method[:fields].fetch(:forwarding)).to be(true)
        expect(call_method[:fields].fetch(:return_variable)).to eql(return_value3.fetch(:id))
        expect(populated_blocks(call_method).keys).to contain_exactly(:positional_parameters, :block_parameter, :body)
        expect(call_method[:blocks][:positional_parameters][:reachable]).to be_nil
        expect(children(call_method, :positional_parameters).size).to eq(1)

        expect(parameter_node3[:kind]).to eq(:parameter)
        expect(parameter_node3[:line]).to be_nil
        expect(parameter_node3[:fields].compact.size).to eq(1)
        expect(parameter_node3[:fields].fetch(:variable)).to eql(return_value4.fetch(:id))
        expect(populated_blocks(parameter_node3)).to be_empty
        expect(call_method[:blocks][:block_parameter][:reachable]).to be_nil
        expect(children(call_method, :block_parameter).size).to eq(1)

        expect(call_block_parameter[:kind]).to eq(:parameter)
        expect(call_block_parameter[:line]).to be_nil
        expect(call_block_parameter[:fields].compact.size).to eq(1)
        expect(call_block_parameter[:fields].fetch(:variable)).to eql(call_block_definition.fetch(:id))
        expect(populated_blocks(call_block_parameter)).to be_empty
        expect(children(call_method, :body).size).to eq(1)

        expect(call_method_scope[:kind]).to eq(:scope)
        expect(call_method_scope[:line]).to eql(9)
        expect(call_method_scope[:fields].compact).to be_empty
        expect(populated_blocks(call_method_scope).keys).to contain_exactly(:variables, :body)
        expect(call_method_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(call_method_scope, :variables).size).to eq(4)

        expect(variable_definition_node5[:kind]).to eq(:variable_definition)
        expect(variable_definition_node5[:line]).to be_nil
        expect(variable_definition_node5[:fields].compact.size).to eq(2)
        expect(variable_definition_node5[:fields].fetch(:name)).to eq(:self)
        expect(variable_definition_node5[:fields].fetch(:type)).to eq(:"Proc[(Int32) -> Int32]")
        expect(populated_blocks(variable_definition_node5)).to be_empty

        expect(return_value3[:kind]).to eq(:variable_definition)
        expect(return_value3[:line]).to be_nil
        expect(return_value3[:fields].compact.size).to eq(1)
        expect(return_value3[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(return_value3)).to be_empty

        expect(call_block_definition[:kind]).to eq(:variable_definition)
        expect(call_block_definition[:line]).to be_nil
        expect(call_block_definition[:fields].compact.size).to eq(1)
        expect(call_block_definition[:fields].fetch(:type)).to eq(:nil)
        expect(populated_blocks(call_block_definition)).to be_empty

        expect(return_value4[:kind]).to eq(:variable_definition)
        expect(return_value4[:line]).to be_nil
        expect(return_value4[:fields].compact.size).to eq(1)
        expect(return_value4[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(return_value4)).to be_empty
        expect(call_method_scope[:blocks][:body][:reachable]).to be_nil
        expect(children(call_method_scope, :body).size).to eq(1)

        expect(proc_call_node[:kind]).to eq(:proc_call)
        expect(proc_call_node[:line]).to eql(9)
        expect(proc_call_node[:fields].compact.size).to eq(3)
        expect(proc_call_node[:fields].fetch(:forwarding)).to be(true)
        expect(proc_call_node[:fields][:callees]).to match([eql(block_node.fetch(:id))])
        expect(proc_call_node[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(proc_call_node).keys).to contain_exactly(:arguments, :block)
        expect(proc_call_node[:blocks][:arguments][:reachable]).to be_nil
        expect(children(proc_call_node, :arguments).size).to eq(1)

        expect(argument_node[:kind]).to eq(:argument)
        expect(argument_node[:line]).to eql(9)
        expect(argument_node[:fields].compact).to be_empty
        expect(populated_blocks(argument_node).keys).to contain_exactly(:value)
        expect(argument_node[:blocks][:value][:reachable]).to be_nil
        expect(children(argument_node, :value).size).to eq(1)

        expect(local_variable_read_node3[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node3[:line]).to eql(9)
        expect(local_variable_read_node3[:fields].compact.size).to eq(2)
        expect(local_variable_read_node3[:fields].fetch(:variable)).to eql(return_value4.fetch(:id))
        expect(local_variable_read_node3[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(local_variable_read_node3)).to be_empty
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
        expect(call_method2[:fields].fetch(:return_variable)).to eql(return_value5.fetch(:id))
        expect(populated_blocks(call_method2).keys).to contain_exactly(:positional_parameters, :block_parameter, :body)
        expect(call_method2[:blocks][:positional_parameters][:reachable]).to be_nil
        expect(children(call_method2, :positional_parameters).size).to eq(1)

        expect(parameter_node4[:kind]).to eq(:parameter)
        expect(parameter_node4[:line]).to be_nil
        expect(parameter_node4[:fields].compact.size).to eq(1)
        expect(parameter_node4[:fields].fetch(:variable)).to eql(return_value6.fetch(:id))
        expect(populated_blocks(parameter_node4)).to be_empty
        expect(call_method2[:blocks][:block_parameter][:reachable]).to be_nil
        expect(children(call_method2, :block_parameter).size).to eq(1)

        expect(call_method2_block_parameter[:kind]).to eq(:parameter)
        expect(call_method2_block_parameter[:line]).to be_nil
        expect(call_method2_block_parameter[:fields].compact.size).to eq(1)
        expect(call_method2_block_parameter[:fields].fetch(:variable)).to eql(call_method2_block_definition.fetch(:id))
        expect(populated_blocks(call_method2_block_parameter)).to be_empty
        expect(children(call_method2, :body).size).to eq(1)

        expect(call_method2_scope[:kind]).to eq(:scope)
        expect(call_method2_scope[:line]).to eql(9)
        expect(call_method2_scope[:fields].compact).to be_empty
        expect(populated_blocks(call_method2_scope).keys).to contain_exactly(:variables, :body)
        expect(call_method2_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(call_method2_scope, :variables).size).to eq(4)

        expect(variable_definition_node6[:kind]).to eq(:variable_definition)
        expect(variable_definition_node6[:line]).to be_nil
        expect(variable_definition_node6[:fields].compact.size).to eq(2)
        expect(variable_definition_node6[:fields].fetch(:name)).to eq(:self)
        expect(variable_definition_node6[:fields].fetch(:type)).to eq(:"Proc[(Float) -> Int32]")
        expect(populated_blocks(variable_definition_node6)).to be_empty

        expect(return_value5[:kind]).to eq(:variable_definition)
        expect(return_value5[:line]).to be_nil
        expect(return_value5[:fields].compact.size).to eq(1)
        expect(return_value5[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(return_value5)).to be_empty

        expect(call_method2_block_definition[:kind]).to eq(:variable_definition)
        expect(call_method2_block_definition[:line]).to be_nil
        expect(call_method2_block_definition[:fields].compact.size).to eq(1)
        expect(call_method2_block_definition[:fields].fetch(:type)).to eq(:nil)
        expect(populated_blocks(call_method2_block_definition)).to be_empty

        expect(return_value6[:kind]).to eq(:variable_definition)
        expect(return_value6[:line]).to be_nil
        expect(return_value6[:fields].compact.size).to eq(1)
        expect(return_value6[:fields].fetch(:type)).to eq(:Float)
        expect(populated_blocks(return_value6)).to be_empty
        expect(call_method2_scope[:blocks][:body][:reachable]).to be_nil
        expect(children(call_method2_scope, :body).size).to eq(1)

        expect(proc_call_node2[:kind]).to eq(:proc_call)
        expect(proc_call_node2[:line]).to eql(9)
        expect(proc_call_node2[:fields].compact.size).to eq(3)
        expect(proc_call_node2[:fields].fetch(:forwarding)).to be(true)
        expect(proc_call_node2[:fields].fetch(:callees)).to match([eql(block_node2.fetch(:id))])
        expect(proc_call_node2[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(proc_call_node2).keys).to contain_exactly(:arguments, :block)
        expect(proc_call_node2[:blocks][:arguments][:reachable]).to be_nil
        expect(children(proc_call_node2, :arguments).size).to eq(1)

        expect(argument_node2[:kind]).to eq(:argument)
        expect(argument_node2[:line]).to eql(9)
        expect(argument_node2[:fields].compact).to be_empty
        expect(populated_blocks(argument_node2).keys).to contain_exactly(:value)
        expect(argument_node2[:blocks][:value][:reachable]).to be_nil
        expect(children(argument_node2, :value).size).to eq(1)

        expect(local_variable_read_node4[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node4[:line]).to eql(9)
        expect(local_variable_read_node4[:fields].compact.size).to eq(2)
        expect(local_variable_read_node4[:fields].fetch(:variable)).to eql(return_value6.fetch(:id))
        expect(local_variable_read_node4[:fields].fetch(:type)).to eq(:Float)
        expect(populated_blocks(local_variable_read_node4)).to be_empty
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

        expect(write_a[:kind]).to eq(:write)
        expect(write_a[:line]).to eql(11)
        expect(write_a[:fields].compact).to be_empty
        expect(populated_blocks(write_a).keys).to contain_exactly(:target, :value)
        expect(write_a[:blocks][:target][:reachable]).to be_nil
        expect(children(write_a, :target).size).to eq(1)

        expect(local_variable_target_node[:kind]).to eq(:local_variable_target)
        expect(local_variable_target_node[:line]).to eql(11)
        expect(local_variable_target_node[:fields].compact.size).to eq(1)
        expect(local_variable_target_node[:fields].fetch(:variable)).to eql(a_definition.fetch(:id))
        expect(populated_blocks(local_variable_target_node)).to be_empty
        expect(children(write_a, :value).size).to eq(1)

        expect(keep_call[:kind]).to eq(:call)
        expect(keep_call[:line]).to eql(11)
        expect(keep_call[:fields].compact.size).to eq(6)
        expect(keep_call[:fields].fetch(:name)).to eq(:keep)
        expect(keep_call[:fields].fetch(:safe_navigation)).to be(false)
        expect(keep_call[:fields].fetch(:forwarding)).to be(false)
        expect(keep_call[:fields].fetch(:attribute_write)).to be(false)
        expect(keep_call[:fields].fetch(:callee)).to eql(keep_method.fetch(:id))
        expect(keep_call[:fields].fetch(:type)).to eq(:"Proc[(Int32) -> Int32]")
        expect(populated_blocks(keep_call).keys).to contain_exactly(:block)
        expect(keep_call[:blocks][:block][:reachable]).to be_nil
        expect(children(keep_call, :block).size).to eq(1)

        expect(block_node[:kind]).to eq(:block)
        expect(block_node[:line]).to eql(11)
        expect(block_node[:fields].compact.size).to eq(2)
        expect(block_node[:fields].fetch(:trailing_comma)).to be(false)
        expect(block_node[:fields].fetch(:return_variable)).to eql(return_value7.fetch(:id))
        expect(populated_blocks(block_node).keys).to contain_exactly(:positional_parameters, :body)
        expect(block_node[:blocks][:positional_parameters][:reachable]).to be_nil
        expect(children(block_node, :positional_parameters).size).to eq(1)

        expect(parameter_node5[:kind]).to eq(:parameter)
        expect(parameter_node5[:line]).to eql(11)
        expect(parameter_node5[:fields].compact.size).to eq(1)
        expect(parameter_node5[:fields].fetch(:variable)).to eql(x_definition.fetch(:id))
        expect(populated_blocks(parameter_node5)).to be_empty
        expect(block_node[:blocks][:body][:reachable]).to be_nil
        expect(children(block_node, :body).size).to eq(1)

        expect(block_scope[:kind]).to eq(:scope)
        expect(block_scope[:line]).to eql(11)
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

        expect(return_value7[:kind]).to eq(:variable_definition)
        expect(return_value7[:line]).to be_nil
        expect(return_value7[:fields].compact.size).to eq(1)
        expect(return_value7[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(return_value7)).to be_empty
        expect(block_scope[:blocks][:body][:reachable]).to be_nil
        expect(children(block_scope, :body).size).to eq(1)

        expect(integer_node[:kind]).to eq(:integer)
        expect(integer_node[:line]).to eql(11)
        expect(integer_node[:fields].compact.size).to eq(1)
        expect(integer_node[:fields].fetch(:value)).to eql(0)
        expect(populated_blocks(integer_node)).to be_empty

        expect(write_b[:kind]).to eq(:write)
        expect(write_b[:line]).to eql(12)
        expect(write_b[:fields].compact).to be_empty
        expect(populated_blocks(write_b).keys).to contain_exactly(:target, :value)
        expect(write_b[:blocks][:target][:reachable]).to be_nil
        expect(children(write_b, :target).size).to eq(1)

        expect(local_variable_target_node2[:kind]).to eq(:local_variable_target)
        expect(local_variable_target_node2[:line]).to eql(12)
        expect(local_variable_target_node2[:fields].compact.size).to eq(1)
        expect(local_variable_target_node2[:fields].fetch(:variable)).to eql(b_definition.fetch(:id))
        expect(populated_blocks(local_variable_target_node2)).to be_empty
        expect(children(write_b, :value).size).to eq(1)

        expect(keep_call2[:kind]).to eq(:call)
        expect(keep_call2[:line]).to eql(12)
        expect(keep_call2[:fields].compact.size).to eq(6)
        expect(keep_call2[:fields].fetch(:name)).to eq(:keep)
        expect(keep_call2[:fields].fetch(:safe_navigation)).to be(false)
        expect(keep_call2[:fields].fetch(:forwarding)).to be(false)
        expect(keep_call2[:fields].fetch(:attribute_write)).to be(false)
        expect(keep_call2[:fields].fetch(:callee)).to eql(keep_method2.fetch(:id))
        expect(keep_call2[:fields].fetch(:type)).to eq(:"Proc[(Float) -> Int32]")
        expect(populated_blocks(keep_call2).keys).to contain_exactly(:block)
        expect(keep_call2[:blocks][:block][:reachable]).to be_nil
        expect(children(keep_call2, :block).size).to eq(1)

        expect(block_node2[:kind]).to eq(:block)
        expect(block_node2[:line]).to eql(12)
        expect(block_node2[:fields].compact.size).to eq(2)
        expect(block_node2[:fields].fetch(:trailing_comma)).to be(false)
        expect(block_node2[:fields].fetch(:return_variable)).to eql(return_value8.fetch(:id))
        expect(populated_blocks(block_node2).keys).to contain_exactly(:positional_parameters, :body)
        expect(block_node2[:blocks][:positional_parameters][:reachable]).to be_nil
        expect(children(block_node2, :positional_parameters).size).to eq(1)

        expect(parameter_node6[:kind]).to eq(:parameter)
        expect(parameter_node6[:line]).to eql(12)
        expect(parameter_node6[:fields].compact.size).to eq(1)
        expect(parameter_node6[:fields].fetch(:variable)).to eql(x_definition2.fetch(:id))
        expect(populated_blocks(parameter_node6)).to be_empty
        expect(block_node2[:blocks][:body][:reachable]).to be_nil
        expect(children(block_node2, :body).size).to eq(1)

        expect(block_node2_scope[:kind]).to eq(:scope)
        expect(block_node2_scope[:line]).to eql(12)
        expect(block_node2_scope[:fields].compact).to be_empty
        expect(populated_blocks(block_node2_scope).keys).to contain_exactly(:variables, :body)
        expect(block_node2_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(block_node2_scope, :variables).size).to eq(2)

        expect(x_definition2[:kind]).to eq(:variable_definition)
        expect(x_definition2[:line]).to be_nil
        expect(x_definition2[:fields].compact.size).to eq(2)
        expect(x_definition2[:fields].fetch(:name)).to eq(:x)
        expect(x_definition2[:fields].fetch(:type)).to eq(:Float)
        expect(populated_blocks(x_definition2)).to be_empty

        expect(return_value8[:kind]).to eq(:variable_definition)
        expect(return_value8[:line]).to be_nil
        expect(return_value8[:fields].compact.size).to eq(1)
        expect(return_value8[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(return_value8)).to be_empty
        expect(block_node2_scope[:blocks][:body][:reachable]).to be_nil
        expect(children(block_node2_scope, :body).size).to eq(1)

        expect(integer_node2[:kind]).to eq(:integer)
        expect(integer_node2[:line]).to eql(12)
        expect(integer_node2[:fields].compact.size).to eq(1)
        expect(integer_node2[:fields].fetch(:value)).to eql(0)
        expect(populated_blocks(integer_node2)).to be_empty

        expect(call_call[:kind]).to eq(:call)
        expect(call_call[:line]).to eql(13)
        expect(call_call[:fields].compact.size).to eq(6)
        expect(call_call[:fields].fetch(:name)).to eq(:call)
        expect(call_call[:fields].fetch(:safe_navigation)).to be(false)
        expect(call_call[:fields].fetch(:forwarding)).to be(false)
        expect(call_call[:fields].fetch(:attribute_write)).to be(false)
        expect(call_call[:fields].fetch(:callee)).to eql(call_method.fetch(:id))
        expect(call_call[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(call_call).keys).to contain_exactly(:receiver, :arguments)
        expect(call_call[:blocks][:receiver][:reachable]).to be_nil
        expect(children(call_call, :receiver).size).to eq(1)

        expect(local_variable_read_node5[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node5[:line]).to eql(13)
        expect(local_variable_read_node5[:fields].compact.size).to eq(2)
        expect(local_variable_read_node5[:fields].fetch(:variable)).to eql(a_definition.fetch(:id))
        expect(local_variable_read_node5[:fields].fetch(:type)).to eq(:"Proc[(Int32) -> Int32]")
        expect(populated_blocks(local_variable_read_node5)).to be_empty
        expect(call_call[:blocks][:arguments][:reachable]).to be_nil
        expect(children(call_call, :arguments).size).to eq(1)

        expect(argument_node3[:kind]).to eq(:argument)
        expect(argument_node3[:line]).to eql(13)
        expect(argument_node3[:fields].compact.size).to eq(1)
        expect(argument_node3[:fields].fetch(:parameter)).to eql(return_value4.fetch(:id))
        expect(populated_blocks(argument_node3).keys).to contain_exactly(:value)
        expect(argument_node3[:blocks][:value][:reachable]).to be_nil
        expect(children(argument_node3, :value).size).to eq(1)

        expect(integer_node3[:kind]).to eq(:integer)
        expect(integer_node3[:line]).to eql(13)
        expect(integer_node3[:fields].compact.size).to eq(1)
        expect(integer_node3[:fields].fetch(:value)).to eql(1)
        expect(populated_blocks(integer_node3)).to be_empty

        expect(call_call2[:kind]).to eq(:call)
        expect(call_call2[:line]).to eql(14)
        expect(call_call2[:fields].compact.size).to eq(6)
        expect(call_call2[:fields].fetch(:name)).to eq(:call)
        expect(call_call2[:fields].fetch(:safe_navigation)).to be(false)
        expect(call_call2[:fields].fetch(:forwarding)).to be(false)
        expect(call_call2[:fields].fetch(:attribute_write)).to be(false)
        expect(call_call2[:fields].fetch(:callee)).to eql(call_method2.fetch(:id))
        expect(call_call2[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(call_call2).keys).to contain_exactly(:receiver, :arguments)
        expect(call_call2[:blocks][:receiver][:reachable]).to be_nil
        expect(children(call_call2, :receiver).size).to eq(1)

        expect(local_variable_read_node6[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node6[:line]).to eql(14)
        expect(local_variable_read_node6[:fields].compact.size).to eq(2)
        expect(local_variable_read_node6[:fields].fetch(:variable)).to eql(b_definition.fetch(:id))
        expect(local_variable_read_node6[:fields].fetch(:type)).to eq(:"Proc[(Float) -> Int32]")
        expect(populated_blocks(local_variable_read_node6)).to be_empty
        expect(call_call2[:blocks][:arguments][:reachable]).to be_nil
        expect(children(call_call2, :arguments).size).to eq(1)

        expect(argument_node4[:kind]).to eq(:argument)
        expect(argument_node4[:line]).to eql(14)
        expect(argument_node4[:fields].compact.size).to eq(1)
        expect(argument_node4[:fields].fetch(:parameter)).to eql(return_value6.fetch(:id))
        expect(populated_blocks(argument_node4).keys).to contain_exactly(:value)
        expect(argument_node4[:blocks][:value][:reachable]).to be_nil
        expect(children(argument_node4, :value).size).to eq(1)

        expect(float_node[:kind]).to eq(:float)
        expect(float_node[:line]).to eql(14)
        expect(float_node[:fields].compact.size).to eq(1)
        expect(float_node[:fields].fetch(:value)).to eq("1.5")
        expect(populated_blocks(float_node)).to be_empty
      end
    end

    context "with Procs that proc makes from blocks and a proc without a block" do
      let(:source) { <<~RUBY }
        #{prelude}class Object
          Primitive.builtin_def :proc, returns: Proc, parameters: {}
        end
        class Proc
          def call(...) = Primitive.proc_call(...)
        end
        a = proc { |x| 0 }
        b = proc { |x| 0 }
        a.call(1)
        b.call(1.5)
        d = proc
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
      let(:return_value3) { children(call_method_scope, :variables).fetch(3) }
      let(:write_a) { statements.fetch(4) }
      let(:proc_call) { children(write_a, :value).fetch(0) }
      let(:block_node) { children(proc_call, :block).fetch(0) }
      let(:call_method2) { children(proc_class_scope, :body).fetch(1) }
      let(:call_method2_scope) { children(call_method2, :body).fetch(0) }
      let(:return_value4) { children(call_method2_scope, :variables).fetch(1) }
      let(:return_value5) { children(call_method2_scope, :variables).fetch(3) }
      let(:write_b) { statements.fetch(5) }
      let(:proc_call2) { children(write_b, :value).fetch(0) }
      let(:block_node2) { children(proc_call2, :block).fetch(0) }
      let(:a_definition) { variable_definitions.fetch(1) }
      let(:block_scope) { children(block_node, :body).fetch(0) }
      let(:return_value6) { children(block_scope, :variables).fetch(1) }
      let(:x_definition) { children(block_scope, :variables).fetch(0) }
      let(:b_definition) { variable_definitions.fetch(2) }
      let(:block_node2_scope) { children(block_node2, :body).fetch(0) }
      let(:return_value7) { children(block_node2_scope, :variables).fetch(1) }
      let(:x_definition2) { children(block_node2_scope, :variables).fetch(0) }
      let(:d_definition) { variable_definitions.fetch(3) }
      let(:call_call) { statements.fetch(6) }
      let(:call_call2) { statements.fetch(7) }
      let(:write_d) { statements.fetch(8) }
      let(:constant_read_node) { children(object_class, :constant_path).fetch(0) }
      let(:variable_definition_node) { children(object_class_scope, :variables).fetch(0) }
      let(:variable_definition_node2) { children(proc_method_scope, :variables).fetch(0) }
      let(:constant_read_node2) { children(proc_class, :constant_path).fetch(0) }
      let(:variable_definition_node3) { children(proc_class_scope, :variables).fetch(0) }
      let(:parameter_node) { children(call_method, :positional_parameters).fetch(0) }
      let(:variable_definition_node4) { children(call_method_scope, :variables).fetch(0) }
      let(:proc_call_node) { children(call_method_scope, :body).fetch(0) }
      let(:call_block_parameter) { children(call_method, :block_parameter).fetch(0) }
      let(:call_block_definition) { children(call_method_scope, :variables).fetch(2) }
      let(:call_block_argument) { children(proc_call_node, :block).fetch(0) }
      let(:call_block_read) { children(call_block_argument, :expression).fetch(0) }
      let(:argument_node) { children(proc_call_node, :arguments).fetch(0) }
      let(:local_variable_read_node) { children(argument_node, :value).fetch(0) }
      let(:parameter_node2) { children(call_method2, :positional_parameters).fetch(0) }
      let(:variable_definition_node5) { children(call_method2_scope, :variables).fetch(0) }
      let(:proc_call_node2) { children(call_method2_scope, :body).fetch(0) }
      let(:call_method2_block_parameter) { children(call_method2, :block_parameter).fetch(0) }
      let(:call_method2_block_definition) { children(call_method2_scope, :variables).fetch(2) }
      let(:call_method2_block_argument) { children(proc_call_node2, :block).fetch(0) }
      let(:call_method2_block_read) { children(call_method2_block_argument, :expression).fetch(0) }
      let(:argument_node2) { children(proc_call_node2, :arguments).fetch(0) }
      let(:local_variable_read_node2) { children(argument_node2, :value).fetch(0) }
      let(:local_variable_target_node) { children(write_a, :target).fetch(0) }
      let(:parameter_node3) { children(block_node, :positional_parameters).fetch(0) }
      let(:integer_node) { children(block_scope, :body).fetch(0) }
      let(:local_variable_target_node2) { children(write_b, :target).fetch(0) }
      let(:parameter_node4) { children(block_node2, :positional_parameters).fetch(0) }
      let(:integer_node2) { children(block_node2_scope, :body).fetch(0) }
      let(:local_variable_read_node3) { children(call_call, :receiver).fetch(0) }
      let(:argument_node3) { children(call_call, :arguments).fetch(0) }
      let(:integer_node3) { children(argument_node3, :value).fetch(0) }
      let(:local_variable_read_node4) { children(call_call2, :receiver).fetch(0) }
      let(:argument_node4) { children(call_call2, :arguments).fetch(0) }
      let(:float_node) { children(argument_node4, :value).fetch(0) }
      let(:local_variable_target_node3) { children(write_d, :target).fetch(0) }
      let(:call_node) { children(write_d, :value).fetch(0) }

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
        expect(a_definition[:fields].fetch(:type)).to eq(:"Proc[(Int32) -> Int32]")
        expect(populated_blocks(a_definition)).to be_empty

        expect(b_definition[:kind]).to eq(:variable_definition)
        expect(b_definition[:line]).to be_nil
        expect(b_definition[:fields].compact.size).to eq(2)
        expect(b_definition[:fields].fetch(:name)).to eq(:b)
        expect(b_definition[:fields].fetch(:type)).to eq(:"Proc[(Float) -> Int32]")
        expect(populated_blocks(b_definition)).to be_empty

        expect(d_definition[:kind]).to eq(:variable_definition)
        expect(d_definition[:line]).to be_nil
        expect(d_definition[:fields].compact.size).to eq(2)
        expect(d_definition[:fields].fetch(:name)).to eq(:d)
        expect(d_definition[:fields].fetch(:type)).to eq(:nil)
        expect(populated_blocks(d_definition)).to be_empty
        expect(statements.drop(2).size).to eq(7)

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
        expect(populated_blocks(call_method).keys).to contain_exactly(:positional_parameters, :block_parameter, :body)
        expect(call_method[:blocks][:positional_parameters][:reachable]).to be_nil
        expect(children(call_method, :positional_parameters).size).to eq(1)

        expect(parameter_node[:kind]).to eq(:parameter)
        expect(parameter_node[:line]).to be_nil
        expect(parameter_node[:fields].compact.size).to eq(1)
        expect(parameter_node[:fields].fetch(:variable)).to eql(return_value3.fetch(:id))
        expect(populated_blocks(parameter_node)).to be_empty
        expect(call_method[:blocks][:block_parameter][:reachable]).to be_nil
        expect(children(call_method, :block_parameter).size).to eq(1)

        expect(call_block_parameter[:kind]).to eq(:parameter)
        expect(call_block_parameter[:line]).to be_nil
        expect(call_block_parameter[:fields].compact.size).to eq(1)
        expect(call_block_parameter[:fields].fetch(:variable)).to eql(call_block_definition.fetch(:id))
        expect(populated_blocks(call_block_parameter)).to be_empty
        expect(children(call_method, :body).size).to eq(1)

        expect(call_method_scope[:kind]).to eq(:scope)
        expect(call_method_scope[:line]).to eql(9)
        expect(call_method_scope[:fields].compact).to be_empty
        expect(populated_blocks(call_method_scope).keys).to contain_exactly(:variables, :body)
        expect(call_method_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(call_method_scope, :variables).size).to eq(4)

        expect(variable_definition_node4[:kind]).to eq(:variable_definition)
        expect(variable_definition_node4[:line]).to be_nil
        expect(variable_definition_node4[:fields].compact.size).to eq(2)
        expect(variable_definition_node4[:fields].fetch(:name)).to eq(:self)
        expect(variable_definition_node4[:fields].fetch(:type)).to eq(:"Proc[(Int32) -> Int32]")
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

        expect(return_value3[:kind]).to eq(:variable_definition)
        expect(return_value3[:line]).to be_nil
        expect(return_value3[:fields].compact.size).to eq(1)
        expect(return_value3[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(return_value3)).to be_empty
        expect(call_method_scope[:blocks][:body][:reachable]).to be_nil
        expect(children(call_method_scope, :body).size).to eq(1)

        expect(proc_call_node[:kind]).to eq(:proc_call)
        expect(proc_call_node[:line]).to eql(9)
        expect(proc_call_node[:fields].compact.size).to eq(3)
        expect(proc_call_node[:fields].fetch(:forwarding)).to be(true)
        expect(proc_call_node[:fields][:callees]).to match([eql(block_node.fetch(:id))])
        expect(proc_call_node[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(proc_call_node).keys).to contain_exactly(:arguments, :block)
        expect(proc_call_node[:blocks][:arguments][:reachable]).to be_nil
        expect(children(proc_call_node, :arguments).size).to eq(1)

        expect(argument_node[:kind]).to eq(:argument)
        expect(argument_node[:line]).to eql(9)
        expect(argument_node[:fields].compact).to be_empty
        expect(populated_blocks(argument_node).keys).to contain_exactly(:value)
        expect(argument_node[:blocks][:value][:reachable]).to be_nil
        expect(children(argument_node, :value).size).to eq(1)

        expect(local_variable_read_node[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node[:line]).to eql(9)
        expect(local_variable_read_node[:fields].compact.size).to eq(2)
        expect(local_variable_read_node[:fields].fetch(:variable)).to eql(return_value3.fetch(:id))
        expect(local_variable_read_node[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(local_variable_read_node)).to be_empty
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
        expect(call_method2[:fields].fetch(:return_variable)).to eql(return_value4.fetch(:id))
        expect(populated_blocks(call_method2).keys).to contain_exactly(:positional_parameters, :block_parameter, :body)
        expect(call_method2[:blocks][:positional_parameters][:reachable]).to be_nil
        expect(children(call_method2, :positional_parameters).size).to eq(1)

        expect(parameter_node2[:kind]).to eq(:parameter)
        expect(parameter_node2[:line]).to be_nil
        expect(parameter_node2[:fields].compact.size).to eq(1)
        expect(parameter_node2[:fields].fetch(:variable)).to eql(return_value5.fetch(:id))
        expect(populated_blocks(parameter_node2)).to be_empty
        expect(call_method2[:blocks][:block_parameter][:reachable]).to be_nil
        expect(children(call_method2, :block_parameter).size).to eq(1)

        expect(call_method2_block_parameter[:kind]).to eq(:parameter)
        expect(call_method2_block_parameter[:line]).to be_nil
        expect(call_method2_block_parameter[:fields].compact.size).to eq(1)
        expect(call_method2_block_parameter[:fields].fetch(:variable)).to eql(call_method2_block_definition.fetch(:id))
        expect(populated_blocks(call_method2_block_parameter)).to be_empty
        expect(children(call_method2, :body).size).to eq(1)

        expect(call_method2_scope[:kind]).to eq(:scope)
        expect(call_method2_scope[:line]).to eql(9)
        expect(call_method2_scope[:fields].compact).to be_empty
        expect(populated_blocks(call_method2_scope).keys).to contain_exactly(:variables, :body)
        expect(call_method2_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(call_method2_scope, :variables).size).to eq(4)

        expect(variable_definition_node5[:kind]).to eq(:variable_definition)
        expect(variable_definition_node5[:line]).to be_nil
        expect(variable_definition_node5[:fields].compact.size).to eq(2)
        expect(variable_definition_node5[:fields].fetch(:name)).to eq(:self)
        expect(variable_definition_node5[:fields].fetch(:type)).to eq(:"Proc[(Float) -> Int32]")
        expect(populated_blocks(variable_definition_node5)).to be_empty

        expect(return_value4[:kind]).to eq(:variable_definition)
        expect(return_value4[:line]).to be_nil
        expect(return_value4[:fields].compact.size).to eq(1)
        expect(return_value4[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(return_value4)).to be_empty

        expect(call_method2_block_definition[:kind]).to eq(:variable_definition)
        expect(call_method2_block_definition[:line]).to be_nil
        expect(call_method2_block_definition[:fields].compact.size).to eq(1)
        expect(call_method2_block_definition[:fields].fetch(:type)).to eq(:nil)
        expect(populated_blocks(call_method2_block_definition)).to be_empty

        expect(return_value5[:kind]).to eq(:variable_definition)
        expect(return_value5[:line]).to be_nil
        expect(return_value5[:fields].compact.size).to eq(1)
        expect(return_value5[:fields].fetch(:type)).to eq(:Float)
        expect(populated_blocks(return_value5)).to be_empty
        expect(call_method2_scope[:blocks][:body][:reachable]).to be_nil
        expect(children(call_method2_scope, :body).size).to eq(1)

        expect(proc_call_node2[:kind]).to eq(:proc_call)
        expect(proc_call_node2[:line]).to eql(9)
        expect(proc_call_node2[:fields].compact.size).to eq(3)
        expect(proc_call_node2[:fields].fetch(:forwarding)).to be(true)
        expect(proc_call_node2[:fields].fetch(:callees)).to match([eql(block_node2.fetch(:id))])
        expect(proc_call_node2[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(proc_call_node2).keys).to contain_exactly(:arguments, :block)
        expect(proc_call_node2[:blocks][:arguments][:reachable]).to be_nil
        expect(children(proc_call_node2, :arguments).size).to eq(1)

        expect(argument_node2[:kind]).to eq(:argument)
        expect(argument_node2[:line]).to eql(9)
        expect(argument_node2[:fields].compact).to be_empty
        expect(populated_blocks(argument_node2).keys).to contain_exactly(:value)
        expect(argument_node2[:blocks][:value][:reachable]).to be_nil
        expect(children(argument_node2, :value).size).to eq(1)

        expect(local_variable_read_node2[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node2[:line]).to eql(9)
        expect(local_variable_read_node2[:fields].compact.size).to eq(2)
        expect(local_variable_read_node2[:fields].fetch(:variable)).to eql(return_value5.fetch(:id))
        expect(local_variable_read_node2[:fields].fetch(:type)).to eq(:Float)
        expect(populated_blocks(local_variable_read_node2)).to be_empty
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

        expect(write_a[:kind]).to eq(:write)
        expect(write_a[:line]).to eql(11)
        expect(write_a[:fields].compact).to be_empty
        expect(populated_blocks(write_a).keys).to contain_exactly(:target, :value)
        expect(write_a[:blocks][:target][:reachable]).to be_nil
        expect(children(write_a, :target).size).to eq(1)

        expect(local_variable_target_node[:kind]).to eq(:local_variable_target)
        expect(local_variable_target_node[:line]).to eql(11)
        expect(local_variable_target_node[:fields].compact.size).to eq(1)
        expect(local_variable_target_node[:fields].fetch(:variable)).to eql(a_definition.fetch(:id))
        expect(populated_blocks(local_variable_target_node)).to be_empty
        expect(children(write_a, :value).size).to eq(1)

        expect(proc_call[:kind]).to eq(:call)
        expect(proc_call[:line]).to eql(11)
        expect(proc_call[:fields].compact.size).to eq(6)
        expect(proc_call[:fields].fetch(:name)).to eq(:proc)
        expect(proc_call[:fields].fetch(:safe_navigation)).to be(false)
        expect(proc_call[:fields].fetch(:forwarding)).to be(false)
        expect(proc_call[:fields].fetch(:attribute_write)).to be(false)
        expect(proc_call[:fields].fetch(:callee)).to eql(proc_method.fetch(:id))
        expect(proc_call[:fields].fetch(:type)).to eq(:"Proc[(Int32) -> Int32]")
        expect(populated_blocks(proc_call).keys).to contain_exactly(:block)
        expect(proc_call[:blocks][:block][:reachable]).to be_nil
        expect(children(proc_call, :block).size).to eq(1)

        expect(block_node[:kind]).to eq(:block)
        expect(block_node[:line]).to eql(11)
        expect(block_node[:fields].compact.size).to eq(2)
        expect(block_node[:fields].fetch(:trailing_comma)).to be(false)
        expect(block_node[:fields].fetch(:return_variable)).to eql(return_value6.fetch(:id))
        expect(populated_blocks(block_node).keys).to contain_exactly(:positional_parameters, :body)
        expect(block_node[:blocks][:positional_parameters][:reachable]).to be_nil
        expect(children(block_node, :positional_parameters).size).to eq(1)

        expect(parameter_node3[:kind]).to eq(:parameter)
        expect(parameter_node3[:line]).to eql(11)
        expect(parameter_node3[:fields].compact.size).to eq(1)
        expect(parameter_node3[:fields].fetch(:variable)).to eql(x_definition.fetch(:id))
        expect(populated_blocks(parameter_node3)).to be_empty
        expect(block_node[:blocks][:body][:reachable]).to be_nil
        expect(children(block_node, :body).size).to eq(1)

        expect(block_scope[:kind]).to eq(:scope)
        expect(block_scope[:line]).to eql(11)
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
        expect(block_scope[:blocks][:body][:reachable]).to be_nil
        expect(children(block_scope, :body).size).to eq(1)

        expect(integer_node[:kind]).to eq(:integer)
        expect(integer_node[:line]).to eql(11)
        expect(integer_node[:fields].compact.size).to eq(1)
        expect(integer_node[:fields].fetch(:value)).to eql(0)
        expect(populated_blocks(integer_node)).to be_empty

        expect(write_b[:kind]).to eq(:write)
        expect(write_b[:line]).to eql(12)
        expect(write_b[:fields].compact).to be_empty
        expect(populated_blocks(write_b).keys).to contain_exactly(:target, :value)
        expect(write_b[:blocks][:target][:reachable]).to be_nil
        expect(children(write_b, :target).size).to eq(1)

        expect(local_variable_target_node2[:kind]).to eq(:local_variable_target)
        expect(local_variable_target_node2[:line]).to eql(12)
        expect(local_variable_target_node2[:fields].compact.size).to eq(1)
        expect(local_variable_target_node2[:fields].fetch(:variable)).to eql(b_definition.fetch(:id))
        expect(populated_blocks(local_variable_target_node2)).to be_empty
        expect(children(write_b, :value).size).to eq(1)

        expect(proc_call2[:kind]).to eq(:call)
        expect(proc_call2[:line]).to eql(12)
        expect(proc_call2[:fields].compact.size).to eq(6)
        expect(proc_call2[:fields].fetch(:name)).to eq(:proc)
        expect(proc_call2[:fields].fetch(:safe_navigation)).to be(false)
        expect(proc_call2[:fields].fetch(:forwarding)).to be(false)
        expect(proc_call2[:fields].fetch(:attribute_write)).to be(false)
        expect(proc_call2[:fields].fetch(:callee)).to eql(proc_method.fetch(:id))
        expect(proc_call2[:fields].fetch(:type)).to eq(:"Proc[(Float) -> Int32]")
        expect(populated_blocks(proc_call2).keys).to contain_exactly(:block)
        expect(proc_call2[:blocks][:block][:reachable]).to be_nil
        expect(children(proc_call2, :block).size).to eq(1)

        expect(block_node2[:kind]).to eq(:block)
        expect(block_node2[:line]).to eql(12)
        expect(block_node2[:fields].compact.size).to eq(2)
        expect(block_node2[:fields].fetch(:trailing_comma)).to be(false)
        expect(block_node2[:fields].fetch(:return_variable)).to eql(return_value7.fetch(:id))
        expect(populated_blocks(block_node2).keys).to contain_exactly(:positional_parameters, :body)
        expect(block_node2[:blocks][:positional_parameters][:reachable]).to be_nil
        expect(children(block_node2, :positional_parameters).size).to eq(1)

        expect(parameter_node4[:kind]).to eq(:parameter)
        expect(parameter_node4[:line]).to eql(12)
        expect(parameter_node4[:fields].compact.size).to eq(1)
        expect(parameter_node4[:fields].fetch(:variable)).to eql(x_definition2.fetch(:id))
        expect(populated_blocks(parameter_node4)).to be_empty
        expect(block_node2[:blocks][:body][:reachable]).to be_nil
        expect(children(block_node2, :body).size).to eq(1)

        expect(block_node2_scope[:kind]).to eq(:scope)
        expect(block_node2_scope[:line]).to eql(12)
        expect(block_node2_scope[:fields].compact).to be_empty
        expect(populated_blocks(block_node2_scope).keys).to contain_exactly(:variables, :body)
        expect(block_node2_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(block_node2_scope, :variables).size).to eq(2)

        expect(x_definition2[:kind]).to eq(:variable_definition)
        expect(x_definition2[:line]).to be_nil
        expect(x_definition2[:fields].compact.size).to eq(2)
        expect(x_definition2[:fields].fetch(:name)).to eq(:x)
        expect(x_definition2[:fields].fetch(:type)).to eq(:Float)
        expect(populated_blocks(x_definition2)).to be_empty

        expect(return_value7[:kind]).to eq(:variable_definition)
        expect(return_value7[:line]).to be_nil
        expect(return_value7[:fields].compact.size).to eq(1)
        expect(return_value7[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(return_value7)).to be_empty
        expect(block_node2_scope[:blocks][:body][:reachable]).to be_nil
        expect(children(block_node2_scope, :body).size).to eq(1)

        expect(integer_node2[:kind]).to eq(:integer)
        expect(integer_node2[:line]).to eql(12)
        expect(integer_node2[:fields].compact.size).to eq(1)
        expect(integer_node2[:fields].fetch(:value)).to eql(0)
        expect(populated_blocks(integer_node2)).to be_empty

        expect(call_call[:kind]).to eq(:call)
        expect(call_call[:line]).to eql(13)
        expect(call_call[:fields].compact.size).to eq(6)
        expect(call_call[:fields].fetch(:name)).to eq(:call)
        expect(call_call[:fields].fetch(:safe_navigation)).to be(false)
        expect(call_call[:fields].fetch(:forwarding)).to be(false)
        expect(call_call[:fields].fetch(:attribute_write)).to be(false)
        expect(call_call[:fields].fetch(:callee)).to eql(call_method.fetch(:id))
        expect(call_call[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(call_call).keys).to contain_exactly(:receiver, :arguments)
        expect(call_call[:blocks][:receiver][:reachable]).to be_nil
        expect(children(call_call, :receiver).size).to eq(1)

        expect(local_variable_read_node3[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node3[:line]).to eql(13)
        expect(local_variable_read_node3[:fields].compact.size).to eq(2)
        expect(local_variable_read_node3[:fields].fetch(:variable)).to eql(a_definition.fetch(:id))
        expect(local_variable_read_node3[:fields].fetch(:type)).to eq(:"Proc[(Int32) -> Int32]")
        expect(populated_blocks(local_variable_read_node3)).to be_empty
        expect(call_call[:blocks][:arguments][:reachable]).to be_nil
        expect(children(call_call, :arguments).size).to eq(1)

        expect(argument_node3[:kind]).to eq(:argument)
        expect(argument_node3[:line]).to eql(13)
        expect(argument_node3[:fields].compact.size).to eq(1)
        expect(argument_node3[:fields].fetch(:parameter)).to eql(return_value3.fetch(:id))
        expect(populated_blocks(argument_node3).keys).to contain_exactly(:value)
        expect(argument_node3[:blocks][:value][:reachable]).to be_nil
        expect(children(argument_node3, :value).size).to eq(1)

        expect(integer_node3[:kind]).to eq(:integer)
        expect(integer_node3[:line]).to eql(13)
        expect(integer_node3[:fields].compact.size).to eq(1)
        expect(integer_node3[:fields].fetch(:value)).to eql(1)
        expect(populated_blocks(integer_node3)).to be_empty

        expect(call_call2[:kind]).to eq(:call)
        expect(call_call2[:line]).to eql(14)
        expect(call_call2[:fields].compact.size).to eq(6)
        expect(call_call2[:fields].fetch(:name)).to eq(:call)
        expect(call_call2[:fields].fetch(:safe_navigation)).to be(false)
        expect(call_call2[:fields].fetch(:forwarding)).to be(false)
        expect(call_call2[:fields].fetch(:attribute_write)).to be(false)
        expect(call_call2[:fields].fetch(:callee)).to eql(call_method2.fetch(:id))
        expect(call_call2[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(call_call2).keys).to contain_exactly(:receiver, :arguments)
        expect(call_call2[:blocks][:receiver][:reachable]).to be_nil
        expect(children(call_call2, :receiver).size).to eq(1)

        expect(local_variable_read_node4[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node4[:line]).to eql(14)
        expect(local_variable_read_node4[:fields].compact.size).to eq(2)
        expect(local_variable_read_node4[:fields].fetch(:variable)).to eql(b_definition.fetch(:id))
        expect(local_variable_read_node4[:fields].fetch(:type)).to eq(:"Proc[(Float) -> Int32]")
        expect(populated_blocks(local_variable_read_node4)).to be_empty
        expect(call_call2[:blocks][:arguments][:reachable]).to be_nil
        expect(children(call_call2, :arguments).size).to eq(1)

        expect(argument_node4[:kind]).to eq(:argument)
        expect(argument_node4[:line]).to eql(14)
        expect(argument_node4[:fields].compact.size).to eq(1)
        expect(argument_node4[:fields].fetch(:parameter)).to eql(return_value5.fetch(:id))
        expect(populated_blocks(argument_node4).keys).to contain_exactly(:value)
        expect(argument_node4[:blocks][:value][:reachable]).to be_nil
        expect(children(argument_node4, :value).size).to eq(1)

        expect(float_node[:kind]).to eq(:float)
        expect(float_node[:line]).to eql(14)
        expect(float_node[:fields].compact.size).to eq(1)
        expect(float_node[:fields].fetch(:value)).to eq("1.5")
        expect(populated_blocks(float_node)).to be_empty

        expect(write_d[:kind]).to eq(:write)
        expect(write_d[:line]).to eql(15)
        expect(write_d[:fields].compact).to be_empty
        expect(populated_blocks(write_d).keys).to contain_exactly(:target, :value)
        expect(write_d[:blocks][:target][:reachable]).to be_nil
        expect(children(write_d, :target).size).to eq(1)

        expect(local_variable_target_node3[:kind]).to eq(:local_variable_target)
        expect(local_variable_target_node3[:line]).to eql(15)
        expect(local_variable_target_node3[:fields].compact.size).to eq(1)
        expect(local_variable_target_node3[:fields].fetch(:variable)).to eql(d_definition.fetch(:id))
        expect(populated_blocks(local_variable_target_node3)).to be_empty
        expect(write_d[:blocks][:value][:reachable]).to be_nil
        expect(children(write_d, :value).size).to eq(1)

        expect(call_node[:kind]).to eq(:call)
        expect(call_node[:line]).to eql(15)
        expect(call_node[:fields].compact.size).to eq(6)
        expect(call_node[:fields].fetch(:name)).to eq(:proc)
        expect(call_node[:fields].fetch(:safe_navigation)).to be(false)
        expect(call_node[:fields].fetch(:forwarding)).to be(false)
        expect(call_node[:fields].fetch(:attribute_write)).to be(false)
        expect(call_node[:fields].fetch(:callee)).to eql(proc_method.fetch(:id))
        expect(call_node[:fields].fetch(:type)).to eq(:never)
        expect(populated_blocks(call_node)).to be_empty
      end
    end

    context "with calls that pass a Proc, nil and a received block with &" do
      let(:source) { <<~RUBY }
        #{prelude}class Object
          Primitive.builtin_def :proc, returns: Proc, parameters: {}
        end
        class Integer
          Primitive.native_def :+, function: :add_int, returns: Int, parameters: { other: Int }
          Primitive.native_def :*, function: :mul_float, returns: Float, parameters: { other: Float }
        end
        def twice = (yield 1; yield 2)
        def each_twice(&block) = twice(&block)
        f = proc { |x| x * 1.5 }
        v = twice(&f)
        w = twice(&nil)
        e = each_twice { |x| x + 1 }
        c = proc(&f)
      RUBY

      let(:object_class) { statements.fetch(2) }
      let(:object_class_scope) { children(object_class, :body).fetch(0) }
      let(:proc_method) { children(object_class_scope, :body).fetch(0) }
      let(:proc_method_scope) { children(proc_method, :body).fetch(0) }
      let(:return_value) { children(proc_method_scope, :variables).fetch(1) }
      let(:integer_class) { statements.fetch(3) }
      let(:integer_class_scope) { children(integer_class, :body).fetch(0) }
      let(:operator_method) { children(integer_class_scope, :body).fetch(0) }
      let(:operator_method_scope) { children(operator_method, :body).fetch(0) }
      let(:return_value2) { children(operator_method_scope, :variables).fetch(2) }
      let(:other_definition) { children(operator_method_scope, :variables).fetch(1) }
      let(:operator_method2) { children(integer_class_scope, :body).fetch(1) }
      let(:operator_method2_scope) { children(operator_method2, :body).fetch(0) }
      let(:return_value3) { children(operator_method2_scope, :variables).fetch(2) }
      let(:other_definition2) { children(operator_method2_scope, :variables).fetch(1) }
      let(:twice_method) { statements.fetch(4) }
      let(:twice_method_scope) { children(twice_method, :body).fetch(0) }
      let(:return_value4) { children(twice_method_scope, :variables).fetch(1) }
      let(:return_value5) { children(twice_method_scope, :variables).fetch(2) }
      let(:twice_method2) { statements.fetch(5) }
      let(:twice_method2_scope) { children(twice_method2, :body).fetch(0) }
      let(:return_value6) { children(twice_method2_scope, :variables).fetch(1) }
      let(:return_value7) { children(twice_method2_scope, :variables).fetch(2) }
      let(:write_f) { statements.fetch(8) }
      let(:proc_call) { children(write_f, :value).fetch(0) }
      let(:block_node) { children(proc_call, :block).fetch(0) }
      let(:twice_method3) { statements.fetch(6) }
      let(:twice_method3_scope) { children(twice_method3, :body).fetch(0) }
      let(:return_value8) { children(twice_method3_scope, :variables).fetch(1) }
      let(:return_value9) { children(twice_method3_scope, :variables).fetch(2) }
      let(:write_e) { statements.fetch(11) }
      let(:each_twice_call) { children(write_e, :value).fetch(0) }
      let(:block_node2) { children(each_twice_call, :block).fetch(0) }
      let(:each_twice_method) { statements.fetch(7) }
      let(:each_twice_method_scope) { children(each_twice_method, :body).fetch(0) }
      let(:return_value10) { children(each_twice_method_scope, :variables).fetch(2) }
      let(:block_definition) { children(each_twice_method_scope, :variables).fetch(1) }
      let(:f_definition) { variable_definitions.fetch(1) }
      let(:block_scope) { children(block_node, :body).fetch(0) }
      let(:return_value11) { children(block_scope, :variables).fetch(1) }
      let(:x_definition) { children(block_scope, :variables).fetch(0) }
      let(:v_definition) { variable_definitions.fetch(2) }
      let(:w_definition) { variable_definitions.fetch(3) }
      let(:e_definition) { variable_definitions.fetch(4) }
      let(:block_node2_scope) { children(block_node2, :body).fetch(0) }
      let(:return_value12) { children(block_node2_scope, :variables).fetch(1) }
      let(:x_definition2) { children(block_node2_scope, :variables).fetch(0) }
      let(:c_definition) { variable_definitions.fetch(5) }
      let(:operator_call) { children(block_scope, :body).fetch(0) }
      let(:write_v) { statements.fetch(9) }
      let(:write_w) { statements.fetch(10) }
      let(:operator_call2) { children(block_node2_scope, :body).fetch(0) }
      let(:write_c) { statements.fetch(12) }
      let(:constant_read_node) { children(object_class, :constant_path).fetch(0) }
      let(:variable_definition_node) { children(object_class_scope, :variables).fetch(0) }
      let(:variable_definition_node2) { children(proc_method_scope, :variables).fetch(0) }
      let(:constant_read_node2) { children(integer_class, :constant_path).fetch(0) }
      let(:variable_definition_node3) { children(integer_class_scope, :variables).fetch(0) }
      let(:parameter_node) { children(operator_method, :positional_parameters).fetch(0) }
      let(:variable_definition_node4) { children(operator_method_scope, :variables).fetch(0) }
      let(:parameter_node2) { children(operator_method2, :positional_parameters).fetch(0) }
      let(:variable_definition_node5) { children(operator_method2_scope, :variables).fetch(0) }
      let(:parameter_node3) { children(twice_method, :block_parameter).fetch(0) }
      let(:variable_definition_node6) { children(twice_method_scope, :variables).fetch(0) }
      let(:yield_node) { children(twice_method_scope, :body).fetch(0) }
      let(:argument_node) { children(yield_node, :arguments).fetch(0) }
      let(:integer_node) { children(argument_node, :value).fetch(0) }
      let(:yield_node2) { children(twice_method_scope, :body).fetch(1) }
      let(:argument_node2) { children(yield_node2, :arguments).fetch(0) }
      let(:integer_node2) { children(argument_node2, :value).fetch(0) }
      let(:parameter_node4) { children(twice_method2, :block_parameter).fetch(0) }
      let(:variable_definition_node7) { children(twice_method2_scope, :variables).fetch(0) }
      let(:yield_node3) { children(twice_method2_scope, :body).fetch(0) }
      let(:argument_node3) { children(yield_node3, :arguments).fetch(0) }
      let(:integer_node3) { children(argument_node3, :value).fetch(0) }
      let(:yield_node4) { children(twice_method2_scope, :body).fetch(1) }
      let(:argument_node4) { children(yield_node4, :arguments).fetch(0) }
      let(:integer_node4) { children(argument_node4, :value).fetch(0) }
      let(:parameter_node5) { children(twice_method3, :block_parameter).fetch(0) }
      let(:variable_definition_node8) { children(twice_method3_scope, :variables).fetch(0) }
      let(:yield_node5) { children(twice_method3_scope, :body).fetch(0) }
      let(:argument_node5) { children(yield_node5, :arguments).fetch(0) }
      let(:integer_node5) { children(argument_node5, :value).fetch(0) }
      let(:yield_node6) { children(twice_method3_scope, :body).fetch(1) }
      let(:argument_node6) { children(yield_node6, :arguments).fetch(0) }
      let(:integer_node6) { children(argument_node6, :value).fetch(0) }
      let(:parameter_node6) { children(each_twice_method, :block_parameter).fetch(0) }
      let(:variable_definition_node9) { children(each_twice_method_scope, :variables).fetch(0) }
      let(:call_node) { children(each_twice_method_scope, :body).fetch(0) }
      let(:block_argument_node) { children(call_node, :block).fetch(0) }
      let(:local_variable_read_node) { children(block_argument_node, :expression).fetch(0) }
      let(:local_variable_target_node) { children(write_f, :target).fetch(0) }
      let(:parameter_node7) { children(block_node, :positional_parameters).fetch(0) }
      let(:local_variable_read_node2) { children(operator_call, :receiver).fetch(0) }
      let(:argument_node7) { children(operator_call, :arguments).fetch(0) }
      let(:float_node) { children(argument_node7, :value).fetch(0) }
      let(:local_variable_target_node2) { children(write_v, :target).fetch(0) }
      let(:call_node2) { children(write_v, :value).fetch(0) }
      let(:block_argument_node2) { children(call_node2, :block).fetch(0) }
      let(:local_variable_read_node3) { children(block_argument_node2, :expression).fetch(0) }
      let(:local_variable_target_node3) { children(write_w, :target).fetch(0) }
      let(:call_node3) { children(write_w, :value).fetch(0) }
      let(:block_argument_node3) { children(call_node3, :block).fetch(0) }
      let(:nil_node) { children(block_argument_node3, :expression).fetch(0) }
      let(:local_variable_target_node4) { children(write_e, :target).fetch(0) }
      let(:parameter_node8) { children(block_node2, :positional_parameters).fetch(0) }
      let(:local_variable_read_node4) { children(operator_call2, :receiver).fetch(0) }
      let(:argument_node8) { children(operator_call2, :arguments).fetch(0) }
      let(:integer_node7) { children(argument_node8, :value).fetch(0) }
      let(:local_variable_target_node5) { children(write_c, :target).fetch(0) }
      let(:call_node4) { children(write_c, :value).fetch(0) }
      let(:block_argument_node4) { children(call_node4, :block).fetch(0) }
      let(:local_variable_read_node5) { children(block_argument_node4, :expression).fetch(0) }

      it do # rubocop:disable Metrics/BlockLength
        expect(variable_definitions.size).to eq(6)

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
        expect(f_definition[:fields].fetch(:type)).to eq(:"Proc[(Int32) -> Float]")
        expect(populated_blocks(f_definition)).to be_empty

        expect(v_definition[:kind]).to eq(:variable_definition)
        expect(v_definition[:line]).to be_nil
        expect(v_definition[:fields].compact.size).to eq(2)
        expect(v_definition[:fields].fetch(:name)).to eq(:v)
        expect(v_definition[:fields].fetch(:type)).to eq(:Float)
        expect(populated_blocks(v_definition)).to be_empty

        expect(w_definition[:kind]).to eq(:variable_definition)
        expect(w_definition[:line]).to be_nil
        expect(w_definition[:fields].compact.size).to eq(2)
        expect(w_definition[:fields].fetch(:name)).to eq(:w)
        expect(w_definition[:fields].fetch(:type)).to eq(:nil)
        expect(populated_blocks(w_definition)).to be_empty

        expect(e_definition[:kind]).to eq(:variable_definition)
        expect(e_definition[:line]).to be_nil
        expect(e_definition[:fields].compact.size).to eq(2)
        expect(e_definition[:fields].fetch(:name)).to eq(:e)
        expect(e_definition[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(e_definition)).to be_empty

        expect(c_definition[:kind]).to eq(:variable_definition)
        expect(c_definition[:line]).to be_nil
        expect(c_definition[:fields].compact.size).to eq(2)
        expect(c_definition[:fields].fetch(:name)).to eq(:c)
        expect(c_definition[:fields].fetch(:type)).to eq(:"Proc[(Int32) -> Float]")
        expect(populated_blocks(c_definition)).to be_empty
        expect(statements.drop(2).size).to eq(11)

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

        expect(integer_class[:kind]).to eq(:class)
        expect(integer_class[:line]).to eql(8)
        expect(integer_class[:fields].compact.size).to eq(1)
        expect(integer_class[:fields].fetch(:ancestors)).to eq(%i[Integer Object BasicObject])
        expect(populated_blocks(integer_class).keys).to contain_exactly(:constant_path, :body)
        expect(integer_class[:blocks][:constant_path][:reachable]).to be_nil
        expect(children(integer_class, :constant_path).size).to eq(1)

        expect(constant_read_node2[:kind]).to eq(:constant_read)
        expect(constant_read_node2[:line]).to eql(8)
        expect(constant_read_node2[:fields].compact.size).to eq(2)
        expect(constant_read_node2[:fields].fetch(:name)).to eq(:Integer)
        expect(constant_read_node2[:fields].fetch(:qualified)).to be(false)
        expect(populated_blocks(constant_read_node2)).to be_empty
        expect(children(integer_class, :body).size).to eq(1)

        expect(integer_class_scope[:kind]).to eq(:scope)
        expect(integer_class_scope[:line]).to eql(8)
        expect(integer_class_scope[:fields].compact).to be_empty
        expect(populated_blocks(integer_class_scope).keys).to contain_exactly(:variables, :body)
        expect(integer_class_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(integer_class_scope, :variables).size).to eq(1)

        expect(variable_definition_node3[:kind]).to eq(:variable_definition)
        expect(variable_definition_node3[:line]).to be_nil
        expect(variable_definition_node3[:fields].compact.size).to eq(2)
        expect(variable_definition_node3[:fields].fetch(:name)).to eq(:self)
        expect(variable_definition_node3[:fields].fetch(:type)).to eq(:"#<Class:Integer>")
        expect(populated_blocks(variable_definition_node3)).to be_empty
        expect(children(integer_class_scope, :body).size).to eq(2)

        expect(operator_method[:kind]).to eq(:method_definition)
        expect(operator_method[:line]).to eql(9)
        expect(operator_method[:fields].compact.size).to eq(5)
        expect(operator_method[:fields].fetch(:name)).to eq(:+)
        expect(operator_method[:fields].fetch(:kind)).to eq(:native_def)
        expect(operator_method[:fields].fetch(:function)).to eq(:add_int)
        expect(operator_method[:fields].fetch(:forwarding)).to be(false)
        expect(operator_method[:fields].fetch(:return_variable)).to eql(return_value2.fetch(:id))
        expect(populated_blocks(operator_method).keys).to contain_exactly(:positional_parameters, :body)
        expect(operator_method[:blocks][:positional_parameters][:reachable]).to be_nil
        expect(children(operator_method, :positional_parameters).size).to eq(1)

        expect(parameter_node[:kind]).to eq(:parameter)
        expect(parameter_node[:line]).to eql(9)
        expect(parameter_node[:fields].compact.size).to eq(1)
        expect(parameter_node[:fields].fetch(:variable)).to eql(other_definition.fetch(:id))
        expect(populated_blocks(parameter_node)).to be_empty
        expect(operator_method[:blocks][:body][:reachable]).to be_nil
        expect(children(operator_method, :body).size).to eq(1)

        expect(operator_method_scope[:kind]).to eq(:scope)
        expect(operator_method_scope[:line]).to eql(9)
        expect(operator_method_scope[:fields].compact).to be_empty
        expect(populated_blocks(operator_method_scope).keys).to contain_exactly(:variables)
        expect(operator_method_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(operator_method_scope, :variables).size).to eq(3)

        expect(variable_definition_node4[:kind]).to eq(:variable_definition)
        expect(variable_definition_node4[:line]).to be_nil
        expect(variable_definition_node4[:fields].compact.size).to eq(1)
        expect(variable_definition_node4[:fields].fetch(:name)).to eq(:self)
        expect(populated_blocks(variable_definition_node4)).to be_empty

        expect(other_definition[:kind]).to eq(:variable_definition)
        expect(other_definition[:line]).to be_nil
        expect(other_definition[:fields].compact.size).to eq(2)
        expect(other_definition[:fields].fetch(:name)).to eq(:other)
        expect(other_definition[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(other_definition)).to be_empty

        expect(return_value2[:kind]).to eq(:variable_definition)
        expect(return_value2[:line]).to be_nil
        expect(return_value2[:fields].compact.size).to eq(1)
        expect(return_value2[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(return_value2)).to be_empty

        expect(operator_method2[:kind]).to eq(:method_definition)
        expect(operator_method2[:line]).to eql(10)
        expect(operator_method2[:fields].compact.size).to eq(5)
        expect(operator_method2[:fields].fetch(:name)).to eq(:*)
        expect(operator_method2[:fields].fetch(:kind)).to eq(:native_def)
        expect(operator_method2[:fields].fetch(:function)).to eq(:mul_float)
        expect(operator_method2[:fields].fetch(:forwarding)).to be(false)
        expect(operator_method2[:fields].fetch(:return_variable)).to eql(return_value3.fetch(:id))
        expect(populated_blocks(operator_method2).keys).to contain_exactly(:positional_parameters, :body)
        expect(operator_method2[:blocks][:positional_parameters][:reachable]).to be_nil
        expect(children(operator_method2, :positional_parameters).size).to eq(1)

        expect(parameter_node2[:kind]).to eq(:parameter)
        expect(parameter_node2[:line]).to eql(10)
        expect(parameter_node2[:fields].compact.size).to eq(1)
        expect(parameter_node2[:fields].fetch(:variable)).to eql(other_definition2.fetch(:id))
        expect(populated_blocks(parameter_node2)).to be_empty
        expect(operator_method2[:blocks][:body][:reachable]).to be_nil
        expect(children(operator_method2, :body).size).to eq(1)

        expect(operator_method2_scope[:kind]).to eq(:scope)
        expect(operator_method2_scope[:line]).to eql(10)
        expect(operator_method2_scope[:fields].compact).to be_empty
        expect(populated_blocks(operator_method2_scope).keys).to contain_exactly(:variables)
        expect(operator_method2_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(operator_method2_scope, :variables).size).to eq(3)

        expect(variable_definition_node5[:kind]).to eq(:variable_definition)
        expect(variable_definition_node5[:line]).to be_nil
        expect(variable_definition_node5[:fields].compact.size).to eq(1)
        expect(variable_definition_node5[:fields].fetch(:name)).to eq(:self)
        expect(populated_blocks(variable_definition_node5)).to be_empty

        expect(other_definition2[:kind]).to eq(:variable_definition)
        expect(other_definition2[:line]).to be_nil
        expect(other_definition2[:fields].compact.size).to eq(2)
        expect(other_definition2[:fields].fetch(:name)).to eq(:other)
        expect(other_definition2[:fields].fetch(:type)).to eq(:Float)
        expect(populated_blocks(other_definition2)).to be_empty

        expect(return_value3[:kind]).to eq(:variable_definition)
        expect(return_value3[:line]).to be_nil
        expect(return_value3[:fields].compact.size).to eq(1)
        expect(return_value3[:fields].fetch(:type)).to eq(:Float)
        expect(populated_blocks(return_value3)).to be_empty

        expect(twice_method[:kind]).to eq(:method_definition)
        expect(twice_method[:line]).to eql(12)
        expect(twice_method[:fields].compact.size).to eq(4)
        expect(twice_method[:fields].fetch(:name)).to eq(:twice)
        expect(twice_method[:fields].fetch(:kind)).to eq(:def)
        expect(twice_method[:fields].fetch(:forwarding)).to be(false)
        expect(twice_method[:fields].fetch(:return_variable)).to eql(return_value4.fetch(:id))
        expect(populated_blocks(twice_method).keys).to contain_exactly(:block_parameter, :body)
        expect(twice_method[:blocks][:block_parameter][:reachable]).to be_nil
        expect(children(twice_method, :block_parameter).size).to eq(1)

        expect(parameter_node3[:kind]).to eq(:parameter)
        expect(parameter_node3[:line]).to be_nil
        expect(parameter_node3[:fields].compact.size).to eq(1)
        expect(parameter_node3[:fields].fetch(:variable)).to eql(return_value5.fetch(:id))
        expect(populated_blocks(parameter_node3)).to be_empty
        expect(children(twice_method, :body).size).to eq(1)

        expect(twice_method_scope[:kind]).to eq(:scope)
        expect(twice_method_scope[:line]).to eql(12)
        expect(twice_method_scope[:fields].compact).to be_empty
        expect(populated_blocks(twice_method_scope).keys).to contain_exactly(:variables, :body)
        expect(twice_method_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(twice_method_scope, :variables).size).to eq(3)

        expect(variable_definition_node6[:kind]).to eq(:variable_definition)
        expect(variable_definition_node6[:line]).to be_nil
        expect(variable_definition_node6[:fields].compact.size).to eq(2)
        expect(variable_definition_node6[:fields].fetch(:name)).to eq(:self)
        expect(variable_definition_node6[:fields].fetch(:type)).to eq(:Object)
        expect(populated_blocks(variable_definition_node6)).to be_empty

        expect(return_value4[:kind]).to eq(:variable_definition)
        expect(return_value4[:line]).to be_nil
        expect(return_value4[:fields].compact.size).to eq(1)
        expect(return_value4[:fields].fetch(:type)).to eq(:never)
        expect(populated_blocks(return_value4)).to be_empty

        expect(return_value5[:kind]).to eq(:variable_definition)
        expect(return_value5[:line]).to be_nil
        expect(return_value5[:fields].compact.size).to eq(1)
        expect(return_value5[:fields].fetch(:type)).to eq(:nil)
        expect(populated_blocks(return_value5)).to be_empty
        expect(children(twice_method_scope, :body).size).to eq(2)

        expect(yield_node[:kind]).to eq(:yield)
        expect(yield_node[:line]).to eql(12)
        expect(yield_node[:fields].compact.size).to eq(3)
        expect(yield_node[:fields].fetch(:block_parameter)).to eql(return_value5.fetch(:id))
        expect(yield_node[:fields].fetch(:callees)).to be_empty
        expect(yield_node[:fields].fetch(:type)).to eq(:never)
        expect(populated_blocks(yield_node).keys).to contain_exactly(:arguments)
        expect(yield_node[:blocks][:arguments][:reachable]).to be_nil
        expect(children(yield_node, :arguments).size).to eq(1)

        expect(argument_node[:kind]).to eq(:argument)
        expect(argument_node[:line]).to eql(12)
        expect(argument_node[:fields].compact).to be_empty
        expect(populated_blocks(argument_node).keys).to contain_exactly(:value)
        expect(argument_node[:blocks][:value][:reachable]).to be_nil
        expect(children(argument_node, :value).size).to eq(1)

        expect(integer_node[:kind]).to eq(:integer)
        expect(integer_node[:line]).to eql(12)
        expect(integer_node[:fields].compact.size).to eq(1)
        expect(integer_node[:fields].fetch(:value)).to eql(1)
        expect(populated_blocks(integer_node)).to be_empty

        expect(yield_node2[:kind]).to eq(:yield)
        expect(yield_node2[:line]).to eql(12)
        expect(yield_node2[:fields].compact.size).to eq(3)
        expect(yield_node2[:fields].fetch(:block_parameter)).to eql(return_value5.fetch(:id))
        expect(yield_node2[:fields].fetch(:callees)).to be_empty
        expect(yield_node2[:fields].fetch(:type)).to eq(:never)
        expect(populated_blocks(yield_node2).keys).to contain_exactly(:arguments)
        expect(yield_node2[:blocks][:arguments][:reachable]).to be_nil
        expect(children(yield_node2, :arguments).size).to eq(1)

        expect(argument_node2[:kind]).to eq(:argument)
        expect(argument_node2[:line]).to eql(12)
        expect(argument_node2[:fields].compact).to be_empty
        expect(populated_blocks(argument_node2).keys).to contain_exactly(:value)
        expect(argument_node2[:blocks][:value][:reachable]).to be_nil
        expect(children(argument_node2, :value).size).to eq(1)

        expect(integer_node2[:kind]).to eq(:integer)
        expect(integer_node2[:line]).to eql(12)
        expect(integer_node2[:fields].compact.size).to eq(1)
        expect(integer_node2[:fields].fetch(:value)).to eql(2)
        expect(populated_blocks(integer_node2)).to be_empty

        expect(twice_method2[:kind]).to eq(:method_definition)
        expect(twice_method2[:line]).to eql(12)
        expect(twice_method2[:fields].compact.size).to eq(4)
        expect(twice_method2[:fields].fetch(:name)).to eq(:twice)
        expect(twice_method2[:fields].fetch(:kind)).to eq(:def)
        expect(twice_method2[:fields].fetch(:forwarding)).to be(false)
        expect(twice_method2[:fields].fetch(:return_variable)).to eql(return_value6.fetch(:id))
        expect(populated_blocks(twice_method2).keys).to contain_exactly(:block_parameter, :body)
        expect(twice_method2[:blocks][:block_parameter][:reachable]).to be_nil
        expect(children(twice_method2, :block_parameter).size).to eq(1)

        expect(parameter_node4[:kind]).to eq(:parameter)
        expect(parameter_node4[:line]).to be_nil
        expect(parameter_node4[:fields].compact.size).to eq(1)
        expect(parameter_node4[:fields].fetch(:variable)).to eql(return_value7.fetch(:id))
        expect(populated_blocks(parameter_node4)).to be_empty
        expect(children(twice_method2, :body).size).to eq(1)

        expect(twice_method2_scope[:kind]).to eq(:scope)
        expect(twice_method2_scope[:line]).to eql(12)
        expect(twice_method2_scope[:fields].compact).to be_empty
        expect(populated_blocks(twice_method2_scope).keys).to contain_exactly(:variables, :body)
        expect(twice_method2_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(twice_method2_scope, :variables).size).to eq(3)

        expect(variable_definition_node7[:kind]).to eq(:variable_definition)
        expect(variable_definition_node7[:line]).to be_nil
        expect(variable_definition_node7[:fields].compact.size).to eq(2)
        expect(variable_definition_node7[:fields].fetch(:name)).to eq(:self)
        expect(variable_definition_node7[:fields].fetch(:type)).to eq(:Object)
        expect(populated_blocks(variable_definition_node7)).to be_empty

        expect(return_value6[:kind]).to eq(:variable_definition)
        expect(return_value6[:line]).to be_nil
        expect(return_value6[:fields].compact.size).to eq(1)
        expect(return_value6[:fields].fetch(:type)).to eq(:Float)
        expect(populated_blocks(return_value6)).to be_empty

        expect(return_value7[:kind]).to eq(:variable_definition)
        expect(return_value7[:line]).to be_nil
        expect(return_value7[:fields].compact.size).to eq(1)
        expect(return_value7[:fields].fetch(:type)).to eq(:"Proc[(Int32) -> Float]")
        expect(populated_blocks(return_value7)).to be_empty
        expect(children(twice_method2_scope, :body).size).to eq(2)

        expect(yield_node3[:kind]).to eq(:yield)
        expect(yield_node3[:line]).to eql(12)
        expect(yield_node3[:fields].compact.size).to eq(3)
        expect(yield_node3[:fields].fetch(:block_parameter)).to eql(return_value7.fetch(:id))
        expect(yield_node3[:fields].fetch(:callees)).to match([eql(block_node.fetch(:id))])
        expect(yield_node3[:fields].fetch(:type)).to eq(:Float)
        expect(populated_blocks(yield_node3).keys).to contain_exactly(:arguments)
        expect(yield_node3[:blocks][:arguments][:reachable]).to be_nil
        expect(children(yield_node3, :arguments).size).to eq(1)

        expect(argument_node3[:kind]).to eq(:argument)
        expect(argument_node3[:line]).to eql(12)
        expect(argument_node3[:fields].compact).to be_empty
        expect(populated_blocks(argument_node3).keys).to contain_exactly(:value)
        expect(argument_node3[:blocks][:value][:reachable]).to be_nil
        expect(children(argument_node3, :value).size).to eq(1)

        expect(integer_node3[:kind]).to eq(:integer)
        expect(integer_node3[:line]).to eql(12)
        expect(integer_node3[:fields].compact.size).to eq(1)
        expect(integer_node3[:fields].fetch(:value)).to eql(1)
        expect(populated_blocks(integer_node3)).to be_empty

        expect(yield_node4[:kind]).to eq(:yield)
        expect(yield_node4[:line]).to eql(12)
        expect(yield_node4[:fields].compact.size).to eq(3)
        expect(yield_node4[:fields].fetch(:block_parameter)).to eql(return_value7.fetch(:id))
        expect(yield_node4[:fields].fetch(:callees)).to match([eql(block_node.fetch(:id))])
        expect(yield_node4[:fields].fetch(:type)).to eq(:Float)
        expect(populated_blocks(yield_node4).keys).to contain_exactly(:arguments)
        expect(yield_node4[:blocks][:arguments][:reachable]).to be_nil
        expect(children(yield_node4, :arguments).size).to eq(1)

        expect(argument_node4[:kind]).to eq(:argument)
        expect(argument_node4[:line]).to eql(12)
        expect(argument_node4[:fields].compact).to be_empty
        expect(populated_blocks(argument_node4).keys).to contain_exactly(:value)
        expect(argument_node4[:blocks][:value][:reachable]).to be_nil
        expect(children(argument_node4, :value).size).to eq(1)

        expect(integer_node4[:kind]).to eq(:integer)
        expect(integer_node4[:line]).to eql(12)
        expect(integer_node4[:fields].compact.size).to eq(1)
        expect(integer_node4[:fields].fetch(:value)).to eql(2)
        expect(populated_blocks(integer_node4)).to be_empty

        expect(twice_method3[:kind]).to eq(:method_definition)
        expect(twice_method3[:line]).to eql(12)
        expect(twice_method3[:fields].compact.size).to eq(4)
        expect(twice_method3[:fields].fetch(:name)).to eq(:twice)
        expect(twice_method3[:fields].fetch(:kind)).to eq(:def)
        expect(twice_method3[:fields].fetch(:forwarding)).to be(false)
        expect(twice_method3[:fields].fetch(:return_variable)).to eql(return_value8.fetch(:id))
        expect(populated_blocks(twice_method3).keys).to contain_exactly(:block_parameter, :body)
        expect(twice_method3[:blocks][:block_parameter][:reachable]).to be_nil
        expect(children(twice_method3, :block_parameter).size).to eq(1)

        expect(parameter_node5[:kind]).to eq(:parameter)
        expect(parameter_node5[:line]).to be_nil
        expect(parameter_node5[:fields].compact.size).to eq(1)
        expect(parameter_node5[:fields].fetch(:variable)).to eql(return_value9.fetch(:id))
        expect(populated_blocks(parameter_node5)).to be_empty
        expect(children(twice_method3, :body).size).to eq(1)

        expect(twice_method3_scope[:kind]).to eq(:scope)
        expect(twice_method3_scope[:line]).to eql(12)
        expect(twice_method3_scope[:fields].compact).to be_empty
        expect(populated_blocks(twice_method3_scope).keys).to contain_exactly(:variables, :body)
        expect(twice_method3_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(twice_method3_scope, :variables).size).to eq(3)

        expect(variable_definition_node8[:kind]).to eq(:variable_definition)
        expect(variable_definition_node8[:line]).to be_nil
        expect(variable_definition_node8[:fields].compact.size).to eq(2)
        expect(variable_definition_node8[:fields].fetch(:name)).to eq(:self)
        expect(variable_definition_node8[:fields].fetch(:type)).to eq(:Object)
        expect(populated_blocks(variable_definition_node8)).to be_empty

        expect(return_value8[:kind]).to eq(:variable_definition)
        expect(return_value8[:line]).to be_nil
        expect(return_value8[:fields].compact.size).to eq(1)
        expect(return_value8[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(return_value8)).to be_empty

        expect(return_value9[:kind]).to eq(:variable_definition)
        expect(return_value9[:line]).to be_nil
        expect(return_value9[:fields].compact.size).to eq(1)
        expect(return_value9[:fields].fetch(:type)).to eq(:"Proc[(Int32) -> Int32]")
        expect(populated_blocks(return_value9)).to be_empty
        expect(children(twice_method3_scope, :body).size).to eq(2)

        expect(yield_node5[:kind]).to eq(:yield)
        expect(yield_node5[:line]).to eql(12)
        expect(yield_node5[:fields].compact.size).to eq(3)
        expect(yield_node5[:fields].fetch(:block_parameter)).to eql(return_value9.fetch(:id))
        expect(yield_node5[:fields].fetch(:callees)).to match([eql(block_node2.fetch(:id))])
        expect(yield_node5[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(yield_node5).keys).to contain_exactly(:arguments)
        expect(yield_node5[:blocks][:arguments][:reachable]).to be_nil
        expect(children(yield_node5, :arguments).size).to eq(1)

        expect(argument_node5[:kind]).to eq(:argument)
        expect(argument_node5[:line]).to eql(12)
        expect(argument_node5[:fields].compact).to be_empty
        expect(populated_blocks(argument_node5).keys).to contain_exactly(:value)
        expect(argument_node5[:blocks][:value][:reachable]).to be_nil
        expect(children(argument_node5, :value).size).to eq(1)

        expect(integer_node5[:kind]).to eq(:integer)
        expect(integer_node5[:line]).to eql(12)
        expect(integer_node5[:fields].compact.size).to eq(1)
        expect(integer_node5[:fields].fetch(:value)).to eql(1)
        expect(populated_blocks(integer_node5)).to be_empty

        expect(yield_node6[:kind]).to eq(:yield)
        expect(yield_node6[:line]).to eql(12)
        expect(yield_node6[:fields].compact.size).to eq(3)
        expect(yield_node6[:fields].fetch(:block_parameter)).to eql(return_value9.fetch(:id))
        expect(yield_node6[:fields].fetch(:callees)).to match([eql(block_node2.fetch(:id))])
        expect(yield_node6[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(yield_node6).keys).to contain_exactly(:arguments)
        expect(yield_node6[:blocks][:arguments][:reachable]).to be_nil
        expect(children(yield_node6, :arguments).size).to eq(1)

        expect(argument_node6[:kind]).to eq(:argument)
        expect(argument_node6[:line]).to eql(12)
        expect(argument_node6[:fields].compact).to be_empty
        expect(populated_blocks(argument_node6).keys).to contain_exactly(:value)
        expect(argument_node6[:blocks][:value][:reachable]).to be_nil
        expect(children(argument_node6, :value).size).to eq(1)

        expect(integer_node6[:kind]).to eq(:integer)
        expect(integer_node6[:line]).to eql(12)
        expect(integer_node6[:fields].compact.size).to eq(1)
        expect(integer_node6[:fields].fetch(:value)).to eql(2)
        expect(populated_blocks(integer_node6)).to be_empty

        expect(each_twice_method[:kind]).to eq(:method_definition)
        expect(each_twice_method[:line]).to eql(13)
        expect(each_twice_method[:fields].compact.size).to eq(4)
        expect(each_twice_method[:fields].fetch(:name)).to eq(:each_twice)
        expect(each_twice_method[:fields].fetch(:kind)).to eq(:def)
        expect(each_twice_method[:fields].fetch(:forwarding)).to be(false)
        expect(each_twice_method[:fields].fetch(:return_variable)).to eql(return_value10.fetch(:id))
        expect(populated_blocks(each_twice_method).keys).to contain_exactly(:block_parameter, :body)
        expect(each_twice_method[:blocks][:block_parameter][:reachable]).to be_nil
        expect(children(each_twice_method, :block_parameter).size).to eq(1)

        expect(parameter_node6[:kind]).to eq(:parameter)
        expect(parameter_node6[:line]).to eql(13)
        expect(parameter_node6[:fields].compact.size).to eq(1)
        expect(parameter_node6[:fields].fetch(:variable)).to eql(block_definition.fetch(:id))
        expect(populated_blocks(parameter_node6)).to be_empty
        expect(children(each_twice_method, :body).size).to eq(1)

        expect(each_twice_method_scope[:kind]).to eq(:scope)
        expect(each_twice_method_scope[:line]).to eql(13)
        expect(each_twice_method_scope[:fields].compact).to be_empty
        expect(populated_blocks(each_twice_method_scope).keys).to contain_exactly(:variables, :body)
        expect(each_twice_method_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(each_twice_method_scope, :variables).size).to eq(3)

        expect(variable_definition_node9[:kind]).to eq(:variable_definition)
        expect(variable_definition_node9[:line]).to be_nil
        expect(variable_definition_node9[:fields].compact.size).to eq(2)
        expect(variable_definition_node9[:fields].fetch(:name)).to eq(:self)
        expect(variable_definition_node9[:fields].fetch(:type)).to eq(:Object)
        expect(populated_blocks(variable_definition_node9)).to be_empty

        expect(block_definition[:kind]).to eq(:variable_definition)
        expect(block_definition[:line]).to be_nil
        expect(block_definition[:fields].compact.size).to eq(2)
        expect(block_definition[:fields].fetch(:name)).to eq(:block)
        expect(block_definition[:fields].fetch(:type)).to eq(:"Proc[(Int32) -> Int32]")
        expect(populated_blocks(block_definition)).to be_empty

        expect(return_value10[:kind]).to eq(:variable_definition)
        expect(return_value10[:line]).to be_nil
        expect(return_value10[:fields].compact.size).to eq(1)
        expect(return_value10[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(return_value10)).to be_empty
        expect(children(each_twice_method_scope, :body).size).to eq(1)

        expect(call_node[:kind]).to eq(:call)
        expect(call_node[:line]).to eql(13)
        expect(call_node[:fields].compact.size).to eq(6)
        expect(call_node[:fields].fetch(:name)).to eq(:twice)
        expect(call_node[:fields].fetch(:safe_navigation)).to be(false)
        expect(call_node[:fields].fetch(:forwarding)).to be(false)
        expect(call_node[:fields].fetch(:attribute_write)).to be(false)
        expect(call_node[:fields].fetch(:callee)).to eql(twice_method3.fetch(:id))
        expect(call_node[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(call_node).keys).to contain_exactly(:block)
        expect(call_node[:blocks][:block][:reachable]).to be_nil
        expect(children(call_node, :block).size).to eq(1)

        expect(block_argument_node[:kind]).to eq(:block_argument)
        expect(block_argument_node[:line]).to eql(13)
        expect(block_argument_node[:fields].compact).to be_empty
        expect(populated_blocks(block_argument_node).keys).to contain_exactly(:expression)
        expect(block_argument_node[:blocks][:expression][:reachable]).to be_nil
        expect(children(block_argument_node, :expression).size).to eq(1)

        expect(local_variable_read_node[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node[:line]).to eql(13)
        expect(local_variable_read_node[:fields].compact.size).to eq(2)
        expect(local_variable_read_node[:fields].fetch(:variable)).to eql(block_definition.fetch(:id))
        expect(local_variable_read_node[:fields].fetch(:type)).to eq(:"Proc[(Int32) -> Int32]")
        expect(populated_blocks(local_variable_read_node)).to be_empty

        expect(write_f[:kind]).to eq(:write)
        expect(write_f[:line]).to eql(14)
        expect(write_f[:fields].compact).to be_empty
        expect(populated_blocks(write_f).keys).to contain_exactly(:target, :value)
        expect(write_f[:blocks][:target][:reachable]).to be_nil
        expect(children(write_f, :target).size).to eq(1)

        expect(local_variable_target_node[:kind]).to eq(:local_variable_target)
        expect(local_variable_target_node[:line]).to eql(14)
        expect(local_variable_target_node[:fields].compact.size).to eq(1)
        expect(local_variable_target_node[:fields].fetch(:variable)).to eql(f_definition.fetch(:id))
        expect(populated_blocks(local_variable_target_node)).to be_empty
        expect(children(write_f, :value).size).to eq(1)

        expect(proc_call[:kind]).to eq(:call)
        expect(proc_call[:line]).to eql(14)
        expect(proc_call[:fields].compact.size).to eq(6)
        expect(proc_call[:fields].fetch(:name)).to eq(:proc)
        expect(proc_call[:fields].fetch(:safe_navigation)).to be(false)
        expect(proc_call[:fields].fetch(:forwarding)).to be(false)
        expect(proc_call[:fields].fetch(:attribute_write)).to be(false)
        expect(proc_call[:fields].fetch(:callee)).to eql(proc_method.fetch(:id))
        expect(proc_call[:fields].fetch(:type)).to eq(:"Proc[(Int32) -> Float]")
        expect(populated_blocks(proc_call).keys).to contain_exactly(:block)
        expect(children(proc_call, :block).size).to eq(1)

        expect(block_node[:kind]).to eq(:block)
        expect(block_node[:line]).to eql(14)
        expect(block_node[:fields].compact.size).to eq(2)
        expect(block_node[:fields].fetch(:trailing_comma)).to be(false)
        expect(block_node[:fields].fetch(:return_variable)).to eql(return_value11.fetch(:id))
        expect(populated_blocks(block_node).keys).to contain_exactly(:positional_parameters, :body)
        expect(block_node[:blocks][:positional_parameters][:reachable]).to be_nil
        expect(children(block_node, :positional_parameters).size).to eq(1)

        expect(parameter_node7[:kind]).to eq(:parameter)
        expect(parameter_node7[:line]).to eql(14)
        expect(parameter_node7[:fields].compact.size).to eq(1)
        expect(parameter_node7[:fields].fetch(:variable)).to eql(x_definition.fetch(:id))
        expect(populated_blocks(parameter_node7)).to be_empty
        expect(children(block_node, :body).size).to eq(1)

        expect(block_scope[:kind]).to eq(:scope)
        expect(block_scope[:line]).to eql(14)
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

        expect(return_value11[:kind]).to eq(:variable_definition)
        expect(return_value11[:line]).to be_nil
        expect(return_value11[:fields].compact.size).to eq(1)
        expect(return_value11[:fields].fetch(:type)).to eq(:Float)
        expect(populated_blocks(return_value11)).to be_empty
        expect(children(block_scope, :body).size).to eq(1)

        expect(operator_call[:kind]).to eq(:call)
        expect(operator_call[:line]).to eql(14)
        expect(operator_call[:fields].compact.size).to eq(6)
        expect(operator_call[:fields].fetch(:name)).to eq(:*)
        expect(operator_call[:fields].fetch(:safe_navigation)).to be(false)
        expect(operator_call[:fields].fetch(:forwarding)).to be(false)
        expect(operator_call[:fields].fetch(:attribute_write)).to be(false)
        expect(operator_call[:fields].fetch(:callee)).to eql(operator_method2.fetch(:id))
        expect(operator_call[:fields].fetch(:type)).to eq(:Float)
        expect(populated_blocks(operator_call).keys).to contain_exactly(:receiver, :arguments)
        expect(operator_call[:blocks][:receiver][:reachable]).to be_nil
        expect(children(operator_call, :receiver).size).to eq(1)

        expect(local_variable_read_node2[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node2[:line]).to eql(14)
        expect(local_variable_read_node2[:fields].compact.size).to eq(2)
        expect(local_variable_read_node2[:fields].fetch(:variable)).to eql(x_definition.fetch(:id))
        expect(local_variable_read_node2[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(local_variable_read_node2)).to be_empty
        expect(operator_call[:blocks][:arguments][:reachable]).to be_nil
        expect(children(operator_call, :arguments).size).to eq(1)

        expect(argument_node7[:kind]).to eq(:argument)
        expect(argument_node7[:line]).to eql(14)
        expect(argument_node7[:fields].compact.size).to eq(1)
        expect(argument_node7[:fields].fetch(:parameter)).to eql(other_definition2.fetch(:id))
        expect(populated_blocks(argument_node7).keys).to contain_exactly(:value)
        expect(argument_node7[:blocks][:value][:reachable]).to be_nil
        expect(children(argument_node7, :value).size).to eq(1)

        expect(float_node[:kind]).to eq(:float)
        expect(float_node[:line]).to eql(14)
        expect(float_node[:fields].compact.size).to eq(1)
        expect(float_node[:fields].fetch(:value)).to eq("1.5")
        expect(populated_blocks(float_node)).to be_empty

        expect(write_v[:kind]).to eq(:write)
        expect(write_v[:line]).to eql(15)
        expect(write_v[:fields].compact).to be_empty
        expect(populated_blocks(write_v).keys).to contain_exactly(:target, :value)
        expect(write_v[:blocks][:target][:reachable]).to be_nil
        expect(children(write_v, :target).size).to eq(1)

        expect(local_variable_target_node2[:kind]).to eq(:local_variable_target)
        expect(local_variable_target_node2[:line]).to eql(15)
        expect(local_variable_target_node2[:fields].compact.size).to eq(1)
        expect(local_variable_target_node2[:fields].fetch(:variable)).to eql(v_definition.fetch(:id))
        expect(populated_blocks(local_variable_target_node2)).to be_empty
        expect(children(write_v, :value).size).to eq(1)

        expect(call_node2[:kind]).to eq(:call)
        expect(call_node2[:line]).to eql(15)
        expect(call_node2[:fields].compact.size).to eq(6)
        expect(call_node2[:fields].fetch(:name)).to eq(:twice)
        expect(call_node2[:fields].fetch(:safe_navigation)).to be(false)
        expect(call_node2[:fields].fetch(:forwarding)).to be(false)
        expect(call_node2[:fields].fetch(:attribute_write)).to be(false)
        expect(call_node2[:fields].fetch(:callee)).to eql(twice_method2.fetch(:id))
        expect(call_node2[:fields].fetch(:type)).to eq(:Float)
        expect(populated_blocks(call_node2).keys).to contain_exactly(:block)
        expect(call_node2[:blocks][:block][:reachable]).to be_nil
        expect(children(call_node2, :block).size).to eq(1)

        expect(block_argument_node2[:kind]).to eq(:block_argument)
        expect(block_argument_node2[:line]).to eql(15)
        expect(block_argument_node2[:fields].compact).to be_empty
        expect(populated_blocks(block_argument_node2).keys).to contain_exactly(:expression)
        expect(block_argument_node2[:blocks][:expression][:reachable]).to be_nil
        expect(children(block_argument_node2, :expression).size).to eq(1)

        expect(local_variable_read_node3[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node3[:line]).to eql(15)
        expect(local_variable_read_node3[:fields].compact.size).to eq(2)
        expect(local_variable_read_node3[:fields].fetch(:variable)).to eql(f_definition.fetch(:id))
        expect(local_variable_read_node3[:fields].fetch(:type)).to eq(:"Proc[(Int32) -> Float]")
        expect(populated_blocks(local_variable_read_node3)).to be_empty

        expect(write_w[:kind]).to eq(:write)
        expect(write_w[:line]).to eql(16)
        expect(write_w[:fields].compact).to be_empty
        expect(populated_blocks(write_w).keys).to contain_exactly(:target, :value)
        expect(write_w[:blocks][:target][:reachable]).to be_nil
        expect(children(write_w, :target).size).to eq(1)

        expect(local_variable_target_node3[:kind]).to eq(:local_variable_target)
        expect(local_variable_target_node3[:line]).to eql(16)
        expect(local_variable_target_node3[:fields].compact.size).to eq(1)
        expect(local_variable_target_node3[:fields].fetch(:variable)).to eql(w_definition.fetch(:id))
        expect(populated_blocks(local_variable_target_node3)).to be_empty
        expect(write_w[:blocks][:value][:reachable]).to be_nil
        expect(children(write_w, :value).size).to eq(1)

        expect(call_node3[:kind]).to eq(:call)
        expect(call_node3[:line]).to eql(16)
        expect(call_node3[:fields].compact.size).to eq(6)
        expect(call_node3[:fields].fetch(:name)).to eq(:twice)
        expect(call_node3[:fields].fetch(:safe_navigation)).to be(false)
        expect(call_node3[:fields].fetch(:forwarding)).to be(false)
        expect(call_node3[:fields].fetch(:attribute_write)).to be(false)
        expect(call_node3[:fields].fetch(:callee)).to eql(twice_method.fetch(:id))
        expect(call_node3[:fields].fetch(:type)).to eq(:never)
        expect(populated_blocks(call_node3).keys).to contain_exactly(:block)
        expect(call_node3[:blocks][:block][:reachable]).to be_nil
        expect(children(call_node3, :block).size).to eq(1)

        expect(block_argument_node3[:kind]).to eq(:block_argument)
        expect(block_argument_node3[:line]).to eql(16)
        expect(block_argument_node3[:fields].compact).to be_empty
        expect(populated_blocks(block_argument_node3).keys).to contain_exactly(:expression)
        expect(block_argument_node3[:blocks][:expression][:reachable]).to be_nil
        expect(children(block_argument_node3, :expression).size).to eq(1)

        expect(nil_node[:kind]).to eq(:nil)
        expect(nil_node[:line]).to eql(16)
        expect(nil_node[:fields].compact).to be_empty
        expect(populated_blocks(nil_node)).to be_empty

        expect(write_e[:kind]).to eq(:write)
        expect(write_e[:line]).to eql(17)
        expect(write_e[:fields].compact).to be_empty
        expect(populated_blocks(write_e).keys).to contain_exactly(:target, :value)
        expect(write_e[:blocks][:target][:reachable]).to be_nil
        expect(children(write_e, :target).size).to eq(1)

        expect(local_variable_target_node4[:kind]).to eq(:local_variable_target)
        expect(local_variable_target_node4[:line]).to eql(17)
        expect(local_variable_target_node4[:fields].compact.size).to eq(1)
        expect(local_variable_target_node4[:fields].fetch(:variable)).to eql(e_definition.fetch(:id))
        expect(populated_blocks(local_variable_target_node4)).to be_empty
        expect(children(write_e, :value).size).to eq(1)

        expect(each_twice_call[:kind]).to eq(:call)
        expect(each_twice_call[:line]).to eql(17)
        expect(each_twice_call[:fields].compact.size).to eq(6)
        expect(each_twice_call[:fields].fetch(:name)).to eq(:each_twice)
        expect(each_twice_call[:fields].fetch(:safe_navigation)).to be(false)
        expect(each_twice_call[:fields].fetch(:forwarding)).to be(false)
        expect(each_twice_call[:fields].fetch(:attribute_write)).to be(false)
        expect(each_twice_call[:fields].fetch(:callee)).to eql(each_twice_method.fetch(:id))
        expect(each_twice_call[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(each_twice_call).keys).to contain_exactly(:block)
        expect(children(each_twice_call, :block).size).to eq(1)

        expect(block_node2[:kind]).to eq(:block)
        expect(block_node2[:line]).to eql(17)
        expect(block_node2[:fields].compact.size).to eq(2)
        expect(block_node2[:fields].fetch(:trailing_comma)).to be(false)
        expect(block_node2[:fields].fetch(:return_variable)).to eql(return_value12.fetch(:id))
        expect(populated_blocks(block_node2).keys).to contain_exactly(:positional_parameters, :body)
        expect(block_node2[:blocks][:positional_parameters][:reachable]).to be_nil
        expect(children(block_node2, :positional_parameters).size).to eq(1)

        expect(parameter_node8[:kind]).to eq(:parameter)
        expect(parameter_node8[:line]).to eql(17)
        expect(parameter_node8[:fields].compact.size).to eq(1)
        expect(parameter_node8[:fields].fetch(:variable)).to eql(x_definition2.fetch(:id))
        expect(populated_blocks(parameter_node8)).to be_empty
        expect(children(block_node2, :body).size).to eq(1)

        expect(block_node2_scope[:kind]).to eq(:scope)
        expect(block_node2_scope[:line]).to eql(17)
        expect(block_node2_scope[:fields].compact).to be_empty
        expect(populated_blocks(block_node2_scope).keys).to contain_exactly(:variables, :body)
        expect(block_node2_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(block_node2_scope, :variables).size).to eq(2)

        expect(x_definition2[:kind]).to eq(:variable_definition)
        expect(x_definition2[:line]).to be_nil
        expect(x_definition2[:fields].compact.size).to eq(2)
        expect(x_definition2[:fields].fetch(:name)).to eq(:x)
        expect(x_definition2[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(x_definition2)).to be_empty

        expect(return_value12[:kind]).to eq(:variable_definition)
        expect(return_value12[:line]).to be_nil
        expect(return_value12[:fields].compact.size).to eq(1)
        expect(return_value12[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(return_value12)).to be_empty
        expect(children(block_node2_scope, :body).size).to eq(1)

        expect(operator_call2[:kind]).to eq(:call)
        expect(operator_call2[:line]).to eql(17)
        expect(operator_call2[:fields].compact.size).to eq(6)
        expect(operator_call2[:fields].fetch(:name)).to eq(:+)
        expect(operator_call2[:fields].fetch(:safe_navigation)).to be(false)
        expect(operator_call2[:fields].fetch(:forwarding)).to be(false)
        expect(operator_call2[:fields].fetch(:attribute_write)).to be(false)
        expect(operator_call2[:fields].fetch(:callee)).to eql(operator_method.fetch(:id))
        expect(operator_call2[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(operator_call2).keys).to contain_exactly(:receiver, :arguments)
        expect(operator_call2[:blocks][:receiver][:reachable]).to be_nil
        expect(children(operator_call2, :receiver).size).to eq(1)

        expect(local_variable_read_node4[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node4[:line]).to eql(17)
        expect(local_variable_read_node4[:fields].compact.size).to eq(2)
        expect(local_variable_read_node4[:fields].fetch(:variable)).to eql(x_definition2.fetch(:id))
        expect(local_variable_read_node4[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(local_variable_read_node4)).to be_empty
        expect(operator_call2[:blocks][:arguments][:reachable]).to be_nil
        expect(children(operator_call2, :arguments).size).to eq(1)

        expect(argument_node8[:kind]).to eq(:argument)
        expect(argument_node8[:line]).to eql(17)
        expect(argument_node8[:fields].compact.size).to eq(1)
        expect(argument_node8[:fields].fetch(:parameter)).to eql(other_definition.fetch(:id))
        expect(populated_blocks(argument_node8).keys).to contain_exactly(:value)
        expect(argument_node8[:blocks][:value][:reachable]).to be_nil
        expect(children(argument_node8, :value).size).to eq(1)

        expect(integer_node7[:kind]).to eq(:integer)
        expect(integer_node7[:line]).to eql(17)
        expect(integer_node7[:fields].compact.size).to eq(1)
        expect(integer_node7[:fields].fetch(:value)).to eql(1)
        expect(populated_blocks(integer_node7)).to be_empty

        expect(write_c[:kind]).to eq(:write)
        expect(write_c[:line]).to eql(18)
        expect(write_c[:fields].compact).to be_empty
        expect(populated_blocks(write_c).keys).to contain_exactly(:target, :value)
        expect(write_c[:blocks][:target][:reachable]).to be_nil
        expect(children(write_c, :target).size).to eq(1)

        expect(local_variable_target_node5[:kind]).to eq(:local_variable_target)
        expect(local_variable_target_node5[:line]).to eql(18)
        expect(local_variable_target_node5[:fields].compact.size).to eq(1)
        expect(local_variable_target_node5[:fields].fetch(:variable)).to eql(c_definition.fetch(:id))
        expect(populated_blocks(local_variable_target_node5)).to be_empty
        expect(children(write_c, :value).size).to eq(1)

        expect(call_node4[:kind]).to eq(:call)
        expect(call_node4[:line]).to eql(18)
        expect(call_node4[:fields].compact.size).to eq(6)
        expect(call_node4[:fields].fetch(:name)).to eq(:proc)
        expect(call_node4[:fields].fetch(:safe_navigation)).to be(false)
        expect(call_node4[:fields].fetch(:forwarding)).to be(false)
        expect(call_node4[:fields].fetch(:attribute_write)).to be(false)
        expect(call_node4[:fields].fetch(:callee)).to eql(proc_method.fetch(:id))
        expect(call_node4[:fields].fetch(:type)).to eq(:"Proc[(Int32) -> Float]")
        expect(populated_blocks(call_node4).keys).to contain_exactly(:block)
        expect(call_node4[:blocks][:block][:reachable]).to be_nil
        expect(children(call_node4, :block).size).to eq(1)

        expect(block_argument_node4[:kind]).to eq(:block_argument)
        expect(block_argument_node4[:line]).to eql(18)
        expect(block_argument_node4[:fields].compact).to be_empty
        expect(populated_blocks(block_argument_node4).keys).to contain_exactly(:expression)
        expect(block_argument_node4[:blocks][:expression][:reachable]).to be_nil
        expect(children(block_argument_node4, :expression).size).to eq(1)

        expect(local_variable_read_node5[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node5[:line]).to eql(18)
        expect(local_variable_read_node5[:fields].compact.size).to eq(2)
        expect(local_variable_read_node5[:fields].fetch(:variable)).to eql(f_definition.fetch(:id))
        expect(local_variable_read_node5[:fields].fetch(:type)).to eq(:"Proc[(Int32) -> Float]")
        expect(populated_blocks(local_variable_read_node5)).to be_empty
      end
    end

    context "with Procs that read and assign local variables outside them after they are made" do
      let(:source) { <<~RUBY }
        #{prelude}class Object
          Primitive.builtin_def :proc, returns: Proc, parameters: {}
        end
        class Proc
          def call(...) = Primitive.proc_call(...)
        end
        c = 1
        g = proc { c }
        c = nil
        h = g.call
        d = nil
        k = proc { d = 2.5 }
        d = nil
        k.call
        e = d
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
      let(:write_g) { statements.fetch(5) }
      let(:proc_call) { children(write_g, :value).fetch(0) }
      let(:block_node) { children(proc_call, :block).fetch(0) }
      let(:call_method2) { children(proc_class_scope, :body).fetch(1) }
      let(:call_method2_scope) { children(call_method2, :body).fetch(0) }
      let(:return_value3) { children(call_method2_scope, :variables).fetch(1) }
      let(:write_k) { statements.fetch(9) }
      let(:proc_call2) { children(write_k, :value).fetch(0) }
      let(:block_node2) { children(proc_call2, :block).fetch(0) }
      let(:c_definition) { variable_definitions.fetch(1) }
      let(:g_definition) { variable_definitions.fetch(2) }
      let(:block_scope) { children(block_node, :body).fetch(0) }
      let(:return_value4) { children(block_scope, :variables).fetch(0) }
      let(:h_definition) { variable_definitions.fetch(3) }
      let(:d_definition) { variable_definitions.fetch(4) }
      let(:k_definition) { variable_definitions.fetch(5) }
      let(:block_node2_scope) { children(block_node2, :body).fetch(0) }
      let(:return_value5) { children(block_node2_scope, :variables).fetch(0) }
      let(:e_definition) { variable_definitions.fetch(6) }
      let(:write_c) { statements.fetch(4) }
      let(:write_c2) { statements.fetch(6) }
      let(:write_h) { statements.fetch(7) }
      let(:write_d) { statements.fetch(8) }
      let(:write_d2) { statements.fetch(10) }
      let(:call_call) { statements.fetch(11) }
      let(:write_e) { statements.fetch(12) }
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
      let(:local_variable_target_node) { children(write_c, :target).fetch(0) }
      let(:integer_node) { children(write_c, :value).fetch(0) }
      let(:local_variable_target_node2) { children(write_g, :target).fetch(0) }
      let(:local_variable_read_node) { children(block_scope, :body).fetch(0) }
      let(:local_variable_target_node3) { children(write_c2, :target).fetch(0) }
      let(:nil_node) { children(write_c2, :value).fetch(0) }
      let(:local_variable_target_node4) { children(write_h, :target).fetch(0) }
      let(:call_node) { children(write_h, :value).fetch(0) }
      let(:local_variable_read_node2) { children(call_node, :receiver).fetch(0) }
      let(:local_variable_target_node5) { children(write_d, :target).fetch(0) }
      let(:nil_node2) { children(write_d, :value).fetch(0) }
      let(:local_variable_target_node6) { children(write_k, :target).fetch(0) }
      let(:write_node) { children(block_node2_scope, :body).fetch(0) }
      let(:local_variable_target_node7) { children(write_node, :target).fetch(0) }
      let(:float_node) { children(write_node, :value).fetch(0) }
      let(:local_variable_target_node8) { children(write_d2, :target).fetch(0) }
      let(:nil_node3) { children(write_d2, :value).fetch(0) }
      let(:local_variable_read_node3) { children(call_call, :receiver).fetch(0) }
      let(:local_variable_target_node9) { children(write_e, :target).fetch(0) }
      let(:local_variable_read_node4) { children(write_e, :value).fetch(0) }

      it do # rubocop:disable Metrics/BlockLength
        expect(variable_definitions.size).to eq(7)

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
        expect(c_definition[:fields].fetch(:type)).to eq(:Int32?)
        expect(populated_blocks(c_definition)).to be_empty

        expect(g_definition[:kind]).to eq(:variable_definition)
        expect(g_definition[:line]).to be_nil
        expect(g_definition[:fields].compact.size).to eq(2)
        expect(g_definition[:fields].fetch(:name)).to eq(:g)
        expect(g_definition[:fields].fetch(:type)).to eq(:"Proc[() -> Int32?]")
        expect(populated_blocks(g_definition)).to be_empty

        expect(h_definition[:kind]).to eq(:variable_definition)
        expect(h_definition[:line]).to be_nil
        expect(h_definition[:fields].compact.size).to eq(2)
        expect(h_definition[:fields].fetch(:name)).to eq(:h)
        expect(h_definition[:fields].fetch(:type)).to eq(:Int32?)
        expect(populated_blocks(h_definition)).to be_empty

        expect(d_definition[:kind]).to eq(:variable_definition)
        expect(d_definition[:line]).to be_nil
        expect(d_definition[:fields].compact.size).to eq(2)
        expect(d_definition[:fields].fetch(:name)).to eq(:d)
        expect(d_definition[:fields].fetch(:type)).to eq(:Float?)
        expect(populated_blocks(d_definition)).to be_empty

        expect(k_definition[:kind]).to eq(:variable_definition)
        expect(k_definition[:line]).to be_nil
        expect(k_definition[:fields].compact.size).to eq(2)
        expect(k_definition[:fields].fetch(:name)).to eq(:k)
        expect(k_definition[:fields].fetch(:type)).to eq(:"Proc[() -> Float]")
        expect(populated_blocks(k_definition)).to be_empty

        expect(e_definition[:kind]).to eq(:variable_definition)
        expect(e_definition[:line]).to be_nil
        expect(e_definition[:fields].compact.size).to eq(2)
        expect(e_definition[:fields].fetch(:name)).to eq(:e)
        expect(e_definition[:fields].fetch(:type)).to eq(:Float?)
        expect(populated_blocks(e_definition)).to be_empty
        expect(statements.drop(2).size).to eq(11)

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
        expect(variable_definition_node4[:fields].fetch(:type)).to eq(:"Proc[() -> Int32?]")
        expect(populated_blocks(variable_definition_node4)).to be_empty

        expect(return_value2[:kind]).to eq(:variable_definition)
        expect(return_value2[:line]).to be_nil
        expect(return_value2[:fields].compact.size).to eq(1)
        expect(return_value2[:fields].fetch(:type)).to eq(:Int32?)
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
        expect(proc_call_node[:fields][:callees]).to match([eql(block_node.fetch(:id))])
        expect(proc_call_node[:fields].fetch(:type)).to eq(:Int32?)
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
        expect(variable_definition_node5[:fields].fetch(:type)).to eq(:"Proc[() -> Float]")
        expect(populated_blocks(variable_definition_node5)).to be_empty

        expect(return_value3[:kind]).to eq(:variable_definition)
        expect(return_value3[:line]).to be_nil
        expect(return_value3[:fields].compact.size).to eq(1)
        expect(return_value3[:fields].fetch(:type)).to eq(:Float)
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
        expect(proc_call_node2[:fields].fetch(:callees)).to match([eql(block_node2.fetch(:id))])
        expect(proc_call_node2[:fields].fetch(:type)).to eq(:Float)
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

        expect(write_c[:kind]).to eq(:write)
        expect(write_c[:line]).to eql(11)
        expect(write_c[:fields].compact).to be_empty
        expect(populated_blocks(write_c).keys).to contain_exactly(:target, :value)
        expect(write_c[:blocks][:target][:reachable]).to be_nil
        expect(children(write_c, :target).size).to eq(1)

        expect(local_variable_target_node[:kind]).to eq(:local_variable_target)
        expect(local_variable_target_node[:line]).to eql(11)
        expect(local_variable_target_node[:fields].compact.size).to eq(1)
        expect(local_variable_target_node[:fields].fetch(:variable)).to eql(c_definition.fetch(:id))
        expect(populated_blocks(local_variable_target_node)).to be_empty
        expect(write_c[:blocks][:value][:reachable]).to be_nil
        expect(children(write_c, :value).size).to eq(1)

        expect(integer_node[:kind]).to eq(:integer)
        expect(integer_node[:line]).to eql(11)
        expect(integer_node[:fields].compact.size).to eq(1)
        expect(integer_node[:fields].fetch(:value)).to eql(1)
        expect(populated_blocks(integer_node)).to be_empty

        expect(write_g[:kind]).to eq(:write)
        expect(write_g[:line]).to eql(12)
        expect(write_g[:fields].compact).to be_empty
        expect(populated_blocks(write_g).keys).to contain_exactly(:target, :value)
        expect(write_g[:blocks][:target][:reachable]).to be_nil
        expect(children(write_g, :target).size).to eq(1)

        expect(local_variable_target_node2[:kind]).to eq(:local_variable_target)
        expect(local_variable_target_node2[:line]).to eql(12)
        expect(local_variable_target_node2[:fields].compact.size).to eq(1)
        expect(local_variable_target_node2[:fields].fetch(:variable)).to eql(g_definition.fetch(:id))
        expect(populated_blocks(local_variable_target_node2)).to be_empty
        expect(children(write_g, :value).size).to eq(1)

        expect(proc_call[:kind]).to eq(:call)
        expect(proc_call[:line]).to eql(12)
        expect(proc_call[:fields].compact.size).to eq(6)
        expect(proc_call[:fields].fetch(:name)).to eq(:proc)
        expect(proc_call[:fields].fetch(:safe_navigation)).to be(false)
        expect(proc_call[:fields].fetch(:forwarding)).to be(false)
        expect(proc_call[:fields].fetch(:attribute_write)).to be(false)
        expect(proc_call[:fields].fetch(:callee)).to eql(proc_method.fetch(:id))
        expect(proc_call[:fields].fetch(:type)).to eq(:"Proc[() -> Int32?]")
        expect(populated_blocks(proc_call).keys).to contain_exactly(:block)
        expect(proc_call[:blocks][:block][:reachable]).to be_nil
        expect(children(proc_call, :block).size).to eq(1)

        expect(block_node[:kind]).to eq(:block)
        expect(block_node[:line]).to eql(12)
        expect(block_node[:fields].compact.size).to eq(2)
        expect(block_node[:fields].fetch(:trailing_comma)).to be(false)
        expect(block_node[:fields].fetch(:return_variable)).to eql(return_value4.fetch(:id))
        expect(populated_blocks(block_node).keys).to contain_exactly(:body)
        expect(block_node[:blocks][:body][:reachable]).to be_nil
        expect(children(block_node, :body).size).to eq(1)

        expect(block_scope[:kind]).to eq(:scope)
        expect(block_scope[:line]).to eql(12)
        expect(block_scope[:fields].compact).to be_empty
        expect(populated_blocks(block_scope).keys).to contain_exactly(:variables, :body)
        expect(block_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(block_scope, :variables).size).to eq(1)

        expect(return_value4[:kind]).to eq(:variable_definition)
        expect(return_value4[:line]).to be_nil
        expect(return_value4[:fields].compact.size).to eq(1)
        expect(return_value4[:fields].fetch(:type)).to eq(:Int32?)
        expect(populated_blocks(return_value4)).to be_empty
        expect(block_scope[:blocks][:body][:reachable]).to be_nil
        expect(children(block_scope, :body).size).to eq(1)

        expect(local_variable_read_node[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node[:line]).to eql(12)
        expect(local_variable_read_node[:fields].compact.size).to eq(2)
        expect(local_variable_read_node[:fields].fetch(:variable)).to eql(c_definition.fetch(:id))
        expect(local_variable_read_node[:fields].fetch(:type)).to eq(:Int32?)
        expect(populated_blocks(local_variable_read_node)).to be_empty

        expect(write_c2[:kind]).to eq(:write)
        expect(write_c2[:line]).to eql(13)
        expect(write_c2[:fields].compact).to be_empty
        expect(populated_blocks(write_c2).keys).to contain_exactly(:target, :value)
        expect(write_c2[:blocks][:target][:reachable]).to be_nil
        expect(children(write_c2, :target).size).to eq(1)

        expect(local_variable_target_node3[:kind]).to eq(:local_variable_target)
        expect(local_variable_target_node3[:line]).to eql(13)
        expect(local_variable_target_node3[:fields].compact.size).to eq(1)
        expect(local_variable_target_node3[:fields].fetch(:variable)).to eql(c_definition.fetch(:id))
        expect(populated_blocks(local_variable_target_node3)).to be_empty
        expect(write_c2[:blocks][:value][:reachable]).to be_nil
        expect(children(write_c2, :value).size).to eq(1)

        expect(nil_node[:kind]).to eq(:nil)
        expect(nil_node[:line]).to eql(13)
        expect(nil_node[:fields].compact).to be_empty
        expect(populated_blocks(nil_node)).to be_empty

        expect(write_h[:kind]).to eq(:write)
        expect(write_h[:line]).to eql(14)
        expect(write_h[:fields].compact).to be_empty
        expect(populated_blocks(write_h).keys).to contain_exactly(:target, :value)
        expect(write_h[:blocks][:target][:reachable]).to be_nil
        expect(children(write_h, :target).size).to eq(1)

        expect(local_variable_target_node4[:kind]).to eq(:local_variable_target)
        expect(local_variable_target_node4[:line]).to eql(14)
        expect(local_variable_target_node4[:fields].compact.size).to eq(1)
        expect(local_variable_target_node4[:fields].fetch(:variable)).to eql(h_definition.fetch(:id))
        expect(populated_blocks(local_variable_target_node4)).to be_empty
        expect(children(write_h, :value).size).to eq(1)

        expect(call_node[:kind]).to eq(:call)
        expect(call_node[:line]).to eql(14)
        expect(call_node[:fields].compact.size).to eq(6)
        expect(call_node[:fields].fetch(:name)).to eq(:call)
        expect(call_node[:fields].fetch(:safe_navigation)).to be(false)
        expect(call_node[:fields].fetch(:forwarding)).to be(false)
        expect(call_node[:fields].fetch(:attribute_write)).to be(false)
        expect(call_node[:fields].fetch(:callee)).to eql(call_method.fetch(:id))
        expect(call_node[:fields].fetch(:type)).to eq(:Int32?)
        expect(populated_blocks(call_node).keys).to contain_exactly(:receiver)
        expect(call_node[:blocks][:receiver][:reachable]).to be_nil
        expect(children(call_node, :receiver).size).to eq(1)

        expect(local_variable_read_node2[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node2[:line]).to eql(14)
        expect(local_variable_read_node2[:fields].compact.size).to eq(2)
        expect(local_variable_read_node2[:fields].fetch(:variable)).to eql(g_definition.fetch(:id))
        expect(local_variable_read_node2[:fields].fetch(:type)).to eq(:"Proc[() -> Int32?]")
        expect(populated_blocks(local_variable_read_node2)).to be_empty

        expect(write_d[:kind]).to eq(:write)
        expect(write_d[:line]).to eql(15)
        expect(write_d[:fields].compact).to be_empty
        expect(populated_blocks(write_d).keys).to contain_exactly(:target, :value)
        expect(write_d[:blocks][:target][:reachable]).to be_nil
        expect(children(write_d, :target).size).to eq(1)

        expect(local_variable_target_node5[:kind]).to eq(:local_variable_target)
        expect(local_variable_target_node5[:line]).to eql(15)
        expect(local_variable_target_node5[:fields].compact.size).to eq(1)
        expect(local_variable_target_node5[:fields].fetch(:variable)).to eql(d_definition.fetch(:id))
        expect(populated_blocks(local_variable_target_node5)).to be_empty
        expect(write_d[:blocks][:value][:reachable]).to be_nil
        expect(children(write_d, :value).size).to eq(1)

        expect(nil_node2[:kind]).to eq(:nil)
        expect(nil_node2[:line]).to eql(15)
        expect(nil_node2[:fields].compact).to be_empty
        expect(populated_blocks(nil_node2)).to be_empty

        expect(write_k[:kind]).to eq(:write)
        expect(write_k[:line]).to eql(16)
        expect(write_k[:fields].compact).to be_empty
        expect(populated_blocks(write_k).keys).to contain_exactly(:target, :value)
        expect(write_k[:blocks][:target][:reachable]).to be_nil
        expect(children(write_k, :target).size).to eq(1)

        expect(local_variable_target_node6[:kind]).to eq(:local_variable_target)
        expect(local_variable_target_node6[:line]).to eql(16)
        expect(local_variable_target_node6[:fields].compact.size).to eq(1)
        expect(local_variable_target_node6[:fields].fetch(:variable)).to eql(k_definition.fetch(:id))
        expect(populated_blocks(local_variable_target_node6)).to be_empty
        expect(children(write_k, :value).size).to eq(1)

        expect(proc_call2[:kind]).to eq(:call)
        expect(proc_call2[:line]).to eql(16)
        expect(proc_call2[:fields].compact.size).to eq(6)
        expect(proc_call2[:fields].fetch(:name)).to eq(:proc)
        expect(proc_call2[:fields].fetch(:safe_navigation)).to be(false)
        expect(proc_call2[:fields].fetch(:forwarding)).to be(false)
        expect(proc_call2[:fields].fetch(:attribute_write)).to be(false)
        expect(proc_call2[:fields].fetch(:callee)).to eql(proc_method.fetch(:id))
        expect(proc_call2[:fields].fetch(:type)).to eq(:"Proc[() -> Float]")
        expect(populated_blocks(proc_call2).keys).to contain_exactly(:block)
        expect(proc_call2[:blocks][:block][:reachable]).to be_nil
        expect(children(proc_call2, :block).size).to eq(1)

        expect(block_node2[:kind]).to eq(:block)
        expect(block_node2[:line]).to eql(16)
        expect(block_node2[:fields].compact.size).to eq(2)
        expect(block_node2[:fields].fetch(:trailing_comma)).to be(false)
        expect(block_node2[:fields].fetch(:return_variable)).to eql(return_value5.fetch(:id))
        expect(populated_blocks(block_node2).keys).to contain_exactly(:body)
        expect(block_node2[:blocks][:body][:reachable]).to be_nil
        expect(children(block_node2, :body).size).to eq(1)

        expect(block_node2_scope[:kind]).to eq(:scope)
        expect(block_node2_scope[:line]).to eql(16)
        expect(block_node2_scope[:fields].compact).to be_empty
        expect(populated_blocks(block_node2_scope).keys).to contain_exactly(:variables, :body)
        expect(block_node2_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(block_node2_scope, :variables).size).to eq(1)

        expect(return_value5[:kind]).to eq(:variable_definition)
        expect(return_value5[:line]).to be_nil
        expect(return_value5[:fields].compact.size).to eq(1)
        expect(return_value5[:fields].fetch(:type)).to eq(:Float)
        expect(populated_blocks(return_value5)).to be_empty
        expect(block_node2_scope[:blocks][:body][:reachable]).to be_nil
        expect(children(block_node2_scope, :body).size).to eq(1)

        expect(write_node[:kind]).to eq(:write)
        expect(write_node[:line]).to eql(16)
        expect(write_node[:fields].compact).to be_empty
        expect(populated_blocks(write_node).keys).to contain_exactly(:target, :value)
        expect(write_node[:blocks][:target][:reachable]).to be_nil
        expect(children(write_node, :target).size).to eq(1)

        expect(local_variable_target_node7[:kind]).to eq(:local_variable_target)
        expect(local_variable_target_node7[:line]).to eql(16)
        expect(local_variable_target_node7[:fields].compact.size).to eq(1)
        expect(local_variable_target_node7[:fields].fetch(:variable)).to eql(d_definition.fetch(:id))
        expect(populated_blocks(local_variable_target_node7)).to be_empty
        expect(write_node[:blocks][:value][:reachable]).to be_nil
        expect(children(write_node, :value).size).to eq(1)

        expect(float_node[:kind]).to eq(:float)
        expect(float_node[:line]).to eql(16)
        expect(float_node[:fields].compact.size).to eq(1)
        expect(float_node[:fields].fetch(:value)).to eq("2.5")
        expect(populated_blocks(float_node)).to be_empty

        expect(write_d2[:kind]).to eq(:write)
        expect(write_d2[:line]).to eql(17)
        expect(write_d2[:fields].compact).to be_empty
        expect(populated_blocks(write_d2).keys).to contain_exactly(:target, :value)
        expect(write_d2[:blocks][:target][:reachable]).to be_nil
        expect(children(write_d2, :target).size).to eq(1)

        expect(local_variable_target_node8[:kind]).to eq(:local_variable_target)
        expect(local_variable_target_node8[:line]).to eql(17)
        expect(local_variable_target_node8[:fields].compact.size).to eq(1)
        expect(local_variable_target_node8[:fields].fetch(:variable)).to eql(d_definition.fetch(:id))
        expect(populated_blocks(local_variable_target_node8)).to be_empty
        expect(write_d2[:blocks][:value][:reachable]).to be_nil
        expect(children(write_d2, :value).size).to eq(1)

        expect(nil_node3[:kind]).to eq(:nil)
        expect(nil_node3[:line]).to eql(17)
        expect(nil_node3[:fields].compact).to be_empty
        expect(populated_blocks(nil_node3)).to be_empty

        expect(call_call[:kind]).to eq(:call)
        expect(call_call[:line]).to eql(18)
        expect(call_call[:fields].compact.size).to eq(6)
        expect(call_call[:fields].fetch(:name)).to eq(:call)
        expect(call_call[:fields].fetch(:safe_navigation)).to be(false)
        expect(call_call[:fields].fetch(:forwarding)).to be(false)
        expect(call_call[:fields].fetch(:attribute_write)).to be(false)
        expect(call_call[:fields].fetch(:callee)).to eql(call_method2.fetch(:id))
        expect(call_call[:fields].fetch(:type)).to eq(:Float)
        expect(populated_blocks(call_call).keys).to contain_exactly(:receiver)
        expect(call_call[:blocks][:receiver][:reachable]).to be_nil
        expect(children(call_call, :receiver).size).to eq(1)

        expect(local_variable_read_node3[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node3[:line]).to eql(18)
        expect(local_variable_read_node3[:fields].compact.size).to eq(2)
        expect(local_variable_read_node3[:fields].fetch(:variable)).to eql(k_definition.fetch(:id))
        expect(local_variable_read_node3[:fields].fetch(:type)).to eq(:"Proc[() -> Float]")
        expect(populated_blocks(local_variable_read_node3)).to be_empty

        expect(write_e[:kind]).to eq(:write)
        expect(write_e[:line]).to eql(19)
        expect(write_e[:fields].compact).to be_empty
        expect(populated_blocks(write_e).keys).to contain_exactly(:target, :value)
        expect(write_e[:blocks][:target][:reachable]).to be_nil
        expect(children(write_e, :target).size).to eq(1)

        expect(local_variable_target_node9[:kind]).to eq(:local_variable_target)
        expect(local_variable_target_node9[:line]).to eql(19)
        expect(local_variable_target_node9[:fields].compact.size).to eq(1)
        expect(local_variable_target_node9[:fields].fetch(:variable)).to eql(e_definition.fetch(:id))
        expect(populated_blocks(local_variable_target_node9)).to be_empty
        expect(write_e[:blocks][:value][:reachable]).to be_nil
        expect(children(write_e, :value).size).to eq(1)

        expect(local_variable_read_node4[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node4[:line]).to eql(19)
        expect(local_variable_read_node4[:fields].compact.size).to eq(2)
        expect(local_variable_read_node4[:fields].fetch(:variable)).to eql(d_definition.fetch(:id))
        expect(local_variable_read_node4[:fields].fetch(:type)).to eq(:Float?)
        expect(populated_blocks(local_variable_read_node4)).to be_empty
      end
    end

    context "with a block of proc that breaks" do
      let(:source) { <<~RUBY }
        #{prelude}class Object
          Primitive.builtin_def :proc, returns: Proc, parameters: {}
        end
        f = proc { break 1 }
      RUBY

      let(:object_class) { statements.fetch(2) }
      let(:object_class_scope) { children(object_class, :body).fetch(0) }
      let(:proc_method) { children(object_class_scope, :body).fetch(0) }
      let(:proc_method_scope) { children(proc_method, :body).fetch(0) }
      let(:return_value) { children(proc_method_scope, :variables).fetch(1) }
      let(:f_definition) { variable_definitions.fetch(1) }
      let(:write_f) { statements.fetch(3) }
      let(:proc_call) { children(write_f, :value).fetch(0) }
      let(:block_node) { children(proc_call, :block).fetch(0) }
      let(:block_scope) { children(block_node, :body).fetch(0) }
      let(:return_value2) { children(block_scope, :variables).fetch(0) }
      let(:constant_read_node) { children(object_class, :constant_path).fetch(0) }
      let(:variable_definition_node) { children(object_class_scope, :variables).fetch(0) }
      let(:variable_definition_node2) { children(proc_method_scope, :variables).fetch(0) }
      let(:local_variable_target_node) { children(write_f, :target).fetch(0) }
      let(:break_node) { children(block_scope, :body).fetch(0) }
      let(:integer_node) { children(break_node, :value).fetch(0) }

      it do # rubocop:disable Metrics/BlockLength
        expect(variable_definitions.size).to eq(2)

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
        expect(f_definition[:fields].fetch(:type)).to eq(:"Proc[() -> never]")
        expect(populated_blocks(f_definition)).to be_empty
        expect(statements.drop(2).size).to eq(2)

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

        expect(write_f[:kind]).to eq(:write)
        expect(write_f[:line]).to eql(8)
        expect(write_f[:fields].compact).to be_empty
        expect(populated_blocks(write_f).keys).to contain_exactly(:target, :value)
        expect(write_f[:blocks][:target][:reachable]).to be_nil
        expect(children(write_f, :target).size).to eq(1)

        expect(local_variable_target_node[:kind]).to eq(:local_variable_target)
        expect(local_variable_target_node[:line]).to eql(8)
        expect(local_variable_target_node[:fields].compact.size).to eq(1)
        expect(local_variable_target_node[:fields].fetch(:variable)).to eql(f_definition.fetch(:id))
        expect(populated_blocks(local_variable_target_node)).to be_empty
        expect(children(write_f, :value).size).to eq(1)

        expect(proc_call[:kind]).to eq(:call)
        expect(proc_call[:line]).to eql(8)
        expect(proc_call[:fields].compact.size).to eq(6)
        expect(proc_call[:fields].fetch(:name)).to eq(:proc)
        expect(proc_call[:fields].fetch(:safe_navigation)).to be(false)
        expect(proc_call[:fields].fetch(:forwarding)).to be(false)
        expect(proc_call[:fields].fetch(:attribute_write)).to be(false)
        expect(proc_call[:fields].fetch(:callee)).to eql(proc_method.fetch(:id))
        expect(proc_call[:fields].fetch(:type)).to eq(:"Proc[() -> never]")
        expect(populated_blocks(proc_call).keys).to contain_exactly(:block)
        expect(proc_call[:blocks][:block][:reachable]).to be_nil
        expect(children(proc_call, :block).size).to eq(1)

        expect(block_node[:kind]).to eq(:block)
        expect(block_node[:line]).to eql(8)
        expect(block_node[:fields].compact.size).to eq(2)
        expect(block_node[:fields].fetch(:trailing_comma)).to be(false)
        expect(block_node[:fields].fetch(:return_variable)).to eql(return_value2.fetch(:id))
        expect(populated_blocks(block_node).keys).to contain_exactly(:body)
        expect(block_node[:blocks][:body][:reachable]).to be_nil
        expect(children(block_node, :body).size).to eq(1)

        expect(block_scope[:kind]).to eq(:scope)
        expect(block_scope[:line]).to eql(8)
        expect(block_scope[:fields].compact).to be_empty
        expect(populated_blocks(block_scope).keys).to contain_exactly(:variables, :body)
        expect(block_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(block_scope, :variables).size).to eq(1)

        expect(return_value2[:kind]).to eq(:variable_definition)
        expect(return_value2[:line]).to be_nil
        expect(return_value2[:fields].compact.size).to eq(1)
        expect(return_value2[:fields].fetch(:type)).to eq(:never)
        expect(populated_blocks(return_value2)).to be_empty
        expect(block_scope[:blocks][:body][:reachable]).to be_nil
        expect(children(block_scope, :body).size).to eq(1)

        expect(break_node[:kind]).to eq(:break)
        expect(break_node[:line]).to eql(8)
        expect(break_node[:fields].compact.size).to eq(1)
        expect(break_node[:fields].fetch(:target)).to eql(block_node.fetch(:id))
        expect(populated_blocks(break_node).keys).to contain_exactly(:value)
        expect(break_node[:blocks][:value][:reachable]).to be_nil
        expect(children(break_node, :value).size).to eq(1)

        expect(integer_node[:kind]).to eq(:integer)
        expect(integer_node[:line]).to eql(8)
        expect(integer_node[:fields].compact.size).to eq(1)
        expect(integer_node[:fields].fetch(:value)).to eql(1)
        expect(populated_blocks(integer_node)).to be_empty
      end
    end

    context "with block_given? in a method called with and without a block" do
      let(:source) { <<~RUBY }
        #{prelude}class Object
          Primitive.builtin_def :block_given?, returns: Bool, parameters: {}
        end
        def m = block_given?
        a = m { 1 }
        b = m
      RUBY

      let(:object_class) { statements.fetch(2) }
      let(:object_class_scope) { children(object_class, :body).fetch(0) }
      let(:block_given_method) { children(object_class_scope, :body).fetch(0) }
      let(:block_given_method_scope) { children(block_given_method, :body).fetch(0) }
      let(:return_value) { children(block_given_method_scope, :variables).fetch(1) }
      let(:m_method) { statements.fetch(3) }
      let(:m_method_scope) { children(m_method, :body).fetch(0) }
      let(:return_value2) { children(m_method_scope, :variables).fetch(1) }
      let(:return_value3) { children(m_method_scope, :variables).fetch(2) }
      let(:m_method2) { statements.fetch(4) }
      let(:m_method2_scope) { children(m_method2, :body).fetch(0) }
      let(:return_value4) { children(m_method2_scope, :variables).fetch(1) }
      let(:return_value5) { children(m_method2_scope, :variables).fetch(2) }
      let(:a_definition) { variable_definitions.fetch(1) }
      let(:write_a) { statements.fetch(5) }
      let(:m_call) { children(write_a, :value).fetch(0) }
      let(:block_node) { children(m_call, :block).fetch(0) }
      let(:block_scope) { children(block_node, :body).fetch(0) }
      let(:return_value6) { children(block_scope, :variables).fetch(0) }
      let(:b_definition) { variable_definitions.fetch(2) }
      let(:write_b) { statements.fetch(6) }
      let(:constant_read_node) { children(object_class, :constant_path).fetch(0) }
      let(:variable_definition_node) { children(object_class_scope, :variables).fetch(0) }
      let(:variable_definition_node2) { children(block_given_method_scope, :variables).fetch(0) }
      let(:parameter_node) { children(m_method, :block_parameter).fetch(0) }
      let(:variable_definition_node3) { children(m_method_scope, :variables).fetch(0) }
      let(:call_node) { children(m_method_scope, :body).fetch(0) }
      let(:parameter_node2) { children(m_method2, :block_parameter).fetch(0) }
      let(:variable_definition_node4) { children(m_method2_scope, :variables).fetch(0) }
      let(:call_node2) { children(m_method2_scope, :body).fetch(0) }
      let(:local_variable_target_node) { children(write_a, :target).fetch(0) }
      let(:integer_node) { children(block_scope, :body).fetch(0) }
      let(:local_variable_target_node2) { children(write_b, :target).fetch(0) }
      let(:call_node3) { children(write_b, :value).fetch(0) }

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
        expect(a_definition[:fields].fetch(:type)).to eq(:Bool)
        expect(populated_blocks(a_definition)).to be_empty

        expect(b_definition[:kind]).to eq(:variable_definition)
        expect(b_definition[:line]).to be_nil
        expect(b_definition[:fields].compact.size).to eq(2)
        expect(b_definition[:fields].fetch(:name)).to eq(:b)
        expect(b_definition[:fields].fetch(:type)).to eq(:Bool)
        expect(populated_blocks(b_definition)).to be_empty
        expect(statements.drop(2).size).to eq(5)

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

        expect(block_given_method[:kind]).to eq(:method_definition)
        expect(block_given_method[:line]).to eql(6)
        expect(block_given_method[:fields].compact.size).to eq(4)
        expect(block_given_method[:fields].fetch(:name)).to eq(:block_given?)
        expect(block_given_method[:fields].fetch(:kind)).to eq(:builtin_def)
        expect(block_given_method[:fields].fetch(:forwarding)).to be(false)
        expect(block_given_method[:fields].fetch(:return_variable)).to eql(return_value.fetch(:id))
        expect(populated_blocks(block_given_method).keys).to contain_exactly(:body)
        expect(block_given_method[:blocks][:body][:reachable]).to be_nil
        expect(children(block_given_method, :body).size).to eq(1)

        expect(block_given_method_scope[:kind]).to eq(:scope)
        expect(block_given_method_scope[:line]).to eql(6)
        expect(block_given_method_scope[:fields].compact).to be_empty
        expect(populated_blocks(block_given_method_scope).keys).to contain_exactly(:variables)
        expect(block_given_method_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(block_given_method_scope, :variables).size).to eq(2)

        expect(variable_definition_node2[:kind]).to eq(:variable_definition)
        expect(variable_definition_node2[:line]).to be_nil
        expect(variable_definition_node2[:fields].compact.size).to eq(1)
        expect(variable_definition_node2[:fields].fetch(:name)).to eq(:self)
        expect(populated_blocks(variable_definition_node2)).to be_empty

        expect(return_value[:kind]).to eq(:variable_definition)
        expect(return_value[:line]).to be_nil
        expect(return_value[:fields].compact.size).to eq(1)
        expect(return_value[:fields].fetch(:type)).to eq(:Bool)
        expect(populated_blocks(return_value)).to be_empty

        expect(m_method[:kind]).to eq(:method_definition)
        expect(m_method[:line]).to eql(8)
        expect(m_method[:fields].compact.size).to eq(4)
        expect(m_method[:fields].fetch(:name)).to eq(:m)
        expect(m_method[:fields].fetch(:kind)).to eq(:def)
        expect(m_method[:fields].fetch(:forwarding)).to be(false)
        expect(m_method[:fields].fetch(:return_variable)).to eql(return_value2.fetch(:id))
        expect(populated_blocks(m_method).keys).to contain_exactly(:block_parameter, :body)
        expect(m_method[:blocks][:block_parameter][:reachable]).to be_nil
        expect(children(m_method, :block_parameter).size).to eq(1)

        expect(parameter_node[:kind]).to eq(:parameter)
        expect(parameter_node[:line]).to be_nil
        expect(parameter_node[:fields].compact.size).to eq(1)
        expect(parameter_node[:fields].fetch(:variable)).to eql(return_value3.fetch(:id))
        expect(populated_blocks(parameter_node)).to be_empty
        expect(m_method[:blocks][:body][:reachable]).to be_nil
        expect(children(m_method, :body).size).to eq(1)

        expect(m_method_scope[:kind]).to eq(:scope)
        expect(m_method_scope[:line]).to eql(8)
        expect(m_method_scope[:fields].compact).to be_empty
        expect(populated_blocks(m_method_scope).keys).to contain_exactly(:variables, :body)
        expect(m_method_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(m_method_scope, :variables).size).to eq(3)

        expect(variable_definition_node3[:kind]).to eq(:variable_definition)
        expect(variable_definition_node3[:line]).to be_nil
        expect(variable_definition_node3[:fields].compact.size).to eq(2)
        expect(variable_definition_node3[:fields].fetch(:name)).to eq(:self)
        expect(variable_definition_node3[:fields].fetch(:type)).to eq(:Object)
        expect(populated_blocks(variable_definition_node3)).to be_empty

        expect(return_value2[:kind]).to eq(:variable_definition)
        expect(return_value2[:line]).to be_nil
        expect(return_value2[:fields].compact.size).to eq(1)
        expect(return_value2[:fields].fetch(:type)).to eq(:Bool)
        expect(populated_blocks(return_value2)).to be_empty

        expect(return_value3[:kind]).to eq(:variable_definition)
        expect(return_value3[:line]).to be_nil
        expect(return_value3[:fields].compact.size).to eq(1)
        expect(return_value3[:fields].fetch(:type)).to eq(:nil)
        expect(populated_blocks(return_value3)).to be_empty
        expect(m_method_scope[:blocks][:body][:reachable]).to be_nil
        expect(children(m_method_scope, :body).size).to eq(1)

        expect(call_node[:kind]).to eq(:call)
        expect(call_node[:line]).to eql(8)
        expect(call_node[:fields].compact.size).to eq(6)
        expect(call_node[:fields].fetch(:name)).to eq(:block_given?)
        expect(call_node[:fields].fetch(:safe_navigation)).to be(false)
        expect(call_node[:fields].fetch(:forwarding)).to be(false)
        expect(call_node[:fields].fetch(:attribute_write)).to be(false)
        expect(call_node[:fields].fetch(:callee)).to eql(block_given_method.fetch(:id))
        expect(call_node[:fields].fetch(:type)).to eq(:Bool)
        expect(populated_blocks(call_node)).to be_empty

        expect(m_method2[:kind]).to eq(:method_definition)
        expect(m_method2[:line]).to eql(8)
        expect(m_method2[:fields].compact.size).to eq(4)
        expect(m_method2[:fields].fetch(:name)).to eq(:m)
        expect(m_method2[:fields].fetch(:kind)).to eq(:def)
        expect(m_method2[:fields].fetch(:forwarding)).to be(false)
        expect(m_method2[:fields].fetch(:return_variable)).to eql(return_value4.fetch(:id))
        expect(populated_blocks(m_method2).keys).to contain_exactly(:block_parameter, :body)
        expect(m_method2[:blocks][:block_parameter][:reachable]).to be_nil
        expect(children(m_method2, :block_parameter).size).to eq(1)

        expect(parameter_node2[:kind]).to eq(:parameter)
        expect(parameter_node2[:line]).to be_nil
        expect(parameter_node2[:fields].compact.size).to eq(1)
        expect(parameter_node2[:fields].fetch(:variable)).to eql(return_value5.fetch(:id))
        expect(populated_blocks(parameter_node2)).to be_empty
        expect(m_method2[:blocks][:body][:reachable]).to be_nil
        expect(children(m_method2, :body).size).to eq(1)

        expect(m_method2_scope[:kind]).to eq(:scope)
        expect(m_method2_scope[:line]).to eql(8)
        expect(m_method2_scope[:fields].compact).to be_empty
        expect(populated_blocks(m_method2_scope).keys).to contain_exactly(:variables, :body)
        expect(m_method2_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(m_method2_scope, :variables).size).to eq(3)

        expect(variable_definition_node4[:kind]).to eq(:variable_definition)
        expect(variable_definition_node4[:line]).to be_nil
        expect(variable_definition_node4[:fields].compact.size).to eq(2)
        expect(variable_definition_node4[:fields].fetch(:name)).to eq(:self)
        expect(variable_definition_node4[:fields].fetch(:type)).to eq(:Object)
        expect(populated_blocks(variable_definition_node4)).to be_empty

        expect(return_value4[:kind]).to eq(:variable_definition)
        expect(return_value4[:line]).to be_nil
        expect(return_value4[:fields].compact.size).to eq(1)
        expect(return_value4[:fields].fetch(:type)).to eq(:Bool)
        expect(populated_blocks(return_value4)).to be_empty

        expect(return_value5[:kind]).to eq(:variable_definition)
        expect(return_value5[:line]).to be_nil
        expect(return_value5[:fields].compact.size).to eq(1)
        expect(return_value5[:fields].fetch(:type)).to eq(:"Proc[() -> Int32]")
        expect(populated_blocks(return_value5)).to be_empty
        expect(m_method2_scope[:blocks][:body][:reachable]).to be_nil
        expect(children(m_method2_scope, :body).size).to eq(1)

        expect(call_node2[:kind]).to eq(:call)
        expect(call_node2[:line]).to eql(8)
        expect(call_node2[:fields].compact.size).to eq(6)
        expect(call_node2[:fields].fetch(:name)).to eq(:block_given?)
        expect(call_node2[:fields].fetch(:safe_navigation)).to be(false)
        expect(call_node2[:fields].fetch(:forwarding)).to be(false)
        expect(call_node2[:fields].fetch(:attribute_write)).to be(false)
        expect(call_node2[:fields].fetch(:callee)).to eql(block_given_method.fetch(:id))
        expect(call_node2[:fields].fetch(:type)).to eq(:Bool)
        expect(populated_blocks(call_node2)).to be_empty

        expect(write_a[:kind]).to eq(:write)
        expect(write_a[:line]).to eql(9)
        expect(write_a[:fields].compact).to be_empty
        expect(populated_blocks(write_a).keys).to contain_exactly(:target, :value)
        expect(write_a[:blocks][:target][:reachable]).to be_nil
        expect(children(write_a, :target).size).to eq(1)

        expect(local_variable_target_node[:kind]).to eq(:local_variable_target)
        expect(local_variable_target_node[:line]).to eql(9)
        expect(local_variable_target_node[:fields].compact.size).to eq(1)
        expect(local_variable_target_node[:fields].fetch(:variable)).to eql(a_definition.fetch(:id))
        expect(populated_blocks(local_variable_target_node)).to be_empty
        expect(children(write_a, :value).size).to eq(1)

        expect(m_call[:kind]).to eq(:call)
        expect(m_call[:line]).to eql(9)
        expect(m_call[:fields].compact.size).to eq(6)
        expect(m_call[:fields].fetch(:name)).to eq(:m)
        expect(m_call[:fields].fetch(:safe_navigation)).to be(false)
        expect(m_call[:fields].fetch(:forwarding)).to be(false)
        expect(m_call[:fields].fetch(:attribute_write)).to be(false)
        expect(m_call[:fields].fetch(:callee)).to eql(m_method2.fetch(:id))
        expect(m_call[:fields].fetch(:type)).to eq(:Bool)
        expect(populated_blocks(m_call).keys).to contain_exactly(:block)
        expect(m_call[:blocks][:block][:reachable]).to be_nil
        expect(children(m_call, :block).size).to eq(1)

        expect(block_node[:kind]).to eq(:block)
        expect(block_node[:line]).to eql(9)
        expect(block_node[:fields].compact.size).to eq(2)
        expect(block_node[:fields].fetch(:trailing_comma)).to be(false)
        expect(block_node[:fields].fetch(:return_variable)).to eql(return_value6.fetch(:id))
        expect(populated_blocks(block_node).keys).to contain_exactly(:body)
        expect(block_node[:blocks][:body][:reachable]).to be_nil
        expect(children(block_node, :body).size).to eq(1)

        expect(block_scope[:kind]).to eq(:scope)
        expect(block_scope[:line]).to eql(9)
        expect(block_scope[:fields].compact).to be_empty
        expect(populated_blocks(block_scope).keys).to contain_exactly(:variables, :body)
        expect(block_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(block_scope, :variables).size).to eq(1)

        expect(return_value6[:kind]).to eq(:variable_definition)
        expect(return_value6[:line]).to be_nil
        expect(return_value6[:fields].compact.size).to eq(1)
        expect(return_value6[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(return_value6)).to be_empty
        expect(block_scope[:blocks][:body][:reachable]).to be_nil
        expect(children(block_scope, :body).size).to eq(1)

        expect(integer_node[:kind]).to eq(:integer)
        expect(integer_node[:line]).to eql(9)
        expect(integer_node[:fields].compact.size).to eq(1)
        expect(integer_node[:fields].fetch(:value)).to eql(1)
        expect(populated_blocks(integer_node)).to be_empty

        expect(write_b[:kind]).to eq(:write)
        expect(write_b[:line]).to eql(10)
        expect(write_b[:fields].compact).to be_empty
        expect(populated_blocks(write_b).keys).to contain_exactly(:target, :value)
        expect(write_b[:blocks][:target][:reachable]).to be_nil
        expect(children(write_b, :target).size).to eq(1)

        expect(local_variable_target_node2[:kind]).to eq(:local_variable_target)
        expect(local_variable_target_node2[:line]).to eql(10)
        expect(local_variable_target_node2[:fields].compact.size).to eq(1)
        expect(local_variable_target_node2[:fields].fetch(:variable)).to eql(b_definition.fetch(:id))
        expect(populated_blocks(local_variable_target_node2)).to be_empty
        expect(write_b[:blocks][:value][:reachable]).to be_nil
        expect(children(write_b, :value).size).to eq(1)

        expect(call_node3[:kind]).to eq(:call)
        expect(call_node3[:line]).to eql(10)
        expect(call_node3[:fields].compact.size).to eq(6)
        expect(call_node3[:fields].fetch(:name)).to eq(:m)
        expect(call_node3[:fields].fetch(:safe_navigation)).to be(false)
        expect(call_node3[:fields].fetch(:forwarding)).to be(false)
        expect(call_node3[:fields].fetch(:attribute_write)).to be(false)
        expect(call_node3[:fields].fetch(:callee)).to eql(m_method.fetch(:id))
        expect(call_node3[:fields].fetch(:type)).to eq(:Bool)
        expect(populated_blocks(call_node3)).to be_empty
      end
    end

    context "with a Proc whose calls pass nil to its keyword, omit it and pass an unknown keyword" do
      let(:source) { <<~RUBY }
        #{prelude}class Object
          Primitive.builtin_def :proc, returns: Proc, parameters: {}
        end
        class Proc
          def call(...) = Primitive.proc_call(...)
        end
        pr = proc { |x, k: 1| k }
        f = pr.call(1, k: nil)
        g = pr.call(1)
        h = pr.call(1, j: 2)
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
      let(:return_value3) { children(call_method_scope, :variables).fetch(3) }
      let(:k_definition) { children(call_method_scope, :variables).fetch(4) }
      let(:write_pr) { statements.fetch(4) }
      let(:proc_call) { children(write_pr, :value).fetch(0) }
      let(:block_node) { children(proc_call, :block).fetch(0) }
      let(:call_method2) { children(proc_class_scope, :body).fetch(1) }
      let(:call_method2_scope) { children(call_method2, :body).fetch(0) }
      let(:return_value4) { children(call_method2_scope, :variables).fetch(1) }
      let(:return_value5) { children(call_method2_scope, :variables).fetch(3) }
      let(:call_method3) { children(proc_class_scope, :body).fetch(2) }
      let(:call_method3_scope) { children(call_method3, :body).fetch(0) }
      let(:return_value6) { children(call_method3_scope, :variables).fetch(1) }
      let(:return_value7) { children(call_method3_scope, :variables).fetch(3) }
      let(:j_definition) { children(call_method3_scope, :variables).fetch(4) }
      let(:pr_definition) { variable_definitions.fetch(1) }
      let(:block_scope) { children(block_node, :body).fetch(0) }
      let(:return_value8) { children(block_scope, :variables).fetch(2) }
      let(:x_definition) { children(block_scope, :variables).fetch(0) }
      let(:k_definition2) { children(block_scope, :variables).fetch(1) }
      let(:f_definition) { variable_definitions.fetch(2) }
      let(:g_definition) { variable_definitions.fetch(3) }
      let(:h_definition) { variable_definitions.fetch(4) }
      let(:write_f) { statements.fetch(5) }
      let(:call_call) { children(write_f, :value).fetch(0) }
      let(:write_g) { statements.fetch(6) }
      let(:call_call2) { children(write_g, :value).fetch(0) }
      let(:write_h) { statements.fetch(7) }
      let(:call_call3) { children(write_h, :value).fetch(0) }
      let(:constant_read_node) { children(object_class, :constant_path).fetch(0) }
      let(:variable_definition_node) { children(object_class_scope, :variables).fetch(0) }
      let(:variable_definition_node2) { children(proc_method_scope, :variables).fetch(0) }
      let(:constant_read_node2) { children(proc_class, :constant_path).fetch(0) }
      let(:variable_definition_node3) { children(proc_class_scope, :variables).fetch(0) }
      let(:call_method_block_names) { %i[positional_parameters keyword_parameters body] }
      let(:parameter_node) { children(call_method, :positional_parameters).fetch(0) }
      let(:parameter_node2) { children(call_method, :keyword_parameters).fetch(0) }
      let(:variable_definition_node4) { children(call_method_scope, :variables).fetch(0) }
      let(:proc_call_node) { children(call_method_scope, :body).fetch(0) }
      let(:call_block_parameter) { children(call_method, :block_parameter).fetch(0) }
      let(:call_block_definition) { children(call_method_scope, :variables).fetch(2) }
      let(:call_block_argument) { children(proc_call_node, :block).fetch(0) }
      let(:call_block_read) { children(call_block_argument, :expression).fetch(0) }
      let(:argument_node) { children(proc_call_node, :arguments).fetch(0) }
      let(:local_variable_read_node) { children(argument_node, :value).fetch(0) }
      let(:argument_node2) { children(proc_call_node, :arguments).fetch(1) }
      let(:local_variable_read_node2) { children(argument_node2, :value).fetch(0) }
      let(:parameter_node3) { children(call_method2, :positional_parameters).fetch(0) }
      let(:variable_definition_node5) { children(call_method2_scope, :variables).fetch(0) }
      let(:proc_call_node2) { children(call_method2_scope, :body).fetch(0) }
      let(:call_method2_block_parameter) { children(call_method2, :block_parameter).fetch(0) }
      let(:call_method2_block_definition) { children(call_method2_scope, :variables).fetch(2) }
      let(:call_method2_block_argument) { children(proc_call_node2, :block).fetch(0) }
      let(:call_method2_block_read) { children(call_method2_block_argument, :expression).fetch(0) }
      let(:argument_node3) { children(proc_call_node2, :arguments).fetch(0) }
      let(:local_variable_read_node3) { children(argument_node3, :value).fetch(0) }
      let(:parameter_node4) { children(call_method3, :positional_parameters).fetch(0) }
      let(:parameter_node5) { children(call_method3, :keyword_parameters).fetch(0) }
      let(:variable_definition_node6) { children(call_method3_scope, :variables).fetch(0) }
      let(:proc_call_node3) { children(call_method3_scope, :body).fetch(0) }
      let(:call_method3_block_parameter) { children(call_method3, :block_parameter).fetch(0) }
      let(:call_method3_block_definition) { children(call_method3_scope, :variables).fetch(2) }
      let(:call_method3_block_argument) { children(proc_call_node3, :block).fetch(0) }
      let(:call_method3_block_read) { children(call_method3_block_argument, :expression).fetch(0) }
      let(:argument_node4) { children(proc_call_node3, :arguments).fetch(0) }
      let(:local_variable_read_node4) { children(argument_node4, :value).fetch(0) }
      let(:argument_node5) { children(proc_call_node3, :arguments).fetch(1) }
      let(:local_variable_read_node5) { children(argument_node5, :value).fetch(0) }
      let(:local_variable_target_node) { children(write_pr, :target).fetch(0) }
      let(:parameter_node6) { children(block_node, :positional_parameters).fetch(0) }
      let(:parameter_node7) { children(block_node, :keyword_parameters).fetch(0) }
      let(:integer_node) { children(parameter_node7, :value).fetch(0) }
      let(:local_variable_read_node6) { children(block_scope, :body).fetch(0) }
      let(:local_variable_target_node2) { children(write_f, :target).fetch(0) }
      let(:local_variable_read_node7) { children(call_call, :receiver).fetch(0) }
      let(:argument_node6) { children(call_call, :arguments).fetch(0) }
      let(:integer_node2) { children(argument_node6, :value).fetch(0) }
      let(:argument_node7) { children(call_call, :arguments).fetch(1) }
      let(:nil_node) { children(argument_node7, :value).fetch(0) }
      let(:local_variable_target_node3) { children(write_g, :target).fetch(0) }
      let(:local_variable_read_node8) { children(call_call2, :receiver).fetch(0) }
      let(:argument_node8) { children(call_call2, :arguments).fetch(0) }
      let(:integer_node3) { children(argument_node8, :value).fetch(0) }
      let(:local_variable_target_node4) { children(write_h, :target).fetch(0) }
      let(:local_variable_read_node9) { children(call_call3, :receiver).fetch(0) }
      let(:argument_node9) { children(call_call3, :arguments).fetch(0) }
      let(:integer_node4) { children(argument_node9, :value).fetch(0) }
      let(:argument_node10) { children(call_call3, :arguments).fetch(1) }
      let(:integer_node5) { children(argument_node10, :value).fetch(0) }

      it do # rubocop:disable Metrics/BlockLength
        expect(variable_definitions.size).to eq(5)

        expect(self_definition[:kind]).to eq(:variable_definition)
        expect(self_definition[:line]).to be_nil
        expect(self_definition[:fields].compact.size).to eq(2)
        expect(self_definition[:fields].fetch(:name)).to eq(:self)
        expect(self_definition[:fields].fetch(:type)).to eq(:Object)
        expect(populated_blocks(self_definition)).to be_empty

        expect(pr_definition[:kind]).to eq(:variable_definition)
        expect(pr_definition[:line]).to be_nil
        expect(pr_definition[:fields].compact.size).to eq(2)
        expect(pr_definition[:fields].fetch(:name)).to eq(:pr)
        expect(pr_definition[:fields].fetch(:type)).to eq(:"Proc[(Int32, k: Int32?) -> Int32?]")
        expect(populated_blocks(pr_definition)).to be_empty

        expect(f_definition[:kind]).to eq(:variable_definition)
        expect(f_definition[:line]).to be_nil
        expect(f_definition[:fields].compact.size).to eq(2)
        expect(f_definition[:fields].fetch(:name)).to eq(:f)
        expect(f_definition[:fields].fetch(:type)).to eq(:Int32?)
        expect(populated_blocks(f_definition)).to be_empty

        expect(g_definition[:kind]).to eq(:variable_definition)
        expect(g_definition[:line]).to be_nil
        expect(g_definition[:fields].compact.size).to eq(2)
        expect(g_definition[:fields].fetch(:name)).to eq(:g)
        expect(g_definition[:fields].fetch(:type)).to eq(:Int32?)
        expect(populated_blocks(g_definition)).to be_empty

        expect(h_definition[:kind]).to eq(:variable_definition)
        expect(h_definition[:line]).to be_nil
        expect(h_definition[:fields].compact.size).to eq(2)
        expect(h_definition[:fields].fetch(:name)).to eq(:h)
        expect(h_definition[:fields].fetch(:type)).to eq(:nil)
        expect(populated_blocks(h_definition)).to be_empty
        expect(statements.drop(2).size).to eq(6)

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
        expect(children(proc_class_scope, :body).size).to eq(3)

        expect(call_method[:kind]).to eq(:method_definition)
        expect(call_method[:line]).to eql(9)
        expect(call_method[:fields].compact.size).to eq(4)
        expect(call_method[:fields].fetch(:name)).to eq(:call)
        expect(call_method[:fields].fetch(:kind)).to eq(:def)
        expect(call_method[:fields].fetch(:forwarding)).to be(true)
        expect(call_method[:fields].fetch(:return_variable)).to eql(return_value2.fetch(:id))
        expect(populated_blocks(call_method).keys).to contain_exactly(:block_parameter, *call_method_block_names)
        expect(call_method[:blocks][:positional_parameters][:reachable]).to be_nil
        expect(children(call_method, :positional_parameters).size).to eq(1)

        expect(parameter_node[:kind]).to eq(:parameter)
        expect(parameter_node[:line]).to be_nil
        expect(parameter_node[:fields].compact.size).to eq(1)
        expect(parameter_node[:fields].fetch(:variable)).to eql(return_value3.fetch(:id))
        expect(populated_blocks(parameter_node)).to be_empty
        expect(call_method[:blocks][:keyword_parameters][:reachable]).to be_nil
        expect(children(call_method, :keyword_parameters).size).to eq(1)

        expect(parameter_node2[:kind]).to eq(:parameter)
        expect(parameter_node2[:line]).to be_nil
        expect(parameter_node2[:fields].compact.size).to eq(1)
        expect(parameter_node2[:fields].fetch(:variable)).to eql(k_definition.fetch(:id))
        expect(populated_blocks(parameter_node2)).to be_empty
        expect(call_method[:blocks][:block_parameter][:reachable]).to be_nil
        expect(children(call_method, :block_parameter).size).to eq(1)

        expect(call_block_parameter[:kind]).to eq(:parameter)
        expect(call_block_parameter[:line]).to be_nil
        expect(call_block_parameter[:fields].compact.size).to eq(1)
        expect(call_block_parameter[:fields].fetch(:variable)).to eql(call_block_definition.fetch(:id))
        expect(populated_blocks(call_block_parameter)).to be_empty
        expect(children(call_method, :body).size).to eq(1)

        expect(call_method_scope[:kind]).to eq(:scope)
        expect(call_method_scope[:line]).to eql(9)
        expect(call_method_scope[:fields].compact).to be_empty
        expect(populated_blocks(call_method_scope).keys).to contain_exactly(:variables, :body)
        expect(call_method_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(call_method_scope, :variables).size).to eq(5)

        expect(variable_definition_node4[:kind]).to eq(:variable_definition)
        expect(variable_definition_node4[:line]).to be_nil
        expect(variable_definition_node4[:fields].compact.size).to eq(2)
        expect(variable_definition_node4[:fields].fetch(:name)).to eq(:self)
        expect(variable_definition_node4[:fields].fetch(:type)).to eq(:"Proc[(Int32, k: Int32?) -> Int32?]")
        expect(populated_blocks(variable_definition_node4)).to be_empty

        expect(return_value2[:kind]).to eq(:variable_definition)
        expect(return_value2[:line]).to be_nil
        expect(return_value2[:fields].compact.size).to eq(1)
        expect(return_value2[:fields].fetch(:type)).to eq(:Int32?)
        expect(populated_blocks(return_value2)).to be_empty

        expect(call_block_definition[:kind]).to eq(:variable_definition)
        expect(call_block_definition[:line]).to be_nil
        expect(call_block_definition[:fields].compact.size).to eq(1)
        expect(call_block_definition[:fields].fetch(:type)).to eq(:nil)
        expect(populated_blocks(call_block_definition)).to be_empty

        expect(return_value3[:kind]).to eq(:variable_definition)
        expect(return_value3[:line]).to be_nil
        expect(return_value3[:fields].compact.size).to eq(1)
        expect(return_value3[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(return_value3)).to be_empty

        expect(k_definition[:kind]).to eq(:variable_definition)
        expect(k_definition[:line]).to be_nil
        expect(k_definition[:fields].compact.size).to eq(2)
        expect(k_definition[:fields].fetch(:name)).to eq(:k)
        expect(k_definition[:fields].fetch(:type)).to eq(:nil)
        expect(populated_blocks(k_definition)).to be_empty
        expect(children(call_method_scope, :body).size).to eq(1)

        expect(proc_call_node[:kind]).to eq(:proc_call)
        expect(proc_call_node[:line]).to eql(9)
        expect(proc_call_node[:fields].compact.size).to eq(3)
        expect(proc_call_node[:fields].fetch(:forwarding)).to be(true)
        expect(proc_call_node[:fields][:callees]).to match([eql(block_node.fetch(:id))])
        expect(proc_call_node[:fields].fetch(:type)).to eq(:Int32?)
        expect(populated_blocks(proc_call_node).keys).to contain_exactly(:arguments, :block)
        expect(proc_call_node[:blocks][:arguments][:reachable]).to be_nil
        expect(children(proc_call_node, :arguments).size).to eq(2)

        expect(argument_node[:kind]).to eq(:argument)
        expect(argument_node[:line]).to eql(9)
        expect(argument_node[:fields].compact).to be_empty
        expect(populated_blocks(argument_node).keys).to contain_exactly(:value)
        expect(argument_node[:blocks][:value][:reachable]).to be_nil
        expect(children(argument_node, :value).size).to eq(1)

        expect(local_variable_read_node[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node[:line]).to eql(9)
        expect(local_variable_read_node[:fields].compact.size).to eq(2)
        expect(local_variable_read_node[:fields].fetch(:variable)).to eql(return_value3.fetch(:id))
        expect(local_variable_read_node[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(local_variable_read_node)).to be_empty

        expect(argument_node2[:kind]).to eq(:argument)
        expect(argument_node2[:line]).to eql(9)
        expect(argument_node2[:fields].compact.size).to eq(1)
        expect(argument_node2[:fields].fetch(:name)).to eq(:k)
        expect(populated_blocks(argument_node2).keys).to contain_exactly(:value)
        expect(argument_node2[:blocks][:value][:reachable]).to be_nil
        expect(children(argument_node2, :value).size).to eq(1)

        expect(local_variable_read_node2[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node2[:line]).to eql(9)
        expect(local_variable_read_node2[:fields].compact.size).to eq(2)
        expect(local_variable_read_node2[:fields].fetch(:variable)).to eql(k_definition.fetch(:id))
        expect(local_variable_read_node2[:fields].fetch(:type)).to eq(:nil)
        expect(populated_blocks(local_variable_read_node2)).to be_empty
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
        expect(call_method2[:fields].fetch(:return_variable)).to eql(return_value4.fetch(:id))
        expect(populated_blocks(call_method2).keys).to contain_exactly(:positional_parameters, :block_parameter, :body)
        expect(call_method2[:blocks][:positional_parameters][:reachable]).to be_nil
        expect(children(call_method2, :positional_parameters).size).to eq(1)

        expect(parameter_node3[:kind]).to eq(:parameter)
        expect(parameter_node3[:line]).to be_nil
        expect(parameter_node3[:fields].compact.size).to eq(1)
        expect(parameter_node3[:fields].fetch(:variable)).to eql(return_value5.fetch(:id))
        expect(populated_blocks(parameter_node3)).to be_empty
        expect(call_method2[:blocks][:block_parameter][:reachable]).to be_nil
        expect(children(call_method2, :block_parameter).size).to eq(1)

        expect(call_method2_block_parameter[:kind]).to eq(:parameter)
        expect(call_method2_block_parameter[:line]).to be_nil
        expect(call_method2_block_parameter[:fields].compact.size).to eq(1)
        expect(call_method2_block_parameter[:fields].fetch(:variable)).to eql(call_method2_block_definition.fetch(:id))
        expect(populated_blocks(call_method2_block_parameter)).to be_empty
        expect(children(call_method2, :body).size).to eq(1)

        expect(call_method2_scope[:kind]).to eq(:scope)
        expect(call_method2_scope[:line]).to eql(9)
        expect(call_method2_scope[:fields].compact).to be_empty
        expect(populated_blocks(call_method2_scope).keys).to contain_exactly(:variables, :body)
        expect(call_method2_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(call_method2_scope, :variables).size).to eq(4)

        expect(variable_definition_node5[:kind]).to eq(:variable_definition)
        expect(variable_definition_node5[:line]).to be_nil
        expect(variable_definition_node5[:fields].compact.size).to eq(2)
        expect(variable_definition_node5[:fields].fetch(:name)).to eq(:self)
        expect(variable_definition_node5[:fields].fetch(:type)).to eq(:"Proc[(Int32, k: Int32?) -> Int32?]")
        expect(populated_blocks(variable_definition_node5)).to be_empty

        expect(return_value4[:kind]).to eq(:variable_definition)
        expect(return_value4[:line]).to be_nil
        expect(return_value4[:fields].compact.size).to eq(1)
        expect(return_value4[:fields].fetch(:type)).to eq(:Int32?)
        expect(populated_blocks(return_value4)).to be_empty

        expect(call_method2_block_definition[:kind]).to eq(:variable_definition)
        expect(call_method2_block_definition[:line]).to be_nil
        expect(call_method2_block_definition[:fields].compact.size).to eq(1)
        expect(call_method2_block_definition[:fields].fetch(:type)).to eq(:nil)
        expect(populated_blocks(call_method2_block_definition)).to be_empty

        expect(return_value5[:kind]).to eq(:variable_definition)
        expect(return_value5[:line]).to be_nil
        expect(return_value5[:fields].compact.size).to eq(1)
        expect(return_value5[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(return_value5)).to be_empty
        expect(call_method2_scope[:blocks][:body][:reachable]).to be_nil
        expect(children(call_method2_scope, :body).size).to eq(1)

        expect(proc_call_node2[:kind]).to eq(:proc_call)
        expect(proc_call_node2[:line]).to eql(9)
        expect(proc_call_node2[:fields].compact.size).to eq(3)
        expect(proc_call_node2[:fields].fetch(:forwarding)).to be(true)
        expect(proc_call_node2[:fields].fetch(:callees)).to match([eql(block_node.fetch(:id))])
        expect(proc_call_node2[:fields].fetch(:type)).to eq(:Int32?)
        expect(populated_blocks(proc_call_node2).keys).to contain_exactly(:arguments, :block)
        expect(proc_call_node2[:blocks][:arguments][:reachable]).to be_nil
        expect(children(proc_call_node2, :arguments).size).to eq(1)

        expect(argument_node3[:kind]).to eq(:argument)
        expect(argument_node3[:line]).to eql(9)
        expect(argument_node3[:fields].compact).to be_empty
        expect(populated_blocks(argument_node3).keys).to contain_exactly(:value)
        expect(argument_node3[:blocks][:value][:reachable]).to be_nil
        expect(children(argument_node3, :value).size).to eq(1)

        expect(local_variable_read_node3[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node3[:line]).to eql(9)
        expect(local_variable_read_node3[:fields].compact.size).to eq(2)
        expect(local_variable_read_node3[:fields].fetch(:variable)).to eql(return_value5.fetch(:id))
        expect(local_variable_read_node3[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(local_variable_read_node3)).to be_empty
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

        expect(call_method3[:kind]).to eq(:method_definition)
        expect(call_method3[:line]).to eql(9)
        expect(call_method3[:fields].compact.size).to eq(4)
        expect(call_method3[:fields].fetch(:name)).to eq(:call)
        expect(call_method3[:fields].fetch(:kind)).to eq(:def)
        expect(call_method3[:fields].fetch(:forwarding)).to be(true)
        expect(call_method3[:fields].fetch(:return_variable)).to eql(return_value6.fetch(:id))
        expect(populated_blocks(call_method3).keys).to contain_exactly(:block_parameter, *call_method_block_names)
        expect(call_method3[:blocks][:positional_parameters][:reachable]).to be_nil
        expect(children(call_method3, :positional_parameters).size).to eq(1)

        expect(parameter_node4[:kind]).to eq(:parameter)
        expect(parameter_node4[:line]).to be_nil
        expect(parameter_node4[:fields].compact.size).to eq(1)
        expect(parameter_node4[:fields].fetch(:variable)).to eql(return_value7.fetch(:id))
        expect(populated_blocks(parameter_node4)).to be_empty
        expect(call_method3[:blocks][:keyword_parameters][:reachable]).to be_nil
        expect(children(call_method3, :keyword_parameters).size).to eq(1)

        expect(parameter_node5[:kind]).to eq(:parameter)
        expect(parameter_node5[:line]).to be_nil
        expect(parameter_node5[:fields].compact.size).to eq(1)
        expect(parameter_node5[:fields].fetch(:variable)).to eql(j_definition.fetch(:id))
        expect(populated_blocks(parameter_node5)).to be_empty
        expect(call_method3[:blocks][:block_parameter][:reachable]).to be_nil
        expect(children(call_method3, :block_parameter).size).to eq(1)

        expect(call_method3_block_parameter[:kind]).to eq(:parameter)
        expect(call_method3_block_parameter[:line]).to be_nil
        expect(call_method3_block_parameter[:fields].compact.size).to eq(1)
        expect(call_method3_block_parameter[:fields].fetch(:variable)).to eql(call_method3_block_definition.fetch(:id))
        expect(populated_blocks(call_method3_block_parameter)).to be_empty
        expect(children(call_method3, :body).size).to eq(1)

        expect(call_method3_scope[:kind]).to eq(:scope)
        expect(call_method3_scope[:line]).to eql(9)
        expect(call_method3_scope[:fields].compact).to be_empty
        expect(populated_blocks(call_method3_scope).keys).to contain_exactly(:variables, :body)
        expect(call_method3_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(call_method3_scope, :variables).size).to eq(5)

        expect(variable_definition_node6[:kind]).to eq(:variable_definition)
        expect(variable_definition_node6[:line]).to be_nil
        expect(variable_definition_node6[:fields].compact.size).to eq(2)
        expect(variable_definition_node6[:fields].fetch(:name)).to eq(:self)
        expect(variable_definition_node6[:fields].fetch(:type)).to eq(:"Proc[(Int32, k: Int32?) -> Int32?]")
        expect(populated_blocks(variable_definition_node6)).to be_empty

        expect(return_value6[:kind]).to eq(:variable_definition)
        expect(return_value6[:line]).to be_nil
        expect(return_value6[:fields].compact.size).to eq(1)
        expect(return_value6[:fields].fetch(:type)).to eq(:never)
        expect(populated_blocks(return_value6)).to be_empty

        expect(call_method3_block_definition[:kind]).to eq(:variable_definition)
        expect(call_method3_block_definition[:line]).to be_nil
        expect(call_method3_block_definition[:fields].compact.size).to eq(1)
        expect(call_method3_block_definition[:fields].fetch(:type)).to eq(:nil)
        expect(populated_blocks(call_method3_block_definition)).to be_empty

        expect(return_value7[:kind]).to eq(:variable_definition)
        expect(return_value7[:line]).to be_nil
        expect(return_value7[:fields].compact.size).to eq(1)
        expect(return_value7[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(return_value7)).to be_empty

        expect(j_definition[:kind]).to eq(:variable_definition)
        expect(j_definition[:line]).to be_nil
        expect(j_definition[:fields].compact.size).to eq(2)
        expect(j_definition[:fields].fetch(:name)).to eq(:j)
        expect(j_definition[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(j_definition)).to be_empty
        expect(children(call_method3_scope, :body).size).to eq(1)

        expect(proc_call_node3[:kind]).to eq(:proc_call)
        expect(proc_call_node3[:line]).to eql(9)
        expect(proc_call_node3[:fields].compact.size).to eq(3)
        expect(proc_call_node3[:fields].fetch(:forwarding)).to be(true)
        expect(proc_call_node3[:fields].fetch(:callees)).to match([eql(block_node.fetch(:id))])
        expect(proc_call_node3[:fields].fetch(:type)).to eq(:never)
        expect(populated_blocks(proc_call_node3).keys).to contain_exactly(:arguments, :block)
        expect(proc_call_node3[:blocks][:arguments][:reachable]).to be_nil
        expect(children(proc_call_node3, :arguments).size).to eq(2)

        expect(argument_node4[:kind]).to eq(:argument)
        expect(argument_node4[:line]).to eql(9)
        expect(argument_node4[:fields].compact).to be_empty
        expect(populated_blocks(argument_node4).keys).to contain_exactly(:value)
        expect(argument_node4[:blocks][:value][:reachable]).to be_nil
        expect(children(argument_node4, :value).size).to eq(1)

        expect(local_variable_read_node4[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node4[:line]).to eql(9)
        expect(local_variable_read_node4[:fields].compact.size).to eq(2)
        expect(local_variable_read_node4[:fields].fetch(:variable)).to eql(return_value7.fetch(:id))
        expect(local_variable_read_node4[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(local_variable_read_node4)).to be_empty

        expect(argument_node5[:kind]).to eq(:argument)
        expect(argument_node5[:line]).to eql(9)
        expect(argument_node5[:fields].compact.size).to eq(1)
        expect(argument_node5[:fields].fetch(:name)).to eq(:j)
        expect(populated_blocks(argument_node5).keys).to contain_exactly(:value)
        expect(argument_node5[:blocks][:value][:reachable]).to be_nil
        expect(children(argument_node5, :value).size).to eq(1)

        expect(local_variable_read_node5[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node5[:line]).to eql(9)
        expect(local_variable_read_node5[:fields].compact.size).to eq(2)
        expect(local_variable_read_node5[:fields].fetch(:variable)).to eql(j_definition.fetch(:id))
        expect(local_variable_read_node5[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(local_variable_read_node5)).to be_empty
        expect(proc_call_node3[:blocks][:block][:reachable]).to be_nil
        expect(children(proc_call_node3, :block).size).to eq(1)

        expect(call_method3_block_argument[:kind]).to eq(:block_argument)
        expect(call_method3_block_argument[:line]).to eql(9)
        expect(call_method3_block_argument[:fields].compact).to be_empty
        expect(populated_blocks(call_method3_block_argument).keys).to contain_exactly(:expression)
        expect(call_method3_block_argument[:blocks][:expression][:reachable]).to be_nil
        expect(children(call_method3_block_argument, :expression).size).to eq(1)

        expect(call_method3_block_read[:kind]).to eq(:local_variable_read)
        expect(call_method3_block_read[:line]).to eql(9)
        expect(call_method3_block_read[:fields].compact.size).to eq(2)
        expect(call_method3_block_read[:fields].fetch(:type)).to eq(:nil)
        expect(call_method3_block_read[:fields].fetch(:variable)).to eql(call_method3_block_definition.fetch(:id))
        expect(populated_blocks(call_method3_block_read)).to be_empty

        expect(write_pr[:kind]).to eq(:write)
        expect(write_pr[:line]).to eql(11)
        expect(write_pr[:fields].compact).to be_empty
        expect(populated_blocks(write_pr).keys).to contain_exactly(:target, :value)
        expect(write_pr[:blocks][:target][:reachable]).to be_nil
        expect(children(write_pr, :target).size).to eq(1)

        expect(local_variable_target_node[:kind]).to eq(:local_variable_target)
        expect(local_variable_target_node[:line]).to eql(11)
        expect(local_variable_target_node[:fields].compact.size).to eq(1)
        expect(local_variable_target_node[:fields].fetch(:variable)).to eql(pr_definition.fetch(:id))
        expect(populated_blocks(local_variable_target_node)).to be_empty
        expect(children(write_pr, :value).size).to eq(1)

        expect(proc_call[:kind]).to eq(:call)
        expect(proc_call[:line]).to eql(11)
        expect(proc_call[:fields].compact.size).to eq(6)
        expect(proc_call[:fields].fetch(:name)).to eq(:proc)
        expect(proc_call[:fields].fetch(:safe_navigation)).to be(false)
        expect(proc_call[:fields].fetch(:forwarding)).to be(false)
        expect(proc_call[:fields].fetch(:attribute_write)).to be(false)
        expect(proc_call[:fields].fetch(:callee)).to eql(proc_method.fetch(:id))
        expect(proc_call[:fields].fetch(:type)).to eq(:"Proc[(Int32, k: Int32?) -> Int32?]")
        expect(populated_blocks(proc_call).keys).to contain_exactly(:block)
        expect(children(proc_call, :block).size).to eq(1)

        expect(block_node[:kind]).to eq(:block)
        expect(block_node[:line]).to eql(11)
        expect(block_node[:fields].compact.size).to eq(2)
        expect(block_node[:fields].fetch(:trailing_comma)).to be(false)
        expect(block_node[:fields].fetch(:return_variable)).to eql(return_value8.fetch(:id))
        expect(populated_blocks(block_node).keys).to contain_exactly(*call_method_block_names)
        expect(block_node[:blocks][:positional_parameters][:reachable]).to be_nil
        expect(children(block_node, :positional_parameters).size).to eq(1)

        expect(parameter_node6[:kind]).to eq(:parameter)
        expect(parameter_node6[:line]).to eql(11)
        expect(parameter_node6[:fields].compact.size).to eq(1)
        expect(parameter_node6[:fields].fetch(:variable)).to eql(x_definition.fetch(:id))
        expect(populated_blocks(parameter_node6)).to be_empty
        expect(block_node[:blocks][:keyword_parameters][:reachable]).to be_nil
        expect(children(block_node, :keyword_parameters).size).to eq(1)

        expect(parameter_node7[:kind]).to eq(:parameter)
        expect(parameter_node7[:line]).to eql(11)
        expect(parameter_node7[:fields].compact.size).to eq(1)
        expect(parameter_node7[:fields].fetch(:variable)).to eql(k_definition2.fetch(:id))
        expect(populated_blocks(parameter_node7).keys).to contain_exactly(:value)
        expect(parameter_node7[:blocks][:value][:reachable]).to be_nil
        expect(children(parameter_node7, :value).size).to eq(1)

        expect(integer_node[:kind]).to eq(:integer)
        expect(integer_node[:line]).to eql(11)
        expect(integer_node[:fields].compact.size).to eq(1)
        expect(integer_node[:fields].fetch(:value)).to eql(1)
        expect(populated_blocks(integer_node)).to be_empty
        expect(children(block_node, :body).size).to eq(1)

        expect(block_scope[:kind]).to eq(:scope)
        expect(block_scope[:line]).to eql(11)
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

        expect(k_definition2[:kind]).to eq(:variable_definition)
        expect(k_definition2[:line]).to be_nil
        expect(k_definition2[:fields].compact.size).to eq(2)
        expect(k_definition2[:fields].fetch(:name)).to eq(:k)
        expect(k_definition2[:fields].fetch(:type)).to eq(:Int32?)
        expect(populated_blocks(k_definition2)).to be_empty

        expect(return_value8[:kind]).to eq(:variable_definition)
        expect(return_value8[:line]).to be_nil
        expect(return_value8[:fields].compact.size).to eq(1)
        expect(return_value8[:fields].fetch(:type)).to eq(:Int32?)
        expect(populated_blocks(return_value8)).to be_empty
        expect(block_scope[:blocks][:body][:reachable]).to be_nil
        expect(children(block_scope, :body).size).to eq(1)

        expect(local_variable_read_node6[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node6[:line]).to eql(11)
        expect(local_variable_read_node6[:fields].compact.size).to eq(2)
        expect(local_variable_read_node6[:fields].fetch(:variable)).to eql(k_definition2.fetch(:id))
        expect(local_variable_read_node6[:fields].fetch(:type)).to eq(:Int32?)
        expect(populated_blocks(local_variable_read_node6)).to be_empty

        expect(write_f[:kind]).to eq(:write)
        expect(write_f[:line]).to eql(12)
        expect(write_f[:fields].compact).to be_empty
        expect(populated_blocks(write_f).keys).to contain_exactly(:target, :value)
        expect(write_f[:blocks][:target][:reachable]).to be_nil
        expect(children(write_f, :target).size).to eq(1)

        expect(local_variable_target_node2[:kind]).to eq(:local_variable_target)
        expect(local_variable_target_node2[:line]).to eql(12)
        expect(local_variable_target_node2[:fields].compact.size).to eq(1)
        expect(local_variable_target_node2[:fields].fetch(:variable)).to eql(f_definition.fetch(:id))
        expect(populated_blocks(local_variable_target_node2)).to be_empty
        expect(children(write_f, :value).size).to eq(1)

        expect(call_call[:kind]).to eq(:call)
        expect(call_call[:line]).to eql(12)
        expect(call_call[:fields].compact.size).to eq(6)
        expect(call_call[:fields].fetch(:name)).to eq(:call)
        expect(call_call[:fields].fetch(:safe_navigation)).to be(false)
        expect(call_call[:fields].fetch(:forwarding)).to be(false)
        expect(call_call[:fields].fetch(:attribute_write)).to be(false)
        expect(call_call[:fields].fetch(:callee)).to eql(call_method.fetch(:id))
        expect(call_call[:fields].fetch(:type)).to eq(:Int32?)
        expect(populated_blocks(call_call).keys).to contain_exactly(:receiver, :arguments)
        expect(call_call[:blocks][:receiver][:reachable]).to be_nil
        expect(children(call_call, :receiver).size).to eq(1)

        expect(local_variable_read_node7[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node7[:line]).to eql(12)
        expect(local_variable_read_node7[:fields].compact.size).to eq(2)
        expect(local_variable_read_node7[:fields].fetch(:variable)).to eql(pr_definition.fetch(:id))
        expect(local_variable_read_node7[:fields].fetch(:type)).to eq(:"Proc[(Int32, k: Int32?) -> Int32?]")
        expect(populated_blocks(local_variable_read_node7)).to be_empty
        expect(call_call[:blocks][:arguments][:reachable]).to be_nil
        expect(children(call_call, :arguments).size).to eq(2)

        expect(argument_node6[:kind]).to eq(:argument)
        expect(argument_node6[:line]).to eql(12)
        expect(argument_node6[:fields].compact.size).to eq(1)
        expect(argument_node6[:fields].fetch(:parameter)).to eql(return_value3.fetch(:id))
        expect(populated_blocks(argument_node6).keys).to contain_exactly(:value)
        expect(argument_node6[:blocks][:value][:reachable]).to be_nil
        expect(children(argument_node6, :value).size).to eq(1)

        expect(integer_node2[:kind]).to eq(:integer)
        expect(integer_node2[:line]).to eql(12)
        expect(integer_node2[:fields].compact.size).to eq(1)
        expect(integer_node2[:fields].fetch(:value)).to eql(1)
        expect(populated_blocks(integer_node2)).to be_empty

        expect(argument_node7[:kind]).to eq(:argument)
        expect(argument_node7[:line]).to eql(12)
        expect(argument_node7[:fields].compact.size).to eq(2)
        expect(argument_node7[:fields].fetch(:name)).to eq(:k)
        expect(argument_node7[:fields].fetch(:parameter)).to eql(k_definition.fetch(:id))
        expect(populated_blocks(argument_node7).keys).to contain_exactly(:value)
        expect(argument_node7[:blocks][:value][:reachable]).to be_nil
        expect(children(argument_node7, :value).size).to eq(1)

        expect(nil_node[:kind]).to eq(:nil)
        expect(nil_node[:line]).to eql(12)
        expect(nil_node[:fields].compact).to be_empty
        expect(populated_blocks(nil_node)).to be_empty

        expect(write_g[:kind]).to eq(:write)
        expect(write_g[:line]).to eql(13)
        expect(write_g[:fields].compact).to be_empty
        expect(populated_blocks(write_g).keys).to contain_exactly(:target, :value)
        expect(write_g[:blocks][:target][:reachable]).to be_nil
        expect(children(write_g, :target).size).to eq(1)

        expect(local_variable_target_node3[:kind]).to eq(:local_variable_target)
        expect(local_variable_target_node3[:line]).to eql(13)
        expect(local_variable_target_node3[:fields].compact.size).to eq(1)
        expect(local_variable_target_node3[:fields].fetch(:variable)).to eql(g_definition.fetch(:id))
        expect(populated_blocks(local_variable_target_node3)).to be_empty
        expect(children(write_g, :value).size).to eq(1)

        expect(call_call2[:kind]).to eq(:call)
        expect(call_call2[:line]).to eql(13)
        expect(call_call2[:fields].compact.size).to eq(6)
        expect(call_call2[:fields].fetch(:name)).to eq(:call)
        expect(call_call2[:fields].fetch(:safe_navigation)).to be(false)
        expect(call_call2[:fields].fetch(:forwarding)).to be(false)
        expect(call_call2[:fields].fetch(:attribute_write)).to be(false)
        expect(call_call2[:fields].fetch(:callee)).to eql(call_method2.fetch(:id))
        expect(call_call2[:fields].fetch(:type)).to eq(:Int32?)
        expect(populated_blocks(call_call2).keys).to contain_exactly(:receiver, :arguments)
        expect(call_call2[:blocks][:receiver][:reachable]).to be_nil
        expect(children(call_call2, :receiver).size).to eq(1)

        expect(local_variable_read_node8[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node8[:line]).to eql(13)
        expect(local_variable_read_node8[:fields].compact.size).to eq(2)
        expect(local_variable_read_node8[:fields].fetch(:variable)).to eql(pr_definition.fetch(:id))
        expect(local_variable_read_node8[:fields].fetch(:type)).to eq(:"Proc[(Int32, k: Int32?) -> Int32?]")
        expect(populated_blocks(local_variable_read_node8)).to be_empty
        expect(call_call2[:blocks][:arguments][:reachable]).to be_nil
        expect(children(call_call2, :arguments).size).to eq(1)

        expect(argument_node8[:kind]).to eq(:argument)
        expect(argument_node8[:line]).to eql(13)
        expect(argument_node8[:fields].compact.size).to eq(1)
        expect(argument_node8[:fields].fetch(:parameter)).to eql(return_value5.fetch(:id))
        expect(populated_blocks(argument_node8).keys).to contain_exactly(:value)
        expect(argument_node8[:blocks][:value][:reachable]).to be_nil
        expect(children(argument_node8, :value).size).to eq(1)

        expect(integer_node3[:kind]).to eq(:integer)
        expect(integer_node3[:line]).to eql(13)
        expect(integer_node3[:fields].compact.size).to eq(1)
        expect(integer_node3[:fields].fetch(:value)).to eql(1)
        expect(populated_blocks(integer_node3)).to be_empty

        expect(write_h[:kind]).to eq(:write)
        expect(write_h[:line]).to eql(14)
        expect(write_h[:fields].compact).to be_empty
        expect(populated_blocks(write_h).keys).to contain_exactly(:target, :value)
        expect(write_h[:blocks][:target][:reachable]).to be_nil
        expect(children(write_h, :target).size).to eq(1)

        expect(local_variable_target_node4[:kind]).to eq(:local_variable_target)
        expect(local_variable_target_node4[:line]).to eql(14)
        expect(local_variable_target_node4[:fields].compact.size).to eq(1)
        expect(local_variable_target_node4[:fields].fetch(:variable)).to eql(h_definition.fetch(:id))
        expect(populated_blocks(local_variable_target_node4)).to be_empty
        expect(children(write_h, :value).size).to eq(1)

        expect(call_call3[:kind]).to eq(:call)
        expect(call_call3[:line]).to eql(14)
        expect(call_call3[:fields].compact.size).to eq(6)
        expect(call_call3[:fields].fetch(:name)).to eq(:call)
        expect(call_call3[:fields].fetch(:safe_navigation)).to be(false)
        expect(call_call3[:fields].fetch(:forwarding)).to be(false)
        expect(call_call3[:fields].fetch(:attribute_write)).to be(false)
        expect(call_call3[:fields].fetch(:callee)).to eql(call_method3.fetch(:id))
        expect(call_call3[:fields].fetch(:type)).to eq(:never)
        expect(populated_blocks(call_call3).keys).to contain_exactly(:receiver, :arguments)
        expect(call_call3[:blocks][:receiver][:reachable]).to be_nil
        expect(children(call_call3, :receiver).size).to eq(1)

        expect(local_variable_read_node9[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node9[:line]).to eql(14)
        expect(local_variable_read_node9[:fields].compact.size).to eq(2)
        expect(local_variable_read_node9[:fields].fetch(:variable)).to eql(pr_definition.fetch(:id))
        expect(local_variable_read_node9[:fields].fetch(:type)).to eq(:"Proc[(Int32, k: Int32?) -> Int32?]")
        expect(populated_blocks(local_variable_read_node9)).to be_empty
        expect(call_call3[:blocks][:arguments][:reachable]).to be_nil
        expect(children(call_call3, :arguments).size).to eq(2)

        expect(argument_node9[:kind]).to eq(:argument)
        expect(argument_node9[:line]).to eql(14)
        expect(argument_node9[:fields].compact.size).to eq(1)
        expect(argument_node9[:fields].fetch(:parameter)).to eql(return_value7.fetch(:id))
        expect(populated_blocks(argument_node9).keys).to contain_exactly(:value)
        expect(argument_node9[:blocks][:value][:reachable]).to be_nil
        expect(children(argument_node9, :value).size).to eq(1)

        expect(integer_node4[:kind]).to eq(:integer)
        expect(integer_node4[:line]).to eql(14)
        expect(integer_node4[:fields].compact.size).to eq(1)
        expect(integer_node4[:fields].fetch(:value)).to eql(1)
        expect(populated_blocks(integer_node4)).to be_empty

        expect(argument_node10[:kind]).to eq(:argument)
        expect(argument_node10[:line]).to eql(14)
        expect(argument_node10[:fields].compact.size).to eq(2)
        expect(argument_node10[:fields].fetch(:name)).to eq(:j)
        expect(argument_node10[:fields].fetch(:parameter)).to eql(j_definition.fetch(:id))
        expect(populated_blocks(argument_node10).keys).to contain_exactly(:value)
        expect(argument_node10[:blocks][:value][:reachable]).to be_nil
        expect(children(argument_node10, :value).size).to eq(1)

        expect(integer_node5[:kind]).to eq(:integer)
        expect(integer_node5[:line]).to eql(14)
        expect(integer_node5[:fields].compact.size).to eq(1)
        expect(integer_node5[:fields].fetch(:value)).to eql(2)
        expect(populated_blocks(integer_node5)).to be_empty
      end
    end

    context "with a return and a break that may run after their calls end and ones that run inside them" do
      let(:source) { <<~RUBY }
        class BasicObject
          def initialize; end
        end
        class Object < BasicObject
          Primitive.builtin_def :proc, returns: Proc, parameters: {}
        end
        class Proc
          def call(...) = Primitive.proc_call(...)
        end
        class Exception
        end
        class StandardError < Exception
        end
        class LocalJumpError < StandardError
        end
        def keep(&b) = b
        def each1 = yield
        def f = proc { return nil }
        begin
          f.call
        rescue LocalJumpError => e
          e; nil
        end
        begin
          keep { break nil }.call
        rescue LocalJumpError => e
          e; nil
        end
        begin
          each1 { break nil }
          -> { return nil }.call
        rescue LocalJumpError => e
          e; nil
        end
      RUBY

      let(:basic_object_class) { statements.fetch(0) }
      let(:basic_object_class_scope) { children(basic_object_class, :body).fetch(0) }
      let(:initialize_method) { children(basic_object_class_scope, :body).fetch(0) }
      let(:initialize_method_scope) { children(initialize_method, :body).fetch(0) }
      let(:return_value) { children(initialize_method_scope, :variables).fetch(1) }
      let(:object_class) { statements.fetch(1) }
      let(:object_class_scope) { children(object_class, :body).fetch(0) }
      let(:proc_method) { children(object_class_scope, :body).fetch(0) }
      let(:proc_method_scope) { children(proc_method, :body).fetch(0) }
      let(:return_value2) { children(proc_method_scope, :variables).fetch(1) }
      let(:proc_class) { statements.fetch(2) }
      let(:proc_class_scope) { children(proc_class, :body).fetch(0) }
      let(:call_method) { children(proc_class_scope, :body).fetch(0) }
      let(:call_method_scope) { children(call_method, :body).fetch(0) }
      let(:return_value3) { children(call_method_scope, :variables).fetch(1) }
      let(:f_method) { statements.fetch(8) }
      let(:f_method_scope) { children(f_method, :body).fetch(0) }
      let(:proc_call) { children(f_method_scope, :body).fetch(0) }
      let(:block_node) { children(proc_call, :block).fetch(0) }
      let(:call_method2) { children(proc_class_scope, :body).fetch(1) }
      let(:call_method2_scope) { children(call_method2, :body).fetch(0) }
      let(:return_value4) { children(call_method2_scope, :variables).fetch(1) }
      let(:begin_node) { statements.fetch(10) }
      let(:call_call) { children(begin_node, :statements).fetch(0) }
      let(:keep_call) { children(call_call, :receiver).fetch(0) }
      let(:block_node2) { children(keep_call, :block).fetch(0) }
      let(:call_method3) { children(proc_class_scope, :body).fetch(2) }
      let(:call_method3_scope) { children(call_method3, :body).fetch(0) }
      let(:return_value5) { children(call_method3_scope, :variables).fetch(1) }
      let(:begin_node2) { statements.fetch(11) }
      let(:call_call2) { children(begin_node2, :statements).fetch(1) }
      let(:lambda_node) { children(call_call2, :receiver).fetch(0) }
      let(:keep_method) { statements.fetch(6) }
      let(:keep_method_scope) { children(keep_method, :body).fetch(0) }
      let(:return_value6) { children(keep_method_scope, :variables).fetch(2) }
      let(:b_definition) { children(keep_method_scope, :variables).fetch(1) }
      let(:each1_method) { statements.fetch(7) }
      let(:each1_method_scope) { children(each1_method, :body).fetch(0) }
      let(:return_value7) { children(each1_method_scope, :variables).fetch(1) }
      let(:return_value8) { children(each1_method_scope, :variables).fetch(2) }
      let(:each1_call) { children(begin_node2, :statements).fetch(0) }
      let(:block_node3) { children(each1_call, :block).fetch(0) }
      let(:return_value9) { children(f_method_scope, :variables).fetch(1) }
      let(:block_scope) { children(block_node, :body).fetch(0) }
      let(:return_value10) { children(block_scope, :variables).fetch(0) }
      let(:begin_node3) { statements.fetch(9) }
      let(:rescue_node) { children(begin_node3, :rescue_clauses).fetch(0) }
      let(:e_definition) { children(rescue_node, :variables).fetch(0) }
      let(:block_node2_scope) { children(block_node2, :body).fetch(0) }
      let(:return_value11) { children(block_node2_scope, :variables).fetch(0) }
      let(:rescue_node2) { children(begin_node, :rescue_clauses).fetch(0) }
      let(:e_definition2) { children(rescue_node2, :variables).fetch(0) }
      let(:block_node3_scope) { children(block_node3, :body).fetch(0) }
      let(:return_value12) { children(block_node3_scope, :variables).fetch(0) }
      let(:lambda_scope) { children(lambda_node, :body).fetch(0) }
      let(:return_value13) { children(lambda_scope, :variables).fetch(0) }
      let(:rescue_node3) { children(begin_node2, :rescue_clauses).fetch(0) }
      let(:e_definition3) { children(rescue_node3, :variables).fetch(0) }
      let(:exception_class) { statements.fetch(3) }
      let(:standard_error_class) { statements.fetch(4) }
      let(:local_jump_error_class) { statements.fetch(5) }
      let(:constant_read_node) { children(basic_object_class, :constant_path).fetch(0) }
      let(:variable_definition_node) { children(basic_object_class_scope, :variables).fetch(0) }
      let(:variable_definition_node2) { children(initialize_method_scope, :variables).fetch(0) }
      let(:constant_read_node2) { children(object_class, :constant_path).fetch(0) }
      let(:variable_definition_node3) { children(object_class_scope, :variables).fetch(0) }
      let(:variable_definition_node4) { children(proc_method_scope, :variables).fetch(0) }
      let(:constant_read_node3) { children(proc_class, :constant_path).fetch(0) }
      let(:variable_definition_node5) { children(proc_class_scope, :variables).fetch(0) }
      let(:variable_definition_node6) { children(call_method_scope, :variables).fetch(0) }
      let(:proc_call_node) { children(call_method_scope, :body).fetch(0) }
      let(:call_block_parameter) { children(call_method, :block_parameter).fetch(0) }
      let(:call_block_definition) { children(call_method_scope, :variables).fetch(2) }
      let(:call_block_argument) { children(proc_call_node, :block).fetch(0) }
      let(:call_block_read) { children(call_block_argument, :expression).fetch(0) }
      let(:variable_definition_node7) { children(call_method2_scope, :variables).fetch(0) }
      let(:proc_call_node2) { children(call_method2_scope, :body).fetch(0) }
      let(:call_method2_block_parameter) { children(call_method2, :block_parameter).fetch(0) }
      let(:call_method2_block_definition) { children(call_method2_scope, :variables).fetch(2) }
      let(:call_method2_block_argument) { children(proc_call_node2, :block).fetch(0) }
      let(:call_method2_block_read) { children(call_method2_block_argument, :expression).fetch(0) }
      let(:variable_definition_node8) { children(call_method3_scope, :variables).fetch(0) }
      let(:proc_call_node3) { children(call_method3_scope, :body).fetch(0) }
      let(:call_method3_block_parameter) { children(call_method3, :block_parameter).fetch(0) }
      let(:call_method3_block_definition) { children(call_method3_scope, :variables).fetch(2) }
      let(:call_method3_block_argument) { children(proc_call_node3, :block).fetch(0) }
      let(:call_method3_block_read) { children(call_method3_block_argument, :expression).fetch(0) }
      let(:constant_read_node4) { children(exception_class, :constant_path).fetch(0) }
      let(:scope_node) { children(exception_class, :body).fetch(0) }
      let(:variable_definition_node9) { children(scope_node, :variables).fetch(0) }
      let(:constant_read_node5) { children(standard_error_class, :constant_path).fetch(0) }
      let(:scope_node2) { children(standard_error_class, :body).fetch(0) }
      let(:variable_definition_node10) { children(scope_node2, :variables).fetch(0) }
      let(:constant_read_node6) { children(local_jump_error_class, :constant_path).fetch(0) }
      let(:scope_node3) { children(local_jump_error_class, :body).fetch(0) }
      let(:variable_definition_node11) { children(scope_node3, :variables).fetch(0) }
      let(:parameter_node) { children(keep_method, :block_parameter).fetch(0) }
      let(:variable_definition_node12) { children(keep_method_scope, :variables).fetch(0) }
      let(:local_variable_read_node) { children(keep_method_scope, :body).fetch(0) }
      let(:parameter_node2) { children(each1_method, :block_parameter).fetch(0) }
      let(:variable_definition_node13) { children(each1_method_scope, :variables).fetch(0) }
      let(:yield_node) { children(each1_method_scope, :body).fetch(0) }
      let(:variable_definition_node14) { children(f_method_scope, :variables).fetch(0) }
      let(:return_node) { children(block_scope, :body).fetch(0) }
      let(:nil_node) { children(return_node, :value).fetch(0) }
      let(:call_node) { children(begin_node3, :statements).fetch(0) }
      let(:call_node2) { children(call_node, :receiver).fetch(0) }
      let(:constant_read_node7) { children(rescue_node, :exceptions).fetch(0) }
      let(:local_variable_read_node2) { children(rescue_node, :statements).fetch(0) }
      let(:nil_node2) { children(rescue_node, :statements).fetch(1) }
      let(:break_node) { children(block_node2_scope, :body).fetch(0) }
      let(:nil_node3) { children(break_node, :value).fetch(0) }
      let(:constant_read_node8) { children(rescue_node2, :exceptions).fetch(0) }
      let(:local_variable_read_node3) { children(rescue_node2, :statements).fetch(0) }
      let(:nil_node4) { children(rescue_node2, :statements).fetch(1) }
      let(:constant_read_node9) { children(rescue_node3, :exceptions).fetch(0) }
      let(:local_variable_read_node4) { children(rescue_node3, :statements).fetch(0) }
      let(:nil_node5) { children(rescue_node3, :statements).fetch(1) }
      let(:break_node2) { children(block_node3_scope, :body).fetch(0) }
      let(:nil_node6) { children(break_node2, :value).fetch(0) }
      let(:return_node2) { children(lambda_scope, :body).fetch(0) }
      let(:nil_node7) { children(return_node2, :value).fetch(0) }

      it do # rubocop:disable Metrics/BlockLength
        expect(variable_definitions.size).to eq(1)

        expect(self_definition[:kind]).to eq(:variable_definition)
        expect(self_definition[:line]).to be_nil
        expect(self_definition[:fields].compact.size).to eq(2)
        expect(self_definition[:fields].fetch(:name)).to eq(:self)
        expect(self_definition[:fields].fetch(:type)).to eq(:Object)
        expect(populated_blocks(self_definition)).to be_empty
        expect(statements.size).to eq(12)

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
        expect(variable_definition_node2[:fields].fetch(:type)).to eq(:LocalJumpError)
        expect(populated_blocks(variable_definition_node2)).to be_empty

        expect(return_value[:kind]).to eq(:variable_definition)
        expect(return_value[:line]).to be_nil
        expect(return_value[:fields].compact.size).to eq(1)
        expect(return_value[:fields].fetch(:type)).to eq(:nil)
        expect(populated_blocks(return_value)).to be_empty

        expect(object_class[:kind]).to eq(:class)
        expect(object_class[:line]).to eql(4)
        expect(object_class[:fields].compact.size).to eq(1)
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
        expect(children(object_class, :body).size).to eq(1)

        expect(object_class_scope[:kind]).to eq(:scope)
        expect(object_class_scope[:line]).to eql(4)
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
        expect(object_class_scope[:blocks][:body][:reachable]).to be_nil
        expect(children(object_class_scope, :body).size).to eq(1)

        expect(proc_method[:kind]).to eq(:method_definition)
        expect(proc_method[:line]).to eql(5)
        expect(proc_method[:fields].compact.size).to eq(4)
        expect(proc_method[:fields].fetch(:name)).to eq(:proc)
        expect(proc_method[:fields].fetch(:kind)).to eq(:builtin_def)
        expect(proc_method[:fields].fetch(:forwarding)).to be(false)
        expect(proc_method[:fields].fetch(:return_variable)).to eql(return_value2.fetch(:id))
        expect(populated_blocks(proc_method).keys).to contain_exactly(:body)
        expect(proc_method[:blocks][:body][:reachable]).to be_nil
        expect(children(proc_method, :body).size).to eq(1)

        expect(proc_method_scope[:kind]).to eq(:scope)
        expect(proc_method_scope[:line]).to eql(5)
        expect(proc_method_scope[:fields].compact).to be_empty
        expect(populated_blocks(proc_method_scope).keys).to contain_exactly(:variables)
        expect(proc_method_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(proc_method_scope, :variables).size).to eq(2)

        expect(variable_definition_node4[:kind]).to eq(:variable_definition)
        expect(variable_definition_node4[:line]).to be_nil
        expect(variable_definition_node4[:fields].compact.size).to eq(1)
        expect(variable_definition_node4[:fields].fetch(:name)).to eq(:self)
        expect(populated_blocks(variable_definition_node4)).to be_empty

        expect(return_value2[:kind]).to eq(:variable_definition)
        expect(return_value2[:line]).to be_nil
        expect(return_value2[:fields].compact.size).to eq(1)
        expect(return_value2[:fields].fetch(:type)).to eq(:Proc)
        expect(populated_blocks(return_value2)).to be_empty

        expect(proc_class[:kind]).to eq(:class)
        expect(proc_class[:line]).to eql(7)
        expect(proc_class[:fields].compact.size).to eq(1)
        expect(proc_class[:fields].fetch(:ancestors)).to eq(%i[Proc Object BasicObject])
        expect(populated_blocks(proc_class).keys).to contain_exactly(:constant_path, :body)
        expect(proc_class[:blocks][:constant_path][:reachable]).to be_nil
        expect(children(proc_class, :constant_path).size).to eq(1)

        expect(constant_read_node3[:kind]).to eq(:constant_read)
        expect(constant_read_node3[:line]).to eql(7)
        expect(constant_read_node3[:fields].compact.size).to eq(2)
        expect(constant_read_node3[:fields].fetch(:name)).to eq(:Proc)
        expect(constant_read_node3[:fields].fetch(:qualified)).to be(false)
        expect(populated_blocks(constant_read_node3)).to be_empty
        expect(children(proc_class, :body).size).to eq(1)

        expect(proc_class_scope[:kind]).to eq(:scope)
        expect(proc_class_scope[:line]).to eql(7)
        expect(proc_class_scope[:fields].compact).to be_empty
        expect(populated_blocks(proc_class_scope).keys).to contain_exactly(:variables, :body)
        expect(proc_class_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(proc_class_scope, :variables).size).to eq(1)

        expect(variable_definition_node5[:kind]).to eq(:variable_definition)
        expect(variable_definition_node5[:line]).to be_nil
        expect(variable_definition_node5[:fields].compact.size).to eq(2)
        expect(variable_definition_node5[:fields].fetch(:name)).to eq(:self)
        expect(variable_definition_node5[:fields].fetch(:type)).to eq(:"#<Class:Proc>")
        expect(populated_blocks(variable_definition_node5)).to be_empty
        expect(children(proc_class_scope, :body).size).to eq(3)

        expect(call_method[:kind]).to eq(:method_definition)
        expect(call_method[:line]).to eql(8)
        expect(call_method[:fields].compact.size).to eq(4)
        expect(call_method[:fields].fetch(:name)).to eq(:call)
        expect(call_method[:fields].fetch(:kind)).to eq(:def)
        expect(call_method[:fields].fetch(:forwarding)).to be(true)
        expect(call_method[:fields].fetch(:return_variable)).to eql(return_value3.fetch(:id))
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
        expect(call_method_scope[:line]).to eql(8)
        expect(call_method_scope[:fields].compact).to be_empty
        expect(populated_blocks(call_method_scope).keys).to contain_exactly(:variables, :body)
        expect(call_method_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(call_method_scope, :variables).size).to eq(3)

        expect(variable_definition_node6[:kind]).to eq(:variable_definition)
        expect(variable_definition_node6[:line]).to be_nil
        expect(variable_definition_node6[:fields].compact.size).to eq(2)
        expect(variable_definition_node6[:fields].fetch(:name)).to eq(:self)
        expect(variable_definition_node6[:fields].fetch(:type)).to eq(:"Proc[() -> never]")
        expect(populated_blocks(variable_definition_node6)).to be_empty

        expect(return_value3[:kind]).to eq(:variable_definition)
        expect(return_value3[:line]).to be_nil
        expect(return_value3[:fields].compact.size).to eq(1)
        expect(return_value3[:fields].fetch(:type)).to eq(:never)
        expect(populated_blocks(return_value3)).to be_empty

        expect(call_block_definition[:kind]).to eq(:variable_definition)
        expect(call_block_definition[:line]).to be_nil
        expect(call_block_definition[:fields].compact.size).to eq(1)
        expect(call_block_definition[:fields].fetch(:type)).to eq(:nil)
        expect(populated_blocks(call_block_definition)).to be_empty
        expect(call_method_scope[:blocks][:body][:reachable]).to be_nil
        expect(children(call_method_scope, :body).size).to eq(1)

        expect(proc_call_node[:kind]).to eq(:proc_call)
        expect(proc_call_node[:line]).to eql(8)
        expect(proc_call_node[:fields].compact.size).to eq(3)
        expect(proc_call_node[:fields].fetch(:forwarding)).to be(true)
        expect(proc_call_node[:fields][:callees]).to match([eql(block_node.fetch(:id))])
        expect(proc_call_node[:fields].fetch(:type)).to eq(:never)
        expect(populated_blocks(proc_call_node).keys).to contain_exactly(:block)
        expect(proc_call_node[:blocks][:block][:reachable]).to be_nil
        expect(children(proc_call_node, :block).size).to eq(1)

        expect(call_block_argument[:kind]).to eq(:block_argument)
        expect(call_block_argument[:line]).to eql(8)
        expect(call_block_argument[:fields].compact).to be_empty
        expect(populated_blocks(call_block_argument).keys).to contain_exactly(:expression)
        expect(call_block_argument[:blocks][:expression][:reachable]).to be_nil
        expect(children(call_block_argument, :expression).size).to eq(1)

        expect(call_block_read[:kind]).to eq(:local_variable_read)
        expect(call_block_read[:line]).to eql(8)
        expect(call_block_read[:fields].compact.size).to eq(2)
        expect(call_block_read[:fields].fetch(:type)).to eq(:nil)
        expect(call_block_read[:fields].fetch(:variable)).to eql(call_block_definition.fetch(:id))
        expect(populated_blocks(call_block_read)).to be_empty

        expect(call_method2[:kind]).to eq(:method_definition)
        expect(call_method2[:line]).to eql(8)
        expect(call_method2[:fields].compact.size).to eq(4)
        expect(call_method2[:fields].fetch(:name)).to eq(:call)
        expect(call_method2[:fields].fetch(:kind)).to eq(:def)
        expect(call_method2[:fields].fetch(:forwarding)).to be(true)
        expect(call_method2[:fields].fetch(:return_variable)).to eql(return_value4.fetch(:id))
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
        expect(call_method2_scope[:line]).to eql(8)
        expect(call_method2_scope[:fields].compact).to be_empty
        expect(populated_blocks(call_method2_scope).keys).to contain_exactly(:variables, :body)
        expect(call_method2_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(call_method2_scope, :variables).size).to eq(3)

        expect(variable_definition_node7[:kind]).to eq(:variable_definition)
        expect(variable_definition_node7[:line]).to be_nil
        expect(variable_definition_node7[:fields].compact.size).to eq(2)
        expect(variable_definition_node7[:fields].fetch(:name)).to eq(:self)
        expect(variable_definition_node7[:fields].fetch(:type)).to eq(:"Proc[() -> never]")
        expect(populated_blocks(variable_definition_node7)).to be_empty

        expect(return_value4[:kind]).to eq(:variable_definition)
        expect(return_value4[:line]).to be_nil
        expect(return_value4[:fields].compact.size).to eq(1)
        expect(return_value4[:fields].fetch(:type)).to eq(:never)
        expect(populated_blocks(return_value4)).to be_empty

        expect(call_method2_block_definition[:kind]).to eq(:variable_definition)
        expect(call_method2_block_definition[:line]).to be_nil
        expect(call_method2_block_definition[:fields].compact.size).to eq(1)
        expect(call_method2_block_definition[:fields].fetch(:type)).to eq(:nil)
        expect(populated_blocks(call_method2_block_definition)).to be_empty
        expect(call_method2_scope[:blocks][:body][:reachable]).to be_nil
        expect(children(call_method2_scope, :body).size).to eq(1)

        expect(proc_call_node2[:kind]).to eq(:proc_call)
        expect(proc_call_node2[:line]).to eql(8)
        expect(proc_call_node2[:fields].compact.size).to eq(3)
        expect(proc_call_node2[:fields].fetch(:forwarding)).to be(true)
        expect(proc_call_node2[:fields].fetch(:callees)).to match([eql(block_node2.fetch(:id))])
        expect(proc_call_node2[:fields].fetch(:type)).to eq(:never)
        expect(populated_blocks(proc_call_node2).keys).to contain_exactly(:block)
        expect(proc_call_node2[:blocks][:block][:reachable]).to be_nil
        expect(children(proc_call_node2, :block).size).to eq(1)

        expect(call_method2_block_argument[:kind]).to eq(:block_argument)
        expect(call_method2_block_argument[:line]).to eql(8)
        expect(call_method2_block_argument[:fields].compact).to be_empty
        expect(populated_blocks(call_method2_block_argument).keys).to contain_exactly(:expression)
        expect(call_method2_block_argument[:blocks][:expression][:reachable]).to be_nil
        expect(children(call_method2_block_argument, :expression).size).to eq(1)

        expect(call_method2_block_read[:kind]).to eq(:local_variable_read)
        expect(call_method2_block_read[:line]).to eql(8)
        expect(call_method2_block_read[:fields].compact.size).to eq(2)
        expect(call_method2_block_read[:fields].fetch(:type)).to eq(:nil)
        expect(call_method2_block_read[:fields].fetch(:variable)).to eql(call_method2_block_definition.fetch(:id))
        expect(populated_blocks(call_method2_block_read)).to be_empty

        expect(call_method3[:kind]).to eq(:method_definition)
        expect(call_method3[:line]).to eql(8)
        expect(call_method3[:fields].compact.size).to eq(4)
        expect(call_method3[:fields].fetch(:name)).to eq(:call)
        expect(call_method3[:fields].fetch(:kind)).to eq(:def)
        expect(call_method3[:fields].fetch(:forwarding)).to be(true)
        expect(call_method3[:fields].fetch(:return_variable)).to eql(return_value5.fetch(:id))
        expect(populated_blocks(call_method3).keys).to contain_exactly(:block_parameter, :body)
        expect(call_method3[:blocks][:block_parameter][:reachable]).to be_nil
        expect(children(call_method3, :block_parameter).size).to eq(1)

        expect(call_method3_block_parameter[:kind]).to eq(:parameter)
        expect(call_method3_block_parameter[:line]).to be_nil
        expect(call_method3_block_parameter[:fields].compact.size).to eq(1)
        expect(call_method3_block_parameter[:fields].fetch(:variable)).to eql(call_method3_block_definition.fetch(:id))
        expect(populated_blocks(call_method3_block_parameter)).to be_empty
        expect(call_method3[:blocks][:body][:reachable]).to be_nil
        expect(children(call_method3, :body).size).to eq(1)

        expect(call_method3_scope[:kind]).to eq(:scope)
        expect(call_method3_scope[:line]).to eql(8)
        expect(call_method3_scope[:fields].compact).to be_empty
        expect(populated_blocks(call_method3_scope).keys).to contain_exactly(:variables, :body)
        expect(call_method3_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(call_method3_scope, :variables).size).to eq(3)

        expect(variable_definition_node8[:kind]).to eq(:variable_definition)
        expect(variable_definition_node8[:line]).to be_nil
        expect(variable_definition_node8[:fields].compact.size).to eq(2)
        expect(variable_definition_node8[:fields].fetch(:name)).to eq(:self)
        expect(variable_definition_node8[:fields].fetch(:type)).to eq(:"Proc[() -> nil]")
        expect(populated_blocks(variable_definition_node8)).to be_empty

        expect(return_value5[:kind]).to eq(:variable_definition)
        expect(return_value5[:line]).to be_nil
        expect(return_value5[:fields].compact.size).to eq(1)
        expect(return_value5[:fields].fetch(:type)).to eq(:nil)
        expect(populated_blocks(return_value5)).to be_empty

        expect(call_method3_block_definition[:kind]).to eq(:variable_definition)
        expect(call_method3_block_definition[:line]).to be_nil
        expect(call_method3_block_definition[:fields].compact.size).to eq(1)
        expect(call_method3_block_definition[:fields].fetch(:type)).to eq(:nil)
        expect(populated_blocks(call_method3_block_definition)).to be_empty
        expect(call_method3_scope[:blocks][:body][:reachable]).to be_nil
        expect(children(call_method3_scope, :body).size).to eq(1)

        expect(proc_call_node3[:kind]).to eq(:proc_call)
        expect(proc_call_node3[:line]).to eql(8)
        expect(proc_call_node3[:fields].compact.size).to eq(3)
        expect(proc_call_node3[:fields].fetch(:forwarding)).to be(true)
        expect(proc_call_node3[:fields].fetch(:callees)).to match([eql(lambda_node.fetch(:id))])
        expect(proc_call_node3[:fields].fetch(:type)).to eq(:nil)
        expect(populated_blocks(proc_call_node3).keys).to contain_exactly(:block)
        expect(proc_call_node3[:blocks][:block][:reachable]).to be_nil
        expect(children(proc_call_node3, :block).size).to eq(1)

        expect(call_method3_block_argument[:kind]).to eq(:block_argument)
        expect(call_method3_block_argument[:line]).to eql(8)
        expect(call_method3_block_argument[:fields].compact).to be_empty
        expect(populated_blocks(call_method3_block_argument).keys).to contain_exactly(:expression)
        expect(call_method3_block_argument[:blocks][:expression][:reachable]).to be_nil
        expect(children(call_method3_block_argument, :expression).size).to eq(1)

        expect(call_method3_block_read[:kind]).to eq(:local_variable_read)
        expect(call_method3_block_read[:line]).to eql(8)
        expect(call_method3_block_read[:fields].compact.size).to eq(2)
        expect(call_method3_block_read[:fields].fetch(:type)).to eq(:nil)
        expect(call_method3_block_read[:fields].fetch(:variable)).to eql(call_method3_block_definition.fetch(:id))
        expect(populated_blocks(call_method3_block_read)).to be_empty

        expect(exception_class[:kind]).to eq(:class)
        expect(exception_class[:line]).to eql(10)
        expect(exception_class[:fields].compact.size).to eq(2)
        expect(exception_class[:fields].fetch(:type)).to eq(:nil)
        expect(exception_class[:fields].fetch(:ancestors)).to eq(%i[Exception Object BasicObject])
        expect(populated_blocks(exception_class).keys).to contain_exactly(:constant_path, :body)
        expect(exception_class[:blocks][:constant_path][:reachable]).to be_nil
        expect(children(exception_class, :constant_path).size).to eq(1)

        expect(constant_read_node4[:kind]).to eq(:constant_read)
        expect(constant_read_node4[:line]).to eql(10)
        expect(constant_read_node4[:fields].compact.size).to eq(2)
        expect(constant_read_node4[:fields].fetch(:name)).to eq(:Exception)
        expect(constant_read_node4[:fields].fetch(:qualified)).to be(false)
        expect(populated_blocks(constant_read_node4)).to be_empty
        expect(exception_class[:blocks][:body][:reachable]).to be_nil
        expect(children(exception_class, :body).size).to eq(1)

        expect(scope_node[:kind]).to eq(:scope)
        expect(scope_node[:line]).to eql(10)
        expect(scope_node[:fields].compact).to be_empty
        expect(populated_blocks(scope_node).keys).to contain_exactly(:variables)
        expect(scope_node[:blocks][:variables][:reachable]).to be_nil
        expect(children(scope_node, :variables).size).to eq(1)

        expect(variable_definition_node9[:kind]).to eq(:variable_definition)
        expect(variable_definition_node9[:line]).to be_nil
        expect(variable_definition_node9[:fields].compact.size).to eq(2)
        expect(variable_definition_node9[:fields].fetch(:name)).to eq(:self)
        expect(variable_definition_node9[:fields].fetch(:type)).to eq(:"#<Class:Exception>")
        expect(populated_blocks(variable_definition_node9)).to be_empty

        expect(standard_error_class[:kind]).to eq(:class)
        expect(standard_error_class[:line]).to eql(12)
        expect(standard_error_class[:fields].compact.size).to eq(2)
        expect(standard_error_class[:fields].fetch(:type)).to eq(:nil)
        expect(standard_error_class[:fields].fetch(:ancestors)).to eq(%i[StandardError Exception Object BasicObject])
        expect(populated_blocks(standard_error_class).keys).to contain_exactly(:constant_path, :body)
        expect(standard_error_class[:blocks][:constant_path][:reachable]).to be_nil
        expect(children(standard_error_class, :constant_path).size).to eq(1)

        expect(constant_read_node5[:kind]).to eq(:constant_read)
        expect(constant_read_node5[:line]).to eql(12)
        expect(constant_read_node5[:fields].compact.size).to eq(2)
        expect(constant_read_node5[:fields].fetch(:name)).to eq(:StandardError)
        expect(constant_read_node5[:fields].fetch(:qualified)).to be(false)
        expect(populated_blocks(constant_read_node5)).to be_empty
        expect(standard_error_class[:blocks][:body][:reachable]).to be_nil
        expect(children(standard_error_class, :body).size).to eq(1)

        expect(scope_node2[:kind]).to eq(:scope)
        expect(scope_node2[:line]).to eql(12)
        expect(scope_node2[:fields].compact).to be_empty
        expect(populated_blocks(scope_node2).keys).to contain_exactly(:variables)
        expect(scope_node2[:blocks][:variables][:reachable]).to be_nil
        expect(children(scope_node2, :variables).size).to eq(1)

        expect(variable_definition_node10[:kind]).to eq(:variable_definition)
        expect(variable_definition_node10[:line]).to be_nil
        expect(variable_definition_node10[:fields].compact.size).to eq(2)
        expect(variable_definition_node10[:fields].fetch(:name)).to eq(:self)
        expect(variable_definition_node10[:fields].fetch(:type)).to eq(:"#<Class:StandardError>")
        expect(populated_blocks(variable_definition_node10)).to be_empty

        expect(local_jump_error_class[:kind]).to eq(:class)
        expect(local_jump_error_class[:line]).to eql(14)
        expect(local_jump_error_class[:fields].compact.size).to eq(2)
        expect(local_jump_error_class[:fields].fetch(:type)).to eq(:nil)
        expect(local_jump_error_class[:fields].fetch(:ancestors)).to eq(%i[LocalJumpError StandardError Exception
                                                                           Object BasicObject])
        expect(populated_blocks(local_jump_error_class).keys).to contain_exactly(:constant_path, :body)
        expect(local_jump_error_class[:blocks][:constant_path][:reachable]).to be_nil
        expect(children(local_jump_error_class, :constant_path).size).to eq(1)

        expect(constant_read_node6[:kind]).to eq(:constant_read)
        expect(constant_read_node6[:line]).to eql(14)
        expect(constant_read_node6[:fields].compact.size).to eq(2)
        expect(constant_read_node6[:fields].fetch(:name)).to eq(:LocalJumpError)
        expect(constant_read_node6[:fields].fetch(:qualified)).to be(false)
        expect(populated_blocks(constant_read_node6)).to be_empty
        expect(local_jump_error_class[:blocks][:body][:reachable]).to be_nil
        expect(children(local_jump_error_class, :body).size).to eq(1)

        expect(scope_node3[:kind]).to eq(:scope)
        expect(scope_node3[:line]).to eql(14)
        expect(scope_node3[:fields].compact).to be_empty
        expect(populated_blocks(scope_node3).keys).to contain_exactly(:variables)
        expect(scope_node3[:blocks][:variables][:reachable]).to be_nil
        expect(children(scope_node3, :variables).size).to eq(1)

        expect(variable_definition_node11[:kind]).to eq(:variable_definition)
        expect(variable_definition_node11[:line]).to be_nil
        expect(variable_definition_node11[:fields].compact.size).to eq(2)
        expect(variable_definition_node11[:fields].fetch(:name)).to eq(:self)
        expect(variable_definition_node11[:fields].fetch(:type)).to eq(:"#<Class:LocalJumpError>")
        expect(populated_blocks(variable_definition_node11)).to be_empty

        expect(keep_method[:kind]).to eq(:method_definition)
        expect(keep_method[:line]).to eql(16)
        expect(keep_method[:fields].compact.size).to eq(4)
        expect(keep_method[:fields].fetch(:name)).to eq(:keep)
        expect(keep_method[:fields].fetch(:kind)).to eq(:def)
        expect(keep_method[:fields].fetch(:forwarding)).to be(false)
        expect(keep_method[:fields].fetch(:return_variable)).to eql(return_value6.fetch(:id))
        expect(populated_blocks(keep_method).keys).to contain_exactly(:block_parameter, :body)
        expect(keep_method[:blocks][:block_parameter][:reachable]).to be_nil
        expect(children(keep_method, :block_parameter).size).to eq(1)

        expect(parameter_node[:kind]).to eq(:parameter)
        expect(parameter_node[:line]).to eql(16)
        expect(parameter_node[:fields].compact.size).to eq(1)
        expect(parameter_node[:fields].fetch(:variable)).to eql(b_definition.fetch(:id))
        expect(populated_blocks(parameter_node)).to be_empty
        expect(keep_method[:blocks][:body][:reachable]).to be_nil
        expect(children(keep_method, :body).size).to eq(1)

        expect(keep_method_scope[:kind]).to eq(:scope)
        expect(keep_method_scope[:line]).to eql(16)
        expect(keep_method_scope[:fields].compact).to be_empty
        expect(populated_blocks(keep_method_scope).keys).to contain_exactly(:variables, :body)
        expect(keep_method_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(keep_method_scope, :variables).size).to eq(3)

        expect(variable_definition_node12[:kind]).to eq(:variable_definition)
        expect(variable_definition_node12[:line]).to be_nil
        expect(variable_definition_node12[:fields].compact.size).to eq(2)
        expect(variable_definition_node12[:fields].fetch(:name)).to eq(:self)
        expect(variable_definition_node12[:fields].fetch(:type)).to eq(:Object)
        expect(populated_blocks(variable_definition_node12)).to be_empty

        expect(b_definition[:kind]).to eq(:variable_definition)
        expect(b_definition[:line]).to be_nil
        expect(b_definition[:fields].compact.size).to eq(2)
        expect(b_definition[:fields].fetch(:name)).to eq(:b)
        expect(b_definition[:fields].fetch(:type)).to eq(:"Proc[() -> never]")
        expect(populated_blocks(b_definition)).to be_empty

        expect(return_value6[:kind]).to eq(:variable_definition)
        expect(return_value6[:line]).to be_nil
        expect(return_value6[:fields].compact.size).to eq(1)
        expect(return_value6[:fields].fetch(:type)).to eq(:"Proc[() -> never]")
        expect(populated_blocks(return_value6)).to be_empty
        expect(keep_method_scope[:blocks][:body][:reachable]).to be_nil
        expect(children(keep_method_scope, :body).size).to eq(1)

        expect(local_variable_read_node[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node[:line]).to eql(16)
        expect(local_variable_read_node[:fields].compact.size).to eq(2)
        expect(local_variable_read_node[:fields].fetch(:variable)).to eql(b_definition.fetch(:id))
        expect(local_variable_read_node[:fields].fetch(:type)).to eq(:"Proc[() -> never]")
        expect(populated_blocks(local_variable_read_node)).to be_empty

        expect(each1_method[:kind]).to eq(:method_definition)
        expect(each1_method[:line]).to eql(17)
        expect(each1_method[:fields].compact.size).to eq(4)
        expect(each1_method[:fields].fetch(:name)).to eq(:each1)
        expect(each1_method[:fields].fetch(:kind)).to eq(:def)
        expect(each1_method[:fields].fetch(:forwarding)).to be(false)
        expect(each1_method[:fields].fetch(:return_variable)).to eql(return_value7.fetch(:id))
        expect(populated_blocks(each1_method).keys).to contain_exactly(:block_parameter, :body)
        expect(each1_method[:blocks][:block_parameter][:reachable]).to be_nil
        expect(children(each1_method, :block_parameter).size).to eq(1)

        expect(parameter_node2[:kind]).to eq(:parameter)
        expect(parameter_node2[:line]).to be_nil
        expect(parameter_node2[:fields].compact.size).to eq(1)
        expect(parameter_node2[:fields].fetch(:variable)).to eql(return_value8.fetch(:id))
        expect(populated_blocks(parameter_node2)).to be_empty
        expect(each1_method[:blocks][:body][:reachable]).to be_nil
        expect(children(each1_method, :body).size).to eq(1)

        expect(each1_method_scope[:kind]).to eq(:scope)
        expect(each1_method_scope[:line]).to eql(17)
        expect(each1_method_scope[:fields].compact).to be_empty
        expect(populated_blocks(each1_method_scope).keys).to contain_exactly(:variables, :body)
        expect(each1_method_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(each1_method_scope, :variables).size).to eq(3)

        expect(variable_definition_node13[:kind]).to eq(:variable_definition)
        expect(variable_definition_node13[:line]).to be_nil
        expect(variable_definition_node13[:fields].compact.size).to eq(2)
        expect(variable_definition_node13[:fields].fetch(:name)).to eq(:self)
        expect(variable_definition_node13[:fields].fetch(:type)).to eq(:Object)
        expect(populated_blocks(variable_definition_node13)).to be_empty

        expect(return_value7[:kind]).to eq(:variable_definition)
        expect(return_value7[:line]).to be_nil
        expect(return_value7[:fields].compact.size).to eq(1)
        expect(return_value7[:fields].fetch(:type)).to eq(:never)
        expect(populated_blocks(return_value7)).to be_empty

        expect(return_value8[:kind]).to eq(:variable_definition)
        expect(return_value8[:line]).to be_nil
        expect(return_value8[:fields].compact.size).to eq(1)
        expect(return_value8[:fields].fetch(:type)).to eq(:"Proc[() -> never]")
        expect(populated_blocks(return_value8)).to be_empty
        expect(each1_method_scope[:blocks][:body][:reachable]).to be_nil
        expect(children(each1_method_scope, :body).size).to eq(1)

        expect(yield_node[:kind]).to eq(:yield)
        expect(yield_node[:line]).to eql(17)
        expect(yield_node[:fields].compact.size).to eq(3)
        expect(yield_node[:fields].fetch(:block_parameter)).to eql(return_value8.fetch(:id))
        expect(yield_node[:fields].fetch(:callees)).to match([eql(block_node3.fetch(:id))])
        expect(yield_node[:fields].fetch(:type)).to eq(:never)
        expect(populated_blocks(yield_node)).to be_empty

        expect(f_method[:kind]).to eq(:method_definition)
        expect(f_method[:line]).to eql(18)
        expect(f_method[:fields].compact.size).to eq(4)
        expect(f_method[:fields].fetch(:name)).to eq(:f)
        expect(f_method[:fields].fetch(:kind)).to eq(:def)
        expect(f_method[:fields].fetch(:forwarding)).to be(false)
        expect(f_method[:fields].fetch(:return_variable)).to eql(return_value9.fetch(:id))
        expect(populated_blocks(f_method).keys).to contain_exactly(:body)
        expect(children(f_method, :body).size).to eq(1)

        expect(f_method_scope[:kind]).to eq(:scope)
        expect(f_method_scope[:line]).to eql(18)
        expect(f_method_scope[:fields].compact).to be_empty
        expect(populated_blocks(f_method_scope).keys).to contain_exactly(:variables, :body)
        expect(f_method_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(f_method_scope, :variables).size).to eq(2)

        expect(variable_definition_node14[:kind]).to eq(:variable_definition)
        expect(variable_definition_node14[:line]).to be_nil
        expect(variable_definition_node14[:fields].compact.size).to eq(2)
        expect(variable_definition_node14[:fields].fetch(:name)).to eq(:self)
        expect(variable_definition_node14[:fields].fetch(:type)).to eq(:Object)
        expect(populated_blocks(variable_definition_node14)).to be_empty

        expect(return_value9[:kind]).to eq(:variable_definition)
        expect(return_value9[:line]).to be_nil
        expect(return_value9[:fields].compact.size).to eq(1)
        expect(return_value9[:fields].fetch(:type)).to eq(:"Proc[() -> never]")
        expect(populated_blocks(return_value9)).to be_empty
        expect(children(f_method_scope, :body).size).to eq(1)

        expect(proc_call[:kind]).to eq(:call)
        expect(proc_call[:line]).to eql(18)
        expect(proc_call[:fields].compact.size).to eq(6)
        expect(proc_call[:fields].fetch(:name)).to eq(:proc)
        expect(proc_call[:fields].fetch(:safe_navigation)).to be(false)
        expect(proc_call[:fields].fetch(:forwarding)).to be(false)
        expect(proc_call[:fields].fetch(:attribute_write)).to be(false)
        expect(proc_call[:fields].fetch(:callee)).to eql(proc_method.fetch(:id))
        expect(proc_call[:fields].fetch(:type)).to eq(:"Proc[() -> never]")
        expect(populated_blocks(proc_call).keys).to contain_exactly(:block)
        expect(proc_call[:blocks][:block][:reachable]).to be_nil
        expect(children(proc_call, :block).size).to eq(1)

        expect(block_node[:kind]).to eq(:block)
        expect(block_node[:line]).to eql(18)
        expect(block_node[:fields].compact.size).to eq(2)
        expect(block_node[:fields].fetch(:trailing_comma)).to be(false)
        expect(block_node[:fields].fetch(:return_variable)).to eql(return_value10.fetch(:id))
        expect(populated_blocks(block_node).keys).to contain_exactly(:body)
        expect(block_node[:blocks][:body][:reachable]).to be_nil
        expect(children(block_node, :body).size).to eq(1)

        expect(block_scope[:kind]).to eq(:scope)
        expect(block_scope[:line]).to eql(18)
        expect(block_scope[:fields].compact).to be_empty
        expect(populated_blocks(block_scope).keys).to contain_exactly(:variables, :body)
        expect(block_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(block_scope, :variables).size).to eq(1)

        expect(return_value10[:kind]).to eq(:variable_definition)
        expect(return_value10[:line]).to be_nil
        expect(return_value10[:fields].compact.size).to eq(1)
        expect(return_value10[:fields].fetch(:type)).to eq(:never)
        expect(populated_blocks(return_value10)).to be_empty
        expect(block_scope[:blocks][:body][:reachable]).to be_nil
        expect(children(block_scope, :body).size).to eq(1)

        expect(return_node[:kind]).to eq(:return)
        expect(return_node[:line]).to eql(18)
        expect(return_node[:fields].compact.size).to eq(1)
        expect(return_node[:fields].fetch(:target)).to eql(f_method.fetch(:id))
        expect(populated_blocks(return_node).keys).to contain_exactly(:value, :failures)
        expect(return_node[:blocks][:value][:reachable]).to be_nil
        expect(children(return_node, :value).size).to eq(1)

        expect(nil_node[:kind]).to eq(:nil)
        expect(nil_node[:line]).to eql(18)
        expect(nil_node[:fields].compact).to be_empty
        expect(populated_blocks(nil_node)).to be_empty

        expect(begin_node3[:kind]).to eq(:begin)
        expect(begin_node3[:line]).to eql(19)
        expect(begin_node3[:fields].compact.size).to eq(1)
        expect(begin_node3[:fields].fetch(:type)).to eq(:nil)
        expect(populated_blocks(begin_node3).keys).to contain_exactly(:statements, :rescue_clauses)
        expect(begin_node3[:blocks][:statements][:reachable]).to be_nil
        expect(children(begin_node3, :statements).size).to eq(1)

        expect(call_node[:kind]).to eq(:call)
        expect(call_node[:line]).to eql(20)
        expect(call_node[:fields].compact.size).to eq(6)
        expect(call_node[:fields].fetch(:name)).to eq(:call)
        expect(call_node[:fields].fetch(:safe_navigation)).to be(false)
        expect(call_node[:fields].fetch(:forwarding)).to be(false)
        expect(call_node[:fields].fetch(:attribute_write)).to be(false)
        expect(call_node[:fields].fetch(:callee)).to eql(call_method.fetch(:id))
        expect(call_node[:fields].fetch(:type)).to eq(:never)
        expect(populated_blocks(call_node).keys).to contain_exactly(:receiver)
        expect(call_node[:blocks][:receiver][:reachable]).to be_nil
        expect(children(call_node, :receiver).size).to eq(1)

        expect(call_node2[:kind]).to eq(:call)
        expect(call_node2[:line]).to eql(20)
        expect(call_node2[:fields].compact.size).to eq(6)
        expect(call_node2[:fields].fetch(:name)).to eq(:f)
        expect(call_node2[:fields].fetch(:safe_navigation)).to be(false)
        expect(call_node2[:fields].fetch(:forwarding)).to be(false)
        expect(call_node2[:fields].fetch(:attribute_write)).to be(false)
        expect(call_node2[:fields].fetch(:callee)).to eql(f_method.fetch(:id))
        expect(call_node2[:fields].fetch(:type)).to eq(:"Proc[() -> never]")
        expect(populated_blocks(call_node2)).to be_empty
        expect(children(begin_node3, :rescue_clauses).size).to eq(1)

        expect(rescue_node[:kind]).to eq(:rescue)
        expect(rescue_node[:line]).to eql(21)
        expect(rescue_node[:fields].compact.size).to eq(2)
        expect(rescue_node[:fields].fetch(:variable)).to eql(e_definition.fetch(:id))
        expect(rescue_node[:fields].fetch(:exception_class)).to eq(:LocalJumpError)
        expect(populated_blocks(rescue_node).keys).to contain_exactly(:exceptions, :variables, :statements)
        expect(rescue_node[:blocks][:exceptions][:reachable]).to be(true)
        expect(children(rescue_node, :exceptions).size).to eq(1)

        expect(constant_read_node7[:kind]).to eq(:constant_read)
        expect(constant_read_node7[:line]).to eql(21)
        expect(constant_read_node7[:fields].compact.size).to eq(4)
        expect(constant_read_node7[:fields].fetch(:name)).to eq(:LocalJumpError)
        expect(constant_read_node7[:fields].fetch(:qualified)).to be(false)
        expect(constant_read_node7[:fields].fetch(:type)).to eq(:"#<Class:LocalJumpError>")
        expect(constant_read_node7[:fields].fetch(:owners)).to match([:Object])
        expect(populated_blocks(constant_read_node7)).to be_empty
        expect(rescue_node[:blocks][:variables][:reachable]).to be_nil
        expect(children(rescue_node, :variables).size).to eq(1)

        expect(e_definition[:kind]).to eq(:variable_definition)
        expect(e_definition[:line]).to be_nil
        expect(e_definition[:fields].compact.size).to eq(2)
        expect(e_definition[:fields].fetch(:name)).to eq(:e)
        expect(e_definition[:fields].fetch(:type)).to eq(:LocalJumpError)
        expect(populated_blocks(e_definition)).to be_empty
        expect(rescue_node[:blocks][:statements][:reachable]).to be(true)
        expect(children(rescue_node, :statements).size).to eq(2)

        expect(local_variable_read_node2[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node2[:line]).to eql(22)
        expect(local_variable_read_node2[:fields].compact.size).to eq(2)
        expect(local_variable_read_node2[:fields].fetch(:variable)).to eql(e_definition.fetch(:id))
        expect(local_variable_read_node2[:fields].fetch(:type)).to eq(:LocalJumpError)
        expect(populated_blocks(local_variable_read_node2)).to be_empty

        expect(nil_node2[:kind]).to eq(:nil)
        expect(nil_node2[:line]).to eql(22)
        expect(nil_node2[:fields].compact).to be_empty
        expect(populated_blocks(nil_node2)).to be_empty

        expect(begin_node[:kind]).to eq(:begin)
        expect(begin_node[:line]).to eql(24)
        expect(begin_node[:fields].compact.size).to eq(1)
        expect(begin_node[:fields].fetch(:type)).to eq(:nil)
        expect(populated_blocks(begin_node).keys).to contain_exactly(:statements, :rescue_clauses)
        expect(children(begin_node, :statements).size).to eq(1)

        expect(call_call[:kind]).to eq(:call)
        expect(call_call[:line]).to eql(25)
        expect(call_call[:fields].compact.size).to eq(6)
        expect(call_call[:fields].fetch(:name)).to eq(:call)
        expect(call_call[:fields].fetch(:safe_navigation)).to be(false)
        expect(call_call[:fields].fetch(:forwarding)).to be(false)
        expect(call_call[:fields].fetch(:attribute_write)).to be(false)
        expect(call_call[:fields].fetch(:callee)).to eql(call_method2.fetch(:id))
        expect(call_call[:fields].fetch(:type)).to eq(:never)
        expect(populated_blocks(call_call).keys).to contain_exactly(:receiver)
        expect(children(call_call, :receiver).size).to eq(1)

        expect(keep_call[:kind]).to eq(:call)
        expect(keep_call[:line]).to eql(25)
        expect(keep_call[:fields].compact.size).to eq(6)
        expect(keep_call[:fields].fetch(:name)).to eq(:keep)
        expect(keep_call[:fields].fetch(:safe_navigation)).to be(false)
        expect(keep_call[:fields].fetch(:forwarding)).to be(false)
        expect(keep_call[:fields].fetch(:attribute_write)).to be(false)
        expect(keep_call[:fields].fetch(:callee)).to eql(keep_method.fetch(:id))
        expect(keep_call[:fields].fetch(:type)).to eq(:"Proc[() -> never]")
        expect(populated_blocks(keep_call).keys).to contain_exactly(:block)
        expect(keep_call[:blocks][:block][:reachable]).to be_nil
        expect(children(keep_call, :block).size).to eq(1)

        expect(block_node2[:kind]).to eq(:block)
        expect(block_node2[:line]).to eql(25)
        expect(block_node2[:fields].compact.size).to eq(2)
        expect(block_node2[:fields].fetch(:trailing_comma)).to be(false)
        expect(block_node2[:fields].fetch(:return_variable)).to eql(return_value11.fetch(:id))
        expect(populated_blocks(block_node2).keys).to contain_exactly(:body)
        expect(block_node2[:blocks][:body][:reachable]).to be_nil
        expect(children(block_node2, :body).size).to eq(1)

        expect(block_node2_scope[:kind]).to eq(:scope)
        expect(block_node2_scope[:line]).to eql(25)
        expect(block_node2_scope[:fields].compact).to be_empty
        expect(populated_blocks(block_node2_scope).keys).to contain_exactly(:variables, :body)
        expect(block_node2_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(block_node2_scope, :variables).size).to eq(1)

        expect(return_value11[:kind]).to eq(:variable_definition)
        expect(return_value11[:line]).to be_nil
        expect(return_value11[:fields].compact.size).to eq(1)
        expect(return_value11[:fields].fetch(:type)).to eq(:never)
        expect(populated_blocks(return_value11)).to be_empty
        expect(block_node2_scope[:blocks][:body][:reachable]).to be_nil
        expect(children(block_node2_scope, :body).size).to eq(1)

        expect(break_node[:kind]).to eq(:break)
        expect(break_node[:line]).to eql(25)
        expect(break_node[:fields].compact.size).to eq(1)
        expect(break_node[:fields].fetch(:target)).to eql(block_node2.fetch(:id))
        expect(populated_blocks(break_node).keys).to contain_exactly(:value, :failures)
        expect(break_node[:blocks][:value][:reachable]).to be_nil
        expect(children(break_node, :value).size).to eq(1)

        expect(nil_node3[:kind]).to eq(:nil)
        expect(nil_node3[:line]).to eql(25)
        expect(nil_node3[:fields].compact).to be_empty
        expect(populated_blocks(nil_node3)).to be_empty
        expect(children(begin_node, :rescue_clauses).size).to eq(1)

        expect(rescue_node2[:kind]).to eq(:rescue)
        expect(rescue_node2[:line]).to eql(26)
        expect(rescue_node2[:fields].compact.size).to eq(2)
        expect(rescue_node2[:fields].fetch(:variable)).to eql(e_definition2.fetch(:id))
        expect(rescue_node2[:fields].fetch(:exception_class)).to eq(:LocalJumpError)
        expect(populated_blocks(rescue_node2).keys).to contain_exactly(:exceptions, :variables, :statements)
        expect(rescue_node2[:blocks][:exceptions][:reachable]).to be(true)
        expect(children(rescue_node2, :exceptions).size).to eq(1)

        expect(constant_read_node8[:kind]).to eq(:constant_read)
        expect(constant_read_node8[:line]).to eql(26)
        expect(constant_read_node8[:fields].compact.size).to eq(4)
        expect(constant_read_node8[:fields].fetch(:name)).to eq(:LocalJumpError)
        expect(constant_read_node8[:fields].fetch(:qualified)).to be(false)
        expect(constant_read_node8[:fields].fetch(:type)).to eq(:"#<Class:LocalJumpError>")
        expect(constant_read_node8[:fields].fetch(:owners)).to match([:Object])
        expect(populated_blocks(constant_read_node8)).to be_empty
        expect(rescue_node2[:blocks][:variables][:reachable]).to be_nil
        expect(children(rescue_node2, :variables).size).to eq(1)

        expect(e_definition2[:kind]).to eq(:variable_definition)
        expect(e_definition2[:line]).to be_nil
        expect(e_definition2[:fields].compact.size).to eq(2)
        expect(e_definition2[:fields].fetch(:name)).to eq(:e)
        expect(e_definition2[:fields].fetch(:type)).to eq(:LocalJumpError)
        expect(populated_blocks(e_definition2)).to be_empty
        expect(rescue_node2[:blocks][:statements][:reachable]).to be(true)
        expect(children(rescue_node2, :statements).size).to eq(2)

        expect(local_variable_read_node3[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node3[:line]).to eql(27)
        expect(local_variable_read_node3[:fields].compact.size).to eq(2)
        expect(local_variable_read_node3[:fields].fetch(:variable)).to eql(e_definition2.fetch(:id))
        expect(local_variable_read_node3[:fields].fetch(:type)).to eq(:LocalJumpError)
        expect(populated_blocks(local_variable_read_node3)).to be_empty

        expect(nil_node4[:kind]).to eq(:nil)
        expect(nil_node4[:line]).to eql(27)
        expect(nil_node4[:fields].compact).to be_empty
        expect(populated_blocks(nil_node4)).to be_empty

        expect(begin_node2[:kind]).to eq(:begin)
        expect(begin_node2[:line]).to eql(29)
        expect(begin_node2[:fields].compact.size).to eq(1)
        expect(begin_node2[:fields].fetch(:type)).to eq(:nil)
        expect(populated_blocks(begin_node2).keys).to contain_exactly(:rescue_clauses, :statements)
        expect(begin_node2[:blocks][:rescue_clauses][:reachable]).to be_nil
        expect(children(begin_node2, :rescue_clauses).size).to eq(1)

        expect(rescue_node3[:kind]).to eq(:rescue)
        expect(rescue_node3[:line]).to eql(32)
        expect(rescue_node3[:fields].compact.size).to eq(1)
        expect(rescue_node3[:fields].fetch(:variable)).to eql(e_definition3.fetch(:id))
        expect(populated_blocks(rescue_node3).keys).to contain_exactly(:exceptions, :variables, :statements)
        expect(rescue_node3[:blocks][:exceptions][:reachable]).to be(false)
        expect(children(rescue_node3, :exceptions).size).to eq(1)

        expect(constant_read_node9[:kind]).to eq(:constant_read)
        expect(constant_read_node9[:line]).to eql(32)
        expect(constant_read_node9[:fields].compact.size).to eq(4)
        expect(constant_read_node9[:fields].fetch(:name)).to eq(:LocalJumpError)
        expect(constant_read_node9[:fields].fetch(:qualified)).to be(false)
        expect(constant_read_node9[:fields].fetch(:type)).to eq(:"#<Class:LocalJumpError>")
        expect(constant_read_node9[:fields].fetch(:owners)).to match([:Object])
        expect(populated_blocks(constant_read_node9)).to be_empty
        expect(rescue_node3[:blocks][:variables][:reachable]).to be_nil
        expect(children(rescue_node3, :variables).size).to eq(1)

        expect(e_definition3[:kind]).to eq(:variable_definition)
        expect(e_definition3[:line]).to be_nil
        expect(e_definition3[:fields].compact.size).to eq(2)
        expect(e_definition3[:fields].fetch(:name)).to eq(:e)
        expect(e_definition3[:fields].fetch(:type)).to eq(:nil)
        expect(populated_blocks(e_definition3)).to be_empty
        expect(rescue_node3[:blocks][:statements][:reachable]).to be(false)
        expect(children(rescue_node3, :statements).size).to eq(2)

        expect(local_variable_read_node4[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node4[:line]).to eql(33)
        expect(local_variable_read_node4[:fields].compact.size).to eq(2)
        expect(local_variable_read_node4[:fields].fetch(:variable)).to eql(e_definition3.fetch(:id))
        expect(local_variable_read_node4[:fields].fetch(:type)).to eq(:nil)
        expect(populated_blocks(local_variable_read_node4)).to be_empty

        expect(nil_node5[:kind]).to eq(:nil)
        expect(nil_node5[:line]).to eql(33)
        expect(nil_node5[:fields].compact).to be_empty
        expect(populated_blocks(nil_node5)).to be_empty
        expect(children(begin_node2, :statements).size).to eq(2)

        expect(each1_call[:kind]).to eq(:call)
        expect(each1_call[:line]).to eql(30)
        expect(each1_call[:fields].compact.size).to eq(6)
        expect(each1_call[:fields].fetch(:name)).to eq(:each1)
        expect(each1_call[:fields].fetch(:safe_navigation)).to be(false)
        expect(each1_call[:fields].fetch(:forwarding)).to be(false)
        expect(each1_call[:fields].fetch(:attribute_write)).to be(false)
        expect(each1_call[:fields].fetch(:callee)).to eql(each1_method.fetch(:id))
        expect(each1_call[:fields].fetch(:type)).to eq(:nil)
        expect(populated_blocks(each1_call).keys).to contain_exactly(:block)
        expect(each1_call[:blocks][:block][:reachable]).to be_nil
        expect(children(each1_call, :block).size).to eq(1)

        expect(block_node3[:kind]).to eq(:block)
        expect(block_node3[:line]).to eql(30)
        expect(block_node3[:fields].compact.size).to eq(2)
        expect(block_node3[:fields].fetch(:trailing_comma)).to be(false)
        expect(block_node3[:fields].fetch(:return_variable)).to eql(return_value12.fetch(:id))
        expect(populated_blocks(block_node3).keys).to contain_exactly(:body)
        expect(block_node3[:blocks][:body][:reachable]).to be_nil
        expect(children(block_node3, :body).size).to eq(1)

        expect(block_node3_scope[:kind]).to eq(:scope)
        expect(block_node3_scope[:line]).to eql(30)
        expect(block_node3_scope[:fields].compact).to be_empty
        expect(populated_blocks(block_node3_scope).keys).to contain_exactly(:variables, :body)
        expect(block_node3_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(block_node3_scope, :variables).size).to eq(1)

        expect(return_value12[:kind]).to eq(:variable_definition)
        expect(return_value12[:line]).to be_nil
        expect(return_value12[:fields].compact.size).to eq(1)
        expect(return_value12[:fields].fetch(:type)).to eq(:never)
        expect(populated_blocks(return_value12)).to be_empty
        expect(block_node3_scope[:blocks][:body][:reachable]).to be_nil
        expect(children(block_node3_scope, :body).size).to eq(1)

        expect(break_node2[:kind]).to eq(:break)
        expect(break_node2[:line]).to eql(30)
        expect(break_node2[:fields].compact.size).to eq(1)
        expect(break_node2[:fields].fetch(:target)).to eql(block_node3.fetch(:id))
        expect(populated_blocks(break_node2).keys).to contain_exactly(:value)
        expect(break_node2[:blocks][:value][:reachable]).to be_nil
        expect(children(break_node2, :value).size).to eq(1)

        expect(nil_node6[:kind]).to eq(:nil)
        expect(nil_node6[:line]).to eql(30)
        expect(nil_node6[:fields].compact).to be_empty
        expect(populated_blocks(nil_node6)).to be_empty

        expect(call_call2[:kind]).to eq(:call)
        expect(call_call2[:line]).to eql(31)
        expect(call_call2[:fields].compact.size).to eq(6)
        expect(call_call2[:fields].fetch(:name)).to eq(:call)
        expect(call_call2[:fields].fetch(:safe_navigation)).to be(false)
        expect(call_call2[:fields].fetch(:forwarding)).to be(false)
        expect(call_call2[:fields].fetch(:attribute_write)).to be(false)
        expect(call_call2[:fields].fetch(:callee)).to eql(call_method3.fetch(:id))
        expect(call_call2[:fields].fetch(:type)).to eq(:nil)
        expect(populated_blocks(call_call2).keys).to contain_exactly(:receiver)
        expect(call_call2[:blocks][:receiver][:reachable]).to be_nil
        expect(children(call_call2, :receiver).size).to eq(1)

        expect(lambda_node[:kind]).to eq(:lambda)
        expect(lambda_node[:line]).to eql(31)
        expect(lambda_node[:fields].compact.size).to eq(1)
        expect(lambda_node[:fields].fetch(:return_variable)).to eql(return_value13.fetch(:id))
        expect(populated_blocks(lambda_node).keys).to contain_exactly(:body)
        expect(lambda_node[:blocks][:body][:reachable]).to be_nil
        expect(children(lambda_node, :body).size).to eq(1)

        expect(lambda_scope[:kind]).to eq(:scope)
        expect(lambda_scope[:line]).to eql(31)
        expect(lambda_scope[:fields].compact).to be_empty
        expect(populated_blocks(lambda_scope).keys).to contain_exactly(:variables, :body)
        expect(lambda_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(lambda_scope, :variables).size).to eq(1)

        expect(return_value13[:kind]).to eq(:variable_definition)
        expect(return_value13[:line]).to be_nil
        expect(return_value13[:fields].compact.size).to eq(1)
        expect(return_value13[:fields].fetch(:type)).to eq(:nil)
        expect(populated_blocks(return_value13)).to be_empty
        expect(lambda_scope[:blocks][:body][:reachable]).to be_nil
        expect(children(lambda_scope, :body).size).to eq(1)

        expect(return_node2[:kind]).to eq(:return)
        expect(return_node2[:line]).to eql(31)
        expect(return_node2[:fields].compact.size).to eq(1)
        expect(return_node2[:fields].fetch(:target)).to eql(lambda_node.fetch(:id))
        expect(populated_blocks(return_node2).keys).to contain_exactly(:value)
        expect(return_node2[:blocks][:value][:reachable]).to be_nil
        expect(children(return_node2, :value).size).to eq(1)

        expect(nil_node7[:kind]).to eq(:nil)
        expect(nil_node7[:line]).to eql(31)
        expect(nil_node7[:fields].compact).to be_empty
        expect(populated_blocks(nil_node7)).to be_empty
      end
    end

    context "with a yield to a variable that holds blocks returning different types" do
      let(:source) { <<~RUBY }
        #{prelude}def keep(&b) = b
        def give = yield
        k = keep { 1 }
        k = keep { nil } if true
        k = keep { Primitive.raise_exception(Exception) } if true
        a = give(&k)
        b = give { 2 }
      RUBY

      let(:yields) { nodes_of_kind(tree, :yield).map { it[:fields] } }

      it { expect(yields.map { it.fetch(:callees).size }).to contain_exactly(3, 1) }
      it { expect(yields.map { it.fetch(:type) }).to contain_exactly(:Int32?, :Int32) }
    end

    context "with a variable that a loop reads before it assigns another Proc that returns an array" do
      let(:source) { <<~RUBY }
        #{prelude}class Object
          Primitive.builtin_def :proc, returns: Proc, parameters: {}
        end
        class Proc
          def call(...) = Primitive.proc_call(...)
        end
        f = proc { [1] }
        while true
          b = f.call
          f = proc { [2] }
        end
      RUBY

      let(:types) { variable_definitions.drop(1).map { it[:fields].fetch(:type) } }

      it { expect(types).to match([:"Proc[() -> Array[Int32]]", :"Array[Int32]"]) }
    end

    context "with a variable that a retry reads before it assigns another Proc that returns an array" do
      let(:source) { <<~RUBY }
        #{prelude}class Object
          Primitive.builtin_def :proc, returns: Proc, parameters: {}
        end
        class Proc
          def call(...) = Primitive.proc_call(...)
        end
        class Exception
          def initialize = nil
        end
        f = proc { [1] }
        begin
          b = f.call
          f = proc { [2] }
          Primitive.raise_exception(Exception)
        rescue Exception
          retry
        end
      RUBY

      let(:types) { variable_definitions.drop(1).map { it[:fields].fetch(:type) } }

      it { expect(types).to match([:"Proc[() -> Array[Int32]]", :"Array[Int32]"]) }
    end

    context "with a variable that a loop reads before it assigns another Proc that takes arrays" do
      let(:source) { <<~RUBY }
        #{prelude}class Object
          Primitive.builtin_def :proc, returns: Proc, parameters: {}
        end
        class Proc
          def call(...) = Primitive.proc_call(...)
        end
        f = proc { |x, k:| 1 }
        while true
          b = f.call([1], k: [1.5])
          f = proc { |x, k:| 2 }
        end
      RUBY

      let(:types) { variable_definitions.drop(1).map { it[:fields].fetch(:type) } }

      it { expect(types).to match([:"Proc[(Array[Int32], k: Array[Float]) -> Int32]", :Int32]) }
    end

    context "with a variable that a loop reads before it assigns another Proc that returns a Proc" do
      let(:source) { <<~RUBY }
        #{prelude}class Object
          Primitive.builtin_def :proc, returns: Proc, parameters: {}
        end
        class Proc
          def call(...) = Primitive.proc_call(...)
        end
        f = proc { proc { 1 } }
        while true
          b = f.call
          f = proc { proc { 2 } }
        end
      RUBY

      let(:types) { variable_definitions.drop(1).map { it[:fields].fetch(:type) } }

      it { expect(types).to match([:"Proc[() -> Proc[() -> Int32]]", :"Proc[() -> Int32]"]) }
    end

    context "with a variable that takes Procs returning arrays of different elements and is not called" do
      let(:source) { <<~RUBY }
        #{prelude}class Object
          Primitive.builtin_def :proc, returns: Proc, parameters: {}
        end
        class Proc
          def call(...) = Primitive.proc_call(...)
        end
        f = nil
        p = proc { [1] }
        q = proc { [3_000_000_000] }
        x = p.call
        r = proc { |a, b| a }.call(x)
        f = p
        f = q
      RUBY

      let(:types) { variable_definitions.drop(1).map { it[:fields].fetch(:type) } }
      let(:proc_type) { :"Proc[() -> Array[Int64]]" }

      it { expect(types).to match([:"#{proc_type}?", proc_type, proc_type, :"Array[Int64]", :Int64?]) }
    end

    context "with Procs that no call runs" do
      let(:source) { <<~RUBY }
        #{prelude}class Object
          Primitive.builtin_def :proc, returns: Proc, parameters: {}
        end
        class Array
          def [](i) = Primitive.array_element(i)
        end
        def keep(&b) = b
        f = proc { |x| x }
        g = ->(x, k:) { 1 }
        h = keep { |x| ->(y) { x } }
        i = proc { unknown }
        j = [->(x) { x }]
        k = j[0]
        $f = ->(x) { x }
        l = $f
      RUBY

      let(:types) { variable_definitions.drop(1).map { it[:fields].fetch(:type) } }
      let(:proc_type) { :"Proc[(never) -> never]" }
      let(:keyword_type) { :"Proc[(never, k: never) -> Int32]" }
      let(:nested_type) { :"Proc[(never) -> #{proc_type}]" }
      let(:kept_types) { [:"Array[#{proc_type}]", :"#{proc_type}?", :"#{proc_type}?"] }

      it { expect(types).to match([proc_type, keyword_type, nested_type, :"Proc[() -> never]", *kept_types]) }
    end

    context "with Procs that take none of the arguments of their calls" do
      let(:source) { <<~RUBY }
        #{prelude}class Object
          Primitive.builtin_def :proc, returns: Proc, parameters: {}
        end
        class Proc
          def call(...) = Primitive.proc_call(...)
        end
        f = ->(x) { x }
        f.call(1, 2)
        g = proc { |x| x }
        g.call(1, k: 2)
      RUBY

      let(:types) { variable_definitions.drop(1).map { it[:fields].fetch(:type) } }

      it { expect(types).to match([:"Proc[(never) -> never]", :"Proc[(never) -> never]"]) }
    end

    context "with a Proc that only a block that no call runs calls" do
      let(:source) { <<~RUBY }
        #{prelude}class Proc
          def call(...) = Primitive.proc_call(...)
        end
        f = ->(x) { x }
        g = ->(y) { f.call(y) }
      RUBY

      let(:types) { variable_definitions.drop(1).map { it[:fields].fetch(:type) } }

      it { expect(types).to match([:"Proc[(never) -> never]", :"Proc[(never) -> never]"]) }
    end

    context "with a Proc that no call runs and that assigns arrays of its parameter to variables outside it" do
      let(:source) { <<~RUBY }
        #{prelude}class Array
          def []=(i, v)
            Primitive.array_store(i, v)
          end
        end
        a = nil
        b = [nil]
        f = ->(x) do
          a = [x]
          b[0] = [[x]]
          [x]
        end
      RUBY

      let(:types) { variable_definitions.drop(1).map { it[:fields].fetch(:type) } }
      let(:array_types) { [:"Array[never]?", :"Array[Array[Array[never]]?]"] }

      it { expect(types).to match([*array_types, :"Proc[(never) -> Array[never]]"]) }
    end

    context "with calls that pass and omit the block of a lambda and a proc that take a block parameter" do
      let(:source) { <<~RUBY }
        #{prelude}class Object
          Primitive.builtin_def :proc, returns: Proc, parameters: {}
        end
        class Proc
          def call(...) = Primitive.proc_call(...)
        end
        f = ->(x, &b) { b }
        f.call(1)
        f.call(1) { |v| v }
        g = proc { |x, &b| b }
        g.call(1) { |v| 2.5 }
        h = ->(&b) { b }
        h.call
        i = ->(x, &b) { b }
        i.call(1, 2) { |v| 2.5 }
        i.call(1)
      RUBY

      let(:literals) { nodes_of_kind(tree, :lambda) + nodes_of_kind(tree, :block) }
      let(:taking) { literals.select { children(it, :block_parameter).any? } }
      let(:reads) { taking.map { nodes_of_kind(it, :local_variable_read).fetch(0) } }
      let(:types) { [:"Proc[(never) -> never]?", :nil, :nil, :"Proc[(never) -> Float]"] }

      it { expect(reads.map { it[:fields].fetch(:type) }).to eq(types) }
    end

    context "with a lambda that calls the block of its calls" do
      let(:source) { <<~RUBY }
        #{prelude}class Proc
          def call(...) = Primitive.proc_call(...)
        end
        f = ->(x, &b) { b ? b.call(x) : nil }
        y = f.call(1)
        z = f.call(1) { |v| 2.5 }
      RUBY

      let(:block) { nodes_of_kind(tree, :block).fetch(0) }
      let(:block_types) { children(children(block, :body).fetch(0), :variables).map { it[:fields].fetch(:type) } }
      let(:types) { variable_definitions.drop(1).map { it[:fields].fetch(:type) } }

      it { expect(block_types).to eq(%i[Int32 Float]) }
      it { expect(types).to match([:"Proc[(Int32) -> Float?]", :Float?, :Float?]) }
    end
  end
end
