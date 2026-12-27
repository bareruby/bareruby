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

    context "with Class#new that creates an object through Primitive.new_instance" do
      let(:class_new_prelude) { <<~RUBY }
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
      RUBY

      context "with instance variables of an object that its methods and an included module assign and read" do
        let(:source) { <<~RUBY }
          #{class_new_prelude}module M
            def setv = (@v = 1.5)
            def getv = @v
          end
          class Foo
            include M
            def initialize
              @c = 0
            end
            def inc = (@c += 1)
            def fill = (@d ||= 2)
          end
          class Integer
            def +(o) = o
          end
          f = Foo.new
          r = f.inc
          s = f.fill
          f.setv
          u = f.getv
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
        let(:foo_class) { statements.fetch(4) }
        let(:foo_class_scope) { children(foo_class, :body).fetch(0) }
        let(:initialize_method2) { children(foo_class_scope, :body).fetch(1) }
        let(:m_module) { statements.fetch(3) }
        let(:m_module_scope) { children(m_module, :body).fetch(0) }
        let(:setv_method) { children(m_module_scope, :body).fetch(0) }
        let(:setv_method_scope) { children(setv_method, :body).fetch(0) }
        let(:return_value3) { children(setv_method_scope, :variables).fetch(1) }
        let(:getv_method) { children(m_module_scope, :body).fetch(1) }
        let(:getv_method_scope) { children(getv_method, :body).fetch(0) }
        let(:return_value4) { children(getv_method_scope, :variables).fetch(1) }
        let(:initialize_method2_scope) { children(initialize_method2, :body).fetch(0) }
        let(:return_value5) { children(initialize_method2_scope, :variables).fetch(1) }
        let(:inc_method) { children(foo_class_scope, :body).fetch(2) }
        let(:inc_method_scope) { children(inc_method, :body).fetch(0) }
        let(:return_value6) { children(inc_method_scope, :variables).fetch(1) }
        let(:integer_class) { statements.fetch(5) }
        let(:integer_class_scope) { children(integer_class, :body).fetch(0) }
        let(:operator_method) { children(integer_class_scope, :body).fetch(0) }
        let(:operator_method_scope) { children(operator_method, :body).fetch(0) }
        let(:o_definition) { children(operator_method_scope, :variables).fetch(1) }
        let(:fill_method) { children(foo_class_scope, :body).fetch(3) }
        let(:fill_method_scope) { children(fill_method, :body).fetch(0) }
        let(:return_value7) { children(fill_method_scope, :variables).fetch(1) }
        let(:return_value8) { children(operator_method_scope, :variables).fetch(2) }
        let(:f_definition) { variable_definitions.fetch(1) }
        let(:r_definition) { variable_definitions.fetch(2) }
        let(:s_definition) { variable_definitions.fetch(3) }
        let(:u_definition) { variable_definitions.fetch(4) }
        let(:object_class) { statements.fetch(1) }
        let(:assignment) { children(inc_method_scope, :body).fetch(0) }
        let(:operator_call) { children(assignment, :value).fetch(0) }
        let(:write_f) { statements.fetch(6) }
        let(:write_r) { statements.fetch(7) }
        let(:write_s) { statements.fetch(8) }
        let(:setv_call) { statements.fetch(9) }
        let(:write_u) { statements.fetch(10) }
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
        let(:constant_read_node4) { children(m_module, :constant_path).fetch(0) }
        let(:variable_definition_node6) { children(m_module_scope, :variables).fetch(0) }
        let(:variable_definition_node7) { children(setv_method_scope, :variables).fetch(0) }
        let(:write_node) { children(setv_method_scope, :body).fetch(0) }
        let(:instance_variable_target_node) { children(write_node, :target).fetch(0) }
        let(:float_node) { children(write_node, :value).fetch(0) }
        let(:variable_definition_node8) { children(getv_method_scope, :variables).fetch(0) }
        let(:instance_variable_read_node) { children(getv_method_scope, :body).fetch(0) }
        let(:constant_read_node5) { children(foo_class, :constant_path).fetch(0) }
        let(:variable_definition_node9) { children(foo_class_scope, :variables).fetch(0) }
        let(:nil_node) { children(foo_class_scope, :body).fetch(0) }
        let(:variable_definition_node10) { children(initialize_method2_scope, :variables).fetch(0) }
        let(:write_node2) { children(initialize_method2_scope, :body).fetch(0) }
        let(:instance_variable_target_node2) { children(write_node2, :target).fetch(0) }
        let(:integer_node) { children(write_node2, :value).fetch(0) }
        let(:variable_definition_node11) { children(inc_method_scope, :variables).fetch(0) }
        let(:instance_variable_target_node3) { children(assignment, :target).fetch(0) }
        let(:instance_variable_read_node2) { children(operator_call, :receiver).fetch(0) }
        let(:argument_node) { children(operator_call, :arguments).fetch(0) }
        let(:integer_node2) { children(argument_node, :value).fetch(0) }
        let(:variable_definition_node12) { children(fill_method_scope, :variables).fetch(0) }
        let(:or_node) { children(fill_method_scope, :body).fetch(0) }
        let(:instance_variable_read_node3) { children(or_node, :left).fetch(0) }
        let(:write_node3) { children(or_node, :right).fetch(0) }
        let(:instance_variable_target_node4) { children(write_node3, :target).fetch(0) }
        let(:integer_node3) { children(write_node3, :value).fetch(0) }
        let(:constant_read_node6) { children(integer_class, :constant_path).fetch(0) }
        let(:variable_definition_node13) { children(integer_class_scope, :variables).fetch(0) }
        let(:parameter_node) { children(operator_method, :positional_parameters).fetch(0) }
        let(:variable_definition_node14) { children(operator_method_scope, :variables).fetch(0) }
        let(:local_variable_read_node) { children(operator_method_scope, :body).fetch(0) }
        let(:local_variable_target_node) { children(write_f, :target).fetch(0) }
        let(:call_node) { children(write_f, :value).fetch(0) }
        let(:constant_read_node7) { children(call_node, :receiver).fetch(0) }
        let(:local_variable_target_node2) { children(write_r, :target).fetch(0) }
        let(:call_node2) { children(write_r, :value).fetch(0) }
        let(:local_variable_read_node2) { children(call_node2, :receiver).fetch(0) }
        let(:local_variable_target_node3) { children(write_s, :target).fetch(0) }
        let(:call_node3) { children(write_s, :value).fetch(0) }
        let(:local_variable_read_node3) { children(call_node3, :receiver).fetch(0) }
        let(:local_variable_read_node4) { children(setv_call, :receiver).fetch(0) }
        let(:local_variable_target_node4) { children(write_u, :target).fetch(0) }
        let(:call_node4) { children(write_u, :value).fetch(0) }
        let(:local_variable_read_node5) { children(call_node4, :receiver).fetch(0) }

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
          expect(f_definition[:fields].fetch(:type)).to eq(:Foo)
          expect(populated_blocks(f_definition)).to be_empty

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

          expect(u_definition[:kind]).to eq(:variable_definition)
          expect(u_definition[:line]).to be_nil
          expect(u_definition[:fields].compact.size).to eq(2)
          expect(u_definition[:fields].fetch(:name)).to eq(:u)
          expect(u_definition[:fields].fetch(:type)).to eq(:Float?)
          expect(populated_blocks(u_definition)).to be_empty
          expect(statements.size).to eq(11)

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

          expect(m_module[:kind]).to eq(:module)
          expect(m_module[:line]).to eql(11)
          expect(m_module[:fields].compact).to be_empty
          expect(populated_blocks(m_module).keys).to contain_exactly(:constant_path, :body)
          expect(m_module[:blocks][:constant_path][:reachable]).to be_nil
          expect(children(m_module, :constant_path).size).to eq(1)

          expect(constant_read_node4[:kind]).to eq(:constant_read)
          expect(constant_read_node4[:line]).to eql(11)
          expect(constant_read_node4[:fields].compact.size).to eq(2)
          expect(constant_read_node4[:fields].fetch(:name)).to eq(:M)
          expect(constant_read_node4[:fields].fetch(:qualified)).to be(false)
          expect(populated_blocks(constant_read_node4)).to be_empty
          expect(children(m_module, :body).size).to eq(1)

          expect(m_module_scope[:kind]).to eq(:scope)
          expect(m_module_scope[:line]).to eql(11)
          expect(m_module_scope[:fields].compact).to be_empty
          expect(populated_blocks(m_module_scope).keys).to contain_exactly(:variables, :body)
          expect(m_module_scope[:blocks][:variables][:reachable]).to be_nil
          expect(children(m_module_scope, :variables).size).to eq(1)

          expect(variable_definition_node6[:kind]).to eq(:variable_definition)
          expect(variable_definition_node6[:line]).to be_nil
          expect(variable_definition_node6[:fields].compact.size).to eq(2)
          expect(variable_definition_node6[:fields].fetch(:name)).to eq(:self)
          expect(variable_definition_node6[:fields].fetch(:type)).to eq(:"#<Class:M>")
          expect(populated_blocks(variable_definition_node6)).to be_empty
          expect(children(m_module_scope, :body).size).to eq(2)

          expect(setv_method[:kind]).to eq(:method_definition)
          expect(setv_method[:line]).to eql(12)
          expect(setv_method[:fields].compact.size).to eq(4)
          expect(setv_method[:fields].fetch(:name)).to eq(:setv)
          expect(setv_method[:fields].fetch(:kind)).to eq(:def)
          expect(setv_method[:fields].fetch(:forwarding)).to be(false)
          expect(setv_method[:fields].fetch(:return_variable)).to eql(return_value3.fetch(:id))
          expect(populated_blocks(setv_method).keys).to contain_exactly(:body)
          expect(setv_method[:blocks][:body][:reachable]).to be_nil
          expect(children(setv_method, :body).size).to eq(1)

          expect(setv_method_scope[:kind]).to eq(:scope)
          expect(setv_method_scope[:line]).to eql(12)
          expect(setv_method_scope[:fields].compact).to be_empty
          expect(populated_blocks(setv_method_scope).keys).to contain_exactly(:variables, :body)
          expect(setv_method_scope[:blocks][:variables][:reachable]).to be_nil
          expect(children(setv_method_scope, :variables).size).to eq(2)

          expect(variable_definition_node7[:kind]).to eq(:variable_definition)
          expect(variable_definition_node7[:line]).to be_nil
          expect(variable_definition_node7[:fields].compact.size).to eq(2)
          expect(variable_definition_node7[:fields].fetch(:name)).to eq(:self)
          expect(variable_definition_node7[:fields].fetch(:type)).to eq(:Foo)
          expect(populated_blocks(variable_definition_node7)).to be_empty

          expect(return_value3[:kind]).to eq(:variable_definition)
          expect(return_value3[:line]).to be_nil
          expect(return_value3[:fields].compact.size).to eq(1)
          expect(return_value3[:fields].fetch(:type)).to eq(:Float)
          expect(populated_blocks(return_value3)).to be_empty
          expect(setv_method_scope[:blocks][:body][:reachable]).to be_nil
          expect(children(setv_method_scope, :body).size).to eq(1)

          expect(write_node[:kind]).to eq(:write)
          expect(write_node[:line]).to eql(12)
          expect(write_node[:fields].compact).to be_empty
          expect(populated_blocks(write_node).keys).to contain_exactly(:target, :value)
          expect(write_node[:blocks][:target][:reachable]).to be_nil
          expect(children(write_node, :target).size).to eq(1)

          expect(instance_variable_target_node[:kind]).to eq(:instance_variable_target)
          expect(instance_variable_target_node[:line]).to eql(12)
          expect(instance_variable_target_node[:fields].compact.size).to eq(2)
          expect(instance_variable_target_node[:fields].fetch(:name)).to eq(:@v)
          expect(instance_variable_target_node[:fields].fetch(:type)).to eq(:Float?)
          expect(populated_blocks(instance_variable_target_node)).to be_empty
          expect(write_node[:blocks][:value][:reachable]).to be_nil
          expect(children(write_node, :value).size).to eq(1)

          expect(float_node[:kind]).to eq(:float)
          expect(float_node[:line]).to eql(12)
          expect(float_node[:fields].compact.size).to eq(1)
          expect(float_node[:fields].fetch(:value)).to eq("1.5")
          expect(populated_blocks(float_node)).to be_empty

          expect(getv_method[:kind]).to eq(:method_definition)
          expect(getv_method[:line]).to eql(13)
          expect(getv_method[:fields].compact.size).to eq(4)
          expect(getv_method[:fields].fetch(:name)).to eq(:getv)
          expect(getv_method[:fields].fetch(:kind)).to eq(:def)
          expect(getv_method[:fields].fetch(:forwarding)).to be(false)
          expect(getv_method[:fields].fetch(:return_variable)).to eql(return_value4.fetch(:id))
          expect(populated_blocks(getv_method).keys).to contain_exactly(:body)
          expect(getv_method[:blocks][:body][:reachable]).to be_nil
          expect(children(getv_method, :body).size).to eq(1)

          expect(getv_method_scope[:kind]).to eq(:scope)
          expect(getv_method_scope[:line]).to eql(13)
          expect(getv_method_scope[:fields].compact).to be_empty
          expect(populated_blocks(getv_method_scope).keys).to contain_exactly(:variables, :body)
          expect(getv_method_scope[:blocks][:variables][:reachable]).to be_nil
          expect(children(getv_method_scope, :variables).size).to eq(2)

          expect(variable_definition_node8[:kind]).to eq(:variable_definition)
          expect(variable_definition_node8[:line]).to be_nil
          expect(variable_definition_node8[:fields].compact.size).to eq(2)
          expect(variable_definition_node8[:fields].fetch(:name)).to eq(:self)
          expect(variable_definition_node8[:fields].fetch(:type)).to eq(:Foo)
          expect(populated_blocks(variable_definition_node8)).to be_empty

          expect(return_value4[:kind]).to eq(:variable_definition)
          expect(return_value4[:line]).to be_nil
          expect(return_value4[:fields].compact.size).to eq(1)
          expect(return_value4[:fields].fetch(:type)).to eq(:Float?)
          expect(populated_blocks(return_value4)).to be_empty
          expect(getv_method_scope[:blocks][:body][:reachable]).to be_nil
          expect(children(getv_method_scope, :body).size).to eq(1)

          expect(instance_variable_read_node[:kind]).to eq(:instance_variable_read)
          expect(instance_variable_read_node[:line]).to eql(13)
          expect(instance_variable_read_node[:fields].compact.size).to eq(2)
          expect(instance_variable_read_node[:fields].fetch(:name)).to eq(:@v)
          expect(instance_variable_read_node[:fields].fetch(:type)).to eq(:Float?)
          expect(populated_blocks(instance_variable_read_node)).to be_empty

          expect(foo_class[:kind]).to eq(:class)
          expect(foo_class[:line]).to eql(15)
          expect(foo_class[:fields].compact.size).to eq(1)
          expect(foo_class[:fields].fetch(:ancestors)).to eq(%i[Foo M Object BasicObject])
          expect(populated_blocks(foo_class).keys).to contain_exactly(:constant_path, :body)
          expect(foo_class[:blocks][:constant_path][:reachable]).to be_nil
          expect(children(foo_class, :constant_path).size).to eq(1)

          expect(constant_read_node5[:kind]).to eq(:constant_read)
          expect(constant_read_node5[:line]).to eql(15)
          expect(constant_read_node5[:fields].compact.size).to eq(2)
          expect(constant_read_node5[:fields].fetch(:name)).to eq(:Foo)
          expect(constant_read_node5[:fields].fetch(:qualified)).to be(false)
          expect(populated_blocks(constant_read_node5)).to be_empty
          expect(children(foo_class, :body).size).to eq(1)

          expect(foo_class_scope[:kind]).to eq(:scope)
          expect(foo_class_scope[:line]).to eql(15)
          expect(foo_class_scope[:fields].compact).to be_empty
          expect(populated_blocks(foo_class_scope).keys).to contain_exactly(:variables, :body)
          expect(foo_class_scope[:blocks][:variables][:reachable]).to be_nil
          expect(children(foo_class_scope, :variables).size).to eq(1)

          expect(variable_definition_node9[:kind]).to eq(:variable_definition)
          expect(variable_definition_node9[:line]).to be_nil
          expect(variable_definition_node9[:fields].compact.size).to eq(2)
          expect(variable_definition_node9[:fields].fetch(:name)).to eq(:self)
          expect(variable_definition_node9[:fields].fetch(:type)).to eq(:"#<Class:Foo>")
          expect(populated_blocks(variable_definition_node9)).to be_empty
          expect(children(foo_class_scope, :body).size).to eq(4)

          expect(nil_node[:kind]).to eq(:nil)
          expect(nil_node[:line]).to eql(16)
          expect(nil_node[:fields].compact).to be_empty
          expect(populated_blocks(nil_node)).to be_empty

          expect(initialize_method2[:kind]).to eq(:method_definition)
          expect(initialize_method2[:line]).to eql(17)
          expect(initialize_method2[:fields].compact.size).to eq(4)
          expect(initialize_method2[:fields].fetch(:name)).to eq(:initialize)
          expect(initialize_method2[:fields].fetch(:kind)).to eq(:def)
          expect(initialize_method2[:fields].fetch(:forwarding)).to be(false)
          expect(initialize_method2[:fields].fetch(:return_variable)).to eql(return_value5.fetch(:id))
          expect(populated_blocks(initialize_method2).keys).to contain_exactly(:body)
          expect(initialize_method2[:blocks][:body][:reachable]).to be_nil
          expect(children(initialize_method2, :body).size).to eq(1)

          expect(initialize_method2_scope[:kind]).to eq(:scope)
          expect(initialize_method2_scope[:line]).to eql(17)
          expect(initialize_method2_scope[:fields].compact).to be_empty
          expect(populated_blocks(initialize_method2_scope).keys).to contain_exactly(:variables, :body)
          expect(initialize_method2_scope[:blocks][:variables][:reachable]).to be_nil
          expect(children(initialize_method2_scope, :variables).size).to eq(2)

          expect(variable_definition_node10[:kind]).to eq(:variable_definition)
          expect(variable_definition_node10[:line]).to be_nil
          expect(variable_definition_node10[:fields].compact.size).to eq(2)
          expect(variable_definition_node10[:fields].fetch(:name)).to eq(:self)
          expect(variable_definition_node10[:fields].fetch(:type)).to eq(:Foo)
          expect(populated_blocks(variable_definition_node10)).to be_empty

          expect(return_value5[:kind]).to eq(:variable_definition)
          expect(return_value5[:line]).to be_nil
          expect(return_value5[:fields].compact.size).to eq(1)
          expect(return_value5[:fields].fetch(:type)).to eq(:Int32)
          expect(populated_blocks(return_value5)).to be_empty
          expect(initialize_method2_scope[:blocks][:body][:reachable]).to be_nil
          expect(children(initialize_method2_scope, :body).size).to eq(1)

          expect(write_node2[:kind]).to eq(:write)
          expect(write_node2[:line]).to eql(18)
          expect(write_node2[:fields].compact).to be_empty
          expect(populated_blocks(write_node2).keys).to contain_exactly(:target, :value)
          expect(write_node2[:blocks][:target][:reachable]).to be_nil
          expect(children(write_node2, :target).size).to eq(1)

          expect(instance_variable_target_node2[:kind]).to eq(:instance_variable_target)
          expect(instance_variable_target_node2[:line]).to eql(18)
          expect(instance_variable_target_node2[:fields].compact.size).to eq(2)
          expect(instance_variable_target_node2[:fields].fetch(:name)).to eq(:@c)
          expect(instance_variable_target_node2[:fields].fetch(:type)).to eq(:Int32?)
          expect(populated_blocks(instance_variable_target_node2)).to be_empty
          expect(write_node2[:blocks][:value][:reachable]).to be_nil
          expect(children(write_node2, :value).size).to eq(1)

          expect(integer_node[:kind]).to eq(:integer)
          expect(integer_node[:line]).to eql(18)
          expect(integer_node[:fields].compact.size).to eq(1)
          expect(integer_node[:fields].fetch(:value)).to eql(0)
          expect(populated_blocks(integer_node)).to be_empty

          expect(inc_method[:kind]).to eq(:method_definition)
          expect(inc_method[:line]).to eql(20)
          expect(inc_method[:fields].compact.size).to eq(4)
          expect(inc_method[:fields].fetch(:name)).to eq(:inc)
          expect(inc_method[:fields].fetch(:kind)).to eq(:def)
          expect(inc_method[:fields].fetch(:forwarding)).to be(false)
          expect(inc_method[:fields].fetch(:return_variable)).to eql(return_value6.fetch(:id))
          expect(populated_blocks(inc_method).keys).to contain_exactly(:body)
          expect(children(inc_method, :body).size).to eq(1)

          expect(inc_method_scope[:kind]).to eq(:scope)
          expect(inc_method_scope[:line]).to eql(20)
          expect(inc_method_scope[:fields].compact).to be_empty
          expect(populated_blocks(inc_method_scope).keys).to contain_exactly(:variables, :body)
          expect(inc_method_scope[:blocks][:variables][:reachable]).to be_nil
          expect(children(inc_method_scope, :variables).size).to eq(2)

          expect(variable_definition_node11[:kind]).to eq(:variable_definition)
          expect(variable_definition_node11[:line]).to be_nil
          expect(variable_definition_node11[:fields].compact.size).to eq(2)
          expect(variable_definition_node11[:fields].fetch(:name)).to eq(:self)
          expect(variable_definition_node11[:fields].fetch(:type)).to eq(:Foo)
          expect(populated_blocks(variable_definition_node11)).to be_empty

          expect(return_value6[:kind]).to eq(:variable_definition)
          expect(return_value6[:line]).to be_nil
          expect(return_value6[:fields].compact.size).to eq(1)
          expect(return_value6[:fields].fetch(:type)).to eq(:Int32)
          expect(populated_blocks(return_value6)).to be_empty
          expect(children(inc_method_scope, :body).size).to eq(1)

          expect(assignment[:kind]).to eq(:write)
          expect(assignment[:line]).to eql(20)
          expect(assignment[:fields].compact).to be_empty
          expect(populated_blocks(assignment).keys).to contain_exactly(:target, :value)
          expect(assignment[:blocks][:target][:reachable]).to be_nil
          expect(children(assignment, :target).size).to eq(1)

          expect(instance_variable_target_node3[:kind]).to eq(:instance_variable_target)
          expect(instance_variable_target_node3[:line]).to eql(20)
          expect(instance_variable_target_node3[:fields].compact.size).to eq(2)
          expect(instance_variable_target_node3[:fields].fetch(:name)).to eq(:@c)
          expect(instance_variable_target_node3[:fields].fetch(:type)).to eq(:Int32?)
          expect(populated_blocks(instance_variable_target_node3)).to be_empty
          expect(children(assignment, :value).size).to eq(1)

          expect(operator_call[:kind]).to eq(:call)
          expect(operator_call[:line]).to eql(20)
          expect(operator_call[:fields].compact.size).to eq(7)
          expect(operator_call[:fields].fetch(:nil_failure_class)).to eq(:NoMethodError)
          expect(operator_call[:fields].fetch(:name)).to eq(:+)
          expect(operator_call[:fields].fetch(:safe_navigation)).to be(false)
          expect(operator_call[:fields].fetch(:forwarding)).to be(false)
          expect(operator_call[:fields].fetch(:attribute_write)).to be(false)
          expect(operator_call[:fields].fetch(:callee)).to eql(operator_method.fetch(:id))
          expect(operator_call[:fields].fetch(:type)).to eq(:Int32)
          expect(populated_blocks(operator_call).keys).to contain_exactly(:receiver, :arguments)
          expect(operator_call[:blocks][:receiver][:reachable]).to be_nil
          expect(children(operator_call, :receiver).size).to eq(1)

          expect(instance_variable_read_node2[:kind]).to eq(:instance_variable_read)
          expect(instance_variable_read_node2[:line]).to eql(20)
          expect(instance_variable_read_node2[:fields].compact.size).to eq(2)
          expect(instance_variable_read_node2[:fields].fetch(:name)).to eq(:@c)
          expect(instance_variable_read_node2[:fields].fetch(:type)).to eq(:Int32?)
          expect(populated_blocks(instance_variable_read_node2)).to be_empty
          expect(operator_call[:blocks][:arguments][:reachable]).to be_nil
          expect(children(operator_call, :arguments).size).to eq(1)

          expect(argument_node[:kind]).to eq(:argument)
          expect(argument_node[:line]).to eql(20)
          expect(argument_node[:fields].compact.size).to eq(1)
          expect(argument_node[:fields].fetch(:parameter)).to eql(o_definition.fetch(:id))
          expect(populated_blocks(argument_node).keys).to contain_exactly(:value)
          expect(argument_node[:blocks][:value][:reachable]).to be_nil
          expect(children(argument_node, :value).size).to eq(1)

          expect(integer_node2[:kind]).to eq(:integer)
          expect(integer_node2[:line]).to eql(20)
          expect(integer_node2[:fields].compact.size).to eq(1)
          expect(integer_node2[:fields].fetch(:value)).to eql(1)
          expect(populated_blocks(integer_node2)).to be_empty

          expect(fill_method[:kind]).to eq(:method_definition)
          expect(fill_method[:line]).to eql(21)
          expect(fill_method[:fields].compact.size).to eq(4)
          expect(fill_method[:fields].fetch(:name)).to eq(:fill)
          expect(fill_method[:fields].fetch(:kind)).to eq(:def)
          expect(fill_method[:fields].fetch(:forwarding)).to be(false)
          expect(fill_method[:fields].fetch(:return_variable)).to eql(return_value7.fetch(:id))
          expect(populated_blocks(fill_method).keys).to contain_exactly(:body)
          expect(children(fill_method, :body).size).to eq(1)

          expect(fill_method_scope[:kind]).to eq(:scope)
          expect(fill_method_scope[:line]).to eql(21)
          expect(fill_method_scope[:fields].compact).to be_empty
          expect(populated_blocks(fill_method_scope).keys).to contain_exactly(:variables, :body)
          expect(fill_method_scope[:blocks][:variables][:reachable]).to be_nil
          expect(children(fill_method_scope, :variables).size).to eq(2)

          expect(variable_definition_node12[:kind]).to eq(:variable_definition)
          expect(variable_definition_node12[:line]).to be_nil
          expect(variable_definition_node12[:fields].compact.size).to eq(2)
          expect(variable_definition_node12[:fields].fetch(:name)).to eq(:self)
          expect(variable_definition_node12[:fields].fetch(:type)).to eq(:Foo)
          expect(populated_blocks(variable_definition_node12)).to be_empty

          expect(return_value7[:kind]).to eq(:variable_definition)
          expect(return_value7[:line]).to be_nil
          expect(return_value7[:fields].compact.size).to eq(1)
          expect(return_value7[:fields].fetch(:type)).to eq(:Int32)
          expect(populated_blocks(return_value7)).to be_empty
          expect(fill_method_scope[:blocks][:body][:reachable]).to be_nil
          expect(children(fill_method_scope, :body).size).to eq(1)

          expect(or_node[:kind]).to eq(:or)
          expect(or_node[:line]).to eql(21)
          expect(or_node[:fields].compact.size).to eq(1)
          expect(or_node[:fields].fetch(:type)).to eq(:Int32)
          expect(populated_blocks(or_node).keys).to contain_exactly(:left, :right)
          expect(or_node[:blocks][:left][:reachable]).to be_nil
          expect(children(or_node, :left).size).to eq(1)

          expect(instance_variable_read_node3[:kind]).to eq(:instance_variable_read)
          expect(instance_variable_read_node3[:line]).to eql(21)
          expect(instance_variable_read_node3[:fields].compact.size).to eq(2)
          expect(instance_variable_read_node3[:fields].fetch(:name)).to eq(:@d)
          expect(instance_variable_read_node3[:fields].fetch(:type)).to eq(:Int32?)
          expect(populated_blocks(instance_variable_read_node3)).to be_empty
          expect(or_node[:blocks][:right][:reachable]).to be(true)
          expect(children(or_node, :right).size).to eq(1)

          expect(write_node3[:kind]).to eq(:write)
          expect(write_node3[:line]).to eql(21)
          expect(write_node3[:fields].compact).to be_empty
          expect(populated_blocks(write_node3).keys).to contain_exactly(:target, :value)
          expect(write_node3[:blocks][:target][:reachable]).to be_nil
          expect(children(write_node3, :target).size).to eq(1)

          expect(instance_variable_target_node4[:kind]).to eq(:instance_variable_target)
          expect(instance_variable_target_node4[:line]).to eql(21)
          expect(instance_variable_target_node4[:fields].compact.size).to eq(2)
          expect(instance_variable_target_node4[:fields].fetch(:name)).to eq(:@d)
          expect(instance_variable_target_node4[:fields].fetch(:type)).to eq(:Int32?)
          expect(populated_blocks(instance_variable_target_node4)).to be_empty
          expect(write_node3[:blocks][:value][:reachable]).to be_nil
          expect(children(write_node3, :value).size).to eq(1)

          expect(integer_node3[:kind]).to eq(:integer)
          expect(integer_node3[:line]).to eql(21)
          expect(integer_node3[:fields].compact.size).to eq(1)
          expect(integer_node3[:fields].fetch(:value)).to eql(2)
          expect(populated_blocks(integer_node3)).to be_empty

          expect(integer_class[:kind]).to eq(:class)
          expect(integer_class[:line]).to eql(23)
          expect(integer_class[:fields].compact.size).to eq(1)
          expect(integer_class[:fields].fetch(:ancestors)).to eq(%i[Integer Object BasicObject])
          expect(populated_blocks(integer_class).keys).to contain_exactly(:constant_path, :body)
          expect(integer_class[:blocks][:constant_path][:reachable]).to be_nil
          expect(children(integer_class, :constant_path).size).to eq(1)

          expect(constant_read_node6[:kind]).to eq(:constant_read)
          expect(constant_read_node6[:line]).to eql(23)
          expect(constant_read_node6[:fields].compact.size).to eq(2)
          expect(constant_read_node6[:fields].fetch(:name)).to eq(:Integer)
          expect(constant_read_node6[:fields].fetch(:qualified)).to be(false)
          expect(populated_blocks(constant_read_node6)).to be_empty
          expect(children(integer_class, :body).size).to eq(1)

          expect(integer_class_scope[:kind]).to eq(:scope)
          expect(integer_class_scope[:line]).to eql(23)
          expect(integer_class_scope[:fields].compact).to be_empty
          expect(populated_blocks(integer_class_scope).keys).to contain_exactly(:variables, :body)
          expect(integer_class_scope[:blocks][:variables][:reachable]).to be_nil
          expect(children(integer_class_scope, :variables).size).to eq(1)

          expect(variable_definition_node13[:kind]).to eq(:variable_definition)
          expect(variable_definition_node13[:line]).to be_nil
          expect(variable_definition_node13[:fields].compact.size).to eq(2)
          expect(variable_definition_node13[:fields].fetch(:name)).to eq(:self)
          expect(variable_definition_node13[:fields].fetch(:type)).to eq(:"#<Class:Integer>")
          expect(populated_blocks(variable_definition_node13)).to be_empty
          expect(children(integer_class_scope, :body).size).to eq(1)

          expect(operator_method[:kind]).to eq(:method_definition)
          expect(operator_method[:line]).to eql(24)
          expect(operator_method[:fields].compact.size).to eq(4)
          expect(operator_method[:fields].fetch(:name)).to eq(:+)
          expect(operator_method[:fields].fetch(:kind)).to eq(:def)
          expect(operator_method[:fields].fetch(:forwarding)).to be(false)
          expect(operator_method[:fields].fetch(:return_variable)).to eql(return_value8.fetch(:id))
          expect(populated_blocks(operator_method).keys).to contain_exactly(:positional_parameters, :body)
          expect(operator_method[:blocks][:positional_parameters][:reachable]).to be_nil
          expect(children(operator_method, :positional_parameters).size).to eq(1)

          expect(parameter_node[:kind]).to eq(:parameter)
          expect(parameter_node[:line]).to eql(24)
          expect(parameter_node[:fields].compact.size).to eq(1)
          expect(parameter_node[:fields].fetch(:variable)).to eql(o_definition.fetch(:id))
          expect(populated_blocks(parameter_node)).to be_empty
          expect(operator_method[:blocks][:body][:reachable]).to be_nil
          expect(children(operator_method, :body).size).to eq(1)

          expect(operator_method_scope[:kind]).to eq(:scope)
          expect(operator_method_scope[:line]).to eql(24)
          expect(operator_method_scope[:fields].compact).to be_empty
          expect(populated_blocks(operator_method_scope).keys).to contain_exactly(:variables, :body)
          expect(operator_method_scope[:blocks][:variables][:reachable]).to be_nil
          expect(children(operator_method_scope, :variables).size).to eq(3)

          expect(variable_definition_node14[:kind]).to eq(:variable_definition)
          expect(variable_definition_node14[:line]).to be_nil
          expect(variable_definition_node14[:fields].compact.size).to eq(2)
          expect(variable_definition_node14[:fields].fetch(:name)).to eq(:self)
          expect(variable_definition_node14[:fields].fetch(:type)).to eq(:Int32)
          expect(populated_blocks(variable_definition_node14)).to be_empty

          expect(o_definition[:kind]).to eq(:variable_definition)
          expect(o_definition[:line]).to be_nil
          expect(o_definition[:fields].compact.size).to eq(2)
          expect(o_definition[:fields].fetch(:name)).to eq(:o)
          expect(o_definition[:fields].fetch(:type)).to eq(:Int32)
          expect(populated_blocks(o_definition)).to be_empty

          expect(return_value8[:kind]).to eq(:variable_definition)
          expect(return_value8[:line]).to be_nil
          expect(return_value8[:fields].compact.size).to eq(1)
          expect(return_value8[:fields].fetch(:type)).to eq(:Int32)
          expect(populated_blocks(return_value8)).to be_empty
          expect(operator_method_scope[:blocks][:body][:reachable]).to be_nil
          expect(children(operator_method_scope, :body).size).to eq(1)

          expect(local_variable_read_node[:kind]).to eq(:local_variable_read)
          expect(local_variable_read_node[:line]).to eql(24)
          expect(local_variable_read_node[:fields].compact.size).to eq(2)
          expect(local_variable_read_node[:fields].fetch(:variable)).to eql(o_definition.fetch(:id))
          expect(local_variable_read_node[:fields].fetch(:type)).to eq(:Int32)
          expect(populated_blocks(local_variable_read_node)).to be_empty

          expect(write_f[:kind]).to eq(:write)
          expect(write_f[:line]).to eql(26)
          expect(write_f[:fields].compact).to be_empty
          expect(populated_blocks(write_f).keys).to contain_exactly(:target, :value)
          expect(write_f[:blocks][:target][:reachable]).to be_nil
          expect(children(write_f, :target).size).to eq(1)

          expect(local_variable_target_node[:kind]).to eq(:local_variable_target)
          expect(local_variable_target_node[:line]).to eql(26)
          expect(local_variable_target_node[:fields].compact.size).to eq(1)
          expect(local_variable_target_node[:fields].fetch(:variable)).to eql(f_definition.fetch(:id))
          expect(populated_blocks(local_variable_target_node)).to be_empty
          expect(children(write_f, :value).size).to eq(1)

          expect(call_node[:kind]).to eq(:call)
          expect(call_node[:line]).to eql(26)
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

          expect(constant_read_node7[:kind]).to eq(:constant_read)
          expect(constant_read_node7[:line]).to eql(26)
          expect(constant_read_node7[:fields].compact.size).to eq(4)
          expect(constant_read_node7[:fields].fetch(:name)).to eq(:Foo)
          expect(constant_read_node7[:fields].fetch(:qualified)).to be(false)
          expect(constant_read_node7[:fields].fetch(:type)).to eq(:"#<Class:Foo>")
          expect(constant_read_node7[:fields].fetch(:owners)).to match([:Object])
          expect(populated_blocks(constant_read_node7)).to be_empty

          expect(write_r[:kind]).to eq(:write)
          expect(write_r[:line]).to eql(27)
          expect(write_r[:fields].compact).to be_empty
          expect(populated_blocks(write_r).keys).to contain_exactly(:target, :value)
          expect(write_r[:blocks][:target][:reachable]).to be_nil
          expect(children(write_r, :target).size).to eq(1)

          expect(local_variable_target_node2[:kind]).to eq(:local_variable_target)
          expect(local_variable_target_node2[:line]).to eql(27)
          expect(local_variable_target_node2[:fields].compact.size).to eq(1)
          expect(local_variable_target_node2[:fields].fetch(:variable)).to eql(r_definition.fetch(:id))
          expect(populated_blocks(local_variable_target_node2)).to be_empty
          expect(write_r[:blocks][:value][:reachable]).to be_nil
          expect(children(write_r, :value).size).to eq(1)

          expect(call_node2[:kind]).to eq(:call)
          expect(call_node2[:line]).to eql(27)
          expect(call_node2[:fields].compact.size).to eq(6)
          expect(call_node2[:fields].fetch(:name)).to eq(:inc)
          expect(call_node2[:fields].fetch(:safe_navigation)).to be(false)
          expect(call_node2[:fields].fetch(:forwarding)).to be(false)
          expect(call_node2[:fields].fetch(:attribute_write)).to be(false)
          expect(call_node2[:fields].fetch(:callee)).to eql(inc_method.fetch(:id))
          expect(call_node2[:fields].fetch(:type)).to eq(:Int32)
          expect(populated_blocks(call_node2).keys).to contain_exactly(:receiver)
          expect(call_node2[:blocks][:receiver][:reachable]).to be_nil
          expect(children(call_node2, :receiver).size).to eq(1)

          expect(local_variable_read_node2[:kind]).to eq(:local_variable_read)
          expect(local_variable_read_node2[:line]).to eql(27)
          expect(local_variable_read_node2[:fields].compact.size).to eq(2)
          expect(local_variable_read_node2[:fields].fetch(:variable)).to eql(f_definition.fetch(:id))
          expect(local_variable_read_node2[:fields].fetch(:type)).to eq(:Foo)
          expect(populated_blocks(local_variable_read_node2)).to be_empty

          expect(write_s[:kind]).to eq(:write)
          expect(write_s[:line]).to eql(28)
          expect(write_s[:fields].compact).to be_empty
          expect(populated_blocks(write_s).keys).to contain_exactly(:target, :value)
          expect(write_s[:blocks][:target][:reachable]).to be_nil
          expect(children(write_s, :target).size).to eq(1)

          expect(local_variable_target_node3[:kind]).to eq(:local_variable_target)
          expect(local_variable_target_node3[:line]).to eql(28)
          expect(local_variable_target_node3[:fields].compact.size).to eq(1)
          expect(local_variable_target_node3[:fields].fetch(:variable)).to eql(s_definition.fetch(:id))
          expect(populated_blocks(local_variable_target_node3)).to be_empty
          expect(write_s[:blocks][:value][:reachable]).to be_nil
          expect(children(write_s, :value).size).to eq(1)

          expect(call_node3[:kind]).to eq(:call)
          expect(call_node3[:line]).to eql(28)
          expect(call_node3[:fields].compact.size).to eq(6)
          expect(call_node3[:fields].fetch(:name)).to eq(:fill)
          expect(call_node3[:fields].fetch(:safe_navigation)).to be(false)
          expect(call_node3[:fields].fetch(:forwarding)).to be(false)
          expect(call_node3[:fields].fetch(:attribute_write)).to be(false)
          expect(call_node3[:fields].fetch(:callee)).to eql(fill_method.fetch(:id))
          expect(call_node3[:fields].fetch(:type)).to eq(:Int32)
          expect(populated_blocks(call_node3).keys).to contain_exactly(:receiver)
          expect(call_node3[:blocks][:receiver][:reachable]).to be_nil
          expect(children(call_node3, :receiver).size).to eq(1)

          expect(local_variable_read_node3[:kind]).to eq(:local_variable_read)
          expect(local_variable_read_node3[:line]).to eql(28)
          expect(local_variable_read_node3[:fields].compact.size).to eq(2)
          expect(local_variable_read_node3[:fields].fetch(:variable)).to eql(f_definition.fetch(:id))
          expect(local_variable_read_node3[:fields].fetch(:type)).to eq(:Foo)
          expect(populated_blocks(local_variable_read_node3)).to be_empty

          expect(setv_call[:kind]).to eq(:call)
          expect(setv_call[:line]).to eql(29)
          expect(setv_call[:fields].compact.size).to eq(6)
          expect(setv_call[:fields].fetch(:name)).to eq(:setv)
          expect(setv_call[:fields].fetch(:safe_navigation)).to be(false)
          expect(setv_call[:fields].fetch(:forwarding)).to be(false)
          expect(setv_call[:fields].fetch(:attribute_write)).to be(false)
          expect(setv_call[:fields].fetch(:callee)).to eql(setv_method.fetch(:id))
          expect(setv_call[:fields].fetch(:type)).to eq(:Float)
          expect(populated_blocks(setv_call).keys).to contain_exactly(:receiver)
          expect(setv_call[:blocks][:receiver][:reachable]).to be_nil
          expect(children(setv_call, :receiver).size).to eq(1)

          expect(local_variable_read_node4[:kind]).to eq(:local_variable_read)
          expect(local_variable_read_node4[:line]).to eql(29)
          expect(local_variable_read_node4[:fields].compact.size).to eq(2)
          expect(local_variable_read_node4[:fields].fetch(:variable)).to eql(f_definition.fetch(:id))
          expect(local_variable_read_node4[:fields].fetch(:type)).to eq(:Foo)
          expect(populated_blocks(local_variable_read_node4)).to be_empty

          expect(write_u[:kind]).to eq(:write)
          expect(write_u[:line]).to eql(30)
          expect(write_u[:fields].compact).to be_empty
          expect(populated_blocks(write_u).keys).to contain_exactly(:target, :value)
          expect(write_u[:blocks][:target][:reachable]).to be_nil
          expect(children(write_u, :target).size).to eq(1)

          expect(local_variable_target_node4[:kind]).to eq(:local_variable_target)
          expect(local_variable_target_node4[:line]).to eql(30)
          expect(local_variable_target_node4[:fields].compact.size).to eq(1)
          expect(local_variable_target_node4[:fields].fetch(:variable)).to eql(u_definition.fetch(:id))
          expect(populated_blocks(local_variable_target_node4)).to be_empty
          expect(write_u[:blocks][:value][:reachable]).to be_nil
          expect(children(write_u, :value).size).to eq(1)

          expect(call_node4[:kind]).to eq(:call)
          expect(call_node4[:line]).to eql(30)
          expect(call_node4[:fields].compact.size).to eq(6)
          expect(call_node4[:fields].fetch(:name)).to eq(:getv)
          expect(call_node4[:fields].fetch(:safe_navigation)).to be(false)
          expect(call_node4[:fields].fetch(:forwarding)).to be(false)
          expect(call_node4[:fields].fetch(:attribute_write)).to be(false)
          expect(call_node4[:fields].fetch(:callee)).to eql(getv_method.fetch(:id))
          expect(call_node4[:fields].fetch(:type)).to eq(:Float?)
          expect(populated_blocks(call_node4).keys).to contain_exactly(:receiver)
          expect(call_node4[:blocks][:receiver][:reachable]).to be_nil
          expect(children(call_node4, :receiver).size).to eq(1)

          expect(local_variable_read_node5[:kind]).to eq(:local_variable_read)
          expect(local_variable_read_node5[:line]).to eql(30)
          expect(local_variable_read_node5[:fields].compact.size).to eq(2)
          expect(local_variable_read_node5[:fields].fetch(:variable)).to eql(f_definition.fetch(:id))
          expect(local_variable_read_node5[:fields].fetch(:type)).to eq(:Foo)
          expect(populated_blocks(local_variable_read_node5)).to be_empty
        end
      end

      context "with attribute declarations of a class and of a module it includes" do
        let(:source) { <<~RUBY }
          #{class_new_prelude}module M
            attr_reader :v
            def setv = (@v = 1)
          end
          class Foo
            include M
            attr_accessor :x
            attr_reader :y
          end
          f = Foo.new
          f.x = 1
          r = f.x
          s = f.y
          f.setv
          u = f.v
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
        let(:m_module) { statements.fetch(3) }
        let(:m_module_scope) { children(m_module, :body).fetch(0) }
        let(:v_method) { children(m_module_scope, :body).fetch(0) }
        let(:v_method_scope) { children(v_method, :body).fetch(0) }
        let(:return_value3) { children(v_method_scope, :variables).fetch(1) }
        let(:setv_method) { children(m_module_scope, :body).fetch(1) }
        let(:setv_method_scope) { children(setv_method, :body).fetch(0) }
        let(:return_value4) { children(setv_method_scope, :variables).fetch(1) }
        let(:foo_class) { statements.fetch(4) }
        let(:foo_class_scope) { children(foo_class, :body).fetch(0) }
        let(:x_method) { children(foo_class_scope, :body).fetch(1) }
        let(:x_method_scope) { children(x_method, :body).fetch(0) }
        let(:return_value5) { children(x_method_scope, :variables).fetch(1) }
        let(:x_method2) { children(foo_class_scope, :body).fetch(2) }
        let(:x_method2_scope) { children(x_method2, :body).fetch(0) }
        let(:return_value6) { children(x_method2_scope, :variables).fetch(2) }
        let(:return_value7) { children(x_method2_scope, :variables).fetch(1) }
        let(:y_method) { children(foo_class_scope, :body).fetch(3) }
        let(:y_method_scope) { children(y_method, :body).fetch(0) }
        let(:return_value8) { children(y_method_scope, :variables).fetch(1) }
        let(:f_definition) { variable_definitions.fetch(1) }
        let(:r_definition) { variable_definitions.fetch(2) }
        let(:s_definition) { variable_definitions.fetch(3) }
        let(:u_definition) { variable_definitions.fetch(4) }
        let(:object_class) { statements.fetch(1) }
        let(:write_f) { statements.fetch(5) }
        let(:x_call) { statements.fetch(6) }
        let(:write_r) { statements.fetch(7) }
        let(:write_s) { statements.fetch(8) }
        let(:setv_call) { statements.fetch(9) }
        let(:write_u) { statements.fetch(10) }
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
        let(:constant_read_node4) { children(m_module, :constant_path).fetch(0) }
        let(:variable_definition_node6) { children(m_module_scope, :variables).fetch(0) }
        let(:variable_definition_node7) { children(v_method_scope, :variables).fetch(0) }
        let(:instance_variable_read_node) { children(v_method_scope, :body).fetch(0) }
        let(:variable_definition_node8) { children(setv_method_scope, :variables).fetch(0) }
        let(:write_node) { children(setv_method_scope, :body).fetch(0) }
        let(:instance_variable_target_node) { children(write_node, :target).fetch(0) }
        let(:integer_node) { children(write_node, :value).fetch(0) }
        let(:constant_read_node5) { children(foo_class, :constant_path).fetch(0) }
        let(:variable_definition_node9) { children(foo_class_scope, :variables).fetch(0) }
        let(:nil_node) { children(foo_class_scope, :body).fetch(0) }
        let(:variable_definition_node10) { children(x_method_scope, :variables).fetch(0) }
        let(:instance_variable_read_node2) { children(x_method_scope, :body).fetch(0) }
        let(:parameter_node) { children(x_method2, :positional_parameters).fetch(0) }
        let(:variable_definition_node11) { children(x_method2_scope, :variables).fetch(0) }
        let(:write_node2) { children(x_method2_scope, :body).fetch(0) }
        let(:instance_variable_target_node2) { children(write_node2, :target).fetch(0) }
        let(:local_variable_read_node) { children(write_node2, :value).fetch(0) }
        let(:variable_definition_node12) { children(y_method_scope, :variables).fetch(0) }
        let(:instance_variable_read_node3) { children(y_method_scope, :body).fetch(0) }
        let(:local_variable_target_node) { children(write_f, :target).fetch(0) }
        let(:call_node) { children(write_f, :value).fetch(0) }
        let(:constant_read_node6) { children(call_node, :receiver).fetch(0) }
        let(:local_variable_read_node2) { children(x_call, :receiver).fetch(0) }
        let(:argument_node) { children(x_call, :arguments).fetch(0) }
        let(:integer_node2) { children(argument_node, :value).fetch(0) }
        let(:local_variable_target_node2) { children(write_r, :target).fetch(0) }
        let(:call_node2) { children(write_r, :value).fetch(0) }
        let(:local_variable_read_node3) { children(call_node2, :receiver).fetch(0) }
        let(:local_variable_target_node3) { children(write_s, :target).fetch(0) }
        let(:call_node3) { children(write_s, :value).fetch(0) }
        let(:local_variable_read_node4) { children(call_node3, :receiver).fetch(0) }
        let(:local_variable_read_node5) { children(setv_call, :receiver).fetch(0) }
        let(:local_variable_target_node4) { children(write_u, :target).fetch(0) }
        let(:call_node4) { children(write_u, :value).fetch(0) }
        let(:local_variable_read_node6) { children(call_node4, :receiver).fetch(0) }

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
          expect(f_definition[:fields].fetch(:type)).to eq(:Foo)
          expect(populated_blocks(f_definition)).to be_empty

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
          expect(s_definition[:fields].fetch(:type)).to eq(:nil)
          expect(populated_blocks(s_definition)).to be_empty

          expect(u_definition[:kind]).to eq(:variable_definition)
          expect(u_definition[:line]).to be_nil
          expect(u_definition[:fields].compact.size).to eq(2)
          expect(u_definition[:fields].fetch(:name)).to eq(:u)
          expect(u_definition[:fields].fetch(:type)).to eq(:Int32?)
          expect(populated_blocks(u_definition)).to be_empty
          expect(statements.size).to eq(11)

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
          expect(variable_definition_node2[:fields].fetch(:type)).to eq(:Foo)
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

          expect(m_module[:kind]).to eq(:module)
          expect(m_module[:line]).to eql(11)
          expect(m_module[:fields].compact).to be_empty
          expect(populated_blocks(m_module).keys).to contain_exactly(:constant_path, :body)
          expect(m_module[:blocks][:constant_path][:reachable]).to be_nil
          expect(children(m_module, :constant_path).size).to eq(1)

          expect(constant_read_node4[:kind]).to eq(:constant_read)
          expect(constant_read_node4[:line]).to eql(11)
          expect(constant_read_node4[:fields].compact.size).to eq(2)
          expect(constant_read_node4[:fields].fetch(:name)).to eq(:M)
          expect(constant_read_node4[:fields].fetch(:qualified)).to be(false)
          expect(populated_blocks(constant_read_node4)).to be_empty
          expect(children(m_module, :body).size).to eq(1)

          expect(m_module_scope[:kind]).to eq(:scope)
          expect(m_module_scope[:line]).to eql(11)
          expect(m_module_scope[:fields].compact).to be_empty
          expect(populated_blocks(m_module_scope).keys).to contain_exactly(:variables, :body)
          expect(m_module_scope[:blocks][:variables][:reachable]).to be_nil
          expect(children(m_module_scope, :variables).size).to eq(1)

          expect(variable_definition_node6[:kind]).to eq(:variable_definition)
          expect(variable_definition_node6[:line]).to be_nil
          expect(variable_definition_node6[:fields].compact.size).to eq(2)
          expect(variable_definition_node6[:fields].fetch(:name)).to eq(:self)
          expect(variable_definition_node6[:fields].fetch(:type)).to eq(:"#<Class:M>")
          expect(populated_blocks(variable_definition_node6)).to be_empty
          expect(children(m_module_scope, :body).size).to eq(2)

          expect(v_method[:kind]).to eq(:method_definition)
          expect(v_method[:line]).to eql(12)
          expect(v_method[:fields].compact.size).to eq(4)
          expect(v_method[:fields].fetch(:name)).to eq(:v)
          expect(v_method[:fields].fetch(:kind)).to eq(:attr_reader)
          expect(v_method[:fields].fetch(:forwarding)).to be(false)
          expect(v_method[:fields].fetch(:return_variable)).to eql(return_value3.fetch(:id))
          expect(populated_blocks(v_method).keys).to contain_exactly(:body)
          expect(v_method[:blocks][:body][:reachable]).to be_nil
          expect(children(v_method, :body).size).to eq(1)

          expect(v_method_scope[:kind]).to eq(:scope)
          expect(v_method_scope[:line]).to eql(12)
          expect(v_method_scope[:fields].compact).to be_empty
          expect(populated_blocks(v_method_scope).keys).to contain_exactly(:variables, :body)
          expect(v_method_scope[:blocks][:variables][:reachable]).to be_nil
          expect(children(v_method_scope, :variables).size).to eq(2)

          expect(variable_definition_node7[:kind]).to eq(:variable_definition)
          expect(variable_definition_node7[:line]).to be_nil
          expect(variable_definition_node7[:fields].compact.size).to eq(2)
          expect(variable_definition_node7[:fields].fetch(:name)).to eq(:self)
          expect(variable_definition_node7[:fields].fetch(:type)).to eq(:Foo)
          expect(populated_blocks(variable_definition_node7)).to be_empty

          expect(return_value3[:kind]).to eq(:variable_definition)
          expect(return_value3[:line]).to be_nil
          expect(return_value3[:fields].compact.size).to eq(1)
          expect(return_value3[:fields].fetch(:type)).to eq(:Int32?)
          expect(populated_blocks(return_value3)).to be_empty
          expect(v_method_scope[:blocks][:body][:reachable]).to be_nil
          expect(children(v_method_scope, :body).size).to eq(1)

          expect(instance_variable_read_node[:kind]).to eq(:instance_variable_read)
          expect(instance_variable_read_node[:line]).to eql(12)
          expect(instance_variable_read_node[:fields].compact.size).to eq(2)
          expect(instance_variable_read_node[:fields].fetch(:name)).to eq(:@v)
          expect(instance_variable_read_node[:fields].fetch(:type)).to eq(:Int32?)
          expect(populated_blocks(instance_variable_read_node)).to be_empty

          expect(setv_method[:kind]).to eq(:method_definition)
          expect(setv_method[:line]).to eql(13)
          expect(setv_method[:fields].compact.size).to eq(4)
          expect(setv_method[:fields].fetch(:name)).to eq(:setv)
          expect(setv_method[:fields].fetch(:kind)).to eq(:def)
          expect(setv_method[:fields].fetch(:forwarding)).to be(false)
          expect(setv_method[:fields].fetch(:return_variable)).to eql(return_value4.fetch(:id))
          expect(populated_blocks(setv_method).keys).to contain_exactly(:body)
          expect(setv_method[:blocks][:body][:reachable]).to be_nil
          expect(children(setv_method, :body).size).to eq(1)

          expect(setv_method_scope[:kind]).to eq(:scope)
          expect(setv_method_scope[:line]).to eql(13)
          expect(setv_method_scope[:fields].compact).to be_empty
          expect(populated_blocks(setv_method_scope).keys).to contain_exactly(:variables, :body)
          expect(setv_method_scope[:blocks][:variables][:reachable]).to be_nil
          expect(children(setv_method_scope, :variables).size).to eq(2)

          expect(variable_definition_node8[:kind]).to eq(:variable_definition)
          expect(variable_definition_node8[:line]).to be_nil
          expect(variable_definition_node8[:fields].compact.size).to eq(2)
          expect(variable_definition_node8[:fields].fetch(:name)).to eq(:self)
          expect(variable_definition_node8[:fields].fetch(:type)).to eq(:Foo)
          expect(populated_blocks(variable_definition_node8)).to be_empty

          expect(return_value4[:kind]).to eq(:variable_definition)
          expect(return_value4[:line]).to be_nil
          expect(return_value4[:fields].compact.size).to eq(1)
          expect(return_value4[:fields].fetch(:type)).to eq(:Int32)
          expect(populated_blocks(return_value4)).to be_empty
          expect(setv_method_scope[:blocks][:body][:reachable]).to be_nil
          expect(children(setv_method_scope, :body).size).to eq(1)

          expect(write_node[:kind]).to eq(:write)
          expect(write_node[:line]).to eql(13)
          expect(write_node[:fields].compact).to be_empty
          expect(populated_blocks(write_node).keys).to contain_exactly(:target, :value)
          expect(write_node[:blocks][:target][:reachable]).to be_nil
          expect(children(write_node, :target).size).to eq(1)

          expect(instance_variable_target_node[:kind]).to eq(:instance_variable_target)
          expect(instance_variable_target_node[:line]).to eql(13)
          expect(instance_variable_target_node[:fields].compact.size).to eq(2)
          expect(instance_variable_target_node[:fields].fetch(:name)).to eq(:@v)
          expect(instance_variable_target_node[:fields].fetch(:type)).to eq(:Int32?)
          expect(populated_blocks(instance_variable_target_node)).to be_empty
          expect(write_node[:blocks][:value][:reachable]).to be_nil
          expect(children(write_node, :value).size).to eq(1)

          expect(integer_node[:kind]).to eq(:integer)
          expect(integer_node[:line]).to eql(13)
          expect(integer_node[:fields].compact.size).to eq(1)
          expect(integer_node[:fields].fetch(:value)).to eql(1)
          expect(populated_blocks(integer_node)).to be_empty

          expect(foo_class[:kind]).to eq(:class)
          expect(foo_class[:line]).to eql(15)
          expect(foo_class[:fields].compact.size).to eq(1)
          expect(foo_class[:fields].fetch(:ancestors)).to eq(%i[Foo M Object BasicObject])
          expect(populated_blocks(foo_class).keys).to contain_exactly(:constant_path, :body)
          expect(foo_class[:blocks][:constant_path][:reachable]).to be_nil
          expect(children(foo_class, :constant_path).size).to eq(1)

          expect(constant_read_node5[:kind]).to eq(:constant_read)
          expect(constant_read_node5[:line]).to eql(15)
          expect(constant_read_node5[:fields].compact.size).to eq(2)
          expect(constant_read_node5[:fields].fetch(:name)).to eq(:Foo)
          expect(constant_read_node5[:fields].fetch(:qualified)).to be(false)
          expect(populated_blocks(constant_read_node5)).to be_empty
          expect(children(foo_class, :body).size).to eq(1)

          expect(foo_class_scope[:kind]).to eq(:scope)
          expect(foo_class_scope[:line]).to eql(15)
          expect(foo_class_scope[:fields].compact).to be_empty
          expect(populated_blocks(foo_class_scope).keys).to contain_exactly(:variables, :body)
          expect(foo_class_scope[:blocks][:variables][:reachable]).to be_nil
          expect(children(foo_class_scope, :variables).size).to eq(1)

          expect(variable_definition_node9[:kind]).to eq(:variable_definition)
          expect(variable_definition_node9[:line]).to be_nil
          expect(variable_definition_node9[:fields].compact.size).to eq(2)
          expect(variable_definition_node9[:fields].fetch(:name)).to eq(:self)
          expect(variable_definition_node9[:fields].fetch(:type)).to eq(:"#<Class:Foo>")
          expect(populated_blocks(variable_definition_node9)).to be_empty
          expect(children(foo_class_scope, :body).size).to eq(4)

          expect(nil_node[:kind]).to eq(:nil)
          expect(nil_node[:line]).to eql(16)
          expect(nil_node[:fields].compact).to be_empty
          expect(populated_blocks(nil_node)).to be_empty

          expect(x_method[:kind]).to eq(:method_definition)
          expect(x_method[:line]).to eql(17)
          expect(x_method[:fields].compact.size).to eq(4)
          expect(x_method[:fields].fetch(:name)).to eq(:x)
          expect(x_method[:fields].fetch(:kind)).to eq(:attr_reader)
          expect(x_method[:fields].fetch(:forwarding)).to be(false)
          expect(x_method[:fields].fetch(:return_variable)).to eql(return_value5.fetch(:id))
          expect(populated_blocks(x_method).keys).to contain_exactly(:body)
          expect(x_method[:blocks][:body][:reachable]).to be_nil
          expect(children(x_method, :body).size).to eq(1)

          expect(x_method_scope[:kind]).to eq(:scope)
          expect(x_method_scope[:line]).to eql(17)
          expect(x_method_scope[:fields].compact).to be_empty
          expect(populated_blocks(x_method_scope).keys).to contain_exactly(:variables, :body)
          expect(x_method_scope[:blocks][:variables][:reachable]).to be_nil
          expect(children(x_method_scope, :variables).size).to eq(2)

          expect(variable_definition_node10[:kind]).to eq(:variable_definition)
          expect(variable_definition_node10[:line]).to be_nil
          expect(variable_definition_node10[:fields].compact.size).to eq(2)
          expect(variable_definition_node10[:fields].fetch(:name)).to eq(:self)
          expect(variable_definition_node10[:fields].fetch(:type)).to eq(:Foo)
          expect(populated_blocks(variable_definition_node10)).to be_empty

          expect(return_value5[:kind]).to eq(:variable_definition)
          expect(return_value5[:line]).to be_nil
          expect(return_value5[:fields].compact.size).to eq(1)
          expect(return_value5[:fields].fetch(:type)).to eq(:Int32?)
          expect(populated_blocks(return_value5)).to be_empty
          expect(x_method_scope[:blocks][:body][:reachable]).to be_nil
          expect(children(x_method_scope, :body).size).to eq(1)

          expect(instance_variable_read_node2[:kind]).to eq(:instance_variable_read)
          expect(instance_variable_read_node2[:line]).to eql(17)
          expect(instance_variable_read_node2[:fields].compact.size).to eq(2)
          expect(instance_variable_read_node2[:fields].fetch(:name)).to eq(:@x)
          expect(instance_variable_read_node2[:fields].fetch(:type)).to eq(:Int32?)
          expect(populated_blocks(instance_variable_read_node2)).to be_empty

          expect(x_method2[:kind]).to eq(:method_definition)
          expect(x_method2[:line]).to eql(17)
          expect(x_method2[:fields].compact.size).to eq(4)
          expect(x_method2[:fields].fetch(:name)).to eq(:x=)
          expect(x_method2[:fields].fetch(:kind)).to eq(:attr_writer)
          expect(x_method2[:fields].fetch(:forwarding)).to be(false)
          expect(x_method2[:fields].fetch(:return_variable)).to eql(return_value6.fetch(:id))
          expect(populated_blocks(x_method2).keys).to contain_exactly(:positional_parameters, :body)
          expect(x_method2[:blocks][:positional_parameters][:reachable]).to be_nil
          expect(children(x_method2, :positional_parameters).size).to eq(1)

          expect(parameter_node[:kind]).to eq(:parameter)
          expect(parameter_node[:line]).to eql(17)
          expect(parameter_node[:fields].compact.size).to eq(1)
          expect(parameter_node[:fields].fetch(:variable)).to eql(return_value7.fetch(:id))
          expect(populated_blocks(parameter_node)).to be_empty
          expect(children(x_method2, :body).size).to eq(1)

          expect(x_method2_scope[:kind]).to eq(:scope)
          expect(x_method2_scope[:line]).to eql(17)
          expect(x_method2_scope[:fields].compact).to be_empty
          expect(populated_blocks(x_method2_scope).keys).to contain_exactly(:variables, :body)
          expect(x_method2_scope[:blocks][:variables][:reachable]).to be_nil
          expect(children(x_method2_scope, :variables).size).to eq(3)

          expect(variable_definition_node11[:kind]).to eq(:variable_definition)
          expect(variable_definition_node11[:line]).to be_nil
          expect(variable_definition_node11[:fields].compact.size).to eq(2)
          expect(variable_definition_node11[:fields].fetch(:name)).to eq(:self)
          expect(variable_definition_node11[:fields].fetch(:type)).to eq(:Foo)
          expect(populated_blocks(variable_definition_node11)).to be_empty

          expect(return_value7[:kind]).to eq(:variable_definition)
          expect(return_value7[:line]).to be_nil
          expect(return_value7[:fields].compact.size).to eq(1)
          expect(return_value7[:fields].fetch(:type)).to eq(:Int32)
          expect(populated_blocks(return_value7)).to be_empty

          expect(return_value6[:kind]).to eq(:variable_definition)
          expect(return_value6[:line]).to be_nil
          expect(return_value6[:fields].compact.size).to eq(1)
          expect(return_value6[:fields].fetch(:type)).to eq(:Int32)
          expect(populated_blocks(return_value6)).to be_empty
          expect(x_method2_scope[:blocks][:body][:reachable]).to be_nil
          expect(children(x_method2_scope, :body).size).to eq(1)

          expect(write_node2[:kind]).to eq(:write)
          expect(write_node2[:line]).to eql(17)
          expect(write_node2[:fields].compact).to be_empty
          expect(populated_blocks(write_node2).keys).to contain_exactly(:target, :value)
          expect(write_node2[:blocks][:target][:reachable]).to be_nil
          expect(children(write_node2, :target).size).to eq(1)

          expect(instance_variable_target_node2[:kind]).to eq(:instance_variable_target)
          expect(instance_variable_target_node2[:line]).to eql(17)
          expect(instance_variable_target_node2[:fields].compact.size).to eq(2)
          expect(instance_variable_target_node2[:fields].fetch(:name)).to eq(:@x)
          expect(instance_variable_target_node2[:fields].fetch(:type)).to eq(:Int32?)
          expect(populated_blocks(instance_variable_target_node2)).to be_empty
          expect(write_node2[:blocks][:value][:reachable]).to be_nil
          expect(children(write_node2, :value).size).to eq(1)

          expect(local_variable_read_node[:kind]).to eq(:local_variable_read)
          expect(local_variable_read_node[:line]).to eql(17)
          expect(local_variable_read_node[:fields].compact.size).to eq(2)
          expect(local_variable_read_node[:fields].fetch(:variable)).to eql(return_value7.fetch(:id))
          expect(local_variable_read_node[:fields].fetch(:type)).to eq(:Int32)
          expect(populated_blocks(local_variable_read_node)).to be_empty

          expect(y_method[:kind]).to eq(:method_definition)
          expect(y_method[:line]).to eql(18)
          expect(y_method[:fields].compact.size).to eq(4)
          expect(y_method[:fields].fetch(:name)).to eq(:y)
          expect(y_method[:fields].fetch(:kind)).to eq(:attr_reader)
          expect(y_method[:fields].fetch(:forwarding)).to be(false)
          expect(y_method[:fields].fetch(:return_variable)).to eql(return_value8.fetch(:id))
          expect(populated_blocks(y_method).keys).to contain_exactly(:body)
          expect(y_method[:blocks][:body][:reachable]).to be_nil
          expect(children(y_method, :body).size).to eq(1)

          expect(y_method_scope[:kind]).to eq(:scope)
          expect(y_method_scope[:line]).to eql(18)
          expect(y_method_scope[:fields].compact).to be_empty
          expect(populated_blocks(y_method_scope).keys).to contain_exactly(:variables, :body)
          expect(y_method_scope[:blocks][:variables][:reachable]).to be_nil
          expect(children(y_method_scope, :variables).size).to eq(2)

          expect(variable_definition_node12[:kind]).to eq(:variable_definition)
          expect(variable_definition_node12[:line]).to be_nil
          expect(variable_definition_node12[:fields].compact.size).to eq(2)
          expect(variable_definition_node12[:fields].fetch(:name)).to eq(:self)
          expect(variable_definition_node12[:fields].fetch(:type)).to eq(:Foo)
          expect(populated_blocks(variable_definition_node12)).to be_empty

          expect(return_value8[:kind]).to eq(:variable_definition)
          expect(return_value8[:line]).to be_nil
          expect(return_value8[:fields].compact.size).to eq(1)
          expect(return_value8[:fields].fetch(:type)).to eq(:nil)
          expect(populated_blocks(return_value8)).to be_empty
          expect(y_method_scope[:blocks][:body][:reachable]).to be_nil
          expect(children(y_method_scope, :body).size).to eq(1)

          expect(instance_variable_read_node3[:kind]).to eq(:instance_variable_read)
          expect(instance_variable_read_node3[:line]).to eql(18)
          expect(instance_variable_read_node3[:fields].compact.size).to eq(2)
          expect(instance_variable_read_node3[:fields].fetch(:name)).to eq(:@y)
          expect(instance_variable_read_node3[:fields].fetch(:type)).to eq(:nil)
          expect(populated_blocks(instance_variable_read_node3)).to be_empty

          expect(write_f[:kind]).to eq(:write)
          expect(write_f[:line]).to eql(20)
          expect(write_f[:fields].compact).to be_empty
          expect(populated_blocks(write_f).keys).to contain_exactly(:target, :value)
          expect(write_f[:blocks][:target][:reachable]).to be_nil
          expect(children(write_f, :target).size).to eq(1)

          expect(local_variable_target_node[:kind]).to eq(:local_variable_target)
          expect(local_variable_target_node[:line]).to eql(20)
          expect(local_variable_target_node[:fields].compact.size).to eq(1)
          expect(local_variable_target_node[:fields].fetch(:variable)).to eql(f_definition.fetch(:id))
          expect(populated_blocks(local_variable_target_node)).to be_empty
          expect(children(write_f, :value).size).to eq(1)

          expect(call_node[:kind]).to eq(:call)
          expect(call_node[:line]).to eql(20)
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

          expect(constant_read_node6[:kind]).to eq(:constant_read)
          expect(constant_read_node6[:line]).to eql(20)
          expect(constant_read_node6[:fields].compact.size).to eq(4)
          expect(constant_read_node6[:fields].fetch(:name)).to eq(:Foo)
          expect(constant_read_node6[:fields].fetch(:qualified)).to be(false)
          expect(constant_read_node6[:fields].fetch(:type)).to eq(:"#<Class:Foo>")
          expect(constant_read_node6[:fields].fetch(:owners)).to match([:Object])
          expect(populated_blocks(constant_read_node6)).to be_empty

          expect(x_call[:kind]).to eq(:call)
          expect(x_call[:line]).to eql(21)
          expect(x_call[:fields].compact.size).to eq(6)
          expect(x_call[:fields].fetch(:name)).to eq(:x=)
          expect(x_call[:fields].fetch(:safe_navigation)).to be(false)
          expect(x_call[:fields].fetch(:forwarding)).to be(false)
          expect(x_call[:fields].fetch(:attribute_write)).to be(true)
          expect(x_call[:fields].fetch(:callee)).to eql(x_method2.fetch(:id))
          expect(x_call[:fields].fetch(:type)).to eq(:Int32)
          expect(populated_blocks(x_call).keys).to contain_exactly(:receiver, :arguments)
          expect(x_call[:blocks][:receiver][:reachable]).to be_nil
          expect(children(x_call, :receiver).size).to eq(1)

          expect(local_variable_read_node2[:kind]).to eq(:local_variable_read)
          expect(local_variable_read_node2[:line]).to eql(21)
          expect(local_variable_read_node2[:fields].compact.size).to eq(2)
          expect(local_variable_read_node2[:fields].fetch(:variable)).to eql(f_definition.fetch(:id))
          expect(local_variable_read_node2[:fields].fetch(:type)).to eq(:Foo)
          expect(populated_blocks(local_variable_read_node2)).to be_empty
          expect(x_call[:blocks][:arguments][:reachable]).to be_nil
          expect(children(x_call, :arguments).size).to eq(1)

          expect(argument_node[:kind]).to eq(:argument)
          expect(argument_node[:line]).to eql(21)
          expect(argument_node[:fields].compact.size).to eq(1)
          expect(argument_node[:fields].fetch(:parameter)).to eql(return_value7.fetch(:id))
          expect(populated_blocks(argument_node).keys).to contain_exactly(:value)
          expect(argument_node[:blocks][:value][:reachable]).to be_nil
          expect(children(argument_node, :value).size).to eq(1)

          expect(integer_node2[:kind]).to eq(:integer)
          expect(integer_node2[:line]).to eql(21)
          expect(integer_node2[:fields].compact.size).to eq(1)
          expect(integer_node2[:fields].fetch(:value)).to eql(1)
          expect(populated_blocks(integer_node2)).to be_empty

          expect(write_r[:kind]).to eq(:write)
          expect(write_r[:line]).to eql(22)
          expect(write_r[:fields].compact).to be_empty
          expect(populated_blocks(write_r).keys).to contain_exactly(:target, :value)
          expect(write_r[:blocks][:target][:reachable]).to be_nil
          expect(children(write_r, :target).size).to eq(1)

          expect(local_variable_target_node2[:kind]).to eq(:local_variable_target)
          expect(local_variable_target_node2[:line]).to eql(22)
          expect(local_variable_target_node2[:fields].compact.size).to eq(1)
          expect(local_variable_target_node2[:fields].fetch(:variable)).to eql(r_definition.fetch(:id))
          expect(populated_blocks(local_variable_target_node2)).to be_empty
          expect(write_r[:blocks][:value][:reachable]).to be_nil
          expect(children(write_r, :value).size).to eq(1)

          expect(call_node2[:kind]).to eq(:call)
          expect(call_node2[:line]).to eql(22)
          expect(call_node2[:fields].compact.size).to eq(6)
          expect(call_node2[:fields].fetch(:name)).to eq(:x)
          expect(call_node2[:fields].fetch(:safe_navigation)).to be(false)
          expect(call_node2[:fields].fetch(:forwarding)).to be(false)
          expect(call_node2[:fields].fetch(:attribute_write)).to be(false)
          expect(call_node2[:fields].fetch(:callee)).to eql(x_method.fetch(:id))
          expect(call_node2[:fields].fetch(:type)).to eq(:Int32?)
          expect(populated_blocks(call_node2).keys).to contain_exactly(:receiver)
          expect(call_node2[:blocks][:receiver][:reachable]).to be_nil
          expect(children(call_node2, :receiver).size).to eq(1)

          expect(local_variable_read_node3[:kind]).to eq(:local_variable_read)
          expect(local_variable_read_node3[:line]).to eql(22)
          expect(local_variable_read_node3[:fields].compact.size).to eq(2)
          expect(local_variable_read_node3[:fields].fetch(:variable)).to eql(f_definition.fetch(:id))
          expect(local_variable_read_node3[:fields].fetch(:type)).to eq(:Foo)
          expect(populated_blocks(local_variable_read_node3)).to be_empty

          expect(write_s[:kind]).to eq(:write)
          expect(write_s[:line]).to eql(23)
          expect(write_s[:fields].compact).to be_empty
          expect(populated_blocks(write_s).keys).to contain_exactly(:target, :value)
          expect(write_s[:blocks][:target][:reachable]).to be_nil
          expect(children(write_s, :target).size).to eq(1)

          expect(local_variable_target_node3[:kind]).to eq(:local_variable_target)
          expect(local_variable_target_node3[:line]).to eql(23)
          expect(local_variable_target_node3[:fields].compact.size).to eq(1)
          expect(local_variable_target_node3[:fields].fetch(:variable)).to eql(s_definition.fetch(:id))
          expect(populated_blocks(local_variable_target_node3)).to be_empty
          expect(write_s[:blocks][:value][:reachable]).to be_nil
          expect(children(write_s, :value).size).to eq(1)

          expect(call_node3[:kind]).to eq(:call)
          expect(call_node3[:line]).to eql(23)
          expect(call_node3[:fields].compact.size).to eq(6)
          expect(call_node3[:fields].fetch(:name)).to eq(:y)
          expect(call_node3[:fields].fetch(:safe_navigation)).to be(false)
          expect(call_node3[:fields].fetch(:forwarding)).to be(false)
          expect(call_node3[:fields].fetch(:attribute_write)).to be(false)
          expect(call_node3[:fields].fetch(:callee)).to eql(y_method.fetch(:id))
          expect(call_node3[:fields].fetch(:type)).to eq(:nil)
          expect(populated_blocks(call_node3).keys).to contain_exactly(:receiver)
          expect(call_node3[:blocks][:receiver][:reachable]).to be_nil
          expect(children(call_node3, :receiver).size).to eq(1)

          expect(local_variable_read_node4[:kind]).to eq(:local_variable_read)
          expect(local_variable_read_node4[:line]).to eql(23)
          expect(local_variable_read_node4[:fields].compact.size).to eq(2)
          expect(local_variable_read_node4[:fields].fetch(:variable)).to eql(f_definition.fetch(:id))
          expect(local_variable_read_node4[:fields].fetch(:type)).to eq(:Foo)
          expect(populated_blocks(local_variable_read_node4)).to be_empty

          expect(setv_call[:kind]).to eq(:call)
          expect(setv_call[:line]).to eql(24)
          expect(setv_call[:fields].compact.size).to eq(6)
          expect(setv_call[:fields].fetch(:name)).to eq(:setv)
          expect(setv_call[:fields].fetch(:safe_navigation)).to be(false)
          expect(setv_call[:fields].fetch(:forwarding)).to be(false)
          expect(setv_call[:fields].fetch(:attribute_write)).to be(false)
          expect(setv_call[:fields].fetch(:callee)).to eql(setv_method.fetch(:id))
          expect(setv_call[:fields].fetch(:type)).to eq(:Int32)
          expect(populated_blocks(setv_call).keys).to contain_exactly(:receiver)
          expect(setv_call[:blocks][:receiver][:reachable]).to be_nil
          expect(children(setv_call, :receiver).size).to eq(1)

          expect(local_variable_read_node5[:kind]).to eq(:local_variable_read)
          expect(local_variable_read_node5[:line]).to eql(24)
          expect(local_variable_read_node5[:fields].compact.size).to eq(2)
          expect(local_variable_read_node5[:fields].fetch(:variable)).to eql(f_definition.fetch(:id))
          expect(local_variable_read_node5[:fields].fetch(:type)).to eq(:Foo)
          expect(populated_blocks(local_variable_read_node5)).to be_empty

          expect(write_u[:kind]).to eq(:write)
          expect(write_u[:line]).to eql(25)
          expect(write_u[:fields].compact).to be_empty
          expect(populated_blocks(write_u).keys).to contain_exactly(:target, :value)
          expect(write_u[:blocks][:target][:reachable]).to be_nil
          expect(children(write_u, :target).size).to eq(1)

          expect(local_variable_target_node4[:kind]).to eq(:local_variable_target)
          expect(local_variable_target_node4[:line]).to eql(25)
          expect(local_variable_target_node4[:fields].compact.size).to eq(1)
          expect(local_variable_target_node4[:fields].fetch(:variable)).to eql(u_definition.fetch(:id))
          expect(populated_blocks(local_variable_target_node4)).to be_empty
          expect(write_u[:blocks][:value][:reachable]).to be_nil
          expect(children(write_u, :value).size).to eq(1)

          expect(call_node4[:kind]).to eq(:call)
          expect(call_node4[:line]).to eql(25)
          expect(call_node4[:fields].compact.size).to eq(6)
          expect(call_node4[:fields].fetch(:name)).to eq(:v)
          expect(call_node4[:fields].fetch(:safe_navigation)).to be(false)
          expect(call_node4[:fields].fetch(:forwarding)).to be(false)
          expect(call_node4[:fields].fetch(:attribute_write)).to be(false)
          expect(call_node4[:fields].fetch(:callee)).to eql(v_method.fetch(:id))
          expect(call_node4[:fields].fetch(:type)).to eq(:Int32?)
          expect(populated_blocks(call_node4).keys).to contain_exactly(:receiver)
          expect(call_node4[:blocks][:receiver][:reachable]).to be_nil
          expect(children(call_node4, :receiver).size).to eq(1)

          expect(local_variable_read_node6[:kind]).to eq(:local_variable_read)
          expect(local_variable_read_node6[:line]).to eql(25)
          expect(local_variable_read_node6[:fields].compact.size).to eq(2)
          expect(local_variable_read_node6[:fields].fetch(:variable)).to eql(f_definition.fetch(:id))
          expect(local_variable_read_node6[:fields].fetch(:type)).to eq(:Foo)
          expect(populated_blocks(local_variable_read_node6)).to be_empty
        end
      end

      context "with a class variable that a class body, its methods and its singleton class body assign and read" do
        let(:source) { <<~RUBY }
          #{class_new_prelude}class Integer
            def +(o) = o
          end
          class Foo
            @@a = 1
            def self.a = @@a
            def get = @@a
            def self.inc = (@@a += 1)
            class << self
              @@s = 1.5
              def s = @@s
            end
          end
          x = Foo.a
          y = Foo.new.get
          Foo.inc
          z = Foo.s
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
        let(:integer_class) { statements.fetch(3) }
        let(:integer_class_scope) { children(integer_class, :body).fetch(0) }
        let(:operator_method) { children(integer_class_scope, :body).fetch(0) }
        let(:operator_method_scope) { children(operator_method, :body).fetch(0) }
        let(:return_value3) { children(operator_method_scope, :variables).fetch(2) }
        let(:o_definition) { children(operator_method_scope, :variables).fetch(1) }
        let(:foo_class) { statements.fetch(4) }
        let(:foo_class_scope) { children(foo_class, :body).fetch(0) }
        let(:a_method) { children(foo_class_scope, :body).fetch(1) }
        let(:a_method_scope) { children(a_method, :body).fetch(0) }
        let(:return_value4) { children(a_method_scope, :variables).fetch(1) }
        let(:self_definition2) { children(foo_class_scope, :variables).fetch(0) }
        let(:get_method) { children(foo_class_scope, :body).fetch(2) }
        let(:get_method_scope) { children(get_method, :body).fetch(0) }
        let(:return_value5) { children(get_method_scope, :variables).fetch(1) }
        let(:inc_method) { children(foo_class_scope, :body).fetch(3) }
        let(:inc_method_scope) { children(inc_method, :body).fetch(0) }
        let(:return_value6) { children(inc_method_scope, :variables).fetch(1) }
        let(:singleton_class_node) { children(foo_class_scope, :body).fetch(4) }
        let(:singleton_class_scope) { children(singleton_class_node, :body).fetch(0) }
        let(:s_method) { children(singleton_class_scope, :body).fetch(1) }
        let(:s_method_scope) { children(s_method, :body).fetch(0) }
        let(:return_value7) { children(s_method_scope, :variables).fetch(1) }
        let(:x_definition) { variable_definitions.fetch(1) }
        let(:y_definition) { variable_definitions.fetch(2) }
        let(:z_definition) { variable_definitions.fetch(3) }
        let(:object_class) { statements.fetch(1) }
        let(:assignment) { children(foo_class_scope, :body).fetch(0) }
        let(:assignment2) { children(inc_method_scope, :body).fetch(0) }
        let(:operator_call) { children(assignment2, :value).fetch(0) }
        let(:assignment3) { children(singleton_class_scope, :body).fetch(0) }
        let(:write_x) { statements.fetch(5) }
        let(:write_y) { statements.fetch(6) }
        let(:get_call) { children(write_y, :value).fetch(0) }
        let(:inc_call) { statements.fetch(7) }
        let(:write_z) { statements.fetch(8) }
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
        let(:constant_read_node4) { children(integer_class, :constant_path).fetch(0) }
        let(:variable_definition_node6) { children(integer_class_scope, :variables).fetch(0) }
        let(:parameter_node) { children(operator_method, :positional_parameters).fetch(0) }
        let(:variable_definition_node7) { children(operator_method_scope, :variables).fetch(0) }
        let(:local_variable_read_node) { children(operator_method_scope, :body).fetch(0) }
        let(:constant_read_node5) { children(foo_class, :constant_path).fetch(0) }
        let(:class_variable_target_node) { children(assignment, :target).fetch(0) }
        let(:integer_node) { children(assignment, :value).fetch(0) }
        let(:local_variable_read_node2) { children(a_method, :receiver).fetch(0) }
        let(:variable_definition_node8) { children(a_method_scope, :variables).fetch(0) }
        let(:class_variable_read_node) { children(a_method_scope, :body).fetch(0) }
        let(:variable_definition_node9) { children(get_method_scope, :variables).fetch(0) }
        let(:class_variable_read_node2) { children(get_method_scope, :body).fetch(0) }
        let(:local_variable_read_node3) { children(inc_method, :receiver).fetch(0) }
        let(:variable_definition_node10) { children(inc_method_scope, :variables).fetch(0) }
        let(:class_variable_target_node2) { children(assignment2, :target).fetch(0) }
        let(:class_variable_read_node3) { children(operator_call, :receiver).fetch(0) }
        let(:argument_node) { children(operator_call, :arguments).fetch(0) }
        let(:integer_node2) { children(argument_node, :value).fetch(0) }
        let(:local_variable_read_node4) { children(singleton_class_node, :expression).fetch(0) }
        let(:variable_definition_node11) { children(singleton_class_scope, :variables).fetch(0) }
        let(:class_variable_target_node3) { children(assignment3, :target).fetch(0) }
        let(:float_node) { children(assignment3, :value).fetch(0) }
        let(:variable_definition_node12) { children(s_method_scope, :variables).fetch(0) }
        let(:class_variable_read_node4) { children(s_method_scope, :body).fetch(0) }
        let(:local_variable_target_node) { children(write_x, :target).fetch(0) }
        let(:call_node) { children(write_x, :value).fetch(0) }
        let(:constant_read_node6) { children(call_node, :receiver).fetch(0) }
        let(:local_variable_target_node2) { children(write_y, :target).fetch(0) }
        let(:call_node2) { children(get_call, :receiver).fetch(0) }
        let(:constant_read_node7) { children(call_node2, :receiver).fetch(0) }
        let(:constant_read_node8) { children(inc_call, :receiver).fetch(0) }
        let(:local_variable_target_node3) { children(write_z, :target).fetch(0) }
        let(:call_node3) { children(write_z, :value).fetch(0) }
        let(:constant_read_node9) { children(call_node3, :receiver).fetch(0) }

        it do # rubocop:disable Metrics/BlockLength
          expect(variable_definitions.size).to eq(4)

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

          expect(y_definition[:kind]).to eq(:variable_definition)
          expect(y_definition[:line]).to be_nil
          expect(y_definition[:fields].compact.size).to eq(2)
          expect(y_definition[:fields].fetch(:name)).to eq(:y)
          expect(y_definition[:fields].fetch(:type)).to eq(:Int32)
          expect(populated_blocks(y_definition)).to be_empty

          expect(z_definition[:kind]).to eq(:variable_definition)
          expect(z_definition[:line]).to be_nil
          expect(z_definition[:fields].compact.size).to eq(2)
          expect(z_definition[:fields].fetch(:name)).to eq(:z)
          expect(z_definition[:fields].fetch(:type)).to eq(:Float)
          expect(populated_blocks(z_definition)).to be_empty
          expect(statements.size).to eq(9)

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
          expect(variable_definition_node2[:fields].fetch(:type)).to eq(:Foo)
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

          expect(integer_class[:kind]).to eq(:class)
          expect(integer_class[:line]).to eql(11)
          expect(integer_class[:fields].compact.size).to eq(1)
          expect(integer_class[:fields].fetch(:ancestors)).to eq(%i[Integer Object BasicObject])
          expect(populated_blocks(integer_class).keys).to contain_exactly(:constant_path, :body)
          expect(integer_class[:blocks][:constant_path][:reachable]).to be_nil
          expect(children(integer_class, :constant_path).size).to eq(1)

          expect(constant_read_node4[:kind]).to eq(:constant_read)
          expect(constant_read_node4[:line]).to eql(11)
          expect(constant_read_node4[:fields].compact.size).to eq(2)
          expect(constant_read_node4[:fields].fetch(:name)).to eq(:Integer)
          expect(constant_read_node4[:fields].fetch(:qualified)).to be(false)
          expect(populated_blocks(constant_read_node4)).to be_empty
          expect(children(integer_class, :body).size).to eq(1)

          expect(integer_class_scope[:kind]).to eq(:scope)
          expect(integer_class_scope[:line]).to eql(11)
          expect(integer_class_scope[:fields].compact).to be_empty
          expect(populated_blocks(integer_class_scope).keys).to contain_exactly(:variables, :body)
          expect(integer_class_scope[:blocks][:variables][:reachable]).to be_nil
          expect(children(integer_class_scope, :variables).size).to eq(1)

          expect(variable_definition_node6[:kind]).to eq(:variable_definition)
          expect(variable_definition_node6[:line]).to be_nil
          expect(variable_definition_node6[:fields].compact.size).to eq(2)
          expect(variable_definition_node6[:fields].fetch(:name)).to eq(:self)
          expect(variable_definition_node6[:fields].fetch(:type)).to eq(:"#<Class:Integer>")
          expect(populated_blocks(variable_definition_node6)).to be_empty
          expect(children(integer_class_scope, :body).size).to eq(1)

          expect(operator_method[:kind]).to eq(:method_definition)
          expect(operator_method[:line]).to eql(12)
          expect(operator_method[:fields].compact.size).to eq(4)
          expect(operator_method[:fields].fetch(:name)).to eq(:+)
          expect(operator_method[:fields].fetch(:kind)).to eq(:def)
          expect(operator_method[:fields].fetch(:forwarding)).to be(false)
          expect(operator_method[:fields].fetch(:return_variable)).to eql(return_value3.fetch(:id))
          expect(populated_blocks(operator_method).keys).to contain_exactly(:positional_parameters, :body)
          expect(operator_method[:blocks][:positional_parameters][:reachable]).to be_nil
          expect(children(operator_method, :positional_parameters).size).to eq(1)

          expect(parameter_node[:kind]).to eq(:parameter)
          expect(parameter_node[:line]).to eql(12)
          expect(parameter_node[:fields].compact.size).to eq(1)
          expect(parameter_node[:fields].fetch(:variable)).to eql(o_definition.fetch(:id))
          expect(populated_blocks(parameter_node)).to be_empty
          expect(operator_method[:blocks][:body][:reachable]).to be_nil
          expect(children(operator_method, :body).size).to eq(1)

          expect(operator_method_scope[:kind]).to eq(:scope)
          expect(operator_method_scope[:line]).to eql(12)
          expect(operator_method_scope[:fields].compact).to be_empty
          expect(populated_blocks(operator_method_scope).keys).to contain_exactly(:variables, :body)
          expect(operator_method_scope[:blocks][:variables][:reachable]).to be_nil
          expect(children(operator_method_scope, :variables).size).to eq(3)

          expect(variable_definition_node7[:kind]).to eq(:variable_definition)
          expect(variable_definition_node7[:line]).to be_nil
          expect(variable_definition_node7[:fields].compact.size).to eq(2)
          expect(variable_definition_node7[:fields].fetch(:name)).to eq(:self)
          expect(variable_definition_node7[:fields].fetch(:type)).to eq(:Int32)
          expect(populated_blocks(variable_definition_node7)).to be_empty

          expect(o_definition[:kind]).to eq(:variable_definition)
          expect(o_definition[:line]).to be_nil
          expect(o_definition[:fields].compact.size).to eq(2)
          expect(o_definition[:fields].fetch(:name)).to eq(:o)
          expect(o_definition[:fields].fetch(:type)).to eq(:Int32)
          expect(populated_blocks(o_definition)).to be_empty

          expect(return_value3[:kind]).to eq(:variable_definition)
          expect(return_value3[:line]).to be_nil
          expect(return_value3[:fields].compact.size).to eq(1)
          expect(return_value3[:fields].fetch(:type)).to eq(:Int32)
          expect(populated_blocks(return_value3)).to be_empty
          expect(operator_method_scope[:blocks][:body][:reachable]).to be_nil
          expect(children(operator_method_scope, :body).size).to eq(1)

          expect(local_variable_read_node[:kind]).to eq(:local_variable_read)
          expect(local_variable_read_node[:line]).to eql(12)
          expect(local_variable_read_node[:fields].compact.size).to eq(2)
          expect(local_variable_read_node[:fields].fetch(:variable)).to eql(o_definition.fetch(:id))
          expect(local_variable_read_node[:fields].fetch(:type)).to eq(:Int32)
          expect(populated_blocks(local_variable_read_node)).to be_empty

          expect(foo_class[:kind]).to eq(:class)
          expect(foo_class[:line]).to eql(14)
          expect(foo_class[:fields].compact.size).to eq(1)
          expect(foo_class[:fields].fetch(:ancestors)).to eq(%i[Foo Object BasicObject])
          expect(populated_blocks(foo_class).keys).to contain_exactly(:constant_path, :body)
          expect(foo_class[:blocks][:constant_path][:reachable]).to be_nil
          expect(children(foo_class, :constant_path).size).to eq(1)

          expect(constant_read_node5[:kind]).to eq(:constant_read)
          expect(constant_read_node5[:line]).to eql(14)
          expect(constant_read_node5[:fields].compact.size).to eq(2)
          expect(constant_read_node5[:fields].fetch(:name)).to eq(:Foo)
          expect(constant_read_node5[:fields].fetch(:qualified)).to be(false)
          expect(populated_blocks(constant_read_node5)).to be_empty
          expect(children(foo_class, :body).size).to eq(1)

          expect(foo_class_scope[:kind]).to eq(:scope)
          expect(foo_class_scope[:line]).to eql(14)
          expect(foo_class_scope[:fields].compact).to be_empty
          expect(populated_blocks(foo_class_scope).keys).to contain_exactly(:variables, :body)
          expect(foo_class_scope[:blocks][:variables][:reachable]).to be_nil
          expect(children(foo_class_scope, :variables).size).to eq(1)

          expect(self_definition2[:kind]).to eq(:variable_definition)
          expect(self_definition2[:line]).to be_nil
          expect(self_definition2[:fields].compact.size).to eq(2)
          expect(self_definition2[:fields].fetch(:name)).to eq(:self)
          expect(self_definition2[:fields].fetch(:type)).to eq(:"#<Class:Foo>")
          expect(populated_blocks(self_definition2)).to be_empty
          expect(children(foo_class_scope, :body).size).to eq(5)

          expect(assignment[:kind]).to eq(:write)
          expect(assignment[:line]).to eql(15)
          expect(assignment[:fields].compact).to be_empty
          expect(populated_blocks(assignment).keys).to contain_exactly(:target, :value)
          expect(assignment[:blocks][:target][:reachable]).to be_nil
          expect(children(assignment, :target).size).to eq(1)

          expect(class_variable_target_node[:kind]).to eq(:class_variable_target)
          expect(class_variable_target_node[:line]).to eql(15)
          expect(class_variable_target_node[:fields].compact.size).to eq(3)
          expect(class_variable_target_node[:fields].fetch(:name)).to eq(:@@a)
          expect(class_variable_target_node[:fields].fetch(:type)).to eq(:Int32)
          expect(class_variable_target_node[:fields].fetch(:owners)).to match([:Foo])
          expect(populated_blocks(class_variable_target_node)).to be_empty
          expect(assignment[:blocks][:value][:reachable]).to be_nil
          expect(children(assignment, :value).size).to eq(1)

          expect(integer_node[:kind]).to eq(:integer)
          expect(integer_node[:line]).to eql(15)
          expect(integer_node[:fields].compact.size).to eq(1)
          expect(integer_node[:fields].fetch(:value)).to eql(1)
          expect(populated_blocks(integer_node)).to be_empty

          expect(a_method[:kind]).to eq(:method_definition)
          expect(a_method[:line]).to eql(16)
          expect(a_method[:fields].compact.size).to eq(4)
          expect(a_method[:fields].fetch(:name)).to eq(:a)
          expect(a_method[:fields].fetch(:kind)).to eq(:def)
          expect(a_method[:fields].fetch(:forwarding)).to be(false)
          expect(a_method[:fields].fetch(:return_variable)).to eql(return_value4.fetch(:id))
          expect(populated_blocks(a_method).keys).to contain_exactly(:receiver, :body)
          expect(a_method[:blocks][:receiver][:reachable]).to be_nil
          expect(children(a_method, :receiver).size).to eq(1)

          expect(local_variable_read_node2[:kind]).to eq(:local_variable_read)
          expect(local_variable_read_node2[:line]).to eql(16)
          expect(local_variable_read_node2[:fields].compact.size).to eq(1)
          expect(local_variable_read_node2[:fields].fetch(:variable)).to eql(self_definition2.fetch(:id))
          expect(populated_blocks(local_variable_read_node2)).to be_empty
          expect(a_method[:blocks][:body][:reachable]).to be_nil
          expect(children(a_method, :body).size).to eq(1)

          expect(a_method_scope[:kind]).to eq(:scope)
          expect(a_method_scope[:line]).to eql(16)
          expect(a_method_scope[:fields].compact).to be_empty
          expect(populated_blocks(a_method_scope).keys).to contain_exactly(:variables, :body)
          expect(a_method_scope[:blocks][:variables][:reachable]).to be_nil
          expect(children(a_method_scope, :variables).size).to eq(2)

          expect(variable_definition_node8[:kind]).to eq(:variable_definition)
          expect(variable_definition_node8[:line]).to be_nil
          expect(variable_definition_node8[:fields].compact.size).to eq(2)
          expect(variable_definition_node8[:fields].fetch(:name)).to eq(:self)
          expect(variable_definition_node8[:fields].fetch(:type)).to eq(:"#<Class:Foo>")
          expect(populated_blocks(variable_definition_node8)).to be_empty

          expect(return_value4[:kind]).to eq(:variable_definition)
          expect(return_value4[:line]).to be_nil
          expect(return_value4[:fields].compact.size).to eq(1)
          expect(return_value4[:fields].fetch(:type)).to eq(:Int32)
          expect(populated_blocks(return_value4)).to be_empty
          expect(a_method_scope[:blocks][:body][:reachable]).to be_nil
          expect(children(a_method_scope, :body).size).to eq(1)

          expect(class_variable_read_node[:kind]).to eq(:class_variable_read)
          expect(class_variable_read_node[:line]).to eql(16)
          expect(class_variable_read_node[:fields].compact.size).to eq(3)
          expect(class_variable_read_node[:fields].fetch(:name)).to eq(:@@a)
          expect(class_variable_read_node[:fields].fetch(:type)).to eq(:Int32)
          expect(class_variable_read_node[:fields].fetch(:owners)).to match([:Foo])
          expect(populated_blocks(class_variable_read_node)).to be_empty

          expect(get_method[:kind]).to eq(:method_definition)
          expect(get_method[:line]).to eql(17)
          expect(get_method[:fields].compact.size).to eq(4)
          expect(get_method[:fields].fetch(:name)).to eq(:get)
          expect(get_method[:fields].fetch(:kind)).to eq(:def)
          expect(get_method[:fields].fetch(:forwarding)).to be(false)
          expect(get_method[:fields].fetch(:return_variable)).to eql(return_value5.fetch(:id))
          expect(populated_blocks(get_method).keys).to contain_exactly(:body)
          expect(get_method[:blocks][:body][:reachable]).to be_nil
          expect(children(get_method, :body).size).to eq(1)

          expect(get_method_scope[:kind]).to eq(:scope)
          expect(get_method_scope[:line]).to eql(17)
          expect(get_method_scope[:fields].compact).to be_empty
          expect(populated_blocks(get_method_scope).keys).to contain_exactly(:variables, :body)
          expect(get_method_scope[:blocks][:variables][:reachable]).to be_nil
          expect(children(get_method_scope, :variables).size).to eq(2)

          expect(variable_definition_node9[:kind]).to eq(:variable_definition)
          expect(variable_definition_node9[:line]).to be_nil
          expect(variable_definition_node9[:fields].compact.size).to eq(2)
          expect(variable_definition_node9[:fields].fetch(:name)).to eq(:self)
          expect(variable_definition_node9[:fields].fetch(:type)).to eq(:Foo)
          expect(populated_blocks(variable_definition_node9)).to be_empty

          expect(return_value5[:kind]).to eq(:variable_definition)
          expect(return_value5[:line]).to be_nil
          expect(return_value5[:fields].compact.size).to eq(1)
          expect(return_value5[:fields].fetch(:type)).to eq(:Int32)
          expect(populated_blocks(return_value5)).to be_empty
          expect(get_method_scope[:blocks][:body][:reachable]).to be_nil
          expect(children(get_method_scope, :body).size).to eq(1)

          expect(class_variable_read_node2[:kind]).to eq(:class_variable_read)
          expect(class_variable_read_node2[:line]).to eql(17)
          expect(class_variable_read_node2[:fields].compact.size).to eq(3)
          expect(class_variable_read_node2[:fields].fetch(:name)).to eq(:@@a)
          expect(class_variable_read_node2[:fields].fetch(:type)).to eq(:Int32)
          expect(class_variable_read_node2[:fields].fetch(:owners)).to match([:Foo])
          expect(populated_blocks(class_variable_read_node2)).to be_empty

          expect(inc_method[:kind]).to eq(:method_definition)
          expect(inc_method[:line]).to eql(18)
          expect(inc_method[:fields].compact.size).to eq(4)
          expect(inc_method[:fields].fetch(:name)).to eq(:inc)
          expect(inc_method[:fields].fetch(:kind)).to eq(:def)
          expect(inc_method[:fields].fetch(:forwarding)).to be(false)
          expect(inc_method[:fields].fetch(:return_variable)).to eql(return_value6.fetch(:id))
          expect(populated_blocks(inc_method).keys).to contain_exactly(:receiver, :body)
          expect(inc_method[:blocks][:receiver][:reachable]).to be_nil
          expect(children(inc_method, :receiver).size).to eq(1)

          expect(local_variable_read_node3[:kind]).to eq(:local_variable_read)
          expect(local_variable_read_node3[:line]).to eql(18)
          expect(local_variable_read_node3[:fields].compact.size).to eq(1)
          expect(local_variable_read_node3[:fields].fetch(:variable)).to eql(self_definition2.fetch(:id))
          expect(populated_blocks(local_variable_read_node3)).to be_empty
          expect(children(inc_method, :body).size).to eq(1)

          expect(inc_method_scope[:kind]).to eq(:scope)
          expect(inc_method_scope[:line]).to eql(18)
          expect(inc_method_scope[:fields].compact).to be_empty
          expect(populated_blocks(inc_method_scope).keys).to contain_exactly(:variables, :body)
          expect(inc_method_scope[:blocks][:variables][:reachable]).to be_nil
          expect(children(inc_method_scope, :variables).size).to eq(2)

          expect(variable_definition_node10[:kind]).to eq(:variable_definition)
          expect(variable_definition_node10[:line]).to be_nil
          expect(variable_definition_node10[:fields].compact.size).to eq(2)
          expect(variable_definition_node10[:fields].fetch(:name)).to eq(:self)
          expect(variable_definition_node10[:fields].fetch(:type)).to eq(:"#<Class:Foo>")
          expect(populated_blocks(variable_definition_node10)).to be_empty

          expect(return_value6[:kind]).to eq(:variable_definition)
          expect(return_value6[:line]).to be_nil
          expect(return_value6[:fields].compact.size).to eq(1)
          expect(return_value6[:fields].fetch(:type)).to eq(:Int32)
          expect(populated_blocks(return_value6)).to be_empty
          expect(children(inc_method_scope, :body).size).to eq(1)

          expect(assignment2[:kind]).to eq(:write)
          expect(assignment2[:line]).to eql(18)
          expect(assignment2[:fields].compact).to be_empty
          expect(populated_blocks(assignment2).keys).to contain_exactly(:target, :value)
          expect(assignment2[:blocks][:target][:reachable]).to be_nil
          expect(children(assignment2, :target).size).to eq(1)

          expect(class_variable_target_node2[:kind]).to eq(:class_variable_target)
          expect(class_variable_target_node2[:line]).to eql(18)
          expect(class_variable_target_node2[:fields].compact.size).to eq(3)
          expect(class_variable_target_node2[:fields].fetch(:name)).to eq(:@@a)
          expect(class_variable_target_node2[:fields].fetch(:type)).to eq(:Int32)
          expect(class_variable_target_node2[:fields].fetch(:owners)).to match([:Foo])
          expect(populated_blocks(class_variable_target_node2)).to be_empty
          expect(children(assignment2, :value).size).to eq(1)

          expect(operator_call[:kind]).to eq(:call)
          expect(operator_call[:line]).to eql(18)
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

          expect(class_variable_read_node3[:kind]).to eq(:class_variable_read)
          expect(class_variable_read_node3[:line]).to eql(18)
          expect(class_variable_read_node3[:fields].compact.size).to eq(3)
          expect(class_variable_read_node3[:fields].fetch(:name)).to eq(:@@a)
          expect(class_variable_read_node3[:fields].fetch(:type)).to eq(:Int32)
          expect(class_variable_read_node3[:fields].fetch(:owners)).to match([:Foo])
          expect(populated_blocks(class_variable_read_node3)).to be_empty
          expect(operator_call[:blocks][:arguments][:reachable]).to be_nil
          expect(children(operator_call, :arguments).size).to eq(1)

          expect(argument_node[:kind]).to eq(:argument)
          expect(argument_node[:line]).to eql(18)
          expect(argument_node[:fields].compact.size).to eq(1)
          expect(argument_node[:fields].fetch(:parameter)).to eql(o_definition.fetch(:id))
          expect(populated_blocks(argument_node).keys).to contain_exactly(:value)
          expect(argument_node[:blocks][:value][:reachable]).to be_nil
          expect(children(argument_node, :value).size).to eq(1)

          expect(integer_node2[:kind]).to eq(:integer)
          expect(integer_node2[:line]).to eql(18)
          expect(integer_node2[:fields].compact.size).to eq(1)
          expect(integer_node2[:fields].fetch(:value)).to eql(1)
          expect(populated_blocks(integer_node2)).to be_empty

          expect(singleton_class_node[:kind]).to eq(:singleton_class)
          expect(singleton_class_node[:line]).to eql(19)
          expect(singleton_class_node[:fields].compact).to be_empty
          expect(populated_blocks(singleton_class_node).keys).to contain_exactly(:expression, :body)
          expect(singleton_class_node[:blocks][:expression][:reachable]).to be_nil
          expect(children(singleton_class_node, :expression).size).to eq(1)

          expect(local_variable_read_node4[:kind]).to eq(:local_variable_read)
          expect(local_variable_read_node4[:line]).to eql(19)
          expect(local_variable_read_node4[:fields].compact.size).to eq(1)
          expect(local_variable_read_node4[:fields].fetch(:variable)).to eql(self_definition2.fetch(:id))
          expect(populated_blocks(local_variable_read_node4)).to be_empty
          expect(children(singleton_class_node, :body).size).to eq(1)

          expect(singleton_class_scope[:kind]).to eq(:scope)
          expect(singleton_class_scope[:line]).to eql(19)
          expect(singleton_class_scope[:fields].compact).to be_empty
          expect(populated_blocks(singleton_class_scope).keys).to contain_exactly(:variables, :body)
          expect(singleton_class_scope[:blocks][:variables][:reachable]).to be_nil
          expect(children(singleton_class_scope, :variables).size).to eq(1)

          expect(variable_definition_node11[:kind]).to eq(:variable_definition)
          expect(variable_definition_node11[:line]).to be_nil
          expect(variable_definition_node11[:fields].compact.size).to eq(2)
          expect(variable_definition_node11[:fields].fetch(:name)).to eq(:self)
          expect(variable_definition_node11[:fields].fetch(:type)).to eq(:"#<Class:#<Class:Foo>>")
          expect(populated_blocks(variable_definition_node11)).to be_empty
          expect(children(singleton_class_scope, :body).size).to eq(2)

          expect(assignment3[:kind]).to eq(:write)
          expect(assignment3[:line]).to eql(20)
          expect(assignment3[:fields].compact).to be_empty
          expect(populated_blocks(assignment3).keys).to contain_exactly(:target, :value)
          expect(assignment3[:blocks][:target][:reachable]).to be_nil
          expect(children(assignment3, :target).size).to eq(1)

          expect(class_variable_target_node3[:kind]).to eq(:class_variable_target)
          expect(class_variable_target_node3[:line]).to eql(20)
          expect(class_variable_target_node3[:fields].compact.size).to eq(3)
          expect(class_variable_target_node3[:fields].fetch(:name)).to eq(:@@s)
          expect(class_variable_target_node3[:fields].fetch(:type)).to eq(:Float)
          expect(class_variable_target_node3[:fields].fetch(:owners)).to match([:Foo])
          expect(populated_blocks(class_variable_target_node3)).to be_empty
          expect(assignment3[:blocks][:value][:reachable]).to be_nil
          expect(children(assignment3, :value).size).to eq(1)

          expect(float_node[:kind]).to eq(:float)
          expect(float_node[:line]).to eql(20)
          expect(float_node[:fields].compact.size).to eq(1)
          expect(float_node[:fields].fetch(:value)).to eq("1.5")
          expect(populated_blocks(float_node)).to be_empty

          expect(s_method[:kind]).to eq(:method_definition)
          expect(s_method[:line]).to eql(21)
          expect(s_method[:fields].compact.size).to eq(4)
          expect(s_method[:fields].fetch(:name)).to eq(:s)
          expect(s_method[:fields].fetch(:kind)).to eq(:def)
          expect(s_method[:fields].fetch(:forwarding)).to be(false)
          expect(s_method[:fields].fetch(:return_variable)).to eql(return_value7.fetch(:id))
          expect(populated_blocks(s_method).keys).to contain_exactly(:body)
          expect(s_method[:blocks][:body][:reachable]).to be_nil
          expect(children(s_method, :body).size).to eq(1)

          expect(s_method_scope[:kind]).to eq(:scope)
          expect(s_method_scope[:line]).to eql(21)
          expect(s_method_scope[:fields].compact).to be_empty
          expect(populated_blocks(s_method_scope).keys).to contain_exactly(:variables, :body)
          expect(s_method_scope[:blocks][:variables][:reachable]).to be_nil
          expect(children(s_method_scope, :variables).size).to eq(2)

          expect(variable_definition_node12[:kind]).to eq(:variable_definition)
          expect(variable_definition_node12[:line]).to be_nil
          expect(variable_definition_node12[:fields].compact.size).to eq(2)
          expect(variable_definition_node12[:fields].fetch(:name)).to eq(:self)
          expect(variable_definition_node12[:fields].fetch(:type)).to eq(:"#<Class:Foo>")
          expect(populated_blocks(variable_definition_node12)).to be_empty

          expect(return_value7[:kind]).to eq(:variable_definition)
          expect(return_value7[:line]).to be_nil
          expect(return_value7[:fields].compact.size).to eq(1)
          expect(return_value7[:fields].fetch(:type)).to eq(:Float)
          expect(populated_blocks(return_value7)).to be_empty
          expect(s_method_scope[:blocks][:body][:reachable]).to be_nil
          expect(children(s_method_scope, :body).size).to eq(1)

          expect(class_variable_read_node4[:kind]).to eq(:class_variable_read)
          expect(class_variable_read_node4[:line]).to eql(21)
          expect(class_variable_read_node4[:fields].compact.size).to eq(3)
          expect(class_variable_read_node4[:fields].fetch(:name)).to eq(:@@s)
          expect(class_variable_read_node4[:fields].fetch(:type)).to eq(:Float)
          expect(class_variable_read_node4[:fields].fetch(:owners)).to match([:Foo])
          expect(populated_blocks(class_variable_read_node4)).to be_empty

          expect(write_x[:kind]).to eq(:write)
          expect(write_x[:line]).to eql(24)
          expect(write_x[:fields].compact).to be_empty
          expect(populated_blocks(write_x).keys).to contain_exactly(:target, :value)
          expect(write_x[:blocks][:target][:reachable]).to be_nil
          expect(children(write_x, :target).size).to eq(1)

          expect(local_variable_target_node[:kind]).to eq(:local_variable_target)
          expect(local_variable_target_node[:line]).to eql(24)
          expect(local_variable_target_node[:fields].compact.size).to eq(1)
          expect(local_variable_target_node[:fields].fetch(:variable)).to eql(x_definition.fetch(:id))
          expect(populated_blocks(local_variable_target_node)).to be_empty
          expect(children(write_x, :value).size).to eq(1)

          expect(call_node[:kind]).to eq(:call)
          expect(call_node[:line]).to eql(24)
          expect(call_node[:fields].compact.size).to eq(6)
          expect(call_node[:fields].fetch(:name)).to eq(:a)
          expect(call_node[:fields].fetch(:safe_navigation)).to be(false)
          expect(call_node[:fields].fetch(:forwarding)).to be(false)
          expect(call_node[:fields].fetch(:attribute_write)).to be(false)
          expect(call_node[:fields].fetch(:callee)).to eql(a_method.fetch(:id))
          expect(call_node[:fields].fetch(:type)).to eq(:Int32)
          expect(populated_blocks(call_node).keys).to contain_exactly(:receiver)
          expect(call_node[:blocks][:receiver][:reachable]).to be_nil
          expect(children(call_node, :receiver).size).to eq(1)

          expect(constant_read_node6[:kind]).to eq(:constant_read)
          expect(constant_read_node6[:line]).to eql(24)
          expect(constant_read_node6[:fields].compact.size).to eq(4)
          expect(constant_read_node6[:fields].fetch(:name)).to eq(:Foo)
          expect(constant_read_node6[:fields].fetch(:qualified)).to be(false)
          expect(constant_read_node6[:fields].fetch(:type)).to eq(:"#<Class:Foo>")
          expect(constant_read_node6[:fields].fetch(:owners)).to match([:Object])
          expect(populated_blocks(constant_read_node6)).to be_empty

          expect(write_y[:kind]).to eq(:write)
          expect(write_y[:line]).to eql(25)
          expect(write_y[:fields].compact).to be_empty
          expect(populated_blocks(write_y).keys).to contain_exactly(:target, :value)
          expect(write_y[:blocks][:target][:reachable]).to be_nil
          expect(children(write_y, :target).size).to eq(1)

          expect(local_variable_target_node2[:kind]).to eq(:local_variable_target)
          expect(local_variable_target_node2[:line]).to eql(25)
          expect(local_variable_target_node2[:fields].compact.size).to eq(1)
          expect(local_variable_target_node2[:fields].fetch(:variable)).to eql(y_definition.fetch(:id))
          expect(populated_blocks(local_variable_target_node2)).to be_empty
          expect(children(write_y, :value).size).to eq(1)

          expect(get_call[:kind]).to eq(:call)
          expect(get_call[:line]).to eql(25)
          expect(get_call[:fields].compact.size).to eq(6)
          expect(get_call[:fields].fetch(:name)).to eq(:get)
          expect(get_call[:fields].fetch(:safe_navigation)).to be(false)
          expect(get_call[:fields].fetch(:forwarding)).to be(false)
          expect(get_call[:fields].fetch(:attribute_write)).to be(false)
          expect(get_call[:fields].fetch(:callee)).to eql(get_method.fetch(:id))
          expect(get_call[:fields].fetch(:type)).to eq(:Int32)
          expect(populated_blocks(get_call).keys).to contain_exactly(:receiver)
          expect(get_call[:blocks][:receiver][:reachable]).to be_nil
          expect(children(get_call, :receiver).size).to eq(1)

          expect(call_node2[:kind]).to eq(:call)
          expect(call_node2[:line]).to eql(25)
          expect(call_node2[:fields].compact.size).to eq(6)
          expect(call_node2[:fields].fetch(:name)).to eq(:new)
          expect(call_node2[:fields].fetch(:safe_navigation)).to be(false)
          expect(call_node2[:fields].fetch(:forwarding)).to be(false)
          expect(call_node2[:fields].fetch(:attribute_write)).to be(false)
          expect(call_node2[:fields].fetch(:callee)).to eql(new_method.fetch(:id))
          expect(call_node2[:fields].fetch(:type)).to eq(:Foo)
          expect(populated_blocks(call_node2).keys).to contain_exactly(:receiver)
          expect(call_node2[:blocks][:receiver][:reachable]).to be_nil
          expect(children(call_node2, :receiver).size).to eq(1)

          expect(constant_read_node7[:kind]).to eq(:constant_read)
          expect(constant_read_node7[:line]).to eql(25)
          expect(constant_read_node7[:fields].compact.size).to eq(4)
          expect(constant_read_node7[:fields].fetch(:name)).to eq(:Foo)
          expect(constant_read_node7[:fields].fetch(:qualified)).to be(false)
          expect(constant_read_node7[:fields].fetch(:type)).to eq(:"#<Class:Foo>")
          expect(constant_read_node7[:fields].fetch(:owners)).to match([:Object])
          expect(populated_blocks(constant_read_node7)).to be_empty

          expect(inc_call[:kind]).to eq(:call)
          expect(inc_call[:line]).to eql(26)
          expect(inc_call[:fields].compact.size).to eq(6)
          expect(inc_call[:fields].fetch(:name)).to eq(:inc)
          expect(inc_call[:fields].fetch(:safe_navigation)).to be(false)
          expect(inc_call[:fields].fetch(:forwarding)).to be(false)
          expect(inc_call[:fields].fetch(:attribute_write)).to be(false)
          expect(inc_call[:fields].fetch(:callee)).to eql(inc_method.fetch(:id))
          expect(inc_call[:fields].fetch(:type)).to eq(:Int32)
          expect(populated_blocks(inc_call).keys).to contain_exactly(:receiver)
          expect(inc_call[:blocks][:receiver][:reachable]).to be_nil
          expect(children(inc_call, :receiver).size).to eq(1)

          expect(constant_read_node8[:kind]).to eq(:constant_read)
          expect(constant_read_node8[:line]).to eql(26)
          expect(constant_read_node8[:fields].compact.size).to eq(4)
          expect(constant_read_node8[:fields].fetch(:name)).to eq(:Foo)
          expect(constant_read_node8[:fields].fetch(:qualified)).to be(false)
          expect(constant_read_node8[:fields].fetch(:type)).to eq(:"#<Class:Foo>")
          expect(constant_read_node8[:fields].fetch(:owners)).to match([:Object])
          expect(populated_blocks(constant_read_node8)).to be_empty

          expect(write_z[:kind]).to eq(:write)
          expect(write_z[:line]).to eql(27)
          expect(write_z[:fields].compact).to be_empty
          expect(populated_blocks(write_z).keys).to contain_exactly(:target, :value)
          expect(write_z[:blocks][:target][:reachable]).to be_nil
          expect(children(write_z, :target).size).to eq(1)

          expect(local_variable_target_node3[:kind]).to eq(:local_variable_target)
          expect(local_variable_target_node3[:line]).to eql(27)
          expect(local_variable_target_node3[:fields].compact.size).to eq(1)
          expect(local_variable_target_node3[:fields].fetch(:variable)).to eql(z_definition.fetch(:id))
          expect(populated_blocks(local_variable_target_node3)).to be_empty
          expect(children(write_z, :value).size).to eq(1)

          expect(call_node3[:kind]).to eq(:call)
          expect(call_node3[:line]).to eql(27)
          expect(call_node3[:fields].compact.size).to eq(6)
          expect(call_node3[:fields].fetch(:name)).to eq(:s)
          expect(call_node3[:fields].fetch(:safe_navigation)).to be(false)
          expect(call_node3[:fields].fetch(:forwarding)).to be(false)
          expect(call_node3[:fields].fetch(:attribute_write)).to be(false)
          expect(call_node3[:fields].fetch(:callee)).to eql(s_method.fetch(:id))
          expect(call_node3[:fields].fetch(:type)).to eq(:Float)
          expect(populated_blocks(call_node3).keys).to contain_exactly(:receiver)
          expect(call_node3[:blocks][:receiver][:reachable]).to be_nil
          expect(children(call_node3, :receiver).size).to eq(1)

          expect(constant_read_node9[:kind]).to eq(:constant_read)
          expect(constant_read_node9[:line]).to eql(27)
          expect(constant_read_node9[:fields].compact.size).to eq(4)
          expect(constant_read_node9[:fields].fetch(:name)).to eq(:Foo)
          expect(constant_read_node9[:fields].fetch(:qualified)).to be(false)
          expect(constant_read_node9[:fields].fetch(:type)).to eq(:"#<Class:Foo>")
          expect(constant_read_node9[:fields].fetch(:owners)).to match([:Object])
          expect(populated_blocks(constant_read_node9)).to be_empty
        end
      end

      context "with a class variable of a module that the classes including it assign and read" do
        let(:source) { <<~RUBY }
          #{class_new_prelude}module M
            def mset(v) = (@@m = v)
            def mget = @@m
          end
          class C
            include M
          end
          class D
            include M
          end
          C.new.mset(1)
          D.new.mset(2)
          v = D.new.mget
        RUBY

        let(:basic_object_class) { statements.fetch(0) }
        let(:basic_object_class_scope) { children(basic_object_class, :body).fetch(0) }
        let(:initialize_method) { children(basic_object_class_scope, :body).fetch(0) }
        let(:initialize_method_scope) { children(initialize_method, :body).fetch(0) }
        let(:return_value) { children(initialize_method_scope, :variables).fetch(1) }
        let(:initialize_method2) { children(basic_object_class_scope, :body).fetch(1) }
        let(:initialize_method2_scope) { children(initialize_method2, :body).fetch(0) }
        let(:return_value2) { children(initialize_method2_scope, :variables).fetch(1) }
        let(:class_class) { statements.fetch(2) }
        let(:class_class_scope) { children(class_class, :body).fetch(0) }
        let(:new_method) { children(class_class_scope, :body).fetch(0) }
        let(:new_method_scope) { children(new_method, :body).fetch(0) }
        let(:return_value3) { children(new_method_scope, :variables).fetch(1) }
        let(:new_method2) { children(class_class_scope, :body).fetch(1) }
        let(:new_method2_scope) { children(new_method2, :body).fetch(0) }
        let(:return_value4) { children(new_method2_scope, :variables).fetch(1) }
        let(:m_module) { statements.fetch(3) }
        let(:m_module_scope) { children(m_module, :body).fetch(0) }
        let(:mset_method) { children(m_module_scope, :body).fetch(0) }
        let(:mset_method_scope) { children(mset_method, :body).fetch(0) }
        let(:return_value5) { children(mset_method_scope, :variables).fetch(2) }
        let(:v_definition) { children(mset_method_scope, :variables).fetch(1) }
        let(:mset_method2) { children(m_module_scope, :body).fetch(1) }
        let(:mset_method2_scope) { children(mset_method2, :body).fetch(0) }
        let(:return_value6) { children(mset_method2_scope, :variables).fetch(2) }
        let(:v_definition2) { children(mset_method2_scope, :variables).fetch(1) }
        let(:mget_method) { children(m_module_scope, :body).fetch(2) }
        let(:mget_method_scope) { children(mget_method, :body).fetch(0) }
        let(:return_value7) { children(mget_method_scope, :variables).fetch(1) }
        let(:v_definition3) { variable_definitions.fetch(1) }
        let(:object_class) { statements.fetch(1) }
        let(:c_class) { statements.fetch(4) }
        let(:d_class) { statements.fetch(5) }
        let(:mset_call) { statements.fetch(6) }
        let(:mset_call2) { statements.fetch(7) }
        let(:write_v) { statements.fetch(8) }
        let(:mget_call) { children(write_v, :value).fetch(0) }
        let(:constant_read_node) { children(basic_object_class, :constant_path).fetch(0) }
        let(:variable_definition_node) { children(basic_object_class_scope, :variables).fetch(0) }
        let(:variable_definition_node2) { children(initialize_method_scope, :variables).fetch(0) }
        let(:variable_definition_node3) { children(initialize_method2_scope, :variables).fetch(0) }
        let(:constant_read_node2) { children(object_class, :constant_path).fetch(0) }
        let(:scope_node) { children(object_class, :body).fetch(0) }
        let(:variable_definition_node4) { children(scope_node, :variables).fetch(0) }
        let(:constant_read_node3) { children(class_class, :constant_path).fetch(0) }
        let(:variable_definition_node5) { children(class_class_scope, :variables).fetch(0) }
        let(:variable_definition_node6) { children(new_method_scope, :variables).fetch(0) }
        let(:new_instance_node) { children(new_method_scope, :body).fetch(0) }
        let(:new_block_parameter) { children(new_method, :block_parameter).fetch(0) }
        let(:new_block_definition) { children(new_method_scope, :variables).fetch(2) }
        let(:new_block_argument) { children(new_instance_node, :block).fetch(0) }
        let(:new_block_read) { children(new_block_argument, :expression).fetch(0) }
        let(:variable_definition_node7) { children(new_method2_scope, :variables).fetch(0) }
        let(:new_instance_node2) { children(new_method2_scope, :body).fetch(0) }
        let(:new_method2_block_parameter) { children(new_method2, :block_parameter).fetch(0) }
        let(:new_method2_block_definition) { children(new_method2_scope, :variables).fetch(2) }
        let(:new_method2_block_argument) { children(new_instance_node2, :block).fetch(0) }
        let(:new_method2_block_read) { children(new_method2_block_argument, :expression).fetch(0) }
        let(:constant_read_node4) { children(m_module, :constant_path).fetch(0) }
        let(:variable_definition_node8) { children(m_module_scope, :variables).fetch(0) }
        let(:parameter_node) { children(mset_method, :positional_parameters).fetch(0) }
        let(:variable_definition_node9) { children(mset_method_scope, :variables).fetch(0) }
        let(:write_node) { children(mset_method_scope, :body).fetch(0) }
        let(:class_variable_target_node) { children(write_node, :target).fetch(0) }
        let(:local_variable_read_node) { children(write_node, :value).fetch(0) }
        let(:parameter_node2) { children(mset_method2, :positional_parameters).fetch(0) }
        let(:variable_definition_node10) { children(mset_method2_scope, :variables).fetch(0) }
        let(:write_node2) { children(mset_method2_scope, :body).fetch(0) }
        let(:class_variable_target_node2) { children(write_node2, :target).fetch(0) }
        let(:local_variable_read_node2) { children(write_node2, :value).fetch(0) }
        let(:variable_definition_node11) { children(mget_method_scope, :variables).fetch(0) }
        let(:class_variable_read_node) { children(mget_method_scope, :body).fetch(0) }
        let(:constant_read_node5) { children(c_class, :constant_path).fetch(0) }
        let(:scope_node2) { children(c_class, :body).fetch(0) }
        let(:variable_definition_node12) { children(scope_node2, :variables).fetch(0) }
        let(:nil_node) { children(scope_node2, :body).fetch(0) }
        let(:constant_read_node6) { children(d_class, :constant_path).fetch(0) }
        let(:scope_node3) { children(d_class, :body).fetch(0) }
        let(:variable_definition_node13) { children(scope_node3, :variables).fetch(0) }
        let(:nil_node2) { children(scope_node3, :body).fetch(0) }
        let(:argument_node) { children(mset_call, :arguments).fetch(0) }
        let(:integer_node) { children(argument_node, :value).fetch(0) }
        let(:call_node) { children(mset_call, :receiver).fetch(0) }
        let(:constant_read_node7) { children(call_node, :receiver).fetch(0) }
        let(:argument_node2) { children(mset_call2, :arguments).fetch(0) }
        let(:integer_node2) { children(argument_node2, :value).fetch(0) }
        let(:call_node2) { children(mset_call2, :receiver).fetch(0) }
        let(:constant_read_node8) { children(call_node2, :receiver).fetch(0) }
        let(:local_variable_target_node) { children(write_v, :target).fetch(0) }
        let(:call_node3) { children(mget_call, :receiver).fetch(0) }
        let(:constant_read_node9) { children(call_node3, :receiver).fetch(0) }

        it do # rubocop:disable Metrics/BlockLength
          expect(variable_definitions.size).to eq(2)

          expect(self_definition[:kind]).to eq(:variable_definition)
          expect(self_definition[:line]).to be_nil
          expect(self_definition[:fields].compact.size).to eq(2)
          expect(self_definition[:fields].fetch(:name)).to eq(:self)
          expect(self_definition[:fields].fetch(:type)).to eq(:Object)
          expect(populated_blocks(self_definition)).to be_empty

          expect(v_definition3[:kind]).to eq(:variable_definition)
          expect(v_definition3[:line]).to be_nil
          expect(v_definition3[:fields].compact.size).to eq(2)
          expect(v_definition3[:fields].fetch(:name)).to eq(:v)
          expect(v_definition3[:fields].fetch(:type)).to eq(:Int32)
          expect(populated_blocks(v_definition3)).to be_empty
          expect(statements.size).to eq(9)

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
          expect(variable_definition_node2[:fields].fetch(:type)).to eq(:C)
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
          expect(variable_definition_node3[:fields].fetch(:type)).to eq(:D)
          expect(populated_blocks(variable_definition_node3)).to be_empty

          expect(return_value2[:kind]).to eq(:variable_definition)
          expect(return_value2[:line]).to be_nil
          expect(return_value2[:fields].compact.size).to eq(1)
          expect(return_value2[:fields].fetch(:type)).to eq(:nil)
          expect(populated_blocks(return_value2)).to be_empty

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

          expect(variable_definition_node4[:kind]).to eq(:variable_definition)
          expect(variable_definition_node4[:line]).to be_nil
          expect(variable_definition_node4[:fields].compact.size).to eq(2)
          expect(variable_definition_node4[:fields].fetch(:name)).to eq(:self)
          expect(variable_definition_node4[:fields].fetch(:type)).to eq(:"#<Class:Object>")
          expect(populated_blocks(variable_definition_node4)).to be_empty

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

          expect(variable_definition_node5[:kind]).to eq(:variable_definition)
          expect(variable_definition_node5[:line]).to be_nil
          expect(variable_definition_node5[:fields].compact.size).to eq(2)
          expect(variable_definition_node5[:fields].fetch(:name)).to eq(:self)
          expect(variable_definition_node5[:fields].fetch(:type)).to eq(:"#<Class:Class>")
          expect(populated_blocks(variable_definition_node5)).to be_empty
          expect(children(class_class_scope, :body).size).to eq(2)

          expect(new_method[:kind]).to eq(:method_definition)
          expect(new_method[:line]).to eql(7)
          expect(new_method[:fields].compact.size).to eq(4)
          expect(new_method[:fields].fetch(:name)).to eq(:new)
          expect(new_method[:fields].fetch(:kind)).to eq(:def)
          expect(new_method[:fields].fetch(:forwarding)).to be(true)
          expect(new_method[:fields].fetch(:return_variable)).to eql(return_value3.fetch(:id))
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

          expect(variable_definition_node6[:kind]).to eq(:variable_definition)
          expect(variable_definition_node6[:line]).to be_nil
          expect(variable_definition_node6[:fields].compact.size).to eq(2)
          expect(variable_definition_node6[:fields].fetch(:name)).to eq(:self)
          expect(variable_definition_node6[:fields].fetch(:type)).to eq(:"#<Class:C>")
          expect(populated_blocks(variable_definition_node6)).to be_empty

          expect(return_value3[:kind]).to eq(:variable_definition)
          expect(return_value3[:line]).to be_nil
          expect(return_value3[:fields].compact.size).to eq(1)
          expect(return_value3[:fields].fetch(:type)).to eq(:C)
          expect(populated_blocks(return_value3)).to be_empty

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

          expect(new_method2[:kind]).to eq(:method_definition)
          expect(new_method2[:line]).to eql(7)
          expect(new_method2[:fields].compact.size).to eq(4)
          expect(new_method2[:fields].fetch(:name)).to eq(:new)
          expect(new_method2[:fields].fetch(:kind)).to eq(:def)
          expect(new_method2[:fields].fetch(:forwarding)).to be(true)
          expect(new_method2[:fields].fetch(:return_variable)).to eql(return_value4.fetch(:id))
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

          expect(variable_definition_node7[:kind]).to eq(:variable_definition)
          expect(variable_definition_node7[:line]).to be_nil
          expect(variable_definition_node7[:fields].compact.size).to eq(2)
          expect(variable_definition_node7[:fields].fetch(:name)).to eq(:self)
          expect(variable_definition_node7[:fields].fetch(:type)).to eq(:"#<Class:D>")
          expect(populated_blocks(variable_definition_node7)).to be_empty

          expect(return_value4[:kind]).to eq(:variable_definition)
          expect(return_value4[:line]).to be_nil
          expect(return_value4[:fields].compact.size).to eq(1)
          expect(return_value4[:fields].fetch(:type)).to eq(:D)
          expect(populated_blocks(return_value4)).to be_empty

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
          expect(new_instance_node2[:fields].fetch(:callee)).to eql(initialize_method2.fetch(:id))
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

          expect(m_module[:kind]).to eq(:module)
          expect(m_module[:line]).to eql(11)
          expect(m_module[:fields].compact).to be_empty
          expect(populated_blocks(m_module).keys).to contain_exactly(:constant_path, :body)
          expect(m_module[:blocks][:constant_path][:reachable]).to be_nil
          expect(children(m_module, :constant_path).size).to eq(1)

          expect(constant_read_node4[:kind]).to eq(:constant_read)
          expect(constant_read_node4[:line]).to eql(11)
          expect(constant_read_node4[:fields].compact.size).to eq(2)
          expect(constant_read_node4[:fields].fetch(:name)).to eq(:M)
          expect(constant_read_node4[:fields].fetch(:qualified)).to be(false)
          expect(populated_blocks(constant_read_node4)).to be_empty
          expect(children(m_module, :body).size).to eq(1)

          expect(m_module_scope[:kind]).to eq(:scope)
          expect(m_module_scope[:line]).to eql(11)
          expect(m_module_scope[:fields].compact).to be_empty
          expect(populated_blocks(m_module_scope).keys).to contain_exactly(:variables, :body)
          expect(m_module_scope[:blocks][:variables][:reachable]).to be_nil
          expect(children(m_module_scope, :variables).size).to eq(1)

          expect(variable_definition_node8[:kind]).to eq(:variable_definition)
          expect(variable_definition_node8[:line]).to be_nil
          expect(variable_definition_node8[:fields].compact.size).to eq(2)
          expect(variable_definition_node8[:fields].fetch(:name)).to eq(:self)
          expect(variable_definition_node8[:fields].fetch(:type)).to eq(:"#<Class:M>")
          expect(populated_blocks(variable_definition_node8)).to be_empty
          expect(children(m_module_scope, :body).size).to eq(3)

          expect(mset_method[:kind]).to eq(:method_definition)
          expect(mset_method[:line]).to eql(12)
          expect(mset_method[:fields].compact.size).to eq(4)
          expect(mset_method[:fields].fetch(:name)).to eq(:mset)
          expect(mset_method[:fields].fetch(:kind)).to eq(:def)
          expect(mset_method[:fields].fetch(:forwarding)).to be(false)
          expect(mset_method[:fields].fetch(:return_variable)).to eql(return_value5.fetch(:id))
          expect(populated_blocks(mset_method).keys).to contain_exactly(:positional_parameters, :body)
          expect(mset_method[:blocks][:positional_parameters][:reachable]).to be_nil
          expect(children(mset_method, :positional_parameters).size).to eq(1)

          expect(parameter_node[:kind]).to eq(:parameter)
          expect(parameter_node[:line]).to eql(12)
          expect(parameter_node[:fields].compact.size).to eq(1)
          expect(parameter_node[:fields].fetch(:variable)).to eql(v_definition.fetch(:id))
          expect(populated_blocks(parameter_node)).to be_empty
          expect(children(mset_method, :body).size).to eq(1)

          expect(mset_method_scope[:kind]).to eq(:scope)
          expect(mset_method_scope[:line]).to eql(12)
          expect(mset_method_scope[:fields].compact).to be_empty
          expect(populated_blocks(mset_method_scope).keys).to contain_exactly(:variables, :body)
          expect(mset_method_scope[:blocks][:variables][:reachable]).to be_nil
          expect(children(mset_method_scope, :variables).size).to eq(3)

          expect(variable_definition_node9[:kind]).to eq(:variable_definition)
          expect(variable_definition_node9[:line]).to be_nil
          expect(variable_definition_node9[:fields].compact.size).to eq(2)
          expect(variable_definition_node9[:fields].fetch(:name)).to eq(:self)
          expect(variable_definition_node9[:fields].fetch(:type)).to eq(:C)
          expect(populated_blocks(variable_definition_node9)).to be_empty

          expect(v_definition[:kind]).to eq(:variable_definition)
          expect(v_definition[:line]).to be_nil
          expect(v_definition[:fields].compact.size).to eq(2)
          expect(v_definition[:fields].fetch(:name)).to eq(:v)
          expect(v_definition[:fields].fetch(:type)).to eq(:Int32)
          expect(populated_blocks(v_definition)).to be_empty

          expect(return_value5[:kind]).to eq(:variable_definition)
          expect(return_value5[:line]).to be_nil
          expect(return_value5[:fields].compact.size).to eq(1)
          expect(return_value5[:fields].fetch(:type)).to eq(:Int32)
          expect(populated_blocks(return_value5)).to be_empty
          expect(mset_method_scope[:blocks][:body][:reachable]).to be_nil
          expect(children(mset_method_scope, :body).size).to eq(1)

          expect(write_node[:kind]).to eq(:write)
          expect(write_node[:line]).to eql(12)
          expect(write_node[:fields].compact).to be_empty
          expect(populated_blocks(write_node).keys).to contain_exactly(:target, :value)
          expect(write_node[:blocks][:target][:reachable]).to be_nil
          expect(children(write_node, :target).size).to eq(1)

          expect(class_variable_target_node[:kind]).to eq(:class_variable_target)
          expect(class_variable_target_node[:line]).to eql(12)
          expect(class_variable_target_node[:fields].compact.size).to eq(3)
          expect(class_variable_target_node[:fields].fetch(:name)).to eq(:@@m)
          expect(class_variable_target_node[:fields].fetch(:type)).to eq(:Int32)
          expect(class_variable_target_node[:fields].fetch(:owners)).to match([:M])
          expect(populated_blocks(class_variable_target_node)).to be_empty
          expect(write_node[:blocks][:value][:reachable]).to be_nil
          expect(children(write_node, :value).size).to eq(1)

          expect(local_variable_read_node[:kind]).to eq(:local_variable_read)
          expect(local_variable_read_node[:line]).to eql(12)
          expect(local_variable_read_node[:fields].compact.size).to eq(2)
          expect(local_variable_read_node[:fields].fetch(:variable)).to eql(v_definition.fetch(:id))
          expect(local_variable_read_node[:fields].fetch(:type)).to eq(:Int32)
          expect(populated_blocks(local_variable_read_node)).to be_empty

          expect(mset_method2[:kind]).to eq(:method_definition)
          expect(mset_method2[:line]).to eql(12)
          expect(mset_method2[:fields].compact.size).to eq(4)
          expect(mset_method2[:fields].fetch(:name)).to eq(:mset)
          expect(mset_method2[:fields].fetch(:kind)).to eq(:def)
          expect(mset_method2[:fields].fetch(:forwarding)).to be(false)
          expect(mset_method2[:fields].fetch(:return_variable)).to eql(return_value6.fetch(:id))
          expect(populated_blocks(mset_method2).keys).to contain_exactly(:positional_parameters, :body)
          expect(mset_method2[:blocks][:positional_parameters][:reachable]).to be_nil
          expect(children(mset_method2, :positional_parameters).size).to eq(1)

          expect(parameter_node2[:kind]).to eq(:parameter)
          expect(parameter_node2[:line]).to eql(12)
          expect(parameter_node2[:fields].compact.size).to eq(1)
          expect(parameter_node2[:fields].fetch(:variable)).to eql(v_definition2.fetch(:id))
          expect(populated_blocks(parameter_node2)).to be_empty
          expect(children(mset_method2, :body).size).to eq(1)

          expect(mset_method2_scope[:kind]).to eq(:scope)
          expect(mset_method2_scope[:line]).to eql(12)
          expect(mset_method2_scope[:fields].compact).to be_empty
          expect(populated_blocks(mset_method2_scope).keys).to contain_exactly(:variables, :body)
          expect(mset_method2_scope[:blocks][:variables][:reachable]).to be_nil
          expect(children(mset_method2_scope, :variables).size).to eq(3)

          expect(variable_definition_node10[:kind]).to eq(:variable_definition)
          expect(variable_definition_node10[:line]).to be_nil
          expect(variable_definition_node10[:fields].compact.size).to eq(2)
          expect(variable_definition_node10[:fields].fetch(:name)).to eq(:self)
          expect(variable_definition_node10[:fields].fetch(:type)).to eq(:D)
          expect(populated_blocks(variable_definition_node10)).to be_empty

          expect(v_definition2[:kind]).to eq(:variable_definition)
          expect(v_definition2[:line]).to be_nil
          expect(v_definition2[:fields].compact.size).to eq(2)
          expect(v_definition2[:fields].fetch(:name)).to eq(:v)
          expect(v_definition2[:fields].fetch(:type)).to eq(:Int32)
          expect(populated_blocks(v_definition2)).to be_empty

          expect(return_value6[:kind]).to eq(:variable_definition)
          expect(return_value6[:line]).to be_nil
          expect(return_value6[:fields].compact.size).to eq(1)
          expect(return_value6[:fields].fetch(:type)).to eq(:Int32)
          expect(populated_blocks(return_value6)).to be_empty
          expect(mset_method2_scope[:blocks][:body][:reachable]).to be_nil
          expect(children(mset_method2_scope, :body).size).to eq(1)

          expect(write_node2[:kind]).to eq(:write)
          expect(write_node2[:line]).to eql(12)
          expect(write_node2[:fields].compact).to be_empty
          expect(populated_blocks(write_node2).keys).to contain_exactly(:target, :value)
          expect(write_node2[:blocks][:target][:reachable]).to be_nil
          expect(children(write_node2, :target).size).to eq(1)

          expect(class_variable_target_node2[:kind]).to eq(:class_variable_target)
          expect(class_variable_target_node2[:line]).to eql(12)
          expect(class_variable_target_node2[:fields].compact.size).to eq(3)
          expect(class_variable_target_node2[:fields].fetch(:name)).to eq(:@@m)
          expect(class_variable_target_node2[:fields].fetch(:type)).to eq(:Int32)
          expect(class_variable_target_node2[:fields].fetch(:owners)).to match([:M])
          expect(populated_blocks(class_variable_target_node2)).to be_empty
          expect(write_node2[:blocks][:value][:reachable]).to be_nil
          expect(children(write_node2, :value).size).to eq(1)

          expect(local_variable_read_node2[:kind]).to eq(:local_variable_read)
          expect(local_variable_read_node2[:line]).to eql(12)
          expect(local_variable_read_node2[:fields].compact.size).to eq(2)
          expect(local_variable_read_node2[:fields].fetch(:variable)).to eql(v_definition2.fetch(:id))
          expect(local_variable_read_node2[:fields].fetch(:type)).to eq(:Int32)
          expect(populated_blocks(local_variable_read_node2)).to be_empty

          expect(mget_method[:kind]).to eq(:method_definition)
          expect(mget_method[:line]).to eql(13)
          expect(mget_method[:fields].compact.size).to eq(4)
          expect(mget_method[:fields].fetch(:name)).to eq(:mget)
          expect(mget_method[:fields].fetch(:kind)).to eq(:def)
          expect(mget_method[:fields].fetch(:forwarding)).to be(false)
          expect(mget_method[:fields].fetch(:return_variable)).to eql(return_value7.fetch(:id))
          expect(populated_blocks(mget_method).keys).to contain_exactly(:body)
          expect(mget_method[:blocks][:body][:reachable]).to be_nil
          expect(children(mget_method, :body).size).to eq(1)

          expect(mget_method_scope[:kind]).to eq(:scope)
          expect(mget_method_scope[:line]).to eql(13)
          expect(mget_method_scope[:fields].compact).to be_empty
          expect(populated_blocks(mget_method_scope).keys).to contain_exactly(:variables, :body)
          expect(mget_method_scope[:blocks][:variables][:reachable]).to be_nil
          expect(children(mget_method_scope, :variables).size).to eq(2)

          expect(variable_definition_node11[:kind]).to eq(:variable_definition)
          expect(variable_definition_node11[:line]).to be_nil
          expect(variable_definition_node11[:fields].compact.size).to eq(2)
          expect(variable_definition_node11[:fields].fetch(:name)).to eq(:self)
          expect(variable_definition_node11[:fields].fetch(:type)).to eq(:D)
          expect(populated_blocks(variable_definition_node11)).to be_empty

          expect(return_value7[:kind]).to eq(:variable_definition)
          expect(return_value7[:line]).to be_nil
          expect(return_value7[:fields].compact.size).to eq(1)
          expect(return_value7[:fields].fetch(:type)).to eq(:Int32)
          expect(populated_blocks(return_value7)).to be_empty
          expect(mget_method_scope[:blocks][:body][:reachable]).to be_nil
          expect(children(mget_method_scope, :body).size).to eq(1)

          expect(class_variable_read_node[:kind]).to eq(:class_variable_read)
          expect(class_variable_read_node[:line]).to eql(13)
          expect(class_variable_read_node[:fields].compact.size).to eq(3)
          expect(class_variable_read_node[:fields].fetch(:name)).to eq(:@@m)
          expect(class_variable_read_node[:fields].fetch(:type)).to eq(:Int32)
          expect(class_variable_read_node[:fields].fetch(:owners)).to match([:M])
          expect(populated_blocks(class_variable_read_node)).to be_empty

          expect(c_class[:kind]).to eq(:class)
          expect(c_class[:line]).to eql(15)
          expect(c_class[:fields].compact.size).to eq(2)
          expect(c_class[:fields].fetch(:type)).to eq(:nil)
          expect(c_class[:fields].fetch(:ancestors)).to eq(%i[C M Object BasicObject])
          expect(populated_blocks(c_class).keys).to contain_exactly(:constant_path, :body)
          expect(c_class[:blocks][:constant_path][:reachable]).to be_nil
          expect(children(c_class, :constant_path).size).to eq(1)

          expect(constant_read_node5[:kind]).to eq(:constant_read)
          expect(constant_read_node5[:line]).to eql(15)
          expect(constant_read_node5[:fields].compact.size).to eq(2)
          expect(constant_read_node5[:fields].fetch(:name)).to eq(:C)
          expect(constant_read_node5[:fields].fetch(:qualified)).to be(false)
          expect(populated_blocks(constant_read_node5)).to be_empty
          expect(c_class[:blocks][:body][:reachable]).to be_nil
          expect(children(c_class, :body).size).to eq(1)

          expect(scope_node2[:kind]).to eq(:scope)
          expect(scope_node2[:line]).to eql(15)
          expect(scope_node2[:fields].compact).to be_empty
          expect(populated_blocks(scope_node2).keys).to contain_exactly(:variables, :body)
          expect(scope_node2[:blocks][:variables][:reachable]).to be_nil
          expect(children(scope_node2, :variables).size).to eq(1)

          expect(variable_definition_node12[:kind]).to eq(:variable_definition)
          expect(variable_definition_node12[:line]).to be_nil
          expect(variable_definition_node12[:fields].compact.size).to eq(2)
          expect(variable_definition_node12[:fields].fetch(:name)).to eq(:self)
          expect(variable_definition_node12[:fields].fetch(:type)).to eq(:"#<Class:C>")
          expect(populated_blocks(variable_definition_node12)).to be_empty
          expect(scope_node2[:blocks][:body][:reachable]).to be_nil
          expect(children(scope_node2, :body).size).to eq(1)

          expect(nil_node[:kind]).to eq(:nil)
          expect(nil_node[:line]).to eql(16)
          expect(nil_node[:fields].compact).to be_empty
          expect(populated_blocks(nil_node)).to be_empty

          expect(d_class[:kind]).to eq(:class)
          expect(d_class[:line]).to eql(18)
          expect(d_class[:fields].compact.size).to eq(2)
          expect(d_class[:fields].fetch(:type)).to eq(:nil)
          expect(d_class[:fields].fetch(:ancestors)).to eq(%i[D M Object BasicObject])
          expect(populated_blocks(d_class).keys).to contain_exactly(:constant_path, :body)
          expect(d_class[:blocks][:constant_path][:reachable]).to be_nil
          expect(children(d_class, :constant_path).size).to eq(1)

          expect(constant_read_node6[:kind]).to eq(:constant_read)
          expect(constant_read_node6[:line]).to eql(18)
          expect(constant_read_node6[:fields].compact.size).to eq(2)
          expect(constant_read_node6[:fields].fetch(:name)).to eq(:D)
          expect(constant_read_node6[:fields].fetch(:qualified)).to be(false)
          expect(populated_blocks(constant_read_node6)).to be_empty
          expect(d_class[:blocks][:body][:reachable]).to be_nil
          expect(children(d_class, :body).size).to eq(1)

          expect(scope_node3[:kind]).to eq(:scope)
          expect(scope_node3[:line]).to eql(18)
          expect(scope_node3[:fields].compact).to be_empty
          expect(populated_blocks(scope_node3).keys).to contain_exactly(:variables, :body)
          expect(scope_node3[:blocks][:variables][:reachable]).to be_nil
          expect(children(scope_node3, :variables).size).to eq(1)

          expect(variable_definition_node13[:kind]).to eq(:variable_definition)
          expect(variable_definition_node13[:line]).to be_nil
          expect(variable_definition_node13[:fields].compact.size).to eq(2)
          expect(variable_definition_node13[:fields].fetch(:name)).to eq(:self)
          expect(variable_definition_node13[:fields].fetch(:type)).to eq(:"#<Class:D>")
          expect(populated_blocks(variable_definition_node13)).to be_empty
          expect(scope_node3[:blocks][:body][:reachable]).to be_nil
          expect(children(scope_node3, :body).size).to eq(1)

          expect(nil_node2[:kind]).to eq(:nil)
          expect(nil_node2[:line]).to eql(19)
          expect(nil_node2[:fields].compact).to be_empty
          expect(populated_blocks(nil_node2)).to be_empty

          expect(mset_call[:kind]).to eq(:call)
          expect(mset_call[:line]).to eql(21)
          expect(mset_call[:fields].compact.size).to eq(6)
          expect(mset_call[:fields].fetch(:name)).to eq(:mset)
          expect(mset_call[:fields].fetch(:safe_navigation)).to be(false)
          expect(mset_call[:fields].fetch(:forwarding)).to be(false)
          expect(mset_call[:fields].fetch(:attribute_write)).to be(false)
          expect(mset_call[:fields].fetch(:callee)).to eql(mset_method.fetch(:id))
          expect(mset_call[:fields].fetch(:type)).to eq(:Int32)
          expect(populated_blocks(mset_call).keys).to contain_exactly(:arguments, :receiver)
          expect(mset_call[:blocks][:arguments][:reachable]).to be_nil
          expect(children(mset_call, :arguments).size).to eq(1)

          expect(argument_node[:kind]).to eq(:argument)
          expect(argument_node[:line]).to eql(21)
          expect(argument_node[:fields].compact.size).to eq(1)
          expect(argument_node[:fields].fetch(:parameter)).to eql(v_definition.fetch(:id))
          expect(populated_blocks(argument_node).keys).to contain_exactly(:value)
          expect(argument_node[:blocks][:value][:reachable]).to be_nil
          expect(children(argument_node, :value).size).to eq(1)

          expect(integer_node[:kind]).to eq(:integer)
          expect(integer_node[:line]).to eql(21)
          expect(integer_node[:fields].compact.size).to eq(1)
          expect(integer_node[:fields].fetch(:value)).to eql(1)
          expect(populated_blocks(integer_node)).to be_empty
          expect(children(mset_call, :receiver).size).to eq(1)

          expect(call_node[:kind]).to eq(:call)
          expect(call_node[:line]).to eql(21)
          expect(call_node[:fields].compact.size).to eq(6)
          expect(call_node[:fields].fetch(:name)).to eq(:new)
          expect(call_node[:fields].fetch(:safe_navigation)).to be(false)
          expect(call_node[:fields].fetch(:forwarding)).to be(false)
          expect(call_node[:fields].fetch(:attribute_write)).to be(false)
          expect(call_node[:fields].fetch(:callee)).to eql(new_method.fetch(:id))
          expect(call_node[:fields].fetch(:type)).to eq(:C)
          expect(populated_blocks(call_node).keys).to contain_exactly(:receiver)
          expect(call_node[:blocks][:receiver][:reachable]).to be_nil
          expect(children(call_node, :receiver).size).to eq(1)

          expect(constant_read_node7[:kind]).to eq(:constant_read)
          expect(constant_read_node7[:line]).to eql(21)
          expect(constant_read_node7[:fields].compact.size).to eq(4)
          expect(constant_read_node7[:fields].fetch(:name)).to eq(:C)
          expect(constant_read_node7[:fields].fetch(:qualified)).to be(false)
          expect(constant_read_node7[:fields].fetch(:type)).to eq(:"#<Class:C>")
          expect(constant_read_node7[:fields].fetch(:owners)).to match([:Object])
          expect(populated_blocks(constant_read_node7)).to be_empty

          expect(mset_call2[:kind]).to eq(:call)
          expect(mset_call2[:line]).to eql(22)
          expect(mset_call2[:fields].compact.size).to eq(6)
          expect(mset_call2[:fields].fetch(:name)).to eq(:mset)
          expect(mset_call2[:fields].fetch(:safe_navigation)).to be(false)
          expect(mset_call2[:fields].fetch(:forwarding)).to be(false)
          expect(mset_call2[:fields].fetch(:attribute_write)).to be(false)
          expect(mset_call2[:fields].fetch(:callee)).to eql(mset_method2.fetch(:id))
          expect(mset_call2[:fields].fetch(:type)).to eq(:Int32)
          expect(populated_blocks(mset_call2).keys).to contain_exactly(:arguments, :receiver)
          expect(mset_call2[:blocks][:arguments][:reachable]).to be_nil
          expect(children(mset_call2, :arguments).size).to eq(1)

          expect(argument_node2[:kind]).to eq(:argument)
          expect(argument_node2[:line]).to eql(22)
          expect(argument_node2[:fields].compact.size).to eq(1)
          expect(argument_node2[:fields].fetch(:parameter)).to eql(v_definition2.fetch(:id))
          expect(populated_blocks(argument_node2).keys).to contain_exactly(:value)
          expect(argument_node2[:blocks][:value][:reachable]).to be_nil
          expect(children(argument_node2, :value).size).to eq(1)

          expect(integer_node2[:kind]).to eq(:integer)
          expect(integer_node2[:line]).to eql(22)
          expect(integer_node2[:fields].compact.size).to eq(1)
          expect(integer_node2[:fields].fetch(:value)).to eql(2)
          expect(populated_blocks(integer_node2)).to be_empty
          expect(children(mset_call2, :receiver).size).to eq(1)

          expect(call_node2[:kind]).to eq(:call)
          expect(call_node2[:line]).to eql(22)
          expect(call_node2[:fields].compact.size).to eq(6)
          expect(call_node2[:fields].fetch(:name)).to eq(:new)
          expect(call_node2[:fields].fetch(:safe_navigation)).to be(false)
          expect(call_node2[:fields].fetch(:forwarding)).to be(false)
          expect(call_node2[:fields].fetch(:attribute_write)).to be(false)
          expect(call_node2[:fields].fetch(:callee)).to eql(new_method2.fetch(:id))
          expect(call_node2[:fields].fetch(:type)).to eq(:D)
          expect(populated_blocks(call_node2).keys).to contain_exactly(:receiver)
          expect(call_node2[:blocks][:receiver][:reachable]).to be_nil
          expect(children(call_node2, :receiver).size).to eq(1)

          expect(constant_read_node8[:kind]).to eq(:constant_read)
          expect(constant_read_node8[:line]).to eql(22)
          expect(constant_read_node8[:fields].compact.size).to eq(4)
          expect(constant_read_node8[:fields].fetch(:name)).to eq(:D)
          expect(constant_read_node8[:fields].fetch(:qualified)).to be(false)
          expect(constant_read_node8[:fields].fetch(:type)).to eq(:"#<Class:D>")
          expect(constant_read_node8[:fields].fetch(:owners)).to match([:Object])
          expect(populated_blocks(constant_read_node8)).to be_empty

          expect(write_v[:kind]).to eq(:write)
          expect(write_v[:line]).to eql(23)
          expect(write_v[:fields].compact).to be_empty
          expect(populated_blocks(write_v).keys).to contain_exactly(:target, :value)
          expect(write_v[:blocks][:target][:reachable]).to be_nil
          expect(children(write_v, :target).size).to eq(1)

          expect(local_variable_target_node[:kind]).to eq(:local_variable_target)
          expect(local_variable_target_node[:line]).to eql(23)
          expect(local_variable_target_node[:fields].compact.size).to eq(1)
          expect(local_variable_target_node[:fields].fetch(:variable)).to eql(v_definition3.fetch(:id))
          expect(populated_blocks(local_variable_target_node)).to be_empty
          expect(children(write_v, :value).size).to eq(1)

          expect(mget_call[:kind]).to eq(:call)
          expect(mget_call[:line]).to eql(23)
          expect(mget_call[:fields].compact.size).to eq(6)
          expect(mget_call[:fields].fetch(:name)).to eq(:mget)
          expect(mget_call[:fields].fetch(:safe_navigation)).to be(false)
          expect(mget_call[:fields].fetch(:forwarding)).to be(false)
          expect(mget_call[:fields].fetch(:attribute_write)).to be(false)
          expect(mget_call[:fields].fetch(:callee)).to eql(mget_method.fetch(:id))
          expect(mget_call[:fields].fetch(:type)).to eq(:Int32)
          expect(populated_blocks(mget_call).keys).to contain_exactly(:receiver)
          expect(mget_call[:blocks][:receiver][:reachable]).to be_nil
          expect(children(mget_call, :receiver).size).to eq(1)

          expect(call_node3[:kind]).to eq(:call)
          expect(call_node3[:line]).to eql(23)
          expect(call_node3[:fields].compact.size).to eq(6)
          expect(call_node3[:fields].fetch(:name)).to eq(:new)
          expect(call_node3[:fields].fetch(:safe_navigation)).to be(false)
          expect(call_node3[:fields].fetch(:forwarding)).to be(false)
          expect(call_node3[:fields].fetch(:attribute_write)).to be(false)
          expect(call_node3[:fields].fetch(:callee)).to eql(new_method2.fetch(:id))
          expect(call_node3[:fields].fetch(:type)).to eq(:D)
          expect(populated_blocks(call_node3).keys).to contain_exactly(:receiver)
          expect(call_node3[:blocks][:receiver][:reachable]).to be_nil
          expect(children(call_node3, :receiver).size).to eq(1)

          expect(constant_read_node9[:kind]).to eq(:constant_read)
          expect(constant_read_node9[:line]).to eql(23)
          expect(constant_read_node9[:fields].compact.size).to eq(4)
          expect(constant_read_node9[:fields].fetch(:name)).to eq(:D)
          expect(constant_read_node9[:fields].fetch(:qualified)).to be(false)
          expect(constant_read_node9[:fields].fetch(:type)).to eq(:"#<Class:D>")
          expect(constant_read_node9[:fields].fetch(:owners)).to match([:Object])
          expect(populated_blocks(constant_read_node9)).to be_empty
        end
      end

      context "with a class whose initialize receives a positional and a keyword argument" do
        let(:source) { <<~RUBY }
          #{class_new_prelude}class Foo
            def initialize(a, b:)
            end
          end
          f = Foo.new(1, b: 2.5)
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
        let(:return_value3) { children(new_method_scope, :variables).fetch(3) }
        let(:b_definition) { children(new_method_scope, :variables).fetch(4) }
        let(:foo_class) { statements.fetch(3) }
        let(:foo_class_scope) { children(foo_class, :body).fetch(0) }
        let(:initialize_method2) { children(foo_class_scope, :body).fetch(0) }
        let(:initialize_method2_scope) { children(initialize_method2, :body).fetch(0) }
        let(:a_definition) { children(initialize_method2_scope, :variables).fetch(1) }
        let(:b_definition2) { children(initialize_method2_scope, :variables).fetch(2) }
        let(:return_value4) { children(initialize_method2_scope, :variables).fetch(3) }
        let(:f_definition) { variable_definitions.fetch(1) }
        let(:object_class) { statements.fetch(1) }
        let(:new_instance_node) { children(new_method_scope, :body).fetch(0) }
        let(:new_block_parameter) { children(new_method, :block_parameter).fetch(0) }
        let(:new_block_definition) { children(new_method_scope, :variables).fetch(2) }
        let(:new_block_argument) { children(new_instance_node, :block).fetch(0) }
        let(:new_block_read) { children(new_block_argument, :expression).fetch(0) }
        let(:write_f) { statements.fetch(4) }
        let(:new_call) { children(write_f, :value).fetch(0) }
        let(:constant_read_node) { children(basic_object_class, :constant_path).fetch(0) }
        let(:variable_definition_node) { children(basic_object_class_scope, :variables).fetch(0) }
        let(:variable_definition_node2) { children(initialize_method_scope, :variables).fetch(0) }
        let(:constant_read_node2) { children(object_class, :constant_path).fetch(0) }
        let(:scope_node) { children(object_class, :body).fetch(0) }
        let(:variable_definition_node3) { children(scope_node, :variables).fetch(0) }
        let(:constant_read_node3) { children(class_class, :constant_path).fetch(0) }
        let(:variable_definition_node4) { children(class_class_scope, :variables).fetch(0) }
        let(:new_method_block_names) { %i[positional_parameters keyword_parameters block_parameter body] }
        let(:initialize_method_block_names) { %i[positional_parameters keyword_parameters body] }
        let(:parameter_node) { children(new_method, :positional_parameters).fetch(0) }
        let(:parameter_node2) { children(new_method, :keyword_parameters).fetch(0) }
        let(:variable_definition_node5) { children(new_method_scope, :variables).fetch(0) }
        let(:argument_node) { children(new_instance_node, :arguments).fetch(0) }
        let(:local_variable_read_node) { children(argument_node, :value).fetch(0) }
        let(:argument_node2) { children(new_instance_node, :arguments).fetch(1) }
        let(:local_variable_read_node2) { children(argument_node2, :value).fetch(0) }
        let(:constant_read_node4) { children(foo_class, :constant_path).fetch(0) }
        let(:variable_definition_node6) { children(foo_class_scope, :variables).fetch(0) }
        let(:parameter_node3) { children(initialize_method2, :positional_parameters).fetch(0) }
        let(:parameter_node4) { children(initialize_method2, :keyword_parameters).fetch(0) }
        let(:variable_definition_node7) { children(initialize_method2_scope, :variables).fetch(0) }
        let(:local_variable_target_node) { children(write_f, :target).fetch(0) }
        let(:constant_read_node5) { children(new_call, :receiver).fetch(0) }
        let(:argument_node3) { children(new_call, :arguments).fetch(0) }
        let(:integer_node) { children(argument_node3, :value).fetch(0) }
        let(:argument_node4) { children(new_call, :arguments).fetch(1) }
        let(:float_node) { children(argument_node4, :value).fetch(0) }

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
          expect(f_definition[:fields].fetch(:type)).to eq(:Foo)
          expect(populated_blocks(f_definition)).to be_empty
          expect(statements.size).to eq(5)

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
          expect(populated_blocks(new_method).keys).to contain_exactly(*new_method_block_names)
          expect(new_method[:blocks][:positional_parameters][:reachable]).to be_nil
          expect(children(new_method, :positional_parameters).size).to eq(1)

          expect(parameter_node[:kind]).to eq(:parameter)
          expect(parameter_node[:line]).to be_nil
          expect(parameter_node[:fields].compact.size).to eq(1)
          expect(parameter_node[:fields].fetch(:variable)).to eql(return_value3.fetch(:id))
          expect(populated_blocks(parameter_node)).to be_empty
          expect(new_method[:blocks][:keyword_parameters][:reachable]).to be_nil
          expect(children(new_method, :keyword_parameters).size).to eq(1)

          expect(parameter_node2[:kind]).to eq(:parameter)
          expect(parameter_node2[:line]).to be_nil
          expect(parameter_node2[:fields].compact.size).to eq(1)
          expect(parameter_node2[:fields].fetch(:variable)).to eql(b_definition.fetch(:id))
          expect(populated_blocks(parameter_node2)).to be_empty
          expect(new_method[:blocks][:block_parameter][:reachable]).to be_nil
          expect(children(new_method, :block_parameter).size).to eq(1)

          expect(new_block_parameter[:kind]).to eq(:parameter)
          expect(new_block_parameter[:line]).to be_nil
          expect(new_block_parameter[:fields].compact.size).to eq(1)
          expect(new_block_parameter[:fields].fetch(:variable)).to eql(new_block_definition.fetch(:id))
          expect(populated_blocks(new_block_parameter)).to be_empty
          expect(children(new_method, :body).size).to eq(1)

          expect(new_method_scope[:kind]).to eq(:scope)
          expect(new_method_scope[:line]).to eql(7)
          expect(new_method_scope[:fields].compact).to be_empty
          expect(populated_blocks(new_method_scope).keys).to contain_exactly(:variables, :body)
          expect(new_method_scope[:blocks][:variables][:reachable]).to be_nil
          expect(children(new_method_scope, :variables).size).to eq(5)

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

          expect(return_value3[:kind]).to eq(:variable_definition)
          expect(return_value3[:line]).to be_nil
          expect(return_value3[:fields].compact.size).to eq(1)
          expect(return_value3[:fields].fetch(:type)).to eq(:Int32)
          expect(populated_blocks(return_value3)).to be_empty

          expect(b_definition[:kind]).to eq(:variable_definition)
          expect(b_definition[:line]).to be_nil
          expect(b_definition[:fields].compact.size).to eq(2)
          expect(b_definition[:fields].fetch(:name)).to eq(:b)
          expect(b_definition[:fields].fetch(:type)).to eq(:Float)
          expect(populated_blocks(b_definition)).to be_empty
          expect(children(new_method_scope, :body).size).to eq(1)

          expect(new_instance_node[:kind]).to eq(:new_instance)
          expect(new_instance_node[:line]).to eql(8)
          expect(new_instance_node[:fields].compact.size).to eq(2)
          expect(new_instance_node[:fields].fetch(:forwarding)).to be(true)
          expect(new_instance_node[:fields].fetch(:callee)).to eql(initialize_method2.fetch(:id))
          expect(populated_blocks(new_instance_node).keys).to contain_exactly(:arguments, :block)
          expect(new_instance_node[:blocks][:arguments][:reachable]).to be_nil
          expect(children(new_instance_node, :arguments).size).to eq(2)

          expect(argument_node[:kind]).to eq(:argument)
          expect(argument_node[:line]).to eql(8)
          expect(argument_node[:fields].compact.size).to eq(1)
          expect(argument_node[:fields].fetch(:parameter)).to eql(a_definition.fetch(:id))
          expect(populated_blocks(argument_node).keys).to contain_exactly(:value)
          expect(argument_node[:blocks][:value][:reachable]).to be_nil
          expect(children(argument_node, :value).size).to eq(1)

          expect(local_variable_read_node[:kind]).to eq(:local_variable_read)
          expect(local_variable_read_node[:line]).to eql(8)
          expect(local_variable_read_node[:fields].compact.size).to eq(2)
          expect(local_variable_read_node[:fields].fetch(:variable)).to eql(return_value3.fetch(:id))
          expect(local_variable_read_node[:fields].fetch(:type)).to eq(:Int32)
          expect(populated_blocks(local_variable_read_node)).to be_empty

          expect(argument_node2[:kind]).to eq(:argument)
          expect(argument_node2[:line]).to eql(8)
          expect(argument_node2[:fields].compact.size).to eq(2)
          expect(argument_node2[:fields].fetch(:name)).to eq(:b)
          expect(argument_node2[:fields].fetch(:parameter)).to eql(b_definition2.fetch(:id))
          expect(populated_blocks(argument_node2).keys).to contain_exactly(:value)
          expect(argument_node2[:blocks][:value][:reachable]).to be_nil
          expect(children(argument_node2, :value).size).to eq(1)

          expect(local_variable_read_node2[:kind]).to eq(:local_variable_read)
          expect(local_variable_read_node2[:line]).to eql(8)
          expect(local_variable_read_node2[:fields].compact.size).to eq(2)
          expect(local_variable_read_node2[:fields].fetch(:variable)).to eql(b_definition.fetch(:id))
          expect(local_variable_read_node2[:fields].fetch(:type)).to eq(:Float)
          expect(populated_blocks(local_variable_read_node2)).to be_empty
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

          expect(foo_class[:kind]).to eq(:class)
          expect(foo_class[:line]).to eql(11)
          expect(foo_class[:fields].compact.size).to eq(1)
          expect(foo_class[:fields].fetch(:ancestors)).to eq(%i[Foo Object BasicObject])
          expect(populated_blocks(foo_class).keys).to contain_exactly(:constant_path, :body)
          expect(foo_class[:blocks][:constant_path][:reachable]).to be_nil
          expect(children(foo_class, :constant_path).size).to eq(1)

          expect(constant_read_node4[:kind]).to eq(:constant_read)
          expect(constant_read_node4[:line]).to eql(11)
          expect(constant_read_node4[:fields].compact.size).to eq(2)
          expect(constant_read_node4[:fields].fetch(:name)).to eq(:Foo)
          expect(constant_read_node4[:fields].fetch(:qualified)).to be(false)
          expect(populated_blocks(constant_read_node4)).to be_empty
          expect(children(foo_class, :body).size).to eq(1)

          expect(foo_class_scope[:kind]).to eq(:scope)
          expect(foo_class_scope[:line]).to eql(11)
          expect(foo_class_scope[:fields].compact).to be_empty
          expect(populated_blocks(foo_class_scope).keys).to contain_exactly(:variables, :body)
          expect(foo_class_scope[:blocks][:variables][:reachable]).to be_nil
          expect(children(foo_class_scope, :variables).size).to eq(1)

          expect(variable_definition_node6[:kind]).to eq(:variable_definition)
          expect(variable_definition_node6[:line]).to be_nil
          expect(variable_definition_node6[:fields].compact.size).to eq(2)
          expect(variable_definition_node6[:fields].fetch(:name)).to eq(:self)
          expect(variable_definition_node6[:fields].fetch(:type)).to eq(:"#<Class:Foo>")
          expect(populated_blocks(variable_definition_node6)).to be_empty
          expect(children(foo_class_scope, :body).size).to eq(1)

          expect(initialize_method2[:kind]).to eq(:method_definition)
          expect(initialize_method2[:line]).to eql(12)
          expect(initialize_method2[:fields].compact.size).to eq(4)
          expect(initialize_method2[:fields].fetch(:name)).to eq(:initialize)
          expect(initialize_method2[:fields].fetch(:kind)).to eq(:def)
          expect(initialize_method2[:fields].fetch(:forwarding)).to be(false)
          expect(initialize_method2[:fields].fetch(:return_variable)).to eql(return_value4.fetch(:id))
          expect(populated_blocks(initialize_method2).keys).to contain_exactly(*initialize_method_block_names)
          expect(initialize_method2[:blocks][:positional_parameters][:reachable]).to be_nil
          expect(children(initialize_method2, :positional_parameters).size).to eq(1)

          expect(parameter_node3[:kind]).to eq(:parameter)
          expect(parameter_node3[:line]).to eql(12)
          expect(parameter_node3[:fields].compact.size).to eq(1)
          expect(parameter_node3[:fields].fetch(:variable)).to eql(a_definition.fetch(:id))
          expect(populated_blocks(parameter_node3)).to be_empty
          expect(initialize_method2[:blocks][:keyword_parameters][:reachable]).to be_nil
          expect(children(initialize_method2, :keyword_parameters).size).to eq(1)

          expect(parameter_node4[:kind]).to eq(:parameter)
          expect(parameter_node4[:line]).to eql(12)
          expect(parameter_node4[:fields].compact.size).to eq(1)
          expect(parameter_node4[:fields].fetch(:variable)).to eql(b_definition2.fetch(:id))
          expect(populated_blocks(parameter_node4)).to be_empty
          expect(initialize_method2[:blocks][:body][:reachable]).to be_nil
          expect(children(initialize_method2, :body).size).to eq(1)

          expect(initialize_method2_scope[:kind]).to eq(:scope)
          expect(initialize_method2_scope[:line]).to eql(12)
          expect(initialize_method2_scope[:fields].compact).to be_empty
          expect(populated_blocks(initialize_method2_scope).keys).to contain_exactly(:variables)
          expect(initialize_method2_scope[:blocks][:variables][:reachable]).to be_nil
          expect(children(initialize_method2_scope, :variables).size).to eq(4)

          expect(variable_definition_node7[:kind]).to eq(:variable_definition)
          expect(variable_definition_node7[:line]).to be_nil
          expect(variable_definition_node7[:fields].compact.size).to eq(2)
          expect(variable_definition_node7[:fields].fetch(:name)).to eq(:self)
          expect(variable_definition_node7[:fields].fetch(:type)).to eq(:Foo)
          expect(populated_blocks(variable_definition_node7)).to be_empty

          expect(a_definition[:kind]).to eq(:variable_definition)
          expect(a_definition[:line]).to be_nil
          expect(a_definition[:fields].compact.size).to eq(2)
          expect(a_definition[:fields].fetch(:name)).to eq(:a)
          expect(a_definition[:fields].fetch(:type)).to eq(:Int32)
          expect(populated_blocks(a_definition)).to be_empty

          expect(b_definition2[:kind]).to eq(:variable_definition)
          expect(b_definition2[:line]).to be_nil
          expect(b_definition2[:fields].compact.size).to eq(2)
          expect(b_definition2[:fields].fetch(:name)).to eq(:b)
          expect(b_definition2[:fields].fetch(:type)).to eq(:Float)
          expect(populated_blocks(b_definition2)).to be_empty

          expect(return_value4[:kind]).to eq(:variable_definition)
          expect(return_value4[:line]).to be_nil
          expect(return_value4[:fields].compact.size).to eq(1)
          expect(return_value4[:fields].fetch(:type)).to eq(:nil)
          expect(populated_blocks(return_value4)).to be_empty

          expect(write_f[:kind]).to eq(:write)
          expect(write_f[:line]).to eql(15)
          expect(write_f[:fields].compact).to be_empty
          expect(populated_blocks(write_f).keys).to contain_exactly(:target, :value)
          expect(write_f[:blocks][:target][:reachable]).to be_nil
          expect(children(write_f, :target).size).to eq(1)

          expect(local_variable_target_node[:kind]).to eq(:local_variable_target)
          expect(local_variable_target_node[:line]).to eql(15)
          expect(local_variable_target_node[:fields].compact.size).to eq(1)
          expect(local_variable_target_node[:fields].fetch(:variable)).to eql(f_definition.fetch(:id))
          expect(populated_blocks(local_variable_target_node)).to be_empty
          expect(children(write_f, :value).size).to eq(1)

          expect(new_call[:kind]).to eq(:call)
          expect(new_call[:line]).to eql(15)
          expect(new_call[:fields].compact.size).to eq(6)
          expect(new_call[:fields].fetch(:name)).to eq(:new)
          expect(new_call[:fields].fetch(:safe_navigation)).to be(false)
          expect(new_call[:fields].fetch(:forwarding)).to be(false)
          expect(new_call[:fields].fetch(:attribute_write)).to be(false)
          expect(new_call[:fields].fetch(:callee)).to eql(new_method.fetch(:id))
          expect(new_call[:fields].fetch(:type)).to eq(:Foo)
          expect(populated_blocks(new_call).keys).to contain_exactly(:receiver, :arguments)
          expect(new_call[:blocks][:receiver][:reachable]).to be_nil
          expect(children(new_call, :receiver).size).to eq(1)

          expect(constant_read_node5[:kind]).to eq(:constant_read)
          expect(constant_read_node5[:line]).to eql(15)
          expect(constant_read_node5[:fields].compact.size).to eq(4)
          expect(constant_read_node5[:fields].fetch(:name)).to eq(:Foo)
          expect(constant_read_node5[:fields].fetch(:qualified)).to be(false)
          expect(constant_read_node5[:fields].fetch(:type)).to eq(:"#<Class:Foo>")
          expect(constant_read_node5[:fields].fetch(:owners)).to match([:Object])
          expect(populated_blocks(constant_read_node5)).to be_empty
          expect(new_call[:blocks][:arguments][:reachable]).to be_nil
          expect(children(new_call, :arguments).size).to eq(2)

          expect(argument_node3[:kind]).to eq(:argument)
          expect(argument_node3[:line]).to eql(15)
          expect(argument_node3[:fields].compact.size).to eq(1)
          expect(argument_node3[:fields].fetch(:parameter)).to eql(return_value3.fetch(:id))
          expect(populated_blocks(argument_node3).keys).to contain_exactly(:value)
          expect(argument_node3[:blocks][:value][:reachable]).to be_nil
          expect(children(argument_node3, :value).size).to eq(1)

          expect(integer_node[:kind]).to eq(:integer)
          expect(integer_node[:line]).to eql(15)
          expect(integer_node[:fields].compact.size).to eq(1)
          expect(integer_node[:fields].fetch(:value)).to eql(1)
          expect(populated_blocks(integer_node)).to be_empty

          expect(argument_node4[:kind]).to eq(:argument)
          expect(argument_node4[:line]).to eql(15)
          expect(argument_node4[:fields].compact.size).to eq(2)
          expect(argument_node4[:fields].fetch(:name)).to eq(:b)
          expect(argument_node4[:fields].fetch(:parameter)).to eql(b_definition.fetch(:id))
          expect(populated_blocks(argument_node4).keys).to contain_exactly(:value)
          expect(argument_node4[:blocks][:value][:reachable]).to be_nil
          expect(children(argument_node4, :value).size).to eq(1)

          expect(float_node[:kind]).to eq(:float)
          expect(float_node[:line]).to eql(15)
          expect(float_node[:fields].compact.size).to eq(1)
          expect(float_node[:fields].fetch(:value)).to eq("2.5")
          expect(populated_blocks(float_node)).to be_empty
        end
      end

      context "with a block that initialize yields to" do
        let(:source) { <<~RUBY }
          #{class_new_prelude}class Foo
            def initialize(n)
              @v = yield(n)
            end
            def v = @v
          end
          x = Foo.new(1) { |a| a }
          y = x.v
        RUBY

        let(:yields) { nodes_of_kind(tree, :yield) }
        let(:block) { nodes_of_kind(tree, :block).fetch(0) }
        let(:reads) { nodes_of_kind(block, :local_variable_read) }

        it { expect(variable_definitions.map { it[:fields].fetch(:type) }).to eq(%i[Object Foo Int32?]) }
        it { expect(yields.map { it[:fields].fetch(:type) }).to eq(%i[Int32]) }
        it { expect(reads.map { it[:fields].fetch(:type) }).to eq(%i[Int32]) }
      end

      context "with a block that breaks out of new" do
        let(:source) { <<~RUBY }
          #{class_new_prelude}class Foo
            def initialize(flag)
              yield if flag
            end
          end
          x = Foo.new(true) { break nil }
        RUBY

        it { expect(variable_definitions.map { it[:fields].fetch(:type) }).to eq(%i[Object Foo?]) }
      end

      context "with a block that always breaks out of new" do
        let(:source) { <<~RUBY }
          #{class_new_prelude}class Foo
            def initialize
              @v = yield
            end
          end
          x = Foo.new { break 2 }
        RUBY

        let(:new_method) { nodes_of_kind(tree, :method_definition).find { it[:fields][:name] == :new } }
        let(:result) { children(children(new_method, :body).fetch(0), :variables).fetch(1) }

        it { expect(variable_definitions.map { it[:fields].fetch(:type) }).to eq(%i[Object Int32]) }
        it { expect(result[:fields].fetch(:type)).to eq(:never) }
      end

      context "with an initialize that creates another object of its class" do
        let(:source) { <<~RUBY }
          #{class_new_prelude}class Foo
            def initialize(flag)
              @next = flag ? Foo.new(false) : nil
            end
            def next = @next
          end
          x = Foo.new(true)
          y = x.next
        RUBY

        it { expect(variable_definitions.map { it[:fields].fetch(:type) }).to eq(%i[Object Foo Foo?]) }
      end

      context "with a class that does not define initialize" do
        let(:source) { <<~RUBY }
          #{class_new_prelude}class Bar
          end
          b = Bar.new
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
        let(:b_definition) { variable_definitions.fetch(1) }
        let(:object_class) { statements.fetch(1) }
        let(:bar_class) { statements.fetch(3) }
        let(:write_b) { statements.fetch(4) }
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
        let(:constant_read_node4) { children(bar_class, :constant_path).fetch(0) }
        let(:scope_node2) { children(bar_class, :body).fetch(0) }
        let(:variable_definition_node6) { children(scope_node2, :variables).fetch(0) }
        let(:local_variable_target_node) { children(write_b, :target).fetch(0) }
        let(:call_node) { children(write_b, :value).fetch(0) }
        let(:constant_read_node5) { children(call_node, :receiver).fetch(0) }

        it do # rubocop:disable Metrics/BlockLength
          expect(variable_definitions.size).to eq(2)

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
          expect(b_definition[:fields].fetch(:type)).to eq(:Bar)
          expect(populated_blocks(b_definition)).to be_empty
          expect(statements.size).to eq(5)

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
          expect(variable_definition_node2[:fields].fetch(:type)).to eq(:Bar)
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
          expect(variable_definition_node5[:fields].fetch(:type)).to eq(:"#<Class:Bar>")
          expect(populated_blocks(variable_definition_node5)).to be_empty

          expect(return_value2[:kind]).to eq(:variable_definition)
          expect(return_value2[:line]).to be_nil
          expect(return_value2[:fields].compact.size).to eq(1)
          expect(return_value2[:fields].fetch(:type)).to eq(:Bar)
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

          expect(bar_class[:kind]).to eq(:class)
          expect(bar_class[:line]).to eql(11)
          expect(bar_class[:fields].compact.size).to eq(2)
          expect(bar_class[:fields].fetch(:type)).to eq(:nil)
          expect(bar_class[:fields].fetch(:ancestors)).to eq(%i[Bar Object BasicObject])
          expect(populated_blocks(bar_class).keys).to contain_exactly(:constant_path, :body)
          expect(bar_class[:blocks][:constant_path][:reachable]).to be_nil
          expect(children(bar_class, :constant_path).size).to eq(1)

          expect(constant_read_node4[:kind]).to eq(:constant_read)
          expect(constant_read_node4[:line]).to eql(11)
          expect(constant_read_node4[:fields].compact.size).to eq(2)
          expect(constant_read_node4[:fields].fetch(:name)).to eq(:Bar)
          expect(constant_read_node4[:fields].fetch(:qualified)).to be(false)
          expect(populated_blocks(constant_read_node4)).to be_empty
          expect(bar_class[:blocks][:body][:reachable]).to be_nil
          expect(children(bar_class, :body).size).to eq(1)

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
          expect(variable_definition_node6[:fields].fetch(:type)).to eq(:"#<Class:Bar>")
          expect(populated_blocks(variable_definition_node6)).to be_empty

          expect(write_b[:kind]).to eq(:write)
          expect(write_b[:line]).to eql(13)
          expect(write_b[:fields].compact).to be_empty
          expect(populated_blocks(write_b).keys).to contain_exactly(:target, :value)
          expect(write_b[:blocks][:target][:reachable]).to be_nil
          expect(children(write_b, :target).size).to eq(1)

          expect(local_variable_target_node[:kind]).to eq(:local_variable_target)
          expect(local_variable_target_node[:line]).to eql(13)
          expect(local_variable_target_node[:fields].compact.size).to eq(1)
          expect(local_variable_target_node[:fields].fetch(:variable)).to eql(b_definition.fetch(:id))
          expect(populated_blocks(local_variable_target_node)).to be_empty
          expect(children(write_b, :value).size).to eq(1)

          expect(call_node[:kind]).to eq(:call)
          expect(call_node[:line]).to eql(13)
          expect(call_node[:fields].compact.size).to eq(6)
          expect(call_node[:fields].fetch(:name)).to eq(:new)
          expect(call_node[:fields].fetch(:safe_navigation)).to be(false)
          expect(call_node[:fields].fetch(:forwarding)).to be(false)
          expect(call_node[:fields].fetch(:attribute_write)).to be(false)
          expect(call_node[:fields].fetch(:callee)).to eql(new_method.fetch(:id))
          expect(call_node[:fields].fetch(:type)).to eq(:Bar)
          expect(populated_blocks(call_node).keys).to contain_exactly(:receiver)
          expect(call_node[:blocks][:receiver][:reachable]).to be_nil
          expect(children(call_node, :receiver).size).to eq(1)

          expect(constant_read_node5[:kind]).to eq(:constant_read)
          expect(constant_read_node5[:line]).to eql(13)
          expect(constant_read_node5[:fields].compact.size).to eq(4)
          expect(constant_read_node5[:fields].fetch(:name)).to eq(:Bar)
          expect(constant_read_node5[:fields].fetch(:qualified)).to be(false)
          expect(constant_read_node5[:fields].fetch(:type)).to eq(:"#<Class:Bar>")
          expect(constant_read_node5[:fields].fetch(:owners)).to match([:Object])
          expect(populated_blocks(constant_read_node5)).to be_empty
        end
      end

      context "with two classes that create their objects" do
        let(:source) { <<~RUBY }
          #{class_new_prelude}class Foo
            def initialize(a, b:)
            end
          end
          class Bar
          end
          f = Foo.new(1, b: 2.5)
          b = Bar.new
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
        let(:return_value3) { children(new_method_scope, :variables).fetch(3) }
        let(:b_definition) { children(new_method_scope, :variables).fetch(4) }
        let(:foo_class) { statements.fetch(3) }
        let(:foo_class_scope) { children(foo_class, :body).fetch(0) }
        let(:initialize_method2) { children(foo_class_scope, :body).fetch(0) }
        let(:initialize_method2_scope) { children(initialize_method2, :body).fetch(0) }
        let(:a_definition) { children(initialize_method2_scope, :variables).fetch(1) }
        let(:b_definition2) { children(initialize_method2_scope, :variables).fetch(2) }
        let(:new_method2) { children(class_class_scope, :body).fetch(1) }
        let(:new_method2_scope) { children(new_method2, :body).fetch(0) }
        let(:return_value4) { children(new_method2_scope, :variables).fetch(1) }
        let(:return_value5) { children(initialize_method2_scope, :variables).fetch(3) }
        let(:f_definition) { variable_definitions.fetch(1) }
        let(:b_definition3) { variable_definitions.fetch(2) }
        let(:object_class) { statements.fetch(1) }
        let(:new_instance_node) { children(new_method_scope, :body).fetch(0) }
        let(:new_block_parameter) { children(new_method, :block_parameter).fetch(0) }
        let(:new_block_definition) { children(new_method_scope, :variables).fetch(2) }
        let(:new_block_argument) { children(new_instance_node, :block).fetch(0) }
        let(:new_block_read) { children(new_block_argument, :expression).fetch(0) }
        let(:bar_class) { statements.fetch(4) }
        let(:write_f) { statements.fetch(5) }
        let(:new_call) { children(write_f, :value).fetch(0) }
        let(:write_b) { statements.fetch(6) }
        let(:constant_read_node) { children(basic_object_class, :constant_path).fetch(0) }
        let(:variable_definition_node) { children(basic_object_class_scope, :variables).fetch(0) }
        let(:variable_definition_node2) { children(initialize_method_scope, :variables).fetch(0) }
        let(:constant_read_node2) { children(object_class, :constant_path).fetch(0) }
        let(:scope_node) { children(object_class, :body).fetch(0) }
        let(:variable_definition_node3) { children(scope_node, :variables).fetch(0) }
        let(:constant_read_node3) { children(class_class, :constant_path).fetch(0) }
        let(:variable_definition_node4) { children(class_class_scope, :variables).fetch(0) }
        let(:new_method_block_names) { %i[positional_parameters keyword_parameters block_parameter body] }
        let(:initialize_method_block_names) { %i[positional_parameters keyword_parameters body] }
        let(:parameter_node) { children(new_method, :positional_parameters).fetch(0) }
        let(:parameter_node2) { children(new_method, :keyword_parameters).fetch(0) }
        let(:variable_definition_node5) { children(new_method_scope, :variables).fetch(0) }
        let(:argument_node) { children(new_instance_node, :arguments).fetch(0) }
        let(:local_variable_read_node) { children(argument_node, :value).fetch(0) }
        let(:argument_node2) { children(new_instance_node, :arguments).fetch(1) }
        let(:local_variable_read_node2) { children(argument_node2, :value).fetch(0) }
        let(:variable_definition_node6) { children(new_method2_scope, :variables).fetch(0) }
        let(:new_instance_node2) { children(new_method2_scope, :body).fetch(0) }
        let(:new_method2_block_parameter) { children(new_method2, :block_parameter).fetch(0) }
        let(:new_method2_block_definition) { children(new_method2_scope, :variables).fetch(2) }
        let(:new_method2_block_argument) { children(new_instance_node2, :block).fetch(0) }
        let(:new_method2_block_read) { children(new_method2_block_argument, :expression).fetch(0) }
        let(:constant_read_node4) { children(foo_class, :constant_path).fetch(0) }
        let(:variable_definition_node7) { children(foo_class_scope, :variables).fetch(0) }
        let(:parameter_node3) { children(initialize_method2, :positional_parameters).fetch(0) }
        let(:parameter_node4) { children(initialize_method2, :keyword_parameters).fetch(0) }
        let(:variable_definition_node8) { children(initialize_method2_scope, :variables).fetch(0) }
        let(:constant_read_node5) { children(bar_class, :constant_path).fetch(0) }
        let(:scope_node2) { children(bar_class, :body).fetch(0) }
        let(:variable_definition_node9) { children(scope_node2, :variables).fetch(0) }
        let(:local_variable_target_node) { children(write_f, :target).fetch(0) }
        let(:constant_read_node6) { children(new_call, :receiver).fetch(0) }
        let(:argument_node3) { children(new_call, :arguments).fetch(0) }
        let(:integer_node) { children(argument_node3, :value).fetch(0) }
        let(:argument_node4) { children(new_call, :arguments).fetch(1) }
        let(:float_node) { children(argument_node4, :value).fetch(0) }
        let(:local_variable_target_node2) { children(write_b, :target).fetch(0) }
        let(:call_node) { children(write_b, :value).fetch(0) }
        let(:constant_read_node7) { children(call_node, :receiver).fetch(0) }

        it do # rubocop:disable Metrics/BlockLength
          expect(variable_definitions.size).to eq(3)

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
          expect(f_definition[:fields].fetch(:type)).to eq(:Foo)
          expect(populated_blocks(f_definition)).to be_empty

          expect(b_definition3[:kind]).to eq(:variable_definition)
          expect(b_definition3[:line]).to be_nil
          expect(b_definition3[:fields].compact.size).to eq(2)
          expect(b_definition3[:fields].fetch(:name)).to eq(:b)
          expect(b_definition3[:fields].fetch(:type)).to eq(:Bar)
          expect(populated_blocks(b_definition3)).to be_empty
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
          expect(variable_definition_node2[:fields].fetch(:type)).to eq(:Bar)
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
          expect(children(class_class_scope, :body).size).to eq(2)

          expect(new_method[:kind]).to eq(:method_definition)
          expect(new_method[:line]).to eql(7)
          expect(new_method[:fields].compact.size).to eq(4)
          expect(new_method[:fields].fetch(:name)).to eq(:new)
          expect(new_method[:fields].fetch(:kind)).to eq(:def)
          expect(new_method[:fields].fetch(:forwarding)).to be(true)
          expect(new_method[:fields].fetch(:return_variable)).to eql(return_value2.fetch(:id))
          expect(populated_blocks(new_method).keys).to contain_exactly(*new_method_block_names)
          expect(new_method[:blocks][:positional_parameters][:reachable]).to be_nil
          expect(children(new_method, :positional_parameters).size).to eq(1)

          expect(parameter_node[:kind]).to eq(:parameter)
          expect(parameter_node[:line]).to be_nil
          expect(parameter_node[:fields].compact.size).to eq(1)
          expect(parameter_node[:fields].fetch(:variable)).to eql(return_value3.fetch(:id))
          expect(populated_blocks(parameter_node)).to be_empty
          expect(new_method[:blocks][:keyword_parameters][:reachable]).to be_nil
          expect(children(new_method, :keyword_parameters).size).to eq(1)

          expect(parameter_node2[:kind]).to eq(:parameter)
          expect(parameter_node2[:line]).to be_nil
          expect(parameter_node2[:fields].compact.size).to eq(1)
          expect(parameter_node2[:fields].fetch(:variable)).to eql(b_definition.fetch(:id))
          expect(populated_blocks(parameter_node2)).to be_empty
          expect(new_method[:blocks][:block_parameter][:reachable]).to be_nil
          expect(children(new_method, :block_parameter).size).to eq(1)

          expect(new_block_parameter[:kind]).to eq(:parameter)
          expect(new_block_parameter[:line]).to be_nil
          expect(new_block_parameter[:fields].compact.size).to eq(1)
          expect(new_block_parameter[:fields].fetch(:variable)).to eql(new_block_definition.fetch(:id))
          expect(populated_blocks(new_block_parameter)).to be_empty
          expect(children(new_method, :body).size).to eq(1)

          expect(new_method_scope[:kind]).to eq(:scope)
          expect(new_method_scope[:line]).to eql(7)
          expect(new_method_scope[:fields].compact).to be_empty
          expect(populated_blocks(new_method_scope).keys).to contain_exactly(:variables, :body)
          expect(new_method_scope[:blocks][:variables][:reachable]).to be_nil
          expect(children(new_method_scope, :variables).size).to eq(5)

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

          expect(return_value3[:kind]).to eq(:variable_definition)
          expect(return_value3[:line]).to be_nil
          expect(return_value3[:fields].compact.size).to eq(1)
          expect(return_value3[:fields].fetch(:type)).to eq(:Int32)
          expect(populated_blocks(return_value3)).to be_empty

          expect(b_definition[:kind]).to eq(:variable_definition)
          expect(b_definition[:line]).to be_nil
          expect(b_definition[:fields].compact.size).to eq(2)
          expect(b_definition[:fields].fetch(:name)).to eq(:b)
          expect(b_definition[:fields].fetch(:type)).to eq(:Float)
          expect(populated_blocks(b_definition)).to be_empty
          expect(children(new_method_scope, :body).size).to eq(1)

          expect(new_instance_node[:kind]).to eq(:new_instance)
          expect(new_instance_node[:line]).to eql(8)
          expect(new_instance_node[:fields].compact.size).to eq(2)
          expect(new_instance_node[:fields].fetch(:forwarding)).to be(true)
          expect(new_instance_node[:fields].fetch(:callee)).to eql(initialize_method2.fetch(:id))
          expect(populated_blocks(new_instance_node).keys).to contain_exactly(:arguments, :block)
          expect(new_instance_node[:blocks][:arguments][:reachable]).to be_nil
          expect(children(new_instance_node, :arguments).size).to eq(2)

          expect(argument_node[:kind]).to eq(:argument)
          expect(argument_node[:line]).to eql(8)
          expect(argument_node[:fields].compact.size).to eq(1)
          expect(argument_node[:fields].fetch(:parameter)).to eql(a_definition.fetch(:id))
          expect(populated_blocks(argument_node).keys).to contain_exactly(:value)
          expect(argument_node[:blocks][:value][:reachable]).to be_nil
          expect(children(argument_node, :value).size).to eq(1)

          expect(local_variable_read_node[:kind]).to eq(:local_variable_read)
          expect(local_variable_read_node[:line]).to eql(8)
          expect(local_variable_read_node[:fields].compact.size).to eq(2)
          expect(local_variable_read_node[:fields].fetch(:variable)).to eql(return_value3.fetch(:id))
          expect(local_variable_read_node[:fields].fetch(:type)).to eq(:Int32)
          expect(populated_blocks(local_variable_read_node)).to be_empty

          expect(argument_node2[:kind]).to eq(:argument)
          expect(argument_node2[:line]).to eql(8)
          expect(argument_node2[:fields].compact.size).to eq(2)
          expect(argument_node2[:fields].fetch(:name)).to eq(:b)
          expect(argument_node2[:fields].fetch(:parameter)).to eql(b_definition2.fetch(:id))
          expect(populated_blocks(argument_node2).keys).to contain_exactly(:value)
          expect(argument_node2[:blocks][:value][:reachable]).to be_nil
          expect(children(argument_node2, :value).size).to eq(1)

          expect(local_variable_read_node2[:kind]).to eq(:local_variable_read)
          expect(local_variable_read_node2[:line]).to eql(8)
          expect(local_variable_read_node2[:fields].compact.size).to eq(2)
          expect(local_variable_read_node2[:fields].fetch(:variable)).to eql(b_definition.fetch(:id))
          expect(local_variable_read_node2[:fields].fetch(:type)).to eq(:Float)
          expect(populated_blocks(local_variable_read_node2)).to be_empty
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
          expect(new_method2[:fields].fetch(:return_variable)).to eql(return_value4.fetch(:id))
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

          expect(variable_definition_node6[:kind]).to eq(:variable_definition)
          expect(variable_definition_node6[:line]).to be_nil
          expect(variable_definition_node6[:fields].compact.size).to eq(2)
          expect(variable_definition_node6[:fields].fetch(:name)).to eq(:self)
          expect(variable_definition_node6[:fields].fetch(:type)).to eq(:"#<Class:Bar>")
          expect(populated_blocks(variable_definition_node6)).to be_empty

          expect(return_value4[:kind]).to eq(:variable_definition)
          expect(return_value4[:line]).to be_nil
          expect(return_value4[:fields].compact.size).to eq(1)
          expect(return_value4[:fields].fetch(:type)).to eq(:Bar)
          expect(populated_blocks(return_value4)).to be_empty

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
          expect(new_instance_node2[:fields].fetch(:callee)).to eql(initialize_method.fetch(:id))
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

          expect(foo_class[:kind]).to eq(:class)
          expect(foo_class[:line]).to eql(11)
          expect(foo_class[:fields].compact.size).to eq(1)
          expect(foo_class[:fields].fetch(:ancestors)).to eq(%i[Foo Object BasicObject])
          expect(populated_blocks(foo_class).keys).to contain_exactly(:constant_path, :body)
          expect(foo_class[:blocks][:constant_path][:reachable]).to be_nil
          expect(children(foo_class, :constant_path).size).to eq(1)

          expect(constant_read_node4[:kind]).to eq(:constant_read)
          expect(constant_read_node4[:line]).to eql(11)
          expect(constant_read_node4[:fields].compact.size).to eq(2)
          expect(constant_read_node4[:fields].fetch(:name)).to eq(:Foo)
          expect(constant_read_node4[:fields].fetch(:qualified)).to be(false)
          expect(populated_blocks(constant_read_node4)).to be_empty
          expect(children(foo_class, :body).size).to eq(1)

          expect(foo_class_scope[:kind]).to eq(:scope)
          expect(foo_class_scope[:line]).to eql(11)
          expect(foo_class_scope[:fields].compact).to be_empty
          expect(populated_blocks(foo_class_scope).keys).to contain_exactly(:variables, :body)
          expect(foo_class_scope[:blocks][:variables][:reachable]).to be_nil
          expect(children(foo_class_scope, :variables).size).to eq(1)

          expect(variable_definition_node7[:kind]).to eq(:variable_definition)
          expect(variable_definition_node7[:line]).to be_nil
          expect(variable_definition_node7[:fields].compact.size).to eq(2)
          expect(variable_definition_node7[:fields].fetch(:name)).to eq(:self)
          expect(variable_definition_node7[:fields].fetch(:type)).to eq(:"#<Class:Foo>")
          expect(populated_blocks(variable_definition_node7)).to be_empty
          expect(children(foo_class_scope, :body).size).to eq(1)

          expect(initialize_method2[:kind]).to eq(:method_definition)
          expect(initialize_method2[:line]).to eql(12)
          expect(initialize_method2[:fields].compact.size).to eq(4)
          expect(initialize_method2[:fields].fetch(:name)).to eq(:initialize)
          expect(initialize_method2[:fields].fetch(:kind)).to eq(:def)
          expect(initialize_method2[:fields].fetch(:forwarding)).to be(false)
          expect(initialize_method2[:fields].fetch(:return_variable)).to eql(return_value5.fetch(:id))
          expect(populated_blocks(initialize_method2).keys).to contain_exactly(*initialize_method_block_names)
          expect(initialize_method2[:blocks][:positional_parameters][:reachable]).to be_nil
          expect(children(initialize_method2, :positional_parameters).size).to eq(1)

          expect(parameter_node3[:kind]).to eq(:parameter)
          expect(parameter_node3[:line]).to eql(12)
          expect(parameter_node3[:fields].compact.size).to eq(1)
          expect(parameter_node3[:fields].fetch(:variable)).to eql(a_definition.fetch(:id))
          expect(populated_blocks(parameter_node3)).to be_empty
          expect(initialize_method2[:blocks][:keyword_parameters][:reachable]).to be_nil
          expect(children(initialize_method2, :keyword_parameters).size).to eq(1)

          expect(parameter_node4[:kind]).to eq(:parameter)
          expect(parameter_node4[:line]).to eql(12)
          expect(parameter_node4[:fields].compact.size).to eq(1)
          expect(parameter_node4[:fields].fetch(:variable)).to eql(b_definition2.fetch(:id))
          expect(populated_blocks(parameter_node4)).to be_empty
          expect(initialize_method2[:blocks][:body][:reachable]).to be_nil
          expect(children(initialize_method2, :body).size).to eq(1)

          expect(initialize_method2_scope[:kind]).to eq(:scope)
          expect(initialize_method2_scope[:line]).to eql(12)
          expect(initialize_method2_scope[:fields].compact).to be_empty
          expect(populated_blocks(initialize_method2_scope).keys).to contain_exactly(:variables)
          expect(initialize_method2_scope[:blocks][:variables][:reachable]).to be_nil
          expect(children(initialize_method2_scope, :variables).size).to eq(4)

          expect(variable_definition_node8[:kind]).to eq(:variable_definition)
          expect(variable_definition_node8[:line]).to be_nil
          expect(variable_definition_node8[:fields].compact.size).to eq(2)
          expect(variable_definition_node8[:fields].fetch(:name)).to eq(:self)
          expect(variable_definition_node8[:fields].fetch(:type)).to eq(:Foo)
          expect(populated_blocks(variable_definition_node8)).to be_empty

          expect(a_definition[:kind]).to eq(:variable_definition)
          expect(a_definition[:line]).to be_nil
          expect(a_definition[:fields].compact.size).to eq(2)
          expect(a_definition[:fields].fetch(:name)).to eq(:a)
          expect(a_definition[:fields].fetch(:type)).to eq(:Int32)
          expect(populated_blocks(a_definition)).to be_empty

          expect(b_definition2[:kind]).to eq(:variable_definition)
          expect(b_definition2[:line]).to be_nil
          expect(b_definition2[:fields].compact.size).to eq(2)
          expect(b_definition2[:fields].fetch(:name)).to eq(:b)
          expect(b_definition2[:fields].fetch(:type)).to eq(:Float)
          expect(populated_blocks(b_definition2)).to be_empty

          expect(return_value5[:kind]).to eq(:variable_definition)
          expect(return_value5[:line]).to be_nil
          expect(return_value5[:fields].compact.size).to eq(1)
          expect(return_value5[:fields].fetch(:type)).to eq(:nil)
          expect(populated_blocks(return_value5)).to be_empty

          expect(bar_class[:kind]).to eq(:class)
          expect(bar_class[:line]).to eql(15)
          expect(bar_class[:fields].compact.size).to eq(2)
          expect(bar_class[:fields].fetch(:type)).to eq(:nil)
          expect(bar_class[:fields].fetch(:ancestors)).to eq(%i[Bar Object BasicObject])
          expect(populated_blocks(bar_class).keys).to contain_exactly(:constant_path, :body)
          expect(bar_class[:blocks][:constant_path][:reachable]).to be_nil
          expect(children(bar_class, :constant_path).size).to eq(1)

          expect(constant_read_node5[:kind]).to eq(:constant_read)
          expect(constant_read_node5[:line]).to eql(15)
          expect(constant_read_node5[:fields].compact.size).to eq(2)
          expect(constant_read_node5[:fields].fetch(:name)).to eq(:Bar)
          expect(constant_read_node5[:fields].fetch(:qualified)).to be(false)
          expect(populated_blocks(constant_read_node5)).to be_empty
          expect(bar_class[:blocks][:body][:reachable]).to be_nil
          expect(children(bar_class, :body).size).to eq(1)

          expect(scope_node2[:kind]).to eq(:scope)
          expect(scope_node2[:line]).to eql(15)
          expect(scope_node2[:fields].compact).to be_empty
          expect(populated_blocks(scope_node2).keys).to contain_exactly(:variables)
          expect(scope_node2[:blocks][:variables][:reachable]).to be_nil
          expect(children(scope_node2, :variables).size).to eq(1)

          expect(variable_definition_node9[:kind]).to eq(:variable_definition)
          expect(variable_definition_node9[:line]).to be_nil
          expect(variable_definition_node9[:fields].compact.size).to eq(2)
          expect(variable_definition_node9[:fields].fetch(:name)).to eq(:self)
          expect(variable_definition_node9[:fields].fetch(:type)).to eq(:"#<Class:Bar>")
          expect(populated_blocks(variable_definition_node9)).to be_empty

          expect(write_f[:kind]).to eq(:write)
          expect(write_f[:line]).to eql(17)
          expect(write_f[:fields].compact).to be_empty
          expect(populated_blocks(write_f).keys).to contain_exactly(:target, :value)
          expect(write_f[:blocks][:target][:reachable]).to be_nil
          expect(children(write_f, :target).size).to eq(1)

          expect(local_variable_target_node[:kind]).to eq(:local_variable_target)
          expect(local_variable_target_node[:line]).to eql(17)
          expect(local_variable_target_node[:fields].compact.size).to eq(1)
          expect(local_variable_target_node[:fields].fetch(:variable)).to eql(f_definition.fetch(:id))
          expect(populated_blocks(local_variable_target_node)).to be_empty
          expect(children(write_f, :value).size).to eq(1)

          expect(new_call[:kind]).to eq(:call)
          expect(new_call[:line]).to eql(17)
          expect(new_call[:fields].compact.size).to eq(6)
          expect(new_call[:fields].fetch(:name)).to eq(:new)
          expect(new_call[:fields].fetch(:safe_navigation)).to be(false)
          expect(new_call[:fields].fetch(:forwarding)).to be(false)
          expect(new_call[:fields].fetch(:attribute_write)).to be(false)
          expect(new_call[:fields].fetch(:callee)).to eql(new_method.fetch(:id))
          expect(new_call[:fields].fetch(:type)).to eq(:Foo)
          expect(populated_blocks(new_call).keys).to contain_exactly(:receiver, :arguments)
          expect(new_call[:blocks][:receiver][:reachable]).to be_nil
          expect(children(new_call, :receiver).size).to eq(1)

          expect(constant_read_node6[:kind]).to eq(:constant_read)
          expect(constant_read_node6[:line]).to eql(17)
          expect(constant_read_node6[:fields].compact.size).to eq(4)
          expect(constant_read_node6[:fields].fetch(:name)).to eq(:Foo)
          expect(constant_read_node6[:fields].fetch(:qualified)).to be(false)
          expect(constant_read_node6[:fields].fetch(:type)).to eq(:"#<Class:Foo>")
          expect(constant_read_node6[:fields].fetch(:owners)).to match([:Object])
          expect(populated_blocks(constant_read_node6)).to be_empty
          expect(new_call[:blocks][:arguments][:reachable]).to be_nil
          expect(children(new_call, :arguments).size).to eq(2)

          expect(argument_node3[:kind]).to eq(:argument)
          expect(argument_node3[:line]).to eql(17)
          expect(argument_node3[:fields].compact.size).to eq(1)
          expect(argument_node3[:fields].fetch(:parameter)).to eql(return_value3.fetch(:id))
          expect(populated_blocks(argument_node3).keys).to contain_exactly(:value)
          expect(argument_node3[:blocks][:value][:reachable]).to be_nil
          expect(children(argument_node3, :value).size).to eq(1)

          expect(integer_node[:kind]).to eq(:integer)
          expect(integer_node[:line]).to eql(17)
          expect(integer_node[:fields].compact.size).to eq(1)
          expect(integer_node[:fields].fetch(:value)).to eql(1)
          expect(populated_blocks(integer_node)).to be_empty

          expect(argument_node4[:kind]).to eq(:argument)
          expect(argument_node4[:line]).to eql(17)
          expect(argument_node4[:fields].compact.size).to eq(2)
          expect(argument_node4[:fields].fetch(:name)).to eq(:b)
          expect(argument_node4[:fields].fetch(:parameter)).to eql(b_definition.fetch(:id))
          expect(populated_blocks(argument_node4).keys).to contain_exactly(:value)
          expect(argument_node4[:blocks][:value][:reachable]).to be_nil
          expect(children(argument_node4, :value).size).to eq(1)

          expect(float_node[:kind]).to eq(:float)
          expect(float_node[:line]).to eql(17)
          expect(float_node[:fields].compact.size).to eq(1)
          expect(float_node[:fields].fetch(:value)).to eq("2.5")
          expect(populated_blocks(float_node)).to be_empty

          expect(write_b[:kind]).to eq(:write)
          expect(write_b[:line]).to eql(18)
          expect(write_b[:fields].compact).to be_empty
          expect(populated_blocks(write_b).keys).to contain_exactly(:target, :value)
          expect(write_b[:blocks][:target][:reachable]).to be_nil
          expect(children(write_b, :target).size).to eq(1)

          expect(local_variable_target_node2[:kind]).to eq(:local_variable_target)
          expect(local_variable_target_node2[:line]).to eql(18)
          expect(local_variable_target_node2[:fields].compact.size).to eq(1)
          expect(local_variable_target_node2[:fields].fetch(:variable)).to eql(b_definition3.fetch(:id))
          expect(populated_blocks(local_variable_target_node2)).to be_empty
          expect(children(write_b, :value).size).to eq(1)

          expect(call_node[:kind]).to eq(:call)
          expect(call_node[:line]).to eql(18)
          expect(call_node[:fields].compact.size).to eq(6)
          expect(call_node[:fields].fetch(:name)).to eq(:new)
          expect(call_node[:fields].fetch(:safe_navigation)).to be(false)
          expect(call_node[:fields].fetch(:forwarding)).to be(false)
          expect(call_node[:fields].fetch(:attribute_write)).to be(false)
          expect(call_node[:fields].fetch(:callee)).to eql(new_method2.fetch(:id))
          expect(call_node[:fields].fetch(:type)).to eq(:Bar)
          expect(populated_blocks(call_node).keys).to contain_exactly(:receiver)
          expect(call_node[:blocks][:receiver][:reachable]).to be_nil
          expect(children(call_node, :receiver).size).to eq(1)

          expect(constant_read_node7[:kind]).to eq(:constant_read)
          expect(constant_read_node7[:line]).to eql(18)
          expect(constant_read_node7[:fields].compact.size).to eq(4)
          expect(constant_read_node7[:fields].fetch(:name)).to eq(:Bar)
          expect(constant_read_node7[:fields].fetch(:qualified)).to be(false)
          expect(constant_read_node7[:fields].fetch(:type)).to eq(:"#<Class:Bar>")
          expect(constant_read_node7[:fields].fetch(:owners)).to match([:Object])
          expect(populated_blocks(constant_read_node7)).to be_empty
        end
      end

      context "with Object.new" do
        let(:source) { <<~RUBY }
          #{class_new_prelude}o = Object.new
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
        let(:o_definition) { variable_definitions.fetch(1) }
        let(:object_class) { statements.fetch(1) }
        let(:write_o) { statements.fetch(3) }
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
        let(:local_variable_target_node) { children(write_o, :target).fetch(0) }
        let(:call_node) { children(write_o, :value).fetch(0) }
        let(:constant_read_node4) { children(call_node, :receiver).fetch(0) }

        it do # rubocop:disable Metrics/BlockLength
          expect(variable_definitions.size).to eq(2)

          expect(self_definition[:kind]).to eq(:variable_definition)
          expect(self_definition[:line]).to be_nil
          expect(self_definition[:fields].compact.size).to eq(2)
          expect(self_definition[:fields].fetch(:name)).to eq(:self)
          expect(self_definition[:fields].fetch(:type)).to eq(:Object)
          expect(populated_blocks(self_definition)).to be_empty

          expect(o_definition[:kind]).to eq(:variable_definition)
          expect(o_definition[:line]).to be_nil
          expect(o_definition[:fields].compact.size).to eq(2)
          expect(o_definition[:fields].fetch(:name)).to eq(:o)
          expect(o_definition[:fields].fetch(:type)).to eq(:Object)
          expect(populated_blocks(o_definition)).to be_empty
          expect(statements.size).to eq(4)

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
          expect(variable_definition_node2[:fields].fetch(:type)).to eq(:Object)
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
          expect(variable_definition_node5[:fields].fetch(:type)).to eq(:"#<Class:Object>")
          expect(populated_blocks(variable_definition_node5)).to be_empty

          expect(return_value2[:kind]).to eq(:variable_definition)
          expect(return_value2[:line]).to be_nil
          expect(return_value2[:fields].compact.size).to eq(1)
          expect(return_value2[:fields].fetch(:type)).to eq(:Object)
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

          expect(write_o[:kind]).to eq(:write)
          expect(write_o[:line]).to eql(11)
          expect(write_o[:fields].compact).to be_empty
          expect(populated_blocks(write_o).keys).to contain_exactly(:target, :value)
          expect(write_o[:blocks][:target][:reachable]).to be_nil
          expect(children(write_o, :target).size).to eq(1)

          expect(local_variable_target_node[:kind]).to eq(:local_variable_target)
          expect(local_variable_target_node[:line]).to eql(11)
          expect(local_variable_target_node[:fields].compact.size).to eq(1)
          expect(local_variable_target_node[:fields].fetch(:variable)).to eql(o_definition.fetch(:id))
          expect(populated_blocks(local_variable_target_node)).to be_empty
          expect(children(write_o, :value).size).to eq(1)

          expect(call_node[:kind]).to eq(:call)
          expect(call_node[:line]).to eql(11)
          expect(call_node[:fields].compact.size).to eq(6)
          expect(call_node[:fields].fetch(:name)).to eq(:new)
          expect(call_node[:fields].fetch(:safe_navigation)).to be(false)
          expect(call_node[:fields].fetch(:forwarding)).to be(false)
          expect(call_node[:fields].fetch(:attribute_write)).to be(false)
          expect(call_node[:fields].fetch(:callee)).to eql(new_method.fetch(:id))
          expect(call_node[:fields].fetch(:type)).to eq(:Object)
          expect(populated_blocks(call_node).keys).to contain_exactly(:receiver)
          expect(call_node[:blocks][:receiver][:reachable]).to be_nil
          expect(children(call_node, :receiver).size).to eq(1)

          expect(constant_read_node4[:kind]).to eq(:constant_read)
          expect(constant_read_node4[:line]).to eql(11)
          expect(constant_read_node4[:fields].compact.size).to eq(4)
          expect(constant_read_node4[:fields].fetch(:name)).to eq(:Object)
          expect(constant_read_node4[:fields].fetch(:qualified)).to be(false)
          expect(constant_read_node4[:fields].fetch(:type)).to eq(:"#<Class:Object>")
          expect(constant_read_node4[:fields].fetch(:owners)).to match([:Object])
          expect(populated_blocks(constant_read_node4)).to be_empty
        end
      end

      context "with classes whose initialize does not take the arguments of new" do
        let(:source) { <<~RUBY }
          #{class_new_prelude}class Foo
            def initialize(a) = nil
          end
          f = Foo.new
          g = Foo.new(1)
          class Bar
          end
          h = Bar.new(1)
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
        let(:foo_class) { statements.fetch(3) }
        let(:foo_class_scope) { children(foo_class, :body).fetch(0) }
        let(:initialize_method2) { children(foo_class_scope, :body).fetch(0) }
        let(:new_method2) { children(class_class_scope, :body).fetch(1) }
        let(:new_method2_scope) { children(new_method2, :body).fetch(0) }
        let(:return_value3) { children(new_method2_scope, :variables).fetch(1) }
        let(:return_value4) { children(new_method2_scope, :variables).fetch(3) }
        let(:initialize_method2_scope) { children(initialize_method2, :body).fetch(0) }
        let(:a_definition) { children(initialize_method2_scope, :variables).fetch(1) }
        let(:new_method3) { children(class_class_scope, :body).fetch(2) }
        let(:new_method3_scope) { children(new_method3, :body).fetch(0) }
        let(:return_value5) { children(new_method3_scope, :variables).fetch(1) }
        let(:return_value6) { children(new_method3_scope, :variables).fetch(3) }
        let(:return_value7) { children(initialize_method2_scope, :variables).fetch(2) }
        let(:f_definition) { variable_definitions.fetch(1) }
        let(:g_definition) { variable_definitions.fetch(2) }
        let(:h_definition) { variable_definitions.fetch(3) }
        let(:object_class) { statements.fetch(1) }
        let(:write_f) { statements.fetch(4) }
        let(:write_g) { statements.fetch(5) }
        let(:new_call) { children(write_g, :value).fetch(0) }
        let(:bar_class) { statements.fetch(6) }
        let(:write_h) { statements.fetch(7) }
        let(:new_call2) { children(write_h, :value).fetch(0) }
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
        let(:parameter_node) { children(new_method2, :positional_parameters).fetch(0) }
        let(:variable_definition_node6) { children(new_method2_scope, :variables).fetch(0) }
        let(:new_instance_node2) { children(new_method2_scope, :body).fetch(0) }
        let(:new_method2_block_parameter) { children(new_method2, :block_parameter).fetch(0) }
        let(:new_method2_block_definition) { children(new_method2_scope, :variables).fetch(2) }
        let(:new_method2_block_argument) { children(new_instance_node2, :block).fetch(0) }
        let(:new_method2_block_read) { children(new_method2_block_argument, :expression).fetch(0) }
        let(:argument_node) { children(new_instance_node2, :arguments).fetch(0) }
        let(:local_variable_read_node) { children(argument_node, :value).fetch(0) }
        let(:parameter_node2) { children(new_method3, :positional_parameters).fetch(0) }
        let(:variable_definition_node7) { children(new_method3_scope, :variables).fetch(0) }
        let(:new_instance_node3) { children(new_method3_scope, :body).fetch(0) }
        let(:new_method3_block_parameter) { children(new_method3, :block_parameter).fetch(0) }
        let(:new_method3_block_definition) { children(new_method3_scope, :variables).fetch(2) }
        let(:new_method3_block_argument) { children(new_instance_node3, :block).fetch(0) }
        let(:new_method3_block_read) { children(new_method3_block_argument, :expression).fetch(0) }
        let(:argument_node2) { children(new_instance_node3, :arguments).fetch(0) }
        let(:local_variable_read_node2) { children(argument_node2, :value).fetch(0) }
        let(:constant_read_node4) { children(foo_class, :constant_path).fetch(0) }
        let(:variable_definition_node8) { children(foo_class_scope, :variables).fetch(0) }
        let(:parameter_node3) { children(initialize_method2, :positional_parameters).fetch(0) }
        let(:variable_definition_node9) { children(initialize_method2_scope, :variables).fetch(0) }
        let(:nil_node) { children(initialize_method2_scope, :body).fetch(0) }
        let(:local_variable_target_node) { children(write_f, :target).fetch(0) }
        let(:call_node) { children(write_f, :value).fetch(0) }
        let(:constant_read_node5) { children(call_node, :receiver).fetch(0) }
        let(:local_variable_target_node2) { children(write_g, :target).fetch(0) }
        let(:constant_read_node6) { children(new_call, :receiver).fetch(0) }
        let(:argument_node3) { children(new_call, :arguments).fetch(0) }
        let(:integer_node) { children(argument_node3, :value).fetch(0) }
        let(:constant_read_node7) { children(bar_class, :constant_path).fetch(0) }
        let(:scope_node2) { children(bar_class, :body).fetch(0) }
        let(:variable_definition_node10) { children(scope_node2, :variables).fetch(0) }
        let(:local_variable_target_node3) { children(write_h, :target).fetch(0) }
        let(:constant_read_node8) { children(new_call2, :receiver).fetch(0) }
        let(:argument_node4) { children(new_call2, :arguments).fetch(0) }
        let(:integer_node2) { children(argument_node4, :value).fetch(0) }

        it do # rubocop:disable Metrics/BlockLength
          expect(variable_definitions.size).to eq(4)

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
          expect(f_definition[:fields].fetch(:type)).to eq(:nil)
          expect(populated_blocks(f_definition)).to be_empty

          expect(g_definition[:kind]).to eq(:variable_definition)
          expect(g_definition[:line]).to be_nil
          expect(g_definition[:fields].compact.size).to eq(2)
          expect(g_definition[:fields].fetch(:name)).to eq(:g)
          expect(g_definition[:fields].fetch(:type)).to eq(:Foo)
          expect(populated_blocks(g_definition)).to be_empty

          expect(h_definition[:kind]).to eq(:variable_definition)
          expect(h_definition[:line]).to be_nil
          expect(h_definition[:fields].compact.size).to eq(2)
          expect(h_definition[:fields].fetch(:name)).to eq(:h)
          expect(h_definition[:fields].fetch(:type)).to eq(:nil)
          expect(populated_blocks(h_definition)).to be_empty
          expect(statements.size).to eq(8)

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
          expect(children(class_class_scope, :body).size).to eq(3)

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
          expect(return_value2[:fields].fetch(:type)).to eq(:never)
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

          expect(new_method2[:kind]).to eq(:method_definition)
          expect(new_method2[:line]).to eql(7)
          expect(new_method2[:fields].compact.size).to eq(4)
          expect(new_method2[:fields].fetch(:name)).to eq(:new)
          expect(new_method2[:fields].fetch(:kind)).to eq(:def)
          expect(new_method2[:fields].fetch(:forwarding)).to be(true)
          expect(new_method2[:fields].fetch(:return_variable)).to eql(return_value3.fetch(:id))
          expect(populated_blocks(new_method2).keys).to contain_exactly(:positional_parameters, :block_parameter, :body)
          expect(new_method2[:blocks][:positional_parameters][:reachable]).to be_nil
          expect(children(new_method2, :positional_parameters).size).to eq(1)

          expect(parameter_node[:kind]).to eq(:parameter)
          expect(parameter_node[:line]).to be_nil
          expect(parameter_node[:fields].compact.size).to eq(1)
          expect(parameter_node[:fields].fetch(:variable)).to eql(return_value4.fetch(:id))
          expect(populated_blocks(parameter_node)).to be_empty
          expect(new_method2[:blocks][:block_parameter][:reachable]).to be_nil
          expect(children(new_method2, :block_parameter).size).to eq(1)

          expect(new_method2_block_parameter[:kind]).to eq(:parameter)
          expect(new_method2_block_parameter[:line]).to be_nil
          expect(new_method2_block_parameter[:fields].compact.size).to eq(1)
          expect(new_method2_block_parameter[:fields].fetch(:variable)).to eql(new_method2_block_definition.fetch(:id))
          expect(populated_blocks(new_method2_block_parameter)).to be_empty
          expect(children(new_method2, :body).size).to eq(1)

          expect(new_method2_scope[:kind]).to eq(:scope)
          expect(new_method2_scope[:line]).to eql(7)
          expect(new_method2_scope[:fields].compact).to be_empty
          expect(populated_blocks(new_method2_scope).keys).to contain_exactly(:variables, :body)
          expect(new_method2_scope[:blocks][:variables][:reachable]).to be_nil
          expect(children(new_method2_scope, :variables).size).to eq(4)

          expect(variable_definition_node6[:kind]).to eq(:variable_definition)
          expect(variable_definition_node6[:line]).to be_nil
          expect(variable_definition_node6[:fields].compact.size).to eq(2)
          expect(variable_definition_node6[:fields].fetch(:name)).to eq(:self)
          expect(variable_definition_node6[:fields].fetch(:type)).to eq(:"#<Class:Foo>")
          expect(populated_blocks(variable_definition_node6)).to be_empty

          expect(return_value3[:kind]).to eq(:variable_definition)
          expect(return_value3[:line]).to be_nil
          expect(return_value3[:fields].compact.size).to eq(1)
          expect(return_value3[:fields].fetch(:type)).to eq(:Foo)
          expect(populated_blocks(return_value3)).to be_empty

          expect(new_method2_block_definition[:kind]).to eq(:variable_definition)
          expect(new_method2_block_definition[:line]).to be_nil
          expect(new_method2_block_definition[:fields].compact.size).to eq(1)
          expect(new_method2_block_definition[:fields].fetch(:type)).to eq(:nil)
          expect(populated_blocks(new_method2_block_definition)).to be_empty

          expect(return_value4[:kind]).to eq(:variable_definition)
          expect(return_value4[:line]).to be_nil
          expect(return_value4[:fields].compact.size).to eq(1)
          expect(return_value4[:fields].fetch(:type)).to eq(:Int32)
          expect(populated_blocks(return_value4)).to be_empty
          expect(children(new_method2_scope, :body).size).to eq(1)

          expect(new_instance_node2[:kind]).to eq(:new_instance)
          expect(new_instance_node2[:line]).to eql(8)
          expect(new_instance_node2[:fields].compact.size).to eq(2)
          expect(new_instance_node2[:fields].fetch(:forwarding)).to be(true)
          expect(new_instance_node2[:fields].fetch(:callee)).to eql(initialize_method2.fetch(:id))
          expect(populated_blocks(new_instance_node2).keys).to contain_exactly(:arguments, :block)
          expect(new_instance_node2[:blocks][:arguments][:reachable]).to be_nil
          expect(children(new_instance_node2, :arguments).size).to eq(1)

          expect(argument_node[:kind]).to eq(:argument)
          expect(argument_node[:line]).to eql(8)
          expect(argument_node[:fields].compact.size).to eq(1)
          expect(argument_node[:fields].fetch(:parameter)).to eql(a_definition.fetch(:id))
          expect(populated_blocks(argument_node).keys).to contain_exactly(:value)
          expect(argument_node[:blocks][:value][:reachable]).to be_nil
          expect(children(argument_node, :value).size).to eq(1)

          expect(local_variable_read_node[:kind]).to eq(:local_variable_read)
          expect(local_variable_read_node[:line]).to eql(8)
          expect(local_variable_read_node[:fields].compact.size).to eq(2)
          expect(local_variable_read_node[:fields].fetch(:variable)).to eql(return_value4.fetch(:id))
          expect(local_variable_read_node[:fields].fetch(:type)).to eq(:Int32)
          expect(populated_blocks(local_variable_read_node)).to be_empty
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

          expect(new_method3[:kind]).to eq(:method_definition)
          expect(new_method3[:line]).to eql(7)
          expect(new_method3[:fields].compact.size).to eq(4)
          expect(new_method3[:fields].fetch(:name)).to eq(:new)
          expect(new_method3[:fields].fetch(:kind)).to eq(:def)
          expect(new_method3[:fields].fetch(:forwarding)).to be(true)
          expect(new_method3[:fields].fetch(:return_variable)).to eql(return_value5.fetch(:id))
          expect(populated_blocks(new_method3).keys).to contain_exactly(:positional_parameters, :block_parameter, :body)
          expect(new_method3[:blocks][:positional_parameters][:reachable]).to be_nil
          expect(children(new_method3, :positional_parameters).size).to eq(1)

          expect(parameter_node2[:kind]).to eq(:parameter)
          expect(parameter_node2[:line]).to be_nil
          expect(parameter_node2[:fields].compact.size).to eq(1)
          expect(parameter_node2[:fields].fetch(:variable)).to eql(return_value6.fetch(:id))
          expect(populated_blocks(parameter_node2)).to be_empty
          expect(new_method3[:blocks][:block_parameter][:reachable]).to be_nil
          expect(children(new_method3, :block_parameter).size).to eq(1)

          expect(new_method3_block_parameter[:kind]).to eq(:parameter)
          expect(new_method3_block_parameter[:line]).to be_nil
          expect(new_method3_block_parameter[:fields].compact.size).to eq(1)
          expect(new_method3_block_parameter[:fields].fetch(:variable)).to eql(new_method3_block_definition.fetch(:id))
          expect(populated_blocks(new_method3_block_parameter)).to be_empty
          expect(children(new_method3, :body).size).to eq(1)

          expect(new_method3_scope[:kind]).to eq(:scope)
          expect(new_method3_scope[:line]).to eql(7)
          expect(new_method3_scope[:fields].compact).to be_empty
          expect(populated_blocks(new_method3_scope).keys).to contain_exactly(:variables, :body)
          expect(new_method3_scope[:blocks][:variables][:reachable]).to be_nil
          expect(children(new_method3_scope, :variables).size).to eq(4)

          expect(variable_definition_node7[:kind]).to eq(:variable_definition)
          expect(variable_definition_node7[:line]).to be_nil
          expect(variable_definition_node7[:fields].compact.size).to eq(2)
          expect(variable_definition_node7[:fields].fetch(:name)).to eq(:self)
          expect(variable_definition_node7[:fields].fetch(:type)).to eq(:"#<Class:Bar>")
          expect(populated_blocks(variable_definition_node7)).to be_empty

          expect(return_value5[:kind]).to eq(:variable_definition)
          expect(return_value5[:line]).to be_nil
          expect(return_value5[:fields].compact.size).to eq(1)
          expect(return_value5[:fields].fetch(:type)).to eq(:never)
          expect(populated_blocks(return_value5)).to be_empty

          expect(new_method3_block_definition[:kind]).to eq(:variable_definition)
          expect(new_method3_block_definition[:line]).to be_nil
          expect(new_method3_block_definition[:fields].compact.size).to eq(1)
          expect(new_method3_block_definition[:fields].fetch(:type)).to eq(:nil)
          expect(populated_blocks(new_method3_block_definition)).to be_empty

          expect(return_value6[:kind]).to eq(:variable_definition)
          expect(return_value6[:line]).to be_nil
          expect(return_value6[:fields].compact.size).to eq(1)
          expect(return_value6[:fields].fetch(:type)).to eq(:Int32)
          expect(populated_blocks(return_value6)).to be_empty
          expect(new_method3_scope[:blocks][:body][:reachable]).to be_nil
          expect(children(new_method3_scope, :body).size).to eq(1)

          expect(new_instance_node3[:kind]).to eq(:new_instance)
          expect(new_instance_node3[:line]).to eql(8)
          expect(new_instance_node3[:fields].compact.size).to eq(2)
          expect(new_instance_node3[:fields].fetch(:forwarding)).to be(true)
          expect(new_instance_node3[:fields].fetch(:callee)).to eql(initialize_method.fetch(:id))
          expect(populated_blocks(new_instance_node3).keys).to contain_exactly(:arguments, :block)
          expect(new_instance_node3[:blocks][:arguments][:reachable]).to be_nil
          expect(children(new_instance_node3, :arguments).size).to eq(1)

          expect(argument_node2[:kind]).to eq(:argument)
          expect(argument_node2[:line]).to eql(8)
          expect(argument_node2[:fields].compact).to be_empty
          expect(populated_blocks(argument_node2).keys).to contain_exactly(:value)
          expect(argument_node2[:blocks][:value][:reachable]).to be_nil
          expect(children(argument_node2, :value).size).to eq(1)

          expect(local_variable_read_node2[:kind]).to eq(:local_variable_read)
          expect(local_variable_read_node2[:line]).to eql(8)
          expect(local_variable_read_node2[:fields].compact.size).to eq(2)
          expect(local_variable_read_node2[:fields].fetch(:variable)).to eql(return_value6.fetch(:id))
          expect(local_variable_read_node2[:fields].fetch(:type)).to eq(:Int32)
          expect(populated_blocks(local_variable_read_node2)).to be_empty
          expect(new_instance_node3[:blocks][:block][:reachable]).to be_nil
          expect(children(new_instance_node3, :block).size).to eq(1)

          expect(new_method3_block_argument[:kind]).to eq(:block_argument)
          expect(new_method3_block_argument[:line]).to eql(8)
          expect(new_method3_block_argument[:fields].compact).to be_empty
          expect(populated_blocks(new_method3_block_argument).keys).to contain_exactly(:expression)
          expect(new_method3_block_argument[:blocks][:expression][:reachable]).to be_nil
          expect(children(new_method3_block_argument, :expression).size).to eq(1)

          expect(new_method3_block_read[:kind]).to eq(:local_variable_read)
          expect(new_method3_block_read[:line]).to eql(8)
          expect(new_method3_block_read[:fields].compact.size).to eq(2)
          expect(new_method3_block_read[:fields].fetch(:type)).to eq(:nil)
          expect(new_method3_block_read[:fields].fetch(:variable)).to eql(new_method3_block_definition.fetch(:id))
          expect(populated_blocks(new_method3_block_read)).to be_empty

          expect(foo_class[:kind]).to eq(:class)
          expect(foo_class[:line]).to eql(11)
          expect(foo_class[:fields].compact.size).to eq(1)
          expect(foo_class[:fields].fetch(:ancestors)).to eq(%i[Foo Object BasicObject])
          expect(populated_blocks(foo_class).keys).to contain_exactly(:constant_path, :body)
          expect(foo_class[:blocks][:constant_path][:reachable]).to be_nil
          expect(children(foo_class, :constant_path).size).to eq(1)

          expect(constant_read_node4[:kind]).to eq(:constant_read)
          expect(constant_read_node4[:line]).to eql(11)
          expect(constant_read_node4[:fields].compact.size).to eq(2)
          expect(constant_read_node4[:fields].fetch(:name)).to eq(:Foo)
          expect(constant_read_node4[:fields].fetch(:qualified)).to be(false)
          expect(populated_blocks(constant_read_node4)).to be_empty
          expect(children(foo_class, :body).size).to eq(1)

          expect(foo_class_scope[:kind]).to eq(:scope)
          expect(foo_class_scope[:line]).to eql(11)
          expect(foo_class_scope[:fields].compact).to be_empty
          expect(populated_blocks(foo_class_scope).keys).to contain_exactly(:variables, :body)
          expect(foo_class_scope[:blocks][:variables][:reachable]).to be_nil
          expect(children(foo_class_scope, :variables).size).to eq(1)

          expect(variable_definition_node8[:kind]).to eq(:variable_definition)
          expect(variable_definition_node8[:line]).to be_nil
          expect(variable_definition_node8[:fields].compact.size).to eq(2)
          expect(variable_definition_node8[:fields].fetch(:name)).to eq(:self)
          expect(variable_definition_node8[:fields].fetch(:type)).to eq(:"#<Class:Foo>")
          expect(populated_blocks(variable_definition_node8)).to be_empty
          expect(children(foo_class_scope, :body).size).to eq(1)

          expect(initialize_method2[:kind]).to eq(:method_definition)
          expect(initialize_method2[:line]).to eql(12)
          expect(initialize_method2[:fields].compact.size).to eq(4)
          expect(initialize_method2[:fields].fetch(:name)).to eq(:initialize)
          expect(initialize_method2[:fields].fetch(:kind)).to eq(:def)
          expect(initialize_method2[:fields].fetch(:forwarding)).to be(false)
          expect(initialize_method2[:fields].fetch(:return_variable)).to eql(return_value7.fetch(:id))
          expect(populated_blocks(initialize_method2).keys).to contain_exactly(:positional_parameters, :body)
          expect(initialize_method2[:blocks][:positional_parameters][:reachable]).to be_nil
          expect(children(initialize_method2, :positional_parameters).size).to eq(1)

          expect(parameter_node3[:kind]).to eq(:parameter)
          expect(parameter_node3[:line]).to eql(12)
          expect(parameter_node3[:fields].compact.size).to eq(1)
          expect(parameter_node3[:fields].fetch(:variable)).to eql(a_definition.fetch(:id))
          expect(populated_blocks(parameter_node3)).to be_empty
          expect(initialize_method2[:blocks][:body][:reachable]).to be_nil
          expect(children(initialize_method2, :body).size).to eq(1)

          expect(initialize_method2_scope[:kind]).to eq(:scope)
          expect(initialize_method2_scope[:line]).to eql(12)
          expect(initialize_method2_scope[:fields].compact).to be_empty
          expect(populated_blocks(initialize_method2_scope).keys).to contain_exactly(:variables, :body)
          expect(initialize_method2_scope[:blocks][:variables][:reachable]).to be_nil
          expect(children(initialize_method2_scope, :variables).size).to eq(3)

          expect(variable_definition_node9[:kind]).to eq(:variable_definition)
          expect(variable_definition_node9[:line]).to be_nil
          expect(variable_definition_node9[:fields].compact.size).to eq(2)
          expect(variable_definition_node9[:fields].fetch(:name)).to eq(:self)
          expect(variable_definition_node9[:fields].fetch(:type)).to eq(:Foo)
          expect(populated_blocks(variable_definition_node9)).to be_empty

          expect(a_definition[:kind]).to eq(:variable_definition)
          expect(a_definition[:line]).to be_nil
          expect(a_definition[:fields].compact.size).to eq(2)
          expect(a_definition[:fields].fetch(:name)).to eq(:a)
          expect(a_definition[:fields].fetch(:type)).to eq(:Int32)
          expect(populated_blocks(a_definition)).to be_empty

          expect(return_value7[:kind]).to eq(:variable_definition)
          expect(return_value7[:line]).to be_nil
          expect(return_value7[:fields].compact.size).to eq(1)
          expect(return_value7[:fields].fetch(:type)).to eq(:nil)
          expect(populated_blocks(return_value7)).to be_empty
          expect(initialize_method2_scope[:blocks][:body][:reachable]).to be_nil
          expect(children(initialize_method2_scope, :body).size).to eq(1)

          expect(nil_node[:kind]).to eq(:nil)
          expect(nil_node[:line]).to eql(12)
          expect(nil_node[:fields].compact).to be_empty
          expect(populated_blocks(nil_node)).to be_empty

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

          expect(call_node[:kind]).to eq(:call)
          expect(call_node[:line]).to eql(14)
          expect(call_node[:fields].compact.size).to eq(6)
          expect(call_node[:fields].fetch(:name)).to eq(:new)
          expect(call_node[:fields].fetch(:safe_navigation)).to be(false)
          expect(call_node[:fields].fetch(:forwarding)).to be(false)
          expect(call_node[:fields].fetch(:attribute_write)).to be(false)
          expect(call_node[:fields].fetch(:callee)).to eql(new_method.fetch(:id))
          expect(call_node[:fields].fetch(:type)).to eq(:never)
          expect(populated_blocks(call_node).keys).to contain_exactly(:receiver)
          expect(call_node[:blocks][:receiver][:reachable]).to be_nil
          expect(children(call_node, :receiver).size).to eq(1)

          expect(constant_read_node5[:kind]).to eq(:constant_read)
          expect(constant_read_node5[:line]).to eql(14)
          expect(constant_read_node5[:fields].compact.size).to eq(4)
          expect(constant_read_node5[:fields].fetch(:name)).to eq(:Foo)
          expect(constant_read_node5[:fields].fetch(:qualified)).to be(false)
          expect(constant_read_node5[:fields].fetch(:type)).to eq(:"#<Class:Foo>")
          expect(constant_read_node5[:fields].fetch(:owners)).to match([:Object])
          expect(populated_blocks(constant_read_node5)).to be_empty

          expect(write_g[:kind]).to eq(:write)
          expect(write_g[:line]).to eql(15)
          expect(write_g[:fields].compact).to be_empty
          expect(populated_blocks(write_g).keys).to contain_exactly(:target, :value)
          expect(write_g[:blocks][:target][:reachable]).to be_nil
          expect(children(write_g, :target).size).to eq(1)

          expect(local_variable_target_node2[:kind]).to eq(:local_variable_target)
          expect(local_variable_target_node2[:line]).to eql(15)
          expect(local_variable_target_node2[:fields].compact.size).to eq(1)
          expect(local_variable_target_node2[:fields].fetch(:variable)).to eql(g_definition.fetch(:id))
          expect(populated_blocks(local_variable_target_node2)).to be_empty
          expect(children(write_g, :value).size).to eq(1)

          expect(new_call[:kind]).to eq(:call)
          expect(new_call[:line]).to eql(15)
          expect(new_call[:fields].compact.size).to eq(6)
          expect(new_call[:fields].fetch(:name)).to eq(:new)
          expect(new_call[:fields].fetch(:safe_navigation)).to be(false)
          expect(new_call[:fields].fetch(:forwarding)).to be(false)
          expect(new_call[:fields].fetch(:attribute_write)).to be(false)
          expect(new_call[:fields].fetch(:callee)).to eql(new_method2.fetch(:id))
          expect(new_call[:fields].fetch(:type)).to eq(:Foo)
          expect(populated_blocks(new_call).keys).to contain_exactly(:receiver, :arguments)
          expect(new_call[:blocks][:receiver][:reachable]).to be_nil
          expect(children(new_call, :receiver).size).to eq(1)

          expect(constant_read_node6[:kind]).to eq(:constant_read)
          expect(constant_read_node6[:line]).to eql(15)
          expect(constant_read_node6[:fields].compact.size).to eq(4)
          expect(constant_read_node6[:fields].fetch(:name)).to eq(:Foo)
          expect(constant_read_node6[:fields].fetch(:qualified)).to be(false)
          expect(constant_read_node6[:fields].fetch(:type)).to eq(:"#<Class:Foo>")
          expect(constant_read_node6[:fields].fetch(:owners)).to match([:Object])
          expect(populated_blocks(constant_read_node6)).to be_empty
          expect(new_call[:blocks][:arguments][:reachable]).to be_nil
          expect(children(new_call, :arguments).size).to eq(1)

          expect(argument_node3[:kind]).to eq(:argument)
          expect(argument_node3[:line]).to eql(15)
          expect(argument_node3[:fields].compact.size).to eq(1)
          expect(argument_node3[:fields].fetch(:parameter)).to eql(return_value4.fetch(:id))
          expect(populated_blocks(argument_node3).keys).to contain_exactly(:value)
          expect(argument_node3[:blocks][:value][:reachable]).to be_nil
          expect(children(argument_node3, :value).size).to eq(1)

          expect(integer_node[:kind]).to eq(:integer)
          expect(integer_node[:line]).to eql(15)
          expect(integer_node[:fields].compact.size).to eq(1)
          expect(integer_node[:fields].fetch(:value)).to eql(1)
          expect(populated_blocks(integer_node)).to be_empty

          expect(bar_class[:kind]).to eq(:class)
          expect(bar_class[:line]).to eql(16)
          expect(bar_class[:fields].compact.size).to eq(2)
          expect(bar_class[:fields].fetch(:type)).to eq(:nil)
          expect(bar_class[:fields].fetch(:ancestors)).to eq(%i[Bar Object BasicObject])
          expect(populated_blocks(bar_class).keys).to contain_exactly(:constant_path, :body)
          expect(bar_class[:blocks][:constant_path][:reachable]).to be_nil
          expect(children(bar_class, :constant_path).size).to eq(1)

          expect(constant_read_node7[:kind]).to eq(:constant_read)
          expect(constant_read_node7[:line]).to eql(16)
          expect(constant_read_node7[:fields].compact.size).to eq(2)
          expect(constant_read_node7[:fields].fetch(:name)).to eq(:Bar)
          expect(constant_read_node7[:fields].fetch(:qualified)).to be(false)
          expect(populated_blocks(constant_read_node7)).to be_empty
          expect(bar_class[:blocks][:body][:reachable]).to be_nil
          expect(children(bar_class, :body).size).to eq(1)

          expect(scope_node2[:kind]).to eq(:scope)
          expect(scope_node2[:line]).to eql(16)
          expect(scope_node2[:fields].compact).to be_empty
          expect(populated_blocks(scope_node2).keys).to contain_exactly(:variables)
          expect(scope_node2[:blocks][:variables][:reachable]).to be_nil
          expect(children(scope_node2, :variables).size).to eq(1)

          expect(variable_definition_node10[:kind]).to eq(:variable_definition)
          expect(variable_definition_node10[:line]).to be_nil
          expect(variable_definition_node10[:fields].compact.size).to eq(2)
          expect(variable_definition_node10[:fields].fetch(:name)).to eq(:self)
          expect(variable_definition_node10[:fields].fetch(:type)).to eq(:"#<Class:Bar>")
          expect(populated_blocks(variable_definition_node10)).to be_empty

          expect(write_h[:kind]).to eq(:write)
          expect(write_h[:line]).to eql(18)
          expect(write_h[:fields].compact).to be_empty
          expect(populated_blocks(write_h).keys).to contain_exactly(:target, :value)
          expect(write_h[:blocks][:target][:reachable]).to be_nil
          expect(children(write_h, :target).size).to eq(1)

          expect(local_variable_target_node3[:kind]).to eq(:local_variable_target)
          expect(local_variable_target_node3[:line]).to eql(18)
          expect(local_variable_target_node3[:fields].compact.size).to eq(1)
          expect(local_variable_target_node3[:fields].fetch(:variable)).to eql(h_definition.fetch(:id))
          expect(populated_blocks(local_variable_target_node3)).to be_empty
          expect(children(write_h, :value).size).to eq(1)

          expect(new_call2[:kind]).to eq(:call)
          expect(new_call2[:line]).to eql(18)
          expect(new_call2[:fields].compact.size).to eq(6)
          expect(new_call2[:fields].fetch(:name)).to eq(:new)
          expect(new_call2[:fields].fetch(:safe_navigation)).to be(false)
          expect(new_call2[:fields].fetch(:forwarding)).to be(false)
          expect(new_call2[:fields].fetch(:attribute_write)).to be(false)
          expect(new_call2[:fields].fetch(:callee)).to eql(new_method3.fetch(:id))
          expect(new_call2[:fields].fetch(:type)).to eq(:never)
          expect(populated_blocks(new_call2).keys).to contain_exactly(:receiver, :arguments)
          expect(new_call2[:blocks][:receiver][:reachable]).to be_nil
          expect(children(new_call2, :receiver).size).to eq(1)

          expect(constant_read_node8[:kind]).to eq(:constant_read)
          expect(constant_read_node8[:line]).to eql(18)
          expect(constant_read_node8[:fields].compact.size).to eq(4)
          expect(constant_read_node8[:fields].fetch(:name)).to eq(:Bar)
          expect(constant_read_node8[:fields].fetch(:qualified)).to be(false)
          expect(constant_read_node8[:fields].fetch(:type)).to eq(:"#<Class:Bar>")
          expect(constant_read_node8[:fields].fetch(:owners)).to match([:Object])
          expect(populated_blocks(constant_read_node8)).to be_empty
          expect(new_call2[:blocks][:arguments][:reachable]).to be_nil
          expect(children(new_call2, :arguments).size).to eq(1)

          expect(argument_node4[:kind]).to eq(:argument)
          expect(argument_node4[:line]).to eql(18)
          expect(argument_node4[:fields].compact.size).to eq(1)
          expect(argument_node4[:fields].fetch(:parameter)).to eql(return_value6.fetch(:id))
          expect(populated_blocks(argument_node4).keys).to contain_exactly(:value)
          expect(argument_node4[:blocks][:value][:reachable]).to be_nil
          expect(children(argument_node4, :value).size).to eq(1)

          expect(integer_node2[:kind]).to eq(:integer)
          expect(integer_node2[:line]).to eql(18)
          expect(integer_node2[:fields].compact.size).to eq(1)
          expect(integer_node2[:fields].fetch(:value)).to eql(1)
          expect(populated_blocks(integer_node2)).to be_empty
        end
      end
    end
  end
end
