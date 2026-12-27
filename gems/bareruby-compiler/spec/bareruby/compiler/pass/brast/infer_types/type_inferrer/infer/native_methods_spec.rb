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
    let(:wide_functions) { %w[wide_32 wide_64].map(&:to_sym) }
    let(:f_functions) { %w[f_32 f_64].map(&:to_sym) }

    context "with native method definitions whose types are Int, Byte, Int? and Byte?" do
      let(:source) { <<~RUBY }
        class Integer
          Primitive.native_def :f, function: :f_int, returns: Int, parameters: { self: Int, value: Byte }
          Primitive.native_def :g, function: :g_opt, returns: Int?, parameters: { value: Byte? }
        end
      RUBY

      let(:integer_class) { statements.fetch(0) }
      let(:integer_class_scope) { children(integer_class, :body).fetch(0) }
      let(:f_method) { children(integer_class_scope, :body).fetch(0) }
      let(:f_method_scope) { children(f_method, :body).fetch(0) }
      let(:return_value) { children(f_method_scope, :variables).fetch(2) }
      let(:value_definition) { children(f_method_scope, :variables).fetch(1) }
      let(:g_method) { children(integer_class_scope, :body).fetch(1) }
      let(:g_method_scope) { children(g_method, :body).fetch(0) }
      let(:return_value2) { children(g_method_scope, :variables).fetch(2) }
      let(:value_definition2) { children(g_method_scope, :variables).fetch(1) }
      let(:constant_read_node) { children(integer_class, :constant_path).fetch(0) }
      let(:variable_definition_node) { children(integer_class_scope, :variables).fetch(0) }
      let(:parameter_node) { children(f_method, :positional_parameters).fetch(0) }
      let(:variable_definition_node2) { children(f_method_scope, :variables).fetch(0) }
      let(:parameter_node2) { children(g_method, :positional_parameters).fetch(0) }
      let(:variable_definition_node3) { children(g_method_scope, :variables).fetch(0) }

      it do # rubocop:disable Metrics/BlockLength
        expect(variable_definitions.size).to eq(1)

        expect(self_definition[:kind]).to eq(:variable_definition)
        expect(self_definition[:line]).to be_nil
        expect(self_definition[:fields].compact.size).to eq(2)
        expect(self_definition[:fields].fetch(:name)).to eq(:self)
        expect(self_definition[:fields].fetch(:type)).to eq(:Object)
        expect(populated_blocks(self_definition)).to be_empty
        expect(statements.size).to eq(1)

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
        expect(children(integer_class_scope, :body).size).to eq(2)

        expect(f_method[:kind]).to eq(:method_definition)
        expect(f_method[:line]).to eql(2)
        expect(f_method[:fields].compact.size).to eq(5)
        expect(f_method[:fields].fetch(:name)).to eq(:f)
        expect(f_method[:fields].fetch(:kind)).to eq(:native_def)
        expect(f_method[:fields].fetch(:function)).to eq(:f_int)
        expect(f_method[:fields].fetch(:forwarding)).to be(false)
        expect(f_method[:fields].fetch(:return_variable)).to eql(return_value.fetch(:id))
        expect(populated_blocks(f_method).keys).to contain_exactly(:positional_parameters, :body)
        expect(f_method[:blocks][:positional_parameters][:reachable]).to be_nil
        expect(children(f_method, :positional_parameters).size).to eq(1)

        expect(parameter_node[:kind]).to eq(:parameter)
        expect(parameter_node[:line]).to eql(2)
        expect(parameter_node[:fields].compact.size).to eq(1)
        expect(parameter_node[:fields].fetch(:variable)).to eql(value_definition.fetch(:id))
        expect(populated_blocks(parameter_node)).to be_empty
        expect(f_method[:blocks][:body][:reachable]).to be_nil
        expect(children(f_method, :body).size).to eq(1)

        expect(f_method_scope[:kind]).to eq(:scope)
        expect(f_method_scope[:line]).to eql(2)
        expect(f_method_scope[:fields].compact).to be_empty
        expect(populated_blocks(f_method_scope).keys).to contain_exactly(:variables)
        expect(f_method_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(f_method_scope, :variables).size).to eq(3)

        expect(variable_definition_node2[:kind]).to eq(:variable_definition)
        expect(variable_definition_node2[:line]).to be_nil
        expect(variable_definition_node2[:fields].compact.size).to eq(2)
        expect(variable_definition_node2[:fields].fetch(:name)).to eq(:self)
        expect(variable_definition_node2[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(variable_definition_node2)).to be_empty

        expect(value_definition[:kind]).to eq(:variable_definition)
        expect(value_definition[:line]).to be_nil
        expect(value_definition[:fields].compact.size).to eq(2)
        expect(value_definition[:fields].fetch(:name)).to eq(:value)
        expect(value_definition[:fields].fetch(:type)).to eq(:UInt8)
        expect(populated_blocks(value_definition)).to be_empty

        expect(return_value[:kind]).to eq(:variable_definition)
        expect(return_value[:line]).to be_nil
        expect(return_value[:fields].compact.size).to eq(1)
        expect(return_value[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(return_value)).to be_empty

        expect(g_method[:kind]).to eq(:method_definition)
        expect(g_method[:line]).to eql(3)
        expect(g_method[:fields].compact.size).to eq(5)
        expect(g_method[:fields].fetch(:name)).to eq(:g)
        expect(g_method[:fields].fetch(:kind)).to eq(:native_def)
        expect(g_method[:fields].fetch(:function)).to eq(:g_opt)
        expect(g_method[:fields].fetch(:forwarding)).to be(false)
        expect(g_method[:fields].fetch(:return_variable)).to eql(return_value2.fetch(:id))
        expect(populated_blocks(g_method).keys).to contain_exactly(:positional_parameters, :body)
        expect(g_method[:blocks][:positional_parameters][:reachable]).to be_nil
        expect(children(g_method, :positional_parameters).size).to eq(1)

        expect(parameter_node2[:kind]).to eq(:parameter)
        expect(parameter_node2[:line]).to eql(3)
        expect(parameter_node2[:fields].compact.size).to eq(1)
        expect(parameter_node2[:fields].fetch(:variable)).to eql(value_definition2.fetch(:id))
        expect(populated_blocks(parameter_node2)).to be_empty
        expect(g_method[:blocks][:body][:reachable]).to be_nil
        expect(children(g_method, :body).size).to eq(1)

        expect(g_method_scope[:kind]).to eq(:scope)
        expect(g_method_scope[:line]).to eql(3)
        expect(g_method_scope[:fields].compact).to be_empty
        expect(populated_blocks(g_method_scope).keys).to contain_exactly(:variables)
        expect(g_method_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(g_method_scope, :variables).size).to eq(3)

        expect(variable_definition_node3[:kind]).to eq(:variable_definition)
        expect(variable_definition_node3[:line]).to be_nil
        expect(variable_definition_node3[:fields].compact.size).to eq(1)
        expect(variable_definition_node3[:fields].fetch(:name)).to eq(:self)
        expect(populated_blocks(variable_definition_node3)).to be_empty

        expect(value_definition2[:kind]).to eq(:variable_definition)
        expect(value_definition2[:line]).to be_nil
        expect(value_definition2[:fields].compact.size).to eq(2)
        expect(value_definition2[:fields].fetch(:name)).to eq(:value)
        expect(value_definition2[:fields].fetch(:type)).to eq(:UInt8?)
        expect(populated_blocks(value_definition2)).to be_empty

        expect(return_value2[:kind]).to eq(:variable_definition)
        expect(return_value2[:line]).to be_nil
        expect(return_value2[:fields].compact.size).to eq(1)
        expect(return_value2[:fields].fetch(:type)).to eq(:Int32?)
        expect(populated_blocks(return_value2)).to be_empty
      end
    end

    context "with a call of a native method whose argument matches the type of one row exactly" do
      let(:source) { <<~RUBY }
        class Integer
          Primitive.native_def :add, function: :add_int, returns: Int, parameters: { other: Int }
          Primitive.native_def :add, function: :add_float, returns: Float, parameters: { other: Float }
        end
        a = 1.add(1.5)
      RUBY

      let(:integer_class) { statements.fetch(0) }
      let(:integer_class_scope) { children(integer_class, :body).fetch(0) }
      let(:add_method) { children(integer_class_scope, :body).fetch(0) }
      let(:add_method_scope) { children(add_method, :body).fetch(0) }
      let(:return_value) { children(add_method_scope, :variables).fetch(2) }
      let(:other_definition) { children(add_method_scope, :variables).fetch(1) }
      let(:add_method2) { children(integer_class_scope, :body).fetch(1) }
      let(:add_method2_scope) { children(add_method2, :body).fetch(0) }
      let(:return_value2) { children(add_method2_scope, :variables).fetch(2) }
      let(:other_definition2) { children(add_method2_scope, :variables).fetch(1) }
      let(:a_definition) { variable_definitions.fetch(1) }
      let(:write_a) { statements.fetch(1) }
      let(:constant_read_node) { children(integer_class, :constant_path).fetch(0) }
      let(:variable_definition_node) { children(integer_class_scope, :variables).fetch(0) }
      let(:parameter_node) { children(add_method, :positional_parameters).fetch(0) }
      let(:variable_definition_node2) { children(add_method_scope, :variables).fetch(0) }
      let(:parameter_node2) { children(add_method2, :positional_parameters).fetch(0) }
      let(:variable_definition_node3) { children(add_method2_scope, :variables).fetch(0) }
      let(:local_variable_target_node) { children(write_a, :target).fetch(0) }
      let(:call_node) { children(write_a, :value).fetch(0) }
      let(:integer_node) { children(call_node, :receiver).fetch(0) }
      let(:argument_node) { children(call_node, :arguments).fetch(0) }
      let(:float_node) { children(argument_node, :value).fetch(0) }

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
        expect(children(integer_class_scope, :body).size).to eq(2)

        expect(add_method[:kind]).to eq(:method_definition)
        expect(add_method[:line]).to eql(2)
        expect(add_method[:fields].compact.size).to eq(5)
        expect(add_method[:fields].fetch(:name)).to eq(:add)
        expect(add_method[:fields].fetch(:kind)).to eq(:native_def)
        expect(add_method[:fields].fetch(:function)).to eq(:add_int)
        expect(add_method[:fields].fetch(:forwarding)).to be(false)
        expect(add_method[:fields].fetch(:return_variable)).to eql(return_value.fetch(:id))
        expect(populated_blocks(add_method).keys).to contain_exactly(:positional_parameters, :body)
        expect(add_method[:blocks][:positional_parameters][:reachable]).to be_nil
        expect(children(add_method, :positional_parameters).size).to eq(1)

        expect(parameter_node[:kind]).to eq(:parameter)
        expect(parameter_node[:line]).to eql(2)
        expect(parameter_node[:fields].compact.size).to eq(1)
        expect(parameter_node[:fields].fetch(:variable)).to eql(other_definition.fetch(:id))
        expect(populated_blocks(parameter_node)).to be_empty
        expect(add_method[:blocks][:body][:reachable]).to be_nil
        expect(children(add_method, :body).size).to eq(1)

        expect(add_method_scope[:kind]).to eq(:scope)
        expect(add_method_scope[:line]).to eql(2)
        expect(add_method_scope[:fields].compact).to be_empty
        expect(populated_blocks(add_method_scope).keys).to contain_exactly(:variables)
        expect(add_method_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(add_method_scope, :variables).size).to eq(3)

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

        expect(add_method2[:kind]).to eq(:method_definition)
        expect(add_method2[:line]).to eql(3)
        expect(add_method2[:fields].compact.size).to eq(5)
        expect(add_method2[:fields].fetch(:name)).to eq(:add)
        expect(add_method2[:fields].fetch(:kind)).to eq(:native_def)
        expect(add_method2[:fields].fetch(:function)).to eq(:add_float)
        expect(add_method2[:fields].fetch(:forwarding)).to be(false)
        expect(add_method2[:fields].fetch(:return_variable)).to eql(return_value2.fetch(:id))
        expect(populated_blocks(add_method2).keys).to contain_exactly(:positional_parameters, :body)
        expect(add_method2[:blocks][:positional_parameters][:reachable]).to be_nil
        expect(children(add_method2, :positional_parameters).size).to eq(1)

        expect(parameter_node2[:kind]).to eq(:parameter)
        expect(parameter_node2[:line]).to eql(3)
        expect(parameter_node2[:fields].compact.size).to eq(1)
        expect(parameter_node2[:fields].fetch(:variable)).to eql(other_definition2.fetch(:id))
        expect(populated_blocks(parameter_node2)).to be_empty
        expect(add_method2[:blocks][:body][:reachable]).to be_nil
        expect(children(add_method2, :body).size).to eq(1)

        expect(add_method2_scope[:kind]).to eq(:scope)
        expect(add_method2_scope[:line]).to eql(3)
        expect(add_method2_scope[:fields].compact).to be_empty
        expect(populated_blocks(add_method2_scope).keys).to contain_exactly(:variables)
        expect(add_method2_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(add_method2_scope, :variables).size).to eq(3)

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

        expect(write_a[:kind]).to eq(:write)
        expect(write_a[:line]).to eql(5)
        expect(write_a[:fields].compact).to be_empty
        expect(populated_blocks(write_a).keys).to contain_exactly(:target, :value)
        expect(write_a[:blocks][:target][:reachable]).to be_nil
        expect(children(write_a, :target).size).to eq(1)

        expect(local_variable_target_node[:kind]).to eq(:local_variable_target)
        expect(local_variable_target_node[:line]).to eql(5)
        expect(local_variable_target_node[:fields].compact.size).to eq(1)
        expect(local_variable_target_node[:fields].fetch(:variable)).to eql(a_definition.fetch(:id))
        expect(populated_blocks(local_variable_target_node)).to be_empty
        expect(children(write_a, :value).size).to eq(1)

        expect(call_node[:kind]).to eq(:call)
        expect(call_node[:line]).to eql(5)
        expect(call_node[:fields].compact.size).to eq(6)
        expect(call_node[:fields].fetch(:name)).to eq(:add)
        expect(call_node[:fields].fetch(:safe_navigation)).to be(false)
        expect(call_node[:fields].fetch(:forwarding)).to be(false)
        expect(call_node[:fields].fetch(:attribute_write)).to be(false)
        expect(call_node[:fields].fetch(:callee)).to eql(add_method2.fetch(:id))
        expect(call_node[:fields].fetch(:type)).to eq(:Float)
        expect(populated_blocks(call_node).keys).to contain_exactly(:receiver, :arguments)
        expect(call_node[:blocks][:receiver][:reachable]).to be_nil
        expect(children(call_node, :receiver).size).to eq(1)

        expect(integer_node[:kind]).to eq(:integer)
        expect(integer_node[:line]).to eql(5)
        expect(integer_node[:fields].compact.size).to eq(1)
        expect(integer_node[:fields].fetch(:value)).to eql(1)
        expect(populated_blocks(integer_node)).to be_empty
        expect(call_node[:blocks][:arguments][:reachable]).to be_nil
        expect(children(call_node, :arguments).size).to eq(1)

        expect(argument_node[:kind]).to eq(:argument)
        expect(argument_node[:line]).to eql(5)
        expect(argument_node[:fields].compact.size).to eq(1)
        expect(argument_node[:fields].fetch(:parameter)).to eql(other_definition2.fetch(:id))
        expect(populated_blocks(argument_node).keys).to contain_exactly(:value)
        expect(argument_node[:blocks][:value][:reachable]).to be_nil
        expect(children(argument_node, :value).size).to eq(1)

        expect(float_node[:kind]).to eq(:float)
        expect(float_node[:line]).to eql(5)
        expect(float_node[:fields].compact.size).to eq(1)
        expect(float_node[:fields].fetch(:value)).to eq("1.5")
        expect(populated_blocks(float_node)).to be_empty
      end
    end

    context "with a call of a native method whose argument two rows accept by widening" do
      let(:source) { <<~RUBY }
        class Integer
          Primitive.native_def :small, function: :small, returns: Int16, parameters: {}
          Primitive.native_def :wide, function: :wide_32, returns: Int32, parameters: { other: Int32 }
          Primitive.native_def :wide, function: :wide_64, returns: Int64, parameters: { other: Int64 }
        end
        a = 1.wide(1.small)
      RUBY

      let(:integer_class) { statements.fetch(0) }
      let(:integer_class_scope) { children(integer_class, :body).fetch(0) }
      let(:small_method) { children(integer_class_scope, :body).fetch(0) }
      let(:small_method_scope) { children(small_method, :body).fetch(0) }
      let(:return_value) { children(small_method_scope, :variables).fetch(1) }
      let(:wide_method) { children(integer_class_scope, :body).fetch(1) }
      let(:wide_method_scope) { children(wide_method, :body).fetch(0) }
      let(:return_value2) { children(wide_method_scope, :variables).fetch(2) }
      let(:other_definition) { children(wide_method_scope, :variables).fetch(1) }
      let(:wide_method2) { children(integer_class_scope, :body).fetch(2) }
      let(:wide_method2_scope) { children(wide_method2, :body).fetch(0) }
      let(:return_value3) { children(wide_method2_scope, :variables).fetch(2) }
      let(:other_definition2) { children(wide_method2_scope, :variables).fetch(1) }
      let(:a_definition) { variable_definitions.fetch(1) }
      let(:write_a) { statements.fetch(1) }
      let(:wide_call) { children(write_a, :value).fetch(0) }
      let(:constant_read_node) { children(integer_class, :constant_path).fetch(0) }
      let(:variable_definition_node) { children(integer_class_scope, :variables).fetch(0) }
      let(:variable_definition_node2) { children(small_method_scope, :variables).fetch(0) }
      let(:parameter_node) { children(wide_method, :positional_parameters).fetch(0) }
      let(:variable_definition_node3) { children(wide_method_scope, :variables).fetch(0) }
      let(:parameter_node2) { children(wide_method2, :positional_parameters).fetch(0) }
      let(:variable_definition_node4) { children(wide_method2_scope, :variables).fetch(0) }
      let(:local_variable_target_node) { children(write_a, :target).fetch(0) }
      let(:integer_node) { children(wide_call, :receiver).fetch(0) }
      let(:argument_node) { children(wide_call, :arguments).fetch(0) }
      let(:call_node) { children(argument_node, :value).fetch(0) }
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
        expect(children(integer_class_scope, :body).size).to eq(3)

        expect(small_method[:kind]).to eq(:method_definition)
        expect(small_method[:line]).to eql(2)
        expect(small_method[:fields].compact.size).to eq(5)
        expect(small_method[:fields].fetch(:name)).to eq(:small)
        expect(small_method[:fields].fetch(:kind)).to eq(:native_def)
        expect(small_method[:fields].fetch(:function)).to eq(:small)
        expect(small_method[:fields].fetch(:forwarding)).to be(false)
        expect(small_method[:fields].fetch(:return_variable)).to eql(return_value.fetch(:id))
        expect(populated_blocks(small_method).keys).to contain_exactly(:body)
        expect(small_method[:blocks][:body][:reachable]).to be_nil
        expect(children(small_method, :body).size).to eq(1)

        expect(small_method_scope[:kind]).to eq(:scope)
        expect(small_method_scope[:line]).to eql(2)
        expect(small_method_scope[:fields].compact).to be_empty
        expect(populated_blocks(small_method_scope).keys).to contain_exactly(:variables)
        expect(small_method_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(small_method_scope, :variables).size).to eq(2)

        expect(variable_definition_node2[:kind]).to eq(:variable_definition)
        expect(variable_definition_node2[:line]).to be_nil
        expect(variable_definition_node2[:fields].compact.size).to eq(1)
        expect(variable_definition_node2[:fields].fetch(:name)).to eq(:self)
        expect(populated_blocks(variable_definition_node2)).to be_empty

        expect(return_value[:kind]).to eq(:variable_definition)
        expect(return_value[:line]).to be_nil
        expect(return_value[:fields].compact.size).to eq(1)
        expect(return_value[:fields].fetch(:type)).to eq(:Int16)
        expect(populated_blocks(return_value)).to be_empty

        expect(wide_method[:kind]).to eq(:method_definition)
        expect(wide_method[:line]).to eql(3)
        expect(wide_method[:fields].compact.size).to eq(5)
        expect(wide_method[:fields].fetch(:name)).to eq(:wide)
        expect(wide_method[:fields].fetch(:kind)).to eq(:native_def)
        expect(wide_method[:fields].fetch(:function)).to eq(wide_functions.fetch(0))
        expect(wide_method[:fields].fetch(:forwarding)).to be(false)
        expect(wide_method[:fields].fetch(:return_variable)).to eql(return_value2.fetch(:id))
        expect(populated_blocks(wide_method).keys).to contain_exactly(:positional_parameters, :body)
        expect(wide_method[:blocks][:positional_parameters][:reachable]).to be_nil
        expect(children(wide_method, :positional_parameters).size).to eq(1)

        expect(parameter_node[:kind]).to eq(:parameter)
        expect(parameter_node[:line]).to eql(3)
        expect(parameter_node[:fields].compact.size).to eq(1)
        expect(parameter_node[:fields].fetch(:variable)).to eql(other_definition.fetch(:id))
        expect(populated_blocks(parameter_node)).to be_empty
        expect(wide_method[:blocks][:body][:reachable]).to be_nil
        expect(children(wide_method, :body).size).to eq(1)

        expect(wide_method_scope[:kind]).to eq(:scope)
        expect(wide_method_scope[:line]).to eql(3)
        expect(wide_method_scope[:fields].compact).to be_empty
        expect(populated_blocks(wide_method_scope).keys).to contain_exactly(:variables)
        expect(wide_method_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(wide_method_scope, :variables).size).to eq(3)

        expect(variable_definition_node3[:kind]).to eq(:variable_definition)
        expect(variable_definition_node3[:line]).to be_nil
        expect(variable_definition_node3[:fields].compact.size).to eq(1)
        expect(variable_definition_node3[:fields].fetch(:name)).to eq(:self)
        expect(populated_blocks(variable_definition_node3)).to be_empty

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

        expect(wide_method2[:kind]).to eq(:method_definition)
        expect(wide_method2[:line]).to eql(4)
        expect(wide_method2[:fields].compact.size).to eq(5)
        expect(wide_method2[:fields].fetch(:name)).to eq(:wide)
        expect(wide_method2[:fields].fetch(:kind)).to eq(:native_def)
        expect(wide_method2[:fields].fetch(:function)).to eq(wide_functions.fetch(1))
        expect(wide_method2[:fields].fetch(:forwarding)).to be(false)
        expect(wide_method2[:fields].fetch(:return_variable)).to eql(return_value3.fetch(:id))
        expect(populated_blocks(wide_method2).keys).to contain_exactly(:positional_parameters, :body)
        expect(wide_method2[:blocks][:positional_parameters][:reachable]).to be_nil
        expect(children(wide_method2, :positional_parameters).size).to eq(1)

        expect(parameter_node2[:kind]).to eq(:parameter)
        expect(parameter_node2[:line]).to eql(4)
        expect(parameter_node2[:fields].compact.size).to eq(1)
        expect(parameter_node2[:fields].fetch(:variable)).to eql(other_definition2.fetch(:id))
        expect(populated_blocks(parameter_node2)).to be_empty
        expect(wide_method2[:blocks][:body][:reachable]).to be_nil
        expect(children(wide_method2, :body).size).to eq(1)

        expect(wide_method2_scope[:kind]).to eq(:scope)
        expect(wide_method2_scope[:line]).to eql(4)
        expect(wide_method2_scope[:fields].compact).to be_empty
        expect(populated_blocks(wide_method2_scope).keys).to contain_exactly(:variables)
        expect(wide_method2_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(wide_method2_scope, :variables).size).to eq(3)

        expect(variable_definition_node4[:kind]).to eq(:variable_definition)
        expect(variable_definition_node4[:line]).to be_nil
        expect(variable_definition_node4[:fields].compact.size).to eq(1)
        expect(variable_definition_node4[:fields].fetch(:name)).to eq(:self)
        expect(populated_blocks(variable_definition_node4)).to be_empty

        expect(other_definition2[:kind]).to eq(:variable_definition)
        expect(other_definition2[:line]).to be_nil
        expect(other_definition2[:fields].compact.size).to eq(2)
        expect(other_definition2[:fields].fetch(:name)).to eq(:other)
        expect(other_definition2[:fields].fetch(:type)).to eq(:Int64)
        expect(populated_blocks(other_definition2)).to be_empty

        expect(return_value3[:kind]).to eq(:variable_definition)
        expect(return_value3[:line]).to be_nil
        expect(return_value3[:fields].compact.size).to eq(1)
        expect(return_value3[:fields].fetch(:type)).to eq(:Int64)
        expect(populated_blocks(return_value3)).to be_empty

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

        expect(wide_call[:kind]).to eq(:call)
        expect(wide_call[:line]).to eql(6)
        expect(wide_call[:fields].compact.size).to eq(6)
        expect(wide_call[:fields].fetch(:name)).to eq(:wide)
        expect(wide_call[:fields].fetch(:safe_navigation)).to be(false)
        expect(wide_call[:fields].fetch(:forwarding)).to be(false)
        expect(wide_call[:fields].fetch(:attribute_write)).to be(false)
        expect(wide_call[:fields].fetch(:callee)).to eql(wide_method.fetch(:id))
        expect(wide_call[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(wide_call).keys).to contain_exactly(:receiver, :arguments)
        expect(wide_call[:blocks][:receiver][:reachable]).to be_nil
        expect(children(wide_call, :receiver).size).to eq(1)

        expect(integer_node[:kind]).to eq(:integer)
        expect(integer_node[:line]).to eql(6)
        expect(integer_node[:fields].compact.size).to eq(1)
        expect(integer_node[:fields].fetch(:value)).to eql(1)
        expect(populated_blocks(integer_node)).to be_empty
        expect(wide_call[:blocks][:arguments][:reachable]).to be_nil
        expect(children(wide_call, :arguments).size).to eq(1)

        expect(argument_node[:kind]).to eq(:argument)
        expect(argument_node[:line]).to eql(6)
        expect(argument_node[:fields].compact.size).to eq(1)
        expect(argument_node[:fields].fetch(:parameter)).to eql(other_definition.fetch(:id))
        expect(populated_blocks(argument_node).keys).to contain_exactly(:value)
        expect(argument_node[:blocks][:value][:reachable]).to be_nil
        expect(children(argument_node, :value).size).to eq(1)

        expect(call_node[:kind]).to eq(:call)
        expect(call_node[:line]).to eql(6)
        expect(call_node[:fields].compact.size).to eq(6)
        expect(call_node[:fields].fetch(:name)).to eq(:small)
        expect(call_node[:fields].fetch(:safe_navigation)).to be(false)
        expect(call_node[:fields].fetch(:forwarding)).to be(false)
        expect(call_node[:fields].fetch(:attribute_write)).to be(false)
        expect(call_node[:fields].fetch(:callee)).to eql(small_method.fetch(:id))
        expect(call_node[:fields].fetch(:type)).to eq(:Int16)
        expect(populated_blocks(call_node).keys).to contain_exactly(:receiver)
        expect(call_node[:blocks][:receiver][:reachable]).to be_nil
        expect(children(call_node, :receiver).size).to eq(1)

        expect(integer_node2[:kind]).to eq(:integer)
        expect(integer_node2[:line]).to eql(6)
        expect(integer_node2[:fields].compact.size).to eq(1)
        expect(integer_node2[:fields].fetch(:value)).to eql(1)
        expect(populated_blocks(integer_node2)).to be_empty
      end
    end

    context "with a call of a native method whose argument of a child class two rows of its ancestors accept" do
      let(:source) { <<~RUBY }
        class Grand
        end
        class Parent < Grand
        end
        class Child < Parent
        end
        class Integer
          Primitive.native_def :child, function: :child, returns: Child, parameters: {}
          Primitive.native_def :take, function: :take_parent, returns: Int, parameters: { value: Parent }
          Primitive.native_def :take, function: :take_grand, returns: Float, parameters: { value: Grand }
        end
        a = 1.take(1.child)
      RUBY

      let(:integer_class) { statements.fetch(3) }
      let(:integer_class_scope) { children(integer_class, :body).fetch(0) }
      let(:child_method) { children(integer_class_scope, :body).fetch(0) }
      let(:child_method_scope) { children(child_method, :body).fetch(0) }
      let(:return_value) { children(child_method_scope, :variables).fetch(1) }
      let(:take_method) { children(integer_class_scope, :body).fetch(1) }
      let(:take_method_scope) { children(take_method, :body).fetch(0) }
      let(:return_value2) { children(take_method_scope, :variables).fetch(2) }
      let(:value_definition) { children(take_method_scope, :variables).fetch(1) }
      let(:take_method2) { children(integer_class_scope, :body).fetch(2) }
      let(:take_method2_scope) { children(take_method2, :body).fetch(0) }
      let(:return_value3) { children(take_method2_scope, :variables).fetch(2) }
      let(:value_definition2) { children(take_method2_scope, :variables).fetch(1) }
      let(:a_definition) { variable_definitions.fetch(1) }
      let(:grand_class) { statements.fetch(0) }
      let(:parent_class) { statements.fetch(1) }
      let(:child_class) { statements.fetch(2) }
      let(:write_a) { statements.fetch(4) }
      let(:take_call) { children(write_a, :value).fetch(0) }
      let(:constant_read_node) { children(grand_class, :constant_path).fetch(0) }
      let(:scope_node) { children(grand_class, :body).fetch(0) }
      let(:variable_definition_node) { children(scope_node, :variables).fetch(0) }
      let(:constant_read_node2) { children(parent_class, :constant_path).fetch(0) }
      let(:scope_node2) { children(parent_class, :body).fetch(0) }
      let(:variable_definition_node2) { children(scope_node2, :variables).fetch(0) }
      let(:constant_read_node3) { children(child_class, :constant_path).fetch(0) }
      let(:scope_node3) { children(child_class, :body).fetch(0) }
      let(:variable_definition_node3) { children(scope_node3, :variables).fetch(0) }
      let(:constant_read_node4) { children(integer_class, :constant_path).fetch(0) }
      let(:variable_definition_node4) { children(integer_class_scope, :variables).fetch(0) }
      let(:variable_definition_node5) { children(child_method_scope, :variables).fetch(0) }
      let(:parameter_node) { children(take_method, :positional_parameters).fetch(0) }
      let(:variable_definition_node6) { children(take_method_scope, :variables).fetch(0) }
      let(:parameter_node2) { children(take_method2, :positional_parameters).fetch(0) }
      let(:variable_definition_node7) { children(take_method2_scope, :variables).fetch(0) }
      let(:local_variable_target_node) { children(write_a, :target).fetch(0) }
      let(:integer_node) { children(take_call, :receiver).fetch(0) }
      let(:argument_node) { children(take_call, :arguments).fetch(0) }
      let(:call_node) { children(argument_node, :value).fetch(0) }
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
        expect(a_definition[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(a_definition)).to be_empty
        expect(statements.size).to eq(5)

        expect(grand_class[:kind]).to eq(:class)
        expect(grand_class[:line]).to eql(1)
        expect(grand_class[:fields].compact.size).to eq(2)
        expect(grand_class[:fields].fetch(:type)).to eq(:nil)
        expect(grand_class[:fields].fetch(:ancestors)).to eq(%i[Grand Object])
        expect(populated_blocks(grand_class).keys).to contain_exactly(:constant_path, :body)
        expect(grand_class[:blocks][:constant_path][:reachable]).to be_nil
        expect(children(grand_class, :constant_path).size).to eq(1)

        expect(constant_read_node[:kind]).to eq(:constant_read)
        expect(constant_read_node[:line]).to eql(1)
        expect(constant_read_node[:fields].compact.size).to eq(2)
        expect(constant_read_node[:fields].fetch(:name)).to eq(:Grand)
        expect(constant_read_node[:fields].fetch(:qualified)).to be(false)
        expect(populated_blocks(constant_read_node)).to be_empty
        expect(grand_class[:blocks][:body][:reachable]).to be_nil
        expect(children(grand_class, :body).size).to eq(1)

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
        expect(variable_definition_node[:fields].fetch(:type)).to eq(:"#<Class:Grand>")
        expect(populated_blocks(variable_definition_node)).to be_empty

        expect(parent_class[:kind]).to eq(:class)
        expect(parent_class[:line]).to eql(3)
        expect(parent_class[:fields].compact.size).to eq(2)
        expect(parent_class[:fields].fetch(:type)).to eq(:nil)
        expect(parent_class[:fields].fetch(:ancestors)).to eq(%i[Parent Grand Object])
        expect(populated_blocks(parent_class).keys).to contain_exactly(:constant_path, :body)
        expect(parent_class[:blocks][:constant_path][:reachable]).to be_nil
        expect(children(parent_class, :constant_path).size).to eq(1)

        expect(constant_read_node2[:kind]).to eq(:constant_read)
        expect(constant_read_node2[:line]).to eql(3)
        expect(constant_read_node2[:fields].compact.size).to eq(2)
        expect(constant_read_node2[:fields].fetch(:name)).to eq(:Parent)
        expect(constant_read_node2[:fields].fetch(:qualified)).to be(false)
        expect(populated_blocks(constant_read_node2)).to be_empty
        expect(parent_class[:blocks][:body][:reachable]).to be_nil
        expect(children(parent_class, :body).size).to eq(1)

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
        expect(variable_definition_node2[:fields].fetch(:type)).to eq(:"#<Class:Parent>")
        expect(populated_blocks(variable_definition_node2)).to be_empty

        expect(child_class[:kind]).to eq(:class)
        expect(child_class[:line]).to eql(5)
        expect(child_class[:fields].compact.size).to eq(2)
        expect(child_class[:fields].fetch(:type)).to eq(:nil)
        expect(child_class[:fields].fetch(:ancestors)).to eq(%i[Child Parent Grand Object])
        expect(populated_blocks(child_class).keys).to contain_exactly(:constant_path, :body)
        expect(child_class[:blocks][:constant_path][:reachable]).to be_nil
        expect(children(child_class, :constant_path).size).to eq(1)

        expect(constant_read_node3[:kind]).to eq(:constant_read)
        expect(constant_read_node3[:line]).to eql(5)
        expect(constant_read_node3[:fields].compact.size).to eq(2)
        expect(constant_read_node3[:fields].fetch(:name)).to eq(:Child)
        expect(constant_read_node3[:fields].fetch(:qualified)).to be(false)
        expect(populated_blocks(constant_read_node3)).to be_empty
        expect(child_class[:blocks][:body][:reachable]).to be_nil
        expect(children(child_class, :body).size).to eq(1)

        expect(scope_node3[:kind]).to eq(:scope)
        expect(scope_node3[:line]).to eql(5)
        expect(scope_node3[:fields].compact).to be_empty
        expect(populated_blocks(scope_node3).keys).to contain_exactly(:variables)
        expect(scope_node3[:blocks][:variables][:reachable]).to be_nil
        expect(children(scope_node3, :variables).size).to eq(1)

        expect(variable_definition_node3[:kind]).to eq(:variable_definition)
        expect(variable_definition_node3[:line]).to be_nil
        expect(variable_definition_node3[:fields].compact.size).to eq(2)
        expect(variable_definition_node3[:fields].fetch(:name)).to eq(:self)
        expect(variable_definition_node3[:fields].fetch(:type)).to eq(:"#<Class:Child>")
        expect(populated_blocks(variable_definition_node3)).to be_empty

        expect(integer_class[:kind]).to eq(:class)
        expect(integer_class[:line]).to eql(7)
        expect(integer_class[:fields].compact.size).to eq(1)
        expect(integer_class[:fields].fetch(:ancestors)).to eq(%i[Integer Object])
        expect(populated_blocks(integer_class).keys).to contain_exactly(:constant_path, :body)
        expect(integer_class[:blocks][:constant_path][:reachable]).to be_nil
        expect(children(integer_class, :constant_path).size).to eq(1)

        expect(constant_read_node4[:kind]).to eq(:constant_read)
        expect(constant_read_node4[:line]).to eql(7)
        expect(constant_read_node4[:fields].compact.size).to eq(2)
        expect(constant_read_node4[:fields].fetch(:name)).to eq(:Integer)
        expect(constant_read_node4[:fields].fetch(:qualified)).to be(false)
        expect(populated_blocks(constant_read_node4)).to be_empty
        expect(children(integer_class, :body).size).to eq(1)

        expect(integer_class_scope[:kind]).to eq(:scope)
        expect(integer_class_scope[:line]).to eql(7)
        expect(integer_class_scope[:fields].compact).to be_empty
        expect(populated_blocks(integer_class_scope).keys).to contain_exactly(:variables, :body)
        expect(integer_class_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(integer_class_scope, :variables).size).to eq(1)

        expect(variable_definition_node4[:kind]).to eq(:variable_definition)
        expect(variable_definition_node4[:line]).to be_nil
        expect(variable_definition_node4[:fields].compact.size).to eq(2)
        expect(variable_definition_node4[:fields].fetch(:name)).to eq(:self)
        expect(variable_definition_node4[:fields].fetch(:type)).to eq(:"#<Class:Integer>")
        expect(populated_blocks(variable_definition_node4)).to be_empty
        expect(children(integer_class_scope, :body).size).to eq(3)

        expect(child_method[:kind]).to eq(:method_definition)
        expect(child_method[:line]).to eql(8)
        expect(child_method[:fields].compact.size).to eq(5)
        expect(child_method[:fields].fetch(:name)).to eq(:child)
        expect(child_method[:fields].fetch(:kind)).to eq(:native_def)
        expect(child_method[:fields].fetch(:function)).to eq(:child)
        expect(child_method[:fields].fetch(:forwarding)).to be(false)
        expect(child_method[:fields].fetch(:return_variable)).to eql(return_value.fetch(:id))
        expect(populated_blocks(child_method).keys).to contain_exactly(:body)
        expect(child_method[:blocks][:body][:reachable]).to be_nil
        expect(children(child_method, :body).size).to eq(1)

        expect(child_method_scope[:kind]).to eq(:scope)
        expect(child_method_scope[:line]).to eql(8)
        expect(child_method_scope[:fields].compact).to be_empty
        expect(populated_blocks(child_method_scope).keys).to contain_exactly(:variables)
        expect(child_method_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(child_method_scope, :variables).size).to eq(2)

        expect(variable_definition_node5[:kind]).to eq(:variable_definition)
        expect(variable_definition_node5[:line]).to be_nil
        expect(variable_definition_node5[:fields].compact.size).to eq(1)
        expect(variable_definition_node5[:fields].fetch(:name)).to eq(:self)
        expect(populated_blocks(variable_definition_node5)).to be_empty

        expect(return_value[:kind]).to eq(:variable_definition)
        expect(return_value[:line]).to be_nil
        expect(return_value[:fields].compact.size).to eq(1)
        expect(return_value[:fields].fetch(:type)).to eq(:Child)
        expect(populated_blocks(return_value)).to be_empty

        expect(take_method[:kind]).to eq(:method_definition)
        expect(take_method[:line]).to eql(9)
        expect(take_method[:fields].compact.size).to eq(5)
        expect(take_method[:fields].fetch(:name)).to eq(:take)
        expect(take_method[:fields].fetch(:kind)).to eq(:native_def)
        expect(take_method[:fields].fetch(:function)).to eq(:take_parent)
        expect(take_method[:fields].fetch(:forwarding)).to be(false)
        expect(take_method[:fields].fetch(:return_variable)).to eql(return_value2.fetch(:id))
        expect(populated_blocks(take_method).keys).to contain_exactly(:positional_parameters, :body)
        expect(take_method[:blocks][:positional_parameters][:reachable]).to be_nil
        expect(children(take_method, :positional_parameters).size).to eq(1)

        expect(parameter_node[:kind]).to eq(:parameter)
        expect(parameter_node[:line]).to eql(9)
        expect(parameter_node[:fields].compact.size).to eq(1)
        expect(parameter_node[:fields].fetch(:variable)).to eql(value_definition.fetch(:id))
        expect(populated_blocks(parameter_node)).to be_empty
        expect(take_method[:blocks][:body][:reachable]).to be_nil
        expect(children(take_method, :body).size).to eq(1)

        expect(take_method_scope[:kind]).to eq(:scope)
        expect(take_method_scope[:line]).to eql(9)
        expect(take_method_scope[:fields].compact).to be_empty
        expect(populated_blocks(take_method_scope).keys).to contain_exactly(:variables)
        expect(take_method_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(take_method_scope, :variables).size).to eq(3)

        expect(variable_definition_node6[:kind]).to eq(:variable_definition)
        expect(variable_definition_node6[:line]).to be_nil
        expect(variable_definition_node6[:fields].compact.size).to eq(1)
        expect(variable_definition_node6[:fields].fetch(:name)).to eq(:self)
        expect(populated_blocks(variable_definition_node6)).to be_empty

        expect(value_definition[:kind]).to eq(:variable_definition)
        expect(value_definition[:line]).to be_nil
        expect(value_definition[:fields].compact.size).to eq(2)
        expect(value_definition[:fields].fetch(:name)).to eq(:value)
        expect(value_definition[:fields].fetch(:type)).to eq(:Parent)
        expect(populated_blocks(value_definition)).to be_empty

        expect(return_value2[:kind]).to eq(:variable_definition)
        expect(return_value2[:line]).to be_nil
        expect(return_value2[:fields].compact.size).to eq(1)
        expect(return_value2[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(return_value2)).to be_empty

        expect(take_method2[:kind]).to eq(:method_definition)
        expect(take_method2[:line]).to eql(10)
        expect(take_method2[:fields].compact.size).to eq(5)
        expect(take_method2[:fields].fetch(:name)).to eq(:take)
        expect(take_method2[:fields].fetch(:kind)).to eq(:native_def)
        expect(take_method2[:fields].fetch(:function)).to eq(:take_grand)
        expect(take_method2[:fields].fetch(:forwarding)).to be(false)
        expect(take_method2[:fields].fetch(:return_variable)).to eql(return_value3.fetch(:id))
        expect(populated_blocks(take_method2).keys).to contain_exactly(:positional_parameters, :body)
        expect(take_method2[:blocks][:positional_parameters][:reachable]).to be_nil
        expect(children(take_method2, :positional_parameters).size).to eq(1)

        expect(parameter_node2[:kind]).to eq(:parameter)
        expect(parameter_node2[:line]).to eql(10)
        expect(parameter_node2[:fields].compact.size).to eq(1)
        expect(parameter_node2[:fields].fetch(:variable)).to eql(value_definition2.fetch(:id))
        expect(populated_blocks(parameter_node2)).to be_empty
        expect(take_method2[:blocks][:body][:reachable]).to be_nil
        expect(children(take_method2, :body).size).to eq(1)

        expect(take_method2_scope[:kind]).to eq(:scope)
        expect(take_method2_scope[:line]).to eql(10)
        expect(take_method2_scope[:fields].compact).to be_empty
        expect(populated_blocks(take_method2_scope).keys).to contain_exactly(:variables)
        expect(take_method2_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(take_method2_scope, :variables).size).to eq(3)

        expect(variable_definition_node7[:kind]).to eq(:variable_definition)
        expect(variable_definition_node7[:line]).to be_nil
        expect(variable_definition_node7[:fields].compact.size).to eq(1)
        expect(variable_definition_node7[:fields].fetch(:name)).to eq(:self)
        expect(populated_blocks(variable_definition_node7)).to be_empty

        expect(value_definition2[:kind]).to eq(:variable_definition)
        expect(value_definition2[:line]).to be_nil
        expect(value_definition2[:fields].compact.size).to eq(2)
        expect(value_definition2[:fields].fetch(:name)).to eq(:value)
        expect(value_definition2[:fields].fetch(:type)).to eq(:Grand)
        expect(populated_blocks(value_definition2)).to be_empty

        expect(return_value3[:kind]).to eq(:variable_definition)
        expect(return_value3[:line]).to be_nil
        expect(return_value3[:fields].compact.size).to eq(1)
        expect(return_value3[:fields].fetch(:type)).to eq(:Float)
        expect(populated_blocks(return_value3)).to be_empty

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

        expect(take_call[:kind]).to eq(:call)
        expect(take_call[:line]).to eql(12)
        expect(take_call[:fields].compact.size).to eq(6)
        expect(take_call[:fields].fetch(:name)).to eq(:take)
        expect(take_call[:fields].fetch(:safe_navigation)).to be(false)
        expect(take_call[:fields].fetch(:forwarding)).to be(false)
        expect(take_call[:fields].fetch(:attribute_write)).to be(false)
        expect(take_call[:fields].fetch(:callee)).to eql(take_method.fetch(:id))
        expect(take_call[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(take_call).keys).to contain_exactly(:receiver, :arguments)
        expect(take_call[:blocks][:receiver][:reachable]).to be_nil
        expect(children(take_call, :receiver).size).to eq(1)

        expect(integer_node[:kind]).to eq(:integer)
        expect(integer_node[:line]).to eql(12)
        expect(integer_node[:fields].compact.size).to eq(1)
        expect(integer_node[:fields].fetch(:value)).to eql(1)
        expect(populated_blocks(integer_node)).to be_empty
        expect(take_call[:blocks][:arguments][:reachable]).to be_nil
        expect(children(take_call, :arguments).size).to eq(1)

        expect(argument_node[:kind]).to eq(:argument)
        expect(argument_node[:line]).to eql(12)
        expect(argument_node[:fields].compact.size).to eq(1)
        expect(argument_node[:fields].fetch(:parameter)).to eql(value_definition.fetch(:id))
        expect(populated_blocks(argument_node).keys).to contain_exactly(:value)
        expect(argument_node[:blocks][:value][:reachable]).to be_nil
        expect(children(argument_node, :value).size).to eq(1)

        expect(call_node[:kind]).to eq(:call)
        expect(call_node[:line]).to eql(12)
        expect(call_node[:fields].compact.size).to eq(6)
        expect(call_node[:fields].fetch(:name)).to eq(:child)
        expect(call_node[:fields].fetch(:safe_navigation)).to be(false)
        expect(call_node[:fields].fetch(:forwarding)).to be(false)
        expect(call_node[:fields].fetch(:attribute_write)).to be(false)
        expect(call_node[:fields].fetch(:callee)).to eql(child_method.fetch(:id))
        expect(call_node[:fields].fetch(:type)).to eq(:Child)
        expect(populated_blocks(call_node).keys).to contain_exactly(:receiver)
        expect(call_node[:blocks][:receiver][:reachable]).to be_nil
        expect(children(call_node, :receiver).size).to eq(1)

        expect(integer_node2[:kind]).to eq(:integer)
        expect(integer_node2[:line]).to eql(12)
        expect(integer_node2[:fields].compact.size).to eq(1)
        expect(integer_node2[:fields].fetch(:value)).to eql(1)
        expect(populated_blocks(integer_node2)).to be_empty
      end
    end

    context "with a call of a native method whose rows differ in the type of self" do
      let(:source) { <<~RUBY }
        class Integer
          Primitive.native_def :f, function: :f_32, returns: Int, parameters: { self: Int }
          Primitive.native_def :f, function: :f_64, returns: Float, parameters: { self: Int64 }
        end
        a = 1.f
      RUBY

      let(:integer_class) { statements.fetch(0) }
      let(:integer_class_scope) { children(integer_class, :body).fetch(0) }
      let(:f_method) { children(integer_class_scope, :body).fetch(0) }
      let(:f_method_scope) { children(f_method, :body).fetch(0) }
      let(:return_value) { children(f_method_scope, :variables).fetch(1) }
      let(:f_method2) { children(integer_class_scope, :body).fetch(1) }
      let(:f_method2_scope) { children(f_method2, :body).fetch(0) }
      let(:return_value2) { children(f_method2_scope, :variables).fetch(1) }
      let(:a_definition) { variable_definitions.fetch(1) }
      let(:write_a) { statements.fetch(1) }
      let(:constant_read_node) { children(integer_class, :constant_path).fetch(0) }
      let(:variable_definition_node) { children(integer_class_scope, :variables).fetch(0) }
      let(:variable_definition_node2) { children(f_method_scope, :variables).fetch(0) }
      let(:variable_definition_node3) { children(f_method2_scope, :variables).fetch(0) }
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
        expect(children(integer_class_scope, :body).size).to eq(2)

        expect(f_method[:kind]).to eq(:method_definition)
        expect(f_method[:line]).to eql(2)
        expect(f_method[:fields].compact.size).to eq(5)
        expect(f_method[:fields].fetch(:name)).to eq(:f)
        expect(f_method[:fields].fetch(:kind)).to eq(:native_def)
        expect(f_method[:fields].fetch(:function)).to eq(f_functions.fetch(0))
        expect(f_method[:fields].fetch(:forwarding)).to be(false)
        expect(f_method[:fields].fetch(:return_variable)).to eql(return_value.fetch(:id))
        expect(populated_blocks(f_method).keys).to contain_exactly(:body)
        expect(f_method[:blocks][:body][:reachable]).to be_nil
        expect(children(f_method, :body).size).to eq(1)

        expect(f_method_scope[:kind]).to eq(:scope)
        expect(f_method_scope[:line]).to eql(2)
        expect(f_method_scope[:fields].compact).to be_empty
        expect(populated_blocks(f_method_scope).keys).to contain_exactly(:variables)
        expect(f_method_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(f_method_scope, :variables).size).to eq(2)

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

        expect(f_method2[:kind]).to eq(:method_definition)
        expect(f_method2[:line]).to eql(3)
        expect(f_method2[:fields].compact.size).to eq(5)
        expect(f_method2[:fields].fetch(:name)).to eq(:f)
        expect(f_method2[:fields].fetch(:kind)).to eq(:native_def)
        expect(f_method2[:fields].fetch(:function)).to eq(f_functions.fetch(1))
        expect(f_method2[:fields].fetch(:forwarding)).to be(false)
        expect(f_method2[:fields].fetch(:return_variable)).to eql(return_value2.fetch(:id))
        expect(populated_blocks(f_method2).keys).to contain_exactly(:body)
        expect(f_method2[:blocks][:body][:reachable]).to be_nil
        expect(children(f_method2, :body).size).to eq(1)

        expect(f_method2_scope[:kind]).to eq(:scope)
        expect(f_method2_scope[:line]).to eql(3)
        expect(f_method2_scope[:fields].compact).to be_empty
        expect(populated_blocks(f_method2_scope).keys).to contain_exactly(:variables)
        expect(f_method2_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(f_method2_scope, :variables).size).to eq(2)

        expect(variable_definition_node3[:kind]).to eq(:variable_definition)
        expect(variable_definition_node3[:line]).to be_nil
        expect(variable_definition_node3[:fields].compact.size).to eq(2)
        expect(variable_definition_node3[:fields].fetch(:name)).to eq(:self)
        expect(variable_definition_node3[:fields].fetch(:type)).to eq(:Int64)
        expect(populated_blocks(variable_definition_node3)).to be_empty

        expect(return_value2[:kind]).to eq(:variable_definition)
        expect(return_value2[:line]).to be_nil
        expect(return_value2[:fields].compact.size).to eq(1)
        expect(return_value2[:fields].fetch(:type)).to eq(:Float)
        expect(populated_blocks(return_value2)).to be_empty

        expect(write_a[:kind]).to eq(:write)
        expect(write_a[:line]).to eql(5)
        expect(write_a[:fields].compact).to be_empty
        expect(populated_blocks(write_a).keys).to contain_exactly(:target, :value)
        expect(write_a[:blocks][:target][:reachable]).to be_nil
        expect(children(write_a, :target).size).to eq(1)

        expect(local_variable_target_node[:kind]).to eq(:local_variable_target)
        expect(local_variable_target_node[:line]).to eql(5)
        expect(local_variable_target_node[:fields].compact.size).to eq(1)
        expect(local_variable_target_node[:fields].fetch(:variable)).to eql(a_definition.fetch(:id))
        expect(populated_blocks(local_variable_target_node)).to be_empty
        expect(write_a[:blocks][:value][:reachable]).to be_nil
        expect(children(write_a, :value).size).to eq(1)

        expect(call_node[:kind]).to eq(:call)
        expect(call_node[:line]).to eql(5)
        expect(call_node[:fields].compact.size).to eq(6)
        expect(call_node[:fields].fetch(:name)).to eq(:f)
        expect(call_node[:fields].fetch(:safe_navigation)).to be(false)
        expect(call_node[:fields].fetch(:forwarding)).to be(false)
        expect(call_node[:fields].fetch(:attribute_write)).to be(false)
        expect(call_node[:fields].fetch(:callee)).to eql(f_method.fetch(:id))
        expect(call_node[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(call_node).keys).to contain_exactly(:receiver)
        expect(call_node[:blocks][:receiver][:reachable]).to be_nil
        expect(children(call_node, :receiver).size).to eq(1)

        expect(integer_node[:kind]).to eq(:integer)
        expect(integer_node[:line]).to eql(5)
        expect(integer_node[:fields].compact.size).to eq(1)
        expect(integer_node[:fields].fetch(:value)).to eql(1)
        expect(populated_blocks(integer_node)).to be_empty
      end
    end

    context "with a call of a native method that two rows accept with neither better than the other" do
      let(:source) { <<~RUBY }
        class Integer
          Primitive.native_def :g, function: :g_left, returns: Int, parameters: { left: Int64, right: Int }
          Primitive.native_def :g, function: :g_right, returns: Float, parameters: { left: Int, right: Int64 }
        end
        a = 1.g(1, 1)
      RUBY

      let(:integer_class) { statements.fetch(0) }
      let(:integer_class_scope) { children(integer_class, :body).fetch(0) }
      let(:g_method) { children(integer_class_scope, :body).fetch(0) }
      let(:g_method_scope) { children(g_method, :body).fetch(0) }
      let(:return_value) { children(g_method_scope, :variables).fetch(3) }
      let(:left_definition) { children(g_method_scope, :variables).fetch(1) }
      let(:right_definition) { children(g_method_scope, :variables).fetch(2) }
      let(:g_method2) { children(integer_class_scope, :body).fetch(1) }
      let(:g_method2_scope) { children(g_method2, :body).fetch(0) }
      let(:return_value2) { children(g_method2_scope, :variables).fetch(3) }
      let(:left_definition2) { children(g_method2_scope, :variables).fetch(1) }
      let(:right_definition2) { children(g_method2_scope, :variables).fetch(2) }
      let(:a_definition) { variable_definitions.fetch(1) }
      let(:write_a) { statements.fetch(1) }
      let(:g_call) { children(write_a, :value).fetch(0) }
      let(:constant_read_node) { children(integer_class, :constant_path).fetch(0) }
      let(:variable_definition_node) { children(integer_class_scope, :variables).fetch(0) }
      let(:parameter_node) { children(g_method, :positional_parameters).fetch(0) }
      let(:parameter_node2) { children(g_method, :positional_parameters).fetch(1) }
      let(:variable_definition_node2) { children(g_method_scope, :variables).fetch(0) }
      let(:parameter_node3) { children(g_method2, :positional_parameters).fetch(0) }
      let(:parameter_node4) { children(g_method2, :positional_parameters).fetch(1) }
      let(:variable_definition_node3) { children(g_method2_scope, :variables).fetch(0) }
      let(:local_variable_target_node) { children(write_a, :target).fetch(0) }
      let(:integer_node) { children(g_call, :receiver).fetch(0) }
      let(:argument_node) { children(g_call, :arguments).fetch(0) }
      let(:integer_node2) { children(argument_node, :value).fetch(0) }
      let(:argument_node2) { children(g_call, :arguments).fetch(1) }
      let(:integer_node3) { children(argument_node2, :value).fetch(0) }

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
        expect(children(integer_class_scope, :body).size).to eq(2)

        expect(g_method[:kind]).to eq(:method_definition)
        expect(g_method[:line]).to eql(2)
        expect(g_method[:fields].compact.size).to eq(5)
        expect(g_method[:fields].fetch(:name)).to eq(:g)
        expect(g_method[:fields].fetch(:kind)).to eq(:native_def)
        expect(g_method[:fields].fetch(:function)).to eq(:g_left)
        expect(g_method[:fields].fetch(:forwarding)).to be(false)
        expect(g_method[:fields].fetch(:return_variable)).to eql(return_value.fetch(:id))
        expect(populated_blocks(g_method).keys).to contain_exactly(:positional_parameters, :body)
        expect(g_method[:blocks][:positional_parameters][:reachable]).to be_nil
        expect(children(g_method, :positional_parameters).size).to eq(2)

        expect(parameter_node[:kind]).to eq(:parameter)
        expect(parameter_node[:line]).to eql(2)
        expect(parameter_node[:fields].compact.size).to eq(1)
        expect(parameter_node[:fields].fetch(:variable)).to eql(left_definition.fetch(:id))
        expect(populated_blocks(parameter_node)).to be_empty

        expect(parameter_node2[:kind]).to eq(:parameter)
        expect(parameter_node2[:line]).to eql(2)
        expect(parameter_node2[:fields].compact.size).to eq(1)
        expect(parameter_node2[:fields].fetch(:variable)).to eql(right_definition.fetch(:id))
        expect(populated_blocks(parameter_node2)).to be_empty
        expect(g_method[:blocks][:body][:reachable]).to be_nil
        expect(children(g_method, :body).size).to eq(1)

        expect(g_method_scope[:kind]).to eq(:scope)
        expect(g_method_scope[:line]).to eql(2)
        expect(g_method_scope[:fields].compact).to be_empty
        expect(populated_blocks(g_method_scope).keys).to contain_exactly(:variables)
        expect(g_method_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(g_method_scope, :variables).size).to eq(4)

        expect(variable_definition_node2[:kind]).to eq(:variable_definition)
        expect(variable_definition_node2[:line]).to be_nil
        expect(variable_definition_node2[:fields].compact.size).to eq(1)
        expect(variable_definition_node2[:fields].fetch(:name)).to eq(:self)
        expect(populated_blocks(variable_definition_node2)).to be_empty

        expect(left_definition[:kind]).to eq(:variable_definition)
        expect(left_definition[:line]).to be_nil
        expect(left_definition[:fields].compact.size).to eq(2)
        expect(left_definition[:fields].fetch(:name)).to eq(:left)
        expect(left_definition[:fields].fetch(:type)).to eq(:Int64)
        expect(populated_blocks(left_definition)).to be_empty

        expect(right_definition[:kind]).to eq(:variable_definition)
        expect(right_definition[:line]).to be_nil
        expect(right_definition[:fields].compact.size).to eq(2)
        expect(right_definition[:fields].fetch(:name)).to eq(:right)
        expect(right_definition[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(right_definition)).to be_empty

        expect(return_value[:kind]).to eq(:variable_definition)
        expect(return_value[:line]).to be_nil
        expect(return_value[:fields].compact.size).to eq(1)
        expect(return_value[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(return_value)).to be_empty

        expect(g_method2[:kind]).to eq(:method_definition)
        expect(g_method2[:line]).to eql(3)
        expect(g_method2[:fields].compact.size).to eq(5)
        expect(g_method2[:fields].fetch(:name)).to eq(:g)
        expect(g_method2[:fields].fetch(:kind)).to eq(:native_def)
        expect(g_method2[:fields].fetch(:function)).to eq(:g_right)
        expect(g_method2[:fields].fetch(:forwarding)).to be(false)
        expect(g_method2[:fields].fetch(:return_variable)).to eql(return_value2.fetch(:id))
        expect(populated_blocks(g_method2).keys).to contain_exactly(:positional_parameters, :body)
        expect(g_method2[:blocks][:positional_parameters][:reachable]).to be_nil
        expect(children(g_method2, :positional_parameters).size).to eq(2)

        expect(parameter_node3[:kind]).to eq(:parameter)
        expect(parameter_node3[:line]).to eql(3)
        expect(parameter_node3[:fields].compact.size).to eq(1)
        expect(parameter_node3[:fields].fetch(:variable)).to eql(left_definition2.fetch(:id))
        expect(populated_blocks(parameter_node3)).to be_empty

        expect(parameter_node4[:kind]).to eq(:parameter)
        expect(parameter_node4[:line]).to eql(3)
        expect(parameter_node4[:fields].compact.size).to eq(1)
        expect(parameter_node4[:fields].fetch(:variable)).to eql(right_definition2.fetch(:id))
        expect(populated_blocks(parameter_node4)).to be_empty
        expect(g_method2[:blocks][:body][:reachable]).to be_nil
        expect(children(g_method2, :body).size).to eq(1)

        expect(g_method2_scope[:kind]).to eq(:scope)
        expect(g_method2_scope[:line]).to eql(3)
        expect(g_method2_scope[:fields].compact).to be_empty
        expect(populated_blocks(g_method2_scope).keys).to contain_exactly(:variables)
        expect(g_method2_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(g_method2_scope, :variables).size).to eq(4)

        expect(variable_definition_node3[:kind]).to eq(:variable_definition)
        expect(variable_definition_node3[:line]).to be_nil
        expect(variable_definition_node3[:fields].compact.size).to eq(1)
        expect(variable_definition_node3[:fields].fetch(:name)).to eq(:self)
        expect(populated_blocks(variable_definition_node3)).to be_empty

        expect(left_definition2[:kind]).to eq(:variable_definition)
        expect(left_definition2[:line]).to be_nil
        expect(left_definition2[:fields].compact.size).to eq(2)
        expect(left_definition2[:fields].fetch(:name)).to eq(:left)
        expect(left_definition2[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(left_definition2)).to be_empty

        expect(right_definition2[:kind]).to eq(:variable_definition)
        expect(right_definition2[:line]).to be_nil
        expect(right_definition2[:fields].compact.size).to eq(2)
        expect(right_definition2[:fields].fetch(:name)).to eq(:right)
        expect(right_definition2[:fields].fetch(:type)).to eq(:Int64)
        expect(populated_blocks(right_definition2)).to be_empty

        expect(return_value2[:kind]).to eq(:variable_definition)
        expect(return_value2[:line]).to be_nil
        expect(return_value2[:fields].compact.size).to eq(1)
        expect(return_value2[:fields].fetch(:type)).to eq(:Float)
        expect(populated_blocks(return_value2)).to be_empty

        expect(write_a[:kind]).to eq(:write)
        expect(write_a[:line]).to eql(5)
        expect(write_a[:fields].compact).to be_empty
        expect(populated_blocks(write_a).keys).to contain_exactly(:target, :value)
        expect(write_a[:blocks][:target][:reachable]).to be_nil
        expect(children(write_a, :target).size).to eq(1)

        expect(local_variable_target_node[:kind]).to eq(:local_variable_target)
        expect(local_variable_target_node[:line]).to eql(5)
        expect(local_variable_target_node[:fields].compact.size).to eq(1)
        expect(local_variable_target_node[:fields].fetch(:variable)).to eql(a_definition.fetch(:id))
        expect(populated_blocks(local_variable_target_node)).to be_empty
        expect(children(write_a, :value).size).to eq(1)

        expect(g_call[:kind]).to eq(:call)
        expect(g_call[:line]).to eql(5)
        expect(g_call[:fields].compact.size).to eq(6)
        expect(g_call[:fields].fetch(:name)).to eq(:g)
        expect(g_call[:fields].fetch(:safe_navigation)).to be(false)
        expect(g_call[:fields].fetch(:forwarding)).to be(false)
        expect(g_call[:fields].fetch(:attribute_write)).to be(false)
        expect(g_call[:fields].fetch(:callee)).to eql(g_method2.fetch(:id))
        expect(g_call[:fields].fetch(:type)).to eq(:Float)
        expect(populated_blocks(g_call).keys).to contain_exactly(:receiver, :arguments)
        expect(g_call[:blocks][:receiver][:reachable]).to be_nil
        expect(children(g_call, :receiver).size).to eq(1)

        expect(integer_node[:kind]).to eq(:integer)
        expect(integer_node[:line]).to eql(5)
        expect(integer_node[:fields].compact.size).to eq(1)
        expect(integer_node[:fields].fetch(:value)).to eql(1)
        expect(populated_blocks(integer_node)).to be_empty
        expect(g_call[:blocks][:arguments][:reachable]).to be_nil
        expect(children(g_call, :arguments).size).to eq(2)

        expect(argument_node[:kind]).to eq(:argument)
        expect(argument_node[:line]).to eql(5)
        expect(argument_node[:fields].compact.size).to eq(1)
        expect(argument_node[:fields].fetch(:parameter)).to eql(left_definition2.fetch(:id))
        expect(populated_blocks(argument_node).keys).to contain_exactly(:value)
        expect(argument_node[:blocks][:value][:reachable]).to be_nil
        expect(children(argument_node, :value).size).to eq(1)

        expect(integer_node2[:kind]).to eq(:integer)
        expect(integer_node2[:line]).to eql(5)
        expect(integer_node2[:fields].compact.size).to eq(1)
        expect(integer_node2[:fields].fetch(:value)).to eql(1)
        expect(populated_blocks(integer_node2)).to be_empty

        expect(argument_node2[:kind]).to eq(:argument)
        expect(argument_node2[:line]).to eql(5)
        expect(argument_node2[:fields].compact.size).to eq(1)
        expect(argument_node2[:fields].fetch(:parameter)).to eql(right_definition2.fetch(:id))
        expect(populated_blocks(argument_node2).keys).to contain_exactly(:value)
        expect(argument_node2[:blocks][:value][:reachable]).to be_nil
        expect(children(argument_node2, :value).size).to eq(1)

        expect(integer_node3[:kind]).to eq(:integer)
        expect(integer_node3[:line]).to eql(5)
        expect(integer_node3[:fields].compact.size).to eq(1)
        expect(integer_node3[:fields].fetch(:value)).to eql(1)
        expect(populated_blocks(integer_node3)).to be_empty
      end
    end

    context "with a call of a native method that no row accepts" do
      let(:source) { <<~RUBY }
        class Integer
          Primitive.native_def :h, function: :h_float, returns: Float, parameters: { value: Float }
        end
        a = 1.h(1)
      RUBY

      let(:integer_class) { statements.fetch(0) }
      let(:integer_class_scope) { children(integer_class, :body).fetch(0) }
      let(:h_method) { children(integer_class_scope, :body).fetch(0) }
      let(:h_method_scope) { children(h_method, :body).fetch(0) }
      let(:return_value) { children(h_method_scope, :variables).fetch(2) }
      let(:value_definition) { children(h_method_scope, :variables).fetch(1) }
      let(:a_definition) { variable_definitions.fetch(1) }
      let(:write_a) { statements.fetch(1) }
      let(:constant_read_node) { children(integer_class, :constant_path).fetch(0) }
      let(:variable_definition_node) { children(integer_class_scope, :variables).fetch(0) }
      let(:parameter_node) { children(h_method, :positional_parameters).fetch(0) }
      let(:variable_definition_node2) { children(h_method_scope, :variables).fetch(0) }
      let(:local_variable_target_node) { children(write_a, :target).fetch(0) }
      let(:call_node) { children(write_a, :value).fetch(0) }
      let(:integer_node) { children(call_node, :receiver).fetch(0) }
      let(:argument_node) { children(call_node, :arguments).fetch(0) }
      let(:integer_node2) { children(argument_node, :value).fetch(0) }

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

        expect(h_method[:kind]).to eq(:method_definition)
        expect(h_method[:line]).to eql(2)
        expect(h_method[:fields].compact.size).to eq(5)
        expect(h_method[:fields].fetch(:name)).to eq(:h)
        expect(h_method[:fields].fetch(:kind)).to eq(:native_def)
        expect(h_method[:fields].fetch(:function)).to eq(:h_float)
        expect(h_method[:fields].fetch(:forwarding)).to be(false)
        expect(h_method[:fields].fetch(:return_variable)).to eql(return_value.fetch(:id))
        expect(populated_blocks(h_method).keys).to contain_exactly(:positional_parameters, :body)
        expect(h_method[:blocks][:positional_parameters][:reachable]).to be_nil
        expect(children(h_method, :positional_parameters).size).to eq(1)

        expect(parameter_node[:kind]).to eq(:parameter)
        expect(parameter_node[:line]).to eql(2)
        expect(parameter_node[:fields].compact.size).to eq(1)
        expect(parameter_node[:fields].fetch(:variable)).to eql(value_definition.fetch(:id))
        expect(populated_blocks(parameter_node)).to be_empty
        expect(h_method[:blocks][:body][:reachable]).to be_nil
        expect(children(h_method, :body).size).to eq(1)

        expect(h_method_scope[:kind]).to eq(:scope)
        expect(h_method_scope[:line]).to eql(2)
        expect(h_method_scope[:fields].compact).to be_empty
        expect(populated_blocks(h_method_scope).keys).to contain_exactly(:variables)
        expect(h_method_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(h_method_scope, :variables).size).to eq(3)

        expect(variable_definition_node2[:kind]).to eq(:variable_definition)
        expect(variable_definition_node2[:line]).to be_nil
        expect(variable_definition_node2[:fields].compact.size).to eq(1)
        expect(variable_definition_node2[:fields].fetch(:name)).to eq(:self)
        expect(populated_blocks(variable_definition_node2)).to be_empty

        expect(value_definition[:kind]).to eq(:variable_definition)
        expect(value_definition[:line]).to be_nil
        expect(value_definition[:fields].compact.size).to eq(2)
        expect(value_definition[:fields].fetch(:name)).to eq(:value)
        expect(value_definition[:fields].fetch(:type)).to eq(:Float)
        expect(populated_blocks(value_definition)).to be_empty

        expect(return_value[:kind]).to eq(:variable_definition)
        expect(return_value[:line]).to be_nil
        expect(return_value[:fields].compact.size).to eq(1)
        expect(return_value[:fields].fetch(:type)).to eq(:Float)
        expect(populated_blocks(return_value)).to be_empty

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
        expect(call_node[:fields].compact.size).to eq(5)
        expect(call_node[:fields].fetch(:failure_class)).to eq(:TypeError)
        expect(call_node[:fields].fetch(:name)).to eq(:h)
        expect(call_node[:fields].fetch(:safe_navigation)).to be(false)
        expect(call_node[:fields].fetch(:forwarding)).to be(false)
        expect(call_node[:fields].fetch(:attribute_write)).to be(false)
        expect(populated_blocks(call_node).keys).to contain_exactly(:receiver, :arguments)
        expect(call_node[:blocks][:receiver][:reachable]).to be_nil
        expect(children(call_node, :receiver).size).to eq(1)

        expect(integer_node[:kind]).to eq(:integer)
        expect(integer_node[:line]).to eql(4)
        expect(integer_node[:fields].compact.size).to eq(1)
        expect(integer_node[:fields].fetch(:value)).to eql(1)
        expect(populated_blocks(integer_node)).to be_empty
        expect(call_node[:blocks][:arguments][:reachable]).to be_nil
        expect(children(call_node, :arguments).size).to eq(1)

        expect(argument_node[:kind]).to eq(:argument)
        expect(argument_node[:line]).to eql(4)
        expect(argument_node[:fields].compact).to be_empty
        expect(populated_blocks(argument_node).keys).to contain_exactly(:value)
        expect(argument_node[:blocks][:value][:reachable]).to be_nil
        expect(children(argument_node, :value).size).to eq(1)

        expect(integer_node2[:kind]).to eq(:integer)
        expect(integer_node2[:line]).to eql(4)
        expect(integer_node2[:fields].compact.size).to eq(1)
        expect(integer_node2[:fields].fetch(:value)).to eql(1)
        expect(populated_blocks(integer_node2)).to be_empty
      end
    end

    context "with calls of native methods with an argument that may be nil, one with a row for nil and one without" do
      let(:source) { <<~RUBY }
        class Integer
          Primitive.native_def :add, function: :add_int, returns: Int, parameters: { other: Int }
          Primitive.native_def :add, function: :add_nil, returns: nil, parameters: { other: nil }
          Primitive.native_def :sub, function: :sub_int, returns: Int, parameters: { other: Int }
        end
        t = true
        a = (t ? 1 : nil)
        r = 2.add(a)
        s = 2.sub(a)
      RUBY

      let(:integer_class) { statements.fetch(0) }
      let(:integer_class_scope) { children(integer_class, :body).fetch(0) }
      let(:add_method) { children(integer_class_scope, :body).fetch(0) }
      let(:add_method_scope) { children(add_method, :body).fetch(0) }
      let(:return_value) { children(add_method_scope, :variables).fetch(2) }
      let(:other_definition) { children(add_method_scope, :variables).fetch(1) }
      let(:add_method2) { children(integer_class_scope, :body).fetch(1) }
      let(:add_method2_scope) { children(add_method2, :body).fetch(0) }
      let(:return_value2) { children(add_method2_scope, :variables).fetch(2) }
      let(:other_definition2) { children(add_method2_scope, :variables).fetch(1) }
      let(:sub_method) { children(integer_class_scope, :body).fetch(2) }
      let(:sub_method_scope) { children(sub_method, :body).fetch(0) }
      let(:return_value3) { children(sub_method_scope, :variables).fetch(2) }
      let(:other_definition3) { children(sub_method_scope, :variables).fetch(1) }
      let(:t_definition) { variable_definitions.fetch(1) }
      let(:a_definition) { variable_definitions.fetch(2) }
      let(:r_definition) { variable_definitions.fetch(3) }
      let(:s_definition) { variable_definitions.fetch(4) }
      let(:write_t) { statements.fetch(1) }
      let(:write_a) { statements.fetch(2) }
      let(:write_r) { statements.fetch(3) }
      let(:add_call) { children(write_r, :value).fetch(0) }
      let(:write_s) { statements.fetch(4) }
      let(:sub_call) { children(write_s, :value).fetch(0) }
      let(:constant_read_node) { children(integer_class, :constant_path).fetch(0) }
      let(:variable_definition_node) { children(integer_class_scope, :variables).fetch(0) }
      let(:parameter_node) { children(add_method, :positional_parameters).fetch(0) }
      let(:variable_definition_node2) { children(add_method_scope, :variables).fetch(0) }
      let(:parameter_node2) { children(add_method2, :positional_parameters).fetch(0) }
      let(:variable_definition_node3) { children(add_method2_scope, :variables).fetch(0) }
      let(:parameter_node3) { children(sub_method, :positional_parameters).fetch(0) }
      let(:variable_definition_node4) { children(sub_method_scope, :variables).fetch(0) }
      let(:local_variable_target_node) { children(write_t, :target).fetch(0) }
      let(:true_kind_node) { children(write_t, :value).fetch(0) }
      let(:local_variable_target_node2) { children(write_a, :target).fetch(0) }
      let(:if_node) { children(write_a, :value).fetch(0) }
      let(:local_variable_read_node) { children(if_node, :predicate).fetch(0) }
      let(:integer_node) { children(if_node, :statements).fetch(0) }
      let(:nil_node) { children(if_node, :subsequent).fetch(0) }
      let(:local_variable_target_node3) { children(write_r, :target).fetch(0) }
      let(:integer_node2) { children(add_call, :receiver).fetch(0) }
      let(:argument_node) { children(add_call, :arguments).fetch(0) }
      let(:local_variable_read_node2) { children(argument_node, :value).fetch(0) }
      let(:nil_argument_path_node) { children(add_call, :nil_argument_paths).fetch(0) }
      let(:local_variable_target_node4) { children(write_s, :target).fetch(0) }
      let(:integer_node3) { children(sub_call, :receiver).fetch(0) }
      let(:argument_node2) { children(sub_call, :arguments).fetch(0) }
      let(:local_variable_read_node3) { children(argument_node2, :value).fetch(0) }
      let(:nil_argument_path_node2) { children(sub_call, :nil_argument_paths).fetch(0) }

      it do # rubocop:disable Metrics/BlockLength
        expect(variable_definitions.size).to eq(5)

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

        expect(a_definition[:kind]).to eq(:variable_definition)
        expect(a_definition[:line]).to be_nil
        expect(a_definition[:fields].compact.size).to eq(2)
        expect(a_definition[:fields].fetch(:name)).to eq(:a)
        expect(a_definition[:fields].fetch(:type)).to eq(:Int32?)
        expect(populated_blocks(a_definition)).to be_empty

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
        expect(statements.size).to eq(5)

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
        expect(children(integer_class_scope, :body).size).to eq(3)

        expect(add_method[:kind]).to eq(:method_definition)
        expect(add_method[:line]).to eql(2)
        expect(add_method[:fields].compact.size).to eq(5)
        expect(add_method[:fields].fetch(:name)).to eq(:add)
        expect(add_method[:fields].fetch(:kind)).to eq(:native_def)
        expect(add_method[:fields].fetch(:function)).to eq(:add_int)
        expect(add_method[:fields].fetch(:forwarding)).to be(false)
        expect(add_method[:fields].fetch(:return_variable)).to eql(return_value.fetch(:id))
        expect(populated_blocks(add_method).keys).to contain_exactly(:positional_parameters, :body)
        expect(add_method[:blocks][:positional_parameters][:reachable]).to be_nil
        expect(children(add_method, :positional_parameters).size).to eq(1)

        expect(parameter_node[:kind]).to eq(:parameter)
        expect(parameter_node[:line]).to eql(2)
        expect(parameter_node[:fields].compact.size).to eq(1)
        expect(parameter_node[:fields].fetch(:variable)).to eql(other_definition.fetch(:id))
        expect(populated_blocks(parameter_node)).to be_empty
        expect(add_method[:blocks][:body][:reachable]).to be_nil
        expect(children(add_method, :body).size).to eq(1)

        expect(add_method_scope[:kind]).to eq(:scope)
        expect(add_method_scope[:line]).to eql(2)
        expect(add_method_scope[:fields].compact).to be_empty
        expect(populated_blocks(add_method_scope).keys).to contain_exactly(:variables)
        expect(add_method_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(add_method_scope, :variables).size).to eq(3)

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

        expect(add_method2[:kind]).to eq(:method_definition)
        expect(add_method2[:line]).to eql(3)
        expect(add_method2[:fields].compact.size).to eq(5)
        expect(add_method2[:fields].fetch(:name)).to eq(:add)
        expect(add_method2[:fields].fetch(:kind)).to eq(:native_def)
        expect(add_method2[:fields].fetch(:function)).to eq(:add_nil)
        expect(add_method2[:fields].fetch(:forwarding)).to be(false)
        expect(add_method2[:fields].fetch(:return_variable)).to eql(return_value2.fetch(:id))
        expect(populated_blocks(add_method2).keys).to contain_exactly(:positional_parameters, :body)
        expect(add_method2[:blocks][:positional_parameters][:reachable]).to be_nil
        expect(children(add_method2, :positional_parameters).size).to eq(1)

        expect(parameter_node2[:kind]).to eq(:parameter)
        expect(parameter_node2[:line]).to eql(3)
        expect(parameter_node2[:fields].compact.size).to eq(1)
        expect(parameter_node2[:fields].fetch(:variable)).to eql(other_definition2.fetch(:id))
        expect(populated_blocks(parameter_node2)).to be_empty
        expect(add_method2[:blocks][:body][:reachable]).to be_nil
        expect(children(add_method2, :body).size).to eq(1)

        expect(add_method2_scope[:kind]).to eq(:scope)
        expect(add_method2_scope[:line]).to eql(3)
        expect(add_method2_scope[:fields].compact).to be_empty
        expect(populated_blocks(add_method2_scope).keys).to contain_exactly(:variables)
        expect(add_method2_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(add_method2_scope, :variables).size).to eq(3)

        expect(variable_definition_node3[:kind]).to eq(:variable_definition)
        expect(variable_definition_node3[:line]).to be_nil
        expect(variable_definition_node3[:fields].compact.size).to eq(1)
        expect(variable_definition_node3[:fields].fetch(:name)).to eq(:self)
        expect(populated_blocks(variable_definition_node3)).to be_empty

        expect(other_definition2[:kind]).to eq(:variable_definition)
        expect(other_definition2[:line]).to be_nil
        expect(other_definition2[:fields].compact.size).to eq(2)
        expect(other_definition2[:fields].fetch(:name)).to eq(:other)
        expect(other_definition2[:fields].fetch(:type)).to eq(:nil)
        expect(populated_blocks(other_definition2)).to be_empty

        expect(return_value2[:kind]).to eq(:variable_definition)
        expect(return_value2[:line]).to be_nil
        expect(return_value2[:fields].compact.size).to eq(1)
        expect(return_value2[:fields].fetch(:type)).to eq(:nil)
        expect(populated_blocks(return_value2)).to be_empty

        expect(sub_method[:kind]).to eq(:method_definition)
        expect(sub_method[:line]).to eql(4)
        expect(sub_method[:fields].compact.size).to eq(5)
        expect(sub_method[:fields].fetch(:name)).to eq(:sub)
        expect(sub_method[:fields].fetch(:kind)).to eq(:native_def)
        expect(sub_method[:fields].fetch(:function)).to eq(:sub_int)
        expect(sub_method[:fields].fetch(:forwarding)).to be(false)
        expect(sub_method[:fields].fetch(:return_variable)).to eql(return_value3.fetch(:id))
        expect(populated_blocks(sub_method).keys).to contain_exactly(:positional_parameters, :body)
        expect(sub_method[:blocks][:positional_parameters][:reachable]).to be_nil
        expect(children(sub_method, :positional_parameters).size).to eq(1)

        expect(parameter_node3[:kind]).to eq(:parameter)
        expect(parameter_node3[:line]).to eql(4)
        expect(parameter_node3[:fields].compact.size).to eq(1)
        expect(parameter_node3[:fields].fetch(:variable)).to eql(other_definition3.fetch(:id))
        expect(populated_blocks(parameter_node3)).to be_empty
        expect(sub_method[:blocks][:body][:reachable]).to be_nil
        expect(children(sub_method, :body).size).to eq(1)

        expect(sub_method_scope[:kind]).to eq(:scope)
        expect(sub_method_scope[:line]).to eql(4)
        expect(sub_method_scope[:fields].compact).to be_empty
        expect(populated_blocks(sub_method_scope).keys).to contain_exactly(:variables)
        expect(sub_method_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(sub_method_scope, :variables).size).to eq(3)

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

        expect(write_a[:kind]).to eq(:write)
        expect(write_a[:line]).to eql(7)
        expect(write_a[:fields].compact).to be_empty
        expect(populated_blocks(write_a).keys).to contain_exactly(:target, :value)
        expect(write_a[:blocks][:target][:reachable]).to be_nil
        expect(children(write_a, :target).size).to eq(1)

        expect(local_variable_target_node2[:kind]).to eq(:local_variable_target)
        expect(local_variable_target_node2[:line]).to eql(7)
        expect(local_variable_target_node2[:fields].compact.size).to eq(1)
        expect(local_variable_target_node2[:fields].fetch(:variable)).to eql(a_definition.fetch(:id))
        expect(populated_blocks(local_variable_target_node2)).to be_empty
        expect(write_a[:blocks][:value][:reachable]).to be_nil
        expect(children(write_a, :value).size).to eq(1)

        expect(if_node[:kind]).to eq(:if)
        expect(if_node[:line]).to eql(7)
        expect(if_node[:fields].compact.size).to eq(1)
        expect(if_node[:fields].fetch(:type)).to eq(:Int32?)
        expect(populated_blocks(if_node).keys).to contain_exactly(:predicate, :statements, :subsequent)
        expect(if_node[:blocks][:predicate][:reachable]).to be_nil
        expect(children(if_node, :predicate).size).to eq(1)

        expect(local_variable_read_node[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node[:line]).to eql(7)
        expect(local_variable_read_node[:fields].compact.size).to eq(2)
        expect(local_variable_read_node[:fields].fetch(:variable)).to eql(t_definition.fetch(:id))
        expect(local_variable_read_node[:fields].fetch(:type)).to eq(:Bool)
        expect(populated_blocks(local_variable_read_node)).to be_empty
        expect(if_node[:blocks][:statements][:reachable]).to be(true)
        expect(children(if_node, :statements).size).to eq(1)

        expect(integer_node[:kind]).to eq(:integer)
        expect(integer_node[:line]).to eql(7)
        expect(integer_node[:fields].compact.size).to eq(1)
        expect(integer_node[:fields].fetch(:value)).to eql(1)
        expect(populated_blocks(integer_node)).to be_empty
        expect(if_node[:blocks][:subsequent][:reachable]).to be(true)
        expect(children(if_node, :subsequent).size).to eq(1)

        expect(nil_node[:kind]).to eq(:nil)
        expect(nil_node[:line]).to eql(7)
        expect(nil_node[:fields].compact).to be_empty
        expect(populated_blocks(nil_node)).to be_empty

        expect(write_r[:kind]).to eq(:write)
        expect(write_r[:line]).to eql(8)
        expect(write_r[:fields].compact).to be_empty
        expect(populated_blocks(write_r).keys).to contain_exactly(:target, :value)
        expect(write_r[:blocks][:target][:reachable]).to be_nil
        expect(children(write_r, :target).size).to eq(1)

        expect(local_variable_target_node3[:kind]).to eq(:local_variable_target)
        expect(local_variable_target_node3[:line]).to eql(8)
        expect(local_variable_target_node3[:fields].compact.size).to eq(1)
        expect(local_variable_target_node3[:fields].fetch(:variable)).to eql(r_definition.fetch(:id))
        expect(populated_blocks(local_variable_target_node3)).to be_empty
        expect(children(write_r, :value).size).to eq(1)

        expect(add_call[:kind]).to eq(:call)
        expect(add_call[:line]).to eql(8)
        expect(add_call[:fields].compact.size).to eq(6)
        expect(add_call[:fields].fetch(:name)).to eq(:add)
        expect(add_call[:fields].fetch(:safe_navigation)).to be(false)
        expect(add_call[:fields].fetch(:forwarding)).to be(false)
        expect(add_call[:fields].fetch(:attribute_write)).to be(false)
        expect(add_call[:fields].fetch(:callee)).to eql(add_method.fetch(:id))
        expect(add_call[:fields].fetch(:type)).to eq(:Int32?)
        expect(populated_blocks(add_call).keys).to contain_exactly(:receiver, :arguments, :nil_argument_paths)
        expect(add_call[:blocks][:receiver][:reachable]).to be_nil
        expect(children(add_call, :receiver).size).to eq(1)

        expect(integer_node2[:kind]).to eq(:integer)
        expect(integer_node2[:line]).to eql(8)
        expect(integer_node2[:fields].compact.size).to eq(1)
        expect(integer_node2[:fields].fetch(:value)).to eql(2)
        expect(populated_blocks(integer_node2)).to be_empty
        expect(add_call[:blocks][:arguments][:reachable]).to be_nil
        expect(children(add_call, :arguments).size).to eq(1)

        expect(argument_node[:kind]).to eq(:argument)
        expect(argument_node[:line]).to eql(8)
        expect(argument_node[:fields].compact.size).to eq(1)
        expect(argument_node[:fields].fetch(:parameter)).to eql(other_definition.fetch(:id))
        expect(populated_blocks(argument_node).keys).to contain_exactly(:value)
        expect(argument_node[:blocks][:value][:reachable]).to be_nil
        expect(children(argument_node, :value).size).to eq(1)

        expect(local_variable_read_node2[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node2[:line]).to eql(8)
        expect(local_variable_read_node2[:fields].compact.size).to eq(2)
        expect(local_variable_read_node2[:fields].fetch(:variable)).to eql(a_definition.fetch(:id))
        expect(local_variable_read_node2[:fields].fetch(:type)).to eq(:Int32?)
        expect(populated_blocks(local_variable_read_node2)).to be_empty
        expect(add_call[:blocks][:nil_argument_paths][:reachable]).to be_nil
        expect(children(add_call, :nil_argument_paths).size).to eq(1)

        expect(nil_argument_path_node[:kind]).to eq(:nil_argument_path)
        expect(nil_argument_path_node[:line]).to eql(8)
        expect(nil_argument_path_node[:fields].compact.size).to eq(2)
        expect(nil_argument_path_node[:fields].fetch(:nil_arguments)).to match([eql(0)])
        expect(nil_argument_path_node[:fields].fetch(:callee)).to eql(add_method2.fetch(:id))
        expect(populated_blocks(nil_argument_path_node)).to be_empty

        expect(write_s[:kind]).to eq(:write)
        expect(write_s[:line]).to eql(9)
        expect(write_s[:fields].compact).to be_empty
        expect(populated_blocks(write_s).keys).to contain_exactly(:target, :value)
        expect(write_s[:blocks][:target][:reachable]).to be_nil
        expect(children(write_s, :target).size).to eq(1)

        expect(local_variable_target_node4[:kind]).to eq(:local_variable_target)
        expect(local_variable_target_node4[:line]).to eql(9)
        expect(local_variable_target_node4[:fields].compact.size).to eq(1)
        expect(local_variable_target_node4[:fields].fetch(:variable)).to eql(s_definition.fetch(:id))
        expect(populated_blocks(local_variable_target_node4)).to be_empty
        expect(children(write_s, :value).size).to eq(1)

        expect(sub_call[:kind]).to eq(:call)
        expect(sub_call[:line]).to eql(9)
        expect(sub_call[:fields].compact.size).to eq(6)
        expect(sub_call[:fields].fetch(:name)).to eq(:sub)
        expect(sub_call[:fields].fetch(:safe_navigation)).to be(false)
        expect(sub_call[:fields].fetch(:forwarding)).to be(false)
        expect(sub_call[:fields].fetch(:attribute_write)).to be(false)
        expect(sub_call[:fields].fetch(:callee)).to eql(sub_method.fetch(:id))
        expect(sub_call[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(sub_call).keys).to contain_exactly(:receiver, :arguments, :nil_argument_paths)
        expect(sub_call[:blocks][:receiver][:reachable]).to be_nil
        expect(children(sub_call, :receiver).size).to eq(1)

        expect(integer_node3[:kind]).to eq(:integer)
        expect(integer_node3[:line]).to eql(9)
        expect(integer_node3[:fields].compact.size).to eq(1)
        expect(integer_node3[:fields].fetch(:value)).to eql(2)
        expect(populated_blocks(integer_node3)).to be_empty
        expect(sub_call[:blocks][:arguments][:reachable]).to be_nil
        expect(children(sub_call, :arguments).size).to eq(1)

        expect(argument_node2[:kind]).to eq(:argument)
        expect(argument_node2[:line]).to eql(9)
        expect(argument_node2[:fields].compact.size).to eq(1)
        expect(argument_node2[:fields].fetch(:parameter)).to eql(other_definition3.fetch(:id))
        expect(populated_blocks(argument_node2).keys).to contain_exactly(:value)
        expect(argument_node2[:blocks][:value][:reachable]).to be_nil
        expect(children(argument_node2, :value).size).to eq(1)

        expect(local_variable_read_node3[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node3[:line]).to eql(9)
        expect(local_variable_read_node3[:fields].compact.size).to eq(2)
        expect(local_variable_read_node3[:fields].fetch(:variable)).to eql(a_definition.fetch(:id))
        expect(local_variable_read_node3[:fields].fetch(:type)).to eq(:Int32?)
        expect(populated_blocks(local_variable_read_node3)).to be_empty
        expect(sub_call[:blocks][:nil_argument_paths][:reachable]).to be_nil
        expect(children(sub_call, :nil_argument_paths).size).to eq(1)

        expect(nil_argument_path_node2[:kind]).to eq(:nil_argument_path)
        expect(nil_argument_path_node2[:line]).to eql(9)
        expect(nil_argument_path_node2[:fields].compact.size).to eq(1)
        expect(nil_argument_path_node2[:fields].fetch(:nil_arguments)).to match([eql(0)])
        expect(populated_blocks(nil_argument_path_node2)).to be_empty
      end
    end

    context "with a call of a native method with two arguments that may be nil and a row for nil in the first" do
      let(:source) { <<~RUBY }
        class Integer
          Primitive.native_def :pair, function: :pair_int, returns: Int, parameters: { x: Int, y: Int }
          Primitive.native_def :pair, function: :pair_nil, returns: Int, parameters: { x: nil, y: Int }
        end
        t = true
        a = (t ? 1 : nil)
        r = 2.pair(a, a)
      RUBY

      let(:integer_class) { statements.fetch(0) }
      let(:integer_class_scope) { children(integer_class, :body).fetch(0) }
      let(:pair_method) { children(integer_class_scope, :body).fetch(0) }
      let(:pair_method_scope) { children(pair_method, :body).fetch(0) }
      let(:return_value) { children(pair_method_scope, :variables).fetch(3) }
      let(:x_definition) { children(pair_method_scope, :variables).fetch(1) }
      let(:y_definition) { children(pair_method_scope, :variables).fetch(2) }
      let(:pair_method2) { children(integer_class_scope, :body).fetch(1) }
      let(:pair_method2_scope) { children(pair_method2, :body).fetch(0) }
      let(:return_value2) { children(pair_method2_scope, :variables).fetch(3) }
      let(:x_definition2) { children(pair_method2_scope, :variables).fetch(1) }
      let(:y_definition2) { children(pair_method2_scope, :variables).fetch(2) }
      let(:t_definition) { variable_definitions.fetch(1) }
      let(:a_definition) { variable_definitions.fetch(2) }
      let(:r_definition) { variable_definitions.fetch(3) }
      let(:write_t) { statements.fetch(1) }
      let(:write_a) { statements.fetch(2) }
      let(:write_r) { statements.fetch(3) }
      let(:pair_call) { children(write_r, :value).fetch(0) }
      let(:constant_read_node) { children(integer_class, :constant_path).fetch(0) }
      let(:variable_definition_node) { children(integer_class_scope, :variables).fetch(0) }
      let(:parameter_node) { children(pair_method, :positional_parameters).fetch(0) }
      let(:parameter_node2) { children(pair_method, :positional_parameters).fetch(1) }
      let(:variable_definition_node2) { children(pair_method_scope, :variables).fetch(0) }
      let(:parameter_node3) { children(pair_method2, :positional_parameters).fetch(0) }
      let(:parameter_node4) { children(pair_method2, :positional_parameters).fetch(1) }
      let(:variable_definition_node3) { children(pair_method2_scope, :variables).fetch(0) }
      let(:local_variable_target_node) { children(write_t, :target).fetch(0) }
      let(:true_kind_node) { children(write_t, :value).fetch(0) }
      let(:local_variable_target_node2) { children(write_a, :target).fetch(0) }
      let(:if_node) { children(write_a, :value).fetch(0) }
      let(:local_variable_read_node) { children(if_node, :predicate).fetch(0) }
      let(:integer_node) { children(if_node, :statements).fetch(0) }
      let(:nil_node) { children(if_node, :subsequent).fetch(0) }
      let(:local_variable_target_node3) { children(write_r, :target).fetch(0) }
      let(:integer_node2) { children(pair_call, :receiver).fetch(0) }
      let(:nil_argument_path_node) { children(pair_call, :nil_argument_paths).fetch(0) }
      let(:nil_argument_path_node2) { children(pair_call, :nil_argument_paths).fetch(1) }
      let(:nil_argument_path_node3) { children(pair_call, :nil_argument_paths).fetch(2) }
      let(:argument_node) { children(pair_call, :arguments).fetch(0) }
      let(:local_variable_read_node2) { children(argument_node, :value).fetch(0) }
      let(:argument_node2) { children(pair_call, :arguments).fetch(1) }
      let(:local_variable_read_node3) { children(argument_node2, :value).fetch(0) }

      it do # rubocop:disable Metrics/BlockLength
        expect(variable_definitions.size).to eq(4)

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

        expect(a_definition[:kind]).to eq(:variable_definition)
        expect(a_definition[:line]).to be_nil
        expect(a_definition[:fields].compact.size).to eq(2)
        expect(a_definition[:fields].fetch(:name)).to eq(:a)
        expect(a_definition[:fields].fetch(:type)).to eq(:Int32?)
        expect(populated_blocks(a_definition)).to be_empty

        expect(r_definition[:kind]).to eq(:variable_definition)
        expect(r_definition[:line]).to be_nil
        expect(r_definition[:fields].compact.size).to eq(2)
        expect(r_definition[:fields].fetch(:name)).to eq(:r)
        expect(r_definition[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(r_definition)).to be_empty
        expect(statements.size).to eq(4)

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
        expect(children(integer_class_scope, :body).size).to eq(2)

        expect(pair_method[:kind]).to eq(:method_definition)
        expect(pair_method[:line]).to eql(2)
        expect(pair_method[:fields].compact.size).to eq(5)
        expect(pair_method[:fields].fetch(:name)).to eq(:pair)
        expect(pair_method[:fields].fetch(:kind)).to eq(:native_def)
        expect(pair_method[:fields].fetch(:function)).to eq(:pair_int)
        expect(pair_method[:fields].fetch(:forwarding)).to be(false)
        expect(pair_method[:fields].fetch(:return_variable)).to eql(return_value.fetch(:id))
        expect(populated_blocks(pair_method).keys).to contain_exactly(:positional_parameters, :body)
        expect(pair_method[:blocks][:positional_parameters][:reachable]).to be_nil
        expect(children(pair_method, :positional_parameters).size).to eq(2)

        expect(parameter_node[:kind]).to eq(:parameter)
        expect(parameter_node[:line]).to eql(2)
        expect(parameter_node[:fields].compact.size).to eq(1)
        expect(parameter_node[:fields].fetch(:variable)).to eql(x_definition.fetch(:id))
        expect(populated_blocks(parameter_node)).to be_empty

        expect(parameter_node2[:kind]).to eq(:parameter)
        expect(parameter_node2[:line]).to eql(2)
        expect(parameter_node2[:fields].compact.size).to eq(1)
        expect(parameter_node2[:fields].fetch(:variable)).to eql(y_definition.fetch(:id))
        expect(populated_blocks(parameter_node2)).to be_empty
        expect(pair_method[:blocks][:body][:reachable]).to be_nil
        expect(children(pair_method, :body).size).to eq(1)

        expect(pair_method_scope[:kind]).to eq(:scope)
        expect(pair_method_scope[:line]).to eql(2)
        expect(pair_method_scope[:fields].compact).to be_empty
        expect(populated_blocks(pair_method_scope).keys).to contain_exactly(:variables)
        expect(pair_method_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(pair_method_scope, :variables).size).to eq(4)

        expect(variable_definition_node2[:kind]).to eq(:variable_definition)
        expect(variable_definition_node2[:line]).to be_nil
        expect(variable_definition_node2[:fields].compact.size).to eq(1)
        expect(variable_definition_node2[:fields].fetch(:name)).to eq(:self)
        expect(populated_blocks(variable_definition_node2)).to be_empty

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

        expect(return_value[:kind]).to eq(:variable_definition)
        expect(return_value[:line]).to be_nil
        expect(return_value[:fields].compact.size).to eq(1)
        expect(return_value[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(return_value)).to be_empty

        expect(pair_method2[:kind]).to eq(:method_definition)
        expect(pair_method2[:line]).to eql(3)
        expect(pair_method2[:fields].compact.size).to eq(5)
        expect(pair_method2[:fields].fetch(:name)).to eq(:pair)
        expect(pair_method2[:fields].fetch(:kind)).to eq(:native_def)
        expect(pair_method2[:fields].fetch(:function)).to eq(:pair_nil)
        expect(pair_method2[:fields].fetch(:forwarding)).to be(false)
        expect(pair_method2[:fields].fetch(:return_variable)).to eql(return_value2.fetch(:id))
        expect(populated_blocks(pair_method2).keys).to contain_exactly(:positional_parameters, :body)
        expect(pair_method2[:blocks][:positional_parameters][:reachable]).to be_nil
        expect(children(pair_method2, :positional_parameters).size).to eq(2)

        expect(parameter_node3[:kind]).to eq(:parameter)
        expect(parameter_node3[:line]).to eql(3)
        expect(parameter_node3[:fields].compact.size).to eq(1)
        expect(parameter_node3[:fields].fetch(:variable)).to eql(x_definition2.fetch(:id))
        expect(populated_blocks(parameter_node3)).to be_empty

        expect(parameter_node4[:kind]).to eq(:parameter)
        expect(parameter_node4[:line]).to eql(3)
        expect(parameter_node4[:fields].compact.size).to eq(1)
        expect(parameter_node4[:fields].fetch(:variable)).to eql(y_definition2.fetch(:id))
        expect(populated_blocks(parameter_node4)).to be_empty
        expect(pair_method2[:blocks][:body][:reachable]).to be_nil
        expect(children(pair_method2, :body).size).to eq(1)

        expect(pair_method2_scope[:kind]).to eq(:scope)
        expect(pair_method2_scope[:line]).to eql(3)
        expect(pair_method2_scope[:fields].compact).to be_empty
        expect(populated_blocks(pair_method2_scope).keys).to contain_exactly(:variables)
        expect(pair_method2_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(pair_method2_scope, :variables).size).to eq(4)

        expect(variable_definition_node3[:kind]).to eq(:variable_definition)
        expect(variable_definition_node3[:line]).to be_nil
        expect(variable_definition_node3[:fields].compact.size).to eq(1)
        expect(variable_definition_node3[:fields].fetch(:name)).to eq(:self)
        expect(populated_blocks(variable_definition_node3)).to be_empty

        expect(x_definition2[:kind]).to eq(:variable_definition)
        expect(x_definition2[:line]).to be_nil
        expect(x_definition2[:fields].compact.size).to eq(2)
        expect(x_definition2[:fields].fetch(:name)).to eq(:x)
        expect(x_definition2[:fields].fetch(:type)).to eq(:nil)
        expect(populated_blocks(x_definition2)).to be_empty

        expect(y_definition2[:kind]).to eq(:variable_definition)
        expect(y_definition2[:line]).to be_nil
        expect(y_definition2[:fields].compact.size).to eq(2)
        expect(y_definition2[:fields].fetch(:name)).to eq(:y)
        expect(y_definition2[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(y_definition2)).to be_empty

        expect(return_value2[:kind]).to eq(:variable_definition)
        expect(return_value2[:line]).to be_nil
        expect(return_value2[:fields].compact.size).to eq(1)
        expect(return_value2[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(return_value2)).to be_empty

        expect(write_t[:kind]).to eq(:write)
        expect(write_t[:line]).to eql(5)
        expect(write_t[:fields].compact).to be_empty
        expect(populated_blocks(write_t).keys).to contain_exactly(:target, :value)
        expect(write_t[:blocks][:target][:reachable]).to be_nil
        expect(children(write_t, :target).size).to eq(1)

        expect(local_variable_target_node[:kind]).to eq(:local_variable_target)
        expect(local_variable_target_node[:line]).to eql(5)
        expect(local_variable_target_node[:fields].compact.size).to eq(1)
        expect(local_variable_target_node[:fields].fetch(:variable)).to eql(t_definition.fetch(:id))
        expect(populated_blocks(local_variable_target_node)).to be_empty
        expect(write_t[:blocks][:value][:reachable]).to be_nil
        expect(children(write_t, :value).size).to eq(1)

        expect(true_kind_node[:kind]).to eq(true_kind)
        expect(true_kind_node[:line]).to eql(5)
        expect(true_kind_node[:fields].compact).to be_empty
        expect(populated_blocks(true_kind_node)).to be_empty

        expect(write_a[:kind]).to eq(:write)
        expect(write_a[:line]).to eql(6)
        expect(write_a[:fields].compact).to be_empty
        expect(populated_blocks(write_a).keys).to contain_exactly(:target, :value)
        expect(write_a[:blocks][:target][:reachable]).to be_nil
        expect(children(write_a, :target).size).to eq(1)

        expect(local_variable_target_node2[:kind]).to eq(:local_variable_target)
        expect(local_variable_target_node2[:line]).to eql(6)
        expect(local_variable_target_node2[:fields].compact.size).to eq(1)
        expect(local_variable_target_node2[:fields].fetch(:variable)).to eql(a_definition.fetch(:id))
        expect(populated_blocks(local_variable_target_node2)).to be_empty
        expect(write_a[:blocks][:value][:reachable]).to be_nil
        expect(children(write_a, :value).size).to eq(1)

        expect(if_node[:kind]).to eq(:if)
        expect(if_node[:line]).to eql(6)
        expect(if_node[:fields].compact.size).to eq(1)
        expect(if_node[:fields].fetch(:type)).to eq(:Int32?)
        expect(populated_blocks(if_node).keys).to contain_exactly(:predicate, :statements, :subsequent)
        expect(if_node[:blocks][:predicate][:reachable]).to be_nil
        expect(children(if_node, :predicate).size).to eq(1)

        expect(local_variable_read_node[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node[:line]).to eql(6)
        expect(local_variable_read_node[:fields].compact.size).to eq(2)
        expect(local_variable_read_node[:fields].fetch(:variable)).to eql(t_definition.fetch(:id))
        expect(local_variable_read_node[:fields].fetch(:type)).to eq(:Bool)
        expect(populated_blocks(local_variable_read_node)).to be_empty
        expect(if_node[:blocks][:statements][:reachable]).to be(true)
        expect(children(if_node, :statements).size).to eq(1)

        expect(integer_node[:kind]).to eq(:integer)
        expect(integer_node[:line]).to eql(6)
        expect(integer_node[:fields].compact.size).to eq(1)
        expect(integer_node[:fields].fetch(:value)).to eql(1)
        expect(populated_blocks(integer_node)).to be_empty
        expect(if_node[:blocks][:subsequent][:reachable]).to be(true)
        expect(children(if_node, :subsequent).size).to eq(1)

        expect(nil_node[:kind]).to eq(:nil)
        expect(nil_node[:line]).to eql(6)
        expect(nil_node[:fields].compact).to be_empty
        expect(populated_blocks(nil_node)).to be_empty

        expect(write_r[:kind]).to eq(:write)
        expect(write_r[:line]).to eql(7)
        expect(write_r[:fields].compact).to be_empty
        expect(populated_blocks(write_r).keys).to contain_exactly(:target, :value)
        expect(write_r[:blocks][:target][:reachable]).to be_nil
        expect(children(write_r, :target).size).to eq(1)

        expect(local_variable_target_node3[:kind]).to eq(:local_variable_target)
        expect(local_variable_target_node3[:line]).to eql(7)
        expect(local_variable_target_node3[:fields].compact.size).to eq(1)
        expect(local_variable_target_node3[:fields].fetch(:variable)).to eql(r_definition.fetch(:id))
        expect(populated_blocks(local_variable_target_node3)).to be_empty
        expect(children(write_r, :value).size).to eq(1)

        expect(pair_call[:kind]).to eq(:call)
        expect(pair_call[:line]).to eql(7)
        expect(pair_call[:fields].compact.size).to eq(6)
        expect(pair_call[:fields].fetch(:name)).to eq(:pair)
        expect(pair_call[:fields].fetch(:safe_navigation)).to be(false)
        expect(pair_call[:fields].fetch(:forwarding)).to be(false)
        expect(pair_call[:fields].fetch(:attribute_write)).to be(false)
        expect(pair_call[:fields].fetch(:callee)).to eql(pair_method.fetch(:id))
        expect(pair_call[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(pair_call).keys).to contain_exactly(:receiver, :nil_argument_paths, :arguments)
        expect(pair_call[:blocks][:receiver][:reachable]).to be_nil
        expect(children(pair_call, :receiver).size).to eq(1)

        expect(integer_node2[:kind]).to eq(:integer)
        expect(integer_node2[:line]).to eql(7)
        expect(integer_node2[:fields].compact.size).to eq(1)
        expect(integer_node2[:fields].fetch(:value)).to eql(2)
        expect(populated_blocks(integer_node2)).to be_empty
        expect(pair_call[:blocks][:nil_argument_paths][:reachable]).to be_nil
        expect(children(pair_call, :nil_argument_paths).size).to eq(3)

        expect(nil_argument_path_node[:kind]).to eq(:nil_argument_path)
        expect(nil_argument_path_node[:line]).to eql(7)
        expect(nil_argument_path_node[:fields].compact.size).to eq(2)
        expect(nil_argument_path_node[:fields].fetch(:nil_arguments)).to match([eql(0)])
        expect(nil_argument_path_node[:fields].fetch(:callee)).to eql(pair_method2.fetch(:id))
        expect(populated_blocks(nil_argument_path_node)).to be_empty

        expect(nil_argument_path_node2[:kind]).to eq(:nil_argument_path)
        expect(nil_argument_path_node2[:line]).to eql(7)
        expect(nil_argument_path_node2[:fields].compact.size).to eq(1)
        expect(nil_argument_path_node2[:fields].fetch(:nil_arguments)).to match([eql(1)])
        expect(populated_blocks(nil_argument_path_node2)).to be_empty

        expect(nil_argument_path_node3[:kind]).to eq(:nil_argument_path)
        expect(nil_argument_path_node3[:line]).to eql(7)
        expect(nil_argument_path_node3[:fields].compact.size).to eq(1)
        expect(nil_argument_path_node3[:fields].fetch(:nil_arguments)).to match([eql(0), eql(1)])
        expect(populated_blocks(nil_argument_path_node3)).to be_empty
        expect(children(pair_call, :arguments).size).to eq(2)

        expect(argument_node[:kind]).to eq(:argument)
        expect(argument_node[:line]).to eql(7)
        expect(argument_node[:fields].compact.size).to eq(1)
        expect(argument_node[:fields].fetch(:parameter)).to eql(x_definition.fetch(:id))
        expect(populated_blocks(argument_node).keys).to contain_exactly(:value)
        expect(argument_node[:blocks][:value][:reachable]).to be_nil
        expect(children(argument_node, :value).size).to eq(1)

        expect(local_variable_read_node2[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node2[:line]).to eql(7)
        expect(local_variable_read_node2[:fields].compact.size).to eq(2)
        expect(local_variable_read_node2[:fields].fetch(:variable)).to eql(a_definition.fetch(:id))
        expect(local_variable_read_node2[:fields].fetch(:type)).to eq(:Int32?)
        expect(populated_blocks(local_variable_read_node2)).to be_empty

        expect(argument_node2[:kind]).to eq(:argument)
        expect(argument_node2[:line]).to eql(7)
        expect(argument_node2[:fields].compact.size).to eq(1)
        expect(argument_node2[:fields].fetch(:parameter)).to eql(y_definition.fetch(:id))
        expect(populated_blocks(argument_node2).keys).to contain_exactly(:value)
        expect(argument_node2[:blocks][:value][:reachable]).to be_nil
        expect(children(argument_node2, :value).size).to eq(1)

        expect(local_variable_read_node3[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node3[:line]).to eql(7)
        expect(local_variable_read_node3[:fields].compact.size).to eq(2)
        expect(local_variable_read_node3[:fields].fetch(:variable)).to eql(a_definition.fetch(:id))
        expect(local_variable_read_node3[:fields].fetch(:type)).to eq(:Int32?)
        expect(populated_blocks(local_variable_read_node3)).to be_empty
      end
    end

    context "with calls of a native_def and a builtin_def that pass arguments they do not take" do
      let(:source) { <<~RUBY }
        #{prelude}class Object
          Primitive.builtin_def :block_given?, returns: Bool, parameters: {}
        end
        class Integer
          Primitive.native_def :+, function: :add, returns: Int, parameters: { other: Int }
        end
        q = 1.+(2, 3)
        r = 1.+
        s = 1.+(2, k: 3)
        t = block_given?(1)
        b = true
        n = (b ? 1 : nil)
        u = 1.+(n, 3)
      RUBY

      let(:object_class) { statements.fetch(2) }
      let(:object_class_scope) { children(object_class, :body).fetch(0) }
      let(:block_given_method) { children(object_class_scope, :body).fetch(0) }
      let(:block_given_method_scope) { children(block_given_method, :body).fetch(0) }
      let(:return_value) { children(block_given_method_scope, :variables).fetch(1) }
      let(:integer_class) { statements.fetch(3) }
      let(:integer_class_scope) { children(integer_class, :body).fetch(0) }
      let(:operator_method) { children(integer_class_scope, :body).fetch(0) }
      let(:operator_method_scope) { children(operator_method, :body).fetch(0) }
      let(:return_value2) { children(operator_method_scope, :variables).fetch(2) }
      let(:other_definition) { children(operator_method_scope, :variables).fetch(1) }
      let(:q_definition) { variable_definitions.fetch(1) }
      let(:r_definition) { variable_definitions.fetch(2) }
      let(:s_definition) { variable_definitions.fetch(3) }
      let(:t_definition) { variable_definitions.fetch(4) }
      let(:b_definition) { variable_definitions.fetch(5) }
      let(:n_definition) { variable_definitions.fetch(6) }
      let(:u_definition) { variable_definitions.fetch(7) }
      let(:write_q) { statements.fetch(4) }
      let(:operator_call) { children(write_q, :value).fetch(0) }
      let(:write_r) { statements.fetch(5) }
      let(:write_s) { statements.fetch(6) }
      let(:operator_call2) { children(write_s, :value).fetch(0) }
      let(:write_t) { statements.fetch(7) }
      let(:write_b) { statements.fetch(8) }
      let(:write_n) { statements.fetch(9) }
      let(:write_u) { statements.fetch(10) }
      let(:operator_call3) { children(write_u, :value).fetch(0) }
      let(:constant_read_node) { children(object_class, :constant_path).fetch(0) }
      let(:variable_definition_node) { children(object_class_scope, :variables).fetch(0) }
      let(:variable_definition_node2) { children(block_given_method_scope, :variables).fetch(0) }
      let(:constant_read_node2) { children(integer_class, :constant_path).fetch(0) }
      let(:variable_definition_node3) { children(integer_class_scope, :variables).fetch(0) }
      let(:parameter_node) { children(operator_method, :positional_parameters).fetch(0) }
      let(:variable_definition_node4) { children(operator_method_scope, :variables).fetch(0) }
      let(:local_variable_target_node) { children(write_q, :target).fetch(0) }
      let(:integer_node) { children(operator_call, :receiver).fetch(0) }
      let(:argument_node) { children(operator_call, :arguments).fetch(0) }
      let(:integer_node2) { children(argument_node, :value).fetch(0) }
      let(:argument_node2) { children(operator_call, :arguments).fetch(1) }
      let(:integer_node3) { children(argument_node2, :value).fetch(0) }
      let(:local_variable_target_node2) { children(write_r, :target).fetch(0) }
      let(:call_node) { children(write_r, :value).fetch(0) }
      let(:integer_node4) { children(call_node, :receiver).fetch(0) }
      let(:local_variable_target_node3) { children(write_s, :target).fetch(0) }
      let(:integer_node5) { children(operator_call2, :receiver).fetch(0) }
      let(:argument_node3) { children(operator_call2, :arguments).fetch(0) }
      let(:integer_node6) { children(argument_node3, :value).fetch(0) }
      let(:argument_node4) { children(operator_call2, :arguments).fetch(1) }
      let(:integer_node7) { children(argument_node4, :value).fetch(0) }
      let(:local_variable_target_node4) { children(write_t, :target).fetch(0) }
      let(:call_node2) { children(write_t, :value).fetch(0) }
      let(:argument_node5) { children(call_node2, :arguments).fetch(0) }
      let(:integer_node8) { children(argument_node5, :value).fetch(0) }
      let(:local_variable_target_node5) { children(write_b, :target).fetch(0) }
      let(:true_kind_node) { children(write_b, :value).fetch(0) }
      let(:local_variable_target_node6) { children(write_n, :target).fetch(0) }
      let(:if_node) { children(write_n, :value).fetch(0) }
      let(:local_variable_read_node) { children(if_node, :predicate).fetch(0) }
      let(:integer_node9) { children(if_node, :statements).fetch(0) }
      let(:nil_node) { children(if_node, :subsequent).fetch(0) }
      let(:local_variable_target_node7) { children(write_u, :target).fetch(0) }
      let(:integer_node10) { children(operator_call3, :receiver).fetch(0) }
      let(:argument_node6) { children(operator_call3, :arguments).fetch(0) }
      let(:local_variable_read_node2) { children(argument_node6, :value).fetch(0) }
      let(:argument_node7) { children(operator_call3, :arguments).fetch(1) }
      let(:integer_node11) { children(argument_node7, :value).fetch(0) }

      it do # rubocop:disable Metrics/BlockLength
        expect(variable_definitions.size).to eq(8)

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
        expect(q_definition[:fields].fetch(:type)).to eq(:nil)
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

        expect(t_definition[:kind]).to eq(:variable_definition)
        expect(t_definition[:line]).to be_nil
        expect(t_definition[:fields].compact.size).to eq(2)
        expect(t_definition[:fields].fetch(:name)).to eq(:t)
        expect(t_definition[:fields].fetch(:type)).to eq(:nil)
        expect(populated_blocks(t_definition)).to be_empty

        expect(b_definition[:kind]).to eq(:variable_definition)
        expect(b_definition[:line]).to be_nil
        expect(b_definition[:fields].compact.size).to eq(2)
        expect(b_definition[:fields].fetch(:name)).to eq(:b)
        expect(b_definition[:fields].fetch(:type)).to eq(:Bool)
        expect(populated_blocks(b_definition)).to be_empty

        expect(n_definition[:kind]).to eq(:variable_definition)
        expect(n_definition[:line]).to be_nil
        expect(n_definition[:fields].compact.size).to eq(2)
        expect(n_definition[:fields].fetch(:name)).to eq(:n)
        expect(n_definition[:fields].fetch(:type)).to eq(:Int32?)
        expect(populated_blocks(n_definition)).to be_empty

        expect(u_definition[:kind]).to eq(:variable_definition)
        expect(u_definition[:line]).to be_nil
        expect(u_definition[:fields].compact.size).to eq(2)
        expect(u_definition[:fields].fetch(:name)).to eq(:u)
        expect(u_definition[:fields].fetch(:type)).to eq(:nil)
        expect(populated_blocks(u_definition)).to be_empty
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
        expect(children(integer_class_scope, :body).size).to eq(1)

        expect(operator_method[:kind]).to eq(:method_definition)
        expect(operator_method[:line]).to eql(9)
        expect(operator_method[:fields].compact.size).to eq(5)
        expect(operator_method[:fields].fetch(:name)).to eq(:+)
        expect(operator_method[:fields].fetch(:kind)).to eq(:native_def)
        expect(operator_method[:fields].fetch(:function)).to eq(:add)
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

        expect(write_q[:kind]).to eq(:write)
        expect(write_q[:line]).to eql(11)
        expect(write_q[:fields].compact).to be_empty
        expect(populated_blocks(write_q).keys).to contain_exactly(:target, :value)
        expect(write_q[:blocks][:target][:reachable]).to be_nil
        expect(children(write_q, :target).size).to eq(1)

        expect(local_variable_target_node[:kind]).to eq(:local_variable_target)
        expect(local_variable_target_node[:line]).to eql(11)
        expect(local_variable_target_node[:fields].compact.size).to eq(1)
        expect(local_variable_target_node[:fields].fetch(:variable)).to eql(q_definition.fetch(:id))
        expect(populated_blocks(local_variable_target_node)).to be_empty
        expect(children(write_q, :value).size).to eq(1)

        expect(operator_call[:kind]).to eq(:call)
        expect(operator_call[:line]).to eql(11)
        expect(operator_call[:fields].compact.size).to eq(7)
        expect(operator_call[:fields].fetch(:failure_class)).to eq(:ArgumentError)
        expect(operator_call[:fields].fetch(:name)).to eq(:+)
        expect(operator_call[:fields].fetch(:safe_navigation)).to be(false)
        expect(operator_call[:fields].fetch(:forwarding)).to be(false)
        expect(operator_call[:fields].fetch(:attribute_write)).to be(false)
        expect(operator_call[:fields].fetch(:callee)).to eql(operator_method.fetch(:id))
        expect(operator_call[:fields].fetch(:type)).to eq(:never)
        expect(populated_blocks(operator_call).keys).to contain_exactly(:receiver, :arguments)
        expect(operator_call[:blocks][:receiver][:reachable]).to be_nil
        expect(children(operator_call, :receiver).size).to eq(1)

        expect(integer_node[:kind]).to eq(:integer)
        expect(integer_node[:line]).to eql(11)
        expect(integer_node[:fields].compact.size).to eq(1)
        expect(integer_node[:fields].fetch(:value)).to eql(1)
        expect(populated_blocks(integer_node)).to be_empty
        expect(operator_call[:blocks][:arguments][:reachable]).to be_nil
        expect(children(operator_call, :arguments).size).to eq(2)

        expect(argument_node[:kind]).to eq(:argument)
        expect(argument_node[:line]).to eql(11)
        expect(argument_node[:fields].compact).to be_empty
        expect(populated_blocks(argument_node).keys).to contain_exactly(:value)
        expect(argument_node[:blocks][:value][:reachable]).to be_nil
        expect(children(argument_node, :value).size).to eq(1)

        expect(integer_node2[:kind]).to eq(:integer)
        expect(integer_node2[:line]).to eql(11)
        expect(integer_node2[:fields].compact.size).to eq(1)
        expect(integer_node2[:fields].fetch(:value)).to eql(2)
        expect(populated_blocks(integer_node2)).to be_empty

        expect(argument_node2[:kind]).to eq(:argument)
        expect(argument_node2[:line]).to eql(11)
        expect(argument_node2[:fields].compact).to be_empty
        expect(populated_blocks(argument_node2).keys).to contain_exactly(:value)
        expect(argument_node2[:blocks][:value][:reachable]).to be_nil
        expect(children(argument_node2, :value).size).to eq(1)

        expect(integer_node3[:kind]).to eq(:integer)
        expect(integer_node3[:line]).to eql(11)
        expect(integer_node3[:fields].compact.size).to eq(1)
        expect(integer_node3[:fields].fetch(:value)).to eql(3)
        expect(populated_blocks(integer_node3)).to be_empty

        expect(write_r[:kind]).to eq(:write)
        expect(write_r[:line]).to eql(12)
        expect(write_r[:fields].compact).to be_empty
        expect(populated_blocks(write_r).keys).to contain_exactly(:target, :value)
        expect(write_r[:blocks][:target][:reachable]).to be_nil
        expect(children(write_r, :target).size).to eq(1)

        expect(local_variable_target_node2[:kind]).to eq(:local_variable_target)
        expect(local_variable_target_node2[:line]).to eql(12)
        expect(local_variable_target_node2[:fields].compact.size).to eq(1)
        expect(local_variable_target_node2[:fields].fetch(:variable)).to eql(r_definition.fetch(:id))
        expect(populated_blocks(local_variable_target_node2)).to be_empty
        expect(write_r[:blocks][:value][:reachable]).to be_nil
        expect(children(write_r, :value).size).to eq(1)

        expect(call_node[:kind]).to eq(:call)
        expect(call_node[:line]).to eql(12)
        expect(call_node[:fields].compact.size).to eq(7)
        expect(call_node[:fields].fetch(:failure_class)).to eq(:ArgumentError)
        expect(call_node[:fields].fetch(:name)).to eq(:+)
        expect(call_node[:fields].fetch(:safe_navigation)).to be(false)
        expect(call_node[:fields].fetch(:forwarding)).to be(false)
        expect(call_node[:fields].fetch(:attribute_write)).to be(false)
        expect(call_node[:fields].fetch(:callee)).to eql(operator_method.fetch(:id))
        expect(call_node[:fields].fetch(:type)).to eq(:never)
        expect(populated_blocks(call_node).keys).to contain_exactly(:receiver)
        expect(call_node[:blocks][:receiver][:reachable]).to be_nil
        expect(children(call_node, :receiver).size).to eq(1)

        expect(integer_node4[:kind]).to eq(:integer)
        expect(integer_node4[:line]).to eql(12)
        expect(integer_node4[:fields].compact.size).to eq(1)
        expect(integer_node4[:fields].fetch(:value)).to eql(1)
        expect(populated_blocks(integer_node4)).to be_empty

        expect(write_s[:kind]).to eq(:write)
        expect(write_s[:line]).to eql(13)
        expect(write_s[:fields].compact).to be_empty
        expect(populated_blocks(write_s).keys).to contain_exactly(:target, :value)
        expect(write_s[:blocks][:target][:reachable]).to be_nil
        expect(children(write_s, :target).size).to eq(1)

        expect(local_variable_target_node3[:kind]).to eq(:local_variable_target)
        expect(local_variable_target_node3[:line]).to eql(13)
        expect(local_variable_target_node3[:fields].compact.size).to eq(1)
        expect(local_variable_target_node3[:fields].fetch(:variable)).to eql(s_definition.fetch(:id))
        expect(populated_blocks(local_variable_target_node3)).to be_empty
        expect(children(write_s, :value).size).to eq(1)

        expect(operator_call2[:kind]).to eq(:call)
        expect(operator_call2[:line]).to eql(13)
        expect(operator_call2[:fields].compact.size).to eq(7)
        expect(operator_call2[:fields].fetch(:failure_class)).to eq(:ArgumentError)
        expect(operator_call2[:fields].fetch(:name)).to eq(:+)
        expect(operator_call2[:fields].fetch(:safe_navigation)).to be(false)
        expect(operator_call2[:fields].fetch(:forwarding)).to be(false)
        expect(operator_call2[:fields].fetch(:attribute_write)).to be(false)
        expect(operator_call2[:fields].fetch(:callee)).to eql(operator_method.fetch(:id))
        expect(operator_call2[:fields].fetch(:type)).to eq(:never)
        expect(populated_blocks(operator_call2).keys).to contain_exactly(:receiver, :arguments)
        expect(operator_call2[:blocks][:receiver][:reachable]).to be_nil
        expect(children(operator_call2, :receiver).size).to eq(1)

        expect(integer_node5[:kind]).to eq(:integer)
        expect(integer_node5[:line]).to eql(13)
        expect(integer_node5[:fields].compact.size).to eq(1)
        expect(integer_node5[:fields].fetch(:value)).to eql(1)
        expect(populated_blocks(integer_node5)).to be_empty
        expect(operator_call2[:blocks][:arguments][:reachable]).to be_nil
        expect(children(operator_call2, :arguments).size).to eq(2)

        expect(argument_node3[:kind]).to eq(:argument)
        expect(argument_node3[:line]).to eql(13)
        expect(argument_node3[:fields].compact).to be_empty
        expect(populated_blocks(argument_node3).keys).to contain_exactly(:value)
        expect(argument_node3[:blocks][:value][:reachable]).to be_nil
        expect(children(argument_node3, :value).size).to eq(1)

        expect(integer_node6[:kind]).to eq(:integer)
        expect(integer_node6[:line]).to eql(13)
        expect(integer_node6[:fields].compact.size).to eq(1)
        expect(integer_node6[:fields].fetch(:value)).to eql(2)
        expect(populated_blocks(integer_node6)).to be_empty

        expect(argument_node4[:kind]).to eq(:argument)
        expect(argument_node4[:line]).to eql(13)
        expect(argument_node4[:fields].compact.size).to eq(1)
        expect(argument_node4[:fields].fetch(:name)).to eq(:k)
        expect(populated_blocks(argument_node4).keys).to contain_exactly(:value)
        expect(argument_node4[:blocks][:value][:reachable]).to be_nil
        expect(children(argument_node4, :value).size).to eq(1)

        expect(integer_node7[:kind]).to eq(:integer)
        expect(integer_node7[:line]).to eql(13)
        expect(integer_node7[:fields].compact.size).to eq(1)
        expect(integer_node7[:fields].fetch(:value)).to eql(3)
        expect(populated_blocks(integer_node7)).to be_empty

        expect(write_t[:kind]).to eq(:write)
        expect(write_t[:line]).to eql(14)
        expect(write_t[:fields].compact).to be_empty
        expect(populated_blocks(write_t).keys).to contain_exactly(:target, :value)
        expect(write_t[:blocks][:target][:reachable]).to be_nil
        expect(children(write_t, :target).size).to eq(1)

        expect(local_variable_target_node4[:kind]).to eq(:local_variable_target)
        expect(local_variable_target_node4[:line]).to eql(14)
        expect(local_variable_target_node4[:fields].compact.size).to eq(1)
        expect(local_variable_target_node4[:fields].fetch(:variable)).to eql(t_definition.fetch(:id))
        expect(populated_blocks(local_variable_target_node4)).to be_empty
        expect(write_t[:blocks][:value][:reachable]).to be_nil
        expect(children(write_t, :value).size).to eq(1)

        expect(call_node2[:kind]).to eq(:call)
        expect(call_node2[:line]).to eql(14)
        expect(call_node2[:fields].compact.size).to eq(7)
        expect(call_node2[:fields].fetch(:failure_class)).to eq(:ArgumentError)
        expect(call_node2[:fields].fetch(:name)).to eq(:block_given?)
        expect(call_node2[:fields].fetch(:safe_navigation)).to be(false)
        expect(call_node2[:fields].fetch(:forwarding)).to be(false)
        expect(call_node2[:fields].fetch(:attribute_write)).to be(false)
        expect(call_node2[:fields].fetch(:callee)).to eql(block_given_method.fetch(:id))
        expect(call_node2[:fields].fetch(:type)).to eq(:never)
        expect(populated_blocks(call_node2).keys).to contain_exactly(:arguments)
        expect(call_node2[:blocks][:arguments][:reachable]).to be_nil
        expect(children(call_node2, :arguments).size).to eq(1)

        expect(argument_node5[:kind]).to eq(:argument)
        expect(argument_node5[:line]).to eql(14)
        expect(argument_node5[:fields].compact).to be_empty
        expect(populated_blocks(argument_node5).keys).to contain_exactly(:value)
        expect(argument_node5[:blocks][:value][:reachable]).to be_nil
        expect(children(argument_node5, :value).size).to eq(1)

        expect(integer_node8[:kind]).to eq(:integer)
        expect(integer_node8[:line]).to eql(14)
        expect(integer_node8[:fields].compact.size).to eq(1)
        expect(integer_node8[:fields].fetch(:value)).to eql(1)
        expect(populated_blocks(integer_node8)).to be_empty

        expect(write_b[:kind]).to eq(:write)
        expect(write_b[:line]).to eql(15)
        expect(write_b[:fields].compact).to be_empty
        expect(populated_blocks(write_b).keys).to contain_exactly(:target, :value)
        expect(write_b[:blocks][:target][:reachable]).to be_nil
        expect(children(write_b, :target).size).to eq(1)

        expect(local_variable_target_node5[:kind]).to eq(:local_variable_target)
        expect(local_variable_target_node5[:line]).to eql(15)
        expect(local_variable_target_node5[:fields].compact.size).to eq(1)
        expect(local_variable_target_node5[:fields].fetch(:variable)).to eql(b_definition.fetch(:id))
        expect(populated_blocks(local_variable_target_node5)).to be_empty
        expect(write_b[:blocks][:value][:reachable]).to be_nil
        expect(children(write_b, :value).size).to eq(1)

        expect(true_kind_node[:kind]).to eq(true_kind)
        expect(true_kind_node[:line]).to eql(15)
        expect(true_kind_node[:fields].compact).to be_empty
        expect(populated_blocks(true_kind_node)).to be_empty

        expect(write_n[:kind]).to eq(:write)
        expect(write_n[:line]).to eql(16)
        expect(write_n[:fields].compact).to be_empty
        expect(populated_blocks(write_n).keys).to contain_exactly(:target, :value)
        expect(write_n[:blocks][:target][:reachable]).to be_nil
        expect(children(write_n, :target).size).to eq(1)

        expect(local_variable_target_node6[:kind]).to eq(:local_variable_target)
        expect(local_variable_target_node6[:line]).to eql(16)
        expect(local_variable_target_node6[:fields].compact.size).to eq(1)
        expect(local_variable_target_node6[:fields].fetch(:variable)).to eql(n_definition.fetch(:id))
        expect(populated_blocks(local_variable_target_node6)).to be_empty
        expect(write_n[:blocks][:value][:reachable]).to be_nil
        expect(children(write_n, :value).size).to eq(1)

        expect(if_node[:kind]).to eq(:if)
        expect(if_node[:line]).to eql(16)
        expect(if_node[:fields].compact.size).to eq(1)
        expect(if_node[:fields].fetch(:type)).to eq(:Int32?)
        expect(populated_blocks(if_node).keys).to contain_exactly(:predicate, :statements, :subsequent)
        expect(if_node[:blocks][:predicate][:reachable]).to be_nil
        expect(children(if_node, :predicate).size).to eq(1)

        expect(local_variable_read_node[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node[:line]).to eql(16)
        expect(local_variable_read_node[:fields].compact.size).to eq(2)
        expect(local_variable_read_node[:fields].fetch(:variable)).to eql(b_definition.fetch(:id))
        expect(local_variable_read_node[:fields].fetch(:type)).to eq(:Bool)
        expect(populated_blocks(local_variable_read_node)).to be_empty
        expect(if_node[:blocks][:statements][:reachable]).to be(true)
        expect(children(if_node, :statements).size).to eq(1)

        expect(integer_node9[:kind]).to eq(:integer)
        expect(integer_node9[:line]).to eql(16)
        expect(integer_node9[:fields].compact.size).to eq(1)
        expect(integer_node9[:fields].fetch(:value)).to eql(1)
        expect(populated_blocks(integer_node9)).to be_empty
        expect(if_node[:blocks][:subsequent][:reachable]).to be(true)
        expect(children(if_node, :subsequent).size).to eq(1)

        expect(nil_node[:kind]).to eq(:nil)
        expect(nil_node[:line]).to eql(16)
        expect(nil_node[:fields].compact).to be_empty
        expect(populated_blocks(nil_node)).to be_empty

        expect(write_u[:kind]).to eq(:write)
        expect(write_u[:line]).to eql(17)
        expect(write_u[:fields].compact).to be_empty
        expect(populated_blocks(write_u).keys).to contain_exactly(:target, :value)
        expect(write_u[:blocks][:target][:reachable]).to be_nil
        expect(children(write_u, :target).size).to eq(1)

        expect(local_variable_target_node7[:kind]).to eq(:local_variable_target)
        expect(local_variable_target_node7[:line]).to eql(17)
        expect(local_variable_target_node7[:fields].compact.size).to eq(1)
        expect(local_variable_target_node7[:fields].fetch(:variable)).to eql(u_definition.fetch(:id))
        expect(populated_blocks(local_variable_target_node7)).to be_empty
        expect(children(write_u, :value).size).to eq(1)

        expect(operator_call3[:kind]).to eq(:call)
        expect(operator_call3[:line]).to eql(17)
        expect(operator_call3[:fields].compact.size).to eq(7)
        expect(operator_call3[:fields].fetch(:failure_class)).to eq(:ArgumentError)
        expect(operator_call3[:fields].fetch(:name)).to eq(:+)
        expect(operator_call3[:fields].fetch(:safe_navigation)).to be(false)
        expect(operator_call3[:fields].fetch(:forwarding)).to be(false)
        expect(operator_call3[:fields].fetch(:attribute_write)).to be(false)
        expect(operator_call3[:fields].fetch(:callee)).to eql(operator_method.fetch(:id))
        expect(operator_call3[:fields].fetch(:type)).to eq(:never)
        expect(populated_blocks(operator_call3).keys).to contain_exactly(:receiver, :arguments)
        expect(operator_call3[:blocks][:receiver][:reachable]).to be_nil
        expect(children(operator_call3, :receiver).size).to eq(1)

        expect(integer_node10[:kind]).to eq(:integer)
        expect(integer_node10[:line]).to eql(17)
        expect(integer_node10[:fields].compact.size).to eq(1)
        expect(integer_node10[:fields].fetch(:value)).to eql(1)
        expect(populated_blocks(integer_node10)).to be_empty
        expect(operator_call3[:blocks][:arguments][:reachable]).to be_nil
        expect(children(operator_call3, :arguments).size).to eq(2)

        expect(argument_node6[:kind]).to eq(:argument)
        expect(argument_node6[:line]).to eql(17)
        expect(argument_node6[:fields].compact).to be_empty
        expect(populated_blocks(argument_node6).keys).to contain_exactly(:value)
        expect(argument_node6[:blocks][:value][:reachable]).to be_nil
        expect(children(argument_node6, :value).size).to eq(1)

        expect(local_variable_read_node2[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node2[:line]).to eql(17)
        expect(local_variable_read_node2[:fields].compact.size).to eq(2)
        expect(local_variable_read_node2[:fields].fetch(:variable)).to eql(n_definition.fetch(:id))
        expect(local_variable_read_node2[:fields].fetch(:type)).to eq(:Int32?)
        expect(populated_blocks(local_variable_read_node2)).to be_empty

        expect(argument_node7[:kind]).to eq(:argument)
        expect(argument_node7[:line]).to eql(17)
        expect(argument_node7[:fields].compact).to be_empty
        expect(populated_blocks(argument_node7).keys).to contain_exactly(:value)
        expect(argument_node7[:blocks][:value][:reachable]).to be_nil
        expect(children(argument_node7, :value).size).to eq(1)

        expect(integer_node11[:kind]).to eq(:integer)
        expect(integer_node11[:line]).to eql(17)
        expect(integer_node11[:fields].compact.size).to eq(1)
        expect(integer_node11[:fields].fetch(:value)).to eql(3)
        expect(populated_blocks(integer_node11)).to be_empty
      end
    end

    context "with the pointer size of the target" do
      let(:source) { "a = Primitive.pointer_size\n" }
      let(:a_definition) { variable_definitions.fetch(1) }

      let(:write_node) { statements.fetch(0) }
      let(:local_variable_target_node) { children(write_node, :target).fetch(0) }
      let(:primitive_call_node) { children(write_node, :value).fetch(0) }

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

        expect(primitive_call_node[:kind]).to eq(:primitive_call)
        expect(primitive_call_node[:line]).to eql(1)
        expect(primitive_call_node[:fields].compact.size).to eq(1)
        expect(primitive_call_node[:fields].fetch(:name)).to eq(:pointer_size)
        expect(populated_blocks(primitive_call_node)).to be_empty
      end
    end

    context "with native rows that declare the exceptions they raise, one of them chosen for a nil argument" do
      let(:source) { <<~RUBY }
        class BasicObject
        end
        class Object < BasicObject
        end
        class Integer
          Primitive.native_def :read, function: :read_int, returns: Int, parameters: { self: Int, size: Int }, raises: [ReadError]
          Primitive.native_def :read, function: :read_nil, returns: Int, parameters: { self: Int, size: nil }, raises: [Io::TimeoutError]
          Primitive.native_def :peek, function: :peek, returns: Int, parameters: { self: Int }
        end
        class Exception
        end
        class StandardError < Exception
        end
        class ReadError < StandardError
        end
        module Io
          class TimeoutError < StandardError
          end
        end
        c = true
        x = c ? 2 : nil
        begin
          1.peek
          1.read(x)
        rescue => e
          e; nil
        end
      RUBY

      let(:integer_class) { statements.fetch(2) }
      let(:integer_class_scope) { children(integer_class, :body).fetch(0) }
      let(:read_method) { children(integer_class_scope, :body).fetch(0) }
      let(:read_method_scope) { children(read_method, :body).fetch(0) }
      let(:return_value) { children(read_method_scope, :variables).fetch(2) }
      let(:size_definition) { children(read_method_scope, :variables).fetch(1) }
      let(:read_method2) { children(integer_class_scope, :body).fetch(1) }
      let(:read_method2_scope) { children(read_method2, :body).fetch(0) }
      let(:return_value2) { children(read_method2_scope, :variables).fetch(2) }
      let(:size_definition2) { children(read_method2_scope, :variables).fetch(1) }
      let(:peek_method) { children(integer_class_scope, :body).fetch(2) }
      let(:peek_method_scope) { children(peek_method, :body).fetch(0) }
      let(:return_value3) { children(peek_method_scope, :variables).fetch(1) }
      let(:c_definition) { variable_definitions.fetch(1) }
      let(:x_definition) { variable_definitions.fetch(2) }
      let(:begin_node) { statements.fetch(9) }
      let(:rescue_node) { children(begin_node, :rescue_clauses).fetch(0) }
      let(:e_definition) { children(rescue_node, :variables).fetch(0) }
      let(:rescue_node2) { children(begin_node, :rescue_clauses).fetch(1) }
      let(:e_definition2) { children(rescue_node2, :variables).fetch(0) }
      let(:exception_class) { statements.fetch(3) }
      let(:standard_error_class) { statements.fetch(4) }
      let(:read_error_class) { statements.fetch(5) }
      let(:io_module) { statements.fetch(6) }
      let(:write_c) { statements.fetch(7) }
      let(:write_x) { statements.fetch(8) }
      let(:peek_call) { children(begin_node, :statements).fetch(0) }
      let(:read_call) { children(begin_node, :statements).fetch(1) }
      let(:constant_read_node) { children(integer_class, :constant_path).fetch(0) }
      let(:variable_definition_node) { children(integer_class_scope, :variables).fetch(0) }
      let(:parameter_node) { children(read_method, :positional_parameters).fetch(0) }
      let(:constant_read_node2) { children(read_method, :raises).fetch(0) }
      let(:variable_definition_node2) { children(read_method_scope, :variables).fetch(0) }
      let(:parameter_node2) { children(read_method2, :positional_parameters).fetch(0) }
      let(:variable_definition_node3) { children(read_method2_scope, :variables).fetch(0) }
      let(:constant_read_node3) { children(read_method2, :raises).fetch(0) }
      let(:constant_read_node4) { children(constant_read_node3, :receiver).fetch(0) }
      let(:variable_definition_node4) { children(peek_method_scope, :variables).fetch(0) }
      let(:constant_read_node5) { children(exception_class, :constant_path).fetch(0) }
      let(:scope_node) { children(exception_class, :body).fetch(0) }
      let(:variable_definition_node5) { children(scope_node, :variables).fetch(0) }
      let(:constant_read_node6) { children(standard_error_class, :constant_path).fetch(0) }
      let(:scope_node2) { children(standard_error_class, :body).fetch(0) }
      let(:variable_definition_node6) { children(scope_node2, :variables).fetch(0) }
      let(:constant_read_node7) { children(read_error_class, :constant_path).fetch(0) }
      let(:scope_node3) { children(read_error_class, :body).fetch(0) }
      let(:variable_definition_node7) { children(scope_node3, :variables).fetch(0) }
      let(:constant_read_node8) { children(io_module, :constant_path).fetch(0) }
      let(:scope_node4) { children(io_module, :body).fetch(0) }
      let(:variable_definition_node8) { children(scope_node4, :variables).fetch(0) }
      let(:class_node) { children(scope_node4, :body).fetch(0) }
      let(:constant_read_node9) { children(class_node, :constant_path).fetch(0) }
      let(:scope_node5) { children(class_node, :body).fetch(0) }
      let(:variable_definition_node9) { children(scope_node5, :variables).fetch(0) }
      let(:local_variable_target_node) { children(write_c, :target).fetch(0) }
      let(:true_kind_node) { children(write_c, :value).fetch(0) }
      let(:local_variable_target_node2) { children(write_x, :target).fetch(0) }
      let(:if_node) { children(write_x, :value).fetch(0) }
      let(:local_variable_read_node) { children(if_node, :predicate).fetch(0) }
      let(:integer_node) { children(if_node, :statements).fetch(0) }
      let(:nil_node) { children(if_node, :subsequent).fetch(0) }
      let(:integer_node2) { children(peek_call, :receiver).fetch(0) }
      let(:integer_node3) { children(read_call, :receiver).fetch(0) }
      let(:argument_node) { children(read_call, :arguments).fetch(0) }
      let(:local_variable_read_node2) { children(argument_node, :value).fetch(0) }
      let(:nil_argument_path_node) { children(read_call, :nil_argument_paths).fetch(0) }
      let(:local_variable_read_node3) { children(rescue_node, :statements).fetch(0) }
      let(:nil_node2) { children(rescue_node, :statements).fetch(1) }
      let(:local_variable_read_node4) { children(rescue_node2, :statements).fetch(0) }
      let(:nil_node3) { children(rescue_node2, :statements).fetch(1) }

      it do # rubocop:disable Metrics/BlockLength
        expect(variable_definitions.size).to eq(3)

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
        expect(x_definition[:fields].fetch(:type)).to eq(:Int32?)
        expect(populated_blocks(x_definition)).to be_empty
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
        expect(children(integer_class_scope, :body).size).to eq(3)

        expect(read_method[:kind]).to eq(:method_definition)
        expect(read_method[:line]).to eql(6)
        expect(read_method[:fields].compact.size).to eq(5)
        expect(read_method[:fields].fetch(:name)).to eq(:read)
        expect(read_method[:fields].fetch(:kind)).to eq(:native_def)
        expect(read_method[:fields].fetch(:function)).to eq(:read_int)
        expect(read_method[:fields].fetch(:forwarding)).to be(false)
        expect(read_method[:fields].fetch(:return_variable)).to eql(return_value.fetch(:id))
        expect(populated_blocks(read_method).keys).to contain_exactly(:positional_parameters, :raises, :body)
        expect(read_method[:blocks][:positional_parameters][:reachable]).to be_nil
        expect(children(read_method, :positional_parameters).size).to eq(1)

        expect(parameter_node[:kind]).to eq(:parameter)
        expect(parameter_node[:line]).to eql(6)
        expect(parameter_node[:fields].compact.size).to eq(1)
        expect(parameter_node[:fields].fetch(:variable)).to eql(size_definition.fetch(:id))
        expect(populated_blocks(parameter_node)).to be_empty
        expect(read_method[:blocks][:raises][:reachable]).to be_nil
        expect(children(read_method, :raises).size).to eq(1)

        expect(constant_read_node2[:kind]).to eq(:constant_read)
        expect(constant_read_node2[:line]).to eql(6)
        expect(constant_read_node2[:fields].compact.size).to eq(4)
        expect(constant_read_node2[:fields].fetch(:name)).to eq(:ReadError)
        expect(constant_read_node2[:fields].fetch(:qualified)).to be(false)
        expect(constant_read_node2[:fields].fetch(:type)).to eq(:"#<Class:ReadError>")
        expect(constant_read_node2[:fields].fetch(:owners)).to match([:Object])
        expect(populated_blocks(constant_read_node2)).to be_empty
        expect(read_method[:blocks][:body][:reachable]).to be_nil
        expect(children(read_method, :body).size).to eq(1)

        expect(read_method_scope[:kind]).to eq(:scope)
        expect(read_method_scope[:line]).to eql(6)
        expect(read_method_scope[:fields].compact).to be_empty
        expect(populated_blocks(read_method_scope).keys).to contain_exactly(:variables)
        expect(read_method_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(read_method_scope, :variables).size).to eq(3)

        expect(variable_definition_node2[:kind]).to eq(:variable_definition)
        expect(variable_definition_node2[:line]).to be_nil
        expect(variable_definition_node2[:fields].compact.size).to eq(2)
        expect(variable_definition_node2[:fields].fetch(:name)).to eq(:self)
        expect(variable_definition_node2[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(variable_definition_node2)).to be_empty

        expect(size_definition[:kind]).to eq(:variable_definition)
        expect(size_definition[:line]).to be_nil
        expect(size_definition[:fields].compact.size).to eq(2)
        expect(size_definition[:fields].fetch(:name)).to eq(:size)
        expect(size_definition[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(size_definition)).to be_empty

        expect(return_value[:kind]).to eq(:variable_definition)
        expect(return_value[:line]).to be_nil
        expect(return_value[:fields].compact.size).to eq(1)
        expect(return_value[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(return_value)).to be_empty

        expect(read_method2[:kind]).to eq(:method_definition)
        expect(read_method2[:line]).to eql(7)
        expect(read_method2[:fields].compact.size).to eq(5)
        expect(read_method2[:fields].fetch(:name)).to eq(:read)
        expect(read_method2[:fields].fetch(:kind)).to eq(:native_def)
        expect(read_method2[:fields].fetch(:function)).to eq(:read_nil)
        expect(read_method2[:fields].fetch(:forwarding)).to be(false)
        expect(read_method2[:fields].fetch(:return_variable)).to eql(return_value2.fetch(:id))
        expect(populated_blocks(read_method2).keys).to contain_exactly(:positional_parameters, :body, :raises)
        expect(read_method2[:blocks][:positional_parameters][:reachable]).to be_nil
        expect(children(read_method2, :positional_parameters).size).to eq(1)

        expect(parameter_node2[:kind]).to eq(:parameter)
        expect(parameter_node2[:line]).to eql(7)
        expect(parameter_node2[:fields].compact.size).to eq(1)
        expect(parameter_node2[:fields].fetch(:variable)).to eql(size_definition2.fetch(:id))
        expect(populated_blocks(parameter_node2)).to be_empty
        expect(read_method2[:blocks][:body][:reachable]).to be_nil
        expect(children(read_method2, :body).size).to eq(1)

        expect(read_method2_scope[:kind]).to eq(:scope)
        expect(read_method2_scope[:line]).to eql(7)
        expect(read_method2_scope[:fields].compact).to be_empty
        expect(populated_blocks(read_method2_scope).keys).to contain_exactly(:variables)
        expect(read_method2_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(read_method2_scope, :variables).size).to eq(3)

        expect(variable_definition_node3[:kind]).to eq(:variable_definition)
        expect(variable_definition_node3[:line]).to be_nil
        expect(variable_definition_node3[:fields].compact.size).to eq(2)
        expect(variable_definition_node3[:fields].fetch(:name)).to eq(:self)
        expect(variable_definition_node3[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(variable_definition_node3)).to be_empty

        expect(size_definition2[:kind]).to eq(:variable_definition)
        expect(size_definition2[:line]).to be_nil
        expect(size_definition2[:fields].compact.size).to eq(2)
        expect(size_definition2[:fields].fetch(:name)).to eq(:size)
        expect(size_definition2[:fields].fetch(:type)).to eq(:nil)
        expect(populated_blocks(size_definition2)).to be_empty

        expect(return_value2[:kind]).to eq(:variable_definition)
        expect(return_value2[:line]).to be_nil
        expect(return_value2[:fields].compact.size).to eq(1)
        expect(return_value2[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(return_value2)).to be_empty
        expect(children(read_method2, :raises).size).to eq(1)

        expect(constant_read_node3[:kind]).to eq(:constant_read)
        expect(constant_read_node3[:line]).to eql(7)
        expect(constant_read_node3[:fields].compact.size).to eq(4)
        expect(constant_read_node3[:fields].fetch(:name)).to eq(:TimeoutError)
        expect(constant_read_node3[:fields].fetch(:qualified)).to be(true)
        expect(constant_read_node3[:fields].fetch(:type)).to eq(:"#<Class:Io::TimeoutError>")
        expect(constant_read_node3[:fields].fetch(:owners)).to match([:Io])
        expect(populated_blocks(constant_read_node3).keys).to contain_exactly(:receiver)
        expect(constant_read_node3[:blocks][:receiver][:reachable]).to be_nil
        expect(children(constant_read_node3, :receiver).size).to eq(1)

        expect(constant_read_node4[:kind]).to eq(:constant_read)
        expect(constant_read_node4[:line]).to eql(7)
        expect(constant_read_node4[:fields].compact.size).to eq(4)
        expect(constant_read_node4[:fields].fetch(:name)).to eq(:Io)
        expect(constant_read_node4[:fields].fetch(:qualified)).to be(false)
        expect(constant_read_node4[:fields].fetch(:type)).to eq(:"#<Class:Io>")
        expect(constant_read_node4[:fields].fetch(:owners)).to match([:Object])
        expect(populated_blocks(constant_read_node4)).to be_empty

        expect(peek_method[:kind]).to eq(:method_definition)
        expect(peek_method[:line]).to eql(8)
        expect(peek_method[:fields].compact.size).to eq(5)
        expect(peek_method[:fields].fetch(:name)).to eq(:peek)
        expect(peek_method[:fields].fetch(:kind)).to eq(:native_def)
        expect(peek_method[:fields].fetch(:function)).to eq(:peek)
        expect(peek_method[:fields].fetch(:forwarding)).to be(false)
        expect(peek_method[:fields].fetch(:return_variable)).to eql(return_value3.fetch(:id))
        expect(populated_blocks(peek_method).keys).to contain_exactly(:body)
        expect(peek_method[:blocks][:body][:reachable]).to be_nil
        expect(children(peek_method, :body).size).to eq(1)

        expect(peek_method_scope[:kind]).to eq(:scope)
        expect(peek_method_scope[:line]).to eql(8)
        expect(peek_method_scope[:fields].compact).to be_empty
        expect(populated_blocks(peek_method_scope).keys).to contain_exactly(:variables)
        expect(peek_method_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(peek_method_scope, :variables).size).to eq(2)

        expect(variable_definition_node4[:kind]).to eq(:variable_definition)
        expect(variable_definition_node4[:line]).to be_nil
        expect(variable_definition_node4[:fields].compact.size).to eq(2)
        expect(variable_definition_node4[:fields].fetch(:name)).to eq(:self)
        expect(variable_definition_node4[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(variable_definition_node4)).to be_empty

        expect(return_value3[:kind]).to eq(:variable_definition)
        expect(return_value3[:line]).to be_nil
        expect(return_value3[:fields].compact.size).to eq(1)
        expect(return_value3[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(return_value3)).to be_empty

        expect(exception_class[:kind]).to eq(:class)
        expect(exception_class[:line]).to eql(10)
        expect(exception_class[:fields].compact.size).to eq(2)
        expect(exception_class[:fields].fetch(:type)).to eq(:nil)
        expect(exception_class[:fields].fetch(:ancestors)).to eq(%i[Exception Object BasicObject])
        expect(populated_blocks(exception_class).keys).to contain_exactly(:constant_path, :body)
        expect(exception_class[:blocks][:constant_path][:reachable]).to be_nil
        expect(children(exception_class, :constant_path).size).to eq(1)

        expect(constant_read_node5[:kind]).to eq(:constant_read)
        expect(constant_read_node5[:line]).to eql(10)
        expect(constant_read_node5[:fields].compact.size).to eq(2)
        expect(constant_read_node5[:fields].fetch(:name)).to eq(:Exception)
        expect(constant_read_node5[:fields].fetch(:qualified)).to be(false)
        expect(populated_blocks(constant_read_node5)).to be_empty
        expect(exception_class[:blocks][:body][:reachable]).to be_nil
        expect(children(exception_class, :body).size).to eq(1)

        expect(scope_node[:kind]).to eq(:scope)
        expect(scope_node[:line]).to eql(10)
        expect(scope_node[:fields].compact).to be_empty
        expect(populated_blocks(scope_node).keys).to contain_exactly(:variables)
        expect(scope_node[:blocks][:variables][:reachable]).to be_nil
        expect(children(scope_node, :variables).size).to eq(1)

        expect(variable_definition_node5[:kind]).to eq(:variable_definition)
        expect(variable_definition_node5[:line]).to be_nil
        expect(variable_definition_node5[:fields].compact.size).to eq(2)
        expect(variable_definition_node5[:fields].fetch(:name)).to eq(:self)
        expect(variable_definition_node5[:fields].fetch(:type)).to eq(:"#<Class:Exception>")
        expect(populated_blocks(variable_definition_node5)).to be_empty

        expect(standard_error_class[:kind]).to eq(:class)
        expect(standard_error_class[:line]).to eql(12)
        expect(standard_error_class[:fields].compact.size).to eq(2)
        expect(standard_error_class[:fields].fetch(:type)).to eq(:nil)
        expect(standard_error_class[:fields].fetch(:ancestors)).to eq(%i[StandardError Exception Object BasicObject])
        expect(populated_blocks(standard_error_class).keys).to contain_exactly(:constant_path, :body)
        expect(standard_error_class[:blocks][:constant_path][:reachable]).to be_nil
        expect(children(standard_error_class, :constant_path).size).to eq(1)

        expect(constant_read_node6[:kind]).to eq(:constant_read)
        expect(constant_read_node6[:line]).to eql(12)
        expect(constant_read_node6[:fields].compact.size).to eq(2)
        expect(constant_read_node6[:fields].fetch(:name)).to eq(:StandardError)
        expect(constant_read_node6[:fields].fetch(:qualified)).to be(false)
        expect(populated_blocks(constant_read_node6)).to be_empty
        expect(standard_error_class[:blocks][:body][:reachable]).to be_nil
        expect(children(standard_error_class, :body).size).to eq(1)

        expect(scope_node2[:kind]).to eq(:scope)
        expect(scope_node2[:line]).to eql(12)
        expect(scope_node2[:fields].compact).to be_empty
        expect(populated_blocks(scope_node2).keys).to contain_exactly(:variables)
        expect(scope_node2[:blocks][:variables][:reachable]).to be_nil
        expect(children(scope_node2, :variables).size).to eq(1)

        expect(variable_definition_node6[:kind]).to eq(:variable_definition)
        expect(variable_definition_node6[:line]).to be_nil
        expect(variable_definition_node6[:fields].compact.size).to eq(2)
        expect(variable_definition_node6[:fields].fetch(:name)).to eq(:self)
        expect(variable_definition_node6[:fields].fetch(:type)).to eq(:"#<Class:StandardError>")
        expect(populated_blocks(variable_definition_node6)).to be_empty

        expect(read_error_class[:kind]).to eq(:class)
        expect(read_error_class[:line]).to eql(14)
        expect(read_error_class[:fields].compact.size).to eq(2)
        expect(read_error_class[:fields].fetch(:type)).to eq(:nil)
        expect(read_error_class[:fields].fetch(:ancestors)).to eq(%i[ReadError StandardError Exception Object
                                                                     BasicObject])
        expect(populated_blocks(read_error_class).keys).to contain_exactly(:constant_path, :body)
        expect(read_error_class[:blocks][:constant_path][:reachable]).to be_nil
        expect(children(read_error_class, :constant_path).size).to eq(1)

        expect(constant_read_node7[:kind]).to eq(:constant_read)
        expect(constant_read_node7[:line]).to eql(14)
        expect(constant_read_node7[:fields].compact.size).to eq(2)
        expect(constant_read_node7[:fields].fetch(:name)).to eq(:ReadError)
        expect(constant_read_node7[:fields].fetch(:qualified)).to be(false)
        expect(populated_blocks(constant_read_node7)).to be_empty
        expect(read_error_class[:blocks][:body][:reachable]).to be_nil
        expect(children(read_error_class, :body).size).to eq(1)

        expect(scope_node3[:kind]).to eq(:scope)
        expect(scope_node3[:line]).to eql(14)
        expect(scope_node3[:fields].compact).to be_empty
        expect(populated_blocks(scope_node3).keys).to contain_exactly(:variables)
        expect(scope_node3[:blocks][:variables][:reachable]).to be_nil
        expect(children(scope_node3, :variables).size).to eq(1)

        expect(variable_definition_node7[:kind]).to eq(:variable_definition)
        expect(variable_definition_node7[:line]).to be_nil
        expect(variable_definition_node7[:fields].compact.size).to eq(2)
        expect(variable_definition_node7[:fields].fetch(:name)).to eq(:self)
        expect(variable_definition_node7[:fields].fetch(:type)).to eq(:"#<Class:ReadError>")
        expect(populated_blocks(variable_definition_node7)).to be_empty

        expect(io_module[:kind]).to eq(:module)
        expect(io_module[:line]).to eql(16)
        expect(io_module[:fields]).to eq(type: :nil)
        expect(populated_blocks(io_module).keys).to contain_exactly(:constant_path, :body)
        expect(io_module[:blocks][:constant_path][:reachable]).to be_nil
        expect(children(io_module, :constant_path).size).to eq(1)

        expect(constant_read_node8[:kind]).to eq(:constant_read)
        expect(constant_read_node8[:line]).to eql(16)
        expect(constant_read_node8[:fields].compact.size).to eq(2)
        expect(constant_read_node8[:fields].fetch(:name)).to eq(:Io)
        expect(constant_read_node8[:fields].fetch(:qualified)).to be(false)
        expect(populated_blocks(constant_read_node8)).to be_empty
        expect(children(io_module, :body).size).to eq(1)

        expect(scope_node4[:kind]).to eq(:scope)
        expect(scope_node4[:line]).to eql(16)
        expect(scope_node4[:fields].compact).to be_empty
        expect(populated_blocks(scope_node4).keys).to contain_exactly(:variables, :body)
        expect(scope_node4[:blocks][:variables][:reachable]).to be_nil
        expect(children(scope_node4, :variables).size).to eq(1)

        expect(variable_definition_node8[:kind]).to eq(:variable_definition)
        expect(variable_definition_node8[:line]).to be_nil
        expect(variable_definition_node8[:fields].compact.size).to eq(2)
        expect(variable_definition_node8[:fields].fetch(:name)).to eq(:self)
        expect(variable_definition_node8[:fields].fetch(:type)).to eq(:"#<Class:Io>")
        expect(populated_blocks(variable_definition_node8)).to be_empty
        expect(scope_node4[:blocks][:body][:reachable]).to be_nil
        expect(children(scope_node4, :body).size).to eq(1)

        expect(class_node[:kind]).to eq(:class)
        expect(class_node[:line]).to eql(17)
        expect(class_node[:fields].compact.size).to eq(2)
        expect(class_node[:fields].fetch(:type)).to eq(:nil)
        expect(class_node[:fields].fetch(:ancestors)).to eq(%i[Io::TimeoutError StandardError Exception Object
                                                               BasicObject])
        expect(populated_blocks(class_node).keys).to contain_exactly(:constant_path, :body)
        expect(class_node[:blocks][:constant_path][:reachable]).to be_nil
        expect(children(class_node, :constant_path).size).to eq(1)

        expect(constant_read_node9[:kind]).to eq(:constant_read)
        expect(constant_read_node9[:line]).to eql(17)
        expect(constant_read_node9[:fields].compact.size).to eq(2)
        expect(constant_read_node9[:fields].fetch(:name)).to eq(:TimeoutError)
        expect(constant_read_node9[:fields].fetch(:qualified)).to be(false)
        expect(populated_blocks(constant_read_node9)).to be_empty
        expect(class_node[:blocks][:body][:reachable]).to be_nil
        expect(children(class_node, :body).size).to eq(1)

        expect(scope_node5[:kind]).to eq(:scope)
        expect(scope_node5[:line]).to eql(17)
        expect(scope_node5[:fields].compact).to be_empty
        expect(populated_blocks(scope_node5).keys).to contain_exactly(:variables)
        expect(scope_node5[:blocks][:variables][:reachable]).to be_nil
        expect(children(scope_node5, :variables).size).to eq(1)

        expect(variable_definition_node9[:kind]).to eq(:variable_definition)
        expect(variable_definition_node9[:line]).to be_nil
        expect(variable_definition_node9[:fields].compact.size).to eq(2)
        expect(variable_definition_node9[:fields].fetch(:name)).to eq(:self)
        expect(variable_definition_node9[:fields].fetch(:type)).to eq(:"#<Class:Io::TimeoutError>")
        expect(populated_blocks(variable_definition_node9)).to be_empty

        expect(write_c[:kind]).to eq(:write)
        expect(write_c[:line]).to eql(20)
        expect(write_c[:fields].compact).to be_empty
        expect(populated_blocks(write_c).keys).to contain_exactly(:target, :value)
        expect(write_c[:blocks][:target][:reachable]).to be_nil
        expect(children(write_c, :target).size).to eq(1)

        expect(local_variable_target_node[:kind]).to eq(:local_variable_target)
        expect(local_variable_target_node[:line]).to eql(20)
        expect(local_variable_target_node[:fields].compact.size).to eq(1)
        expect(local_variable_target_node[:fields].fetch(:variable)).to eql(c_definition.fetch(:id))
        expect(populated_blocks(local_variable_target_node)).to be_empty
        expect(write_c[:blocks][:value][:reachable]).to be_nil
        expect(children(write_c, :value).size).to eq(1)

        expect(true_kind_node[:kind]).to eq(true_kind)
        expect(true_kind_node[:line]).to eql(20)
        expect(true_kind_node[:fields].compact).to be_empty
        expect(populated_blocks(true_kind_node)).to be_empty

        expect(write_x[:kind]).to eq(:write)
        expect(write_x[:line]).to eql(21)
        expect(write_x[:fields].compact).to be_empty
        expect(populated_blocks(write_x).keys).to contain_exactly(:target, :value)
        expect(write_x[:blocks][:target][:reachable]).to be_nil
        expect(children(write_x, :target).size).to eq(1)

        expect(local_variable_target_node2[:kind]).to eq(:local_variable_target)
        expect(local_variable_target_node2[:line]).to eql(21)
        expect(local_variable_target_node2[:fields].compact.size).to eq(1)
        expect(local_variable_target_node2[:fields].fetch(:variable)).to eql(x_definition.fetch(:id))
        expect(populated_blocks(local_variable_target_node2)).to be_empty
        expect(write_x[:blocks][:value][:reachable]).to be_nil
        expect(children(write_x, :value).size).to eq(1)

        expect(if_node[:kind]).to eq(:if)
        expect(if_node[:line]).to eql(21)
        expect(if_node[:fields].compact.size).to eq(1)
        expect(if_node[:fields].fetch(:type)).to eq(:Int32?)
        expect(populated_blocks(if_node).keys).to contain_exactly(:predicate, :statements, :subsequent)
        expect(if_node[:blocks][:predicate][:reachable]).to be_nil
        expect(children(if_node, :predicate).size).to eq(1)

        expect(local_variable_read_node[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node[:line]).to eql(21)
        expect(local_variable_read_node[:fields].compact.size).to eq(2)
        expect(local_variable_read_node[:fields].fetch(:variable)).to eql(c_definition.fetch(:id))
        expect(local_variable_read_node[:fields].fetch(:type)).to eq(:Bool)
        expect(populated_blocks(local_variable_read_node)).to be_empty
        expect(if_node[:blocks][:statements][:reachable]).to be(true)
        expect(children(if_node, :statements).size).to eq(1)

        expect(integer_node[:kind]).to eq(:integer)
        expect(integer_node[:line]).to eql(21)
        expect(integer_node[:fields].compact.size).to eq(1)
        expect(integer_node[:fields].fetch(:value)).to eql(2)
        expect(populated_blocks(integer_node)).to be_empty
        expect(if_node[:blocks][:subsequent][:reachable]).to be(true)
        expect(children(if_node, :subsequent).size).to eq(1)

        expect(nil_node[:kind]).to eq(:nil)
        expect(nil_node[:line]).to eql(21)
        expect(nil_node[:fields].compact).to be_empty
        expect(populated_blocks(nil_node)).to be_empty

        expect(begin_node[:kind]).to eq(:begin)
        expect(begin_node[:line]).to eql(22)
        expect(begin_node[:fields].compact.size).to eq(1)
        expect(begin_node[:fields].fetch(:type)).to eq(:Int32?)
        expect(populated_blocks(begin_node).keys).to contain_exactly(:statements, :rescue_clauses)
        expect(children(begin_node, :statements).size).to eq(2)

        expect(peek_call[:kind]).to eq(:call)
        expect(peek_call[:line]).to eql(23)
        expect(peek_call[:fields].compact.size).to eq(6)
        expect(peek_call[:fields].fetch(:name)).to eq(:peek)
        expect(peek_call[:fields].fetch(:safe_navigation)).to be(false)
        expect(peek_call[:fields].fetch(:forwarding)).to be(false)
        expect(peek_call[:fields].fetch(:attribute_write)).to be(false)
        expect(peek_call[:fields].fetch(:callee)).to eql(peek_method.fetch(:id))
        expect(peek_call[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(peek_call).keys).to contain_exactly(:receiver)
        expect(peek_call[:blocks][:receiver][:reachable]).to be_nil
        expect(children(peek_call, :receiver).size).to eq(1)

        expect(integer_node2[:kind]).to eq(:integer)
        expect(integer_node2[:line]).to eql(23)
        expect(integer_node2[:fields].compact.size).to eq(1)
        expect(integer_node2[:fields].fetch(:value)).to eql(1)
        expect(populated_blocks(integer_node2)).to be_empty

        expect(read_call[:kind]).to eq(:call)
        expect(read_call[:line]).to eql(24)
        expect(read_call[:fields].compact.size).to eq(6)
        expect(read_call[:fields].fetch(:name)).to eq(:read)
        expect(read_call[:fields].fetch(:safe_navigation)).to be(false)
        expect(read_call[:fields].fetch(:forwarding)).to be(false)
        expect(read_call[:fields].fetch(:attribute_write)).to be(false)
        expect(read_call[:fields].fetch(:callee)).to eql(read_method.fetch(:id))
        expect(read_call[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(read_call).keys).to contain_exactly(:receiver, :arguments, :nil_argument_paths)
        expect(read_call[:blocks][:receiver][:reachable]).to be_nil
        expect(children(read_call, :receiver).size).to eq(1)

        expect(integer_node3[:kind]).to eq(:integer)
        expect(integer_node3[:line]).to eql(24)
        expect(integer_node3[:fields].compact.size).to eq(1)
        expect(integer_node3[:fields].fetch(:value)).to eql(1)
        expect(populated_blocks(integer_node3)).to be_empty
        expect(read_call[:blocks][:arguments][:reachable]).to be_nil
        expect(children(read_call, :arguments).size).to eq(1)

        expect(argument_node[:kind]).to eq(:argument)
        expect(argument_node[:line]).to eql(24)
        expect(argument_node[:fields].compact.size).to eq(1)
        expect(argument_node[:fields].fetch(:parameter)).to eql(size_definition.fetch(:id))
        expect(populated_blocks(argument_node).keys).to contain_exactly(:value)
        expect(argument_node[:blocks][:value][:reachable]).to be_nil
        expect(children(argument_node, :value).size).to eq(1)

        expect(local_variable_read_node2[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node2[:line]).to eql(24)
        expect(local_variable_read_node2[:fields].compact.size).to eq(2)
        expect(local_variable_read_node2[:fields].fetch(:variable)).to eql(x_definition.fetch(:id))
        expect(local_variable_read_node2[:fields].fetch(:type)).to eq(:Int32?)
        expect(populated_blocks(local_variable_read_node2)).to be_empty
        expect(read_call[:blocks][:nil_argument_paths][:reachable]).to be_nil
        expect(children(read_call, :nil_argument_paths).size).to eq(1)

        expect(nil_argument_path_node[:kind]).to eq(:nil_argument_path)
        expect(nil_argument_path_node[:line]).to eql(24)
        expect(nil_argument_path_node[:fields].compact.size).to eq(2)
        expect(nil_argument_path_node[:fields].fetch(:nil_arguments)).to match([eql(0)])
        expect(nil_argument_path_node[:fields].fetch(:callee)).to eql(read_method2.fetch(:id))
        expect(populated_blocks(nil_argument_path_node)).to be_empty
        expect(children(begin_node, :rescue_clauses).size).to eq(2)

        expect(rescue_node[:kind]).to eq(:rescue)
        expect(rescue_node[:line]).to eql(25)
        expect(rescue_node[:fields].compact.size).to eq(2)
        expect(rescue_node[:fields].fetch(:variable)).to eql(e_definition.fetch(:id))
        expect(rescue_node[:fields].fetch(:exception_class)).to eq(:ReadError)
        expect(populated_blocks(rescue_node).keys).to contain_exactly(:exceptions, :variables, :statements)
        expect(rescue_node[:blocks][:exceptions][:reachable]).to be(true)
        expect(rescue_node[:blocks][:variables][:reachable]).to be_nil
        expect(children(rescue_node, :variables).size).to eq(1)

        expect(e_definition[:kind]).to eq(:variable_definition)
        expect(e_definition[:line]).to be_nil
        expect(e_definition[:fields].compact.size).to eq(2)
        expect(e_definition[:fields].fetch(:name)).to eq(:e)
        expect(e_definition[:fields].fetch(:type)).to eq(:ReadError)
        expect(populated_blocks(e_definition)).to be_empty
        expect(rescue_node[:blocks][:statements][:reachable]).to be(true)
        expect(children(rescue_node, :statements).size).to eq(2)

        expect(local_variable_read_node3[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node3[:line]).to eql(26)
        expect(local_variable_read_node3[:fields].compact.size).to eq(2)
        expect(local_variable_read_node3[:fields].fetch(:variable)).to eql(e_definition.fetch(:id))
        expect(local_variable_read_node3[:fields].fetch(:type)).to eq(:ReadError)
        expect(populated_blocks(local_variable_read_node3)).to be_empty

        expect(nil_node2[:kind]).to eq(:nil)
        expect(nil_node2[:line]).to eql(26)
        expect(nil_node2[:fields].compact).to be_empty
        expect(populated_blocks(nil_node2)).to be_empty

        expect(rescue_node2[:kind]).to eq(:rescue)
        expect(rescue_node2[:line]).to eql(25)
        expect(rescue_node2[:fields].compact.size).to eq(2)
        expect(rescue_node2[:fields].fetch(:variable)).to eql(e_definition2.fetch(:id))
        expect(rescue_node2[:fields].fetch(:exception_class)).to eq(:"Io::TimeoutError")
        expect(populated_blocks(rescue_node2).keys).to contain_exactly(:exceptions, :variables, :statements)
        expect(rescue_node2[:blocks][:exceptions][:reachable]).to be(true)
        expect(rescue_node2[:blocks][:variables][:reachable]).to be_nil
        expect(children(rescue_node2, :variables).size).to eq(1)

        expect(e_definition2[:kind]).to eq(:variable_definition)
        expect(e_definition2[:line]).to be_nil
        expect(e_definition2[:fields].compact.size).to eq(2)
        expect(e_definition2[:fields].fetch(:name)).to eq(:e)
        expect(e_definition2[:fields].fetch(:type)).to eq(:"Io::TimeoutError")
        expect(populated_blocks(e_definition2)).to be_empty
        expect(rescue_node2[:blocks][:statements][:reachable]).to be(true)
        expect(children(rescue_node2, :statements).size).to eq(2)

        expect(local_variable_read_node4[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node4[:line]).to eql(26)
        expect(local_variable_read_node4[:fields].compact.size).to eq(2)
        expect(local_variable_read_node4[:fields].fetch(:variable)).to eql(e_definition2.fetch(:id))
        expect(local_variable_read_node4[:fields].fetch(:type)).to eq(:"Io::TimeoutError")
        expect(populated_blocks(local_variable_read_node4)).to be_empty

        expect(nil_node3[:kind]).to eq(:nil)
        expect(nil_node3[:line]).to eql(26)
        expect(nil_node3[:fields].compact).to be_empty
        expect(populated_blocks(nil_node3)).to be_empty
      end
    end

    context "with a native row that a call and a super choose for a value but not for a nil argument" do
      let(:source) { <<~RUBY }
        class BasicObject
        end
        class Object < BasicObject
        end
        module Adder
          Primitive.native_def :add, function: :add, returns: Int, parameters: { self: Int, other: Int }
        end
        class Integer
          include Adder
          Primitive.native_def :plus, function: :plus, returns: Int, parameters: { self: Int, other: Int }
          def add(other) = super(other)
        end
        class Exception
        end
        class StandardError < Exception
        end
        class TypeError < StandardError
        end
        c = true
        y = c ? 1 : nil
        begin
          1.plus(y)
        rescue => e
          e; nil
        end
        begin
          1.add(y)
        rescue => e
          e; nil
        end
      RUBY

      let(:adder_module) { statements.fetch(2) }
      let(:adder_module_scope) { children(adder_module, :body).fetch(0) }
      let(:add_method) { children(adder_module_scope, :body).fetch(0) }
      let(:add_method_scope) { children(add_method, :body).fetch(0) }
      let(:return_value) { children(add_method_scope, :variables).fetch(2) }
      let(:other_definition) { children(add_method_scope, :variables).fetch(1) }
      let(:integer_class) { statements.fetch(3) }
      let(:integer_class_scope) { children(integer_class, :body).fetch(0) }
      let(:plus_method) { children(integer_class_scope, :body).fetch(1) }
      let(:plus_method_scope) { children(plus_method, :body).fetch(0) }
      let(:return_value2) { children(plus_method_scope, :variables).fetch(2) }
      let(:other_definition2) { children(plus_method_scope, :variables).fetch(1) }
      let(:add_method2) { children(integer_class_scope, :body).fetch(2) }
      let(:add_method2_scope) { children(add_method2, :body).fetch(0) }
      let(:return_value3) { children(add_method2_scope, :variables).fetch(2) }
      let(:other_definition3) { children(add_method2_scope, :variables).fetch(1) }
      let(:return_value4) { children(add_method2_scope, :variables).fetch(3) }
      let(:c_definition) { variable_definitions.fetch(1) }
      let(:y_definition) { variable_definitions.fetch(2) }
      let(:begin_node) { statements.fetch(9) }
      let(:rescue_node) { children(begin_node, :rescue_clauses).fetch(0) }
      let(:e_definition) { children(rescue_node, :variables).fetch(0) }
      let(:begin_node2) { statements.fetch(10) }
      let(:rescue_node2) { children(begin_node2, :rescue_clauses).fetch(0) }
      let(:e_definition2) { children(rescue_node2, :variables).fetch(0) }
      let(:super_node) { children(add_method2_scope, :body).fetch(0) }
      let(:exception_class) { statements.fetch(4) }
      let(:standard_error_class) { statements.fetch(5) }
      let(:type_error_class) { statements.fetch(6) }
      let(:write_c) { statements.fetch(7) }
      let(:write_y) { statements.fetch(8) }
      let(:plus_call) { children(begin_node, :statements).fetch(0) }
      let(:add_call) { children(begin_node2, :statements).fetch(0) }
      let(:constant_read_node) { children(adder_module, :constant_path).fetch(0) }
      let(:variable_definition_node) { children(adder_module_scope, :variables).fetch(0) }
      let(:parameter_node) { children(add_method, :positional_parameters).fetch(0) }
      let(:variable_definition_node2) { children(add_method_scope, :variables).fetch(0) }
      let(:constant_read_node2) { children(integer_class, :constant_path).fetch(0) }
      let(:variable_definition_node3) { children(integer_class_scope, :variables).fetch(0) }
      let(:nil_node4) { children(integer_class_scope, :body).fetch(0) }
      let(:parameter_node2) { children(plus_method, :positional_parameters).fetch(0) }
      let(:variable_definition_node4) { children(plus_method_scope, :variables).fetch(0) }
      let(:add_method2_block_names) { %i[positional_parameters block_parameter body] }
      let(:parameter_node3) { children(add_method2, :positional_parameters).fetch(0) }
      let(:parameter_node4) { children(add_method2, :block_parameter).fetch(0) }
      let(:variable_definition_node5) { children(add_method2_scope, :variables).fetch(0) }
      let(:argument_node) { children(super_node, :arguments).fetch(0) }
      let(:local_variable_read_node) { children(argument_node, :value).fetch(0) }
      let(:nil_argument_path_node) { children(super_node, :nil_argument_paths).fetch(0) }
      let(:constant_read_node3) { children(exception_class, :constant_path).fetch(0) }
      let(:scope_node) { children(exception_class, :body).fetch(0) }
      let(:variable_definition_node6) { children(scope_node, :variables).fetch(0) }
      let(:constant_read_node4) { children(standard_error_class, :constant_path).fetch(0) }
      let(:scope_node2) { children(standard_error_class, :body).fetch(0) }
      let(:variable_definition_node7) { children(scope_node2, :variables).fetch(0) }
      let(:constant_read_node5) { children(type_error_class, :constant_path).fetch(0) }
      let(:scope_node3) { children(type_error_class, :body).fetch(0) }
      let(:variable_definition_node8) { children(scope_node3, :variables).fetch(0) }
      let(:local_variable_target_node) { children(write_c, :target).fetch(0) }
      let(:true_kind_node) { children(write_c, :value).fetch(0) }
      let(:local_variable_target_node2) { children(write_y, :target).fetch(0) }
      let(:if_node) { children(write_y, :value).fetch(0) }
      let(:local_variable_read_node2) { children(if_node, :predicate).fetch(0) }
      let(:integer_node) { children(if_node, :statements).fetch(0) }
      let(:nil_node) { children(if_node, :subsequent).fetch(0) }
      let(:local_variable_read_node3) { children(rescue_node, :statements).fetch(0) }
      let(:nil_node2) { children(rescue_node, :statements).fetch(1) }
      let(:integer_node2) { children(plus_call, :receiver).fetch(0) }
      let(:argument_node2) { children(plus_call, :arguments).fetch(0) }
      let(:local_variable_read_node4) { children(argument_node2, :value).fetch(0) }
      let(:nil_argument_path_node2) { children(plus_call, :nil_argument_paths).fetch(0) }
      let(:local_variable_read_node5) { children(rescue_node2, :statements).fetch(0) }
      let(:nil_node3) { children(rescue_node2, :statements).fetch(1) }
      let(:integer_node3) { children(add_call, :receiver).fetch(0) }
      let(:argument_node3) { children(add_call, :arguments).fetch(0) }
      let(:local_variable_read_node6) { children(argument_node3, :value).fetch(0) }

      it do # rubocop:disable Metrics/BlockLength
        expect(variable_definitions.size).to eq(3)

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

        expect(y_definition[:kind]).to eq(:variable_definition)
        expect(y_definition[:line]).to be_nil
        expect(y_definition[:fields].compact.size).to eq(2)
        expect(y_definition[:fields].fetch(:name)).to eq(:y)
        expect(y_definition[:fields].fetch(:type)).to eq(:Int32?)
        expect(populated_blocks(y_definition)).to be_empty
        expect(statements.drop(2).size).to eq(9)

        expect(adder_module[:kind]).to eq(:module)
        expect(adder_module[:line]).to eql(5)
        expect(adder_module[:fields].compact).to be_empty
        expect(populated_blocks(adder_module).keys).to contain_exactly(:constant_path, :body)
        expect(adder_module[:blocks][:constant_path][:reachable]).to be_nil
        expect(children(adder_module, :constant_path).size).to eq(1)

        expect(constant_read_node[:kind]).to eq(:constant_read)
        expect(constant_read_node[:line]).to eql(5)
        expect(constant_read_node[:fields].compact.size).to eq(2)
        expect(constant_read_node[:fields].fetch(:name)).to eq(:Adder)
        expect(constant_read_node[:fields].fetch(:qualified)).to be(false)
        expect(populated_blocks(constant_read_node)).to be_empty
        expect(children(adder_module, :body).size).to eq(1)

        expect(adder_module_scope[:kind]).to eq(:scope)
        expect(adder_module_scope[:line]).to eql(5)
        expect(adder_module_scope[:fields].compact).to be_empty
        expect(populated_blocks(adder_module_scope).keys).to contain_exactly(:variables, :body)
        expect(adder_module_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(adder_module_scope, :variables).size).to eq(1)

        expect(variable_definition_node[:kind]).to eq(:variable_definition)
        expect(variable_definition_node[:line]).to be_nil
        expect(variable_definition_node[:fields].compact.size).to eq(2)
        expect(variable_definition_node[:fields].fetch(:name)).to eq(:self)
        expect(variable_definition_node[:fields].fetch(:type)).to eq(:"#<Class:Adder>")
        expect(populated_blocks(variable_definition_node)).to be_empty
        expect(children(adder_module_scope, :body).size).to eq(1)

        expect(add_method[:kind]).to eq(:method_definition)
        expect(add_method[:line]).to eql(6)
        expect(add_method[:fields].compact.size).to eq(5)
        expect(add_method[:fields].fetch(:name)).to eq(:add)
        expect(add_method[:fields].fetch(:kind)).to eq(:native_def)
        expect(add_method[:fields].fetch(:function)).to eq(:add)
        expect(add_method[:fields].fetch(:forwarding)).to be(false)
        expect(add_method[:fields].fetch(:return_variable)).to eql(return_value.fetch(:id))
        expect(populated_blocks(add_method).keys).to contain_exactly(:positional_parameters, :body)
        expect(add_method[:blocks][:positional_parameters][:reachable]).to be_nil
        expect(children(add_method, :positional_parameters).size).to eq(1)

        expect(parameter_node[:kind]).to eq(:parameter)
        expect(parameter_node[:line]).to eql(6)
        expect(parameter_node[:fields].compact.size).to eq(1)
        expect(parameter_node[:fields].fetch(:variable)).to eql(other_definition.fetch(:id))
        expect(populated_blocks(parameter_node)).to be_empty
        expect(add_method[:blocks][:body][:reachable]).to be_nil
        expect(children(add_method, :body).size).to eq(1)

        expect(add_method_scope[:kind]).to eq(:scope)
        expect(add_method_scope[:line]).to eql(6)
        expect(add_method_scope[:fields].compact).to be_empty
        expect(populated_blocks(add_method_scope).keys).to contain_exactly(:variables)
        expect(add_method_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(add_method_scope, :variables).size).to eq(3)

        expect(variable_definition_node2[:kind]).to eq(:variable_definition)
        expect(variable_definition_node2[:line]).to be_nil
        expect(variable_definition_node2[:fields].compact.size).to eq(2)
        expect(variable_definition_node2[:fields].fetch(:name)).to eq(:self)
        expect(variable_definition_node2[:fields].fetch(:type)).to eq(:Int32)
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

        expect(integer_class[:kind]).to eq(:class)
        expect(integer_class[:line]).to eql(8)
        expect(integer_class[:fields].compact.size).to eq(1)
        expect(integer_class[:fields].fetch(:ancestors)).to eq(%i[Integer Adder Object BasicObject])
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
        expect(children(integer_class_scope, :body).size).to eq(3)

        expect(nil_node4[:kind]).to eq(:nil)
        expect(nil_node4[:line]).to eql(9)
        expect(nil_node4[:fields].compact).to be_empty
        expect(populated_blocks(nil_node4)).to be_empty

        expect(plus_method[:kind]).to eq(:method_definition)
        expect(plus_method[:line]).to eql(10)
        expect(plus_method[:fields].compact.size).to eq(5)
        expect(plus_method[:fields].fetch(:name)).to eq(:plus)
        expect(plus_method[:fields].fetch(:kind)).to eq(:native_def)
        expect(plus_method[:fields].fetch(:function)).to eq(:plus)
        expect(plus_method[:fields].fetch(:forwarding)).to be(false)
        expect(plus_method[:fields].fetch(:return_variable)).to eql(return_value2.fetch(:id))
        expect(populated_blocks(plus_method).keys).to contain_exactly(:positional_parameters, :body)
        expect(plus_method[:blocks][:positional_parameters][:reachable]).to be_nil
        expect(children(plus_method, :positional_parameters).size).to eq(1)

        expect(parameter_node2[:kind]).to eq(:parameter)
        expect(parameter_node2[:line]).to eql(10)
        expect(parameter_node2[:fields].compact.size).to eq(1)
        expect(parameter_node2[:fields].fetch(:variable)).to eql(other_definition2.fetch(:id))
        expect(populated_blocks(parameter_node2)).to be_empty
        expect(plus_method[:blocks][:body][:reachable]).to be_nil
        expect(children(plus_method, :body).size).to eq(1)

        expect(plus_method_scope[:kind]).to eq(:scope)
        expect(plus_method_scope[:line]).to eql(10)
        expect(plus_method_scope[:fields].compact).to be_empty
        expect(populated_blocks(plus_method_scope).keys).to contain_exactly(:variables)
        expect(plus_method_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(plus_method_scope, :variables).size).to eq(3)

        expect(variable_definition_node4[:kind]).to eq(:variable_definition)
        expect(variable_definition_node4[:line]).to be_nil
        expect(variable_definition_node4[:fields].compact.size).to eq(2)
        expect(variable_definition_node4[:fields].fetch(:name)).to eq(:self)
        expect(variable_definition_node4[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(variable_definition_node4)).to be_empty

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

        expect(add_method2[:kind]).to eq(:method_definition)
        expect(add_method2[:line]).to eql(11)
        expect(add_method2[:fields].compact.size).to eq(4)
        expect(add_method2[:fields].fetch(:name)).to eq(:add)
        expect(add_method2[:fields].fetch(:kind)).to eq(:def)
        expect(add_method2[:fields].fetch(:forwarding)).to be(false)
        expect(add_method2[:fields].fetch(:return_variable)).to eql(return_value3.fetch(:id))
        expect(populated_blocks(add_method2).keys).to contain_exactly(*add_method2_block_names)
        expect(add_method2[:blocks][:positional_parameters][:reachable]).to be_nil
        expect(children(add_method2, :positional_parameters).size).to eq(1)

        expect(parameter_node3[:kind]).to eq(:parameter)
        expect(parameter_node3[:line]).to eql(11)
        expect(parameter_node3[:fields].compact.size).to eq(1)
        expect(parameter_node3[:fields].fetch(:variable)).to eql(other_definition3.fetch(:id))
        expect(populated_blocks(parameter_node3)).to be_empty
        expect(add_method2[:blocks][:block_parameter][:reachable]).to be_nil
        expect(children(add_method2, :block_parameter).size).to eq(1)

        expect(parameter_node4[:kind]).to eq(:parameter)
        expect(parameter_node4[:line]).to be_nil
        expect(parameter_node4[:fields].compact.size).to eq(1)
        expect(parameter_node4[:fields].fetch(:variable)).to eql(return_value4.fetch(:id))
        expect(populated_blocks(parameter_node4)).to be_empty
        expect(children(add_method2, :body).size).to eq(1)

        expect(add_method2_scope[:kind]).to eq(:scope)
        expect(add_method2_scope[:line]).to eql(11)
        expect(add_method2_scope[:fields].compact).to be_empty
        expect(populated_blocks(add_method2_scope).keys).to contain_exactly(:variables, :body)
        expect(add_method2_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(add_method2_scope, :variables).size).to eq(4)

        expect(variable_definition_node5[:kind]).to eq(:variable_definition)
        expect(variable_definition_node5[:line]).to be_nil
        expect(variable_definition_node5[:fields].compact.size).to eq(2)
        expect(variable_definition_node5[:fields].fetch(:name)).to eq(:self)
        expect(variable_definition_node5[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(variable_definition_node5)).to be_empty

        expect(other_definition3[:kind]).to eq(:variable_definition)
        expect(other_definition3[:line]).to be_nil
        expect(other_definition3[:fields].compact.size).to eq(2)
        expect(other_definition3[:fields].fetch(:name)).to eq(:other)
        expect(other_definition3[:fields].fetch(:type)).to eq(:Int32?)
        expect(populated_blocks(other_definition3)).to be_empty

        expect(return_value3[:kind]).to eq(:variable_definition)
        expect(return_value3[:line]).to be_nil
        expect(return_value3[:fields].compact.size).to eq(1)
        expect(return_value3[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(return_value3)).to be_empty

        expect(return_value4[:kind]).to eq(:variable_definition)
        expect(return_value4[:line]).to be_nil
        expect(return_value4[:fields].compact.size).to eq(1)
        expect(return_value4[:fields].fetch(:type)).to eq(:nil)
        expect(populated_blocks(return_value4)).to be_empty
        expect(children(add_method2_scope, :body).size).to eq(1)

        expect(super_node[:kind]).to eq(:super)
        expect(super_node[:line]).to eql(11)
        expect(super_node[:fields].compact.size).to eq(3)
        expect(super_node[:fields].fetch(:forwarding)).to be(false)
        expect(super_node[:fields].fetch(:callee)).to eql(add_method.fetch(:id))
        expect(super_node[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(super_node).keys).to contain_exactly(:arguments, :nil_argument_paths, :failures)
        expect(super_node[:blocks][:arguments][:reachable]).to be_nil
        expect(children(super_node, :arguments).size).to eq(1)

        expect(argument_node[:kind]).to eq(:argument)
        expect(argument_node[:line]).to eql(11)
        expect(argument_node[:fields].compact.size).to eq(1)
        expect(argument_node[:fields].fetch(:parameter)).to eql(other_definition.fetch(:id))
        expect(populated_blocks(argument_node).keys).to contain_exactly(:value)
        expect(argument_node[:blocks][:value][:reachable]).to be_nil
        expect(children(argument_node, :value).size).to eq(1)

        expect(local_variable_read_node[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node[:line]).to eql(11)
        expect(local_variable_read_node[:fields].compact.size).to eq(2)
        expect(local_variable_read_node[:fields].fetch(:variable)).to eql(other_definition3.fetch(:id))
        expect(local_variable_read_node[:fields].fetch(:type)).to eq(:Int32?)
        expect(populated_blocks(local_variable_read_node)).to be_empty
        expect(super_node[:blocks][:nil_argument_paths][:reachable]).to be_nil
        expect(children(super_node, :nil_argument_paths).size).to eq(1)

        expect(nil_argument_path_node[:kind]).to eq(:nil_argument_path)
        expect(nil_argument_path_node[:line]).to eql(11)
        expect(nil_argument_path_node[:fields].compact.size).to eq(1)
        expect(nil_argument_path_node[:fields].fetch(:nil_arguments)).to match([eql(0)])
        expect(populated_blocks(nil_argument_path_node)).to be_empty

        expect(exception_class[:kind]).to eq(:class)
        expect(exception_class[:line]).to eql(13)
        expect(exception_class[:fields].compact.size).to eq(2)
        expect(exception_class[:fields].fetch(:type)).to eq(:nil)
        expect(exception_class[:fields].fetch(:ancestors)).to eq(%i[Exception Object BasicObject])
        expect(populated_blocks(exception_class).keys).to contain_exactly(:constant_path, :body)
        expect(exception_class[:blocks][:constant_path][:reachable]).to be_nil
        expect(children(exception_class, :constant_path).size).to eq(1)

        expect(constant_read_node3[:kind]).to eq(:constant_read)
        expect(constant_read_node3[:line]).to eql(13)
        expect(constant_read_node3[:fields].compact.size).to eq(2)
        expect(constant_read_node3[:fields].fetch(:name)).to eq(:Exception)
        expect(constant_read_node3[:fields].fetch(:qualified)).to be(false)
        expect(populated_blocks(constant_read_node3)).to be_empty
        expect(exception_class[:blocks][:body][:reachable]).to be_nil
        expect(children(exception_class, :body).size).to eq(1)

        expect(scope_node[:kind]).to eq(:scope)
        expect(scope_node[:line]).to eql(13)
        expect(scope_node[:fields].compact).to be_empty
        expect(populated_blocks(scope_node).keys).to contain_exactly(:variables)
        expect(scope_node[:blocks][:variables][:reachable]).to be_nil
        expect(children(scope_node, :variables).size).to eq(1)

        expect(variable_definition_node6[:kind]).to eq(:variable_definition)
        expect(variable_definition_node6[:line]).to be_nil
        expect(variable_definition_node6[:fields].compact.size).to eq(2)
        expect(variable_definition_node6[:fields].fetch(:name)).to eq(:self)
        expect(variable_definition_node6[:fields].fetch(:type)).to eq(:"#<Class:Exception>")
        expect(populated_blocks(variable_definition_node6)).to be_empty

        expect(standard_error_class[:kind]).to eq(:class)
        expect(standard_error_class[:line]).to eql(15)
        expect(standard_error_class[:fields].compact.size).to eq(2)
        expect(standard_error_class[:fields].fetch(:type)).to eq(:nil)
        expect(standard_error_class[:fields].fetch(:ancestors)).to eq(%i[StandardError Exception Object BasicObject])
        expect(populated_blocks(standard_error_class).keys).to contain_exactly(:constant_path, :body)
        expect(standard_error_class[:blocks][:constant_path][:reachable]).to be_nil
        expect(children(standard_error_class, :constant_path).size).to eq(1)

        expect(constant_read_node4[:kind]).to eq(:constant_read)
        expect(constant_read_node4[:line]).to eql(15)
        expect(constant_read_node4[:fields].compact.size).to eq(2)
        expect(constant_read_node4[:fields].fetch(:name)).to eq(:StandardError)
        expect(constant_read_node4[:fields].fetch(:qualified)).to be(false)
        expect(populated_blocks(constant_read_node4)).to be_empty
        expect(standard_error_class[:blocks][:body][:reachable]).to be_nil
        expect(children(standard_error_class, :body).size).to eq(1)

        expect(scope_node2[:kind]).to eq(:scope)
        expect(scope_node2[:line]).to eql(15)
        expect(scope_node2[:fields].compact).to be_empty
        expect(populated_blocks(scope_node2).keys).to contain_exactly(:variables)
        expect(scope_node2[:blocks][:variables][:reachable]).to be_nil
        expect(children(scope_node2, :variables).size).to eq(1)

        expect(variable_definition_node7[:kind]).to eq(:variable_definition)
        expect(variable_definition_node7[:line]).to be_nil
        expect(variable_definition_node7[:fields].compact.size).to eq(2)
        expect(variable_definition_node7[:fields].fetch(:name)).to eq(:self)
        expect(variable_definition_node7[:fields].fetch(:type)).to eq(:"#<Class:StandardError>")
        expect(populated_blocks(variable_definition_node7)).to be_empty

        expect(type_error_class[:kind]).to eq(:class)
        expect(type_error_class[:line]).to eql(17)
        expect(type_error_class[:fields].compact.size).to eq(2)
        expect(type_error_class[:fields].fetch(:type)).to eq(:nil)
        expect(type_error_class[:fields].fetch(:ancestors)).to eq(%i[TypeError StandardError Exception Object
                                                                     BasicObject])
        expect(populated_blocks(type_error_class).keys).to contain_exactly(:constant_path, :body)
        expect(type_error_class[:blocks][:constant_path][:reachable]).to be_nil
        expect(children(type_error_class, :constant_path).size).to eq(1)

        expect(constant_read_node5[:kind]).to eq(:constant_read)
        expect(constant_read_node5[:line]).to eql(17)
        expect(constant_read_node5[:fields].compact.size).to eq(2)
        expect(constant_read_node5[:fields].fetch(:name)).to eq(:TypeError)
        expect(constant_read_node5[:fields].fetch(:qualified)).to be(false)
        expect(populated_blocks(constant_read_node5)).to be_empty
        expect(type_error_class[:blocks][:body][:reachable]).to be_nil
        expect(children(type_error_class, :body).size).to eq(1)

        expect(scope_node3[:kind]).to eq(:scope)
        expect(scope_node3[:line]).to eql(17)
        expect(scope_node3[:fields].compact).to be_empty
        expect(populated_blocks(scope_node3).keys).to contain_exactly(:variables)
        expect(scope_node3[:blocks][:variables][:reachable]).to be_nil
        expect(children(scope_node3, :variables).size).to eq(1)

        expect(variable_definition_node8[:kind]).to eq(:variable_definition)
        expect(variable_definition_node8[:line]).to be_nil
        expect(variable_definition_node8[:fields].compact.size).to eq(2)
        expect(variable_definition_node8[:fields].fetch(:name)).to eq(:self)
        expect(variable_definition_node8[:fields].fetch(:type)).to eq(:"#<Class:TypeError>")
        expect(populated_blocks(variable_definition_node8)).to be_empty

        expect(write_c[:kind]).to eq(:write)
        expect(write_c[:line]).to eql(19)
        expect(write_c[:fields].compact).to be_empty
        expect(populated_blocks(write_c).keys).to contain_exactly(:target, :value)
        expect(write_c[:blocks][:target][:reachable]).to be_nil
        expect(children(write_c, :target).size).to eq(1)

        expect(local_variable_target_node[:kind]).to eq(:local_variable_target)
        expect(local_variable_target_node[:line]).to eql(19)
        expect(local_variable_target_node[:fields].compact.size).to eq(1)
        expect(local_variable_target_node[:fields].fetch(:variable)).to eql(c_definition.fetch(:id))
        expect(populated_blocks(local_variable_target_node)).to be_empty
        expect(write_c[:blocks][:value][:reachable]).to be_nil
        expect(children(write_c, :value).size).to eq(1)

        expect(true_kind_node[:kind]).to eq(true_kind)
        expect(true_kind_node[:line]).to eql(19)
        expect(true_kind_node[:fields].compact).to be_empty
        expect(populated_blocks(true_kind_node)).to be_empty

        expect(write_y[:kind]).to eq(:write)
        expect(write_y[:line]).to eql(20)
        expect(write_y[:fields].compact).to be_empty
        expect(populated_blocks(write_y).keys).to contain_exactly(:target, :value)
        expect(write_y[:blocks][:target][:reachable]).to be_nil
        expect(children(write_y, :target).size).to eq(1)

        expect(local_variable_target_node2[:kind]).to eq(:local_variable_target)
        expect(local_variable_target_node2[:line]).to eql(20)
        expect(local_variable_target_node2[:fields].compact.size).to eq(1)
        expect(local_variable_target_node2[:fields].fetch(:variable)).to eql(y_definition.fetch(:id))
        expect(populated_blocks(local_variable_target_node2)).to be_empty
        expect(write_y[:blocks][:value][:reachable]).to be_nil
        expect(children(write_y, :value).size).to eq(1)

        expect(if_node[:kind]).to eq(:if)
        expect(if_node[:line]).to eql(20)
        expect(if_node[:fields].compact.size).to eq(1)
        expect(if_node[:fields].fetch(:type)).to eq(:Int32?)
        expect(populated_blocks(if_node).keys).to contain_exactly(:predicate, :statements, :subsequent)
        expect(if_node[:blocks][:predicate][:reachable]).to be_nil
        expect(children(if_node, :predicate).size).to eq(1)

        expect(local_variable_read_node2[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node2[:line]).to eql(20)
        expect(local_variable_read_node2[:fields].compact.size).to eq(2)
        expect(local_variable_read_node2[:fields].fetch(:variable)).to eql(c_definition.fetch(:id))
        expect(local_variable_read_node2[:fields].fetch(:type)).to eq(:Bool)
        expect(populated_blocks(local_variable_read_node2)).to be_empty
        expect(if_node[:blocks][:statements][:reachable]).to be(true)
        expect(children(if_node, :statements).size).to eq(1)

        expect(integer_node[:kind]).to eq(:integer)
        expect(integer_node[:line]).to eql(20)
        expect(integer_node[:fields].compact.size).to eq(1)
        expect(integer_node[:fields].fetch(:value)).to eql(1)
        expect(populated_blocks(integer_node)).to be_empty
        expect(if_node[:blocks][:subsequent][:reachable]).to be(true)
        expect(children(if_node, :subsequent).size).to eq(1)

        expect(nil_node[:kind]).to eq(:nil)
        expect(nil_node[:line]).to eql(20)
        expect(nil_node[:fields].compact).to be_empty
        expect(populated_blocks(nil_node)).to be_empty

        expect(begin_node[:kind]).to eq(:begin)
        expect(begin_node[:line]).to eql(21)
        expect(begin_node[:fields].compact.size).to eq(1)
        expect(begin_node[:fields].fetch(:type)).to eq(:Int32?)
        expect(populated_blocks(begin_node).keys).to contain_exactly(:rescue_clauses, :statements)
        expect(begin_node[:blocks][:rescue_clauses][:reachable]).to be_nil
        expect(children(begin_node, :rescue_clauses).size).to eq(1)

        expect(rescue_node[:kind]).to eq(:rescue)
        expect(rescue_node[:line]).to eql(23)
        expect(rescue_node[:fields].compact.size).to eq(2)
        expect(rescue_node[:fields].fetch(:variable)).to eql(e_definition.fetch(:id))
        expect(rescue_node[:fields].fetch(:exception_class)).to eq(:TypeError)
        expect(populated_blocks(rescue_node).keys).to contain_exactly(:exceptions, :variables, :statements)
        expect(rescue_node[:blocks][:exceptions][:reachable]).to be(true)
        expect(rescue_node[:blocks][:variables][:reachable]).to be_nil
        expect(children(rescue_node, :variables).size).to eq(1)

        expect(e_definition[:kind]).to eq(:variable_definition)
        expect(e_definition[:line]).to be_nil
        expect(e_definition[:fields].compact.size).to eq(2)
        expect(e_definition[:fields].fetch(:name)).to eq(:e)
        expect(e_definition[:fields].fetch(:type)).to eq(:TypeError)
        expect(populated_blocks(e_definition)).to be_empty
        expect(rescue_node[:blocks][:statements][:reachable]).to be(true)
        expect(children(rescue_node, :statements).size).to eq(2)

        expect(local_variable_read_node3[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node3[:line]).to eql(24)
        expect(local_variable_read_node3[:fields].compact.size).to eq(2)
        expect(local_variable_read_node3[:fields].fetch(:variable)).to eql(e_definition.fetch(:id))
        expect(local_variable_read_node3[:fields].fetch(:type)).to eq(:TypeError)
        expect(populated_blocks(local_variable_read_node3)).to be_empty

        expect(nil_node2[:kind]).to eq(:nil)
        expect(nil_node2[:line]).to eql(24)
        expect(nil_node2[:fields].compact).to be_empty
        expect(populated_blocks(nil_node2)).to be_empty
        expect(children(begin_node, :statements).size).to eq(1)

        expect(plus_call[:kind]).to eq(:call)
        expect(plus_call[:line]).to eql(22)
        expect(plus_call[:fields].compact.size).to eq(6)
        expect(plus_call[:fields].fetch(:name)).to eq(:plus)
        expect(plus_call[:fields].fetch(:safe_navigation)).to be(false)
        expect(plus_call[:fields].fetch(:forwarding)).to be(false)
        expect(plus_call[:fields].fetch(:attribute_write)).to be(false)
        expect(plus_call[:fields].fetch(:callee)).to eql(plus_method.fetch(:id))
        expect(plus_call[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(plus_call).keys)
          .to contain_exactly(:receiver, :arguments, :nil_argument_paths, :failures)
        expect(plus_call[:blocks][:receiver][:reachable]).to be_nil
        expect(children(plus_call, :receiver).size).to eq(1)

        expect(integer_node2[:kind]).to eq(:integer)
        expect(integer_node2[:line]).to eql(22)
        expect(integer_node2[:fields].compact.size).to eq(1)
        expect(integer_node2[:fields].fetch(:value)).to eql(1)
        expect(populated_blocks(integer_node2)).to be_empty
        expect(plus_call[:blocks][:arguments][:reachable]).to be_nil
        expect(children(plus_call, :arguments).size).to eq(1)

        expect(argument_node2[:kind]).to eq(:argument)
        expect(argument_node2[:line]).to eql(22)
        expect(argument_node2[:fields].compact.size).to eq(1)
        expect(argument_node2[:fields].fetch(:parameter)).to eql(other_definition2.fetch(:id))
        expect(populated_blocks(argument_node2).keys).to contain_exactly(:value)
        expect(argument_node2[:blocks][:value][:reachable]).to be_nil
        expect(children(argument_node2, :value).size).to eq(1)

        expect(local_variable_read_node4[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node4[:line]).to eql(22)
        expect(local_variable_read_node4[:fields].compact.size).to eq(2)
        expect(local_variable_read_node4[:fields].fetch(:variable)).to eql(y_definition.fetch(:id))
        expect(local_variable_read_node4[:fields].fetch(:type)).to eq(:Int32?)
        expect(populated_blocks(local_variable_read_node4)).to be_empty
        expect(plus_call[:blocks][:nil_argument_paths][:reachable]).to be_nil
        expect(children(plus_call, :nil_argument_paths).size).to eq(1)

        expect(nil_argument_path_node2[:kind]).to eq(:nil_argument_path)
        expect(nil_argument_path_node2[:line]).to eql(22)
        expect(nil_argument_path_node2[:fields].compact.size).to eq(1)
        expect(nil_argument_path_node2[:fields].fetch(:nil_arguments)).to match([eql(0)])
        expect(populated_blocks(nil_argument_path_node2)).to be_empty

        expect(begin_node2[:kind]).to eq(:begin)
        expect(begin_node2[:line]).to eql(26)
        expect(begin_node2[:fields].compact.size).to eq(1)
        expect(begin_node2[:fields].fetch(:type)).to eq(:Int32?)
        expect(populated_blocks(begin_node2).keys).to contain_exactly(:rescue_clauses, :statements)
        expect(begin_node2[:blocks][:rescue_clauses][:reachable]).to be_nil
        expect(children(begin_node2, :rescue_clauses).size).to eq(1)

        expect(rescue_node2[:kind]).to eq(:rescue)
        expect(rescue_node2[:line]).to eql(28)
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

        expect(local_variable_read_node5[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node5[:line]).to eql(29)
        expect(local_variable_read_node5[:fields].compact.size).to eq(2)
        expect(local_variable_read_node5[:fields].fetch(:variable)).to eql(e_definition2.fetch(:id))
        expect(local_variable_read_node5[:fields].fetch(:type)).to eq(:TypeError)
        expect(populated_blocks(local_variable_read_node5)).to be_empty

        expect(nil_node3[:kind]).to eq(:nil)
        expect(nil_node3[:line]).to eql(29)
        expect(nil_node3[:fields].compact).to be_empty
        expect(populated_blocks(nil_node3)).to be_empty
        expect(children(begin_node2, :statements).size).to eq(1)

        expect(add_call[:kind]).to eq(:call)
        expect(add_call[:line]).to eql(27)
        expect(add_call[:fields].compact.size).to eq(6)
        expect(add_call[:fields].fetch(:name)).to eq(:add)
        expect(add_call[:fields].fetch(:safe_navigation)).to be(false)
        expect(add_call[:fields].fetch(:forwarding)).to be(false)
        expect(add_call[:fields].fetch(:attribute_write)).to be(false)
        expect(add_call[:fields].fetch(:callee)).to eql(add_method2.fetch(:id))
        expect(add_call[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(add_call).keys).to contain_exactly(:receiver, :arguments)
        expect(add_call[:blocks][:receiver][:reachable]).to be_nil
        expect(children(add_call, :receiver).size).to eq(1)

        expect(integer_node3[:kind]).to eq(:integer)
        expect(integer_node3[:line]).to eql(27)
        expect(integer_node3[:fields].compact.size).to eq(1)
        expect(integer_node3[:fields].fetch(:value)).to eql(1)
        expect(populated_blocks(integer_node3)).to be_empty
        expect(add_call[:blocks][:arguments][:reachable]).to be_nil
        expect(children(add_call, :arguments).size).to eq(1)

        expect(argument_node3[:kind]).to eq(:argument)
        expect(argument_node3[:line]).to eql(27)
        expect(argument_node3[:fields].compact.size).to eq(1)
        expect(argument_node3[:fields].fetch(:parameter)).to eql(other_definition3.fetch(:id))
        expect(populated_blocks(argument_node3).keys).to contain_exactly(:value)
        expect(argument_node3[:blocks][:value][:reachable]).to be_nil
        expect(children(argument_node3, :value).size).to eq(1)

        expect(local_variable_read_node6[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node6[:line]).to eql(27)
        expect(local_variable_read_node6[:fields].compact.size).to eq(2)
        expect(local_variable_read_node6[:fields].fetch(:variable)).to eql(y_definition.fetch(:id))
        expect(local_variable_read_node6[:fields].fetch(:type)).to eq(:Int32?)
        expect(populated_blocks(local_variable_read_node6)).to be_empty
      end
    end
  end
end
