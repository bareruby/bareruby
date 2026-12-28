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

    context "with raise exceptions of nothing, a message, a class, a class and a message, an exception and 1" do
      let(:source) { <<~RUBY }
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
        class Exception
          def initialize(message = nil) = nil
        end
        class StandardError < Exception
        end
        class RuntimeError < StandardError
        end
        class Foo < StandardError
        end
        def r0 = Primitive.raise_exception
        def r1 = Primitive.raise_exception("x")
        def r2 = Primitive.raise_exception(Foo)
        def r3 = Primitive.raise_exception(Foo, "x")
        def r4(e) = Primitive.raise_exception(e)
        def r5 = Primitive.raise_exception(1)
        r0
        r1
        r2
        r3
        r4(Foo.new)
        r5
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
      let(:exception_class) { statements.fetch(3) }
      let(:exception_class_scope) { children(exception_class, :body).fetch(0) }
      let(:initialize_method2) { children(exception_class_scope, :body).fetch(1) }
      let(:initialize_method3) { children(exception_class_scope, :body).fetch(0) }
      let(:initialize_method3_scope) { children(initialize_method3, :body).fetch(0) }
      let(:return_value3) { children(initialize_method3_scope, :variables).fetch(2) }
      let(:message_definition) { children(initialize_method3_scope, :variables).fetch(1) }
      let(:initialize_method2_scope) { children(initialize_method2, :body).fetch(0) }
      let(:return_value4) { children(initialize_method2_scope, :variables).fetch(2) }
      let(:message_definition2) { children(initialize_method2_scope, :variables).fetch(1) }
      let(:initialize_method4) { children(exception_class_scope, :body).fetch(2) }
      let(:initialize_method4_scope) { children(initialize_method4, :body).fetch(0) }
      let(:return_value5) { children(initialize_method4_scope, :variables).fetch(2) }
      let(:message_definition3) { children(initialize_method4_scope, :variables).fetch(1) }
      let(:r0_method) { statements.fetch(7) }
      let(:r0_method_scope) { children(r0_method, :body).fetch(0) }
      let(:return_value6) { children(r0_method_scope, :variables).fetch(1) }
      let(:r1_method) { statements.fetch(8) }
      let(:r1_method_scope) { children(r1_method, :body).fetch(0) }
      let(:return_value7) { children(r1_method_scope, :variables).fetch(1) }
      let(:r2_method) { statements.fetch(9) }
      let(:r2_method_scope) { children(r2_method, :body).fetch(0) }
      let(:return_value8) { children(r2_method_scope, :variables).fetch(1) }
      let(:r3_method) { statements.fetch(10) }
      let(:r3_method_scope) { children(r3_method, :body).fetch(0) }
      let(:return_value9) { children(r3_method_scope, :variables).fetch(1) }
      let(:r4_method) { statements.fetch(11) }
      let(:r4_method_scope) { children(r4_method, :body).fetch(0) }
      let(:return_value10) { children(r4_method_scope, :variables).fetch(2) }
      let(:e_definition) { children(r4_method_scope, :variables).fetch(1) }
      let(:r5_method) { statements.fetch(12) }
      let(:r5_method_scope) { children(r5_method, :body).fetch(0) }
      let(:return_value11) { children(r5_method_scope, :variables).fetch(1) }
      let(:object_class) { statements.fetch(1) }
      let(:standard_error_class) { statements.fetch(4) }
      let(:runtime_error_class) { statements.fetch(5) }
      let(:foo_class) { statements.fetch(6) }
      let(:r0_call) { statements.fetch(13) }
      let(:r1_call) { statements.fetch(14) }
      let(:r2_call) { statements.fetch(15) }
      let(:r3_call) { statements.fetch(16) }
      let(:r4_call) { statements.fetch(17) }
      let(:argument_node) { children(r4_call, :arguments).fetch(0) }
      let(:r5_call) { statements.fetch(18) }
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
      let(:constant_read_node4) { children(exception_class, :constant_path).fetch(0) }
      let(:variable_definition_node6) { children(exception_class_scope, :variables).fetch(0) }
      let(:parameter_node) { children(initialize_method3, :positional_parameters).fetch(0) }
      let(:nil_node) { children(parameter_node, :value).fetch(0) }
      let(:variable_definition_node7) { children(initialize_method3_scope, :variables).fetch(0) }
      let(:nil_node2) { children(initialize_method3_scope, :body).fetch(0) }
      let(:parameter_node2) { children(initialize_method2, :positional_parameters).fetch(0) }
      let(:nil_node3) { children(parameter_node2, :value).fetch(0) }
      let(:variable_definition_node8) { children(initialize_method2_scope, :variables).fetch(0) }
      let(:nil_node4) { children(initialize_method2_scope, :body).fetch(0) }
      let(:parameter_node3) { children(initialize_method4, :positional_parameters).fetch(0) }
      let(:nil_node5) { children(parameter_node3, :value).fetch(0) }
      let(:variable_definition_node9) { children(initialize_method4_scope, :variables).fetch(0) }
      let(:nil_node6) { children(initialize_method4_scope, :body).fetch(0) }
      let(:constant_read_node5) { children(standard_error_class, :constant_path).fetch(0) }
      let(:scope_node2) { children(standard_error_class, :body).fetch(0) }
      let(:variable_definition_node10) { children(scope_node2, :variables).fetch(0) }
      let(:constant_read_node6) { children(runtime_error_class, :constant_path).fetch(0) }
      let(:scope_node3) { children(runtime_error_class, :body).fetch(0) }
      let(:variable_definition_node11) { children(scope_node3, :variables).fetch(0) }
      let(:constant_read_node7) { children(foo_class, :constant_path).fetch(0) }
      let(:scope_node4) { children(foo_class, :body).fetch(0) }
      let(:variable_definition_node12) { children(scope_node4, :variables).fetch(0) }
      let(:variable_definition_node13) { children(r0_method_scope, :variables).fetch(0) }
      let(:raise_exception_node) { children(r0_method_scope, :body).fetch(0) }
      let(:variable_definition_node14) { children(r1_method_scope, :variables).fetch(0) }
      let(:raise_exception_node2) { children(r1_method_scope, :body).fetch(0) }
      let(:argument_node2) { children(raise_exception_node2, :arguments).fetch(0) }
      let(:string_node) { children(argument_node2, :value).fetch(0) }
      let(:variable_definition_node15) { children(r2_method_scope, :variables).fetch(0) }
      let(:raise_exception_node3) { children(r2_method_scope, :body).fetch(0) }
      let(:argument_node3) { children(raise_exception_node3, :arguments).fetch(0) }
      let(:constant_read_node8) { children(argument_node3, :value).fetch(0) }
      let(:variable_definition_node16) { children(r3_method_scope, :variables).fetch(0) }
      let(:raise_exception_node4) { children(r3_method_scope, :body).fetch(0) }
      let(:argument_node4) { children(raise_exception_node4, :arguments).fetch(0) }
      let(:constant_read_node9) { children(argument_node4, :value).fetch(0) }
      let(:argument_node5) { children(raise_exception_node4, :arguments).fetch(1) }
      let(:string_node2) { children(argument_node5, :value).fetch(0) }
      let(:parameter_node4) { children(r4_method, :positional_parameters).fetch(0) }
      let(:variable_definition_node17) { children(r4_method_scope, :variables).fetch(0) }
      let(:raise_exception_node5) { children(r4_method_scope, :body).fetch(0) }
      let(:argument_node6) { children(raise_exception_node5, :arguments).fetch(0) }
      let(:local_variable_read_node) { children(argument_node6, :value).fetch(0) }
      let(:variable_definition_node18) { children(r5_method_scope, :variables).fetch(0) }
      let(:raise_exception_node6) { children(r5_method_scope, :body).fetch(0) }
      let(:argument_node7) { children(raise_exception_node6, :arguments).fetch(0) }
      let(:integer_node) { children(argument_node7, :value).fetch(0) }
      let(:call_node) { children(argument_node, :value).fetch(0) }
      let(:constant_read_node10) { children(call_node, :receiver).fetch(0) }

      it do # rubocop:disable Metrics/BlockLength
        expect(variable_definitions.size).to eq(1)

        expect(self_definition[:kind]).to eq(:variable_definition)
        expect(self_definition[:line]).to be_nil
        expect(self_definition[:fields].compact.size).to eq(2)
        expect(self_definition[:fields].fetch(:name)).to eq(:self)
        expect(self_definition[:fields].fetch(:type)).to eq(:Object)
        expect(populated_blocks(self_definition)).to be_empty
        expect(statements.size).to eq(19)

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
        expect(variable_definition_node2[:fields].compact.size).to eq(1)
        expect(variable_definition_node2[:fields].fetch(:name)).to eq(:self)
        expect(populated_blocks(variable_definition_node2)).to be_empty

        expect(return_value[:kind]).to eq(:variable_definition)
        expect(return_value[:line]).to be_nil
        expect(return_value[:fields].compact).to be_empty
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
        expect(variable_definition_node5[:fields].fetch(:type)).to eq(:"#<Class:Foo>")
        expect(populated_blocks(variable_definition_node5)).to be_empty

        expect(return_value2[:kind]).to eq(:variable_definition)
        expect(return_value2[:line]).to be_nil
        expect(return_value2[:fields].compact.size).to eq(1)
        expect(return_value2[:fields].fetch(:type)).to eq(:Foo)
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
        expect(new_instance_node[:fields].fetch(:callee)).to eql(initialize_method2.fetch(:id))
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

        expect(exception_class[:kind]).to eq(:class)
        expect(exception_class[:line]).to eql(11)
        expect(exception_class[:fields].compact.size).to eq(1)
        expect(exception_class[:fields].fetch(:ancestors)).to eq(%i[Exception Object BasicObject])
        expect(populated_blocks(exception_class).keys).to contain_exactly(:constant_path, :body)
        expect(exception_class[:blocks][:constant_path][:reachable]).to be_nil
        expect(children(exception_class, :constant_path).size).to eq(1)

        expect(constant_read_node4[:kind]).to eq(:constant_read)
        expect(constant_read_node4[:line]).to eql(11)
        expect(constant_read_node4[:fields].compact.size).to eq(2)
        expect(constant_read_node4[:fields].fetch(:name)).to eq(:Exception)
        expect(constant_read_node4[:fields].fetch(:qualified)).to be(false)
        expect(populated_blocks(constant_read_node4)).to be_empty
        expect(children(exception_class, :body).size).to eq(1)

        expect(exception_class_scope[:kind]).to eq(:scope)
        expect(exception_class_scope[:line]).to eql(11)
        expect(exception_class_scope[:fields].compact).to be_empty
        expect(populated_blocks(exception_class_scope).keys).to contain_exactly(:variables, :body)
        expect(exception_class_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(exception_class_scope, :variables).size).to eq(1)

        expect(variable_definition_node6[:kind]).to eq(:variable_definition)
        expect(variable_definition_node6[:line]).to be_nil
        expect(variable_definition_node6[:fields].compact.size).to eq(2)
        expect(variable_definition_node6[:fields].fetch(:name)).to eq(:self)
        expect(variable_definition_node6[:fields].fetch(:type)).to eq(:"#<Class:Exception>")
        expect(populated_blocks(variable_definition_node6)).to be_empty
        expect(children(exception_class_scope, :body).size).to eq(4)

        expect(initialize_method3[:kind]).to eq(:method_definition)
        expect(initialize_method3[:line]).to eql(12)
        expect(initialize_method3[:fields].compact.size).to eq(4)
        expect(initialize_method3[:fields].fetch(:name)).to eq(:initialize)
        expect(initialize_method3[:fields].fetch(:kind)).to eq(:def)
        expect(initialize_method3[:fields].fetch(:forwarding)).to be(false)
        expect(initialize_method3[:fields].fetch(:return_variable)).to eql(return_value3.fetch(:id))
        expect(populated_blocks(initialize_method3).keys).to contain_exactly(:positional_parameters, :body)
        expect(initialize_method3[:blocks][:positional_parameters][:reachable]).to be_nil
        expect(children(initialize_method3, :positional_parameters).size).to eq(1)

        expect(parameter_node[:kind]).to eq(:parameter)
        expect(parameter_node[:line]).to eql(12)
        expect(parameter_node[:fields].compact.size).to eq(1)
        expect(parameter_node[:fields].fetch(:variable)).to eql(message_definition.fetch(:id))
        expect(populated_blocks(parameter_node).keys).to contain_exactly(:value)
        expect(parameter_node[:blocks][:value][:reachable]).to be_nil
        expect(children(parameter_node, :value).size).to eq(1)

        expect(nil_node[:kind]).to eq(:nil)
        expect(nil_node[:line]).to eql(12)
        expect(nil_node[:fields].compact).to be_empty
        expect(populated_blocks(nil_node)).to be_empty
        expect(initialize_method3[:blocks][:body][:reachable]).to be_nil
        expect(children(initialize_method3, :body).size).to eq(1)

        expect(initialize_method3_scope[:kind]).to eq(:scope)
        expect(initialize_method3_scope[:line]).to eql(12)
        expect(initialize_method3_scope[:fields].compact).to be_empty
        expect(populated_blocks(initialize_method3_scope).keys).to contain_exactly(:variables, :body)
        expect(initialize_method3_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(initialize_method3_scope, :variables).size).to eq(3)

        expect(variable_definition_node7[:kind]).to eq(:variable_definition)
        expect(variable_definition_node7[:line]).to be_nil
        expect(variable_definition_node7[:fields].compact.size).to eq(2)
        expect(variable_definition_node7[:fields].fetch(:name)).to eq(:self)
        expect(variable_definition_node7[:fields].fetch(:type)).to eq(:RuntimeError)
        expect(populated_blocks(variable_definition_node7)).to be_empty

        expect(message_definition[:kind]).to eq(:variable_definition)
        expect(message_definition[:line]).to be_nil
        expect(message_definition[:fields].compact.size).to eq(2)
        expect(message_definition[:fields].fetch(:name)).to eq(:message)
        expect(message_definition[:fields].fetch(:type)).to eq(:String)
        expect(populated_blocks(message_definition)).to be_empty

        expect(return_value3[:kind]).to eq(:variable_definition)
        expect(return_value3[:line]).to be_nil
        expect(return_value3[:fields].compact.size).to eq(1)
        expect(return_value3[:fields].fetch(:type)).to eq(:nil)
        expect(populated_blocks(return_value3)).to be_empty
        expect(initialize_method3_scope[:blocks][:body][:reachable]).to be_nil
        expect(children(initialize_method3_scope, :body).size).to eq(1)

        expect(nil_node2[:kind]).to eq(:nil)
        expect(nil_node2[:line]).to eql(12)
        expect(nil_node2[:fields].compact).to be_empty
        expect(populated_blocks(nil_node2)).to be_empty

        expect(initialize_method2[:kind]).to eq(:method_definition)
        expect(initialize_method2[:line]).to eql(12)
        expect(initialize_method2[:fields].compact.size).to eq(4)
        expect(initialize_method2[:fields].fetch(:name)).to eq(:initialize)
        expect(initialize_method2[:fields].fetch(:kind)).to eq(:def)
        expect(initialize_method2[:fields].fetch(:forwarding)).to be(false)
        expect(initialize_method2[:fields].fetch(:return_variable)).to eql(return_value4.fetch(:id))
        expect(populated_blocks(initialize_method2).keys).to contain_exactly(:positional_parameters, :body)
        expect(initialize_method2[:blocks][:positional_parameters][:reachable]).to be_nil
        expect(children(initialize_method2, :positional_parameters).size).to eq(1)

        expect(parameter_node2[:kind]).to eq(:parameter)
        expect(parameter_node2[:line]).to eql(12)
        expect(parameter_node2[:fields].compact.size).to eq(1)
        expect(parameter_node2[:fields].fetch(:variable)).to eql(message_definition2.fetch(:id))
        expect(populated_blocks(parameter_node2).keys).to contain_exactly(:value)
        expect(parameter_node2[:blocks][:value][:reachable]).to be_nil
        expect(children(parameter_node2, :value).size).to eq(1)

        expect(nil_node3[:kind]).to eq(:nil)
        expect(nil_node3[:line]).to eql(12)
        expect(nil_node3[:fields].compact).to be_empty
        expect(populated_blocks(nil_node3)).to be_empty
        expect(initialize_method2[:blocks][:body][:reachable]).to be_nil
        expect(children(initialize_method2, :body).size).to eq(1)

        expect(initialize_method2_scope[:kind]).to eq(:scope)
        expect(initialize_method2_scope[:line]).to eql(12)
        expect(initialize_method2_scope[:fields].compact).to be_empty
        expect(populated_blocks(initialize_method2_scope).keys).to contain_exactly(:variables, :body)
        expect(initialize_method2_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(initialize_method2_scope, :variables).size).to eq(3)

        expect(variable_definition_node8[:kind]).to eq(:variable_definition)
        expect(variable_definition_node8[:line]).to be_nil
        expect(variable_definition_node8[:fields].compact.size).to eq(2)
        expect(variable_definition_node8[:fields].fetch(:name)).to eq(:self)
        expect(variable_definition_node8[:fields].fetch(:type)).to eq(:Foo)
        expect(populated_blocks(variable_definition_node8)).to be_empty

        expect(message_definition2[:kind]).to eq(:variable_definition)
        expect(message_definition2[:line]).to be_nil
        expect(message_definition2[:fields].compact.size).to eq(2)
        expect(message_definition2[:fields].fetch(:name)).to eq(:message)
        expect(message_definition2[:fields].fetch(:type)).to eq(:nil)
        expect(populated_blocks(message_definition2)).to be_empty

        expect(return_value4[:kind]).to eq(:variable_definition)
        expect(return_value4[:line]).to be_nil
        expect(return_value4[:fields].compact.size).to eq(1)
        expect(return_value4[:fields].fetch(:type)).to eq(:nil)
        expect(populated_blocks(return_value4)).to be_empty
        expect(initialize_method2_scope[:blocks][:body][:reachable]).to be_nil
        expect(children(initialize_method2_scope, :body).size).to eq(1)

        expect(nil_node4[:kind]).to eq(:nil)
        expect(nil_node4[:line]).to eql(12)
        expect(nil_node4[:fields].compact).to be_empty
        expect(populated_blocks(nil_node4)).to be_empty

        expect(initialize_method4[:kind]).to eq(:method_definition)
        expect(initialize_method4[:line]).to eql(12)
        expect(initialize_method4[:fields].compact.size).to eq(4)
        expect(initialize_method4[:fields].fetch(:name)).to eq(:initialize)
        expect(initialize_method4[:fields].fetch(:kind)).to eq(:def)
        expect(initialize_method4[:fields].fetch(:forwarding)).to be(false)
        expect(initialize_method4[:fields].fetch(:return_variable)).to eql(return_value5.fetch(:id))
        expect(populated_blocks(initialize_method4).keys).to contain_exactly(:positional_parameters, :body)
        expect(initialize_method4[:blocks][:positional_parameters][:reachable]).to be_nil
        expect(children(initialize_method4, :positional_parameters).size).to eq(1)

        expect(parameter_node3[:kind]).to eq(:parameter)
        expect(parameter_node3[:line]).to eql(12)
        expect(parameter_node3[:fields].compact.size).to eq(1)
        expect(parameter_node3[:fields].fetch(:variable)).to eql(message_definition3.fetch(:id))
        expect(populated_blocks(parameter_node3).keys).to contain_exactly(:value)
        expect(parameter_node3[:blocks][:value][:reachable]).to be_nil
        expect(children(parameter_node3, :value).size).to eq(1)

        expect(nil_node5[:kind]).to eq(:nil)
        expect(nil_node5[:line]).to eql(12)
        expect(nil_node5[:fields].compact).to be_empty
        expect(populated_blocks(nil_node5)).to be_empty
        expect(initialize_method4[:blocks][:body][:reachable]).to be_nil
        expect(children(initialize_method4, :body).size).to eq(1)

        expect(initialize_method4_scope[:kind]).to eq(:scope)
        expect(initialize_method4_scope[:line]).to eql(12)
        expect(initialize_method4_scope[:fields].compact).to be_empty
        expect(populated_blocks(initialize_method4_scope).keys).to contain_exactly(:variables, :body)
        expect(initialize_method4_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(initialize_method4_scope, :variables).size).to eq(3)

        expect(variable_definition_node9[:kind]).to eq(:variable_definition)
        expect(variable_definition_node9[:line]).to be_nil
        expect(variable_definition_node9[:fields].compact.size).to eq(2)
        expect(variable_definition_node9[:fields].fetch(:name)).to eq(:self)
        expect(variable_definition_node9[:fields].fetch(:type)).to eq(:Foo)
        expect(populated_blocks(variable_definition_node9)).to be_empty

        expect(message_definition3[:kind]).to eq(:variable_definition)
        expect(message_definition3[:line]).to be_nil
        expect(message_definition3[:fields].compact.size).to eq(2)
        expect(message_definition3[:fields].fetch(:name)).to eq(:message)
        expect(message_definition3[:fields].fetch(:type)).to eq(:String)
        expect(populated_blocks(message_definition3)).to be_empty

        expect(return_value5[:kind]).to eq(:variable_definition)
        expect(return_value5[:line]).to be_nil
        expect(return_value5[:fields].compact.size).to eq(1)
        expect(return_value5[:fields].fetch(:type)).to eq(:nil)
        expect(populated_blocks(return_value5)).to be_empty
        expect(initialize_method4_scope[:blocks][:body][:reachable]).to be_nil
        expect(children(initialize_method4_scope, :body).size).to eq(1)

        expect(nil_node6[:kind]).to eq(:nil)
        expect(nil_node6[:line]).to eql(12)
        expect(nil_node6[:fields].compact).to be_empty
        expect(populated_blocks(nil_node6)).to be_empty

        expect(standard_error_class[:kind]).to eq(:class)
        expect(standard_error_class[:line]).to eql(14)
        expect(standard_error_class[:fields].compact.size).to eq(2)
        expect(standard_error_class[:fields].fetch(:type)).to eq(:nil)
        expect(standard_error_class[:fields].fetch(:ancestors)).to eq(%i[StandardError Exception Object BasicObject])
        expect(populated_blocks(standard_error_class).keys).to contain_exactly(:constant_path, :body)
        expect(standard_error_class[:blocks][:constant_path][:reachable]).to be_nil
        expect(children(standard_error_class, :constant_path).size).to eq(1)

        expect(constant_read_node5[:kind]).to eq(:constant_read)
        expect(constant_read_node5[:line]).to eql(14)
        expect(constant_read_node5[:fields].compact.size).to eq(2)
        expect(constant_read_node5[:fields].fetch(:name)).to eq(:StandardError)
        expect(constant_read_node5[:fields].fetch(:qualified)).to be(false)
        expect(populated_blocks(constant_read_node5)).to be_empty
        expect(standard_error_class[:blocks][:body][:reachable]).to be_nil
        expect(children(standard_error_class, :body).size).to eq(1)

        expect(scope_node2[:kind]).to eq(:scope)
        expect(scope_node2[:line]).to eql(14)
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

        expect(runtime_error_class[:kind]).to eq(:class)
        expect(runtime_error_class[:line]).to eql(16)
        expect(runtime_error_class[:fields].compact.size).to eq(2)
        expect(runtime_error_class[:fields].fetch(:type)).to eq(:nil)
        expect(runtime_error_class[:fields].fetch(:ancestors)).to eq(%i[RuntimeError StandardError Exception Object
                                                                        BasicObject])
        expect(populated_blocks(runtime_error_class).keys).to contain_exactly(:constant_path, :body)
        expect(runtime_error_class[:blocks][:constant_path][:reachable]).to be_nil
        expect(children(runtime_error_class, :constant_path).size).to eq(1)

        expect(constant_read_node6[:kind]).to eq(:constant_read)
        expect(constant_read_node6[:line]).to eql(16)
        expect(constant_read_node6[:fields].compact.size).to eq(2)
        expect(constant_read_node6[:fields].fetch(:name)).to eq(:RuntimeError)
        expect(constant_read_node6[:fields].fetch(:qualified)).to be(false)
        expect(populated_blocks(constant_read_node6)).to be_empty
        expect(runtime_error_class[:blocks][:body][:reachable]).to be_nil
        expect(children(runtime_error_class, :body).size).to eq(1)

        expect(scope_node3[:kind]).to eq(:scope)
        expect(scope_node3[:line]).to eql(16)
        expect(scope_node3[:fields].compact).to be_empty
        expect(populated_blocks(scope_node3).keys).to contain_exactly(:variables)
        expect(scope_node3[:blocks][:variables][:reachable]).to be_nil
        expect(children(scope_node3, :variables).size).to eq(1)

        expect(variable_definition_node11[:kind]).to eq(:variable_definition)
        expect(variable_definition_node11[:line]).to be_nil
        expect(variable_definition_node11[:fields].compact.size).to eq(2)
        expect(variable_definition_node11[:fields].fetch(:name)).to eq(:self)
        expect(variable_definition_node11[:fields].fetch(:type)).to eq(:"#<Class:RuntimeError>")
        expect(populated_blocks(variable_definition_node11)).to be_empty

        expect(foo_class[:kind]).to eq(:class)
        expect(foo_class[:line]).to eql(18)
        expect(foo_class[:fields].compact.size).to eq(2)
        expect(foo_class[:fields].fetch(:type)).to eq(:nil)
        expect(foo_class[:fields].fetch(:ancestors)).to eq(%i[Foo StandardError Exception Object BasicObject])
        expect(populated_blocks(foo_class).keys).to contain_exactly(:constant_path, :body)
        expect(foo_class[:blocks][:constant_path][:reachable]).to be_nil
        expect(children(foo_class, :constant_path).size).to eq(1)

        expect(constant_read_node7[:kind]).to eq(:constant_read)
        expect(constant_read_node7[:line]).to eql(18)
        expect(constant_read_node7[:fields].compact.size).to eq(2)
        expect(constant_read_node7[:fields].fetch(:name)).to eq(:Foo)
        expect(constant_read_node7[:fields].fetch(:qualified)).to be(false)
        expect(populated_blocks(constant_read_node7)).to be_empty
        expect(foo_class[:blocks][:body][:reachable]).to be_nil
        expect(children(foo_class, :body).size).to eq(1)

        expect(scope_node4[:kind]).to eq(:scope)
        expect(scope_node4[:line]).to eql(18)
        expect(scope_node4[:fields].compact).to be_empty
        expect(populated_blocks(scope_node4).keys).to contain_exactly(:variables)
        expect(scope_node4[:blocks][:variables][:reachable]).to be_nil
        expect(children(scope_node4, :variables).size).to eq(1)

        expect(variable_definition_node12[:kind]).to eq(:variable_definition)
        expect(variable_definition_node12[:line]).to be_nil
        expect(variable_definition_node12[:fields].compact.size).to eq(2)
        expect(variable_definition_node12[:fields].fetch(:name)).to eq(:self)
        expect(variable_definition_node12[:fields].fetch(:type)).to eq(:"#<Class:Foo>")
        expect(populated_blocks(variable_definition_node12)).to be_empty

        expect(r0_method[:kind]).to eq(:method_definition)
        expect(r0_method[:line]).to eql(20)
        expect(r0_method[:fields].compact.size).to eq(4)
        expect(r0_method[:fields].fetch(:name)).to eq(:r0)
        expect(r0_method[:fields].fetch(:kind)).to eq(:def)
        expect(r0_method[:fields].fetch(:forwarding)).to be(false)
        expect(r0_method[:fields].fetch(:return_variable)).to eql(return_value6.fetch(:id))
        expect(populated_blocks(r0_method).keys).to contain_exactly(:body)
        expect(r0_method[:blocks][:body][:reachable]).to be_nil
        expect(children(r0_method, :body).size).to eq(1)

        expect(r0_method_scope[:kind]).to eq(:scope)
        expect(r0_method_scope[:line]).to eql(20)
        expect(r0_method_scope[:fields].compact).to be_empty
        expect(populated_blocks(r0_method_scope).keys).to contain_exactly(:variables, :body)
        expect(r0_method_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(r0_method_scope, :variables).size).to eq(2)

        expect(variable_definition_node13[:kind]).to eq(:variable_definition)
        expect(variable_definition_node13[:line]).to be_nil
        expect(variable_definition_node13[:fields].compact.size).to eq(2)
        expect(variable_definition_node13[:fields].fetch(:name)).to eq(:self)
        expect(variable_definition_node13[:fields].fetch(:type)).to eq(:Object)
        expect(populated_blocks(variable_definition_node13)).to be_empty

        expect(return_value6[:kind]).to eq(:variable_definition)
        expect(return_value6[:line]).to be_nil
        expect(return_value6[:fields].compact.size).to eq(1)
        expect(return_value6[:fields].fetch(:type)).to eq(:never)
        expect(populated_blocks(return_value6)).to be_empty
        expect(r0_method_scope[:blocks][:body][:reachable]).to be_nil
        expect(children(r0_method_scope, :body).size).to eq(1)

        expect(raise_exception_node[:kind]).to eq(:raise_exception)
        expect(raise_exception_node[:line]).to eql(20)
        expect(raise_exception_node[:fields].compact.size).to eq(1)
        expect(raise_exception_node[:fields].fetch(:forwarding)).to be(false)
        expect(populated_blocks(raise_exception_node).keys).to contain_exactly(:failures)

        expect(r1_method[:kind]).to eq(:method_definition)
        expect(r1_method[:line]).to eql(21)
        expect(r1_method[:fields].compact.size).to eq(4)
        expect(r1_method[:fields].fetch(:name)).to eq(:r1)
        expect(r1_method[:fields].fetch(:kind)).to eq(:def)
        expect(r1_method[:fields].fetch(:forwarding)).to be(false)
        expect(r1_method[:fields].fetch(:return_variable)).to eql(return_value7.fetch(:id))
        expect(populated_blocks(r1_method).keys).to contain_exactly(:body)
        expect(r1_method[:blocks][:body][:reachable]).to be_nil
        expect(children(r1_method, :body).size).to eq(1)

        expect(r1_method_scope[:kind]).to eq(:scope)
        expect(r1_method_scope[:line]).to eql(21)
        expect(r1_method_scope[:fields].compact).to be_empty
        expect(populated_blocks(r1_method_scope).keys).to contain_exactly(:variables, :body)
        expect(r1_method_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(r1_method_scope, :variables).size).to eq(2)

        expect(variable_definition_node14[:kind]).to eq(:variable_definition)
        expect(variable_definition_node14[:line]).to be_nil
        expect(variable_definition_node14[:fields].compact.size).to eq(2)
        expect(variable_definition_node14[:fields].fetch(:name)).to eq(:self)
        expect(variable_definition_node14[:fields].fetch(:type)).to eq(:Object)
        expect(populated_blocks(variable_definition_node14)).to be_empty

        expect(return_value7[:kind]).to eq(:variable_definition)
        expect(return_value7[:line]).to be_nil
        expect(return_value7[:fields].compact.size).to eq(1)
        expect(return_value7[:fields].fetch(:type)).to eq(:never)
        expect(populated_blocks(return_value7)).to be_empty
        expect(r1_method_scope[:blocks][:body][:reachable]).to be_nil
        expect(children(r1_method_scope, :body).size).to eq(1)

        expect(raise_exception_node2[:kind]).to eq(:raise_exception)
        expect(raise_exception_node2[:line]).to eql(21)
        expect(raise_exception_node2[:fields].compact.size).to eq(3)
        expect(raise_exception_node2[:fields].fetch(:forwarding)).to be(false)
        expect(raise_exception_node2[:fields].fetch(:exception_class)).to eq(:RuntimeError)
        expect(raise_exception_node2[:fields].fetch(:callee)).to eql(initialize_method3.fetch(:id))
        expect(populated_blocks(raise_exception_node2).keys).to contain_exactly(:arguments)
        expect(raise_exception_node2[:blocks][:arguments][:reachable]).to be_nil
        expect(children(raise_exception_node2, :arguments).size).to eq(1)

        expect(argument_node2[:kind]).to eq(:argument)
        expect(argument_node2[:line]).to eql(21)
        expect(argument_node2[:fields].compact.size).to eq(1)
        expect(argument_node2[:fields].fetch(:parameter)).to eql(message_definition.fetch(:id))
        expect(populated_blocks(argument_node2).keys).to contain_exactly(:value)
        expect(argument_node2[:blocks][:value][:reachable]).to be_nil
        expect(children(argument_node2, :value).size).to eq(1)

        expect(string_node[:kind]).to eq(:string)
        expect(string_node[:line]).to eql(21)
        expect(string_node[:fields].compact.size).to eq(1)
        expect(string_node[:fields].fetch(:value)).to eq("x")
        expect(populated_blocks(string_node)).to be_empty

        expect(r2_method[:kind]).to eq(:method_definition)
        expect(r2_method[:line]).to eql(22)
        expect(r2_method[:fields].compact.size).to eq(4)
        expect(r2_method[:fields].fetch(:name)).to eq(:r2)
        expect(r2_method[:fields].fetch(:kind)).to eq(:def)
        expect(r2_method[:fields].fetch(:forwarding)).to be(false)
        expect(r2_method[:fields].fetch(:return_variable)).to eql(return_value8.fetch(:id))
        expect(populated_blocks(r2_method).keys).to contain_exactly(:body)
        expect(children(r2_method, :body).size).to eq(1)

        expect(r2_method_scope[:kind]).to eq(:scope)
        expect(r2_method_scope[:line]).to eql(22)
        expect(r2_method_scope[:fields].compact).to be_empty
        expect(populated_blocks(r2_method_scope).keys).to contain_exactly(:variables, :body)
        expect(r2_method_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(r2_method_scope, :variables).size).to eq(2)

        expect(variable_definition_node15[:kind]).to eq(:variable_definition)
        expect(variable_definition_node15[:line]).to be_nil
        expect(variable_definition_node15[:fields].compact.size).to eq(2)
        expect(variable_definition_node15[:fields].fetch(:name)).to eq(:self)
        expect(variable_definition_node15[:fields].fetch(:type)).to eq(:Object)
        expect(populated_blocks(variable_definition_node15)).to be_empty

        expect(return_value8[:kind]).to eq(:variable_definition)
        expect(return_value8[:line]).to be_nil
        expect(return_value8[:fields].compact.size).to eq(1)
        expect(return_value8[:fields].fetch(:type)).to eq(:never)
        expect(populated_blocks(return_value8)).to be_empty
        expect(r2_method_scope[:blocks][:body][:reachable]).to be_nil
        expect(children(r2_method_scope, :body).size).to eq(1)

        expect(raise_exception_node3[:kind]).to eq(:raise_exception)
        expect(raise_exception_node3[:line]).to eql(22)
        expect(raise_exception_node3[:fields].compact.size).to eq(3)
        expect(raise_exception_node3[:fields].fetch(:forwarding)).to be(false)
        expect(raise_exception_node3[:fields].fetch(:exception_class)).to eq(:Foo)
        expect(raise_exception_node3[:fields].fetch(:callee)).to eql(initialize_method2.fetch(:id))
        expect(populated_blocks(raise_exception_node3).keys).to contain_exactly(:arguments)
        expect(raise_exception_node3[:blocks][:arguments][:reachable]).to be_nil
        expect(children(raise_exception_node3, :arguments).size).to eq(1)

        expect(argument_node3[:kind]).to eq(:argument)
        expect(argument_node3[:line]).to eql(22)
        expect(argument_node3[:fields].compact).to be_empty
        expect(populated_blocks(argument_node3).keys).to contain_exactly(:value)
        expect(argument_node3[:blocks][:value][:reachable]).to be_nil
        expect(children(argument_node3, :value).size).to eq(1)

        expect(constant_read_node8[:kind]).to eq(:constant_read)
        expect(constant_read_node8[:line]).to eql(22)
        expect(constant_read_node8[:fields].compact.size).to eq(4)
        expect(constant_read_node8[:fields].fetch(:name)).to eq(:Foo)
        expect(constant_read_node8[:fields].fetch(:qualified)).to be(false)
        expect(constant_read_node8[:fields].fetch(:type)).to eq(:"#<Class:Foo>")
        expect(constant_read_node8[:fields].fetch(:owners)).to match([:Object])
        expect(populated_blocks(constant_read_node8)).to be_empty

        expect(r3_method[:kind]).to eq(:method_definition)
        expect(r3_method[:line]).to eql(23)
        expect(r3_method[:fields].compact.size).to eq(4)
        expect(r3_method[:fields].fetch(:name)).to eq(:r3)
        expect(r3_method[:fields].fetch(:kind)).to eq(:def)
        expect(r3_method[:fields].fetch(:forwarding)).to be(false)
        expect(r3_method[:fields].fetch(:return_variable)).to eql(return_value9.fetch(:id))
        expect(populated_blocks(r3_method).keys).to contain_exactly(:body)
        expect(children(r3_method, :body).size).to eq(1)

        expect(r3_method_scope[:kind]).to eq(:scope)
        expect(r3_method_scope[:line]).to eql(23)
        expect(r3_method_scope[:fields].compact).to be_empty
        expect(populated_blocks(r3_method_scope).keys).to contain_exactly(:variables, :body)
        expect(r3_method_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(r3_method_scope, :variables).size).to eq(2)

        expect(variable_definition_node16[:kind]).to eq(:variable_definition)
        expect(variable_definition_node16[:line]).to be_nil
        expect(variable_definition_node16[:fields].compact.size).to eq(2)
        expect(variable_definition_node16[:fields].fetch(:name)).to eq(:self)
        expect(variable_definition_node16[:fields].fetch(:type)).to eq(:Object)
        expect(populated_blocks(variable_definition_node16)).to be_empty

        expect(return_value9[:kind]).to eq(:variable_definition)
        expect(return_value9[:line]).to be_nil
        expect(return_value9[:fields].compact.size).to eq(1)
        expect(return_value9[:fields].fetch(:type)).to eq(:never)
        expect(populated_blocks(return_value9)).to be_empty
        expect(children(r3_method_scope, :body).size).to eq(1)

        expect(raise_exception_node4[:kind]).to eq(:raise_exception)
        expect(raise_exception_node4[:line]).to eql(23)
        expect(raise_exception_node4[:fields].compact.size).to eq(3)
        expect(raise_exception_node4[:fields].fetch(:forwarding)).to be(false)
        expect(raise_exception_node4[:fields].fetch(:exception_class)).to eq(:Foo)
        expect(raise_exception_node4[:fields].fetch(:callee)).to eql(initialize_method4.fetch(:id))
        expect(populated_blocks(raise_exception_node4).keys).to contain_exactly(:arguments)
        expect(raise_exception_node4[:blocks][:arguments][:reachable]).to be_nil
        expect(children(raise_exception_node4, :arguments).size).to eq(2)

        expect(argument_node4[:kind]).to eq(:argument)
        expect(argument_node4[:line]).to eql(23)
        expect(argument_node4[:fields].compact).to be_empty
        expect(populated_blocks(argument_node4).keys).to contain_exactly(:value)
        expect(argument_node4[:blocks][:value][:reachable]).to be_nil
        expect(children(argument_node4, :value).size).to eq(1)

        expect(constant_read_node9[:kind]).to eq(:constant_read)
        expect(constant_read_node9[:line]).to eql(23)
        expect(constant_read_node9[:fields].compact.size).to eq(4)
        expect(constant_read_node9[:fields].fetch(:name)).to eq(:Foo)
        expect(constant_read_node9[:fields].fetch(:qualified)).to be(false)
        expect(constant_read_node9[:fields].fetch(:type)).to eq(:"#<Class:Foo>")
        expect(constant_read_node9[:fields].fetch(:owners)).to match([:Object])
        expect(populated_blocks(constant_read_node9)).to be_empty

        expect(argument_node5[:kind]).to eq(:argument)
        expect(argument_node5[:line]).to eql(23)
        expect(argument_node5[:fields].compact.size).to eq(1)
        expect(argument_node5[:fields].fetch(:parameter)).to eql(message_definition3.fetch(:id))
        expect(populated_blocks(argument_node5).keys).to contain_exactly(:value)
        expect(argument_node5[:blocks][:value][:reachable]).to be_nil
        expect(children(argument_node5, :value).size).to eq(1)

        expect(string_node2[:kind]).to eq(:string)
        expect(string_node2[:line]).to eql(23)
        expect(string_node2[:fields].compact.size).to eq(1)
        expect(string_node2[:fields].fetch(:value)).to eq("x")
        expect(populated_blocks(string_node2)).to be_empty

        expect(r4_method[:kind]).to eq(:method_definition)
        expect(r4_method[:line]).to eql(24)
        expect(r4_method[:fields].compact.size).to eq(4)
        expect(r4_method[:fields].fetch(:name)).to eq(:r4)
        expect(r4_method[:fields].fetch(:kind)).to eq(:def)
        expect(r4_method[:fields].fetch(:forwarding)).to be(false)
        expect(r4_method[:fields].fetch(:return_variable)).to eql(return_value10.fetch(:id))
        expect(populated_blocks(r4_method).keys).to contain_exactly(:positional_parameters, :body)
        expect(r4_method[:blocks][:positional_parameters][:reachable]).to be_nil
        expect(children(r4_method, :positional_parameters).size).to eq(1)

        expect(parameter_node4[:kind]).to eq(:parameter)
        expect(parameter_node4[:line]).to eql(24)
        expect(parameter_node4[:fields].compact.size).to eq(1)
        expect(parameter_node4[:fields].fetch(:variable)).to eql(e_definition.fetch(:id))
        expect(populated_blocks(parameter_node4)).to be_empty
        expect(children(r4_method, :body).size).to eq(1)

        expect(r4_method_scope[:kind]).to eq(:scope)
        expect(r4_method_scope[:line]).to eql(24)
        expect(r4_method_scope[:fields].compact).to be_empty
        expect(populated_blocks(r4_method_scope).keys).to contain_exactly(:variables, :body)
        expect(r4_method_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(r4_method_scope, :variables).size).to eq(3)

        expect(variable_definition_node17[:kind]).to eq(:variable_definition)
        expect(variable_definition_node17[:line]).to be_nil
        expect(variable_definition_node17[:fields].compact.size).to eq(2)
        expect(variable_definition_node17[:fields].fetch(:name)).to eq(:self)
        expect(variable_definition_node17[:fields].fetch(:type)).to eq(:Object)
        expect(populated_blocks(variable_definition_node17)).to be_empty

        expect(e_definition[:kind]).to eq(:variable_definition)
        expect(e_definition[:line]).to be_nil
        expect(e_definition[:fields].compact.size).to eq(2)
        expect(e_definition[:fields].fetch(:name)).to eq(:e)
        expect(e_definition[:fields].fetch(:type)).to eq(:Foo)
        expect(populated_blocks(e_definition)).to be_empty

        expect(return_value10[:kind]).to eq(:variable_definition)
        expect(return_value10[:line]).to be_nil
        expect(return_value10[:fields].compact.size).to eq(1)
        expect(return_value10[:fields].fetch(:type)).to eq(:never)
        expect(populated_blocks(return_value10)).to be_empty
        expect(r4_method_scope[:blocks][:body][:reachable]).to be_nil
        expect(children(r4_method_scope, :body).size).to eq(1)

        expect(raise_exception_node5[:kind]).to eq(:raise_exception)
        expect(raise_exception_node5[:line]).to eql(24)
        expect(raise_exception_node5[:fields].compact.size).to eq(1)
        expect(raise_exception_node5[:fields].fetch(:forwarding)).to be(false)
        expect(populated_blocks(raise_exception_node5).keys).to contain_exactly(:arguments)
        expect(raise_exception_node5[:blocks][:arguments][:reachable]).to be_nil
        expect(children(raise_exception_node5, :arguments).size).to eq(1)

        expect(argument_node6[:kind]).to eq(:argument)
        expect(argument_node6[:line]).to eql(24)
        expect(argument_node6[:fields].compact).to be_empty
        expect(populated_blocks(argument_node6).keys).to contain_exactly(:value)
        expect(argument_node6[:blocks][:value][:reachable]).to be_nil
        expect(children(argument_node6, :value).size).to eq(1)

        expect(local_variable_read_node[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node[:line]).to eql(24)
        expect(local_variable_read_node[:fields].compact.size).to eq(2)
        expect(local_variable_read_node[:fields].fetch(:variable)).to eql(e_definition.fetch(:id))
        expect(local_variable_read_node[:fields].fetch(:type)).to eq(:Foo)
        expect(populated_blocks(local_variable_read_node)).to be_empty

        expect(r5_method[:kind]).to eq(:method_definition)
        expect(r5_method[:line]).to eql(25)
        expect(r5_method[:fields].compact.size).to eq(4)
        expect(r5_method[:fields].fetch(:name)).to eq(:r5)
        expect(r5_method[:fields].fetch(:kind)).to eq(:def)
        expect(r5_method[:fields].fetch(:forwarding)).to be(false)
        expect(r5_method[:fields].fetch(:return_variable)).to eql(return_value11.fetch(:id))
        expect(populated_blocks(r5_method).keys).to contain_exactly(:body)
        expect(r5_method[:blocks][:body][:reachable]).to be_nil
        expect(children(r5_method, :body).size).to eq(1)

        expect(r5_method_scope[:kind]).to eq(:scope)
        expect(r5_method_scope[:line]).to eql(25)
        expect(r5_method_scope[:fields].compact).to be_empty
        expect(populated_blocks(r5_method_scope).keys).to contain_exactly(:variables, :body)
        expect(r5_method_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(r5_method_scope, :variables).size).to eq(2)

        expect(variable_definition_node18[:kind]).to eq(:variable_definition)
        expect(variable_definition_node18[:line]).to be_nil
        expect(variable_definition_node18[:fields].compact.size).to eq(2)
        expect(variable_definition_node18[:fields].fetch(:name)).to eq(:self)
        expect(variable_definition_node18[:fields].fetch(:type)).to eq(:Object)
        expect(populated_blocks(variable_definition_node18)).to be_empty

        expect(return_value11[:kind]).to eq(:variable_definition)
        expect(return_value11[:line]).to be_nil
        expect(return_value11[:fields].compact.size).to eq(1)
        expect(return_value11[:fields].fetch(:type)).to eq(:never)
        expect(populated_blocks(return_value11)).to be_empty
        expect(r5_method_scope[:blocks][:body][:reachable]).to be_nil
        expect(children(r5_method_scope, :body).size).to eq(1)

        expect(raise_exception_node6[:kind]).to eq(:raise_exception)
        expect(raise_exception_node6[:line]).to eql(25)
        expect(raise_exception_node6[:fields].compact.size).to eq(2)
        expect(raise_exception_node6[:fields].fetch(:failure_class)).to eq(:TypeError)
        expect(raise_exception_node6[:fields].fetch(:forwarding)).to be(false)
        expect(populated_blocks(raise_exception_node6).keys).to contain_exactly(:arguments)
        expect(raise_exception_node6[:blocks][:arguments][:reachable]).to be_nil
        expect(children(raise_exception_node6, :arguments).size).to eq(1)

        expect(argument_node7[:kind]).to eq(:argument)
        expect(argument_node7[:line]).to eql(25)
        expect(argument_node7[:fields].compact).to be_empty
        expect(populated_blocks(argument_node7).keys).to contain_exactly(:value)
        expect(argument_node7[:blocks][:value][:reachable]).to be_nil
        expect(children(argument_node7, :value).size).to eq(1)

        expect(integer_node[:kind]).to eq(:integer)
        expect(integer_node[:line]).to eql(25)
        expect(integer_node[:fields].compact.size).to eq(1)
        expect(integer_node[:fields].fetch(:value)).to eql(1)
        expect(populated_blocks(integer_node)).to be_empty

        expect(r0_call[:kind]).to eq(:call)
        expect(r0_call[:line]).to eql(26)
        expect(r0_call[:fields].compact.size).to eq(6)
        expect(r0_call[:fields].fetch(:name)).to eq(:r0)
        expect(r0_call[:fields].fetch(:safe_navigation)).to be(false)
        expect(r0_call[:fields].fetch(:forwarding)).to be(false)
        expect(r0_call[:fields].fetch(:attribute_write)).to be(false)
        expect(r0_call[:fields].fetch(:callee)).to eql(r0_method.fetch(:id))
        expect(r0_call[:fields].fetch(:type)).to eq(:never)
        expect(populated_blocks(r0_call)).to be_empty

        expect(r1_call[:kind]).to eq(:call)
        expect(r1_call[:line]).to eql(27)
        expect(r1_call[:fields].compact.size).to eq(6)
        expect(r1_call[:fields].fetch(:name)).to eq(:r1)
        expect(r1_call[:fields].fetch(:safe_navigation)).to be(false)
        expect(r1_call[:fields].fetch(:forwarding)).to be(false)
        expect(r1_call[:fields].fetch(:attribute_write)).to be(false)
        expect(r1_call[:fields].fetch(:callee)).to eql(r1_method.fetch(:id))
        expect(r1_call[:fields].fetch(:type)).to eq(:never)
        expect(populated_blocks(r1_call)).to be_empty

        expect(r2_call[:kind]).to eq(:call)
        expect(r2_call[:line]).to eql(28)
        expect(r2_call[:fields].compact.size).to eq(6)
        expect(r2_call[:fields].fetch(:name)).to eq(:r2)
        expect(r2_call[:fields].fetch(:safe_navigation)).to be(false)
        expect(r2_call[:fields].fetch(:forwarding)).to be(false)
        expect(r2_call[:fields].fetch(:attribute_write)).to be(false)
        expect(r2_call[:fields].fetch(:callee)).to eql(r2_method.fetch(:id))
        expect(r2_call[:fields].fetch(:type)).to eq(:never)
        expect(populated_blocks(r2_call)).to be_empty

        expect(r3_call[:kind]).to eq(:call)
        expect(r3_call[:line]).to eql(29)
        expect(r3_call[:fields].compact.size).to eq(6)
        expect(r3_call[:fields].fetch(:name)).to eq(:r3)
        expect(r3_call[:fields].fetch(:safe_navigation)).to be(false)
        expect(r3_call[:fields].fetch(:forwarding)).to be(false)
        expect(r3_call[:fields].fetch(:attribute_write)).to be(false)
        expect(r3_call[:fields].fetch(:callee)).to eql(r3_method.fetch(:id))
        expect(r3_call[:fields].fetch(:type)).to eq(:never)
        expect(populated_blocks(r3_call)).to be_empty

        expect(r4_call[:kind]).to eq(:call)
        expect(r4_call[:line]).to eql(30)
        expect(r4_call[:fields].compact.size).to eq(6)
        expect(r4_call[:fields].fetch(:name)).to eq(:r4)
        expect(r4_call[:fields].fetch(:safe_navigation)).to be(false)
        expect(r4_call[:fields].fetch(:forwarding)).to be(false)
        expect(r4_call[:fields].fetch(:attribute_write)).to be(false)
        expect(r4_call[:fields].fetch(:callee)).to eql(r4_method.fetch(:id))
        expect(r4_call[:fields].fetch(:type)).to eq(:never)
        expect(populated_blocks(r4_call).keys).to contain_exactly(:arguments)
        expect(children(r4_call, :arguments).size).to eq(1)

        expect(argument_node[:kind]).to eq(:argument)
        expect(argument_node[:line]).to eql(30)
        expect(argument_node[:fields].compact.size).to eq(1)
        expect(argument_node[:fields].fetch(:parameter)).to eql(e_definition.fetch(:id))
        expect(populated_blocks(argument_node).keys).to contain_exactly(:value)
        expect(argument_node[:blocks][:value][:reachable]).to be_nil
        expect(children(argument_node, :value).size).to eq(1)

        expect(call_node[:kind]).to eq(:call)
        expect(call_node[:line]).to eql(30)
        expect(call_node[:fields].compact.size).to eq(6)
        expect(call_node[:fields].fetch(:name)).to eq(:new)
        expect(call_node[:fields].fetch(:safe_navigation)).to be(false)
        expect(call_node[:fields].fetch(:forwarding)).to be(false)
        expect(call_node[:fields].fetch(:attribute_write)).to be(false)
        expect(call_node[:fields].fetch(:callee)).to eql(new_method.fetch(:id))
        expect(call_node[:fields].fetch(:type)).to eq(:Foo)
        expect(populated_blocks(call_node).keys).to contain_exactly(:receiver)
        expect(call_node[:blocks][:receiver][:reachable]).to be_nil
        expect(children(call_node, :receiver).size).to eq(1)

        expect(constant_read_node10[:kind]).to eq(:constant_read)
        expect(constant_read_node10[:line]).to eql(30)
        expect(constant_read_node10[:fields].compact.size).to eq(4)
        expect(constant_read_node10[:fields].fetch(:name)).to eq(:Foo)
        expect(constant_read_node10[:fields].fetch(:qualified)).to be(false)
        expect(constant_read_node10[:fields].fetch(:type)).to eq(:"#<Class:Foo>")
        expect(constant_read_node10[:fields].fetch(:owners)).to match([:Object])
        expect(populated_blocks(constant_read_node10)).to be_empty

        expect(r5_call[:kind]).to eq(:call)
        expect(r5_call[:line]).to eql(31)
        expect(r5_call[:fields].compact.size).to eq(6)
        expect(r5_call[:fields].fetch(:name)).to eq(:r5)
        expect(r5_call[:fields].fetch(:safe_navigation)).to be(false)
        expect(r5_call[:fields].fetch(:forwarding)).to be(false)
        expect(r5_call[:fields].fetch(:attribute_write)).to be(false)
        expect(r5_call[:fields].fetch(:callee)).to eql(r5_method.fetch(:id))
        expect(r5_call[:fields].fetch(:type)).to eq(:never)
        expect(populated_blocks(r5_call)).to be_empty
      end
    end

    context "with exceptions from methods that rescue clauses catch in order and a clause no exception reaches" do
      let(:source) { <<~RUBY }
        class BasicObject
        end
        class Object < BasicObject
        end
        class Exception
          def initialize(message = nil) = nil
        end
        class StandardError < Exception
        end
        class ArgumentError < StandardError
        end
        class TypeError < StandardError
        end
        class Bar < StandardError
        end
        class Foo < Exception
        end
        def f = Primitive.raise_exception(ArgumentError)
        def g = Primitive.raise_exception(TypeError)
        def h = Primitive.raise_exception(Bar)
        c = true
        begin
          if c
            f
          elsif c
            g
          else
            h
          end
        rescue ArgumentError => e
          e; nil
        rescue StandardError, Foo => e
          e; nil
        rescue Foo
          2
        end
      RUBY

      let(:exception_class) { statements.fetch(2) }
      let(:exception_class_scope) { children(exception_class, :body).fetch(0) }
      let(:initialize_method) { children(exception_class_scope, :body).fetch(0) }
      let(:initialize_method_scope) { children(initialize_method, :body).fetch(0) }
      let(:return_value) { children(initialize_method_scope, :variables).fetch(2) }
      let(:message_definition) { children(initialize_method_scope, :variables).fetch(1) }
      let(:initialize_method2) { children(exception_class_scope, :body).fetch(1) }
      let(:initialize_method2_scope) { children(initialize_method2, :body).fetch(0) }
      let(:return_value2) { children(initialize_method2_scope, :variables).fetch(2) }
      let(:message_definition2) { children(initialize_method2_scope, :variables).fetch(1) }
      let(:initialize_method3) { children(exception_class_scope, :body).fetch(2) }
      let(:initialize_method3_scope) { children(initialize_method3, :body).fetch(0) }
      let(:return_value3) { children(initialize_method3_scope, :variables).fetch(2) }
      let(:message_definition3) { children(initialize_method3_scope, :variables).fetch(1) }
      let(:f_method) { statements.fetch(8) }
      let(:f_method_scope) { children(f_method, :body).fetch(0) }
      let(:return_value4) { children(f_method_scope, :variables).fetch(1) }
      let(:g_method) { statements.fetch(9) }
      let(:g_method_scope) { children(g_method, :body).fetch(0) }
      let(:return_value5) { children(g_method_scope, :variables).fetch(1) }
      let(:h_method) { statements.fetch(10) }
      let(:h_method_scope) { children(h_method, :body).fetch(0) }
      let(:return_value6) { children(h_method_scope, :variables).fetch(1) }
      let(:c_definition) { variable_definitions.fetch(1) }
      let(:begin_node) { statements.fetch(12) }
      let(:rescue_node) { children(begin_node, :rescue_clauses).fetch(0) }
      let(:e_definition) { children(rescue_node, :variables).fetch(0) }
      let(:rescue_node2) { children(begin_node, :rescue_clauses).fetch(1) }
      let(:e_definition2) { children(rescue_node2, :variables).fetch(0) }
      let(:rescue_node3) { children(begin_node, :rescue_clauses).fetch(2) }
      let(:e_definition3) { children(rescue_node3, :variables).fetch(0) }
      let(:standard_error_class) { statements.fetch(3) }
      let(:argument_error_class) { statements.fetch(4) }
      let(:type_error_class) { statements.fetch(5) }
      let(:bar_class) { statements.fetch(6) }
      let(:foo_class) { statements.fetch(7) }
      let(:write_c) { statements.fetch(11) }
      let(:rescue_node4) { children(begin_node, :rescue_clauses).fetch(3) }
      let(:conditional) { children(begin_node, :statements).fetch(0) }
      let(:conditional2) { children(conditional, :subsequent).fetch(0) }
      let(:constant_read_node) { children(exception_class, :constant_path).fetch(0) }
      let(:variable_definition_node) { children(exception_class_scope, :variables).fetch(0) }
      let(:parameter_node) { children(initialize_method, :positional_parameters).fetch(0) }
      let(:nil_node) { children(parameter_node, :value).fetch(0) }
      let(:variable_definition_node2) { children(initialize_method_scope, :variables).fetch(0) }
      let(:nil_node2) { children(initialize_method_scope, :body).fetch(0) }
      let(:parameter_node2) { children(initialize_method2, :positional_parameters).fetch(0) }
      let(:nil_node3) { children(parameter_node2, :value).fetch(0) }
      let(:variable_definition_node3) { children(initialize_method2_scope, :variables).fetch(0) }
      let(:nil_node4) { children(initialize_method2_scope, :body).fetch(0) }
      let(:parameter_node3) { children(initialize_method3, :positional_parameters).fetch(0) }
      let(:nil_node5) { children(parameter_node3, :value).fetch(0) }
      let(:variable_definition_node4) { children(initialize_method3_scope, :variables).fetch(0) }
      let(:nil_node6) { children(initialize_method3_scope, :body).fetch(0) }
      let(:constant_read_node2) { children(standard_error_class, :constant_path).fetch(0) }
      let(:scope_node) { children(standard_error_class, :body).fetch(0) }
      let(:variable_definition_node5) { children(scope_node, :variables).fetch(0) }
      let(:constant_read_node3) { children(argument_error_class, :constant_path).fetch(0) }
      let(:scope_node2) { children(argument_error_class, :body).fetch(0) }
      let(:variable_definition_node6) { children(scope_node2, :variables).fetch(0) }
      let(:constant_read_node4) { children(type_error_class, :constant_path).fetch(0) }
      let(:scope_node3) { children(type_error_class, :body).fetch(0) }
      let(:variable_definition_node7) { children(scope_node3, :variables).fetch(0) }
      let(:constant_read_node5) { children(bar_class, :constant_path).fetch(0) }
      let(:scope_node4) { children(bar_class, :body).fetch(0) }
      let(:variable_definition_node8) { children(scope_node4, :variables).fetch(0) }
      let(:constant_read_node6) { children(foo_class, :constant_path).fetch(0) }
      let(:scope_node5) { children(foo_class, :body).fetch(0) }
      let(:variable_definition_node9) { children(scope_node5, :variables).fetch(0) }
      let(:variable_definition_node10) { children(f_method_scope, :variables).fetch(0) }
      let(:raise_exception_node) { children(f_method_scope, :body).fetch(0) }
      let(:argument_node) { children(raise_exception_node, :arguments).fetch(0) }
      let(:constant_read_node7) { children(argument_node, :value).fetch(0) }
      let(:variable_definition_node11) { children(g_method_scope, :variables).fetch(0) }
      let(:raise_exception_node2) { children(g_method_scope, :body).fetch(0) }
      let(:argument_node2) { children(raise_exception_node2, :arguments).fetch(0) }
      let(:constant_read_node8) { children(argument_node2, :value).fetch(0) }
      let(:variable_definition_node12) { children(h_method_scope, :variables).fetch(0) }
      let(:raise_exception_node3) { children(h_method_scope, :body).fetch(0) }
      let(:argument_node3) { children(raise_exception_node3, :arguments).fetch(0) }
      let(:constant_read_node9) { children(argument_node3, :value).fetch(0) }
      let(:local_variable_target_node) { children(write_c, :target).fetch(0) }
      let(:true_kind_node) { children(write_c, :value).fetch(0) }
      let(:constant_read_node10) { children(rescue_node, :exceptions).fetch(0) }
      let(:local_variable_read_node) { children(rescue_node, :statements).fetch(0) }
      let(:nil_node7) { children(rescue_node, :statements).fetch(1) }
      let(:local_variable_read_node2) { children(rescue_node2, :statements).fetch(0) }
      let(:nil_node8) { children(rescue_node2, :statements).fetch(1) }
      let(:constant_read_node11) { children(rescue_node2, :exceptions).fetch(0) }
      let(:constant_read_node12) { children(rescue_node2, :exceptions).fetch(1) }
      let(:constant_read_node13) { children(rescue_node3, :exceptions).fetch(0) }
      let(:constant_read_node14) { children(rescue_node3, :exceptions).fetch(1) }
      let(:local_variable_read_node3) { children(rescue_node3, :statements).fetch(0) }
      let(:nil_node9) { children(rescue_node3, :statements).fetch(1) }
      let(:constant_read_node15) { children(rescue_node4, :exceptions).fetch(0) }
      let(:integer_node) { children(rescue_node4, :statements).fetch(0) }
      let(:local_variable_read_node4) { children(conditional, :predicate).fetch(0) }
      let(:call_node) { children(conditional, :statements).fetch(0) }
      let(:local_variable_read_node5) { children(conditional2, :predicate).fetch(0) }
      let(:call_node2) { children(conditional2, :subsequent).fetch(0) }
      let(:call_node3) { children(conditional2, :statements).fetch(0) }

      it do # rubocop:disable Metrics/BlockLength
        expect(variable_definitions.size).to eq(2)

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
        expect(c_definition[:fields].fetch(:type)).to eq(:Bool)
        expect(populated_blocks(c_definition)).to be_empty
        expect(statements.drop(2).size).to eq(11)

        expect(exception_class[:kind]).to eq(:class)
        expect(exception_class[:line]).to eql(5)
        expect(exception_class[:fields].compact.size).to eq(1)
        expect(exception_class[:fields].fetch(:ancestors)).to eq(%i[Exception Object BasicObject])
        expect(populated_blocks(exception_class).keys).to contain_exactly(:constant_path, :body)
        expect(exception_class[:blocks][:constant_path][:reachable]).to be_nil
        expect(children(exception_class, :constant_path).size).to eq(1)

        expect(constant_read_node[:kind]).to eq(:constant_read)
        expect(constant_read_node[:line]).to eql(5)
        expect(constant_read_node[:fields].compact.size).to eq(2)
        expect(constant_read_node[:fields].fetch(:name)).to eq(:Exception)
        expect(constant_read_node[:fields].fetch(:qualified)).to be(false)
        expect(populated_blocks(constant_read_node)).to be_empty
        expect(children(exception_class, :body).size).to eq(1)

        expect(exception_class_scope[:kind]).to eq(:scope)
        expect(exception_class_scope[:line]).to eql(5)
        expect(exception_class_scope[:fields].compact).to be_empty
        expect(populated_blocks(exception_class_scope).keys).to contain_exactly(:variables, :body)
        expect(exception_class_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(exception_class_scope, :variables).size).to eq(1)

        expect(variable_definition_node[:kind]).to eq(:variable_definition)
        expect(variable_definition_node[:line]).to be_nil
        expect(variable_definition_node[:fields].compact.size).to eq(2)
        expect(variable_definition_node[:fields].fetch(:name)).to eq(:self)
        expect(variable_definition_node[:fields].fetch(:type)).to eq(:"#<Class:Exception>")
        expect(populated_blocks(variable_definition_node)).to be_empty
        expect(children(exception_class_scope, :body).size).to eq(3)

        expect(initialize_method[:kind]).to eq(:method_definition)
        expect(initialize_method[:line]).to eql(6)
        expect(initialize_method[:fields].compact.size).to eq(4)
        expect(initialize_method[:fields].fetch(:name)).to eq(:initialize)
        expect(initialize_method[:fields].fetch(:kind)).to eq(:def)
        expect(initialize_method[:fields].fetch(:forwarding)).to be(false)
        expect(initialize_method[:fields].fetch(:return_variable)).to eql(return_value.fetch(:id))
        expect(populated_blocks(initialize_method).keys).to contain_exactly(:positional_parameters, :body)
        expect(initialize_method[:blocks][:positional_parameters][:reachable]).to be_nil
        expect(children(initialize_method, :positional_parameters).size).to eq(1)

        expect(parameter_node[:kind]).to eq(:parameter)
        expect(parameter_node[:line]).to eql(6)
        expect(parameter_node[:fields].compact.size).to eq(1)
        expect(parameter_node[:fields].fetch(:variable)).to eql(message_definition.fetch(:id))
        expect(populated_blocks(parameter_node).keys).to contain_exactly(:value)
        expect(parameter_node[:blocks][:value][:reachable]).to be_nil
        expect(children(parameter_node, :value).size).to eq(1)

        expect(nil_node[:kind]).to eq(:nil)
        expect(nil_node[:line]).to eql(6)
        expect(nil_node[:fields].compact).to be_empty
        expect(populated_blocks(nil_node)).to be_empty
        expect(initialize_method[:blocks][:body][:reachable]).to be_nil
        expect(children(initialize_method, :body).size).to eq(1)

        expect(initialize_method_scope[:kind]).to eq(:scope)
        expect(initialize_method_scope[:line]).to eql(6)
        expect(initialize_method_scope[:fields].compact).to be_empty
        expect(populated_blocks(initialize_method_scope).keys).to contain_exactly(:variables, :body)
        expect(initialize_method_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(initialize_method_scope, :variables).size).to eq(3)

        expect(variable_definition_node2[:kind]).to eq(:variable_definition)
        expect(variable_definition_node2[:line]).to be_nil
        expect(variable_definition_node2[:fields].compact.size).to eq(2)
        expect(variable_definition_node2[:fields].fetch(:name)).to eq(:self)
        expect(variable_definition_node2[:fields].fetch(:type)).to eq(:ArgumentError)
        expect(populated_blocks(variable_definition_node2)).to be_empty

        expect(message_definition[:kind]).to eq(:variable_definition)
        expect(message_definition[:line]).to be_nil
        expect(message_definition[:fields].compact.size).to eq(2)
        expect(message_definition[:fields].fetch(:name)).to eq(:message)
        expect(message_definition[:fields].fetch(:type)).to eq(:nil)
        expect(populated_blocks(message_definition)).to be_empty

        expect(return_value[:kind]).to eq(:variable_definition)
        expect(return_value[:line]).to be_nil
        expect(return_value[:fields].compact.size).to eq(1)
        expect(return_value[:fields].fetch(:type)).to eq(:nil)
        expect(populated_blocks(return_value)).to be_empty
        expect(initialize_method_scope[:blocks][:body][:reachable]).to be_nil
        expect(children(initialize_method_scope, :body).size).to eq(1)

        expect(nil_node2[:kind]).to eq(:nil)
        expect(nil_node2[:line]).to eql(6)
        expect(nil_node2[:fields].compact).to be_empty
        expect(populated_blocks(nil_node2)).to be_empty

        expect(initialize_method2[:kind]).to eq(:method_definition)
        expect(initialize_method2[:line]).to eql(6)
        expect(initialize_method2[:fields].compact.size).to eq(4)
        expect(initialize_method2[:fields].fetch(:name)).to eq(:initialize)
        expect(initialize_method2[:fields].fetch(:kind)).to eq(:def)
        expect(initialize_method2[:fields].fetch(:forwarding)).to be(false)
        expect(initialize_method2[:fields].fetch(:return_variable)).to eql(return_value2.fetch(:id))
        expect(populated_blocks(initialize_method2).keys).to contain_exactly(:positional_parameters, :body)
        expect(initialize_method2[:blocks][:positional_parameters][:reachable]).to be_nil
        expect(children(initialize_method2, :positional_parameters).size).to eq(1)

        expect(parameter_node2[:kind]).to eq(:parameter)
        expect(parameter_node2[:line]).to eql(6)
        expect(parameter_node2[:fields].compact.size).to eq(1)
        expect(parameter_node2[:fields].fetch(:variable)).to eql(message_definition2.fetch(:id))
        expect(populated_blocks(parameter_node2).keys).to contain_exactly(:value)
        expect(parameter_node2[:blocks][:value][:reachable]).to be_nil
        expect(children(parameter_node2, :value).size).to eq(1)

        expect(nil_node3[:kind]).to eq(:nil)
        expect(nil_node3[:line]).to eql(6)
        expect(nil_node3[:fields].compact).to be_empty
        expect(populated_blocks(nil_node3)).to be_empty
        expect(initialize_method2[:blocks][:body][:reachable]).to be_nil
        expect(children(initialize_method2, :body).size).to eq(1)

        expect(initialize_method2_scope[:kind]).to eq(:scope)
        expect(initialize_method2_scope[:line]).to eql(6)
        expect(initialize_method2_scope[:fields].compact).to be_empty
        expect(populated_blocks(initialize_method2_scope).keys).to contain_exactly(:variables, :body)
        expect(initialize_method2_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(initialize_method2_scope, :variables).size).to eq(3)

        expect(variable_definition_node3[:kind]).to eq(:variable_definition)
        expect(variable_definition_node3[:line]).to be_nil
        expect(variable_definition_node3[:fields].compact.size).to eq(2)
        expect(variable_definition_node3[:fields].fetch(:name)).to eq(:self)
        expect(variable_definition_node3[:fields].fetch(:type)).to eq(:TypeError)
        expect(populated_blocks(variable_definition_node3)).to be_empty

        expect(message_definition2[:kind]).to eq(:variable_definition)
        expect(message_definition2[:line]).to be_nil
        expect(message_definition2[:fields].compact.size).to eq(2)
        expect(message_definition2[:fields].fetch(:name)).to eq(:message)
        expect(message_definition2[:fields].fetch(:type)).to eq(:nil)
        expect(populated_blocks(message_definition2)).to be_empty

        expect(return_value2[:kind]).to eq(:variable_definition)
        expect(return_value2[:line]).to be_nil
        expect(return_value2[:fields].compact.size).to eq(1)
        expect(return_value2[:fields].fetch(:type)).to eq(:nil)
        expect(populated_blocks(return_value2)).to be_empty
        expect(initialize_method2_scope[:blocks][:body][:reachable]).to be_nil
        expect(children(initialize_method2_scope, :body).size).to eq(1)

        expect(nil_node4[:kind]).to eq(:nil)
        expect(nil_node4[:line]).to eql(6)
        expect(nil_node4[:fields].compact).to be_empty
        expect(populated_blocks(nil_node4)).to be_empty

        expect(initialize_method3[:kind]).to eq(:method_definition)
        expect(initialize_method3[:line]).to eql(6)
        expect(initialize_method3[:fields].compact.size).to eq(4)
        expect(initialize_method3[:fields].fetch(:name)).to eq(:initialize)
        expect(initialize_method3[:fields].fetch(:kind)).to eq(:def)
        expect(initialize_method3[:fields].fetch(:forwarding)).to be(false)
        expect(initialize_method3[:fields].fetch(:return_variable)).to eql(return_value3.fetch(:id))
        expect(populated_blocks(initialize_method3).keys).to contain_exactly(:positional_parameters, :body)
        expect(initialize_method3[:blocks][:positional_parameters][:reachable]).to be_nil
        expect(children(initialize_method3, :positional_parameters).size).to eq(1)

        expect(parameter_node3[:kind]).to eq(:parameter)
        expect(parameter_node3[:line]).to eql(6)
        expect(parameter_node3[:fields].compact.size).to eq(1)
        expect(parameter_node3[:fields].fetch(:variable)).to eql(message_definition3.fetch(:id))
        expect(populated_blocks(parameter_node3).keys).to contain_exactly(:value)
        expect(parameter_node3[:blocks][:value][:reachable]).to be_nil
        expect(children(parameter_node3, :value).size).to eq(1)

        expect(nil_node5[:kind]).to eq(:nil)
        expect(nil_node5[:line]).to eql(6)
        expect(nil_node5[:fields].compact).to be_empty
        expect(populated_blocks(nil_node5)).to be_empty
        expect(initialize_method3[:blocks][:body][:reachable]).to be_nil
        expect(children(initialize_method3, :body).size).to eq(1)

        expect(initialize_method3_scope[:kind]).to eq(:scope)
        expect(initialize_method3_scope[:line]).to eql(6)
        expect(initialize_method3_scope[:fields].compact).to be_empty
        expect(populated_blocks(initialize_method3_scope).keys).to contain_exactly(:variables, :body)
        expect(initialize_method3_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(initialize_method3_scope, :variables).size).to eq(3)

        expect(variable_definition_node4[:kind]).to eq(:variable_definition)
        expect(variable_definition_node4[:line]).to be_nil
        expect(variable_definition_node4[:fields].compact.size).to eq(2)
        expect(variable_definition_node4[:fields].fetch(:name)).to eq(:self)
        expect(variable_definition_node4[:fields].fetch(:type)).to eq(:Bar)
        expect(populated_blocks(variable_definition_node4)).to be_empty

        expect(message_definition3[:kind]).to eq(:variable_definition)
        expect(message_definition3[:line]).to be_nil
        expect(message_definition3[:fields].compact.size).to eq(2)
        expect(message_definition3[:fields].fetch(:name)).to eq(:message)
        expect(message_definition3[:fields].fetch(:type)).to eq(:nil)
        expect(populated_blocks(message_definition3)).to be_empty

        expect(return_value3[:kind]).to eq(:variable_definition)
        expect(return_value3[:line]).to be_nil
        expect(return_value3[:fields].compact.size).to eq(1)
        expect(return_value3[:fields].fetch(:type)).to eq(:nil)
        expect(populated_blocks(return_value3)).to be_empty
        expect(initialize_method3_scope[:blocks][:body][:reachable]).to be_nil
        expect(children(initialize_method3_scope, :body).size).to eq(1)

        expect(nil_node6[:kind]).to eq(:nil)
        expect(nil_node6[:line]).to eql(6)
        expect(nil_node6[:fields].compact).to be_empty
        expect(populated_blocks(nil_node6)).to be_empty

        expect(standard_error_class[:kind]).to eq(:class)
        expect(standard_error_class[:line]).to eql(8)
        expect(standard_error_class[:fields].compact.size).to eq(2)
        expect(standard_error_class[:fields].fetch(:type)).to eq(:nil)
        expect(standard_error_class[:fields].fetch(:ancestors)).to eq(%i[StandardError Exception Object BasicObject])
        expect(populated_blocks(standard_error_class).keys).to contain_exactly(:constant_path, :body)
        expect(standard_error_class[:blocks][:constant_path][:reachable]).to be_nil
        expect(children(standard_error_class, :constant_path).size).to eq(1)

        expect(constant_read_node2[:kind]).to eq(:constant_read)
        expect(constant_read_node2[:line]).to eql(8)
        expect(constant_read_node2[:fields].compact.size).to eq(2)
        expect(constant_read_node2[:fields].fetch(:name)).to eq(:StandardError)
        expect(constant_read_node2[:fields].fetch(:qualified)).to be(false)
        expect(populated_blocks(constant_read_node2)).to be_empty
        expect(standard_error_class[:blocks][:body][:reachable]).to be_nil
        expect(children(standard_error_class, :body).size).to eq(1)

        expect(scope_node[:kind]).to eq(:scope)
        expect(scope_node[:line]).to eql(8)
        expect(scope_node[:fields].compact).to be_empty
        expect(populated_blocks(scope_node).keys).to contain_exactly(:variables)
        expect(scope_node[:blocks][:variables][:reachable]).to be_nil
        expect(children(scope_node, :variables).size).to eq(1)

        expect(variable_definition_node5[:kind]).to eq(:variable_definition)
        expect(variable_definition_node5[:line]).to be_nil
        expect(variable_definition_node5[:fields].compact.size).to eq(2)
        expect(variable_definition_node5[:fields].fetch(:name)).to eq(:self)
        expect(variable_definition_node5[:fields].fetch(:type)).to eq(:"#<Class:StandardError>")
        expect(populated_blocks(variable_definition_node5)).to be_empty

        expect(argument_error_class[:kind]).to eq(:class)
        expect(argument_error_class[:line]).to eql(10)
        expect(argument_error_class[:fields].compact.size).to eq(2)
        expect(argument_error_class[:fields].fetch(:type)).to eq(:nil)
        expect(argument_error_class[:fields].fetch(:ancestors)).to eq(%i[ArgumentError StandardError Exception Object
                                                                         BasicObject])
        expect(populated_blocks(argument_error_class).keys).to contain_exactly(:constant_path, :body)
        expect(argument_error_class[:blocks][:constant_path][:reachable]).to be_nil
        expect(children(argument_error_class, :constant_path).size).to eq(1)

        expect(constant_read_node3[:kind]).to eq(:constant_read)
        expect(constant_read_node3[:line]).to eql(10)
        expect(constant_read_node3[:fields].compact.size).to eq(2)
        expect(constant_read_node3[:fields].fetch(:name)).to eq(:ArgumentError)
        expect(constant_read_node3[:fields].fetch(:qualified)).to be(false)
        expect(populated_blocks(constant_read_node3)).to be_empty
        expect(argument_error_class[:blocks][:body][:reachable]).to be_nil
        expect(children(argument_error_class, :body).size).to eq(1)

        expect(scope_node2[:kind]).to eq(:scope)
        expect(scope_node2[:line]).to eql(10)
        expect(scope_node2[:fields].compact).to be_empty
        expect(populated_blocks(scope_node2).keys).to contain_exactly(:variables)
        expect(scope_node2[:blocks][:variables][:reachable]).to be_nil
        expect(children(scope_node2, :variables).size).to eq(1)

        expect(variable_definition_node6[:kind]).to eq(:variable_definition)
        expect(variable_definition_node6[:line]).to be_nil
        expect(variable_definition_node6[:fields].compact.size).to eq(2)
        expect(variable_definition_node6[:fields].fetch(:name)).to eq(:self)
        expect(variable_definition_node6[:fields].fetch(:type)).to eq(:"#<Class:ArgumentError>")
        expect(populated_blocks(variable_definition_node6)).to be_empty

        expect(type_error_class[:kind]).to eq(:class)
        expect(type_error_class[:line]).to eql(12)
        expect(type_error_class[:fields].compact.size).to eq(2)
        expect(type_error_class[:fields].fetch(:type)).to eq(:nil)
        expect(type_error_class[:fields].fetch(:ancestors)).to eq(%i[TypeError StandardError Exception Object
                                                                     BasicObject])
        expect(populated_blocks(type_error_class).keys).to contain_exactly(:constant_path, :body)
        expect(type_error_class[:blocks][:constant_path][:reachable]).to be_nil
        expect(children(type_error_class, :constant_path).size).to eq(1)

        expect(constant_read_node4[:kind]).to eq(:constant_read)
        expect(constant_read_node4[:line]).to eql(12)
        expect(constant_read_node4[:fields].compact.size).to eq(2)
        expect(constant_read_node4[:fields].fetch(:name)).to eq(:TypeError)
        expect(constant_read_node4[:fields].fetch(:qualified)).to be(false)
        expect(populated_blocks(constant_read_node4)).to be_empty
        expect(type_error_class[:blocks][:body][:reachable]).to be_nil
        expect(children(type_error_class, :body).size).to eq(1)

        expect(scope_node3[:kind]).to eq(:scope)
        expect(scope_node3[:line]).to eql(12)
        expect(scope_node3[:fields].compact).to be_empty
        expect(populated_blocks(scope_node3).keys).to contain_exactly(:variables)
        expect(scope_node3[:blocks][:variables][:reachable]).to be_nil
        expect(children(scope_node3, :variables).size).to eq(1)

        expect(variable_definition_node7[:kind]).to eq(:variable_definition)
        expect(variable_definition_node7[:line]).to be_nil
        expect(variable_definition_node7[:fields].compact.size).to eq(2)
        expect(variable_definition_node7[:fields].fetch(:name)).to eq(:self)
        expect(variable_definition_node7[:fields].fetch(:type)).to eq(:"#<Class:TypeError>")
        expect(populated_blocks(variable_definition_node7)).to be_empty

        expect(bar_class[:kind]).to eq(:class)
        expect(bar_class[:line]).to eql(14)
        expect(bar_class[:fields].compact.size).to eq(2)
        expect(bar_class[:fields].fetch(:type)).to eq(:nil)
        expect(bar_class[:fields].fetch(:ancestors)).to eq(%i[Bar StandardError Exception Object BasicObject])
        expect(populated_blocks(bar_class).keys).to contain_exactly(:constant_path, :body)
        expect(bar_class[:blocks][:constant_path][:reachable]).to be_nil
        expect(children(bar_class, :constant_path).size).to eq(1)

        expect(constant_read_node5[:kind]).to eq(:constant_read)
        expect(constant_read_node5[:line]).to eql(14)
        expect(constant_read_node5[:fields].compact.size).to eq(2)
        expect(constant_read_node5[:fields].fetch(:name)).to eq(:Bar)
        expect(constant_read_node5[:fields].fetch(:qualified)).to be(false)
        expect(populated_blocks(constant_read_node5)).to be_empty
        expect(bar_class[:blocks][:body][:reachable]).to be_nil
        expect(children(bar_class, :body).size).to eq(1)

        expect(scope_node4[:kind]).to eq(:scope)
        expect(scope_node4[:line]).to eql(14)
        expect(scope_node4[:fields].compact).to be_empty
        expect(populated_blocks(scope_node4).keys).to contain_exactly(:variables)
        expect(scope_node4[:blocks][:variables][:reachable]).to be_nil
        expect(children(scope_node4, :variables).size).to eq(1)

        expect(variable_definition_node8[:kind]).to eq(:variable_definition)
        expect(variable_definition_node8[:line]).to be_nil
        expect(variable_definition_node8[:fields].compact.size).to eq(2)
        expect(variable_definition_node8[:fields].fetch(:name)).to eq(:self)
        expect(variable_definition_node8[:fields].fetch(:type)).to eq(:"#<Class:Bar>")
        expect(populated_blocks(variable_definition_node8)).to be_empty

        expect(foo_class[:kind]).to eq(:class)
        expect(foo_class[:line]).to eql(16)
        expect(foo_class[:fields].compact.size).to eq(2)
        expect(foo_class[:fields].fetch(:type)).to eq(:nil)
        expect(foo_class[:fields].fetch(:ancestors)).to eq(%i[Foo Exception Object BasicObject])
        expect(populated_blocks(foo_class).keys).to contain_exactly(:constant_path, :body)
        expect(foo_class[:blocks][:constant_path][:reachable]).to be_nil
        expect(children(foo_class, :constant_path).size).to eq(1)

        expect(constant_read_node6[:kind]).to eq(:constant_read)
        expect(constant_read_node6[:line]).to eql(16)
        expect(constant_read_node6[:fields].compact.size).to eq(2)
        expect(constant_read_node6[:fields].fetch(:name)).to eq(:Foo)
        expect(constant_read_node6[:fields].fetch(:qualified)).to be(false)
        expect(populated_blocks(constant_read_node6)).to be_empty
        expect(foo_class[:blocks][:body][:reachable]).to be_nil
        expect(children(foo_class, :body).size).to eq(1)

        expect(scope_node5[:kind]).to eq(:scope)
        expect(scope_node5[:line]).to eql(16)
        expect(scope_node5[:fields].compact).to be_empty
        expect(populated_blocks(scope_node5).keys).to contain_exactly(:variables)
        expect(scope_node5[:blocks][:variables][:reachable]).to be_nil
        expect(children(scope_node5, :variables).size).to eq(1)

        expect(variable_definition_node9[:kind]).to eq(:variable_definition)
        expect(variable_definition_node9[:line]).to be_nil
        expect(variable_definition_node9[:fields].compact.size).to eq(2)
        expect(variable_definition_node9[:fields].fetch(:name)).to eq(:self)
        expect(variable_definition_node9[:fields].fetch(:type)).to eq(:"#<Class:Foo>")
        expect(populated_blocks(variable_definition_node9)).to be_empty

        expect(f_method[:kind]).to eq(:method_definition)
        expect(f_method[:line]).to eql(18)
        expect(f_method[:fields].compact.size).to eq(4)
        expect(f_method[:fields].fetch(:name)).to eq(:f)
        expect(f_method[:fields].fetch(:kind)).to eq(:def)
        expect(f_method[:fields].fetch(:forwarding)).to be(false)
        expect(f_method[:fields].fetch(:return_variable)).to eql(return_value4.fetch(:id))
        expect(populated_blocks(f_method).keys).to contain_exactly(:body)
        expect(children(f_method, :body).size).to eq(1)

        expect(f_method_scope[:kind]).to eq(:scope)
        expect(f_method_scope[:line]).to eql(18)
        expect(f_method_scope[:fields].compact).to be_empty
        expect(populated_blocks(f_method_scope).keys).to contain_exactly(:variables, :body)
        expect(f_method_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(f_method_scope, :variables).size).to eq(2)

        expect(variable_definition_node10[:kind]).to eq(:variable_definition)
        expect(variable_definition_node10[:line]).to be_nil
        expect(variable_definition_node10[:fields].compact.size).to eq(2)
        expect(variable_definition_node10[:fields].fetch(:name)).to eq(:self)
        expect(variable_definition_node10[:fields].fetch(:type)).to eq(:Object)
        expect(populated_blocks(variable_definition_node10)).to be_empty

        expect(return_value4[:kind]).to eq(:variable_definition)
        expect(return_value4[:line]).to be_nil
        expect(return_value4[:fields].compact.size).to eq(1)
        expect(return_value4[:fields].fetch(:type)).to eq(:never)
        expect(populated_blocks(return_value4)).to be_empty
        expect(f_method_scope[:blocks][:body][:reachable]).to be_nil
        expect(children(f_method_scope, :body).size).to eq(1)

        expect(raise_exception_node[:kind]).to eq(:raise_exception)
        expect(raise_exception_node[:line]).to eql(18)
        expect(raise_exception_node[:fields].compact.size).to eq(3)
        expect(raise_exception_node[:fields].fetch(:forwarding)).to be(false)
        expect(raise_exception_node[:fields].fetch(:exception_class)).to eq(:ArgumentError)
        expect(raise_exception_node[:fields].fetch(:callee)).to eql(initialize_method.fetch(:id))
        expect(populated_blocks(raise_exception_node).keys).to contain_exactly(:arguments)
        expect(raise_exception_node[:blocks][:arguments][:reachable]).to be_nil
        expect(children(raise_exception_node, :arguments).size).to eq(1)

        expect(argument_node[:kind]).to eq(:argument)
        expect(argument_node[:line]).to eql(18)
        expect(argument_node[:fields].compact).to be_empty
        expect(populated_blocks(argument_node).keys).to contain_exactly(:value)
        expect(argument_node[:blocks][:value][:reachable]).to be_nil
        expect(children(argument_node, :value).size).to eq(1)

        expect(constant_read_node7[:kind]).to eq(:constant_read)
        expect(constant_read_node7[:line]).to eql(18)
        expect(constant_read_node7[:fields].compact.size).to eq(4)
        expect(constant_read_node7[:fields].fetch(:name)).to eq(:ArgumentError)
        expect(constant_read_node7[:fields].fetch(:qualified)).to be(false)
        expect(constant_read_node7[:fields].fetch(:type)).to eq(:"#<Class:ArgumentError>")
        expect(constant_read_node7[:fields].fetch(:owners)).to match([:Object])
        expect(populated_blocks(constant_read_node7)).to be_empty

        expect(g_method[:kind]).to eq(:method_definition)
        expect(g_method[:line]).to eql(19)
        expect(g_method[:fields].compact.size).to eq(4)
        expect(g_method[:fields].fetch(:name)).to eq(:g)
        expect(g_method[:fields].fetch(:kind)).to eq(:def)
        expect(g_method[:fields].fetch(:forwarding)).to be(false)
        expect(g_method[:fields].fetch(:return_variable)).to eql(return_value5.fetch(:id))
        expect(populated_blocks(g_method).keys).to contain_exactly(:body)
        expect(children(g_method, :body).size).to eq(1)

        expect(g_method_scope[:kind]).to eq(:scope)
        expect(g_method_scope[:line]).to eql(19)
        expect(g_method_scope[:fields].compact).to be_empty
        expect(populated_blocks(g_method_scope).keys).to contain_exactly(:variables, :body)
        expect(g_method_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(g_method_scope, :variables).size).to eq(2)

        expect(variable_definition_node11[:kind]).to eq(:variable_definition)
        expect(variable_definition_node11[:line]).to be_nil
        expect(variable_definition_node11[:fields].compact.size).to eq(2)
        expect(variable_definition_node11[:fields].fetch(:name)).to eq(:self)
        expect(variable_definition_node11[:fields].fetch(:type)).to eq(:Object)
        expect(populated_blocks(variable_definition_node11)).to be_empty

        expect(return_value5[:kind]).to eq(:variable_definition)
        expect(return_value5[:line]).to be_nil
        expect(return_value5[:fields].compact.size).to eq(1)
        expect(return_value5[:fields].fetch(:type)).to eq(:never)
        expect(populated_blocks(return_value5)).to be_empty
        expect(g_method_scope[:blocks][:body][:reachable]).to be_nil
        expect(children(g_method_scope, :body).size).to eq(1)

        expect(raise_exception_node2[:kind]).to eq(:raise_exception)
        expect(raise_exception_node2[:line]).to eql(19)
        expect(raise_exception_node2[:fields].compact.size).to eq(3)
        expect(raise_exception_node2[:fields].fetch(:forwarding)).to be(false)
        expect(raise_exception_node2[:fields].fetch(:exception_class)).to eq(:TypeError)
        expect(raise_exception_node2[:fields].fetch(:callee)).to eql(initialize_method2.fetch(:id))
        expect(populated_blocks(raise_exception_node2).keys).to contain_exactly(:arguments)
        expect(raise_exception_node2[:blocks][:arguments][:reachable]).to be_nil
        expect(children(raise_exception_node2, :arguments).size).to eq(1)

        expect(argument_node2[:kind]).to eq(:argument)
        expect(argument_node2[:line]).to eql(19)
        expect(argument_node2[:fields].compact).to be_empty
        expect(populated_blocks(argument_node2).keys).to contain_exactly(:value)
        expect(argument_node2[:blocks][:value][:reachable]).to be_nil
        expect(children(argument_node2, :value).size).to eq(1)

        expect(constant_read_node8[:kind]).to eq(:constant_read)
        expect(constant_read_node8[:line]).to eql(19)
        expect(constant_read_node8[:fields].compact.size).to eq(4)
        expect(constant_read_node8[:fields].fetch(:name)).to eq(:TypeError)
        expect(constant_read_node8[:fields].fetch(:qualified)).to be(false)
        expect(constant_read_node8[:fields].fetch(:type)).to eq(:"#<Class:TypeError>")
        expect(constant_read_node8[:fields].fetch(:owners)).to match([:Object])
        expect(populated_blocks(constant_read_node8)).to be_empty

        expect(h_method[:kind]).to eq(:method_definition)
        expect(h_method[:line]).to eql(20)
        expect(h_method[:fields].compact.size).to eq(4)
        expect(h_method[:fields].fetch(:name)).to eq(:h)
        expect(h_method[:fields].fetch(:kind)).to eq(:def)
        expect(h_method[:fields].fetch(:forwarding)).to be(false)
        expect(h_method[:fields].fetch(:return_variable)).to eql(return_value6.fetch(:id))
        expect(populated_blocks(h_method).keys).to contain_exactly(:body)
        expect(children(h_method, :body).size).to eq(1)

        expect(h_method_scope[:kind]).to eq(:scope)
        expect(h_method_scope[:line]).to eql(20)
        expect(h_method_scope[:fields].compact).to be_empty
        expect(populated_blocks(h_method_scope).keys).to contain_exactly(:variables, :body)
        expect(h_method_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(h_method_scope, :variables).size).to eq(2)

        expect(variable_definition_node12[:kind]).to eq(:variable_definition)
        expect(variable_definition_node12[:line]).to be_nil
        expect(variable_definition_node12[:fields].compact.size).to eq(2)
        expect(variable_definition_node12[:fields].fetch(:name)).to eq(:self)
        expect(variable_definition_node12[:fields].fetch(:type)).to eq(:Object)
        expect(populated_blocks(variable_definition_node12)).to be_empty

        expect(return_value6[:kind]).to eq(:variable_definition)
        expect(return_value6[:line]).to be_nil
        expect(return_value6[:fields].compact.size).to eq(1)
        expect(return_value6[:fields].fetch(:type)).to eq(:never)
        expect(populated_blocks(return_value6)).to be_empty
        expect(h_method_scope[:blocks][:body][:reachable]).to be_nil
        expect(children(h_method_scope, :body).size).to eq(1)

        expect(raise_exception_node3[:kind]).to eq(:raise_exception)
        expect(raise_exception_node3[:line]).to eql(20)
        expect(raise_exception_node3[:fields].compact.size).to eq(3)
        expect(raise_exception_node3[:fields].fetch(:forwarding)).to be(false)
        expect(raise_exception_node3[:fields].fetch(:exception_class)).to eq(:Bar)
        expect(raise_exception_node3[:fields].fetch(:callee)).to eql(initialize_method3.fetch(:id))
        expect(populated_blocks(raise_exception_node3).keys).to contain_exactly(:arguments)
        expect(raise_exception_node3[:blocks][:arguments][:reachable]).to be_nil
        expect(children(raise_exception_node3, :arguments).size).to eq(1)

        expect(argument_node3[:kind]).to eq(:argument)
        expect(argument_node3[:line]).to eql(20)
        expect(argument_node3[:fields].compact).to be_empty
        expect(populated_blocks(argument_node3).keys).to contain_exactly(:value)
        expect(argument_node3[:blocks][:value][:reachable]).to be_nil
        expect(children(argument_node3, :value).size).to eq(1)

        expect(constant_read_node9[:kind]).to eq(:constant_read)
        expect(constant_read_node9[:line]).to eql(20)
        expect(constant_read_node9[:fields].compact.size).to eq(4)
        expect(constant_read_node9[:fields].fetch(:name)).to eq(:Bar)
        expect(constant_read_node9[:fields].fetch(:qualified)).to be(false)
        expect(constant_read_node9[:fields].fetch(:type)).to eq(:"#<Class:Bar>")
        expect(constant_read_node9[:fields].fetch(:owners)).to match([:Object])
        expect(populated_blocks(constant_read_node9)).to be_empty

        expect(write_c[:kind]).to eq(:write)
        expect(write_c[:line]).to eql(21)
        expect(write_c[:fields].compact).to be_empty
        expect(populated_blocks(write_c).keys).to contain_exactly(:target, :value)
        expect(write_c[:blocks][:target][:reachable]).to be_nil
        expect(children(write_c, :target).size).to eq(1)

        expect(local_variable_target_node[:kind]).to eq(:local_variable_target)
        expect(local_variable_target_node[:line]).to eql(21)
        expect(local_variable_target_node[:fields].compact.size).to eq(1)
        expect(local_variable_target_node[:fields].fetch(:variable)).to eql(c_definition.fetch(:id))
        expect(populated_blocks(local_variable_target_node)).to be_empty
        expect(write_c[:blocks][:value][:reachable]).to be_nil
        expect(children(write_c, :value).size).to eq(1)

        expect(true_kind_node[:kind]).to eq(true_kind)
        expect(true_kind_node[:line]).to eql(21)
        expect(true_kind_node[:fields].compact).to be_empty
        expect(populated_blocks(true_kind_node)).to be_empty

        expect(begin_node[:kind]).to eq(:begin)
        expect(begin_node[:line]).to eql(22)
        expect(begin_node[:fields].compact.size).to eq(1)
        expect(begin_node[:fields].fetch(:type)).to eq(:nil)
        expect(populated_blocks(begin_node).keys).to contain_exactly(:rescue_clauses, :statements)
        expect(children(begin_node, :rescue_clauses).size).to eq(4)

        expect(rescue_node[:kind]).to eq(:rescue)
        expect(rescue_node[:line]).to eql(30)
        expect(rescue_node[:fields].compact.size).to eq(2)
        expect(rescue_node[:fields].fetch(:variable)).to eql(e_definition.fetch(:id))
        expect(rescue_node[:fields].fetch(:exception_class)).to eq(:ArgumentError)
        expect(populated_blocks(rescue_node).keys).to contain_exactly(:exceptions, :variables, :statements)
        expect(rescue_node[:blocks][:exceptions][:reachable]).to be(true)
        expect(children(rescue_node, :exceptions).size).to eq(1)

        expect(constant_read_node10[:kind]).to eq(:constant_read)
        expect(constant_read_node10[:line]).to eql(30)
        expect(constant_read_node10[:fields].compact.size).to eq(4)
        expect(constant_read_node10[:fields].fetch(:name)).to eq(:ArgumentError)
        expect(constant_read_node10[:fields].fetch(:qualified)).to be(false)
        expect(constant_read_node10[:fields].fetch(:type)).to eq(:"#<Class:ArgumentError>")
        expect(constant_read_node10[:fields].fetch(:owners)).to match([:Object])
        expect(populated_blocks(constant_read_node10)).to be_empty
        expect(rescue_node[:blocks][:variables][:reachable]).to be_nil
        expect(children(rescue_node, :variables).size).to eq(1)

        expect(e_definition[:kind]).to eq(:variable_definition)
        expect(e_definition[:line]).to be_nil
        expect(e_definition[:fields].compact.size).to eq(2)
        expect(e_definition[:fields].fetch(:name)).to eq(:e)
        expect(e_definition[:fields].fetch(:type)).to eq(:ArgumentError)
        expect(populated_blocks(e_definition)).to be_empty
        expect(rescue_node[:blocks][:statements][:reachable]).to be(true)
        expect(children(rescue_node, :statements).size).to eq(2)

        expect(local_variable_read_node[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node[:line]).to eql(31)
        expect(local_variable_read_node[:fields].compact.size).to eq(2)
        expect(local_variable_read_node[:fields].fetch(:variable)).to eql(e_definition.fetch(:id))
        expect(local_variable_read_node[:fields].fetch(:type)).to eq(:ArgumentError)
        expect(populated_blocks(local_variable_read_node)).to be_empty

        expect(nil_node7[:kind]).to eq(:nil)
        expect(nil_node7[:line]).to eql(31)
        expect(nil_node7[:fields].compact).to be_empty
        expect(populated_blocks(nil_node7)).to be_empty

        expect(rescue_node2[:kind]).to eq(:rescue)
        expect(rescue_node2[:line]).to eql(32)
        expect(rescue_node2[:fields].compact.size).to eq(2)
        expect(rescue_node2[:fields].fetch(:variable)).to eql(e_definition2.fetch(:id))
        expect(rescue_node2[:fields].fetch(:exception_class)).to eq(:TypeError)
        expect(populated_blocks(rescue_node2).keys).to contain_exactly(:variables, :statements, :exceptions)
        expect(rescue_node2[:blocks][:variables][:reachable]).to be_nil
        expect(children(rescue_node2, :variables).size).to eq(1)

        expect(e_definition2[:kind]).to eq(:variable_definition)
        expect(e_definition2[:line]).to be_nil
        expect(e_definition2[:fields].compact.size).to eq(2)
        expect(e_definition2[:fields].fetch(:name)).to eq(:e)
        expect(e_definition2[:fields].fetch(:type)).to eq(:TypeError)
        expect(populated_blocks(e_definition2)).to be_empty
        expect(rescue_node2[:blocks][:statements][:reachable]).to be(true)
        expect(children(rescue_node2, :statements).size).to eq(2)

        expect(local_variable_read_node2[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node2[:line]).to eql(33)
        expect(local_variable_read_node2[:fields].compact.size).to eq(2)
        expect(local_variable_read_node2[:fields].fetch(:variable)).to eql(e_definition2.fetch(:id))
        expect(local_variable_read_node2[:fields].fetch(:type)).to eq(:TypeError)
        expect(populated_blocks(local_variable_read_node2)).to be_empty

        expect(nil_node8[:kind]).to eq(:nil)
        expect(nil_node8[:line]).to eql(33)
        expect(nil_node8[:fields].compact).to be_empty
        expect(populated_blocks(nil_node8)).to be_empty
        expect(children(rescue_node2, :exceptions).size).to eq(2)

        expect(constant_read_node11[:kind]).to eq(:constant_read)
        expect(constant_read_node11[:line]).to eql(32)
        expect(constant_read_node11[:fields].compact.size).to eq(4)
        expect(constant_read_node11[:fields].fetch(:name)).to eq(:StandardError)
        expect(constant_read_node11[:fields].fetch(:qualified)).to be(false)
        expect(constant_read_node11[:fields].fetch(:type)).to eq(:"#<Class:StandardError>")
        expect(constant_read_node11[:fields].fetch(:owners)).to match([:Object])
        expect(populated_blocks(constant_read_node11)).to be_empty

        expect(constant_read_node12[:kind]).to eq(:constant_read)
        expect(constant_read_node12[:line]).to eql(32)
        expect(constant_read_node12[:fields].compact.size).to eq(4)
        expect(constant_read_node12[:fields].fetch(:name)).to eq(:Foo)
        expect(constant_read_node12[:fields].fetch(:qualified)).to be(false)
        expect(constant_read_node12[:fields].fetch(:type)).to eq(:"#<Class:Foo>")
        expect(constant_read_node12[:fields].fetch(:owners)).to match([:Object])
        expect(populated_blocks(constant_read_node12)).to be_empty

        expect(rescue_node3[:kind]).to eq(:rescue)
        expect(rescue_node3[:line]).to eql(32)
        expect(rescue_node3[:fields].compact.size).to eq(2)
        expect(rescue_node3[:fields].fetch(:variable)).to eql(e_definition3.fetch(:id))
        expect(rescue_node3[:fields].fetch(:exception_class)).to eq(:Bar)
        expect(populated_blocks(rescue_node3).keys).to contain_exactly(:exceptions, :variables, :statements)
        expect(rescue_node3[:blocks][:exceptions][:reachable]).to be(true)
        expect(children(rescue_node3, :exceptions).size).to eq(2)

        expect(constant_read_node13[:kind]).to eq(:constant_read)
        expect(constant_read_node13[:line]).to eql(32)
        expect(constant_read_node13[:fields].compact.size).to eq(4)
        expect(constant_read_node13[:fields].fetch(:name)).to eq(:StandardError)
        expect(constant_read_node13[:fields].fetch(:qualified)).to be(false)
        expect(constant_read_node13[:fields].fetch(:type)).to eq(:"#<Class:StandardError>")
        expect(constant_read_node13[:fields].fetch(:owners)).to match([:Object])
        expect(populated_blocks(constant_read_node13)).to be_empty

        expect(constant_read_node14[:kind]).to eq(:constant_read)
        expect(constant_read_node14[:line]).to eql(32)
        expect(constant_read_node14[:fields].compact.size).to eq(4)
        expect(constant_read_node14[:fields].fetch(:name)).to eq(:Foo)
        expect(constant_read_node14[:fields].fetch(:qualified)).to be(false)
        expect(constant_read_node14[:fields].fetch(:type)).to eq(:"#<Class:Foo>")
        expect(constant_read_node14[:fields].fetch(:owners)).to match([:Object])
        expect(populated_blocks(constant_read_node14)).to be_empty
        expect(rescue_node3[:blocks][:variables][:reachable]).to be_nil
        expect(children(rescue_node3, :variables).size).to eq(1)

        expect(e_definition3[:kind]).to eq(:variable_definition)
        expect(e_definition3[:line]).to be_nil
        expect(e_definition3[:fields].compact.size).to eq(2)
        expect(e_definition3[:fields].fetch(:name)).to eq(:e)
        expect(e_definition3[:fields].fetch(:type)).to eq(:Bar)
        expect(populated_blocks(e_definition3)).to be_empty
        expect(rescue_node3[:blocks][:statements][:reachable]).to be(true)
        expect(children(rescue_node3, :statements).size).to eq(2)

        expect(local_variable_read_node3[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node3[:line]).to eql(33)
        expect(local_variable_read_node3[:fields].compact.size).to eq(2)
        expect(local_variable_read_node3[:fields].fetch(:variable)).to eql(e_definition3.fetch(:id))
        expect(local_variable_read_node3[:fields].fetch(:type)).to eq(:Bar)
        expect(populated_blocks(local_variable_read_node3)).to be_empty

        expect(nil_node9[:kind]).to eq(:nil)
        expect(nil_node9[:line]).to eql(33)
        expect(nil_node9[:fields].compact).to be_empty
        expect(populated_blocks(nil_node9)).to be_empty

        expect(rescue_node4[:kind]).to eq(:rescue)
        expect(rescue_node4[:line]).to eql(34)
        expect(rescue_node4[:fields].compact).to be_empty
        expect(populated_blocks(rescue_node4).keys).to contain_exactly(:exceptions, :statements)
        expect(rescue_node4[:blocks][:exceptions][:reachable]).to be(false)
        expect(children(rescue_node4, :exceptions).size).to eq(1)

        expect(constant_read_node15[:kind]).to eq(:constant_read)
        expect(constant_read_node15[:line]).to eql(34)
        expect(constant_read_node15[:fields].compact.size).to eq(4)
        expect(constant_read_node15[:fields].fetch(:name)).to eq(:Foo)
        expect(constant_read_node15[:fields].fetch(:qualified)).to be(false)
        expect(constant_read_node15[:fields].fetch(:type)).to eq(:"#<Class:Foo>")
        expect(constant_read_node15[:fields].fetch(:owners)).to match([:Object])
        expect(populated_blocks(constant_read_node15)).to be_empty
        expect(rescue_node4[:blocks][:statements][:reachable]).to be(false)
        expect(children(rescue_node4, :statements).size).to eq(1)

        expect(integer_node[:kind]).to eq(:integer)
        expect(integer_node[:line]).to eql(35)
        expect(integer_node[:fields].compact.size).to eq(1)
        expect(integer_node[:fields].fetch(:value)).to eql(2)
        expect(populated_blocks(integer_node)).to be_empty
        expect(children(begin_node, :statements).size).to eq(1)

        expect(conditional[:kind]).to eq(:if)
        expect(conditional[:line]).to eql(23)
        expect(conditional[:fields].compact.size).to eq(1)
        expect(conditional[:fields].fetch(:type)).to eq(:never)
        expect(populated_blocks(conditional).keys).to contain_exactly(:predicate, :statements, :subsequent)
        expect(conditional[:blocks][:predicate][:reachable]).to be_nil
        expect(children(conditional, :predicate).size).to eq(1)

        expect(local_variable_read_node4[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node4[:line]).to eql(23)
        expect(local_variable_read_node4[:fields].compact.size).to eq(2)
        expect(local_variable_read_node4[:fields].fetch(:variable)).to eql(c_definition.fetch(:id))
        expect(local_variable_read_node4[:fields].fetch(:type)).to eq(:Bool)
        expect(populated_blocks(local_variable_read_node4)).to be_empty
        expect(conditional[:blocks][:statements][:reachable]).to be(true)
        expect(children(conditional, :statements).size).to eq(1)

        expect(call_node[:kind]).to eq(:call)
        expect(call_node[:line]).to eql(24)
        expect(call_node[:fields].compact.size).to eq(6)
        expect(call_node[:fields].fetch(:name)).to eq(:f)
        expect(call_node[:fields].fetch(:safe_navigation)).to be(false)
        expect(call_node[:fields].fetch(:forwarding)).to be(false)
        expect(call_node[:fields].fetch(:attribute_write)).to be(false)
        expect(call_node[:fields].fetch(:callee)).to eql(f_method.fetch(:id))
        expect(call_node[:fields].fetch(:type)).to eq(:never)
        expect(populated_blocks(call_node)).to be_empty
        expect(conditional[:blocks][:subsequent][:reachable]).to be(true)
        expect(children(conditional, :subsequent).size).to eq(1)

        expect(conditional2[:kind]).to eq(:if)
        expect(conditional2[:line]).to eql(25)
        expect(conditional2[:fields].compact.size).to eq(1)
        expect(conditional2[:fields].fetch(:type)).to eq(:never)
        expect(populated_blocks(conditional2).keys).to contain_exactly(:predicate, :subsequent, :statements)
        expect(conditional2[:blocks][:predicate][:reachable]).to be_nil
        expect(children(conditional2, :predicate).size).to eq(1)

        expect(local_variable_read_node5[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node5[:line]).to eql(25)
        expect(local_variable_read_node5[:fields].compact.size).to eq(2)
        expect(local_variable_read_node5[:fields].fetch(:variable)).to eql(c_definition.fetch(:id))
        expect(local_variable_read_node5[:fields].fetch(:type)).to eq(:Bool)
        expect(populated_blocks(local_variable_read_node5)).to be_empty
        expect(conditional2[:blocks][:subsequent][:reachable]).to be(true)
        expect(children(conditional2, :subsequent).size).to eq(1)

        expect(call_node2[:kind]).to eq(:call)
        expect(call_node2[:line]).to eql(28)
        expect(call_node2[:fields].compact.size).to eq(6)
        expect(call_node2[:fields].fetch(:name)).to eq(:h)
        expect(call_node2[:fields].fetch(:safe_navigation)).to be(false)
        expect(call_node2[:fields].fetch(:forwarding)).to be(false)
        expect(call_node2[:fields].fetch(:attribute_write)).to be(false)
        expect(call_node2[:fields].fetch(:callee)).to eql(h_method.fetch(:id))
        expect(call_node2[:fields].fetch(:type)).to eq(:never)
        expect(populated_blocks(call_node2)).to be_empty
        expect(conditional2[:blocks][:statements][:reachable]).to be(true)
        expect(children(conditional2, :statements).size).to eq(1)

        expect(call_node3[:kind]).to eq(:call)
        expect(call_node3[:line]).to eql(26)
        expect(call_node3[:fields].compact.size).to eq(6)
        expect(call_node3[:fields].fetch(:name)).to eq(:g)
        expect(call_node3[:fields].fetch(:safe_navigation)).to be(false)
        expect(call_node3[:fields].fetch(:forwarding)).to be(false)
        expect(call_node3[:fields].fetch(:attribute_write)).to be(false)
        expect(call_node3[:fields].fetch(:callee)).to eql(g_method.fetch(:id))
        expect(call_node3[:fields].fetch(:type)).to eq(:never)
        expect(populated_blocks(call_node3)).to be_empty
      end
    end

    context "with exceptions from a yielded block, a called Proc, super, Class#new and the initialize of a raise" do
      let(:source) { <<~RUBY }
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
        class Proc
          def call(...) = Primitive.proc_call(...)
        end
        class Exception
        end
        class StandardError < Exception
        end
        class E1 < StandardError
        end
        class E2 < StandardError
        end
        class E3 < StandardError
        end
        class E4 < StandardError
        end
        class E5 < StandardError
          def initialize = Primitive.raise_exception(E1)
        end
        class Base
          def m = Primitive.raise_exception(E3)
        end
        class Sub < Base
          def m = super
        end
        class Maker
          def initialize = Primitive.raise_exception(E4)
        end
        def each_one = yield
        def keep(&block) = block
        c = true
        begin
          if c
            each_one { Primitive.raise_exception(E1) }
          elsif c
            keep { Primitive.raise_exception(E2) }.call
          elsif c
            Sub.new.m
          elsif c
            Maker.new
          else
            Primitive.raise_exception(E5)
          end
        rescue E1 => e
          e; nil
        rescue E2 => e
          e; nil
        rescue E3 => e
          e; nil
        rescue E4 => e
          e; nil
        rescue E5 => e
          e; nil
        end
      RUBY

      let(:basic_object_class) { statements.fetch(0) }
      let(:basic_object_class_scope) { children(basic_object_class, :body).fetch(0) }
      let(:initialize_method) { children(basic_object_class_scope, :body).fetch(0) }
      let(:initialize_method_scope) { children(initialize_method, :body).fetch(0) }
      let(:return_value) { children(initialize_method_scope, :variables).fetch(1) }
      let(:initialize_method2) { children(basic_object_class_scope, :body).fetch(1) }
      let(:initialize_method2_scope) { children(initialize_method2, :body).fetch(0) }
      let(:return_value2) { children(initialize_method2_scope, :variables).fetch(1) }
      let(:initialize_method3) { children(basic_object_class_scope, :body).fetch(2) }
      let(:initialize_method3_scope) { children(initialize_method3, :body).fetch(0) }
      let(:return_value3) { children(initialize_method3_scope, :variables).fetch(1) }
      let(:initialize_method4) { children(basic_object_class_scope, :body).fetch(3) }
      let(:initialize_method4_scope) { children(initialize_method4, :body).fetch(0) }
      let(:return_value4) { children(initialize_method4_scope, :variables).fetch(1) }
      let(:initialize_method5) { children(basic_object_class_scope, :body).fetch(4) }
      let(:initialize_method5_scope) { children(initialize_method5, :body).fetch(0) }
      let(:return_value5) { children(initialize_method5_scope, :variables).fetch(1) }
      let(:class_class) { statements.fetch(2) }
      let(:class_class_scope) { children(class_class, :body).fetch(0) }
      let(:new_method) { children(class_class_scope, :body).fetch(0) }
      let(:new_method_scope) { children(new_method, :body).fetch(0) }
      let(:return_value6) { children(new_method_scope, :variables).fetch(1) }
      let(:new_method2) { children(class_class_scope, :body).fetch(1) }
      let(:new_method2_scope) { children(new_method2, :body).fetch(0) }
      let(:return_value7) { children(new_method2_scope, :variables).fetch(1) }
      let(:maker_class) { statements.fetch(13) }
      let(:maker_class_scope) { children(maker_class, :body).fetch(0) }
      let(:initialize_method6) { children(maker_class_scope, :body).fetch(0) }
      let(:proc_class) { statements.fetch(3) }
      let(:proc_class_scope) { children(proc_class, :body).fetch(0) }
      let(:call_method) { children(proc_class_scope, :body).fetch(0) }
      let(:call_method_scope) { children(call_method, :body).fetch(0) }
      let(:return_value8) { children(call_method_scope, :variables).fetch(1) }
      let(:begin_node) { statements.fetch(17) }
      let(:conditional) { children(begin_node, :statements).fetch(0) }
      let(:conditional2) { children(conditional, :subsequent).fetch(0) }
      let(:call_call) { children(conditional2, :statements).fetch(0) }
      let(:keep_call) { children(call_call, :receiver).fetch(0) }
      let(:block_node) { children(keep_call, :block).fetch(0) }
      let(:e5_class) { statements.fetch(10) }
      let(:e5_class_scope) { children(e5_class, :body).fetch(0) }
      let(:initialize_method7) { children(e5_class_scope, :body).fetch(0) }
      let(:initialize_method7_scope) { children(initialize_method7, :body).fetch(0) }
      let(:return_value9) { children(initialize_method7_scope, :variables).fetch(1) }
      let(:base_class) { statements.fetch(11) }
      let(:base_class_scope) { children(base_class, :body).fetch(0) }
      let(:m_method) { children(base_class_scope, :body).fetch(0) }
      let(:m_method_scope) { children(m_method, :body).fetch(0) }
      let(:return_value10) { children(m_method_scope, :variables).fetch(1) }
      let(:sub_class) { statements.fetch(12) }
      let(:sub_class_scope) { children(sub_class, :body).fetch(0) }
      let(:m_method2) { children(sub_class_scope, :body).fetch(0) }
      let(:m_method2_scope) { children(m_method2, :body).fetch(0) }
      let(:return_value11) { children(m_method2_scope, :variables).fetch(1) }
      let(:return_value12) { children(m_method2_scope, :variables).fetch(2) }
      let(:initialize_method6_scope) { children(initialize_method6, :body).fetch(0) }
      let(:return_value13) { children(initialize_method6_scope, :variables).fetch(1) }
      let(:each_one_method) { statements.fetch(14) }
      let(:each_one_method_scope) { children(each_one_method, :body).fetch(0) }
      let(:return_value14) { children(each_one_method_scope, :variables).fetch(1) }
      let(:return_value15) { children(each_one_method_scope, :variables).fetch(2) }
      let(:each_one_call) { children(conditional, :statements).fetch(0) }
      let(:block_node2) { children(each_one_call, :block).fetch(0) }
      let(:keep_method) { statements.fetch(15) }
      let(:keep_method_scope) { children(keep_method, :body).fetch(0) }
      let(:return_value16) { children(keep_method_scope, :variables).fetch(2) }
      let(:block_definition) { children(keep_method_scope, :variables).fetch(1) }
      let(:c_definition) { variable_definitions.fetch(1) }
      let(:block_node2_scope) { children(block_node2, :body).fetch(0) }
      let(:return_value17) { children(block_node2_scope, :variables).fetch(0) }
      let(:block_scope) { children(block_node, :body).fetch(0) }
      let(:return_value18) { children(block_scope, :variables).fetch(0) }
      let(:rescue_node) { children(begin_node, :rescue_clauses).fetch(0) }
      let(:e_definition) { children(rescue_node, :variables).fetch(0) }
      let(:rescue_node2) { children(begin_node, :rescue_clauses).fetch(1) }
      let(:e_definition2) { children(rescue_node2, :variables).fetch(0) }
      let(:rescue_node3) { children(begin_node, :rescue_clauses).fetch(2) }
      let(:e_definition3) { children(rescue_node3, :variables).fetch(0) }
      let(:rescue_node4) { children(begin_node, :rescue_clauses).fetch(3) }
      let(:e_definition4) { children(rescue_node4, :variables).fetch(0) }
      let(:rescue_node5) { children(begin_node, :rescue_clauses).fetch(4) }
      let(:e_definition5) { children(rescue_node5, :variables).fetch(0) }
      let(:object_class) { statements.fetch(1) }
      let(:exception_class) { statements.fetch(4) }
      let(:standard_error_class) { statements.fetch(5) }
      let(:e1_class) { statements.fetch(6) }
      let(:e2_class) { statements.fetch(7) }
      let(:e3_class) { statements.fetch(8) }
      let(:e4_class) { statements.fetch(9) }
      let(:write_c) { statements.fetch(16) }
      let(:conditional3) { children(conditional2, :subsequent).fetch(0) }
      let(:conditional4) { children(conditional3, :subsequent).fetch(0) }
      let(:m_call) { children(conditional3, :statements).fetch(0) }
      let(:constant_read_node) { children(basic_object_class, :constant_path).fetch(0) }
      let(:variable_definition_node) { children(basic_object_class_scope, :variables).fetch(0) }
      let(:variable_definition_node2) { children(initialize_method_scope, :variables).fetch(0) }
      let(:variable_definition_node3) { children(initialize_method2_scope, :variables).fetch(0) }
      let(:variable_definition_node4) { children(initialize_method3_scope, :variables).fetch(0) }
      let(:variable_definition_node5) { children(initialize_method4_scope, :variables).fetch(0) }
      let(:variable_definition_node6) { children(initialize_method5_scope, :variables).fetch(0) }
      let(:constant_read_node2) { children(object_class, :constant_path).fetch(0) }
      let(:scope_node) { children(object_class, :body).fetch(0) }
      let(:variable_definition_node7) { children(scope_node, :variables).fetch(0) }
      let(:constant_read_node3) { children(class_class, :constant_path).fetch(0) }
      let(:variable_definition_node8) { children(class_class_scope, :variables).fetch(0) }
      let(:variable_definition_node9) { children(new_method_scope, :variables).fetch(0) }
      let(:new_instance_node) { children(new_method_scope, :body).fetch(0) }
      let(:new_block_parameter) { children(new_method, :block_parameter).fetch(0) }
      let(:new_block_definition) { children(new_method_scope, :variables).fetch(2) }
      let(:new_block_argument) { children(new_instance_node, :block).fetch(0) }
      let(:new_block_read) { children(new_block_argument, :expression).fetch(0) }
      let(:variable_definition_node10) { children(new_method2_scope, :variables).fetch(0) }
      let(:new_instance_node2) { children(new_method2_scope, :body).fetch(0) }
      let(:new_method2_block_parameter) { children(new_method2, :block_parameter).fetch(0) }
      let(:new_method2_block_definition) { children(new_method2_scope, :variables).fetch(2) }
      let(:new_method2_block_argument) { children(new_instance_node2, :block).fetch(0) }
      let(:new_method2_block_read) { children(new_method2_block_argument, :expression).fetch(0) }
      let(:constant_read_node4) { children(proc_class, :constant_path).fetch(0) }
      let(:variable_definition_node11) { children(proc_class_scope, :variables).fetch(0) }
      let(:variable_definition_node12) { children(call_method_scope, :variables).fetch(0) }
      let(:proc_call_node) { children(call_method_scope, :body).fetch(0) }
      let(:call_block_parameter) { children(call_method, :block_parameter).fetch(0) }
      let(:call_block_definition) { children(call_method_scope, :variables).fetch(2) }
      let(:call_block_argument) { children(proc_call_node, :block).fetch(0) }
      let(:call_block_read) { children(call_block_argument, :expression).fetch(0) }
      let(:constant_read_node5) { children(exception_class, :constant_path).fetch(0) }
      let(:scope_node2) { children(exception_class, :body).fetch(0) }
      let(:variable_definition_node13) { children(scope_node2, :variables).fetch(0) }
      let(:constant_read_node6) { children(standard_error_class, :constant_path).fetch(0) }
      let(:scope_node3) { children(standard_error_class, :body).fetch(0) }
      let(:variable_definition_node14) { children(scope_node3, :variables).fetch(0) }
      let(:constant_read_node7) { children(e1_class, :constant_path).fetch(0) }
      let(:scope_node4) { children(e1_class, :body).fetch(0) }
      let(:variable_definition_node15) { children(scope_node4, :variables).fetch(0) }
      let(:constant_read_node8) { children(e2_class, :constant_path).fetch(0) }
      let(:scope_node5) { children(e2_class, :body).fetch(0) }
      let(:variable_definition_node16) { children(scope_node5, :variables).fetch(0) }
      let(:constant_read_node9) { children(e3_class, :constant_path).fetch(0) }
      let(:scope_node6) { children(e3_class, :body).fetch(0) }
      let(:variable_definition_node17) { children(scope_node6, :variables).fetch(0) }
      let(:constant_read_node10) { children(e4_class, :constant_path).fetch(0) }
      let(:scope_node7) { children(e4_class, :body).fetch(0) }
      let(:variable_definition_node18) { children(scope_node7, :variables).fetch(0) }
      let(:constant_read_node11) { children(e5_class, :constant_path).fetch(0) }
      let(:variable_definition_node19) { children(e5_class_scope, :variables).fetch(0) }
      let(:variable_definition_node20) { children(initialize_method7_scope, :variables).fetch(0) }
      let(:raise_exception_node) { children(initialize_method7_scope, :body).fetch(0) }
      let(:argument_node) { children(raise_exception_node, :arguments).fetch(0) }
      let(:constant_read_node12) { children(argument_node, :value).fetch(0) }
      let(:constant_read_node13) { children(base_class, :constant_path).fetch(0) }
      let(:variable_definition_node21) { children(base_class_scope, :variables).fetch(0) }
      let(:variable_definition_node22) { children(m_method_scope, :variables).fetch(0) }
      let(:raise_exception_node2) { children(m_method_scope, :body).fetch(0) }
      let(:argument_node2) { children(raise_exception_node2, :arguments).fetch(0) }
      let(:constant_read_node14) { children(argument_node2, :value).fetch(0) }
      let(:constant_read_node15) { children(sub_class, :constant_path).fetch(0) }
      let(:variable_definition_node23) { children(sub_class_scope, :variables).fetch(0) }
      let(:parameter_node) { children(m_method2, :block_parameter).fetch(0) }
      let(:variable_definition_node24) { children(m_method2_scope, :variables).fetch(0) }
      let(:super_node) { children(m_method2_scope, :body).fetch(0) }
      let(:constant_read_node16) { children(maker_class, :constant_path).fetch(0) }
      let(:variable_definition_node25) { children(maker_class_scope, :variables).fetch(0) }
      let(:variable_definition_node26) { children(initialize_method6_scope, :variables).fetch(0) }
      let(:raise_exception_node3) { children(initialize_method6_scope, :body).fetch(0) }
      let(:argument_node3) { children(raise_exception_node3, :arguments).fetch(0) }
      let(:constant_read_node17) { children(argument_node3, :value).fetch(0) }
      let(:parameter_node2) { children(each_one_method, :block_parameter).fetch(0) }
      let(:variable_definition_node27) { children(each_one_method_scope, :variables).fetch(0) }
      let(:yield_node) { children(each_one_method_scope, :body).fetch(0) }
      let(:parameter_node3) { children(keep_method, :block_parameter).fetch(0) }
      let(:variable_definition_node28) { children(keep_method_scope, :variables).fetch(0) }
      let(:local_variable_read_node) { children(keep_method_scope, :body).fetch(0) }
      let(:local_variable_target_node) { children(write_c, :target).fetch(0) }
      let(:true_kind_node) { children(write_c, :value).fetch(0) }
      let(:local_variable_read_node2) { children(conditional, :predicate).fetch(0) }
      let(:local_variable_read_node3) { children(conditional2, :predicate).fetch(0) }
      let(:local_variable_read_node4) { children(conditional3, :predicate).fetch(0) }
      let(:local_variable_read_node5) { children(conditional4, :predicate).fetch(0) }
      let(:raise_exception_node4) { children(conditional4, :subsequent).fetch(0) }
      let(:argument_node4) { children(raise_exception_node4, :arguments).fetch(0) }
      let(:constant_read_node18) { children(argument_node4, :value).fetch(0) }
      let(:call_node) { children(conditional4, :statements).fetch(0) }
      let(:constant_read_node19) { children(call_node, :receiver).fetch(0) }
      let(:call_node2) { children(m_call, :receiver).fetch(0) }
      let(:constant_read_node20) { children(call_node2, :receiver).fetch(0) }
      let(:raise_exception_node5) { children(block_scope, :body).fetch(0) }
      let(:argument_node5) { children(raise_exception_node5, :arguments).fetch(0) }
      let(:constant_read_node21) { children(argument_node5, :value).fetch(0) }
      let(:raise_exception_node6) { children(block_node2_scope, :body).fetch(0) }
      let(:argument_node6) { children(raise_exception_node6, :arguments).fetch(0) }
      let(:constant_read_node22) { children(argument_node6, :value).fetch(0) }
      let(:constant_read_node23) { children(rescue_node, :exceptions).fetch(0) }
      let(:local_variable_read_node6) { children(rescue_node, :statements).fetch(0) }
      let(:nil_node) { children(rescue_node, :statements).fetch(1) }
      let(:constant_read_node24) { children(rescue_node2, :exceptions).fetch(0) }
      let(:local_variable_read_node7) { children(rescue_node2, :statements).fetch(0) }
      let(:nil_node2) { children(rescue_node2, :statements).fetch(1) }
      let(:constant_read_node25) { children(rescue_node3, :exceptions).fetch(0) }
      let(:local_variable_read_node8) { children(rescue_node3, :statements).fetch(0) }
      let(:nil_node3) { children(rescue_node3, :statements).fetch(1) }
      let(:constant_read_node26) { children(rescue_node4, :exceptions).fetch(0) }
      let(:local_variable_read_node9) { children(rescue_node4, :statements).fetch(0) }
      let(:nil_node4) { children(rescue_node4, :statements).fetch(1) }
      let(:constant_read_node27) { children(rescue_node5, :exceptions).fetch(0) }
      let(:local_variable_read_node10) { children(rescue_node5, :statements).fetch(0) }
      let(:nil_node5) { children(rescue_node5, :statements).fetch(1) }

      it do # rubocop:disable Metrics/BlockLength
        expect(variable_definitions.size).to eq(2)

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
        expect(c_definition[:fields].fetch(:type)).to eq(:Bool)
        expect(populated_blocks(c_definition)).to be_empty
        expect(statements.size).to eq(18)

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
        expect(children(basic_object_class_scope, :body).size).to eq(5)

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
        expect(variable_definition_node2[:fields].fetch(:type)).to eq(:E1)
        expect(populated_blocks(variable_definition_node2)).to be_empty

        expect(return_value[:kind]).to eq(:variable_definition)
        expect(return_value[:line]).to be_nil
        expect(return_value[:fields].compact.size).to eq(1)
        expect(return_value[:fields].fetch(:type)).to eq(:nil)
        expect(populated_blocks(return_value)).to be_empty

        expect(initialize_method2[:kind]).to eq(:method_definition)
        expect(initialize_method2[:line]).to eql(2)
        expect(initialize_method2[:fields].compact.size).to eq(4)
        expect(initialize_method2[:fields].fetch(:name)).to eq(:initialize)
        expect(initialize_method2[:fields].fetch(:kind)).to eq(:def)
        expect(initialize_method2[:fields].fetch(:forwarding)).to be(false)
        expect(initialize_method2[:fields].fetch(:return_variable)).to eql(return_value2.fetch(:id))
        expect(populated_blocks(initialize_method2).keys).to contain_exactly(:body)
        expect(initialize_method2[:blocks][:body][:reachable]).to be_nil
        expect(children(initialize_method2, :body).size).to eq(1)

        expect(initialize_method2_scope[:kind]).to eq(:scope)
        expect(initialize_method2_scope[:line]).to eql(2)
        expect(initialize_method2_scope[:fields].compact).to be_empty
        expect(populated_blocks(initialize_method2_scope).keys).to contain_exactly(:variables)
        expect(initialize_method2_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(initialize_method2_scope, :variables).size).to eq(2)

        expect(variable_definition_node3[:kind]).to eq(:variable_definition)
        expect(variable_definition_node3[:line]).to be_nil
        expect(variable_definition_node3[:fields].compact.size).to eq(2)
        expect(variable_definition_node3[:fields].fetch(:name)).to eq(:self)
        expect(variable_definition_node3[:fields].fetch(:type)).to eq(:E2)
        expect(populated_blocks(variable_definition_node3)).to be_empty

        expect(return_value2[:kind]).to eq(:variable_definition)
        expect(return_value2[:line]).to be_nil
        expect(return_value2[:fields].compact.size).to eq(1)
        expect(return_value2[:fields].fetch(:type)).to eq(:nil)
        expect(populated_blocks(return_value2)).to be_empty

        expect(initialize_method3[:kind]).to eq(:method_definition)
        expect(initialize_method3[:line]).to eql(2)
        expect(initialize_method3[:fields].compact.size).to eq(4)
        expect(initialize_method3[:fields].fetch(:name)).to eq(:initialize)
        expect(initialize_method3[:fields].fetch(:kind)).to eq(:def)
        expect(initialize_method3[:fields].fetch(:forwarding)).to be(false)
        expect(initialize_method3[:fields].fetch(:return_variable)).to eql(return_value3.fetch(:id))
        expect(populated_blocks(initialize_method3).keys).to contain_exactly(:body)
        expect(initialize_method3[:blocks][:body][:reachable]).to be_nil
        expect(children(initialize_method3, :body).size).to eq(1)

        expect(initialize_method3_scope[:kind]).to eq(:scope)
        expect(initialize_method3_scope[:line]).to eql(2)
        expect(initialize_method3_scope[:fields].compact).to be_empty
        expect(populated_blocks(initialize_method3_scope).keys).to contain_exactly(:variables)
        expect(initialize_method3_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(initialize_method3_scope, :variables).size).to eq(2)

        expect(variable_definition_node4[:kind]).to eq(:variable_definition)
        expect(variable_definition_node4[:line]).to be_nil
        expect(variable_definition_node4[:fields].compact.size).to eq(2)
        expect(variable_definition_node4[:fields].fetch(:name)).to eq(:self)
        expect(variable_definition_node4[:fields].fetch(:type)).to eq(:Sub)
        expect(populated_blocks(variable_definition_node4)).to be_empty

        expect(return_value3[:kind]).to eq(:variable_definition)
        expect(return_value3[:line]).to be_nil
        expect(return_value3[:fields].compact.size).to eq(1)
        expect(return_value3[:fields].fetch(:type)).to eq(:nil)
        expect(populated_blocks(return_value3)).to be_empty

        expect(initialize_method4[:kind]).to eq(:method_definition)
        expect(initialize_method4[:line]).to eql(2)
        expect(initialize_method4[:fields].compact.size).to eq(4)
        expect(initialize_method4[:fields].fetch(:name)).to eq(:initialize)
        expect(initialize_method4[:fields].fetch(:kind)).to eq(:def)
        expect(initialize_method4[:fields].fetch(:forwarding)).to be(false)
        expect(initialize_method4[:fields].fetch(:return_variable)).to eql(return_value4.fetch(:id))
        expect(populated_blocks(initialize_method4).keys).to contain_exactly(:body)
        expect(initialize_method4[:blocks][:body][:reachable]).to be_nil
        expect(children(initialize_method4, :body).size).to eq(1)

        expect(initialize_method4_scope[:kind]).to eq(:scope)
        expect(initialize_method4_scope[:line]).to eql(2)
        expect(initialize_method4_scope[:fields].compact).to be_empty
        expect(populated_blocks(initialize_method4_scope).keys).to contain_exactly(:variables)
        expect(initialize_method4_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(initialize_method4_scope, :variables).size).to eq(2)

        expect(variable_definition_node5[:kind]).to eq(:variable_definition)
        expect(variable_definition_node5[:line]).to be_nil
        expect(variable_definition_node5[:fields].compact.size).to eq(2)
        expect(variable_definition_node5[:fields].fetch(:name)).to eq(:self)
        expect(variable_definition_node5[:fields].fetch(:type)).to eq(:E3)
        expect(populated_blocks(variable_definition_node5)).to be_empty

        expect(return_value4[:kind]).to eq(:variable_definition)
        expect(return_value4[:line]).to be_nil
        expect(return_value4[:fields].compact.size).to eq(1)
        expect(return_value4[:fields].fetch(:type)).to eq(:nil)
        expect(populated_blocks(return_value4)).to be_empty

        expect(initialize_method5[:kind]).to eq(:method_definition)
        expect(initialize_method5[:line]).to eql(2)
        expect(initialize_method5[:fields].compact.size).to eq(4)
        expect(initialize_method5[:fields].fetch(:name)).to eq(:initialize)
        expect(initialize_method5[:fields].fetch(:kind)).to eq(:def)
        expect(initialize_method5[:fields].fetch(:forwarding)).to be(false)
        expect(initialize_method5[:fields].fetch(:return_variable)).to eql(return_value5.fetch(:id))
        expect(populated_blocks(initialize_method5).keys).to contain_exactly(:body)
        expect(initialize_method5[:blocks][:body][:reachable]).to be_nil
        expect(children(initialize_method5, :body).size).to eq(1)

        expect(initialize_method5_scope[:kind]).to eq(:scope)
        expect(initialize_method5_scope[:line]).to eql(2)
        expect(initialize_method5_scope[:fields].compact).to be_empty
        expect(populated_blocks(initialize_method5_scope).keys).to contain_exactly(:variables)
        expect(initialize_method5_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(initialize_method5_scope, :variables).size).to eq(2)

        expect(variable_definition_node6[:kind]).to eq(:variable_definition)
        expect(variable_definition_node6[:line]).to be_nil
        expect(variable_definition_node6[:fields].compact.size).to eq(2)
        expect(variable_definition_node6[:fields].fetch(:name)).to eq(:self)
        expect(variable_definition_node6[:fields].fetch(:type)).to eq(:E4)
        expect(populated_blocks(variable_definition_node6)).to be_empty

        expect(return_value5[:kind]).to eq(:variable_definition)
        expect(return_value5[:line]).to be_nil
        expect(return_value5[:fields].compact.size).to eq(1)
        expect(return_value5[:fields].fetch(:type)).to eq(:nil)
        expect(populated_blocks(return_value5)).to be_empty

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

        expect(variable_definition_node7[:kind]).to eq(:variable_definition)
        expect(variable_definition_node7[:line]).to be_nil
        expect(variable_definition_node7[:fields].compact.size).to eq(2)
        expect(variable_definition_node7[:fields].fetch(:name)).to eq(:self)
        expect(variable_definition_node7[:fields].fetch(:type)).to eq(:"#<Class:Object>")
        expect(populated_blocks(variable_definition_node7)).to be_empty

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

        expect(variable_definition_node8[:kind]).to eq(:variable_definition)
        expect(variable_definition_node8[:line]).to be_nil
        expect(variable_definition_node8[:fields].compact.size).to eq(2)
        expect(variable_definition_node8[:fields].fetch(:name)).to eq(:self)
        expect(variable_definition_node8[:fields].fetch(:type)).to eq(:"#<Class:Class>")
        expect(populated_blocks(variable_definition_node8)).to be_empty
        expect(children(class_class_scope, :body).size).to eq(2)

        expect(new_method[:kind]).to eq(:method_definition)
        expect(new_method[:line]).to eql(7)
        expect(new_method[:fields].compact.size).to eq(4)
        expect(new_method[:fields].fetch(:name)).to eq(:new)
        expect(new_method[:fields].fetch(:kind)).to eq(:def)
        expect(new_method[:fields].fetch(:forwarding)).to be(true)
        expect(new_method[:fields].fetch(:return_variable)).to eql(return_value6.fetch(:id))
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

        expect(variable_definition_node9[:kind]).to eq(:variable_definition)
        expect(variable_definition_node9[:line]).to be_nil
        expect(variable_definition_node9[:fields].compact.size).to eq(2)
        expect(variable_definition_node9[:fields].fetch(:name)).to eq(:self)
        expect(variable_definition_node9[:fields].fetch(:type)).to eq(:"#<Class:Sub>")
        expect(populated_blocks(variable_definition_node9)).to be_empty

        expect(return_value6[:kind]).to eq(:variable_definition)
        expect(return_value6[:line]).to be_nil
        expect(return_value6[:fields].compact.size).to eq(1)
        expect(return_value6[:fields].fetch(:type)).to eq(:Sub)
        expect(populated_blocks(return_value6)).to be_empty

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
        expect(new_instance_node[:fields].fetch(:callee)).to eql(initialize_method3.fetch(:id))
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

        expect(new_method2[:kind]).to eq(:method_definition)
        expect(new_method2[:line]).to eql(7)
        expect(new_method2[:fields].compact.size).to eq(4)
        expect(new_method2[:fields].fetch(:name)).to eq(:new)
        expect(new_method2[:fields].fetch(:kind)).to eq(:def)
        expect(new_method2[:fields].fetch(:forwarding)).to be(true)
        expect(new_method2[:fields].fetch(:return_variable)).to eql(return_value7.fetch(:id))
        expect(populated_blocks(new_method2).keys).to contain_exactly(:block_parameter, :body)
        expect(new_method2[:blocks][:block_parameter][:reachable]).to be_nil
        expect(children(new_method2, :block_parameter).size).to eq(1)

        expect(new_method2_block_parameter[:kind]).to eq(:parameter)
        expect(new_method2_block_parameter[:line]).to be_nil
        expect(new_method2_block_parameter[:fields].compact.size).to eq(1)
        expect(new_method2_block_parameter[:fields].fetch(:variable)).to eql(new_method2_block_definition.fetch(:id))
        expect(populated_blocks(new_method2_block_parameter)).to be_empty
        expect(new_method2[:blocks][:body][:reachable]).to be_nil
        expect(children(new_method2, :body).size).to eq(1)

        expect(new_method2_scope[:kind]).to eq(:scope)
        expect(new_method2_scope[:line]).to eql(7)
        expect(new_method2_scope[:fields].compact).to be_empty
        expect(populated_blocks(new_method2_scope).keys).to contain_exactly(:variables, :body)
        expect(new_method2_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(new_method2_scope, :variables).size).to eq(3)

        expect(variable_definition_node10[:kind]).to eq(:variable_definition)
        expect(variable_definition_node10[:line]).to be_nil
        expect(variable_definition_node10[:fields].compact.size).to eq(2)
        expect(variable_definition_node10[:fields].fetch(:name)).to eq(:self)
        expect(variable_definition_node10[:fields].fetch(:type)).to eq(:"#<Class:Maker>")
        expect(populated_blocks(variable_definition_node10)).to be_empty

        expect(return_value7[:kind]).to eq(:variable_definition)
        expect(return_value7[:line]).to be_nil
        expect(return_value7[:fields].compact.size).to eq(1)
        expect(return_value7[:fields].fetch(:type)).to eq(:never)
        expect(populated_blocks(return_value7)).to be_empty

        expect(new_method2_block_definition[:kind]).to eq(:variable_definition)
        expect(new_method2_block_definition[:line]).to be_nil
        expect(new_method2_block_definition[:fields].compact.size).to eq(1)
        expect(new_method2_block_definition[:fields].fetch(:type)).to eq(:nil)
        expect(populated_blocks(new_method2_block_definition)).to be_empty
        expect(new_method2_scope[:blocks][:body][:reachable]).to be_nil
        expect(children(new_method2_scope, :body).size).to eq(1)

        expect(new_instance_node2[:kind]).to eq(:new_instance)
        expect(new_instance_node2[:line]).to eql(8)
        expect(new_instance_node2[:fields].compact.size).to eq(2)
        expect(new_instance_node2[:fields].fetch(:forwarding)).to be(true)
        expect(new_instance_node2[:fields].fetch(:callee)).to eql(initialize_method6.fetch(:id))
        expect(populated_blocks(new_instance_node2).keys).to contain_exactly(:block)
        expect(new_instance_node2[:blocks][:block][:reachable]).to be_nil
        expect(children(new_instance_node2, :block).size).to eq(1)

        expect(new_method2_block_argument[:kind]).to eq(:block_argument)
        expect(new_method2_block_argument[:line]).to eql(8)
        expect(new_method2_block_argument[:fields].compact).to be_empty
        expect(populated_blocks(new_method2_block_argument).keys).to contain_exactly(:expression)
        expect(new_method2_block_argument[:blocks][:expression][:reachable]).to be_nil
        expect(children(new_method2_block_argument, :expression).size).to eq(1)

        expect(new_method2_block_read[:kind]).to eq(:local_variable_read)
        expect(new_method2_block_read[:line]).to eql(8)
        expect(new_method2_block_read[:fields].compact.size).to eq(2)
        expect(new_method2_block_read[:fields].fetch(:type)).to eq(:nil)
        expect(new_method2_block_read[:fields].fetch(:variable)).to eql(new_method2_block_definition.fetch(:id))
        expect(populated_blocks(new_method2_block_read)).to be_empty

        expect(proc_class[:kind]).to eq(:class)
        expect(proc_class[:line]).to eql(11)
        expect(proc_class[:fields].compact.size).to eq(1)
        expect(proc_class[:fields].fetch(:ancestors)).to eq(%i[Proc Object BasicObject])
        expect(populated_blocks(proc_class).keys).to contain_exactly(:constant_path, :body)
        expect(proc_class[:blocks][:constant_path][:reachable]).to be_nil
        expect(children(proc_class, :constant_path).size).to eq(1)

        expect(constant_read_node4[:kind]).to eq(:constant_read)
        expect(constant_read_node4[:line]).to eql(11)
        expect(constant_read_node4[:fields].compact.size).to eq(2)
        expect(constant_read_node4[:fields].fetch(:name)).to eq(:Proc)
        expect(constant_read_node4[:fields].fetch(:qualified)).to be(false)
        expect(populated_blocks(constant_read_node4)).to be_empty
        expect(children(proc_class, :body).size).to eq(1)

        expect(proc_class_scope[:kind]).to eq(:scope)
        expect(proc_class_scope[:line]).to eql(11)
        expect(proc_class_scope[:fields].compact).to be_empty
        expect(populated_blocks(proc_class_scope).keys).to contain_exactly(:variables, :body)
        expect(proc_class_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(proc_class_scope, :variables).size).to eq(1)

        expect(variable_definition_node11[:kind]).to eq(:variable_definition)
        expect(variable_definition_node11[:line]).to be_nil
        expect(variable_definition_node11[:fields].compact.size).to eq(2)
        expect(variable_definition_node11[:fields].fetch(:name)).to eq(:self)
        expect(variable_definition_node11[:fields].fetch(:type)).to eq(:"#<Class:Proc>")
        expect(populated_blocks(variable_definition_node11)).to be_empty
        expect(proc_class_scope[:blocks][:body][:reachable]).to be_nil
        expect(children(proc_class_scope, :body).size).to eq(1)

        expect(call_method[:kind]).to eq(:method_definition)
        expect(call_method[:line]).to eql(12)
        expect(call_method[:fields].compact.size).to eq(4)
        expect(call_method[:fields].fetch(:name)).to eq(:call)
        expect(call_method[:fields].fetch(:kind)).to eq(:def)
        expect(call_method[:fields].fetch(:forwarding)).to be(true)
        expect(call_method[:fields].fetch(:return_variable)).to eql(return_value8.fetch(:id))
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
        expect(call_method_scope[:line]).to eql(12)
        expect(call_method_scope[:fields].compact).to be_empty
        expect(populated_blocks(call_method_scope).keys).to contain_exactly(:variables, :body)
        expect(call_method_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(call_method_scope, :variables).size).to eq(3)

        expect(variable_definition_node12[:kind]).to eq(:variable_definition)
        expect(variable_definition_node12[:line]).to be_nil
        expect(variable_definition_node12[:fields].compact.size).to eq(2)
        expect(variable_definition_node12[:fields].fetch(:name)).to eq(:self)
        expect(variable_definition_node12[:fields].fetch(:type)).to eq(:"Proc[() -> never]")
        expect(populated_blocks(variable_definition_node12)).to be_empty

        expect(return_value8[:kind]).to eq(:variable_definition)
        expect(return_value8[:line]).to be_nil
        expect(return_value8[:fields].compact.size).to eq(1)
        expect(return_value8[:fields].fetch(:type)).to eq(:never)
        expect(populated_blocks(return_value8)).to be_empty

        expect(call_block_definition[:kind]).to eq(:variable_definition)
        expect(call_block_definition[:line]).to be_nil
        expect(call_block_definition[:fields].compact.size).to eq(1)
        expect(call_block_definition[:fields].fetch(:type)).to eq(:nil)
        expect(populated_blocks(call_block_definition)).to be_empty
        expect(call_method_scope[:blocks][:body][:reachable]).to be_nil
        expect(children(call_method_scope, :body).size).to eq(1)

        expect(proc_call_node[:kind]).to eq(:proc_call)
        expect(proc_call_node[:line]).to eql(12)
        expect(proc_call_node[:fields].compact.size).to eq(3)
        expect(proc_call_node[:fields].fetch(:forwarding)).to be(true)
        expect(proc_call_node[:fields][:callees]).to match([eql(block_node.fetch(:id))])
        expect(proc_call_node[:fields].fetch(:type)).to eq(:never)
        expect(populated_blocks(proc_call_node).keys).to contain_exactly(:block)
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

        expect(exception_class[:kind]).to eq(:class)
        expect(exception_class[:line]).to eql(14)
        expect(exception_class[:fields].compact.size).to eq(2)
        expect(exception_class[:fields].fetch(:type)).to eq(:nil)
        expect(exception_class[:fields].fetch(:ancestors)).to eq(%i[Exception Object BasicObject])
        expect(populated_blocks(exception_class).keys).to contain_exactly(:constant_path, :body)
        expect(exception_class[:blocks][:constant_path][:reachable]).to be_nil
        expect(children(exception_class, :constant_path).size).to eq(1)

        expect(constant_read_node5[:kind]).to eq(:constant_read)
        expect(constant_read_node5[:line]).to eql(14)
        expect(constant_read_node5[:fields].compact.size).to eq(2)
        expect(constant_read_node5[:fields].fetch(:name)).to eq(:Exception)
        expect(constant_read_node5[:fields].fetch(:qualified)).to be(false)
        expect(populated_blocks(constant_read_node5)).to be_empty
        expect(exception_class[:blocks][:body][:reachable]).to be_nil
        expect(children(exception_class, :body).size).to eq(1)

        expect(scope_node2[:kind]).to eq(:scope)
        expect(scope_node2[:line]).to eql(14)
        expect(scope_node2[:fields].compact).to be_empty
        expect(populated_blocks(scope_node2).keys).to contain_exactly(:variables)
        expect(scope_node2[:blocks][:variables][:reachable]).to be_nil
        expect(children(scope_node2, :variables).size).to eq(1)

        expect(variable_definition_node13[:kind]).to eq(:variable_definition)
        expect(variable_definition_node13[:line]).to be_nil
        expect(variable_definition_node13[:fields].compact.size).to eq(2)
        expect(variable_definition_node13[:fields].fetch(:name)).to eq(:self)
        expect(variable_definition_node13[:fields].fetch(:type)).to eq(:"#<Class:Exception>")
        expect(populated_blocks(variable_definition_node13)).to be_empty

        expect(standard_error_class[:kind]).to eq(:class)
        expect(standard_error_class[:line]).to eql(16)
        expect(standard_error_class[:fields].compact.size).to eq(2)
        expect(standard_error_class[:fields].fetch(:type)).to eq(:nil)
        expect(standard_error_class[:fields].fetch(:ancestors)).to eq(%i[StandardError Exception Object BasicObject])
        expect(populated_blocks(standard_error_class).keys).to contain_exactly(:constant_path, :body)
        expect(standard_error_class[:blocks][:constant_path][:reachable]).to be_nil
        expect(children(standard_error_class, :constant_path).size).to eq(1)

        expect(constant_read_node6[:kind]).to eq(:constant_read)
        expect(constant_read_node6[:line]).to eql(16)
        expect(constant_read_node6[:fields].compact.size).to eq(2)
        expect(constant_read_node6[:fields].fetch(:name)).to eq(:StandardError)
        expect(constant_read_node6[:fields].fetch(:qualified)).to be(false)
        expect(populated_blocks(constant_read_node6)).to be_empty
        expect(standard_error_class[:blocks][:body][:reachable]).to be_nil
        expect(children(standard_error_class, :body).size).to eq(1)

        expect(scope_node3[:kind]).to eq(:scope)
        expect(scope_node3[:line]).to eql(16)
        expect(scope_node3[:fields].compact).to be_empty
        expect(populated_blocks(scope_node3).keys).to contain_exactly(:variables)
        expect(scope_node3[:blocks][:variables][:reachable]).to be_nil
        expect(children(scope_node3, :variables).size).to eq(1)

        expect(variable_definition_node14[:kind]).to eq(:variable_definition)
        expect(variable_definition_node14[:line]).to be_nil
        expect(variable_definition_node14[:fields].compact.size).to eq(2)
        expect(variable_definition_node14[:fields].fetch(:name)).to eq(:self)
        expect(variable_definition_node14[:fields].fetch(:type)).to eq(:"#<Class:StandardError>")
        expect(populated_blocks(variable_definition_node14)).to be_empty

        expect(e1_class[:kind]).to eq(:class)
        expect(e1_class[:line]).to eql(18)
        expect(e1_class[:fields].compact.size).to eq(2)
        expect(e1_class[:fields].fetch(:type)).to eq(:nil)
        expect(e1_class[:fields].fetch(:ancestors)).to eq(%i[E1 StandardError Exception Object BasicObject])
        expect(populated_blocks(e1_class).keys).to contain_exactly(:constant_path, :body)
        expect(e1_class[:blocks][:constant_path][:reachable]).to be_nil
        expect(children(e1_class, :constant_path).size).to eq(1)

        expect(constant_read_node7[:kind]).to eq(:constant_read)
        expect(constant_read_node7[:line]).to eql(18)
        expect(constant_read_node7[:fields].compact.size).to eq(2)
        expect(constant_read_node7[:fields].fetch(:name)).to eq(:E1)
        expect(constant_read_node7[:fields].fetch(:qualified)).to be(false)
        expect(populated_blocks(constant_read_node7)).to be_empty
        expect(e1_class[:blocks][:body][:reachable]).to be_nil
        expect(children(e1_class, :body).size).to eq(1)

        expect(scope_node4[:kind]).to eq(:scope)
        expect(scope_node4[:line]).to eql(18)
        expect(scope_node4[:fields].compact).to be_empty
        expect(populated_blocks(scope_node4).keys).to contain_exactly(:variables)
        expect(scope_node4[:blocks][:variables][:reachable]).to be_nil
        expect(children(scope_node4, :variables).size).to eq(1)

        expect(variable_definition_node15[:kind]).to eq(:variable_definition)
        expect(variable_definition_node15[:line]).to be_nil
        expect(variable_definition_node15[:fields].compact.size).to eq(2)
        expect(variable_definition_node15[:fields].fetch(:name)).to eq(:self)
        expect(variable_definition_node15[:fields].fetch(:type)).to eq(:"#<Class:E1>")
        expect(populated_blocks(variable_definition_node15)).to be_empty

        expect(e2_class[:kind]).to eq(:class)
        expect(e2_class[:line]).to eql(20)
        expect(e2_class[:fields].compact.size).to eq(2)
        expect(e2_class[:fields].fetch(:type)).to eq(:nil)
        expect(e2_class[:fields].fetch(:ancestors)).to eq(%i[E2 StandardError Exception Object BasicObject])
        expect(populated_blocks(e2_class).keys).to contain_exactly(:constant_path, :body)
        expect(e2_class[:blocks][:constant_path][:reachable]).to be_nil
        expect(children(e2_class, :constant_path).size).to eq(1)

        expect(constant_read_node8[:kind]).to eq(:constant_read)
        expect(constant_read_node8[:line]).to eql(20)
        expect(constant_read_node8[:fields].compact.size).to eq(2)
        expect(constant_read_node8[:fields].fetch(:name)).to eq(:E2)
        expect(constant_read_node8[:fields].fetch(:qualified)).to be(false)
        expect(populated_blocks(constant_read_node8)).to be_empty
        expect(e2_class[:blocks][:body][:reachable]).to be_nil
        expect(children(e2_class, :body).size).to eq(1)

        expect(scope_node5[:kind]).to eq(:scope)
        expect(scope_node5[:line]).to eql(20)
        expect(scope_node5[:fields].compact).to be_empty
        expect(populated_blocks(scope_node5).keys).to contain_exactly(:variables)
        expect(scope_node5[:blocks][:variables][:reachable]).to be_nil
        expect(children(scope_node5, :variables).size).to eq(1)

        expect(variable_definition_node16[:kind]).to eq(:variable_definition)
        expect(variable_definition_node16[:line]).to be_nil
        expect(variable_definition_node16[:fields].compact.size).to eq(2)
        expect(variable_definition_node16[:fields].fetch(:name)).to eq(:self)
        expect(variable_definition_node16[:fields].fetch(:type)).to eq(:"#<Class:E2>")
        expect(populated_blocks(variable_definition_node16)).to be_empty

        expect(e3_class[:kind]).to eq(:class)
        expect(e3_class[:line]).to eql(22)
        expect(e3_class[:fields].compact.size).to eq(2)
        expect(e3_class[:fields].fetch(:type)).to eq(:nil)
        expect(e3_class[:fields].fetch(:ancestors)).to eq(%i[E3 StandardError Exception Object BasicObject])
        expect(populated_blocks(e3_class).keys).to contain_exactly(:constant_path, :body)
        expect(e3_class[:blocks][:constant_path][:reachable]).to be_nil
        expect(children(e3_class, :constant_path).size).to eq(1)

        expect(constant_read_node9[:kind]).to eq(:constant_read)
        expect(constant_read_node9[:line]).to eql(22)
        expect(constant_read_node9[:fields].compact.size).to eq(2)
        expect(constant_read_node9[:fields].fetch(:name)).to eq(:E3)
        expect(constant_read_node9[:fields].fetch(:qualified)).to be(false)
        expect(populated_blocks(constant_read_node9)).to be_empty
        expect(e3_class[:blocks][:body][:reachable]).to be_nil
        expect(children(e3_class, :body).size).to eq(1)

        expect(scope_node6[:kind]).to eq(:scope)
        expect(scope_node6[:line]).to eql(22)
        expect(scope_node6[:fields].compact).to be_empty
        expect(populated_blocks(scope_node6).keys).to contain_exactly(:variables)
        expect(scope_node6[:blocks][:variables][:reachable]).to be_nil
        expect(children(scope_node6, :variables).size).to eq(1)

        expect(variable_definition_node17[:kind]).to eq(:variable_definition)
        expect(variable_definition_node17[:line]).to be_nil
        expect(variable_definition_node17[:fields].compact.size).to eq(2)
        expect(variable_definition_node17[:fields].fetch(:name)).to eq(:self)
        expect(variable_definition_node17[:fields].fetch(:type)).to eq(:"#<Class:E3>")
        expect(populated_blocks(variable_definition_node17)).to be_empty

        expect(e4_class[:kind]).to eq(:class)
        expect(e4_class[:line]).to eql(24)
        expect(e4_class[:fields].compact.size).to eq(2)
        expect(e4_class[:fields].fetch(:type)).to eq(:nil)
        expect(e4_class[:fields].fetch(:ancestors)).to eq(%i[E4 StandardError Exception Object BasicObject])
        expect(populated_blocks(e4_class).keys).to contain_exactly(:constant_path, :body)
        expect(e4_class[:blocks][:constant_path][:reachable]).to be_nil
        expect(children(e4_class, :constant_path).size).to eq(1)

        expect(constant_read_node10[:kind]).to eq(:constant_read)
        expect(constant_read_node10[:line]).to eql(24)
        expect(constant_read_node10[:fields].compact.size).to eq(2)
        expect(constant_read_node10[:fields].fetch(:name)).to eq(:E4)
        expect(constant_read_node10[:fields].fetch(:qualified)).to be(false)
        expect(populated_blocks(constant_read_node10)).to be_empty
        expect(e4_class[:blocks][:body][:reachable]).to be_nil
        expect(children(e4_class, :body).size).to eq(1)

        expect(scope_node7[:kind]).to eq(:scope)
        expect(scope_node7[:line]).to eql(24)
        expect(scope_node7[:fields].compact).to be_empty
        expect(populated_blocks(scope_node7).keys).to contain_exactly(:variables)
        expect(scope_node7[:blocks][:variables][:reachable]).to be_nil
        expect(children(scope_node7, :variables).size).to eq(1)

        expect(variable_definition_node18[:kind]).to eq(:variable_definition)
        expect(variable_definition_node18[:line]).to be_nil
        expect(variable_definition_node18[:fields].compact.size).to eq(2)
        expect(variable_definition_node18[:fields].fetch(:name)).to eq(:self)
        expect(variable_definition_node18[:fields].fetch(:type)).to eq(:"#<Class:E4>")
        expect(populated_blocks(variable_definition_node18)).to be_empty

        expect(e5_class[:kind]).to eq(:class)
        expect(e5_class[:line]).to eql(26)
        expect(e5_class[:fields].compact.size).to eq(1)
        expect(e5_class[:fields].fetch(:ancestors)).to eq(%i[E5 StandardError Exception Object BasicObject])
        expect(populated_blocks(e5_class).keys).to contain_exactly(:constant_path, :body)
        expect(e5_class[:blocks][:constant_path][:reachable]).to be_nil
        expect(children(e5_class, :constant_path).size).to eq(1)

        expect(constant_read_node11[:kind]).to eq(:constant_read)
        expect(constant_read_node11[:line]).to eql(26)
        expect(constant_read_node11[:fields].compact.size).to eq(2)
        expect(constant_read_node11[:fields].fetch(:name)).to eq(:E5)
        expect(constant_read_node11[:fields].fetch(:qualified)).to be(false)
        expect(populated_blocks(constant_read_node11)).to be_empty
        expect(children(e5_class, :body).size).to eq(1)

        expect(e5_class_scope[:kind]).to eq(:scope)
        expect(e5_class_scope[:line]).to eql(26)
        expect(e5_class_scope[:fields].compact).to be_empty
        expect(populated_blocks(e5_class_scope).keys).to contain_exactly(:variables, :body)
        expect(e5_class_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(e5_class_scope, :variables).size).to eq(1)

        expect(variable_definition_node19[:kind]).to eq(:variable_definition)
        expect(variable_definition_node19[:line]).to be_nil
        expect(variable_definition_node19[:fields].compact.size).to eq(2)
        expect(variable_definition_node19[:fields].fetch(:name)).to eq(:self)
        expect(variable_definition_node19[:fields].fetch(:type)).to eq(:"#<Class:E5>")
        expect(populated_blocks(variable_definition_node19)).to be_empty
        expect(children(e5_class_scope, :body).size).to eq(1)

        expect(initialize_method7[:kind]).to eq(:method_definition)
        expect(initialize_method7[:line]).to eql(27)
        expect(initialize_method7[:fields].compact.size).to eq(4)
        expect(initialize_method7[:fields].fetch(:name)).to eq(:initialize)
        expect(initialize_method7[:fields].fetch(:kind)).to eq(:def)
        expect(initialize_method7[:fields].fetch(:forwarding)).to be(false)
        expect(initialize_method7[:fields].fetch(:return_variable)).to eql(return_value9.fetch(:id))
        expect(populated_blocks(initialize_method7).keys).to contain_exactly(:body)
        expect(children(initialize_method7, :body).size).to eq(1)

        expect(initialize_method7_scope[:kind]).to eq(:scope)
        expect(initialize_method7_scope[:line]).to eql(27)
        expect(initialize_method7_scope[:fields].compact).to be_empty
        expect(populated_blocks(initialize_method7_scope).keys).to contain_exactly(:variables, :body)
        expect(initialize_method7_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(initialize_method7_scope, :variables).size).to eq(2)

        expect(variable_definition_node20[:kind]).to eq(:variable_definition)
        expect(variable_definition_node20[:line]).to be_nil
        expect(variable_definition_node20[:fields].compact.size).to eq(2)
        expect(variable_definition_node20[:fields].fetch(:name)).to eq(:self)
        expect(variable_definition_node20[:fields].fetch(:type)).to eq(:E5)
        expect(populated_blocks(variable_definition_node20)).to be_empty

        expect(return_value9[:kind]).to eq(:variable_definition)
        expect(return_value9[:line]).to be_nil
        expect(return_value9[:fields].compact.size).to eq(1)
        expect(return_value9[:fields].fetch(:type)).to eq(:never)
        expect(populated_blocks(return_value9)).to be_empty
        expect(initialize_method7_scope[:blocks][:body][:reachable]).to be_nil
        expect(children(initialize_method7_scope, :body).size).to eq(1)

        expect(raise_exception_node[:kind]).to eq(:raise_exception)
        expect(raise_exception_node[:line]).to eql(27)
        expect(raise_exception_node[:fields].compact.size).to eq(3)
        expect(raise_exception_node[:fields].fetch(:forwarding)).to be(false)
        expect(raise_exception_node[:fields].fetch(:exception_class)).to eq(:E1)
        expect(raise_exception_node[:fields].fetch(:callee)).to eql(initialize_method.fetch(:id))
        expect(populated_blocks(raise_exception_node).keys).to contain_exactly(:arguments)
        expect(raise_exception_node[:blocks][:arguments][:reachable]).to be_nil
        expect(children(raise_exception_node, :arguments).size).to eq(1)

        expect(argument_node[:kind]).to eq(:argument)
        expect(argument_node[:line]).to eql(27)
        expect(argument_node[:fields].compact).to be_empty
        expect(populated_blocks(argument_node).keys).to contain_exactly(:value)
        expect(argument_node[:blocks][:value][:reachable]).to be_nil
        expect(children(argument_node, :value).size).to eq(1)

        expect(constant_read_node12[:kind]).to eq(:constant_read)
        expect(constant_read_node12[:line]).to eql(27)
        expect(constant_read_node12[:fields].compact.size).to eq(4)
        expect(constant_read_node12[:fields].fetch(:name)).to eq(:E1)
        expect(constant_read_node12[:fields].fetch(:qualified)).to be(false)
        expect(constant_read_node12[:fields].fetch(:type)).to eq(:"#<Class:E1>")
        expect(constant_read_node12[:fields].fetch(:owners)).to match([:Object])
        expect(populated_blocks(constant_read_node12)).to be_empty

        expect(base_class[:kind]).to eq(:class)
        expect(base_class[:line]).to eql(29)
        expect(base_class[:fields].compact.size).to eq(1)
        expect(base_class[:fields].fetch(:ancestors)).to eq(%i[Base Object BasicObject])
        expect(populated_blocks(base_class).keys).to contain_exactly(:constant_path, :body)
        expect(base_class[:blocks][:constant_path][:reachable]).to be_nil
        expect(children(base_class, :constant_path).size).to eq(1)

        expect(constant_read_node13[:kind]).to eq(:constant_read)
        expect(constant_read_node13[:line]).to eql(29)
        expect(constant_read_node13[:fields].compact.size).to eq(2)
        expect(constant_read_node13[:fields].fetch(:name)).to eq(:Base)
        expect(constant_read_node13[:fields].fetch(:qualified)).to be(false)
        expect(populated_blocks(constant_read_node13)).to be_empty
        expect(children(base_class, :body).size).to eq(1)

        expect(base_class_scope[:kind]).to eq(:scope)
        expect(base_class_scope[:line]).to eql(29)
        expect(base_class_scope[:fields].compact).to be_empty
        expect(populated_blocks(base_class_scope).keys).to contain_exactly(:variables, :body)
        expect(base_class_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(base_class_scope, :variables).size).to eq(1)

        expect(variable_definition_node21[:kind]).to eq(:variable_definition)
        expect(variable_definition_node21[:line]).to be_nil
        expect(variable_definition_node21[:fields].compact.size).to eq(2)
        expect(variable_definition_node21[:fields].fetch(:name)).to eq(:self)
        expect(variable_definition_node21[:fields].fetch(:type)).to eq(:"#<Class:Base>")
        expect(populated_blocks(variable_definition_node21)).to be_empty
        expect(children(base_class_scope, :body).size).to eq(1)

        expect(m_method[:kind]).to eq(:method_definition)
        expect(m_method[:line]).to eql(30)
        expect(m_method[:fields].compact.size).to eq(4)
        expect(m_method[:fields].fetch(:name)).to eq(:m)
        expect(m_method[:fields].fetch(:kind)).to eq(:def)
        expect(m_method[:fields].fetch(:forwarding)).to be(false)
        expect(m_method[:fields].fetch(:return_variable)).to eql(return_value10.fetch(:id))
        expect(populated_blocks(m_method).keys).to contain_exactly(:body)
        expect(children(m_method, :body).size).to eq(1)

        expect(m_method_scope[:kind]).to eq(:scope)
        expect(m_method_scope[:line]).to eql(30)
        expect(m_method_scope[:fields].compact).to be_empty
        expect(populated_blocks(m_method_scope).keys).to contain_exactly(:variables, :body)
        expect(m_method_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(m_method_scope, :variables).size).to eq(2)

        expect(variable_definition_node22[:kind]).to eq(:variable_definition)
        expect(variable_definition_node22[:line]).to be_nil
        expect(variable_definition_node22[:fields].compact.size).to eq(2)
        expect(variable_definition_node22[:fields].fetch(:name)).to eq(:self)
        expect(variable_definition_node22[:fields].fetch(:type)).to eq(:Sub)
        expect(populated_blocks(variable_definition_node22)).to be_empty

        expect(return_value10[:kind]).to eq(:variable_definition)
        expect(return_value10[:line]).to be_nil
        expect(return_value10[:fields].compact.size).to eq(1)
        expect(return_value10[:fields].fetch(:type)).to eq(:never)
        expect(populated_blocks(return_value10)).to be_empty
        expect(m_method_scope[:blocks][:body][:reachable]).to be_nil
        expect(children(m_method_scope, :body).size).to eq(1)

        expect(raise_exception_node2[:kind]).to eq(:raise_exception)
        expect(raise_exception_node2[:line]).to eql(30)
        expect(raise_exception_node2[:fields].compact.size).to eq(3)
        expect(raise_exception_node2[:fields].fetch(:forwarding)).to be(false)
        expect(raise_exception_node2[:fields].fetch(:exception_class)).to eq(:E3)
        expect(raise_exception_node2[:fields].fetch(:callee)).to eql(initialize_method4.fetch(:id))
        expect(populated_blocks(raise_exception_node2).keys).to contain_exactly(:arguments)
        expect(raise_exception_node2[:blocks][:arguments][:reachable]).to be_nil
        expect(children(raise_exception_node2, :arguments).size).to eq(1)

        expect(argument_node2[:kind]).to eq(:argument)
        expect(argument_node2[:line]).to eql(30)
        expect(argument_node2[:fields].compact).to be_empty
        expect(populated_blocks(argument_node2).keys).to contain_exactly(:value)
        expect(argument_node2[:blocks][:value][:reachable]).to be_nil
        expect(children(argument_node2, :value).size).to eq(1)

        expect(constant_read_node14[:kind]).to eq(:constant_read)
        expect(constant_read_node14[:line]).to eql(30)
        expect(constant_read_node14[:fields].compact.size).to eq(4)
        expect(constant_read_node14[:fields].fetch(:name)).to eq(:E3)
        expect(constant_read_node14[:fields].fetch(:qualified)).to be(false)
        expect(constant_read_node14[:fields].fetch(:type)).to eq(:"#<Class:E3>")
        expect(constant_read_node14[:fields].fetch(:owners)).to match([:Object])
        expect(populated_blocks(constant_read_node14)).to be_empty

        expect(sub_class[:kind]).to eq(:class)
        expect(sub_class[:line]).to eql(32)
        expect(sub_class[:fields].compact.size).to eq(1)
        expect(sub_class[:fields].fetch(:ancestors)).to eq(%i[Sub Base Object BasicObject])
        expect(populated_blocks(sub_class).keys).to contain_exactly(:constant_path, :body)
        expect(sub_class[:blocks][:constant_path][:reachable]).to be_nil
        expect(children(sub_class, :constant_path).size).to eq(1)

        expect(constant_read_node15[:kind]).to eq(:constant_read)
        expect(constant_read_node15[:line]).to eql(32)
        expect(constant_read_node15[:fields].compact.size).to eq(2)
        expect(constant_read_node15[:fields].fetch(:name)).to eq(:Sub)
        expect(constant_read_node15[:fields].fetch(:qualified)).to be(false)
        expect(populated_blocks(constant_read_node15)).to be_empty
        expect(children(sub_class, :body).size).to eq(1)

        expect(sub_class_scope[:kind]).to eq(:scope)
        expect(sub_class_scope[:line]).to eql(32)
        expect(sub_class_scope[:fields].compact).to be_empty
        expect(populated_blocks(sub_class_scope).keys).to contain_exactly(:variables, :body)
        expect(sub_class_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(sub_class_scope, :variables).size).to eq(1)

        expect(variable_definition_node23[:kind]).to eq(:variable_definition)
        expect(variable_definition_node23[:line]).to be_nil
        expect(variable_definition_node23[:fields].compact.size).to eq(2)
        expect(variable_definition_node23[:fields].fetch(:name)).to eq(:self)
        expect(variable_definition_node23[:fields].fetch(:type)).to eq(:"#<Class:Sub>")
        expect(populated_blocks(variable_definition_node23)).to be_empty
        expect(children(sub_class_scope, :body).size).to eq(1)

        expect(m_method2[:kind]).to eq(:method_definition)
        expect(m_method2[:line]).to eql(33)
        expect(m_method2[:fields].compact.size).to eq(4)
        expect(m_method2[:fields].fetch(:name)).to eq(:m)
        expect(m_method2[:fields].fetch(:kind)).to eq(:def)
        expect(m_method2[:fields].fetch(:forwarding)).to be(false)
        expect(m_method2[:fields].fetch(:return_variable)).to eql(return_value11.fetch(:id))
        expect(populated_blocks(m_method2).keys).to contain_exactly(:block_parameter, :body)
        expect(m_method2[:blocks][:block_parameter][:reachable]).to be_nil
        expect(children(m_method2, :block_parameter).size).to eq(1)

        expect(parameter_node[:kind]).to eq(:parameter)
        expect(parameter_node[:line]).to be_nil
        expect(parameter_node[:fields].compact.size).to eq(1)
        expect(parameter_node[:fields].fetch(:variable)).to eql(return_value12.fetch(:id))
        expect(populated_blocks(parameter_node)).to be_empty
        expect(m_method2[:blocks][:body][:reachable]).to be_nil
        expect(children(m_method2, :body).size).to eq(1)

        expect(m_method2_scope[:kind]).to eq(:scope)
        expect(m_method2_scope[:line]).to eql(33)
        expect(m_method2_scope[:fields].compact).to be_empty
        expect(populated_blocks(m_method2_scope).keys).to contain_exactly(:variables, :body)
        expect(m_method2_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(m_method2_scope, :variables).size).to eq(3)

        expect(variable_definition_node24[:kind]).to eq(:variable_definition)
        expect(variable_definition_node24[:line]).to be_nil
        expect(variable_definition_node24[:fields].compact.size).to eq(2)
        expect(variable_definition_node24[:fields].fetch(:name)).to eq(:self)
        expect(variable_definition_node24[:fields].fetch(:type)).to eq(:Sub)
        expect(populated_blocks(variable_definition_node24)).to be_empty

        expect(return_value11[:kind]).to eq(:variable_definition)
        expect(return_value11[:line]).to be_nil
        expect(return_value11[:fields].compact.size).to eq(1)
        expect(return_value11[:fields].fetch(:type)).to eq(:never)
        expect(populated_blocks(return_value11)).to be_empty

        expect(return_value12[:kind]).to eq(:variable_definition)
        expect(return_value12[:line]).to be_nil
        expect(return_value12[:fields].compact.size).to eq(1)
        expect(return_value12[:fields].fetch(:type)).to eq(:nil)
        expect(populated_blocks(return_value12)).to be_empty
        expect(m_method2_scope[:blocks][:body][:reachable]).to be_nil
        expect(children(m_method2_scope, :body).size).to eq(1)

        expect(super_node[:kind]).to eq(:super)
        expect(super_node[:line]).to eql(33)
        expect(super_node[:fields].compact.size).to eq(3)
        expect(super_node[:fields].fetch(:forwarding)).to be(false)
        expect(super_node[:fields].fetch(:callee)).to eql(m_method.fetch(:id))
        expect(super_node[:fields].fetch(:type)).to eq(:never)
        expect(populated_blocks(super_node)).to be_empty

        expect(maker_class[:kind]).to eq(:class)
        expect(maker_class[:line]).to eql(35)
        expect(maker_class[:fields].compact.size).to eq(1)
        expect(maker_class[:fields].fetch(:ancestors)).to eq(%i[Maker Object BasicObject])
        expect(populated_blocks(maker_class).keys).to contain_exactly(:constant_path, :body)
        expect(maker_class[:blocks][:constant_path][:reachable]).to be_nil
        expect(children(maker_class, :constant_path).size).to eq(1)

        expect(constant_read_node16[:kind]).to eq(:constant_read)
        expect(constant_read_node16[:line]).to eql(35)
        expect(constant_read_node16[:fields].compact.size).to eq(2)
        expect(constant_read_node16[:fields].fetch(:name)).to eq(:Maker)
        expect(constant_read_node16[:fields].fetch(:qualified)).to be(false)
        expect(populated_blocks(constant_read_node16)).to be_empty
        expect(children(maker_class, :body).size).to eq(1)

        expect(maker_class_scope[:kind]).to eq(:scope)
        expect(maker_class_scope[:line]).to eql(35)
        expect(maker_class_scope[:fields].compact).to be_empty
        expect(populated_blocks(maker_class_scope).keys).to contain_exactly(:variables, :body)
        expect(maker_class_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(maker_class_scope, :variables).size).to eq(1)

        expect(variable_definition_node25[:kind]).to eq(:variable_definition)
        expect(variable_definition_node25[:line]).to be_nil
        expect(variable_definition_node25[:fields].compact.size).to eq(2)
        expect(variable_definition_node25[:fields].fetch(:name)).to eq(:self)
        expect(variable_definition_node25[:fields].fetch(:type)).to eq(:"#<Class:Maker>")
        expect(populated_blocks(variable_definition_node25)).to be_empty
        expect(children(maker_class_scope, :body).size).to eq(1)

        expect(initialize_method6[:kind]).to eq(:method_definition)
        expect(initialize_method6[:line]).to eql(36)
        expect(initialize_method6[:fields].compact.size).to eq(4)
        expect(initialize_method6[:fields].fetch(:name)).to eq(:initialize)
        expect(initialize_method6[:fields].fetch(:kind)).to eq(:def)
        expect(initialize_method6[:fields].fetch(:forwarding)).to be(false)
        expect(initialize_method6[:fields].fetch(:return_variable)).to eql(return_value13.fetch(:id))
        expect(populated_blocks(initialize_method6).keys).to contain_exactly(:body)
        expect(children(initialize_method6, :body).size).to eq(1)

        expect(initialize_method6_scope[:kind]).to eq(:scope)
        expect(initialize_method6_scope[:line]).to eql(36)
        expect(initialize_method6_scope[:fields].compact).to be_empty
        expect(populated_blocks(initialize_method6_scope).keys).to contain_exactly(:variables, :body)
        expect(initialize_method6_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(initialize_method6_scope, :variables).size).to eq(2)

        expect(variable_definition_node26[:kind]).to eq(:variable_definition)
        expect(variable_definition_node26[:line]).to be_nil
        expect(variable_definition_node26[:fields].compact.size).to eq(2)
        expect(variable_definition_node26[:fields].fetch(:name)).to eq(:self)
        expect(variable_definition_node26[:fields].fetch(:type)).to eq(:Maker)
        expect(populated_blocks(variable_definition_node26)).to be_empty

        expect(return_value13[:kind]).to eq(:variable_definition)
        expect(return_value13[:line]).to be_nil
        expect(return_value13[:fields].compact.size).to eq(1)
        expect(return_value13[:fields].fetch(:type)).to eq(:never)
        expect(populated_blocks(return_value13)).to be_empty
        expect(initialize_method6_scope[:blocks][:body][:reachable]).to be_nil
        expect(children(initialize_method6_scope, :body).size).to eq(1)

        expect(raise_exception_node3[:kind]).to eq(:raise_exception)
        expect(raise_exception_node3[:line]).to eql(36)
        expect(raise_exception_node3[:fields].compact.size).to eq(3)
        expect(raise_exception_node3[:fields].fetch(:forwarding)).to be(false)
        expect(raise_exception_node3[:fields].fetch(:exception_class)).to eq(:E4)
        expect(raise_exception_node3[:fields].fetch(:callee)).to eql(initialize_method5.fetch(:id))
        expect(populated_blocks(raise_exception_node3).keys).to contain_exactly(:arguments)
        expect(raise_exception_node3[:blocks][:arguments][:reachable]).to be_nil
        expect(children(raise_exception_node3, :arguments).size).to eq(1)

        expect(argument_node3[:kind]).to eq(:argument)
        expect(argument_node3[:line]).to eql(36)
        expect(argument_node3[:fields].compact).to be_empty
        expect(populated_blocks(argument_node3).keys).to contain_exactly(:value)
        expect(argument_node3[:blocks][:value][:reachable]).to be_nil
        expect(children(argument_node3, :value).size).to eq(1)

        expect(constant_read_node17[:kind]).to eq(:constant_read)
        expect(constant_read_node17[:line]).to eql(36)
        expect(constant_read_node17[:fields].compact.size).to eq(4)
        expect(constant_read_node17[:fields].fetch(:name)).to eq(:E4)
        expect(constant_read_node17[:fields].fetch(:qualified)).to be(false)
        expect(constant_read_node17[:fields].fetch(:type)).to eq(:"#<Class:E4>")
        expect(constant_read_node17[:fields].fetch(:owners)).to match([:Object])
        expect(populated_blocks(constant_read_node17)).to be_empty

        expect(each_one_method[:kind]).to eq(:method_definition)
        expect(each_one_method[:line]).to eql(38)
        expect(each_one_method[:fields].compact.size).to eq(4)
        expect(each_one_method[:fields].fetch(:name)).to eq(:each_one)
        expect(each_one_method[:fields].fetch(:kind)).to eq(:def)
        expect(each_one_method[:fields].fetch(:forwarding)).to be(false)
        expect(each_one_method[:fields].fetch(:return_variable)).to eql(return_value14.fetch(:id))
        expect(populated_blocks(each_one_method).keys).to contain_exactly(:block_parameter, :body)
        expect(each_one_method[:blocks][:block_parameter][:reachable]).to be_nil
        expect(children(each_one_method, :block_parameter).size).to eq(1)

        expect(parameter_node2[:kind]).to eq(:parameter)
        expect(parameter_node2[:line]).to be_nil
        expect(parameter_node2[:fields].compact.size).to eq(1)
        expect(parameter_node2[:fields].fetch(:variable)).to eql(return_value15.fetch(:id))
        expect(populated_blocks(parameter_node2)).to be_empty
        expect(each_one_method[:blocks][:body][:reachable]).to be_nil
        expect(children(each_one_method, :body).size).to eq(1)

        expect(each_one_method_scope[:kind]).to eq(:scope)
        expect(each_one_method_scope[:line]).to eql(38)
        expect(each_one_method_scope[:fields].compact).to be_empty
        expect(populated_blocks(each_one_method_scope).keys).to contain_exactly(:variables, :body)
        expect(each_one_method_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(each_one_method_scope, :variables).size).to eq(3)

        expect(variable_definition_node27[:kind]).to eq(:variable_definition)
        expect(variable_definition_node27[:line]).to be_nil
        expect(variable_definition_node27[:fields].compact.size).to eq(2)
        expect(variable_definition_node27[:fields].fetch(:name)).to eq(:self)
        expect(variable_definition_node27[:fields].fetch(:type)).to eq(:Object)
        expect(populated_blocks(variable_definition_node27)).to be_empty

        expect(return_value14[:kind]).to eq(:variable_definition)
        expect(return_value14[:line]).to be_nil
        expect(return_value14[:fields].compact.size).to eq(1)
        expect(return_value14[:fields].fetch(:type)).to eq(:never)
        expect(populated_blocks(return_value14)).to be_empty

        expect(return_value15[:kind]).to eq(:variable_definition)
        expect(return_value15[:line]).to be_nil
        expect(return_value15[:fields].compact.size).to eq(1)
        expect(return_value15[:fields].fetch(:type)).to eq(:"Proc[() -> never]")
        expect(populated_blocks(return_value15)).to be_empty
        expect(each_one_method_scope[:blocks][:body][:reachable]).to be_nil
        expect(children(each_one_method_scope, :body).size).to eq(1)

        expect(yield_node[:kind]).to eq(:yield)
        expect(yield_node[:line]).to eql(38)
        expect(yield_node[:fields].compact.size).to eq(3)
        expect(yield_node[:fields].fetch(:block_parameter)).to eql(return_value15.fetch(:id))
        expect(yield_node[:fields].fetch(:callees)).to match([eql(block_node2.fetch(:id))])
        expect(yield_node[:fields].fetch(:type)).to eq(:never)
        expect(populated_blocks(yield_node)).to be_empty

        expect(keep_method[:kind]).to eq(:method_definition)
        expect(keep_method[:line]).to eql(39)
        expect(keep_method[:fields].compact.size).to eq(4)
        expect(keep_method[:fields].fetch(:name)).to eq(:keep)
        expect(keep_method[:fields].fetch(:kind)).to eq(:def)
        expect(keep_method[:fields].fetch(:forwarding)).to be(false)
        expect(keep_method[:fields].fetch(:return_variable)).to eql(return_value16.fetch(:id))
        expect(populated_blocks(keep_method).keys).to contain_exactly(:block_parameter, :body)
        expect(keep_method[:blocks][:block_parameter][:reachable]).to be_nil
        expect(children(keep_method, :block_parameter).size).to eq(1)

        expect(parameter_node3[:kind]).to eq(:parameter)
        expect(parameter_node3[:line]).to eql(39)
        expect(parameter_node3[:fields].compact.size).to eq(1)
        expect(parameter_node3[:fields].fetch(:variable)).to eql(block_definition.fetch(:id))
        expect(populated_blocks(parameter_node3)).to be_empty
        expect(keep_method[:blocks][:body][:reachable]).to be_nil
        expect(children(keep_method, :body).size).to eq(1)

        expect(keep_method_scope[:kind]).to eq(:scope)
        expect(keep_method_scope[:line]).to eql(39)
        expect(keep_method_scope[:fields].compact).to be_empty
        expect(populated_blocks(keep_method_scope).keys).to contain_exactly(:variables, :body)
        expect(keep_method_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(keep_method_scope, :variables).size).to eq(3)

        expect(variable_definition_node28[:kind]).to eq(:variable_definition)
        expect(variable_definition_node28[:line]).to be_nil
        expect(variable_definition_node28[:fields].compact.size).to eq(2)
        expect(variable_definition_node28[:fields].fetch(:name)).to eq(:self)
        expect(variable_definition_node28[:fields].fetch(:type)).to eq(:Object)
        expect(populated_blocks(variable_definition_node28)).to be_empty

        expect(block_definition[:kind]).to eq(:variable_definition)
        expect(block_definition[:line]).to be_nil
        expect(block_definition[:fields].compact.size).to eq(2)
        expect(block_definition[:fields].fetch(:name)).to eq(:block)
        expect(block_definition[:fields].fetch(:type)).to eq(:"Proc[() -> never]")
        expect(populated_blocks(block_definition)).to be_empty

        expect(return_value16[:kind]).to eq(:variable_definition)
        expect(return_value16[:line]).to be_nil
        expect(return_value16[:fields].compact.size).to eq(1)
        expect(return_value16[:fields].fetch(:type)).to eq(:"Proc[() -> never]")
        expect(populated_blocks(return_value16)).to be_empty
        expect(keep_method_scope[:blocks][:body][:reachable]).to be_nil
        expect(children(keep_method_scope, :body).size).to eq(1)

        expect(local_variable_read_node[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node[:line]).to eql(39)
        expect(local_variable_read_node[:fields].compact.size).to eq(2)
        expect(local_variable_read_node[:fields].fetch(:variable)).to eql(block_definition.fetch(:id))
        expect(local_variable_read_node[:fields].fetch(:type)).to eq(:"Proc[() -> never]")
        expect(populated_blocks(local_variable_read_node)).to be_empty

        expect(write_c[:kind]).to eq(:write)
        expect(write_c[:line]).to eql(40)
        expect(write_c[:fields].compact).to be_empty
        expect(populated_blocks(write_c).keys).to contain_exactly(:target, :value)
        expect(write_c[:blocks][:target][:reachable]).to be_nil
        expect(children(write_c, :target).size).to eq(1)

        expect(local_variable_target_node[:kind]).to eq(:local_variable_target)
        expect(local_variable_target_node[:line]).to eql(40)
        expect(local_variable_target_node[:fields].compact.size).to eq(1)
        expect(local_variable_target_node[:fields].fetch(:variable)).to eql(c_definition.fetch(:id))
        expect(populated_blocks(local_variable_target_node)).to be_empty
        expect(write_c[:blocks][:value][:reachable]).to be_nil
        expect(children(write_c, :value).size).to eq(1)

        expect(true_kind_node[:kind]).to eq(true_kind)
        expect(true_kind_node[:line]).to eql(40)
        expect(true_kind_node[:fields].compact).to be_empty
        expect(populated_blocks(true_kind_node)).to be_empty

        expect(begin_node[:kind]).to eq(:begin)
        expect(begin_node[:line]).to eql(41)
        expect(begin_node[:fields].compact.size).to eq(1)
        expect(begin_node[:fields].fetch(:type)).to eq(:nil)
        expect(populated_blocks(begin_node).keys).to contain_exactly(:statements, :rescue_clauses)
        expect(children(begin_node, :statements).size).to eq(1)

        expect(conditional[:kind]).to eq(:if)
        expect(conditional[:line]).to eql(42)
        expect(conditional[:fields].compact.size).to eq(1)
        expect(conditional[:fields].fetch(:type)).to eq(:never)
        expect(populated_blocks(conditional).keys).to contain_exactly(:predicate, :subsequent, :statements)
        expect(conditional[:blocks][:predicate][:reachable]).to be_nil
        expect(children(conditional, :predicate).size).to eq(1)

        expect(local_variable_read_node2[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node2[:line]).to eql(42)
        expect(local_variable_read_node2[:fields].compact.size).to eq(2)
        expect(local_variable_read_node2[:fields].fetch(:variable)).to eql(c_definition.fetch(:id))
        expect(local_variable_read_node2[:fields].fetch(:type)).to eq(:Bool)
        expect(populated_blocks(local_variable_read_node2)).to be_empty
        expect(conditional[:blocks][:subsequent][:reachable]).to be(true)
        expect(children(conditional, :subsequent).size).to eq(1)

        expect(conditional2[:kind]).to eq(:if)
        expect(conditional2[:line]).to eql(44)
        expect(conditional2[:fields].compact.size).to eq(1)
        expect(conditional2[:fields].fetch(:type)).to eq(:never)
        expect(populated_blocks(conditional2).keys).to contain_exactly(:predicate, :subsequent, :statements)
        expect(conditional2[:blocks][:predicate][:reachable]).to be_nil
        expect(children(conditional2, :predicate).size).to eq(1)

        expect(local_variable_read_node3[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node3[:line]).to eql(44)
        expect(local_variable_read_node3[:fields].compact.size).to eq(2)
        expect(local_variable_read_node3[:fields].fetch(:variable)).to eql(c_definition.fetch(:id))
        expect(local_variable_read_node3[:fields].fetch(:type)).to eq(:Bool)
        expect(populated_blocks(local_variable_read_node3)).to be_empty
        expect(conditional2[:blocks][:subsequent][:reachable]).to be(true)
        expect(children(conditional2, :subsequent).size).to eq(1)

        expect(conditional3[:kind]).to eq(:if)
        expect(conditional3[:line]).to eql(46)
        expect(conditional3[:fields].compact.size).to eq(1)
        expect(conditional3[:fields].fetch(:type)).to eq(:never)
        expect(populated_blocks(conditional3).keys).to contain_exactly(:predicate, :subsequent, :statements)
        expect(conditional3[:blocks][:predicate][:reachable]).to be_nil
        expect(children(conditional3, :predicate).size).to eq(1)

        expect(local_variable_read_node4[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node4[:line]).to eql(46)
        expect(local_variable_read_node4[:fields].compact.size).to eq(2)
        expect(local_variable_read_node4[:fields].fetch(:variable)).to eql(c_definition.fetch(:id))
        expect(local_variable_read_node4[:fields].fetch(:type)).to eq(:Bool)
        expect(populated_blocks(local_variable_read_node4)).to be_empty
        expect(conditional3[:blocks][:subsequent][:reachable]).to be(true)
        expect(children(conditional3, :subsequent).size).to eq(1)

        expect(conditional4[:kind]).to eq(:if)
        expect(conditional4[:line]).to eql(48)
        expect(conditional4[:fields].compact.size).to eq(1)
        expect(conditional4[:fields].fetch(:type)).to eq(:never)
        expect(populated_blocks(conditional4).keys).to contain_exactly(:predicate, :subsequent, :statements)
        expect(conditional4[:blocks][:predicate][:reachable]).to be_nil
        expect(children(conditional4, :predicate).size).to eq(1)

        expect(local_variable_read_node5[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node5[:line]).to eql(48)
        expect(local_variable_read_node5[:fields].compact.size).to eq(2)
        expect(local_variable_read_node5[:fields].fetch(:variable)).to eql(c_definition.fetch(:id))
        expect(local_variable_read_node5[:fields].fetch(:type)).to eq(:Bool)
        expect(populated_blocks(local_variable_read_node5)).to be_empty
        expect(conditional4[:blocks][:subsequent][:reachable]).to be(true)
        expect(children(conditional4, :subsequent).size).to eq(1)

        expect(raise_exception_node4[:kind]).to eq(:raise_exception)
        expect(raise_exception_node4[:line]).to eql(51)
        expect(raise_exception_node4[:fields].compact.size).to eq(3)
        expect(raise_exception_node4[:fields].fetch(:forwarding)).to be(false)
        expect(raise_exception_node4[:fields].fetch(:exception_class)).to eq(:E5)
        expect(raise_exception_node4[:fields].fetch(:callee)).to eql(initialize_method7.fetch(:id))
        expect(populated_blocks(raise_exception_node4).keys).to contain_exactly(:arguments)
        expect(raise_exception_node4[:blocks][:arguments][:reachable]).to be_nil
        expect(children(raise_exception_node4, :arguments).size).to eq(1)

        expect(argument_node4[:kind]).to eq(:argument)
        expect(argument_node4[:line]).to eql(51)
        expect(argument_node4[:fields].compact).to be_empty
        expect(populated_blocks(argument_node4).keys).to contain_exactly(:value)
        expect(argument_node4[:blocks][:value][:reachable]).to be_nil
        expect(children(argument_node4, :value).size).to eq(1)

        expect(constant_read_node18[:kind]).to eq(:constant_read)
        expect(constant_read_node18[:line]).to eql(51)
        expect(constant_read_node18[:fields].compact.size).to eq(4)
        expect(constant_read_node18[:fields].fetch(:name)).to eq(:E5)
        expect(constant_read_node18[:fields].fetch(:qualified)).to be(false)
        expect(constant_read_node18[:fields].fetch(:type)).to eq(:"#<Class:E5>")
        expect(constant_read_node18[:fields].fetch(:owners)).to match([:Object])
        expect(populated_blocks(constant_read_node18)).to be_empty
        expect(conditional4[:blocks][:statements][:reachable]).to be(true)
        expect(children(conditional4, :statements).size).to eq(1)

        expect(call_node[:kind]).to eq(:call)
        expect(call_node[:line]).to eql(49)
        expect(call_node[:fields].compact.size).to eq(6)
        expect(call_node[:fields].fetch(:name)).to eq(:new)
        expect(call_node[:fields].fetch(:safe_navigation)).to be(false)
        expect(call_node[:fields].fetch(:forwarding)).to be(false)
        expect(call_node[:fields].fetch(:attribute_write)).to be(false)
        expect(call_node[:fields].fetch(:callee)).to eql(new_method2.fetch(:id))
        expect(call_node[:fields].fetch(:type)).to eq(:never)
        expect(populated_blocks(call_node).keys).to contain_exactly(:receiver)
        expect(call_node[:blocks][:receiver][:reachable]).to be_nil
        expect(children(call_node, :receiver).size).to eq(1)

        expect(constant_read_node19[:kind]).to eq(:constant_read)
        expect(constant_read_node19[:line]).to eql(49)
        expect(constant_read_node19[:fields].compact.size).to eq(4)
        expect(constant_read_node19[:fields].fetch(:name)).to eq(:Maker)
        expect(constant_read_node19[:fields].fetch(:qualified)).to be(false)
        expect(constant_read_node19[:fields].fetch(:type)).to eq(:"#<Class:Maker>")
        expect(constant_read_node19[:fields].fetch(:owners)).to match([:Object])
        expect(populated_blocks(constant_read_node19)).to be_empty
        expect(conditional3[:blocks][:statements][:reachable]).to be(true)
        expect(children(conditional3, :statements).size).to eq(1)

        expect(m_call[:kind]).to eq(:call)
        expect(m_call[:line]).to eql(47)
        expect(m_call[:fields].compact.size).to eq(6)
        expect(m_call[:fields].fetch(:name)).to eq(:m)
        expect(m_call[:fields].fetch(:safe_navigation)).to be(false)
        expect(m_call[:fields].fetch(:forwarding)).to be(false)
        expect(m_call[:fields].fetch(:attribute_write)).to be(false)
        expect(m_call[:fields].fetch(:callee)).to eql(m_method2.fetch(:id))
        expect(m_call[:fields].fetch(:type)).to eq(:never)
        expect(populated_blocks(m_call).keys).to contain_exactly(:receiver)
        expect(m_call[:blocks][:receiver][:reachable]).to be_nil
        expect(children(m_call, :receiver).size).to eq(1)

        expect(call_node2[:kind]).to eq(:call)
        expect(call_node2[:line]).to eql(47)
        expect(call_node2[:fields].compact.size).to eq(6)
        expect(call_node2[:fields].fetch(:name)).to eq(:new)
        expect(call_node2[:fields].fetch(:safe_navigation)).to be(false)
        expect(call_node2[:fields].fetch(:forwarding)).to be(false)
        expect(call_node2[:fields].fetch(:attribute_write)).to be(false)
        expect(call_node2[:fields].fetch(:callee)).to eql(new_method.fetch(:id))
        expect(call_node2[:fields].fetch(:type)).to eq(:Sub)
        expect(populated_blocks(call_node2).keys).to contain_exactly(:receiver)
        expect(call_node2[:blocks][:receiver][:reachable]).to be_nil
        expect(children(call_node2, :receiver).size).to eq(1)

        expect(constant_read_node20[:kind]).to eq(:constant_read)
        expect(constant_read_node20[:line]).to eql(47)
        expect(constant_read_node20[:fields].compact.size).to eq(4)
        expect(constant_read_node20[:fields].fetch(:name)).to eq(:Sub)
        expect(constant_read_node20[:fields].fetch(:qualified)).to be(false)
        expect(constant_read_node20[:fields].fetch(:type)).to eq(:"#<Class:Sub>")
        expect(constant_read_node20[:fields].fetch(:owners)).to match([:Object])
        expect(populated_blocks(constant_read_node20)).to be_empty
        expect(conditional2[:blocks][:statements][:reachable]).to be(true)
        expect(children(conditional2, :statements).size).to eq(1)

        expect(call_call[:kind]).to eq(:call)
        expect(call_call[:line]).to eql(45)
        expect(call_call[:fields].compact.size).to eq(6)
        expect(call_call[:fields].fetch(:name)).to eq(:call)
        expect(call_call[:fields].fetch(:safe_navigation)).to be(false)
        expect(call_call[:fields].fetch(:forwarding)).to be(false)
        expect(call_call[:fields].fetch(:attribute_write)).to be(false)
        expect(call_call[:fields].fetch(:callee)).to eql(call_method.fetch(:id))
        expect(call_call[:fields].fetch(:type)).to eq(:never)
        expect(populated_blocks(call_call).keys).to contain_exactly(:receiver)
        expect(children(call_call, :receiver).size).to eq(1)

        expect(keep_call[:kind]).to eq(:call)
        expect(keep_call[:line]).to eql(45)
        expect(keep_call[:fields].compact.size).to eq(6)
        expect(keep_call[:fields].fetch(:name)).to eq(:keep)
        expect(keep_call[:fields].fetch(:safe_navigation)).to be(false)
        expect(keep_call[:fields].fetch(:forwarding)).to be(false)
        expect(keep_call[:fields].fetch(:attribute_write)).to be(false)
        expect(keep_call[:fields].fetch(:callee)).to eql(keep_method.fetch(:id))
        expect(keep_call[:fields].fetch(:type)).to eq(:"Proc[() -> never]")
        expect(populated_blocks(keep_call).keys).to contain_exactly(:block)
        expect(children(keep_call, :block).size).to eq(1)

        expect(block_node[:kind]).to eq(:block)
        expect(block_node[:line]).to eql(45)
        expect(block_node[:fields].compact.size).to eq(2)
        expect(block_node[:fields].fetch(:trailing_comma)).to be(false)
        expect(block_node[:fields].fetch(:return_variable)).to eql(return_value18.fetch(:id))
        expect(populated_blocks(block_node).keys).to contain_exactly(:body)
        expect(block_node[:blocks][:body][:reachable]).to be_nil
        expect(children(block_node, :body).size).to eq(1)

        expect(block_scope[:kind]).to eq(:scope)
        expect(block_scope[:line]).to eql(45)
        expect(block_scope[:fields].compact).to be_empty
        expect(populated_blocks(block_scope).keys).to contain_exactly(:variables, :body)
        expect(block_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(block_scope, :variables).size).to eq(1)

        expect(return_value18[:kind]).to eq(:variable_definition)
        expect(return_value18[:line]).to be_nil
        expect(return_value18[:fields].compact.size).to eq(1)
        expect(return_value18[:fields].fetch(:type)).to eq(:never)
        expect(populated_blocks(return_value18)).to be_empty
        expect(block_scope[:blocks][:body][:reachable]).to be_nil
        expect(children(block_scope, :body).size).to eq(1)

        expect(raise_exception_node5[:kind]).to eq(:raise_exception)
        expect(raise_exception_node5[:line]).to eql(45)
        expect(raise_exception_node5[:fields].compact.size).to eq(3)
        expect(raise_exception_node5[:fields].fetch(:forwarding)).to be(false)
        expect(raise_exception_node5[:fields].fetch(:exception_class)).to eq(:E2)
        expect(raise_exception_node5[:fields].fetch(:callee)).to eql(initialize_method2.fetch(:id))
        expect(populated_blocks(raise_exception_node5).keys).to contain_exactly(:arguments)
        expect(raise_exception_node5[:blocks][:arguments][:reachable]).to be_nil
        expect(children(raise_exception_node5, :arguments).size).to eq(1)

        expect(argument_node5[:kind]).to eq(:argument)
        expect(argument_node5[:line]).to eql(45)
        expect(argument_node5[:fields].compact).to be_empty
        expect(populated_blocks(argument_node5).keys).to contain_exactly(:value)
        expect(argument_node5[:blocks][:value][:reachable]).to be_nil
        expect(children(argument_node5, :value).size).to eq(1)

        expect(constant_read_node21[:kind]).to eq(:constant_read)
        expect(constant_read_node21[:line]).to eql(45)
        expect(constant_read_node21[:fields].compact.size).to eq(4)
        expect(constant_read_node21[:fields].fetch(:name)).to eq(:E2)
        expect(constant_read_node21[:fields].fetch(:qualified)).to be(false)
        expect(constant_read_node21[:fields].fetch(:type)).to eq(:"#<Class:E2>")
        expect(constant_read_node21[:fields].fetch(:owners)).to match([:Object])
        expect(populated_blocks(constant_read_node21)).to be_empty
        expect(conditional[:blocks][:statements][:reachable]).to be(true)
        expect(children(conditional, :statements).size).to eq(1)

        expect(each_one_call[:kind]).to eq(:call)
        expect(each_one_call[:line]).to eql(43)
        expect(each_one_call[:fields].compact.size).to eq(6)
        expect(each_one_call[:fields].fetch(:name)).to eq(:each_one)
        expect(each_one_call[:fields].fetch(:safe_navigation)).to be(false)
        expect(each_one_call[:fields].fetch(:forwarding)).to be(false)
        expect(each_one_call[:fields].fetch(:attribute_write)).to be(false)
        expect(each_one_call[:fields].fetch(:callee)).to eql(each_one_method.fetch(:id))
        expect(each_one_call[:fields].fetch(:type)).to eq(:never)
        expect(populated_blocks(each_one_call).keys).to contain_exactly(:block)
        expect(children(each_one_call, :block).size).to eq(1)

        expect(block_node2[:kind]).to eq(:block)
        expect(block_node2[:line]).to eql(43)
        expect(block_node2[:fields].compact.size).to eq(2)
        expect(block_node2[:fields].fetch(:trailing_comma)).to be(false)
        expect(block_node2[:fields].fetch(:return_variable)).to eql(return_value17.fetch(:id))
        expect(populated_blocks(block_node2).keys).to contain_exactly(:body)
        expect(block_node2[:blocks][:body][:reachable]).to be_nil
        expect(children(block_node2, :body).size).to eq(1)

        expect(block_node2_scope[:kind]).to eq(:scope)
        expect(block_node2_scope[:line]).to eql(43)
        expect(block_node2_scope[:fields].compact).to be_empty
        expect(populated_blocks(block_node2_scope).keys).to contain_exactly(:variables, :body)
        expect(block_node2_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(block_node2_scope, :variables).size).to eq(1)

        expect(return_value17[:kind]).to eq(:variable_definition)
        expect(return_value17[:line]).to be_nil
        expect(return_value17[:fields].compact.size).to eq(1)
        expect(return_value17[:fields].fetch(:type)).to eq(:never)
        expect(populated_blocks(return_value17)).to be_empty
        expect(block_node2_scope[:blocks][:body][:reachable]).to be_nil
        expect(children(block_node2_scope, :body).size).to eq(1)

        expect(raise_exception_node6[:kind]).to eq(:raise_exception)
        expect(raise_exception_node6[:line]).to eql(43)
        expect(raise_exception_node6[:fields].compact.size).to eq(3)
        expect(raise_exception_node6[:fields].fetch(:forwarding)).to be(false)
        expect(raise_exception_node6[:fields].fetch(:exception_class)).to eq(:E1)
        expect(raise_exception_node6[:fields].fetch(:callee)).to eql(initialize_method.fetch(:id))
        expect(populated_blocks(raise_exception_node6).keys).to contain_exactly(:arguments)
        expect(raise_exception_node6[:blocks][:arguments][:reachable]).to be_nil
        expect(children(raise_exception_node6, :arguments).size).to eq(1)

        expect(argument_node6[:kind]).to eq(:argument)
        expect(argument_node6[:line]).to eql(43)
        expect(argument_node6[:fields].compact).to be_empty
        expect(populated_blocks(argument_node6).keys).to contain_exactly(:value)
        expect(argument_node6[:blocks][:value][:reachable]).to be_nil
        expect(children(argument_node6, :value).size).to eq(1)

        expect(constant_read_node22[:kind]).to eq(:constant_read)
        expect(constant_read_node22[:line]).to eql(43)
        expect(constant_read_node22[:fields].compact.size).to eq(4)
        expect(constant_read_node22[:fields].fetch(:name)).to eq(:E1)
        expect(constant_read_node22[:fields].fetch(:qualified)).to be(false)
        expect(constant_read_node22[:fields].fetch(:type)).to eq(:"#<Class:E1>")
        expect(constant_read_node22[:fields].fetch(:owners)).to match([:Object])
        expect(populated_blocks(constant_read_node22)).to be_empty
        expect(children(begin_node, :rescue_clauses).size).to eq(5)

        expect(rescue_node[:kind]).to eq(:rescue)
        expect(rescue_node[:line]).to eql(53)
        expect(rescue_node[:fields].compact.size).to eq(2)
        expect(rescue_node[:fields].fetch(:variable)).to eql(e_definition.fetch(:id))
        expect(rescue_node[:fields].fetch(:exception_class)).to eq(:E1)
        expect(populated_blocks(rescue_node).keys).to contain_exactly(:exceptions, :variables, :statements)
        expect(rescue_node[:blocks][:exceptions][:reachable]).to be(true)
        expect(children(rescue_node, :exceptions).size).to eq(1)

        expect(constant_read_node23[:kind]).to eq(:constant_read)
        expect(constant_read_node23[:line]).to eql(53)
        expect(constant_read_node23[:fields].compact.size).to eq(4)
        expect(constant_read_node23[:fields].fetch(:name)).to eq(:E1)
        expect(constant_read_node23[:fields].fetch(:qualified)).to be(false)
        expect(constant_read_node23[:fields].fetch(:type)).to eq(:"#<Class:E1>")
        expect(constant_read_node23[:fields].fetch(:owners)).to match([:Object])
        expect(populated_blocks(constant_read_node23)).to be_empty
        expect(rescue_node[:blocks][:variables][:reachable]).to be_nil
        expect(children(rescue_node, :variables).size).to eq(1)

        expect(e_definition[:kind]).to eq(:variable_definition)
        expect(e_definition[:line]).to be_nil
        expect(e_definition[:fields].compact.size).to eq(2)
        expect(e_definition[:fields].fetch(:name)).to eq(:e)
        expect(e_definition[:fields].fetch(:type)).to eq(:E1)
        expect(populated_blocks(e_definition)).to be_empty
        expect(rescue_node[:blocks][:statements][:reachable]).to be(true)
        expect(children(rescue_node, :statements).size).to eq(2)

        expect(local_variable_read_node6[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node6[:line]).to eql(54)
        expect(local_variable_read_node6[:fields].compact.size).to eq(2)
        expect(local_variable_read_node6[:fields].fetch(:variable)).to eql(e_definition.fetch(:id))
        expect(local_variable_read_node6[:fields].fetch(:type)).to eq(:E1)
        expect(populated_blocks(local_variable_read_node6)).to be_empty

        expect(nil_node[:kind]).to eq(:nil)
        expect(nil_node[:line]).to eql(54)
        expect(nil_node[:fields].compact).to be_empty
        expect(populated_blocks(nil_node)).to be_empty

        expect(rescue_node2[:kind]).to eq(:rescue)
        expect(rescue_node2[:line]).to eql(55)
        expect(rescue_node2[:fields].compact.size).to eq(2)
        expect(rescue_node2[:fields].fetch(:variable)).to eql(e_definition2.fetch(:id))
        expect(rescue_node2[:fields].fetch(:exception_class)).to eq(:E2)
        expect(populated_blocks(rescue_node2).keys).to contain_exactly(:exceptions, :variables, :statements)
        expect(rescue_node2[:blocks][:exceptions][:reachable]).to be(true)
        expect(children(rescue_node2, :exceptions).size).to eq(1)

        expect(constant_read_node24[:kind]).to eq(:constant_read)
        expect(constant_read_node24[:line]).to eql(55)
        expect(constant_read_node24[:fields].compact.size).to eq(4)
        expect(constant_read_node24[:fields].fetch(:name)).to eq(:E2)
        expect(constant_read_node24[:fields].fetch(:qualified)).to be(false)
        expect(constant_read_node24[:fields].fetch(:type)).to eq(:"#<Class:E2>")
        expect(constant_read_node24[:fields].fetch(:owners)).to match([:Object])
        expect(populated_blocks(constant_read_node24)).to be_empty
        expect(rescue_node2[:blocks][:variables][:reachable]).to be_nil
        expect(children(rescue_node2, :variables).size).to eq(1)

        expect(e_definition2[:kind]).to eq(:variable_definition)
        expect(e_definition2[:line]).to be_nil
        expect(e_definition2[:fields].compact.size).to eq(2)
        expect(e_definition2[:fields].fetch(:name)).to eq(:e)
        expect(e_definition2[:fields].fetch(:type)).to eq(:E2)
        expect(populated_blocks(e_definition2)).to be_empty
        expect(rescue_node2[:blocks][:statements][:reachable]).to be(true)
        expect(children(rescue_node2, :statements).size).to eq(2)

        expect(local_variable_read_node7[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node7[:line]).to eql(56)
        expect(local_variable_read_node7[:fields].compact.size).to eq(2)
        expect(local_variable_read_node7[:fields].fetch(:variable)).to eql(e_definition2.fetch(:id))
        expect(local_variable_read_node7[:fields].fetch(:type)).to eq(:E2)
        expect(populated_blocks(local_variable_read_node7)).to be_empty

        expect(nil_node2[:kind]).to eq(:nil)
        expect(nil_node2[:line]).to eql(56)
        expect(nil_node2[:fields].compact).to be_empty
        expect(populated_blocks(nil_node2)).to be_empty

        expect(rescue_node3[:kind]).to eq(:rescue)
        expect(rescue_node3[:line]).to eql(57)
        expect(rescue_node3[:fields].compact.size).to eq(2)
        expect(rescue_node3[:fields].fetch(:variable)).to eql(e_definition3.fetch(:id))
        expect(rescue_node3[:fields].fetch(:exception_class)).to eq(:E3)
        expect(populated_blocks(rescue_node3).keys).to contain_exactly(:exceptions, :variables, :statements)
        expect(rescue_node3[:blocks][:exceptions][:reachable]).to be(true)
        expect(children(rescue_node3, :exceptions).size).to eq(1)

        expect(constant_read_node25[:kind]).to eq(:constant_read)
        expect(constant_read_node25[:line]).to eql(57)
        expect(constant_read_node25[:fields].compact.size).to eq(4)
        expect(constant_read_node25[:fields].fetch(:name)).to eq(:E3)
        expect(constant_read_node25[:fields].fetch(:qualified)).to be(false)
        expect(constant_read_node25[:fields].fetch(:type)).to eq(:"#<Class:E3>")
        expect(constant_read_node25[:fields].fetch(:owners)).to match([:Object])
        expect(populated_blocks(constant_read_node25)).to be_empty
        expect(rescue_node3[:blocks][:variables][:reachable]).to be_nil
        expect(children(rescue_node3, :variables).size).to eq(1)

        expect(e_definition3[:kind]).to eq(:variable_definition)
        expect(e_definition3[:line]).to be_nil
        expect(e_definition3[:fields].compact.size).to eq(2)
        expect(e_definition3[:fields].fetch(:name)).to eq(:e)
        expect(e_definition3[:fields].fetch(:type)).to eq(:E3)
        expect(populated_blocks(e_definition3)).to be_empty
        expect(rescue_node3[:blocks][:statements][:reachable]).to be(true)
        expect(children(rescue_node3, :statements).size).to eq(2)

        expect(local_variable_read_node8[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node8[:line]).to eql(58)
        expect(local_variable_read_node8[:fields].compact.size).to eq(2)
        expect(local_variable_read_node8[:fields].fetch(:variable)).to eql(e_definition3.fetch(:id))
        expect(local_variable_read_node8[:fields].fetch(:type)).to eq(:E3)
        expect(populated_blocks(local_variable_read_node8)).to be_empty

        expect(nil_node3[:kind]).to eq(:nil)
        expect(nil_node3[:line]).to eql(58)
        expect(nil_node3[:fields].compact).to be_empty
        expect(populated_blocks(nil_node3)).to be_empty

        expect(rescue_node4[:kind]).to eq(:rescue)
        expect(rescue_node4[:line]).to eql(59)
        expect(rescue_node4[:fields].compact.size).to eq(2)
        expect(rescue_node4[:fields].fetch(:variable)).to eql(e_definition4.fetch(:id))
        expect(rescue_node4[:fields].fetch(:exception_class)).to eq(:E4)
        expect(populated_blocks(rescue_node4).keys).to contain_exactly(:exceptions, :variables, :statements)
        expect(rescue_node4[:blocks][:exceptions][:reachable]).to be(true)
        expect(children(rescue_node4, :exceptions).size).to eq(1)

        expect(constant_read_node26[:kind]).to eq(:constant_read)
        expect(constant_read_node26[:line]).to eql(59)
        expect(constant_read_node26[:fields].compact.size).to eq(4)
        expect(constant_read_node26[:fields].fetch(:name)).to eq(:E4)
        expect(constant_read_node26[:fields].fetch(:qualified)).to be(false)
        expect(constant_read_node26[:fields].fetch(:type)).to eq(:"#<Class:E4>")
        expect(constant_read_node26[:fields].fetch(:owners)).to match([:Object])
        expect(populated_blocks(constant_read_node26)).to be_empty
        expect(rescue_node4[:blocks][:variables][:reachable]).to be_nil
        expect(children(rescue_node4, :variables).size).to eq(1)

        expect(e_definition4[:kind]).to eq(:variable_definition)
        expect(e_definition4[:line]).to be_nil
        expect(e_definition4[:fields].compact.size).to eq(2)
        expect(e_definition4[:fields].fetch(:name)).to eq(:e)
        expect(e_definition4[:fields].fetch(:type)).to eq(:E4)
        expect(populated_blocks(e_definition4)).to be_empty
        expect(rescue_node4[:blocks][:statements][:reachable]).to be(true)
        expect(children(rescue_node4, :statements).size).to eq(2)

        expect(local_variable_read_node9[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node9[:line]).to eql(60)
        expect(local_variable_read_node9[:fields].compact.size).to eq(2)
        expect(local_variable_read_node9[:fields].fetch(:variable)).to eql(e_definition4.fetch(:id))
        expect(local_variable_read_node9[:fields].fetch(:type)).to eq(:E4)
        expect(populated_blocks(local_variable_read_node9)).to be_empty

        expect(nil_node4[:kind]).to eq(:nil)
        expect(nil_node4[:line]).to eql(60)
        expect(nil_node4[:fields].compact).to be_empty
        expect(populated_blocks(nil_node4)).to be_empty

        expect(rescue_node5[:kind]).to eq(:rescue)
        expect(rescue_node5[:line]).to eql(61)
        expect(rescue_node5[:fields].compact.size).to eq(2)
        expect(rescue_node5[:fields].fetch(:variable)).to eql(e_definition5.fetch(:id))
        expect(rescue_node5[:fields].fetch(:exception_class)).to eq(:E5)
        expect(populated_blocks(rescue_node5).keys).to contain_exactly(:exceptions, :variables, :statements)
        expect(rescue_node5[:blocks][:exceptions][:reachable]).to be(true)
        expect(children(rescue_node5, :exceptions).size).to eq(1)

        expect(constant_read_node27[:kind]).to eq(:constant_read)
        expect(constant_read_node27[:line]).to eql(61)
        expect(constant_read_node27[:fields].compact.size).to eq(4)
        expect(constant_read_node27[:fields].fetch(:name)).to eq(:E5)
        expect(constant_read_node27[:fields].fetch(:qualified)).to be(false)
        expect(constant_read_node27[:fields].fetch(:type)).to eq(:"#<Class:E5>")
        expect(constant_read_node27[:fields].fetch(:owners)).to match([:Object])
        expect(populated_blocks(constant_read_node27)).to be_empty
        expect(rescue_node5[:blocks][:variables][:reachable]).to be_nil
        expect(children(rescue_node5, :variables).size).to eq(1)

        expect(e_definition5[:kind]).to eq(:variable_definition)
        expect(e_definition5[:line]).to be_nil
        expect(e_definition5[:fields].compact.size).to eq(2)
        expect(e_definition5[:fields].fetch(:name)).to eq(:e)
        expect(e_definition5[:fields].fetch(:type)).to eq(:E5)
        expect(populated_blocks(e_definition5)).to be_empty
        expect(rescue_node5[:blocks][:statements][:reachable]).to be(true)
        expect(children(rescue_node5, :statements).size).to eq(2)

        expect(local_variable_read_node10[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node10[:line]).to eql(62)
        expect(local_variable_read_node10[:fields].compact.size).to eq(2)
        expect(local_variable_read_node10[:fields].fetch(:variable)).to eql(e_definition5.fetch(:id))
        expect(local_variable_read_node10[:fields].fetch(:type)).to eq(:E5)
        expect(populated_blocks(local_variable_read_node10)).to be_empty

        expect(nil_node5[:kind]).to eq(:nil)
        expect(nil_node5[:line]).to eql(62)
        expect(nil_node5[:fields].compact).to be_empty
        expect(populated_blocks(nil_node5)).to be_empty
      end
    end

    context "with raises without arguments inside and outside rescue clauses and in a method a rescue clause calls" do
      let(:source) { <<~RUBY }
        class BasicObject
          def initialize; end
        end
        class Object < BasicObject
        end
        class Exception
        end
        class StandardError < Exception
        end
        class RuntimeError < StandardError
        end
        class E1 < StandardError
        end
        def f = Primitive.raise_exception(E1)
        def again = Primitive.raise_exception
        def guarded
          begin
            Primitive.raise_exception
          rescue E1 => e
            e
          end
        end
        c = true
        begin
          begin
            f
          rescue E1
            if c
              Primitive.raise_exception
            else
              again
            end
          end
        rescue E1 => e
          e; nil
        rescue RuntimeError => e
          e; nil
        end
        begin
          Primitive.raise_exception
        rescue RuntimeError => e
          e; nil
        end
        begin
          guarded
        rescue RuntimeError => e
          e; nil
        end
      RUBY

      let(:basic_object_class) { statements.fetch(0) }
      let(:basic_object_class_scope) { children(basic_object_class, :body).fetch(0) }
      let(:initialize_method) { children(basic_object_class_scope, :body).fetch(0) }
      let(:initialize_method_scope) { children(initialize_method, :body).fetch(0) }
      let(:return_value) { children(initialize_method_scope, :variables).fetch(1) }
      let(:f_method) { statements.fetch(6) }
      let(:f_method_scope) { children(f_method, :body).fetch(0) }
      let(:return_value2) { children(f_method_scope, :variables).fetch(1) }
      let(:again_method) { statements.fetch(7) }
      let(:again_method_scope) { children(again_method, :body).fetch(0) }
      let(:return_value3) { children(again_method_scope, :variables).fetch(1) }
      let(:guarded_method) { statements.fetch(8) }
      let(:guarded_method_scope) { children(guarded_method, :body).fetch(0) }
      let(:return_value4) { children(guarded_method_scope, :variables).fetch(1) }
      let(:begin_node) { children(guarded_method_scope, :body).fetch(0) }
      let(:rescue_node) { children(begin_node, :rescue_clauses).fetch(0) }
      let(:e_definition) { children(rescue_node, :variables).fetch(0) }
      let(:c_definition) { variable_definitions.fetch(1) }
      let(:begin_node2) { statements.fetch(10) }
      let(:rescue_node2) { children(begin_node2, :rescue_clauses).fetch(0) }
      let(:e_definition2) { children(rescue_node2, :variables).fetch(0) }
      let(:rescue_node3) { children(begin_node2, :rescue_clauses).fetch(1) }
      let(:e_definition3) { children(rescue_node3, :variables).fetch(0) }
      let(:begin_node3) { statements.fetch(11) }
      let(:rescue_node4) { children(begin_node3, :rescue_clauses).fetch(0) }
      let(:e_definition4) { children(rescue_node4, :variables).fetch(0) }
      let(:begin_node4) { statements.fetch(12) }
      let(:rescue_node5) { children(begin_node4, :rescue_clauses).fetch(0) }
      let(:e_definition5) { children(rescue_node5, :variables).fetch(0) }
      let(:object_class) { statements.fetch(1) }
      let(:exception_class) { statements.fetch(2) }
      let(:standard_error_class) { statements.fetch(3) }
      let(:runtime_error_class) { statements.fetch(4) }
      let(:e1_class) { statements.fetch(5) }
      let(:write_c) { statements.fetch(9) }
      let(:begin_node5) { children(begin_node2, :statements).fetch(0) }
      let(:rescue_node6) { children(begin_node5, :rescue_clauses).fetch(0) }
      let(:constant_read_node) { children(basic_object_class, :constant_path).fetch(0) }
      let(:variable_definition_node) { children(basic_object_class_scope, :variables).fetch(0) }
      let(:variable_definition_node2) { children(initialize_method_scope, :variables).fetch(0) }
      let(:constant_read_node2) { children(object_class, :constant_path).fetch(0) }
      let(:scope_node) { children(object_class, :body).fetch(0) }
      let(:variable_definition_node3) { children(scope_node, :variables).fetch(0) }
      let(:constant_read_node3) { children(exception_class, :constant_path).fetch(0) }
      let(:scope_node2) { children(exception_class, :body).fetch(0) }
      let(:variable_definition_node4) { children(scope_node2, :variables).fetch(0) }
      let(:constant_read_node4) { children(standard_error_class, :constant_path).fetch(0) }
      let(:scope_node3) { children(standard_error_class, :body).fetch(0) }
      let(:variable_definition_node5) { children(scope_node3, :variables).fetch(0) }
      let(:constant_read_node5) { children(runtime_error_class, :constant_path).fetch(0) }
      let(:scope_node4) { children(runtime_error_class, :body).fetch(0) }
      let(:variable_definition_node6) { children(scope_node4, :variables).fetch(0) }
      let(:constant_read_node6) { children(e1_class, :constant_path).fetch(0) }
      let(:scope_node5) { children(e1_class, :body).fetch(0) }
      let(:variable_definition_node7) { children(scope_node5, :variables).fetch(0) }
      let(:variable_definition_node8) { children(f_method_scope, :variables).fetch(0) }
      let(:raise_exception_node) { children(f_method_scope, :body).fetch(0) }
      let(:argument_node) { children(raise_exception_node, :arguments).fetch(0) }
      let(:constant_read_node7) { children(argument_node, :value).fetch(0) }
      let(:variable_definition_node9) { children(again_method_scope, :variables).fetch(0) }
      let(:raise_exception_node2) { children(again_method_scope, :body).fetch(0) }
      let(:variable_definition_node10) { children(guarded_method_scope, :variables).fetch(0) }
      let(:raise_exception_node3) { children(begin_node, :statements).fetch(0) }
      let(:constant_read_node8) { children(rescue_node, :exceptions).fetch(0) }
      let(:local_variable_read_node) { children(rescue_node, :statements).fetch(0) }
      let(:local_variable_target_node) { children(write_c, :target).fetch(0) }
      let(:true_kind_node) { children(write_c, :value).fetch(0) }
      let(:constant_read_node9) { children(rescue_node2, :exceptions).fetch(0) }
      let(:local_variable_read_node2) { children(rescue_node2, :statements).fetch(0) }
      let(:nil_node) { children(rescue_node2, :statements).fetch(1) }
      let(:constant_read_node10) { children(rescue_node3, :exceptions).fetch(0) }
      let(:local_variable_read_node3) { children(rescue_node3, :statements).fetch(0) }
      let(:nil_node2) { children(rescue_node3, :statements).fetch(1) }
      let(:call_node) { children(begin_node5, :statements).fetch(0) }
      let(:constant_read_node11) { children(rescue_node6, :exceptions).fetch(0) }
      let(:if_node) { children(rescue_node6, :statements).fetch(0) }
      let(:local_variable_read_node4) { children(if_node, :predicate).fetch(0) }
      let(:raise_exception_node4) { children(if_node, :statements).fetch(0) }
      let(:call_node2) { children(if_node, :subsequent).fetch(0) }
      let(:raise_exception_node5) { children(begin_node3, :statements).fetch(0) }
      let(:constant_read_node12) { children(rescue_node4, :exceptions).fetch(0) }
      let(:local_variable_read_node5) { children(rescue_node4, :statements).fetch(0) }
      let(:nil_node3) { children(rescue_node4, :statements).fetch(1) }
      let(:call_node3) { children(begin_node4, :statements).fetch(0) }
      let(:constant_read_node13) { children(rescue_node5, :exceptions).fetch(0) }
      let(:local_variable_read_node6) { children(rescue_node5, :statements).fetch(0) }
      let(:nil_node4) { children(rescue_node5, :statements).fetch(1) }

      it do # rubocop:disable Metrics/BlockLength
        expect(variable_definitions.size).to eq(2)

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
        expect(c_definition[:fields].fetch(:type)).to eq(:Bool)
        expect(populated_blocks(c_definition)).to be_empty
        expect(statements.size).to eq(13)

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
        expect(children(basic_object_class_scope, :body).size).to eq(2)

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
        expect(variable_definition_node2[:fields].fetch(:type)).to eq(:E1)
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

        expect(exception_class[:kind]).to eq(:class)
        expect(exception_class[:line]).to eql(6)
        expect(exception_class[:fields].compact.size).to eq(2)
        expect(exception_class[:fields].fetch(:type)).to eq(:nil)
        expect(exception_class[:fields].fetch(:ancestors)).to eq(%i[Exception Object BasicObject])
        expect(populated_blocks(exception_class).keys).to contain_exactly(:constant_path, :body)
        expect(exception_class[:blocks][:constant_path][:reachable]).to be_nil
        expect(children(exception_class, :constant_path).size).to eq(1)

        expect(constant_read_node3[:kind]).to eq(:constant_read)
        expect(constant_read_node3[:line]).to eql(6)
        expect(constant_read_node3[:fields].compact.size).to eq(2)
        expect(constant_read_node3[:fields].fetch(:name)).to eq(:Exception)
        expect(constant_read_node3[:fields].fetch(:qualified)).to be(false)
        expect(populated_blocks(constant_read_node3)).to be_empty
        expect(exception_class[:blocks][:body][:reachable]).to be_nil
        expect(children(exception_class, :body).size).to eq(1)

        expect(scope_node2[:kind]).to eq(:scope)
        expect(scope_node2[:line]).to eql(6)
        expect(scope_node2[:fields].compact).to be_empty
        expect(populated_blocks(scope_node2).keys).to contain_exactly(:variables)
        expect(scope_node2[:blocks][:variables][:reachable]).to be_nil
        expect(children(scope_node2, :variables).size).to eq(1)

        expect(variable_definition_node4[:kind]).to eq(:variable_definition)
        expect(variable_definition_node4[:line]).to be_nil
        expect(variable_definition_node4[:fields].compact.size).to eq(2)
        expect(variable_definition_node4[:fields].fetch(:name)).to eq(:self)
        expect(variable_definition_node4[:fields].fetch(:type)).to eq(:"#<Class:Exception>")
        expect(populated_blocks(variable_definition_node4)).to be_empty

        expect(standard_error_class[:kind]).to eq(:class)
        expect(standard_error_class[:line]).to eql(8)
        expect(standard_error_class[:fields].compact.size).to eq(2)
        expect(standard_error_class[:fields].fetch(:type)).to eq(:nil)
        expect(standard_error_class[:fields].fetch(:ancestors)).to eq(%i[StandardError Exception Object BasicObject])
        expect(populated_blocks(standard_error_class).keys).to contain_exactly(:constant_path, :body)
        expect(standard_error_class[:blocks][:constant_path][:reachable]).to be_nil
        expect(children(standard_error_class, :constant_path).size).to eq(1)

        expect(constant_read_node4[:kind]).to eq(:constant_read)
        expect(constant_read_node4[:line]).to eql(8)
        expect(constant_read_node4[:fields].compact.size).to eq(2)
        expect(constant_read_node4[:fields].fetch(:name)).to eq(:StandardError)
        expect(constant_read_node4[:fields].fetch(:qualified)).to be(false)
        expect(populated_blocks(constant_read_node4)).to be_empty
        expect(standard_error_class[:blocks][:body][:reachable]).to be_nil
        expect(children(standard_error_class, :body).size).to eq(1)

        expect(scope_node3[:kind]).to eq(:scope)
        expect(scope_node3[:line]).to eql(8)
        expect(scope_node3[:fields].compact).to be_empty
        expect(populated_blocks(scope_node3).keys).to contain_exactly(:variables)
        expect(scope_node3[:blocks][:variables][:reachable]).to be_nil
        expect(children(scope_node3, :variables).size).to eq(1)

        expect(variable_definition_node5[:kind]).to eq(:variable_definition)
        expect(variable_definition_node5[:line]).to be_nil
        expect(variable_definition_node5[:fields].compact.size).to eq(2)
        expect(variable_definition_node5[:fields].fetch(:name)).to eq(:self)
        expect(variable_definition_node5[:fields].fetch(:type)).to eq(:"#<Class:StandardError>")
        expect(populated_blocks(variable_definition_node5)).to be_empty

        expect(runtime_error_class[:kind]).to eq(:class)
        expect(runtime_error_class[:line]).to eql(10)
        expect(runtime_error_class[:fields].compact.size).to eq(2)
        expect(runtime_error_class[:fields].fetch(:type)).to eq(:nil)
        expect(runtime_error_class[:fields].fetch(:ancestors)).to eq(%i[RuntimeError StandardError Exception Object
                                                                        BasicObject])
        expect(populated_blocks(runtime_error_class).keys).to contain_exactly(:constant_path, :body)
        expect(runtime_error_class[:blocks][:constant_path][:reachable]).to be_nil
        expect(children(runtime_error_class, :constant_path).size).to eq(1)

        expect(constant_read_node5[:kind]).to eq(:constant_read)
        expect(constant_read_node5[:line]).to eql(10)
        expect(constant_read_node5[:fields].compact.size).to eq(2)
        expect(constant_read_node5[:fields].fetch(:name)).to eq(:RuntimeError)
        expect(constant_read_node5[:fields].fetch(:qualified)).to be(false)
        expect(populated_blocks(constant_read_node5)).to be_empty
        expect(runtime_error_class[:blocks][:body][:reachable]).to be_nil
        expect(children(runtime_error_class, :body).size).to eq(1)

        expect(scope_node4[:kind]).to eq(:scope)
        expect(scope_node4[:line]).to eql(10)
        expect(scope_node4[:fields].compact).to be_empty
        expect(populated_blocks(scope_node4).keys).to contain_exactly(:variables)
        expect(scope_node4[:blocks][:variables][:reachable]).to be_nil
        expect(children(scope_node4, :variables).size).to eq(1)

        expect(variable_definition_node6[:kind]).to eq(:variable_definition)
        expect(variable_definition_node6[:line]).to be_nil
        expect(variable_definition_node6[:fields].compact.size).to eq(2)
        expect(variable_definition_node6[:fields].fetch(:name)).to eq(:self)
        expect(variable_definition_node6[:fields].fetch(:type)).to eq(:"#<Class:RuntimeError>")
        expect(populated_blocks(variable_definition_node6)).to be_empty

        expect(e1_class[:kind]).to eq(:class)
        expect(e1_class[:line]).to eql(12)
        expect(e1_class[:fields].compact.size).to eq(2)
        expect(e1_class[:fields].fetch(:type)).to eq(:nil)
        expect(e1_class[:fields].fetch(:ancestors)).to eq(%i[E1 StandardError Exception Object BasicObject])
        expect(populated_blocks(e1_class).keys).to contain_exactly(:constant_path, :body)
        expect(e1_class[:blocks][:constant_path][:reachable]).to be_nil
        expect(children(e1_class, :constant_path).size).to eq(1)

        expect(constant_read_node6[:kind]).to eq(:constant_read)
        expect(constant_read_node6[:line]).to eql(12)
        expect(constant_read_node6[:fields].compact.size).to eq(2)
        expect(constant_read_node6[:fields].fetch(:name)).to eq(:E1)
        expect(constant_read_node6[:fields].fetch(:qualified)).to be(false)
        expect(populated_blocks(constant_read_node6)).to be_empty
        expect(e1_class[:blocks][:body][:reachable]).to be_nil
        expect(children(e1_class, :body).size).to eq(1)

        expect(scope_node5[:kind]).to eq(:scope)
        expect(scope_node5[:line]).to eql(12)
        expect(scope_node5[:fields].compact).to be_empty
        expect(populated_blocks(scope_node5).keys).to contain_exactly(:variables)
        expect(scope_node5[:blocks][:variables][:reachable]).to be_nil
        expect(children(scope_node5, :variables).size).to eq(1)

        expect(variable_definition_node7[:kind]).to eq(:variable_definition)
        expect(variable_definition_node7[:line]).to be_nil
        expect(variable_definition_node7[:fields].compact.size).to eq(2)
        expect(variable_definition_node7[:fields].fetch(:name)).to eq(:self)
        expect(variable_definition_node7[:fields].fetch(:type)).to eq(:"#<Class:E1>")
        expect(populated_blocks(variable_definition_node7)).to be_empty

        expect(f_method[:kind]).to eq(:method_definition)
        expect(f_method[:line]).to eql(14)
        expect(f_method[:fields].compact.size).to eq(4)
        expect(f_method[:fields].fetch(:name)).to eq(:f)
        expect(f_method[:fields].fetch(:kind)).to eq(:def)
        expect(f_method[:fields].fetch(:forwarding)).to be(false)
        expect(f_method[:fields].fetch(:return_variable)).to eql(return_value2.fetch(:id))
        expect(populated_blocks(f_method).keys).to contain_exactly(:body)
        expect(children(f_method, :body).size).to eq(1)

        expect(f_method_scope[:kind]).to eq(:scope)
        expect(f_method_scope[:line]).to eql(14)
        expect(f_method_scope[:fields].compact).to be_empty
        expect(populated_blocks(f_method_scope).keys).to contain_exactly(:variables, :body)
        expect(f_method_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(f_method_scope, :variables).size).to eq(2)

        expect(variable_definition_node8[:kind]).to eq(:variable_definition)
        expect(variable_definition_node8[:line]).to be_nil
        expect(variable_definition_node8[:fields].compact.size).to eq(2)
        expect(variable_definition_node8[:fields].fetch(:name)).to eq(:self)
        expect(variable_definition_node8[:fields].fetch(:type)).to eq(:Object)
        expect(populated_blocks(variable_definition_node8)).to be_empty

        expect(return_value2[:kind]).to eq(:variable_definition)
        expect(return_value2[:line]).to be_nil
        expect(return_value2[:fields].compact.size).to eq(1)
        expect(return_value2[:fields].fetch(:type)).to eq(:never)
        expect(populated_blocks(return_value2)).to be_empty
        expect(f_method_scope[:blocks][:body][:reachable]).to be_nil
        expect(children(f_method_scope, :body).size).to eq(1)

        expect(raise_exception_node[:kind]).to eq(:raise_exception)
        expect(raise_exception_node[:line]).to eql(14)
        expect(raise_exception_node[:fields].compact.size).to eq(3)
        expect(raise_exception_node[:fields].fetch(:forwarding)).to be(false)
        expect(raise_exception_node[:fields].fetch(:exception_class)).to eq(:E1)
        expect(raise_exception_node[:fields].fetch(:callee)).to eql(initialize_method.fetch(:id))
        expect(populated_blocks(raise_exception_node).keys).to contain_exactly(:arguments)
        expect(raise_exception_node[:blocks][:arguments][:reachable]).to be_nil
        expect(children(raise_exception_node, :arguments).size).to eq(1)

        expect(argument_node[:kind]).to eq(:argument)
        expect(argument_node[:line]).to eql(14)
        expect(argument_node[:fields].compact).to be_empty
        expect(populated_blocks(argument_node).keys).to contain_exactly(:value)
        expect(argument_node[:blocks][:value][:reachable]).to be_nil
        expect(children(argument_node, :value).size).to eq(1)

        expect(constant_read_node7[:kind]).to eq(:constant_read)
        expect(constant_read_node7[:line]).to eql(14)
        expect(constant_read_node7[:fields].compact.size).to eq(4)
        expect(constant_read_node7[:fields].fetch(:name)).to eq(:E1)
        expect(constant_read_node7[:fields].fetch(:qualified)).to be(false)
        expect(constant_read_node7[:fields].fetch(:type)).to eq(:"#<Class:E1>")
        expect(constant_read_node7[:fields].fetch(:owners)).to match([:Object])
        expect(populated_blocks(constant_read_node7)).to be_empty

        expect(again_method[:kind]).to eq(:method_definition)
        expect(again_method[:line]).to eql(15)
        expect(again_method[:fields].compact.size).to eq(4)
        expect(again_method[:fields].fetch(:name)).to eq(:again)
        expect(again_method[:fields].fetch(:kind)).to eq(:def)
        expect(again_method[:fields].fetch(:forwarding)).to be(false)
        expect(again_method[:fields].fetch(:return_variable)).to eql(return_value3.fetch(:id))
        expect(populated_blocks(again_method).keys).to contain_exactly(:body)
        expect(again_method[:blocks][:body][:reachable]).to be_nil
        expect(children(again_method, :body).size).to eq(1)

        expect(again_method_scope[:kind]).to eq(:scope)
        expect(again_method_scope[:line]).to eql(15)
        expect(again_method_scope[:fields].compact).to be_empty
        expect(populated_blocks(again_method_scope).keys).to contain_exactly(:variables, :body)
        expect(again_method_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(again_method_scope, :variables).size).to eq(2)

        expect(variable_definition_node9[:kind]).to eq(:variable_definition)
        expect(variable_definition_node9[:line]).to be_nil
        expect(variable_definition_node9[:fields].compact.size).to eq(2)
        expect(variable_definition_node9[:fields].fetch(:name)).to eq(:self)
        expect(variable_definition_node9[:fields].fetch(:type)).to eq(:Object)
        expect(populated_blocks(variable_definition_node9)).to be_empty

        expect(return_value3[:kind]).to eq(:variable_definition)
        expect(return_value3[:line]).to be_nil
        expect(return_value3[:fields].compact.size).to eq(1)
        expect(return_value3[:fields].fetch(:type)).to eq(:never)
        expect(populated_blocks(return_value3)).to be_empty
        expect(again_method_scope[:blocks][:body][:reachable]).to be_nil
        expect(children(again_method_scope, :body).size).to eq(1)

        expect(raise_exception_node2[:kind]).to eq(:raise_exception)
        expect(raise_exception_node2[:line]).to eql(15)
        expect(raise_exception_node2[:fields].compact.size).to eq(1)
        expect(raise_exception_node2[:fields].fetch(:forwarding)).to be(false)
        expect(populated_blocks(raise_exception_node2).keys).to contain_exactly(:failures)

        expect(guarded_method[:kind]).to eq(:method_definition)
        expect(guarded_method[:line]).to eql(16)
        expect(guarded_method[:fields].compact.size).to eq(4)
        expect(guarded_method[:fields].fetch(:name)).to eq(:guarded)
        expect(guarded_method[:fields].fetch(:kind)).to eq(:def)
        expect(guarded_method[:fields].fetch(:forwarding)).to be(false)
        expect(guarded_method[:fields].fetch(:return_variable)).to eql(return_value4.fetch(:id))
        expect(populated_blocks(guarded_method).keys).to contain_exactly(:body)
        expect(children(guarded_method, :body).size).to eq(1)

        expect(guarded_method_scope[:kind]).to eq(:scope)
        expect(guarded_method_scope[:line]).to eql(16)
        expect(guarded_method_scope[:fields].compact).to be_empty
        expect(populated_blocks(guarded_method_scope).keys).to contain_exactly(:variables, :body)
        expect(guarded_method_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(guarded_method_scope, :variables).size).to eq(2)

        expect(variable_definition_node10[:kind]).to eq(:variable_definition)
        expect(variable_definition_node10[:line]).to be_nil
        expect(variable_definition_node10[:fields].compact.size).to eq(2)
        expect(variable_definition_node10[:fields].fetch(:name)).to eq(:self)
        expect(variable_definition_node10[:fields].fetch(:type)).to eq(:Object)
        expect(populated_blocks(variable_definition_node10)).to be_empty

        expect(return_value4[:kind]).to eq(:variable_definition)
        expect(return_value4[:line]).to be_nil
        expect(return_value4[:fields].compact.size).to eq(1)
        expect(return_value4[:fields].fetch(:type)).to eq(:E1)
        expect(populated_blocks(return_value4)).to be_empty
        expect(children(guarded_method_scope, :body).size).to eq(1)

        expect(begin_node[:kind]).to eq(:begin)
        expect(begin_node[:line]).to eql(17)
        expect(begin_node[:fields].compact.size).to eq(1)
        expect(begin_node[:fields].fetch(:type)).to eq(:E1)
        expect(populated_blocks(begin_node).keys).to contain_exactly(:statements, :rescue_clauses)
        expect(begin_node[:blocks][:statements][:reachable]).to be_nil
        expect(children(begin_node, :statements).size).to eq(1)

        expect(raise_exception_node3[:kind]).to eq(:raise_exception)
        expect(raise_exception_node3[:line]).to eql(18)
        expect(raise_exception_node3[:fields].compact.size).to eq(1)
        expect(raise_exception_node3[:fields].fetch(:forwarding)).to be(false)
        expect(populated_blocks(raise_exception_node3).keys).to contain_exactly(:failures)
        expect(children(begin_node, :rescue_clauses).size).to eq(1)

        expect(rescue_node[:kind]).to eq(:rescue)
        expect(rescue_node[:line]).to eql(19)
        expect(rescue_node[:fields].compact.size).to eq(2)
        expect(rescue_node[:fields].fetch(:variable)).to eql(e_definition.fetch(:id))
        expect(rescue_node[:fields].fetch(:exception_class)).to eq(:E1)
        expect(populated_blocks(rescue_node).keys).to contain_exactly(:exceptions, :variables, :statements)
        expect(rescue_node[:blocks][:exceptions][:reachable]).to be(true)
        expect(children(rescue_node, :exceptions).size).to eq(1)

        expect(constant_read_node8[:kind]).to eq(:constant_read)
        expect(constant_read_node8[:line]).to eql(19)
        expect(constant_read_node8[:fields].compact.size).to eq(4)
        expect(constant_read_node8[:fields].fetch(:name)).to eq(:E1)
        expect(constant_read_node8[:fields].fetch(:qualified)).to be(false)
        expect(constant_read_node8[:fields].fetch(:type)).to eq(:"#<Class:E1>")
        expect(constant_read_node8[:fields].fetch(:owners)).to match([:Object])
        expect(populated_blocks(constant_read_node8)).to be_empty
        expect(rescue_node[:blocks][:variables][:reachable]).to be_nil
        expect(children(rescue_node, :variables).size).to eq(1)

        expect(e_definition[:kind]).to eq(:variable_definition)
        expect(e_definition[:line]).to be_nil
        expect(e_definition[:fields].compact.size).to eq(2)
        expect(e_definition[:fields].fetch(:name)).to eq(:e)
        expect(e_definition[:fields].fetch(:type)).to eq(:E1)
        expect(populated_blocks(e_definition)).to be_empty
        expect(rescue_node[:blocks][:statements][:reachable]).to be(true)
        expect(children(rescue_node, :statements).size).to eq(1)

        expect(local_variable_read_node[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node[:line]).to eql(20)
        expect(local_variable_read_node[:fields].compact.size).to eq(2)
        expect(local_variable_read_node[:fields].fetch(:variable)).to eql(e_definition.fetch(:id))
        expect(local_variable_read_node[:fields].fetch(:type)).to eq(:E1)
        expect(populated_blocks(local_variable_read_node)).to be_empty

        expect(write_c[:kind]).to eq(:write)
        expect(write_c[:line]).to eql(23)
        expect(write_c[:fields].compact).to be_empty
        expect(populated_blocks(write_c).keys).to contain_exactly(:target, :value)
        expect(write_c[:blocks][:target][:reachable]).to be_nil
        expect(children(write_c, :target).size).to eq(1)

        expect(local_variable_target_node[:kind]).to eq(:local_variable_target)
        expect(local_variable_target_node[:line]).to eql(23)
        expect(local_variable_target_node[:fields].compact.size).to eq(1)
        expect(local_variable_target_node[:fields].fetch(:variable)).to eql(c_definition.fetch(:id))
        expect(populated_blocks(local_variable_target_node)).to be_empty
        expect(write_c[:blocks][:value][:reachable]).to be_nil
        expect(children(write_c, :value).size).to eq(1)

        expect(true_kind_node[:kind]).to eq(true_kind)
        expect(true_kind_node[:line]).to eql(23)
        expect(true_kind_node[:fields].compact).to be_empty
        expect(populated_blocks(true_kind_node)).to be_empty

        expect(begin_node2[:kind]).to eq(:begin)
        expect(begin_node2[:line]).to eql(24)
        expect(begin_node2[:fields].compact.size).to eq(1)
        expect(begin_node2[:fields].fetch(:type)).to eq(:nil)
        expect(populated_blocks(begin_node2).keys).to contain_exactly(:rescue_clauses, :statements)
        expect(children(begin_node2, :rescue_clauses).size).to eq(2)

        expect(rescue_node2[:kind]).to eq(:rescue)
        expect(rescue_node2[:line]).to eql(34)
        expect(rescue_node2[:fields].compact.size).to eq(2)
        expect(rescue_node2[:fields].fetch(:variable)).to eql(e_definition2.fetch(:id))
        expect(rescue_node2[:fields].fetch(:exception_class)).to eq(:E1)
        expect(populated_blocks(rescue_node2).keys).to contain_exactly(:exceptions, :variables, :statements)
        expect(rescue_node2[:blocks][:exceptions][:reachable]).to be(true)
        expect(children(rescue_node2, :exceptions).size).to eq(1)

        expect(constant_read_node9[:kind]).to eq(:constant_read)
        expect(constant_read_node9[:line]).to eql(34)
        expect(constant_read_node9[:fields].compact.size).to eq(4)
        expect(constant_read_node9[:fields].fetch(:name)).to eq(:E1)
        expect(constant_read_node9[:fields].fetch(:qualified)).to be(false)
        expect(constant_read_node9[:fields].fetch(:type)).to eq(:"#<Class:E1>")
        expect(constant_read_node9[:fields].fetch(:owners)).to match([:Object])
        expect(populated_blocks(constant_read_node9)).to be_empty
        expect(rescue_node2[:blocks][:variables][:reachable]).to be_nil
        expect(children(rescue_node2, :variables).size).to eq(1)

        expect(e_definition2[:kind]).to eq(:variable_definition)
        expect(e_definition2[:line]).to be_nil
        expect(e_definition2[:fields].compact.size).to eq(2)
        expect(e_definition2[:fields].fetch(:name)).to eq(:e)
        expect(e_definition2[:fields].fetch(:type)).to eq(:E1)
        expect(populated_blocks(e_definition2)).to be_empty
        expect(rescue_node2[:blocks][:statements][:reachable]).to be(true)
        expect(children(rescue_node2, :statements).size).to eq(2)

        expect(local_variable_read_node2[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node2[:line]).to eql(35)
        expect(local_variable_read_node2[:fields].compact.size).to eq(2)
        expect(local_variable_read_node2[:fields].fetch(:variable)).to eql(e_definition2.fetch(:id))
        expect(local_variable_read_node2[:fields].fetch(:type)).to eq(:E1)
        expect(populated_blocks(local_variable_read_node2)).to be_empty

        expect(nil_node[:kind]).to eq(:nil)
        expect(nil_node[:line]).to eql(35)
        expect(nil_node[:fields].compact).to be_empty
        expect(populated_blocks(nil_node)).to be_empty

        expect(rescue_node3[:kind]).to eq(:rescue)
        expect(rescue_node3[:line]).to eql(36)
        expect(rescue_node3[:fields].compact.size).to eq(1)
        expect(rescue_node3[:fields].fetch(:variable)).to eql(e_definition3.fetch(:id))
        expect(populated_blocks(rescue_node3).keys).to contain_exactly(:exceptions, :variables, :statements)
        expect(rescue_node3[:blocks][:exceptions][:reachable]).to be(false)
        expect(children(rescue_node3, :exceptions).size).to eq(1)

        expect(constant_read_node10[:kind]).to eq(:constant_read)
        expect(constant_read_node10[:line]).to eql(36)
        expect(constant_read_node10[:fields].compact.size).to eq(4)
        expect(constant_read_node10[:fields].fetch(:name)).to eq(:RuntimeError)
        expect(constant_read_node10[:fields].fetch(:qualified)).to be(false)
        expect(constant_read_node10[:fields].fetch(:type)).to eq(:"#<Class:RuntimeError>")
        expect(constant_read_node10[:fields].fetch(:owners)).to match([:Object])
        expect(populated_blocks(constant_read_node10)).to be_empty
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

        expect(local_variable_read_node3[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node3[:line]).to eql(37)
        expect(local_variable_read_node3[:fields].compact.size).to eq(2)
        expect(local_variable_read_node3[:fields].fetch(:variable)).to eql(e_definition3.fetch(:id))
        expect(local_variable_read_node3[:fields].fetch(:type)).to eq(:nil)
        expect(populated_blocks(local_variable_read_node3)).to be_empty

        expect(nil_node2[:kind]).to eq(:nil)
        expect(nil_node2[:line]).to eql(37)
        expect(nil_node2[:fields].compact).to be_empty
        expect(populated_blocks(nil_node2)).to be_empty
        expect(children(begin_node2, :statements).size).to eq(1)

        expect(begin_node5[:kind]).to eq(:begin)
        expect(begin_node5[:line]).to eql(25)
        expect(begin_node5[:fields].compact.size).to eq(1)
        expect(begin_node5[:fields].fetch(:type)).to eq(:never)
        expect(populated_blocks(begin_node5).keys).to contain_exactly(:statements, :rescue_clauses)
        expect(begin_node5[:blocks][:statements][:reachable]).to be_nil
        expect(children(begin_node5, :statements).size).to eq(1)

        expect(call_node[:kind]).to eq(:call)
        expect(call_node[:line]).to eql(26)
        expect(call_node[:fields].compact.size).to eq(6)
        expect(call_node[:fields].fetch(:name)).to eq(:f)
        expect(call_node[:fields].fetch(:safe_navigation)).to be(false)
        expect(call_node[:fields].fetch(:forwarding)).to be(false)
        expect(call_node[:fields].fetch(:attribute_write)).to be(false)
        expect(call_node[:fields].fetch(:callee)).to eql(f_method.fetch(:id))
        expect(call_node[:fields].fetch(:type)).to eq(:never)
        expect(populated_blocks(call_node)).to be_empty
        expect(children(begin_node5, :rescue_clauses).size).to eq(1)

        expect(rescue_node6[:kind]).to eq(:rescue)
        expect(rescue_node6[:line]).to eql(27)
        expect(rescue_node6[:fields].compact.size).to eq(1)
        expect(rescue_node6[:fields].fetch(:exception_class)).to eq(:E1)
        expect(populated_blocks(rescue_node6).keys).to contain_exactly(:exceptions, :statements)
        expect(rescue_node6[:blocks][:exceptions][:reachable]).to be(true)
        expect(children(rescue_node6, :exceptions).size).to eq(1)

        expect(constant_read_node11[:kind]).to eq(:constant_read)
        expect(constant_read_node11[:line]).to eql(27)
        expect(constant_read_node11[:fields].compact.size).to eq(4)
        expect(constant_read_node11[:fields].fetch(:name)).to eq(:E1)
        expect(constant_read_node11[:fields].fetch(:qualified)).to be(false)
        expect(constant_read_node11[:fields].fetch(:type)).to eq(:"#<Class:E1>")
        expect(constant_read_node11[:fields].fetch(:owners)).to match([:Object])
        expect(populated_blocks(constant_read_node11)).to be_empty
        expect(rescue_node6[:blocks][:statements][:reachable]).to be(true)
        expect(children(rescue_node6, :statements).size).to eq(1)

        expect(if_node[:kind]).to eq(:if)
        expect(if_node[:line]).to eql(28)
        expect(if_node[:fields].compact.size).to eq(1)
        expect(if_node[:fields].fetch(:type)).to eq(:never)
        expect(populated_blocks(if_node).keys).to contain_exactly(:predicate, :statements, :subsequent)
        expect(if_node[:blocks][:predicate][:reachable]).to be_nil
        expect(children(if_node, :predicate).size).to eq(1)

        expect(local_variable_read_node4[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node4[:line]).to eql(28)
        expect(local_variable_read_node4[:fields].compact.size).to eq(2)
        expect(local_variable_read_node4[:fields].fetch(:variable)).to eql(c_definition.fetch(:id))
        expect(local_variable_read_node4[:fields].fetch(:type)).to eq(:Bool)
        expect(populated_blocks(local_variable_read_node4)).to be_empty
        expect(if_node[:blocks][:statements][:reachable]).to be(true)
        expect(children(if_node, :statements).size).to eq(1)

        expect(raise_exception_node4[:kind]).to eq(:raise_exception)
        expect(raise_exception_node4[:line]).to eql(29)
        expect(raise_exception_node4[:fields].compact.size).to eq(1)
        expect(raise_exception_node4[:fields].fetch(:forwarding)).to be(false)
        expect(populated_blocks(raise_exception_node4)).to be_empty
        expect(if_node[:blocks][:subsequent][:reachable]).to be(true)
        expect(children(if_node, :subsequent).size).to eq(1)

        expect(call_node2[:kind]).to eq(:call)
        expect(call_node2[:line]).to eql(31)
        expect(call_node2[:fields].compact.size).to eq(6)
        expect(call_node2[:fields].fetch(:name)).to eq(:again)
        expect(call_node2[:fields].fetch(:safe_navigation)).to be(false)
        expect(call_node2[:fields].fetch(:forwarding)).to be(false)
        expect(call_node2[:fields].fetch(:attribute_write)).to be(false)
        expect(call_node2[:fields].fetch(:callee)).to eql(again_method.fetch(:id))
        expect(call_node2[:fields].fetch(:type)).to eq(:never)
        expect(populated_blocks(call_node2)).to be_empty

        expect(begin_node3[:kind]).to eq(:begin)
        expect(begin_node3[:line]).to eql(39)
        expect(begin_node3[:fields].compact.size).to eq(1)
        expect(begin_node3[:fields].fetch(:type)).to eq(:nil)
        expect(populated_blocks(begin_node3).keys).to contain_exactly(:statements, :rescue_clauses)
        expect(begin_node3[:blocks][:statements][:reachable]).to be_nil
        expect(children(begin_node3, :statements).size).to eq(1)

        expect(raise_exception_node5[:kind]).to eq(:raise_exception)
        expect(raise_exception_node5[:line]).to eql(40)
        expect(raise_exception_node5[:fields].compact.size).to eq(1)
        expect(raise_exception_node5[:fields].fetch(:forwarding)).to be(false)
        expect(populated_blocks(raise_exception_node5).keys).to contain_exactly(:failures)
        expect(children(begin_node3, :rescue_clauses).size).to eq(1)

        expect(rescue_node4[:kind]).to eq(:rescue)
        expect(rescue_node4[:line]).to eql(41)
        expect(rescue_node4[:fields].compact.size).to eq(2)
        expect(rescue_node4[:fields].fetch(:variable)).to eql(e_definition4.fetch(:id))
        expect(rescue_node4[:fields].fetch(:exception_class)).to eq(:RuntimeError)
        expect(populated_blocks(rescue_node4).keys).to contain_exactly(:exceptions, :variables, :statements)
        expect(rescue_node4[:blocks][:exceptions][:reachable]).to be(true)
        expect(children(rescue_node4, :exceptions).size).to eq(1)

        expect(constant_read_node12[:kind]).to eq(:constant_read)
        expect(constant_read_node12[:line]).to eql(41)
        expect(constant_read_node12[:fields].compact.size).to eq(4)
        expect(constant_read_node12[:fields].fetch(:name)).to eq(:RuntimeError)
        expect(constant_read_node12[:fields].fetch(:qualified)).to be(false)
        expect(constant_read_node12[:fields].fetch(:type)).to eq(:"#<Class:RuntimeError>")
        expect(constant_read_node12[:fields].fetch(:owners)).to match([:Object])
        expect(populated_blocks(constant_read_node12)).to be_empty
        expect(rescue_node4[:blocks][:variables][:reachable]).to be_nil
        expect(children(rescue_node4, :variables).size).to eq(1)

        expect(e_definition4[:kind]).to eq(:variable_definition)
        expect(e_definition4[:line]).to be_nil
        expect(e_definition4[:fields].compact.size).to eq(2)
        expect(e_definition4[:fields].fetch(:name)).to eq(:e)
        expect(e_definition4[:fields].fetch(:type)).to eq(:RuntimeError)
        expect(populated_blocks(e_definition4)).to be_empty
        expect(rescue_node4[:blocks][:statements][:reachable]).to be(true)
        expect(children(rescue_node4, :statements).size).to eq(2)

        expect(local_variable_read_node5[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node5[:line]).to eql(42)
        expect(local_variable_read_node5[:fields].compact.size).to eq(2)
        expect(local_variable_read_node5[:fields].fetch(:variable)).to eql(e_definition4.fetch(:id))
        expect(local_variable_read_node5[:fields].fetch(:type)).to eq(:RuntimeError)
        expect(populated_blocks(local_variable_read_node5)).to be_empty

        expect(nil_node3[:kind]).to eq(:nil)
        expect(nil_node3[:line]).to eql(42)
        expect(nil_node3[:fields].compact).to be_empty
        expect(populated_blocks(nil_node3)).to be_empty

        expect(begin_node4[:kind]).to eq(:begin)
        expect(begin_node4[:line]).to eql(44)
        expect(begin_node4[:fields].compact.size).to eq(1)
        expect(begin_node4[:fields].fetch(:type)).to eq(:E1?)
        expect(populated_blocks(begin_node4).keys).to contain_exactly(:statements, :rescue_clauses)
        expect(begin_node4[:blocks][:statements][:reachable]).to be_nil
        expect(children(begin_node4, :statements).size).to eq(1)

        expect(call_node3[:kind]).to eq(:call)
        expect(call_node3[:line]).to eql(45)
        expect(call_node3[:fields].compact.size).to eq(6)
        expect(call_node3[:fields].fetch(:name)).to eq(:guarded)
        expect(call_node3[:fields].fetch(:safe_navigation)).to be(false)
        expect(call_node3[:fields].fetch(:forwarding)).to be(false)
        expect(call_node3[:fields].fetch(:attribute_write)).to be(false)
        expect(call_node3[:fields].fetch(:callee)).to eql(guarded_method.fetch(:id))
        expect(call_node3[:fields].fetch(:type)).to eq(:E1)
        expect(populated_blocks(call_node3)).to be_empty
        expect(children(begin_node4, :rescue_clauses).size).to eq(1)

        expect(rescue_node5[:kind]).to eq(:rescue)
        expect(rescue_node5[:line]).to eql(46)
        expect(rescue_node5[:fields].compact.size).to eq(2)
        expect(rescue_node5[:fields].fetch(:variable)).to eql(e_definition5.fetch(:id))
        expect(rescue_node5[:fields].fetch(:exception_class)).to eq(:RuntimeError)
        expect(populated_blocks(rescue_node5).keys).to contain_exactly(:exceptions, :variables, :statements)
        expect(rescue_node5[:blocks][:exceptions][:reachable]).to be(true)
        expect(children(rescue_node5, :exceptions).size).to eq(1)

        expect(constant_read_node13[:kind]).to eq(:constant_read)
        expect(constant_read_node13[:line]).to eql(46)
        expect(constant_read_node13[:fields].compact.size).to eq(4)
        expect(constant_read_node13[:fields].fetch(:name)).to eq(:RuntimeError)
        expect(constant_read_node13[:fields].fetch(:qualified)).to be(false)
        expect(constant_read_node13[:fields].fetch(:type)).to eq(:"#<Class:RuntimeError>")
        expect(constant_read_node13[:fields].fetch(:owners)).to match([:Object])
        expect(populated_blocks(constant_read_node13)).to be_empty
        expect(rescue_node5[:blocks][:variables][:reachable]).to be_nil
        expect(children(rescue_node5, :variables).size).to eq(1)

        expect(e_definition5[:kind]).to eq(:variable_definition)
        expect(e_definition5[:line]).to be_nil
        expect(e_definition5[:fields].compact.size).to eq(2)
        expect(e_definition5[:fields].fetch(:name)).to eq(:e)
        expect(e_definition5[:fields].fetch(:type)).to eq(:RuntimeError)
        expect(populated_blocks(e_definition5)).to be_empty
        expect(rescue_node5[:blocks][:statements][:reachable]).to be(true)
        expect(children(rescue_node5, :statements).size).to eq(2)

        expect(local_variable_read_node6[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node6[:line]).to eql(47)
        expect(local_variable_read_node6[:fields].compact.size).to eq(2)
        expect(local_variable_read_node6[:fields].fetch(:variable)).to eql(e_definition5.fetch(:id))
        expect(local_variable_read_node6[:fields].fetch(:type)).to eq(:RuntimeError)
        expect(populated_blocks(local_variable_read_node6)).to be_empty

        expect(nil_node4[:kind]).to eq(:nil)
        expect(nil_node4[:line]).to eql(47)
        expect(nil_node4[:fields].compact).to be_empty
        expect(populated_blocks(nil_node4)).to be_empty
      end
    end

    context "with exceptions from a statement after one that never ends and from a branch that is not reached" do
      let(:source) { <<~RUBY }
        class BasicObject
          def initialize = nil
        end
        class Object < BasicObject
        end
        class Exception
        end
        class StandardError < Exception
        end
        class E1 < StandardError
        end
        class E2 < StandardError
        end
        def f = Primitive.raise_exception(E1)
        def g = Primitive.raise_exception(E2)
        begin
          f
          g
        rescue E1 => e
          e; nil
        rescue E2 => e
          e; nil
        end
        begin
          if false
            g
          end
        rescue E2 => e
          e; nil
        end
      RUBY

      let(:initialize_nodes) { nodes_of_kind(statements.fetch(0), :method_definition) }
      let(:initialize_scopes) { initialize_nodes.map { |node| children(node, :body).fetch(0) } }
      let(:self_types) { initialize_scopes.map { |node| children(node, :variables).fetch(0)[:fields].fetch(:type) } }
      let(:initialize_methods) { self_types.zip(initialize_nodes).to_h }
      let(:f_method) { statements.fetch(6) }
      let(:f_method_scope) { children(f_method, :body).fetch(0) }
      let(:return_value) { children(f_method_scope, :variables).fetch(1) }
      let(:g_method) { statements.fetch(7) }
      let(:g_method_scope) { children(g_method, :body).fetch(0) }
      let(:return_value2) { children(g_method_scope, :variables).fetch(1) }
      let(:begin_node) { statements.fetch(8) }
      let(:rescue_node) { children(begin_node, :rescue_clauses).fetch(0) }
      let(:e_definition) { children(rescue_node, :variables).fetch(0) }
      let(:rescue_node2) { children(begin_node, :rescue_clauses).fetch(1) }
      let(:e_definition2) { children(rescue_node2, :variables).fetch(0) }
      let(:begin_node2) { statements.fetch(9) }
      let(:rescue_node3) { children(begin_node2, :rescue_clauses).fetch(0) }
      let(:e_definition3) { children(rescue_node3, :variables).fetch(0) }
      let(:exception_class) { statements.fetch(2) }
      let(:standard_error_class) { statements.fetch(3) }
      let(:e1_class) { statements.fetch(4) }
      let(:e2_class) { statements.fetch(5) }
      let(:constant_read_node) { children(exception_class, :constant_path).fetch(0) }
      let(:scope_node) { children(exception_class, :body).fetch(0) }
      let(:variable_definition_node) { children(scope_node, :variables).fetch(0) }
      let(:constant_read_node2) { children(standard_error_class, :constant_path).fetch(0) }
      let(:scope_node2) { children(standard_error_class, :body).fetch(0) }
      let(:variable_definition_node2) { children(scope_node2, :variables).fetch(0) }
      let(:constant_read_node3) { children(e1_class, :constant_path).fetch(0) }
      let(:scope_node3) { children(e1_class, :body).fetch(0) }
      let(:variable_definition_node3) { children(scope_node3, :variables).fetch(0) }
      let(:constant_read_node4) { children(e2_class, :constant_path).fetch(0) }
      let(:scope_node4) { children(e2_class, :body).fetch(0) }
      let(:variable_definition_node4) { children(scope_node4, :variables).fetch(0) }
      let(:variable_definition_node5) { children(f_method_scope, :variables).fetch(0) }
      let(:raise_exception_node) { children(f_method_scope, :body).fetch(0) }
      let(:argument_node) { children(raise_exception_node, :arguments).fetch(0) }
      let(:constant_read_node5) { children(argument_node, :value).fetch(0) }
      let(:variable_definition_node6) { children(g_method_scope, :variables).fetch(0) }
      let(:raise_exception_node2) { children(g_method_scope, :body).fetch(0) }
      let(:argument_node2) { children(raise_exception_node2, :arguments).fetch(0) }
      let(:constant_read_node6) { children(argument_node2, :value).fetch(0) }
      let(:call_node) { children(begin_node, :statements).fetch(0) }
      let(:call_node2) { children(begin_node, :statements).fetch(1) }
      let(:constant_read_node7) { children(rescue_node, :exceptions).fetch(0) }
      let(:local_variable_read_node) { children(rescue_node, :statements).fetch(0) }
      let(:nil_node) { children(rescue_node, :statements).fetch(1) }
      let(:constant_read_node8) { children(rescue_node2, :exceptions).fetch(0) }
      let(:local_variable_read_node2) { children(rescue_node2, :statements).fetch(0) }
      let(:nil_node2) { children(rescue_node2, :statements).fetch(1) }
      let(:if_node) { children(begin_node2, :statements).fetch(0) }
      let(:false_kind_node) { children(if_node, :predicate).fetch(0) }
      let(:call_node3) { children(if_node, :statements).fetch(0) }
      let(:constant_read_node9) { children(rescue_node3, :exceptions).fetch(0) }
      let(:local_variable_read_node3) { children(rescue_node3, :statements).fetch(0) }
      let(:nil_node3) { children(rescue_node3, :statements).fetch(1) }

      it do # rubocop:disable Metrics/BlockLength
        expect(variable_definitions.size).to eq(1)

        expect(self_definition[:kind]).to eq(:variable_definition)
        expect(self_definition[:line]).to be_nil
        expect(self_definition[:fields].compact.size).to eq(2)
        expect(self_definition[:fields].fetch(:name)).to eq(:self)
        expect(self_definition[:fields].fetch(:type)).to eq(:Object)
        expect(populated_blocks(self_definition)).to be_empty
        expect(statements.drop(2).size).to eq(8)

        expect(exception_class[:kind]).to eq(:class)
        expect(exception_class[:line]).to eql(6)
        expect(exception_class[:fields].compact.size).to eq(2)
        expect(exception_class[:fields].fetch(:type)).to eq(:nil)
        expect(exception_class[:fields].fetch(:ancestors)).to eq(%i[Exception Object BasicObject])
        expect(populated_blocks(exception_class).keys).to contain_exactly(:constant_path, :body)
        expect(exception_class[:blocks][:constant_path][:reachable]).to be_nil
        expect(children(exception_class, :constant_path).size).to eq(1)

        expect(constant_read_node[:kind]).to eq(:constant_read)
        expect(constant_read_node[:line]).to eql(6)
        expect(constant_read_node[:fields].compact.size).to eq(2)
        expect(constant_read_node[:fields].fetch(:name)).to eq(:Exception)
        expect(constant_read_node[:fields].fetch(:qualified)).to be(false)
        expect(populated_blocks(constant_read_node)).to be_empty
        expect(exception_class[:blocks][:body][:reachable]).to be_nil
        expect(children(exception_class, :body).size).to eq(1)

        expect(scope_node[:kind]).to eq(:scope)
        expect(scope_node[:line]).to eql(6)
        expect(scope_node[:fields].compact).to be_empty
        expect(populated_blocks(scope_node).keys).to contain_exactly(:variables)
        expect(scope_node[:blocks][:variables][:reachable]).to be_nil
        expect(children(scope_node, :variables).size).to eq(1)

        expect(variable_definition_node[:kind]).to eq(:variable_definition)
        expect(variable_definition_node[:line]).to be_nil
        expect(variable_definition_node[:fields].compact.size).to eq(2)
        expect(variable_definition_node[:fields].fetch(:name)).to eq(:self)
        expect(variable_definition_node[:fields].fetch(:type)).to eq(:"#<Class:Exception>")
        expect(populated_blocks(variable_definition_node)).to be_empty

        expect(standard_error_class[:kind]).to eq(:class)
        expect(standard_error_class[:line]).to eql(8)
        expect(standard_error_class[:fields].compact.size).to eq(2)
        expect(standard_error_class[:fields].fetch(:type)).to eq(:nil)
        expect(standard_error_class[:fields].fetch(:ancestors)).to eq(%i[StandardError Exception Object BasicObject])
        expect(populated_blocks(standard_error_class).keys).to contain_exactly(:constant_path, :body)
        expect(standard_error_class[:blocks][:constant_path][:reachable]).to be_nil
        expect(children(standard_error_class, :constant_path).size).to eq(1)

        expect(constant_read_node2[:kind]).to eq(:constant_read)
        expect(constant_read_node2[:line]).to eql(8)
        expect(constant_read_node2[:fields].compact.size).to eq(2)
        expect(constant_read_node2[:fields].fetch(:name)).to eq(:StandardError)
        expect(constant_read_node2[:fields].fetch(:qualified)).to be(false)
        expect(populated_blocks(constant_read_node2)).to be_empty
        expect(standard_error_class[:blocks][:body][:reachable]).to be_nil
        expect(children(standard_error_class, :body).size).to eq(1)

        expect(scope_node2[:kind]).to eq(:scope)
        expect(scope_node2[:line]).to eql(8)
        expect(scope_node2[:fields].compact).to be_empty
        expect(populated_blocks(scope_node2).keys).to contain_exactly(:variables)
        expect(scope_node2[:blocks][:variables][:reachable]).to be_nil
        expect(children(scope_node2, :variables).size).to eq(1)

        expect(variable_definition_node2[:kind]).to eq(:variable_definition)
        expect(variable_definition_node2[:line]).to be_nil
        expect(variable_definition_node2[:fields].compact.size).to eq(2)
        expect(variable_definition_node2[:fields].fetch(:name)).to eq(:self)
        expect(variable_definition_node2[:fields].fetch(:type)).to eq(:"#<Class:StandardError>")
        expect(populated_blocks(variable_definition_node2)).to be_empty

        expect(e1_class[:kind]).to eq(:class)
        expect(e1_class[:line]).to eql(10)
        expect(e1_class[:fields].compact.size).to eq(2)
        expect(e1_class[:fields].fetch(:type)).to eq(:nil)
        expect(e1_class[:fields].fetch(:ancestors)).to eq(%i[E1 StandardError Exception Object BasicObject])
        expect(populated_blocks(e1_class).keys).to contain_exactly(:constant_path, :body)
        expect(e1_class[:blocks][:constant_path][:reachable]).to be_nil
        expect(children(e1_class, :constant_path).size).to eq(1)

        expect(constant_read_node3[:kind]).to eq(:constant_read)
        expect(constant_read_node3[:line]).to eql(10)
        expect(constant_read_node3[:fields].compact.size).to eq(2)
        expect(constant_read_node3[:fields].fetch(:name)).to eq(:E1)
        expect(constant_read_node3[:fields].fetch(:qualified)).to be(false)
        expect(populated_blocks(constant_read_node3)).to be_empty
        expect(e1_class[:blocks][:body][:reachable]).to be_nil
        expect(children(e1_class, :body).size).to eq(1)

        expect(scope_node3[:kind]).to eq(:scope)
        expect(scope_node3[:line]).to eql(10)
        expect(scope_node3[:fields].compact).to be_empty
        expect(populated_blocks(scope_node3).keys).to contain_exactly(:variables)
        expect(scope_node3[:blocks][:variables][:reachable]).to be_nil
        expect(children(scope_node3, :variables).size).to eq(1)

        expect(variable_definition_node3[:kind]).to eq(:variable_definition)
        expect(variable_definition_node3[:line]).to be_nil
        expect(variable_definition_node3[:fields].compact.size).to eq(2)
        expect(variable_definition_node3[:fields].fetch(:name)).to eq(:self)
        expect(variable_definition_node3[:fields].fetch(:type)).to eq(:"#<Class:E1>")
        expect(populated_blocks(variable_definition_node3)).to be_empty

        expect(e2_class[:kind]).to eq(:class)
        expect(e2_class[:line]).to eql(12)
        expect(e2_class[:fields].compact.size).to eq(2)
        expect(e2_class[:fields].fetch(:type)).to eq(:nil)
        expect(e2_class[:fields].fetch(:ancestors)).to eq(%i[E2 StandardError Exception Object BasicObject])
        expect(populated_blocks(e2_class).keys).to contain_exactly(:constant_path, :body)
        expect(e2_class[:blocks][:constant_path][:reachable]).to be_nil
        expect(children(e2_class, :constant_path).size).to eq(1)

        expect(constant_read_node4[:kind]).to eq(:constant_read)
        expect(constant_read_node4[:line]).to eql(12)
        expect(constant_read_node4[:fields].compact.size).to eq(2)
        expect(constant_read_node4[:fields].fetch(:name)).to eq(:E2)
        expect(constant_read_node4[:fields].fetch(:qualified)).to be(false)
        expect(populated_blocks(constant_read_node4)).to be_empty
        expect(e2_class[:blocks][:body][:reachable]).to be_nil
        expect(children(e2_class, :body).size).to eq(1)

        expect(scope_node4[:kind]).to eq(:scope)
        expect(scope_node4[:line]).to eql(12)
        expect(scope_node4[:fields].compact).to be_empty
        expect(populated_blocks(scope_node4).keys).to contain_exactly(:variables)
        expect(scope_node4[:blocks][:variables][:reachable]).to be_nil
        expect(children(scope_node4, :variables).size).to eq(1)

        expect(variable_definition_node4[:kind]).to eq(:variable_definition)
        expect(variable_definition_node4[:line]).to be_nil
        expect(variable_definition_node4[:fields].compact.size).to eq(2)
        expect(variable_definition_node4[:fields].fetch(:name)).to eq(:self)
        expect(variable_definition_node4[:fields].fetch(:type)).to eq(:"#<Class:E2>")
        expect(populated_blocks(variable_definition_node4)).to be_empty

        expect(f_method[:kind]).to eq(:method_definition)
        expect(f_method[:line]).to eql(14)
        expect(f_method[:fields].compact.size).to eq(4)
        expect(f_method[:fields].fetch(:name)).to eq(:f)
        expect(f_method[:fields].fetch(:kind)).to eq(:def)
        expect(f_method[:fields].fetch(:forwarding)).to be(false)
        expect(f_method[:fields].fetch(:return_variable)).to eql(return_value.fetch(:id))
        expect(populated_blocks(f_method).keys).to contain_exactly(:body)
        expect(children(f_method, :body).size).to eq(1)

        expect(f_method_scope[:kind]).to eq(:scope)
        expect(f_method_scope[:line]).to eql(14)
        expect(f_method_scope[:fields].compact).to be_empty
        expect(populated_blocks(f_method_scope).keys).to contain_exactly(:variables, :body)
        expect(f_method_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(f_method_scope, :variables).size).to eq(2)

        expect(variable_definition_node5[:kind]).to eq(:variable_definition)
        expect(variable_definition_node5[:line]).to be_nil
        expect(variable_definition_node5[:fields].compact.size).to eq(2)
        expect(variable_definition_node5[:fields].fetch(:name)).to eq(:self)
        expect(variable_definition_node5[:fields].fetch(:type)).to eq(:Object)
        expect(populated_blocks(variable_definition_node5)).to be_empty

        expect(return_value[:kind]).to eq(:variable_definition)
        expect(return_value[:line]).to be_nil
        expect(return_value[:fields].compact.size).to eq(1)
        expect(return_value[:fields].fetch(:type)).to eq(:never)
        expect(populated_blocks(return_value)).to be_empty
        expect(f_method_scope[:blocks][:body][:reachable]).to be_nil
        expect(children(f_method_scope, :body).size).to eq(1)

        expect(raise_exception_node[:kind]).to eq(:raise_exception)
        expect(raise_exception_node[:line]).to eql(14)
        expect(raise_exception_node[:fields].compact.size).to eq(3)
        expect(raise_exception_node[:fields].fetch(:forwarding)).to be(false)
        expect(raise_exception_node[:fields].fetch(:exception_class)).to eq(:E1)
        expect(raise_exception_node[:fields].fetch(:callee)).to eql(initialize_methods.fetch(:E1).fetch(:id))
        expect(populated_blocks(raise_exception_node).keys).to contain_exactly(:arguments)
        expect(raise_exception_node[:blocks][:arguments][:reachable]).to be_nil
        expect(children(raise_exception_node, :arguments).size).to eq(1)

        expect(argument_node[:kind]).to eq(:argument)
        expect(argument_node[:line]).to eql(14)
        expect(argument_node[:fields].compact).to be_empty
        expect(populated_blocks(argument_node).keys).to contain_exactly(:value)
        expect(argument_node[:blocks][:value][:reachable]).to be_nil
        expect(children(argument_node, :value).size).to eq(1)

        expect(constant_read_node5[:kind]).to eq(:constant_read)
        expect(constant_read_node5[:line]).to eql(14)
        expect(constant_read_node5[:fields].compact.size).to eq(4)
        expect(constant_read_node5[:fields].fetch(:name)).to eq(:E1)
        expect(constant_read_node5[:fields].fetch(:qualified)).to be(false)
        expect(constant_read_node5[:fields].fetch(:type)).to eq(:"#<Class:E1>")
        expect(constant_read_node5[:fields].fetch(:owners)).to match([:Object])
        expect(populated_blocks(constant_read_node5)).to be_empty

        expect(g_method[:kind]).to eq(:method_definition)
        expect(g_method[:line]).to eql(15)
        expect(g_method[:fields].compact.size).to eq(4)
        expect(g_method[:fields].fetch(:name)).to eq(:g)
        expect(g_method[:fields].fetch(:kind)).to eq(:def)
        expect(g_method[:fields].fetch(:forwarding)).to be(false)
        expect(g_method[:fields].fetch(:return_variable)).to eql(return_value2.fetch(:id))
        expect(populated_blocks(g_method).keys).to contain_exactly(:body)
        expect(children(g_method, :body).size).to eq(1)

        expect(g_method_scope[:kind]).to eq(:scope)
        expect(g_method_scope[:line]).to eql(15)
        expect(g_method_scope[:fields].compact).to be_empty
        expect(populated_blocks(g_method_scope).keys).to contain_exactly(:variables, :body)
        expect(g_method_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(g_method_scope, :variables).size).to eq(2)

        expect(variable_definition_node6[:kind]).to eq(:variable_definition)
        expect(variable_definition_node6[:line]).to be_nil
        expect(variable_definition_node6[:fields].compact.size).to eq(2)
        expect(variable_definition_node6[:fields].fetch(:name)).to eq(:self)
        expect(variable_definition_node6[:fields].fetch(:type)).to eq(:Object)
        expect(populated_blocks(variable_definition_node6)).to be_empty

        expect(return_value2[:kind]).to eq(:variable_definition)
        expect(return_value2[:line]).to be_nil
        expect(return_value2[:fields].compact.size).to eq(1)
        expect(return_value2[:fields].fetch(:type)).to eq(:never)
        expect(populated_blocks(return_value2)).to be_empty
        expect(g_method_scope[:blocks][:body][:reachable]).to be_nil
        expect(children(g_method_scope, :body).size).to eq(1)

        expect(raise_exception_node2[:kind]).to eq(:raise_exception)
        expect(raise_exception_node2[:line]).to eql(15)
        expect(raise_exception_node2[:fields].compact.size).to eq(3)
        expect(raise_exception_node2[:fields].fetch(:forwarding)).to be(false)
        expect(raise_exception_node2[:fields].fetch(:exception_class)).to eq(:E2)
        expect(raise_exception_node2[:fields].fetch(:callee)).to eql(initialize_methods.fetch(:E2).fetch(:id))
        expect(populated_blocks(raise_exception_node2).keys).to contain_exactly(:arguments)
        expect(raise_exception_node2[:blocks][:arguments][:reachable]).to be_nil
        expect(children(raise_exception_node2, :arguments).size).to eq(1)

        expect(argument_node2[:kind]).to eq(:argument)
        expect(argument_node2[:line]).to eql(15)
        expect(argument_node2[:fields].compact).to be_empty
        expect(populated_blocks(argument_node2).keys).to contain_exactly(:value)
        expect(argument_node2[:blocks][:value][:reachable]).to be_nil
        expect(children(argument_node2, :value).size).to eq(1)

        expect(constant_read_node6[:kind]).to eq(:constant_read)
        expect(constant_read_node6[:line]).to eql(15)
        expect(constant_read_node6[:fields].compact.size).to eq(4)
        expect(constant_read_node6[:fields].fetch(:name)).to eq(:E2)
        expect(constant_read_node6[:fields].fetch(:qualified)).to be(false)
        expect(constant_read_node6[:fields].fetch(:type)).to eq(:"#<Class:E2>")
        expect(constant_read_node6[:fields].fetch(:owners)).to match([:Object])
        expect(populated_blocks(constant_read_node6)).to be_empty

        expect(begin_node[:kind]).to eq(:begin)
        expect(begin_node[:line]).to eql(16)
        expect(begin_node[:fields].compact.size).to eq(1)
        expect(begin_node[:fields].fetch(:type)).to eq(:nil)
        expect(populated_blocks(begin_node).keys).to contain_exactly(:statements, :rescue_clauses)
        expect(begin_node[:blocks][:statements][:reachable]).to be_nil
        expect(children(begin_node, :statements).size).to eq(2)

        expect(call_node[:kind]).to eq(:call)
        expect(call_node[:line]).to eql(17)
        expect(call_node[:fields].compact.size).to eq(6)
        expect(call_node[:fields].fetch(:name)).to eq(:f)
        expect(call_node[:fields].fetch(:safe_navigation)).to be(false)
        expect(call_node[:fields].fetch(:forwarding)).to be(false)
        expect(call_node[:fields].fetch(:attribute_write)).to be(false)
        expect(call_node[:fields].fetch(:callee)).to eql(f_method.fetch(:id))
        expect(call_node[:fields].fetch(:type)).to eq(:never)
        expect(populated_blocks(call_node)).to be_empty

        expect(call_node2[:kind]).to eq(:call)
        expect(call_node2[:line]).to eql(18)
        expect(call_node2[:fields].compact.size).to eq(6)
        expect(call_node2[:fields].fetch(:name)).to eq(:g)
        expect(call_node2[:fields].fetch(:safe_navigation)).to be(false)
        expect(call_node2[:fields].fetch(:forwarding)).to be(false)
        expect(call_node2[:fields].fetch(:attribute_write)).to be(false)
        expect(call_node2[:fields].fetch(:callee)).to eql(g_method.fetch(:id))
        expect(call_node2[:fields].fetch(:type)).to eq(:never)
        expect(populated_blocks(call_node2)).to be_empty
        expect(children(begin_node, :rescue_clauses).size).to eq(2)

        expect(rescue_node[:kind]).to eq(:rescue)
        expect(rescue_node[:line]).to eql(19)
        expect(rescue_node[:fields].compact.size).to eq(2)
        expect(rescue_node[:fields].fetch(:variable)).to eql(e_definition.fetch(:id))
        expect(rescue_node[:fields].fetch(:exception_class)).to eq(:E1)
        expect(populated_blocks(rescue_node).keys).to contain_exactly(:exceptions, :variables, :statements)
        expect(rescue_node[:blocks][:exceptions][:reachable]).to be(true)
        expect(children(rescue_node, :exceptions).size).to eq(1)

        expect(constant_read_node7[:kind]).to eq(:constant_read)
        expect(constant_read_node7[:line]).to eql(19)
        expect(constant_read_node7[:fields].compact.size).to eq(4)
        expect(constant_read_node7[:fields].fetch(:name)).to eq(:E1)
        expect(constant_read_node7[:fields].fetch(:qualified)).to be(false)
        expect(constant_read_node7[:fields].fetch(:type)).to eq(:"#<Class:E1>")
        expect(constant_read_node7[:fields].fetch(:owners)).to match([:Object])
        expect(populated_blocks(constant_read_node7)).to be_empty
        expect(rescue_node[:blocks][:variables][:reachable]).to be_nil
        expect(children(rescue_node, :variables).size).to eq(1)

        expect(e_definition[:kind]).to eq(:variable_definition)
        expect(e_definition[:line]).to be_nil
        expect(e_definition[:fields].compact.size).to eq(2)
        expect(e_definition[:fields].fetch(:name)).to eq(:e)
        expect(e_definition[:fields].fetch(:type)).to eq(:E1)
        expect(populated_blocks(e_definition)).to be_empty
        expect(rescue_node[:blocks][:statements][:reachable]).to be(true)
        expect(children(rescue_node, :statements).size).to eq(2)

        expect(local_variable_read_node[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node[:line]).to eql(20)
        expect(local_variable_read_node[:fields].compact.size).to eq(2)
        expect(local_variable_read_node[:fields].fetch(:variable)).to eql(e_definition.fetch(:id))
        expect(local_variable_read_node[:fields].fetch(:type)).to eq(:E1)
        expect(populated_blocks(local_variable_read_node)).to be_empty

        expect(nil_node[:kind]).to eq(:nil)
        expect(nil_node[:line]).to eql(20)
        expect(nil_node[:fields].compact).to be_empty
        expect(populated_blocks(nil_node)).to be_empty

        expect(rescue_node2[:kind]).to eq(:rescue)
        expect(rescue_node2[:line]).to eql(21)
        expect(rescue_node2[:fields].compact.size).to eq(1)
        expect(rescue_node2[:fields].fetch(:variable)).to eql(e_definition2.fetch(:id))
        expect(populated_blocks(rescue_node2).keys).to contain_exactly(:exceptions, :variables, :statements)
        expect(rescue_node2[:blocks][:exceptions][:reachable]).to be(false)
        expect(children(rescue_node2, :exceptions).size).to eq(1)

        expect(constant_read_node8[:kind]).to eq(:constant_read)
        expect(constant_read_node8[:line]).to eql(21)
        expect(constant_read_node8[:fields].compact.size).to eq(4)
        expect(constant_read_node8[:fields].fetch(:name)).to eq(:E2)
        expect(constant_read_node8[:fields].fetch(:qualified)).to be(false)
        expect(constant_read_node8[:fields].fetch(:type)).to eq(:"#<Class:E2>")
        expect(constant_read_node8[:fields].fetch(:owners)).to match([:Object])
        expect(populated_blocks(constant_read_node8)).to be_empty
        expect(rescue_node2[:blocks][:variables][:reachable]).to be_nil
        expect(children(rescue_node2, :variables).size).to eq(1)

        expect(e_definition2[:kind]).to eq(:variable_definition)
        expect(e_definition2[:line]).to be_nil
        expect(e_definition2[:fields].compact.size).to eq(2)
        expect(e_definition2[:fields].fetch(:name)).to eq(:e)
        expect(e_definition2[:fields].fetch(:type)).to eq(:nil)
        expect(populated_blocks(e_definition2)).to be_empty
        expect(rescue_node2[:blocks][:statements][:reachable]).to be(false)
        expect(children(rescue_node2, :statements).size).to eq(2)

        expect(local_variable_read_node2[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node2[:line]).to eql(22)
        expect(local_variable_read_node2[:fields].compact.size).to eq(2)
        expect(local_variable_read_node2[:fields].fetch(:variable)).to eql(e_definition2.fetch(:id))
        expect(local_variable_read_node2[:fields].fetch(:type)).to eq(:nil)
        expect(populated_blocks(local_variable_read_node2)).to be_empty

        expect(nil_node2[:kind]).to eq(:nil)
        expect(nil_node2[:line]).to eql(22)
        expect(nil_node2[:fields].compact).to be_empty
        expect(populated_blocks(nil_node2)).to be_empty

        expect(begin_node2[:kind]).to eq(:begin)
        expect(begin_node2[:line]).to eql(24)
        expect(begin_node2[:fields].compact.size).to eq(1)
        expect(begin_node2[:fields].fetch(:type)).to eq(:nil)
        expect(populated_blocks(begin_node2).keys).to contain_exactly(:statements, :rescue_clauses)
        expect(begin_node2[:blocks][:statements][:reachable]).to be_nil
        expect(children(begin_node2, :statements).size).to eq(1)

        expect(if_node[:kind]).to eq(:if)
        expect(if_node[:line]).to eql(25)
        expect(if_node[:fields].compact.size).to eq(1)
        expect(if_node[:fields].fetch(:type)).to eq(:nil)
        expect(populated_blocks(if_node).keys).to contain_exactly(:predicate, :statements, :subsequent)
        expect(if_node[:blocks][:predicate][:reachable]).to be_nil
        expect(children(if_node, :predicate).size).to eq(1)

        expect(false_kind_node[:kind]).to eq(false_kind)
        expect(false_kind_node[:line]).to eql(25)
        expect(false_kind_node[:fields].compact).to be_empty
        expect(populated_blocks(false_kind_node)).to be_empty
        expect(if_node[:blocks][:statements][:reachable]).to be(false)
        expect(children(if_node, :statements).size).to eq(1)

        expect(call_node3[:kind]).to eq(:call)
        expect(call_node3[:line]).to eql(26)
        expect(call_node3[:fields].compact.size).to eq(6)
        expect(call_node3[:fields].fetch(:name)).to eq(:g)
        expect(call_node3[:fields].fetch(:safe_navigation)).to be(false)
        expect(call_node3[:fields].fetch(:forwarding)).to be(false)
        expect(call_node3[:fields].fetch(:attribute_write)).to be(false)
        expect(call_node3[:fields].fetch(:callee)).to eql(g_method.fetch(:id))
        expect(call_node3[:fields].fetch(:type)).to eq(:never)
        expect(populated_blocks(call_node3)).to be_empty
        expect(if_node[:blocks][:subsequent][:reachable]).to be(true)
        expect(children(if_node, :subsequent).size).to eq(0)
        expect(children(begin_node2, :rescue_clauses).size).to eq(1)

        expect(rescue_node3[:kind]).to eq(:rescue)
        expect(rescue_node3[:line]).to eql(28)
        expect(rescue_node3[:fields].compact.size).to eq(1)
        expect(rescue_node3[:fields].fetch(:variable)).to eql(e_definition3.fetch(:id))
        expect(populated_blocks(rescue_node3).keys).to contain_exactly(:exceptions, :variables, :statements)
        expect(rescue_node3[:blocks][:exceptions][:reachable]).to be(false)
        expect(children(rescue_node3, :exceptions).size).to eq(1)

        expect(constant_read_node9[:kind]).to eq(:constant_read)
        expect(constant_read_node9[:line]).to eql(28)
        expect(constant_read_node9[:fields].compact.size).to eq(4)
        expect(constant_read_node9[:fields].fetch(:name)).to eq(:E2)
        expect(constant_read_node9[:fields].fetch(:qualified)).to be(false)
        expect(constant_read_node9[:fields].fetch(:type)).to eq(:"#<Class:E2>")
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

        expect(local_variable_read_node3[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node3[:line]).to eql(29)
        expect(local_variable_read_node3[:fields].compact.size).to eq(2)
        expect(local_variable_read_node3[:fields].fetch(:variable)).to eql(e_definition3.fetch(:id))
        expect(local_variable_read_node3[:fields].fetch(:type)).to eq(:nil)
        expect(populated_blocks(local_variable_read_node3)).to be_empty

        expect(nil_node3[:kind]).to eq(:nil)
        expect(nil_node3[:line]).to eql(29)
        expect(nil_node3[:fields].compact).to be_empty
        expect(populated_blocks(nil_node3)).to be_empty
      end
    end

    context "with raises of nilable values and of a class whose initialize rejects the message" do
      let(:source) { <<~RUBY }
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
        class Exception
          def initialize(message = nil) = nil
        end
        class StandardError < Exception
        end
        class E < StandardError
        end
        class Strict < StandardError
          def initialize = nil
        end
        class RuntimeError < StandardError
        end
        class TypeError < StandardError
        end
        c = true
        x = c ? E.new : nil
        k = c ? E : nil
        s = c ? "m" : nil
        begin
          Primitive.raise_exception(x)
        rescue => e
          e; nil
        end
        begin
          Primitive.raise_exception(k)
        rescue => e
          e; nil
        end
        begin
          Primitive.raise_exception(s)
        rescue => e
          e; nil
        end
        begin
          Primitive.raise_exception(Strict, "m")
        rescue => e
          e; nil
        end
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
      let(:exception_class) { statements.fetch(3) }
      let(:exception_class_scope) { children(exception_class, :body).fetch(0) }
      let(:initialize_method2) { children(exception_class_scope, :body).fetch(0) }
      let(:initialize_method2_scope) { children(initialize_method2, :body).fetch(0) }
      let(:return_value3) { children(initialize_method2_scope, :variables).fetch(2) }
      let(:message_definition) { children(initialize_method2_scope, :variables).fetch(1) }
      let(:initialize_method3) { children(exception_class_scope, :body).fetch(1) }
      let(:initialize_method3_scope) { children(initialize_method3, :body).fetch(0) }
      let(:return_value4) { children(initialize_method3_scope, :variables).fetch(2) }
      let(:message_definition2) { children(initialize_method3_scope, :variables).fetch(1) }
      let(:strict_class) { statements.fetch(6) }
      let(:strict_class_scope) { children(strict_class, :body).fetch(0) }
      let(:initialize_method4) { children(strict_class_scope, :body).fetch(0) }
      let(:initialize_method4_scope) { children(initialize_method4, :body).fetch(0) }
      let(:return_value5) { children(initialize_method4_scope, :variables).fetch(1) }
      let(:c_definition) { variable_definitions.fetch(1) }
      let(:x_definition) { variable_definitions.fetch(2) }
      let(:k_definition) { variable_definitions.fetch(3) }
      let(:s_definition) { variable_definitions.fetch(4) }
      let(:begin_node) { statements.fetch(13) }
      let(:rescue_node) { children(begin_node, :rescue_clauses).fetch(0) }
      let(:e_definition) { children(rescue_node, :variables).fetch(0) }
      let(:rescue_node2) { children(begin_node, :rescue_clauses).fetch(1) }
      let(:e_definition2) { children(rescue_node2, :variables).fetch(0) }
      let(:begin_node2) { statements.fetch(14) }
      let(:rescue_node3) { children(begin_node2, :rescue_clauses).fetch(0) }
      let(:e_definition3) { children(rescue_node3, :variables).fetch(0) }
      let(:rescue_node4) { children(begin_node2, :rescue_clauses).fetch(1) }
      let(:e_definition4) { children(rescue_node4, :variables).fetch(0) }
      let(:begin_node3) { statements.fetch(15) }
      let(:rescue_node5) { children(begin_node3, :rescue_clauses).fetch(0) }
      let(:e_definition5) { children(rescue_node5, :variables).fetch(0) }
      let(:rescue_node6) { children(begin_node3, :rescue_clauses).fetch(1) }
      let(:e_definition6) { children(rescue_node6, :variables).fetch(0) }
      let(:begin_node4) { statements.fetch(16) }
      let(:rescue_node7) { children(begin_node4, :rescue_clauses).fetch(0) }
      let(:e_definition7) { children(rescue_node7, :variables).fetch(0) }
      let(:object_class) { statements.fetch(1) }
      let(:standard_error_class) { statements.fetch(4) }
      let(:e_class) { statements.fetch(5) }
      let(:runtime_error_class) { statements.fetch(7) }
      let(:type_error_class) { statements.fetch(8) }
      let(:write_c) { statements.fetch(9) }
      let(:write_x) { statements.fetch(10) }
      let(:conditional) { children(write_x, :value).fetch(0) }
      let(:write_k) { statements.fetch(11) }
      let(:write_s) { statements.fetch(12) }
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
      let(:constant_read_node4) { children(exception_class, :constant_path).fetch(0) }
      let(:variable_definition_node6) { children(exception_class_scope, :variables).fetch(0) }
      let(:parameter_node) { children(initialize_method2, :positional_parameters).fetch(0) }
      let(:nil_node) { children(parameter_node, :value).fetch(0) }
      let(:variable_definition_node7) { children(initialize_method2_scope, :variables).fetch(0) }
      let(:nil_node2) { children(initialize_method2_scope, :body).fetch(0) }
      let(:parameter_node2) { children(initialize_method3, :positional_parameters).fetch(0) }
      let(:nil_node3) { children(parameter_node2, :value).fetch(0) }
      let(:variable_definition_node8) { children(initialize_method3_scope, :variables).fetch(0) }
      let(:nil_node4) { children(initialize_method3_scope, :body).fetch(0) }
      let(:constant_read_node5) { children(standard_error_class, :constant_path).fetch(0) }
      let(:scope_node2) { children(standard_error_class, :body).fetch(0) }
      let(:variable_definition_node9) { children(scope_node2, :variables).fetch(0) }
      let(:constant_read_node6) { children(e_class, :constant_path).fetch(0) }
      let(:scope_node3) { children(e_class, :body).fetch(0) }
      let(:variable_definition_node10) { children(scope_node3, :variables).fetch(0) }
      let(:constant_read_node7) { children(strict_class, :constant_path).fetch(0) }
      let(:variable_definition_node11) { children(strict_class_scope, :variables).fetch(0) }
      let(:variable_definition_node12) { children(initialize_method4_scope, :variables).fetch(0) }
      let(:nil_node5) { children(initialize_method4_scope, :body).fetch(0) }
      let(:constant_read_node8) { children(runtime_error_class, :constant_path).fetch(0) }
      let(:scope_node4) { children(runtime_error_class, :body).fetch(0) }
      let(:variable_definition_node13) { children(scope_node4, :variables).fetch(0) }
      let(:constant_read_node9) { children(type_error_class, :constant_path).fetch(0) }
      let(:scope_node5) { children(type_error_class, :body).fetch(0) }
      let(:variable_definition_node14) { children(scope_node5, :variables).fetch(0) }
      let(:local_variable_target_node) { children(write_c, :target).fetch(0) }
      let(:true_kind_node) { children(write_c, :value).fetch(0) }
      let(:local_variable_target_node2) { children(write_x, :target).fetch(0) }
      let(:local_variable_read_node) { children(conditional, :predicate).fetch(0) }
      let(:nil_node6) { children(conditional, :subsequent).fetch(0) }
      let(:call_node) { children(conditional, :statements).fetch(0) }
      let(:constant_read_node10) { children(call_node, :receiver).fetch(0) }
      let(:local_variable_target_node3) { children(write_k, :target).fetch(0) }
      let(:if_node) { children(write_k, :value).fetch(0) }
      let(:local_variable_read_node2) { children(if_node, :predicate).fetch(0) }
      let(:constant_read_node11) { children(if_node, :statements).fetch(0) }
      let(:nil_node7) { children(if_node, :subsequent).fetch(0) }
      let(:local_variable_target_node4) { children(write_s, :target).fetch(0) }
      let(:if_node2) { children(write_s, :value).fetch(0) }
      let(:local_variable_read_node3) { children(if_node2, :predicate).fetch(0) }
      let(:string_node) { children(if_node2, :statements).fetch(0) }
      let(:nil_node8) { children(if_node2, :subsequent).fetch(0) }
      let(:raise_exception_node) { children(begin_node, :statements).fetch(0) }
      let(:argument_node) { children(raise_exception_node, :arguments).fetch(0) }
      let(:local_variable_read_node4) { children(argument_node, :value).fetch(0) }
      let(:local_variable_read_node5) { children(rescue_node, :statements).fetch(0) }
      let(:nil_node9) { children(rescue_node, :statements).fetch(1) }
      let(:local_variable_read_node6) { children(rescue_node2, :statements).fetch(0) }
      let(:nil_node10) { children(rescue_node2, :statements).fetch(1) }
      let(:raise_exception_node2) { children(begin_node2, :statements).fetch(0) }
      let(:argument_node2) { children(raise_exception_node2, :arguments).fetch(0) }
      let(:local_variable_read_node7) { children(argument_node2, :value).fetch(0) }
      let(:local_variable_read_node8) { children(rescue_node3, :statements).fetch(0) }
      let(:nil_node11) { children(rescue_node3, :statements).fetch(1) }
      let(:local_variable_read_node9) { children(rescue_node4, :statements).fetch(0) }
      let(:nil_node12) { children(rescue_node4, :statements).fetch(1) }
      let(:raise_exception_node3) { children(begin_node3, :statements).fetch(0) }
      let(:argument_node3) { children(raise_exception_node3, :arguments).fetch(0) }
      let(:local_variable_read_node10) { children(argument_node3, :value).fetch(0) }
      let(:local_variable_read_node11) { children(rescue_node5, :statements).fetch(0) }
      let(:nil_node13) { children(rescue_node5, :statements).fetch(1) }
      let(:local_variable_read_node12) { children(rescue_node6, :statements).fetch(0) }
      let(:nil_node14) { children(rescue_node6, :statements).fetch(1) }
      let(:local_variable_read_node13) { children(rescue_node7, :statements).fetch(0) }
      let(:nil_node15) { children(rescue_node7, :statements).fetch(1) }
      let(:raise_exception_node4) { children(begin_node4, :statements).fetch(0) }
      let(:argument_node4) { children(raise_exception_node4, :arguments).fetch(0) }
      let(:constant_read_node12) { children(argument_node4, :value).fetch(0) }
      let(:argument_node5) { children(raise_exception_node4, :arguments).fetch(1) }
      let(:string_node2) { children(argument_node5, :value).fetch(0) }

      it do # rubocop:disable Metrics/BlockLength
        expect(variable_definitions.size).to eq(5)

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
        expect(c_definition[:fields].fetch(:type)).to eq(:Bool)
        expect(populated_blocks(c_definition)).to be_empty

        expect(x_definition[:kind]).to eq(:variable_definition)
        expect(x_definition[:line]).to be_nil
        expect(x_definition[:fields].compact.size).to eq(2)
        expect(x_definition[:fields].fetch(:name)).to eq(:x)
        expect(x_definition[:fields].fetch(:type)).to eq(:E?)
        expect(populated_blocks(x_definition)).to be_empty

        expect(k_definition[:kind]).to eq(:variable_definition)
        expect(k_definition[:line]).to be_nil
        expect(k_definition[:fields].compact.size).to eq(2)
        expect(k_definition[:fields].fetch(:name)).to eq(:k)
        expect(k_definition[:fields].fetch(:type)).to eq(:"#<Class:E>?")
        expect(populated_blocks(k_definition)).to be_empty

        expect(s_definition[:kind]).to eq(:variable_definition)
        expect(s_definition[:line]).to be_nil
        expect(s_definition[:fields].compact.size).to eq(2)
        expect(s_definition[:fields].fetch(:name)).to eq(:s)
        expect(s_definition[:fields].fetch(:type)).to eq(:String?)
        expect(populated_blocks(s_definition)).to be_empty
        expect(statements.size).to eq(17)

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
        expect(variable_definition_node2[:fields].compact.size).to eq(1)
        expect(variable_definition_node2[:fields].fetch(:name)).to eq(:self)
        expect(populated_blocks(variable_definition_node2)).to be_empty

        expect(return_value[:kind]).to eq(:variable_definition)
        expect(return_value[:line]).to be_nil
        expect(return_value[:fields].compact).to be_empty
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
        expect(variable_definition_node5[:fields].fetch(:type)).to eq(:"#<Class:E>")
        expect(populated_blocks(variable_definition_node5)).to be_empty

        expect(return_value2[:kind]).to eq(:variable_definition)
        expect(return_value2[:line]).to be_nil
        expect(return_value2[:fields].compact.size).to eq(1)
        expect(return_value2[:fields].fetch(:type)).to eq(:E)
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
        expect(new_instance_node[:fields].fetch(:callee)).to eql(initialize_method2.fetch(:id))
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

        expect(exception_class[:kind]).to eq(:class)
        expect(exception_class[:line]).to eql(11)
        expect(exception_class[:fields].compact.size).to eq(1)
        expect(exception_class[:fields].fetch(:ancestors)).to eq(%i[Exception Object BasicObject])
        expect(populated_blocks(exception_class).keys).to contain_exactly(:constant_path, :body)
        expect(exception_class[:blocks][:constant_path][:reachable]).to be_nil
        expect(children(exception_class, :constant_path).size).to eq(1)

        expect(constant_read_node4[:kind]).to eq(:constant_read)
        expect(constant_read_node4[:line]).to eql(11)
        expect(constant_read_node4[:fields].compact.size).to eq(2)
        expect(constant_read_node4[:fields].fetch(:name)).to eq(:Exception)
        expect(constant_read_node4[:fields].fetch(:qualified)).to be(false)
        expect(populated_blocks(constant_read_node4)).to be_empty
        expect(children(exception_class, :body).size).to eq(1)

        expect(exception_class_scope[:kind]).to eq(:scope)
        expect(exception_class_scope[:line]).to eql(11)
        expect(exception_class_scope[:fields].compact).to be_empty
        expect(populated_blocks(exception_class_scope).keys).to contain_exactly(:variables, :body)
        expect(exception_class_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(exception_class_scope, :variables).size).to eq(1)

        expect(variable_definition_node6[:kind]).to eq(:variable_definition)
        expect(variable_definition_node6[:line]).to be_nil
        expect(variable_definition_node6[:fields].compact.size).to eq(2)
        expect(variable_definition_node6[:fields].fetch(:name)).to eq(:self)
        expect(variable_definition_node6[:fields].fetch(:type)).to eq(:"#<Class:Exception>")
        expect(populated_blocks(variable_definition_node6)).to be_empty
        expect(children(exception_class_scope, :body).size).to eq(3)

        expect(initialize_method2[:kind]).to eq(:method_definition)
        expect(initialize_method2[:line]).to eql(12)
        expect(initialize_method2[:fields].compact.size).to eq(4)
        expect(initialize_method2[:fields].fetch(:name)).to eq(:initialize)
        expect(initialize_method2[:fields].fetch(:kind)).to eq(:def)
        expect(initialize_method2[:fields].fetch(:forwarding)).to be(false)
        expect(initialize_method2[:fields].fetch(:return_variable)).to eql(return_value3.fetch(:id))
        expect(populated_blocks(initialize_method2).keys).to contain_exactly(:positional_parameters, :body)
        expect(initialize_method2[:blocks][:positional_parameters][:reachable]).to be_nil
        expect(children(initialize_method2, :positional_parameters).size).to eq(1)

        expect(parameter_node[:kind]).to eq(:parameter)
        expect(parameter_node[:line]).to eql(12)
        expect(parameter_node[:fields].compact.size).to eq(1)
        expect(parameter_node[:fields].fetch(:variable)).to eql(message_definition.fetch(:id))
        expect(populated_blocks(parameter_node).keys).to contain_exactly(:value)
        expect(parameter_node[:blocks][:value][:reachable]).to be_nil
        expect(children(parameter_node, :value).size).to eq(1)

        expect(nil_node[:kind]).to eq(:nil)
        expect(nil_node[:line]).to eql(12)
        expect(nil_node[:fields].compact).to be_empty
        expect(populated_blocks(nil_node)).to be_empty
        expect(initialize_method2[:blocks][:body][:reachable]).to be_nil
        expect(children(initialize_method2, :body).size).to eq(1)

        expect(initialize_method2_scope[:kind]).to eq(:scope)
        expect(initialize_method2_scope[:line]).to eql(12)
        expect(initialize_method2_scope[:fields].compact).to be_empty
        expect(populated_blocks(initialize_method2_scope).keys).to contain_exactly(:variables, :body)
        expect(initialize_method2_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(initialize_method2_scope, :variables).size).to eq(3)

        expect(variable_definition_node7[:kind]).to eq(:variable_definition)
        expect(variable_definition_node7[:line]).to be_nil
        expect(variable_definition_node7[:fields].compact.size).to eq(2)
        expect(variable_definition_node7[:fields].fetch(:name)).to eq(:self)
        expect(variable_definition_node7[:fields].fetch(:type)).to eq(:E)
        expect(populated_blocks(variable_definition_node7)).to be_empty

        expect(message_definition[:kind]).to eq(:variable_definition)
        expect(message_definition[:line]).to be_nil
        expect(message_definition[:fields].compact.size).to eq(2)
        expect(message_definition[:fields].fetch(:name)).to eq(:message)
        expect(message_definition[:fields].fetch(:type)).to eq(:nil)
        expect(populated_blocks(message_definition)).to be_empty

        expect(return_value3[:kind]).to eq(:variable_definition)
        expect(return_value3[:line]).to be_nil
        expect(return_value3[:fields].compact.size).to eq(1)
        expect(return_value3[:fields].fetch(:type)).to eq(:nil)
        expect(populated_blocks(return_value3)).to be_empty
        expect(initialize_method2_scope[:blocks][:body][:reachable]).to be_nil
        expect(children(initialize_method2_scope, :body).size).to eq(1)

        expect(nil_node2[:kind]).to eq(:nil)
        expect(nil_node2[:line]).to eql(12)
        expect(nil_node2[:fields].compact).to be_empty
        expect(populated_blocks(nil_node2)).to be_empty

        expect(initialize_method3[:kind]).to eq(:method_definition)
        expect(initialize_method3[:line]).to eql(12)
        expect(initialize_method3[:fields].compact.size).to eq(4)
        expect(initialize_method3[:fields].fetch(:name)).to eq(:initialize)
        expect(initialize_method3[:fields].fetch(:kind)).to eq(:def)
        expect(initialize_method3[:fields].fetch(:forwarding)).to be(false)
        expect(initialize_method3[:fields].fetch(:return_variable)).to eql(return_value4.fetch(:id))
        expect(populated_blocks(initialize_method3).keys).to contain_exactly(:positional_parameters, :body)
        expect(initialize_method3[:blocks][:positional_parameters][:reachable]).to be_nil
        expect(children(initialize_method3, :positional_parameters).size).to eq(1)

        expect(parameter_node2[:kind]).to eq(:parameter)
        expect(parameter_node2[:line]).to eql(12)
        expect(parameter_node2[:fields].compact.size).to eq(1)
        expect(parameter_node2[:fields].fetch(:variable)).to eql(message_definition2.fetch(:id))
        expect(populated_blocks(parameter_node2).keys).to contain_exactly(:value)
        expect(parameter_node2[:blocks][:value][:reachable]).to be_nil
        expect(children(parameter_node2, :value).size).to eq(1)

        expect(nil_node3[:kind]).to eq(:nil)
        expect(nil_node3[:line]).to eql(12)
        expect(nil_node3[:fields].compact).to be_empty
        expect(populated_blocks(nil_node3)).to be_empty
        expect(initialize_method3[:blocks][:body][:reachable]).to be_nil
        expect(children(initialize_method3, :body).size).to eq(1)

        expect(initialize_method3_scope[:kind]).to eq(:scope)
        expect(initialize_method3_scope[:line]).to eql(12)
        expect(initialize_method3_scope[:fields].compact).to be_empty
        expect(populated_blocks(initialize_method3_scope).keys).to contain_exactly(:variables, :body)
        expect(initialize_method3_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(initialize_method3_scope, :variables).size).to eq(3)

        expect(variable_definition_node8[:kind]).to eq(:variable_definition)
        expect(variable_definition_node8[:line]).to be_nil
        expect(variable_definition_node8[:fields].compact.size).to eq(2)
        expect(variable_definition_node8[:fields].fetch(:name)).to eq(:self)
        expect(variable_definition_node8[:fields].fetch(:type)).to eq(:RuntimeError)
        expect(populated_blocks(variable_definition_node8)).to be_empty

        expect(message_definition2[:kind]).to eq(:variable_definition)
        expect(message_definition2[:line]).to be_nil
        expect(message_definition2[:fields].compact.size).to eq(2)
        expect(message_definition2[:fields].fetch(:name)).to eq(:message)
        expect(message_definition2[:fields].fetch(:type)).to eq(:String)
        expect(populated_blocks(message_definition2)).to be_empty

        expect(return_value4[:kind]).to eq(:variable_definition)
        expect(return_value4[:line]).to be_nil
        expect(return_value4[:fields].compact.size).to eq(1)
        expect(return_value4[:fields].fetch(:type)).to eq(:nil)
        expect(populated_blocks(return_value4)).to be_empty
        expect(initialize_method3_scope[:blocks][:body][:reachable]).to be_nil
        expect(children(initialize_method3_scope, :body).size).to eq(1)

        expect(nil_node4[:kind]).to eq(:nil)
        expect(nil_node4[:line]).to eql(12)
        expect(nil_node4[:fields].compact).to be_empty
        expect(populated_blocks(nil_node4)).to be_empty

        expect(standard_error_class[:kind]).to eq(:class)
        expect(standard_error_class[:line]).to eql(14)
        expect(standard_error_class[:fields].compact.size).to eq(2)
        expect(standard_error_class[:fields].fetch(:type)).to eq(:nil)
        expect(standard_error_class[:fields].fetch(:ancestors)).to eq(%i[StandardError Exception Object BasicObject])
        expect(populated_blocks(standard_error_class).keys).to contain_exactly(:constant_path, :body)
        expect(standard_error_class[:blocks][:constant_path][:reachable]).to be_nil
        expect(children(standard_error_class, :constant_path).size).to eq(1)

        expect(constant_read_node5[:kind]).to eq(:constant_read)
        expect(constant_read_node5[:line]).to eql(14)
        expect(constant_read_node5[:fields].compact.size).to eq(2)
        expect(constant_read_node5[:fields].fetch(:name)).to eq(:StandardError)
        expect(constant_read_node5[:fields].fetch(:qualified)).to be(false)
        expect(populated_blocks(constant_read_node5)).to be_empty
        expect(standard_error_class[:blocks][:body][:reachable]).to be_nil
        expect(children(standard_error_class, :body).size).to eq(1)

        expect(scope_node2[:kind]).to eq(:scope)
        expect(scope_node2[:line]).to eql(14)
        expect(scope_node2[:fields].compact).to be_empty
        expect(populated_blocks(scope_node2).keys).to contain_exactly(:variables)
        expect(scope_node2[:blocks][:variables][:reachable]).to be_nil
        expect(children(scope_node2, :variables).size).to eq(1)

        expect(variable_definition_node9[:kind]).to eq(:variable_definition)
        expect(variable_definition_node9[:line]).to be_nil
        expect(variable_definition_node9[:fields].compact.size).to eq(2)
        expect(variable_definition_node9[:fields].fetch(:name)).to eq(:self)
        expect(variable_definition_node9[:fields].fetch(:type)).to eq(:"#<Class:StandardError>")
        expect(populated_blocks(variable_definition_node9)).to be_empty

        expect(e_class[:kind]).to eq(:class)
        expect(e_class[:line]).to eql(16)
        expect(e_class[:fields].compact.size).to eq(2)
        expect(e_class[:fields].fetch(:type)).to eq(:nil)
        expect(e_class[:fields].fetch(:ancestors)).to eq(%i[E StandardError Exception Object BasicObject])
        expect(populated_blocks(e_class).keys).to contain_exactly(:constant_path, :body)
        expect(e_class[:blocks][:constant_path][:reachable]).to be_nil
        expect(children(e_class, :constant_path).size).to eq(1)

        expect(constant_read_node6[:kind]).to eq(:constant_read)
        expect(constant_read_node6[:line]).to eql(16)
        expect(constant_read_node6[:fields].compact.size).to eq(2)
        expect(constant_read_node6[:fields].fetch(:name)).to eq(:E)
        expect(constant_read_node6[:fields].fetch(:qualified)).to be(false)
        expect(populated_blocks(constant_read_node6)).to be_empty
        expect(e_class[:blocks][:body][:reachable]).to be_nil
        expect(children(e_class, :body).size).to eq(1)

        expect(scope_node3[:kind]).to eq(:scope)
        expect(scope_node3[:line]).to eql(16)
        expect(scope_node3[:fields].compact).to be_empty
        expect(populated_blocks(scope_node3).keys).to contain_exactly(:variables)
        expect(scope_node3[:blocks][:variables][:reachable]).to be_nil
        expect(children(scope_node3, :variables).size).to eq(1)

        expect(variable_definition_node10[:kind]).to eq(:variable_definition)
        expect(variable_definition_node10[:line]).to be_nil
        expect(variable_definition_node10[:fields].compact.size).to eq(2)
        expect(variable_definition_node10[:fields].fetch(:name)).to eq(:self)
        expect(variable_definition_node10[:fields].fetch(:type)).to eq(:"#<Class:E>")
        expect(populated_blocks(variable_definition_node10)).to be_empty

        expect(strict_class[:kind]).to eq(:class)
        expect(strict_class[:line]).to eql(18)
        expect(strict_class[:fields].compact.size).to eq(1)
        expect(strict_class[:fields].fetch(:ancestors)).to eq(%i[Strict StandardError Exception Object BasicObject])
        expect(populated_blocks(strict_class).keys).to contain_exactly(:constant_path, :body)
        expect(strict_class[:blocks][:constant_path][:reachable]).to be_nil
        expect(children(strict_class, :constant_path).size).to eq(1)

        expect(constant_read_node7[:kind]).to eq(:constant_read)
        expect(constant_read_node7[:line]).to eql(18)
        expect(constant_read_node7[:fields].compact.size).to eq(2)
        expect(constant_read_node7[:fields].fetch(:name)).to eq(:Strict)
        expect(constant_read_node7[:fields].fetch(:qualified)).to be(false)
        expect(populated_blocks(constant_read_node7)).to be_empty
        expect(children(strict_class, :body).size).to eq(1)

        expect(strict_class_scope[:kind]).to eq(:scope)
        expect(strict_class_scope[:line]).to eql(18)
        expect(strict_class_scope[:fields].compact).to be_empty
        expect(populated_blocks(strict_class_scope).keys).to contain_exactly(:variables, :body)
        expect(strict_class_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(strict_class_scope, :variables).size).to eq(1)

        expect(variable_definition_node11[:kind]).to eq(:variable_definition)
        expect(variable_definition_node11[:line]).to be_nil
        expect(variable_definition_node11[:fields].compact.size).to eq(2)
        expect(variable_definition_node11[:fields].fetch(:name)).to eq(:self)
        expect(variable_definition_node11[:fields].fetch(:type)).to eq(:"#<Class:Strict>")
        expect(populated_blocks(variable_definition_node11)).to be_empty
        expect(children(strict_class_scope, :body).size).to eq(1)

        expect(initialize_method4[:kind]).to eq(:method_definition)
        expect(initialize_method4[:line]).to eql(19)
        expect(initialize_method4[:fields].compact.size).to eq(4)
        expect(initialize_method4[:fields].fetch(:name)).to eq(:initialize)
        expect(initialize_method4[:fields].fetch(:kind)).to eq(:def)
        expect(initialize_method4[:fields].fetch(:forwarding)).to be(false)
        expect(initialize_method4[:fields].fetch(:return_variable)).to eql(return_value5.fetch(:id))
        expect(populated_blocks(initialize_method4).keys).to contain_exactly(:body)
        expect(initialize_method4[:blocks][:body][:reachable]).to be_nil
        expect(children(initialize_method4, :body).size).to eq(1)

        expect(initialize_method4_scope[:kind]).to eq(:scope)
        expect(initialize_method4_scope[:line]).to eql(19)
        expect(initialize_method4_scope[:fields].compact).to be_empty
        expect(populated_blocks(initialize_method4_scope).keys).to contain_exactly(:variables, :body)
        expect(initialize_method4_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(initialize_method4_scope, :variables).size).to eq(2)

        expect(variable_definition_node12[:kind]).to eq(:variable_definition)
        expect(variable_definition_node12[:line]).to be_nil
        expect(variable_definition_node12[:fields].compact.size).to eq(1)
        expect(variable_definition_node12[:fields].fetch(:name)).to eq(:self)
        expect(populated_blocks(variable_definition_node12)).to be_empty

        expect(return_value5[:kind]).to eq(:variable_definition)
        expect(return_value5[:line]).to be_nil
        expect(return_value5[:fields].compact).to be_empty
        expect(populated_blocks(return_value5)).to be_empty
        expect(initialize_method4_scope[:blocks][:body][:reachable]).to be_nil
        expect(children(initialize_method4_scope, :body).size).to eq(1)

        expect(nil_node5[:kind]).to eq(:nil)
        expect(nil_node5[:line]).to eql(19)
        expect(nil_node5[:fields].compact).to be_empty
        expect(populated_blocks(nil_node5)).to be_empty

        expect(runtime_error_class[:kind]).to eq(:class)
        expect(runtime_error_class[:line]).to eql(21)
        expect(runtime_error_class[:fields].compact.size).to eq(2)
        expect(runtime_error_class[:fields].fetch(:type)).to eq(:nil)
        expect(runtime_error_class[:fields].fetch(:ancestors)).to eq(%i[RuntimeError StandardError Exception Object
                                                                        BasicObject])
        expect(populated_blocks(runtime_error_class).keys).to contain_exactly(:constant_path, :body)
        expect(runtime_error_class[:blocks][:constant_path][:reachable]).to be_nil
        expect(children(runtime_error_class, :constant_path).size).to eq(1)

        expect(constant_read_node8[:kind]).to eq(:constant_read)
        expect(constant_read_node8[:line]).to eql(21)
        expect(constant_read_node8[:fields].compact.size).to eq(2)
        expect(constant_read_node8[:fields].fetch(:name)).to eq(:RuntimeError)
        expect(constant_read_node8[:fields].fetch(:qualified)).to be(false)
        expect(populated_blocks(constant_read_node8)).to be_empty
        expect(runtime_error_class[:blocks][:body][:reachable]).to be_nil
        expect(children(runtime_error_class, :body).size).to eq(1)

        expect(scope_node4[:kind]).to eq(:scope)
        expect(scope_node4[:line]).to eql(21)
        expect(scope_node4[:fields].compact).to be_empty
        expect(populated_blocks(scope_node4).keys).to contain_exactly(:variables)
        expect(scope_node4[:blocks][:variables][:reachable]).to be_nil
        expect(children(scope_node4, :variables).size).to eq(1)

        expect(variable_definition_node13[:kind]).to eq(:variable_definition)
        expect(variable_definition_node13[:line]).to be_nil
        expect(variable_definition_node13[:fields].compact.size).to eq(2)
        expect(variable_definition_node13[:fields].fetch(:name)).to eq(:self)
        expect(variable_definition_node13[:fields].fetch(:type)).to eq(:"#<Class:RuntimeError>")
        expect(populated_blocks(variable_definition_node13)).to be_empty

        expect(type_error_class[:kind]).to eq(:class)
        expect(type_error_class[:line]).to eql(23)
        expect(type_error_class[:fields].compact.size).to eq(2)
        expect(type_error_class[:fields].fetch(:type)).to eq(:nil)
        expect(type_error_class[:fields].fetch(:ancestors)).to eq(%i[TypeError StandardError Exception Object
                                                                     BasicObject])
        expect(populated_blocks(type_error_class).keys).to contain_exactly(:constant_path, :body)
        expect(type_error_class[:blocks][:constant_path][:reachable]).to be_nil
        expect(children(type_error_class, :constant_path).size).to eq(1)

        expect(constant_read_node9[:kind]).to eq(:constant_read)
        expect(constant_read_node9[:line]).to eql(23)
        expect(constant_read_node9[:fields].compact.size).to eq(2)
        expect(constant_read_node9[:fields].fetch(:name)).to eq(:TypeError)
        expect(constant_read_node9[:fields].fetch(:qualified)).to be(false)
        expect(populated_blocks(constant_read_node9)).to be_empty
        expect(type_error_class[:blocks][:body][:reachable]).to be_nil
        expect(children(type_error_class, :body).size).to eq(1)

        expect(scope_node5[:kind]).to eq(:scope)
        expect(scope_node5[:line]).to eql(23)
        expect(scope_node5[:fields].compact).to be_empty
        expect(populated_blocks(scope_node5).keys).to contain_exactly(:variables)
        expect(scope_node5[:blocks][:variables][:reachable]).to be_nil
        expect(children(scope_node5, :variables).size).to eq(1)

        expect(variable_definition_node14[:kind]).to eq(:variable_definition)
        expect(variable_definition_node14[:line]).to be_nil
        expect(variable_definition_node14[:fields].compact.size).to eq(2)
        expect(variable_definition_node14[:fields].fetch(:name)).to eq(:self)
        expect(variable_definition_node14[:fields].fetch(:type)).to eq(:"#<Class:TypeError>")
        expect(populated_blocks(variable_definition_node14)).to be_empty

        expect(write_c[:kind]).to eq(:write)
        expect(write_c[:line]).to eql(25)
        expect(write_c[:fields].compact).to be_empty
        expect(populated_blocks(write_c).keys).to contain_exactly(:target, :value)
        expect(write_c[:blocks][:target][:reachable]).to be_nil
        expect(children(write_c, :target).size).to eq(1)

        expect(local_variable_target_node[:kind]).to eq(:local_variable_target)
        expect(local_variable_target_node[:line]).to eql(25)
        expect(local_variable_target_node[:fields].compact.size).to eq(1)
        expect(local_variable_target_node[:fields].fetch(:variable)).to eql(c_definition.fetch(:id))
        expect(populated_blocks(local_variable_target_node)).to be_empty
        expect(write_c[:blocks][:value][:reachable]).to be_nil
        expect(children(write_c, :value).size).to eq(1)

        expect(true_kind_node[:kind]).to eq(true_kind)
        expect(true_kind_node[:line]).to eql(25)
        expect(true_kind_node[:fields].compact).to be_empty
        expect(populated_blocks(true_kind_node)).to be_empty

        expect(write_x[:kind]).to eq(:write)
        expect(write_x[:line]).to eql(26)
        expect(write_x[:fields].compact).to be_empty
        expect(populated_blocks(write_x).keys).to contain_exactly(:target, :value)
        expect(write_x[:blocks][:target][:reachable]).to be_nil
        expect(children(write_x, :target).size).to eq(1)

        expect(local_variable_target_node2[:kind]).to eq(:local_variable_target)
        expect(local_variable_target_node2[:line]).to eql(26)
        expect(local_variable_target_node2[:fields].compact.size).to eq(1)
        expect(local_variable_target_node2[:fields].fetch(:variable)).to eql(x_definition.fetch(:id))
        expect(populated_blocks(local_variable_target_node2)).to be_empty
        expect(children(write_x, :value).size).to eq(1)

        expect(conditional[:kind]).to eq(:if)
        expect(conditional[:line]).to eql(26)
        expect(conditional[:fields].compact.size).to eq(1)
        expect(conditional[:fields].fetch(:type)).to eq(:E?)
        expect(populated_blocks(conditional).keys).to contain_exactly(:predicate, :subsequent, :statements)
        expect(conditional[:blocks][:predicate][:reachable]).to be_nil
        expect(children(conditional, :predicate).size).to eq(1)

        expect(local_variable_read_node[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node[:line]).to eql(26)
        expect(local_variable_read_node[:fields].compact.size).to eq(2)
        expect(local_variable_read_node[:fields].fetch(:variable)).to eql(c_definition.fetch(:id))
        expect(local_variable_read_node[:fields].fetch(:type)).to eq(:Bool)
        expect(populated_blocks(local_variable_read_node)).to be_empty
        expect(conditional[:blocks][:subsequent][:reachable]).to be(true)
        expect(children(conditional, :subsequent).size).to eq(1)

        expect(nil_node6[:kind]).to eq(:nil)
        expect(nil_node6[:line]).to eql(26)
        expect(nil_node6[:fields].compact).to be_empty
        expect(populated_blocks(nil_node6)).to be_empty
        expect(conditional[:blocks][:statements][:reachable]).to be(true)
        expect(children(conditional, :statements).size).to eq(1)

        expect(call_node[:kind]).to eq(:call)
        expect(call_node[:line]).to eql(26)
        expect(call_node[:fields].compact.size).to eq(6)
        expect(call_node[:fields].fetch(:name)).to eq(:new)
        expect(call_node[:fields].fetch(:safe_navigation)).to be(false)
        expect(call_node[:fields].fetch(:forwarding)).to be(false)
        expect(call_node[:fields].fetch(:attribute_write)).to be(false)
        expect(call_node[:fields].fetch(:callee)).to eql(new_method.fetch(:id))
        expect(call_node[:fields].fetch(:type)).to eq(:E)
        expect(populated_blocks(call_node).keys).to contain_exactly(:receiver)
        expect(call_node[:blocks][:receiver][:reachable]).to be_nil
        expect(children(call_node, :receiver).size).to eq(1)

        expect(constant_read_node10[:kind]).to eq(:constant_read)
        expect(constant_read_node10[:line]).to eql(26)
        expect(constant_read_node10[:fields].compact.size).to eq(4)
        expect(constant_read_node10[:fields].fetch(:name)).to eq(:E)
        expect(constant_read_node10[:fields].fetch(:qualified)).to be(false)
        expect(constant_read_node10[:fields].fetch(:type)).to eq(:"#<Class:E>")
        expect(constant_read_node10[:fields].fetch(:owners)).to match([:Object])
        expect(populated_blocks(constant_read_node10)).to be_empty

        expect(write_k[:kind]).to eq(:write)
        expect(write_k[:line]).to eql(27)
        expect(write_k[:fields].compact).to be_empty
        expect(populated_blocks(write_k).keys).to contain_exactly(:target, :value)
        expect(write_k[:blocks][:target][:reachable]).to be_nil
        expect(children(write_k, :target).size).to eq(1)

        expect(local_variable_target_node3[:kind]).to eq(:local_variable_target)
        expect(local_variable_target_node3[:line]).to eql(27)
        expect(local_variable_target_node3[:fields].compact.size).to eq(1)
        expect(local_variable_target_node3[:fields].fetch(:variable)).to eql(k_definition.fetch(:id))
        expect(populated_blocks(local_variable_target_node3)).to be_empty
        expect(write_k[:blocks][:value][:reachable]).to be_nil
        expect(children(write_k, :value).size).to eq(1)

        expect(if_node[:kind]).to eq(:if)
        expect(if_node[:line]).to eql(27)
        expect(if_node[:fields].compact.size).to eq(1)
        expect(if_node[:fields].fetch(:type)).to eq(:"#<Class:E>?")
        expect(populated_blocks(if_node).keys).to contain_exactly(:predicate, :statements, :subsequent)
        expect(if_node[:blocks][:predicate][:reachable]).to be_nil
        expect(children(if_node, :predicate).size).to eq(1)

        expect(local_variable_read_node2[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node2[:line]).to eql(27)
        expect(local_variable_read_node2[:fields].compact.size).to eq(2)
        expect(local_variable_read_node2[:fields].fetch(:variable)).to eql(c_definition.fetch(:id))
        expect(local_variable_read_node2[:fields].fetch(:type)).to eq(:Bool)
        expect(populated_blocks(local_variable_read_node2)).to be_empty
        expect(if_node[:blocks][:statements][:reachable]).to be(true)
        expect(children(if_node, :statements).size).to eq(1)

        expect(constant_read_node11[:kind]).to eq(:constant_read)
        expect(constant_read_node11[:line]).to eql(27)
        expect(constant_read_node11[:fields].compact.size).to eq(4)
        expect(constant_read_node11[:fields].fetch(:name)).to eq(:E)
        expect(constant_read_node11[:fields].fetch(:qualified)).to be(false)
        expect(constant_read_node11[:fields].fetch(:type)).to eq(:"#<Class:E>")
        expect(constant_read_node11[:fields].fetch(:owners)).to match([:Object])
        expect(populated_blocks(constant_read_node11)).to be_empty
        expect(if_node[:blocks][:subsequent][:reachable]).to be(true)
        expect(children(if_node, :subsequent).size).to eq(1)

        expect(nil_node7[:kind]).to eq(:nil)
        expect(nil_node7[:line]).to eql(27)
        expect(nil_node7[:fields].compact).to be_empty
        expect(populated_blocks(nil_node7)).to be_empty

        expect(write_s[:kind]).to eq(:write)
        expect(write_s[:line]).to eql(28)
        expect(write_s[:fields].compact).to be_empty
        expect(populated_blocks(write_s).keys).to contain_exactly(:target, :value)
        expect(write_s[:blocks][:target][:reachable]).to be_nil
        expect(children(write_s, :target).size).to eq(1)

        expect(local_variable_target_node4[:kind]).to eq(:local_variable_target)
        expect(local_variable_target_node4[:line]).to eql(28)
        expect(local_variable_target_node4[:fields].compact.size).to eq(1)
        expect(local_variable_target_node4[:fields].fetch(:variable)).to eql(s_definition.fetch(:id))
        expect(populated_blocks(local_variable_target_node4)).to be_empty
        expect(write_s[:blocks][:value][:reachable]).to be_nil
        expect(children(write_s, :value).size).to eq(1)

        expect(if_node2[:kind]).to eq(:if)
        expect(if_node2[:line]).to eql(28)
        expect(if_node2[:fields].compact.size).to eq(1)
        expect(if_node2[:fields].fetch(:type)).to eq(:String?)
        expect(populated_blocks(if_node2).keys).to contain_exactly(:predicate, :statements, :subsequent)
        expect(if_node2[:blocks][:predicate][:reachable]).to be_nil
        expect(children(if_node2, :predicate).size).to eq(1)

        expect(local_variable_read_node3[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node3[:line]).to eql(28)
        expect(local_variable_read_node3[:fields].compact.size).to eq(2)
        expect(local_variable_read_node3[:fields].fetch(:variable)).to eql(c_definition.fetch(:id))
        expect(local_variable_read_node3[:fields].fetch(:type)).to eq(:Bool)
        expect(populated_blocks(local_variable_read_node3)).to be_empty
        expect(if_node2[:blocks][:statements][:reachable]).to be(true)
        expect(children(if_node2, :statements).size).to eq(1)

        expect(string_node[:kind]).to eq(:string)
        expect(string_node[:line]).to eql(28)
        expect(string_node[:fields].compact.size).to eq(1)
        expect(string_node[:fields].fetch(:value)).to eq("m")
        expect(populated_blocks(string_node)).to be_empty
        expect(if_node2[:blocks][:subsequent][:reachable]).to be(true)
        expect(children(if_node2, :subsequent).size).to eq(1)

        expect(nil_node8[:kind]).to eq(:nil)
        expect(nil_node8[:line]).to eql(28)
        expect(nil_node8[:fields].compact).to be_empty
        expect(populated_blocks(nil_node8)).to be_empty

        expect(begin_node[:kind]).to eq(:begin)
        expect(begin_node[:line]).to eql(29)
        expect(begin_node[:fields].compact.size).to eq(1)
        expect(begin_node[:fields].fetch(:type)).to eq(:nil)
        expect(populated_blocks(begin_node).keys).to contain_exactly(:statements, :rescue_clauses)
        expect(begin_node[:blocks][:statements][:reachable]).to be_nil
        expect(children(begin_node, :statements).size).to eq(1)

        expect(raise_exception_node[:kind]).to eq(:raise_exception)
        expect(raise_exception_node[:line]).to eql(30)
        expect(raise_exception_node[:fields].compact.size).to eq(2)
        expect(raise_exception_node[:fields].fetch(:nil_failure_class)).to eq(:TypeError)
        expect(raise_exception_node[:fields].fetch(:forwarding)).to be(false)
        expect(populated_blocks(raise_exception_node).keys).to contain_exactly(:arguments, :failures)
        expect(raise_exception_node[:blocks][:arguments][:reachable]).to be_nil
        expect(children(raise_exception_node, :arguments).size).to eq(1)

        expect(argument_node[:kind]).to eq(:argument)
        expect(argument_node[:line]).to eql(30)
        expect(argument_node[:fields].compact).to be_empty
        expect(populated_blocks(argument_node).keys).to contain_exactly(:value)
        expect(argument_node[:blocks][:value][:reachable]).to be_nil
        expect(children(argument_node, :value).size).to eq(1)

        expect(local_variable_read_node4[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node4[:line]).to eql(30)
        expect(local_variable_read_node4[:fields].compact.size).to eq(2)
        expect(local_variable_read_node4[:fields].fetch(:variable)).to eql(x_definition.fetch(:id))
        expect(local_variable_read_node4[:fields].fetch(:type)).to eq(:E?)
        expect(populated_blocks(local_variable_read_node4)).to be_empty
        expect(children(begin_node, :rescue_clauses).size).to eq(2)

        expect(rescue_node[:kind]).to eq(:rescue)
        expect(rescue_node[:line]).to eql(31)
        expect(rescue_node[:fields].compact.size).to eq(2)
        expect(rescue_node[:fields].fetch(:variable)).to eql(e_definition.fetch(:id))
        expect(rescue_node[:fields].fetch(:exception_class)).to eq(:E)
        expect(populated_blocks(rescue_node).keys).to contain_exactly(:exceptions, :variables, :statements)
        expect(rescue_node[:blocks][:exceptions][:reachable]).to be(true)
        expect(rescue_node[:blocks][:variables][:reachable]).to be_nil
        expect(children(rescue_node, :variables).size).to eq(1)

        expect(e_definition[:kind]).to eq(:variable_definition)
        expect(e_definition[:line]).to be_nil
        expect(e_definition[:fields].compact.size).to eq(2)
        expect(e_definition[:fields].fetch(:name)).to eq(:e)
        expect(e_definition[:fields].fetch(:type)).to eq(:E)
        expect(populated_blocks(e_definition)).to be_empty
        expect(rescue_node[:blocks][:statements][:reachable]).to be(true)
        expect(children(rescue_node, :statements).size).to eq(2)

        expect(local_variable_read_node5[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node5[:line]).to eql(32)
        expect(local_variable_read_node5[:fields].compact.size).to eq(2)
        expect(local_variable_read_node5[:fields].fetch(:variable)).to eql(e_definition.fetch(:id))
        expect(local_variable_read_node5[:fields].fetch(:type)).to eq(:E)
        expect(populated_blocks(local_variable_read_node5)).to be_empty

        expect(nil_node9[:kind]).to eq(:nil)
        expect(nil_node9[:line]).to eql(32)
        expect(nil_node9[:fields].compact).to be_empty
        expect(populated_blocks(nil_node9)).to be_empty

        expect(rescue_node2[:kind]).to eq(:rescue)
        expect(rescue_node2[:line]).to eql(31)
        expect(rescue_node2[:fields].compact.size).to eq(2)
        expect(rescue_node2[:fields].fetch(:variable)).to eql(e_definition2.fetch(:id))
        expect(rescue_node2[:fields].fetch(:exception_class)).to eq(:TypeError)
        expect(populated_blocks(rescue_node2).keys).to contain_exactly(:exceptions, :variables, :statements)
        expect(rescue_node2[:blocks][:exceptions][:reachable]).to be(true)
        expect(rescue_node2[:blocks][:variables][:reachable]).to be_nil
        expect(children(rescue_node2, :variables).size).to eq(1)

        expect(e_definition2[:kind]).to eq(:variable_definition)
        expect(e_definition2[:line]).to be_nil
        expect(e_definition2[:fields].compact.size).to eq(2)
        expect(e_definition2[:fields].fetch(:name)).to eq(:e)
        expect(e_definition2[:fields].fetch(:type)).to eq(:TypeError)
        expect(populated_blocks(e_definition2)).to be_empty
        expect(rescue_node2[:blocks][:statements][:reachable]).to be(true)
        expect(children(rescue_node2, :statements).size).to eq(2)

        expect(local_variable_read_node6[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node6[:line]).to eql(32)
        expect(local_variable_read_node6[:fields].compact.size).to eq(2)
        expect(local_variable_read_node6[:fields].fetch(:variable)).to eql(e_definition2.fetch(:id))
        expect(local_variable_read_node6[:fields].fetch(:type)).to eq(:TypeError)
        expect(populated_blocks(local_variable_read_node6)).to be_empty

        expect(nil_node10[:kind]).to eq(:nil)
        expect(nil_node10[:line]).to eql(32)
        expect(nil_node10[:fields].compact).to be_empty
        expect(populated_blocks(nil_node10)).to be_empty

        expect(begin_node2[:kind]).to eq(:begin)
        expect(begin_node2[:line]).to eql(34)
        expect(begin_node2[:fields].compact.size).to eq(1)
        expect(begin_node2[:fields].fetch(:type)).to eq(:nil)
        expect(populated_blocks(begin_node2).keys).to contain_exactly(:statements, :rescue_clauses)
        expect(begin_node2[:blocks][:statements][:reachable]).to be_nil
        expect(children(begin_node2, :statements).size).to eq(1)

        expect(raise_exception_node2[:kind]).to eq(:raise_exception)
        expect(raise_exception_node2[:line]).to eql(35)
        expect(raise_exception_node2[:fields].compact.size).to eq(4)
        expect(raise_exception_node2[:fields].fetch(:nil_failure_class)).to eq(:TypeError)
        expect(raise_exception_node2[:fields].fetch(:forwarding)).to be(false)
        expect(raise_exception_node2[:fields].fetch(:exception_class)).to eq(:E)
        expect(raise_exception_node2[:fields].fetch(:callee)).to eql(initialize_method2.fetch(:id))
        expect(populated_blocks(raise_exception_node2).keys).to contain_exactly(:arguments, :failures)
        expect(raise_exception_node2[:blocks][:arguments][:reachable]).to be_nil
        expect(children(raise_exception_node2, :arguments).size).to eq(1)

        expect(argument_node2[:kind]).to eq(:argument)
        expect(argument_node2[:line]).to eql(35)
        expect(argument_node2[:fields].compact).to be_empty
        expect(populated_blocks(argument_node2).keys).to contain_exactly(:value)
        expect(argument_node2[:blocks][:value][:reachable]).to be_nil
        expect(children(argument_node2, :value).size).to eq(1)

        expect(local_variable_read_node7[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node7[:line]).to eql(35)
        expect(local_variable_read_node7[:fields].compact.size).to eq(2)
        expect(local_variable_read_node7[:fields].fetch(:variable)).to eql(k_definition.fetch(:id))
        expect(local_variable_read_node7[:fields].fetch(:type)).to eq(:"#<Class:E>?")
        expect(populated_blocks(local_variable_read_node7)).to be_empty
        expect(children(begin_node2, :rescue_clauses).size).to eq(2)

        expect(rescue_node3[:kind]).to eq(:rescue)
        expect(rescue_node3[:line]).to eql(36)
        expect(rescue_node3[:fields].compact.size).to eq(2)
        expect(rescue_node3[:fields].fetch(:variable)).to eql(e_definition3.fetch(:id))
        expect(rescue_node3[:fields].fetch(:exception_class)).to eq(:E)
        expect(populated_blocks(rescue_node3).keys).to contain_exactly(:exceptions, :variables, :statements)
        expect(rescue_node3[:blocks][:exceptions][:reachable]).to be(true)
        expect(rescue_node3[:blocks][:variables][:reachable]).to be_nil
        expect(children(rescue_node3, :variables).size).to eq(1)

        expect(e_definition3[:kind]).to eq(:variable_definition)
        expect(e_definition3[:line]).to be_nil
        expect(e_definition3[:fields].compact.size).to eq(2)
        expect(e_definition3[:fields].fetch(:name)).to eq(:e)
        expect(e_definition3[:fields].fetch(:type)).to eq(:E)
        expect(populated_blocks(e_definition3)).to be_empty
        expect(rescue_node3[:blocks][:statements][:reachable]).to be(true)
        expect(children(rescue_node3, :statements).size).to eq(2)

        expect(local_variable_read_node8[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node8[:line]).to eql(37)
        expect(local_variable_read_node8[:fields].compact.size).to eq(2)
        expect(local_variable_read_node8[:fields].fetch(:variable)).to eql(e_definition3.fetch(:id))
        expect(local_variable_read_node8[:fields].fetch(:type)).to eq(:E)
        expect(populated_blocks(local_variable_read_node8)).to be_empty

        expect(nil_node11[:kind]).to eq(:nil)
        expect(nil_node11[:line]).to eql(37)
        expect(nil_node11[:fields].compact).to be_empty
        expect(populated_blocks(nil_node11)).to be_empty

        expect(rescue_node4[:kind]).to eq(:rescue)
        expect(rescue_node4[:line]).to eql(36)
        expect(rescue_node4[:fields].compact.size).to eq(2)
        expect(rescue_node4[:fields].fetch(:variable)).to eql(e_definition4.fetch(:id))
        expect(rescue_node4[:fields].fetch(:exception_class)).to eq(:TypeError)
        expect(populated_blocks(rescue_node4).keys).to contain_exactly(:exceptions, :variables, :statements)
        expect(rescue_node4[:blocks][:exceptions][:reachable]).to be(true)
        expect(rescue_node4[:blocks][:variables][:reachable]).to be_nil
        expect(children(rescue_node4, :variables).size).to eq(1)

        expect(e_definition4[:kind]).to eq(:variable_definition)
        expect(e_definition4[:line]).to be_nil
        expect(e_definition4[:fields].compact.size).to eq(2)
        expect(e_definition4[:fields].fetch(:name)).to eq(:e)
        expect(e_definition4[:fields].fetch(:type)).to eq(:TypeError)
        expect(populated_blocks(e_definition4)).to be_empty
        expect(rescue_node4[:blocks][:statements][:reachable]).to be(true)
        expect(children(rescue_node4, :statements).size).to eq(2)

        expect(local_variable_read_node9[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node9[:line]).to eql(37)
        expect(local_variable_read_node9[:fields].compact.size).to eq(2)
        expect(local_variable_read_node9[:fields].fetch(:variable)).to eql(e_definition4.fetch(:id))
        expect(local_variable_read_node9[:fields].fetch(:type)).to eq(:TypeError)
        expect(populated_blocks(local_variable_read_node9)).to be_empty

        expect(nil_node12[:kind]).to eq(:nil)
        expect(nil_node12[:line]).to eql(37)
        expect(nil_node12[:fields].compact).to be_empty
        expect(populated_blocks(nil_node12)).to be_empty

        expect(begin_node3[:kind]).to eq(:begin)
        expect(begin_node3[:line]).to eql(39)
        expect(begin_node3[:fields].compact.size).to eq(1)
        expect(begin_node3[:fields].fetch(:type)).to eq(:nil)
        expect(populated_blocks(begin_node3).keys).to contain_exactly(:statements, :rescue_clauses)
        expect(begin_node3[:blocks][:statements][:reachable]).to be_nil
        expect(children(begin_node3, :statements).size).to eq(1)

        expect(raise_exception_node3[:kind]).to eq(:raise_exception)
        expect(raise_exception_node3[:line]).to eql(40)
        expect(raise_exception_node3[:fields].compact.size).to eq(4)
        expect(raise_exception_node3[:fields].fetch(:nil_failure_class)).to eq(:TypeError)
        expect(raise_exception_node3[:fields].fetch(:forwarding)).to be(false)
        expect(raise_exception_node3[:fields].fetch(:exception_class)).to eq(:RuntimeError)
        expect(raise_exception_node3[:fields].fetch(:callee)).to eql(initialize_method3.fetch(:id))
        expect(populated_blocks(raise_exception_node3).keys).to contain_exactly(:arguments, :failures)
        expect(raise_exception_node3[:blocks][:arguments][:reachable]).to be_nil
        expect(children(raise_exception_node3, :arguments).size).to eq(1)

        expect(argument_node3[:kind]).to eq(:argument)
        expect(argument_node3[:line]).to eql(40)
        expect(argument_node3[:fields].compact.size).to eq(1)
        expect(argument_node3[:fields].fetch(:parameter)).to eql(message_definition2.fetch(:id))
        expect(populated_blocks(argument_node3).keys).to contain_exactly(:value)
        expect(argument_node3[:blocks][:value][:reachable]).to be_nil
        expect(children(argument_node3, :value).size).to eq(1)

        expect(local_variable_read_node10[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node10[:line]).to eql(40)
        expect(local_variable_read_node10[:fields].compact.size).to eq(2)
        expect(local_variable_read_node10[:fields].fetch(:variable)).to eql(s_definition.fetch(:id))
        expect(local_variable_read_node10[:fields].fetch(:type)).to eq(:String?)
        expect(populated_blocks(local_variable_read_node10)).to be_empty
        expect(children(begin_node3, :rescue_clauses).size).to eq(2)

        expect(rescue_node5[:kind]).to eq(:rescue)
        expect(rescue_node5[:line]).to eql(41)
        expect(rescue_node5[:fields].compact.size).to eq(2)
        expect(rescue_node5[:fields].fetch(:variable)).to eql(e_definition5.fetch(:id))
        expect(rescue_node5[:fields].fetch(:exception_class)).to eq(:RuntimeError)
        expect(populated_blocks(rescue_node5).keys).to contain_exactly(:exceptions, :variables, :statements)
        expect(rescue_node5[:blocks][:exceptions][:reachable]).to be(true)
        expect(rescue_node5[:blocks][:variables][:reachable]).to be_nil
        expect(children(rescue_node5, :variables).size).to eq(1)

        expect(e_definition5[:kind]).to eq(:variable_definition)
        expect(e_definition5[:line]).to be_nil
        expect(e_definition5[:fields].compact.size).to eq(2)
        expect(e_definition5[:fields].fetch(:name)).to eq(:e)
        expect(e_definition5[:fields].fetch(:type)).to eq(:RuntimeError)
        expect(populated_blocks(e_definition5)).to be_empty
        expect(rescue_node5[:blocks][:statements][:reachable]).to be(true)
        expect(children(rescue_node5, :statements).size).to eq(2)

        expect(local_variable_read_node11[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node11[:line]).to eql(42)
        expect(local_variable_read_node11[:fields].compact.size).to eq(2)
        expect(local_variable_read_node11[:fields].fetch(:variable)).to eql(e_definition5.fetch(:id))
        expect(local_variable_read_node11[:fields].fetch(:type)).to eq(:RuntimeError)
        expect(populated_blocks(local_variable_read_node11)).to be_empty

        expect(nil_node13[:kind]).to eq(:nil)
        expect(nil_node13[:line]).to eql(42)
        expect(nil_node13[:fields].compact).to be_empty
        expect(populated_blocks(nil_node13)).to be_empty

        expect(rescue_node6[:kind]).to eq(:rescue)
        expect(rescue_node6[:line]).to eql(41)
        expect(rescue_node6[:fields].compact.size).to eq(2)
        expect(rescue_node6[:fields].fetch(:variable)).to eql(e_definition6.fetch(:id))
        expect(rescue_node6[:fields].fetch(:exception_class)).to eq(:TypeError)
        expect(populated_blocks(rescue_node6).keys).to contain_exactly(:exceptions, :variables, :statements)
        expect(rescue_node6[:blocks][:exceptions][:reachable]).to be(true)
        expect(rescue_node6[:blocks][:variables][:reachable]).to be_nil
        expect(children(rescue_node6, :variables).size).to eq(1)

        expect(e_definition6[:kind]).to eq(:variable_definition)
        expect(e_definition6[:line]).to be_nil
        expect(e_definition6[:fields].compact.size).to eq(2)
        expect(e_definition6[:fields].fetch(:name)).to eq(:e)
        expect(e_definition6[:fields].fetch(:type)).to eq(:TypeError)
        expect(populated_blocks(e_definition6)).to be_empty
        expect(rescue_node6[:blocks][:statements][:reachable]).to be(true)
        expect(children(rescue_node6, :statements).size).to eq(2)

        expect(local_variable_read_node12[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node12[:line]).to eql(42)
        expect(local_variable_read_node12[:fields].compact.size).to eq(2)
        expect(local_variable_read_node12[:fields].fetch(:variable)).to eql(e_definition6.fetch(:id))
        expect(local_variable_read_node12[:fields].fetch(:type)).to eq(:TypeError)
        expect(populated_blocks(local_variable_read_node12)).to be_empty

        expect(nil_node14[:kind]).to eq(:nil)
        expect(nil_node14[:line]).to eql(42)
        expect(nil_node14[:fields].compact).to be_empty
        expect(populated_blocks(nil_node14)).to be_empty

        expect(begin_node4[:kind]).to eq(:begin)
        expect(begin_node4[:line]).to eql(44)
        expect(begin_node4[:fields].compact.size).to eq(1)
        expect(begin_node4[:fields].fetch(:type)).to eq(:never)
        expect(populated_blocks(begin_node4).keys).to contain_exactly(:rescue_clauses, :statements)
        expect(begin_node4[:blocks][:rescue_clauses][:reachable]).to be_nil
        expect(children(begin_node4, :rescue_clauses).size).to eq(1)

        expect(rescue_node7[:kind]).to eq(:rescue)
        expect(rescue_node7[:line]).to eql(46)
        expect(rescue_node7[:fields].compact.size).to eq(1)
        expect(rescue_node7[:fields].fetch(:variable)).to eql(e_definition7.fetch(:id))
        expect(populated_blocks(rescue_node7).keys).to contain_exactly(:exceptions, :variables, :statements)
        expect(rescue_node7[:blocks][:exceptions][:reachable]).to be(false)
        expect(rescue_node7[:blocks][:variables][:reachable]).to be_nil
        expect(children(rescue_node7, :variables).size).to eq(1)

        expect(e_definition7[:kind]).to eq(:variable_definition)
        expect(e_definition7[:line]).to be_nil
        expect(e_definition7[:fields].compact.size).to eq(2)
        expect(e_definition7[:fields].fetch(:name)).to eq(:e)
        expect(e_definition7[:fields].fetch(:type)).to eq(:nil)
        expect(populated_blocks(e_definition7)).to be_empty
        expect(rescue_node7[:blocks][:statements][:reachable]).to be(false)
        expect(children(rescue_node7, :statements).size).to eq(2)

        expect(local_variable_read_node13[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node13[:line]).to eql(47)
        expect(local_variable_read_node13[:fields].compact.size).to eq(2)
        expect(local_variable_read_node13[:fields].fetch(:variable)).to eql(e_definition7.fetch(:id))
        expect(local_variable_read_node13[:fields].fetch(:type)).to eq(:nil)
        expect(populated_blocks(local_variable_read_node13)).to be_empty

        expect(nil_node15[:kind]).to eq(:nil)
        expect(nil_node15[:line]).to eql(47)
        expect(nil_node15[:fields].compact).to be_empty
        expect(populated_blocks(nil_node15)).to be_empty
        expect(children(begin_node4, :statements).size).to eq(1)

        expect(raise_exception_node4[:kind]).to eq(:raise_exception)
        expect(raise_exception_node4[:line]).to eql(45)
        expect(raise_exception_node4[:fields].compact.size).to eq(4)
        expect(raise_exception_node4[:fields].fetch(:failure_class)).to eq(:ArgumentError)
        expect(raise_exception_node4[:fields].fetch(:forwarding)).to be(false)
        expect(raise_exception_node4[:fields].fetch(:exception_class)).to eq(:Strict)
        expect(raise_exception_node4[:fields].fetch(:callee)).to eql(initialize_method4.fetch(:id))
        expect(populated_blocks(raise_exception_node4).keys).to contain_exactly(:arguments)
        expect(raise_exception_node4[:blocks][:arguments][:reachable]).to be_nil
        expect(children(raise_exception_node4, :arguments).size).to eq(2)

        expect(argument_node4[:kind]).to eq(:argument)
        expect(argument_node4[:line]).to eql(45)
        expect(argument_node4[:fields].compact).to be_empty
        expect(populated_blocks(argument_node4).keys).to contain_exactly(:value)
        expect(argument_node4[:blocks][:value][:reachable]).to be_nil
        expect(children(argument_node4, :value).size).to eq(1)

        expect(constant_read_node12[:kind]).to eq(:constant_read)
        expect(constant_read_node12[:line]).to eql(45)
        expect(constant_read_node12[:fields].compact.size).to eq(4)
        expect(constant_read_node12[:fields].fetch(:name)).to eq(:Strict)
        expect(constant_read_node12[:fields].fetch(:qualified)).to be(false)
        expect(constant_read_node12[:fields].fetch(:type)).to eq(:"#<Class:Strict>")
        expect(constant_read_node12[:fields].fetch(:owners)).to match([:Object])
        expect(populated_blocks(constant_read_node12)).to be_empty

        expect(argument_node5[:kind]).to eq(:argument)
        expect(argument_node5[:line]).to eql(45)
        expect(argument_node5[:fields].compact).to be_empty
        expect(populated_blocks(argument_node5).keys).to contain_exactly(:value)
        expect(argument_node5[:blocks][:value][:reachable]).to be_nil
        expect(children(argument_node5, :value).size).to eq(1)

        expect(string_node2[:kind]).to eq(:string)
        expect(string_node2[:line]).to eql(45)
        expect(string_node2[:fields].compact.size).to eq(1)
        expect(string_node2[:fields].fetch(:value)).to eq("m")
        expect(populated_blocks(string_node2)).to be_empty
      end
    end

    context "with a method that forwards its arguments to a raise" do
      let(:source) { <<~RUBY }
        #{prelude}class Exception
          def initialize(message = nil) = nil
        end
        class StandardError < Exception
        end
        class Boom < StandardError
        end
        def raise(...) = Primitive.raise_exception(...)
        begin
          raise Boom
        rescue Boom => e
          e
        end
      RUBY

      let(:raise_method) { nodes_of_kind(tree, :method_definition).find { it[:fields].fetch(:name) == :raise } }
      let(:parameter) { children(raise_method, :positional_parameters).fetch(0) }
      let(:raise_node) { nodes_of_kind(raise_method, :raise_exception).fetch(0) }
      let(:argument) { children(raise_node, :arguments).fetch(0) }
      let(:argument_value) { children(argument, :value).fetch(0) }
      let(:rescue_node) { nodes_of_kind(tree, :rescue).fetch(0) }

      it { expect(raise_node[:fields].fetch(:exception_class)).to eq(:Boom) }
      it { expect(argument_value[:fields].fetch(:variable)).to eql(parameter[:fields].fetch(:variable)) }
      it { expect(rescue_node[:fields].fetch(:exception_class)).to eq(:Boom) }
      it { expect(rescue_node[:blocks][:statements][:reachable]).to be(true) }
    end

    context "with raises of values that are not exceptions and that may be nil" do
      let(:source) { <<~RUBY }
        #{prelude}class Exception
          def initialize = nil
        end
        class Foo < Exception
        end
        c = true
        Primitive.raise_exception(1) if c
        Primitive.raise_exception(c ? Foo : nil) if c
        Primitive.raise_exception(c ? 1 : nil) if c
        Primitive.raise_exception(Foo, "a") if c
        Primitive.raise_exception(Foo) if c
      RUBY

      let(:raises) { nodes_of_kind(tree, :raise_exception) }
      let(:failure_classes) { raises.map { |node| node[:fields].values_at(:failure_class, :nil_failure_class) } }

      it do
        expect(failure_classes)
          .to eq([[:TypeError, nil], [nil, :TypeError], %i[TypeError TypeError], [:ArgumentError, nil], [nil, nil]])
      end
    end

    context "with raises of a class with a message that is nil or may be nil" do
      let(:source) { <<~RUBY }
        #{prelude}class Exception
          def initialize(message) = nil
        end
        class Foo < Exception
        end
        c = true
        Primitive.raise_exception(Foo, nil) if c
        Primitive.raise_exception(Foo, c ? "a" : nil) if c
        Primitive.raise_exception(c ? Foo : nil, c ? "a" : nil) if c
      RUBY

      let(:raises) { nodes_of_kind(tree, :raise_exception) }
      let(:exception_classes) { raises.map { |node| node[:fields].fetch(:exception_class) } }
      let(:failure_classes) { raises.map { |node| node[:fields].values_at(:failure_class, :nil_failure_class) } }
      let(:parameters) { raises.map { |node| children(node, :arguments).fetch(1)[:fields].fetch(:parameter) } }
      let(:variables) { nodes_of_kind(tree, :variable_definition).to_h { |node| [node.fetch(:id), node] } }
      let(:parameter_types) { variables.values_at(*parameters).map { |node| node[:fields].fetch(:type) } }

      it { expect(exception_classes).to eq(%i[Foo Foo Foo]) }
      it { expect(failure_classes).to eq([[nil, nil], [nil, nil], [nil, :TypeError]]) }
      it { expect(parameter_types).to eq(%i[nil String? String?]) }
    end

    context "with raises of a class with messages that the types of its native initialize accept or reject" do
      let(:source) { <<~RUBY }
        #{prelude}class Exception
        end
        class Text < Exception
          Primitive.native_def :initialize, function: :initialize, returns: nil, parameters: { value: String }
        end
        class Code < Exception
          Primitive.native_def :initialize, function: :initialize, returns: nil, parameters: { value: Int }
        end
        c = true
        Primitive.raise_exception(Text, "a") if c
        Primitive.raise_exception(Text, nil) if c
        Primitive.raise_exception(Code, "a") if c
        Primitive.raise_exception(Code, c ? "a" : nil) if c
        Primitive.raise_exception(c ? Code : nil, "a") if c
      RUBY

      let(:raises) { nodes_of_kind(tree, :raise_exception) }
      let(:exception_classes) { raises.map { |node| node[:fields].fetch(:exception_class) } }
      let(:failure_classes) { raises.map { |node| node[:fields].fetch(:failure_class) } }

      it { expect(exception_classes).to eq(%i[Text Text Code Code Code]) }
      it { expect(failure_classes).to eq([nil, :TypeError, :TypeError, :TypeError, :TypeError]) }
    end

    context "with raises of classes that undefine initialize, inherit that and define it again" do
      let(:source) { <<~RUBY }
        #{prelude}class Exception
          def initialize(message = nil) = nil
        end
        class RuntimeError < Exception
          undef_method :initialize
        end
        class Foo < Exception
          undef_method :initialize
        end
        class Bar < Foo
        end
        class Baz < Foo
          def initialize = nil
        end
        c = true
        Primitive.raise_exception("a") if c
        Primitive.raise_exception(Foo) if c
        Primitive.raise_exception(Foo, "a") if c
        Primitive.raise_exception(Foo, nil) if c
        Primitive.raise_exception(Foo, c ? "a" : nil) if c
        Primitive.raise_exception(c ? Foo : nil) if c
        Primitive.raise_exception(Bar) if c
        Primitive.raise_exception(Baz) if c
      RUBY

      let(:raises) { nodes_of_kind(tree, :raise_exception) }
      let(:exception_classes) { raises.map { |node| node[:fields].fetch(:exception_class) } }
      let(:failure_classes) { raises.map { |node| node[:fields].fetch(:failure_class) } }

      it { expect(exception_classes).to eq(%i[RuntimeError Foo Foo Foo Foo Foo Bar Baz]) }
      it do
        expect(failure_classes)
          .to eq([:NoMethodError, :NoMethodError, :NoMethodError, :NoMethodError, :NoMethodError, :NoMethodError,
                  :NoMethodError, nil])
      end
    end

    context "with creations of classes with a message that may be nil and native rows of initialize" do
      let(:source) { <<~RUBY }
        #{prelude}class Class
          def new(...) = Primitive.new_instance(...)
        end
        class Exception
        end
        class TypeError < Exception
          def initialize = nil
        end
        class Text < Exception
          Primitive.native_def :initialize, function: :initialize, returns: nil, parameters: { value: String }
        end
        class Name < Exception
          Primitive.native_def :initialize, function: :initialize, returns: nil, parameters: { value: String }
        end
        class Note < Exception
          Primitive.native_def :initialize, function: :initialize, returns: nil, parameters: { value: String }
          Primitive.native_def :initialize, function: :initialize_nil, returns: nil, parameters: { value: nil }
        end
        c = true
        Text.new(c ? "a" : nil)
        Name.new("a")
        Note.new(c ? "a" : nil)
        Primitive.raise_exception(Text, c ? "a" : nil) if c
        Primitive.raise_exception(Name, "a") if c
        Primitive.raise_exception(Note, c ? "a" : nil) if c
      RUBY

      let(:methods) { nodes_of_kind(tree, :method_definition).to_h { |node| [node.fetch(:id), node[:fields]] } }
      let(:functions) { methods.transform_values { |fields| fields[:function] } }
      let(:failure_names) { children(tree, :failures).to_h { |node| [node.fetch(:id), node[:fields].fetch(:name)] } }
      let(:creations) { %i[new_instance raise_exception].map { |kind| nodes_of_kind(program, kind) } }
      let(:paths) { creations.map { |nodes| nodes.map { |node| children(node, :nil_argument_paths) } } }
      let(:rows) { paths.flatten.map { |path| path[:fields] } }
      let(:nil_rows) { rows.map { |fields| [fields.fetch(:nil_arguments), functions[fields[:callee]]] } }
      let(:failures) { creations.map { |nodes| nodes.map { |node| children(node, :failures) } } }
      let(:failure_ids) { failures.flatten.map { |node| node[:fields].fetch(:callee) } }

      it { expect(paths.map { |nodes| nodes.map(&:size) }).to eq([[1, 0, 1], [1, 0, 1]]) }
      it { expect(nil_rows).to eq([[[0], nil], [[0], :initialize_nil], [[0], nil], [[0], :initialize_nil]]) }
      it { expect(failures.map { |nodes| nodes.map(&:size) }).to eq([[1, 0, 0], [1, 0, 0]]) }
      it { expect(failure_names.values_at(*failure_ids)).to eq(%i[TypeError TypeError]) }
    end

    context "with rescue clauses for creations of classes with a message that may or may not be nil" do
      let(:source) { <<~RUBY }
        #{prelude}class Class
          def new(...) = Primitive.new_instance(...)
        end
        class Exception
        end
        class TypeError < Exception
          def initialize = nil
        end
        class Text < Exception
          Primitive.native_def :initialize, function: :initialize, returns: nil, parameters: { value: String }
        end
        class Name < Exception
          Primitive.native_def :initialize, function: :initialize, returns: nil, parameters: { value: String }
        end
        c = true
        begin
          Text.new(c ? "a" : nil)
        rescue TypeError
          nil
        end
        begin
          Primitive.raise_exception(Text, c ? "a" : nil)
        rescue TypeError
          nil
        end
        begin
          Name.new("a")
        rescue TypeError
          nil
        end
      RUBY

      let(:rescues) { nodes_of_kind(tree, :rescue) }

      it { expect(rescues.map { |node| node[:blocks][:statements][:reachable] }).to eq([true, true, false]) }
    end

    context "with a rescue clause for a raise whose message a native initialize rejects" do
      let(:source) { <<~RUBY }
        #{prelude}class Exception
        end
        class Code < Exception
          Primitive.native_def :initialize, function: :initialize, returns: nil, parameters: { value: Int }
        end
        begin
          Primitive.raise_exception(Code, "a")
        rescue Code
          nil
        end
      RUBY

      let(:rescue_node) { nodes_of_kind(tree, :rescue).fetch(0) }

      it { expect(rescue_node[:blocks][:statements][:reachable]).to be(false) }
    end

    context "with a rescue clause for a raise of a class that undefines initialize" do
      let(:source) { <<~RUBY }
        #{prelude}class Exception
          def initialize = nil
        end
        class Foo < Exception
          undef_method :initialize
        end
        begin
          Primitive.raise_exception(Foo)
        rescue Foo
          nil
        end
      RUBY

      let(:rescue_node) { nodes_of_kind(tree, :rescue).fetch(0) }

      it { expect(rescue_node[:blocks][:statements][:reachable]).to be(false) }
    end

    context "with a raise without arguments directly inside a rescue clause" do
      let(:source) { <<~RUBY }
        #{prelude}class Exception
          def initialize = nil
        end
        class StandardError < Exception
        end
        class RuntimeError < StandardError
        end
        class Foo < StandardError
        end
        begin
          Primitive.raise_exception(Foo)
        rescue Foo
          Primitive.raise_exception
        end
      RUBY

      it { expect(children(tree, :failures)).to be_empty }
    end
  end
end
