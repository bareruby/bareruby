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

    context "with a call of a method defined at the top level" do
      let(:source) { <<~RUBY }
        #{prelude}def id(x) = x
        a = id(1)
      RUBY

      let(:id_method) { statements.fetch(2) }
      let(:id_method_scope) { children(id_method, :body).fetch(0) }
      let(:return_value) { children(id_method_scope, :variables).fetch(2) }
      let(:x_definition) { children(id_method_scope, :variables).fetch(1) }
      let(:a_definition) { variable_definitions.fetch(1) }
      let(:write_a) { statements.fetch(3) }
      let(:parameter_node) { children(id_method, :positional_parameters).fetch(0) }
      let(:variable_definition_node) { children(id_method_scope, :variables).fetch(0) }
      let(:local_variable_read_node) { children(id_method_scope, :body).fetch(0) }
      let(:local_variable_target_node) { children(write_a, :target).fetch(0) }
      let(:call_node) { children(write_a, :value).fetch(0) }
      let(:argument_node) { children(call_node, :arguments).fetch(0) }
      let(:integer_node) { children(argument_node, :value).fetch(0) }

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
        expect(statements.drop(2).size).to eq(2)

        expect(id_method[:kind]).to eq(:method_definition)
        expect(id_method[:line]).to eql(5)
        expect(id_method[:fields].compact.size).to eq(4)
        expect(id_method[:fields].fetch(:name)).to eq(:id)
        expect(id_method[:fields].fetch(:kind)).to eq(:def)
        expect(id_method[:fields].fetch(:forwarding)).to be(false)
        expect(id_method[:fields].fetch(:return_variable)).to eql(return_value.fetch(:id))
        expect(populated_blocks(id_method).keys).to contain_exactly(:positional_parameters, :body)
        expect(id_method[:blocks][:positional_parameters][:reachable]).to be_nil
        expect(children(id_method, :positional_parameters).size).to eq(1)

        expect(parameter_node[:kind]).to eq(:parameter)
        expect(parameter_node[:line]).to eql(5)
        expect(parameter_node[:fields].compact.size).to eq(1)
        expect(parameter_node[:fields].fetch(:variable)).to eql(x_definition.fetch(:id))
        expect(populated_blocks(parameter_node)).to be_empty
        expect(id_method[:blocks][:body][:reachable]).to be_nil
        expect(children(id_method, :body).size).to eq(1)

        expect(id_method_scope[:kind]).to eq(:scope)
        expect(id_method_scope[:line]).to eql(5)
        expect(id_method_scope[:fields].compact).to be_empty
        expect(populated_blocks(id_method_scope).keys).to contain_exactly(:variables, :body)
        expect(id_method_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(id_method_scope, :variables).size).to eq(3)

        expect(variable_definition_node[:kind]).to eq(:variable_definition)
        expect(variable_definition_node[:line]).to be_nil
        expect(variable_definition_node[:fields].compact.size).to eq(2)
        expect(variable_definition_node[:fields].fetch(:name)).to eq(:self)
        expect(variable_definition_node[:fields].fetch(:type)).to eq(:Object)
        expect(populated_blocks(variable_definition_node)).to be_empty

        expect(x_definition[:kind]).to eq(:variable_definition)
        expect(x_definition[:line]).to be_nil
        expect(x_definition[:fields].compact.size).to eq(2)
        expect(x_definition[:fields].fetch(:name)).to eq(:x)
        expect(x_definition[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(x_definition)).to be_empty

        expect(return_value[:kind]).to eq(:variable_definition)
        expect(return_value[:line]).to be_nil
        expect(return_value[:fields].compact.size).to eq(1)
        expect(return_value[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(return_value)).to be_empty
        expect(id_method_scope[:blocks][:body][:reachable]).to be_nil
        expect(children(id_method_scope, :body).size).to eq(1)

        expect(local_variable_read_node[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node[:line]).to eql(5)
        expect(local_variable_read_node[:fields].compact.size).to eq(2)
        expect(local_variable_read_node[:fields].fetch(:variable)).to eql(x_definition.fetch(:id))
        expect(local_variable_read_node[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(local_variable_read_node)).to be_empty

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

        expect(call_node[:kind]).to eq(:call)
        expect(call_node[:line]).to eql(6)
        expect(call_node[:fields].compact.size).to eq(6)
        expect(call_node[:fields].fetch(:name)).to eq(:id)
        expect(call_node[:fields].fetch(:safe_navigation)).to be(false)
        expect(call_node[:fields].fetch(:forwarding)).to be(false)
        expect(call_node[:fields].fetch(:attribute_write)).to be(false)
        expect(call_node[:fields].fetch(:callee)).to eql(id_method.fetch(:id))
        expect(call_node[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(call_node).keys).to contain_exactly(:arguments)
        expect(call_node[:blocks][:arguments][:reachable]).to be_nil
        expect(children(call_node, :arguments).size).to eq(1)

        expect(argument_node[:kind]).to eq(:argument)
        expect(argument_node[:line]).to eql(6)
        expect(argument_node[:fields].compact.size).to eq(1)
        expect(argument_node[:fields].fetch(:parameter)).to eql(x_definition.fetch(:id))
        expect(populated_blocks(argument_node).keys).to contain_exactly(:value)
        expect(argument_node[:blocks][:value][:reachable]).to be_nil
        expect(children(argument_node, :value).size).to eq(1)

        expect(integer_node[:kind]).to eq(:integer)
        expect(integer_node[:line]).to eql(6)
        expect(integer_node[:fields].compact.size).to eq(1)
        expect(integer_node[:fields].fetch(:value)).to eql(1)
        expect(populated_blocks(integer_node)).to be_empty
      end
    end

    context "with a call on an integer of a method of Integer" do
      let(:source) { <<~RUBY }
        class Integer
          def double = self
        end
        a = 1.double
      RUBY

      let(:integer_class) { statements.fetch(0) }
      let(:integer_class_scope) { children(integer_class, :body).fetch(0) }
      let(:double_method) { children(integer_class_scope, :body).fetch(0) }
      let(:double_method_scope) { children(double_method, :body).fetch(0) }
      let(:return_value) { children(double_method_scope, :variables).fetch(1) }
      let(:self_definition2) { children(double_method_scope, :variables).fetch(0) }
      let(:a_definition) { variable_definitions.fetch(1) }
      let(:write_a) { statements.fetch(1) }
      let(:constant_read_node) { children(integer_class, :constant_path).fetch(0) }
      let(:variable_definition_node) { children(integer_class_scope, :variables).fetch(0) }
      let(:local_variable_read_node) { children(double_method_scope, :body).fetch(0) }
      let(:local_variable_target_node) { children(write_a, :target).fetch(0) }
      let(:call_node) { children(write_a, :value).fetch(0) }
      let(:integer_node) { children(call_node, :receiver).fetch(0) }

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
        expect(statements.size).to eq(2)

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
        expect(children(integer_class_scope, :body).size).to eq(1)

        expect(double_method[:kind]).to eq(:method_definition)
        expect(double_method[:line]).to eql(2)
        expect(double_method[:fields].compact.size).to eq(4)
        expect(double_method[:fields].fetch(:name)).to eq(:double)
        expect(double_method[:fields].fetch(:kind)).to eq(:def)
        expect(double_method[:fields].fetch(:forwarding)).to be(false)
        expect(double_method[:fields].fetch(:return_variable)).to eql(return_value.fetch(:id))
        expect(populated_blocks(double_method).keys).to contain_exactly(:body)
        expect(double_method[:blocks][:body][:reachable]).to be_nil
        expect(children(double_method, :body).size).to eq(1)

        expect(double_method_scope[:kind]).to eq(:scope)
        expect(double_method_scope[:line]).to eql(2)
        expect(double_method_scope[:fields].compact).to be_empty
        expect(populated_blocks(double_method_scope).keys).to contain_exactly(:variables, :body)
        expect(double_method_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(double_method_scope, :variables).size).to eq(2)

        expect(self_definition2[:kind]).to eq(:variable_definition)
        expect(self_definition2[:line]).to be_nil
        expect(self_definition2[:fields].compact.size).to eq(2)
        expect(self_definition2[:fields].fetch(:name)).to eq(:self)
        expect(self_definition2[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(self_definition2)).to be_empty

        expect(return_value[:kind]).to eq(:variable_definition)
        expect(return_value[:line]).to be_nil
        expect(return_value[:fields].compact.size).to eq(1)
        expect(return_value[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(return_value)).to be_empty
        expect(double_method_scope[:blocks][:body][:reachable]).to be_nil
        expect(children(double_method_scope, :body).size).to eq(1)

        expect(local_variable_read_node[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node[:line]).to eql(2)
        expect(local_variable_read_node[:fields].compact.size).to eq(2)
        expect(local_variable_read_node[:fields].fetch(:variable)).to eql(self_definition2.fetch(:id))
        expect(local_variable_read_node[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(local_variable_read_node)).to be_empty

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

        expect(call_node[:kind]).to eq(:call)
        expect(call_node[:line]).to eql(4)
        expect(call_node[:fields].compact.size).to eq(6)
        expect(call_node[:fields].fetch(:name)).to eq(:double)
        expect(call_node[:fields].fetch(:safe_navigation)).to be(false)
        expect(call_node[:fields].fetch(:forwarding)).to be(false)
        expect(call_node[:fields].fetch(:attribute_write)).to be(false)
        expect(call_node[:fields].fetch(:callee)).to eql(double_method.fetch(:id))
        expect(call_node[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(call_node).keys).to contain_exactly(:receiver)
        expect(call_node[:blocks][:receiver][:reachable]).to be_nil
        expect(children(call_node, :receiver).size).to eq(1)

        expect(integer_node[:kind]).to eq(:integer)
        expect(integer_node[:line]).to eql(4)
        expect(integer_node[:fields].compact.size).to eq(1)
        expect(integer_node[:fields].fetch(:value)).to eql(1)
        expect(populated_blocks(integer_node)).to be_empty
      end
    end

    context "with a call of a method that two modules included one after the other define" do
      let(:source) { <<~RUBY }
        module M
          def m = 1
        end
        module N
          def m = 1.5
        end
        class Integer
          include M
          include N
        end
        a = 1.m
      RUBY

      let(:m_module) { statements.fetch(0) }
      let(:m_module_scope) { children(m_module, :body).fetch(0) }
      let(:m_method) { children(m_module_scope, :body).fetch(0) }
      let(:m_method_scope) { children(m_method, :body).fetch(0) }
      let(:return_value) { children(m_method_scope, :variables).fetch(1) }
      let(:n_module) { statements.fetch(1) }
      let(:n_module_scope) { children(n_module, :body).fetch(0) }
      let(:m_method2) { children(n_module_scope, :body).fetch(0) }
      let(:m_method2_scope) { children(m_method2, :body).fetch(0) }
      let(:return_value2) { children(m_method2_scope, :variables).fetch(1) }
      let(:a_definition) { variable_definitions.fetch(1) }
      let(:integer_class) { statements.fetch(2) }
      let(:write_a) { statements.fetch(3) }
      let(:constant_read_node) { children(m_module, :constant_path).fetch(0) }
      let(:variable_definition_node) { children(m_module_scope, :variables).fetch(0) }
      let(:variable_definition_node2) { children(m_method_scope, :variables).fetch(0) }
      let(:integer_node) { children(m_method_scope, :body).fetch(0) }
      let(:constant_read_node2) { children(n_module, :constant_path).fetch(0) }
      let(:variable_definition_node3) { children(n_module_scope, :variables).fetch(0) }
      let(:variable_definition_node4) { children(m_method2_scope, :variables).fetch(0) }
      let(:float_node) { children(m_method2_scope, :body).fetch(0) }
      let(:constant_read_node3) { children(integer_class, :constant_path).fetch(0) }
      let(:scope_node) { children(integer_class, :body).fetch(0) }
      let(:variable_definition_node5) { children(scope_node, :variables).fetch(0) }
      let(:nil_node) { children(scope_node, :body).fetch(0) }
      let(:nil_node2) { children(scope_node, :body).fetch(1) }
      let(:local_variable_target_node) { children(write_a, :target).fetch(0) }
      let(:call_node) { children(write_a, :value).fetch(0) }
      let(:integer_node2) { children(call_node, :receiver).fetch(0) }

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
        expect(statements.size).to eq(4)

        expect(m_module[:kind]).to eq(:module)
        expect(m_module[:line]).to eql(1)
        expect(m_module[:fields].compact).to be_empty
        expect(populated_blocks(m_module).keys).to contain_exactly(:constant_path, :body)
        expect(m_module[:blocks][:constant_path][:reachable]).to be_nil
        expect(children(m_module, :constant_path).size).to eq(1)

        expect(constant_read_node[:kind]).to eq(:constant_read)
        expect(constant_read_node[:line]).to eql(1)
        expect(constant_read_node[:fields].compact.size).to eq(2)
        expect(constant_read_node[:fields].fetch(:name)).to eq(:M)
        expect(constant_read_node[:fields].fetch(:qualified)).to be(false)
        expect(populated_blocks(constant_read_node)).to be_empty
        expect(children(m_module, :body).size).to eq(1)

        expect(m_module_scope[:kind]).to eq(:scope)
        expect(m_module_scope[:line]).to eql(1)
        expect(m_module_scope[:fields].compact).to be_empty
        expect(populated_blocks(m_module_scope).keys).to contain_exactly(:variables, :body)
        expect(m_module_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(m_module_scope, :variables).size).to eq(1)

        expect(variable_definition_node[:kind]).to eq(:variable_definition)
        expect(variable_definition_node[:line]).to be_nil
        expect(variable_definition_node[:fields].compact.size).to eq(2)
        expect(variable_definition_node[:fields].fetch(:name)).to eq(:self)
        expect(variable_definition_node[:fields].fetch(:type)).to eq(:"#<Class:M>")
        expect(populated_blocks(variable_definition_node)).to be_empty
        expect(m_module_scope[:blocks][:body][:reachable]).to be_nil
        expect(children(m_module_scope, :body).size).to eq(1)

        expect(m_method[:kind]).to eq(:method_definition)
        expect(m_method[:line]).to eql(2)
        expect(m_method[:fields].compact.size).to eq(4)
        expect(m_method[:fields].fetch(:name)).to eq(:m)
        expect(m_method[:fields].fetch(:kind)).to eq(:def)
        expect(m_method[:fields].fetch(:forwarding)).to be(false)
        expect(m_method[:fields].fetch(:return_variable)).to eql(return_value.fetch(:id))
        expect(populated_blocks(m_method).keys).to contain_exactly(:body)
        expect(m_method[:blocks][:body][:reachable]).to be_nil
        expect(children(m_method, :body).size).to eq(1)

        expect(m_method_scope[:kind]).to eq(:scope)
        expect(m_method_scope[:line]).to eql(2)
        expect(m_method_scope[:fields].compact).to be_empty
        expect(populated_blocks(m_method_scope).keys).to contain_exactly(:variables, :body)
        expect(m_method_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(m_method_scope, :variables).size).to eq(2)

        expect(variable_definition_node2[:kind]).to eq(:variable_definition)
        expect(variable_definition_node2[:line]).to be_nil
        expect(variable_definition_node2[:fields].compact.size).to eq(1)
        expect(variable_definition_node2[:fields].fetch(:name)).to eq(:self)
        expect(populated_blocks(variable_definition_node2)).to be_empty

        expect(return_value[:kind]).to eq(:variable_definition)
        expect(return_value[:line]).to be_nil
        expect(return_value[:fields].compact).to be_empty
        expect(populated_blocks(return_value)).to be_empty
        expect(m_method_scope[:blocks][:body][:reachable]).to be_nil
        expect(children(m_method_scope, :body).size).to eq(1)

        expect(integer_node[:kind]).to eq(:integer)
        expect(integer_node[:line]).to eql(2)
        expect(integer_node[:fields].compact.size).to eq(1)
        expect(integer_node[:fields].fetch(:value)).to eql(1)
        expect(populated_blocks(integer_node)).to be_empty

        expect(n_module[:kind]).to eq(:module)
        expect(n_module[:line]).to eql(4)
        expect(n_module[:fields].compact).to be_empty
        expect(populated_blocks(n_module).keys).to contain_exactly(:constant_path, :body)
        expect(n_module[:blocks][:constant_path][:reachable]).to be_nil
        expect(children(n_module, :constant_path).size).to eq(1)

        expect(constant_read_node2[:kind]).to eq(:constant_read)
        expect(constant_read_node2[:line]).to eql(4)
        expect(constant_read_node2[:fields].compact.size).to eq(2)
        expect(constant_read_node2[:fields].fetch(:name)).to eq(:N)
        expect(constant_read_node2[:fields].fetch(:qualified)).to be(false)
        expect(populated_blocks(constant_read_node2)).to be_empty
        expect(children(n_module, :body).size).to eq(1)

        expect(n_module_scope[:kind]).to eq(:scope)
        expect(n_module_scope[:line]).to eql(4)
        expect(n_module_scope[:fields].compact).to be_empty
        expect(populated_blocks(n_module_scope).keys).to contain_exactly(:variables, :body)
        expect(n_module_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(n_module_scope, :variables).size).to eq(1)

        expect(variable_definition_node3[:kind]).to eq(:variable_definition)
        expect(variable_definition_node3[:line]).to be_nil
        expect(variable_definition_node3[:fields].compact.size).to eq(2)
        expect(variable_definition_node3[:fields].fetch(:name)).to eq(:self)
        expect(variable_definition_node3[:fields].fetch(:type)).to eq(:"#<Class:N>")
        expect(populated_blocks(variable_definition_node3)).to be_empty
        expect(n_module_scope[:blocks][:body][:reachable]).to be_nil
        expect(children(n_module_scope, :body).size).to eq(1)

        expect(m_method2[:kind]).to eq(:method_definition)
        expect(m_method2[:line]).to eql(5)
        expect(m_method2[:fields].compact.size).to eq(4)
        expect(m_method2[:fields].fetch(:name)).to eq(:m)
        expect(m_method2[:fields].fetch(:kind)).to eq(:def)
        expect(m_method2[:fields].fetch(:forwarding)).to be(false)
        expect(m_method2[:fields].fetch(:return_variable)).to eql(return_value2.fetch(:id))
        expect(populated_blocks(m_method2).keys).to contain_exactly(:body)
        expect(m_method2[:blocks][:body][:reachable]).to be_nil
        expect(children(m_method2, :body).size).to eq(1)

        expect(m_method2_scope[:kind]).to eq(:scope)
        expect(m_method2_scope[:line]).to eql(5)
        expect(m_method2_scope[:fields].compact).to be_empty
        expect(populated_blocks(m_method2_scope).keys).to contain_exactly(:variables, :body)
        expect(m_method2_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(m_method2_scope, :variables).size).to eq(2)

        expect(variable_definition_node4[:kind]).to eq(:variable_definition)
        expect(variable_definition_node4[:line]).to be_nil
        expect(variable_definition_node4[:fields].compact.size).to eq(2)
        expect(variable_definition_node4[:fields].fetch(:name)).to eq(:self)
        expect(variable_definition_node4[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(variable_definition_node4)).to be_empty

        expect(return_value2[:kind]).to eq(:variable_definition)
        expect(return_value2[:line]).to be_nil
        expect(return_value2[:fields].compact.size).to eq(1)
        expect(return_value2[:fields].fetch(:type)).to eq(:Float)
        expect(populated_blocks(return_value2)).to be_empty
        expect(m_method2_scope[:blocks][:body][:reachable]).to be_nil
        expect(children(m_method2_scope, :body).size).to eq(1)

        expect(float_node[:kind]).to eq(:float)
        expect(float_node[:line]).to eql(5)
        expect(float_node[:fields].compact.size).to eq(1)
        expect(float_node[:fields].fetch(:value)).to eq("1.5")
        expect(populated_blocks(float_node)).to be_empty

        expect(integer_class[:kind]).to eq(:class)
        expect(integer_class[:line]).to eql(7)
        expect(integer_class[:fields].compact.size).to eq(2)
        expect(integer_class[:fields].fetch(:type)).to eq(:nil)
        expect(integer_class[:fields].fetch(:ancestors)).to eq(%i[Integer N M Object])
        expect(populated_blocks(integer_class).keys).to contain_exactly(:constant_path, :body)
        expect(integer_class[:blocks][:constant_path][:reachable]).to be_nil
        expect(children(integer_class, :constant_path).size).to eq(1)

        expect(constant_read_node3[:kind]).to eq(:constant_read)
        expect(constant_read_node3[:line]).to eql(7)
        expect(constant_read_node3[:fields].compact.size).to eq(2)
        expect(constant_read_node3[:fields].fetch(:name)).to eq(:Integer)
        expect(constant_read_node3[:fields].fetch(:qualified)).to be(false)
        expect(populated_blocks(constant_read_node3)).to be_empty
        expect(integer_class[:blocks][:body][:reachable]).to be_nil
        expect(children(integer_class, :body).size).to eq(1)

        expect(scope_node[:kind]).to eq(:scope)
        expect(scope_node[:line]).to eql(7)
        expect(scope_node[:fields].compact).to be_empty
        expect(populated_blocks(scope_node).keys).to contain_exactly(:variables, :body)
        expect(scope_node[:blocks][:variables][:reachable]).to be_nil
        expect(children(scope_node, :variables).size).to eq(1)

        expect(variable_definition_node5[:kind]).to eq(:variable_definition)
        expect(variable_definition_node5[:line]).to be_nil
        expect(variable_definition_node5[:fields].compact.size).to eq(2)
        expect(variable_definition_node5[:fields].fetch(:name)).to eq(:self)
        expect(variable_definition_node5[:fields].fetch(:type)).to eq(:"#<Class:Integer>")
        expect(populated_blocks(variable_definition_node5)).to be_empty
        expect(scope_node[:blocks][:body][:reachable]).to be_nil
        expect(children(scope_node, :body).size).to eq(2)

        expect(nil_node[:kind]).to eq(:nil)
        expect(nil_node[:line]).to eql(8)
        expect(nil_node[:fields].compact).to be_empty
        expect(populated_blocks(nil_node)).to be_empty

        expect(nil_node2[:kind]).to eq(:nil)
        expect(nil_node2[:line]).to eql(9)
        expect(nil_node2[:fields].compact).to be_empty
        expect(populated_blocks(nil_node2)).to be_empty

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
        expect(write_a[:blocks][:value][:reachable]).to be_nil
        expect(children(write_a, :value).size).to eq(1)

        expect(call_node[:kind]).to eq(:call)
        expect(call_node[:line]).to eql(11)
        expect(call_node[:fields].compact.size).to eq(6)
        expect(call_node[:fields].fetch(:name)).to eq(:m)
        expect(call_node[:fields].fetch(:safe_navigation)).to be(false)
        expect(call_node[:fields].fetch(:forwarding)).to be(false)
        expect(call_node[:fields].fetch(:attribute_write)).to be(false)
        expect(call_node[:fields].fetch(:callee)).to eql(m_method2.fetch(:id))
        expect(call_node[:fields].fetch(:type)).to eq(:Float)
        expect(populated_blocks(call_node).keys).to contain_exactly(:receiver)
        expect(call_node[:blocks][:receiver][:reachable]).to be_nil
        expect(children(call_node, :receiver).size).to eq(1)

        expect(integer_node2[:kind]).to eq(:integer)
        expect(integer_node2[:line]).to eql(11)
        expect(integer_node2[:fields].compact.size).to eq(1)
        expect(integer_node2[:fields].fetch(:value)).to eql(1)
        expect(populated_blocks(integer_node2)).to be_empty
      end
    end

    context "with a call of a method that undef_method removes after an included module defines it" do
      let(:source) { <<~RUBY }
        module M
          def m = 1
        end
        class Integer
          include M
          undef_method :m
        end
        a = 1.m
      RUBY

      let(:m_module) { statements.fetch(0) }
      let(:m_module_scope) { children(m_module, :body).fetch(0) }
      let(:m_method) { children(m_module_scope, :body).fetch(0) }
      let(:m_method_scope) { children(m_method, :body).fetch(0) }
      let(:return_value) { children(m_method_scope, :variables).fetch(1) }
      let(:a_definition) { variable_definitions.fetch(1) }
      let(:integer_class) { statements.fetch(1) }
      let(:write_a) { statements.fetch(2) }
      let(:constant_read_node) { children(m_module, :constant_path).fetch(0) }
      let(:variable_definition_node) { children(m_module_scope, :variables).fetch(0) }
      let(:variable_definition_node2) { children(m_method_scope, :variables).fetch(0) }
      let(:integer_node) { children(m_method_scope, :body).fetch(0) }
      let(:constant_read_node2) { children(integer_class, :constant_path).fetch(0) }
      let(:scope_node) { children(integer_class, :body).fetch(0) }
      let(:variable_definition_node3) { children(scope_node, :variables).fetch(0) }
      let(:nil_node) { children(scope_node, :body).fetch(0) }
      let(:method_definition_node) { children(scope_node, :body).fetch(1) }
      let(:local_variable_target_node) { children(write_a, :target).fetch(0) }
      let(:call_node) { children(write_a, :value).fetch(0) }
      let(:integer_node2) { children(call_node, :receiver).fetch(0) }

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
        expect(a_definition[:fields].compact.size).to eq(1)
        expect(a_definition[:fields].fetch(:name)).to eq(:a)
        expect(populated_blocks(a_definition)).to be_empty
        expect(statements.size).to eq(3)

        expect(m_module[:kind]).to eq(:module)
        expect(m_module[:line]).to eql(1)
        expect(m_module[:fields].compact).to be_empty
        expect(populated_blocks(m_module).keys).to contain_exactly(:constant_path, :body)
        expect(m_module[:blocks][:constant_path][:reachable]).to be_nil
        expect(children(m_module, :constant_path).size).to eq(1)

        expect(constant_read_node[:kind]).to eq(:constant_read)
        expect(constant_read_node[:line]).to eql(1)
        expect(constant_read_node[:fields].compact.size).to eq(2)
        expect(constant_read_node[:fields].fetch(:name)).to eq(:M)
        expect(constant_read_node[:fields].fetch(:qualified)).to be(false)
        expect(populated_blocks(constant_read_node)).to be_empty
        expect(children(m_module, :body).size).to eq(1)

        expect(m_module_scope[:kind]).to eq(:scope)
        expect(m_module_scope[:line]).to eql(1)
        expect(m_module_scope[:fields].compact).to be_empty
        expect(populated_blocks(m_module_scope).keys).to contain_exactly(:variables, :body)
        expect(m_module_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(m_module_scope, :variables).size).to eq(1)

        expect(variable_definition_node[:kind]).to eq(:variable_definition)
        expect(variable_definition_node[:line]).to be_nil
        expect(variable_definition_node[:fields].compact.size).to eq(2)
        expect(variable_definition_node[:fields].fetch(:name)).to eq(:self)
        expect(variable_definition_node[:fields].fetch(:type)).to eq(:"#<Class:M>")
        expect(populated_blocks(variable_definition_node)).to be_empty
        expect(m_module_scope[:blocks][:body][:reachable]).to be_nil
        expect(children(m_module_scope, :body).size).to eq(1)

        expect(m_method[:kind]).to eq(:method_definition)
        expect(m_method[:line]).to eql(2)
        expect(m_method[:fields].compact.size).to eq(4)
        expect(m_method[:fields].fetch(:name)).to eq(:m)
        expect(m_method[:fields].fetch(:kind)).to eq(:def)
        expect(m_method[:fields].fetch(:forwarding)).to be(false)
        expect(m_method[:fields].fetch(:return_variable)).to eql(return_value.fetch(:id))
        expect(populated_blocks(m_method).keys).to contain_exactly(:body)
        expect(m_method[:blocks][:body][:reachable]).to be_nil
        expect(children(m_method, :body).size).to eq(1)

        expect(m_method_scope[:kind]).to eq(:scope)
        expect(m_method_scope[:line]).to eql(2)
        expect(m_method_scope[:fields].compact).to be_empty
        expect(populated_blocks(m_method_scope).keys).to contain_exactly(:variables, :body)
        expect(m_method_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(m_method_scope, :variables).size).to eq(2)

        expect(variable_definition_node2[:kind]).to eq(:variable_definition)
        expect(variable_definition_node2[:line]).to be_nil
        expect(variable_definition_node2[:fields].compact.size).to eq(1)
        expect(variable_definition_node2[:fields].fetch(:name)).to eq(:self)
        expect(populated_blocks(variable_definition_node2)).to be_empty

        expect(return_value[:kind]).to eq(:variable_definition)
        expect(return_value[:line]).to be_nil
        expect(return_value[:fields].compact).to be_empty
        expect(populated_blocks(return_value)).to be_empty
        expect(m_method_scope[:blocks][:body][:reachable]).to be_nil
        expect(children(m_method_scope, :body).size).to eq(1)

        expect(integer_node[:kind]).to eq(:integer)
        expect(integer_node[:line]).to eql(2)
        expect(integer_node[:fields].compact.size).to eq(1)
        expect(integer_node[:fields].fetch(:value)).to eql(1)
        expect(populated_blocks(integer_node)).to be_empty

        expect(integer_class[:kind]).to eq(:class)
        expect(integer_class[:line]).to eql(4)
        expect(integer_class[:fields].compact.size).to eq(1)
        expect(integer_class[:fields].fetch(:ancestors)).to eq(%i[Integer M Object])
        expect(populated_blocks(integer_class).keys).to contain_exactly(:constant_path, :body)
        expect(integer_class[:blocks][:constant_path][:reachable]).to be_nil
        expect(children(integer_class, :constant_path).size).to eq(1)

        expect(constant_read_node2[:kind]).to eq(:constant_read)
        expect(constant_read_node2[:line]).to eql(4)
        expect(constant_read_node2[:fields].compact.size).to eq(2)
        expect(constant_read_node2[:fields].fetch(:name)).to eq(:Integer)
        expect(constant_read_node2[:fields].fetch(:qualified)).to be(false)
        expect(populated_blocks(constant_read_node2)).to be_empty
        expect(integer_class[:blocks][:body][:reachable]).to be_nil
        expect(children(integer_class, :body).size).to eq(1)

        expect(scope_node[:kind]).to eq(:scope)
        expect(scope_node[:line]).to eql(4)
        expect(scope_node[:fields].compact).to be_empty
        expect(populated_blocks(scope_node).keys).to contain_exactly(:variables, :body)
        expect(scope_node[:blocks][:variables][:reachable]).to be_nil
        expect(children(scope_node, :variables).size).to eq(1)

        expect(variable_definition_node3[:kind]).to eq(:variable_definition)
        expect(variable_definition_node3[:line]).to be_nil
        expect(variable_definition_node3[:fields].compact.size).to eq(2)
        expect(variable_definition_node3[:fields].fetch(:name)).to eq(:self)
        expect(variable_definition_node3[:fields].fetch(:type)).to eq(:"#<Class:Integer>")
        expect(populated_blocks(variable_definition_node3)).to be_empty
        expect(scope_node[:blocks][:body][:reachable]).to be_nil
        expect(children(scope_node, :body).size).to eq(2)

        expect(nil_node[:kind]).to eq(:nil)
        expect(nil_node[:line]).to eql(5)
        expect(nil_node[:fields].compact).to be_empty
        expect(populated_blocks(nil_node)).to be_empty

        expect(method_definition_node[:kind]).to eq(:method_definition)
        expect(method_definition_node[:line]).to eql(6)
        expect(method_definition_node[:fields].compact.size).to eq(3)
        expect(method_definition_node[:fields].fetch(:name)).to eq(:m)
        expect(method_definition_node[:fields].fetch(:kind)).to eq(:undef_method)
        expect(method_definition_node[:fields].fetch(:forwarding)).to be(false)
        expect(populated_blocks(method_definition_node)).to be_empty

        expect(write_a[:kind]).to eq(:write)
        expect(write_a[:line]).to eql(8)
        expect(write_a[:fields].compact).to be_empty
        expect(populated_blocks(write_a).keys).to contain_exactly(:target, :value)
        expect(write_a[:blocks][:target][:reachable]).to be_nil
        expect(children(write_a, :target).size).to eq(1)

        expect(local_variable_target_node[:kind]).to eq(:local_variable_target)
        expect(local_variable_target_node[:line]).to eql(8)
        expect(local_variable_target_node[:fields].compact.size).to eq(1)
        expect(local_variable_target_node[:fields].fetch(:variable)).to eql(a_definition.fetch(:id))
        expect(populated_blocks(local_variable_target_node)).to be_empty
        expect(write_a[:blocks][:value][:reachable]).to be_nil
        expect(children(write_a, :value).size).to eq(1)

        expect(call_node[:kind]).to eq(:call)
        expect(call_node[:line]).to eql(8)
        expect(call_node[:fields].compact.size).to eq(5)
        expect(call_node[:fields].fetch(:failure_class)).to eq(:NoMethodError)
        expect(call_node[:fields].fetch(:name)).to eq(:m)
        expect(call_node[:fields].fetch(:safe_navigation)).to be(false)
        expect(call_node[:fields].fetch(:forwarding)).to be(false)
        expect(call_node[:fields].fetch(:attribute_write)).to be(false)
        expect(populated_blocks(call_node).keys).to contain_exactly(:receiver)
        expect(call_node[:blocks][:receiver][:reachable]).to be_nil
        expect(children(call_node, :receiver).size).to eq(1)

        expect(integer_node2[:kind]).to eq(:integer)
        expect(integer_node2[:line]).to eql(8)
        expect(integer_node2[:fields].compact.size).to eq(1)
        expect(integer_node2[:fields].fetch(:value)).to eql(1)
        expect(populated_blocks(integer_node2)).to be_empty
      end
    end

    context "with a call whose receiver class is not defined" do
      let(:source) { "missing(b = 1)\n" }
      let(:b_definition) { variable_definitions.fetch(1) }

      let(:call_node) { statements.fetch(0) }
      let(:argument_node) { children(call_node, :arguments).fetch(0) }
      let(:write_node) { children(argument_node, :value).fetch(0) }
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

        expect(b_definition[:kind]).to eq(:variable_definition)
        expect(b_definition[:line]).to be_nil
        expect(b_definition[:fields].compact.size).to eq(2)
        expect(b_definition[:fields].fetch(:name)).to eq(:b)
        expect(b_definition[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(b_definition)).to be_empty
        expect(statements.size).to eq(1)

        expect(call_node[:kind]).to eq(:call)
        expect(call_node[:line]).to eql(1)
        expect(call_node[:fields].compact.size).to eq(5)
        expect(call_node[:fields].fetch(:failure_class)).to eq(:NoMethodError)
        expect(call_node[:fields].fetch(:name)).to eq(:missing)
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
      end
    end

    context "with a call of a method that returns a value with return" do
      let(:source) { <<~RUBY }
        #{prelude}def f
          return 1
        end
        a = f
      RUBY

      let(:f_method) { statements.fetch(2) }
      let(:f_method_scope) { children(f_method, :body).fetch(0) }
      let(:return_value) { children(f_method_scope, :variables).fetch(1) }
      let(:a_definition) { variable_definitions.fetch(1) }
      let(:write_a) { statements.fetch(3) }
      let(:variable_definition_node) { children(f_method_scope, :variables).fetch(0) }
      let(:return_node) { children(f_method_scope, :body).fetch(0) }
      let(:integer_node) { children(return_node, :value).fetch(0) }
      let(:local_variable_target_node) { children(write_a, :target).fetch(0) }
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
        expect(statements.drop(2).size).to eq(2)

        expect(f_method[:kind]).to eq(:method_definition)
        expect(f_method[:line]).to eql(5)
        expect(f_method[:fields].compact.size).to eq(4)
        expect(f_method[:fields].fetch(:name)).to eq(:f)
        expect(f_method[:fields].fetch(:kind)).to eq(:def)
        expect(f_method[:fields].fetch(:forwarding)).to be(false)
        expect(f_method[:fields].fetch(:return_variable)).to eql(return_value.fetch(:id))
        expect(populated_blocks(f_method).keys).to contain_exactly(:body)
        expect(f_method[:blocks][:body][:reachable]).to be_nil
        expect(children(f_method, :body).size).to eq(1)

        expect(f_method_scope[:kind]).to eq(:scope)
        expect(f_method_scope[:line]).to eql(5)
        expect(f_method_scope[:fields].compact).to be_empty
        expect(populated_blocks(f_method_scope).keys).to contain_exactly(:variables, :body)
        expect(f_method_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(f_method_scope, :variables).size).to eq(2)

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
        expect(f_method_scope[:blocks][:body][:reachable]).to be_nil
        expect(children(f_method_scope, :body).size).to eq(1)

        expect(return_node[:kind]).to eq(:return)
        expect(return_node[:line]).to eql(6)
        expect(return_node[:fields].compact.size).to eq(1)
        expect(return_node[:fields].fetch(:target)).to eql(f_method.fetch(:id))
        expect(populated_blocks(return_node).keys).to contain_exactly(:value)
        expect(return_node[:blocks][:value][:reachable]).to be_nil
        expect(children(return_node, :value).size).to eq(1)

        expect(integer_node[:kind]).to eq(:integer)
        expect(integer_node[:line]).to eql(6)
        expect(integer_node[:fields].compact.size).to eq(1)
        expect(integer_node[:fields].fetch(:value)).to eql(1)
        expect(populated_blocks(integer_node)).to be_empty

        expect(write_a[:kind]).to eq(:write)
        expect(write_a[:line]).to eql(8)
        expect(write_a[:fields].compact).to be_empty
        expect(populated_blocks(write_a).keys).to contain_exactly(:target, :value)
        expect(write_a[:blocks][:target][:reachable]).to be_nil
        expect(children(write_a, :target).size).to eq(1)

        expect(local_variable_target_node[:kind]).to eq(:local_variable_target)
        expect(local_variable_target_node[:line]).to eql(8)
        expect(local_variable_target_node[:fields].compact.size).to eq(1)
        expect(local_variable_target_node[:fields].fetch(:variable)).to eql(a_definition.fetch(:id))
        expect(populated_blocks(local_variable_target_node)).to be_empty
        expect(write_a[:blocks][:value][:reachable]).to be_nil
        expect(children(write_a, :value).size).to eq(1)

        expect(call_node[:kind]).to eq(:call)
        expect(call_node[:line]).to eql(8)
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

    context "with a call of a method with an empty body" do
      let(:source) { <<~RUBY }
        #{prelude}def g
        end
        a = g
      RUBY

      let(:g_method) { statements.fetch(2) }
      let(:g_method_scope) { children(g_method, :body).fetch(0) }
      let(:return_value) { children(g_method_scope, :variables).fetch(1) }
      let(:a_definition) { variable_definitions.fetch(1) }
      let(:write_a) { statements.fetch(3) }
      let(:variable_definition_node) { children(g_method_scope, :variables).fetch(0) }
      let(:local_variable_target_node) { children(write_a, :target).fetch(0) }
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
        expect(a_definition[:fields].fetch(:type)).to eq(:nil)
        expect(populated_blocks(a_definition)).to be_empty
        expect(statements.drop(2).size).to eq(2)

        expect(g_method[:kind]).to eq(:method_definition)
        expect(g_method[:line]).to eql(5)
        expect(g_method[:fields].compact.size).to eq(4)
        expect(g_method[:fields].fetch(:name)).to eq(:g)
        expect(g_method[:fields].fetch(:kind)).to eq(:def)
        expect(g_method[:fields].fetch(:forwarding)).to be(false)
        expect(g_method[:fields].fetch(:return_variable)).to eql(return_value.fetch(:id))
        expect(populated_blocks(g_method).keys).to contain_exactly(:body)
        expect(g_method[:blocks][:body][:reachable]).to be_nil
        expect(children(g_method, :body).size).to eq(1)

        expect(g_method_scope[:kind]).to eq(:scope)
        expect(g_method_scope[:line]).to eql(5)
        expect(g_method_scope[:fields].compact).to be_empty
        expect(populated_blocks(g_method_scope).keys).to contain_exactly(:variables)
        expect(g_method_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(g_method_scope, :variables).size).to eq(2)

        expect(variable_definition_node[:kind]).to eq(:variable_definition)
        expect(variable_definition_node[:line]).to be_nil
        expect(variable_definition_node[:fields].compact.size).to eq(2)
        expect(variable_definition_node[:fields].fetch(:name)).to eq(:self)
        expect(variable_definition_node[:fields].fetch(:type)).to eq(:Object)
        expect(populated_blocks(variable_definition_node)).to be_empty

        expect(return_value[:kind]).to eq(:variable_definition)
        expect(return_value[:line]).to be_nil
        expect(return_value[:fields].compact.size).to eq(1)
        expect(return_value[:fields].fetch(:type)).to eq(:nil)
        expect(populated_blocks(return_value)).to be_empty

        expect(write_a[:kind]).to eq(:write)
        expect(write_a[:line]).to eql(7)
        expect(write_a[:fields].compact).to be_empty
        expect(populated_blocks(write_a).keys).to contain_exactly(:target, :value)
        expect(write_a[:blocks][:target][:reachable]).to be_nil
        expect(children(write_a, :target).size).to eq(1)

        expect(local_variable_target_node[:kind]).to eq(:local_variable_target)
        expect(local_variable_target_node[:line]).to eql(7)
        expect(local_variable_target_node[:fields].compact.size).to eq(1)
        expect(local_variable_target_node[:fields].fetch(:variable)).to eql(a_definition.fetch(:id))
        expect(populated_blocks(local_variable_target_node)).to be_empty
        expect(write_a[:blocks][:value][:reachable]).to be_nil
        expect(children(write_a, :value).size).to eq(1)

        expect(call_node[:kind]).to eq(:call)
        expect(call_node[:line]).to eql(7)
        expect(call_node[:fields].compact.size).to eq(6)
        expect(call_node[:fields].fetch(:name)).to eq(:g)
        expect(call_node[:fields].fetch(:safe_navigation)).to be(false)
        expect(call_node[:fields].fetch(:forwarding)).to be(false)
        expect(call_node[:fields].fetch(:attribute_write)).to be(false)
        expect(call_node[:fields].fetch(:callee)).to eql(g_method.fetch(:id))
        expect(call_node[:fields].fetch(:type)).to eq(:nil)
        expect(populated_blocks(call_node)).to be_empty
      end
    end

    context "with a call of a method on an argument whose type is not decided" do
      let(:source) { <<~RUBY }
        #{prelude}def stuck = stuck
        def id(x) = x
        id(stuck)
      RUBY

      let(:stuck_method) { statements.fetch(2) }
      let(:stuck_method_scope) { children(stuck_method, :body).fetch(0) }
      let(:return_value) { children(stuck_method_scope, :variables).fetch(1) }
      let(:id_method) { statements.fetch(3) }
      let(:id_method_scope) { children(id_method, :body).fetch(0) }
      let(:return_value2) { children(id_method_scope, :variables).fetch(2) }
      let(:x_definition) { children(id_method_scope, :variables).fetch(1) }
      let(:id_call) { statements.fetch(4) }
      let(:variable_definition_node) { children(stuck_method_scope, :variables).fetch(0) }
      let(:call_node) { children(stuck_method_scope, :body).fetch(0) }
      let(:parameter_node) { children(id_method, :positional_parameters).fetch(0) }
      let(:variable_definition_node2) { children(id_method_scope, :variables).fetch(0) }
      let(:local_variable_read_node) { children(id_method_scope, :body).fetch(0) }
      let(:argument_node) { children(id_call, :arguments).fetch(0) }
      let(:call_node2) { children(argument_node, :value).fetch(0) }

      it do # rubocop:disable Metrics/BlockLength
        expect(variable_definitions.size).to eq(1)

        expect(self_definition[:kind]).to eq(:variable_definition)
        expect(self_definition[:line]).to be_nil
        expect(self_definition[:fields].compact.size).to eq(2)
        expect(self_definition[:fields].fetch(:name)).to eq(:self)
        expect(self_definition[:fields].fetch(:type)).to eq(:Object)
        expect(populated_blocks(self_definition)).to be_empty
        expect(statements.drop(2).size).to eq(3)

        expect(stuck_method[:kind]).to eq(:method_definition)
        expect(stuck_method[:line]).to eql(5)
        expect(stuck_method[:fields].compact.size).to eq(4)
        expect(stuck_method[:fields].fetch(:name)).to eq(:stuck)
        expect(stuck_method[:fields].fetch(:kind)).to eq(:def)
        expect(stuck_method[:fields].fetch(:forwarding)).to be(false)
        expect(stuck_method[:fields].fetch(:return_variable)).to eql(return_value.fetch(:id))
        expect(populated_blocks(stuck_method).keys).to contain_exactly(:body)
        expect(stuck_method[:blocks][:body][:reachable]).to be_nil
        expect(children(stuck_method, :body).size).to eq(1)

        expect(stuck_method_scope[:kind]).to eq(:scope)
        expect(stuck_method_scope[:line]).to eql(5)
        expect(stuck_method_scope[:fields].compact).to be_empty
        expect(populated_blocks(stuck_method_scope).keys).to contain_exactly(:variables, :body)
        expect(stuck_method_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(stuck_method_scope, :variables).size).to eq(2)

        expect(variable_definition_node[:kind]).to eq(:variable_definition)
        expect(variable_definition_node[:line]).to be_nil
        expect(variable_definition_node[:fields].compact.size).to eq(2)
        expect(variable_definition_node[:fields].fetch(:name)).to eq(:self)
        expect(variable_definition_node[:fields].fetch(:type)).to eq(:Object)
        expect(populated_blocks(variable_definition_node)).to be_empty

        expect(return_value[:kind]).to eq(:variable_definition)
        expect(return_value[:line]).to be_nil
        expect(return_value[:fields].compact).to be_empty
        expect(populated_blocks(return_value)).to be_empty
        expect(stuck_method_scope[:blocks][:body][:reachable]).to be_nil
        expect(children(stuck_method_scope, :body).size).to eq(1)

        expect(call_node[:kind]).to eq(:call)
        expect(call_node[:line]).to eql(5)
        expect(call_node[:fields].compact.size).to eq(5)
        expect(call_node[:fields].fetch(:name)).to eq(:stuck)
        expect(call_node[:fields].fetch(:safe_navigation)).to be(false)
        expect(call_node[:fields].fetch(:forwarding)).to be(false)
        expect(call_node[:fields].fetch(:attribute_write)).to be(false)
        expect(call_node[:fields].fetch(:callee)).to eql(stuck_method.fetch(:id))
        expect(populated_blocks(call_node)).to be_empty

        expect(id_method[:kind]).to eq(:method_definition)
        expect(id_method[:line]).to eql(6)
        expect(id_method[:fields].compact.size).to eq(4)
        expect(id_method[:fields].fetch(:name)).to eq(:id)
        expect(id_method[:fields].fetch(:kind)).to eq(:def)
        expect(id_method[:fields].fetch(:forwarding)).to be(false)
        expect(id_method[:fields].fetch(:return_variable)).to eql(return_value2.fetch(:id))
        expect(populated_blocks(id_method).keys).to contain_exactly(:positional_parameters, :body)
        expect(id_method[:blocks][:positional_parameters][:reachable]).to be_nil
        expect(children(id_method, :positional_parameters).size).to eq(1)

        expect(parameter_node[:kind]).to eq(:parameter)
        expect(parameter_node[:line]).to eql(6)
        expect(parameter_node[:fields].compact.size).to eq(1)
        expect(parameter_node[:fields].fetch(:variable)).to eql(x_definition.fetch(:id))
        expect(populated_blocks(parameter_node)).to be_empty
        expect(id_method[:blocks][:body][:reachable]).to be_nil
        expect(children(id_method, :body).size).to eq(1)

        expect(id_method_scope[:kind]).to eq(:scope)
        expect(id_method_scope[:line]).to eql(6)
        expect(id_method_scope[:fields].compact).to be_empty
        expect(populated_blocks(id_method_scope).keys).to contain_exactly(:variables, :body)
        expect(id_method_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(id_method_scope, :variables).size).to eq(3)

        expect(variable_definition_node2[:kind]).to eq(:variable_definition)
        expect(variable_definition_node2[:line]).to be_nil
        expect(variable_definition_node2[:fields].compact.size).to eq(1)
        expect(variable_definition_node2[:fields].fetch(:name)).to eq(:self)
        expect(populated_blocks(variable_definition_node2)).to be_empty

        expect(x_definition[:kind]).to eq(:variable_definition)
        expect(x_definition[:line]).to be_nil
        expect(x_definition[:fields].compact.size).to eq(1)
        expect(x_definition[:fields].fetch(:name)).to eq(:x)
        expect(populated_blocks(x_definition)).to be_empty

        expect(return_value2[:kind]).to eq(:variable_definition)
        expect(return_value2[:line]).to be_nil
        expect(return_value2[:fields].compact).to be_empty
        expect(populated_blocks(return_value2)).to be_empty
        expect(id_method_scope[:blocks][:body][:reachable]).to be_nil
        expect(children(id_method_scope, :body).size).to eq(1)

        expect(local_variable_read_node[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node[:line]).to eql(6)
        expect(local_variable_read_node[:fields].compact.size).to eq(1)
        expect(local_variable_read_node[:fields].fetch(:variable)).to eql(x_definition.fetch(:id))
        expect(populated_blocks(local_variable_read_node)).to be_empty

        expect(id_call[:kind]).to eq(:call)
        expect(id_call[:line]).to eql(7)
        expect(id_call[:fields].compact.size).to eq(4)
        expect(id_call[:fields].fetch(:name)).to eq(:id)
        expect(id_call[:fields].fetch(:safe_navigation)).to be(false)
        expect(id_call[:fields].fetch(:forwarding)).to be(false)
        expect(id_call[:fields].fetch(:attribute_write)).to be(false)
        expect(populated_blocks(id_call).keys).to contain_exactly(:arguments)
        expect(id_call[:blocks][:arguments][:reachable]).to be_nil
        expect(children(id_call, :arguments).size).to eq(1)

        expect(argument_node[:kind]).to eq(:argument)
        expect(argument_node[:line]).to eql(7)
        expect(argument_node[:fields].compact).to be_empty
        expect(populated_blocks(argument_node).keys).to contain_exactly(:value)
        expect(argument_node[:blocks][:value][:reachable]).to be_nil
        expect(children(argument_node, :value).size).to eq(1)

        expect(call_node2[:kind]).to eq(:call)
        expect(call_node2[:line]).to eql(7)
        expect(call_node2[:fields].compact.size).to eq(5)
        expect(call_node2[:fields].fetch(:name)).to eq(:stuck)
        expect(call_node2[:fields].fetch(:safe_navigation)).to be(false)
        expect(call_node2[:fields].fetch(:forwarding)).to be(false)
        expect(call_node2[:fields].fetch(:attribute_write)).to be(false)
        expect(call_node2[:fields].fetch(:callee)).to eql(stuck_method.fetch(:id))
        expect(populated_blocks(call_node2)).to be_empty
      end
    end

    context "with calls of a method on a 32-bit and then on a 64-bit integer" do
      let(:source) { <<~RUBY }
        class Integer
          def me = self
        end
        a = 1.me
        b = 3_000_000_000.me
      RUBY

      let(:integer_class) { statements.fetch(0) }
      let(:integer_class_scope) { children(integer_class, :body).fetch(0) }
      let(:me_method) { children(integer_class_scope, :body).fetch(0) }
      let(:me_method_scope) { children(me_method, :body).fetch(0) }
      let(:return_value) { children(me_method_scope, :variables).fetch(1) }
      let(:self_definition2) { children(me_method_scope, :variables).fetch(0) }
      let(:a_definition) { variable_definitions.fetch(1) }
      let(:b_definition) { variable_definitions.fetch(2) }
      let(:write_a) { statements.fetch(1) }
      let(:write_b) { statements.fetch(2) }
      let(:constant_read_node) { children(integer_class, :constant_path).fetch(0) }
      let(:variable_definition_node) { children(integer_class_scope, :variables).fetch(0) }
      let(:local_variable_read_node) { children(me_method_scope, :body).fetch(0) }
      let(:local_variable_target_node) { children(write_a, :target).fetch(0) }
      let(:call_node) { children(write_a, :value).fetch(0) }
      let(:integer_node) { children(call_node, :receiver).fetch(0) }
      let(:local_variable_target_node2) { children(write_b, :target).fetch(0) }
      let(:call_node2) { children(write_b, :value).fetch(0) }
      let(:integer_node2) { children(call_node2, :receiver).fetch(0) }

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
        expect(a_definition[:fields].fetch(:type)).to eq(:Int64)
        expect(populated_blocks(a_definition)).to be_empty

        expect(b_definition[:kind]).to eq(:variable_definition)
        expect(b_definition[:line]).to be_nil
        expect(b_definition[:fields].compact.size).to eq(2)
        expect(b_definition[:fields].fetch(:name)).to eq(:b)
        expect(b_definition[:fields].fetch(:type)).to eq(:Int64)
        expect(populated_blocks(b_definition)).to be_empty
        expect(statements.size).to eq(3)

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
        expect(children(integer_class_scope, :body).size).to eq(1)

        expect(me_method[:kind]).to eq(:method_definition)
        expect(me_method[:line]).to eql(2)
        expect(me_method[:fields].compact.size).to eq(4)
        expect(me_method[:fields].fetch(:name)).to eq(:me)
        expect(me_method[:fields].fetch(:kind)).to eq(:def)
        expect(me_method[:fields].fetch(:forwarding)).to be(false)
        expect(me_method[:fields].fetch(:return_variable)).to eql(return_value.fetch(:id))
        expect(populated_blocks(me_method).keys).to contain_exactly(:body)
        expect(me_method[:blocks][:body][:reachable]).to be_nil
        expect(children(me_method, :body).size).to eq(1)

        expect(me_method_scope[:kind]).to eq(:scope)
        expect(me_method_scope[:line]).to eql(2)
        expect(me_method_scope[:fields].compact).to be_empty
        expect(populated_blocks(me_method_scope).keys).to contain_exactly(:variables, :body)
        expect(me_method_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(me_method_scope, :variables).size).to eq(2)

        expect(self_definition2[:kind]).to eq(:variable_definition)
        expect(self_definition2[:line]).to be_nil
        expect(self_definition2[:fields].compact.size).to eq(2)
        expect(self_definition2[:fields].fetch(:name)).to eq(:self)
        expect(self_definition2[:fields].fetch(:type)).to eq(:Int64)
        expect(populated_blocks(self_definition2)).to be_empty

        expect(return_value[:kind]).to eq(:variable_definition)
        expect(return_value[:line]).to be_nil
        expect(return_value[:fields].compact.size).to eq(1)
        expect(return_value[:fields].fetch(:type)).to eq(:Int64)
        expect(populated_blocks(return_value)).to be_empty
        expect(me_method_scope[:blocks][:body][:reachable]).to be_nil
        expect(children(me_method_scope, :body).size).to eq(1)

        expect(local_variable_read_node[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node[:line]).to eql(2)
        expect(local_variable_read_node[:fields].compact.size).to eq(2)
        expect(local_variable_read_node[:fields].fetch(:variable)).to eql(self_definition2.fetch(:id))
        expect(local_variable_read_node[:fields].fetch(:type)).to eq(:Int64)
        expect(populated_blocks(local_variable_read_node)).to be_empty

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

        expect(call_node[:kind]).to eq(:call)
        expect(call_node[:line]).to eql(4)
        expect(call_node[:fields].compact.size).to eq(6)
        expect(call_node[:fields].fetch(:name)).to eq(:me)
        expect(call_node[:fields].fetch(:safe_navigation)).to be(false)
        expect(call_node[:fields].fetch(:forwarding)).to be(false)
        expect(call_node[:fields].fetch(:attribute_write)).to be(false)
        expect(call_node[:fields].fetch(:callee)).to eql(me_method.fetch(:id))
        expect(call_node[:fields].fetch(:type)).to eq(:Int64)
        expect(populated_blocks(call_node).keys).to contain_exactly(:receiver)
        expect(call_node[:blocks][:receiver][:reachable]).to be_nil
        expect(children(call_node, :receiver).size).to eq(1)

        expect(integer_node[:kind]).to eq(:integer)
        expect(integer_node[:line]).to eql(4)
        expect(integer_node[:fields].compact.size).to eq(1)
        expect(integer_node[:fields].fetch(:value)).to eql(1)
        expect(populated_blocks(integer_node)).to be_empty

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

        expect(call_node2[:kind]).to eq(:call)
        expect(call_node2[:line]).to eql(5)
        expect(call_node2[:fields].compact.size).to eq(6)
        expect(call_node2[:fields].fetch(:name)).to eq(:me)
        expect(call_node2[:fields].fetch(:safe_navigation)).to be(false)
        expect(call_node2[:fields].fetch(:forwarding)).to be(false)
        expect(call_node2[:fields].fetch(:attribute_write)).to be(false)
        expect(call_node2[:fields].fetch(:callee)).to eql(me_method.fetch(:id))
        expect(call_node2[:fields].fetch(:type)).to eq(:Int64)
        expect(populated_blocks(call_node2).keys).to contain_exactly(:receiver)
        expect(call_node2[:blocks][:receiver][:reachable]).to be_nil
        expect(children(call_node2, :receiver).size).to eq(1)

        expect(integer_node2[:kind]).to eq(:integer)
        expect(integer_node2[:line]).to eql(5)
        expect(integer_node2[:fields].compact.size).to eq(1)
        expect(integer_node2[:fields].fetch(:value)).to eql(3_000_000_000)
        expect(populated_blocks(integer_node2)).to be_empty
      end
    end

    context "with a call of a method that returns a 32-bit integer with return and ends with a 64-bit integer" do
      let(:source) { <<~RUBY }
        #{prelude}def f(c)
          return 1 if c
          3_000_000_000
        end
        a = f(true)
      RUBY

      let(:f_method) { statements.fetch(2) }
      let(:f_method_scope) { children(f_method, :body).fetch(0) }
      let(:return_value) { children(f_method_scope, :variables).fetch(2) }
      let(:c_definition) { children(f_method_scope, :variables).fetch(1) }
      let(:a_definition) { variable_definitions.fetch(1) }
      let(:write_a) { statements.fetch(3) }
      let(:parameter_node) { children(f_method, :positional_parameters).fetch(0) }
      let(:variable_definition_node) { children(f_method_scope, :variables).fetch(0) }
      let(:if_node) { children(f_method_scope, :body).fetch(0) }
      let(:local_variable_read_node) { children(if_node, :predicate).fetch(0) }
      let(:return_node) { children(if_node, :statements).fetch(0) }
      let(:integer_node) { children(return_node, :value).fetch(0) }
      let(:integer_node2) { children(f_method_scope, :body).fetch(1) }
      let(:local_variable_target_node) { children(write_a, :target).fetch(0) }
      let(:call_node) { children(write_a, :value).fetch(0) }
      let(:argument_node) { children(call_node, :arguments).fetch(0) }
      let(:true_kind_node) { children(argument_node, :value).fetch(0) }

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
        expect(statements.drop(2).size).to eq(2)

        expect(f_method[:kind]).to eq(:method_definition)
        expect(f_method[:line]).to eql(5)
        expect(f_method[:fields].compact.size).to eq(4)
        expect(f_method[:fields].fetch(:name)).to eq(:f)
        expect(f_method[:fields].fetch(:kind)).to eq(:def)
        expect(f_method[:fields].fetch(:forwarding)).to be(false)
        expect(f_method[:fields].fetch(:return_variable)).to eql(return_value.fetch(:id))
        expect(populated_blocks(f_method).keys).to contain_exactly(:positional_parameters, :body)
        expect(f_method[:blocks][:positional_parameters][:reachable]).to be_nil
        expect(children(f_method, :positional_parameters).size).to eq(1)

        expect(parameter_node[:kind]).to eq(:parameter)
        expect(parameter_node[:line]).to eql(5)
        expect(parameter_node[:fields].compact.size).to eq(1)
        expect(parameter_node[:fields].fetch(:variable)).to eql(c_definition.fetch(:id))
        expect(populated_blocks(parameter_node)).to be_empty
        expect(children(f_method, :body).size).to eq(1)

        expect(f_method_scope[:kind]).to eq(:scope)
        expect(f_method_scope[:line]).to eql(5)
        expect(f_method_scope[:fields].compact).to be_empty
        expect(populated_blocks(f_method_scope).keys).to contain_exactly(:variables, :body)
        expect(f_method_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(f_method_scope, :variables).size).to eq(3)

        expect(variable_definition_node[:kind]).to eq(:variable_definition)
        expect(variable_definition_node[:line]).to be_nil
        expect(variable_definition_node[:fields].compact.size).to eq(2)
        expect(variable_definition_node[:fields].fetch(:name)).to eq(:self)
        expect(variable_definition_node[:fields].fetch(:type)).to eq(:Object)
        expect(populated_blocks(variable_definition_node)).to be_empty

        expect(c_definition[:kind]).to eq(:variable_definition)
        expect(c_definition[:line]).to be_nil
        expect(c_definition[:fields].compact.size).to eq(2)
        expect(c_definition[:fields].fetch(:name)).to eq(:c)
        expect(c_definition[:fields].fetch(:type)).to eq(:Bool)
        expect(populated_blocks(c_definition)).to be_empty

        expect(return_value[:kind]).to eq(:variable_definition)
        expect(return_value[:line]).to be_nil
        expect(return_value[:fields].compact.size).to eq(1)
        expect(return_value[:fields].fetch(:type)).to eq(:Int64)
        expect(populated_blocks(return_value)).to be_empty
        expect(children(f_method_scope, :body).size).to eq(2)

        expect(if_node[:kind]).to eq(:if)
        expect(if_node[:line]).to eql(6)
        expect(if_node[:fields].compact.size).to eq(1)
        expect(if_node[:fields].fetch(:type)).to eq(:nil)
        expect(populated_blocks(if_node).keys).to contain_exactly(:predicate, :statements, :subsequent)
        expect(if_node[:blocks][:predicate][:reachable]).to be_nil
        expect(children(if_node, :predicate).size).to eq(1)

        expect(local_variable_read_node[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node[:line]).to eql(6)
        expect(local_variable_read_node[:fields].compact.size).to eq(2)
        expect(local_variable_read_node[:fields].fetch(:variable)).to eql(c_definition.fetch(:id))
        expect(local_variable_read_node[:fields].fetch(:type)).to eq(:Bool)
        expect(populated_blocks(local_variable_read_node)).to be_empty
        expect(if_node[:blocks][:statements][:reachable]).to be(true)
        expect(children(if_node, :statements).size).to eq(1)

        expect(return_node[:kind]).to eq(:return)
        expect(return_node[:line]).to eql(6)
        expect(return_node[:fields].compact.size).to eq(1)
        expect(return_node[:fields].fetch(:target)).to eql(f_method.fetch(:id))
        expect(populated_blocks(return_node).keys).to contain_exactly(:value)
        expect(return_node[:blocks][:value][:reachable]).to be_nil
        expect(children(return_node, :value).size).to eq(1)

        expect(integer_node[:kind]).to eq(:integer)
        expect(integer_node[:line]).to eql(6)
        expect(integer_node[:fields].compact.size).to eq(1)
        expect(integer_node[:fields].fetch(:value)).to eql(1)
        expect(populated_blocks(integer_node)).to be_empty
        expect(if_node[:blocks][:subsequent][:reachable]).to be(true)
        expect(children(if_node, :subsequent).size).to eq(0)

        expect(integer_node2[:kind]).to eq(:integer)
        expect(integer_node2[:line]).to eql(7)
        expect(integer_node2[:fields].compact.size).to eq(1)
        expect(integer_node2[:fields].fetch(:value)).to eql(3_000_000_000)
        expect(populated_blocks(integer_node2)).to be_empty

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

        expect(call_node[:kind]).to eq(:call)
        expect(call_node[:line]).to eql(9)
        expect(call_node[:fields].compact.size).to eq(6)
        expect(call_node[:fields].fetch(:name)).to eq(:f)
        expect(call_node[:fields].fetch(:safe_navigation)).to be(false)
        expect(call_node[:fields].fetch(:forwarding)).to be(false)
        expect(call_node[:fields].fetch(:attribute_write)).to be(false)
        expect(call_node[:fields].fetch(:callee)).to eql(f_method.fetch(:id))
        expect(call_node[:fields].fetch(:type)).to eq(:Int64)
        expect(populated_blocks(call_node).keys).to contain_exactly(:arguments)
        expect(call_node[:blocks][:arguments][:reachable]).to be_nil
        expect(children(call_node, :arguments).size).to eq(1)

        expect(argument_node[:kind]).to eq(:argument)
        expect(argument_node[:line]).to eql(9)
        expect(argument_node[:fields].compact.size).to eq(1)
        expect(argument_node[:fields].fetch(:parameter)).to eql(c_definition.fetch(:id))
        expect(populated_blocks(argument_node).keys).to contain_exactly(:value)
        expect(argument_node[:blocks][:value][:reachable]).to be_nil
        expect(children(argument_node, :value).size).to eq(1)

        expect(true_kind_node[:kind]).to eq(true_kind)
        expect(true_kind_node[:line]).to eql(9)
        expect(true_kind_node[:fields].compact).to be_empty
        expect(populated_blocks(true_kind_node)).to be_empty
      end
    end

    context "with a call of a method with a parameter with a default value between two required parameters" do
      let(:source) { <<~RUBY }
        #{prelude}def m(a, b = 1.0, c) = b
        r = m(1, 2)
      RUBY

      let(:m_method) { statements.fetch(2) }
      let(:m_method_scope) { children(m_method, :body).fetch(0) }
      let(:return_value) { children(m_method_scope, :variables).fetch(4) }
      let(:a_definition) { children(m_method_scope, :variables).fetch(1) }
      let(:b_definition) { children(m_method_scope, :variables).fetch(2) }
      let(:c_definition) { children(m_method_scope, :variables).fetch(3) }
      let(:r_definition) { variable_definitions.fetch(1) }
      let(:write_r) { statements.fetch(3) }
      let(:m_call) { children(write_r, :value).fetch(0) }
      let(:parameter_node) { children(m_method, :positional_parameters).fetch(0) }
      let(:parameter_node2) { children(m_method, :positional_parameters).fetch(1) }
      let(:float_node) { children(parameter_node2, :value).fetch(0) }
      let(:parameter_node3) { children(m_method, :positional_parameters).fetch(2) }
      let(:variable_definition_node) { children(m_method_scope, :variables).fetch(0) }
      let(:local_variable_read_node) { children(m_method_scope, :body).fetch(0) }
      let(:local_variable_target_node) { children(write_r, :target).fetch(0) }
      let(:argument_node) { children(m_call, :arguments).fetch(0) }
      let(:integer_node) { children(argument_node, :value).fetch(0) }
      let(:argument_node2) { children(m_call, :arguments).fetch(1) }
      let(:integer_node2) { children(argument_node2, :value).fetch(0) }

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
        expect(r_definition[:fields].fetch(:type)).to eq(:Float)
        expect(populated_blocks(r_definition)).to be_empty
        expect(statements.drop(2).size).to eq(2)

        expect(m_method[:kind]).to eq(:method_definition)
        expect(m_method[:line]).to eql(5)
        expect(m_method[:fields].compact.size).to eq(4)
        expect(m_method[:fields].fetch(:name)).to eq(:m)
        expect(m_method[:fields].fetch(:kind)).to eq(:def)
        expect(m_method[:fields].fetch(:forwarding)).to be(false)
        expect(m_method[:fields].fetch(:return_variable)).to eql(return_value.fetch(:id))
        expect(populated_blocks(m_method).keys).to contain_exactly(:positional_parameters, :body)
        expect(m_method[:blocks][:positional_parameters][:reachable]).to be_nil
        expect(children(m_method, :positional_parameters).size).to eq(3)

        expect(parameter_node[:kind]).to eq(:parameter)
        expect(parameter_node[:line]).to eql(5)
        expect(parameter_node[:fields].compact.size).to eq(1)
        expect(parameter_node[:fields].fetch(:variable)).to eql(a_definition.fetch(:id))
        expect(populated_blocks(parameter_node)).to be_empty

        expect(parameter_node2[:kind]).to eq(:parameter)
        expect(parameter_node2[:line]).to eql(5)
        expect(parameter_node2[:fields].compact.size).to eq(1)
        expect(parameter_node2[:fields].fetch(:variable)).to eql(b_definition.fetch(:id))
        expect(populated_blocks(parameter_node2).keys).to contain_exactly(:value)
        expect(parameter_node2[:blocks][:value][:reachable]).to be_nil
        expect(children(parameter_node2, :value).size).to eq(1)

        expect(float_node[:kind]).to eq(:float)
        expect(float_node[:line]).to eql(5)
        expect(float_node[:fields].compact.size).to eq(1)
        expect(float_node[:fields].fetch(:value)).to eq("1.0")
        expect(populated_blocks(float_node)).to be_empty

        expect(parameter_node3[:kind]).to eq(:parameter)
        expect(parameter_node3[:line]).to eql(5)
        expect(parameter_node3[:fields].compact.size).to eq(1)
        expect(parameter_node3[:fields].fetch(:variable)).to eql(c_definition.fetch(:id))
        expect(populated_blocks(parameter_node3)).to be_empty
        expect(children(m_method, :body).size).to eq(1)

        expect(m_method_scope[:kind]).to eq(:scope)
        expect(m_method_scope[:line]).to eql(5)
        expect(m_method_scope[:fields].compact).to be_empty
        expect(populated_blocks(m_method_scope).keys).to contain_exactly(:variables, :body)
        expect(m_method_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(m_method_scope, :variables).size).to eq(5)

        expect(variable_definition_node[:kind]).to eq(:variable_definition)
        expect(variable_definition_node[:line]).to be_nil
        expect(variable_definition_node[:fields].compact.size).to eq(2)
        expect(variable_definition_node[:fields].fetch(:name)).to eq(:self)
        expect(variable_definition_node[:fields].fetch(:type)).to eq(:Object)
        expect(populated_blocks(variable_definition_node)).to be_empty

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

        expect(return_value[:kind]).to eq(:variable_definition)
        expect(return_value[:line]).to be_nil
        expect(return_value[:fields].compact.size).to eq(1)
        expect(return_value[:fields].fetch(:type)).to eq(:Float)
        expect(populated_blocks(return_value)).to be_empty
        expect(m_method_scope[:blocks][:body][:reachable]).to be_nil
        expect(children(m_method_scope, :body).size).to eq(1)

        expect(local_variable_read_node[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node[:line]).to eql(5)
        expect(local_variable_read_node[:fields].compact.size).to eq(2)
        expect(local_variable_read_node[:fields].fetch(:variable)).to eql(b_definition.fetch(:id))
        expect(local_variable_read_node[:fields].fetch(:type)).to eq(:Float)
        expect(populated_blocks(local_variable_read_node)).to be_empty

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
        expect(m_call[:fields].fetch(:type)).to eq(:Float)
        expect(populated_blocks(m_call).keys).to contain_exactly(:arguments)
        expect(m_call[:blocks][:arguments][:reachable]).to be_nil
        expect(children(m_call, :arguments).size).to eq(2)

        expect(argument_node[:kind]).to eq(:argument)
        expect(argument_node[:line]).to eql(6)
        expect(argument_node[:fields].compact.size).to eq(1)
        expect(argument_node[:fields].fetch(:parameter)).to eql(a_definition.fetch(:id))
        expect(populated_blocks(argument_node).keys).to contain_exactly(:value)
        expect(argument_node[:blocks][:value][:reachable]).to be_nil
        expect(children(argument_node, :value).size).to eq(1)

        expect(integer_node[:kind]).to eq(:integer)
        expect(integer_node[:line]).to eql(6)
        expect(integer_node[:fields].compact.size).to eq(1)
        expect(integer_node[:fields].fetch(:value)).to eql(1)
        expect(populated_blocks(integer_node)).to be_empty

        expect(argument_node2[:kind]).to eq(:argument)
        expect(argument_node2[:line]).to eql(6)
        expect(argument_node2[:fields].compact.size).to eq(1)
        expect(argument_node2[:fields].fetch(:parameter)).to eql(c_definition.fetch(:id))
        expect(populated_blocks(argument_node2).keys).to contain_exactly(:value)
        expect(argument_node2[:blocks][:value][:reachable]).to be_nil
        expect(children(argument_node2, :value).size).to eq(1)

        expect(integer_node2[:kind]).to eq(:integer)
        expect(integer_node2[:line]).to eql(6)
        expect(integer_node2[:fields].compact.size).to eq(1)
        expect(integer_node2[:fields].fetch(:value)).to eql(2)
        expect(populated_blocks(integer_node2)).to be_empty
      end
    end

    context "with a default value that calls a method on the receiver without naming it" do
      let(:source) { <<~RUBY }
        #{prelude}class Integer
          def bar = 1
          def m(a = bar) = a
        end
        r = 5.m
      RUBY

      let(:integer_class) { statements.fetch(2) }
      let(:integer_class_scope) { children(integer_class, :body).fetch(0) }
      let(:bar_method) { children(integer_class_scope, :body).fetch(0) }
      let(:bar_method_scope) { children(bar_method, :body).fetch(0) }
      let(:return_value) { children(bar_method_scope, :variables).fetch(1) }
      let(:m_method) { children(integer_class_scope, :body).fetch(1) }
      let(:m_method_scope) { children(m_method, :body).fetch(0) }
      let(:return_value2) { children(m_method_scope, :variables).fetch(2) }
      let(:a_definition) { children(m_method_scope, :variables).fetch(1) }
      let(:r_definition) { variable_definitions.fetch(1) }
      let(:write_r) { statements.fetch(3) }
      let(:constant_read_node) { children(integer_class, :constant_path).fetch(0) }
      let(:variable_definition_node) { children(integer_class_scope, :variables).fetch(0) }
      let(:variable_definition_node2) { children(bar_method_scope, :variables).fetch(0) }
      let(:integer_node) { children(bar_method_scope, :body).fetch(0) }
      let(:parameter_node) { children(m_method, :positional_parameters).fetch(0) }
      let(:call_node) { children(parameter_node, :value).fetch(0) }
      let(:variable_definition_node3) { children(m_method_scope, :variables).fetch(0) }
      let(:local_variable_read_node) { children(m_method_scope, :body).fetch(0) }
      let(:local_variable_target_node) { children(write_r, :target).fetch(0) }
      let(:call_node2) { children(write_r, :value).fetch(0) }
      let(:integer_node2) { children(call_node2, :receiver).fetch(0) }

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
        expect(r_definition[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(r_definition)).to be_empty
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
        expect(children(integer_class_scope, :body).size).to eq(2)

        expect(bar_method[:kind]).to eq(:method_definition)
        expect(bar_method[:line]).to eql(6)
        expect(bar_method[:fields].compact.size).to eq(4)
        expect(bar_method[:fields].fetch(:name)).to eq(:bar)
        expect(bar_method[:fields].fetch(:kind)).to eq(:def)
        expect(bar_method[:fields].fetch(:forwarding)).to be(false)
        expect(bar_method[:fields].fetch(:return_variable)).to eql(return_value.fetch(:id))
        expect(populated_blocks(bar_method).keys).to contain_exactly(:body)
        expect(bar_method[:blocks][:body][:reachable]).to be_nil
        expect(children(bar_method, :body).size).to eq(1)

        expect(bar_method_scope[:kind]).to eq(:scope)
        expect(bar_method_scope[:line]).to eql(6)
        expect(bar_method_scope[:fields].compact).to be_empty
        expect(populated_blocks(bar_method_scope).keys).to contain_exactly(:variables, :body)
        expect(bar_method_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(bar_method_scope, :variables).size).to eq(2)

        expect(variable_definition_node2[:kind]).to eq(:variable_definition)
        expect(variable_definition_node2[:line]).to be_nil
        expect(variable_definition_node2[:fields].compact.size).to eq(2)
        expect(variable_definition_node2[:fields].fetch(:name)).to eq(:self)
        expect(variable_definition_node2[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(variable_definition_node2)).to be_empty

        expect(return_value[:kind]).to eq(:variable_definition)
        expect(return_value[:line]).to be_nil
        expect(return_value[:fields].compact.size).to eq(1)
        expect(return_value[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(return_value)).to be_empty
        expect(bar_method_scope[:blocks][:body][:reachable]).to be_nil
        expect(children(bar_method_scope, :body).size).to eq(1)

        expect(integer_node[:kind]).to eq(:integer)
        expect(integer_node[:line]).to eql(6)
        expect(integer_node[:fields].compact.size).to eq(1)
        expect(integer_node[:fields].fetch(:value)).to eql(1)
        expect(populated_blocks(integer_node)).to be_empty

        expect(m_method[:kind]).to eq(:method_definition)
        expect(m_method[:line]).to eql(7)
        expect(m_method[:fields].compact.size).to eq(4)
        expect(m_method[:fields].fetch(:name)).to eq(:m)
        expect(m_method[:fields].fetch(:kind)).to eq(:def)
        expect(m_method[:fields].fetch(:forwarding)).to be(false)
        expect(m_method[:fields].fetch(:return_variable)).to eql(return_value2.fetch(:id))
        expect(populated_blocks(m_method).keys).to contain_exactly(:positional_parameters, :body)
        expect(m_method[:blocks][:positional_parameters][:reachable]).to be_nil
        expect(children(m_method, :positional_parameters).size).to eq(1)

        expect(parameter_node[:kind]).to eq(:parameter)
        expect(parameter_node[:line]).to eql(7)
        expect(parameter_node[:fields].compact.size).to eq(1)
        expect(parameter_node[:fields].fetch(:variable)).to eql(a_definition.fetch(:id))
        expect(populated_blocks(parameter_node).keys).to contain_exactly(:value)
        expect(parameter_node[:blocks][:value][:reachable]).to be_nil
        expect(children(parameter_node, :value).size).to eq(1)

        expect(call_node[:kind]).to eq(:call)
        expect(call_node[:line]).to eql(7)
        expect(call_node[:fields].compact.size).to eq(6)
        expect(call_node[:fields].fetch(:name)).to eq(:bar)
        expect(call_node[:fields].fetch(:safe_navigation)).to be(false)
        expect(call_node[:fields].fetch(:forwarding)).to be(false)
        expect(call_node[:fields].fetch(:attribute_write)).to be(false)
        expect(call_node[:fields].fetch(:callee)).to eql(bar_method.fetch(:id))
        expect(call_node[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(call_node)).to be_empty
        expect(children(m_method, :body).size).to eq(1)

        expect(m_method_scope[:kind]).to eq(:scope)
        expect(m_method_scope[:line]).to eql(7)
        expect(m_method_scope[:fields].compact).to be_empty
        expect(populated_blocks(m_method_scope).keys).to contain_exactly(:variables, :body)
        expect(m_method_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(m_method_scope, :variables).size).to eq(3)

        expect(variable_definition_node3[:kind]).to eq(:variable_definition)
        expect(variable_definition_node3[:line]).to be_nil
        expect(variable_definition_node3[:fields].compact.size).to eq(2)
        expect(variable_definition_node3[:fields].fetch(:name)).to eq(:self)
        expect(variable_definition_node3[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(variable_definition_node3)).to be_empty

        expect(a_definition[:kind]).to eq(:variable_definition)
        expect(a_definition[:line]).to be_nil
        expect(a_definition[:fields].compact.size).to eq(2)
        expect(a_definition[:fields].fetch(:name)).to eq(:a)
        expect(a_definition[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(a_definition)).to be_empty

        expect(return_value2[:kind]).to eq(:variable_definition)
        expect(return_value2[:line]).to be_nil
        expect(return_value2[:fields].compact.size).to eq(1)
        expect(return_value2[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(return_value2)).to be_empty
        expect(m_method_scope[:blocks][:body][:reachable]).to be_nil
        expect(children(m_method_scope, :body).size).to eq(1)

        expect(local_variable_read_node[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node[:line]).to eql(7)
        expect(local_variable_read_node[:fields].compact.size).to eq(2)
        expect(local_variable_read_node[:fields].fetch(:variable)).to eql(a_definition.fetch(:id))
        expect(local_variable_read_node[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(local_variable_read_node)).to be_empty

        expect(write_r[:kind]).to eq(:write)
        expect(write_r[:line]).to eql(9)
        expect(write_r[:fields].compact).to be_empty
        expect(populated_blocks(write_r).keys).to contain_exactly(:target, :value)
        expect(write_r[:blocks][:target][:reachable]).to be_nil
        expect(children(write_r, :target).size).to eq(1)

        expect(local_variable_target_node[:kind]).to eq(:local_variable_target)
        expect(local_variable_target_node[:line]).to eql(9)
        expect(local_variable_target_node[:fields].compact.size).to eq(1)
        expect(local_variable_target_node[:fields].fetch(:variable)).to eql(r_definition.fetch(:id))
        expect(populated_blocks(local_variable_target_node)).to be_empty
        expect(write_r[:blocks][:value][:reachable]).to be_nil
        expect(children(write_r, :value).size).to eq(1)

        expect(call_node2[:kind]).to eq(:call)
        expect(call_node2[:line]).to eql(9)
        expect(call_node2[:fields].compact.size).to eq(6)
        expect(call_node2[:fields].fetch(:name)).to eq(:m)
        expect(call_node2[:fields].fetch(:safe_navigation)).to be(false)
        expect(call_node2[:fields].fetch(:forwarding)).to be(false)
        expect(call_node2[:fields].fetch(:attribute_write)).to be(false)
        expect(call_node2[:fields].fetch(:callee)).to eql(m_method.fetch(:id))
        expect(call_node2[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(call_node2).keys).to contain_exactly(:receiver)
        expect(call_node2[:blocks][:receiver][:reachable]).to be_nil
        expect(children(call_node2, :receiver).size).to eq(1)

        expect(integer_node2[:kind]).to eq(:integer)
        expect(integer_node2[:line]).to eql(9)
        expect(integer_node2[:fields].compact.size).to eq(1)
        expect(integer_node2[:fields].fetch(:value)).to eql(5)
        expect(populated_blocks(integer_node2)).to be_empty
      end
    end

    context "with a call that passes an argument that never ends" do
      let(:source) { <<~RUBY }
        #{prelude}def k(v) = v
        t = true
        while t
          k((nil || (break); 2))
        end
      RUBY

      let(:k_method) { statements.fetch(2) }
      let(:k_method_scope) { children(k_method, :body).fetch(0) }
      let(:return_value) { children(k_method_scope, :variables).fetch(2) }
      let(:v_definition) { children(k_method_scope, :variables).fetch(1) }
      let(:t_definition) { variable_definitions.fetch(1) }
      let(:while_node) { statements.fetch(4) }
      let(:write_t) { statements.fetch(3) }
      let(:k_call) { children(while_node, :statements).fetch(0) }
      let(:parameter_node) { children(k_method, :positional_parameters).fetch(0) }
      let(:variable_definition_node) { children(k_method_scope, :variables).fetch(0) }
      let(:local_variable_read_node) { children(k_method_scope, :body).fetch(0) }
      let(:local_variable_target_node) { children(write_t, :target).fetch(0) }
      let(:true_kind_node) { children(write_t, :value).fetch(0) }
      let(:local_variable_read_node2) { children(while_node, :predicate).fetch(0) }
      let(:argument_node) { children(k_call, :arguments).fetch(0) }
      let(:statements_node) { children(argument_node, :value).fetch(0) }
      let(:or_node) { children(statements_node, :body).fetch(0) }
      let(:nil_node) { children(or_node, :left).fetch(0) }
      let(:break_node) { children(or_node, :right).fetch(0) }
      let(:integer_node) { children(statements_node, :body).fetch(1) }

      it do # rubocop:disable Metrics/BlockLength
        expect(variable_definitions.size).to eq(2)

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
        expect(t_definition[:fields].fetch(:type)).to eq(:Bool)
        expect(populated_blocks(t_definition)).to be_empty
        expect(statements.drop(2).size).to eq(3)

        expect(k_method[:kind]).to eq(:method_definition)
        expect(k_method[:line]).to eql(5)
        expect(k_method[:fields].compact.size).to eq(4)
        expect(k_method[:fields].fetch(:name)).to eq(:k)
        expect(k_method[:fields].fetch(:kind)).to eq(:def)
        expect(k_method[:fields].fetch(:forwarding)).to be(false)
        expect(k_method[:fields].fetch(:return_variable)).to eql(return_value.fetch(:id))
        expect(populated_blocks(k_method).keys).to contain_exactly(:positional_parameters, :body)
        expect(k_method[:blocks][:positional_parameters][:reachable]).to be_nil
        expect(children(k_method, :positional_parameters).size).to eq(1)

        expect(parameter_node[:kind]).to eq(:parameter)
        expect(parameter_node[:line]).to eql(5)
        expect(parameter_node[:fields].compact.size).to eq(1)
        expect(parameter_node[:fields].fetch(:variable)).to eql(v_definition.fetch(:id))
        expect(populated_blocks(parameter_node)).to be_empty
        expect(k_method[:blocks][:body][:reachable]).to be_nil
        expect(children(k_method, :body).size).to eq(1)

        expect(k_method_scope[:kind]).to eq(:scope)
        expect(k_method_scope[:line]).to eql(5)
        expect(k_method_scope[:fields].compact).to be_empty
        expect(populated_blocks(k_method_scope).keys).to contain_exactly(:variables, :body)
        expect(k_method_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(k_method_scope, :variables).size).to eq(3)

        expect(variable_definition_node[:kind]).to eq(:variable_definition)
        expect(variable_definition_node[:line]).to be_nil
        expect(variable_definition_node[:fields].compact.size).to eq(2)
        expect(variable_definition_node[:fields].fetch(:name)).to eq(:self)
        expect(variable_definition_node[:fields].fetch(:type)).to eq(:Object)
        expect(populated_blocks(variable_definition_node)).to be_empty

        expect(v_definition[:kind]).to eq(:variable_definition)
        expect(v_definition[:line]).to be_nil
        expect(v_definition[:fields].compact.size).to eq(2)
        expect(v_definition[:fields].fetch(:name)).to eq(:v)
        expect(v_definition[:fields].fetch(:type)).to eq(:nil)
        expect(populated_blocks(v_definition)).to be_empty

        expect(return_value[:kind]).to eq(:variable_definition)
        expect(return_value[:line]).to be_nil
        expect(return_value[:fields].compact.size).to eq(1)
        expect(return_value[:fields].fetch(:type)).to eq(:nil)
        expect(populated_blocks(return_value)).to be_empty
        expect(k_method_scope[:blocks][:body][:reachable]).to be_nil
        expect(children(k_method_scope, :body).size).to eq(1)

        expect(local_variable_read_node[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node[:line]).to eql(5)
        expect(local_variable_read_node[:fields].compact.size).to eq(2)
        expect(local_variable_read_node[:fields].fetch(:variable)).to eql(v_definition.fetch(:id))
        expect(local_variable_read_node[:fields].fetch(:type)).to eq(:nil)
        expect(populated_blocks(local_variable_read_node)).to be_empty

        expect(write_t[:kind]).to eq(:write)
        expect(write_t[:line]).to eql(6)
        expect(write_t[:fields].compact).to be_empty
        expect(populated_blocks(write_t).keys).to contain_exactly(:target, :value)
        expect(write_t[:blocks][:target][:reachable]).to be_nil
        expect(children(write_t, :target).size).to eq(1)

        expect(local_variable_target_node[:kind]).to eq(:local_variable_target)
        expect(local_variable_target_node[:line]).to eql(6)
        expect(local_variable_target_node[:fields].compact.size).to eq(1)
        expect(local_variable_target_node[:fields].fetch(:variable)).to eql(t_definition.fetch(:id))
        expect(populated_blocks(local_variable_target_node)).to be_empty
        expect(write_t[:blocks][:value][:reachable]).to be_nil
        expect(children(write_t, :value).size).to eq(1)

        expect(true_kind_node[:kind]).to eq(true_kind)
        expect(true_kind_node[:line]).to eql(6)
        expect(true_kind_node[:fields].compact).to be_empty
        expect(populated_blocks(true_kind_node)).to be_empty

        expect(while_node[:kind]).to eq(:while)
        expect(while_node[:line]).to eql(7)
        expect(while_node[:fields].compact.size).to eq(2)
        expect(while_node[:fields].fetch(:begin_modifier)).to be(false)
        expect(while_node[:fields].fetch(:type)).to eq(:nil)
        expect(populated_blocks(while_node).keys).to contain_exactly(:predicate, :statements)
        expect(while_node[:blocks][:predicate][:reachable]).to be_nil
        expect(children(while_node, :predicate).size).to eq(1)

        expect(local_variable_read_node2[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node2[:line]).to eql(7)
        expect(local_variable_read_node2[:fields].compact.size).to eq(2)
        expect(local_variable_read_node2[:fields].fetch(:variable)).to eql(t_definition.fetch(:id))
        expect(local_variable_read_node2[:fields].fetch(:type)).to eq(:Bool)
        expect(populated_blocks(local_variable_read_node2)).to be_empty
        expect(while_node[:blocks][:statements][:reachable]).to be(true)
        expect(children(while_node, :statements).size).to eq(1)

        expect(k_call[:kind]).to eq(:call)
        expect(k_call[:line]).to eql(8)
        expect(k_call[:fields].compact.size).to eq(6)
        expect(k_call[:fields].fetch(:name)).to eq(:k)
        expect(k_call[:fields].fetch(:safe_navigation)).to be(false)
        expect(k_call[:fields].fetch(:forwarding)).to be(false)
        expect(k_call[:fields].fetch(:attribute_write)).to be(false)
        expect(k_call[:fields].fetch(:callee)).to eql(k_method.fetch(:id))
        expect(k_call[:fields].fetch(:type)).to eq(:nil)
        expect(populated_blocks(k_call).keys).to contain_exactly(:arguments)
        expect(k_call[:blocks][:arguments][:reachable]).to be_nil
        expect(children(k_call, :arguments).size).to eq(1)

        expect(argument_node[:kind]).to eq(:argument)
        expect(argument_node[:line]).to eql(8)
        expect(argument_node[:fields].compact.size).to eq(1)
        expect(argument_node[:fields].fetch(:parameter)).to eql(v_definition.fetch(:id))
        expect(populated_blocks(argument_node).keys).to contain_exactly(:value)
        expect(argument_node[:blocks][:value][:reachable]).to be_nil
        expect(children(argument_node, :value).size).to eq(1)

        expect(statements_node[:kind]).to eq(:statements)
        expect(statements_node[:line]).to eql(8)
        expect(statements_node[:fields].compact.size).to eq(1)
        expect(statements_node[:fields].fetch(:type)).to eq(:never)
        expect(populated_blocks(statements_node).keys).to contain_exactly(:body)
        expect(statements_node[:blocks][:body][:reachable]).to be_nil
        expect(children(statements_node, :body).size).to eq(2)

        expect(or_node[:kind]).to eq(:or)
        expect(or_node[:line]).to eql(8)
        expect(or_node[:fields].compact.size).to eq(1)
        expect(or_node[:fields].fetch(:type)).to eq(:never)
        expect(populated_blocks(or_node).keys).to contain_exactly(:left, :right)
        expect(or_node[:blocks][:left][:reachable]).to be_nil
        expect(children(or_node, :left).size).to eq(1)

        expect(nil_node[:kind]).to eq(:nil)
        expect(nil_node[:line]).to eql(8)
        expect(nil_node[:fields].compact).to be_empty
        expect(populated_blocks(nil_node)).to be_empty
        expect(or_node[:blocks][:right][:reachable]).to be(true)
        expect(children(or_node, :right).size).to eq(1)

        expect(break_node[:kind]).to eq(:break)
        expect(break_node[:line]).to eql(8)
        expect(break_node[:fields].compact.size).to eq(1)
        expect(break_node[:fields].fetch(:target)).to eql(while_node.fetch(:id))
        expect(populated_blocks(break_node)).to be_empty

        expect(integer_node[:kind]).to eq(:integer)
        expect(integer_node[:line]).to eql(8)
        expect(integer_node[:fields].compact.size).to eq(1)
        expect(integer_node[:fields].fetch(:value)).to eql(2)
        expect(populated_blocks(integer_node)).to be_empty
      end
    end

    context "with a method that returns a value that never ends" do
      let(:source) { <<~RUBY }
        #{prelude}def m = (return (nil || (return 1); 2))
        r = m
      RUBY

      let(:m_method) { statements.fetch(2) }
      let(:m_method_scope) { children(m_method, :body).fetch(0) }
      let(:return_value) { children(m_method_scope, :variables).fetch(1) }
      let(:r_definition) { variable_definitions.fetch(1) }
      let(:write_r) { statements.fetch(3) }
      let(:variable_definition_node) { children(m_method_scope, :variables).fetch(0) }
      let(:return_node) { children(m_method_scope, :body).fetch(0) }
      let(:or_node) { children(return_node, :value).fetch(0) }
      let(:nil_node) { children(or_node, :left).fetch(0) }
      let(:return_node2) { children(or_node, :right).fetch(0) }
      let(:integer_node) { children(return_node2, :value).fetch(0) }
      let(:integer_node2) { children(return_node, :value).fetch(1) }
      let(:local_variable_target_node) { children(write_r, :target).fetch(0) }
      let(:call_node) { children(write_r, :value).fetch(0) }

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
        expect(r_definition[:fields].fetch(:type)).to eq(:Int32?)
        expect(populated_blocks(r_definition)).to be_empty
        expect(statements.drop(2).size).to eq(2)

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
        expect(return_value[:fields].fetch(:type)).to eq(:Int32?)
        expect(populated_blocks(return_value)).to be_empty
        expect(m_method_scope[:blocks][:body][:reachable]).to be_nil
        expect(children(m_method_scope, :body).size).to eq(1)

        expect(return_node[:kind]).to eq(:return)
        expect(return_node[:line]).to eql(5)
        expect(return_node[:fields].compact.size).to eq(1)
        expect(return_node[:fields].fetch(:target)).to eql(m_method.fetch(:id))
        expect(populated_blocks(return_node).keys).to contain_exactly(:value)
        expect(return_node[:blocks][:value][:reachable]).to be_nil
        expect(children(return_node, :value).size).to eq(2)

        expect(or_node[:kind]).to eq(:or)
        expect(or_node[:line]).to eql(5)
        expect(or_node[:fields].compact.size).to eq(1)
        expect(or_node[:fields].fetch(:type)).to eq(:never)
        expect(populated_blocks(or_node).keys).to contain_exactly(:left, :right)
        expect(or_node[:blocks][:left][:reachable]).to be_nil
        expect(children(or_node, :left).size).to eq(1)

        expect(nil_node[:kind]).to eq(:nil)
        expect(nil_node[:line]).to eql(5)
        expect(nil_node[:fields].compact).to be_empty
        expect(populated_blocks(nil_node)).to be_empty
        expect(or_node[:blocks][:right][:reachable]).to be(true)
        expect(children(or_node, :right).size).to eq(1)

        expect(return_node2[:kind]).to eq(:return)
        expect(return_node2[:line]).to eql(5)
        expect(return_node2[:fields].compact.size).to eq(1)
        expect(return_node2[:fields].fetch(:target)).to eql(m_method.fetch(:id))
        expect(populated_blocks(return_node2).keys).to contain_exactly(:value)
        expect(return_node2[:blocks][:value][:reachable]).to be_nil
        expect(children(return_node2, :value).size).to eq(1)

        expect(integer_node[:kind]).to eq(:integer)
        expect(integer_node[:line]).to eql(5)
        expect(integer_node[:fields].compact.size).to eq(1)
        expect(integer_node[:fields].fetch(:value)).to eql(1)
        expect(populated_blocks(integer_node)).to be_empty

        expect(integer_node2[:kind]).to eq(:integer)
        expect(integer_node2[:line]).to eql(5)
        expect(integer_node2[:fields].compact.size).to eq(1)
        expect(integer_node2[:fields].fetch(:value)).to eql(2)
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
        expect(write_r[:blocks][:value][:reachable]).to be_nil
        expect(children(write_r, :value).size).to eq(1)

        expect(call_node[:kind]).to eq(:call)
        expect(call_node[:line]).to eql(6)
        expect(call_node[:fields].compact.size).to eq(6)
        expect(call_node[:fields].fetch(:name)).to eq(:m)
        expect(call_node[:fields].fetch(:safe_navigation)).to be(false)
        expect(call_node[:fields].fetch(:forwarding)).to be(false)
        expect(call_node[:fields].fetch(:attribute_write)).to be(false)
        expect(call_node[:fields].fetch(:callee)).to eql(m_method.fetch(:id))
        expect(call_node[:fields].fetch(:type)).to eq(:Int32?)
        expect(populated_blocks(call_node)).to be_empty
      end
    end

    context "with a parameter whose default value never ends and that is read in the body" do
      let(:source) { <<~RUBY }
        #{prelude}def m(v = (nil || (return 1); 2)) = v
        r = m
      RUBY

      let(:m_method) { statements.fetch(2) }
      let(:m_method_scope) { children(m_method, :body).fetch(0) }
      let(:return_value) { children(m_method_scope, :variables).fetch(2) }
      let(:v_definition) { children(m_method_scope, :variables).fetch(1) }
      let(:r_definition) { variable_definitions.fetch(1) }
      let(:write_r) { statements.fetch(3) }
      let(:parameter_node) { children(m_method, :positional_parameters).fetch(0) }
      let(:or_node) { children(parameter_node, :value).fetch(0) }
      let(:nil_node) { children(or_node, :left).fetch(0) }
      let(:return_node) { children(or_node, :right).fetch(0) }
      let(:integer_node) { children(return_node, :value).fetch(0) }
      let(:integer_node2) { children(parameter_node, :value).fetch(1) }
      let(:variable_definition_node) { children(m_method_scope, :variables).fetch(0) }
      let(:local_variable_read_node) { children(m_method_scope, :body).fetch(0) }
      let(:local_variable_target_node) { children(write_r, :target).fetch(0) }
      let(:call_node) { children(write_r, :value).fetch(0) }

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
        expect(r_definition[:fields].fetch(:type)).to eq(:Int32?)
        expect(populated_blocks(r_definition)).to be_empty
        expect(statements.drop(2).size).to eq(2)

        expect(m_method[:kind]).to eq(:method_definition)
        expect(m_method[:line]).to eql(5)
        expect(m_method[:fields].compact.size).to eq(4)
        expect(m_method[:fields].fetch(:name)).to eq(:m)
        expect(m_method[:fields].fetch(:kind)).to eq(:def)
        expect(m_method[:fields].fetch(:forwarding)).to be(false)
        expect(m_method[:fields].fetch(:return_variable)).to eql(return_value.fetch(:id))
        expect(populated_blocks(m_method).keys).to contain_exactly(:positional_parameters, :body)
        expect(m_method[:blocks][:positional_parameters][:reachable]).to be_nil
        expect(children(m_method, :positional_parameters).size).to eq(1)

        expect(parameter_node[:kind]).to eq(:parameter)
        expect(parameter_node[:line]).to eql(5)
        expect(parameter_node[:fields].compact.size).to eq(1)
        expect(parameter_node[:fields].fetch(:variable)).to eql(v_definition.fetch(:id))
        expect(populated_blocks(parameter_node).keys).to contain_exactly(:value)
        expect(parameter_node[:blocks][:value][:reachable]).to be_nil
        expect(children(parameter_node, :value).size).to eq(2)

        expect(or_node[:kind]).to eq(:or)
        expect(or_node[:line]).to eql(5)
        expect(or_node[:fields].compact.size).to eq(1)
        expect(or_node[:fields].fetch(:type)).to eq(:never)
        expect(populated_blocks(or_node).keys).to contain_exactly(:left, :right)
        expect(or_node[:blocks][:left][:reachable]).to be_nil
        expect(children(or_node, :left).size).to eq(1)

        expect(nil_node[:kind]).to eq(:nil)
        expect(nil_node[:line]).to eql(5)
        expect(nil_node[:fields].compact).to be_empty
        expect(populated_blocks(nil_node)).to be_empty
        expect(or_node[:blocks][:right][:reachable]).to be(true)
        expect(children(or_node, :right).size).to eq(1)

        expect(return_node[:kind]).to eq(:return)
        expect(return_node[:line]).to eql(5)
        expect(return_node[:fields].compact.size).to eq(1)
        expect(return_node[:fields].fetch(:target)).to eql(m_method.fetch(:id))
        expect(populated_blocks(return_node).keys).to contain_exactly(:value)
        expect(return_node[:blocks][:value][:reachable]).to be_nil
        expect(children(return_node, :value).size).to eq(1)

        expect(integer_node[:kind]).to eq(:integer)
        expect(integer_node[:line]).to eql(5)
        expect(integer_node[:fields].compact.size).to eq(1)
        expect(integer_node[:fields].fetch(:value)).to eql(1)
        expect(populated_blocks(integer_node)).to be_empty

        expect(integer_node2[:kind]).to eq(:integer)
        expect(integer_node2[:line]).to eql(5)
        expect(integer_node2[:fields].compact.size).to eq(1)
        expect(integer_node2[:fields].fetch(:value)).to eql(2)
        expect(populated_blocks(integer_node2)).to be_empty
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

        expect(v_definition[:kind]).to eq(:variable_definition)
        expect(v_definition[:line]).to be_nil
        expect(v_definition[:fields].compact.size).to eq(2)
        expect(v_definition[:fields].fetch(:name)).to eq(:v)
        expect(v_definition[:fields].fetch(:type)).to eq(:nil)
        expect(populated_blocks(v_definition)).to be_empty

        expect(return_value[:kind]).to eq(:variable_definition)
        expect(return_value[:line]).to be_nil
        expect(return_value[:fields].compact.size).to eq(1)
        expect(return_value[:fields].fetch(:type)).to eq(:Int32?)
        expect(populated_blocks(return_value)).to be_empty
        expect(m_method_scope[:blocks][:body][:reachable]).to be_nil
        expect(children(m_method_scope, :body).size).to eq(1)

        expect(local_variable_read_node[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node[:line]).to eql(5)
        expect(local_variable_read_node[:fields].compact.size).to eq(2)
        expect(local_variable_read_node[:fields].fetch(:variable)).to eql(v_definition.fetch(:id))
        expect(local_variable_read_node[:fields].fetch(:type)).to eq(:nil)
        expect(populated_blocks(local_variable_read_node)).to be_empty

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

        expect(call_node[:kind]).to eq(:call)
        expect(call_node[:line]).to eql(6)
        expect(call_node[:fields].compact.size).to eq(6)
        expect(call_node[:fields].fetch(:name)).to eq(:m)
        expect(call_node[:fields].fetch(:safe_navigation)).to be(false)
        expect(call_node[:fields].fetch(:forwarding)).to be(false)
        expect(call_node[:fields].fetch(:attribute_write)).to be(false)
        expect(call_node[:fields].fetch(:callee)).to eql(m_method.fetch(:id))
        expect(call_node[:fields].fetch(:type)).to eq(:Int32?)
        expect(populated_blocks(call_node)).to be_empty
      end
    end

    context "with a default value that is its own parameter" do
      let(:source) { <<~RUBY }
        #{prelude}def m(x = x) = x
        m
      RUBY

      let(:reads) { nodes_of_kind(tree, :local_variable_read) }

      it { expect(reads.map { it[:fields].fetch(:type) }).to eq(%i[nil nil]) }
    end

    context "with a default value of a keyword parameter that is its own parameter" do
      let(:source) { <<~RUBY }
        #{prelude}def m(k: k) = k
        m
      RUBY

      let(:reads) { nodes_of_kind(tree, :local_variable_read) }

      it { expect(reads.map { it[:fields].fetch(:type) }).to eq(%i[nil nil]) }
    end

    context "with a default value that reads its own parameter before the value" do
      let(:source) { <<~RUBY }
        #{prelude}def m(x = (y = x; 3))
          x
          y
        end
        m
      RUBY

      let(:reads) { nodes_of_kind(tree, :local_variable_read) }
      let(:method_scope) { children(statements.fetch(2), :body).fetch(0) }
      let(:variables) { children(method_scope, :variables).select { %i[x y].include?(it[:fields].fetch(:name)) } }

      it { expect(reads.map { it[:fields].fetch(:type) }).to eq(%i[nil Int32 nil]) }
      it { expect(variables.map { it[:fields].fetch(:type) }).to eq(%i[Int32? nil]) }
    end

    context "with a default value that assigns its own parameter in a branch before it reads it" do
      let(:source) { <<~RUBY }
        #{prelude}def m(c, x = (x = 1 if c; y = x; 3)) = y
        m(true)
      RUBY

      let(:reads) { nodes_of_kind(tree, :local_variable_read) }

      it { expect(reads.map { it[:fields].fetch(:type) }).to eq(%i[Bool Int32? Int32?]) }
    end

    context "with calls that pass a number of positional arguments the method does not take" do
      let(:source) { <<~RUBY }
        #{prelude}def m(a, b = 2) = a
        c = m(1)
        d = m(1.5, 2, 3)
        e = m
        f = m(1, 2, 3) { break 2 }
      RUBY

      let(:m_method) { statements.fetch(2) }
      let(:m_method_scope) { children(m_method, :body).fetch(0) }
      let(:return_value) { children(m_method_scope, :variables).fetch(3) }
      let(:a_definition) { children(m_method_scope, :variables).fetch(1) }
      let(:b_definition) { children(m_method_scope, :variables).fetch(2) }
      let(:c_definition) { variable_definitions.fetch(1) }
      let(:d_definition) { variable_definitions.fetch(2) }
      let(:e_definition) { variable_definitions.fetch(3) }
      let(:f_definition) { variable_definitions.fetch(4) }
      let(:write_f) { statements.fetch(6) }
      let(:m_call) { children(write_f, :value).fetch(0) }
      let(:block_node) { children(m_call, :block).fetch(0) }
      let(:block_scope) { children(block_node, :body).fetch(0) }
      let(:return_value2) { children(block_scope, :variables).fetch(0) }
      let(:write_c) { statements.fetch(3) }
      let(:write_d) { statements.fetch(4) }
      let(:m_call2) { children(write_d, :value).fetch(0) }
      let(:write_e) { statements.fetch(5) }
      let(:parameter_node) { children(m_method, :positional_parameters).fetch(0) }
      let(:parameter_node2) { children(m_method, :positional_parameters).fetch(1) }
      let(:integer_node) { children(parameter_node2, :value).fetch(0) }
      let(:variable_definition_node) { children(m_method_scope, :variables).fetch(0) }
      let(:local_variable_read_node) { children(m_method_scope, :body).fetch(0) }
      let(:local_variable_target_node) { children(write_c, :target).fetch(0) }
      let(:call_node) { children(write_c, :value).fetch(0) }
      let(:argument_node) { children(call_node, :arguments).fetch(0) }
      let(:integer_node2) { children(argument_node, :value).fetch(0) }
      let(:local_variable_target_node2) { children(write_d, :target).fetch(0) }
      let(:argument_node2) { children(m_call2, :arguments).fetch(0) }
      let(:float_node) { children(argument_node2, :value).fetch(0) }
      let(:argument_node3) { children(m_call2, :arguments).fetch(1) }
      let(:integer_node3) { children(argument_node3, :value).fetch(0) }
      let(:argument_node4) { children(m_call2, :arguments).fetch(2) }
      let(:integer_node4) { children(argument_node4, :value).fetch(0) }
      let(:local_variable_target_node3) { children(write_e, :target).fetch(0) }
      let(:call_node2) { children(write_e, :value).fetch(0) }
      let(:local_variable_target_node4) { children(write_f, :target).fetch(0) }
      let(:argument_node5) { children(m_call, :arguments).fetch(0) }
      let(:integer_node5) { children(argument_node5, :value).fetch(0) }
      let(:argument_node6) { children(m_call, :arguments).fetch(1) }
      let(:integer_node6) { children(argument_node6, :value).fetch(0) }
      let(:argument_node7) { children(m_call, :arguments).fetch(2) }
      let(:integer_node7) { children(argument_node7, :value).fetch(0) }
      let(:break_node) { children(block_scope, :body).fetch(0) }
      let(:integer_node8) { children(break_node, :value).fetch(0) }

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
        expect(c_definition[:fields].fetch(:type)).to eq(:Int32)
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

        expect(f_definition[:kind]).to eq(:variable_definition)
        expect(f_definition[:line]).to be_nil
        expect(f_definition[:fields].compact.size).to eq(2)
        expect(f_definition[:fields].fetch(:name)).to eq(:f)
        expect(f_definition[:fields].fetch(:type)).to eq(:nil)
        expect(populated_blocks(f_definition)).to be_empty
        expect(statements.drop(2).size).to eq(5)

        expect(m_method[:kind]).to eq(:method_definition)
        expect(m_method[:line]).to eql(5)
        expect(m_method[:fields].compact.size).to eq(4)
        expect(m_method[:fields].fetch(:name)).to eq(:m)
        expect(m_method[:fields].fetch(:kind)).to eq(:def)
        expect(m_method[:fields].fetch(:forwarding)).to be(false)
        expect(m_method[:fields].fetch(:return_variable)).to eql(return_value.fetch(:id))
        expect(populated_blocks(m_method).keys).to contain_exactly(:positional_parameters, :body)
        expect(m_method[:blocks][:positional_parameters][:reachable]).to be_nil
        expect(children(m_method, :positional_parameters).size).to eq(2)

        expect(parameter_node[:kind]).to eq(:parameter)
        expect(parameter_node[:line]).to eql(5)
        expect(parameter_node[:fields].compact.size).to eq(1)
        expect(parameter_node[:fields].fetch(:variable)).to eql(a_definition.fetch(:id))
        expect(populated_blocks(parameter_node)).to be_empty

        expect(parameter_node2[:kind]).to eq(:parameter)
        expect(parameter_node2[:line]).to eql(5)
        expect(parameter_node2[:fields].compact.size).to eq(1)
        expect(parameter_node2[:fields].fetch(:variable)).to eql(b_definition.fetch(:id))
        expect(populated_blocks(parameter_node2).keys).to contain_exactly(:value)
        expect(parameter_node2[:blocks][:value][:reachable]).to be_nil
        expect(children(parameter_node2, :value).size).to eq(1)

        expect(integer_node[:kind]).to eq(:integer)
        expect(integer_node[:line]).to eql(5)
        expect(integer_node[:fields].compact.size).to eq(1)
        expect(integer_node[:fields].fetch(:value)).to eql(2)
        expect(populated_blocks(integer_node)).to be_empty
        expect(children(m_method, :body).size).to eq(1)

        expect(m_method_scope[:kind]).to eq(:scope)
        expect(m_method_scope[:line]).to eql(5)
        expect(m_method_scope[:fields].compact).to be_empty
        expect(populated_blocks(m_method_scope).keys).to contain_exactly(:variables, :body)
        expect(m_method_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(m_method_scope, :variables).size).to eq(4)

        expect(variable_definition_node[:kind]).to eq(:variable_definition)
        expect(variable_definition_node[:line]).to be_nil
        expect(variable_definition_node[:fields].compact.size).to eq(2)
        expect(variable_definition_node[:fields].fetch(:name)).to eq(:self)
        expect(variable_definition_node[:fields].fetch(:type)).to eq(:Object)
        expect(populated_blocks(variable_definition_node)).to be_empty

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

        expect(return_value[:kind]).to eq(:variable_definition)
        expect(return_value[:line]).to be_nil
        expect(return_value[:fields].compact.size).to eq(1)
        expect(return_value[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(return_value)).to be_empty
        expect(m_method_scope[:blocks][:body][:reachable]).to be_nil
        expect(children(m_method_scope, :body).size).to eq(1)

        expect(local_variable_read_node[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node[:line]).to eql(5)
        expect(local_variable_read_node[:fields].compact.size).to eq(2)
        expect(local_variable_read_node[:fields].fetch(:variable)).to eql(a_definition.fetch(:id))
        expect(local_variable_read_node[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(local_variable_read_node)).to be_empty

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

        expect(call_node[:kind]).to eq(:call)
        expect(call_node[:line]).to eql(6)
        expect(call_node[:fields].compact.size).to eq(6)
        expect(call_node[:fields].fetch(:name)).to eq(:m)
        expect(call_node[:fields].fetch(:safe_navigation)).to be(false)
        expect(call_node[:fields].fetch(:forwarding)).to be(false)
        expect(call_node[:fields].fetch(:attribute_write)).to be(false)
        expect(call_node[:fields].fetch(:callee)).to eql(m_method.fetch(:id))
        expect(call_node[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(call_node).keys).to contain_exactly(:arguments)
        expect(call_node[:blocks][:arguments][:reachable]).to be_nil
        expect(children(call_node, :arguments).size).to eq(1)

        expect(argument_node[:kind]).to eq(:argument)
        expect(argument_node[:line]).to eql(6)
        expect(argument_node[:fields].compact.size).to eq(1)
        expect(argument_node[:fields].fetch(:parameter)).to eql(a_definition.fetch(:id))
        expect(populated_blocks(argument_node).keys).to contain_exactly(:value)
        expect(argument_node[:blocks][:value][:reachable]).to be_nil
        expect(children(argument_node, :value).size).to eq(1)

        expect(integer_node2[:kind]).to eq(:integer)
        expect(integer_node2[:line]).to eql(6)
        expect(integer_node2[:fields].compact.size).to eq(1)
        expect(integer_node2[:fields].fetch(:value)).to eql(1)
        expect(populated_blocks(integer_node2)).to be_empty

        expect(write_d[:kind]).to eq(:write)
        expect(write_d[:line]).to eql(7)
        expect(write_d[:fields].compact).to be_empty
        expect(populated_blocks(write_d).keys).to contain_exactly(:target, :value)
        expect(write_d[:blocks][:target][:reachable]).to be_nil
        expect(children(write_d, :target).size).to eq(1)

        expect(local_variable_target_node2[:kind]).to eq(:local_variable_target)
        expect(local_variable_target_node2[:line]).to eql(7)
        expect(local_variable_target_node2[:fields].compact.size).to eq(1)
        expect(local_variable_target_node2[:fields].fetch(:variable)).to eql(d_definition.fetch(:id))
        expect(populated_blocks(local_variable_target_node2)).to be_empty
        expect(children(write_d, :value).size).to eq(1)

        expect(m_call2[:kind]).to eq(:call)
        expect(m_call2[:line]).to eql(7)
        expect(m_call2[:fields].compact.size).to eq(7)
        expect(m_call2[:fields].fetch(:failure_class)).to eq(:ArgumentError)
        expect(m_call2[:fields].fetch(:name)).to eq(:m)
        expect(m_call2[:fields].fetch(:safe_navigation)).to be(false)
        expect(m_call2[:fields].fetch(:forwarding)).to be(false)
        expect(m_call2[:fields].fetch(:attribute_write)).to be(false)
        expect(m_call2[:fields].fetch(:callee)).to eql(m_method.fetch(:id))
        expect(m_call2[:fields].fetch(:type)).to eq(:never)
        expect(populated_blocks(m_call2).keys).to contain_exactly(:arguments)
        expect(m_call2[:blocks][:arguments][:reachable]).to be_nil
        expect(children(m_call2, :arguments).size).to eq(3)

        expect(argument_node2[:kind]).to eq(:argument)
        expect(argument_node2[:line]).to eql(7)
        expect(argument_node2[:fields].compact).to be_empty
        expect(populated_blocks(argument_node2).keys).to contain_exactly(:value)
        expect(argument_node2[:blocks][:value][:reachable]).to be_nil
        expect(children(argument_node2, :value).size).to eq(1)

        expect(float_node[:kind]).to eq(:float)
        expect(float_node[:line]).to eql(7)
        expect(float_node[:fields].compact.size).to eq(1)
        expect(float_node[:fields].fetch(:value)).to eq("1.5")
        expect(populated_blocks(float_node)).to be_empty

        expect(argument_node3[:kind]).to eq(:argument)
        expect(argument_node3[:line]).to eql(7)
        expect(argument_node3[:fields].compact).to be_empty
        expect(populated_blocks(argument_node3).keys).to contain_exactly(:value)
        expect(argument_node3[:blocks][:value][:reachable]).to be_nil
        expect(children(argument_node3, :value).size).to eq(1)

        expect(integer_node3[:kind]).to eq(:integer)
        expect(integer_node3[:line]).to eql(7)
        expect(integer_node3[:fields].compact.size).to eq(1)
        expect(integer_node3[:fields].fetch(:value)).to eql(2)
        expect(populated_blocks(integer_node3)).to be_empty

        expect(argument_node4[:kind]).to eq(:argument)
        expect(argument_node4[:line]).to eql(7)
        expect(argument_node4[:fields].compact).to be_empty
        expect(populated_blocks(argument_node4).keys).to contain_exactly(:value)
        expect(argument_node4[:blocks][:value][:reachable]).to be_nil
        expect(children(argument_node4, :value).size).to eq(1)

        expect(integer_node4[:kind]).to eq(:integer)
        expect(integer_node4[:line]).to eql(7)
        expect(integer_node4[:fields].compact.size).to eq(1)
        expect(integer_node4[:fields].fetch(:value)).to eql(3)
        expect(populated_blocks(integer_node4)).to be_empty

        expect(write_e[:kind]).to eq(:write)
        expect(write_e[:line]).to eql(8)
        expect(write_e[:fields].compact).to be_empty
        expect(populated_blocks(write_e).keys).to contain_exactly(:target, :value)
        expect(write_e[:blocks][:target][:reachable]).to be_nil
        expect(children(write_e, :target).size).to eq(1)

        expect(local_variable_target_node3[:kind]).to eq(:local_variable_target)
        expect(local_variable_target_node3[:line]).to eql(8)
        expect(local_variable_target_node3[:fields].compact.size).to eq(1)
        expect(local_variable_target_node3[:fields].fetch(:variable)).to eql(e_definition.fetch(:id))
        expect(populated_blocks(local_variable_target_node3)).to be_empty
        expect(write_e[:blocks][:value][:reachable]).to be_nil
        expect(children(write_e, :value).size).to eq(1)

        expect(call_node2[:kind]).to eq(:call)
        expect(call_node2[:line]).to eql(8)
        expect(call_node2[:fields].compact.size).to eq(7)
        expect(call_node2[:fields].fetch(:failure_class)).to eq(:ArgumentError)
        expect(call_node2[:fields].fetch(:name)).to eq(:m)
        expect(call_node2[:fields].fetch(:safe_navigation)).to be(false)
        expect(call_node2[:fields].fetch(:forwarding)).to be(false)
        expect(call_node2[:fields].fetch(:attribute_write)).to be(false)
        expect(call_node2[:fields].fetch(:callee)).to eql(m_method.fetch(:id))
        expect(call_node2[:fields].fetch(:type)).to eq(:never)
        expect(populated_blocks(call_node2)).to be_empty

        expect(write_f[:kind]).to eq(:write)
        expect(write_f[:line]).to eql(9)
        expect(write_f[:fields].compact).to be_empty
        expect(populated_blocks(write_f).keys).to contain_exactly(:target, :value)
        expect(write_f[:blocks][:target][:reachable]).to be_nil
        expect(children(write_f, :target).size).to eq(1)

        expect(local_variable_target_node4[:kind]).to eq(:local_variable_target)
        expect(local_variable_target_node4[:line]).to eql(9)
        expect(local_variable_target_node4[:fields].compact.size).to eq(1)
        expect(local_variable_target_node4[:fields].fetch(:variable)).to eql(f_definition.fetch(:id))
        expect(populated_blocks(local_variable_target_node4)).to be_empty
        expect(children(write_f, :value).size).to eq(1)

        expect(m_call[:kind]).to eq(:call)
        expect(m_call[:line]).to eql(9)
        expect(m_call[:fields].compact.size).to eq(7)
        expect(m_call[:fields].fetch(:failure_class)).to eq(:ArgumentError)
        expect(m_call[:fields].fetch(:name)).to eq(:m)
        expect(m_call[:fields].fetch(:safe_navigation)).to be(false)
        expect(m_call[:fields].fetch(:forwarding)).to be(false)
        expect(m_call[:fields].fetch(:attribute_write)).to be(false)
        expect(m_call[:fields].fetch(:callee)).to eql(m_method.fetch(:id))
        expect(m_call[:fields].fetch(:type)).to eq(:never)
        expect(populated_blocks(m_call).keys).to contain_exactly(:arguments, :block)
        expect(m_call[:blocks][:arguments][:reachable]).to be_nil
        expect(children(m_call, :arguments).size).to eq(3)

        expect(argument_node5[:kind]).to eq(:argument)
        expect(argument_node5[:line]).to eql(9)
        expect(argument_node5[:fields].compact).to be_empty
        expect(populated_blocks(argument_node5).keys).to contain_exactly(:value)
        expect(argument_node5[:blocks][:value][:reachable]).to be_nil
        expect(children(argument_node5, :value).size).to eq(1)

        expect(integer_node5[:kind]).to eq(:integer)
        expect(integer_node5[:line]).to eql(9)
        expect(integer_node5[:fields].compact.size).to eq(1)
        expect(integer_node5[:fields].fetch(:value)).to eql(1)
        expect(populated_blocks(integer_node5)).to be_empty

        expect(argument_node6[:kind]).to eq(:argument)
        expect(argument_node6[:line]).to eql(9)
        expect(argument_node6[:fields].compact).to be_empty
        expect(populated_blocks(argument_node6).keys).to contain_exactly(:value)
        expect(argument_node6[:blocks][:value][:reachable]).to be_nil
        expect(children(argument_node6, :value).size).to eq(1)

        expect(integer_node6[:kind]).to eq(:integer)
        expect(integer_node6[:line]).to eql(9)
        expect(integer_node6[:fields].compact.size).to eq(1)
        expect(integer_node6[:fields].fetch(:value)).to eql(2)
        expect(populated_blocks(integer_node6)).to be_empty

        expect(argument_node7[:kind]).to eq(:argument)
        expect(argument_node7[:line]).to eql(9)
        expect(argument_node7[:fields].compact).to be_empty
        expect(populated_blocks(argument_node7).keys).to contain_exactly(:value)
        expect(argument_node7[:blocks][:value][:reachable]).to be_nil
        expect(children(argument_node7, :value).size).to eq(1)

        expect(integer_node7[:kind]).to eq(:integer)
        expect(integer_node7[:line]).to eql(9)
        expect(integer_node7[:fields].compact.size).to eq(1)
        expect(integer_node7[:fields].fetch(:value)).to eql(3)
        expect(populated_blocks(integer_node7)).to be_empty
        expect(children(m_call, :block).size).to eq(1)

        expect(block_node[:kind]).to eq(:block)
        expect(block_node[:line]).to eql(9)
        expect(block_node[:fields].compact.size).to eq(2)
        expect(block_node[:fields].fetch(:trailing_comma)).to be(false)
        expect(block_node[:fields].fetch(:return_variable)).to eql(return_value2.fetch(:id))
        expect(populated_blocks(block_node).keys).to contain_exactly(:body)
        expect(block_node[:blocks][:body][:reachable]).to be_nil
        expect(children(block_node, :body).size).to eq(1)

        expect(block_scope[:kind]).to eq(:scope)
        expect(block_scope[:line]).to eql(9)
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
        expect(break_node[:line]).to eql(9)
        expect(break_node[:fields].compact.size).to eq(1)
        expect(break_node[:fields].fetch(:target)).to eql(block_node.fetch(:id))
        expect(populated_blocks(break_node).keys).to contain_exactly(:value)
        expect(break_node[:blocks][:value][:reachable]).to be_nil
        expect(children(break_node, :value).size).to eq(1)

        expect(integer_node8[:kind]).to eq(:integer)
        expect(integer_node8[:line]).to eql(9)
        expect(integer_node8[:fields].compact.size).to eq(1)
        expect(integer_node8[:fields].fetch(:value)).to eql(2)
        expect(populated_blocks(integer_node8)).to be_empty
      end
    end

    context "with calls that pass keyword arguments the method does not take and miss a required one" do
      let(:source) { <<~RUBY }
        #{prelude}def n(a, k:, j: 1) = a
        g = n(1, k: 2)
        h = n(1)
        i = n(1, k: 2, l: 3)
        def o(a) = a
        r = o(1, k: 1)
      RUBY

      let(:n_method) { statements.fetch(2) }
      let(:n_method_scope) { children(n_method, :body).fetch(0) }
      let(:return_value) { children(n_method_scope, :variables).fetch(4) }
      let(:a_definition) { children(n_method_scope, :variables).fetch(1) }
      let(:k_definition) { children(n_method_scope, :variables).fetch(2) }
      let(:j_definition) { children(n_method_scope, :variables).fetch(3) }
      let(:g_definition) { variable_definitions.fetch(1) }
      let(:h_definition) { variable_definitions.fetch(2) }
      let(:i_definition) { variable_definitions.fetch(3) }
      let(:o_method) { statements.fetch(6) }
      let(:o_method_scope) { children(o_method, :body).fetch(0) }
      let(:return_value2) { children(o_method_scope, :variables).fetch(2) }
      let(:a_definition2) { children(o_method_scope, :variables).fetch(1) }
      let(:r_definition) { variable_definitions.fetch(4) }
      let(:write_g) { statements.fetch(3) }
      let(:n_call) { children(write_g, :value).fetch(0) }
      let(:write_h) { statements.fetch(4) }
      let(:write_i) { statements.fetch(5) }
      let(:n_call2) { children(write_i, :value).fetch(0) }
      let(:write_r) { statements.fetch(7) }

      let(:n_method_block_names) { %i[positional_parameters keyword_parameters body] }
      let(:parameter_node) { children(n_method, :positional_parameters).fetch(0) }
      let(:parameter_node2) { children(n_method, :keyword_parameters).fetch(0) }
      let(:parameter_node3) { children(n_method, :keyword_parameters).fetch(1) }
      let(:integer_node) { children(parameter_node3, :value).fetch(0) }
      let(:variable_definition_node) { children(n_method_scope, :variables).fetch(0) }
      let(:local_variable_read_node) { children(n_method_scope, :body).fetch(0) }
      let(:local_variable_target_node) { children(write_g, :target).fetch(0) }
      let(:argument_node) { children(n_call, :arguments).fetch(0) }
      let(:integer_node2) { children(argument_node, :value).fetch(0) }
      let(:argument_node2) { children(n_call, :arguments).fetch(1) }
      let(:integer_node3) { children(argument_node2, :value).fetch(0) }
      let(:local_variable_target_node2) { children(write_h, :target).fetch(0) }
      let(:call_node) { children(write_h, :value).fetch(0) }
      let(:argument_node3) { children(call_node, :arguments).fetch(0) }
      let(:integer_node4) { children(argument_node3, :value).fetch(0) }
      let(:local_variable_target_node3) { children(write_i, :target).fetch(0) }
      let(:argument_node4) { children(n_call2, :arguments).fetch(0) }
      let(:integer_node5) { children(argument_node4, :value).fetch(0) }
      let(:argument_node5) { children(n_call2, :arguments).fetch(1) }
      let(:integer_node6) { children(argument_node5, :value).fetch(0) }
      let(:argument_node6) { children(n_call2, :arguments).fetch(2) }
      let(:integer_node7) { children(argument_node6, :value).fetch(0) }
      let(:parameter_node4) { children(o_method, :positional_parameters).fetch(0) }
      let(:variable_definition_node2) { children(o_method_scope, :variables).fetch(0) }
      let(:local_variable_read_node2) { children(o_method_scope, :body).fetch(0) }
      let(:local_variable_target_node4) { children(write_r, :target).fetch(0) }
      let(:call_node2) { children(write_r, :value).fetch(0) }
      let(:argument_node7) { children(call_node2, :arguments).fetch(0) }
      let(:integer_node8) { children(argument_node7, :value).fetch(0) }
      let(:argument_node8) { children(call_node2, :arguments).fetch(1) }
      let(:integer_node9) { children(argument_node8, :value).fetch(0) }

      it do # rubocop:disable Metrics/BlockLength
        expect(variable_definitions.size).to eq(5)

        expect(self_definition[:kind]).to eq(:variable_definition)
        expect(self_definition[:line]).to be_nil
        expect(self_definition[:fields].compact.size).to eq(2)
        expect(self_definition[:fields].fetch(:name)).to eq(:self)
        expect(self_definition[:fields].fetch(:type)).to eq(:Object)
        expect(populated_blocks(self_definition)).to be_empty

        expect(g_definition[:kind]).to eq(:variable_definition)
        expect(g_definition[:line]).to be_nil
        expect(g_definition[:fields].compact.size).to eq(2)
        expect(g_definition[:fields].fetch(:name)).to eq(:g)
        expect(g_definition[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(g_definition)).to be_empty

        expect(h_definition[:kind]).to eq(:variable_definition)
        expect(h_definition[:line]).to be_nil
        expect(h_definition[:fields].compact.size).to eq(2)
        expect(h_definition[:fields].fetch(:name)).to eq(:h)
        expect(h_definition[:fields].fetch(:type)).to eq(:nil)
        expect(populated_blocks(h_definition)).to be_empty

        expect(i_definition[:kind]).to eq(:variable_definition)
        expect(i_definition[:line]).to be_nil
        expect(i_definition[:fields].compact.size).to eq(2)
        expect(i_definition[:fields].fetch(:name)).to eq(:i)
        expect(i_definition[:fields].fetch(:type)).to eq(:nil)
        expect(populated_blocks(i_definition)).to be_empty

        expect(r_definition[:kind]).to eq(:variable_definition)
        expect(r_definition[:line]).to be_nil
        expect(r_definition[:fields].compact.size).to eq(2)
        expect(r_definition[:fields].fetch(:name)).to eq(:r)
        expect(r_definition[:fields].fetch(:type)).to eq(:nil)
        expect(populated_blocks(r_definition)).to be_empty
        expect(statements.drop(2).size).to eq(6)

        expect(n_method[:kind]).to eq(:method_definition)
        expect(n_method[:line]).to eql(5)
        expect(n_method[:fields].compact.size).to eq(4)
        expect(n_method[:fields].fetch(:name)).to eq(:n)
        expect(n_method[:fields].fetch(:kind)).to eq(:def)
        expect(n_method[:fields].fetch(:forwarding)).to be(false)
        expect(n_method[:fields].fetch(:return_variable)).to eql(return_value.fetch(:id))
        expect(populated_blocks(n_method).keys).to contain_exactly(*n_method_block_names)
        expect(n_method[:blocks][:positional_parameters][:reachable]).to be_nil
        expect(children(n_method, :positional_parameters).size).to eq(1)

        expect(parameter_node[:kind]).to eq(:parameter)
        expect(parameter_node[:line]).to eql(5)
        expect(parameter_node[:fields].compact.size).to eq(1)
        expect(parameter_node[:fields].fetch(:variable)).to eql(a_definition.fetch(:id))
        expect(populated_blocks(parameter_node)).to be_empty
        expect(n_method[:blocks][:keyword_parameters][:reachable]).to be_nil
        expect(children(n_method, :keyword_parameters).size).to eq(2)

        expect(parameter_node2[:kind]).to eq(:parameter)
        expect(parameter_node2[:line]).to eql(5)
        expect(parameter_node2[:fields].compact.size).to eq(1)
        expect(parameter_node2[:fields].fetch(:variable)).to eql(k_definition.fetch(:id))
        expect(populated_blocks(parameter_node2)).to be_empty

        expect(parameter_node3[:kind]).to eq(:parameter)
        expect(parameter_node3[:line]).to eql(5)
        expect(parameter_node3[:fields].compact.size).to eq(1)
        expect(parameter_node3[:fields].fetch(:variable)).to eql(j_definition.fetch(:id))
        expect(populated_blocks(parameter_node3).keys).to contain_exactly(:value)
        expect(parameter_node3[:blocks][:value][:reachable]).to be_nil
        expect(children(parameter_node3, :value).size).to eq(1)

        expect(integer_node[:kind]).to eq(:integer)
        expect(integer_node[:line]).to eql(5)
        expect(integer_node[:fields].compact.size).to eq(1)
        expect(integer_node[:fields].fetch(:value)).to eql(1)
        expect(populated_blocks(integer_node)).to be_empty
        expect(children(n_method, :body).size).to eq(1)

        expect(n_method_scope[:kind]).to eq(:scope)
        expect(n_method_scope[:line]).to eql(5)
        expect(n_method_scope[:fields].compact).to be_empty
        expect(populated_blocks(n_method_scope).keys).to contain_exactly(:variables, :body)
        expect(n_method_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(n_method_scope, :variables).size).to eq(5)

        expect(variable_definition_node[:kind]).to eq(:variable_definition)
        expect(variable_definition_node[:line]).to be_nil
        expect(variable_definition_node[:fields].compact.size).to eq(2)
        expect(variable_definition_node[:fields].fetch(:name)).to eq(:self)
        expect(variable_definition_node[:fields].fetch(:type)).to eq(:Object)
        expect(populated_blocks(variable_definition_node)).to be_empty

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
        expect(k_definition[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(k_definition)).to be_empty

        expect(j_definition[:kind]).to eq(:variable_definition)
        expect(j_definition[:line]).to be_nil
        expect(j_definition[:fields].compact.size).to eq(2)
        expect(j_definition[:fields].fetch(:name)).to eq(:j)
        expect(j_definition[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(j_definition)).to be_empty

        expect(return_value[:kind]).to eq(:variable_definition)
        expect(return_value[:line]).to be_nil
        expect(return_value[:fields].compact.size).to eq(1)
        expect(return_value[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(return_value)).to be_empty
        expect(n_method_scope[:blocks][:body][:reachable]).to be_nil
        expect(children(n_method_scope, :body).size).to eq(1)

        expect(local_variable_read_node[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node[:line]).to eql(5)
        expect(local_variable_read_node[:fields].compact.size).to eq(2)
        expect(local_variable_read_node[:fields].fetch(:variable)).to eql(a_definition.fetch(:id))
        expect(local_variable_read_node[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(local_variable_read_node)).to be_empty

        expect(write_g[:kind]).to eq(:write)
        expect(write_g[:line]).to eql(6)
        expect(write_g[:fields].compact).to be_empty
        expect(populated_blocks(write_g).keys).to contain_exactly(:target, :value)
        expect(write_g[:blocks][:target][:reachable]).to be_nil
        expect(children(write_g, :target).size).to eq(1)

        expect(local_variable_target_node[:kind]).to eq(:local_variable_target)
        expect(local_variable_target_node[:line]).to eql(6)
        expect(local_variable_target_node[:fields].compact.size).to eq(1)
        expect(local_variable_target_node[:fields].fetch(:variable)).to eql(g_definition.fetch(:id))
        expect(populated_blocks(local_variable_target_node)).to be_empty
        expect(children(write_g, :value).size).to eq(1)

        expect(n_call[:kind]).to eq(:call)
        expect(n_call[:line]).to eql(6)
        expect(n_call[:fields].compact.size).to eq(6)
        expect(n_call[:fields].fetch(:name)).to eq(:n)
        expect(n_call[:fields].fetch(:safe_navigation)).to be(false)
        expect(n_call[:fields].fetch(:forwarding)).to be(false)
        expect(n_call[:fields].fetch(:attribute_write)).to be(false)
        expect(n_call[:fields].fetch(:callee)).to eql(n_method.fetch(:id))
        expect(n_call[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(n_call).keys).to contain_exactly(:arguments)
        expect(n_call[:blocks][:arguments][:reachable]).to be_nil
        expect(children(n_call, :arguments).size).to eq(2)

        expect(argument_node[:kind]).to eq(:argument)
        expect(argument_node[:line]).to eql(6)
        expect(argument_node[:fields].compact.size).to eq(1)
        expect(argument_node[:fields].fetch(:parameter)).to eql(a_definition.fetch(:id))
        expect(populated_blocks(argument_node).keys).to contain_exactly(:value)
        expect(argument_node[:blocks][:value][:reachable]).to be_nil
        expect(children(argument_node, :value).size).to eq(1)

        expect(integer_node2[:kind]).to eq(:integer)
        expect(integer_node2[:line]).to eql(6)
        expect(integer_node2[:fields].compact.size).to eq(1)
        expect(integer_node2[:fields].fetch(:value)).to eql(1)
        expect(populated_blocks(integer_node2)).to be_empty

        expect(argument_node2[:kind]).to eq(:argument)
        expect(argument_node2[:line]).to eql(6)
        expect(argument_node2[:fields].compact.size).to eq(2)
        expect(argument_node2[:fields].fetch(:name)).to eq(:k)
        expect(argument_node2[:fields].fetch(:parameter)).to eql(k_definition.fetch(:id))
        expect(populated_blocks(argument_node2).keys).to contain_exactly(:value)
        expect(argument_node2[:blocks][:value][:reachable]).to be_nil
        expect(children(argument_node2, :value).size).to eq(1)

        expect(integer_node3[:kind]).to eq(:integer)
        expect(integer_node3[:line]).to eql(6)
        expect(integer_node3[:fields].compact.size).to eq(1)
        expect(integer_node3[:fields].fetch(:value)).to eql(2)
        expect(populated_blocks(integer_node3)).to be_empty

        expect(write_h[:kind]).to eq(:write)
        expect(write_h[:line]).to eql(7)
        expect(write_h[:fields].compact).to be_empty
        expect(populated_blocks(write_h).keys).to contain_exactly(:target, :value)
        expect(write_h[:blocks][:target][:reachable]).to be_nil
        expect(children(write_h, :target).size).to eq(1)

        expect(local_variable_target_node2[:kind]).to eq(:local_variable_target)
        expect(local_variable_target_node2[:line]).to eql(7)
        expect(local_variable_target_node2[:fields].compact.size).to eq(1)
        expect(local_variable_target_node2[:fields].fetch(:variable)).to eql(h_definition.fetch(:id))
        expect(populated_blocks(local_variable_target_node2)).to be_empty
        expect(write_h[:blocks][:value][:reachable]).to be_nil
        expect(children(write_h, :value).size).to eq(1)

        expect(call_node[:kind]).to eq(:call)
        expect(call_node[:line]).to eql(7)
        expect(call_node[:fields].compact.size).to eq(7)
        expect(call_node[:fields].fetch(:failure_class)).to eq(:ArgumentError)
        expect(call_node[:fields].fetch(:name)).to eq(:n)
        expect(call_node[:fields].fetch(:safe_navigation)).to be(false)
        expect(call_node[:fields].fetch(:forwarding)).to be(false)
        expect(call_node[:fields].fetch(:attribute_write)).to be(false)
        expect(call_node[:fields].fetch(:callee)).to eql(n_method.fetch(:id))
        expect(call_node[:fields].fetch(:type)).to eq(:never)
        expect(populated_blocks(call_node).keys).to contain_exactly(:arguments)
        expect(call_node[:blocks][:arguments][:reachable]).to be_nil
        expect(children(call_node, :arguments).size).to eq(1)

        expect(argument_node3[:kind]).to eq(:argument)
        expect(argument_node3[:line]).to eql(7)
        expect(argument_node3[:fields].compact).to be_empty
        expect(populated_blocks(argument_node3).keys).to contain_exactly(:value)
        expect(argument_node3[:blocks][:value][:reachable]).to be_nil
        expect(children(argument_node3, :value).size).to eq(1)

        expect(integer_node4[:kind]).to eq(:integer)
        expect(integer_node4[:line]).to eql(7)
        expect(integer_node4[:fields].compact.size).to eq(1)
        expect(integer_node4[:fields].fetch(:value)).to eql(1)
        expect(populated_blocks(integer_node4)).to be_empty

        expect(write_i[:kind]).to eq(:write)
        expect(write_i[:line]).to eql(8)
        expect(write_i[:fields].compact).to be_empty
        expect(populated_blocks(write_i).keys).to contain_exactly(:target, :value)
        expect(write_i[:blocks][:target][:reachable]).to be_nil
        expect(children(write_i, :target).size).to eq(1)

        expect(local_variable_target_node3[:kind]).to eq(:local_variable_target)
        expect(local_variable_target_node3[:line]).to eql(8)
        expect(local_variable_target_node3[:fields].compact.size).to eq(1)
        expect(local_variable_target_node3[:fields].fetch(:variable)).to eql(i_definition.fetch(:id))
        expect(populated_blocks(local_variable_target_node3)).to be_empty
        expect(children(write_i, :value).size).to eq(1)

        expect(n_call2[:kind]).to eq(:call)
        expect(n_call2[:line]).to eql(8)
        expect(n_call2[:fields].compact.size).to eq(7)
        expect(n_call2[:fields].fetch(:failure_class)).to eq(:ArgumentError)
        expect(n_call2[:fields].fetch(:name)).to eq(:n)
        expect(n_call2[:fields].fetch(:safe_navigation)).to be(false)
        expect(n_call2[:fields].fetch(:forwarding)).to be(false)
        expect(n_call2[:fields].fetch(:attribute_write)).to be(false)
        expect(n_call2[:fields].fetch(:callee)).to eql(n_method.fetch(:id))
        expect(n_call2[:fields].fetch(:type)).to eq(:never)
        expect(populated_blocks(n_call2).keys).to contain_exactly(:arguments)
        expect(n_call2[:blocks][:arguments][:reachable]).to be_nil
        expect(children(n_call2, :arguments).size).to eq(3)

        expect(argument_node4[:kind]).to eq(:argument)
        expect(argument_node4[:line]).to eql(8)
        expect(argument_node4[:fields].compact).to be_empty
        expect(populated_blocks(argument_node4).keys).to contain_exactly(:value)
        expect(argument_node4[:blocks][:value][:reachable]).to be_nil
        expect(children(argument_node4, :value).size).to eq(1)

        expect(integer_node5[:kind]).to eq(:integer)
        expect(integer_node5[:line]).to eql(8)
        expect(integer_node5[:fields].compact.size).to eq(1)
        expect(integer_node5[:fields].fetch(:value)).to eql(1)
        expect(populated_blocks(integer_node5)).to be_empty

        expect(argument_node5[:kind]).to eq(:argument)
        expect(argument_node5[:line]).to eql(8)
        expect(argument_node5[:fields].compact.size).to eq(1)
        expect(argument_node5[:fields].fetch(:name)).to eq(:k)
        expect(populated_blocks(argument_node5).keys).to contain_exactly(:value)
        expect(argument_node5[:blocks][:value][:reachable]).to be_nil
        expect(children(argument_node5, :value).size).to eq(1)

        expect(integer_node6[:kind]).to eq(:integer)
        expect(integer_node6[:line]).to eql(8)
        expect(integer_node6[:fields].compact.size).to eq(1)
        expect(integer_node6[:fields].fetch(:value)).to eql(2)
        expect(populated_blocks(integer_node6)).to be_empty

        expect(argument_node6[:kind]).to eq(:argument)
        expect(argument_node6[:line]).to eql(8)
        expect(argument_node6[:fields].compact.size).to eq(1)
        expect(argument_node6[:fields].fetch(:name)).to eq(:l)
        expect(populated_blocks(argument_node6).keys).to contain_exactly(:value)
        expect(argument_node6[:blocks][:value][:reachable]).to be_nil
        expect(children(argument_node6, :value).size).to eq(1)

        expect(integer_node7[:kind]).to eq(:integer)
        expect(integer_node7[:line]).to eql(8)
        expect(integer_node7[:fields].compact.size).to eq(1)
        expect(integer_node7[:fields].fetch(:value)).to eql(3)
        expect(populated_blocks(integer_node7)).to be_empty

        expect(o_method[:kind]).to eq(:method_definition)
        expect(o_method[:line]).to eql(9)
        expect(o_method[:fields].compact.size).to eq(4)
        expect(o_method[:fields].fetch(:name)).to eq(:o)
        expect(o_method[:fields].fetch(:kind)).to eq(:def)
        expect(o_method[:fields].fetch(:forwarding)).to be(false)
        expect(o_method[:fields].fetch(:return_variable)).to eql(return_value2.fetch(:id))
        expect(populated_blocks(o_method).keys).to contain_exactly(:positional_parameters, :body)
        expect(o_method[:blocks][:positional_parameters][:reachable]).to be_nil
        expect(children(o_method, :positional_parameters).size).to eq(1)

        expect(parameter_node4[:kind]).to eq(:parameter)
        expect(parameter_node4[:line]).to eql(9)
        expect(parameter_node4[:fields].compact.size).to eq(1)
        expect(parameter_node4[:fields].fetch(:variable)).to eql(a_definition2.fetch(:id))
        expect(populated_blocks(parameter_node4)).to be_empty
        expect(o_method[:blocks][:body][:reachable]).to be_nil
        expect(children(o_method, :body).size).to eq(1)

        expect(o_method_scope[:kind]).to eq(:scope)
        expect(o_method_scope[:line]).to eql(9)
        expect(o_method_scope[:fields].compact).to be_empty
        expect(populated_blocks(o_method_scope).keys).to contain_exactly(:variables, :body)
        expect(o_method_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(o_method_scope, :variables).size).to eq(3)

        expect(variable_definition_node2[:kind]).to eq(:variable_definition)
        expect(variable_definition_node2[:line]).to be_nil
        expect(variable_definition_node2[:fields].compact.size).to eq(1)
        expect(variable_definition_node2[:fields].fetch(:name)).to eq(:self)
        expect(populated_blocks(variable_definition_node2)).to be_empty

        expect(a_definition2[:kind]).to eq(:variable_definition)
        expect(a_definition2[:line]).to be_nil
        expect(a_definition2[:fields].compact.size).to eq(1)
        expect(a_definition2[:fields].fetch(:name)).to eq(:a)
        expect(populated_blocks(a_definition2)).to be_empty

        expect(return_value2[:kind]).to eq(:variable_definition)
        expect(return_value2[:line]).to be_nil
        expect(return_value2[:fields].compact).to be_empty
        expect(populated_blocks(return_value2)).to be_empty
        expect(o_method_scope[:blocks][:body][:reachable]).to be_nil
        expect(children(o_method_scope, :body).size).to eq(1)

        expect(local_variable_read_node2[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node2[:line]).to eql(9)
        expect(local_variable_read_node2[:fields].compact.size).to eq(1)
        expect(local_variable_read_node2[:fields].fetch(:variable)).to eql(a_definition2.fetch(:id))
        expect(populated_blocks(local_variable_read_node2)).to be_empty

        expect(write_r[:kind]).to eq(:write)
        expect(write_r[:line]).to eql(10)
        expect(write_r[:fields].compact).to be_empty
        expect(populated_blocks(write_r).keys).to contain_exactly(:target, :value)
        expect(write_r[:blocks][:target][:reachable]).to be_nil
        expect(children(write_r, :target).size).to eq(1)

        expect(local_variable_target_node4[:kind]).to eq(:local_variable_target)
        expect(local_variable_target_node4[:line]).to eql(10)
        expect(local_variable_target_node4[:fields].compact.size).to eq(1)
        expect(local_variable_target_node4[:fields].fetch(:variable)).to eql(r_definition.fetch(:id))
        expect(populated_blocks(local_variable_target_node4)).to be_empty
        expect(children(write_r, :value).size).to eq(1)

        expect(call_node2[:kind]).to eq(:call)
        expect(call_node2[:line]).to eql(10)
        expect(call_node2[:fields].compact.size).to eq(7)
        expect(call_node2[:fields].fetch(:failure_class)).to eq(:ArgumentError)
        expect(call_node2[:fields].fetch(:name)).to eq(:o)
        expect(call_node2[:fields].fetch(:safe_navigation)).to be(false)
        expect(call_node2[:fields].fetch(:forwarding)).to be(false)
        expect(call_node2[:fields].fetch(:attribute_write)).to be(false)
        expect(call_node2[:fields].fetch(:callee)).to eql(o_method.fetch(:id))
        expect(call_node2[:fields].fetch(:type)).to eq(:never)
        expect(populated_blocks(call_node2).keys).to contain_exactly(:arguments)
        expect(call_node2[:blocks][:arguments][:reachable]).to be_nil
        expect(children(call_node2, :arguments).size).to eq(2)

        expect(argument_node7[:kind]).to eq(:argument)
        expect(argument_node7[:line]).to eql(10)
        expect(argument_node7[:fields].compact).to be_empty
        expect(populated_blocks(argument_node7).keys).to contain_exactly(:value)
        expect(argument_node7[:blocks][:value][:reachable]).to be_nil
        expect(children(argument_node7, :value).size).to eq(1)

        expect(integer_node8[:kind]).to eq(:integer)
        expect(integer_node8[:line]).to eql(10)
        expect(integer_node8[:fields].compact.size).to eq(1)
        expect(integer_node8[:fields].fetch(:value)).to eql(1)
        expect(populated_blocks(integer_node8)).to be_empty

        expect(argument_node8[:kind]).to eq(:argument)
        expect(argument_node8[:line]).to eql(10)
        expect(argument_node8[:fields].compact.size).to eq(1)
        expect(argument_node8[:fields].fetch(:name)).to eq(:k)
        expect(populated_blocks(argument_node8).keys).to contain_exactly(:value)
        expect(argument_node8[:blocks][:value][:reachable]).to be_nil
        expect(children(argument_node8, :value).size).to eq(1)

        expect(integer_node9[:kind]).to eq(:integer)
        expect(integer_node9[:line]).to eql(10)
        expect(integer_node9[:fields].compact.size).to eq(1)
        expect(integer_node9[:fields].fetch(:value)).to eql(1)
        expect(populated_blocks(integer_node9)).to be_empty
      end
    end

    context "with calls of a method that forwards arguments with ... and a call that misses its parameter" do
      let(:source) { <<~RUBY }
        #{prelude}def g(b = 0) = b
        def f(a, ...) = g(...)
        u = f(1, 2)
        v = f(1)
        w = f
      RUBY
      let(:g_method) { statements.fetch(2) }
      let(:g_method_scope) { children(g_method, :body).fetch(0) }
      let(:return_value) { children(g_method_scope, :variables).fetch(2) }
      let(:b_definition) { children(g_method_scope, :variables).fetch(1) }
      let(:g_method2) { statements.fetch(3) }
      let(:g_method2_scope) { children(g_method2, :body).fetch(0) }
      let(:return_value2) { children(g_method2_scope, :variables).fetch(2) }
      let(:b_definition2) { children(g_method2_scope, :variables).fetch(1) }
      let(:f_method) { statements.fetch(4) }
      let(:f_method_scope) { children(f_method, :body).fetch(0) }
      let(:return_value3) { children(f_method_scope, :variables).fetch(2) }
      let(:a_definition) { children(f_method_scope, :variables).fetch(1) }
      let(:return_value4) { children(f_method_scope, :variables).fetch(4) }
      let(:f_method2) { statements.fetch(5) }
      let(:f_method2_scope) { children(f_method2, :body).fetch(0) }
      let(:return_value5) { children(f_method2_scope, :variables).fetch(2) }
      let(:a_definition2) { children(f_method2_scope, :variables).fetch(1) }
      let(:u_definition) { variable_definitions.fetch(1) }
      let(:v_definition) { variable_definitions.fetch(2) }
      let(:w_definition) { variable_definitions.fetch(3) }
      let(:g_call) { children(f_method_scope, :body).fetch(0) }
      let(:f_block_parameter) { children(f_method, :block_parameter).fetch(0) }
      let(:f_block_definition) { children(f_method_scope, :variables).fetch(3) }
      let(:f_block_argument) { children(g_call, :block).fetch(0) }
      let(:f_block_read) { children(f_block_argument, :expression).fetch(0) }
      let(:write_u) { statements.fetch(6) }
      let(:f_call) { children(write_u, :value).fetch(0) }
      let(:write_v) { statements.fetch(7) }
      let(:write_w) { statements.fetch(8) }
      let(:parameter_node) { children(g_method, :positional_parameters).fetch(0) }
      let(:integer_node) { children(parameter_node, :value).fetch(0) }
      let(:variable_definition_node) { children(g_method_scope, :variables).fetch(0) }
      let(:local_variable_read_node) { children(g_method_scope, :body).fetch(0) }
      let(:parameter_node2) { children(g_method2, :positional_parameters).fetch(0) }
      let(:integer_node2) { children(parameter_node2, :value).fetch(0) }
      let(:variable_definition_node2) { children(g_method2_scope, :variables).fetch(0) }
      let(:local_variable_read_node2) { children(g_method2_scope, :body).fetch(0) }
      let(:parameter_node3) { children(f_method, :positional_parameters).fetch(0) }
      let(:parameter_node4) { children(f_method, :positional_parameters).fetch(1) }
      let(:variable_definition_node3) { children(f_method_scope, :variables).fetch(0) }
      let(:argument_node) { children(g_call, :arguments).fetch(0) }
      let(:local_variable_read_node3) { children(argument_node, :value).fetch(0) }
      let(:parameter_node5) { children(f_method2, :positional_parameters).fetch(0) }
      let(:variable_definition_node4) { children(f_method2_scope, :variables).fetch(0) }
      let(:call_node) { children(f_method2_scope, :body).fetch(0) }
      let(:f_method2_block_parameter) { children(f_method2, :block_parameter).fetch(0) }
      let(:f_method2_block_definition) { children(f_method2_scope, :variables).fetch(3) }
      let(:f_method2_block_argument) { children(call_node, :block).fetch(0) }
      let(:f_method2_block_read) { children(f_method2_block_argument, :expression).fetch(0) }
      let(:local_variable_target_node) { children(write_u, :target).fetch(0) }
      let(:argument_node2) { children(f_call, :arguments).fetch(0) }
      let(:integer_node3) { children(argument_node2, :value).fetch(0) }
      let(:argument_node3) { children(f_call, :arguments).fetch(1) }
      let(:integer_node4) { children(argument_node3, :value).fetch(0) }
      let(:local_variable_target_node2) { children(write_v, :target).fetch(0) }
      let(:call_node2) { children(write_v, :value).fetch(0) }
      let(:argument_node4) { children(call_node2, :arguments).fetch(0) }
      let(:integer_node5) { children(argument_node4, :value).fetch(0) }
      let(:local_variable_target_node3) { children(write_w, :target).fetch(0) }
      let(:call_node3) { children(write_w, :value).fetch(0) }

      it do # rubocop:disable Metrics/BlockLength
        expect(variable_definitions.size).to eq(4)

        expect(self_definition[:kind]).to eq(:variable_definition)
        expect(self_definition[:line]).to be_nil
        expect(self_definition[:fields].compact.size).to eq(2)
        expect(self_definition[:fields].fetch(:name)).to eq(:self)
        expect(self_definition[:fields].fetch(:type)).to eq(:Object)
        expect(populated_blocks(self_definition)).to be_empty

        expect(u_definition[:kind]).to eq(:variable_definition)
        expect(u_definition[:line]).to be_nil
        expect(u_definition[:fields].compact.size).to eq(2)
        expect(u_definition[:fields].fetch(:name)).to eq(:u)
        expect(u_definition[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(u_definition)).to be_empty

        expect(v_definition[:kind]).to eq(:variable_definition)
        expect(v_definition[:line]).to be_nil
        expect(v_definition[:fields].compact.size).to eq(2)
        expect(v_definition[:fields].fetch(:name)).to eq(:v)
        expect(v_definition[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(v_definition)).to be_empty

        expect(w_definition[:kind]).to eq(:variable_definition)
        expect(w_definition[:line]).to be_nil
        expect(w_definition[:fields].compact.size).to eq(2)
        expect(w_definition[:fields].fetch(:name)).to eq(:w)
        expect(w_definition[:fields].fetch(:type)).to eq(:nil)
        expect(populated_blocks(w_definition)).to be_empty
        expect(statements.drop(2).size).to eq(7)

        expect(g_method[:kind]).to eq(:method_definition)
        expect(g_method[:line]).to eql(5)
        expect(g_method[:fields].compact.size).to eq(4)
        expect(g_method[:fields].fetch(:name)).to eq(:g)
        expect(g_method[:fields].fetch(:kind)).to eq(:def)
        expect(g_method[:fields].fetch(:forwarding)).to be(false)
        expect(g_method[:fields].fetch(:return_variable)).to eql(return_value.fetch(:id))
        expect(populated_blocks(g_method).keys).to contain_exactly(:positional_parameters, :body)
        expect(g_method[:blocks][:positional_parameters][:reachable]).to be_nil
        expect(children(g_method, :positional_parameters).size).to eq(1)

        expect(parameter_node[:kind]).to eq(:parameter)
        expect(parameter_node[:line]).to eql(5)
        expect(parameter_node[:fields].compact.size).to eq(1)
        expect(parameter_node[:fields].fetch(:variable)).to eql(b_definition.fetch(:id))
        expect(populated_blocks(parameter_node).keys).to contain_exactly(:value)
        expect(parameter_node[:blocks][:value][:reachable]).to be_nil
        expect(children(parameter_node, :value).size).to eq(1)

        expect(integer_node[:kind]).to eq(:integer)
        expect(integer_node[:line]).to eql(5)
        expect(integer_node[:fields].compact.size).to eq(1)
        expect(integer_node[:fields].fetch(:value)).to eql(0)
        expect(populated_blocks(integer_node)).to be_empty
        expect(g_method[:blocks][:body][:reachable]).to be_nil
        expect(children(g_method, :body).size).to eq(1)

        expect(g_method_scope[:kind]).to eq(:scope)
        expect(g_method_scope[:line]).to eql(5)
        expect(g_method_scope[:fields].compact).to be_empty
        expect(populated_blocks(g_method_scope).keys).to contain_exactly(:variables, :body)
        expect(g_method_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(g_method_scope, :variables).size).to eq(3)

        expect(variable_definition_node[:kind]).to eq(:variable_definition)
        expect(variable_definition_node[:line]).to be_nil
        expect(variable_definition_node[:fields].compact.size).to eq(2)
        expect(variable_definition_node[:fields].fetch(:name)).to eq(:self)
        expect(variable_definition_node[:fields].fetch(:type)).to eq(:Object)
        expect(populated_blocks(variable_definition_node)).to be_empty

        expect(b_definition[:kind]).to eq(:variable_definition)
        expect(b_definition[:line]).to be_nil
        expect(b_definition[:fields].compact.size).to eq(2)
        expect(b_definition[:fields].fetch(:name)).to eq(:b)
        expect(b_definition[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(b_definition)).to be_empty

        expect(return_value[:kind]).to eq(:variable_definition)
        expect(return_value[:line]).to be_nil
        expect(return_value[:fields].compact.size).to eq(1)
        expect(return_value[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(return_value)).to be_empty
        expect(g_method_scope[:blocks][:body][:reachable]).to be_nil
        expect(children(g_method_scope, :body).size).to eq(1)

        expect(local_variable_read_node[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node[:line]).to eql(5)
        expect(local_variable_read_node[:fields].compact.size).to eq(2)
        expect(local_variable_read_node[:fields].fetch(:variable)).to eql(b_definition.fetch(:id))
        expect(local_variable_read_node[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(local_variable_read_node)).to be_empty

        expect(g_method2[:kind]).to eq(:method_definition)
        expect(g_method2[:line]).to eql(5)
        expect(g_method2[:fields].compact.size).to eq(4)
        expect(g_method2[:fields].fetch(:name)).to eq(:g)
        expect(g_method2[:fields].fetch(:kind)).to eq(:def)
        expect(g_method2[:fields].fetch(:forwarding)).to be(false)
        expect(g_method2[:fields].fetch(:return_variable)).to eql(return_value2.fetch(:id))
        expect(populated_blocks(g_method2).keys).to contain_exactly(:positional_parameters, :body)
        expect(g_method2[:blocks][:positional_parameters][:reachable]).to be_nil
        expect(children(g_method2, :positional_parameters).size).to eq(1)

        expect(parameter_node2[:kind]).to eq(:parameter)
        expect(parameter_node2[:line]).to eql(5)
        expect(parameter_node2[:fields].compact.size).to eq(1)
        expect(parameter_node2[:fields].fetch(:variable)).to eql(b_definition2.fetch(:id))
        expect(populated_blocks(parameter_node2).keys).to contain_exactly(:value)
        expect(parameter_node2[:blocks][:value][:reachable]).to be_nil
        expect(children(parameter_node2, :value).size).to eq(1)

        expect(integer_node2[:kind]).to eq(:integer)
        expect(integer_node2[:line]).to eql(5)
        expect(integer_node2[:fields].compact.size).to eq(1)
        expect(integer_node2[:fields].fetch(:value)).to eql(0)
        expect(populated_blocks(integer_node2)).to be_empty
        expect(g_method2[:blocks][:body][:reachable]).to be_nil
        expect(children(g_method2, :body).size).to eq(1)

        expect(g_method2_scope[:kind]).to eq(:scope)
        expect(g_method2_scope[:line]).to eql(5)
        expect(g_method2_scope[:fields].compact).to be_empty
        expect(populated_blocks(g_method2_scope).keys).to contain_exactly(:variables, :body)
        expect(g_method2_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(g_method2_scope, :variables).size).to eq(3)

        expect(variable_definition_node2[:kind]).to eq(:variable_definition)
        expect(variable_definition_node2[:line]).to be_nil
        expect(variable_definition_node2[:fields].compact.size).to eq(2)
        expect(variable_definition_node2[:fields].fetch(:name)).to eq(:self)
        expect(variable_definition_node2[:fields].fetch(:type)).to eq(:Object)
        expect(populated_blocks(variable_definition_node2)).to be_empty

        expect(b_definition2[:kind]).to eq(:variable_definition)
        expect(b_definition2[:line]).to be_nil
        expect(b_definition2[:fields].compact.size).to eq(2)
        expect(b_definition2[:fields].fetch(:name)).to eq(:b)
        expect(b_definition2[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(b_definition2)).to be_empty

        expect(return_value2[:kind]).to eq(:variable_definition)
        expect(return_value2[:line]).to be_nil
        expect(return_value2[:fields].compact.size).to eq(1)
        expect(return_value2[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(return_value2)).to be_empty
        expect(g_method2_scope[:blocks][:body][:reachable]).to be_nil
        expect(children(g_method2_scope, :body).size).to eq(1)

        expect(local_variable_read_node2[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node2[:line]).to eql(5)
        expect(local_variable_read_node2[:fields].compact.size).to eq(2)
        expect(local_variable_read_node2[:fields].fetch(:variable)).to eql(b_definition2.fetch(:id))
        expect(local_variable_read_node2[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(local_variable_read_node2)).to be_empty

        expect(f_method[:kind]).to eq(:method_definition)
        expect(f_method[:line]).to eql(6)
        expect(f_method[:fields].compact.size).to eq(4)
        expect(f_method[:fields].fetch(:name)).to eq(:f)
        expect(f_method[:fields].fetch(:kind)).to eq(:def)
        expect(f_method[:fields].fetch(:forwarding)).to be(true)
        expect(f_method[:fields].fetch(:return_variable)).to eql(return_value3.fetch(:id))
        expect(populated_blocks(f_method).keys).to contain_exactly(:positional_parameters, :block_parameter, :body)
        expect(f_method[:blocks][:positional_parameters][:reachable]).to be_nil
        expect(children(f_method, :positional_parameters).size).to eq(2)

        expect(parameter_node3[:kind]).to eq(:parameter)
        expect(parameter_node3[:line]).to eql(6)
        expect(parameter_node3[:fields].compact.size).to eq(1)
        expect(parameter_node3[:fields].fetch(:variable)).to eql(a_definition.fetch(:id))
        expect(populated_blocks(parameter_node3)).to be_empty

        expect(parameter_node4[:kind]).to eq(:parameter)
        expect(parameter_node4[:line]).to be_nil
        expect(parameter_node4[:fields].compact.size).to eq(1)
        expect(parameter_node4[:fields].fetch(:variable)).to eql(return_value4.fetch(:id))
        expect(populated_blocks(parameter_node4)).to be_empty
        expect(f_method[:blocks][:block_parameter][:reachable]).to be_nil
        expect(children(f_method, :block_parameter).size).to eq(1)

        expect(f_block_parameter[:kind]).to eq(:parameter)
        expect(f_block_parameter[:line]).to be_nil
        expect(f_block_parameter[:fields].compact.size).to eq(1)
        expect(f_block_parameter[:fields].fetch(:variable)).to eql(f_block_definition.fetch(:id))
        expect(populated_blocks(f_block_parameter)).to be_empty
        expect(children(f_method, :body).size).to eq(1)

        expect(f_method_scope[:kind]).to eq(:scope)
        expect(f_method_scope[:line]).to eql(6)
        expect(f_method_scope[:fields].compact).to be_empty
        expect(populated_blocks(f_method_scope).keys).to contain_exactly(:variables, :body)
        expect(f_method_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(f_method_scope, :variables).size).to eq(5)

        expect(variable_definition_node3[:kind]).to eq(:variable_definition)
        expect(variable_definition_node3[:line]).to be_nil
        expect(variable_definition_node3[:fields].compact.size).to eq(2)
        expect(variable_definition_node3[:fields].fetch(:name)).to eq(:self)
        expect(variable_definition_node3[:fields].fetch(:type)).to eq(:Object)
        expect(populated_blocks(variable_definition_node3)).to be_empty

        expect(a_definition[:kind]).to eq(:variable_definition)
        expect(a_definition[:line]).to be_nil
        expect(a_definition[:fields].compact.size).to eq(2)
        expect(a_definition[:fields].fetch(:name)).to eq(:a)
        expect(a_definition[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(a_definition)).to be_empty

        expect(return_value3[:kind]).to eq(:variable_definition)
        expect(return_value3[:line]).to be_nil
        expect(return_value3[:fields].compact.size).to eq(1)
        expect(return_value3[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(return_value3)).to be_empty

        expect(f_block_definition[:kind]).to eq(:variable_definition)
        expect(f_block_definition[:line]).to be_nil
        expect(f_block_definition[:fields].compact.size).to eq(1)
        expect(f_block_definition[:fields].fetch(:type)).to eq(:nil)
        expect(populated_blocks(f_block_definition)).to be_empty

        expect(return_value4[:kind]).to eq(:variable_definition)
        expect(return_value4[:line]).to be_nil
        expect(return_value4[:fields].compact.size).to eq(1)
        expect(return_value4[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(return_value4)).to be_empty
        expect(children(f_method_scope, :body).size).to eq(1)

        expect(g_call[:kind]).to eq(:call)
        expect(g_call[:line]).to eql(6)
        expect(g_call[:fields].compact.size).to eq(6)
        expect(g_call[:fields].fetch(:name)).to eq(:g)
        expect(g_call[:fields].fetch(:safe_navigation)).to be(false)
        expect(g_call[:fields].fetch(:forwarding)).to be(true)
        expect(g_call[:fields].fetch(:attribute_write)).to be(false)
        expect(g_call[:fields].fetch(:callee)).to eql(g_method.fetch(:id))
        expect(g_call[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(g_call).keys).to contain_exactly(:arguments, :block)
        expect(g_call[:blocks][:arguments][:reachable]).to be_nil
        expect(children(g_call, :arguments).size).to eq(1)

        expect(argument_node[:kind]).to eq(:argument)
        expect(argument_node[:line]).to eql(6)
        expect(argument_node[:fields].compact.size).to eq(1)
        expect(argument_node[:fields].fetch(:parameter)).to eql(b_definition.fetch(:id))
        expect(populated_blocks(argument_node).keys).to contain_exactly(:value)
        expect(argument_node[:blocks][:value][:reachable]).to be_nil
        expect(children(argument_node, :value).size).to eq(1)

        expect(local_variable_read_node3[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node3[:line]).to eql(6)
        expect(local_variable_read_node3[:fields].compact.size).to eq(2)
        expect(local_variable_read_node3[:fields].fetch(:variable)).to eql(return_value4.fetch(:id))
        expect(local_variable_read_node3[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(local_variable_read_node3)).to be_empty
        expect(g_call[:blocks][:block][:reachable]).to be_nil
        expect(children(g_call, :block).size).to eq(1)

        expect(f_block_argument[:kind]).to eq(:block_argument)
        expect(f_block_argument[:line]).to eql(6)
        expect(f_block_argument[:fields].compact).to be_empty
        expect(populated_blocks(f_block_argument).keys).to contain_exactly(:expression)
        expect(f_block_argument[:blocks][:expression][:reachable]).to be_nil
        expect(children(f_block_argument, :expression).size).to eq(1)

        expect(f_block_read[:kind]).to eq(:local_variable_read)
        expect(f_block_read[:line]).to eql(6)
        expect(f_block_read[:fields].compact.size).to eq(2)
        expect(f_block_read[:fields].fetch(:type)).to eq(:nil)
        expect(f_block_read[:fields].fetch(:variable)).to eql(f_block_definition.fetch(:id))
        expect(populated_blocks(f_block_read)).to be_empty

        expect(f_method2[:kind]).to eq(:method_definition)
        expect(f_method2[:line]).to eql(6)
        expect(f_method2[:fields].compact.size).to eq(4)
        expect(f_method2[:fields].fetch(:name)).to eq(:f)
        expect(f_method2[:fields].fetch(:kind)).to eq(:def)
        expect(f_method2[:fields].fetch(:forwarding)).to be(true)
        expect(f_method2[:fields].fetch(:return_variable)).to eql(return_value5.fetch(:id))
        expect(populated_blocks(f_method2).keys).to contain_exactly(:positional_parameters, :block_parameter, :body)
        expect(f_method2[:blocks][:positional_parameters][:reachable]).to be_nil
        expect(children(f_method2, :positional_parameters).size).to eq(1)

        expect(parameter_node5[:kind]).to eq(:parameter)
        expect(parameter_node5[:line]).to eql(6)
        expect(parameter_node5[:fields].compact.size).to eq(1)
        expect(parameter_node5[:fields].fetch(:variable)).to eql(a_definition2.fetch(:id))
        expect(populated_blocks(parameter_node5)).to be_empty
        expect(f_method2[:blocks][:block_parameter][:reachable]).to be_nil
        expect(children(f_method2, :block_parameter).size).to eq(1)

        expect(f_method2_block_parameter[:kind]).to eq(:parameter)
        expect(f_method2_block_parameter[:line]).to be_nil
        expect(f_method2_block_parameter[:fields].compact.size).to eq(1)
        expect(f_method2_block_parameter[:fields].fetch(:variable)).to eql(f_method2_block_definition.fetch(:id))
        expect(populated_blocks(f_method2_block_parameter)).to be_empty
        expect(children(f_method2, :body).size).to eq(1)

        expect(f_method2_scope[:kind]).to eq(:scope)
        expect(f_method2_scope[:line]).to eql(6)
        expect(f_method2_scope[:fields].compact).to be_empty
        expect(populated_blocks(f_method2_scope).keys).to contain_exactly(:variables, :body)
        expect(f_method2_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(f_method2_scope, :variables).size).to eq(4)

        expect(variable_definition_node4[:kind]).to eq(:variable_definition)
        expect(variable_definition_node4[:line]).to be_nil
        expect(variable_definition_node4[:fields].compact.size).to eq(2)
        expect(variable_definition_node4[:fields].fetch(:name)).to eq(:self)
        expect(variable_definition_node4[:fields].fetch(:type)).to eq(:Object)
        expect(populated_blocks(variable_definition_node4)).to be_empty

        expect(a_definition2[:kind]).to eq(:variable_definition)
        expect(a_definition2[:line]).to be_nil
        expect(a_definition2[:fields].compact.size).to eq(2)
        expect(a_definition2[:fields].fetch(:name)).to eq(:a)
        expect(a_definition2[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(a_definition2)).to be_empty

        expect(return_value5[:kind]).to eq(:variable_definition)
        expect(return_value5[:line]).to be_nil
        expect(return_value5[:fields].compact.size).to eq(1)
        expect(return_value5[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(return_value5)).to be_empty

        expect(f_method2_block_definition[:kind]).to eq(:variable_definition)
        expect(f_method2_block_definition[:line]).to be_nil
        expect(f_method2_block_definition[:fields].compact.size).to eq(1)
        expect(f_method2_block_definition[:fields].fetch(:type)).to eq(:nil)
        expect(populated_blocks(f_method2_block_definition)).to be_empty
        expect(f_method2_scope[:blocks][:body][:reachable]).to be_nil
        expect(children(f_method2_scope, :body).size).to eq(1)

        expect(call_node[:kind]).to eq(:call)
        expect(call_node[:line]).to eql(6)
        expect(call_node[:fields].compact.size).to eq(6)
        expect(call_node[:fields].fetch(:name)).to eq(:g)
        expect(call_node[:fields].fetch(:safe_navigation)).to be(false)
        expect(call_node[:fields].fetch(:forwarding)).to be(true)
        expect(call_node[:fields].fetch(:attribute_write)).to be(false)
        expect(call_node[:fields].fetch(:callee)).to eql(g_method2.fetch(:id))
        expect(call_node[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(call_node).keys).to contain_exactly(:block)
        expect(call_node[:blocks][:block][:reachable]).to be_nil
        expect(children(call_node, :block).size).to eq(1)

        expect(f_method2_block_argument[:kind]).to eq(:block_argument)
        expect(f_method2_block_argument[:line]).to eql(6)
        expect(f_method2_block_argument[:fields].compact).to be_empty
        expect(populated_blocks(f_method2_block_argument).keys).to contain_exactly(:expression)
        expect(f_method2_block_argument[:blocks][:expression][:reachable]).to be_nil
        expect(children(f_method2_block_argument, :expression).size).to eq(1)

        expect(f_method2_block_read[:kind]).to eq(:local_variable_read)
        expect(f_method2_block_read[:line]).to eql(6)
        expect(f_method2_block_read[:fields].compact.size).to eq(2)
        expect(f_method2_block_read[:fields].fetch(:type)).to eq(:nil)
        expect(f_method2_block_read[:fields].fetch(:variable)).to eql(f_method2_block_definition.fetch(:id))
        expect(populated_blocks(f_method2_block_read)).to be_empty

        expect(write_u[:kind]).to eq(:write)
        expect(write_u[:line]).to eql(7)
        expect(write_u[:fields].compact).to be_empty
        expect(populated_blocks(write_u).keys).to contain_exactly(:target, :value)
        expect(write_u[:blocks][:target][:reachable]).to be_nil
        expect(children(write_u, :target).size).to eq(1)

        expect(local_variable_target_node[:kind]).to eq(:local_variable_target)
        expect(local_variable_target_node[:line]).to eql(7)
        expect(local_variable_target_node[:fields].compact.size).to eq(1)
        expect(local_variable_target_node[:fields].fetch(:variable)).to eql(u_definition.fetch(:id))
        expect(populated_blocks(local_variable_target_node)).to be_empty
        expect(children(write_u, :value).size).to eq(1)

        expect(f_call[:kind]).to eq(:call)
        expect(f_call[:line]).to eql(7)
        expect(f_call[:fields].compact.size).to eq(6)
        expect(f_call[:fields].fetch(:name)).to eq(:f)
        expect(f_call[:fields].fetch(:safe_navigation)).to be(false)
        expect(f_call[:fields].fetch(:forwarding)).to be(false)
        expect(f_call[:fields].fetch(:attribute_write)).to be(false)
        expect(f_call[:fields].fetch(:callee)).to eql(f_method.fetch(:id))
        expect(f_call[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(f_call).keys).to contain_exactly(:arguments)
        expect(f_call[:blocks][:arguments][:reachable]).to be_nil
        expect(children(f_call, :arguments).size).to eq(2)

        expect(argument_node2[:kind]).to eq(:argument)
        expect(argument_node2[:line]).to eql(7)
        expect(argument_node2[:fields].compact.size).to eq(1)
        expect(argument_node2[:fields].fetch(:parameter)).to eql(a_definition.fetch(:id))
        expect(populated_blocks(argument_node2).keys).to contain_exactly(:value)
        expect(argument_node2[:blocks][:value][:reachable]).to be_nil
        expect(children(argument_node2, :value).size).to eq(1)

        expect(integer_node3[:kind]).to eq(:integer)
        expect(integer_node3[:line]).to eql(7)
        expect(integer_node3[:fields].compact.size).to eq(1)
        expect(integer_node3[:fields].fetch(:value)).to eql(1)
        expect(populated_blocks(integer_node3)).to be_empty

        expect(argument_node3[:kind]).to eq(:argument)
        expect(argument_node3[:line]).to eql(7)
        expect(argument_node3[:fields].compact.size).to eq(1)
        expect(argument_node3[:fields].fetch(:parameter)).to eql(return_value4.fetch(:id))
        expect(populated_blocks(argument_node3).keys).to contain_exactly(:value)
        expect(argument_node3[:blocks][:value][:reachable]).to be_nil
        expect(children(argument_node3, :value).size).to eq(1)

        expect(integer_node4[:kind]).to eq(:integer)
        expect(integer_node4[:line]).to eql(7)
        expect(integer_node4[:fields].compact.size).to eq(1)
        expect(integer_node4[:fields].fetch(:value)).to eql(2)
        expect(populated_blocks(integer_node4)).to be_empty

        expect(write_v[:kind]).to eq(:write)
        expect(write_v[:line]).to eql(8)
        expect(write_v[:fields].compact).to be_empty
        expect(populated_blocks(write_v).keys).to contain_exactly(:target, :value)
        expect(write_v[:blocks][:target][:reachable]).to be_nil
        expect(children(write_v, :target).size).to eq(1)

        expect(local_variable_target_node2[:kind]).to eq(:local_variable_target)
        expect(local_variable_target_node2[:line]).to eql(8)
        expect(local_variable_target_node2[:fields].compact.size).to eq(1)
        expect(local_variable_target_node2[:fields].fetch(:variable)).to eql(v_definition.fetch(:id))
        expect(populated_blocks(local_variable_target_node2)).to be_empty
        expect(children(write_v, :value).size).to eq(1)

        expect(call_node2[:kind]).to eq(:call)
        expect(call_node2[:line]).to eql(8)
        expect(call_node2[:fields].compact.size).to eq(6)
        expect(call_node2[:fields].fetch(:name)).to eq(:f)
        expect(call_node2[:fields].fetch(:safe_navigation)).to be(false)
        expect(call_node2[:fields].fetch(:forwarding)).to be(false)
        expect(call_node2[:fields].fetch(:attribute_write)).to be(false)
        expect(call_node2[:fields].fetch(:callee)).to eql(f_method2.fetch(:id))
        expect(call_node2[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(call_node2).keys).to contain_exactly(:arguments)
        expect(call_node2[:blocks][:arguments][:reachable]).to be_nil
        expect(children(call_node2, :arguments).size).to eq(1)

        expect(argument_node4[:kind]).to eq(:argument)
        expect(argument_node4[:line]).to eql(8)
        expect(argument_node4[:fields].compact.size).to eq(1)
        expect(argument_node4[:fields].fetch(:parameter)).to eql(a_definition2.fetch(:id))
        expect(populated_blocks(argument_node4).keys).to contain_exactly(:value)
        expect(argument_node4[:blocks][:value][:reachable]).to be_nil
        expect(children(argument_node4, :value).size).to eq(1)

        expect(integer_node5[:kind]).to eq(:integer)
        expect(integer_node5[:line]).to eql(8)
        expect(integer_node5[:fields].compact.size).to eq(1)
        expect(integer_node5[:fields].fetch(:value)).to eql(1)
        expect(populated_blocks(integer_node5)).to be_empty

        expect(write_w[:kind]).to eq(:write)
        expect(write_w[:line]).to eql(9)
        expect(write_w[:fields].compact).to be_empty
        expect(populated_blocks(write_w).keys).to contain_exactly(:target, :value)
        expect(write_w[:blocks][:target][:reachable]).to be_nil
        expect(children(write_w, :target).size).to eq(1)

        expect(local_variable_target_node3[:kind]).to eq(:local_variable_target)
        expect(local_variable_target_node3[:line]).to eql(9)
        expect(local_variable_target_node3[:fields].compact.size).to eq(1)
        expect(local_variable_target_node3[:fields].fetch(:variable)).to eql(w_definition.fetch(:id))
        expect(populated_blocks(local_variable_target_node3)).to be_empty
        expect(write_w[:blocks][:value][:reachable]).to be_nil
        expect(children(write_w, :value).size).to eq(1)

        expect(call_node3[:kind]).to eq(:call)
        expect(call_node3[:line]).to eql(9)
        expect(call_node3[:fields].compact.size).to eq(7)
        expect(call_node3[:fields].fetch(:failure_class)).to eq(:ArgumentError)
        expect(call_node3[:fields].fetch(:name)).to eq(:f)
        expect(call_node3[:fields].fetch(:safe_navigation)).to be(false)
        expect(call_node3[:fields].fetch(:forwarding)).to be(false)
        expect(call_node3[:fields].fetch(:attribute_write)).to be(false)
        expect(call_node3[:fields].fetch(:callee)).to eql(f_method.fetch(:id))
        expect(call_node3[:fields].fetch(:type)).to eq(:never)
        expect(populated_blocks(call_node3)).to be_empty
      end
    end

    context "with a call that passes too many arguments to a method whose first tuple is left out at the end" do
      let(:source) { <<~RUBY }
        #{prelude}def m(a) = a
        x = nil
        while true
          y = m(x)
          x = 1
        end
        z = m(1, 2)
      RUBY

      let(:m_method) { statements.fetch(2) }
      let(:m_method_scope) { children(m_method, :body).fetch(0) }
      let(:return_value) { children(m_method_scope, :variables).fetch(2) }
      let(:a_definition) { children(m_method_scope, :variables).fetch(1) }
      let(:x_definition) { variable_definitions.fetch(1) }
      let(:y_definition) { variable_definitions.fetch(2) }
      let(:z_definition) { variable_definitions.fetch(3) }
      let(:write_x) { statements.fetch(3) }
      let(:while_node) { statements.fetch(4) }
      let(:write_y) { children(while_node, :statements).fetch(0) }
      let(:m_call) { children(write_y, :value).fetch(0) }
      let(:write_x2) { children(while_node, :statements).fetch(1) }
      let(:write_z) { statements.fetch(5) }
      let(:parameter_node) { children(m_method, :positional_parameters).fetch(0) }
      let(:variable_definition_node) { children(m_method_scope, :variables).fetch(0) }
      let(:local_variable_read_node) { children(m_method_scope, :body).fetch(0) }
      let(:local_variable_target_node) { children(write_x, :target).fetch(0) }
      let(:nil_node) { children(write_x, :value).fetch(0) }
      let(:true_kind_node) { children(while_node, :predicate).fetch(0) }
      let(:local_variable_target_node2) { children(write_y, :target).fetch(0) }
      let(:argument_node) { children(m_call, :arguments).fetch(0) }
      let(:local_variable_read_node2) { children(argument_node, :value).fetch(0) }
      let(:local_variable_target_node3) { children(write_x2, :target).fetch(0) }
      let(:integer_node) { children(write_x2, :value).fetch(0) }
      let(:local_variable_target_node4) { children(write_z, :target).fetch(0) }
      let(:call_node) { children(write_z, :value).fetch(0) }
      let(:argument_node2) { children(call_node, :arguments).fetch(0) }
      let(:integer_node2) { children(argument_node2, :value).fetch(0) }
      let(:argument_node3) { children(call_node, :arguments).fetch(1) }
      let(:integer_node3) { children(argument_node3, :value).fetch(0) }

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
        expect(x_definition[:fields].fetch(:type)).to eq(:Int32?)
        expect(populated_blocks(x_definition)).to be_empty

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
        expect(z_definition[:fields].fetch(:type)).to eq(:nil)
        expect(populated_blocks(z_definition)).to be_empty
        expect(statements.drop(2).size).to eq(4)

        expect(m_method[:kind]).to eq(:method_definition)
        expect(m_method[:line]).to eql(5)
        expect(m_method[:fields].compact.size).to eq(4)
        expect(m_method[:fields].fetch(:name)).to eq(:m)
        expect(m_method[:fields].fetch(:kind)).to eq(:def)
        expect(m_method[:fields].fetch(:forwarding)).to be(false)
        expect(m_method[:fields].fetch(:return_variable)).to eql(return_value.fetch(:id))
        expect(populated_blocks(m_method).keys).to contain_exactly(:positional_parameters, :body)
        expect(m_method[:blocks][:positional_parameters][:reachable]).to be_nil
        expect(children(m_method, :positional_parameters).size).to eq(1)

        expect(parameter_node[:kind]).to eq(:parameter)
        expect(parameter_node[:line]).to eql(5)
        expect(parameter_node[:fields].compact.size).to eq(1)
        expect(parameter_node[:fields].fetch(:variable)).to eql(a_definition.fetch(:id))
        expect(populated_blocks(parameter_node)).to be_empty
        expect(m_method[:blocks][:body][:reachable]).to be_nil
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

        expect(a_definition[:kind]).to eq(:variable_definition)
        expect(a_definition[:line]).to be_nil
        expect(a_definition[:fields].compact.size).to eq(2)
        expect(a_definition[:fields].fetch(:name)).to eq(:a)
        expect(a_definition[:fields].fetch(:type)).to eq(:Int32?)
        expect(populated_blocks(a_definition)).to be_empty

        expect(return_value[:kind]).to eq(:variable_definition)
        expect(return_value[:line]).to be_nil
        expect(return_value[:fields].compact.size).to eq(1)
        expect(return_value[:fields].fetch(:type)).to eq(:Int32?)
        expect(populated_blocks(return_value)).to be_empty
        expect(m_method_scope[:blocks][:body][:reachable]).to be_nil
        expect(children(m_method_scope, :body).size).to eq(1)

        expect(local_variable_read_node[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node[:line]).to eql(5)
        expect(local_variable_read_node[:fields].compact.size).to eq(2)
        expect(local_variable_read_node[:fields].fetch(:variable)).to eql(a_definition.fetch(:id))
        expect(local_variable_read_node[:fields].fetch(:type)).to eq(:Int32?)
        expect(populated_blocks(local_variable_read_node)).to be_empty

        expect(write_x[:kind]).to eq(:write)
        expect(write_x[:line]).to eql(6)
        expect(write_x[:fields].compact).to be_empty
        expect(populated_blocks(write_x).keys).to contain_exactly(:target, :value)
        expect(write_x[:blocks][:target][:reachable]).to be_nil
        expect(children(write_x, :target).size).to eq(1)

        expect(local_variable_target_node[:kind]).to eq(:local_variable_target)
        expect(local_variable_target_node[:line]).to eql(6)
        expect(local_variable_target_node[:fields].compact.size).to eq(1)
        expect(local_variable_target_node[:fields].fetch(:variable)).to eql(x_definition.fetch(:id))
        expect(populated_blocks(local_variable_target_node)).to be_empty
        expect(write_x[:blocks][:value][:reachable]).to be_nil
        expect(children(write_x, :value).size).to eq(1)

        expect(nil_node[:kind]).to eq(:nil)
        expect(nil_node[:line]).to eql(6)
        expect(nil_node[:fields].compact).to be_empty
        expect(populated_blocks(nil_node)).to be_empty

        expect(while_node[:kind]).to eq(:while)
        expect(while_node[:line]).to eql(7)
        expect(while_node[:fields].compact.size).to eq(2)
        expect(while_node[:fields].fetch(:begin_modifier)).to be(false)
        expect(while_node[:fields].fetch(:type)).to eq(:nil)
        expect(populated_blocks(while_node).keys).to contain_exactly(:predicate, :statements)
        expect(while_node[:blocks][:predicate][:reachable]).to be_nil
        expect(children(while_node, :predicate).size).to eq(1)

        expect(true_kind_node[:kind]).to eq(true_kind)
        expect(true_kind_node[:line]).to eql(7)
        expect(true_kind_node[:fields].compact).to be_empty
        expect(populated_blocks(true_kind_node)).to be_empty
        expect(while_node[:blocks][:statements][:reachable]).to be(true)
        expect(children(while_node, :statements).size).to eq(2)

        expect(write_y[:kind]).to eq(:write)
        expect(write_y[:line]).to eql(8)
        expect(write_y[:fields].compact).to be_empty
        expect(populated_blocks(write_y).keys).to contain_exactly(:target, :value)
        expect(write_y[:blocks][:target][:reachable]).to be_nil
        expect(children(write_y, :target).size).to eq(1)

        expect(local_variable_target_node2[:kind]).to eq(:local_variable_target)
        expect(local_variable_target_node2[:line]).to eql(8)
        expect(local_variable_target_node2[:fields].compact.size).to eq(1)
        expect(local_variable_target_node2[:fields].fetch(:variable)).to eql(y_definition.fetch(:id))
        expect(populated_blocks(local_variable_target_node2)).to be_empty
        expect(children(write_y, :value).size).to eq(1)

        expect(m_call[:kind]).to eq(:call)
        expect(m_call[:line]).to eql(8)
        expect(m_call[:fields].compact.size).to eq(6)
        expect(m_call[:fields].fetch(:name)).to eq(:m)
        expect(m_call[:fields].fetch(:safe_navigation)).to be(false)
        expect(m_call[:fields].fetch(:forwarding)).to be(false)
        expect(m_call[:fields].fetch(:attribute_write)).to be(false)
        expect(m_call[:fields].fetch(:callee)).to eql(m_method.fetch(:id))
        expect(m_call[:fields].fetch(:type)).to eq(:Int32?)
        expect(populated_blocks(m_call).keys).to contain_exactly(:arguments)
        expect(m_call[:blocks][:arguments][:reachable]).to be_nil
        expect(children(m_call, :arguments).size).to eq(1)

        expect(argument_node[:kind]).to eq(:argument)
        expect(argument_node[:line]).to eql(8)
        expect(argument_node[:fields].compact.size).to eq(1)
        expect(argument_node[:fields].fetch(:parameter)).to eql(a_definition.fetch(:id))
        expect(populated_blocks(argument_node).keys).to contain_exactly(:value)
        expect(argument_node[:blocks][:value][:reachable]).to be_nil
        expect(children(argument_node, :value).size).to eq(1)

        expect(local_variable_read_node2[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node2[:line]).to eql(8)
        expect(local_variable_read_node2[:fields].compact.size).to eq(2)
        expect(local_variable_read_node2[:fields].fetch(:variable)).to eql(x_definition.fetch(:id))
        expect(local_variable_read_node2[:fields].fetch(:type)).to eq(:Int32?)
        expect(populated_blocks(local_variable_read_node2)).to be_empty

        expect(write_x2[:kind]).to eq(:write)
        expect(write_x2[:line]).to eql(9)
        expect(write_x2[:fields].compact).to be_empty
        expect(populated_blocks(write_x2).keys).to contain_exactly(:target, :value)
        expect(write_x2[:blocks][:target][:reachable]).to be_nil
        expect(children(write_x2, :target).size).to eq(1)

        expect(local_variable_target_node3[:kind]).to eq(:local_variable_target)
        expect(local_variable_target_node3[:line]).to eql(9)
        expect(local_variable_target_node3[:fields].compact.size).to eq(1)
        expect(local_variable_target_node3[:fields].fetch(:variable)).to eql(x_definition.fetch(:id))
        expect(populated_blocks(local_variable_target_node3)).to be_empty
        expect(write_x2[:blocks][:value][:reachable]).to be_nil
        expect(children(write_x2, :value).size).to eq(1)

        expect(integer_node[:kind]).to eq(:integer)
        expect(integer_node[:line]).to eql(9)
        expect(integer_node[:fields].compact.size).to eq(1)
        expect(integer_node[:fields].fetch(:value)).to eql(1)
        expect(populated_blocks(integer_node)).to be_empty

        expect(write_z[:kind]).to eq(:write)
        expect(write_z[:line]).to eql(11)
        expect(write_z[:fields].compact).to be_empty
        expect(populated_blocks(write_z).keys).to contain_exactly(:target, :value)
        expect(write_z[:blocks][:target][:reachable]).to be_nil
        expect(children(write_z, :target).size).to eq(1)

        expect(local_variable_target_node4[:kind]).to eq(:local_variable_target)
        expect(local_variable_target_node4[:line]).to eql(11)
        expect(local_variable_target_node4[:fields].compact.size).to eq(1)
        expect(local_variable_target_node4[:fields].fetch(:variable)).to eql(z_definition.fetch(:id))
        expect(populated_blocks(local_variable_target_node4)).to be_empty
        expect(children(write_z, :value).size).to eq(1)

        expect(call_node[:kind]).to eq(:call)
        expect(call_node[:line]).to eql(11)
        expect(call_node[:fields].compact.size).to eq(7)
        expect(call_node[:fields].fetch(:failure_class)).to eq(:ArgumentError)
        expect(call_node[:fields].fetch(:name)).to eq(:m)
        expect(call_node[:fields].fetch(:safe_navigation)).to be(false)
        expect(call_node[:fields].fetch(:forwarding)).to be(false)
        expect(call_node[:fields].fetch(:attribute_write)).to be(false)
        expect(call_node[:fields].fetch(:callee)).to eql(m_method.fetch(:id))
        expect(call_node[:fields].fetch(:type)).to eq(:never)
        expect(populated_blocks(call_node).keys).to contain_exactly(:arguments)
        expect(call_node[:blocks][:arguments][:reachable]).to be_nil
        expect(children(call_node, :arguments).size).to eq(2)

        expect(argument_node2[:kind]).to eq(:argument)
        expect(argument_node2[:line]).to eql(11)
        expect(argument_node2[:fields].compact).to be_empty
        expect(populated_blocks(argument_node2).keys).to contain_exactly(:value)
        expect(argument_node2[:blocks][:value][:reachable]).to be_nil
        expect(children(argument_node2, :value).size).to eq(1)

        expect(integer_node2[:kind]).to eq(:integer)
        expect(integer_node2[:line]).to eql(11)
        expect(integer_node2[:fields].compact.size).to eq(1)
        expect(integer_node2[:fields].fetch(:value)).to eql(1)
        expect(populated_blocks(integer_node2)).to be_empty

        expect(argument_node3[:kind]).to eq(:argument)
        expect(argument_node3[:line]).to eql(11)
        expect(argument_node3[:fields].compact).to be_empty
        expect(populated_blocks(argument_node3).keys).to contain_exactly(:value)
        expect(argument_node3[:blocks][:value][:reachable]).to be_nil
        expect(children(argument_node3, :value).size).to eq(1)

        expect(integer_node3[:kind]).to eq(:integer)
        expect(integer_node3[:line]).to eql(11)
        expect(integer_node3[:fields].compact.size).to eq(1)
        expect(integer_node3[:fields].fetch(:value)).to eql(2)
        expect(populated_blocks(integer_node3)).to be_empty
      end
    end
  end
end
