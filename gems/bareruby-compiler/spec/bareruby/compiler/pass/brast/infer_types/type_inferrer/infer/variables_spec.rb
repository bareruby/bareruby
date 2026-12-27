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

    context "with instance variables of classes, of a singleton class body and of the top level" do
      let(:source) { <<~RUBY }
        #{prelude}class Foo
          @count = 0
          def self.set(v) = (@a = v)
          def self.get = @a
          def self.count = @count
          def self.b = @b
          class << self
            @x = 1.5
          end
        end
        class Bar < Foo
        end
        @top = 1
        Foo.set(1)
        Bar.set(2.5)
        x = Foo.get
        y = Bar.get
        n = Foo.count
        m = Bar.count
        z = Foo.b
      RUBY

      let(:foo_class) { statements.fetch(2) }
      let(:foo_class_scope) { children(foo_class, :body).fetch(0) }
      let(:set_method) { children(foo_class_scope, :body).fetch(1) }
      let(:set_method_scope) { children(set_method, :body).fetch(0) }
      let(:return_value) { children(set_method_scope, :variables).fetch(2) }
      let(:self_definition2) { children(foo_class_scope, :variables).fetch(0) }
      let(:v_definition) { children(set_method_scope, :variables).fetch(1) }
      let(:set_method2) { children(foo_class_scope, :body).fetch(2) }
      let(:set_method2_scope) { children(set_method2, :body).fetch(0) }
      let(:return_value2) { children(set_method2_scope, :variables).fetch(2) }
      let(:v_definition2) { children(set_method2_scope, :variables).fetch(1) }
      let(:get_method) { children(foo_class_scope, :body).fetch(3) }
      let(:get_method_scope) { children(get_method, :body).fetch(0) }
      let(:return_value3) { children(get_method_scope, :variables).fetch(1) }
      let(:get_method2) { children(foo_class_scope, :body).fetch(4) }
      let(:get_method2_scope) { children(get_method2, :body).fetch(0) }
      let(:return_value4) { children(get_method2_scope, :variables).fetch(1) }
      let(:count_method) { children(foo_class_scope, :body).fetch(5) }
      let(:count_method_scope) { children(count_method, :body).fetch(0) }
      let(:return_value5) { children(count_method_scope, :variables).fetch(1) }
      let(:count_method2) { children(foo_class_scope, :body).fetch(6) }
      let(:count_method2_scope) { children(count_method2, :body).fetch(0) }
      let(:return_value6) { children(count_method2_scope, :variables).fetch(1) }
      let(:b_method) { children(foo_class_scope, :body).fetch(7) }
      let(:b_method_scope) { children(b_method, :body).fetch(0) }
      let(:return_value7) { children(b_method_scope, :variables).fetch(1) }
      let(:x_definition) { variable_definitions.fetch(1) }
      let(:y_definition) { variable_definitions.fetch(2) }
      let(:n_definition) { variable_definitions.fetch(3) }
      let(:m_definition) { variable_definitions.fetch(4) }
      let(:z_definition) { variable_definitions.fetch(5) }
      let(:assignment) { children(foo_class_scope, :body).fetch(0) }
      let(:singleton_class_node) { children(foo_class_scope, :body).fetch(8) }
      let(:bar_class) { statements.fetch(3) }
      let(:assignment2) { statements.fetch(4) }
      let(:set_call) { statements.fetch(5) }
      let(:set_call2) { statements.fetch(6) }
      let(:write_x) { statements.fetch(7) }
      let(:write_y) { statements.fetch(8) }
      let(:write_n) { statements.fetch(9) }
      let(:write_m) { statements.fetch(10) }
      let(:write_z) { statements.fetch(11) }
      let(:constant_read_node) { children(foo_class, :constant_path).fetch(0) }
      let(:instance_variable_target_node) { children(assignment, :target).fetch(0) }
      let(:integer_node) { children(assignment, :value).fetch(0) }
      let(:local_variable_read_node) { children(set_method, :receiver).fetch(0) }
      let(:parameter_node) { children(set_method, :positional_parameters).fetch(0) }
      let(:variable_definition_node) { children(set_method_scope, :variables).fetch(0) }
      let(:write_node) { children(set_method_scope, :body).fetch(0) }
      let(:instance_variable_target_node2) { children(write_node, :target).fetch(0) }
      let(:local_variable_read_node2) { children(write_node, :value).fetch(0) }
      let(:local_variable_read_node3) { children(set_method2, :receiver).fetch(0) }
      let(:parameter_node2) { children(set_method2, :positional_parameters).fetch(0) }
      let(:variable_definition_node2) { children(set_method2_scope, :variables).fetch(0) }
      let(:write_node2) { children(set_method2_scope, :body).fetch(0) }
      let(:instance_variable_target_node3) { children(write_node2, :target).fetch(0) }
      let(:local_variable_read_node4) { children(write_node2, :value).fetch(0) }
      let(:local_variable_read_node5) { children(get_method, :receiver).fetch(0) }
      let(:variable_definition_node3) { children(get_method_scope, :variables).fetch(0) }
      let(:instance_variable_read_node) { children(get_method_scope, :body).fetch(0) }
      let(:local_variable_read_node6) { children(get_method2, :receiver).fetch(0) }
      let(:variable_definition_node4) { children(get_method2_scope, :variables).fetch(0) }
      let(:instance_variable_read_node2) { children(get_method2_scope, :body).fetch(0) }
      let(:local_variable_read_node7) { children(count_method, :receiver).fetch(0) }
      let(:variable_definition_node5) { children(count_method_scope, :variables).fetch(0) }
      let(:instance_variable_read_node3) { children(count_method_scope, :body).fetch(0) }
      let(:local_variable_read_node8) { children(count_method2, :receiver).fetch(0) }
      let(:variable_definition_node6) { children(count_method2_scope, :variables).fetch(0) }
      let(:instance_variable_read_node4) { children(count_method2_scope, :body).fetch(0) }
      let(:local_variable_read_node9) { children(b_method, :receiver).fetch(0) }
      let(:variable_definition_node7) { children(b_method_scope, :variables).fetch(0) }
      let(:instance_variable_read_node5) { children(b_method_scope, :body).fetch(0) }
      let(:local_variable_read_node10) { children(singleton_class_node, :expression).fetch(0) }
      let(:scope_node) { children(singleton_class_node, :body).fetch(0) }
      let(:variable_definition_node8) { children(scope_node, :variables).fetch(0) }
      let(:write_node3) { children(scope_node, :body).fetch(0) }
      let(:instance_variable_target_node4) { children(write_node3, :target).fetch(0) }
      let(:float_node) { children(write_node3, :value).fetch(0) }
      let(:constant_read_node2) { children(bar_class, :constant_path).fetch(0) }
      let(:scope_node2) { children(bar_class, :body).fetch(0) }
      let(:variable_definition_node9) { children(scope_node2, :variables).fetch(0) }
      let(:instance_variable_target_node5) { children(assignment2, :target).fetch(0) }
      let(:integer_node2) { children(assignment2, :value).fetch(0) }
      let(:constant_read_node3) { children(set_call, :receiver).fetch(0) }
      let(:argument_node) { children(set_call, :arguments).fetch(0) }
      let(:integer_node3) { children(argument_node, :value).fetch(0) }
      let(:constant_read_node4) { children(set_call2, :receiver).fetch(0) }
      let(:argument_node2) { children(set_call2, :arguments).fetch(0) }
      let(:float_node2) { children(argument_node2, :value).fetch(0) }
      let(:local_variable_target_node) { children(write_x, :target).fetch(0) }
      let(:call_node) { children(write_x, :value).fetch(0) }
      let(:constant_read_node5) { children(call_node, :receiver).fetch(0) }
      let(:local_variable_target_node2) { children(write_y, :target).fetch(0) }
      let(:call_node2) { children(write_y, :value).fetch(0) }
      let(:constant_read_node6) { children(call_node2, :receiver).fetch(0) }
      let(:local_variable_target_node3) { children(write_n, :target).fetch(0) }
      let(:call_node3) { children(write_n, :value).fetch(0) }
      let(:constant_read_node7) { children(call_node3, :receiver).fetch(0) }
      let(:local_variable_target_node4) { children(write_m, :target).fetch(0) }
      let(:call_node4) { children(write_m, :value).fetch(0) }
      let(:constant_read_node8) { children(call_node4, :receiver).fetch(0) }
      let(:local_variable_target_node5) { children(write_z, :target).fetch(0) }
      let(:call_node5) { children(write_z, :value).fetch(0) }
      let(:constant_read_node9) { children(call_node5, :receiver).fetch(0) }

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
        expect(x_definition[:fields].fetch(:type)).to eq(:Int32?)
        expect(populated_blocks(x_definition)).to be_empty

        expect(y_definition[:kind]).to eq(:variable_definition)
        expect(y_definition[:line]).to be_nil
        expect(y_definition[:fields].compact.size).to eq(2)
        expect(y_definition[:fields].fetch(:name)).to eq(:y)
        expect(y_definition[:fields].fetch(:type)).to eq(:Float?)
        expect(populated_blocks(y_definition)).to be_empty

        expect(n_definition[:kind]).to eq(:variable_definition)
        expect(n_definition[:line]).to be_nil
        expect(n_definition[:fields].compact.size).to eq(2)
        expect(n_definition[:fields].fetch(:name)).to eq(:n)
        expect(n_definition[:fields].fetch(:type)).to eq(:Int32?)
        expect(populated_blocks(n_definition)).to be_empty

        expect(m_definition[:kind]).to eq(:variable_definition)
        expect(m_definition[:line]).to be_nil
        expect(m_definition[:fields].compact.size).to eq(2)
        expect(m_definition[:fields].fetch(:name)).to eq(:m)
        expect(m_definition[:fields].fetch(:type)).to eq(:nil)
        expect(populated_blocks(m_definition)).to be_empty

        expect(z_definition[:kind]).to eq(:variable_definition)
        expect(z_definition[:line]).to be_nil
        expect(z_definition[:fields].compact.size).to eq(2)
        expect(z_definition[:fields].fetch(:name)).to eq(:z)
        expect(z_definition[:fields].fetch(:type)).to eq(:nil)
        expect(populated_blocks(z_definition)).to be_empty
        expect(statements.drop(2).size).to eq(10)

        expect(foo_class[:kind]).to eq(:class)
        expect(foo_class[:line]).to eql(5)
        expect(foo_class[:fields].compact.size).to eq(2)
        expect(foo_class[:fields].fetch(:type)).to eq(:Float)
        expect(foo_class[:fields].fetch(:ancestors)).to eq(%i[Foo Object BasicObject])
        expect(populated_blocks(foo_class).keys).to contain_exactly(:constant_path, :body)
        expect(foo_class[:blocks][:constant_path][:reachable]).to be_nil
        expect(children(foo_class, :constant_path).size).to eq(1)

        expect(constant_read_node[:kind]).to eq(:constant_read)
        expect(constant_read_node[:line]).to eql(5)
        expect(constant_read_node[:fields].compact.size).to eq(2)
        expect(constant_read_node[:fields].fetch(:name)).to eq(:Foo)
        expect(constant_read_node[:fields].fetch(:qualified)).to be(false)
        expect(populated_blocks(constant_read_node)).to be_empty
        expect(children(foo_class, :body).size).to eq(1)

        expect(foo_class_scope[:kind]).to eq(:scope)
        expect(foo_class_scope[:line]).to eql(5)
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
        expect(children(foo_class_scope, :body).size).to eq(9)

        expect(assignment[:kind]).to eq(:write)
        expect(assignment[:line]).to eql(6)
        expect(assignment[:fields].compact).to be_empty
        expect(populated_blocks(assignment).keys).to contain_exactly(:target, :value)
        expect(assignment[:blocks][:target][:reachable]).to be_nil
        expect(children(assignment, :target).size).to eq(1)

        expect(instance_variable_target_node[:kind]).to eq(:instance_variable_target)
        expect(instance_variable_target_node[:line]).to eql(6)
        expect(instance_variable_target_node[:fields].compact.size).to eq(2)
        expect(instance_variable_target_node[:fields].fetch(:name)).to eq(:@count)
        expect(instance_variable_target_node[:fields].fetch(:type)).to eq(:Int32?)
        expect(populated_blocks(instance_variable_target_node)).to be_empty
        expect(assignment[:blocks][:value][:reachable]).to be_nil
        expect(children(assignment, :value).size).to eq(1)

        expect(integer_node[:kind]).to eq(:integer)
        expect(integer_node[:line]).to eql(6)
        expect(integer_node[:fields].compact.size).to eq(1)
        expect(integer_node[:fields].fetch(:value)).to eql(0)
        expect(populated_blocks(integer_node)).to be_empty

        expect(set_method[:kind]).to eq(:method_definition)
        expect(set_method[:line]).to eql(7)
        expect(set_method[:fields].compact.size).to eq(4)
        expect(set_method[:fields].fetch(:name)).to eq(:set)
        expect(set_method[:fields].fetch(:kind)).to eq(:def)
        expect(set_method[:fields].fetch(:forwarding)).to be(false)
        expect(set_method[:fields].fetch(:return_variable)).to eql(return_value.fetch(:id))
        expect(populated_blocks(set_method).keys).to contain_exactly(:receiver, :positional_parameters, :body)
        expect(set_method[:blocks][:receiver][:reachable]).to be_nil
        expect(children(set_method, :receiver).size).to eq(1)

        expect(local_variable_read_node[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node[:line]).to eql(7)
        expect(local_variable_read_node[:fields].compact.size).to eq(1)
        expect(local_variable_read_node[:fields].fetch(:variable)).to eql(self_definition2.fetch(:id))
        expect(populated_blocks(local_variable_read_node)).to be_empty
        expect(set_method[:blocks][:positional_parameters][:reachable]).to be_nil
        expect(children(set_method, :positional_parameters).size).to eq(1)

        expect(parameter_node[:kind]).to eq(:parameter)
        expect(parameter_node[:line]).to eql(7)
        expect(parameter_node[:fields].compact.size).to eq(1)
        expect(parameter_node[:fields].fetch(:variable)).to eql(v_definition.fetch(:id))
        expect(populated_blocks(parameter_node)).to be_empty
        expect(children(set_method, :body).size).to eq(1)

        expect(set_method_scope[:kind]).to eq(:scope)
        expect(set_method_scope[:line]).to eql(7)
        expect(set_method_scope[:fields].compact).to be_empty
        expect(populated_blocks(set_method_scope).keys).to contain_exactly(:variables, :body)
        expect(set_method_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(set_method_scope, :variables).size).to eq(3)

        expect(variable_definition_node[:kind]).to eq(:variable_definition)
        expect(variable_definition_node[:line]).to be_nil
        expect(variable_definition_node[:fields].compact.size).to eq(2)
        expect(variable_definition_node[:fields].fetch(:name)).to eq(:self)
        expect(variable_definition_node[:fields].fetch(:type)).to eq(:"#<Class:Foo>")
        expect(populated_blocks(variable_definition_node)).to be_empty

        expect(v_definition[:kind]).to eq(:variable_definition)
        expect(v_definition[:line]).to be_nil
        expect(v_definition[:fields].compact.size).to eq(2)
        expect(v_definition[:fields].fetch(:name)).to eq(:v)
        expect(v_definition[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(v_definition)).to be_empty

        expect(return_value[:kind]).to eq(:variable_definition)
        expect(return_value[:line]).to be_nil
        expect(return_value[:fields].compact.size).to eq(1)
        expect(return_value[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(return_value)).to be_empty
        expect(set_method_scope[:blocks][:body][:reachable]).to be_nil
        expect(children(set_method_scope, :body).size).to eq(1)

        expect(write_node[:kind]).to eq(:write)
        expect(write_node[:line]).to eql(7)
        expect(write_node[:fields].compact).to be_empty
        expect(populated_blocks(write_node).keys).to contain_exactly(:target, :value)
        expect(write_node[:blocks][:target][:reachable]).to be_nil
        expect(children(write_node, :target).size).to eq(1)

        expect(instance_variable_target_node2[:kind]).to eq(:instance_variable_target)
        expect(instance_variable_target_node2[:line]).to eql(7)
        expect(instance_variable_target_node2[:fields].compact.size).to eq(2)
        expect(instance_variable_target_node2[:fields].fetch(:name)).to eq(:@a)
        expect(instance_variable_target_node2[:fields].fetch(:type)).to eq(:Int32?)
        expect(populated_blocks(instance_variable_target_node2)).to be_empty
        expect(write_node[:blocks][:value][:reachable]).to be_nil
        expect(children(write_node, :value).size).to eq(1)

        expect(local_variable_read_node2[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node2[:line]).to eql(7)
        expect(local_variable_read_node2[:fields].compact.size).to eq(2)
        expect(local_variable_read_node2[:fields].fetch(:variable)).to eql(v_definition.fetch(:id))
        expect(local_variable_read_node2[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(local_variable_read_node2)).to be_empty

        expect(set_method2[:kind]).to eq(:method_definition)
        expect(set_method2[:line]).to eql(7)
        expect(set_method2[:fields].compact.size).to eq(4)
        expect(set_method2[:fields].fetch(:name)).to eq(:set)
        expect(set_method2[:fields].fetch(:kind)).to eq(:def)
        expect(set_method2[:fields].fetch(:forwarding)).to be(false)
        expect(set_method2[:fields].fetch(:return_variable)).to eql(return_value2.fetch(:id))
        expect(populated_blocks(set_method2).keys).to contain_exactly(:receiver, :positional_parameters, :body)
        expect(set_method2[:blocks][:receiver][:reachable]).to be_nil
        expect(children(set_method2, :receiver).size).to eq(1)

        expect(local_variable_read_node3[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node3[:line]).to eql(7)
        expect(local_variable_read_node3[:fields].compact.size).to eq(1)
        expect(local_variable_read_node3[:fields].fetch(:variable)).to eql(self_definition2.fetch(:id))
        expect(populated_blocks(local_variable_read_node3)).to be_empty
        expect(set_method2[:blocks][:positional_parameters][:reachable]).to be_nil
        expect(children(set_method2, :positional_parameters).size).to eq(1)

        expect(parameter_node2[:kind]).to eq(:parameter)
        expect(parameter_node2[:line]).to eql(7)
        expect(parameter_node2[:fields].compact.size).to eq(1)
        expect(parameter_node2[:fields].fetch(:variable)).to eql(v_definition2.fetch(:id))
        expect(populated_blocks(parameter_node2)).to be_empty
        expect(children(set_method2, :body).size).to eq(1)

        expect(set_method2_scope[:kind]).to eq(:scope)
        expect(set_method2_scope[:line]).to eql(7)
        expect(set_method2_scope[:fields].compact).to be_empty
        expect(populated_blocks(set_method2_scope).keys).to contain_exactly(:variables, :body)
        expect(set_method2_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(set_method2_scope, :variables).size).to eq(3)

        expect(variable_definition_node2[:kind]).to eq(:variable_definition)
        expect(variable_definition_node2[:line]).to be_nil
        expect(variable_definition_node2[:fields].compact.size).to eq(2)
        expect(variable_definition_node2[:fields].fetch(:name)).to eq(:self)
        expect(variable_definition_node2[:fields].fetch(:type)).to eq(:"#<Class:Bar>")
        expect(populated_blocks(variable_definition_node2)).to be_empty

        expect(v_definition2[:kind]).to eq(:variable_definition)
        expect(v_definition2[:line]).to be_nil
        expect(v_definition2[:fields].compact.size).to eq(2)
        expect(v_definition2[:fields].fetch(:name)).to eq(:v)
        expect(v_definition2[:fields].fetch(:type)).to eq(:Float)
        expect(populated_blocks(v_definition2)).to be_empty

        expect(return_value2[:kind]).to eq(:variable_definition)
        expect(return_value2[:line]).to be_nil
        expect(return_value2[:fields].compact.size).to eq(1)
        expect(return_value2[:fields].fetch(:type)).to eq(:Float)
        expect(populated_blocks(return_value2)).to be_empty
        expect(set_method2_scope[:blocks][:body][:reachable]).to be_nil
        expect(children(set_method2_scope, :body).size).to eq(1)

        expect(write_node2[:kind]).to eq(:write)
        expect(write_node2[:line]).to eql(7)
        expect(write_node2[:fields].compact).to be_empty
        expect(populated_blocks(write_node2).keys).to contain_exactly(:target, :value)
        expect(write_node2[:blocks][:target][:reachable]).to be_nil
        expect(children(write_node2, :target).size).to eq(1)

        expect(instance_variable_target_node3[:kind]).to eq(:instance_variable_target)
        expect(instance_variable_target_node3[:line]).to eql(7)
        expect(instance_variable_target_node3[:fields].compact.size).to eq(2)
        expect(instance_variable_target_node3[:fields].fetch(:name)).to eq(:@a)
        expect(instance_variable_target_node3[:fields].fetch(:type)).to eq(:Float?)
        expect(populated_blocks(instance_variable_target_node3)).to be_empty
        expect(write_node2[:blocks][:value][:reachable]).to be_nil
        expect(children(write_node2, :value).size).to eq(1)

        expect(local_variable_read_node4[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node4[:line]).to eql(7)
        expect(local_variable_read_node4[:fields].compact.size).to eq(2)
        expect(local_variable_read_node4[:fields].fetch(:variable)).to eql(v_definition2.fetch(:id))
        expect(local_variable_read_node4[:fields].fetch(:type)).to eq(:Float)
        expect(populated_blocks(local_variable_read_node4)).to be_empty

        expect(get_method[:kind]).to eq(:method_definition)
        expect(get_method[:line]).to eql(8)
        expect(get_method[:fields].compact.size).to eq(4)
        expect(get_method[:fields].fetch(:name)).to eq(:get)
        expect(get_method[:fields].fetch(:kind)).to eq(:def)
        expect(get_method[:fields].fetch(:forwarding)).to be(false)
        expect(get_method[:fields].fetch(:return_variable)).to eql(return_value3.fetch(:id))
        expect(populated_blocks(get_method).keys).to contain_exactly(:receiver, :body)
        expect(get_method[:blocks][:receiver][:reachable]).to be_nil
        expect(children(get_method, :receiver).size).to eq(1)

        expect(local_variable_read_node5[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node5[:line]).to eql(8)
        expect(local_variable_read_node5[:fields].compact.size).to eq(1)
        expect(local_variable_read_node5[:fields].fetch(:variable)).to eql(self_definition2.fetch(:id))
        expect(populated_blocks(local_variable_read_node5)).to be_empty
        expect(get_method[:blocks][:body][:reachable]).to be_nil
        expect(children(get_method, :body).size).to eq(1)

        expect(get_method_scope[:kind]).to eq(:scope)
        expect(get_method_scope[:line]).to eql(8)
        expect(get_method_scope[:fields].compact).to be_empty
        expect(populated_blocks(get_method_scope).keys).to contain_exactly(:variables, :body)
        expect(get_method_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(get_method_scope, :variables).size).to eq(2)

        expect(variable_definition_node3[:kind]).to eq(:variable_definition)
        expect(variable_definition_node3[:line]).to be_nil
        expect(variable_definition_node3[:fields].compact.size).to eq(2)
        expect(variable_definition_node3[:fields].fetch(:name)).to eq(:self)
        expect(variable_definition_node3[:fields].fetch(:type)).to eq(:"#<Class:Foo>")
        expect(populated_blocks(variable_definition_node3)).to be_empty

        expect(return_value3[:kind]).to eq(:variable_definition)
        expect(return_value3[:line]).to be_nil
        expect(return_value3[:fields].compact.size).to eq(1)
        expect(return_value3[:fields].fetch(:type)).to eq(:Int32?)
        expect(populated_blocks(return_value3)).to be_empty
        expect(get_method_scope[:blocks][:body][:reachable]).to be_nil
        expect(children(get_method_scope, :body).size).to eq(1)

        expect(instance_variable_read_node[:kind]).to eq(:instance_variable_read)
        expect(instance_variable_read_node[:line]).to eql(8)
        expect(instance_variable_read_node[:fields].compact.size).to eq(2)
        expect(instance_variable_read_node[:fields].fetch(:name)).to eq(:@a)
        expect(instance_variable_read_node[:fields].fetch(:type)).to eq(:Int32?)
        expect(populated_blocks(instance_variable_read_node)).to be_empty

        expect(get_method2[:kind]).to eq(:method_definition)
        expect(get_method2[:line]).to eql(8)
        expect(get_method2[:fields].compact.size).to eq(4)
        expect(get_method2[:fields].fetch(:name)).to eq(:get)
        expect(get_method2[:fields].fetch(:kind)).to eq(:def)
        expect(get_method2[:fields].fetch(:forwarding)).to be(false)
        expect(get_method2[:fields].fetch(:return_variable)).to eql(return_value4.fetch(:id))
        expect(populated_blocks(get_method2).keys).to contain_exactly(:receiver, :body)
        expect(get_method2[:blocks][:receiver][:reachable]).to be_nil
        expect(children(get_method2, :receiver).size).to eq(1)

        expect(local_variable_read_node6[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node6[:line]).to eql(8)
        expect(local_variable_read_node6[:fields].compact.size).to eq(1)
        expect(local_variable_read_node6[:fields].fetch(:variable)).to eql(self_definition2.fetch(:id))
        expect(populated_blocks(local_variable_read_node6)).to be_empty
        expect(get_method2[:blocks][:body][:reachable]).to be_nil
        expect(children(get_method2, :body).size).to eq(1)

        expect(get_method2_scope[:kind]).to eq(:scope)
        expect(get_method2_scope[:line]).to eql(8)
        expect(get_method2_scope[:fields].compact).to be_empty
        expect(populated_blocks(get_method2_scope).keys).to contain_exactly(:variables, :body)
        expect(get_method2_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(get_method2_scope, :variables).size).to eq(2)

        expect(variable_definition_node4[:kind]).to eq(:variable_definition)
        expect(variable_definition_node4[:line]).to be_nil
        expect(variable_definition_node4[:fields].compact.size).to eq(2)
        expect(variable_definition_node4[:fields].fetch(:name)).to eq(:self)
        expect(variable_definition_node4[:fields].fetch(:type)).to eq(:"#<Class:Bar>")
        expect(populated_blocks(variable_definition_node4)).to be_empty

        expect(return_value4[:kind]).to eq(:variable_definition)
        expect(return_value4[:line]).to be_nil
        expect(return_value4[:fields].compact.size).to eq(1)
        expect(return_value4[:fields].fetch(:type)).to eq(:Float?)
        expect(populated_blocks(return_value4)).to be_empty
        expect(get_method2_scope[:blocks][:body][:reachable]).to be_nil
        expect(children(get_method2_scope, :body).size).to eq(1)

        expect(instance_variable_read_node2[:kind]).to eq(:instance_variable_read)
        expect(instance_variable_read_node2[:line]).to eql(8)
        expect(instance_variable_read_node2[:fields].compact.size).to eq(2)
        expect(instance_variable_read_node2[:fields].fetch(:name)).to eq(:@a)
        expect(instance_variable_read_node2[:fields].fetch(:type)).to eq(:Float?)
        expect(populated_blocks(instance_variable_read_node2)).to be_empty

        expect(count_method[:kind]).to eq(:method_definition)
        expect(count_method[:line]).to eql(9)
        expect(count_method[:fields].compact.size).to eq(4)
        expect(count_method[:fields].fetch(:name)).to eq(:count)
        expect(count_method[:fields].fetch(:kind)).to eq(:def)
        expect(count_method[:fields].fetch(:forwarding)).to be(false)
        expect(count_method[:fields].fetch(:return_variable)).to eql(return_value5.fetch(:id))
        expect(populated_blocks(count_method).keys).to contain_exactly(:receiver, :body)
        expect(count_method[:blocks][:receiver][:reachable]).to be_nil
        expect(children(count_method, :receiver).size).to eq(1)

        expect(local_variable_read_node7[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node7[:line]).to eql(9)
        expect(local_variable_read_node7[:fields].compact.size).to eq(1)
        expect(local_variable_read_node7[:fields].fetch(:variable)).to eql(self_definition2.fetch(:id))
        expect(populated_blocks(local_variable_read_node7)).to be_empty
        expect(count_method[:blocks][:body][:reachable]).to be_nil
        expect(children(count_method, :body).size).to eq(1)

        expect(count_method_scope[:kind]).to eq(:scope)
        expect(count_method_scope[:line]).to eql(9)
        expect(count_method_scope[:fields].compact).to be_empty
        expect(populated_blocks(count_method_scope).keys).to contain_exactly(:variables, :body)
        expect(count_method_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(count_method_scope, :variables).size).to eq(2)

        expect(variable_definition_node5[:kind]).to eq(:variable_definition)
        expect(variable_definition_node5[:line]).to be_nil
        expect(variable_definition_node5[:fields].compact.size).to eq(2)
        expect(variable_definition_node5[:fields].fetch(:name)).to eq(:self)
        expect(variable_definition_node5[:fields].fetch(:type)).to eq(:"#<Class:Foo>")
        expect(populated_blocks(variable_definition_node5)).to be_empty

        expect(return_value5[:kind]).to eq(:variable_definition)
        expect(return_value5[:line]).to be_nil
        expect(return_value5[:fields].compact.size).to eq(1)
        expect(return_value5[:fields].fetch(:type)).to eq(:Int32?)
        expect(populated_blocks(return_value5)).to be_empty
        expect(count_method_scope[:blocks][:body][:reachable]).to be_nil
        expect(children(count_method_scope, :body).size).to eq(1)

        expect(instance_variable_read_node3[:kind]).to eq(:instance_variable_read)
        expect(instance_variable_read_node3[:line]).to eql(9)
        expect(instance_variable_read_node3[:fields].compact.size).to eq(2)
        expect(instance_variable_read_node3[:fields].fetch(:name)).to eq(:@count)
        expect(instance_variable_read_node3[:fields].fetch(:type)).to eq(:Int32?)
        expect(populated_blocks(instance_variable_read_node3)).to be_empty

        expect(count_method2[:kind]).to eq(:method_definition)
        expect(count_method2[:line]).to eql(9)
        expect(count_method2[:fields].compact.size).to eq(4)
        expect(count_method2[:fields].fetch(:name)).to eq(:count)
        expect(count_method2[:fields].fetch(:kind)).to eq(:def)
        expect(count_method2[:fields].fetch(:forwarding)).to be(false)
        expect(count_method2[:fields].fetch(:return_variable)).to eql(return_value6.fetch(:id))
        expect(populated_blocks(count_method2).keys).to contain_exactly(:receiver, :body)
        expect(count_method2[:blocks][:receiver][:reachable]).to be_nil
        expect(children(count_method2, :receiver).size).to eq(1)

        expect(local_variable_read_node8[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node8[:line]).to eql(9)
        expect(local_variable_read_node8[:fields].compact.size).to eq(1)
        expect(local_variable_read_node8[:fields].fetch(:variable)).to eql(self_definition2.fetch(:id))
        expect(populated_blocks(local_variable_read_node8)).to be_empty
        expect(count_method2[:blocks][:body][:reachable]).to be_nil
        expect(children(count_method2, :body).size).to eq(1)

        expect(count_method2_scope[:kind]).to eq(:scope)
        expect(count_method2_scope[:line]).to eql(9)
        expect(count_method2_scope[:fields].compact).to be_empty
        expect(populated_blocks(count_method2_scope).keys).to contain_exactly(:variables, :body)
        expect(count_method2_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(count_method2_scope, :variables).size).to eq(2)

        expect(variable_definition_node6[:kind]).to eq(:variable_definition)
        expect(variable_definition_node6[:line]).to be_nil
        expect(variable_definition_node6[:fields].compact.size).to eq(2)
        expect(variable_definition_node6[:fields].fetch(:name)).to eq(:self)
        expect(variable_definition_node6[:fields].fetch(:type)).to eq(:"#<Class:Bar>")
        expect(populated_blocks(variable_definition_node6)).to be_empty

        expect(return_value6[:kind]).to eq(:variable_definition)
        expect(return_value6[:line]).to be_nil
        expect(return_value6[:fields].compact.size).to eq(1)
        expect(return_value6[:fields].fetch(:type)).to eq(:nil)
        expect(populated_blocks(return_value6)).to be_empty
        expect(count_method2_scope[:blocks][:body][:reachable]).to be_nil
        expect(children(count_method2_scope, :body).size).to eq(1)

        expect(instance_variable_read_node4[:kind]).to eq(:instance_variable_read)
        expect(instance_variable_read_node4[:line]).to eql(9)
        expect(instance_variable_read_node4[:fields].compact.size).to eq(2)
        expect(instance_variable_read_node4[:fields].fetch(:name)).to eq(:@count)
        expect(instance_variable_read_node4[:fields].fetch(:type)).to eq(:nil)
        expect(populated_blocks(instance_variable_read_node4)).to be_empty

        expect(b_method[:kind]).to eq(:method_definition)
        expect(b_method[:line]).to eql(10)
        expect(b_method[:fields].compact.size).to eq(4)
        expect(b_method[:fields].fetch(:name)).to eq(:b)
        expect(b_method[:fields].fetch(:kind)).to eq(:def)
        expect(b_method[:fields].fetch(:forwarding)).to be(false)
        expect(b_method[:fields].fetch(:return_variable)).to eql(return_value7.fetch(:id))
        expect(populated_blocks(b_method).keys).to contain_exactly(:receiver, :body)
        expect(b_method[:blocks][:receiver][:reachable]).to be_nil
        expect(children(b_method, :receiver).size).to eq(1)

        expect(local_variable_read_node9[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node9[:line]).to eql(10)
        expect(local_variable_read_node9[:fields].compact.size).to eq(1)
        expect(local_variable_read_node9[:fields].fetch(:variable)).to eql(self_definition2.fetch(:id))
        expect(populated_blocks(local_variable_read_node9)).to be_empty
        expect(b_method[:blocks][:body][:reachable]).to be_nil
        expect(children(b_method, :body).size).to eq(1)

        expect(b_method_scope[:kind]).to eq(:scope)
        expect(b_method_scope[:line]).to eql(10)
        expect(b_method_scope[:fields].compact).to be_empty
        expect(populated_blocks(b_method_scope).keys).to contain_exactly(:variables, :body)
        expect(b_method_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(b_method_scope, :variables).size).to eq(2)

        expect(variable_definition_node7[:kind]).to eq(:variable_definition)
        expect(variable_definition_node7[:line]).to be_nil
        expect(variable_definition_node7[:fields].compact.size).to eq(2)
        expect(variable_definition_node7[:fields].fetch(:name)).to eq(:self)
        expect(variable_definition_node7[:fields].fetch(:type)).to eq(:"#<Class:Foo>")
        expect(populated_blocks(variable_definition_node7)).to be_empty

        expect(return_value7[:kind]).to eq(:variable_definition)
        expect(return_value7[:line]).to be_nil
        expect(return_value7[:fields].compact.size).to eq(1)
        expect(return_value7[:fields].fetch(:type)).to eq(:nil)
        expect(populated_blocks(return_value7)).to be_empty
        expect(b_method_scope[:blocks][:body][:reachable]).to be_nil
        expect(children(b_method_scope, :body).size).to eq(1)

        expect(instance_variable_read_node5[:kind]).to eq(:instance_variable_read)
        expect(instance_variable_read_node5[:line]).to eql(10)
        expect(instance_variable_read_node5[:fields].compact.size).to eq(2)
        expect(instance_variable_read_node5[:fields].fetch(:name)).to eq(:@b)
        expect(instance_variable_read_node5[:fields].fetch(:type)).to eq(:nil)
        expect(populated_blocks(instance_variable_read_node5)).to be_empty

        expect(singleton_class_node[:kind]).to eq(:singleton_class)
        expect(singleton_class_node[:line]).to eql(11)
        expect(singleton_class_node[:fields]).to eq(type: :Float)
        expect(populated_blocks(singleton_class_node).keys).to contain_exactly(:expression, :body)
        expect(singleton_class_node[:blocks][:expression][:reachable]).to be_nil
        expect(children(singleton_class_node, :expression).size).to eq(1)

        expect(local_variable_read_node10[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node10[:line]).to eql(11)
        expect(local_variable_read_node10[:fields].compact.size).to eq(1)
        expect(local_variable_read_node10[:fields].fetch(:variable)).to eql(self_definition2.fetch(:id))
        expect(populated_blocks(local_variable_read_node10)).to be_empty
        expect(singleton_class_node[:blocks][:body][:reachable]).to be_nil
        expect(children(singleton_class_node, :body).size).to eq(1)

        expect(scope_node[:kind]).to eq(:scope)
        expect(scope_node[:line]).to eql(11)
        expect(scope_node[:fields].compact).to be_empty
        expect(populated_blocks(scope_node).keys).to contain_exactly(:variables, :body)
        expect(scope_node[:blocks][:variables][:reachable]).to be_nil
        expect(children(scope_node, :variables).size).to eq(1)

        expect(variable_definition_node8[:kind]).to eq(:variable_definition)
        expect(variable_definition_node8[:line]).to be_nil
        expect(variable_definition_node8[:fields].compact.size).to eq(2)
        expect(variable_definition_node8[:fields].fetch(:name)).to eq(:self)
        expect(variable_definition_node8[:fields].fetch(:type)).to eq(:"#<Class:#<Class:Foo>>")
        expect(populated_blocks(variable_definition_node8)).to be_empty
        expect(scope_node[:blocks][:body][:reachable]).to be_nil
        expect(children(scope_node, :body).size).to eq(1)

        expect(write_node3[:kind]).to eq(:write)
        expect(write_node3[:line]).to eql(12)
        expect(write_node3[:fields].compact).to be_empty
        expect(populated_blocks(write_node3).keys).to contain_exactly(:target, :value)
        expect(write_node3[:blocks][:target][:reachable]).to be_nil
        expect(children(write_node3, :target).size).to eq(1)

        expect(instance_variable_target_node4[:kind]).to eq(:instance_variable_target)
        expect(instance_variable_target_node4[:line]).to eql(12)
        expect(instance_variable_target_node4[:fields].compact.size).to eq(2)
        expect(instance_variable_target_node4[:fields].fetch(:name)).to eq(:@x)
        expect(instance_variable_target_node4[:fields].fetch(:type)).to eq(:Float?)
        expect(populated_blocks(instance_variable_target_node4)).to be_empty
        expect(write_node3[:blocks][:value][:reachable]).to be_nil
        expect(children(write_node3, :value).size).to eq(1)

        expect(float_node[:kind]).to eq(:float)
        expect(float_node[:line]).to eql(12)
        expect(float_node[:fields].compact.size).to eq(1)
        expect(float_node[:fields].fetch(:value)).to eq("1.5")
        expect(populated_blocks(float_node)).to be_empty

        expect(bar_class[:kind]).to eq(:class)
        expect(bar_class[:line]).to eql(15)
        expect(bar_class[:fields].compact.size).to eq(2)
        expect(bar_class[:fields].fetch(:type)).to eq(:nil)
        expect(bar_class[:fields].fetch(:ancestors)).to eq(%i[Bar Foo Object BasicObject])
        expect(populated_blocks(bar_class).keys).to contain_exactly(:constant_path, :body)
        expect(bar_class[:blocks][:constant_path][:reachable]).to be_nil
        expect(children(bar_class, :constant_path).size).to eq(1)

        expect(constant_read_node2[:kind]).to eq(:constant_read)
        expect(constant_read_node2[:line]).to eql(15)
        expect(constant_read_node2[:fields].compact.size).to eq(2)
        expect(constant_read_node2[:fields].fetch(:name)).to eq(:Bar)
        expect(constant_read_node2[:fields].fetch(:qualified)).to be(false)
        expect(populated_blocks(constant_read_node2)).to be_empty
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

        expect(assignment2[:kind]).to eq(:write)
        expect(assignment2[:line]).to eql(17)
        expect(assignment2[:fields].compact).to be_empty
        expect(populated_blocks(assignment2).keys).to contain_exactly(:target, :value)
        expect(assignment2[:blocks][:target][:reachable]).to be_nil
        expect(children(assignment2, :target).size).to eq(1)

        expect(instance_variable_target_node5[:kind]).to eq(:instance_variable_target)
        expect(instance_variable_target_node5[:line]).to eql(17)
        expect(instance_variable_target_node5[:fields].compact.size).to eq(2)
        expect(instance_variable_target_node5[:fields].fetch(:name)).to eq(:@top)
        expect(instance_variable_target_node5[:fields].fetch(:type)).to eq(:Int32?)
        expect(populated_blocks(instance_variable_target_node5)).to be_empty
        expect(assignment2[:blocks][:value][:reachable]).to be_nil
        expect(children(assignment2, :value).size).to eq(1)

        expect(integer_node2[:kind]).to eq(:integer)
        expect(integer_node2[:line]).to eql(17)
        expect(integer_node2[:fields].compact.size).to eq(1)
        expect(integer_node2[:fields].fetch(:value)).to eql(1)
        expect(populated_blocks(integer_node2)).to be_empty

        expect(set_call[:kind]).to eq(:call)
        expect(set_call[:line]).to eql(18)
        expect(set_call[:fields].compact.size).to eq(6)
        expect(set_call[:fields].fetch(:name)).to eq(:set)
        expect(set_call[:fields].fetch(:safe_navigation)).to be(false)
        expect(set_call[:fields].fetch(:forwarding)).to be(false)
        expect(set_call[:fields].fetch(:attribute_write)).to be(false)
        expect(set_call[:fields].fetch(:callee)).to eql(set_method.fetch(:id))
        expect(set_call[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(set_call).keys).to contain_exactly(:receiver, :arguments)
        expect(set_call[:blocks][:receiver][:reachable]).to be_nil
        expect(children(set_call, :receiver).size).to eq(1)

        expect(constant_read_node3[:kind]).to eq(:constant_read)
        expect(constant_read_node3[:line]).to eql(18)
        expect(constant_read_node3[:fields].compact.size).to eq(4)
        expect(constant_read_node3[:fields].fetch(:name)).to eq(:Foo)
        expect(constant_read_node3[:fields].fetch(:qualified)).to be(false)
        expect(constant_read_node3[:fields].fetch(:type)).to eq(:"#<Class:Foo>")
        expect(constant_read_node3[:fields].fetch(:owners)).to match([:Object])
        expect(populated_blocks(constant_read_node3)).to be_empty
        expect(set_call[:blocks][:arguments][:reachable]).to be_nil
        expect(children(set_call, :arguments).size).to eq(1)

        expect(argument_node[:kind]).to eq(:argument)
        expect(argument_node[:line]).to eql(18)
        expect(argument_node[:fields].compact.size).to eq(1)
        expect(argument_node[:fields].fetch(:parameter)).to eql(v_definition.fetch(:id))
        expect(populated_blocks(argument_node).keys).to contain_exactly(:value)
        expect(argument_node[:blocks][:value][:reachable]).to be_nil
        expect(children(argument_node, :value).size).to eq(1)

        expect(integer_node3[:kind]).to eq(:integer)
        expect(integer_node3[:line]).to eql(18)
        expect(integer_node3[:fields].compact.size).to eq(1)
        expect(integer_node3[:fields].fetch(:value)).to eql(1)
        expect(populated_blocks(integer_node3)).to be_empty

        expect(set_call2[:kind]).to eq(:call)
        expect(set_call2[:line]).to eql(19)
        expect(set_call2[:fields].compact.size).to eq(6)
        expect(set_call2[:fields].fetch(:name)).to eq(:set)
        expect(set_call2[:fields].fetch(:safe_navigation)).to be(false)
        expect(set_call2[:fields].fetch(:forwarding)).to be(false)
        expect(set_call2[:fields].fetch(:attribute_write)).to be(false)
        expect(set_call2[:fields].fetch(:callee)).to eql(set_method2.fetch(:id))
        expect(set_call2[:fields].fetch(:type)).to eq(:Float)
        expect(populated_blocks(set_call2).keys).to contain_exactly(:receiver, :arguments)
        expect(set_call2[:blocks][:receiver][:reachable]).to be_nil
        expect(children(set_call2, :receiver).size).to eq(1)

        expect(constant_read_node4[:kind]).to eq(:constant_read)
        expect(constant_read_node4[:line]).to eql(19)
        expect(constant_read_node4[:fields].compact.size).to eq(4)
        expect(constant_read_node4[:fields].fetch(:name)).to eq(:Bar)
        expect(constant_read_node4[:fields].fetch(:qualified)).to be(false)
        expect(constant_read_node4[:fields].fetch(:type)).to eq(:"#<Class:Bar>")
        expect(constant_read_node4[:fields].fetch(:owners)).to match([:Object])
        expect(populated_blocks(constant_read_node4)).to be_empty
        expect(set_call2[:blocks][:arguments][:reachable]).to be_nil
        expect(children(set_call2, :arguments).size).to eq(1)

        expect(argument_node2[:kind]).to eq(:argument)
        expect(argument_node2[:line]).to eql(19)
        expect(argument_node2[:fields].compact.size).to eq(1)
        expect(argument_node2[:fields].fetch(:parameter)).to eql(v_definition2.fetch(:id))
        expect(populated_blocks(argument_node2).keys).to contain_exactly(:value)
        expect(argument_node2[:blocks][:value][:reachable]).to be_nil
        expect(children(argument_node2, :value).size).to eq(1)

        expect(float_node2[:kind]).to eq(:float)
        expect(float_node2[:line]).to eql(19)
        expect(float_node2[:fields].compact.size).to eq(1)
        expect(float_node2[:fields].fetch(:value)).to eq("2.5")
        expect(populated_blocks(float_node2)).to be_empty

        expect(write_x[:kind]).to eq(:write)
        expect(write_x[:line]).to eql(20)
        expect(write_x[:fields].compact).to be_empty
        expect(populated_blocks(write_x).keys).to contain_exactly(:target, :value)
        expect(write_x[:blocks][:target][:reachable]).to be_nil
        expect(children(write_x, :target).size).to eq(1)

        expect(local_variable_target_node[:kind]).to eq(:local_variable_target)
        expect(local_variable_target_node[:line]).to eql(20)
        expect(local_variable_target_node[:fields].compact.size).to eq(1)
        expect(local_variable_target_node[:fields].fetch(:variable)).to eql(x_definition.fetch(:id))
        expect(populated_blocks(local_variable_target_node)).to be_empty
        expect(children(write_x, :value).size).to eq(1)

        expect(call_node[:kind]).to eq(:call)
        expect(call_node[:line]).to eql(20)
        expect(call_node[:fields].compact.size).to eq(6)
        expect(call_node[:fields].fetch(:name)).to eq(:get)
        expect(call_node[:fields].fetch(:safe_navigation)).to be(false)
        expect(call_node[:fields].fetch(:forwarding)).to be(false)
        expect(call_node[:fields].fetch(:attribute_write)).to be(false)
        expect(call_node[:fields].fetch(:callee)).to eql(get_method.fetch(:id))
        expect(call_node[:fields].fetch(:type)).to eq(:Int32?)
        expect(populated_blocks(call_node).keys).to contain_exactly(:receiver)
        expect(call_node[:blocks][:receiver][:reachable]).to be_nil
        expect(children(call_node, :receiver).size).to eq(1)

        expect(constant_read_node5[:kind]).to eq(:constant_read)
        expect(constant_read_node5[:line]).to eql(20)
        expect(constant_read_node5[:fields].compact.size).to eq(4)
        expect(constant_read_node5[:fields].fetch(:name)).to eq(:Foo)
        expect(constant_read_node5[:fields].fetch(:qualified)).to be(false)
        expect(constant_read_node5[:fields].fetch(:type)).to eq(:"#<Class:Foo>")
        expect(constant_read_node5[:fields].fetch(:owners)).to match([:Object])
        expect(populated_blocks(constant_read_node5)).to be_empty

        expect(write_y[:kind]).to eq(:write)
        expect(write_y[:line]).to eql(21)
        expect(write_y[:fields].compact).to be_empty
        expect(populated_blocks(write_y).keys).to contain_exactly(:target, :value)
        expect(write_y[:blocks][:target][:reachable]).to be_nil
        expect(children(write_y, :target).size).to eq(1)

        expect(local_variable_target_node2[:kind]).to eq(:local_variable_target)
        expect(local_variable_target_node2[:line]).to eql(21)
        expect(local_variable_target_node2[:fields].compact.size).to eq(1)
        expect(local_variable_target_node2[:fields].fetch(:variable)).to eql(y_definition.fetch(:id))
        expect(populated_blocks(local_variable_target_node2)).to be_empty
        expect(children(write_y, :value).size).to eq(1)

        expect(call_node2[:kind]).to eq(:call)
        expect(call_node2[:line]).to eql(21)
        expect(call_node2[:fields].compact.size).to eq(6)
        expect(call_node2[:fields].fetch(:name)).to eq(:get)
        expect(call_node2[:fields].fetch(:safe_navigation)).to be(false)
        expect(call_node2[:fields].fetch(:forwarding)).to be(false)
        expect(call_node2[:fields].fetch(:attribute_write)).to be(false)
        expect(call_node2[:fields].fetch(:callee)).to eql(get_method2.fetch(:id))
        expect(call_node2[:fields].fetch(:type)).to eq(:Float?)
        expect(populated_blocks(call_node2).keys).to contain_exactly(:receiver)
        expect(call_node2[:blocks][:receiver][:reachable]).to be_nil
        expect(children(call_node2, :receiver).size).to eq(1)

        expect(constant_read_node6[:kind]).to eq(:constant_read)
        expect(constant_read_node6[:line]).to eql(21)
        expect(constant_read_node6[:fields].compact.size).to eq(4)
        expect(constant_read_node6[:fields].fetch(:name)).to eq(:Bar)
        expect(constant_read_node6[:fields].fetch(:qualified)).to be(false)
        expect(constant_read_node6[:fields].fetch(:type)).to eq(:"#<Class:Bar>")
        expect(constant_read_node6[:fields].fetch(:owners)).to match([:Object])
        expect(populated_blocks(constant_read_node6)).to be_empty

        expect(write_n[:kind]).to eq(:write)
        expect(write_n[:line]).to eql(22)
        expect(write_n[:fields].compact).to be_empty
        expect(populated_blocks(write_n).keys).to contain_exactly(:target, :value)
        expect(write_n[:blocks][:target][:reachable]).to be_nil
        expect(children(write_n, :target).size).to eq(1)

        expect(local_variable_target_node3[:kind]).to eq(:local_variable_target)
        expect(local_variable_target_node3[:line]).to eql(22)
        expect(local_variable_target_node3[:fields].compact.size).to eq(1)
        expect(local_variable_target_node3[:fields].fetch(:variable)).to eql(n_definition.fetch(:id))
        expect(populated_blocks(local_variable_target_node3)).to be_empty
        expect(children(write_n, :value).size).to eq(1)

        expect(call_node3[:kind]).to eq(:call)
        expect(call_node3[:line]).to eql(22)
        expect(call_node3[:fields].compact.size).to eq(6)
        expect(call_node3[:fields].fetch(:name)).to eq(:count)
        expect(call_node3[:fields].fetch(:safe_navigation)).to be(false)
        expect(call_node3[:fields].fetch(:forwarding)).to be(false)
        expect(call_node3[:fields].fetch(:attribute_write)).to be(false)
        expect(call_node3[:fields].fetch(:callee)).to eql(count_method.fetch(:id))
        expect(call_node3[:fields].fetch(:type)).to eq(:Int32?)
        expect(populated_blocks(call_node3).keys).to contain_exactly(:receiver)
        expect(call_node3[:blocks][:receiver][:reachable]).to be_nil
        expect(children(call_node3, :receiver).size).to eq(1)

        expect(constant_read_node7[:kind]).to eq(:constant_read)
        expect(constant_read_node7[:line]).to eql(22)
        expect(constant_read_node7[:fields].compact.size).to eq(4)
        expect(constant_read_node7[:fields].fetch(:name)).to eq(:Foo)
        expect(constant_read_node7[:fields].fetch(:qualified)).to be(false)
        expect(constant_read_node7[:fields].fetch(:type)).to eq(:"#<Class:Foo>")
        expect(constant_read_node7[:fields].fetch(:owners)).to match([:Object])
        expect(populated_blocks(constant_read_node7)).to be_empty

        expect(write_m[:kind]).to eq(:write)
        expect(write_m[:line]).to eql(23)
        expect(write_m[:fields].compact).to be_empty
        expect(populated_blocks(write_m).keys).to contain_exactly(:target, :value)
        expect(write_m[:blocks][:target][:reachable]).to be_nil
        expect(children(write_m, :target).size).to eq(1)

        expect(local_variable_target_node4[:kind]).to eq(:local_variable_target)
        expect(local_variable_target_node4[:line]).to eql(23)
        expect(local_variable_target_node4[:fields].compact.size).to eq(1)
        expect(local_variable_target_node4[:fields].fetch(:variable)).to eql(m_definition.fetch(:id))
        expect(populated_blocks(local_variable_target_node4)).to be_empty
        expect(children(write_m, :value).size).to eq(1)

        expect(call_node4[:kind]).to eq(:call)
        expect(call_node4[:line]).to eql(23)
        expect(call_node4[:fields].compact.size).to eq(6)
        expect(call_node4[:fields].fetch(:name)).to eq(:count)
        expect(call_node4[:fields].fetch(:safe_navigation)).to be(false)
        expect(call_node4[:fields].fetch(:forwarding)).to be(false)
        expect(call_node4[:fields].fetch(:attribute_write)).to be(false)
        expect(call_node4[:fields].fetch(:callee)).to eql(count_method2.fetch(:id))
        expect(call_node4[:fields].fetch(:type)).to eq(:nil)
        expect(populated_blocks(call_node4).keys).to contain_exactly(:receiver)
        expect(call_node4[:blocks][:receiver][:reachable]).to be_nil
        expect(children(call_node4, :receiver).size).to eq(1)

        expect(constant_read_node8[:kind]).to eq(:constant_read)
        expect(constant_read_node8[:line]).to eql(23)
        expect(constant_read_node8[:fields].compact.size).to eq(4)
        expect(constant_read_node8[:fields].fetch(:name)).to eq(:Bar)
        expect(constant_read_node8[:fields].fetch(:qualified)).to be(false)
        expect(constant_read_node8[:fields].fetch(:type)).to eq(:"#<Class:Bar>")
        expect(constant_read_node8[:fields].fetch(:owners)).to match([:Object])
        expect(populated_blocks(constant_read_node8)).to be_empty

        expect(write_z[:kind]).to eq(:write)
        expect(write_z[:line]).to eql(24)
        expect(write_z[:fields].compact).to be_empty
        expect(populated_blocks(write_z).keys).to contain_exactly(:target, :value)
        expect(write_z[:blocks][:target][:reachable]).to be_nil
        expect(children(write_z, :target).size).to eq(1)

        expect(local_variable_target_node5[:kind]).to eq(:local_variable_target)
        expect(local_variable_target_node5[:line]).to eql(24)
        expect(local_variable_target_node5[:fields].compact.size).to eq(1)
        expect(local_variable_target_node5[:fields].fetch(:variable)).to eql(z_definition.fetch(:id))
        expect(populated_blocks(local_variable_target_node5)).to be_empty
        expect(children(write_z, :value).size).to eq(1)

        expect(call_node5[:kind]).to eq(:call)
        expect(call_node5[:line]).to eql(24)
        expect(call_node5[:fields].compact.size).to eq(6)
        expect(call_node5[:fields].fetch(:name)).to eq(:b)
        expect(call_node5[:fields].fetch(:safe_navigation)).to be(false)
        expect(call_node5[:fields].fetch(:forwarding)).to be(false)
        expect(call_node5[:fields].fetch(:attribute_write)).to be(false)
        expect(call_node5[:fields].fetch(:callee)).to eql(b_method.fetch(:id))
        expect(call_node5[:fields].fetch(:type)).to eq(:nil)
        expect(populated_blocks(call_node5).keys).to contain_exactly(:receiver)
        expect(call_node5[:blocks][:receiver][:reachable]).to be_nil
        expect(children(call_node5, :receiver).size).to eq(1)

        expect(constant_read_node9[:kind]).to eq(:constant_read)
        expect(constant_read_node9[:line]).to eql(24)
        expect(constant_read_node9[:fields].compact.size).to eq(4)
        expect(constant_read_node9[:fields].fetch(:name)).to eq(:Foo)
        expect(constant_read_node9[:fields].fetch(:qualified)).to be(false)
        expect(constant_read_node9[:fields].fetch(:type)).to eq(:"#<Class:Foo>")
        expect(constant_read_node9[:fields].fetch(:owners)).to match([:Object])
        expect(populated_blocks(constant_read_node9)).to be_empty
      end
    end

    context "with global variables that the top level and a method assign and read" do
      let(:source) { <<~RUBY }
        #{prelude}class Integer
          def +(o) = o
        end
        def read_g = $g
        $g = 1
        w = read_g
        $h = 2
        $h += 1
        $k ||= 1.5
      RUBY

      let(:integer_class) { statements.fetch(2) }
      let(:integer_class_scope) { children(integer_class, :body).fetch(0) }
      let(:operator_method) { children(integer_class_scope, :body).fetch(0) }
      let(:operator_method_scope) { children(operator_method, :body).fetch(0) }
      let(:return_value) { children(operator_method_scope, :variables).fetch(2) }
      let(:o_definition) { children(operator_method_scope, :variables).fetch(1) }
      let(:read_g_method) { statements.fetch(3) }
      let(:read_g_method_scope) { children(read_g_method, :body).fetch(0) }
      let(:return_value2) { children(read_g_method_scope, :variables).fetch(1) }
      let(:w_definition) { variable_definitions.fetch(1) }
      let(:assignment) { statements.fetch(4) }
      let(:write_w) { statements.fetch(5) }
      let(:assignment2) { statements.fetch(6) }
      let(:assignment3) { statements.fetch(7) }
      let(:operator_call) { children(assignment3, :value).fetch(0) }
      let(:or_node) { statements.fetch(8) }
      let(:constant_read_node) { children(integer_class, :constant_path).fetch(0) }
      let(:variable_definition_node) { children(integer_class_scope, :variables).fetch(0) }
      let(:parameter_node) { children(operator_method, :positional_parameters).fetch(0) }
      let(:variable_definition_node2) { children(operator_method_scope, :variables).fetch(0) }
      let(:local_variable_read_node) { children(operator_method_scope, :body).fetch(0) }
      let(:variable_definition_node3) { children(read_g_method_scope, :variables).fetch(0) }
      let(:global_variable_read_node) { children(read_g_method_scope, :body).fetch(0) }
      let(:global_variable_target_node) { children(assignment, :target).fetch(0) }
      let(:integer_node) { children(assignment, :value).fetch(0) }
      let(:local_variable_target_node) { children(write_w, :target).fetch(0) }
      let(:call_node) { children(write_w, :value).fetch(0) }
      let(:global_variable_target_node2) { children(assignment2, :target).fetch(0) }
      let(:integer_node2) { children(assignment2, :value).fetch(0) }
      let(:global_variable_target_node3) { children(assignment3, :target).fetch(0) }
      let(:global_variable_read_node2) { children(operator_call, :receiver).fetch(0) }
      let(:argument_node) { children(operator_call, :arguments).fetch(0) }
      let(:integer_node3) { children(argument_node, :value).fetch(0) }
      let(:global_variable_read_node3) { children(or_node, :left).fetch(0) }
      let(:write_node) { children(or_node, :right).fetch(0) }
      let(:global_variable_target_node4) { children(write_node, :target).fetch(0) }
      let(:float_node) { children(write_node, :value).fetch(0) }

      it do # rubocop:disable Metrics/BlockLength
        expect(variable_definitions.size).to eq(2)

        expect(self_definition[:kind]).to eq(:variable_definition)
        expect(self_definition[:line]).to be_nil
        expect(self_definition[:fields].compact.size).to eq(2)
        expect(self_definition[:fields].fetch(:name)).to eq(:self)
        expect(self_definition[:fields].fetch(:type)).to eq(:Object)
        expect(populated_blocks(self_definition)).to be_empty

        expect(w_definition[:kind]).to eq(:variable_definition)
        expect(w_definition[:line]).to be_nil
        expect(w_definition[:fields].compact.size).to eq(2)
        expect(w_definition[:fields].fetch(:name)).to eq(:w)
        expect(w_definition[:fields].fetch(:type)).to eq(:Int32?)
        expect(populated_blocks(w_definition)).to be_empty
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
        expect(children(integer_class_scope, :body).size).to eq(1)

        expect(operator_method[:kind]).to eq(:method_definition)
        expect(operator_method[:line]).to eql(6)
        expect(operator_method[:fields].compact.size).to eq(4)
        expect(operator_method[:fields].fetch(:name)).to eq(:+)
        expect(operator_method[:fields].fetch(:kind)).to eq(:def)
        expect(operator_method[:fields].fetch(:forwarding)).to be(false)
        expect(operator_method[:fields].fetch(:return_variable)).to eql(return_value.fetch(:id))
        expect(populated_blocks(operator_method).keys).to contain_exactly(:positional_parameters, :body)
        expect(operator_method[:blocks][:positional_parameters][:reachable]).to be_nil
        expect(children(operator_method, :positional_parameters).size).to eq(1)

        expect(parameter_node[:kind]).to eq(:parameter)
        expect(parameter_node[:line]).to eql(6)
        expect(parameter_node[:fields].compact.size).to eq(1)
        expect(parameter_node[:fields].fetch(:variable)).to eql(o_definition.fetch(:id))
        expect(populated_blocks(parameter_node)).to be_empty
        expect(operator_method[:blocks][:body][:reachable]).to be_nil
        expect(children(operator_method, :body).size).to eq(1)

        expect(operator_method_scope[:kind]).to eq(:scope)
        expect(operator_method_scope[:line]).to eql(6)
        expect(operator_method_scope[:fields].compact).to be_empty
        expect(populated_blocks(operator_method_scope).keys).to contain_exactly(:variables, :body)
        expect(operator_method_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(operator_method_scope, :variables).size).to eq(3)

        expect(variable_definition_node2[:kind]).to eq(:variable_definition)
        expect(variable_definition_node2[:line]).to be_nil
        expect(variable_definition_node2[:fields].compact.size).to eq(2)
        expect(variable_definition_node2[:fields].fetch(:name)).to eq(:self)
        expect(variable_definition_node2[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(variable_definition_node2)).to be_empty

        expect(o_definition[:kind]).to eq(:variable_definition)
        expect(o_definition[:line]).to be_nil
        expect(o_definition[:fields].compact.size).to eq(2)
        expect(o_definition[:fields].fetch(:name)).to eq(:o)
        expect(o_definition[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(o_definition)).to be_empty

        expect(return_value[:kind]).to eq(:variable_definition)
        expect(return_value[:line]).to be_nil
        expect(return_value[:fields].compact.size).to eq(1)
        expect(return_value[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(return_value)).to be_empty
        expect(operator_method_scope[:blocks][:body][:reachable]).to be_nil
        expect(children(operator_method_scope, :body).size).to eq(1)

        expect(local_variable_read_node[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node[:line]).to eql(6)
        expect(local_variable_read_node[:fields].compact.size).to eq(2)
        expect(local_variable_read_node[:fields].fetch(:variable)).to eql(o_definition.fetch(:id))
        expect(local_variable_read_node[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(local_variable_read_node)).to be_empty

        expect(read_g_method[:kind]).to eq(:method_definition)
        expect(read_g_method[:line]).to eql(8)
        expect(read_g_method[:fields].compact.size).to eq(4)
        expect(read_g_method[:fields].fetch(:name)).to eq(:read_g)
        expect(read_g_method[:fields].fetch(:kind)).to eq(:def)
        expect(read_g_method[:fields].fetch(:forwarding)).to be(false)
        expect(read_g_method[:fields].fetch(:return_variable)).to eql(return_value2.fetch(:id))
        expect(populated_blocks(read_g_method).keys).to contain_exactly(:body)
        expect(read_g_method[:blocks][:body][:reachable]).to be_nil
        expect(children(read_g_method, :body).size).to eq(1)

        expect(read_g_method_scope[:kind]).to eq(:scope)
        expect(read_g_method_scope[:line]).to eql(8)
        expect(read_g_method_scope[:fields].compact).to be_empty
        expect(populated_blocks(read_g_method_scope).keys).to contain_exactly(:variables, :body)
        expect(read_g_method_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(read_g_method_scope, :variables).size).to eq(2)

        expect(variable_definition_node3[:kind]).to eq(:variable_definition)
        expect(variable_definition_node3[:line]).to be_nil
        expect(variable_definition_node3[:fields].compact.size).to eq(2)
        expect(variable_definition_node3[:fields].fetch(:name)).to eq(:self)
        expect(variable_definition_node3[:fields].fetch(:type)).to eq(:Object)
        expect(populated_blocks(variable_definition_node3)).to be_empty

        expect(return_value2[:kind]).to eq(:variable_definition)
        expect(return_value2[:line]).to be_nil
        expect(return_value2[:fields].compact.size).to eq(1)
        expect(return_value2[:fields].fetch(:type)).to eq(:Int32?)
        expect(populated_blocks(return_value2)).to be_empty
        expect(read_g_method_scope[:blocks][:body][:reachable]).to be_nil
        expect(children(read_g_method_scope, :body).size).to eq(1)

        expect(global_variable_read_node[:kind]).to eq(:global_variable_read)
        expect(global_variable_read_node[:line]).to eql(8)
        expect(global_variable_read_node[:fields].compact.size).to eq(2)
        expect(global_variable_read_node[:fields].fetch(:name)).to eq(:$g)
        expect(global_variable_read_node[:fields].fetch(:type)).to eq(:Int32?)
        expect(populated_blocks(global_variable_read_node)).to be_empty

        expect(assignment[:kind]).to eq(:write)
        expect(assignment[:line]).to eql(9)
        expect(assignment[:fields].compact).to be_empty
        expect(populated_blocks(assignment).keys).to contain_exactly(:target, :value)
        expect(assignment[:blocks][:target][:reachable]).to be_nil
        expect(children(assignment, :target).size).to eq(1)

        expect(global_variable_target_node[:kind]).to eq(:global_variable_target)
        expect(global_variable_target_node[:line]).to eql(9)
        expect(global_variable_target_node[:fields].compact.size).to eq(2)
        expect(global_variable_target_node[:fields].fetch(:name)).to eq(:$g)
        expect(global_variable_target_node[:fields].fetch(:type)).to eq(:Int32?)
        expect(populated_blocks(global_variable_target_node)).to be_empty
        expect(assignment[:blocks][:value][:reachable]).to be_nil
        expect(children(assignment, :value).size).to eq(1)

        expect(integer_node[:kind]).to eq(:integer)
        expect(integer_node[:line]).to eql(9)
        expect(integer_node[:fields].compact.size).to eq(1)
        expect(integer_node[:fields].fetch(:value)).to eql(1)
        expect(populated_blocks(integer_node)).to be_empty

        expect(write_w[:kind]).to eq(:write)
        expect(write_w[:line]).to eql(10)
        expect(write_w[:fields].compact).to be_empty
        expect(populated_blocks(write_w).keys).to contain_exactly(:target, :value)
        expect(write_w[:blocks][:target][:reachable]).to be_nil
        expect(children(write_w, :target).size).to eq(1)

        expect(local_variable_target_node[:kind]).to eq(:local_variable_target)
        expect(local_variable_target_node[:line]).to eql(10)
        expect(local_variable_target_node[:fields].compact.size).to eq(1)
        expect(local_variable_target_node[:fields].fetch(:variable)).to eql(w_definition.fetch(:id))
        expect(populated_blocks(local_variable_target_node)).to be_empty
        expect(write_w[:blocks][:value][:reachable]).to be_nil
        expect(children(write_w, :value).size).to eq(1)

        expect(call_node[:kind]).to eq(:call)
        expect(call_node[:line]).to eql(10)
        expect(call_node[:fields].compact.size).to eq(6)
        expect(call_node[:fields].fetch(:name)).to eq(:read_g)
        expect(call_node[:fields].fetch(:safe_navigation)).to be(false)
        expect(call_node[:fields].fetch(:forwarding)).to be(false)
        expect(call_node[:fields].fetch(:attribute_write)).to be(false)
        expect(call_node[:fields].fetch(:callee)).to eql(read_g_method.fetch(:id))
        expect(call_node[:fields].fetch(:type)).to eq(:Int32?)
        expect(populated_blocks(call_node)).to be_empty

        expect(assignment2[:kind]).to eq(:write)
        expect(assignment2[:line]).to eql(11)
        expect(assignment2[:fields].compact).to be_empty
        expect(populated_blocks(assignment2).keys).to contain_exactly(:target, :value)
        expect(assignment2[:blocks][:target][:reachable]).to be_nil
        expect(children(assignment2, :target).size).to eq(1)

        expect(global_variable_target_node2[:kind]).to eq(:global_variable_target)
        expect(global_variable_target_node2[:line]).to eql(11)
        expect(global_variable_target_node2[:fields].compact.size).to eq(2)
        expect(global_variable_target_node2[:fields].fetch(:name)).to eq(:$h)
        expect(global_variable_target_node2[:fields].fetch(:type)).to eq(:Int32?)
        expect(populated_blocks(global_variable_target_node2)).to be_empty
        expect(assignment2[:blocks][:value][:reachable]).to be_nil
        expect(children(assignment2, :value).size).to eq(1)

        expect(integer_node2[:kind]).to eq(:integer)
        expect(integer_node2[:line]).to eql(11)
        expect(integer_node2[:fields].compact.size).to eq(1)
        expect(integer_node2[:fields].fetch(:value)).to eql(2)
        expect(populated_blocks(integer_node2)).to be_empty

        expect(assignment3[:kind]).to eq(:write)
        expect(assignment3[:line]).to eql(12)
        expect(assignment3[:fields].compact).to be_empty
        expect(populated_blocks(assignment3).keys).to contain_exactly(:target, :value)
        expect(assignment3[:blocks][:target][:reachable]).to be_nil
        expect(children(assignment3, :target).size).to eq(1)

        expect(global_variable_target_node3[:kind]).to eq(:global_variable_target)
        expect(global_variable_target_node3[:line]).to eql(12)
        expect(global_variable_target_node3[:fields].compact.size).to eq(2)
        expect(global_variable_target_node3[:fields].fetch(:name)).to eq(:$h)
        expect(global_variable_target_node3[:fields].fetch(:type)).to eq(:Int32?)
        expect(populated_blocks(global_variable_target_node3)).to be_empty
        expect(children(assignment3, :value).size).to eq(1)

        expect(operator_call[:kind]).to eq(:call)
        expect(operator_call[:line]).to eql(12)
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

        expect(global_variable_read_node2[:kind]).to eq(:global_variable_read)
        expect(global_variable_read_node2[:line]).to eql(12)
        expect(global_variable_read_node2[:fields].compact.size).to eq(2)
        expect(global_variable_read_node2[:fields].fetch(:name)).to eq(:$h)
        expect(global_variable_read_node2[:fields].fetch(:type)).to eq(:Int32?)
        expect(populated_blocks(global_variable_read_node2)).to be_empty
        expect(operator_call[:blocks][:arguments][:reachable]).to be_nil
        expect(children(operator_call, :arguments).size).to eq(1)

        expect(argument_node[:kind]).to eq(:argument)
        expect(argument_node[:line]).to eql(12)
        expect(argument_node[:fields].compact.size).to eq(1)
        expect(argument_node[:fields].fetch(:parameter)).to eql(o_definition.fetch(:id))
        expect(populated_blocks(argument_node).keys).to contain_exactly(:value)
        expect(argument_node[:blocks][:value][:reachable]).to be_nil
        expect(children(argument_node, :value).size).to eq(1)

        expect(integer_node3[:kind]).to eq(:integer)
        expect(integer_node3[:line]).to eql(12)
        expect(integer_node3[:fields].compact.size).to eq(1)
        expect(integer_node3[:fields].fetch(:value)).to eql(1)
        expect(populated_blocks(integer_node3)).to be_empty

        expect(or_node[:kind]).to eq(:or)
        expect(or_node[:line]).to eql(13)
        expect(or_node[:fields].compact.size).to eq(1)
        expect(or_node[:fields].fetch(:type)).to eq(:Float)
        expect(populated_blocks(or_node).keys).to contain_exactly(:left, :right)
        expect(or_node[:blocks][:left][:reachable]).to be_nil
        expect(children(or_node, :left).size).to eq(1)

        expect(global_variable_read_node3[:kind]).to eq(:global_variable_read)
        expect(global_variable_read_node3[:line]).to eql(13)
        expect(global_variable_read_node3[:fields].compact.size).to eq(2)
        expect(global_variable_read_node3[:fields].fetch(:name)).to eq(:$k)
        expect(global_variable_read_node3[:fields].fetch(:type)).to eq(:Float?)
        expect(populated_blocks(global_variable_read_node3)).to be_empty
        expect(or_node[:blocks][:right][:reachable]).to be(true)
        expect(children(or_node, :right).size).to eq(1)

        expect(write_node[:kind]).to eq(:write)
        expect(write_node[:line]).to eql(13)
        expect(write_node[:fields].compact).to be_empty
        expect(populated_blocks(write_node).keys).to contain_exactly(:target, :value)
        expect(write_node[:blocks][:target][:reachable]).to be_nil
        expect(children(write_node, :target).size).to eq(1)

        expect(global_variable_target_node4[:kind]).to eq(:global_variable_target)
        expect(global_variable_target_node4[:line]).to eql(13)
        expect(global_variable_target_node4[:fields].compact.size).to eq(2)
        expect(global_variable_target_node4[:fields].fetch(:name)).to eq(:$k)
        expect(global_variable_target_node4[:fields].fetch(:type)).to eq(:Float?)
        expect(populated_blocks(global_variable_target_node4)).to be_empty
        expect(write_node[:blocks][:value][:reachable]).to be_nil
        expect(children(write_node, :value).size).to eq(1)

        expect(float_node[:kind]).to eq(:float)
        expect(float_node[:line]).to eql(13)
        expect(float_node[:fields].compact.size).to eq(1)
        expect(float_node[:fields].fetch(:value)).to eq("1.5")
        expect(populated_blocks(float_node)).to be_empty
      end
    end

    context "with a class variable of a class that a child class assigns and reads" do
      let(:source) { <<~RUBY }
        #{prelude}class Foo
          @@a = 1
          def self.a = @@a
        end
        class Bar < Foo
          def self.set(v) = (@@a = v)
          def self.b = @@a
          def self.own = (@@b = 2)
        end
        Bar.set(3)
        v = Foo.a
        w = Bar.b
        Bar.own
      RUBY

      let(:foo_class) { statements.fetch(2) }
      let(:foo_class_scope) { children(foo_class, :body).fetch(0) }
      let(:a_method) { children(foo_class_scope, :body).fetch(1) }
      let(:a_method_scope) { children(a_method, :body).fetch(0) }
      let(:return_value) { children(a_method_scope, :variables).fetch(1) }
      let(:self_definition2) { children(foo_class_scope, :variables).fetch(0) }
      let(:bar_class) { statements.fetch(3) }
      let(:bar_class_scope) { children(bar_class, :body).fetch(0) }
      let(:set_method) { children(bar_class_scope, :body).fetch(0) }
      let(:set_method_scope) { children(set_method, :body).fetch(0) }
      let(:return_value2) { children(set_method_scope, :variables).fetch(2) }
      let(:self_definition3) { children(bar_class_scope, :variables).fetch(0) }
      let(:v_definition) { children(set_method_scope, :variables).fetch(1) }
      let(:b_method) { children(bar_class_scope, :body).fetch(1) }
      let(:b_method_scope) { children(b_method, :body).fetch(0) }
      let(:return_value3) { children(b_method_scope, :variables).fetch(1) }
      let(:own_method) { children(bar_class_scope, :body).fetch(2) }
      let(:own_method_scope) { children(own_method, :body).fetch(0) }
      let(:return_value4) { children(own_method_scope, :variables).fetch(1) }
      let(:v_definition2) { variable_definitions.fetch(1) }
      let(:w_definition) { variable_definitions.fetch(2) }
      let(:assignment) { children(foo_class_scope, :body).fetch(0) }
      let(:set_call) { statements.fetch(4) }
      let(:write_v) { statements.fetch(5) }
      let(:write_w) { statements.fetch(6) }
      let(:own_call) { statements.fetch(7) }
      let(:constant_read_node) { children(foo_class, :constant_path).fetch(0) }
      let(:class_variable_target_node) { children(assignment, :target).fetch(0) }
      let(:integer_node) { children(assignment, :value).fetch(0) }
      let(:local_variable_read_node) { children(a_method, :receiver).fetch(0) }
      let(:variable_definition_node) { children(a_method_scope, :variables).fetch(0) }
      let(:class_variable_read_node) { children(a_method_scope, :body).fetch(0) }
      let(:constant_read_node2) { children(bar_class, :constant_path).fetch(0) }
      let(:local_variable_read_node2) { children(set_method, :receiver).fetch(0) }
      let(:parameter_node) { children(set_method, :positional_parameters).fetch(0) }
      let(:variable_definition_node2) { children(set_method_scope, :variables).fetch(0) }
      let(:write_node) { children(set_method_scope, :body).fetch(0) }
      let(:class_variable_target_node2) { children(write_node, :target).fetch(0) }
      let(:local_variable_read_node3) { children(write_node, :value).fetch(0) }
      let(:local_variable_read_node4) { children(b_method, :receiver).fetch(0) }
      let(:variable_definition_node3) { children(b_method_scope, :variables).fetch(0) }
      let(:class_variable_read_node2) { children(b_method_scope, :body).fetch(0) }
      let(:local_variable_read_node5) { children(own_method, :receiver).fetch(0) }
      let(:variable_definition_node4) { children(own_method_scope, :variables).fetch(0) }
      let(:write_node2) { children(own_method_scope, :body).fetch(0) }
      let(:class_variable_target_node3) { children(write_node2, :target).fetch(0) }
      let(:integer_node2) { children(write_node2, :value).fetch(0) }
      let(:constant_read_node3) { children(set_call, :receiver).fetch(0) }
      let(:argument_node) { children(set_call, :arguments).fetch(0) }
      let(:integer_node3) { children(argument_node, :value).fetch(0) }
      let(:local_variable_target_node) { children(write_v, :target).fetch(0) }
      let(:call_node) { children(write_v, :value).fetch(0) }
      let(:constant_read_node4) { children(call_node, :receiver).fetch(0) }
      let(:local_variable_target_node2) { children(write_w, :target).fetch(0) }
      let(:call_node2) { children(write_w, :value).fetch(0) }
      let(:constant_read_node5) { children(call_node2, :receiver).fetch(0) }
      let(:constant_read_node6) { children(own_call, :receiver).fetch(0) }

      it do # rubocop:disable Metrics/BlockLength
        expect(variable_definitions.size).to eq(3)

        expect(self_definition[:kind]).to eq(:variable_definition)
        expect(self_definition[:line]).to be_nil
        expect(self_definition[:fields].compact.size).to eq(2)
        expect(self_definition[:fields].fetch(:name)).to eq(:self)
        expect(self_definition[:fields].fetch(:type)).to eq(:Object)
        expect(populated_blocks(self_definition)).to be_empty

        expect(v_definition2[:kind]).to eq(:variable_definition)
        expect(v_definition2[:line]).to be_nil
        expect(v_definition2[:fields].compact.size).to eq(2)
        expect(v_definition2[:fields].fetch(:name)).to eq(:v)
        expect(v_definition2[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(v_definition2)).to be_empty

        expect(w_definition[:kind]).to eq(:variable_definition)
        expect(w_definition[:line]).to be_nil
        expect(w_definition[:fields].compact.size).to eq(2)
        expect(w_definition[:fields].fetch(:name)).to eq(:w)
        expect(w_definition[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(w_definition)).to be_empty
        expect(statements.drop(2).size).to eq(6)

        expect(foo_class[:kind]).to eq(:class)
        expect(foo_class[:line]).to eql(5)
        expect(foo_class[:fields].compact.size).to eq(1)
        expect(foo_class[:fields].fetch(:ancestors)).to eq(%i[Foo Object BasicObject])
        expect(populated_blocks(foo_class).keys).to contain_exactly(:constant_path, :body)
        expect(foo_class[:blocks][:constant_path][:reachable]).to be_nil
        expect(children(foo_class, :constant_path).size).to eq(1)

        expect(constant_read_node[:kind]).to eq(:constant_read)
        expect(constant_read_node[:line]).to eql(5)
        expect(constant_read_node[:fields].compact.size).to eq(2)
        expect(constant_read_node[:fields].fetch(:name)).to eq(:Foo)
        expect(constant_read_node[:fields].fetch(:qualified)).to be(false)
        expect(populated_blocks(constant_read_node)).to be_empty
        expect(children(foo_class, :body).size).to eq(1)

        expect(foo_class_scope[:kind]).to eq(:scope)
        expect(foo_class_scope[:line]).to eql(5)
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
        expect(children(foo_class_scope, :body).size).to eq(2)

        expect(assignment[:kind]).to eq(:write)
        expect(assignment[:line]).to eql(6)
        expect(assignment[:fields].compact).to be_empty
        expect(populated_blocks(assignment).keys).to contain_exactly(:target, :value)
        expect(assignment[:blocks][:target][:reachable]).to be_nil
        expect(children(assignment, :target).size).to eq(1)

        expect(class_variable_target_node[:kind]).to eq(:class_variable_target)
        expect(class_variable_target_node[:line]).to eql(6)
        expect(class_variable_target_node[:fields].compact.size).to eq(3)
        expect(class_variable_target_node[:fields].fetch(:name)).to eq(:@@a)
        expect(class_variable_target_node[:fields].fetch(:type)).to eq(:Int32)
        expect(class_variable_target_node[:fields].fetch(:owners)).to match([:Foo])
        expect(populated_blocks(class_variable_target_node)).to be_empty
        expect(assignment[:blocks][:value][:reachable]).to be_nil
        expect(children(assignment, :value).size).to eq(1)

        expect(integer_node[:kind]).to eq(:integer)
        expect(integer_node[:line]).to eql(6)
        expect(integer_node[:fields].compact.size).to eq(1)
        expect(integer_node[:fields].fetch(:value)).to eql(1)
        expect(populated_blocks(integer_node)).to be_empty

        expect(a_method[:kind]).to eq(:method_definition)
        expect(a_method[:line]).to eql(7)
        expect(a_method[:fields].compact.size).to eq(4)
        expect(a_method[:fields].fetch(:name)).to eq(:a)
        expect(a_method[:fields].fetch(:kind)).to eq(:def)
        expect(a_method[:fields].fetch(:forwarding)).to be(false)
        expect(a_method[:fields].fetch(:return_variable)).to eql(return_value.fetch(:id))
        expect(populated_blocks(a_method).keys).to contain_exactly(:receiver, :body)
        expect(a_method[:blocks][:receiver][:reachable]).to be_nil
        expect(children(a_method, :receiver).size).to eq(1)

        expect(local_variable_read_node[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node[:line]).to eql(7)
        expect(local_variable_read_node[:fields].compact.size).to eq(1)
        expect(local_variable_read_node[:fields].fetch(:variable)).to eql(self_definition2.fetch(:id))
        expect(populated_blocks(local_variable_read_node)).to be_empty
        expect(a_method[:blocks][:body][:reachable]).to be_nil
        expect(children(a_method, :body).size).to eq(1)

        expect(a_method_scope[:kind]).to eq(:scope)
        expect(a_method_scope[:line]).to eql(7)
        expect(a_method_scope[:fields].compact).to be_empty
        expect(populated_blocks(a_method_scope).keys).to contain_exactly(:variables, :body)
        expect(a_method_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(a_method_scope, :variables).size).to eq(2)

        expect(variable_definition_node[:kind]).to eq(:variable_definition)
        expect(variable_definition_node[:line]).to be_nil
        expect(variable_definition_node[:fields].compact.size).to eq(2)
        expect(variable_definition_node[:fields].fetch(:name)).to eq(:self)
        expect(variable_definition_node[:fields].fetch(:type)).to eq(:"#<Class:Foo>")
        expect(populated_blocks(variable_definition_node)).to be_empty

        expect(return_value[:kind]).to eq(:variable_definition)
        expect(return_value[:line]).to be_nil
        expect(return_value[:fields].compact.size).to eq(1)
        expect(return_value[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(return_value)).to be_empty
        expect(a_method_scope[:blocks][:body][:reachable]).to be_nil
        expect(children(a_method_scope, :body).size).to eq(1)

        expect(class_variable_read_node[:kind]).to eq(:class_variable_read)
        expect(class_variable_read_node[:line]).to eql(7)
        expect(class_variable_read_node[:fields].compact.size).to eq(3)
        expect(class_variable_read_node[:fields].fetch(:name)).to eq(:@@a)
        expect(class_variable_read_node[:fields].fetch(:type)).to eq(:Int32)
        expect(class_variable_read_node[:fields].fetch(:owners)).to match([:Foo])
        expect(populated_blocks(class_variable_read_node)).to be_empty

        expect(bar_class[:kind]).to eq(:class)
        expect(bar_class[:line]).to eql(9)
        expect(bar_class[:fields].compact.size).to eq(1)
        expect(bar_class[:fields].fetch(:ancestors)).to eq(%i[Bar Foo Object BasicObject])
        expect(populated_blocks(bar_class).keys).to contain_exactly(:constant_path, :body)
        expect(bar_class[:blocks][:constant_path][:reachable]).to be_nil
        expect(children(bar_class, :constant_path).size).to eq(1)

        expect(constant_read_node2[:kind]).to eq(:constant_read)
        expect(constant_read_node2[:line]).to eql(9)
        expect(constant_read_node2[:fields].compact.size).to eq(2)
        expect(constant_read_node2[:fields].fetch(:name)).to eq(:Bar)
        expect(constant_read_node2[:fields].fetch(:qualified)).to be(false)
        expect(populated_blocks(constant_read_node2)).to be_empty
        expect(children(bar_class, :body).size).to eq(1)

        expect(bar_class_scope[:kind]).to eq(:scope)
        expect(bar_class_scope[:line]).to eql(9)
        expect(bar_class_scope[:fields].compact).to be_empty
        expect(populated_blocks(bar_class_scope).keys).to contain_exactly(:variables, :body)
        expect(bar_class_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(bar_class_scope, :variables).size).to eq(1)

        expect(self_definition3[:kind]).to eq(:variable_definition)
        expect(self_definition3[:line]).to be_nil
        expect(self_definition3[:fields].compact.size).to eq(2)
        expect(self_definition3[:fields].fetch(:name)).to eq(:self)
        expect(self_definition3[:fields].fetch(:type)).to eq(:"#<Class:Bar>")
        expect(populated_blocks(self_definition3)).to be_empty
        expect(children(bar_class_scope, :body).size).to eq(3)

        expect(set_method[:kind]).to eq(:method_definition)
        expect(set_method[:line]).to eql(10)
        expect(set_method[:fields].compact.size).to eq(4)
        expect(set_method[:fields].fetch(:name)).to eq(:set)
        expect(set_method[:fields].fetch(:kind)).to eq(:def)
        expect(set_method[:fields].fetch(:forwarding)).to be(false)
        expect(set_method[:fields].fetch(:return_variable)).to eql(return_value2.fetch(:id))
        expect(populated_blocks(set_method).keys).to contain_exactly(:receiver, :positional_parameters, :body)
        expect(set_method[:blocks][:receiver][:reachable]).to be_nil
        expect(children(set_method, :receiver).size).to eq(1)

        expect(local_variable_read_node2[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node2[:line]).to eql(10)
        expect(local_variable_read_node2[:fields].compact.size).to eq(1)
        expect(local_variable_read_node2[:fields].fetch(:variable)).to eql(self_definition3.fetch(:id))
        expect(populated_blocks(local_variable_read_node2)).to be_empty
        expect(set_method[:blocks][:positional_parameters][:reachable]).to be_nil
        expect(children(set_method, :positional_parameters).size).to eq(1)

        expect(parameter_node[:kind]).to eq(:parameter)
        expect(parameter_node[:line]).to eql(10)
        expect(parameter_node[:fields].compact.size).to eq(1)
        expect(parameter_node[:fields].fetch(:variable)).to eql(v_definition.fetch(:id))
        expect(populated_blocks(parameter_node)).to be_empty
        expect(children(set_method, :body).size).to eq(1)

        expect(set_method_scope[:kind]).to eq(:scope)
        expect(set_method_scope[:line]).to eql(10)
        expect(set_method_scope[:fields].compact).to be_empty
        expect(populated_blocks(set_method_scope).keys).to contain_exactly(:variables, :body)
        expect(set_method_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(set_method_scope, :variables).size).to eq(3)

        expect(variable_definition_node2[:kind]).to eq(:variable_definition)
        expect(variable_definition_node2[:line]).to be_nil
        expect(variable_definition_node2[:fields].compact.size).to eq(2)
        expect(variable_definition_node2[:fields].fetch(:name)).to eq(:self)
        expect(variable_definition_node2[:fields].fetch(:type)).to eq(:"#<Class:Bar>")
        expect(populated_blocks(variable_definition_node2)).to be_empty

        expect(v_definition[:kind]).to eq(:variable_definition)
        expect(v_definition[:line]).to be_nil
        expect(v_definition[:fields].compact.size).to eq(2)
        expect(v_definition[:fields].fetch(:name)).to eq(:v)
        expect(v_definition[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(v_definition)).to be_empty

        expect(return_value2[:kind]).to eq(:variable_definition)
        expect(return_value2[:line]).to be_nil
        expect(return_value2[:fields].compact.size).to eq(1)
        expect(return_value2[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(return_value2)).to be_empty
        expect(set_method_scope[:blocks][:body][:reachable]).to be_nil
        expect(children(set_method_scope, :body).size).to eq(1)

        expect(write_node[:kind]).to eq(:write)
        expect(write_node[:line]).to eql(10)
        expect(write_node[:fields].compact).to be_empty
        expect(populated_blocks(write_node).keys).to contain_exactly(:target, :value)
        expect(write_node[:blocks][:target][:reachable]).to be_nil
        expect(children(write_node, :target).size).to eq(1)

        expect(class_variable_target_node2[:kind]).to eq(:class_variable_target)
        expect(class_variable_target_node2[:line]).to eql(10)
        expect(class_variable_target_node2[:fields].compact.size).to eq(3)
        expect(class_variable_target_node2[:fields].fetch(:name)).to eq(:@@a)
        expect(class_variable_target_node2[:fields].fetch(:type)).to eq(:Int32)
        expect(class_variable_target_node2[:fields].fetch(:owners)).to match(%i[Bar Foo])
        expect(populated_blocks(class_variable_target_node2)).to be_empty
        expect(write_node[:blocks][:value][:reachable]).to be_nil
        expect(children(write_node, :value).size).to eq(1)

        expect(local_variable_read_node3[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node3[:line]).to eql(10)
        expect(local_variable_read_node3[:fields].compact.size).to eq(2)
        expect(local_variable_read_node3[:fields].fetch(:variable)).to eql(v_definition.fetch(:id))
        expect(local_variable_read_node3[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(local_variable_read_node3)).to be_empty

        expect(b_method[:kind]).to eq(:method_definition)
        expect(b_method[:line]).to eql(11)
        expect(b_method[:fields].compact.size).to eq(4)
        expect(b_method[:fields].fetch(:name)).to eq(:b)
        expect(b_method[:fields].fetch(:kind)).to eq(:def)
        expect(b_method[:fields].fetch(:forwarding)).to be(false)
        expect(b_method[:fields].fetch(:return_variable)).to eql(return_value3.fetch(:id))
        expect(populated_blocks(b_method).keys).to contain_exactly(:receiver, :body)
        expect(b_method[:blocks][:receiver][:reachable]).to be_nil
        expect(children(b_method, :receiver).size).to eq(1)

        expect(local_variable_read_node4[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node4[:line]).to eql(11)
        expect(local_variable_read_node4[:fields].compact.size).to eq(1)
        expect(local_variable_read_node4[:fields].fetch(:variable)).to eql(self_definition3.fetch(:id))
        expect(populated_blocks(local_variable_read_node4)).to be_empty
        expect(b_method[:blocks][:body][:reachable]).to be_nil
        expect(children(b_method, :body).size).to eq(1)

        expect(b_method_scope[:kind]).to eq(:scope)
        expect(b_method_scope[:line]).to eql(11)
        expect(b_method_scope[:fields].compact).to be_empty
        expect(populated_blocks(b_method_scope).keys).to contain_exactly(:variables, :body)
        expect(b_method_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(b_method_scope, :variables).size).to eq(2)

        expect(variable_definition_node3[:kind]).to eq(:variable_definition)
        expect(variable_definition_node3[:line]).to be_nil
        expect(variable_definition_node3[:fields].compact.size).to eq(2)
        expect(variable_definition_node3[:fields].fetch(:name)).to eq(:self)
        expect(variable_definition_node3[:fields].fetch(:type)).to eq(:"#<Class:Bar>")
        expect(populated_blocks(variable_definition_node3)).to be_empty

        expect(return_value3[:kind]).to eq(:variable_definition)
        expect(return_value3[:line]).to be_nil
        expect(return_value3[:fields].compact.size).to eq(1)
        expect(return_value3[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(return_value3)).to be_empty
        expect(b_method_scope[:blocks][:body][:reachable]).to be_nil
        expect(children(b_method_scope, :body).size).to eq(1)

        expect(class_variable_read_node2[:kind]).to eq(:class_variable_read)
        expect(class_variable_read_node2[:line]).to eql(11)
        expect(class_variable_read_node2[:fields].compact.size).to eq(3)
        expect(class_variable_read_node2[:fields].fetch(:name)).to eq(:@@a)
        expect(class_variable_read_node2[:fields].fetch(:type)).to eq(:Int32)
        expect(class_variable_read_node2[:fields].fetch(:owners)).to match(%i[Bar Foo])
        expect(populated_blocks(class_variable_read_node2)).to be_empty

        expect(own_method[:kind]).to eq(:method_definition)
        expect(own_method[:line]).to eql(12)
        expect(own_method[:fields].compact.size).to eq(4)
        expect(own_method[:fields].fetch(:name)).to eq(:own)
        expect(own_method[:fields].fetch(:kind)).to eq(:def)
        expect(own_method[:fields].fetch(:forwarding)).to be(false)
        expect(own_method[:fields].fetch(:return_variable)).to eql(return_value4.fetch(:id))
        expect(populated_blocks(own_method).keys).to contain_exactly(:receiver, :body)
        expect(own_method[:blocks][:receiver][:reachable]).to be_nil
        expect(children(own_method, :receiver).size).to eq(1)

        expect(local_variable_read_node5[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node5[:line]).to eql(12)
        expect(local_variable_read_node5[:fields].compact.size).to eq(1)
        expect(local_variable_read_node5[:fields].fetch(:variable)).to eql(self_definition3.fetch(:id))
        expect(populated_blocks(local_variable_read_node5)).to be_empty
        expect(own_method[:blocks][:body][:reachable]).to be_nil
        expect(children(own_method, :body).size).to eq(1)

        expect(own_method_scope[:kind]).to eq(:scope)
        expect(own_method_scope[:line]).to eql(12)
        expect(own_method_scope[:fields].compact).to be_empty
        expect(populated_blocks(own_method_scope).keys).to contain_exactly(:variables, :body)
        expect(own_method_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(own_method_scope, :variables).size).to eq(2)

        expect(variable_definition_node4[:kind]).to eq(:variable_definition)
        expect(variable_definition_node4[:line]).to be_nil
        expect(variable_definition_node4[:fields].compact.size).to eq(2)
        expect(variable_definition_node4[:fields].fetch(:name)).to eq(:self)
        expect(variable_definition_node4[:fields].fetch(:type)).to eq(:"#<Class:Bar>")
        expect(populated_blocks(variable_definition_node4)).to be_empty

        expect(return_value4[:kind]).to eq(:variable_definition)
        expect(return_value4[:line]).to be_nil
        expect(return_value4[:fields].compact.size).to eq(1)
        expect(return_value4[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(return_value4)).to be_empty
        expect(own_method_scope[:blocks][:body][:reachable]).to be_nil
        expect(children(own_method_scope, :body).size).to eq(1)

        expect(write_node2[:kind]).to eq(:write)
        expect(write_node2[:line]).to eql(12)
        expect(write_node2[:fields].compact).to be_empty
        expect(populated_blocks(write_node2).keys).to contain_exactly(:target, :value)
        expect(write_node2[:blocks][:target][:reachable]).to be_nil
        expect(children(write_node2, :target).size).to eq(1)

        expect(class_variable_target_node3[:kind]).to eq(:class_variable_target)
        expect(class_variable_target_node3[:line]).to eql(12)
        expect(class_variable_target_node3[:fields].compact.size).to eq(3)
        expect(class_variable_target_node3[:fields].fetch(:name)).to eq(:@@b)
        expect(class_variable_target_node3[:fields].fetch(:type)).to eq(:Int32)
        expect(class_variable_target_node3[:fields].fetch(:owners)).to match([:Bar])
        expect(populated_blocks(class_variable_target_node3)).to be_empty
        expect(write_node2[:blocks][:value][:reachable]).to be_nil
        expect(children(write_node2, :value).size).to eq(1)

        expect(integer_node2[:kind]).to eq(:integer)
        expect(integer_node2[:line]).to eql(12)
        expect(integer_node2[:fields].compact.size).to eq(1)
        expect(integer_node2[:fields].fetch(:value)).to eql(2)
        expect(populated_blocks(integer_node2)).to be_empty

        expect(set_call[:kind]).to eq(:call)
        expect(set_call[:line]).to eql(14)
        expect(set_call[:fields].compact.size).to eq(6)
        expect(set_call[:fields].fetch(:name)).to eq(:set)
        expect(set_call[:fields].fetch(:safe_navigation)).to be(false)
        expect(set_call[:fields].fetch(:forwarding)).to be(false)
        expect(set_call[:fields].fetch(:attribute_write)).to be(false)
        expect(set_call[:fields].fetch(:callee)).to eql(set_method.fetch(:id))
        expect(set_call[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(set_call).keys).to contain_exactly(:receiver, :arguments)
        expect(set_call[:blocks][:receiver][:reachable]).to be_nil
        expect(children(set_call, :receiver).size).to eq(1)

        expect(constant_read_node3[:kind]).to eq(:constant_read)
        expect(constant_read_node3[:line]).to eql(14)
        expect(constant_read_node3[:fields].compact.size).to eq(4)
        expect(constant_read_node3[:fields].fetch(:name)).to eq(:Bar)
        expect(constant_read_node3[:fields].fetch(:qualified)).to be(false)
        expect(constant_read_node3[:fields].fetch(:type)).to eq(:"#<Class:Bar>")
        expect(constant_read_node3[:fields].fetch(:owners)).to match([:Object])
        expect(populated_blocks(constant_read_node3)).to be_empty
        expect(set_call[:blocks][:arguments][:reachable]).to be_nil
        expect(children(set_call, :arguments).size).to eq(1)

        expect(argument_node[:kind]).to eq(:argument)
        expect(argument_node[:line]).to eql(14)
        expect(argument_node[:fields].compact.size).to eq(1)
        expect(argument_node[:fields].fetch(:parameter)).to eql(v_definition.fetch(:id))
        expect(populated_blocks(argument_node).keys).to contain_exactly(:value)
        expect(argument_node[:blocks][:value][:reachable]).to be_nil
        expect(children(argument_node, :value).size).to eq(1)

        expect(integer_node3[:kind]).to eq(:integer)
        expect(integer_node3[:line]).to eql(14)
        expect(integer_node3[:fields].compact.size).to eq(1)
        expect(integer_node3[:fields].fetch(:value)).to eql(3)
        expect(populated_blocks(integer_node3)).to be_empty

        expect(write_v[:kind]).to eq(:write)
        expect(write_v[:line]).to eql(15)
        expect(write_v[:fields].compact).to be_empty
        expect(populated_blocks(write_v).keys).to contain_exactly(:target, :value)
        expect(write_v[:blocks][:target][:reachable]).to be_nil
        expect(children(write_v, :target).size).to eq(1)

        expect(local_variable_target_node[:kind]).to eq(:local_variable_target)
        expect(local_variable_target_node[:line]).to eql(15)
        expect(local_variable_target_node[:fields].compact.size).to eq(1)
        expect(local_variable_target_node[:fields].fetch(:variable)).to eql(v_definition2.fetch(:id))
        expect(populated_blocks(local_variable_target_node)).to be_empty
        expect(children(write_v, :value).size).to eq(1)

        expect(call_node[:kind]).to eq(:call)
        expect(call_node[:line]).to eql(15)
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

        expect(constant_read_node4[:kind]).to eq(:constant_read)
        expect(constant_read_node4[:line]).to eql(15)
        expect(constant_read_node4[:fields].compact.size).to eq(4)
        expect(constant_read_node4[:fields].fetch(:name)).to eq(:Foo)
        expect(constant_read_node4[:fields].fetch(:qualified)).to be(false)
        expect(constant_read_node4[:fields].fetch(:type)).to eq(:"#<Class:Foo>")
        expect(constant_read_node4[:fields].fetch(:owners)).to match([:Object])
        expect(populated_blocks(constant_read_node4)).to be_empty

        expect(write_w[:kind]).to eq(:write)
        expect(write_w[:line]).to eql(16)
        expect(write_w[:fields].compact).to be_empty
        expect(populated_blocks(write_w).keys).to contain_exactly(:target, :value)
        expect(write_w[:blocks][:target][:reachable]).to be_nil
        expect(children(write_w, :target).size).to eq(1)

        expect(local_variable_target_node2[:kind]).to eq(:local_variable_target)
        expect(local_variable_target_node2[:line]).to eql(16)
        expect(local_variable_target_node2[:fields].compact.size).to eq(1)
        expect(local_variable_target_node2[:fields].fetch(:variable)).to eql(w_definition.fetch(:id))
        expect(populated_blocks(local_variable_target_node2)).to be_empty
        expect(children(write_w, :value).size).to eq(1)

        expect(call_node2[:kind]).to eq(:call)
        expect(call_node2[:line]).to eql(16)
        expect(call_node2[:fields].compact.size).to eq(6)
        expect(call_node2[:fields].fetch(:name)).to eq(:b)
        expect(call_node2[:fields].fetch(:safe_navigation)).to be(false)
        expect(call_node2[:fields].fetch(:forwarding)).to be(false)
        expect(call_node2[:fields].fetch(:attribute_write)).to be(false)
        expect(call_node2[:fields].fetch(:callee)).to eql(b_method.fetch(:id))
        expect(call_node2[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(call_node2).keys).to contain_exactly(:receiver)
        expect(call_node2[:blocks][:receiver][:reachable]).to be_nil
        expect(children(call_node2, :receiver).size).to eq(1)

        expect(constant_read_node5[:kind]).to eq(:constant_read)
        expect(constant_read_node5[:line]).to eql(16)
        expect(constant_read_node5[:fields].compact.size).to eq(4)
        expect(constant_read_node5[:fields].fetch(:name)).to eq(:Bar)
        expect(constant_read_node5[:fields].fetch(:qualified)).to be(false)
        expect(constant_read_node5[:fields].fetch(:type)).to eq(:"#<Class:Bar>")
        expect(constant_read_node5[:fields].fetch(:owners)).to match([:Object])
        expect(populated_blocks(constant_read_node5)).to be_empty

        expect(own_call[:kind]).to eq(:call)
        expect(own_call[:line]).to eql(17)
        expect(own_call[:fields].compact.size).to eq(6)
        expect(own_call[:fields].fetch(:name)).to eq(:own)
        expect(own_call[:fields].fetch(:safe_navigation)).to be(false)
        expect(own_call[:fields].fetch(:forwarding)).to be(false)
        expect(own_call[:fields].fetch(:attribute_write)).to be(false)
        expect(own_call[:fields].fetch(:callee)).to eql(own_method.fetch(:id))
        expect(own_call[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(own_call).keys).to contain_exactly(:receiver)
        expect(own_call[:blocks][:receiver][:reachable]).to be_nil
        expect(children(own_call, :receiver).size).to eq(1)

        expect(constant_read_node6[:kind]).to eq(:constant_read)
        expect(constant_read_node6[:line]).to eql(17)
        expect(constant_read_node6[:fields].compact.size).to eq(4)
        expect(constant_read_node6[:fields].fetch(:name)).to eq(:Bar)
        expect(constant_read_node6[:fields].fetch(:qualified)).to be(false)
        expect(constant_read_node6[:fields].fetch(:type)).to eq(:"#<Class:Bar>")
        expect(constant_read_node6[:fields].fetch(:owners)).to match([:Object])
        expect(populated_blocks(constant_read_node6)).to be_empty
      end
    end

    context "with class variables that no class around them assigns, of a nested class and of the top level" do
      let(:source) { <<~RUBY }
        #{prelude}class E
          def self.r = @@u
        end
        class J
          @@j = 1
          class K
            def self.k = @@j
          end
        end
        @@t = 1
        u = E.r
        k = J::K.k
        t = @@t
      RUBY

      let(:e_class) { statements.fetch(2) }
      let(:e_class_scope) { children(e_class, :body).fetch(0) }
      let(:r_method) { children(e_class_scope, :body).fetch(0) }
      let(:r_method_scope) { children(r_method, :body).fetch(0) }
      let(:return_value) { children(r_method_scope, :variables).fetch(1) }
      let(:self_definition2) { children(e_class_scope, :variables).fetch(0) }
      let(:j_class) { statements.fetch(3) }
      let(:j_class_scope) { children(j_class, :body).fetch(0) }
      let(:k_class) { children(j_class_scope, :body).fetch(1) }
      let(:k_class_scope) { children(k_class, :body).fetch(0) }
      let(:k_method) { children(k_class_scope, :body).fetch(0) }
      let(:k_method_scope) { children(k_method, :body).fetch(0) }
      let(:return_value2) { children(k_method_scope, :variables).fetch(1) }
      let(:self_definition3) { children(k_class_scope, :variables).fetch(0) }
      let(:u_definition) { variable_definitions.fetch(1) }
      let(:k_definition) { variable_definitions.fetch(2) }
      let(:t_definition) { variable_definitions.fetch(3) }
      let(:assignment) { children(j_class_scope, :body).fetch(0) }
      let(:assignment2) { statements.fetch(4) }
      let(:write_u) { statements.fetch(5) }
      let(:write_k) { statements.fetch(6) }
      let(:k_call) { children(write_k, :value).fetch(0) }
      let(:write_t) { statements.fetch(7) }
      let(:constant_read_node) { children(e_class, :constant_path).fetch(0) }
      let(:local_variable_read_node) { children(r_method, :receiver).fetch(0) }
      let(:variable_definition_node) { children(r_method_scope, :variables).fetch(0) }
      let(:class_variable_read_node) { children(r_method_scope, :body).fetch(0) }
      let(:constant_read_node2) { children(j_class, :constant_path).fetch(0) }
      let(:variable_definition_node2) { children(j_class_scope, :variables).fetch(0) }
      let(:class_variable_target_node) { children(assignment, :target).fetch(0) }
      let(:integer_node) { children(assignment, :value).fetch(0) }
      let(:constant_read_node3) { children(k_class, :constant_path).fetch(0) }
      let(:local_variable_read_node2) { children(k_method, :receiver).fetch(0) }
      let(:variable_definition_node3) { children(k_method_scope, :variables).fetch(0) }
      let(:class_variable_read_node2) { children(k_method_scope, :body).fetch(0) }
      let(:class_variable_target_node2) { children(assignment2, :target).fetch(0) }
      let(:integer_node2) { children(assignment2, :value).fetch(0) }
      let(:local_variable_target_node) { children(write_u, :target).fetch(0) }
      let(:call_node) { children(write_u, :value).fetch(0) }
      let(:constant_read_node4) { children(call_node, :receiver).fetch(0) }
      let(:local_variable_target_node2) { children(write_k, :target).fetch(0) }
      let(:constant_read_node5) { children(k_call, :receiver).fetch(0) }
      let(:constant_read_node6) { children(constant_read_node5, :receiver).fetch(0) }
      let(:local_variable_target_node3) { children(write_t, :target).fetch(0) }
      let(:class_variable_read_node3) { children(write_t, :value).fetch(0) }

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
        expect(u_definition[:fields].compact.size).to eq(1)
        expect(u_definition[:fields].fetch(:name)).to eq(:u)
        expect(populated_blocks(u_definition)).to be_empty

        expect(k_definition[:kind]).to eq(:variable_definition)
        expect(k_definition[:line]).to be_nil
        expect(k_definition[:fields].compact.size).to eq(1)
        expect(k_definition[:fields].fetch(:name)).to eq(:k)
        expect(populated_blocks(k_definition)).to be_empty

        expect(t_definition[:kind]).to eq(:variable_definition)
        expect(t_definition[:line]).to be_nil
        expect(t_definition[:fields].compact.size).to eq(1)
        expect(t_definition[:fields].fetch(:name)).to eq(:t)
        expect(populated_blocks(t_definition)).to be_empty
        expect(statements.drop(2).size).to eq(6)

        expect(e_class[:kind]).to eq(:class)
        expect(e_class[:line]).to eql(5)
        expect(e_class[:fields].compact.size).to eq(1)
        expect(e_class[:fields].fetch(:ancestors)).to eq(%i[E Object BasicObject])
        expect(populated_blocks(e_class).keys).to contain_exactly(:constant_path, :body)
        expect(e_class[:blocks][:constant_path][:reachable]).to be_nil
        expect(children(e_class, :constant_path).size).to eq(1)

        expect(constant_read_node[:kind]).to eq(:constant_read)
        expect(constant_read_node[:line]).to eql(5)
        expect(constant_read_node[:fields].compact.size).to eq(2)
        expect(constant_read_node[:fields].fetch(:name)).to eq(:E)
        expect(constant_read_node[:fields].fetch(:qualified)).to be(false)
        expect(populated_blocks(constant_read_node)).to be_empty
        expect(children(e_class, :body).size).to eq(1)

        expect(e_class_scope[:kind]).to eq(:scope)
        expect(e_class_scope[:line]).to eql(5)
        expect(e_class_scope[:fields].compact).to be_empty
        expect(populated_blocks(e_class_scope).keys).to contain_exactly(:variables, :body)
        expect(e_class_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(e_class_scope, :variables).size).to eq(1)

        expect(self_definition2[:kind]).to eq(:variable_definition)
        expect(self_definition2[:line]).to be_nil
        expect(self_definition2[:fields].compact.size).to eq(2)
        expect(self_definition2[:fields].fetch(:name)).to eq(:self)
        expect(self_definition2[:fields].fetch(:type)).to eq(:"#<Class:E>")
        expect(populated_blocks(self_definition2)).to be_empty
        expect(children(e_class_scope, :body).size).to eq(1)

        expect(r_method[:kind]).to eq(:method_definition)
        expect(r_method[:line]).to eql(6)
        expect(r_method[:fields].compact.size).to eq(4)
        expect(r_method[:fields].fetch(:name)).to eq(:r)
        expect(r_method[:fields].fetch(:kind)).to eq(:def)
        expect(r_method[:fields].fetch(:forwarding)).to be(false)
        expect(r_method[:fields].fetch(:return_variable)).to eql(return_value.fetch(:id))
        expect(populated_blocks(r_method).keys).to contain_exactly(:receiver, :body)
        expect(r_method[:blocks][:receiver][:reachable]).to be_nil
        expect(children(r_method, :receiver).size).to eq(1)

        expect(local_variable_read_node[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node[:line]).to eql(6)
        expect(local_variable_read_node[:fields].compact.size).to eq(1)
        expect(local_variable_read_node[:fields].fetch(:variable)).to eql(self_definition2.fetch(:id))
        expect(populated_blocks(local_variable_read_node)).to be_empty
        expect(r_method[:blocks][:body][:reachable]).to be_nil
        expect(children(r_method, :body).size).to eq(1)

        expect(r_method_scope[:kind]).to eq(:scope)
        expect(r_method_scope[:line]).to eql(6)
        expect(r_method_scope[:fields].compact).to be_empty
        expect(populated_blocks(r_method_scope).keys).to contain_exactly(:variables, :body)
        expect(r_method_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(r_method_scope, :variables).size).to eq(2)

        expect(variable_definition_node[:kind]).to eq(:variable_definition)
        expect(variable_definition_node[:line]).to be_nil
        expect(variable_definition_node[:fields].compact.size).to eq(2)
        expect(variable_definition_node[:fields].fetch(:name)).to eq(:self)
        expect(variable_definition_node[:fields].fetch(:type)).to eq(:"#<Class:E>")
        expect(populated_blocks(variable_definition_node)).to be_empty

        expect(return_value[:kind]).to eq(:variable_definition)
        expect(return_value[:line]).to be_nil
        expect(return_value[:fields].compact).to be_empty
        expect(populated_blocks(return_value)).to be_empty
        expect(r_method_scope[:blocks][:body][:reachable]).to be_nil
        expect(children(r_method_scope, :body).size).to eq(1)

        expect(class_variable_read_node[:kind]).to eq(:class_variable_read)
        expect(class_variable_read_node[:line]).to eql(6)
        expect(class_variable_read_node[:fields].compact.size).to eq(2)
        expect(class_variable_read_node[:fields].fetch(:name)).to eq(:@@u)
        expect(class_variable_read_node[:fields].fetch(:owners)).to be_empty
        expect(populated_blocks(class_variable_read_node)).to be_empty

        expect(j_class[:kind]).to eq(:class)
        expect(j_class[:line]).to eql(8)
        expect(j_class[:fields].compact.size).to eq(1)
        expect(j_class[:fields].fetch(:ancestors)).to eq(%i[J Object BasicObject])
        expect(populated_blocks(j_class).keys).to contain_exactly(:constant_path, :body)
        expect(j_class[:blocks][:constant_path][:reachable]).to be_nil
        expect(children(j_class, :constant_path).size).to eq(1)

        expect(constant_read_node2[:kind]).to eq(:constant_read)
        expect(constant_read_node2[:line]).to eql(8)
        expect(constant_read_node2[:fields].compact.size).to eq(2)
        expect(constant_read_node2[:fields].fetch(:name)).to eq(:J)
        expect(constant_read_node2[:fields].fetch(:qualified)).to be(false)
        expect(populated_blocks(constant_read_node2)).to be_empty
        expect(children(j_class, :body).size).to eq(1)

        expect(j_class_scope[:kind]).to eq(:scope)
        expect(j_class_scope[:line]).to eql(8)
        expect(j_class_scope[:fields].compact).to be_empty
        expect(populated_blocks(j_class_scope).keys).to contain_exactly(:variables, :body)
        expect(j_class_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(j_class_scope, :variables).size).to eq(1)

        expect(variable_definition_node2[:kind]).to eq(:variable_definition)
        expect(variable_definition_node2[:line]).to be_nil
        expect(variable_definition_node2[:fields].compact.size).to eq(2)
        expect(variable_definition_node2[:fields].fetch(:name)).to eq(:self)
        expect(variable_definition_node2[:fields].fetch(:type)).to eq(:"#<Class:J>")
        expect(populated_blocks(variable_definition_node2)).to be_empty
        expect(children(j_class_scope, :body).size).to eq(2)

        expect(assignment[:kind]).to eq(:write)
        expect(assignment[:line]).to eql(9)
        expect(assignment[:fields].compact).to be_empty
        expect(populated_blocks(assignment).keys).to contain_exactly(:target, :value)
        expect(assignment[:blocks][:target][:reachable]).to be_nil
        expect(children(assignment, :target).size).to eq(1)

        expect(class_variable_target_node[:kind]).to eq(:class_variable_target)
        expect(class_variable_target_node[:line]).to eql(9)
        expect(class_variable_target_node[:fields].compact.size).to eq(3)
        expect(class_variable_target_node[:fields].fetch(:name)).to eq(:@@j)
        expect(class_variable_target_node[:fields].fetch(:type)).to eq(:Int32)
        expect(class_variable_target_node[:fields].fetch(:owners)).to match([:J])
        expect(populated_blocks(class_variable_target_node)).to be_empty
        expect(assignment[:blocks][:value][:reachable]).to be_nil
        expect(children(assignment, :value).size).to eq(1)

        expect(integer_node[:kind]).to eq(:integer)
        expect(integer_node[:line]).to eql(9)
        expect(integer_node[:fields].compact.size).to eq(1)
        expect(integer_node[:fields].fetch(:value)).to eql(1)
        expect(populated_blocks(integer_node)).to be_empty

        expect(k_class[:kind]).to eq(:class)
        expect(k_class[:line]).to eql(10)
        expect(k_class[:fields].compact.size).to eq(1)
        expect(k_class[:fields].fetch(:ancestors)).to eq(%i[J::K Object BasicObject])
        expect(populated_blocks(k_class).keys).to contain_exactly(:constant_path, :body)
        expect(k_class[:blocks][:constant_path][:reachable]).to be_nil
        expect(children(k_class, :constant_path).size).to eq(1)

        expect(constant_read_node3[:kind]).to eq(:constant_read)
        expect(constant_read_node3[:line]).to eql(10)
        expect(constant_read_node3[:fields].compact.size).to eq(2)
        expect(constant_read_node3[:fields].fetch(:name)).to eq(:K)
        expect(constant_read_node3[:fields].fetch(:qualified)).to be(false)
        expect(populated_blocks(constant_read_node3)).to be_empty
        expect(children(k_class, :body).size).to eq(1)

        expect(k_class_scope[:kind]).to eq(:scope)
        expect(k_class_scope[:line]).to eql(10)
        expect(k_class_scope[:fields].compact).to be_empty
        expect(populated_blocks(k_class_scope).keys).to contain_exactly(:variables, :body)
        expect(k_class_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(k_class_scope, :variables).size).to eq(1)

        expect(self_definition3[:kind]).to eq(:variable_definition)
        expect(self_definition3[:line]).to be_nil
        expect(self_definition3[:fields].compact.size).to eq(2)
        expect(self_definition3[:fields].fetch(:name)).to eq(:self)
        expect(self_definition3[:fields].fetch(:type)).to eq(:"#<Class:J::K>")
        expect(populated_blocks(self_definition3)).to be_empty
        expect(children(k_class_scope, :body).size).to eq(1)

        expect(k_method[:kind]).to eq(:method_definition)
        expect(k_method[:line]).to eql(11)
        expect(k_method[:fields].compact.size).to eq(4)
        expect(k_method[:fields].fetch(:name)).to eq(:k)
        expect(k_method[:fields].fetch(:kind)).to eq(:def)
        expect(k_method[:fields].fetch(:forwarding)).to be(false)
        expect(k_method[:fields].fetch(:return_variable)).to eql(return_value2.fetch(:id))
        expect(populated_blocks(k_method).keys).to contain_exactly(:receiver, :body)
        expect(k_method[:blocks][:receiver][:reachable]).to be_nil
        expect(children(k_method, :receiver).size).to eq(1)

        expect(local_variable_read_node2[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node2[:line]).to eql(11)
        expect(local_variable_read_node2[:fields].compact.size).to eq(1)
        expect(local_variable_read_node2[:fields].fetch(:variable)).to eql(self_definition3.fetch(:id))
        expect(populated_blocks(local_variable_read_node2)).to be_empty
        expect(k_method[:blocks][:body][:reachable]).to be_nil
        expect(children(k_method, :body).size).to eq(1)

        expect(k_method_scope[:kind]).to eq(:scope)
        expect(k_method_scope[:line]).to eql(11)
        expect(k_method_scope[:fields].compact).to be_empty
        expect(populated_blocks(k_method_scope).keys).to contain_exactly(:variables, :body)
        expect(k_method_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(k_method_scope, :variables).size).to eq(2)

        expect(variable_definition_node3[:kind]).to eq(:variable_definition)
        expect(variable_definition_node3[:line]).to be_nil
        expect(variable_definition_node3[:fields].compact.size).to eq(2)
        expect(variable_definition_node3[:fields].fetch(:name)).to eq(:self)
        expect(variable_definition_node3[:fields].fetch(:type)).to eq(:"#<Class:J::K>")
        expect(populated_blocks(variable_definition_node3)).to be_empty

        expect(return_value2[:kind]).to eq(:variable_definition)
        expect(return_value2[:line]).to be_nil
        expect(return_value2[:fields].compact).to be_empty
        expect(populated_blocks(return_value2)).to be_empty
        expect(k_method_scope[:blocks][:body][:reachable]).to be_nil
        expect(children(k_method_scope, :body).size).to eq(1)

        expect(class_variable_read_node2[:kind]).to eq(:class_variable_read)
        expect(class_variable_read_node2[:line]).to eql(11)
        expect(class_variable_read_node2[:fields].compact.size).to eq(2)
        expect(class_variable_read_node2[:fields].fetch(:name)).to eq(:@@j)
        expect(class_variable_read_node2[:fields].fetch(:owners)).to be_empty
        expect(populated_blocks(class_variable_read_node2)).to be_empty

        expect(assignment2[:kind]).to eq(:write)
        expect(assignment2[:line]).to eql(14)
        expect(assignment2[:fields].compact).to be_empty
        expect(populated_blocks(assignment2).keys).to contain_exactly(:target, :value)
        expect(assignment2[:blocks][:target][:reachable]).to be_nil
        expect(children(assignment2, :target).size).to eq(1)

        expect(class_variable_target_node2[:kind]).to eq(:class_variable_target)
        expect(class_variable_target_node2[:line]).to eql(14)
        expect(class_variable_target_node2[:fields].compact.size).to eq(2)
        expect(class_variable_target_node2[:fields].fetch(:name)).to eq(:@@t)
        expect(class_variable_target_node2[:fields].fetch(:owners)).to be_empty
        expect(populated_blocks(class_variable_target_node2)).to be_empty
        expect(assignment2[:blocks][:value][:reachable]).to be_nil
        expect(children(assignment2, :value).size).to eq(1)

        expect(integer_node2[:kind]).to eq(:integer)
        expect(integer_node2[:line]).to eql(14)
        expect(integer_node2[:fields].compact.size).to eq(1)
        expect(integer_node2[:fields].fetch(:value)).to eql(1)
        expect(populated_blocks(integer_node2)).to be_empty

        expect(write_u[:kind]).to eq(:write)
        expect(write_u[:line]).to eql(15)
        expect(write_u[:fields].compact).to be_empty
        expect(populated_blocks(write_u).keys).to contain_exactly(:target, :value)
        expect(write_u[:blocks][:target][:reachable]).to be_nil
        expect(children(write_u, :target).size).to eq(1)

        expect(local_variable_target_node[:kind]).to eq(:local_variable_target)
        expect(local_variable_target_node[:line]).to eql(15)
        expect(local_variable_target_node[:fields].compact.size).to eq(1)
        expect(local_variable_target_node[:fields].fetch(:variable)).to eql(u_definition.fetch(:id))
        expect(populated_blocks(local_variable_target_node)).to be_empty
        expect(children(write_u, :value).size).to eq(1)

        expect(call_node[:kind]).to eq(:call)
        expect(call_node[:line]).to eql(15)
        expect(call_node[:fields].compact.size).to eq(5)
        expect(call_node[:fields].fetch(:name)).to eq(:r)
        expect(call_node[:fields].fetch(:safe_navigation)).to be(false)
        expect(call_node[:fields].fetch(:forwarding)).to be(false)
        expect(call_node[:fields].fetch(:attribute_write)).to be(false)
        expect(call_node[:fields].fetch(:callee)).to eql(r_method.fetch(:id))
        expect(populated_blocks(call_node).keys).to contain_exactly(:receiver)
        expect(call_node[:blocks][:receiver][:reachable]).to be_nil
        expect(children(call_node, :receiver).size).to eq(1)

        expect(constant_read_node4[:kind]).to eq(:constant_read)
        expect(constant_read_node4[:line]).to eql(15)
        expect(constant_read_node4[:fields].compact.size).to eq(4)
        expect(constant_read_node4[:fields].fetch(:name)).to eq(:E)
        expect(constant_read_node4[:fields].fetch(:qualified)).to be(false)
        expect(constant_read_node4[:fields].fetch(:type)).to eq(:"#<Class:E>")
        expect(constant_read_node4[:fields].fetch(:owners)).to match([:Object])
        expect(populated_blocks(constant_read_node4)).to be_empty

        expect(write_k[:kind]).to eq(:write)
        expect(write_k[:line]).to eql(16)
        expect(write_k[:fields].compact).to be_empty
        expect(populated_blocks(write_k).keys).to contain_exactly(:target, :value)
        expect(write_k[:blocks][:target][:reachable]).to be_nil
        expect(children(write_k, :target).size).to eq(1)

        expect(local_variable_target_node2[:kind]).to eq(:local_variable_target)
        expect(local_variable_target_node2[:line]).to eql(16)
        expect(local_variable_target_node2[:fields].compact.size).to eq(1)
        expect(local_variable_target_node2[:fields].fetch(:variable)).to eql(k_definition.fetch(:id))
        expect(populated_blocks(local_variable_target_node2)).to be_empty
        expect(children(write_k, :value).size).to eq(1)

        expect(k_call[:kind]).to eq(:call)
        expect(k_call[:line]).to eql(16)
        expect(k_call[:fields].compact.size).to eq(5)
        expect(k_call[:fields].fetch(:name)).to eq(:k)
        expect(k_call[:fields].fetch(:safe_navigation)).to be(false)
        expect(k_call[:fields].fetch(:forwarding)).to be(false)
        expect(k_call[:fields].fetch(:attribute_write)).to be(false)
        expect(k_call[:fields].fetch(:callee)).to eql(k_method.fetch(:id))
        expect(populated_blocks(k_call).keys).to contain_exactly(:receiver)
        expect(k_call[:blocks][:receiver][:reachable]).to be_nil
        expect(children(k_call, :receiver).size).to eq(1)

        expect(constant_read_node5[:kind]).to eq(:constant_read)
        expect(constant_read_node5[:line]).to eql(16)
        expect(constant_read_node5[:fields].compact.size).to eq(4)
        expect(constant_read_node5[:fields].fetch(:name)).to eq(:K)
        expect(constant_read_node5[:fields].fetch(:qualified)).to be(true)
        expect(constant_read_node5[:fields].fetch(:type)).to eq(:"#<Class:J::K>")
        expect(constant_read_node5[:fields].fetch(:owners)).to match([:J])
        expect(populated_blocks(constant_read_node5).keys).to contain_exactly(:receiver)
        expect(constant_read_node5[:blocks][:receiver][:reachable]).to be_nil
        expect(children(constant_read_node5, :receiver).size).to eq(1)

        expect(constant_read_node6[:kind]).to eq(:constant_read)
        expect(constant_read_node6[:line]).to eql(16)
        expect(constant_read_node6[:fields].compact.size).to eq(4)
        expect(constant_read_node6[:fields].fetch(:name)).to eq(:J)
        expect(constant_read_node6[:fields].fetch(:qualified)).to be(false)
        expect(constant_read_node6[:fields].fetch(:type)).to eq(:"#<Class:J>")
        expect(constant_read_node6[:fields].fetch(:owners)).to match([:Object])
        expect(populated_blocks(constant_read_node6)).to be_empty

        expect(write_t[:kind]).to eq(:write)
        expect(write_t[:line]).to eql(17)
        expect(write_t[:fields].compact).to be_empty
        expect(populated_blocks(write_t).keys).to contain_exactly(:target, :value)
        expect(write_t[:blocks][:target][:reachable]).to be_nil
        expect(children(write_t, :target).size).to eq(1)

        expect(local_variable_target_node3[:kind]).to eq(:local_variable_target)
        expect(local_variable_target_node3[:line]).to eql(17)
        expect(local_variable_target_node3[:fields].compact.size).to eq(1)
        expect(local_variable_target_node3[:fields].fetch(:variable)).to eql(t_definition.fetch(:id))
        expect(populated_blocks(local_variable_target_node3)).to be_empty
        expect(write_t[:blocks][:value][:reachable]).to be_nil
        expect(children(write_t, :value).size).to eq(1)

        expect(class_variable_read_node3[:kind]).to eq(:class_variable_read)
        expect(class_variable_read_node3[:line]).to eql(17)
        expect(class_variable_read_node3[:fields].compact.size).to eq(2)
        expect(class_variable_read_node3[:fields].fetch(:name)).to eq(:@@t)
        expect(class_variable_read_node3[:fields].fetch(:owners)).to be_empty
        expect(populated_blocks(class_variable_read_node3)).to be_empty
      end
    end

    context "with or-assignments and and-assignments to class variables of a class and of its child class" do
      let(:source) { <<~RUBY }
        #{prelude}class F
          @@x ||= 1
          def self.inc = (@@x &&= 2)
          def self.y = (@@y &&= 3)
        end
        class G < F
          @@x ||= 4
          @@g ||= 5
          def self.fill = (@@x ||= 6)
        end
        F.inc
        F.y
        G.fill
      RUBY

      let(:f_class) { statements.fetch(2) }
      let(:f_class_scope) { children(f_class, :body).fetch(0) }
      let(:inc_method) { children(f_class_scope, :body).fetch(1) }
      let(:inc_method_scope) { children(inc_method, :body).fetch(0) }
      let(:return_value) { children(inc_method_scope, :variables).fetch(1) }
      let(:self_definition2) { children(f_class_scope, :variables).fetch(0) }
      let(:y_method) { children(f_class_scope, :body).fetch(2) }
      let(:y_method_scope) { children(y_method, :body).fetch(0) }
      let(:return_value2) { children(y_method_scope, :variables).fetch(1) }
      let(:g_class) { statements.fetch(3) }
      let(:g_class_scope) { children(g_class, :body).fetch(0) }
      let(:fill_method) { children(g_class_scope, :body).fetch(2) }
      let(:fill_method_scope) { children(fill_method, :body).fetch(0) }
      let(:return_value3) { children(fill_method_scope, :variables).fetch(1) }
      let(:self_definition3) { children(g_class_scope, :variables).fetch(0) }
      let(:or_write_node) { children(f_class_scope, :body).fetch(0) }
      let(:or_write_node2) { children(g_class_scope, :body).fetch(0) }
      let(:or_write_node3) { children(g_class_scope, :body).fetch(1) }
      let(:inc_call) { statements.fetch(4) }
      let(:y_call) { statements.fetch(5) }
      let(:fill_call) { statements.fetch(6) }
      let(:constant_read_node) { children(f_class, :constant_path).fetch(0) }
      let(:class_variable_target_node) { children(or_write_node, :target).fetch(0) }
      let(:integer_node) { children(or_write_node, :value).fetch(0) }
      let(:local_variable_read_node) { children(inc_method, :receiver).fetch(0) }
      let(:variable_definition_node) { children(inc_method_scope, :variables).fetch(0) }
      let(:and_write_node) { children(inc_method_scope, :body).fetch(0) }
      let(:class_variable_target_node2) { children(and_write_node, :target).fetch(0) }
      let(:integer_node2) { children(and_write_node, :value).fetch(0) }
      let(:local_variable_read_node2) { children(y_method, :receiver).fetch(0) }
      let(:variable_definition_node2) { children(y_method_scope, :variables).fetch(0) }
      let(:and_write_node2) { children(y_method_scope, :body).fetch(0) }
      let(:class_variable_target_node3) { children(and_write_node2, :target).fetch(0) }
      let(:integer_node3) { children(and_write_node2, :value).fetch(0) }
      let(:constant_read_node2) { children(g_class, :constant_path).fetch(0) }
      let(:class_variable_target_node4) { children(or_write_node2, :target).fetch(0) }
      let(:integer_node4) { children(or_write_node2, :value).fetch(0) }
      let(:class_variable_target_node5) { children(or_write_node3, :target).fetch(0) }
      let(:integer_node5) { children(or_write_node3, :value).fetch(0) }
      let(:local_variable_read_node3) { children(fill_method, :receiver).fetch(0) }
      let(:variable_definition_node3) { children(fill_method_scope, :variables).fetch(0) }
      let(:or_write_node4) { children(fill_method_scope, :body).fetch(0) }
      let(:class_variable_target_node6) { children(or_write_node4, :target).fetch(0) }
      let(:integer_node6) { children(or_write_node4, :value).fetch(0) }
      let(:constant_read_node3) { children(inc_call, :receiver).fetch(0) }
      let(:constant_read_node4) { children(y_call, :receiver).fetch(0) }
      let(:constant_read_node5) { children(fill_call, :receiver).fetch(0) }

      it do # rubocop:disable Metrics/BlockLength
        expect(variable_definitions.size).to eq(1)

        expect(self_definition[:kind]).to eq(:variable_definition)
        expect(self_definition[:line]).to be_nil
        expect(self_definition[:fields].compact.size).to eq(2)
        expect(self_definition[:fields].fetch(:name)).to eq(:self)
        expect(self_definition[:fields].fetch(:type)).to eq(:Object)
        expect(populated_blocks(self_definition)).to be_empty
        expect(statements.drop(2).size).to eq(5)

        expect(f_class[:kind]).to eq(:class)
        expect(f_class[:line]).to eql(5)
        expect(f_class[:fields].compact.size).to eq(1)
        expect(f_class[:fields].fetch(:ancestors)).to eq(%i[F Object BasicObject])
        expect(populated_blocks(f_class).keys).to contain_exactly(:constant_path, :body)
        expect(f_class[:blocks][:constant_path][:reachable]).to be_nil
        expect(children(f_class, :constant_path).size).to eq(1)

        expect(constant_read_node[:kind]).to eq(:constant_read)
        expect(constant_read_node[:line]).to eql(5)
        expect(constant_read_node[:fields].compact.size).to eq(2)
        expect(constant_read_node[:fields].fetch(:name)).to eq(:F)
        expect(constant_read_node[:fields].fetch(:qualified)).to be(false)
        expect(populated_blocks(constant_read_node)).to be_empty
        expect(children(f_class, :body).size).to eq(1)

        expect(f_class_scope[:kind]).to eq(:scope)
        expect(f_class_scope[:line]).to eql(5)
        expect(f_class_scope[:fields].compact).to be_empty
        expect(populated_blocks(f_class_scope).keys).to contain_exactly(:variables, :body)
        expect(f_class_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(f_class_scope, :variables).size).to eq(1)

        expect(self_definition2[:kind]).to eq(:variable_definition)
        expect(self_definition2[:line]).to be_nil
        expect(self_definition2[:fields].compact.size).to eq(2)
        expect(self_definition2[:fields].fetch(:name)).to eq(:self)
        expect(self_definition2[:fields].fetch(:type)).to eq(:"#<Class:F>")
        expect(populated_blocks(self_definition2)).to be_empty
        expect(children(f_class_scope, :body).size).to eq(3)

        expect(or_write_node[:kind]).to eq(:or_write)
        expect(or_write_node[:line]).to eql(6)
        expect(or_write_node[:fields].compact.size).to eq(1)
        expect(or_write_node[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(or_write_node).keys).to contain_exactly(:target, :value)
        expect(or_write_node[:blocks][:target][:reachable]).to be_nil
        expect(children(or_write_node, :target).size).to eq(1)

        expect(class_variable_target_node[:kind]).to eq(:class_variable_target)
        expect(class_variable_target_node[:line]).to eql(6)
        expect(class_variable_target_node[:fields].compact.size).to eq(3)
        expect(class_variable_target_node[:fields].fetch(:name)).to eq(:@@x)
        expect(class_variable_target_node[:fields].fetch(:type)).to eq(:Int32)
        expect(class_variable_target_node[:fields].fetch(:owners)).to match([:F])
        expect(populated_blocks(class_variable_target_node)).to be_empty
        expect(or_write_node[:blocks][:value][:reachable]).to be(true)
        expect(children(or_write_node, :value).size).to eq(1)

        expect(integer_node[:kind]).to eq(:integer)
        expect(integer_node[:line]).to eql(6)
        expect(integer_node[:fields].compact.size).to eq(1)
        expect(integer_node[:fields].fetch(:value)).to eql(1)
        expect(populated_blocks(integer_node)).to be_empty

        expect(inc_method[:kind]).to eq(:method_definition)
        expect(inc_method[:line]).to eql(7)
        expect(inc_method[:fields].compact.size).to eq(4)
        expect(inc_method[:fields].fetch(:name)).to eq(:inc)
        expect(inc_method[:fields].fetch(:kind)).to eq(:def)
        expect(inc_method[:fields].fetch(:forwarding)).to be(false)
        expect(inc_method[:fields].fetch(:return_variable)).to eql(return_value.fetch(:id))
        expect(populated_blocks(inc_method).keys).to contain_exactly(:receiver, :body)
        expect(inc_method[:blocks][:receiver][:reachable]).to be_nil
        expect(children(inc_method, :receiver).size).to eq(1)

        expect(local_variable_read_node[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node[:line]).to eql(7)
        expect(local_variable_read_node[:fields].compact.size).to eq(1)
        expect(local_variable_read_node[:fields].fetch(:variable)).to eql(self_definition2.fetch(:id))
        expect(populated_blocks(local_variable_read_node)).to be_empty
        expect(inc_method[:blocks][:body][:reachable]).to be_nil
        expect(children(inc_method, :body).size).to eq(1)

        expect(inc_method_scope[:kind]).to eq(:scope)
        expect(inc_method_scope[:line]).to eql(7)
        expect(inc_method_scope[:fields].compact).to be_empty
        expect(populated_blocks(inc_method_scope).keys).to contain_exactly(:variables, :body)
        expect(inc_method_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(inc_method_scope, :variables).size).to eq(2)

        expect(variable_definition_node[:kind]).to eq(:variable_definition)
        expect(variable_definition_node[:line]).to be_nil
        expect(variable_definition_node[:fields].compact.size).to eq(2)
        expect(variable_definition_node[:fields].fetch(:name)).to eq(:self)
        expect(variable_definition_node[:fields].fetch(:type)).to eq(:"#<Class:F>")
        expect(populated_blocks(variable_definition_node)).to be_empty

        expect(return_value[:kind]).to eq(:variable_definition)
        expect(return_value[:line]).to be_nil
        expect(return_value[:fields].compact.size).to eq(1)
        expect(return_value[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(return_value)).to be_empty
        expect(inc_method_scope[:blocks][:body][:reachable]).to be_nil
        expect(children(inc_method_scope, :body).size).to eq(1)

        expect(and_write_node[:kind]).to eq(:and_write)
        expect(and_write_node[:line]).to eql(7)
        expect(and_write_node[:fields].compact.size).to eq(1)
        expect(and_write_node[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(and_write_node).keys).to contain_exactly(:target, :value)
        expect(and_write_node[:blocks][:target][:reachable]).to be_nil
        expect(children(and_write_node, :target).size).to eq(1)

        expect(class_variable_target_node2[:kind]).to eq(:class_variable_target)
        expect(class_variable_target_node2[:line]).to eql(7)
        expect(class_variable_target_node2[:fields].compact.size).to eq(3)
        expect(class_variable_target_node2[:fields].fetch(:name)).to eq(:@@x)
        expect(class_variable_target_node2[:fields].fetch(:type)).to eq(:Int32)
        expect(class_variable_target_node2[:fields].fetch(:owners)).to match([:F])
        expect(populated_blocks(class_variable_target_node2)).to be_empty
        expect(and_write_node[:blocks][:value][:reachable]).to be(true)
        expect(children(and_write_node, :value).size).to eq(1)

        expect(integer_node2[:kind]).to eq(:integer)
        expect(integer_node2[:line]).to eql(7)
        expect(integer_node2[:fields].compact.size).to eq(1)
        expect(integer_node2[:fields].fetch(:value)).to eql(2)
        expect(populated_blocks(integer_node2)).to be_empty

        expect(y_method[:kind]).to eq(:method_definition)
        expect(y_method[:line]).to eql(8)
        expect(y_method[:fields].compact.size).to eq(4)
        expect(y_method[:fields].fetch(:name)).to eq(:y)
        expect(y_method[:fields].fetch(:kind)).to eq(:def)
        expect(y_method[:fields].fetch(:forwarding)).to be(false)
        expect(y_method[:fields].fetch(:return_variable)).to eql(return_value2.fetch(:id))
        expect(populated_blocks(y_method).keys).to contain_exactly(:receiver, :body)
        expect(y_method[:blocks][:receiver][:reachable]).to be_nil
        expect(children(y_method, :receiver).size).to eq(1)

        expect(local_variable_read_node2[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node2[:line]).to eql(8)
        expect(local_variable_read_node2[:fields].compact.size).to eq(1)
        expect(local_variable_read_node2[:fields].fetch(:variable)).to eql(self_definition2.fetch(:id))
        expect(populated_blocks(local_variable_read_node2)).to be_empty
        expect(y_method[:blocks][:body][:reachable]).to be_nil
        expect(children(y_method, :body).size).to eq(1)

        expect(y_method_scope[:kind]).to eq(:scope)
        expect(y_method_scope[:line]).to eql(8)
        expect(y_method_scope[:fields].compact).to be_empty
        expect(populated_blocks(y_method_scope).keys).to contain_exactly(:variables, :body)
        expect(y_method_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(y_method_scope, :variables).size).to eq(2)

        expect(variable_definition_node2[:kind]).to eq(:variable_definition)
        expect(variable_definition_node2[:line]).to be_nil
        expect(variable_definition_node2[:fields].compact.size).to eq(2)
        expect(variable_definition_node2[:fields].fetch(:name)).to eq(:self)
        expect(variable_definition_node2[:fields].fetch(:type)).to eq(:"#<Class:F>")
        expect(populated_blocks(variable_definition_node2)).to be_empty

        expect(return_value2[:kind]).to eq(:variable_definition)
        expect(return_value2[:line]).to be_nil
        expect(return_value2[:fields].compact.size).to eq(1)
        expect(return_value2[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(return_value2)).to be_empty
        expect(y_method_scope[:blocks][:body][:reachable]).to be_nil
        expect(children(y_method_scope, :body).size).to eq(1)

        expect(and_write_node2[:kind]).to eq(:and_write)
        expect(and_write_node2[:line]).to eql(8)
        expect(and_write_node2[:fields].compact.size).to eq(1)
        expect(and_write_node2[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(and_write_node2).keys).to contain_exactly(:target, :value)
        expect(and_write_node2[:blocks][:target][:reachable]).to be_nil
        expect(children(and_write_node2, :target).size).to eq(1)

        expect(class_variable_target_node3[:kind]).to eq(:class_variable_target)
        expect(class_variable_target_node3[:line]).to eql(8)
        expect(class_variable_target_node3[:fields].compact.size).to eq(2)
        expect(class_variable_target_node3[:fields].fetch(:name)).to eq(:@@y)
        expect(class_variable_target_node3[:fields].fetch(:owners)).to be_empty
        expect(populated_blocks(class_variable_target_node3)).to be_empty
        expect(and_write_node2[:blocks][:value][:reachable]).to be(true)
        expect(children(and_write_node2, :value).size).to eq(1)

        expect(integer_node3[:kind]).to eq(:integer)
        expect(integer_node3[:line]).to eql(8)
        expect(integer_node3[:fields].compact.size).to eq(1)
        expect(integer_node3[:fields].fetch(:value)).to eql(3)
        expect(populated_blocks(integer_node3)).to be_empty

        expect(g_class[:kind]).to eq(:class)
        expect(g_class[:line]).to eql(10)
        expect(g_class[:fields].compact.size).to eq(1)
        expect(g_class[:fields].fetch(:ancestors)).to eq(%i[G F Object BasicObject])
        expect(populated_blocks(g_class).keys).to contain_exactly(:constant_path, :body)
        expect(g_class[:blocks][:constant_path][:reachable]).to be_nil
        expect(children(g_class, :constant_path).size).to eq(1)

        expect(constant_read_node2[:kind]).to eq(:constant_read)
        expect(constant_read_node2[:line]).to eql(10)
        expect(constant_read_node2[:fields].compact.size).to eq(2)
        expect(constant_read_node2[:fields].fetch(:name)).to eq(:G)
        expect(constant_read_node2[:fields].fetch(:qualified)).to be(false)
        expect(populated_blocks(constant_read_node2)).to be_empty
        expect(children(g_class, :body).size).to eq(1)

        expect(g_class_scope[:kind]).to eq(:scope)
        expect(g_class_scope[:line]).to eql(10)
        expect(g_class_scope[:fields].compact).to be_empty
        expect(populated_blocks(g_class_scope).keys).to contain_exactly(:variables, :body)
        expect(g_class_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(g_class_scope, :variables).size).to eq(1)

        expect(self_definition3[:kind]).to eq(:variable_definition)
        expect(self_definition3[:line]).to be_nil
        expect(self_definition3[:fields].compact.size).to eq(2)
        expect(self_definition3[:fields].fetch(:name)).to eq(:self)
        expect(self_definition3[:fields].fetch(:type)).to eq(:"#<Class:G>")
        expect(populated_blocks(self_definition3)).to be_empty
        expect(children(g_class_scope, :body).size).to eq(3)

        expect(or_write_node2[:kind]).to eq(:or_write)
        expect(or_write_node2[:line]).to eql(11)
        expect(or_write_node2[:fields].compact.size).to eq(1)
        expect(or_write_node2[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(or_write_node2).keys).to contain_exactly(:target, :value)
        expect(or_write_node2[:blocks][:target][:reachable]).to be_nil
        expect(children(or_write_node2, :target).size).to eq(1)

        expect(class_variable_target_node4[:kind]).to eq(:class_variable_target)
        expect(class_variable_target_node4[:line]).to eql(11)
        expect(class_variable_target_node4[:fields].compact.size).to eq(3)
        expect(class_variable_target_node4[:fields].fetch(:name)).to eq(:@@x)
        expect(class_variable_target_node4[:fields].fetch(:type)).to eq(:Int32)
        expect(class_variable_target_node4[:fields].fetch(:owners)).to match(%i[G F])
        expect(populated_blocks(class_variable_target_node4)).to be_empty
        expect(or_write_node2[:blocks][:value][:reachable]).to be(true)
        expect(children(or_write_node2, :value).size).to eq(1)

        expect(integer_node4[:kind]).to eq(:integer)
        expect(integer_node4[:line]).to eql(11)
        expect(integer_node4[:fields].compact.size).to eq(1)
        expect(integer_node4[:fields].fetch(:value)).to eql(4)
        expect(populated_blocks(integer_node4)).to be_empty

        expect(or_write_node3[:kind]).to eq(:or_write)
        expect(or_write_node3[:line]).to eql(12)
        expect(or_write_node3[:fields].compact.size).to eq(1)
        expect(or_write_node3[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(or_write_node3).keys).to contain_exactly(:target, :value)
        expect(or_write_node3[:blocks][:target][:reachable]).to be_nil
        expect(children(or_write_node3, :target).size).to eq(1)

        expect(class_variable_target_node5[:kind]).to eq(:class_variable_target)
        expect(class_variable_target_node5[:line]).to eql(12)
        expect(class_variable_target_node5[:fields].compact.size).to eq(3)
        expect(class_variable_target_node5[:fields].fetch(:name)).to eq(:@@g)
        expect(class_variable_target_node5[:fields].fetch(:type)).to eq(:Int32)
        expect(class_variable_target_node5[:fields].fetch(:owners)).to match([:G])
        expect(populated_blocks(class_variable_target_node5)).to be_empty
        expect(or_write_node3[:blocks][:value][:reachable]).to be(true)
        expect(children(or_write_node3, :value).size).to eq(1)

        expect(integer_node5[:kind]).to eq(:integer)
        expect(integer_node5[:line]).to eql(12)
        expect(integer_node5[:fields].compact.size).to eq(1)
        expect(integer_node5[:fields].fetch(:value)).to eql(5)
        expect(populated_blocks(integer_node5)).to be_empty

        expect(fill_method[:kind]).to eq(:method_definition)
        expect(fill_method[:line]).to eql(13)
        expect(fill_method[:fields].compact.size).to eq(4)
        expect(fill_method[:fields].fetch(:name)).to eq(:fill)
        expect(fill_method[:fields].fetch(:kind)).to eq(:def)
        expect(fill_method[:fields].fetch(:forwarding)).to be(false)
        expect(fill_method[:fields].fetch(:return_variable)).to eql(return_value3.fetch(:id))
        expect(populated_blocks(fill_method).keys).to contain_exactly(:receiver, :body)
        expect(fill_method[:blocks][:receiver][:reachable]).to be_nil
        expect(children(fill_method, :receiver).size).to eq(1)

        expect(local_variable_read_node3[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node3[:line]).to eql(13)
        expect(local_variable_read_node3[:fields].compact.size).to eq(1)
        expect(local_variable_read_node3[:fields].fetch(:variable)).to eql(self_definition3.fetch(:id))
        expect(populated_blocks(local_variable_read_node3)).to be_empty
        expect(children(fill_method, :body).size).to eq(1)

        expect(fill_method_scope[:kind]).to eq(:scope)
        expect(fill_method_scope[:line]).to eql(13)
        expect(fill_method_scope[:fields].compact).to be_empty
        expect(populated_blocks(fill_method_scope).keys).to contain_exactly(:variables, :body)
        expect(fill_method_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(fill_method_scope, :variables).size).to eq(2)

        expect(variable_definition_node3[:kind]).to eq(:variable_definition)
        expect(variable_definition_node3[:line]).to be_nil
        expect(variable_definition_node3[:fields].compact.size).to eq(2)
        expect(variable_definition_node3[:fields].fetch(:name)).to eq(:self)
        expect(variable_definition_node3[:fields].fetch(:type)).to eq(:"#<Class:G>")
        expect(populated_blocks(variable_definition_node3)).to be_empty

        expect(return_value3[:kind]).to eq(:variable_definition)
        expect(return_value3[:line]).to be_nil
        expect(return_value3[:fields].compact.size).to eq(1)
        expect(return_value3[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(return_value3)).to be_empty
        expect(fill_method_scope[:blocks][:body][:reachable]).to be_nil
        expect(children(fill_method_scope, :body).size).to eq(1)

        expect(or_write_node4[:kind]).to eq(:or_write)
        expect(or_write_node4[:line]).to eql(13)
        expect(or_write_node4[:fields].compact.size).to eq(1)
        expect(or_write_node4[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(or_write_node4).keys).to contain_exactly(:target, :value)
        expect(or_write_node4[:blocks][:target][:reachable]).to be_nil
        expect(children(or_write_node4, :target).size).to eq(1)

        expect(class_variable_target_node6[:kind]).to eq(:class_variable_target)
        expect(class_variable_target_node6[:line]).to eql(13)
        expect(class_variable_target_node6[:fields].compact.size).to eq(3)
        expect(class_variable_target_node6[:fields].fetch(:name)).to eq(:@@x)
        expect(class_variable_target_node6[:fields].fetch(:type)).to eq(:Int32)
        expect(class_variable_target_node6[:fields].fetch(:owners)).to match(%i[G F])
        expect(populated_blocks(class_variable_target_node6)).to be_empty
        expect(or_write_node4[:blocks][:value][:reachable]).to be(true)
        expect(children(or_write_node4, :value).size).to eq(1)

        expect(integer_node6[:kind]).to eq(:integer)
        expect(integer_node6[:line]).to eql(13)
        expect(integer_node6[:fields].compact.size).to eq(1)
        expect(integer_node6[:fields].fetch(:value)).to eql(6)
        expect(populated_blocks(integer_node6)).to be_empty

        expect(inc_call[:kind]).to eq(:call)
        expect(inc_call[:line]).to eql(15)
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

        expect(constant_read_node3[:kind]).to eq(:constant_read)
        expect(constant_read_node3[:line]).to eql(15)
        expect(constant_read_node3[:fields].compact.size).to eq(4)
        expect(constant_read_node3[:fields].fetch(:name)).to eq(:F)
        expect(constant_read_node3[:fields].fetch(:qualified)).to be(false)
        expect(constant_read_node3[:fields].fetch(:type)).to eq(:"#<Class:F>")
        expect(constant_read_node3[:fields].fetch(:owners)).to match([:Object])
        expect(populated_blocks(constant_read_node3)).to be_empty

        expect(y_call[:kind]).to eq(:call)
        expect(y_call[:line]).to eql(16)
        expect(y_call[:fields].compact.size).to eq(6)
        expect(y_call[:fields].fetch(:name)).to eq(:y)
        expect(y_call[:fields].fetch(:safe_navigation)).to be(false)
        expect(y_call[:fields].fetch(:forwarding)).to be(false)
        expect(y_call[:fields].fetch(:attribute_write)).to be(false)
        expect(y_call[:fields].fetch(:callee)).to eql(y_method.fetch(:id))
        expect(y_call[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(y_call).keys).to contain_exactly(:receiver)
        expect(y_call[:blocks][:receiver][:reachable]).to be_nil
        expect(children(y_call, :receiver).size).to eq(1)

        expect(constant_read_node4[:kind]).to eq(:constant_read)
        expect(constant_read_node4[:line]).to eql(16)
        expect(constant_read_node4[:fields].compact.size).to eq(4)
        expect(constant_read_node4[:fields].fetch(:name)).to eq(:F)
        expect(constant_read_node4[:fields].fetch(:qualified)).to be(false)
        expect(constant_read_node4[:fields].fetch(:type)).to eq(:"#<Class:F>")
        expect(constant_read_node4[:fields].fetch(:owners)).to match([:Object])
        expect(populated_blocks(constant_read_node4)).to be_empty

        expect(fill_call[:kind]).to eq(:call)
        expect(fill_call[:line]).to eql(17)
        expect(fill_call[:fields].compact.size).to eq(6)
        expect(fill_call[:fields].fetch(:name)).to eq(:fill)
        expect(fill_call[:fields].fetch(:safe_navigation)).to be(false)
        expect(fill_call[:fields].fetch(:forwarding)).to be(false)
        expect(fill_call[:fields].fetch(:attribute_write)).to be(false)
        expect(fill_call[:fields].fetch(:callee)).to eql(fill_method.fetch(:id))
        expect(fill_call[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(fill_call).keys).to contain_exactly(:receiver)
        expect(fill_call[:blocks][:receiver][:reachable]).to be_nil
        expect(children(fill_call, :receiver).size).to eq(1)

        expect(constant_read_node5[:kind]).to eq(:constant_read)
        expect(constant_read_node5[:line]).to eql(17)
        expect(constant_read_node5[:fields].compact.size).to eq(4)
        expect(constant_read_node5[:fields].fetch(:name)).to eq(:G)
        expect(constant_read_node5[:fields].fetch(:qualified)).to be(false)
        expect(constant_read_node5[:fields].fetch(:type)).to eq(:"#<Class:G>")
        expect(constant_read_node5[:fields].fetch(:owners)).to match([:Object])
        expect(populated_blocks(constant_read_node5)).to be_empty
      end
    end
  end
end
