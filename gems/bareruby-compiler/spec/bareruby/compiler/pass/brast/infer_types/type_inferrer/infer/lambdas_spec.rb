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

    context "with a lambda that reads its parameter in the default value before the value" do
      let(:source) { <<~RUBY }
        #{prelude}class Proc
          def call = Primitive.proc_call
        end
        ->(x = (y = x; 3)) { y }.call
      RUBY

      let(:lambda_node) { nodes_of_kind(tree, :lambda).fetch(0) }
      let(:reads) { nodes_of_kind(lambda_node, :local_variable_read) }

      it { expect(reads.map { it[:fields].fetch(:type) }).to eq(%i[nil nil]) }
    end

    context "with lambdas that lambda and -> make and calls of lambda without a block literal" do
      let(:source) { <<~RUBY }
        #{prelude}class Integer
          Primitive.native_def :+, function: :add, returns: Int, parameters: { other: Int }
          Primitive.native_def :*, function: :mul_float, returns: Float, parameters: { other: Float }
        end
        class Object
          Primitive.builtin_def :lambda, returns: Proc, parameters: {}
        end
        class Proc
          def call(...) = Primitive.proc_call(...)
        end
        l = lambda { |x| x + 1 }
        c = l.call(1)
        f = ->(y) { y * 1.5 }
        d = f.call(2)
        n = lambda
        g = lambda(&l)
        e = 1
        h = -> { e }
        e = nil
        i = h.call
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
      let(:lambda_method) { children(object_class_scope, :body).fetch(0) }
      let(:lambda_method_scope) { children(lambda_method, :body).fetch(0) }
      let(:return_value3) { children(lambda_method_scope, :variables).fetch(1) }
      let(:proc_class) { statements.fetch(4) }
      let(:proc_class_scope) { children(proc_class, :body).fetch(0) }
      let(:call_method) { children(proc_class_scope, :body).fetch(0) }
      let(:call_method_scope) { children(call_method, :body).fetch(0) }
      let(:return_value4) { children(call_method_scope, :variables).fetch(1) }
      let(:return_value5) { children(call_method_scope, :variables).fetch(3) }
      let(:write_l) { statements.fetch(5) }
      let(:lambda_call) { children(write_l, :value).fetch(0) }
      let(:block_node) { children(lambda_call, :block).fetch(0) }
      let(:call_method2) { children(proc_class_scope, :body).fetch(1) }
      let(:call_method2_scope) { children(call_method2, :body).fetch(0) }
      let(:return_value6) { children(call_method2_scope, :variables).fetch(1) }
      let(:return_value7) { children(call_method2_scope, :variables).fetch(3) }
      let(:write_f) { statements.fetch(7) }
      let(:lambda_node) { children(write_f, :value).fetch(0) }
      let(:call_method3) { children(proc_class_scope, :body).fetch(2) }
      let(:call_method3_scope) { children(call_method3, :body).fetch(0) }
      let(:return_value8) { children(call_method3_scope, :variables).fetch(1) }
      let(:write_h) { statements.fetch(12) }
      let(:lambda_node2) { children(write_h, :value).fetch(0) }
      let(:l_definition) { variable_definitions.fetch(1) }
      let(:block_scope) { children(block_node, :body).fetch(0) }
      let(:return_value9) { children(block_scope, :variables).fetch(1) }
      let(:x_definition) { children(block_scope, :variables).fetch(0) }
      let(:c_definition) { variable_definitions.fetch(2) }
      let(:f_definition) { variable_definitions.fetch(3) }
      let(:lambda_scope) { children(lambda_node, :body).fetch(0) }
      let(:return_value10) { children(lambda_scope, :variables).fetch(1) }
      let(:y_definition) { children(lambda_scope, :variables).fetch(0) }
      let(:d_definition) { variable_definitions.fetch(4) }
      let(:n_definition) { variable_definitions.fetch(5) }
      let(:g_definition) { variable_definitions.fetch(6) }
      let(:e_definition) { variable_definitions.fetch(7) }
      let(:h_definition) { variable_definitions.fetch(8) }
      let(:lambda_node2_scope) { children(lambda_node2, :body).fetch(0) }
      let(:return_value11) { children(lambda_node2_scope, :variables).fetch(0) }
      let(:i_definition) { variable_definitions.fetch(9) }
      let(:operator_call) { children(block_scope, :body).fetch(0) }
      let(:write_c) { statements.fetch(6) }
      let(:call_call) { children(write_c, :value).fetch(0) }
      let(:operator_call2) { children(lambda_scope, :body).fetch(0) }
      let(:write_d) { statements.fetch(8) }
      let(:call_call2) { children(write_d, :value).fetch(0) }
      let(:write_n) { statements.fetch(9) }
      let(:write_g) { statements.fetch(10) }
      let(:write_e) { statements.fetch(11) }
      let(:write_e2) { statements.fetch(13) }
      let(:write_i) { statements.fetch(14) }
      let(:constant_read_node) { children(integer_class, :constant_path).fetch(0) }
      let(:variable_definition_node) { children(integer_class_scope, :variables).fetch(0) }
      let(:parameter_node) { children(operator_method, :positional_parameters).fetch(0) }
      let(:variable_definition_node2) { children(operator_method_scope, :variables).fetch(0) }
      let(:parameter_node2) { children(operator_method2, :positional_parameters).fetch(0) }
      let(:variable_definition_node3) { children(operator_method2_scope, :variables).fetch(0) }
      let(:constant_read_node2) { children(object_class, :constant_path).fetch(0) }
      let(:variable_definition_node4) { children(object_class_scope, :variables).fetch(0) }
      let(:variable_definition_node5) { children(lambda_method_scope, :variables).fetch(0) }
      let(:constant_read_node3) { children(proc_class, :constant_path).fetch(0) }
      let(:variable_definition_node6) { children(proc_class_scope, :variables).fetch(0) }
      let(:parameter_node3) { children(call_method, :positional_parameters).fetch(0) }
      let(:variable_definition_node7) { children(call_method_scope, :variables).fetch(0) }
      let(:proc_call_node) { children(call_method_scope, :body).fetch(0) }
      let(:call_block_parameter) { children(call_method, :block_parameter).fetch(0) }
      let(:call_block_definition) { children(call_method_scope, :variables).fetch(2) }
      let(:call_block_argument) { children(proc_call_node, :block).fetch(0) }
      let(:call_block_read) { children(call_block_argument, :expression).fetch(0) }
      let(:argument_node) { children(proc_call_node, :arguments).fetch(0) }
      let(:local_variable_read_node) { children(argument_node, :value).fetch(0) }
      let(:parameter_node4) { children(call_method2, :positional_parameters).fetch(0) }
      let(:variable_definition_node8) { children(call_method2_scope, :variables).fetch(0) }
      let(:proc_call_node2) { children(call_method2_scope, :body).fetch(0) }
      let(:call_method2_block_parameter) { children(call_method2, :block_parameter).fetch(0) }
      let(:call_method2_block_definition) { children(call_method2_scope, :variables).fetch(2) }
      let(:call_method2_block_argument) { children(proc_call_node2, :block).fetch(0) }
      let(:call_method2_block_read) { children(call_method2_block_argument, :expression).fetch(0) }
      let(:argument_node2) { children(proc_call_node2, :arguments).fetch(0) }
      let(:local_variable_read_node2) { children(argument_node2, :value).fetch(0) }
      let(:variable_definition_node9) { children(call_method3_scope, :variables).fetch(0) }
      let(:proc_call_node3) { children(call_method3_scope, :body).fetch(0) }
      let(:call_method3_block_parameter) { children(call_method3, :block_parameter).fetch(0) }
      let(:call_method3_block_definition) { children(call_method3_scope, :variables).fetch(2) }
      let(:call_method3_block_argument) { children(proc_call_node3, :block).fetch(0) }
      let(:call_method3_block_read) { children(call_method3_block_argument, :expression).fetch(0) }
      let(:local_variable_target_node) { children(write_l, :target).fetch(0) }
      let(:parameter_node5) { children(block_node, :positional_parameters).fetch(0) }
      let(:local_variable_read_node3) { children(operator_call, :receiver).fetch(0) }
      let(:argument_node3) { children(operator_call, :arguments).fetch(0) }
      let(:integer_node) { children(argument_node3, :value).fetch(0) }
      let(:local_variable_target_node2) { children(write_c, :target).fetch(0) }
      let(:local_variable_read_node4) { children(call_call, :receiver).fetch(0) }
      let(:argument_node4) { children(call_call, :arguments).fetch(0) }
      let(:integer_node2) { children(argument_node4, :value).fetch(0) }
      let(:local_variable_target_node3) { children(write_f, :target).fetch(0) }
      let(:parameter_node6) { children(lambda_node, :positional_parameters).fetch(0) }
      let(:local_variable_read_node5) { children(operator_call2, :receiver).fetch(0) }
      let(:argument_node5) { children(operator_call2, :arguments).fetch(0) }
      let(:float_node) { children(argument_node5, :value).fetch(0) }
      let(:local_variable_target_node4) { children(write_d, :target).fetch(0) }
      let(:local_variable_read_node6) { children(call_call2, :receiver).fetch(0) }
      let(:argument_node6) { children(call_call2, :arguments).fetch(0) }
      let(:integer_node3) { children(argument_node6, :value).fetch(0) }
      let(:local_variable_target_node5) { children(write_n, :target).fetch(0) }
      let(:call_node) { children(write_n, :value).fetch(0) }
      let(:local_variable_target_node6) { children(write_g, :target).fetch(0) }
      let(:call_node2) { children(write_g, :value).fetch(0) }
      let(:block_argument_node) { children(call_node2, :block).fetch(0) }
      let(:local_variable_read_node7) { children(block_argument_node, :expression).fetch(0) }
      let(:local_variable_target_node7) { children(write_e, :target).fetch(0) }
      let(:integer_node4) { children(write_e, :value).fetch(0) }
      let(:local_variable_target_node8) { children(write_h, :target).fetch(0) }
      let(:local_variable_read_node8) { children(lambda_node2_scope, :body).fetch(0) }
      let(:local_variable_target_node9) { children(write_e2, :target).fetch(0) }
      let(:nil_node) { children(write_e2, :value).fetch(0) }
      let(:local_variable_target_node10) { children(write_i, :target).fetch(0) }
      let(:call_node3) { children(write_i, :value).fetch(0) }
      let(:local_variable_read_node9) { children(call_node3, :receiver).fetch(0) }

      it do # rubocop:disable Metrics/BlockLength
        expect(variable_definitions.size).to eq(10)

        expect(self_definition[:kind]).to eq(:variable_definition)
        expect(self_definition[:line]).to be_nil
        expect(self_definition[:fields].compact.size).to eq(2)
        expect(self_definition[:fields].fetch(:name)).to eq(:self)
        expect(self_definition[:fields].fetch(:type)).to eq(:Object)
        expect(populated_blocks(self_definition)).to be_empty

        expect(l_definition[:kind]).to eq(:variable_definition)
        expect(l_definition[:line]).to be_nil
        expect(l_definition[:fields].compact.size).to eq(2)
        expect(l_definition[:fields].fetch(:name)).to eq(:l)
        expect(l_definition[:fields].fetch(:type)).to eq(:"Proc[(Int32) -> Int32]")
        expect(populated_blocks(l_definition)).to be_empty

        expect(c_definition[:kind]).to eq(:variable_definition)
        expect(c_definition[:line]).to be_nil
        expect(c_definition[:fields].compact.size).to eq(2)
        expect(c_definition[:fields].fetch(:name)).to eq(:c)
        expect(c_definition[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(c_definition)).to be_empty

        expect(f_definition[:kind]).to eq(:variable_definition)
        expect(f_definition[:line]).to be_nil
        expect(f_definition[:fields].compact.size).to eq(2)
        expect(f_definition[:fields].fetch(:name)).to eq(:f)
        expect(f_definition[:fields].fetch(:type)).to eq(:"Proc[(Int32) -> Float]")
        expect(populated_blocks(f_definition)).to be_empty

        expect(d_definition[:kind]).to eq(:variable_definition)
        expect(d_definition[:line]).to be_nil
        expect(d_definition[:fields].compact.size).to eq(2)
        expect(d_definition[:fields].fetch(:name)).to eq(:d)
        expect(d_definition[:fields].fetch(:type)).to eq(:Float)
        expect(populated_blocks(d_definition)).to be_empty

        expect(n_definition[:kind]).to eq(:variable_definition)
        expect(n_definition[:line]).to be_nil
        expect(n_definition[:fields].compact.size).to eq(2)
        expect(n_definition[:fields].fetch(:name)).to eq(:n)
        expect(n_definition[:fields].fetch(:type)).to eq(:nil)
        expect(populated_blocks(n_definition)).to be_empty

        expect(g_definition[:kind]).to eq(:variable_definition)
        expect(g_definition[:line]).to be_nil
        expect(g_definition[:fields].compact.size).to eq(2)
        expect(g_definition[:fields].fetch(:name)).to eq(:g)
        expect(g_definition[:fields].fetch(:type)).to eq(:nil)
        expect(populated_blocks(g_definition)).to be_empty

        expect(e_definition[:kind]).to eq(:variable_definition)
        expect(e_definition[:line]).to be_nil
        expect(e_definition[:fields].compact.size).to eq(2)
        expect(e_definition[:fields].fetch(:name)).to eq(:e)
        expect(e_definition[:fields].fetch(:type)).to eq(:Int32?)
        expect(populated_blocks(e_definition)).to be_empty

        expect(h_definition[:kind]).to eq(:variable_definition)
        expect(h_definition[:line]).to be_nil
        expect(h_definition[:fields].compact.size).to eq(2)
        expect(h_definition[:fields].fetch(:name)).to eq(:h)
        expect(h_definition[:fields].fetch(:type)).to eq(:"Proc[() -> Int32?]")
        expect(populated_blocks(h_definition)).to be_empty

        expect(i_definition[:kind]).to eq(:variable_definition)
        expect(i_definition[:line]).to be_nil
        expect(i_definition[:fields].compact.size).to eq(2)
        expect(i_definition[:fields].fetch(:name)).to eq(:i)
        expect(i_definition[:fields].fetch(:type)).to eq(:Int32?)
        expect(populated_blocks(i_definition)).to be_empty
        expect(statements.drop(2).size).to eq(13)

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
        expect(operator_method[:fields].fetch(:function)).to eq(:add)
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
        expect(object_class_scope[:blocks][:body][:reachable]).to be_nil
        expect(children(object_class_scope, :body).size).to eq(1)

        expect(lambda_method[:kind]).to eq(:method_definition)
        expect(lambda_method[:line]).to eql(10)
        expect(lambda_method[:fields].compact.size).to eq(4)
        expect(lambda_method[:fields].fetch(:name)).to eq(:lambda)
        expect(lambda_method[:fields].fetch(:kind)).to eq(:builtin_def)
        expect(lambda_method[:fields].fetch(:forwarding)).to be(false)
        expect(lambda_method[:fields].fetch(:return_variable)).to eql(return_value3.fetch(:id))
        expect(populated_blocks(lambda_method).keys).to contain_exactly(:body)
        expect(lambda_method[:blocks][:body][:reachable]).to be_nil
        expect(children(lambda_method, :body).size).to eq(1)

        expect(lambda_method_scope[:kind]).to eq(:scope)
        expect(lambda_method_scope[:line]).to eql(10)
        expect(lambda_method_scope[:fields].compact).to be_empty
        expect(populated_blocks(lambda_method_scope).keys).to contain_exactly(:variables)
        expect(lambda_method_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(lambda_method_scope, :variables).size).to eq(2)

        expect(variable_definition_node5[:kind]).to eq(:variable_definition)
        expect(variable_definition_node5[:line]).to be_nil
        expect(variable_definition_node5[:fields].compact.size).to eq(1)
        expect(variable_definition_node5[:fields].fetch(:name)).to eq(:self)
        expect(populated_blocks(variable_definition_node5)).to be_empty

        expect(return_value3[:kind]).to eq(:variable_definition)
        expect(return_value3[:line]).to be_nil
        expect(return_value3[:fields].compact.size).to eq(1)
        expect(return_value3[:fields].fetch(:type)).to eq(:Proc)
        expect(populated_blocks(return_value3)).to be_empty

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

        expect(variable_definition_node6[:kind]).to eq(:variable_definition)
        expect(variable_definition_node6[:line]).to be_nil
        expect(variable_definition_node6[:fields].compact.size).to eq(2)
        expect(variable_definition_node6[:fields].fetch(:name)).to eq(:self)
        expect(variable_definition_node6[:fields].fetch(:type)).to eq(:"#<Class:Proc>")
        expect(populated_blocks(variable_definition_node6)).to be_empty
        expect(children(proc_class_scope, :body).size).to eq(3)

        expect(call_method[:kind]).to eq(:method_definition)
        expect(call_method[:line]).to eql(13)
        expect(call_method[:fields].compact.size).to eq(4)
        expect(call_method[:fields].fetch(:name)).to eq(:call)
        expect(call_method[:fields].fetch(:kind)).to eq(:def)
        expect(call_method[:fields].fetch(:forwarding)).to be(true)
        expect(call_method[:fields].fetch(:return_variable)).to eql(return_value4.fetch(:id))
        expect(populated_blocks(call_method).keys).to contain_exactly(:positional_parameters, :block_parameter, :body)
        expect(call_method[:blocks][:positional_parameters][:reachable]).to be_nil
        expect(children(call_method, :positional_parameters).size).to eq(1)

        expect(parameter_node3[:kind]).to eq(:parameter)
        expect(parameter_node3[:line]).to be_nil
        expect(parameter_node3[:fields].compact.size).to eq(1)
        expect(parameter_node3[:fields].fetch(:variable)).to eql(return_value5.fetch(:id))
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
        expect(call_method_scope[:line]).to eql(13)
        expect(call_method_scope[:fields].compact).to be_empty
        expect(populated_blocks(call_method_scope).keys).to contain_exactly(:variables, :body)
        expect(call_method_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(call_method_scope, :variables).size).to eq(4)

        expect(variable_definition_node7[:kind]).to eq(:variable_definition)
        expect(variable_definition_node7[:line]).to be_nil
        expect(variable_definition_node7[:fields].compact.size).to eq(2)
        expect(variable_definition_node7[:fields].fetch(:name)).to eq(:self)
        expect(variable_definition_node7[:fields].fetch(:type)).to eq(:"Proc[(Int32) -> Int32]")
        expect(populated_blocks(variable_definition_node7)).to be_empty

        expect(return_value4[:kind]).to eq(:variable_definition)
        expect(return_value4[:line]).to be_nil
        expect(return_value4[:fields].compact.size).to eq(1)
        expect(return_value4[:fields].fetch(:type)).to eq(:Int32)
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
        expect(proc_call_node[:line]).to eql(13)
        expect(proc_call_node[:fields].compact.size).to eq(3)
        expect(proc_call_node[:fields].fetch(:forwarding)).to be(true)
        expect(proc_call_node[:fields][:callees]).to match([eql(block_node.fetch(:id))])
        expect(proc_call_node[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(proc_call_node).keys).to contain_exactly(:arguments, :block)
        expect(proc_call_node[:blocks][:arguments][:reachable]).to be_nil
        expect(children(proc_call_node, :arguments).size).to eq(1)

        expect(argument_node[:kind]).to eq(:argument)
        expect(argument_node[:line]).to eql(13)
        expect(argument_node[:fields].compact).to be_empty
        expect(populated_blocks(argument_node).keys).to contain_exactly(:value)
        expect(argument_node[:blocks][:value][:reachable]).to be_nil
        expect(children(argument_node, :value).size).to eq(1)

        expect(local_variable_read_node[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node[:line]).to eql(13)
        expect(local_variable_read_node[:fields].compact.size).to eq(2)
        expect(local_variable_read_node[:fields].fetch(:variable)).to eql(return_value5.fetch(:id))
        expect(local_variable_read_node[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(local_variable_read_node)).to be_empty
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
        expect(call_method2[:fields].fetch(:return_variable)).to eql(return_value6.fetch(:id))
        expect(populated_blocks(call_method2).keys).to contain_exactly(:positional_parameters, :block_parameter, :body)
        expect(call_method2[:blocks][:positional_parameters][:reachable]).to be_nil
        expect(children(call_method2, :positional_parameters).size).to eq(1)

        expect(parameter_node4[:kind]).to eq(:parameter)
        expect(parameter_node4[:line]).to be_nil
        expect(parameter_node4[:fields].compact.size).to eq(1)
        expect(parameter_node4[:fields].fetch(:variable)).to eql(return_value7.fetch(:id))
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
        expect(call_method2_scope[:line]).to eql(13)
        expect(call_method2_scope[:fields].compact).to be_empty
        expect(populated_blocks(call_method2_scope).keys).to contain_exactly(:variables, :body)
        expect(call_method2_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(call_method2_scope, :variables).size).to eq(4)

        expect(variable_definition_node8[:kind]).to eq(:variable_definition)
        expect(variable_definition_node8[:line]).to be_nil
        expect(variable_definition_node8[:fields].compact.size).to eq(2)
        expect(variable_definition_node8[:fields].fetch(:name)).to eq(:self)
        expect(variable_definition_node8[:fields].fetch(:type)).to eq(:"Proc[(Int32) -> Float]")
        expect(populated_blocks(variable_definition_node8)).to be_empty

        expect(return_value6[:kind]).to eq(:variable_definition)
        expect(return_value6[:line]).to be_nil
        expect(return_value6[:fields].compact.size).to eq(1)
        expect(return_value6[:fields].fetch(:type)).to eq(:Float)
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
        expect(proc_call_node2[:line]).to eql(13)
        expect(proc_call_node2[:fields].compact.size).to eq(3)
        expect(proc_call_node2[:fields].fetch(:forwarding)).to be(true)
        expect(proc_call_node2[:fields].fetch(:callees)).to match([eql(lambda_node.fetch(:id))])
        expect(proc_call_node2[:fields].fetch(:type)).to eq(:Float)
        expect(populated_blocks(proc_call_node2).keys).to contain_exactly(:arguments, :block)
        expect(proc_call_node2[:blocks][:arguments][:reachable]).to be_nil
        expect(children(proc_call_node2, :arguments).size).to eq(1)

        expect(argument_node2[:kind]).to eq(:argument)
        expect(argument_node2[:line]).to eql(13)
        expect(argument_node2[:fields].compact).to be_empty
        expect(populated_blocks(argument_node2).keys).to contain_exactly(:value)
        expect(argument_node2[:blocks][:value][:reachable]).to be_nil
        expect(children(argument_node2, :value).size).to eq(1)

        expect(local_variable_read_node2[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node2[:line]).to eql(13)
        expect(local_variable_read_node2[:fields].compact.size).to eq(2)
        expect(local_variable_read_node2[:fields].fetch(:variable)).to eql(return_value7.fetch(:id))
        expect(local_variable_read_node2[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(local_variable_read_node2)).to be_empty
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

        expect(call_method3[:kind]).to eq(:method_definition)
        expect(call_method3[:line]).to eql(13)
        expect(call_method3[:fields].compact.size).to eq(4)
        expect(call_method3[:fields].fetch(:name)).to eq(:call)
        expect(call_method3[:fields].fetch(:kind)).to eq(:def)
        expect(call_method3[:fields].fetch(:forwarding)).to be(true)
        expect(call_method3[:fields].fetch(:return_variable)).to eql(return_value8.fetch(:id))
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
        expect(call_method3_scope[:line]).to eql(13)
        expect(call_method3_scope[:fields].compact).to be_empty
        expect(populated_blocks(call_method3_scope).keys).to contain_exactly(:variables, :body)
        expect(call_method3_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(call_method3_scope, :variables).size).to eq(3)

        expect(variable_definition_node9[:kind]).to eq(:variable_definition)
        expect(variable_definition_node9[:line]).to be_nil
        expect(variable_definition_node9[:fields].compact.size).to eq(2)
        expect(variable_definition_node9[:fields].fetch(:name)).to eq(:self)
        expect(variable_definition_node9[:fields].fetch(:type)).to eq(:"Proc[() -> Int32?]")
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
        expect(call_method3_scope[:blocks][:body][:reachable]).to be_nil
        expect(children(call_method3_scope, :body).size).to eq(1)

        expect(proc_call_node3[:kind]).to eq(:proc_call)
        expect(proc_call_node3[:line]).to eql(13)
        expect(proc_call_node3[:fields].compact.size).to eq(3)
        expect(proc_call_node3[:fields].fetch(:forwarding)).to be(true)
        expect(proc_call_node3[:fields].fetch(:callees)).to match([eql(lambda_node2.fetch(:id))])
        expect(proc_call_node3[:fields].fetch(:type)).to eq(:Int32?)
        expect(populated_blocks(proc_call_node3).keys).to contain_exactly(:block)
        expect(proc_call_node3[:blocks][:block][:reachable]).to be_nil
        expect(children(proc_call_node3, :block).size).to eq(1)

        expect(call_method3_block_argument[:kind]).to eq(:block_argument)
        expect(call_method3_block_argument[:line]).to eql(13)
        expect(call_method3_block_argument[:fields].compact).to be_empty
        expect(populated_blocks(call_method3_block_argument).keys).to contain_exactly(:expression)
        expect(call_method3_block_argument[:blocks][:expression][:reachable]).to be_nil
        expect(children(call_method3_block_argument, :expression).size).to eq(1)

        expect(call_method3_block_read[:kind]).to eq(:local_variable_read)
        expect(call_method3_block_read[:line]).to eql(13)
        expect(call_method3_block_read[:fields].compact.size).to eq(2)
        expect(call_method3_block_read[:fields].fetch(:type)).to eq(:nil)
        expect(call_method3_block_read[:fields].fetch(:variable)).to eql(call_method3_block_definition.fetch(:id))
        expect(populated_blocks(call_method3_block_read)).to be_empty

        expect(write_l[:kind]).to eq(:write)
        expect(write_l[:line]).to eql(15)
        expect(write_l[:fields].compact).to be_empty
        expect(populated_blocks(write_l).keys).to contain_exactly(:target, :value)
        expect(write_l[:blocks][:target][:reachable]).to be_nil
        expect(children(write_l, :target).size).to eq(1)

        expect(local_variable_target_node[:kind]).to eq(:local_variable_target)
        expect(local_variable_target_node[:line]).to eql(15)
        expect(local_variable_target_node[:fields].compact.size).to eq(1)
        expect(local_variable_target_node[:fields].fetch(:variable)).to eql(l_definition.fetch(:id))
        expect(populated_blocks(local_variable_target_node)).to be_empty
        expect(children(write_l, :value).size).to eq(1)

        expect(lambda_call[:kind]).to eq(:call)
        expect(lambda_call[:line]).to eql(15)
        expect(lambda_call[:fields].compact.size).to eq(6)
        expect(lambda_call[:fields].fetch(:name)).to eq(:lambda)
        expect(lambda_call[:fields].fetch(:safe_navigation)).to be(false)
        expect(lambda_call[:fields].fetch(:forwarding)).to be(false)
        expect(lambda_call[:fields].fetch(:attribute_write)).to be(false)
        expect(lambda_call[:fields].fetch(:callee)).to eql(lambda_method.fetch(:id))
        expect(lambda_call[:fields].fetch(:type)).to eq(:"Proc[(Int32) -> Int32]")
        expect(populated_blocks(lambda_call).keys).to contain_exactly(:block)
        expect(children(lambda_call, :block).size).to eq(1)

        expect(block_node[:kind]).to eq(:block)
        expect(block_node[:line]).to eql(15)
        expect(block_node[:fields].compact.size).to eq(2)
        expect(block_node[:fields].fetch(:trailing_comma)).to be(false)
        expect(block_node[:fields].fetch(:return_variable)).to eql(return_value9.fetch(:id))
        expect(populated_blocks(block_node).keys).to contain_exactly(:positional_parameters, :body)
        expect(block_node[:blocks][:positional_parameters][:reachable]).to be_nil
        expect(children(block_node, :positional_parameters).size).to eq(1)

        expect(parameter_node5[:kind]).to eq(:parameter)
        expect(parameter_node5[:line]).to eql(15)
        expect(parameter_node5[:fields].compact.size).to eq(1)
        expect(parameter_node5[:fields].fetch(:variable)).to eql(x_definition.fetch(:id))
        expect(populated_blocks(parameter_node5)).to be_empty
        expect(children(block_node, :body).size).to eq(1)

        expect(block_scope[:kind]).to eq(:scope)
        expect(block_scope[:line]).to eql(15)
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

        expect(return_value9[:kind]).to eq(:variable_definition)
        expect(return_value9[:line]).to be_nil
        expect(return_value9[:fields].compact.size).to eq(1)
        expect(return_value9[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(return_value9)).to be_empty
        expect(children(block_scope, :body).size).to eq(1)

        expect(operator_call[:kind]).to eq(:call)
        expect(operator_call[:line]).to eql(15)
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

        expect(local_variable_read_node3[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node3[:line]).to eql(15)
        expect(local_variable_read_node3[:fields].compact.size).to eq(2)
        expect(local_variable_read_node3[:fields].fetch(:variable)).to eql(x_definition.fetch(:id))
        expect(local_variable_read_node3[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(local_variable_read_node3)).to be_empty
        expect(operator_call[:blocks][:arguments][:reachable]).to be_nil
        expect(children(operator_call, :arguments).size).to eq(1)

        expect(argument_node3[:kind]).to eq(:argument)
        expect(argument_node3[:line]).to eql(15)
        expect(argument_node3[:fields].compact.size).to eq(1)
        expect(argument_node3[:fields].fetch(:parameter)).to eql(other_definition.fetch(:id))
        expect(populated_blocks(argument_node3).keys).to contain_exactly(:value)
        expect(argument_node3[:blocks][:value][:reachable]).to be_nil
        expect(children(argument_node3, :value).size).to eq(1)

        expect(integer_node[:kind]).to eq(:integer)
        expect(integer_node[:line]).to eql(15)
        expect(integer_node[:fields].compact.size).to eq(1)
        expect(integer_node[:fields].fetch(:value)).to eql(1)
        expect(populated_blocks(integer_node)).to be_empty

        expect(write_c[:kind]).to eq(:write)
        expect(write_c[:line]).to eql(16)
        expect(write_c[:fields].compact).to be_empty
        expect(populated_blocks(write_c).keys).to contain_exactly(:target, :value)
        expect(write_c[:blocks][:target][:reachable]).to be_nil
        expect(children(write_c, :target).size).to eq(1)

        expect(local_variable_target_node2[:kind]).to eq(:local_variable_target)
        expect(local_variable_target_node2[:line]).to eql(16)
        expect(local_variable_target_node2[:fields].compact.size).to eq(1)
        expect(local_variable_target_node2[:fields].fetch(:variable)).to eql(c_definition.fetch(:id))
        expect(populated_blocks(local_variable_target_node2)).to be_empty
        expect(children(write_c, :value).size).to eq(1)

        expect(call_call[:kind]).to eq(:call)
        expect(call_call[:line]).to eql(16)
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

        expect(local_variable_read_node4[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node4[:line]).to eql(16)
        expect(local_variable_read_node4[:fields].compact.size).to eq(2)
        expect(local_variable_read_node4[:fields].fetch(:variable)).to eql(l_definition.fetch(:id))
        expect(local_variable_read_node4[:fields].fetch(:type)).to eq(:"Proc[(Int32) -> Int32]")
        expect(populated_blocks(local_variable_read_node4)).to be_empty
        expect(call_call[:blocks][:arguments][:reachable]).to be_nil
        expect(children(call_call, :arguments).size).to eq(1)

        expect(argument_node4[:kind]).to eq(:argument)
        expect(argument_node4[:line]).to eql(16)
        expect(argument_node4[:fields].compact.size).to eq(1)
        expect(argument_node4[:fields].fetch(:parameter)).to eql(return_value5.fetch(:id))
        expect(populated_blocks(argument_node4).keys).to contain_exactly(:value)
        expect(argument_node4[:blocks][:value][:reachable]).to be_nil
        expect(children(argument_node4, :value).size).to eq(1)

        expect(integer_node2[:kind]).to eq(:integer)
        expect(integer_node2[:line]).to eql(16)
        expect(integer_node2[:fields].compact.size).to eq(1)
        expect(integer_node2[:fields].fetch(:value)).to eql(1)
        expect(populated_blocks(integer_node2)).to be_empty

        expect(write_f[:kind]).to eq(:write)
        expect(write_f[:line]).to eql(17)
        expect(write_f[:fields].compact).to be_empty
        expect(populated_blocks(write_f).keys).to contain_exactly(:target, :value)
        expect(write_f[:blocks][:target][:reachable]).to be_nil
        expect(children(write_f, :target).size).to eq(1)

        expect(local_variable_target_node3[:kind]).to eq(:local_variable_target)
        expect(local_variable_target_node3[:line]).to eql(17)
        expect(local_variable_target_node3[:fields].compact.size).to eq(1)
        expect(local_variable_target_node3[:fields].fetch(:variable)).to eql(f_definition.fetch(:id))
        expect(populated_blocks(local_variable_target_node3)).to be_empty
        expect(children(write_f, :value).size).to eq(1)

        expect(lambda_node[:kind]).to eq(:lambda)
        expect(lambda_node[:line]).to eql(17)
        expect(lambda_node[:fields].compact.size).to eq(1)
        expect(lambda_node[:fields].fetch(:return_variable)).to eql(return_value10.fetch(:id))
        expect(populated_blocks(lambda_node).keys).to contain_exactly(:positional_parameters, :body)
        expect(lambda_node[:blocks][:positional_parameters][:reachable]).to be_nil
        expect(children(lambda_node, :positional_parameters).size).to eq(1)

        expect(parameter_node6[:kind]).to eq(:parameter)
        expect(parameter_node6[:line]).to eql(17)
        expect(parameter_node6[:fields].compact.size).to eq(1)
        expect(parameter_node6[:fields].fetch(:variable)).to eql(y_definition.fetch(:id))
        expect(populated_blocks(parameter_node6)).to be_empty
        expect(children(lambda_node, :body).size).to eq(1)

        expect(lambda_scope[:kind]).to eq(:scope)
        expect(lambda_scope[:line]).to eql(17)
        expect(lambda_scope[:fields].compact).to be_empty
        expect(populated_blocks(lambda_scope).keys).to contain_exactly(:variables, :body)
        expect(lambda_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(lambda_scope, :variables).size).to eq(2)

        expect(y_definition[:kind]).to eq(:variable_definition)
        expect(y_definition[:line]).to be_nil
        expect(y_definition[:fields].compact.size).to eq(2)
        expect(y_definition[:fields].fetch(:name)).to eq(:y)
        expect(y_definition[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(y_definition)).to be_empty

        expect(return_value10[:kind]).to eq(:variable_definition)
        expect(return_value10[:line]).to be_nil
        expect(return_value10[:fields].compact.size).to eq(1)
        expect(return_value10[:fields].fetch(:type)).to eq(:Float)
        expect(populated_blocks(return_value10)).to be_empty
        expect(children(lambda_scope, :body).size).to eq(1)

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

        expect(local_variable_read_node5[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node5[:line]).to eql(17)
        expect(local_variable_read_node5[:fields].compact.size).to eq(2)
        expect(local_variable_read_node5[:fields].fetch(:variable)).to eql(y_definition.fetch(:id))
        expect(local_variable_read_node5[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(local_variable_read_node5)).to be_empty
        expect(operator_call2[:blocks][:arguments][:reachable]).to be_nil
        expect(children(operator_call2, :arguments).size).to eq(1)

        expect(argument_node5[:kind]).to eq(:argument)
        expect(argument_node5[:line]).to eql(17)
        expect(argument_node5[:fields].compact.size).to eq(1)
        expect(argument_node5[:fields].fetch(:parameter)).to eql(other_definition2.fetch(:id))
        expect(populated_blocks(argument_node5).keys).to contain_exactly(:value)
        expect(argument_node5[:blocks][:value][:reachable]).to be_nil
        expect(children(argument_node5, :value).size).to eq(1)

        expect(float_node[:kind]).to eq(:float)
        expect(float_node[:line]).to eql(17)
        expect(float_node[:fields].compact.size).to eq(1)
        expect(float_node[:fields].fetch(:value)).to eq("1.5")
        expect(populated_blocks(float_node)).to be_empty

        expect(write_d[:kind]).to eq(:write)
        expect(write_d[:line]).to eql(18)
        expect(write_d[:fields].compact).to be_empty
        expect(populated_blocks(write_d).keys).to contain_exactly(:target, :value)
        expect(write_d[:blocks][:target][:reachable]).to be_nil
        expect(children(write_d, :target).size).to eq(1)

        expect(local_variable_target_node4[:kind]).to eq(:local_variable_target)
        expect(local_variable_target_node4[:line]).to eql(18)
        expect(local_variable_target_node4[:fields].compact.size).to eq(1)
        expect(local_variable_target_node4[:fields].fetch(:variable)).to eql(d_definition.fetch(:id))
        expect(populated_blocks(local_variable_target_node4)).to be_empty
        expect(children(write_d, :value).size).to eq(1)

        expect(call_call2[:kind]).to eq(:call)
        expect(call_call2[:line]).to eql(18)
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
        expect(local_variable_read_node6[:line]).to eql(18)
        expect(local_variable_read_node6[:fields].compact.size).to eq(2)
        expect(local_variable_read_node6[:fields].fetch(:variable)).to eql(f_definition.fetch(:id))
        expect(local_variable_read_node6[:fields].fetch(:type)).to eq(:"Proc[(Int32) -> Float]")
        expect(populated_blocks(local_variable_read_node6)).to be_empty
        expect(call_call2[:blocks][:arguments][:reachable]).to be_nil
        expect(children(call_call2, :arguments).size).to eq(1)

        expect(argument_node6[:kind]).to eq(:argument)
        expect(argument_node6[:line]).to eql(18)
        expect(argument_node6[:fields].compact.size).to eq(1)
        expect(argument_node6[:fields].fetch(:parameter)).to eql(return_value7.fetch(:id))
        expect(populated_blocks(argument_node6).keys).to contain_exactly(:value)
        expect(argument_node6[:blocks][:value][:reachable]).to be_nil
        expect(children(argument_node6, :value).size).to eq(1)

        expect(integer_node3[:kind]).to eq(:integer)
        expect(integer_node3[:line]).to eql(18)
        expect(integer_node3[:fields].compact.size).to eq(1)
        expect(integer_node3[:fields].fetch(:value)).to eql(2)
        expect(populated_blocks(integer_node3)).to be_empty

        expect(write_n[:kind]).to eq(:write)
        expect(write_n[:line]).to eql(19)
        expect(write_n[:fields].compact).to be_empty
        expect(populated_blocks(write_n).keys).to contain_exactly(:target, :value)
        expect(write_n[:blocks][:target][:reachable]).to be_nil
        expect(children(write_n, :target).size).to eq(1)

        expect(local_variable_target_node5[:kind]).to eq(:local_variable_target)
        expect(local_variable_target_node5[:line]).to eql(19)
        expect(local_variable_target_node5[:fields].compact.size).to eq(1)
        expect(local_variable_target_node5[:fields].fetch(:variable)).to eql(n_definition.fetch(:id))
        expect(populated_blocks(local_variable_target_node5)).to be_empty
        expect(write_n[:blocks][:value][:reachable]).to be_nil
        expect(children(write_n, :value).size).to eq(1)

        expect(call_node[:kind]).to eq(:call)
        expect(call_node[:line]).to eql(19)
        expect(call_node[:fields].compact.size).to eq(6)
        expect(call_node[:fields].fetch(:name)).to eq(:lambda)
        expect(call_node[:fields].fetch(:safe_navigation)).to be(false)
        expect(call_node[:fields].fetch(:forwarding)).to be(false)
        expect(call_node[:fields].fetch(:attribute_write)).to be(false)
        expect(call_node[:fields].fetch(:callee)).to eql(lambda_method.fetch(:id))
        expect(call_node[:fields].fetch(:type)).to eq(:never)
        expect(populated_blocks(call_node)).to be_empty

        expect(write_g[:kind]).to eq(:write)
        expect(write_g[:line]).to eql(20)
        expect(write_g[:fields].compact).to be_empty
        expect(populated_blocks(write_g).keys).to contain_exactly(:target, :value)
        expect(write_g[:blocks][:target][:reachable]).to be_nil
        expect(children(write_g, :target).size).to eq(1)

        expect(local_variable_target_node6[:kind]).to eq(:local_variable_target)
        expect(local_variable_target_node6[:line]).to eql(20)
        expect(local_variable_target_node6[:fields].compact.size).to eq(1)
        expect(local_variable_target_node6[:fields].fetch(:variable)).to eql(g_definition.fetch(:id))
        expect(populated_blocks(local_variable_target_node6)).to be_empty
        expect(children(write_g, :value).size).to eq(1)

        expect(call_node2[:kind]).to eq(:call)
        expect(call_node2[:line]).to eql(20)
        expect(call_node2[:fields].compact.size).to eq(6)
        expect(call_node2[:fields].fetch(:name)).to eq(:lambda)
        expect(call_node2[:fields].fetch(:safe_navigation)).to be(false)
        expect(call_node2[:fields].fetch(:forwarding)).to be(false)
        expect(call_node2[:fields].fetch(:attribute_write)).to be(false)
        expect(call_node2[:fields].fetch(:callee)).to eql(lambda_method.fetch(:id))
        expect(call_node2[:fields].fetch(:type)).to eq(:never)
        expect(populated_blocks(call_node2).keys).to contain_exactly(:block)
        expect(call_node2[:blocks][:block][:reachable]).to be_nil
        expect(children(call_node2, :block).size).to eq(1)

        expect(block_argument_node[:kind]).to eq(:block_argument)
        expect(block_argument_node[:line]).to eql(20)
        expect(block_argument_node[:fields].compact).to be_empty
        expect(populated_blocks(block_argument_node).keys).to contain_exactly(:expression)
        expect(block_argument_node[:blocks][:expression][:reachable]).to be_nil
        expect(children(block_argument_node, :expression).size).to eq(1)

        expect(local_variable_read_node7[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node7[:line]).to eql(20)
        expect(local_variable_read_node7[:fields].compact.size).to eq(2)
        expect(local_variable_read_node7[:fields].fetch(:variable)).to eql(l_definition.fetch(:id))
        expect(local_variable_read_node7[:fields].fetch(:type)).to eq(:"Proc[(Int32) -> Int32]")
        expect(populated_blocks(local_variable_read_node7)).to be_empty

        expect(write_e[:kind]).to eq(:write)
        expect(write_e[:line]).to eql(21)
        expect(write_e[:fields].compact).to be_empty
        expect(populated_blocks(write_e).keys).to contain_exactly(:target, :value)
        expect(write_e[:blocks][:target][:reachable]).to be_nil
        expect(children(write_e, :target).size).to eq(1)

        expect(local_variable_target_node7[:kind]).to eq(:local_variable_target)
        expect(local_variable_target_node7[:line]).to eql(21)
        expect(local_variable_target_node7[:fields].compact.size).to eq(1)
        expect(local_variable_target_node7[:fields].fetch(:variable)).to eql(e_definition.fetch(:id))
        expect(populated_blocks(local_variable_target_node7)).to be_empty
        expect(write_e[:blocks][:value][:reachable]).to be_nil
        expect(children(write_e, :value).size).to eq(1)

        expect(integer_node4[:kind]).to eq(:integer)
        expect(integer_node4[:line]).to eql(21)
        expect(integer_node4[:fields].compact.size).to eq(1)
        expect(integer_node4[:fields].fetch(:value)).to eql(1)
        expect(populated_blocks(integer_node4)).to be_empty

        expect(write_h[:kind]).to eq(:write)
        expect(write_h[:line]).to eql(22)
        expect(write_h[:fields].compact).to be_empty
        expect(populated_blocks(write_h).keys).to contain_exactly(:target, :value)
        expect(write_h[:blocks][:target][:reachable]).to be_nil
        expect(children(write_h, :target).size).to eq(1)

        expect(local_variable_target_node8[:kind]).to eq(:local_variable_target)
        expect(local_variable_target_node8[:line]).to eql(22)
        expect(local_variable_target_node8[:fields].compact.size).to eq(1)
        expect(local_variable_target_node8[:fields].fetch(:variable)).to eql(h_definition.fetch(:id))
        expect(populated_blocks(local_variable_target_node8)).to be_empty
        expect(write_h[:blocks][:value][:reachable]).to be_nil
        expect(children(write_h, :value).size).to eq(1)

        expect(lambda_node2[:kind]).to eq(:lambda)
        expect(lambda_node2[:line]).to eql(22)
        expect(lambda_node2[:fields].compact.size).to eq(1)
        expect(lambda_node2[:fields].fetch(:return_variable)).to eql(return_value11.fetch(:id))
        expect(populated_blocks(lambda_node2).keys).to contain_exactly(:body)
        expect(lambda_node2[:blocks][:body][:reachable]).to be_nil
        expect(children(lambda_node2, :body).size).to eq(1)

        expect(lambda_node2_scope[:kind]).to eq(:scope)
        expect(lambda_node2_scope[:line]).to eql(22)
        expect(lambda_node2_scope[:fields].compact).to be_empty
        expect(populated_blocks(lambda_node2_scope).keys).to contain_exactly(:variables, :body)
        expect(lambda_node2_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(lambda_node2_scope, :variables).size).to eq(1)

        expect(return_value11[:kind]).to eq(:variable_definition)
        expect(return_value11[:line]).to be_nil
        expect(return_value11[:fields].compact.size).to eq(1)
        expect(return_value11[:fields].fetch(:type)).to eq(:Int32?)
        expect(populated_blocks(return_value11)).to be_empty
        expect(lambda_node2_scope[:blocks][:body][:reachable]).to be_nil
        expect(children(lambda_node2_scope, :body).size).to eq(1)

        expect(local_variable_read_node8[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node8[:line]).to eql(22)
        expect(local_variable_read_node8[:fields].compact.size).to eq(2)
        expect(local_variable_read_node8[:fields].fetch(:variable)).to eql(e_definition.fetch(:id))
        expect(local_variable_read_node8[:fields].fetch(:type)).to eq(:Int32?)
        expect(populated_blocks(local_variable_read_node8)).to be_empty

        expect(write_e2[:kind]).to eq(:write)
        expect(write_e2[:line]).to eql(23)
        expect(write_e2[:fields].compact).to be_empty
        expect(populated_blocks(write_e2).keys).to contain_exactly(:target, :value)
        expect(write_e2[:blocks][:target][:reachable]).to be_nil
        expect(children(write_e2, :target).size).to eq(1)

        expect(local_variable_target_node9[:kind]).to eq(:local_variable_target)
        expect(local_variable_target_node9[:line]).to eql(23)
        expect(local_variable_target_node9[:fields].compact.size).to eq(1)
        expect(local_variable_target_node9[:fields].fetch(:variable)).to eql(e_definition.fetch(:id))
        expect(populated_blocks(local_variable_target_node9)).to be_empty
        expect(write_e2[:blocks][:value][:reachable]).to be_nil
        expect(children(write_e2, :value).size).to eq(1)

        expect(nil_node[:kind]).to eq(:nil)
        expect(nil_node[:line]).to eql(23)
        expect(nil_node[:fields].compact).to be_empty
        expect(populated_blocks(nil_node)).to be_empty

        expect(write_i[:kind]).to eq(:write)
        expect(write_i[:line]).to eql(24)
        expect(write_i[:fields].compact).to be_empty
        expect(populated_blocks(write_i).keys).to contain_exactly(:target, :value)
        expect(write_i[:blocks][:target][:reachable]).to be_nil
        expect(children(write_i, :target).size).to eq(1)

        expect(local_variable_target_node10[:kind]).to eq(:local_variable_target)
        expect(local_variable_target_node10[:line]).to eql(24)
        expect(local_variable_target_node10[:fields].compact.size).to eq(1)
        expect(local_variable_target_node10[:fields].fetch(:variable)).to eql(i_definition.fetch(:id))
        expect(populated_blocks(local_variable_target_node10)).to be_empty
        expect(children(write_i, :value).size).to eq(1)

        expect(call_node3[:kind]).to eq(:call)
        expect(call_node3[:line]).to eql(24)
        expect(call_node3[:fields].compact.size).to eq(6)
        expect(call_node3[:fields].fetch(:name)).to eq(:call)
        expect(call_node3[:fields].fetch(:safe_navigation)).to be(false)
        expect(call_node3[:fields].fetch(:forwarding)).to be(false)
        expect(call_node3[:fields].fetch(:attribute_write)).to be(false)
        expect(call_node3[:fields].fetch(:callee)).to eql(call_method3.fetch(:id))
        expect(call_node3[:fields].fetch(:type)).to eq(:Int32?)
        expect(populated_blocks(call_node3).keys).to contain_exactly(:receiver)
        expect(call_node3[:blocks][:receiver][:reachable]).to be_nil
        expect(children(call_node3, :receiver).size).to eq(1)

        expect(local_variable_read_node9[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node9[:line]).to eql(24)
        expect(local_variable_read_node9[:fields].compact.size).to eq(2)
        expect(local_variable_read_node9[:fields].fetch(:variable)).to eql(h_definition.fetch(:id))
        expect(local_variable_read_node9[:fields].fetch(:type)).to eq(:"Proc[() -> Int32?]")
        expect(populated_blocks(local_variable_read_node9)).to be_empty
      end
    end

    context "with lambdas that calls and a yield pass a number of arguments they do not take" do
      let(:source) { <<~RUBY }
        #{prelude}class Integer
          Primitive.native_def :+, function: :add, returns: Int, parameters: { other: Int }
        end
        class Proc
          def call(...) = Primitive.proc_call(...)
        end
        def two = yield(1, 2)
        k = ->(a, b = 2) { a + b }
        p1 = k.call(1)
        p2 = k.call(1, 3)
        p3 = k.call(1.5, 2, 3)
        q = two(&->(a) { a })
        r = two { |a| a }
      RUBY

      let(:integer_class) { statements.fetch(2) }
      let(:integer_class_scope) { children(integer_class, :body).fetch(0) }
      let(:operator_method) { children(integer_class_scope, :body).fetch(0) }
      let(:operator_method_scope) { children(operator_method, :body).fetch(0) }
      let(:return_value) { children(operator_method_scope, :variables).fetch(2) }
      let(:other_definition) { children(operator_method_scope, :variables).fetch(1) }
      let(:proc_class) { statements.fetch(3) }
      let(:proc_class_scope) { children(proc_class, :body).fetch(0) }
      let(:call_method) { children(proc_class_scope, :body).fetch(0) }
      let(:call_method_scope) { children(call_method, :body).fetch(0) }
      let(:return_value2) { children(call_method_scope, :variables).fetch(1) }
      let(:return_value3) { children(call_method_scope, :variables).fetch(3) }
      let(:write_k) { statements.fetch(6) }
      let(:lambda_node) { children(write_k, :value).fetch(0) }
      let(:call_method2) { children(proc_class_scope, :body).fetch(1) }
      let(:call_method2_scope) { children(call_method2, :body).fetch(0) }
      let(:return_value4) { children(call_method2_scope, :variables).fetch(1) }
      let(:return_value5) { children(call_method2_scope, :variables).fetch(3) }
      let(:return_value6) { children(call_method2_scope, :variables).fetch(4) }
      let(:call_method3) { children(proc_class_scope, :body).fetch(2) }
      let(:call_method3_scope) { children(call_method3, :body).fetch(0) }
      let(:return_value7) { children(call_method3_scope, :variables).fetch(1) }
      let(:return_value8) { children(call_method3_scope, :variables).fetch(3) }
      let(:return_value9) { children(call_method3_scope, :variables).fetch(4) }
      let(:return_value10) { children(call_method3_scope, :variables).fetch(5) }
      let(:two_method) { statements.fetch(4) }
      let(:two_method_scope) { children(two_method, :body).fetch(0) }
      let(:return_value11) { children(two_method_scope, :variables).fetch(1) }
      let(:return_value12) { children(two_method_scope, :variables).fetch(2) }
      let(:write_q) { statements.fetch(10) }
      let(:two_call) { children(write_q, :value).fetch(0) }
      let(:block_argument_node) { children(two_call, :block).fetch(0) }
      let(:lambda_node2) { children(block_argument_node, :expression).fetch(0) }
      let(:two_method2) { statements.fetch(5) }
      let(:two_method2_scope) { children(two_method2, :body).fetch(0) }
      let(:return_value13) { children(two_method2_scope, :variables).fetch(1) }
      let(:return_value14) { children(two_method2_scope, :variables).fetch(2) }
      let(:write_r) { statements.fetch(11) }
      let(:two_call2) { children(write_r, :value).fetch(0) }
      let(:block_node) { children(two_call2, :block).fetch(0) }
      let(:k_definition) { variable_definitions.fetch(1) }
      let(:lambda_scope) { children(lambda_node, :body).fetch(0) }
      let(:return_value15) { children(lambda_scope, :variables).fetch(2) }
      let(:a_definition) { children(lambda_scope, :variables).fetch(0) }
      let(:b_definition) { children(lambda_scope, :variables).fetch(1) }
      let(:p1_definition) { variable_definitions.fetch(2) }
      let(:p2_definition) { variable_definitions.fetch(3) }
      let(:p3_definition) { variable_definitions.fetch(4) }
      let(:q_definition) { variable_definitions.fetch(5) }
      let(:lambda_node2_scope) { children(lambda_node2, :body).fetch(0) }
      let(:return_value16) { children(lambda_node2_scope, :variables).fetch(1) }
      let(:a_definition2) { children(lambda_node2_scope, :variables).fetch(0) }
      let(:r_definition) { variable_definitions.fetch(6) }
      let(:block_scope) { children(block_node, :body).fetch(0) }
      let(:return_value17) { children(block_scope, :variables).fetch(1) }
      let(:a_definition3) { children(block_scope, :variables).fetch(0) }
      let(:operator_call) { children(lambda_scope, :body).fetch(0) }
      let(:write_p1) { statements.fetch(7) }
      let(:call_call) { children(write_p1, :value).fetch(0) }
      let(:write_p2) { statements.fetch(8) }
      let(:call_call2) { children(write_p2, :value).fetch(0) }
      let(:write_p3) { statements.fetch(9) }
      let(:call_call3) { children(write_p3, :value).fetch(0) }
      let(:constant_read_node) { children(integer_class, :constant_path).fetch(0) }
      let(:variable_definition_node) { children(integer_class_scope, :variables).fetch(0) }
      let(:parameter_node) { children(operator_method, :positional_parameters).fetch(0) }
      let(:variable_definition_node2) { children(operator_method_scope, :variables).fetch(0) }
      let(:constant_read_node2) { children(proc_class, :constant_path).fetch(0) }
      let(:variable_definition_node3) { children(proc_class_scope, :variables).fetch(0) }
      let(:parameter_node2) { children(call_method, :positional_parameters).fetch(0) }
      let(:variable_definition_node4) { children(call_method_scope, :variables).fetch(0) }
      let(:proc_call_node) { children(call_method_scope, :body).fetch(0) }
      let(:call_block_parameter) { children(call_method, :block_parameter).fetch(0) }
      let(:call_block_definition) { children(call_method_scope, :variables).fetch(2) }
      let(:call_block_argument) { children(proc_call_node, :block).fetch(0) }
      let(:call_block_read) { children(call_block_argument, :expression).fetch(0) }
      let(:argument_node) { children(proc_call_node, :arguments).fetch(0) }
      let(:local_variable_read_node) { children(argument_node, :value).fetch(0) }
      let(:parameter_node3) { children(call_method2, :positional_parameters).fetch(0) }
      let(:parameter_node4) { children(call_method2, :positional_parameters).fetch(1) }
      let(:variable_definition_node5) { children(call_method2_scope, :variables).fetch(0) }
      let(:proc_call_node2) { children(call_method2_scope, :body).fetch(0) }
      let(:call_method2_block_parameter) { children(call_method2, :block_parameter).fetch(0) }
      let(:call_method2_block_definition) { children(call_method2_scope, :variables).fetch(2) }
      let(:call_method2_block_argument) { children(proc_call_node2, :block).fetch(0) }
      let(:call_method2_block_read) { children(call_method2_block_argument, :expression).fetch(0) }
      let(:argument_node2) { children(proc_call_node2, :arguments).fetch(0) }
      let(:local_variable_read_node2) { children(argument_node2, :value).fetch(0) }
      let(:argument_node3) { children(proc_call_node2, :arguments).fetch(1) }
      let(:local_variable_read_node3) { children(argument_node3, :value).fetch(0) }
      let(:parameter_node5) { children(call_method3, :positional_parameters).fetch(0) }
      let(:parameter_node6) { children(call_method3, :positional_parameters).fetch(1) }
      let(:parameter_node7) { children(call_method3, :positional_parameters).fetch(2) }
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
      let(:argument_node6) { children(proc_call_node3, :arguments).fetch(2) }
      let(:local_variable_read_node6) { children(argument_node6, :value).fetch(0) }
      let(:parameter_node8) { children(two_method, :block_parameter).fetch(0) }
      let(:variable_definition_node7) { children(two_method_scope, :variables).fetch(0) }
      let(:yield_node) { children(two_method_scope, :body).fetch(0) }
      let(:argument_node7) { children(yield_node, :arguments).fetch(0) }
      let(:integer_node) { children(argument_node7, :value).fetch(0) }
      let(:argument_node8) { children(yield_node, :arguments).fetch(1) }
      let(:integer_node2) { children(argument_node8, :value).fetch(0) }
      let(:parameter_node9) { children(two_method2, :block_parameter).fetch(0) }
      let(:variable_definition_node8) { children(two_method2_scope, :variables).fetch(0) }
      let(:yield_node2) { children(two_method2_scope, :body).fetch(0) }
      let(:argument_node9) { children(yield_node2, :arguments).fetch(0) }
      let(:integer_node3) { children(argument_node9, :value).fetch(0) }
      let(:argument_node10) { children(yield_node2, :arguments).fetch(1) }
      let(:integer_node4) { children(argument_node10, :value).fetch(0) }
      let(:local_variable_target_node) { children(write_k, :target).fetch(0) }
      let(:parameter_node10) { children(lambda_node, :positional_parameters).fetch(0) }
      let(:parameter_node11) { children(lambda_node, :positional_parameters).fetch(1) }
      let(:integer_node5) { children(parameter_node11, :value).fetch(0) }
      let(:local_variable_read_node7) { children(operator_call, :receiver).fetch(0) }
      let(:argument_node11) { children(operator_call, :arguments).fetch(0) }
      let(:local_variable_read_node8) { children(argument_node11, :value).fetch(0) }
      let(:local_variable_target_node2) { children(write_p1, :target).fetch(0) }
      let(:local_variable_read_node9) { children(call_call, :receiver).fetch(0) }
      let(:argument_node12) { children(call_call, :arguments).fetch(0) }
      let(:integer_node6) { children(argument_node12, :value).fetch(0) }
      let(:local_variable_target_node3) { children(write_p2, :target).fetch(0) }
      let(:local_variable_read_node10) { children(call_call2, :receiver).fetch(0) }
      let(:argument_node13) { children(call_call2, :arguments).fetch(0) }
      let(:integer_node7) { children(argument_node13, :value).fetch(0) }
      let(:argument_node14) { children(call_call2, :arguments).fetch(1) }
      let(:integer_node8) { children(argument_node14, :value).fetch(0) }
      let(:local_variable_target_node4) { children(write_p3, :target).fetch(0) }
      let(:local_variable_read_node11) { children(call_call3, :receiver).fetch(0) }
      let(:argument_node15) { children(call_call3, :arguments).fetch(0) }
      let(:float_node) { children(argument_node15, :value).fetch(0) }
      let(:argument_node16) { children(call_call3, :arguments).fetch(1) }
      let(:integer_node9) { children(argument_node16, :value).fetch(0) }
      let(:argument_node17) { children(call_call3, :arguments).fetch(2) }
      let(:integer_node10) { children(argument_node17, :value).fetch(0) }
      let(:local_variable_target_node5) { children(write_q, :target).fetch(0) }
      let(:parameter_node12) { children(lambda_node2, :positional_parameters).fetch(0) }
      let(:local_variable_read_node12) { children(lambda_node2_scope, :body).fetch(0) }
      let(:local_variable_target_node6) { children(write_r, :target).fetch(0) }
      let(:parameter_node13) { children(block_node, :positional_parameters).fetch(0) }
      let(:local_variable_read_node13) { children(block_scope, :body).fetch(0) }

      it do # rubocop:disable Metrics/BlockLength
        expect(variable_definitions.size).to eq(7)

        expect(self_definition[:kind]).to eq(:variable_definition)
        expect(self_definition[:line]).to be_nil
        expect(self_definition[:fields].compact.size).to eq(2)
        expect(self_definition[:fields].fetch(:name)).to eq(:self)
        expect(self_definition[:fields].fetch(:type)).to eq(:Object)
        expect(populated_blocks(self_definition)).to be_empty

        expect(k_definition[:kind]).to eq(:variable_definition)
        expect(k_definition[:line]).to be_nil
        expect(k_definition[:fields].compact.size).to eq(2)
        expect(k_definition[:fields].fetch(:name)).to eq(:k)
        expect(k_definition[:fields].fetch(:type)).to eq(:"Proc[(Int32, Int32) -> Int32]")
        expect(populated_blocks(k_definition)).to be_empty

        expect(p1_definition[:kind]).to eq(:variable_definition)
        expect(p1_definition[:line]).to be_nil
        expect(p1_definition[:fields].compact.size).to eq(2)
        expect(p1_definition[:fields].fetch(:name)).to eq(:p1)
        expect(p1_definition[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(p1_definition)).to be_empty

        expect(p2_definition[:kind]).to eq(:variable_definition)
        expect(p2_definition[:line]).to be_nil
        expect(p2_definition[:fields].compact.size).to eq(2)
        expect(p2_definition[:fields].fetch(:name)).to eq(:p2)
        expect(p2_definition[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(p2_definition)).to be_empty

        expect(p3_definition[:kind]).to eq(:variable_definition)
        expect(p3_definition[:line]).to be_nil
        expect(p3_definition[:fields].compact.size).to eq(2)
        expect(p3_definition[:fields].fetch(:name)).to eq(:p3)
        expect(p3_definition[:fields].fetch(:type)).to eq(:nil)
        expect(populated_blocks(p3_definition)).to be_empty

        expect(q_definition[:kind]).to eq(:variable_definition)
        expect(q_definition[:line]).to be_nil
        expect(q_definition[:fields].compact.size).to eq(2)
        expect(q_definition[:fields].fetch(:name)).to eq(:q)
        expect(q_definition[:fields].fetch(:type)).to eq(:nil)
        expect(populated_blocks(q_definition)).to be_empty

        expect(r_definition[:kind]).to eq(:variable_definition)
        expect(r_definition[:line]).to be_nil
        expect(r_definition[:fields].compact.size).to eq(2)
        expect(r_definition[:fields].fetch(:name)).to eq(:r)
        expect(r_definition[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(r_definition)).to be_empty
        expect(statements.drop(2).size).to eq(10)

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
        expect(operator_method[:fields].fetch(:name)).to eq(:+)
        expect(operator_method[:fields].fetch(:kind)).to eq(:native_def)
        expect(operator_method[:fields].fetch(:function)).to eq(:add)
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
        expect(populated_blocks(call_method).keys).to contain_exactly(:positional_parameters, :block_parameter, :body)
        expect(call_method[:blocks][:positional_parameters][:reachable]).to be_nil
        expect(children(call_method, :positional_parameters).size).to eq(1)

        expect(parameter_node2[:kind]).to eq(:parameter)
        expect(parameter_node2[:line]).to be_nil
        expect(parameter_node2[:fields].compact.size).to eq(1)
        expect(parameter_node2[:fields].fetch(:variable)).to eql(return_value3.fetch(:id))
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
        expect(children(call_method_scope, :variables).size).to eq(4)

        expect(variable_definition_node4[:kind]).to eq(:variable_definition)
        expect(variable_definition_node4[:line]).to be_nil
        expect(variable_definition_node4[:fields].compact.size).to eq(2)
        expect(variable_definition_node4[:fields].fetch(:name)).to eq(:self)
        expect(variable_definition_node4[:fields].fetch(:type)).to eq(:"Proc[(Int32, Int32) -> Int32]")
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
        expect(proc_call_node[:fields][:callees]).to match([eql(lambda_node.fetch(:id))])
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
        expect(children(call_method2, :positional_parameters).size).to eq(2)

        expect(parameter_node3[:kind]).to eq(:parameter)
        expect(parameter_node3[:line]).to be_nil
        expect(parameter_node3[:fields].compact.size).to eq(1)
        expect(parameter_node3[:fields].fetch(:variable)).to eql(return_value5.fetch(:id))
        expect(populated_blocks(parameter_node3)).to be_empty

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
        expect(children(call_method2_scope, :variables).size).to eq(5)

        expect(variable_definition_node5[:kind]).to eq(:variable_definition)
        expect(variable_definition_node5[:line]).to be_nil
        expect(variable_definition_node5[:fields].compact.size).to eq(2)
        expect(variable_definition_node5[:fields].fetch(:name)).to eq(:self)
        expect(variable_definition_node5[:fields].fetch(:type)).to eq(:"Proc[(Int32, Int32) -> Int32]")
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
        expect(return_value5[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(return_value5)).to be_empty

        expect(return_value6[:kind]).to eq(:variable_definition)
        expect(return_value6[:line]).to be_nil
        expect(return_value6[:fields].compact.size).to eq(1)
        expect(return_value6[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(return_value6)).to be_empty
        expect(children(call_method2_scope, :body).size).to eq(1)

        expect(proc_call_node2[:kind]).to eq(:proc_call)
        expect(proc_call_node2[:line]).to eql(9)
        expect(proc_call_node2[:fields].compact.size).to eq(3)
        expect(proc_call_node2[:fields].fetch(:forwarding)).to be(true)
        expect(proc_call_node2[:fields].fetch(:callees)).to match([eql(lambda_node.fetch(:id))])
        expect(proc_call_node2[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(proc_call_node2).keys).to contain_exactly(:arguments, :block)
        expect(proc_call_node2[:blocks][:arguments][:reachable]).to be_nil
        expect(children(proc_call_node2, :arguments).size).to eq(2)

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
        expect(local_variable_read_node2[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(local_variable_read_node2)).to be_empty

        expect(argument_node3[:kind]).to eq(:argument)
        expect(argument_node3[:line]).to eql(9)
        expect(argument_node3[:fields].compact).to be_empty
        expect(populated_blocks(argument_node3).keys).to contain_exactly(:value)
        expect(argument_node3[:blocks][:value][:reachable]).to be_nil
        expect(children(argument_node3, :value).size).to eq(1)

        expect(local_variable_read_node3[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node3[:line]).to eql(9)
        expect(local_variable_read_node3[:fields].compact.size).to eq(2)
        expect(local_variable_read_node3[:fields].fetch(:variable)).to eql(return_value6.fetch(:id))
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
        expect(call_method3[:fields].fetch(:return_variable)).to eql(return_value7.fetch(:id))
        expect(populated_blocks(call_method3).keys).to contain_exactly(:positional_parameters, :block_parameter, :body)
        expect(call_method3[:blocks][:positional_parameters][:reachable]).to be_nil
        expect(children(call_method3, :positional_parameters).size).to eq(3)

        expect(parameter_node5[:kind]).to eq(:parameter)
        expect(parameter_node5[:line]).to be_nil
        expect(parameter_node5[:fields].compact.size).to eq(1)
        expect(parameter_node5[:fields].fetch(:variable)).to eql(return_value8.fetch(:id))
        expect(populated_blocks(parameter_node5)).to be_empty

        expect(parameter_node6[:kind]).to eq(:parameter)
        expect(parameter_node6[:line]).to be_nil
        expect(parameter_node6[:fields].compact.size).to eq(1)
        expect(parameter_node6[:fields].fetch(:variable)).to eql(return_value9.fetch(:id))
        expect(populated_blocks(parameter_node6)).to be_empty

        expect(parameter_node7[:kind]).to eq(:parameter)
        expect(parameter_node7[:line]).to be_nil
        expect(parameter_node7[:fields].compact.size).to eq(1)
        expect(parameter_node7[:fields].fetch(:variable)).to eql(return_value10.fetch(:id))
        expect(populated_blocks(parameter_node7)).to be_empty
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
        expect(children(call_method3_scope, :variables).size).to eq(6)

        expect(variable_definition_node6[:kind]).to eq(:variable_definition)
        expect(variable_definition_node6[:line]).to be_nil
        expect(variable_definition_node6[:fields].compact.size).to eq(2)
        expect(variable_definition_node6[:fields].fetch(:name)).to eq(:self)
        expect(variable_definition_node6[:fields].fetch(:type)).to eq(:"Proc[(Int32, Int32) -> Int32]")
        expect(populated_blocks(variable_definition_node6)).to be_empty

        expect(return_value7[:kind]).to eq(:variable_definition)
        expect(return_value7[:line]).to be_nil
        expect(return_value7[:fields].compact.size).to eq(1)
        expect(return_value7[:fields].fetch(:type)).to eq(:never)
        expect(populated_blocks(return_value7)).to be_empty

        expect(call_method3_block_definition[:kind]).to eq(:variable_definition)
        expect(call_method3_block_definition[:line]).to be_nil
        expect(call_method3_block_definition[:fields].compact.size).to eq(1)
        expect(call_method3_block_definition[:fields].fetch(:type)).to eq(:nil)
        expect(populated_blocks(call_method3_block_definition)).to be_empty

        expect(return_value8[:kind]).to eq(:variable_definition)
        expect(return_value8[:line]).to be_nil
        expect(return_value8[:fields].compact.size).to eq(1)
        expect(return_value8[:fields].fetch(:type)).to eq(:Float)
        expect(populated_blocks(return_value8)).to be_empty

        expect(return_value9[:kind]).to eq(:variable_definition)
        expect(return_value9[:line]).to be_nil
        expect(return_value9[:fields].compact.size).to eq(1)
        expect(return_value9[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(return_value9)).to be_empty

        expect(return_value10[:kind]).to eq(:variable_definition)
        expect(return_value10[:line]).to be_nil
        expect(return_value10[:fields].compact.size).to eq(1)
        expect(return_value10[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(return_value10)).to be_empty
        expect(children(call_method3_scope, :body).size).to eq(1)

        expect(proc_call_node3[:kind]).to eq(:proc_call)
        expect(proc_call_node3[:line]).to eql(9)
        expect(proc_call_node3[:fields].compact.size).to eq(3)
        expect(proc_call_node3[:fields].fetch(:forwarding)).to be(true)
        expect(proc_call_node3[:fields].fetch(:callees)).to match([eql(lambda_node.fetch(:id))])
        expect(proc_call_node3[:fields].fetch(:type)).to eq(:never)
        expect(populated_blocks(proc_call_node3).keys).to contain_exactly(:arguments, :block)
        expect(proc_call_node3[:blocks][:arguments][:reachable]).to be_nil
        expect(children(proc_call_node3, :arguments).size).to eq(3)

        expect(argument_node4[:kind]).to eq(:argument)
        expect(argument_node4[:line]).to eql(9)
        expect(argument_node4[:fields].compact).to be_empty
        expect(populated_blocks(argument_node4).keys).to contain_exactly(:value)
        expect(argument_node4[:blocks][:value][:reachable]).to be_nil
        expect(children(argument_node4, :value).size).to eq(1)

        expect(local_variable_read_node4[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node4[:line]).to eql(9)
        expect(local_variable_read_node4[:fields].compact.size).to eq(2)
        expect(local_variable_read_node4[:fields].fetch(:variable)).to eql(return_value8.fetch(:id))
        expect(local_variable_read_node4[:fields].fetch(:type)).to eq(:Float)
        expect(populated_blocks(local_variable_read_node4)).to be_empty

        expect(argument_node5[:kind]).to eq(:argument)
        expect(argument_node5[:line]).to eql(9)
        expect(argument_node5[:fields].compact).to be_empty
        expect(populated_blocks(argument_node5).keys).to contain_exactly(:value)
        expect(argument_node5[:blocks][:value][:reachable]).to be_nil
        expect(children(argument_node5, :value).size).to eq(1)

        expect(local_variable_read_node5[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node5[:line]).to eql(9)
        expect(local_variable_read_node5[:fields].compact.size).to eq(2)
        expect(local_variable_read_node5[:fields].fetch(:variable)).to eql(return_value9.fetch(:id))
        expect(local_variable_read_node5[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(local_variable_read_node5)).to be_empty

        expect(argument_node6[:kind]).to eq(:argument)
        expect(argument_node6[:line]).to eql(9)
        expect(argument_node6[:fields].compact).to be_empty
        expect(populated_blocks(argument_node6).keys).to contain_exactly(:value)
        expect(argument_node6[:blocks][:value][:reachable]).to be_nil
        expect(children(argument_node6, :value).size).to eq(1)

        expect(local_variable_read_node6[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node6[:line]).to eql(9)
        expect(local_variable_read_node6[:fields].compact.size).to eq(2)
        expect(local_variable_read_node6[:fields].fetch(:variable)).to eql(return_value10.fetch(:id))
        expect(local_variable_read_node6[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(local_variable_read_node6)).to be_empty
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

        expect(two_method[:kind]).to eq(:method_definition)
        expect(two_method[:line]).to eql(11)
        expect(two_method[:fields].compact.size).to eq(4)
        expect(two_method[:fields].fetch(:name)).to eq(:two)
        expect(two_method[:fields].fetch(:kind)).to eq(:def)
        expect(two_method[:fields].fetch(:forwarding)).to be(false)
        expect(two_method[:fields].fetch(:return_variable)).to eql(return_value11.fetch(:id))
        expect(populated_blocks(two_method).keys).to contain_exactly(:block_parameter, :body)
        expect(two_method[:blocks][:block_parameter][:reachable]).to be_nil
        expect(children(two_method, :block_parameter).size).to eq(1)

        expect(parameter_node8[:kind]).to eq(:parameter)
        expect(parameter_node8[:line]).to be_nil
        expect(parameter_node8[:fields].compact.size).to eq(1)
        expect(parameter_node8[:fields].fetch(:variable)).to eql(return_value12.fetch(:id))
        expect(populated_blocks(parameter_node8)).to be_empty
        expect(children(two_method, :body).size).to eq(1)

        expect(two_method_scope[:kind]).to eq(:scope)
        expect(two_method_scope[:line]).to eql(11)
        expect(two_method_scope[:fields].compact).to be_empty
        expect(populated_blocks(two_method_scope).keys).to contain_exactly(:variables, :body)
        expect(two_method_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(two_method_scope, :variables).size).to eq(3)

        expect(variable_definition_node7[:kind]).to eq(:variable_definition)
        expect(variable_definition_node7[:line]).to be_nil
        expect(variable_definition_node7[:fields].compact.size).to eq(2)
        expect(variable_definition_node7[:fields].fetch(:name)).to eq(:self)
        expect(variable_definition_node7[:fields].fetch(:type)).to eq(:Object)
        expect(populated_blocks(variable_definition_node7)).to be_empty

        expect(return_value11[:kind]).to eq(:variable_definition)
        expect(return_value11[:line]).to be_nil
        expect(return_value11[:fields].compact.size).to eq(1)
        expect(return_value11[:fields].fetch(:type)).to eq(:never)
        expect(populated_blocks(return_value11)).to be_empty

        expect(return_value12[:kind]).to eq(:variable_definition)
        expect(return_value12[:line]).to be_nil
        expect(return_value12[:fields].compact.size).to eq(1)
        expect(return_value12[:fields].fetch(:type)).to eq(:"Proc[(never) -> never]")
        expect(populated_blocks(return_value12)).to be_empty
        expect(two_method_scope[:blocks][:body][:reachable]).to be_nil
        expect(children(two_method_scope, :body).size).to eq(1)

        expect(yield_node[:kind]).to eq(:yield)
        expect(yield_node[:line]).to eql(11)
        expect(yield_node[:fields].compact.size).to eq(3)
        expect(yield_node[:fields].fetch(:block_parameter)).to eql(return_value12.fetch(:id))
        expect(yield_node[:fields].fetch(:callees)).to match([eql(lambda_node2.fetch(:id))])
        expect(yield_node[:fields].fetch(:type)).to eq(:never)
        expect(populated_blocks(yield_node).keys).to contain_exactly(:arguments)
        expect(yield_node[:blocks][:arguments][:reachable]).to be_nil
        expect(children(yield_node, :arguments).size).to eq(2)

        expect(argument_node7[:kind]).to eq(:argument)
        expect(argument_node7[:line]).to eql(11)
        expect(argument_node7[:fields].compact).to be_empty
        expect(populated_blocks(argument_node7).keys).to contain_exactly(:value)
        expect(argument_node7[:blocks][:value][:reachable]).to be_nil
        expect(children(argument_node7, :value).size).to eq(1)

        expect(integer_node[:kind]).to eq(:integer)
        expect(integer_node[:line]).to eql(11)
        expect(integer_node[:fields].compact.size).to eq(1)
        expect(integer_node[:fields].fetch(:value)).to eql(1)
        expect(populated_blocks(integer_node)).to be_empty

        expect(argument_node8[:kind]).to eq(:argument)
        expect(argument_node8[:line]).to eql(11)
        expect(argument_node8[:fields].compact).to be_empty
        expect(populated_blocks(argument_node8).keys).to contain_exactly(:value)
        expect(argument_node8[:blocks][:value][:reachable]).to be_nil
        expect(children(argument_node8, :value).size).to eq(1)

        expect(integer_node2[:kind]).to eq(:integer)
        expect(integer_node2[:line]).to eql(11)
        expect(integer_node2[:fields].compact.size).to eq(1)
        expect(integer_node2[:fields].fetch(:value)).to eql(2)
        expect(populated_blocks(integer_node2)).to be_empty

        expect(two_method2[:kind]).to eq(:method_definition)
        expect(two_method2[:line]).to eql(11)
        expect(two_method2[:fields].compact.size).to eq(4)
        expect(two_method2[:fields].fetch(:name)).to eq(:two)
        expect(two_method2[:fields].fetch(:kind)).to eq(:def)
        expect(two_method2[:fields].fetch(:forwarding)).to be(false)
        expect(two_method2[:fields].fetch(:return_variable)).to eql(return_value13.fetch(:id))
        expect(populated_blocks(two_method2).keys).to contain_exactly(:block_parameter, :body)
        expect(two_method2[:blocks][:block_parameter][:reachable]).to be_nil
        expect(children(two_method2, :block_parameter).size).to eq(1)

        expect(parameter_node9[:kind]).to eq(:parameter)
        expect(parameter_node9[:line]).to be_nil
        expect(parameter_node9[:fields].compact.size).to eq(1)
        expect(parameter_node9[:fields].fetch(:variable)).to eql(return_value14.fetch(:id))
        expect(populated_blocks(parameter_node9)).to be_empty
        expect(children(two_method2, :body).size).to eq(1)

        expect(two_method2_scope[:kind]).to eq(:scope)
        expect(two_method2_scope[:line]).to eql(11)
        expect(two_method2_scope[:fields].compact).to be_empty
        expect(populated_blocks(two_method2_scope).keys).to contain_exactly(:variables, :body)
        expect(two_method2_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(two_method2_scope, :variables).size).to eq(3)

        expect(variable_definition_node8[:kind]).to eq(:variable_definition)
        expect(variable_definition_node8[:line]).to be_nil
        expect(variable_definition_node8[:fields].compact.size).to eq(2)
        expect(variable_definition_node8[:fields].fetch(:name)).to eq(:self)
        expect(variable_definition_node8[:fields].fetch(:type)).to eq(:Object)
        expect(populated_blocks(variable_definition_node8)).to be_empty

        expect(return_value13[:kind]).to eq(:variable_definition)
        expect(return_value13[:line]).to be_nil
        expect(return_value13[:fields].compact.size).to eq(1)
        expect(return_value13[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(return_value13)).to be_empty

        expect(return_value14[:kind]).to eq(:variable_definition)
        expect(return_value14[:line]).to be_nil
        expect(return_value14[:fields].compact.size).to eq(1)
        expect(return_value14[:fields].fetch(:type)).to eq(:"Proc[(Int32) -> Int32]")
        expect(populated_blocks(return_value14)).to be_empty
        expect(two_method2_scope[:blocks][:body][:reachable]).to be_nil
        expect(children(two_method2_scope, :body).size).to eq(1)

        expect(yield_node2[:kind]).to eq(:yield)
        expect(yield_node2[:line]).to eql(11)
        expect(yield_node2[:fields].compact.size).to eq(3)
        expect(yield_node2[:fields].fetch(:block_parameter)).to eql(return_value14.fetch(:id))
        expect(yield_node2[:fields].fetch(:callees)).to match([eql(block_node.fetch(:id))])
        expect(yield_node2[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(yield_node2).keys).to contain_exactly(:arguments)
        expect(yield_node2[:blocks][:arguments][:reachable]).to be_nil
        expect(children(yield_node2, :arguments).size).to eq(2)

        expect(argument_node9[:kind]).to eq(:argument)
        expect(argument_node9[:line]).to eql(11)
        expect(argument_node9[:fields].compact).to be_empty
        expect(populated_blocks(argument_node9).keys).to contain_exactly(:value)
        expect(argument_node9[:blocks][:value][:reachable]).to be_nil
        expect(children(argument_node9, :value).size).to eq(1)

        expect(integer_node3[:kind]).to eq(:integer)
        expect(integer_node3[:line]).to eql(11)
        expect(integer_node3[:fields].compact.size).to eq(1)
        expect(integer_node3[:fields].fetch(:value)).to eql(1)
        expect(populated_blocks(integer_node3)).to be_empty

        expect(argument_node10[:kind]).to eq(:argument)
        expect(argument_node10[:line]).to eql(11)
        expect(argument_node10[:fields].compact).to be_empty
        expect(populated_blocks(argument_node10).keys).to contain_exactly(:value)
        expect(argument_node10[:blocks][:value][:reachable]).to be_nil
        expect(children(argument_node10, :value).size).to eq(1)

        expect(integer_node4[:kind]).to eq(:integer)
        expect(integer_node4[:line]).to eql(11)
        expect(integer_node4[:fields].compact.size).to eq(1)
        expect(integer_node4[:fields].fetch(:value)).to eql(2)
        expect(populated_blocks(integer_node4)).to be_empty

        expect(write_k[:kind]).to eq(:write)
        expect(write_k[:line]).to eql(12)
        expect(write_k[:fields].compact).to be_empty
        expect(populated_blocks(write_k).keys).to contain_exactly(:target, :value)
        expect(write_k[:blocks][:target][:reachable]).to be_nil
        expect(children(write_k, :target).size).to eq(1)

        expect(local_variable_target_node[:kind]).to eq(:local_variable_target)
        expect(local_variable_target_node[:line]).to eql(12)
        expect(local_variable_target_node[:fields].compact.size).to eq(1)
        expect(local_variable_target_node[:fields].fetch(:variable)).to eql(k_definition.fetch(:id))
        expect(populated_blocks(local_variable_target_node)).to be_empty
        expect(children(write_k, :value).size).to eq(1)

        expect(lambda_node[:kind]).to eq(:lambda)
        expect(lambda_node[:line]).to eql(12)
        expect(lambda_node[:fields].compact.size).to eq(1)
        expect(lambda_node[:fields].fetch(:return_variable)).to eql(return_value15.fetch(:id))
        expect(populated_blocks(lambda_node).keys).to contain_exactly(:positional_parameters, :body)
        expect(lambda_node[:blocks][:positional_parameters][:reachable]).to be_nil
        expect(children(lambda_node, :positional_parameters).size).to eq(2)

        expect(parameter_node10[:kind]).to eq(:parameter)
        expect(parameter_node10[:line]).to eql(12)
        expect(parameter_node10[:fields].compact.size).to eq(1)
        expect(parameter_node10[:fields].fetch(:variable)).to eql(a_definition.fetch(:id))
        expect(populated_blocks(parameter_node10)).to be_empty

        expect(parameter_node11[:kind]).to eq(:parameter)
        expect(parameter_node11[:line]).to eql(12)
        expect(parameter_node11[:fields].compact.size).to eq(1)
        expect(parameter_node11[:fields].fetch(:variable)).to eql(b_definition.fetch(:id))
        expect(populated_blocks(parameter_node11).keys).to contain_exactly(:value)
        expect(parameter_node11[:blocks][:value][:reachable]).to be_nil
        expect(children(parameter_node11, :value).size).to eq(1)

        expect(integer_node5[:kind]).to eq(:integer)
        expect(integer_node5[:line]).to eql(12)
        expect(integer_node5[:fields].compact.size).to eq(1)
        expect(integer_node5[:fields].fetch(:value)).to eql(2)
        expect(populated_blocks(integer_node5)).to be_empty
        expect(children(lambda_node, :body).size).to eq(1)

        expect(lambda_scope[:kind]).to eq(:scope)
        expect(lambda_scope[:line]).to eql(12)
        expect(lambda_scope[:fields].compact).to be_empty
        expect(populated_blocks(lambda_scope).keys).to contain_exactly(:variables, :body)
        expect(lambda_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(lambda_scope, :variables).size).to eq(3)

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
        expect(b_definition[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(b_definition)).to be_empty

        expect(return_value15[:kind]).to eq(:variable_definition)
        expect(return_value15[:line]).to be_nil
        expect(return_value15[:fields].compact.size).to eq(1)
        expect(return_value15[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(return_value15)).to be_empty
        expect(children(lambda_scope, :body).size).to eq(1)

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

        expect(local_variable_read_node7[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node7[:line]).to eql(12)
        expect(local_variable_read_node7[:fields].compact.size).to eq(2)
        expect(local_variable_read_node7[:fields].fetch(:variable)).to eql(a_definition.fetch(:id))
        expect(local_variable_read_node7[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(local_variable_read_node7)).to be_empty
        expect(operator_call[:blocks][:arguments][:reachable]).to be_nil
        expect(children(operator_call, :arguments).size).to eq(1)

        expect(argument_node11[:kind]).to eq(:argument)
        expect(argument_node11[:line]).to eql(12)
        expect(argument_node11[:fields].compact.size).to eq(1)
        expect(argument_node11[:fields].fetch(:parameter)).to eql(other_definition.fetch(:id))
        expect(populated_blocks(argument_node11).keys).to contain_exactly(:value)
        expect(argument_node11[:blocks][:value][:reachable]).to be_nil
        expect(children(argument_node11, :value).size).to eq(1)

        expect(local_variable_read_node8[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node8[:line]).to eql(12)
        expect(local_variable_read_node8[:fields].compact.size).to eq(2)
        expect(local_variable_read_node8[:fields].fetch(:variable)).to eql(b_definition.fetch(:id))
        expect(local_variable_read_node8[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(local_variable_read_node8)).to be_empty

        expect(write_p1[:kind]).to eq(:write)
        expect(write_p1[:line]).to eql(13)
        expect(write_p1[:fields].compact).to be_empty
        expect(populated_blocks(write_p1).keys).to contain_exactly(:target, :value)
        expect(write_p1[:blocks][:target][:reachable]).to be_nil
        expect(children(write_p1, :target).size).to eq(1)

        expect(local_variable_target_node2[:kind]).to eq(:local_variable_target)
        expect(local_variable_target_node2[:line]).to eql(13)
        expect(local_variable_target_node2[:fields].compact.size).to eq(1)
        expect(local_variable_target_node2[:fields].fetch(:variable)).to eql(p1_definition.fetch(:id))
        expect(populated_blocks(local_variable_target_node2)).to be_empty
        expect(children(write_p1, :value).size).to eq(1)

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

        expect(local_variable_read_node9[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node9[:line]).to eql(13)
        expect(local_variable_read_node9[:fields].compact.size).to eq(2)
        expect(local_variable_read_node9[:fields].fetch(:variable)).to eql(k_definition.fetch(:id))
        expect(local_variable_read_node9[:fields].fetch(:type)).to eq(:"Proc[(Int32, Int32) -> Int32]")
        expect(populated_blocks(local_variable_read_node9)).to be_empty
        expect(call_call[:blocks][:arguments][:reachable]).to be_nil
        expect(children(call_call, :arguments).size).to eq(1)

        expect(argument_node12[:kind]).to eq(:argument)
        expect(argument_node12[:line]).to eql(13)
        expect(argument_node12[:fields].compact.size).to eq(1)
        expect(argument_node12[:fields].fetch(:parameter)).to eql(return_value3.fetch(:id))
        expect(populated_blocks(argument_node12).keys).to contain_exactly(:value)
        expect(argument_node12[:blocks][:value][:reachable]).to be_nil
        expect(children(argument_node12, :value).size).to eq(1)

        expect(integer_node6[:kind]).to eq(:integer)
        expect(integer_node6[:line]).to eql(13)
        expect(integer_node6[:fields].compact.size).to eq(1)
        expect(integer_node6[:fields].fetch(:value)).to eql(1)
        expect(populated_blocks(integer_node6)).to be_empty

        expect(write_p2[:kind]).to eq(:write)
        expect(write_p2[:line]).to eql(14)
        expect(write_p2[:fields].compact).to be_empty
        expect(populated_blocks(write_p2).keys).to contain_exactly(:target, :value)
        expect(write_p2[:blocks][:target][:reachable]).to be_nil
        expect(children(write_p2, :target).size).to eq(1)

        expect(local_variable_target_node3[:kind]).to eq(:local_variable_target)
        expect(local_variable_target_node3[:line]).to eql(14)
        expect(local_variable_target_node3[:fields].compact.size).to eq(1)
        expect(local_variable_target_node3[:fields].fetch(:variable)).to eql(p2_definition.fetch(:id))
        expect(populated_blocks(local_variable_target_node3)).to be_empty
        expect(children(write_p2, :value).size).to eq(1)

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

        expect(local_variable_read_node10[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node10[:line]).to eql(14)
        expect(local_variable_read_node10[:fields].compact.size).to eq(2)
        expect(local_variable_read_node10[:fields].fetch(:variable)).to eql(k_definition.fetch(:id))
        expect(local_variable_read_node10[:fields].fetch(:type)).to eq(:"Proc[(Int32, Int32) -> Int32]")
        expect(populated_blocks(local_variable_read_node10)).to be_empty
        expect(call_call2[:blocks][:arguments][:reachable]).to be_nil
        expect(children(call_call2, :arguments).size).to eq(2)

        expect(argument_node13[:kind]).to eq(:argument)
        expect(argument_node13[:line]).to eql(14)
        expect(argument_node13[:fields].compact.size).to eq(1)
        expect(argument_node13[:fields].fetch(:parameter)).to eql(return_value5.fetch(:id))
        expect(populated_blocks(argument_node13).keys).to contain_exactly(:value)
        expect(argument_node13[:blocks][:value][:reachable]).to be_nil
        expect(children(argument_node13, :value).size).to eq(1)

        expect(integer_node7[:kind]).to eq(:integer)
        expect(integer_node7[:line]).to eql(14)
        expect(integer_node7[:fields].compact.size).to eq(1)
        expect(integer_node7[:fields].fetch(:value)).to eql(1)
        expect(populated_blocks(integer_node7)).to be_empty

        expect(argument_node14[:kind]).to eq(:argument)
        expect(argument_node14[:line]).to eql(14)
        expect(argument_node14[:fields].compact.size).to eq(1)
        expect(argument_node14[:fields].fetch(:parameter)).to eql(return_value6.fetch(:id))
        expect(populated_blocks(argument_node14).keys).to contain_exactly(:value)
        expect(argument_node14[:blocks][:value][:reachable]).to be_nil
        expect(children(argument_node14, :value).size).to eq(1)

        expect(integer_node8[:kind]).to eq(:integer)
        expect(integer_node8[:line]).to eql(14)
        expect(integer_node8[:fields].compact.size).to eq(1)
        expect(integer_node8[:fields].fetch(:value)).to eql(3)
        expect(populated_blocks(integer_node8)).to be_empty

        expect(write_p3[:kind]).to eq(:write)
        expect(write_p3[:line]).to eql(15)
        expect(write_p3[:fields].compact).to be_empty
        expect(populated_blocks(write_p3).keys).to contain_exactly(:target, :value)
        expect(write_p3[:blocks][:target][:reachable]).to be_nil
        expect(children(write_p3, :target).size).to eq(1)

        expect(local_variable_target_node4[:kind]).to eq(:local_variable_target)
        expect(local_variable_target_node4[:line]).to eql(15)
        expect(local_variable_target_node4[:fields].compact.size).to eq(1)
        expect(local_variable_target_node4[:fields].fetch(:variable)).to eql(p3_definition.fetch(:id))
        expect(populated_blocks(local_variable_target_node4)).to be_empty
        expect(children(write_p3, :value).size).to eq(1)

        expect(call_call3[:kind]).to eq(:call)
        expect(call_call3[:line]).to eql(15)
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

        expect(local_variable_read_node11[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node11[:line]).to eql(15)
        expect(local_variable_read_node11[:fields].compact.size).to eq(2)
        expect(local_variable_read_node11[:fields].fetch(:variable)).to eql(k_definition.fetch(:id))
        expect(local_variable_read_node11[:fields].fetch(:type)).to eq(:"Proc[(Int32, Int32) -> Int32]")
        expect(populated_blocks(local_variable_read_node11)).to be_empty
        expect(children(call_call3, :arguments).size).to eq(3)

        expect(argument_node15[:kind]).to eq(:argument)
        expect(argument_node15[:line]).to eql(15)
        expect(argument_node15[:fields].compact.size).to eq(1)
        expect(argument_node15[:fields].fetch(:parameter)).to eql(return_value8.fetch(:id))
        expect(populated_blocks(argument_node15).keys).to contain_exactly(:value)
        expect(argument_node15[:blocks][:value][:reachable]).to be_nil
        expect(children(argument_node15, :value).size).to eq(1)

        expect(float_node[:kind]).to eq(:float)
        expect(float_node[:line]).to eql(15)
        expect(float_node[:fields].compact.size).to eq(1)
        expect(float_node[:fields].fetch(:value)).to eq("1.5")
        expect(populated_blocks(float_node)).to be_empty

        expect(argument_node16[:kind]).to eq(:argument)
        expect(argument_node16[:line]).to eql(15)
        expect(argument_node16[:fields].compact.size).to eq(1)
        expect(argument_node16[:fields].fetch(:parameter)).to eql(return_value9.fetch(:id))
        expect(populated_blocks(argument_node16).keys).to contain_exactly(:value)
        expect(argument_node16[:blocks][:value][:reachable]).to be_nil
        expect(children(argument_node16, :value).size).to eq(1)

        expect(integer_node9[:kind]).to eq(:integer)
        expect(integer_node9[:line]).to eql(15)
        expect(integer_node9[:fields].compact.size).to eq(1)
        expect(integer_node9[:fields].fetch(:value)).to eql(2)
        expect(populated_blocks(integer_node9)).to be_empty

        expect(argument_node17[:kind]).to eq(:argument)
        expect(argument_node17[:line]).to eql(15)
        expect(argument_node17[:fields].compact.size).to eq(1)
        expect(argument_node17[:fields].fetch(:parameter)).to eql(return_value10.fetch(:id))
        expect(populated_blocks(argument_node17).keys).to contain_exactly(:value)
        expect(argument_node17[:blocks][:value][:reachable]).to be_nil
        expect(children(argument_node17, :value).size).to eq(1)

        expect(integer_node10[:kind]).to eq(:integer)
        expect(integer_node10[:line]).to eql(15)
        expect(integer_node10[:fields].compact.size).to eq(1)
        expect(integer_node10[:fields].fetch(:value)).to eql(3)
        expect(populated_blocks(integer_node10)).to be_empty

        expect(write_q[:kind]).to eq(:write)
        expect(write_q[:line]).to eql(16)
        expect(write_q[:fields].compact).to be_empty
        expect(populated_blocks(write_q).keys).to contain_exactly(:target, :value)
        expect(write_q[:blocks][:target][:reachable]).to be_nil
        expect(children(write_q, :target).size).to eq(1)

        expect(local_variable_target_node5[:kind]).to eq(:local_variable_target)
        expect(local_variable_target_node5[:line]).to eql(16)
        expect(local_variable_target_node5[:fields].compact.size).to eq(1)
        expect(local_variable_target_node5[:fields].fetch(:variable)).to eql(q_definition.fetch(:id))
        expect(populated_blocks(local_variable_target_node5)).to be_empty
        expect(children(write_q, :value).size).to eq(1)

        expect(two_call[:kind]).to eq(:call)
        expect(two_call[:line]).to eql(16)
        expect(two_call[:fields].compact.size).to eq(6)
        expect(two_call[:fields].fetch(:name)).to eq(:two)
        expect(two_call[:fields].fetch(:safe_navigation)).to be(false)
        expect(two_call[:fields].fetch(:forwarding)).to be(false)
        expect(two_call[:fields].fetch(:attribute_write)).to be(false)
        expect(two_call[:fields].fetch(:callee)).to eql(two_method.fetch(:id))
        expect(two_call[:fields].fetch(:type)).to eq(:never)
        expect(populated_blocks(two_call).keys).to contain_exactly(:block)
        expect(children(two_call, :block).size).to eq(1)

        expect(block_argument_node[:kind]).to eq(:block_argument)
        expect(block_argument_node[:line]).to eql(16)
        expect(block_argument_node[:fields].compact).to be_empty
        expect(populated_blocks(block_argument_node).keys).to contain_exactly(:expression)
        expect(block_argument_node[:blocks][:expression][:reachable]).to be_nil
        expect(children(block_argument_node, :expression).size).to eq(1)

        expect(lambda_node2[:kind]).to eq(:lambda)
        expect(lambda_node2[:line]).to eql(16)
        expect(lambda_node2[:fields].compact.size).to eq(1)
        expect(lambda_node2[:fields].fetch(:return_variable)).to eql(return_value16.fetch(:id))
        expect(populated_blocks(lambda_node2).keys).to contain_exactly(:positional_parameters, :body)
        expect(lambda_node2[:blocks][:positional_parameters][:reachable]).to be_nil
        expect(children(lambda_node2, :positional_parameters).size).to eq(1)

        expect(parameter_node12[:kind]).to eq(:parameter)
        expect(parameter_node12[:line]).to eql(16)
        expect(parameter_node12[:fields].compact.size).to eq(1)
        expect(parameter_node12[:fields].fetch(:variable)).to eql(a_definition2.fetch(:id))
        expect(populated_blocks(parameter_node12)).to be_empty
        expect(lambda_node2[:blocks][:body][:reachable]).to be_nil
        expect(children(lambda_node2, :body).size).to eq(1)

        expect(lambda_node2_scope[:kind]).to eq(:scope)
        expect(lambda_node2_scope[:line]).to eql(16)
        expect(lambda_node2_scope[:fields].compact).to be_empty
        expect(populated_blocks(lambda_node2_scope).keys).to contain_exactly(:variables, :body)
        expect(lambda_node2_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(lambda_node2_scope, :variables).size).to eq(2)

        expect(a_definition2[:kind]).to eq(:variable_definition)
        expect(a_definition2[:line]).to be_nil
        expect(a_definition2[:fields].compact.size).to eq(1)
        expect(a_definition2[:fields].fetch(:name)).to eq(:a)
        expect(populated_blocks(a_definition2)).to be_empty

        expect(return_value16[:kind]).to eq(:variable_definition)
        expect(return_value16[:line]).to be_nil
        expect(return_value16[:fields].compact).to be_empty
        expect(populated_blocks(return_value16)).to be_empty
        expect(lambda_node2_scope[:blocks][:body][:reachable]).to be_nil
        expect(children(lambda_node2_scope, :body).size).to eq(1)

        expect(local_variable_read_node12[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node12[:line]).to eql(16)
        expect(local_variable_read_node12[:fields].compact.size).to eq(1)
        expect(local_variable_read_node12[:fields].fetch(:variable)).to eql(a_definition2.fetch(:id))
        expect(populated_blocks(local_variable_read_node12)).to be_empty

        expect(write_r[:kind]).to eq(:write)
        expect(write_r[:line]).to eql(17)
        expect(write_r[:fields].compact).to be_empty
        expect(populated_blocks(write_r).keys).to contain_exactly(:target, :value)
        expect(write_r[:blocks][:target][:reachable]).to be_nil
        expect(children(write_r, :target).size).to eq(1)

        expect(local_variable_target_node6[:kind]).to eq(:local_variable_target)
        expect(local_variable_target_node6[:line]).to eql(17)
        expect(local_variable_target_node6[:fields].compact.size).to eq(1)
        expect(local_variable_target_node6[:fields].fetch(:variable)).to eql(r_definition.fetch(:id))
        expect(populated_blocks(local_variable_target_node6)).to be_empty
        expect(children(write_r, :value).size).to eq(1)

        expect(two_call2[:kind]).to eq(:call)
        expect(two_call2[:line]).to eql(17)
        expect(two_call2[:fields].compact.size).to eq(6)
        expect(two_call2[:fields].fetch(:name)).to eq(:two)
        expect(two_call2[:fields].fetch(:safe_navigation)).to be(false)
        expect(two_call2[:fields].fetch(:forwarding)).to be(false)
        expect(two_call2[:fields].fetch(:attribute_write)).to be(false)
        expect(two_call2[:fields].fetch(:callee)).to eql(two_method2.fetch(:id))
        expect(two_call2[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(two_call2).keys).to contain_exactly(:block)
        expect(children(two_call2, :block).size).to eq(1)

        expect(block_node[:kind]).to eq(:block)
        expect(block_node[:line]).to eql(17)
        expect(block_node[:fields].compact.size).to eq(2)
        expect(block_node[:fields].fetch(:trailing_comma)).to be(false)
        expect(block_node[:fields].fetch(:return_variable)).to eql(return_value17.fetch(:id))
        expect(populated_blocks(block_node).keys).to contain_exactly(:positional_parameters, :body)
        expect(block_node[:blocks][:positional_parameters][:reachable]).to be_nil
        expect(children(block_node, :positional_parameters).size).to eq(1)

        expect(parameter_node13[:kind]).to eq(:parameter)
        expect(parameter_node13[:line]).to eql(17)
        expect(parameter_node13[:fields].compact.size).to eq(1)
        expect(parameter_node13[:fields].fetch(:variable)).to eql(a_definition3.fetch(:id))
        expect(populated_blocks(parameter_node13)).to be_empty
        expect(block_node[:blocks][:body][:reachable]).to be_nil
        expect(children(block_node, :body).size).to eq(1)

        expect(block_scope[:kind]).to eq(:scope)
        expect(block_scope[:line]).to eql(17)
        expect(block_scope[:fields].compact).to be_empty
        expect(populated_blocks(block_scope).keys).to contain_exactly(:variables, :body)
        expect(block_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(block_scope, :variables).size).to eq(2)

        expect(a_definition3[:kind]).to eq(:variable_definition)
        expect(a_definition3[:line]).to be_nil
        expect(a_definition3[:fields].compact.size).to eq(2)
        expect(a_definition3[:fields].fetch(:name)).to eq(:a)
        expect(a_definition3[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(a_definition3)).to be_empty

        expect(return_value17[:kind]).to eq(:variable_definition)
        expect(return_value17[:line]).to be_nil
        expect(return_value17[:fields].compact.size).to eq(1)
        expect(return_value17[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(return_value17)).to be_empty
        expect(block_scope[:blocks][:body][:reachable]).to be_nil
        expect(children(block_scope, :body).size).to eq(1)

        expect(local_variable_read_node13[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node13[:line]).to eql(17)
        expect(local_variable_read_node13[:fields].compact.size).to eq(2)
        expect(local_variable_read_node13[:fields].fetch(:variable)).to eql(a_definition3.fetch(:id))
        expect(local_variable_read_node13[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(local_variable_read_node13)).to be_empty
      end
    end

    context "with returns, breaks and nexts that end lambdas" do
      let(:source) { <<~RUBY }
        #{prelude}class Object
          Primitive.builtin_def :lambda, returns: Proc, parameters: {}
        end
        class Proc
          def call(...) = Primitive.proc_call(...)
        end
        def once = yield
        def r1 = (l = lambda { return 1.5 }; l.call; 7)
        s = r1
        t = -> { break 2 }.call
        u = lambda { next 3 }.call
        w = -> { return 2.5 }.call
        v = lambda { once { return nil }; 1 }
      RUBY

      let(:object_class) { statements.fetch(2) }
      let(:object_class_scope) { children(object_class, :body).fetch(0) }
      let(:lambda_method) { children(object_class_scope, :body).fetch(0) }
      let(:lambda_method_scope) { children(lambda_method, :body).fetch(0) }
      let(:return_value) { children(lambda_method_scope, :variables).fetch(1) }
      let(:proc_class) { statements.fetch(3) }
      let(:proc_class_scope) { children(proc_class, :body).fetch(0) }
      let(:call_method) { children(proc_class_scope, :body).fetch(0) }
      let(:call_method_scope) { children(call_method, :body).fetch(0) }
      let(:return_value2) { children(call_method_scope, :variables).fetch(1) }
      let(:r1_method) { statements.fetch(5) }
      let(:r1_method_scope) { children(r1_method, :body).fetch(0) }
      let(:write_l) { children(r1_method_scope, :body).fetch(0) }
      let(:lambda_call) { children(write_l, :value).fetch(0) }
      let(:block_node) { children(lambda_call, :block).fetch(0) }
      let(:call_method2) { children(proc_class_scope, :body).fetch(1) }
      let(:call_method2_scope) { children(call_method2, :body).fetch(0) }
      let(:return_value3) { children(call_method2_scope, :variables).fetch(1) }
      let(:write_t) { statements.fetch(7) }
      let(:call_call) { children(write_t, :value).fetch(0) }
      let(:lambda_node) { children(call_call, :receiver).fetch(0) }
      let(:call_method3) { children(proc_class_scope, :body).fetch(2) }
      let(:call_method3_scope) { children(call_method3, :body).fetch(0) }
      let(:return_value4) { children(call_method3_scope, :variables).fetch(1) }
      let(:write_u) { statements.fetch(8) }
      let(:call_call2) { children(write_u, :value).fetch(0) }
      let(:lambda_call2) { children(call_call2, :receiver).fetch(0) }
      let(:block_node2) { children(lambda_call2, :block).fetch(0) }
      let(:call_method4) { children(proc_class_scope, :body).fetch(3) }
      let(:call_method4_scope) { children(call_method4, :body).fetch(0) }
      let(:return_value5) { children(call_method4_scope, :variables).fetch(1) }
      let(:write_w) { statements.fetch(9) }
      let(:call_call3) { children(write_w, :value).fetch(0) }
      let(:lambda_node2) { children(call_call3, :receiver).fetch(0) }
      let(:once_method) { statements.fetch(4) }
      let(:once_method_scope) { children(once_method, :body).fetch(0) }
      let(:return_value6) { children(once_method_scope, :variables).fetch(1) }
      let(:return_value7) { children(once_method_scope, :variables).fetch(2) }
      let(:write_v) { statements.fetch(10) }
      let(:lambda_call3) { children(write_v, :value).fetch(0) }
      let(:block_node3) { children(lambda_call3, :block).fetch(0) }
      let(:block_node3_scope) { children(block_node3, :body).fetch(0) }
      let(:once_call) { children(block_node3_scope, :body).fetch(0) }
      let(:block_node4) { children(once_call, :block).fetch(0) }
      let(:return_value8) { children(r1_method_scope, :variables).fetch(2) }
      let(:l_definition) { children(r1_method_scope, :variables).fetch(1) }
      let(:block_scope) { children(block_node, :body).fetch(0) }
      let(:return_value9) { children(block_scope, :variables).fetch(0) }
      let(:s_definition) { variable_definitions.fetch(1) }
      let(:t_definition) { variable_definitions.fetch(2) }
      let(:lambda_scope) { children(lambda_node, :body).fetch(0) }
      let(:return_value10) { children(lambda_scope, :variables).fetch(0) }
      let(:u_definition) { variable_definitions.fetch(3) }
      let(:block_node2_scope) { children(block_node2, :body).fetch(0) }
      let(:return_value11) { children(block_node2_scope, :variables).fetch(0) }
      let(:w_definition) { variable_definitions.fetch(4) }
      let(:lambda_node2_scope) { children(lambda_node2, :body).fetch(0) }
      let(:return_value12) { children(lambda_node2_scope, :variables).fetch(0) }
      let(:v_definition) { variable_definitions.fetch(5) }
      let(:return_value13) { children(block_node3_scope, :variables).fetch(0) }
      let(:block_node4_scope) { children(block_node4, :body).fetch(0) }
      let(:return_value14) { children(block_node4_scope, :variables).fetch(0) }
      let(:call_call4) { children(r1_method_scope, :body).fetch(1) }
      let(:integer_node) { children(r1_method_scope, :body).fetch(2) }
      let(:write_s) { statements.fetch(6) }
      let(:integer_node2) { children(block_node3_scope, :body).fetch(1) }
      let(:constant_read_node) { children(object_class, :constant_path).fetch(0) }
      let(:variable_definition_node) { children(object_class_scope, :variables).fetch(0) }
      let(:variable_definition_node2) { children(lambda_method_scope, :variables).fetch(0) }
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
      let(:variable_definition_node6) { children(call_method3_scope, :variables).fetch(0) }
      let(:proc_call_node3) { children(call_method3_scope, :body).fetch(0) }
      let(:call_method3_block_parameter) { children(call_method3, :block_parameter).fetch(0) }
      let(:call_method3_block_definition) { children(call_method3_scope, :variables).fetch(2) }
      let(:call_method3_block_argument) { children(proc_call_node3, :block).fetch(0) }
      let(:call_method3_block_read) { children(call_method3_block_argument, :expression).fetch(0) }
      let(:variable_definition_node7) { children(call_method4_scope, :variables).fetch(0) }
      let(:proc_call_node4) { children(call_method4_scope, :body).fetch(0) }
      let(:call_method4_block_parameter) { children(call_method4, :block_parameter).fetch(0) }
      let(:call_method4_block_definition) { children(call_method4_scope, :variables).fetch(2) }
      let(:call_method4_block_argument) { children(proc_call_node4, :block).fetch(0) }
      let(:call_method4_block_read) { children(call_method4_block_argument, :expression).fetch(0) }
      let(:parameter_node) { children(once_method, :block_parameter).fetch(0) }
      let(:variable_definition_node8) { children(once_method_scope, :variables).fetch(0) }
      let(:yield_node) { children(once_method_scope, :body).fetch(0) }
      let(:variable_definition_node9) { children(r1_method_scope, :variables).fetch(0) }
      let(:local_variable_target_node) { children(write_l, :target).fetch(0) }
      let(:return_node) { children(block_scope, :body).fetch(0) }
      let(:float_node) { children(return_node, :value).fetch(0) }
      let(:local_variable_read_node) { children(call_call4, :receiver).fetch(0) }
      let(:local_variable_target_node2) { children(write_s, :target).fetch(0) }
      let(:call_node) { children(write_s, :value).fetch(0) }
      let(:local_variable_target_node3) { children(write_t, :target).fetch(0) }
      let(:break_node) { children(lambda_scope, :body).fetch(0) }
      let(:integer_node3) { children(break_node, :value).fetch(0) }
      let(:local_variable_target_node4) { children(write_u, :target).fetch(0) }
      let(:next_node) { children(block_node2_scope, :body).fetch(0) }
      let(:integer_node4) { children(next_node, :value).fetch(0) }
      let(:local_variable_target_node5) { children(write_w, :target).fetch(0) }
      let(:return_node2) { children(lambda_node2_scope, :body).fetch(0) }
      let(:float_node2) { children(return_node2, :value).fetch(0) }
      let(:local_variable_target_node6) { children(write_v, :target).fetch(0) }
      let(:return_node3) { children(block_node4_scope, :body).fetch(0) }
      let(:nil_node) { children(return_node3, :value).fetch(0) }

      it do # rubocop:disable Metrics/BlockLength
        expect(variable_definitions.size).to eq(6)

        expect(self_definition[:kind]).to eq(:variable_definition)
        expect(self_definition[:line]).to be_nil
        expect(self_definition[:fields].compact.size).to eq(2)
        expect(self_definition[:fields].fetch(:name)).to eq(:self)
        expect(self_definition[:fields].fetch(:type)).to eq(:Object)
        expect(populated_blocks(self_definition)).to be_empty

        expect(s_definition[:kind]).to eq(:variable_definition)
        expect(s_definition[:line]).to be_nil
        expect(s_definition[:fields].compact.size).to eq(2)
        expect(s_definition[:fields].fetch(:name)).to eq(:s)
        expect(s_definition[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(s_definition)).to be_empty

        expect(t_definition[:kind]).to eq(:variable_definition)
        expect(t_definition[:line]).to be_nil
        expect(t_definition[:fields].compact.size).to eq(2)
        expect(t_definition[:fields].fetch(:name)).to eq(:t)
        expect(t_definition[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(t_definition)).to be_empty

        expect(u_definition[:kind]).to eq(:variable_definition)
        expect(u_definition[:line]).to be_nil
        expect(u_definition[:fields].compact.size).to eq(2)
        expect(u_definition[:fields].fetch(:name)).to eq(:u)
        expect(u_definition[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(u_definition)).to be_empty

        expect(w_definition[:kind]).to eq(:variable_definition)
        expect(w_definition[:line]).to be_nil
        expect(w_definition[:fields].compact.size).to eq(2)
        expect(w_definition[:fields].fetch(:name)).to eq(:w)
        expect(w_definition[:fields].fetch(:type)).to eq(:Float)
        expect(populated_blocks(w_definition)).to be_empty

        expect(v_definition[:kind]).to eq(:variable_definition)
        expect(v_definition[:line]).to be_nil
        expect(v_definition[:fields].compact.size).to eq(2)
        expect(v_definition[:fields].fetch(:name)).to eq(:v)
        expect(v_definition[:fields].fetch(:type)).to eq(:"Proc[() -> Int32?]")
        expect(populated_blocks(v_definition)).to be_empty
        expect(statements.drop(2).size).to eq(9)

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

        expect(lambda_method[:kind]).to eq(:method_definition)
        expect(lambda_method[:line]).to eql(6)
        expect(lambda_method[:fields].compact.size).to eq(4)
        expect(lambda_method[:fields].fetch(:name)).to eq(:lambda)
        expect(lambda_method[:fields].fetch(:kind)).to eq(:builtin_def)
        expect(lambda_method[:fields].fetch(:forwarding)).to be(false)
        expect(lambda_method[:fields].fetch(:return_variable)).to eql(return_value.fetch(:id))
        expect(populated_blocks(lambda_method).keys).to contain_exactly(:body)
        expect(lambda_method[:blocks][:body][:reachable]).to be_nil
        expect(children(lambda_method, :body).size).to eq(1)

        expect(lambda_method_scope[:kind]).to eq(:scope)
        expect(lambda_method_scope[:line]).to eql(6)
        expect(lambda_method_scope[:fields].compact).to be_empty
        expect(populated_blocks(lambda_method_scope).keys).to contain_exactly(:variables)
        expect(lambda_method_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(lambda_method_scope, :variables).size).to eq(2)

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
        expect(children(proc_class_scope, :body).size).to eq(4)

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
        expect(variable_definition_node4[:fields].fetch(:type)).to eq(:"Proc[() -> Float]")
        expect(populated_blocks(variable_definition_node4)).to be_empty

        expect(return_value2[:kind]).to eq(:variable_definition)
        expect(return_value2[:line]).to be_nil
        expect(return_value2[:fields].compact.size).to eq(1)
        expect(return_value2[:fields].fetch(:type)).to eq(:Float)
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
        expect(proc_call_node[:fields].fetch(:type)).to eq(:Float)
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
        expect(variable_definition_node5[:fields].fetch(:type)).to eq(:"Proc[() -> Int32]")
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
        expect(proc_call_node2[:fields].fetch(:callees)).to match([eql(lambda_node.fetch(:id))])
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

        expect(call_method3[:kind]).to eq(:method_definition)
        expect(call_method3[:line]).to eql(9)
        expect(call_method3[:fields].compact.size).to eq(4)
        expect(call_method3[:fields].fetch(:name)).to eq(:call)
        expect(call_method3[:fields].fetch(:kind)).to eq(:def)
        expect(call_method3[:fields].fetch(:forwarding)).to be(true)
        expect(call_method3[:fields].fetch(:return_variable)).to eql(return_value4.fetch(:id))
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
        expect(call_method3_scope[:line]).to eql(9)
        expect(call_method3_scope[:fields].compact).to be_empty
        expect(populated_blocks(call_method3_scope).keys).to contain_exactly(:variables, :body)
        expect(call_method3_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(call_method3_scope, :variables).size).to eq(3)

        expect(variable_definition_node6[:kind]).to eq(:variable_definition)
        expect(variable_definition_node6[:line]).to be_nil
        expect(variable_definition_node6[:fields].compact.size).to eq(2)
        expect(variable_definition_node6[:fields].fetch(:name)).to eq(:self)
        expect(variable_definition_node6[:fields].fetch(:type)).to eq(:"Proc[() -> Int32]")
        expect(populated_blocks(variable_definition_node6)).to be_empty

        expect(return_value4[:kind]).to eq(:variable_definition)
        expect(return_value4[:line]).to be_nil
        expect(return_value4[:fields].compact.size).to eq(1)
        expect(return_value4[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(return_value4)).to be_empty

        expect(call_method3_block_definition[:kind]).to eq(:variable_definition)
        expect(call_method3_block_definition[:line]).to be_nil
        expect(call_method3_block_definition[:fields].compact.size).to eq(1)
        expect(call_method3_block_definition[:fields].fetch(:type)).to eq(:nil)
        expect(populated_blocks(call_method3_block_definition)).to be_empty
        expect(call_method3_scope[:blocks][:body][:reachable]).to be_nil
        expect(children(call_method3_scope, :body).size).to eq(1)

        expect(proc_call_node3[:kind]).to eq(:proc_call)
        expect(proc_call_node3[:line]).to eql(9)
        expect(proc_call_node3[:fields].compact.size).to eq(3)
        expect(proc_call_node3[:fields].fetch(:forwarding)).to be(true)
        expect(proc_call_node3[:fields].fetch(:callees)).to match([eql(block_node2.fetch(:id))])
        expect(proc_call_node3[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(proc_call_node3).keys).to contain_exactly(:block)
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

        expect(call_method4[:kind]).to eq(:method_definition)
        expect(call_method4[:line]).to eql(9)
        expect(call_method4[:fields].compact.size).to eq(4)
        expect(call_method4[:fields].fetch(:name)).to eq(:call)
        expect(call_method4[:fields].fetch(:kind)).to eq(:def)
        expect(call_method4[:fields].fetch(:forwarding)).to be(true)
        expect(call_method4[:fields].fetch(:return_variable)).to eql(return_value5.fetch(:id))
        expect(populated_blocks(call_method4).keys).to contain_exactly(:block_parameter, :body)
        expect(call_method4[:blocks][:block_parameter][:reachable]).to be_nil
        expect(children(call_method4, :block_parameter).size).to eq(1)

        expect(call_method4_block_parameter[:kind]).to eq(:parameter)
        expect(call_method4_block_parameter[:line]).to be_nil
        expect(call_method4_block_parameter[:fields].compact.size).to eq(1)
        expect(call_method4_block_parameter[:fields].fetch(:variable)).to eql(call_method4_block_definition.fetch(:id))
        expect(populated_blocks(call_method4_block_parameter)).to be_empty
        expect(call_method4[:blocks][:body][:reachable]).to be_nil
        expect(children(call_method4, :body).size).to eq(1)

        expect(call_method4_scope[:kind]).to eq(:scope)
        expect(call_method4_scope[:line]).to eql(9)
        expect(call_method4_scope[:fields].compact).to be_empty
        expect(populated_blocks(call_method4_scope).keys).to contain_exactly(:variables, :body)
        expect(call_method4_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(call_method4_scope, :variables).size).to eq(3)

        expect(variable_definition_node7[:kind]).to eq(:variable_definition)
        expect(variable_definition_node7[:line]).to be_nil
        expect(variable_definition_node7[:fields].compact.size).to eq(2)
        expect(variable_definition_node7[:fields].fetch(:name)).to eq(:self)
        expect(variable_definition_node7[:fields].fetch(:type)).to eq(:"Proc[() -> Float]")
        expect(populated_blocks(variable_definition_node7)).to be_empty

        expect(return_value5[:kind]).to eq(:variable_definition)
        expect(return_value5[:line]).to be_nil
        expect(return_value5[:fields].compact.size).to eq(1)
        expect(return_value5[:fields].fetch(:type)).to eq(:Float)
        expect(populated_blocks(return_value5)).to be_empty

        expect(call_method4_block_definition[:kind]).to eq(:variable_definition)
        expect(call_method4_block_definition[:line]).to be_nil
        expect(call_method4_block_definition[:fields].compact.size).to eq(1)
        expect(call_method4_block_definition[:fields].fetch(:type)).to eq(:nil)
        expect(populated_blocks(call_method4_block_definition)).to be_empty
        expect(call_method4_scope[:blocks][:body][:reachable]).to be_nil
        expect(children(call_method4_scope, :body).size).to eq(1)

        expect(proc_call_node4[:kind]).to eq(:proc_call)
        expect(proc_call_node4[:line]).to eql(9)
        expect(proc_call_node4[:fields].compact.size).to eq(3)
        expect(proc_call_node4[:fields].fetch(:forwarding)).to be(true)
        expect(proc_call_node4[:fields].fetch(:callees)).to match([eql(lambda_node2.fetch(:id))])
        expect(proc_call_node4[:fields].fetch(:type)).to eq(:Float)
        expect(populated_blocks(proc_call_node4).keys).to contain_exactly(:block)
        expect(proc_call_node4[:blocks][:block][:reachable]).to be_nil
        expect(children(proc_call_node4, :block).size).to eq(1)

        expect(call_method4_block_argument[:kind]).to eq(:block_argument)
        expect(call_method4_block_argument[:line]).to eql(9)
        expect(call_method4_block_argument[:fields].compact).to be_empty
        expect(populated_blocks(call_method4_block_argument).keys).to contain_exactly(:expression)
        expect(call_method4_block_argument[:blocks][:expression][:reachable]).to be_nil
        expect(children(call_method4_block_argument, :expression).size).to eq(1)

        expect(call_method4_block_read[:kind]).to eq(:local_variable_read)
        expect(call_method4_block_read[:line]).to eql(9)
        expect(call_method4_block_read[:fields].compact.size).to eq(2)
        expect(call_method4_block_read[:fields].fetch(:type)).to eq(:nil)
        expect(call_method4_block_read[:fields].fetch(:variable)).to eql(call_method4_block_definition.fetch(:id))
        expect(populated_blocks(call_method4_block_read)).to be_empty

        expect(once_method[:kind]).to eq(:method_definition)
        expect(once_method[:line]).to eql(11)
        expect(once_method[:fields].compact.size).to eq(4)
        expect(once_method[:fields].fetch(:name)).to eq(:once)
        expect(once_method[:fields].fetch(:kind)).to eq(:def)
        expect(once_method[:fields].fetch(:forwarding)).to be(false)
        expect(once_method[:fields].fetch(:return_variable)).to eql(return_value6.fetch(:id))
        expect(populated_blocks(once_method).keys).to contain_exactly(:block_parameter, :body)
        expect(once_method[:blocks][:block_parameter][:reachable]).to be_nil
        expect(children(once_method, :block_parameter).size).to eq(1)

        expect(parameter_node[:kind]).to eq(:parameter)
        expect(parameter_node[:line]).to be_nil
        expect(parameter_node[:fields].compact.size).to eq(1)
        expect(parameter_node[:fields].fetch(:variable)).to eql(return_value7.fetch(:id))
        expect(populated_blocks(parameter_node)).to be_empty
        expect(once_method[:blocks][:body][:reachable]).to be_nil
        expect(children(once_method, :body).size).to eq(1)

        expect(once_method_scope[:kind]).to eq(:scope)
        expect(once_method_scope[:line]).to eql(11)
        expect(once_method_scope[:fields].compact).to be_empty
        expect(populated_blocks(once_method_scope).keys).to contain_exactly(:variables, :body)
        expect(once_method_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(once_method_scope, :variables).size).to eq(3)

        expect(variable_definition_node8[:kind]).to eq(:variable_definition)
        expect(variable_definition_node8[:line]).to be_nil
        expect(variable_definition_node8[:fields].compact.size).to eq(2)
        expect(variable_definition_node8[:fields].fetch(:name)).to eq(:self)
        expect(variable_definition_node8[:fields].fetch(:type)).to eq(:Object)
        expect(populated_blocks(variable_definition_node8)).to be_empty

        expect(return_value6[:kind]).to eq(:variable_definition)
        expect(return_value6[:line]).to be_nil
        expect(return_value6[:fields].compact.size).to eq(1)
        expect(return_value6[:fields].fetch(:type)).to eq(:never)
        expect(populated_blocks(return_value6)).to be_empty

        expect(return_value7[:kind]).to eq(:variable_definition)
        expect(return_value7[:line]).to be_nil
        expect(return_value7[:fields].compact.size).to eq(1)
        expect(return_value7[:fields].fetch(:type)).to eq(:"Proc[() -> never]")
        expect(populated_blocks(return_value7)).to be_empty
        expect(once_method_scope[:blocks][:body][:reachable]).to be_nil
        expect(children(once_method_scope, :body).size).to eq(1)

        expect(yield_node[:kind]).to eq(:yield)
        expect(yield_node[:line]).to eql(11)
        expect(yield_node[:fields].compact.size).to eq(3)
        expect(yield_node[:fields].fetch(:block_parameter)).to eql(return_value7.fetch(:id))
        expect(yield_node[:fields].fetch(:callees)).to match([eql(block_node4.fetch(:id))])
        expect(yield_node[:fields].fetch(:type)).to eq(:never)
        expect(populated_blocks(yield_node)).to be_empty

        expect(r1_method[:kind]).to eq(:method_definition)
        expect(r1_method[:line]).to eql(12)
        expect(r1_method[:fields].compact.size).to eq(4)
        expect(r1_method[:fields].fetch(:name)).to eq(:r1)
        expect(r1_method[:fields].fetch(:kind)).to eq(:def)
        expect(r1_method[:fields].fetch(:forwarding)).to be(false)
        expect(r1_method[:fields].fetch(:return_variable)).to eql(return_value8.fetch(:id))
        expect(populated_blocks(r1_method).keys).to contain_exactly(:body)
        expect(children(r1_method, :body).size).to eq(1)

        expect(r1_method_scope[:kind]).to eq(:scope)
        expect(r1_method_scope[:line]).to eql(12)
        expect(r1_method_scope[:fields].compact).to be_empty
        expect(populated_blocks(r1_method_scope).keys).to contain_exactly(:variables, :body)
        expect(r1_method_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(r1_method_scope, :variables).size).to eq(3)

        expect(variable_definition_node9[:kind]).to eq(:variable_definition)
        expect(variable_definition_node9[:line]).to be_nil
        expect(variable_definition_node9[:fields].compact.size).to eq(2)
        expect(variable_definition_node9[:fields].fetch(:name)).to eq(:self)
        expect(variable_definition_node9[:fields].fetch(:type)).to eq(:Object)
        expect(populated_blocks(variable_definition_node9)).to be_empty

        expect(l_definition[:kind]).to eq(:variable_definition)
        expect(l_definition[:line]).to be_nil
        expect(l_definition[:fields].compact.size).to eq(2)
        expect(l_definition[:fields].fetch(:name)).to eq(:l)
        expect(l_definition[:fields].fetch(:type)).to eq(:"Proc[() -> Float]")
        expect(populated_blocks(l_definition)).to be_empty

        expect(return_value8[:kind]).to eq(:variable_definition)
        expect(return_value8[:line]).to be_nil
        expect(return_value8[:fields].compact.size).to eq(1)
        expect(return_value8[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(return_value8)).to be_empty
        expect(children(r1_method_scope, :body).size).to eq(3)

        expect(write_l[:kind]).to eq(:write)
        expect(write_l[:line]).to eql(12)
        expect(write_l[:fields].compact).to be_empty
        expect(populated_blocks(write_l).keys).to contain_exactly(:target, :value)
        expect(write_l[:blocks][:target][:reachable]).to be_nil
        expect(children(write_l, :target).size).to eq(1)

        expect(local_variable_target_node[:kind]).to eq(:local_variable_target)
        expect(local_variable_target_node[:line]).to eql(12)
        expect(local_variable_target_node[:fields].compact.size).to eq(1)
        expect(local_variable_target_node[:fields].fetch(:variable)).to eql(l_definition.fetch(:id))
        expect(populated_blocks(local_variable_target_node)).to be_empty
        expect(children(write_l, :value).size).to eq(1)

        expect(lambda_call[:kind]).to eq(:call)
        expect(lambda_call[:line]).to eql(12)
        expect(lambda_call[:fields].compact.size).to eq(6)
        expect(lambda_call[:fields].fetch(:name)).to eq(:lambda)
        expect(lambda_call[:fields].fetch(:safe_navigation)).to be(false)
        expect(lambda_call[:fields].fetch(:forwarding)).to be(false)
        expect(lambda_call[:fields].fetch(:attribute_write)).to be(false)
        expect(lambda_call[:fields].fetch(:callee)).to eql(lambda_method.fetch(:id))
        expect(lambda_call[:fields].fetch(:type)).to eq(:"Proc[() -> Float]")
        expect(populated_blocks(lambda_call).keys).to contain_exactly(:block)
        expect(lambda_call[:blocks][:block][:reachable]).to be_nil
        expect(children(lambda_call, :block).size).to eq(1)

        expect(block_node[:kind]).to eq(:block)
        expect(block_node[:line]).to eql(12)
        expect(block_node[:fields].compact.size).to eq(2)
        expect(block_node[:fields].fetch(:trailing_comma)).to be(false)
        expect(block_node[:fields].fetch(:return_variable)).to eql(return_value9.fetch(:id))
        expect(populated_blocks(block_node).keys).to contain_exactly(:body)
        expect(block_node[:blocks][:body][:reachable]).to be_nil
        expect(children(block_node, :body).size).to eq(1)

        expect(block_scope[:kind]).to eq(:scope)
        expect(block_scope[:line]).to eql(12)
        expect(block_scope[:fields].compact).to be_empty
        expect(populated_blocks(block_scope).keys).to contain_exactly(:variables, :body)
        expect(block_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(block_scope, :variables).size).to eq(1)

        expect(return_value9[:kind]).to eq(:variable_definition)
        expect(return_value9[:line]).to be_nil
        expect(return_value9[:fields].compact.size).to eq(1)
        expect(return_value9[:fields].fetch(:type)).to eq(:Float)
        expect(populated_blocks(return_value9)).to be_empty
        expect(block_scope[:blocks][:body][:reachable]).to be_nil
        expect(children(block_scope, :body).size).to eq(1)

        expect(return_node[:kind]).to eq(:return)
        expect(return_node[:line]).to eql(12)
        expect(return_node[:fields].compact.size).to eq(1)
        expect(return_node[:fields].fetch(:target)).to eql(block_node.fetch(:id))
        expect(populated_blocks(return_node).keys).to contain_exactly(:value)
        expect(return_node[:blocks][:value][:reachable]).to be_nil
        expect(children(return_node, :value).size).to eq(1)

        expect(float_node[:kind]).to eq(:float)
        expect(float_node[:line]).to eql(12)
        expect(float_node[:fields].compact.size).to eq(1)
        expect(float_node[:fields].fetch(:value)).to eq("1.5")
        expect(populated_blocks(float_node)).to be_empty

        expect(call_call4[:kind]).to eq(:call)
        expect(call_call4[:line]).to eql(12)
        expect(call_call4[:fields].compact.size).to eq(6)
        expect(call_call4[:fields].fetch(:name)).to eq(:call)
        expect(call_call4[:fields].fetch(:safe_navigation)).to be(false)
        expect(call_call4[:fields].fetch(:forwarding)).to be(false)
        expect(call_call4[:fields].fetch(:attribute_write)).to be(false)
        expect(call_call4[:fields].fetch(:callee)).to eql(call_method.fetch(:id))
        expect(call_call4[:fields].fetch(:type)).to eq(:Float)
        expect(populated_blocks(call_call4).keys).to contain_exactly(:receiver)
        expect(call_call4[:blocks][:receiver][:reachable]).to be_nil
        expect(children(call_call4, :receiver).size).to eq(1)

        expect(local_variable_read_node[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node[:line]).to eql(12)
        expect(local_variable_read_node[:fields].compact.size).to eq(2)
        expect(local_variable_read_node[:fields].fetch(:variable)).to eql(l_definition.fetch(:id))
        expect(local_variable_read_node[:fields].fetch(:type)).to eq(:"Proc[() -> Float]")
        expect(populated_blocks(local_variable_read_node)).to be_empty

        expect(integer_node[:kind]).to eq(:integer)
        expect(integer_node[:line]).to eql(12)
        expect(integer_node[:fields].compact.size).to eq(1)
        expect(integer_node[:fields].fetch(:value)).to eql(7)
        expect(populated_blocks(integer_node)).to be_empty

        expect(write_s[:kind]).to eq(:write)
        expect(write_s[:line]).to eql(13)
        expect(write_s[:fields].compact).to be_empty
        expect(populated_blocks(write_s).keys).to contain_exactly(:target, :value)
        expect(write_s[:blocks][:target][:reachable]).to be_nil
        expect(children(write_s, :target).size).to eq(1)

        expect(local_variable_target_node2[:kind]).to eq(:local_variable_target)
        expect(local_variable_target_node2[:line]).to eql(13)
        expect(local_variable_target_node2[:fields].compact.size).to eq(1)
        expect(local_variable_target_node2[:fields].fetch(:variable)).to eql(s_definition.fetch(:id))
        expect(populated_blocks(local_variable_target_node2)).to be_empty
        expect(write_s[:blocks][:value][:reachable]).to be_nil
        expect(children(write_s, :value).size).to eq(1)

        expect(call_node[:kind]).to eq(:call)
        expect(call_node[:line]).to eql(13)
        expect(call_node[:fields].compact.size).to eq(6)
        expect(call_node[:fields].fetch(:name)).to eq(:r1)
        expect(call_node[:fields].fetch(:safe_navigation)).to be(false)
        expect(call_node[:fields].fetch(:forwarding)).to be(false)
        expect(call_node[:fields].fetch(:attribute_write)).to be(false)
        expect(call_node[:fields].fetch(:callee)).to eql(r1_method.fetch(:id))
        expect(call_node[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(call_node)).to be_empty

        expect(write_t[:kind]).to eq(:write)
        expect(write_t[:line]).to eql(14)
        expect(write_t[:fields].compact).to be_empty
        expect(populated_blocks(write_t).keys).to contain_exactly(:target, :value)
        expect(write_t[:blocks][:target][:reachable]).to be_nil
        expect(children(write_t, :target).size).to eq(1)

        expect(local_variable_target_node3[:kind]).to eq(:local_variable_target)
        expect(local_variable_target_node3[:line]).to eql(14)
        expect(local_variable_target_node3[:fields].compact.size).to eq(1)
        expect(local_variable_target_node3[:fields].fetch(:variable)).to eql(t_definition.fetch(:id))
        expect(populated_blocks(local_variable_target_node3)).to be_empty
        expect(children(write_t, :value).size).to eq(1)

        expect(call_call[:kind]).to eq(:call)
        expect(call_call[:line]).to eql(14)
        expect(call_call[:fields].compact.size).to eq(6)
        expect(call_call[:fields].fetch(:name)).to eq(:call)
        expect(call_call[:fields].fetch(:safe_navigation)).to be(false)
        expect(call_call[:fields].fetch(:forwarding)).to be(false)
        expect(call_call[:fields].fetch(:attribute_write)).to be(false)
        expect(call_call[:fields].fetch(:callee)).to eql(call_method2.fetch(:id))
        expect(call_call[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(call_call).keys).to contain_exactly(:receiver)
        expect(call_call[:blocks][:receiver][:reachable]).to be_nil
        expect(children(call_call, :receiver).size).to eq(1)

        expect(lambda_node[:kind]).to eq(:lambda)
        expect(lambda_node[:line]).to eql(14)
        expect(lambda_node[:fields].compact.size).to eq(1)
        expect(lambda_node[:fields].fetch(:return_variable)).to eql(return_value10.fetch(:id))
        expect(populated_blocks(lambda_node).keys).to contain_exactly(:body)
        expect(lambda_node[:blocks][:body][:reachable]).to be_nil
        expect(children(lambda_node, :body).size).to eq(1)

        expect(lambda_scope[:kind]).to eq(:scope)
        expect(lambda_scope[:line]).to eql(14)
        expect(lambda_scope[:fields].compact).to be_empty
        expect(populated_blocks(lambda_scope).keys).to contain_exactly(:variables, :body)
        expect(lambda_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(lambda_scope, :variables).size).to eq(1)

        expect(return_value10[:kind]).to eq(:variable_definition)
        expect(return_value10[:line]).to be_nil
        expect(return_value10[:fields].compact.size).to eq(1)
        expect(return_value10[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(return_value10)).to be_empty
        expect(lambda_scope[:blocks][:body][:reachable]).to be_nil
        expect(children(lambda_scope, :body).size).to eq(1)

        expect(break_node[:kind]).to eq(:break)
        expect(break_node[:line]).to eql(14)
        expect(break_node[:fields].compact.size).to eq(1)
        expect(break_node[:fields].fetch(:target)).to eql(lambda_node.fetch(:id))
        expect(populated_blocks(break_node).keys).to contain_exactly(:value)
        expect(break_node[:blocks][:value][:reachable]).to be_nil
        expect(children(break_node, :value).size).to eq(1)

        expect(integer_node3[:kind]).to eq(:integer)
        expect(integer_node3[:line]).to eql(14)
        expect(integer_node3[:fields].compact.size).to eq(1)
        expect(integer_node3[:fields].fetch(:value)).to eql(2)
        expect(populated_blocks(integer_node3)).to be_empty

        expect(write_u[:kind]).to eq(:write)
        expect(write_u[:line]).to eql(15)
        expect(write_u[:fields].compact).to be_empty
        expect(populated_blocks(write_u).keys).to contain_exactly(:target, :value)
        expect(write_u[:blocks][:target][:reachable]).to be_nil
        expect(children(write_u, :target).size).to eq(1)

        expect(local_variable_target_node4[:kind]).to eq(:local_variable_target)
        expect(local_variable_target_node4[:line]).to eql(15)
        expect(local_variable_target_node4[:fields].compact.size).to eq(1)
        expect(local_variable_target_node4[:fields].fetch(:variable)).to eql(u_definition.fetch(:id))
        expect(populated_blocks(local_variable_target_node4)).to be_empty
        expect(children(write_u, :value).size).to eq(1)

        expect(call_call2[:kind]).to eq(:call)
        expect(call_call2[:line]).to eql(15)
        expect(call_call2[:fields].compact.size).to eq(6)
        expect(call_call2[:fields].fetch(:name)).to eq(:call)
        expect(call_call2[:fields].fetch(:safe_navigation)).to be(false)
        expect(call_call2[:fields].fetch(:forwarding)).to be(false)
        expect(call_call2[:fields].fetch(:attribute_write)).to be(false)
        expect(call_call2[:fields].fetch(:callee)).to eql(call_method3.fetch(:id))
        expect(call_call2[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(call_call2).keys).to contain_exactly(:receiver)
        expect(children(call_call2, :receiver).size).to eq(1)

        expect(lambda_call2[:kind]).to eq(:call)
        expect(lambda_call2[:line]).to eql(15)
        expect(lambda_call2[:fields].compact.size).to eq(6)
        expect(lambda_call2[:fields].fetch(:name)).to eq(:lambda)
        expect(lambda_call2[:fields].fetch(:safe_navigation)).to be(false)
        expect(lambda_call2[:fields].fetch(:forwarding)).to be(false)
        expect(lambda_call2[:fields].fetch(:attribute_write)).to be(false)
        expect(lambda_call2[:fields].fetch(:callee)).to eql(lambda_method.fetch(:id))
        expect(lambda_call2[:fields].fetch(:type)).to eq(:"Proc[() -> Int32]")
        expect(populated_blocks(lambda_call2).keys).to contain_exactly(:block)
        expect(lambda_call2[:blocks][:block][:reachable]).to be_nil
        expect(children(lambda_call2, :block).size).to eq(1)

        expect(block_node2[:kind]).to eq(:block)
        expect(block_node2[:line]).to eql(15)
        expect(block_node2[:fields].compact.size).to eq(2)
        expect(block_node2[:fields].fetch(:trailing_comma)).to be(false)
        expect(block_node2[:fields].fetch(:return_variable)).to eql(return_value11.fetch(:id))
        expect(populated_blocks(block_node2).keys).to contain_exactly(:body)
        expect(block_node2[:blocks][:body][:reachable]).to be_nil
        expect(children(block_node2, :body).size).to eq(1)

        expect(block_node2_scope[:kind]).to eq(:scope)
        expect(block_node2_scope[:line]).to eql(15)
        expect(block_node2_scope[:fields].compact).to be_empty
        expect(populated_blocks(block_node2_scope).keys).to contain_exactly(:variables, :body)
        expect(block_node2_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(block_node2_scope, :variables).size).to eq(1)

        expect(return_value11[:kind]).to eq(:variable_definition)
        expect(return_value11[:line]).to be_nil
        expect(return_value11[:fields].compact.size).to eq(1)
        expect(return_value11[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(return_value11)).to be_empty
        expect(block_node2_scope[:blocks][:body][:reachable]).to be_nil
        expect(children(block_node2_scope, :body).size).to eq(1)

        expect(next_node[:kind]).to eq(:next)
        expect(next_node[:line]).to eql(15)
        expect(next_node[:fields].compact.size).to eq(1)
        expect(next_node[:fields].fetch(:target)).to eql(block_node2.fetch(:id))
        expect(populated_blocks(next_node).keys).to contain_exactly(:value)
        expect(next_node[:blocks][:value][:reachable]).to be_nil
        expect(children(next_node, :value).size).to eq(1)

        expect(integer_node4[:kind]).to eq(:integer)
        expect(integer_node4[:line]).to eql(15)
        expect(integer_node4[:fields].compact.size).to eq(1)
        expect(integer_node4[:fields].fetch(:value)).to eql(3)
        expect(populated_blocks(integer_node4)).to be_empty

        expect(write_w[:kind]).to eq(:write)
        expect(write_w[:line]).to eql(16)
        expect(write_w[:fields].compact).to be_empty
        expect(populated_blocks(write_w).keys).to contain_exactly(:target, :value)
        expect(write_w[:blocks][:target][:reachable]).to be_nil
        expect(children(write_w, :target).size).to eq(1)

        expect(local_variable_target_node5[:kind]).to eq(:local_variable_target)
        expect(local_variable_target_node5[:line]).to eql(16)
        expect(local_variable_target_node5[:fields].compact.size).to eq(1)
        expect(local_variable_target_node5[:fields].fetch(:variable)).to eql(w_definition.fetch(:id))
        expect(populated_blocks(local_variable_target_node5)).to be_empty
        expect(children(write_w, :value).size).to eq(1)

        expect(call_call3[:kind]).to eq(:call)
        expect(call_call3[:line]).to eql(16)
        expect(call_call3[:fields].compact.size).to eq(6)
        expect(call_call3[:fields].fetch(:name)).to eq(:call)
        expect(call_call3[:fields].fetch(:safe_navigation)).to be(false)
        expect(call_call3[:fields].fetch(:forwarding)).to be(false)
        expect(call_call3[:fields].fetch(:attribute_write)).to be(false)
        expect(call_call3[:fields].fetch(:callee)).to eql(call_method4.fetch(:id))
        expect(call_call3[:fields].fetch(:type)).to eq(:Float)
        expect(populated_blocks(call_call3).keys).to contain_exactly(:receiver)
        expect(call_call3[:blocks][:receiver][:reachable]).to be_nil
        expect(children(call_call3, :receiver).size).to eq(1)

        expect(lambda_node2[:kind]).to eq(:lambda)
        expect(lambda_node2[:line]).to eql(16)
        expect(lambda_node2[:fields].compact.size).to eq(1)
        expect(lambda_node2[:fields].fetch(:return_variable)).to eql(return_value12.fetch(:id))
        expect(populated_blocks(lambda_node2).keys).to contain_exactly(:body)
        expect(lambda_node2[:blocks][:body][:reachable]).to be_nil
        expect(children(lambda_node2, :body).size).to eq(1)

        expect(lambda_node2_scope[:kind]).to eq(:scope)
        expect(lambda_node2_scope[:line]).to eql(16)
        expect(lambda_node2_scope[:fields].compact).to be_empty
        expect(populated_blocks(lambda_node2_scope).keys).to contain_exactly(:variables, :body)
        expect(lambda_node2_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(lambda_node2_scope, :variables).size).to eq(1)

        expect(return_value12[:kind]).to eq(:variable_definition)
        expect(return_value12[:line]).to be_nil
        expect(return_value12[:fields].compact.size).to eq(1)
        expect(return_value12[:fields].fetch(:type)).to eq(:Float)
        expect(populated_blocks(return_value12)).to be_empty
        expect(lambda_node2_scope[:blocks][:body][:reachable]).to be_nil
        expect(children(lambda_node2_scope, :body).size).to eq(1)

        expect(return_node2[:kind]).to eq(:return)
        expect(return_node2[:line]).to eql(16)
        expect(return_node2[:fields].compact.size).to eq(1)
        expect(return_node2[:fields].fetch(:target)).to eql(lambda_node2.fetch(:id))
        expect(populated_blocks(return_node2).keys).to contain_exactly(:value)
        expect(return_node2[:blocks][:value][:reachable]).to be_nil
        expect(children(return_node2, :value).size).to eq(1)

        expect(float_node2[:kind]).to eq(:float)
        expect(float_node2[:line]).to eql(16)
        expect(float_node2[:fields].compact.size).to eq(1)
        expect(float_node2[:fields].fetch(:value)).to eq("2.5")
        expect(populated_blocks(float_node2)).to be_empty

        expect(write_v[:kind]).to eq(:write)
        expect(write_v[:line]).to eql(17)
        expect(write_v[:fields].compact).to be_empty
        expect(populated_blocks(write_v).keys).to contain_exactly(:target, :value)
        expect(write_v[:blocks][:target][:reachable]).to be_nil
        expect(children(write_v, :target).size).to eq(1)

        expect(local_variable_target_node6[:kind]).to eq(:local_variable_target)
        expect(local_variable_target_node6[:line]).to eql(17)
        expect(local_variable_target_node6[:fields].compact.size).to eq(1)
        expect(local_variable_target_node6[:fields].fetch(:variable)).to eql(v_definition.fetch(:id))
        expect(populated_blocks(local_variable_target_node6)).to be_empty
        expect(children(write_v, :value).size).to eq(1)

        expect(lambda_call3[:kind]).to eq(:call)
        expect(lambda_call3[:line]).to eql(17)
        expect(lambda_call3[:fields].compact.size).to eq(6)
        expect(lambda_call3[:fields].fetch(:name)).to eq(:lambda)
        expect(lambda_call3[:fields].fetch(:safe_navigation)).to be(false)
        expect(lambda_call3[:fields].fetch(:forwarding)).to be(false)
        expect(lambda_call3[:fields].fetch(:attribute_write)).to be(false)
        expect(lambda_call3[:fields].fetch(:callee)).to eql(lambda_method.fetch(:id))
        expect(lambda_call3[:fields].fetch(:type)).to eq(:"Proc[() -> Int32?]")
        expect(populated_blocks(lambda_call3).keys).to contain_exactly(:block)
        expect(children(lambda_call3, :block).size).to eq(1)

        expect(block_node3[:kind]).to eq(:block)
        expect(block_node3[:line]).to eql(17)
        expect(block_node3[:fields].compact.size).to eq(2)
        expect(block_node3[:fields].fetch(:trailing_comma)).to be(false)
        expect(block_node3[:fields].fetch(:return_variable)).to eql(return_value13.fetch(:id))
        expect(populated_blocks(block_node3).keys).to contain_exactly(:body)
        expect(children(block_node3, :body).size).to eq(1)

        expect(block_node3_scope[:kind]).to eq(:scope)
        expect(block_node3_scope[:line]).to eql(17)
        expect(block_node3_scope[:fields].compact).to be_empty
        expect(populated_blocks(block_node3_scope).keys).to contain_exactly(:variables, :body)
        expect(block_node3_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(block_node3_scope, :variables).size).to eq(1)

        expect(return_value13[:kind]).to eq(:variable_definition)
        expect(return_value13[:line]).to be_nil
        expect(return_value13[:fields].compact.size).to eq(1)
        expect(return_value13[:fields].fetch(:type)).to eq(:Int32?)
        expect(populated_blocks(return_value13)).to be_empty
        expect(children(block_node3_scope, :body).size).to eq(2)

        expect(once_call[:kind]).to eq(:call)
        expect(once_call[:line]).to eql(17)
        expect(once_call[:fields].compact.size).to eq(6)
        expect(once_call[:fields].fetch(:name)).to eq(:once)
        expect(once_call[:fields].fetch(:safe_navigation)).to be(false)
        expect(once_call[:fields].fetch(:forwarding)).to be(false)
        expect(once_call[:fields].fetch(:attribute_write)).to be(false)
        expect(once_call[:fields].fetch(:callee)).to eql(once_method.fetch(:id))
        expect(once_call[:fields].fetch(:type)).to eq(:never)
        expect(populated_blocks(once_call).keys).to contain_exactly(:block)
        expect(once_call[:blocks][:block][:reachable]).to be_nil
        expect(children(once_call, :block).size).to eq(1)

        expect(block_node4[:kind]).to eq(:block)
        expect(block_node4[:line]).to eql(17)
        expect(block_node4[:fields].compact.size).to eq(2)
        expect(block_node4[:fields].fetch(:trailing_comma)).to be(false)
        expect(block_node4[:fields].fetch(:return_variable)).to eql(return_value14.fetch(:id))
        expect(populated_blocks(block_node4).keys).to contain_exactly(:body)
        expect(block_node4[:blocks][:body][:reachable]).to be_nil
        expect(children(block_node4, :body).size).to eq(1)

        expect(block_node4_scope[:kind]).to eq(:scope)
        expect(block_node4_scope[:line]).to eql(17)
        expect(block_node4_scope[:fields].compact).to be_empty
        expect(populated_blocks(block_node4_scope).keys).to contain_exactly(:variables, :body)
        expect(block_node4_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(block_node4_scope, :variables).size).to eq(1)

        expect(return_value14[:kind]).to eq(:variable_definition)
        expect(return_value14[:line]).to be_nil
        expect(return_value14[:fields].compact.size).to eq(1)
        expect(return_value14[:fields].fetch(:type)).to eq(:never)
        expect(populated_blocks(return_value14)).to be_empty
        expect(block_node4_scope[:blocks][:body][:reachable]).to be_nil
        expect(children(block_node4_scope, :body).size).to eq(1)

        expect(return_node3[:kind]).to eq(:return)
        expect(return_node3[:line]).to eql(17)
        expect(return_node3[:fields].compact.size).to eq(1)
        expect(return_node3[:fields].fetch(:target)).to eql(block_node3.fetch(:id))
        expect(populated_blocks(return_node3).keys).to contain_exactly(:value)
        expect(return_node3[:blocks][:value][:reachable]).to be_nil
        expect(children(return_node3, :value).size).to eq(1)

        expect(nil_node[:kind]).to eq(:nil)
        expect(nil_node[:line]).to eql(17)
        expect(nil_node[:fields].compact).to be_empty
        expect(populated_blocks(nil_node)).to be_empty

        expect(integer_node2[:kind]).to eq(:integer)
        expect(integer_node2[:line]).to eql(17)
        expect(integer_node2[:fields].compact.size).to eq(1)
        expect(integer_node2[:fields].fetch(:value)).to eql(1)
        expect(populated_blocks(integer_node2)).to be_empty
      end
    end

    context "with lambdas whose calls pass, omit and do not take their keyword and positional arguments" do
      let(:source) { <<~RUBY }
        #{prelude}class Object
          Primitive.builtin_def :lambda, returns: Proc, parameters: {}
        end
        class Proc
          def call(...) = Primitive.proc_call(...)
        end
        l = ->(x, k:) { k }
        i = l.call(1, k: 2)
        j = l.call(1)
        m = lambda { |x, k: 1| k }
        n = m.call(1)
        o = m.call(1, 2)
      RUBY

      let(:object_class) { statements.fetch(2) }
      let(:object_class_scope) { children(object_class, :body).fetch(0) }
      let(:lambda_method) { children(object_class_scope, :body).fetch(0) }
      let(:lambda_method_scope) { children(lambda_method, :body).fetch(0) }
      let(:return_value) { children(lambda_method_scope, :variables).fetch(1) }
      let(:proc_class) { statements.fetch(3) }
      let(:proc_class_scope) { children(proc_class, :body).fetch(0) }
      let(:call_method) { children(proc_class_scope, :body).fetch(0) }
      let(:call_method_scope) { children(call_method, :body).fetch(0) }
      let(:return_value2) { children(call_method_scope, :variables).fetch(1) }
      let(:return_value3) { children(call_method_scope, :variables).fetch(3) }
      let(:k_definition) { children(call_method_scope, :variables).fetch(4) }
      let(:write_l) { statements.fetch(4) }
      let(:lambda_node) { children(write_l, :value).fetch(0) }
      let(:call_method2) { children(proc_class_scope, :body).fetch(1) }
      let(:call_method2_scope) { children(call_method2, :body).fetch(0) }
      let(:return_value4) { children(call_method2_scope, :variables).fetch(1) }
      let(:return_value5) { children(call_method2_scope, :variables).fetch(3) }
      let(:call_method3) { children(proc_class_scope, :body).fetch(2) }
      let(:call_method3_scope) { children(call_method3, :body).fetch(0) }
      let(:return_value6) { children(call_method3_scope, :variables).fetch(1) }
      let(:return_value7) { children(call_method3_scope, :variables).fetch(3) }
      let(:write_m) { statements.fetch(7) }
      let(:lambda_call) { children(write_m, :value).fetch(0) }
      let(:block_node) { children(lambda_call, :block).fetch(0) }
      let(:call_method4) { children(proc_class_scope, :body).fetch(3) }
      let(:call_method4_scope) { children(call_method4, :body).fetch(0) }
      let(:return_value8) { children(call_method4_scope, :variables).fetch(1) }
      let(:return_value9) { children(call_method4_scope, :variables).fetch(3) }
      let(:return_value10) { children(call_method4_scope, :variables).fetch(4) }
      let(:l_definition) { variable_definitions.fetch(1) }
      let(:lambda_scope) { children(lambda_node, :body).fetch(0) }
      let(:return_value11) { children(lambda_scope, :variables).fetch(2) }
      let(:x_definition) { children(lambda_scope, :variables).fetch(0) }
      let(:k_definition2) { children(lambda_scope, :variables).fetch(1) }
      let(:i_definition) { variable_definitions.fetch(2) }
      let(:j_definition) { variable_definitions.fetch(3) }
      let(:m_definition) { variable_definitions.fetch(4) }
      let(:block_scope) { children(block_node, :body).fetch(0) }
      let(:return_value12) { children(block_scope, :variables).fetch(2) }
      let(:x_definition2) { children(block_scope, :variables).fetch(0) }
      let(:k_definition3) { children(block_scope, :variables).fetch(1) }
      let(:n_definition) { variable_definitions.fetch(5) }
      let(:o_definition) { variable_definitions.fetch(6) }
      let(:write_i) { statements.fetch(5) }
      let(:call_call) { children(write_i, :value).fetch(0) }
      let(:write_j) { statements.fetch(6) }
      let(:call_call2) { children(write_j, :value).fetch(0) }
      let(:write_n) { statements.fetch(8) }
      let(:call_call3) { children(write_n, :value).fetch(0) }
      let(:write_o) { statements.fetch(9) }
      let(:call_call4) { children(write_o, :value).fetch(0) }
      let(:constant_read_node) { children(object_class, :constant_path).fetch(0) }
      let(:variable_definition_node) { children(object_class_scope, :variables).fetch(0) }
      let(:variable_definition_node2) { children(lambda_method_scope, :variables).fetch(0) }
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
      let(:variable_definition_node6) { children(call_method3_scope, :variables).fetch(0) }
      let(:proc_call_node3) { children(call_method3_scope, :body).fetch(0) }
      let(:call_method3_block_parameter) { children(call_method3, :block_parameter).fetch(0) }
      let(:call_method3_block_definition) { children(call_method3_scope, :variables).fetch(2) }
      let(:call_method3_block_argument) { children(proc_call_node3, :block).fetch(0) }
      let(:call_method3_block_read) { children(call_method3_block_argument, :expression).fetch(0) }
      let(:argument_node4) { children(proc_call_node3, :arguments).fetch(0) }
      let(:local_variable_read_node4) { children(argument_node4, :value).fetch(0) }
      let(:parameter_node5) { children(call_method4, :positional_parameters).fetch(0) }
      let(:parameter_node6) { children(call_method4, :positional_parameters).fetch(1) }
      let(:variable_definition_node7) { children(call_method4_scope, :variables).fetch(0) }
      let(:proc_call_node4) { children(call_method4_scope, :body).fetch(0) }
      let(:call_method4_block_parameter) { children(call_method4, :block_parameter).fetch(0) }
      let(:call_method4_block_definition) { children(call_method4_scope, :variables).fetch(2) }
      let(:call_method4_block_argument) { children(proc_call_node4, :block).fetch(0) }
      let(:call_method4_block_read) { children(call_method4_block_argument, :expression).fetch(0) }
      let(:argument_node5) { children(proc_call_node4, :arguments).fetch(0) }
      let(:local_variable_read_node5) { children(argument_node5, :value).fetch(0) }
      let(:argument_node6) { children(proc_call_node4, :arguments).fetch(1) }
      let(:local_variable_read_node6) { children(argument_node6, :value).fetch(0) }
      let(:local_variable_target_node) { children(write_l, :target).fetch(0) }
      let(:parameter_node7) { children(lambda_node, :positional_parameters).fetch(0) }
      let(:parameter_node8) { children(lambda_node, :keyword_parameters).fetch(0) }
      let(:local_variable_read_node7) { children(lambda_scope, :body).fetch(0) }
      let(:local_variable_target_node2) { children(write_i, :target).fetch(0) }
      let(:local_variable_read_node8) { children(call_call, :receiver).fetch(0) }
      let(:argument_node7) { children(call_call, :arguments).fetch(0) }
      let(:integer_node) { children(argument_node7, :value).fetch(0) }
      let(:argument_node8) { children(call_call, :arguments).fetch(1) }
      let(:integer_node2) { children(argument_node8, :value).fetch(0) }
      let(:local_variable_target_node3) { children(write_j, :target).fetch(0) }
      let(:local_variable_read_node9) { children(call_call2, :receiver).fetch(0) }
      let(:argument_node9) { children(call_call2, :arguments).fetch(0) }
      let(:integer_node3) { children(argument_node9, :value).fetch(0) }
      let(:local_variable_target_node4) { children(write_m, :target).fetch(0) }
      let(:parameter_node9) { children(block_node, :positional_parameters).fetch(0) }
      let(:parameter_node10) { children(block_node, :keyword_parameters).fetch(0) }
      let(:integer_node4) { children(parameter_node10, :value).fetch(0) }
      let(:local_variable_read_node10) { children(block_scope, :body).fetch(0) }
      let(:local_variable_target_node5) { children(write_n, :target).fetch(0) }
      let(:local_variable_read_node11) { children(call_call3, :receiver).fetch(0) }
      let(:argument_node10) { children(call_call3, :arguments).fetch(0) }
      let(:integer_node5) { children(argument_node10, :value).fetch(0) }
      let(:local_variable_target_node6) { children(write_o, :target).fetch(0) }
      let(:local_variable_read_node12) { children(call_call4, :receiver).fetch(0) }
      let(:argument_node11) { children(call_call4, :arguments).fetch(0) }
      let(:integer_node6) { children(argument_node11, :value).fetch(0) }
      let(:argument_node12) { children(call_call4, :arguments).fetch(1) }
      let(:integer_node7) { children(argument_node12, :value).fetch(0) }

      it do # rubocop:disable Metrics/BlockLength
        expect(variable_definitions.size).to eq(7)

        expect(self_definition[:kind]).to eq(:variable_definition)
        expect(self_definition[:line]).to be_nil
        expect(self_definition[:fields].compact.size).to eq(2)
        expect(self_definition[:fields].fetch(:name)).to eq(:self)
        expect(self_definition[:fields].fetch(:type)).to eq(:Object)
        expect(populated_blocks(self_definition)).to be_empty

        expect(l_definition[:kind]).to eq(:variable_definition)
        expect(l_definition[:line]).to be_nil
        expect(l_definition[:fields].compact.size).to eq(2)
        expect(l_definition[:fields].fetch(:name)).to eq(:l)
        expect(l_definition[:fields].fetch(:type)).to eq(:"Proc[(Int32, k: Int32) -> Int32]")
        expect(populated_blocks(l_definition)).to be_empty

        expect(i_definition[:kind]).to eq(:variable_definition)
        expect(i_definition[:line]).to be_nil
        expect(i_definition[:fields].compact.size).to eq(2)
        expect(i_definition[:fields].fetch(:name)).to eq(:i)
        expect(i_definition[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(i_definition)).to be_empty

        expect(j_definition[:kind]).to eq(:variable_definition)
        expect(j_definition[:line]).to be_nil
        expect(j_definition[:fields].compact.size).to eq(2)
        expect(j_definition[:fields].fetch(:name)).to eq(:j)
        expect(j_definition[:fields].fetch(:type)).to eq(:nil)
        expect(populated_blocks(j_definition)).to be_empty

        expect(m_definition[:kind]).to eq(:variable_definition)
        expect(m_definition[:line]).to be_nil
        expect(m_definition[:fields].compact.size).to eq(2)
        expect(m_definition[:fields].fetch(:name)).to eq(:m)
        expect(m_definition[:fields].fetch(:type)).to eq(:"Proc[(Int32, k: Int32) -> Int32]")
        expect(populated_blocks(m_definition)).to be_empty

        expect(n_definition[:kind]).to eq(:variable_definition)
        expect(n_definition[:line]).to be_nil
        expect(n_definition[:fields].compact.size).to eq(2)
        expect(n_definition[:fields].fetch(:name)).to eq(:n)
        expect(n_definition[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(n_definition)).to be_empty

        expect(o_definition[:kind]).to eq(:variable_definition)
        expect(o_definition[:line]).to be_nil
        expect(o_definition[:fields].compact.size).to eq(2)
        expect(o_definition[:fields].fetch(:name)).to eq(:o)
        expect(o_definition[:fields].fetch(:type)).to eq(:nil)
        expect(populated_blocks(o_definition)).to be_empty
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

        expect(lambda_method[:kind]).to eq(:method_definition)
        expect(lambda_method[:line]).to eql(6)
        expect(lambda_method[:fields].compact.size).to eq(4)
        expect(lambda_method[:fields].fetch(:name)).to eq(:lambda)
        expect(lambda_method[:fields].fetch(:kind)).to eq(:builtin_def)
        expect(lambda_method[:fields].fetch(:forwarding)).to be(false)
        expect(lambda_method[:fields].fetch(:return_variable)).to eql(return_value.fetch(:id))
        expect(populated_blocks(lambda_method).keys).to contain_exactly(:body)
        expect(lambda_method[:blocks][:body][:reachable]).to be_nil
        expect(children(lambda_method, :body).size).to eq(1)

        expect(lambda_method_scope[:kind]).to eq(:scope)
        expect(lambda_method_scope[:line]).to eql(6)
        expect(lambda_method_scope[:fields].compact).to be_empty
        expect(populated_blocks(lambda_method_scope).keys).to contain_exactly(:variables)
        expect(lambda_method_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(lambda_method_scope, :variables).size).to eq(2)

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
        expect(children(proc_class_scope, :body).size).to eq(4)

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
        expect(variable_definition_node4[:fields].fetch(:type)).to eq(:"Proc[(Int32, k: Int32) -> Int32]")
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

        expect(k_definition[:kind]).to eq(:variable_definition)
        expect(k_definition[:line]).to be_nil
        expect(k_definition[:fields].compact.size).to eq(2)
        expect(k_definition[:fields].fetch(:name)).to eq(:k)
        expect(k_definition[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(k_definition)).to be_empty
        expect(children(call_method_scope, :body).size).to eq(1)

        expect(proc_call_node[:kind]).to eq(:proc_call)
        expect(proc_call_node[:line]).to eql(9)
        expect(proc_call_node[:fields].compact.size).to eq(3)
        expect(proc_call_node[:fields].fetch(:forwarding)).to be(true)
        expect(proc_call_node[:fields][:callees]).to match([eql(lambda_node.fetch(:id))])
        expect(proc_call_node[:fields].fetch(:type)).to eq(:Int32)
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
        expect(local_variable_read_node2[:fields].fetch(:type)).to eq(:Int32)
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
        expect(variable_definition_node5[:fields].fetch(:type)).to eq(:"Proc[(Int32, k: Int32) -> Int32]")
        expect(populated_blocks(variable_definition_node5)).to be_empty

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
        expect(proc_call_node2[:fields].fetch(:callees)).to match([eql(lambda_node.fetch(:id))])
        expect(proc_call_node2[:fields].fetch(:type)).to eq(:never)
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
        expect(populated_blocks(call_method3).keys).to contain_exactly(:positional_parameters, :block_parameter, :body)
        expect(call_method3[:blocks][:positional_parameters][:reachable]).to be_nil
        expect(children(call_method3, :positional_parameters).size).to eq(1)

        expect(parameter_node4[:kind]).to eq(:parameter)
        expect(parameter_node4[:line]).to be_nil
        expect(parameter_node4[:fields].compact.size).to eq(1)
        expect(parameter_node4[:fields].fetch(:variable)).to eql(return_value7.fetch(:id))
        expect(populated_blocks(parameter_node4)).to be_empty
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
        expect(children(call_method3_scope, :variables).size).to eq(4)

        expect(variable_definition_node6[:kind]).to eq(:variable_definition)
        expect(variable_definition_node6[:line]).to be_nil
        expect(variable_definition_node6[:fields].compact.size).to eq(2)
        expect(variable_definition_node6[:fields].fetch(:name)).to eq(:self)
        expect(variable_definition_node6[:fields].fetch(:type)).to eq(:"Proc[(Int32, k: Int32) -> Int32]")
        expect(populated_blocks(variable_definition_node6)).to be_empty

        expect(return_value6[:kind]).to eq(:variable_definition)
        expect(return_value6[:line]).to be_nil
        expect(return_value6[:fields].compact.size).to eq(1)
        expect(return_value6[:fields].fetch(:type)).to eq(:Int32)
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
        expect(call_method3_scope[:blocks][:body][:reachable]).to be_nil
        expect(children(call_method3_scope, :body).size).to eq(1)

        expect(proc_call_node3[:kind]).to eq(:proc_call)
        expect(proc_call_node3[:line]).to eql(9)
        expect(proc_call_node3[:fields].compact.size).to eq(3)
        expect(proc_call_node3[:fields].fetch(:forwarding)).to be(true)
        expect(proc_call_node3[:fields].fetch(:callees)).to match([eql(block_node.fetch(:id))])
        expect(proc_call_node3[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(proc_call_node3).keys).to contain_exactly(:arguments, :block)
        expect(proc_call_node3[:blocks][:arguments][:reachable]).to be_nil
        expect(children(proc_call_node3, :arguments).size).to eq(1)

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

        expect(call_method4[:kind]).to eq(:method_definition)
        expect(call_method4[:line]).to eql(9)
        expect(call_method4[:fields].compact.size).to eq(4)
        expect(call_method4[:fields].fetch(:name)).to eq(:call)
        expect(call_method4[:fields].fetch(:kind)).to eq(:def)
        expect(call_method4[:fields].fetch(:forwarding)).to be(true)
        expect(call_method4[:fields].fetch(:return_variable)).to eql(return_value8.fetch(:id))
        expect(populated_blocks(call_method4).keys).to contain_exactly(:positional_parameters, :block_parameter, :body)
        expect(call_method4[:blocks][:positional_parameters][:reachable]).to be_nil
        expect(children(call_method4, :positional_parameters).size).to eq(2)

        expect(parameter_node5[:kind]).to eq(:parameter)
        expect(parameter_node5[:line]).to be_nil
        expect(parameter_node5[:fields].compact.size).to eq(1)
        expect(parameter_node5[:fields].fetch(:variable)).to eql(return_value9.fetch(:id))
        expect(populated_blocks(parameter_node5)).to be_empty

        expect(parameter_node6[:kind]).to eq(:parameter)
        expect(parameter_node6[:line]).to be_nil
        expect(parameter_node6[:fields].compact.size).to eq(1)
        expect(parameter_node6[:fields].fetch(:variable)).to eql(return_value10.fetch(:id))
        expect(populated_blocks(parameter_node6)).to be_empty
        expect(call_method4[:blocks][:block_parameter][:reachable]).to be_nil
        expect(children(call_method4, :block_parameter).size).to eq(1)

        expect(call_method4_block_parameter[:kind]).to eq(:parameter)
        expect(call_method4_block_parameter[:line]).to be_nil
        expect(call_method4_block_parameter[:fields].compact.size).to eq(1)
        expect(call_method4_block_parameter[:fields].fetch(:variable)).to eql(call_method4_block_definition.fetch(:id))
        expect(populated_blocks(call_method4_block_parameter)).to be_empty
        expect(children(call_method4, :body).size).to eq(1)

        expect(call_method4_scope[:kind]).to eq(:scope)
        expect(call_method4_scope[:line]).to eql(9)
        expect(call_method4_scope[:fields].compact).to be_empty
        expect(populated_blocks(call_method4_scope).keys).to contain_exactly(:variables, :body)
        expect(call_method4_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(call_method4_scope, :variables).size).to eq(5)

        expect(variable_definition_node7[:kind]).to eq(:variable_definition)
        expect(variable_definition_node7[:line]).to be_nil
        expect(variable_definition_node7[:fields].compact.size).to eq(2)
        expect(variable_definition_node7[:fields].fetch(:name)).to eq(:self)
        expect(variable_definition_node7[:fields].fetch(:type)).to eq(:"Proc[(Int32, k: Int32) -> Int32]")
        expect(populated_blocks(variable_definition_node7)).to be_empty

        expect(return_value8[:kind]).to eq(:variable_definition)
        expect(return_value8[:line]).to be_nil
        expect(return_value8[:fields].compact.size).to eq(1)
        expect(return_value8[:fields].fetch(:type)).to eq(:never)
        expect(populated_blocks(return_value8)).to be_empty

        expect(call_method4_block_definition[:kind]).to eq(:variable_definition)
        expect(call_method4_block_definition[:line]).to be_nil
        expect(call_method4_block_definition[:fields].compact.size).to eq(1)
        expect(call_method4_block_definition[:fields].fetch(:type)).to eq(:nil)
        expect(populated_blocks(call_method4_block_definition)).to be_empty

        expect(return_value9[:kind]).to eq(:variable_definition)
        expect(return_value9[:line]).to be_nil
        expect(return_value9[:fields].compact.size).to eq(1)
        expect(return_value9[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(return_value9)).to be_empty

        expect(return_value10[:kind]).to eq(:variable_definition)
        expect(return_value10[:line]).to be_nil
        expect(return_value10[:fields].compact.size).to eq(1)
        expect(return_value10[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(return_value10)).to be_empty
        expect(children(call_method4_scope, :body).size).to eq(1)

        expect(proc_call_node4[:kind]).to eq(:proc_call)
        expect(proc_call_node4[:line]).to eql(9)
        expect(proc_call_node4[:fields].compact.size).to eq(3)
        expect(proc_call_node4[:fields].fetch(:forwarding)).to be(true)
        expect(proc_call_node4[:fields].fetch(:callees)).to match([eql(block_node.fetch(:id))])
        expect(proc_call_node4[:fields].fetch(:type)).to eq(:never)
        expect(populated_blocks(proc_call_node4).keys).to contain_exactly(:arguments, :block)
        expect(proc_call_node4[:blocks][:arguments][:reachable]).to be_nil
        expect(children(proc_call_node4, :arguments).size).to eq(2)

        expect(argument_node5[:kind]).to eq(:argument)
        expect(argument_node5[:line]).to eql(9)
        expect(argument_node5[:fields].compact).to be_empty
        expect(populated_blocks(argument_node5).keys).to contain_exactly(:value)
        expect(argument_node5[:blocks][:value][:reachable]).to be_nil
        expect(children(argument_node5, :value).size).to eq(1)

        expect(local_variable_read_node5[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node5[:line]).to eql(9)
        expect(local_variable_read_node5[:fields].compact.size).to eq(2)
        expect(local_variable_read_node5[:fields].fetch(:variable)).to eql(return_value9.fetch(:id))
        expect(local_variable_read_node5[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(local_variable_read_node5)).to be_empty

        expect(argument_node6[:kind]).to eq(:argument)
        expect(argument_node6[:line]).to eql(9)
        expect(argument_node6[:fields].compact).to be_empty
        expect(populated_blocks(argument_node6).keys).to contain_exactly(:value)
        expect(argument_node6[:blocks][:value][:reachable]).to be_nil
        expect(children(argument_node6, :value).size).to eq(1)

        expect(local_variable_read_node6[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node6[:line]).to eql(9)
        expect(local_variable_read_node6[:fields].compact.size).to eq(2)
        expect(local_variable_read_node6[:fields].fetch(:variable)).to eql(return_value10.fetch(:id))
        expect(local_variable_read_node6[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(local_variable_read_node6)).to be_empty
        expect(proc_call_node4[:blocks][:block][:reachable]).to be_nil
        expect(children(proc_call_node4, :block).size).to eq(1)

        expect(call_method4_block_argument[:kind]).to eq(:block_argument)
        expect(call_method4_block_argument[:line]).to eql(9)
        expect(call_method4_block_argument[:fields].compact).to be_empty
        expect(populated_blocks(call_method4_block_argument).keys).to contain_exactly(:expression)
        expect(call_method4_block_argument[:blocks][:expression][:reachable]).to be_nil
        expect(children(call_method4_block_argument, :expression).size).to eq(1)

        expect(call_method4_block_read[:kind]).to eq(:local_variable_read)
        expect(call_method4_block_read[:line]).to eql(9)
        expect(call_method4_block_read[:fields].compact.size).to eq(2)
        expect(call_method4_block_read[:fields].fetch(:type)).to eq(:nil)
        expect(call_method4_block_read[:fields].fetch(:variable)).to eql(call_method4_block_definition.fetch(:id))
        expect(populated_blocks(call_method4_block_read)).to be_empty

        expect(write_l[:kind]).to eq(:write)
        expect(write_l[:line]).to eql(11)
        expect(write_l[:fields].compact).to be_empty
        expect(populated_blocks(write_l).keys).to contain_exactly(:target, :value)
        expect(write_l[:blocks][:target][:reachable]).to be_nil
        expect(children(write_l, :target).size).to eq(1)

        expect(local_variable_target_node[:kind]).to eq(:local_variable_target)
        expect(local_variable_target_node[:line]).to eql(11)
        expect(local_variable_target_node[:fields].compact.size).to eq(1)
        expect(local_variable_target_node[:fields].fetch(:variable)).to eql(l_definition.fetch(:id))
        expect(populated_blocks(local_variable_target_node)).to be_empty
        expect(children(write_l, :value).size).to eq(1)

        expect(lambda_node[:kind]).to eq(:lambda)
        expect(lambda_node[:line]).to eql(11)
        expect(lambda_node[:fields].compact.size).to eq(1)
        expect(lambda_node[:fields].fetch(:return_variable)).to eql(return_value11.fetch(:id))
        expect(populated_blocks(lambda_node).keys).to contain_exactly(*call_method_block_names)
        expect(lambda_node[:blocks][:positional_parameters][:reachable]).to be_nil
        expect(children(lambda_node, :positional_parameters).size).to eq(1)

        expect(parameter_node7[:kind]).to eq(:parameter)
        expect(parameter_node7[:line]).to eql(11)
        expect(parameter_node7[:fields].compact.size).to eq(1)
        expect(parameter_node7[:fields].fetch(:variable)).to eql(x_definition.fetch(:id))
        expect(populated_blocks(parameter_node7)).to be_empty
        expect(lambda_node[:blocks][:keyword_parameters][:reachable]).to be_nil
        expect(children(lambda_node, :keyword_parameters).size).to eq(1)

        expect(parameter_node8[:kind]).to eq(:parameter)
        expect(parameter_node8[:line]).to eql(11)
        expect(parameter_node8[:fields].compact.size).to eq(1)
        expect(parameter_node8[:fields].fetch(:variable)).to eql(k_definition2.fetch(:id))
        expect(populated_blocks(parameter_node8)).to be_empty
        expect(children(lambda_node, :body).size).to eq(1)

        expect(lambda_scope[:kind]).to eq(:scope)
        expect(lambda_scope[:line]).to eql(11)
        expect(lambda_scope[:fields].compact).to be_empty
        expect(populated_blocks(lambda_scope).keys).to contain_exactly(:variables, :body)
        expect(lambda_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(lambda_scope, :variables).size).to eq(3)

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
        expect(k_definition2[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(k_definition2)).to be_empty

        expect(return_value11[:kind]).to eq(:variable_definition)
        expect(return_value11[:line]).to be_nil
        expect(return_value11[:fields].compact.size).to eq(1)
        expect(return_value11[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(return_value11)).to be_empty
        expect(lambda_scope[:blocks][:body][:reachable]).to be_nil
        expect(children(lambda_scope, :body).size).to eq(1)

        expect(local_variable_read_node7[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node7[:line]).to eql(11)
        expect(local_variable_read_node7[:fields].compact.size).to eq(2)
        expect(local_variable_read_node7[:fields].fetch(:variable)).to eql(k_definition2.fetch(:id))
        expect(local_variable_read_node7[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(local_variable_read_node7)).to be_empty

        expect(write_i[:kind]).to eq(:write)
        expect(write_i[:line]).to eql(12)
        expect(write_i[:fields].compact).to be_empty
        expect(populated_blocks(write_i).keys).to contain_exactly(:target, :value)
        expect(write_i[:blocks][:target][:reachable]).to be_nil
        expect(children(write_i, :target).size).to eq(1)

        expect(local_variable_target_node2[:kind]).to eq(:local_variable_target)
        expect(local_variable_target_node2[:line]).to eql(12)
        expect(local_variable_target_node2[:fields].compact.size).to eq(1)
        expect(local_variable_target_node2[:fields].fetch(:variable)).to eql(i_definition.fetch(:id))
        expect(populated_blocks(local_variable_target_node2)).to be_empty
        expect(children(write_i, :value).size).to eq(1)

        expect(call_call[:kind]).to eq(:call)
        expect(call_call[:line]).to eql(12)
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

        expect(local_variable_read_node8[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node8[:line]).to eql(12)
        expect(local_variable_read_node8[:fields].compact.size).to eq(2)
        expect(local_variable_read_node8[:fields].fetch(:variable)).to eql(l_definition.fetch(:id))
        expect(local_variable_read_node8[:fields].fetch(:type)).to eq(:"Proc[(Int32, k: Int32) -> Int32]")
        expect(populated_blocks(local_variable_read_node8)).to be_empty
        expect(call_call[:blocks][:arguments][:reachable]).to be_nil
        expect(children(call_call, :arguments).size).to eq(2)

        expect(argument_node7[:kind]).to eq(:argument)
        expect(argument_node7[:line]).to eql(12)
        expect(argument_node7[:fields].compact.size).to eq(1)
        expect(argument_node7[:fields].fetch(:parameter)).to eql(return_value3.fetch(:id))
        expect(populated_blocks(argument_node7).keys).to contain_exactly(:value)
        expect(argument_node7[:blocks][:value][:reachable]).to be_nil
        expect(children(argument_node7, :value).size).to eq(1)

        expect(integer_node[:kind]).to eq(:integer)
        expect(integer_node[:line]).to eql(12)
        expect(integer_node[:fields].compact.size).to eq(1)
        expect(integer_node[:fields].fetch(:value)).to eql(1)
        expect(populated_blocks(integer_node)).to be_empty

        expect(argument_node8[:kind]).to eq(:argument)
        expect(argument_node8[:line]).to eql(12)
        expect(argument_node8[:fields].compact.size).to eq(2)
        expect(argument_node8[:fields].fetch(:name)).to eq(:k)
        expect(argument_node8[:fields].fetch(:parameter)).to eql(k_definition.fetch(:id))
        expect(populated_blocks(argument_node8).keys).to contain_exactly(:value)
        expect(argument_node8[:blocks][:value][:reachable]).to be_nil
        expect(children(argument_node8, :value).size).to eq(1)

        expect(integer_node2[:kind]).to eq(:integer)
        expect(integer_node2[:line]).to eql(12)
        expect(integer_node2[:fields].compact.size).to eq(1)
        expect(integer_node2[:fields].fetch(:value)).to eql(2)
        expect(populated_blocks(integer_node2)).to be_empty

        expect(write_j[:kind]).to eq(:write)
        expect(write_j[:line]).to eql(13)
        expect(write_j[:fields].compact).to be_empty
        expect(populated_blocks(write_j).keys).to contain_exactly(:target, :value)
        expect(write_j[:blocks][:target][:reachable]).to be_nil
        expect(children(write_j, :target).size).to eq(1)

        expect(local_variable_target_node3[:kind]).to eq(:local_variable_target)
        expect(local_variable_target_node3[:line]).to eql(13)
        expect(local_variable_target_node3[:fields].compact.size).to eq(1)
        expect(local_variable_target_node3[:fields].fetch(:variable)).to eql(j_definition.fetch(:id))
        expect(populated_blocks(local_variable_target_node3)).to be_empty
        expect(children(write_j, :value).size).to eq(1)

        expect(call_call2[:kind]).to eq(:call)
        expect(call_call2[:line]).to eql(13)
        expect(call_call2[:fields].compact.size).to eq(6)
        expect(call_call2[:fields].fetch(:name)).to eq(:call)
        expect(call_call2[:fields].fetch(:safe_navigation)).to be(false)
        expect(call_call2[:fields].fetch(:forwarding)).to be(false)
        expect(call_call2[:fields].fetch(:attribute_write)).to be(false)
        expect(call_call2[:fields].fetch(:callee)).to eql(call_method2.fetch(:id))
        expect(call_call2[:fields].fetch(:type)).to eq(:never)
        expect(populated_blocks(call_call2).keys).to contain_exactly(:receiver, :arguments)
        expect(call_call2[:blocks][:receiver][:reachable]).to be_nil
        expect(children(call_call2, :receiver).size).to eq(1)

        expect(local_variable_read_node9[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node9[:line]).to eql(13)
        expect(local_variable_read_node9[:fields].compact.size).to eq(2)
        expect(local_variable_read_node9[:fields].fetch(:variable)).to eql(l_definition.fetch(:id))
        expect(local_variable_read_node9[:fields].fetch(:type)).to eq(:"Proc[(Int32, k: Int32) -> Int32]")
        expect(populated_blocks(local_variable_read_node9)).to be_empty
        expect(call_call2[:blocks][:arguments][:reachable]).to be_nil
        expect(children(call_call2, :arguments).size).to eq(1)

        expect(argument_node9[:kind]).to eq(:argument)
        expect(argument_node9[:line]).to eql(13)
        expect(argument_node9[:fields].compact.size).to eq(1)
        expect(argument_node9[:fields].fetch(:parameter)).to eql(return_value5.fetch(:id))
        expect(populated_blocks(argument_node9).keys).to contain_exactly(:value)
        expect(argument_node9[:blocks][:value][:reachable]).to be_nil
        expect(children(argument_node9, :value).size).to eq(1)

        expect(integer_node3[:kind]).to eq(:integer)
        expect(integer_node3[:line]).to eql(13)
        expect(integer_node3[:fields].compact.size).to eq(1)
        expect(integer_node3[:fields].fetch(:value)).to eql(1)
        expect(populated_blocks(integer_node3)).to be_empty

        expect(write_m[:kind]).to eq(:write)
        expect(write_m[:line]).to eql(14)
        expect(write_m[:fields].compact).to be_empty
        expect(populated_blocks(write_m).keys).to contain_exactly(:target, :value)
        expect(write_m[:blocks][:target][:reachable]).to be_nil
        expect(children(write_m, :target).size).to eq(1)

        expect(local_variable_target_node4[:kind]).to eq(:local_variable_target)
        expect(local_variable_target_node4[:line]).to eql(14)
        expect(local_variable_target_node4[:fields].compact.size).to eq(1)
        expect(local_variable_target_node4[:fields].fetch(:variable)).to eql(m_definition.fetch(:id))
        expect(populated_blocks(local_variable_target_node4)).to be_empty
        expect(children(write_m, :value).size).to eq(1)

        expect(lambda_call[:kind]).to eq(:call)
        expect(lambda_call[:line]).to eql(14)
        expect(lambda_call[:fields].compact.size).to eq(6)
        expect(lambda_call[:fields].fetch(:name)).to eq(:lambda)
        expect(lambda_call[:fields].fetch(:safe_navigation)).to be(false)
        expect(lambda_call[:fields].fetch(:forwarding)).to be(false)
        expect(lambda_call[:fields].fetch(:attribute_write)).to be(false)
        expect(lambda_call[:fields].fetch(:callee)).to eql(lambda_method.fetch(:id))
        expect(lambda_call[:fields].fetch(:type)).to eq(:"Proc[(Int32, k: Int32) -> Int32]")
        expect(populated_blocks(lambda_call).keys).to contain_exactly(:block)
        expect(children(lambda_call, :block).size).to eq(1)

        expect(block_node[:kind]).to eq(:block)
        expect(block_node[:line]).to eql(14)
        expect(block_node[:fields].compact.size).to eq(2)
        expect(block_node[:fields].fetch(:trailing_comma)).to be(false)
        expect(block_node[:fields].fetch(:return_variable)).to eql(return_value12.fetch(:id))
        expect(populated_blocks(block_node).keys).to contain_exactly(*call_method_block_names)
        expect(block_node[:blocks][:positional_parameters][:reachable]).to be_nil
        expect(children(block_node, :positional_parameters).size).to eq(1)

        expect(parameter_node9[:kind]).to eq(:parameter)
        expect(parameter_node9[:line]).to eql(14)
        expect(parameter_node9[:fields].compact.size).to eq(1)
        expect(parameter_node9[:fields].fetch(:variable)).to eql(x_definition2.fetch(:id))
        expect(populated_blocks(parameter_node9)).to be_empty
        expect(block_node[:blocks][:keyword_parameters][:reachable]).to be_nil
        expect(children(block_node, :keyword_parameters).size).to eq(1)

        expect(parameter_node10[:kind]).to eq(:parameter)
        expect(parameter_node10[:line]).to eql(14)
        expect(parameter_node10[:fields].compact.size).to eq(1)
        expect(parameter_node10[:fields].fetch(:variable)).to eql(k_definition3.fetch(:id))
        expect(populated_blocks(parameter_node10).keys).to contain_exactly(:value)
        expect(parameter_node10[:blocks][:value][:reachable]).to be_nil
        expect(children(parameter_node10, :value).size).to eq(1)

        expect(integer_node4[:kind]).to eq(:integer)
        expect(integer_node4[:line]).to eql(14)
        expect(integer_node4[:fields].compact.size).to eq(1)
        expect(integer_node4[:fields].fetch(:value)).to eql(1)
        expect(populated_blocks(integer_node4)).to be_empty
        expect(children(block_node, :body).size).to eq(1)

        expect(block_scope[:kind]).to eq(:scope)
        expect(block_scope[:line]).to eql(14)
        expect(block_scope[:fields].compact).to be_empty
        expect(populated_blocks(block_scope).keys).to contain_exactly(:variables, :body)
        expect(block_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(block_scope, :variables).size).to eq(3)

        expect(x_definition2[:kind]).to eq(:variable_definition)
        expect(x_definition2[:line]).to be_nil
        expect(x_definition2[:fields].compact.size).to eq(2)
        expect(x_definition2[:fields].fetch(:name)).to eq(:x)
        expect(x_definition2[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(x_definition2)).to be_empty

        expect(k_definition3[:kind]).to eq(:variable_definition)
        expect(k_definition3[:line]).to be_nil
        expect(k_definition3[:fields].compact.size).to eq(2)
        expect(k_definition3[:fields].fetch(:name)).to eq(:k)
        expect(k_definition3[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(k_definition3)).to be_empty

        expect(return_value12[:kind]).to eq(:variable_definition)
        expect(return_value12[:line]).to be_nil
        expect(return_value12[:fields].compact.size).to eq(1)
        expect(return_value12[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(return_value12)).to be_empty
        expect(block_scope[:blocks][:body][:reachable]).to be_nil
        expect(children(block_scope, :body).size).to eq(1)

        expect(local_variable_read_node10[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node10[:line]).to eql(14)
        expect(local_variable_read_node10[:fields].compact.size).to eq(2)
        expect(local_variable_read_node10[:fields].fetch(:variable)).to eql(k_definition3.fetch(:id))
        expect(local_variable_read_node10[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(local_variable_read_node10)).to be_empty

        expect(write_n[:kind]).to eq(:write)
        expect(write_n[:line]).to eql(15)
        expect(write_n[:fields].compact).to be_empty
        expect(populated_blocks(write_n).keys).to contain_exactly(:target, :value)
        expect(write_n[:blocks][:target][:reachable]).to be_nil
        expect(children(write_n, :target).size).to eq(1)

        expect(local_variable_target_node5[:kind]).to eq(:local_variable_target)
        expect(local_variable_target_node5[:line]).to eql(15)
        expect(local_variable_target_node5[:fields].compact.size).to eq(1)
        expect(local_variable_target_node5[:fields].fetch(:variable)).to eql(n_definition.fetch(:id))
        expect(populated_blocks(local_variable_target_node5)).to be_empty
        expect(children(write_n, :value).size).to eq(1)

        expect(call_call3[:kind]).to eq(:call)
        expect(call_call3[:line]).to eql(15)
        expect(call_call3[:fields].compact.size).to eq(6)
        expect(call_call3[:fields].fetch(:name)).to eq(:call)
        expect(call_call3[:fields].fetch(:safe_navigation)).to be(false)
        expect(call_call3[:fields].fetch(:forwarding)).to be(false)
        expect(call_call3[:fields].fetch(:attribute_write)).to be(false)
        expect(call_call3[:fields].fetch(:callee)).to eql(call_method3.fetch(:id))
        expect(call_call3[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(call_call3).keys).to contain_exactly(:receiver, :arguments)
        expect(call_call3[:blocks][:receiver][:reachable]).to be_nil
        expect(children(call_call3, :receiver).size).to eq(1)

        expect(local_variable_read_node11[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node11[:line]).to eql(15)
        expect(local_variable_read_node11[:fields].compact.size).to eq(2)
        expect(local_variable_read_node11[:fields].fetch(:variable)).to eql(m_definition.fetch(:id))
        expect(local_variable_read_node11[:fields].fetch(:type)).to eq(:"Proc[(Int32, k: Int32) -> Int32]")
        expect(populated_blocks(local_variable_read_node11)).to be_empty
        expect(call_call3[:blocks][:arguments][:reachable]).to be_nil
        expect(children(call_call3, :arguments).size).to eq(1)

        expect(argument_node10[:kind]).to eq(:argument)
        expect(argument_node10[:line]).to eql(15)
        expect(argument_node10[:fields].compact.size).to eq(1)
        expect(argument_node10[:fields].fetch(:parameter)).to eql(return_value7.fetch(:id))
        expect(populated_blocks(argument_node10).keys).to contain_exactly(:value)
        expect(argument_node10[:blocks][:value][:reachable]).to be_nil
        expect(children(argument_node10, :value).size).to eq(1)

        expect(integer_node5[:kind]).to eq(:integer)
        expect(integer_node5[:line]).to eql(15)
        expect(integer_node5[:fields].compact.size).to eq(1)
        expect(integer_node5[:fields].fetch(:value)).to eql(1)
        expect(populated_blocks(integer_node5)).to be_empty

        expect(write_o[:kind]).to eq(:write)
        expect(write_o[:line]).to eql(16)
        expect(write_o[:fields].compact).to be_empty
        expect(populated_blocks(write_o).keys).to contain_exactly(:target, :value)
        expect(write_o[:blocks][:target][:reachable]).to be_nil
        expect(children(write_o, :target).size).to eq(1)

        expect(local_variable_target_node6[:kind]).to eq(:local_variable_target)
        expect(local_variable_target_node6[:line]).to eql(16)
        expect(local_variable_target_node6[:fields].compact.size).to eq(1)
        expect(local_variable_target_node6[:fields].fetch(:variable)).to eql(o_definition.fetch(:id))
        expect(populated_blocks(local_variable_target_node6)).to be_empty
        expect(children(write_o, :value).size).to eq(1)

        expect(call_call4[:kind]).to eq(:call)
        expect(call_call4[:line]).to eql(16)
        expect(call_call4[:fields].compact.size).to eq(6)
        expect(call_call4[:fields].fetch(:name)).to eq(:call)
        expect(call_call4[:fields].fetch(:safe_navigation)).to be(false)
        expect(call_call4[:fields].fetch(:forwarding)).to be(false)
        expect(call_call4[:fields].fetch(:attribute_write)).to be(false)
        expect(call_call4[:fields].fetch(:callee)).to eql(call_method4.fetch(:id))
        expect(call_call4[:fields].fetch(:type)).to eq(:never)
        expect(populated_blocks(call_call4).keys).to contain_exactly(:receiver, :arguments)
        expect(call_call4[:blocks][:receiver][:reachable]).to be_nil
        expect(children(call_call4, :receiver).size).to eq(1)

        expect(local_variable_read_node12[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node12[:line]).to eql(16)
        expect(local_variable_read_node12[:fields].compact.size).to eq(2)
        expect(local_variable_read_node12[:fields].fetch(:variable)).to eql(m_definition.fetch(:id))
        expect(local_variable_read_node12[:fields].fetch(:type)).to eq(:"Proc[(Int32, k: Int32) -> Int32]")
        expect(populated_blocks(local_variable_read_node12)).to be_empty
        expect(call_call4[:blocks][:arguments][:reachable]).to be_nil
        expect(children(call_call4, :arguments).size).to eq(2)

        expect(argument_node11[:kind]).to eq(:argument)
        expect(argument_node11[:line]).to eql(16)
        expect(argument_node11[:fields].compact.size).to eq(1)
        expect(argument_node11[:fields].fetch(:parameter)).to eql(return_value9.fetch(:id))
        expect(populated_blocks(argument_node11).keys).to contain_exactly(:value)
        expect(argument_node11[:blocks][:value][:reachable]).to be_nil
        expect(children(argument_node11, :value).size).to eq(1)

        expect(integer_node6[:kind]).to eq(:integer)
        expect(integer_node6[:line]).to eql(16)
        expect(integer_node6[:fields].compact.size).to eq(1)
        expect(integer_node6[:fields].fetch(:value)).to eql(1)
        expect(populated_blocks(integer_node6)).to be_empty

        expect(argument_node12[:kind]).to eq(:argument)
        expect(argument_node12[:line]).to eql(16)
        expect(argument_node12[:fields].compact.size).to eq(1)
        expect(argument_node12[:fields].fetch(:parameter)).to eql(return_value10.fetch(:id))
        expect(populated_blocks(argument_node12).keys).to contain_exactly(:value)
        expect(argument_node12[:blocks][:value][:reachable]).to be_nil
        expect(children(argument_node12, :value).size).to eq(1)

        expect(integer_node7[:kind]).to eq(:integer)
        expect(integer_node7[:line]).to eql(16)
        expect(integer_node7[:fields].compact.size).to eq(1)
        expect(integer_node7[:fields].fetch(:value)).to eql(2)
        expect(populated_blocks(integer_node7)).to be_empty
      end
    end
  end
end
